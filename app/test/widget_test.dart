// Smoke test for the root application widget.
//
// Verifies that [LexiLoomApp] builds and pumps its initial frame without
// throwing. The splash screen shows a loading state while providers
// initialise, so we only assert the widget tree exists rather than looking
// for specific text. Full widget tests for Browse, Word detail and Settings
// screens are added in Phase 1 against fixture packs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/app.dart';

void main() {
  testWidgets('LexiLoomApp builds without throwing', (
    WidgetTester tester,
  ) async {
    // Wrap in ProviderScope as required by any Riverpod-aware widget tree.
    await tester.pumpWidget(const ProviderScope(child: LexiLoomApp()));

    // Pump one frame so the initial loading state renders.
    await tester.pump();

    // The root widget exists; splash is in its loading or error state.
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
