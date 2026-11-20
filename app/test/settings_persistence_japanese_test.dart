/// Tests that the Japanese display setting persists and round-trips correctly.
///
/// Each test creates a fresh [SharedPreferences] mock so no real preferences
/// file is touched. Tests cover the default value, all three explicit modes,
/// and the behaviour of a second [SettingsService] instance reading a value
/// written by the first (simulating an app restart).
///
/// Architecture position: test layer — verifies [SettingsService] in isolation.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/services/settings_service.dart';

void main() {
  // Reset the mock store before each test so tests are independent.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Japanese display — default', () {
    test(
      'getJapaneseDisplay returns kana_romaji when nothing is stored',
      () async {
        final SettingsService svc = await SettingsService.create();
        expect(svc.getJapaneseDisplay(), kJapaneseDisplayKanaRomaji);
      },
    );
  });

  group('Japanese display — round-trips', () {
    test('setJapaneseDisplay / getJapaneseDisplay: romaji', () async {
      final SettingsService svc = await SettingsService.create();
      await svc.setJapaneseDisplay(kJapaneseDisplayRomaji);
      expect(svc.getJapaneseDisplay(), kJapaneseDisplayRomaji);
    });

    test('setJapaneseDisplay / getJapaneseDisplay: kana_romaji', () async {
      final SettingsService svc = await SettingsService.create();
      await svc.setJapaneseDisplay(kJapaneseDisplayKanaRomaji);
      expect(svc.getJapaneseDisplay(), kJapaneseDisplayKanaRomaji);
    });

    test('setJapaneseDisplay / getJapaneseDisplay: kana_kanji', () async {
      final SettingsService svc = await SettingsService.create();
      await svc.setJapaneseDisplay(kJapaneseDisplayKanaKanji);
      expect(svc.getJapaneseDisplay(), kJapaneseDisplayKanaKanji);
    });

    test('second create() reads persisted Japanese display mode', () async {
      // Simulate app restart: write with one instance, read with another.
      final SettingsService svc1 = await SettingsService.create();
      await svc1.setJapaneseDisplay(kJapaneseDisplayKanaKanji);

      final SettingsService svc2 = await SettingsService.create();
      expect(svc2.getJapaneseDisplay(), kJapaneseDisplayKanaKanji);
    });
  });
}
