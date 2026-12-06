/// Performance tests for SqliteLemmaRepository against the 150 000-row pack.
///
/// Skipped automatically when pack_en_perf.db is absent (it is gitignored;
/// run `python app/tool/generate_synthetic.py` to create it).  When the pack
/// is present, each test prints the measured wall-clock time and asserts it
/// is under 100 ms (the user-visible latency target from docs/HANDOFF_app.md).
///
/// **Tag: performance** — these tests measure real wall-clock latency and can
/// fail under heavy system load even when the production path is fast enough.
/// Exclude from the normal run with:
///   flutter test --exclude-tags performance
/// Run in isolation (quiet machine, no background tasks) with:
///   flutter test test/performance_test.dart
///
/// Architecture position: test layer — not part of the production build.
@Tags(['performance'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/repositories/sqlite_lemma_repository.dart';

void main() {
  /// Path relative to the app/ working directory (where `flutter test` runs).
  final String dbPath = p.join('assets', 'db', 'pack_en_perf.db');

  /// True when the perf pack has been generated locally.
  final bool packExists = File(dbPath).existsSync();

  /// Human-readable skip reason for all three tests.
  const String skipReason =
      'pack_en_perf.db not found — '
      'run: python app/tool/generate_synthetic.py';

  // Open the pack once for all perf tests (opening per-test would skew timings).
  Database? db;
  SqliteLemmaRepository? repo;

  setUpAll(() {
    if (!packExists) return;
    db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
    repo = SqliteLemmaRepository(db!);
  });

  tearDownAll(() {
    db?.close();
  });

  // ── Perf tests ────────────────────────────────────────────────────────────────

  group('SqliteLemmaRepository perf — 150 000-row pack', () {
    test(
      'first page (50 headwords) is under 100 ms',
      skip: packExists ? false : skipReason,
      () async {
        // Cold first-page load: no afterKey, no coreOnly filter.
        final Stopwatch sw = Stopwatch()..start();
        final result = await repo!.listHeadwords(
          coreOnly: false,
          afterKey: null,
          limit: 50,
        );
        sw.stop();
        final int ms = sw.elapsedMilliseconds;

        // ignore: avoid_print
        print('[perf] first page: $ms ms  (${result.length} headwords)');

        expect(result, hasLength(50));
        expect(
          ms,
          lessThan(100),
          reason: 'first page took $ms ms, target < 100 ms',
        );
      },
    );

    test(
      'letter-jump to "m" (keyset afterKey) is under 100 ms',
      skip: packExists ? false : skipReason,
      () async {
        // Simulate jumping to the 'm' section by using an afterKey that sorts
        // just before all words beginning with 'm'.  'lzzzzzzz' is safe because
        // the first character 'l' (ASCII 108) < 'm' (ASCII 109), so every
        // 'm...' text_sort value is strictly greater than 'lzzzzzzz'.
        final Stopwatch sw = Stopwatch()..start();
        final result = await repo!.listHeadwords(
          coreOnly: false,
          afterKey: 'lzzzzzzz',
          limit: 50,
        );
        sw.stop();
        final int ms = sw.elapsedMilliseconds;

        // ignore: avoid_print
        print('[perf] letter jump (→ m): $ms ms  (${result.length} headwords)');

        expect(result, isNotEmpty);
        expect(
          ms,
          lessThan(100),
          reason: 'letter jump took $ms ms, target < 100 ms',
        );
      },
    );

    test(
      'FTS5 search "ba" is under 100 ms',
      skip: packExists ? false : skipReason,
      () async {
        final Stopwatch sw = Stopwatch()..start();
        final result = await repo!.searchHeadwords(
          query: 'ba',
          coreOnly: false,
          limit: 20,
        );
        sw.stop();
        final int ms = sw.elapsedMilliseconds;

        // ignore: avoid_print
        print('[perf] search "ba": $ms ms  (${result.length} headwords)');

        expect(result, isNotEmpty);
        expect(
          ms,
          lessThan(100),
          reason: 'search "ba" took $ms ms, target < 100 ms',
        );
      },
    );
  });
}
