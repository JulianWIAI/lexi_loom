// Smoke test for the root application widget.
//
// Verifies that [LexiLoomApp] builds without errors and renders its
// placeholder title text. Full widget tests for Browse, Word detail and
// Settings screens will be added in Phase 1 against fixture packs.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/app.dart';
import 'package:lexi_loom/core/constants.dart';

void main() {
  testWidgets('LexiLoomApp renders placeholder screen', (WidgetTester tester) async {
    // Wrap in ProviderScope as required by any Riverpod-aware widget tree.
    await tester.pumpWidget(
      const ProviderScope(child: LexiLoomApp()),
    );

    // The placeholder screen shows the app name constant.
    expect(find.text(kAppName), findsOneWidget);
  });
}
