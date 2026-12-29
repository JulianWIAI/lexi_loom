/// Tests for shared Native / Latin / Both display and settings behavior.
///
/// These tests cover the pure display helpers and persisted preference
/// migration from the former Japanese-only setting.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/features/word_detail/script_display.dart';
import 'package:lexi_loom/services/settings_service.dart';

/// Runs display-mode and persistence tests.
void main() {
  group('script display helpers', () {
    test('Native displays only the native text', () {
      expect(
        scriptDisplayText(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayNative,
        ),
        '你好',
      );
      expect(
        scriptDisplaySubtitle(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayNative,
        ),
        isNull,
      );
    });

    test('Latin displays the reading and falls back when it is missing', () {
      expect(
        scriptDisplayText(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayLatin,
        ),
        'ni hao',
      );
      expect(
        scriptDisplayText(
          nativeText: 'привет',
          latinText: null,
          displayMode: kScriptDisplayLatin,
        ),
        'привет',
      );
      expect(
        scriptDisplaySubtitle(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayLatin,
        ),
        isNull,
      );
    });

    test('Both keeps native text first and supplies a Latin subtitle', () {
      expect(
        scriptDisplayText(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayBoth,
        ),
        '你好',
      );
      expect(
        scriptDisplaySubtitle(
          nativeText: '你好',
          latinText: 'ni hao',
          displayMode: kScriptDisplayBoth,
        ),
        'ni hao',
      );
      expect(
        scriptDisplaySubtitle(
          nativeText: 'xin chào',
          latinText: 'xin chào',
          displayMode: kScriptDisplayBoth,
        ),
        isNull,
      );
    });
  });

  group('shared script display preference', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults to Both and persists each supported mode', () async {
      final SettingsService service = await SettingsService.create();
      expect(service.getScriptDisplay(), kScriptDisplayBoth);

      for (final String mode in [
        kScriptDisplayNative,
        kScriptDisplayLatin,
        kScriptDisplayBoth,
      ]) {
        await service.setScriptDisplay(mode);
        expect(service.getScriptDisplay(), mode);
      }
    });

    test(
      'migrates the former Japanese Romaji-only preference to Latin',
      () async {
        SharedPreferences.setMockInitialValues({
          kPrefJapaneseDisplay: kJapaneseDisplayRomaji,
        });

        final SettingsService service = await SettingsService.create();
        expect(service.getScriptDisplay(), kScriptDisplayLatin);
      },
    );
  });
}
