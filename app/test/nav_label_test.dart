/// Widget tests verifying that navigation bar labels never overflow at default
/// and 1.3× font scales on a narrow 360 dp phone, and that all four tab labels
/// plus the Dictionary SegmentedButton segments are present.
///
/// Background: the shell has 4 top-level tabs (Dictionary, Translate, Learn,
/// Settings).  Dictionary uses a SegmentedButton (Explore / A-Z / History) for
/// sub-navigation.  Categories is accessible from the Explore shelf.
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

bool _hasOverflow(WidgetTester tester) {
  final Object? ex = tester.takeException();
  return ex != null;
}

/// Builds [AppShell] with a minimal router landing on /explore.
Widget _buildShell({
  required double screenWidth,
  required double textScale,
  double topInset = 0,
}) {
  final GoRouter router = GoRouter(
    initialLocation: '/explore',
    routes: [
      ShellRoute(
        builder: (_, _, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/explore',
            name: kRouteExplore,
            builder: (_, _) => const SizedBox.shrink(),
          ),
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
            path: '/learn',
            name: kRouteLearn,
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
        padding: EdgeInsets.only(top: topInset),
        viewPadding: EdgeInsets.only(top: topInset),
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
    const double phone = 360;

    testWidgets('no overflow at 1.0× font scale on 360 dp screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildShell(screenWidth: phone, textScale: 1.0));
      await tester.pumpAndSettle();

      // The four top-level tab labels must be present.
      expect(find.text('Dictionary'), findsOneWidget);
      expect(find.text('Translate'), findsOneWidget);
      expect(find.text('Learn'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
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

      expect(find.text('Dictionary'), findsOneWidget);
      expect(find.text('Learn'), findsOneWidget);
      expect(_hasOverflow(tester), isFalse);
    });

    testWidgets('all four tab labels are present and unique', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_buildShell(screenWidth: phone, textScale: 1.0));
      await tester.pumpAndSettle();

      for (final String label in [
        'Dictionary',
        'Translate',
        'Learn',
        'Settings',
      ]) {
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'expected exactly one "$label" tab label',
        );
      }
    });

    testWidgets(
      'Dictionary tab shows SegmentedButton with Explore, A-Z, History',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _buildShell(screenWidth: phone, textScale: 1.0),
        );
        await tester.pumpAndSettle();

        // The segmented bar is visible on the Dictionary tab (default: /explore).
        expect(find.text('Explore'), findsOneWidget);
        expect(find.text('A-Z'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
      },
    );

    testWidgets('segmented bar reserves a non-zero system status-bar inset', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _buildShell(screenWidth: phone, textScale: 1.0, topInset: 32),
      );
      await tester.pumpAndSettle();

      final Rect segmentedRect = tester.getRect(find.text('Explore'));
      expect(
        segmentedRect.top,
        greaterThanOrEqualTo(32),
        reason: 'Dictionary controls must not overlap the status bar',
      );
      expect(_hasOverflow(tester), isFalse);
    });
  });
}
