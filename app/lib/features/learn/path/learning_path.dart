/// The complete structured learning path for one language.
///
/// Generated deterministically by [PathGenerator] from core vocabulary data.
/// A null path means no pack is installed for the language or the pack has
/// too few core words to form even one lesson.
///
/// Architecture position: features/learn/path layer — pure data, no Flutter.
library;

import 'package:flutter/foundation.dart' show immutable;

import 'path_level.dart';

/// The complete structured learning path for one language.
@immutable
class LearningPath {
  /// Creates a learning path.
  const LearningPath({required this.language, required this.levels});

  /// BCP-47 language code this path was built for (e.g. 'de', 'es').
  final String language;

  /// The levels in this path, ordered 1 → N.
  final List<PathLevel> levels;

  /// Total number of words across all levels, units and lessons.
  int get totalWords => levels.fold(0, (s, l) => s + l.wordCount);

  /// Total number of lessons across the entire path.
  int get totalLessons => levels.fold(
    0,
    (s, l) => s + l.units.fold(0, (su, u) => su + u.lessons.length),
  );

  @override
  String toString() =>
      'LearningPath($language, levels=${levels.length}, '
      'lessons=$totalLessons, words=$totalWords)';
}
