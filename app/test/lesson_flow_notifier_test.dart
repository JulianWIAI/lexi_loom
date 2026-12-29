/// Unit tests for [LessonFlowNotifier].
///
/// Uses a [ProviderContainer] with an overridden [lessonArgsProvider] so no
/// Flutter infrastructure is needed.  All tests run against hand-crafted
/// [LessonArgs] instances built from [PathWord] stubs.
///
/// Coverage:
///   - Initial state is [LessonLearning] at index 0
///   - [advanceLearn] increments wordIndex
///   - [advanceLearn] on last word transitions to [LessonQuizzing]
///   - Quiz queue length equals lesson word count
///   - Correct answer increments masteredCount and shrinks queue
///   - Wrong answer keeps masteredCount and extends queue
///   - All words mastered transitions to [LessonSummary]
///   - [pathWordToVocabEntry] maps fields correctly
///
/// Architecture position: test layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/features/learn/lesson/lesson_args.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_notifier.dart';
import 'package:lexi_loom/features/learn/lesson/lesson_flow_state.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
import 'package:lexi_loom/features/practice/session_item.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

PathWord _pw(String text, int rank, {String? catName}) => PathWord(
  lemmaId: rank,
  text: text,
  pos: 'noun',
  freqRank: rank,
  englishGloss: '$text meaning',
  categoryName: catName,
);

LessonArgs _args(List<PathWord> words) => LessonArgs(
  language: 'de',
  level: 1,
  unitKey: 'body',
  unitName: 'Body',
  lessonIndex: 0,
  words: words,
);

/// Creates a container with [lessonArgsProvider] overridden.
ProviderContainer _container(LessonArgs args) =>
    ProviderContainer(overrides: [lessonArgsProvider.overrideWithValue(args)]);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('LessonFlowNotifier', () {
    // ── initial state ────────────────────────────────────────────────────────

    test('initial state is LessonLearning at index 0', () {
      final args = _args(List.generate(3, (i) => _pw('w$i', i + 1)));
      final c = _container(args);
      addTearDown(c.dispose);

      expect(c.read(lessonFlowProvider), isA<LessonLearning>());
      expect((c.read(lessonFlowProvider) as LessonLearning).wordIndex, 0);
      expect((c.read(lessonFlowProvider) as LessonLearning).totalWords, 3);
    });

    test('isLastWord is false for all but the last word', () {
      final args = _args(List.generate(3, (i) => _pw('w$i', i + 1)));
      final c = _container(args);
      addTearDown(c.dispose);

      final s = c.read(lessonFlowProvider) as LessonLearning;
      expect(s.isLastWord, isFalse);
    });

    // ── advanceLearn ─────────────────────────────────────────────────────────

    test('advanceLearn increments wordIndex', () {
      final args = _args(List.generate(3, (i) => _pw('w$i', i + 1)));
      final c = _container(args);
      addTearDown(c.dispose);

      c.read(lessonFlowProvider.notifier).advanceLearn();

      final s = c.read(lessonFlowProvider) as LessonLearning;
      expect(s.wordIndex, 1);
    });

    test('advanceLearn on last word transitions to LessonQuizzing', () {
      final words = List.generate(3, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      // Advance through all 3 words.
      notifier.advanceLearn();
      notifier.advanceLearn();
      notifier.advanceLearn();

      expect(c.read(lessonFlowProvider), isA<LessonQuizzing>());
    });

    test('quiz queue length equals lesson word count', () {
      final words = List.generate(5, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      final quiz = c.read(lessonFlowProvider) as LessonQuizzing;
      expect(quiz.queue.length, words.length);
      expect(quiz.masteredCount, 0);
      expect(quiz.totalWords, words.length);
    });

    // ── recordQuizAnswer + nextQuizItem ──────────────────────────────────────

    test('correct answer increments masteredCount and shrinks queue', () {
      final words = List.generate(4, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      notifier.recordQuizAnswer(SessionAnswer.correct);
      notifier.nextQuizItem();

      final quiz = c.read(lessonFlowProvider) as LessonQuizzing;
      expect(quiz.masteredCount, 1);
      expect(quiz.queue.length, words.length - 1);
    });

    test('wrong answer keeps masteredCount and appends retry', () {
      final words = List.generate(4, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      final int queueBefore =
          (c.read(lessonFlowProvider) as LessonQuizzing).queue.length;
      notifier.recordQuizAnswer(SessionAnswer.wrong);
      notifier.nextQuizItem();

      final quiz = c.read(lessonFlowProvider) as LessonQuizzing;
      expect(quiz.masteredCount, 0);
      // Wrong: pop front (-1), append retry (+1) → same length.
      expect(quiz.queue.length, queueBefore);
    });

    test('close answer counts as correct', () {
      final words = List.generate(4, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      notifier.recordQuizAnswer(SessionAnswer.close);
      notifier.nextQuizItem();

      final quiz = c.read(lessonFlowProvider) as LessonQuizzing;
      expect(quiz.masteredCount, 1);
    });

    test('all words mastered transitions to LessonSummary', () {
      final words = List.generate(2, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      // Answer both words correctly.
      for (int i = 0; i < words.length; i++) {
        notifier.recordQuizAnswer(SessionAnswer.correct);
        notifier.nextQuizItem();
      }

      expect(c.read(lessonFlowProvider), isA<LessonSummary>());
      final summary = c.read(lessonFlowProvider) as LessonSummary;
      expect(summary.correctCount, words.length);
      expect(summary.saved, isFalse);
    });

    test('showingFeedback is true after recordQuizAnswer, false after next', () {
      final words = List.generate(4, (i) => _pw('w$i', i + 1));
      final c = _container(_args(words));
      addTearDown(c.dispose);
      final notifier = c.read(lessonFlowProvider.notifier);

      for (int i = 0; i < words.length; i++) {
        notifier.advanceLearn();
      }

      expect(
        (c.read(lessonFlowProvider) as LessonQuizzing).showingFeedback,
        isFalse,
      );
      notifier.recordQuizAnswer(SessionAnswer.correct);
      expect(
        (c.read(lessonFlowProvider) as LessonQuizzing).showingFeedback,
        isTrue,
      );
      notifier.nextQuizItem();
      // May be in quiz or summary depending on word count; check not feedback.
      final s = c.read(lessonFlowProvider);
      if (s is LessonQuizzing) expect(s.showingFeedback, isFalse);
    });

    // ── pathWordToVocabEntry ─────────────────────────────────────────────────

    test('pathWordToVocabEntry maps fields correctly', () {
      final w = _pw('Hand', 160, catName: 'Body');
      final entry = pathWordToVocabEntry(w, 'de');

      expect(entry.id, w.lemmaId);
      expect(entry.language, 'de');
      expect(entry.headwordText, 'Hand');
      expect(entry.lemmaId, w.lemmaId);
      expect(entry.englishGloss, 'Hand meaning');
      expect(entry.categoryName, 'Body');
      expect(entry.box, 1);
    });
  });
}
