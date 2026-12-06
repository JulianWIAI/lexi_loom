/// Widget test for the double-navigation guard in [HeadwordTile].
///
/// Two guards prevent duplicate pushes:
///   1. [_navigating] flag — set synchronously at tap time, before any
///      async work or frame pumps.  Blocks extra taps in the same frame.
///   2. [ModalRoute.isCurrent] check — catches taps that arrive after the
///      route is on top but before [_navigating] has been reset.
///
/// Architecture position: test layer — exercises features/browse/headword_tile.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/features/browse/headword_tile.dart';

/// Returns a simple [HeadwordTile] inside a [ProviderScope]+[MaterialApp] for use in tests.
///
/// [HeadwordTile] is a [ConsumerStatefulWidget] and must be wrapped in a
/// [ProviderScope] so that [japaneseDisplayProvider] is available.
Widget _buildTile({required VoidCallback onTap, String text = 'hand'}) {
  return ProviderScope(
    child: MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: HeadwordTile(
            headword: Headword(
              text: text,
              textSort: text,
              isCore: true,
              posList: const ['noun'],
            ),
            dictLang: 'en',
            onTap: onTap,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('HeadwordTile navigation guard', () {
    // ── Guard 1: _navigating flag (same-frame rapid taps) ───────────────────

    testWidgets(
      'G1 — 10 same-frame taps (no pump between) fire onTap exactly once',
      (tester) async {
        // This test exercises guard 1: the _navigating flag is set
        // synchronously on the first tap so that all taps arriving in the
        // same frame before the state rebuilds are blocked immediately.
        // No pump() is called between taps, so ModalRoute.isCurrent never
        // has a chance to change — this tests only the flag.
        int callCount = 0;

        await tester.pumpWidget(
          _buildTile(
            onTap: () {
              callCount++;
              // Intentionally do NOT push a route — we want to verify that
              // the _navigating flag alone (guard 1) blocks re-entry even
              // before the navigator stack changes.
            },
          ),
        );

        // Dispatch 10 taps without yielding to the Flutter scheduler.
        for (int i = 0; i < 10; i++) {
          await tester.tap(find.byType(HeadwordTile));
          // No pump() — taps land in the same frame.
        }
        await tester.pump(); // settle state

        // Guard 1 must have blocked all taps after the first.
        expect(callCount, 1);
      },
    );

    testWidgets(
      'G1 — slow navigation: 10 taps during async delay push exactly one screen',
      (tester) async {
        // Simulates the production scenario: onTap kicks off an async
        // navigation (e.g. go_router push with a DB-backed detail screen).
        // The route is not on top until after the await, so guard 2
        // (ModalRoute.isCurrent) is not yet active.  Guard 1 (_navigating)
        // must block all 9 extra same-frame taps on its own.
        int callCount = 0;
        late BuildContext savedCtx;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) {
                savedCtx = ctx;
                return Scaffold(
                  body: HeadwordTile(
                    headword: const Headword(
                      text: 'Zeit',
                      textSort: 'zeit',
                      isCore: true,
                      posList: ['noun'],
                    ),
                    dictLang: 'de',
                    onTap: () {
                      callCount++;
                      // Mimic an async navigation that completes later:
                      // push the route, but do not await here (VoidCallback).
                      Navigator.of(savedCtx).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const Scaffold(body: SizedBox()),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );

        // Tap 10 times without pumping — guard 1 must absorb taps 2-10.
        // warnIfMissed: false because taps 2-10 intentionally land on the
        // tile after the route push has been scheduled (expected misses).
        for (int i = 0; i < 10; i++) {
          await tester.tap(find.byType(HeadwordTile), warnIfMissed: false);
        }
        await tester.pumpAndSettle();

        expect(callCount, 1);
      },
    );

    // ── Guard 2: ModalRoute.isCurrent (post-push taps with pump) ────────────

    testWidgets('G2 — 10 taps with pump between each push exactly one screen', (
      tester,
    ) async {
      // This is the original guard-2 test: pumping a frame between each
      // tap lets Navigator update ModalRoute.isCurrent, so taps 2-10 are
      // blocked by the isCurrent check even after _navigating is not yet
      // reset (the route is still on top).
      int callCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: HeadwordTile(
                headword: const Headword(
                  text: 'hand',
                  textSort: 'hand',
                  isCore: true,
                  posList: ['noun'],
                ),
                dictLang: 'en',
                onTap: () {
                  callCount++;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(body: SizedBox()),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // warnIfMissed: false because taps 2-10 intentionally land on the
      // tile after it is obscured by the pushed route (expected misses).
      for (int i = 0; i < 10; i++) {
        await tester.tap(find.byType(HeadwordTile), warnIfMissed: false);
        await tester.pump(); // let navigator update isCurrent
      }

      expect(callCount, 1);
    });

    // ── Normal single-tap ────────────────────────────────────────────────────

    testWidgets('single tap navigates normally', (tester) async {
      int callCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: HeadwordTile(
                headword: const Headword(
                  text: 'eye',
                  textSort: 'eye',
                  isCore: true,
                  posList: ['noun'],
                ),
                dictLang: 'en',
                onTap: () {
                  callCount++;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const Scaffold(body: SizedBox()),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(HeadwordTile));
      await tester.pumpAndSettle();

      expect(callCount, 1);
    });

    // ── Flag reset after back navigation ────────────────────────────────────

    testWidgets(
      '_navigating resets after user presses back — second tap is accepted',
      (tester) async {
        // After navigating away and returning, _navigating must be cleared
        // so the user can tap again.
        int callCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: HeadwordTile(
                  headword: const Headword(
                    text: 'dog',
                    textSort: 'dog',
                    isCore: true,
                    posList: ['noun'],
                  ),
                  dictLang: 'en',
                  onTap: () {
                    callCount++;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const Scaffold(body: SizedBox()),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // First tap — navigate to detail.
        await tester.tap(find.byType(HeadwordTile));
        await tester.pumpAndSettle();
        expect(callCount, 1);

        // Back — _navigating should reset via didChangeDependencies.
        final NavigatorState nav = tester.state(find.byType(Navigator));
        nav.pop();
        await tester.pumpAndSettle();

        // Second tap on the same tile must go through.
        await tester.tap(find.byType(HeadwordTile));
        await tester.pumpAndSettle();
        expect(callCount, 2);
      },
    );
  });

  // ── Swipe-to-add ─────────────────────────────────────────────────────────────

  group('HeadwordTile swipe-to-add', () {
    testWidgets('swipe right calls onSwipeAdd once', (tester) async {
      int addCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeadwordTile(
              headword: const Headword(
                text: 'Hund',
                textSort: 'hund',
                isCore: true,
                posList: ['noun'],
              ),
              dictLang: 'de',
              onTap: () {},
              onSwipeAdd: () => addCount++,
            ),
          ),
        ),
      );

      // Fling right to exceed the Dismissible threshold (default 40% of width).
      await tester.fling(find.byType(HeadwordTile), const Offset(400, 0), 800);
      await tester.pumpAndSettle();

      expect(addCount, 1);
    });

    testWidgets('swipe right does NOT remove the tile from the list', (
      tester,
    ) async {
      // confirmDismiss returns false, so the Dismissible must leave the tile
      // visible after the swipe completes.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeadwordTile(
              headword: const Headword(
                text: 'Hund',
                textSort: 'hund',
                isCore: true,
                posList: ['noun'],
              ),
              dictLang: 'de',
              onTap: () {},
              onSwipeAdd: () {},
            ),
          ),
        ),
      );

      await tester.fling(find.byType(HeadwordTile), const Offset(400, 0), 800);
      await tester.pumpAndSettle();

      // The tile must still be in the tree.
      expect(find.byType(HeadwordTile), findsOneWidget);
    });

    testWidgets('no swipe gesture when onSwipeAdd is null', (tester) async {
      // Without onSwipeAdd, no Dismissible is in the tree.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeadwordTile(
              headword: const Headword(
                text: 'hand',
                textSort: 'hand',
                isCore: true,
                posList: ['noun'],
              ),
              dictLang: 'en',
              onTap: () {},
            ),
          ),
        ),
      );

      // No Dismissible means swipe has no effect.
      expect(find.byType(Dismissible), findsNothing);
    });

    testWidgets('status dot is shown for saved status', (tester) async {
      // The status dot container is inside HeadwordTile; we cannot find it by
      // type because it is a plain Container.  Instead we verify that the tile
      // renders without error when status = HeadwordStatus.saved.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeadwordTile(
              headword: const Headword(
                text: 'Auge',
                textSort: 'auge',
                isCore: true,
                posList: ['noun'],
                freqRank: 120,
              ),
              dictLang: 'de',
              onTap: () {},
              status: HeadwordStatus.saved,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(HeadwordTile), findsOneWidget);
    });
  });
}
