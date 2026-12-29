/// Tests for [PathProgressRepository].
///
/// Uses an in-memory Drift database so no file I/O is needed.  Verifies that
/// the v4 migration creates the table, and that watchCompletedLessons,
/// markLessonComplete and resetLanguage behave correctly.
///
/// Architecture position: test layer.
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/path_progress_repository.dart';
import 'package:lexi_loom/data/user_database.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Opens an isolated in-memory database, runs all migrations, and returns it.
UserDatabase _openDb() => UserDatabase.forTesting(NativeDatabase.memory());

/// A minimal [LessonKey] for the German language.
LessonKey _key({
  String language = 'de',
  int level = 1,
  String unitKey = 'body',
  int lessonIndex = 0,
}) => LessonKey(
  language: language,
  level: level,
  unitKey: unitKey,
  lessonIndex: lessonIndex,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('PathProgressRepository', () {
    late UserDatabase db;
    late PathProgressRepository repo;

    setUp(() {
      db = _openDb();
      repo = PathProgressRepository(db);
    });

    tearDown(() async => db.close());

    // ── migration ──────────────────────────────────────────────────────────

    test('migration creates path_progress_entries table', () async {
      // If the table was not created by the migration the query below would
      // throw.  An empty set proves the table exists.
      final Set<LessonKey> result = await repo
          .watchCompletedLessons('de')
          .first;
      expect(result, isEmpty);
    });

    // ── watchCompletedLessons ──────────────────────────────────────────────

    test('watchCompletedLessons emits empty set when no rows exist', () async {
      expect(await repo.watchCompletedLessons('de').first, isEmpty);
    });

    test('watchCompletedLessons emits the completed lesson after markLessonComplete', () async {
      final key = _key();
      await repo.markLessonComplete(lesson: key, score: 7);

      final Set<LessonKey> completed = await repo
          .watchCompletedLessons('de')
          .first;
      expect(completed, {key});
    });

    test(
      'watchCompletedLessons only returns lessons for the requested language',
      () async {
        final deKey = _key(language: 'de');
        final esKey = _key(language: 'es');
        await repo.markLessonComplete(lesson: deKey, score: 5);
        await repo.markLessonComplete(lesson: esKey, score: 8);

        final Set<LessonKey> de = await repo.watchCompletedLessons('de').first;
        final Set<LessonKey> es = await repo.watchCompletedLessons('es').first;

        expect(de, {deKey});
        expect(es, {esKey});
        expect(de, isNot(contains(esKey)));
      },
    );

    test('watchCompletedLessons emits multiple completed lessons', () async {
      final k1 = _key(lessonIndex: 0);
      final k2 = _key(lessonIndex: 1);
      final k3 = _key(unitKey: 'animals', lessonIndex: 0);
      await repo.markLessonComplete(lesson: k1, score: 10);
      await repo.markLessonComplete(lesson: k2, score: 6);
      await repo.markLessonComplete(lesson: k3, score: 4);

      final Set<LessonKey> completed = await repo
          .watchCompletedLessons('de')
          .first;
      expect(completed, {k1, k2, k3});
    });

    // ── markLessonComplete ─────────────────────────────────────────────────

    test(
      'markLessonComplete can be called twice (upsert updates score)',
      () async {
        final key = _key();
        await repo.markLessonComplete(lesson: key, score: 5);
        await repo.markLessonComplete(lesson: key, score: 9);

        // Still only one entry — the upsert replaced the first row.
        final Set<LessonKey> completed = await repo
            .watchCompletedLessons('de')
            .first;
        expect(completed.length, 1);
      },
    );

    // ── resetLanguage ──────────────────────────────────────────────────────

    test('resetLanguage removes all rows for the given language', () async {
      await repo.markLessonComplete(lesson: _key(language: 'de'), score: 7);
      await repo.markLessonComplete(lesson: _key(language: 'es'), score: 3);

      final int deleted = await repo.resetLanguage('de');
      expect(deleted, 1);

      final Set<LessonKey> de = await repo.watchCompletedLessons('de').first;
      final Set<LessonKey> es = await repo.watchCompletedLessons('es').first;
      expect(de, isEmpty);
      expect(es, isNotEmpty); // Spanish rows untouched.
    });

    test(
      'resetLanguage returns 0 when no rows exist for the language',
      () async {
        final int deleted = await repo.resetLanguage('fr');
        expect(deleted, 0);
      },
    );

    // ── LessonKey equality ─────────────────────────────────────────────────

    test('LessonKey equality and hashCode work correctly', () {
      final a = _key();
      final b = _key();
      final c = _key(lessonIndex: 1);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(c)));
    });
  });
}
