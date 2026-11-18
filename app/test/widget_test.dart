// Smoke test for the root application widget.
//
// Verifies that [PolyglotPocketApp] builds without errors and renders its
// placeholder title text. Full widget tests for Browse, Word detail and
// Settings screens will be added in Phase 1 against fixture packs.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:polyglot_pocket/app.dart';

void main() {
  testWidgets('PolyglotPocketApp renders placeholder screen', (WidgetTester tester) async {
    // Wrap in ProviderScope as required by any Riverpod-aware widget tree.
    await tester.pumpWidget(
      const ProviderScope(child: PolyglotPocketApp()),
    );

    // The placeholder screen shows the app name.
    expect(find.text('Polyglot Pocket'), findsOneWidget);
  });
}
