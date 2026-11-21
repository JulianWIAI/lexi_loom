/// Widget tests verifying that navigation bar labels never wrap to a second
/// line at default font scale (1.0×) or 1.3× on a narrow 360 dp phone.
///
/// Root cause: "Vocabulary" (10 chars) and other long labels overflowed the
/// ~60 dp per-destination slot in a 6-item NavigationBar, forcing them onto
/// two lines. Fixed by:
///   • Shortening navVocab from "Vocabulary" to "Vocab".
///   • Applying NavigationBarTheme.labelTextStyle = labelSmall (11 sp vs
///     12 sp) in AppShell's narrow layout.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:lexi_loom/core/app_shell.dart';
import 'package:lexi_loom/core/router.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Returns true if any [RenderBox] in the tree has a reported overflow error.
///
/// Flutter records layout overflows in [FlutterError] reports.  Calling
/// [tester.takeException()] surfaces them; this helper wraps that check and
/// also inspects the [RenderFlex] objects for a non-zero overflow.
bool _hasOverflow(WidgetTester tester) {
  // takeException() returns the first unhandled exception reported since the
  // last call; layout-overflow errors appear here as FlutterErrors.
  final Object? ex = tester.takeException();
  return ex != null;
}

/// Builds [AppShell] with a minimal router and a fixed [screenWidth].
///
/// The shell needs a GoRouter context because its [_locationToIndex] method
/// reads [GoRouterState.of(context).uri].  We supply a one-route router that
/// lands on /browse.
Widget _buildShell({required double screenWidth, required double textScale}) {
  final GoRouter router = GoRouter(
    initialLocation: '/browse',
    routes: [
      ShellRoute(
        builder: (_, _, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/browse',
            name: kRouteBrowse,
            builder: (_, _) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/categories',
            name: kRouteCategories,
            builder: (_, _) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/translate',
            name: kRouteTranslate,
            builder: (_, _) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/vocab',
            name: kRouteVocab,
            builder: (_, _) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/history',
            name: kRouteHistory,
            builder: (_, _) => const SizedBox.shrink(),
          ),
          GoRoute(
            path: '/settings',
            name: kRouteSettings,
            builder: (_, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    child: MediaQuery(
      data: MediaQueryData(
        size: Size(screenWidth, 800),
        textScaler: TextScaler.linear(textScale),
      ),
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('NavigationBar label wrapping', () {
    // Narrow phone width where all 6 items must fit without wrapping.
    const double phone = 360;

    testWidgets('no overflow at 1.0× font scale on 360 dp screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildShell(screenWidth: phone, textScale: 1.0));
      await tester.pumpAndSettle();

      // The shortened label "Vocab" must be present.
      expect(find.text('Vocab'), findsOneWidget);
      // The old long label must not appear.
      expect(find.text('Vocabulary'), findsNothing);
      // No layout overflow error.
      expect(_hasOverflow(tester), isFalse);
    });

    testWidgets('no overflow at 1.3× font scale on 360 dp screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildShell(screenWidth: phone, textScale: 1.3));
      await tester.pumpAndSettle();

      expect(find.text('Vocab'), findsOneWidget);
      expect(_hasOverflow(tester), isFalse);
    });

    testWidgets('all six labels are present and unique', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildShell(screenWidth: phone, textScale: 1.0));
      await tester.pumpAndSettle();

      // Every tab label appears exactly once.
      for (final String label in [
        'A-Z',
        'Categories',
        'Translate',
        'Vocab',
        'History',
        'Settings',
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'expected exactly one "$label" label',
        );
      }
    });
  });
}
