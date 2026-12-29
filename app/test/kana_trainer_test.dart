/// Unit tests for the kana trainer logic layer.
///
/// Covers:
///   - [KanaAnswerChecker.isCorrect]: primary romaji, Hepburn variants,
///     case-insensitivity, whitespace trimming, rejection.
///   - [KanaAnswerChecker.pickDistractors]: count, no-duplicate, no-correct,
///     and confused-with priority.
///   - [KanaStatsRepository]: record, getFor, weakEntries, clearAll.
///   - [KanaTrainerNotifier]: session length cap, all-cards mode, resetToSetup.
///
/// Architecture position: test layer.
library;

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/data/models/kana_char_stats.dart';
import 'package:lexi_loom/data/models/kana_entry.dart';
import 'package:lexi_loom/data/repositories/kana_repository.dart';
import 'package:lexi_loom/data/repositories/kana_stats_repository.dart';
import 'package:lexi_loom/features/learn/kana/kana_answer_checker.dart';
import 'package:lexi_loom/features/learn/kana/kana_trainer_notifier.dart';
import 'package:lexi_loom/features/learn/kana/kana_trainer_state.dart';

// ── Fixtures ───────────────────────────────────────────────────────────────────

/// し — has primary romaji 'shi' and variant 'si'; confused with つ.
KanaEntry _shi() => const KanaEntry(
  character: 'し',
  script: 'hiragana',
  romaji: 'shi',
  romajiVariants: ['si'],
  type: 'basic',
  row: 'sa',
  hint: '',
  confusedWith: ['つ'],
  reviewStatus: 'generated',
);

/// つ — confused with し; same 'ta' row for distractor tests.
KanaEntry _tsu() => const KanaEntry(
  character: 'つ',
  script: 'hiragana',
  romaji: 'tsu',
  romajiVariants: ['tu'],
  type: 'basic',
  row: 'ta',
  hint: '',
  confusedWith: ['し'],
  reviewStatus: 'generated',
);

/// さ — same 'sa' row as し, no confused_with.
KanaEntry _sa() => const KanaEntry(
  character: 'さ',
  script: 'hiragana',
  romaji: 'sa',
  romajiVariants: [],
  type: 'basic',
  row: 'sa',
  hint: '',
  confusedWith: [],
  reviewStatus: 'generated',
);

/// す — same 'sa' row as し, no confused_with.
KanaEntry _su() => const KanaEntry(
  character: 'す',
  script: 'hiragana',
  romaji: 'su',
  romajiVariants: [],
  type: 'basic',
  row: 'sa',
  hint: '',
  confusedWith: [],
  reviewStatus: 'generated',
);

/// あ — different row, different confused_with.
KanaEntry _a() => const KanaEntry(
  character: 'あ',
  script: 'hiragana',
  romaji: 'a',
  romajiVariants: [],
  type: 'basic',
  row: 'a',
  hint: '',
  confusedWith: [],
  reviewStatus: 'generated',
);

/// い — different row, used for stats tests.
KanaEntry _i() => const KanaEntry(
  character: 'い',
  script: 'hiragana',
  romaji: 'i',
  romajiVariants: [],
  type: 'basic',
  row: 'a',
  hint: '',
  confusedWith: [],
  reviewStatus: 'generated',
);

// ── Tests ──────────────────────────────────────────────────────────────────────

