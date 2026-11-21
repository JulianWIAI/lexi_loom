/// Arguments passed to [LessonScreen] via GoRouter's [GoRouterState.extra].
///
/// Carries all data the lesson screen needs to render and score a lesson
/// without issuing additional database queries during the session.
///
/// Architecture position: features/learn/lesson layer — created by
/// [PathLessonTile] and consumed by [LessonScreen].
library;

import 'package:flutter/foundation.dart' show immutable;

import '../path/path_word.dart';

/// Navigation arguments for the lesson screen.
@immutable
class LessonArgs {
  /// Creates lesson arguments.
  const LessonArgs({
    required this.language,
    required this.level,
    required this.unitKey,
    required this.unitName,
    required this.lessonIndex,
    required this.words,
  });

  /// BCP-47 language code for this lesson (e.g. 'de', 'es').
  final String language;

  /// 1-based level number this lesson belongs to.
  final int level;

  /// Stable unit key used to persist progress (e.g. 'basics', 'body').
  final String unitKey;

  /// Human-readable unit name shown in the AppBar (e.g. 'Body', 'Basics').
  final String unitName;

  /// 0-based lesson index within the unit.
  final int lessonIndex;

  /// The words to study in this lesson, ordered by frequency rank ascending.
  final List<PathWord> words;
}
