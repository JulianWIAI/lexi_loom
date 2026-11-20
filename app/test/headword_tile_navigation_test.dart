/// Widget test for the double-navigation guard in [HeadwordTile].
///
/// Verifies that rapidly tapping a [HeadwordTile] 10 times results in exactly
/// one navigation push, with no exception. The guard is implemented via
/// [ModalRoute.isCurrent]: once a route is pushed above the tile's route,
/// subsequent taps are ignored.
///
/// Architecture position: test layer — exercises features/browse/headword_tile.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/features/browse/headword_tile.dart';

void main() {
  group('HeadwordTile navigation guard', () {
    testWidgets('10 rapid taps push exactly one screen, no exception', (
      tester,
    ) async {
      int callCount = 0;

      // Build a MaterialApp with a navigator so ModalRoute.of(context) works.
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: HeadwordTile(
                headword: Headword(
                  text: 'hand',
                  textSort: 'hand',
                  isCore: true,
                  posList: const ['noun'],
                ),
                onTap: () {
                  callCount++;
                  // Simulate a push (the same thing BrowseScreen does via
                  // go_router). After this, ModalRoute.isCurrent is false for
                  // the route below, so the guard blocks further taps.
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

      // Tap 10 times, pumping one frame between each tap so the navigator can
      // update isCurrent after the first push.
      for (int i = 0; i < 10; i++) {
        await tester.tap(find.byType(ListTile));
        await tester.pump();
      }

      // Exactly one push must have happened — the guard blocked the rest.
      expect(callCount, 1);
    });

    testWidgets('single tap navigates normally', (tester) async {
      int callCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: HeadwordTile(
                headword: Headword(
                  text: 'eye',
                  textSort: 'eye',
                  isCore: true,
                  posList: const ['noun'],
                ),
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

      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();

      expect(callCount, 1);
    });
  });
}
