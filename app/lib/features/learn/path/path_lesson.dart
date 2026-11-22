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
  const PathLesson({
    required this.index,
    required this.unitName,
    required this.words,
  });

  /// 0-based position of this lesson within its parent [PathUnit].
  final int index;

  /// Localised name of the parent [PathUnit] (e.g. 'Family', 'Basics').
  ///
  /// Carried on the lesson so downstream widgets (tiles, nodes, lesson start
  /// screen) can show "which unit is this from?" without a separate lookup.
  final String unitName;

  /// The words in this lesson, ordered by frequency rank ascending.
  ///
  /// Contains 1–[kPathLessonSize] entries.  The last lesson in a unit may have
  /// fewer than [kPathLessonSize] words when the unit size is not an exact
  /// multiple.
  final List<PathWord> words;

  /// Total number of words in the lesson.
  int get wordCount => words.length;

  /// Short description "UnitName: w1, w2, w3 and N more".
  ///
  /// When the lesson has 3 or fewer words, lists them all without an
  /// "and N more" suffix. Used as subtitle in the path tile, tooltip on the
  /// winding-view node, and in the lesson start screen header.
  String get description => descriptionFor(unitName, words);

  /// Static variant of [description] usable before a [PathLesson] exists.
  ///
  /// The lesson screen receives a [LessonArgs] (not a [PathLesson]) so it needs
  /// to build the same string from its arguments.
  static String descriptionFor(String unitName, List<PathWord> words) {
    // First-three preview keeps the string compact on narrow phones.
    final String first = words.take(3).map((w) => w.text).join(', ');
    final int remaining = words.length - 3;
    if (remaining <= 0) return '$unitName: $first';
    return '$unitName: $first and $remaining more';
  }

  @override
  String toString() => 'PathLesson(index=$index, words=${words.length})';
}
