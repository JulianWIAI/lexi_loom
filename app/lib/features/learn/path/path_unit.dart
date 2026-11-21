/// One thematic unit within a learning path level.
///
/// A unit groups words that share a category (e.g. 'Body', 'Animals') plus two
/// special units: 'Basics' (grammar/function words, Level 1 only) and
/// 'Everyday words' (uncategorised words).  Each unit is split into
/// [PathLesson]s of up to [kPathLessonSize] words.
///
/// Architecture position: features/learn/path layer — pure data, no Flutter.
library;

import 'package:flutter/foundation.dart' show immutable;

import 'path_lesson.dart';

/// A named group of lessons inside one [PathLevel].
@immutable
class PathUnit {
  /// Creates a unit.
  const PathUnit({
    required this.key,
    required this.name,
    required this.lessons,
    this.categoryKey,
  });

  /// Stable key used to persist progress (e.g. 'basics', 'body', 'everyday').
  ///
  /// Matches [kPathBasicsUnitKey], [kPathEverydayUnitKey], or a category key
  /// from base.db.
  final String key;

  /// Human-readable display name shown in the UI.
  final String name;

  /// The lessons inside this unit, in order.
  final List<PathLesson> lessons;

  /// Category key from base.db, or null for Basics and Everyday units.
  ///
  /// Used by the UI to look up the [CategoryAccent] for colour and icon.
  final String? categoryKey;

  /// Total number of words across all lessons in this unit.
  int get wordCount => lessons.fold(0, (sum, l) => sum + l.wordCount);

  @override
  String toString() =>
      'PathUnit($key, lessons=${lessons.length}, words=$wordCount)';
}
