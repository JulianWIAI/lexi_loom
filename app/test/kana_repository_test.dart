/// Unit tests for [KanaRepository] and [KanaEntry].
///
/// Uses [KanaRepository.parseEntries] with the actual asset file content so
/// tests cover the real JSON without needing a live Flutter engine.  The file
/// is read via [File] from the known relative path in the workspace.
///
/// Architecture position: test layer.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/kana_entry.dart';
import 'package:lexi_loom/data/repositories/kana_repository.dart';

void main() {
  // Load the JSON once for all tests.
  late List<KanaEntry> entries;

  setUpAll(() {
    // Path relative to the app package root where `flutter test` is invoked.
    final String json =
        File('${Directory.current.path}/assets/kana.json').readAsStringSync();
    entries = KanaRepository.parseEntries(json);
  });

  group('KanaRepository.parseEntries', () {
    // ── T1: Total counts ─────────────────────────────────────────────────

    test('T1a — total entry count is 208', () {
      expect(entries.length, 208);
    });

    test('T1b — hiragana count is 104', () {
      final int count =
          entries.where((e) => e.script == 'hiragana').length;
      expect(count, 104);
    });

    test('T1c — katakana count is 104', () {
      final int count =
          entries.where((e) => e.script == 'katakana').length;
      expect(count, 104);
    });

    test('T1d — basic hiragana count is 46', () {
      final int count = entries
          .where((e) => e.script == 'hiragana' && e.type == 'basic')
          .length;
      expect(count, 46);
    });

    test('T1e — basic katakana count is 46', () {
      final int count = entries
          .where((e) => e.script == 'katakana' && e.type == 'basic')
          .length;
      expect(count, 46);
    });

    test('T1f — voiced (dakuten) hiragana count is 20', () {
      final int count = entries
          .where((e) => e.script == 'hiragana' && e.type == 'voiced')
          .length;
      expect(count, 20);
    });

    test('T1g — semivoiced (handakuten) hiragana count is 5', () {
      final int count = entries
          .where((e) => e.script == 'hiragana' && e.type == 'semivoiced')
          .length;
      expect(count, 5);
    });

    test('T1h — combined (youon) hiragana count is 33', () {
      final int count = entries
          .where((e) => e.script == 'hiragana' && e.type == 'combined')
          .length;
      expect(count, 33);
    });

    // ── T2: Unique romaji per script ──────────────────────────────────────

    test('T2a — all hiragana characters have unique romaji within script', () {
      final Iterable<String> romajis = entries
          .where((e) => e.script == 'hiragana')
          .map((e) => e.romaji);
      // Set deduplicates; size should equal list length if all unique.
      expect(romajis.toSet().length, equals(romajis.length));
    });

    test('T2b — all katakana characters have unique romaji within script', () {
      final Iterable<String> romajis = entries
          .where((e) => e.script == 'katakana')
          .map((e) => e.romaji);
      expect(romajis.toSet().length, equals(romajis.length));
    });

    // ── T3: Every character has a non-empty hint ──────────────────────────

    test('T3 — every entry has a non-empty hint', () {
      for (final KanaEntry e in entries) {
        expect(
          e.hint.isNotEmpty,
          isTrue,
          reason: 'Missing hint for ${e.character} (${e.romaji})',
        );
      }
    });

    // ── T4: allRomaji includes primary and variants ───────────────────────

    test('T4 — allRomaji for し contains shi and si', () {
      final KanaEntry shi = entries.firstWhere(
        (e) => e.character == 'し',
      );
      expect(shi.allRomaji, containsAll(['shi', 'si']));
    });

    test('T4b — allRomaji for つ contains tsu and tu', () {
      final KanaEntry tsu = entries.firstWhere(
        (e) => e.character == 'つ',
      );
      expect(tsu.allRomaji, containsAll(['tsu', 'tu']));
    });

    // ── T5: Confused-with pairs are present for known pairs ───────────────

    test('T5a — し lists つ in confusedWith', () {
      final KanaEntry shi = entries.firstWhere((e) => e.character == 'し');
      expect(shi.confusedWith, contains('つ'));
    });

    test('T5b — シ lists ツ in confusedWith', () {
      final KanaEntry shi = entries.firstWhere((e) => e.character == 'シ');
      expect(shi.confusedWith, contains('ツ'));
    });

    // ── T6: review_status is 'generated' on every entry ───────────────────

    test('T6 — every entry has reviewStatus "generated"', () {
      for (final KanaEntry e in entries) {
        expect(
          e.reviewStatus,
          'generated',
          reason: 'Unexpected reviewStatus on ${e.character}',
        );
      }
    });
  });
}
