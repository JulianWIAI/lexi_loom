/// Assigns a concrete practice mode to every word of a Mixed session.
///
/// Architecture position: features/practice layer — pure logic used by
/// [PracticeSessionNotifier]; no Flutter or database dependencies.
library;

import 'dart:math' show Random;

import '../../core/constants.dart';
import '../../data/user_database.dart';
import 'session_item.dart';

/// Picks one of flashcard / choice / typing / dictation for each word.
class MixedModePlanner {
  /// Creates a planner; pass a seeded [random] for deterministic tests.
  MixedModePlanner({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Concrete modes a word can be practised with.
  static const List<String> concreteModes = [
    kPracticeModeFlashcard,
    kPracticeModeChoice,
    kPracticeModeTyping,
    kPracticeModeDictation,
  ];

  /// Returns the modes [item] can actually be practised with.
  ///
  /// Flashcard is always allowed (the guaranteed fallback).  Choice needs
  /// pre-computed distractors, dictation needs a headword to speak, and
  /// English-first typing needs an English gloss to show as the prompt.
  static List<String> eligibleModes(SessionItem item, String direction) {
    final VocabEntry e = item.entry;
    return [
      kPracticeModeFlashcard,
      if (item.choiceOptions.isNotEmpty) kPracticeModeChoice,
      if (direction == kPracticeDirectionForeignFirst ||
          e.englishGloss.trim().isNotEmpty)
        kPracticeModeTyping,
      if (e.headwordText.trim().isNotEmpty) kPracticeModeDictation,
    ];
  }

  /// Returns [items] with a random eligible [SessionItem.mode] on each one.
  ///
  /// The previous word's mode is avoided whenever another eligible mode
  /// exists; [previousMode] seeds that check across batches.
  List<SessionItem> plan(
    List<SessionItem> items,
    String direction, {
    String? previousMode,
  }) {
    String? last = previousMode;
    final List<SessionItem> planned = [];
    for (final SessionItem item in items) {
      final List<String> eligible = eligibleModes(item, direction);
      final List<String> pool = eligible.length > 1
          ? eligible.where((String m) => m != last).toList()
          : eligible;
      final String chosen = pool[_random.nextInt(pool.length)];
      planned.add(item.withMode(chosen));
      last = chosen;
    }
    return planned;
  }
}
