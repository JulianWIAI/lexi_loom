/// One lesson in the structured learning path.
///
/// A lesson holds up to [kPathLessonSize] words drawn from a single
/// [PathUnit].  Words are ordered by frequency rank so the most common words
/// appear first.
///
/// Architecture position: features/learn/path layer — pure data, no Flutter.
library;

import 'package:flutter/foundation.dart' show immutable;

import 'path_word.dart';

/// A group of up to [kPathLessonSize] words forming one lesson.
@immutable
class PathLesson {
  /// Creates a lesson.
  const PathLesson({required this.index, required this.words});

  /// 0-based position of this lesson within its parent [PathUnit].
  final int index;

  /// The words in this lesson, ordered by frequency rank ascending.
  ///
  /// Contains 1–[kPathLessonSize] entries.  The last lesson in a unit may have
  /// fewer than [kPathLessonSize] words when the unit size is not an exact
  /// multiple.
  final List<PathWord> words;

  /// Total number of words in the lesson.
  int get wordCount => words.length;

  @override
  String toString() => 'PathLesson(index=$index, words=${words.length})';
}
