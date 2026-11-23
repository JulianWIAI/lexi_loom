/// Tests for SettingsService persistence round-trips.
///
/// Each test creates a fresh [SharedPreferences] instance with
/// [SharedPreferences.setMockInitialValues] so no real preferences file is
/// touched. The tests verify that every getter returns the default when no
/// value has been stored, and that a set/get round-trip produces the same value.
library;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/services/settings_service.dart';

void main() {
  // Reset the mock store before each test so tests are independent.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('SettingsService defaults', () {
    test('getUiLanguage returns en', () async {
      final svc = await SettingsService.create();
      expect(svc.getUiLanguage(), 'en');
    });

    test('getDictLanguage returns en', () async {
      final svc = await SettingsService.create();
      expect(svc.getDictLanguage(), 'en');
    });

    test('getTargetLanguages returns [de, es]', () async {
      final svc = await SettingsService.create();
      expect(svc.getTargetLanguages(), ['de', 'es']);
    });

    test('getVocabMode returns core', () async {
      final svc = await SettingsService.create();
      expect(svc.getVocabMode(), kVocabModeCore);
    });

    test('getFontScale returns kFontScaleDefault', () async {
      final svc = await SettingsService.create();
      expect(svc.getFontScale(), kFontScaleDefault);
    });

    test('getThemeMode returns system', () async {
      final svc = await SettingsService.create();
      expect(svc.getThemeMode(), 'system');
    });

    test('cellular model downloads are disabled by default', () async {
      final svc = await SettingsService.create();
      expect(svc.getAllowCellularModelDownloads(), isFalse);
    });
  });

  group('SettingsService round-trips', () {
    test('setUiLanguage / getUiLanguage', () async {
      final svc = await SettingsService.create();
      await svc.setUiLanguage('de');
      expect(svc.getUiLanguage(), 'de');
    });

    test('setDictLanguage / getDictLanguage', () async {
      final svc = await SettingsService.create();
      await svc.setDictLanguage('es');
      expect(svc.getDictLanguage(), 'es');
    });

    test('setTargetLanguages / getTargetLanguages', () async {
      final svc = await SettingsService.create();
      await svc.setTargetLanguages(['fr', 'it', 'nl']);
      expect(svc.getTargetLanguages(), ['fr', 'it', 'nl']);
    });

    test('setTargetLanguages persists a single entry', () async {
      final svc = await SettingsService.create();
      await svc.setTargetLanguages(['ja']);
      expect(svc.getTargetLanguages(), ['ja']);
    });

    test('setVocabMode / getVocabMode', () async {
      final svc = await SettingsService.create();
      await svc.setVocabMode(kVocabModeFull);
      expect(svc.getVocabMode(), kVocabModeFull);
    });

    test('setFontScale / getFontScale', () async {
      final svc = await SettingsService.create();
      await svc.setFontScale(1.4);
      expect(svc.getFontScale(), 1.4);
    });

    test('setThemeMode / getThemeMode', () async {
      final svc = await SettingsService.create();
      await svc.setThemeMode('dark');
      expect(svc.getThemeMode(), 'dark');
    });

    test('cellular model download preference persists', () async {
      final svc = await SettingsService.create();
      await svc.setAllowCellularModelDownloads(true);
      expect(svc.getAllowCellularModelDownloads(), isTrue);
    });

    test('second create() reads persisted values', () async {
      // Simulate app restart: write with one instance, read with another.
      final svc1 = await SettingsService.create();
      await svc1.setDictLanguage('fr');
      await svc1.setThemeMode('light');

      final svc2 = await SettingsService.create();
      expect(svc2.getDictLanguage(), 'fr');
      expect(svc2.getThemeMode(), 'light');
    });
  });

  group('SettingsService debug clock offset — release-mode guard', () {
    // The guard in getDebugClockOffsetDays() / setDebugClockOffsetDays() uses
    // kDebugMode, a compile-time constant that is true in every test/debug
    // build and false only in --release builds.  Direct testing of the release
    // path is therefore impossible from within the test runner (which always
    // runs in debug mode).  Instead these tests verify:
    //   1. In debug mode (the only mode tests run in) the stored value is
    //      returned normally — exercising the kDebugMode == true branch.
    //   2. The release path is documented and enforced by the guard itself:
    //      `if (!kDebugMode) return 0;` in both getter and setter.
    //   3. The developer tile in settings_screen.dart is wrapped in
    //      `if (kDebugMode || !kReleaseMode)`, hiding it in release builds.

    test('default is 0', () async {
      final svc = await SettingsService.create();
      expect(svc.getDebugClockOffsetDays(), 0);
    });

    test('set/get round-trip in debug mode', () async {
      final svc = await SettingsService.create();
      await svc.setDebugClockOffsetDays(3);
      // In debug mode (kDebugMode == true) the stored value is returned.
      expect(svc.getDebugClockOffsetDays(), 3);
    });

    test('kDebugMode is true in test environment', () {
      // Documents the limitation: tests always run in debug mode so the
      // release branch (`if (!kDebugMode) return 0`) cannot be exercised here.
      // The guard is enforced by the compile-time constant at release build time.
      expect(kDebugMode, isTrue);
    });
  });
}