void main() {
  // ── KanaAnswerChecker.isCorrect ──────────────────────────────────────────────

  group('KanaAnswerChecker.isCorrect', () {
    test('primary romaji matches', () {
      expect(KanaAnswerChecker.isCorrect('shi', _shi()), isTrue);
    });

    test('variant romaji matches', () {
      expect(KanaAnswerChecker.isCorrect('si', _shi()), isTrue);
    });

    test('matching is case-insensitive', () {
      expect(KanaAnswerChecker.isCorrect('SHI', _shi()), isTrue);
      expect(KanaAnswerChecker.isCorrect('Si', _shi()), isTrue);
    });

    test('surrounding whitespace is trimmed', () {
      expect(KanaAnswerChecker.isCorrect('  shi  ', _shi()), isTrue);
    });

    test('wrong romaji returns false', () {
      expect(KanaAnswerChecker.isCorrect('sa', _shi()), isFalse);
      expect(KanaAnswerChecker.isCorrect('tsu', _shi()), isFalse);
      expect(KanaAnswerChecker.isCorrect('', _shi()), isFalse);
    });

    test('tsu primary and tu variant both match', () {
      expect(KanaAnswerChecker.isCorrect('tsu', _tsu()), isTrue);
      expect(KanaAnswerChecker.isCorrect('tu', _tsu()), isTrue);
    });
  });

  // ── KanaAnswerChecker.pickDistractors ─────────────────────────────────────────

  group('KanaAnswerChecker.pickDistractors', () {
    // Pool: し (correct) + つ (confused_with) + さ, す (same row) + あ (random)
    late List<KanaEntry> pool;

    setUp(() {
      pool = [_shi(), _tsu(), _sa(), _su(), _a()];
    });

    test('returns exactly 3 distractors', () {
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        pool,
        count: 3,
        random: Random(0),
      );
      expect(result.length, 3);
    });

    test('correct character is never included', () {
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        pool,
        count: 3,
        random: Random(0),
      );
      expect(result.map((e) => e.character), isNot(contains('し')));
    });

    test('no duplicate entries', () {
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        pool,
        count: 3,
        random: Random(0),
      );
      final chars = result.map((e) => e.character).toList();
      expect(chars.toSet().length, chars.length);
    });

    test('confused_with entry appears first (priority 1)', () {
      // つ is in confused_with for し, so it should be the first distractor.
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        pool,
        count: 3,
        random: Random(0),
      );
      expect(result.first.character, 'つ');
    });

    test('same-row entries fill remaining slots (priority 2)', () {
      // After つ, same-row entries さ and す should fill the remaining 2 slots.
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        pool,
        count: 3,
        random: Random(0),
      );
      final chars = result.map((e) => e.character).toSet();
      // All 3 distractors should come from priority 1 and 2 (pool is small enough).
      expect(chars.intersection({'つ', 'さ', 'す'}), hasLength(3));
    });

    test('falls back to random when pool is small', () {
      // With only the correct + 1 other character the result still has count=1.
      final tinyPool = [_shi(), _a()];
      final result = KanaAnswerChecker.pickDistractors(
        _shi(),
        tinyPool,
        count: 3,
        random: Random(0),
      );
      // Can return at most 1 distractor from a 2-entry pool.
      expect(result.length, 1);
      expect(result.first.character, 'あ');
    });
  });

  // ── KanaCharStats ─────────────────────────────────────────────────────────────

  group('KanaCharStats', () {
    test('defaults to zero counts', () {
      const stats = KanaCharStats();
      expect(stats.correct, 0);
      expect(stats.wrong, 0);
      expect(stats.total, 0);
      expect(stats.errorRate, 0.0);
      expect(stats.isWeak, isFalse);
    });

    test('withCorrect increments correct only', () {
      const stats = KanaCharStats(correct: 2, wrong: 1);
      final next = stats.withCorrect();
      expect(next.correct, 3);
      expect(next.wrong, 1);
    });

    test('withWrong increments wrong only', () {
      const stats = KanaCharStats(correct: 2, wrong: 1);
      final next = stats.withWrong();
      expect(next.correct, 2);
      expect(next.wrong, 2);
    });

    test('isWeak requires total >= 2 and errorRate > 30%', () {
      // 1 attempt — never weak.
      expect(const KanaCharStats(correct: 0, wrong: 1).isWeak, isFalse);
      // 2 attempts, 50% error — weak.
      expect(const KanaCharStats(correct: 1, wrong: 1).isWeak, isTrue);
      // 3 attempts, 33% error — weak.
      expect(const KanaCharStats(correct: 2, wrong: 1).isWeak, isTrue);
      // 3 attempts, 0% error — not weak.
      expect(const KanaCharStats(correct: 3, wrong: 0).isWeak, isFalse);
    });

    test('JSON round-trip', () {
      const stats = KanaCharStats(correct: 5, wrong: 2);
      final json = stats.toJson();
      final restored = KanaCharStats.fromJson(json);
      expect(restored, stats);
    });
  });

  // ── KanaStatsRepository ───────────────────────────────────────────────────────

  group('KanaStatsRepository', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('getFor returns empty stats for unseen character', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      final stats = repo.getFor('あ');
      expect(stats.correct, 0);
      expect(stats.wrong, 0);
    });

    test('record correct increments correct count', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      await repo.record('あ', correct: true);
      final stats = repo.getFor('あ');
      expect(stats.correct, 1);
      expect(stats.wrong, 0);
    });

    test('record wrong increments wrong count', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      await repo.record('あ', correct: false);
      final stats = repo.getFor('あ');
      expect(stats.correct, 0);
      expect(stats.wrong, 1);
    });

    test('multiple records accumulate', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      await repo.record('あ', correct: true);
      await repo.record('あ', correct: true);
      await repo.record('あ', correct: false);
      final stats = repo.getFor('あ');
      expect(stats.correct, 2);
      expect(stats.wrong, 1);
    });

    test(
      'weakEntries returns characters with errorRate > 30% and total >= 2',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final repo = KanaStatsRepository(prefs);

        // あ: 1 wrong + 2 correct = 33% error rate, 3 attempts → weak.
        await repo.record('あ', correct: false);
        await repo.record('あ', correct: true);
        await repo.record('あ', correct: true);

        // い: only 1 attempt — not weak yet.
        await repo.record('い', correct: false);

        final weak = repo.weakEntries([_a(), _i()]);
        expect(weak.map((e) => e.character), contains('あ'));
        expect(weak.map((e) => e.character), isNot(contains('い')));
      },
    );

    test('weakEntries returns empty list when no stats exist', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      expect(repo.weakEntries([_a(), _i()]), isEmpty);
    });

    test('clearAll removes all stats', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = KanaStatsRepository(prefs);
      await repo.record('あ', correct: true);
      await repo.clearAll();
      expect(repo.getAll(), isEmpty);
    });

    test('stats persist across repository instances sharing the same prefs', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo1 = KanaStatsRepository(prefs);
      await repo1.record('あ', correct: true);

      // A second instance backed by the same prefs object should see the data.
      final repo2 = KanaStatsRepository(prefs);
      expect(repo2.getFor('あ').correct, 1);
    });
  });

  // ── KanaTrainerNotifier ───────────────────────────────────────────────────────

  group('KanaTrainerNotifier', () {
    /// Builds a [ProviderContainer] with [kanaEntriesProvider] overridden to
    /// return [entries] and [kanaStatsRepositoryProvider] overridden to return
    /// a fresh empty [KanaStatsRepository].
    ProviderContainer makeContainer(List<KanaEntry> entries) {
      SharedPreferences.setMockInitialValues({});
      return ProviderContainer(
        overrides: [
          kanaEntriesProvider.overrideWith((_) async => entries),
          kanaStatsRepositoryProvider.overrideWith(
            (_) async =>
                KanaStatsRepository(await SharedPreferences.getInstance()),
          ),
        ],
      );
    }

    /// Five hiragana fixture entries used across notifier tests.
    List<KanaEntry> fiveEntries() => [_shi(), _tsu(), _sa(), _su(), _a()];

    test('initial state is setup phase', () {
      final container = makeContainer([]);
      addTearDown(container.dispose);
      final state = container.read(kanaTrainerNotifierProvider);
      expect(state.phase, KanaTrainerPhase.setup);
    });

    test(
      'startSession with sessionLength=2 caps totalInSession at 2',
      () async {
        final container = makeContainer(fiveEntries());
        addTearDown(container.dispose);
        final notifier = container.read(kanaTrainerNotifierProvider.notifier);

        await notifier.startSession(
          mode: 'typing',
          script: 'hiragana',
          weakOnly: false,
          sessionLength: 2,
        );

        final state = container.read(kanaTrainerNotifierProvider);
        expect(state.phase, KanaTrainerPhase.session);
        // totalInSession = initial queue size + current card = sessionLength.
        expect(state.totalInSession, 2);
        // The remaining queue holds one entry (current is already removed).
        expect(state.queue.length, 1);
      },
    );

    test('startSession with sessionLength=0 uses all entries', () async {
      final container = makeContainer(fiveEntries());
      addTearDown(container.dispose);
      final notifier = container.read(kanaTrainerNotifierProvider.notifier);

      await notifier.startSession(
        mode: 'typing',
        script: 'hiragana',
        weakOnly: false,
        sessionLength: 0,
      );

      final state = container.read(kanaTrainerNotifierProvider);
      expect(state.totalInSession, 5);
    });

    test('startSession stores sessionLength in state', () async {
      final container = makeContainer(fiveEntries());
      addTearDown(container.dispose);
      final notifier = container.read(kanaTrainerNotifierProvider.notifier);

      await notifier.startSession(
        mode: 'typing',
        script: 'hiragana',
        weakOnly: false,
        sessionLength: 10,
      );

      expect(container.read(kanaTrainerNotifierProvider).sessionLength, 10);
    });

    test('resetToSetup returns to setup phase and zeroes counters', () async {
      final container = makeContainer(fiveEntries());
      addTearDown(container.dispose);
      final notifier = container.read(kanaTrainerNotifierProvider.notifier);

      await notifier.startSession(
        mode: 'typing',
        script: 'hiragana',
        weakOnly: false,
        sessionLength: 2,
      );
      notifier.resetToSetup();

      final state = container.read(kanaTrainerNotifierProvider);
      expect(state.phase, KanaTrainerPhase.setup);
      expect(state.correctCount, 0);
      expect(state.totalInSession, 0);
      expect(state.queue, isEmpty);
    });

    test('answering all cards correctly transitions to summary', () async {
      // Use a sessionLength=1 so there is only one card to answer.
      final container = makeContainer(fiveEntries());
      addTearDown(container.dispose);
      final notifier = container.read(kanaTrainerNotifierProvider.notifier);

      await notifier.startSession(
        mode: 'typing',
        script: 'hiragana',
        weakOnly: false,
        sessionLength: 1,
      );

      // Answer correctly and advance.
      final card = container.read(kanaTrainerNotifierProvider).current!;
      notifier.checkTyping(card.romaji);
      await notifier.next();

      expect(
        container.read(kanaTrainerNotifierProvider).phase,
        KanaTrainerPhase.summary,
      );
    });
  });
}
