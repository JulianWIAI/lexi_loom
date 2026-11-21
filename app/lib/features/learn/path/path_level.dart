/// One frequency band of the structured learning path.
///
/// Level 1 covers ranks 1–500, Level 2 covers 501–1000, up to six levels
/// spanning the full core-3 000 vocabulary.  Each level is split into
/// [PathUnit]s and those into [PathLesson]s.
///
/// Architecture position: features/learn/path layer — pure data, no Flutter.
library;

import 'package:flutter/foundation.dart' show immutable;

import 'path_unit.dart';

/// One frequency-rank band of the learning path.
@immutable
class PathLevel {
  /// Creates a level.
  const PathLevel({
    required this.number,
    required this.rankFrom,
    required this.rankTo,
    required this.units,
  });

  /// 1-based level number (1, 2, 3).
  final int number;

  /// First frequency rank in this band (inclusive).
  final int rankFrom;

  /// Last frequency rank in this band (inclusive).
  final int rankTo;

  /// Units inside this level, ordered: Basics first (Level 1 only), then
  /// category units sorted by category key, then Everyday last.
  final List<PathUnit> units;

  /// Total words across all units in this level.
  int get wordCount => units.fold(0, (sum, u) => sum + u.wordCount);

  @override
  String toString() =>
      'PathLevel($number, ranks=$rankFrom–$rankTo, '
      'units=${units.length}, words=$wordCount)';
}
