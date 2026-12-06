/// Repository for structured learning path lesson-completion records.
///
/// Wraps the [PathProgressEntries] Drift table.  One row per
/// (language, level, unitKey, lessonIndex) triple — upserted on lesson finish.
///
/// **Reading progress**: [watchCompletedLessons] returns a live stream so the
/// Learn tab UI rebuilds automatically when a lesson is completed.
///
/// **Writing progress**: [markLessonComplete] upserts a row with the current
/// timestamp and score.  [resetLanguage] removes all rows for a language and is
/// exposed in Settings.
///
/// Architecture position: data/repositories layer — created by
/// [pathProgressRepositoryProvider].
library;

import 'package:drift/drift.dart';

import '../user_database.dart';

/// Identifies one lesson in the path uniquely.
class LessonKey {
  /// Creates a lesson key.
  const LessonKey({
    required this.language,
    required this.level,
    required this.unitKey,
    required this.lessonIndex,
  });

  /// BCP-47 language code.
  final String language;

  /// 1-based level number.
  final int level;

  /// Stable unit key (e.g. 'basics', 'body', 'everyday').
  final String unitKey;

  /// 0-based lesson index within the unit.
  final int lessonIndex;

  @override
  bool operator ==(Object other) =>
      other is LessonKey &&
      other.language == language &&
      other.level == level &&
      other.unitKey == unitKey &&
      other.lessonIndex == lessonIndex;

  @override
  int get hashCode =>
      Object.hash(language, level, unitKey, lessonIndex);
}

/// Repository for path lesson progress, backed by [UserDatabase].
class PathProgressRepository {
  /// Creates the repository.
  PathProgressRepository(this._db);

  final UserDatabase _db;

  /// Live stream of [LessonKey]s that have been marked complete for
  /// [language].
  ///
  /// Emits a new set whenever a row is inserted or updated.  Watching this
  /// stream from the Learn tab UI causes lesson tiles to redraw immediately
  /// after a lesson is finished.
  Stream<Set<LessonKey>> watchCompletedLessons(String language) {
    return (_db.select(_db.pathProgressEntries)
          ..where(
            (t) =>
                t.language.equals(language) &
                t.completedAt.isNotNull(),
          ))
        .watch()
        .map(
          (rows) => rows
              .map(
                (r) => LessonKey(
                  language: r.language,
                  level: r.level,
                  unitKey: r.unitKey,
                  lessonIndex: r.lessonIndex,
                ),
              )
              .toSet(),
        );
  }

  /// Records that [lesson] was completed with [score] correct first-attempt
  /// answers out of the total lesson word count.
  ///
  /// Uses INSERT … ON CONFLICT(composite key) DO UPDATE semantics so
  /// re-completing a lesson updates the timestamp and score without violating
  /// the unique constraint on (language, level, unitKey, lessonIndex).
  Future<void> markLessonComplete({
    required LessonKey lesson,
    required int score,
  }) {
    final companion = PathProgressEntriesCompanion.insert(
      language: lesson.language,
      level: lesson.level,
      unitKey: lesson.unitKey,
      lessonIndex: lesson.lessonIndex,
      completedAt: Value(DateTime.now()),
      bestScore: Value(score),
    );
    return _db.into(_db.pathProgressEntries).insert(
      companion,
      onConflict: DoUpdate(
        (_) => companion,
        target: [
          _db.pathProgressEntries.language,
          _db.pathProgressEntries.level,
          _db.pathProgressEntries.unitKey,
          _db.pathProgressEntries.lessonIndex,
        ],
      ),
    );
  }

  /// Removes all progress rows for [language].
  ///
  /// Called from Settings ("Reset path progress for this language").
  Future<int> resetLanguage(String language) =>
      (_db.delete(_db.pathProgressEntries)
            ..where((t) => t.language.equals(language)))
          .go();
}
