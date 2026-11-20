/// Widget tests for the shared [ErrorView] and [EmptyView] widgets.
///
/// Verifies that the correct text, icon and action widgets are rendered for
/// common usage patterns across the app.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/empty_view.dart';
import 'package:lexi_loom/core/error_view.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('EmptyView', () {
    testWidgets('renders message', (tester) async {
      await tester.pumpWidget(_wrap(const EmptyView(message: 'Nothing here')));
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('renders icon when provided', (tester) async {
      await tester.pumpWidget(
        _wrap(const EmptyView(message: 'x', icon: Icons.search_off)),
      );
      expect(find.byIcon(Icons.search_off), findsOneWidget);
    });

    testWidgets('omits icon when not provided', (tester) async {
      await tester.pumpWidget(_wrap(const EmptyView(message: 'x')));
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('renders hint text when provided', (tester) async {
      await tester.pumpWidget(
        _wrap(const EmptyView(message: 'x', hint: 'Try something else')),
      );
      expect(find.text('Try something else'), findsOneWidget);
    });
  });

  group('ErrorView', () {
    testWidgets('renders message', (tester) async {
      await tester.pumpWidget(_wrap(const ErrorView(message: 'Oops')));
      expect(find.text('Oops'), findsOneWidget);
    });

    testWidgets('renders error icon', (tester) async {
      await tester.pumpWidget(_wrap(const ErrorView(message: 'x')));
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('renders detail text when provided', (tester) async {
      await tester.pumpWidget(
        _wrap(const ErrorView(message: 'x', detail: 'Stack trace here')),
      );
      expect(find.text('Stack trace here'), findsOneWidget);
    });

    testWidgets('renders Retry button when onRetry provided', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        _wrap(ErrorView(message: 'x', onRetry: () => tapped = true)),
      );
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(tapped, isTrue);
    });

    testWidgets('renders custom action when provided', (tester) async {
      await tester.pumpWidget(
        _wrap(
          ErrorView(
            message: 'x',
            action: ElevatedButton(
              onPressed: () {},
              child: const Text('Go back'),
            ),
          ),
        ),
      );
      expect(find.text('Go back'), findsOneWidget);
      // onRetry-generated Retry button must NOT appear when action is set.
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('no action button when neither onRetry nor action is set', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const ErrorView(message: 'x')));
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
    });
  });
}
