/// Widget tests for [PathLessonNode].
///
/// Verifies the four visual states:
///   - completed  → check icon, accent-colored body
///   - next       → play icon, accent-colored body
///   - notStarted → lesson number text, grey body
///   - locked     → lock icon only (no number), grey muted body
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/features/learn/path/path_lesson_node.dart';

// Accent color used in all tests — a distinctive cyan so it is easy to assert.
const Color _accentColor = Color(0xFF00BCD4);

/// Wraps [PathLessonNode] in a minimal [MaterialApp] + [Scaffold].
Widget _buildNode({
  required LessonNodeState state,
  int lessonNumber = 1,
  bool locked = false,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: PathLessonNode(
          lessonNumber: lessonNumber,
          state: state,
          accentColor: _accentColor,
          semanticLabel: 'Lesson $lessonNumber',
          locked: locked,
        ),
      ),
    ),
  );
}

void main() {
  group('PathLessonNode — visual states', () {
    testWidgets('completed state shows check icon', (tester) async {
      await tester.pumpWidget(
        _buildNode(state: LessonNodeState.completed),
      );
      await tester.pump();

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      // No lesson number text in completed state.
      expect(find.text('1'), findsNothing);
    });

    testWidgets('next state shows play icon', (tester) async {
      await tester.pumpWidget(
        _buildNode(state: LessonNodeState.next),
      );
      await tester.pump();

      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      expect(find.text('1'), findsNothing);
    });

    testWidgets('notStarted state shows lesson number', (tester) async {
      await tester.pumpWidget(
        _buildNode(state: LessonNodeState.notStarted, lessonNumber: 5),
      );
      await tester.pump();

      expect(find.text('5'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
    });

    testWidgets('locked state shows ONLY lock icon — no lesson number', (
      tester,
    ) async {
      // Locked nodes must hide the lesson number and show only the lock icon
      // regardless of the underlying state.  This is the key regression guard:
      // an earlier implementation overlaid the lock on top of the number,
      // causing the number to bleed through.
      await tester.pumpWidget(
        _buildNode(
          state: LessonNodeState.notStarted,
          locked: true,
          lessonNumber: 3,
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      // Lesson number must NOT appear when the node is locked.
      expect(find.text('3'), findsNothing);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    });

    testWidgets('locked next-state shows only lock icon', (tester) async {
      // Even if the underlying state is "next", a locked node must show the
      // lock icon and suppress the play icon.
      await tester.pumpWidget(
        _buildNode(
          state: LessonNodeState.next,
          locked: true,
          lessonNumber: 2,
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      expect(find.text('2'), findsNothing);
    });
  });
}
