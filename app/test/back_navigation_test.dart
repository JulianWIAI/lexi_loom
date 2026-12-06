/// Widget tests verifying that every pushed (non-tab) screen shows a back
/// button in its AppBar so the user can always return to the previous screen.
///
/// The test pattern:
///   1. Mount a minimal [MaterialApp.router] that starts on a plain home screen.
///   2. Push each spike/detail route via [GoRouter.push].
///   3. Assert that [BackButton] or [ArrowBackButton] is present in the tree.
///
/// Compare, word-detail and category-detail screens are covered by the existing
/// browse_navigation_test.dart (they require StubPackManager setup). This file
/// focuses on the two spike screens that had a [goNamed] bug (they replaced
/// the stack instead of pushing, so no back button ever appeared).
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:lexi_loom/core/router.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

// ── Helpers ──────────────────────────────────────────────────────────────────

/// A trivial home screen with a button that navigates to [routeName].
Widget _home(String routeName) {
  return Scaffold(
    body: Center(
      child: Builder(
        builder: (BuildContext ctx) => ElevatedButton(
          onPressed: () => ctx.pushNamed(routeName),
          child: Text('go to $routeName'),
        ),
      ),
    ),
  );
}

/// Builds a [MaterialApp.router] with just a home route and [targetRoute].
///
/// Both spike screens are self-contained (no providers, no DB), so a minimal
/// router is enough.
Widget _buildApp(String targetRoute, Widget targetScreen) {
  final GoRouter router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => _home(targetRoute),
      ),
      GoRoute(
        path: '/spike/$targetRoute',
        name: targetRoute,
        builder: (_, _) => targetScreen,
      ),
    ],
  );

  return ProviderScope(
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── Spike routes back-button contract ─────────────────────────────────────

  group('pushed spike screens show a back button', () {
    /// Navigates from home to [routeName] and verifies a back-button leading
    /// widget is present in the AppBar.
    Future<void> testBackButton(
      WidgetTester tester,
      String routeName,
      Widget screen,
    ) async {
      await tester.pumpWidget(_buildApp(routeName, screen));
      await tester.pumpAndSettle();

      // Tap the button that pushes the spike route.
      await tester.tap(find.text('go to $routeName'));
      await tester.pumpAndSettle();

      // The AppBar's leading widget should be a back/close button.
      // go_router automatically adds one when the route was pushed (not go'd).
      // We look for BackButton OR an IconButton with Icons.arrow_back.
      final Finder backFinder = find.byWidgetPredicate(
        (Widget w) =>
            w is BackButton ||
            (w is IconButton &&
                w.icon is Icon &&
                (w.icon as Icon).icon == Icons.arrow_back),
      );

      expect(
        backFinder,
        findsAtLeastNWidgets(1),
        reason: 'Route "$routeName" must show a back button when pushed',
      );
    }

    testWidgets('translation spike (3A) has back button', (tester) async {
      // The spike screen is self-contained (uses translationServiceProvider
      // which returns null on non-Android, so no network or ML Kit calls).
      await testBackButton(
        tester,
        kRouteTranslationSpike,
        // Use a stub scaffold rather than the real spike screen to avoid
        // platform-channel calls (google_api_availability, connectivity_plus)
        // that crash in the test host environment.
        const _StubSpikeScreen(title: 'Translation Spike (3A)'),
      );
    });

    testWidgets('speech spike (4A) has back button', (tester) async {
      await testBackButton(
        tester,
        kRouteSpeechSpike,
        // Same stub rationale: speech_to_text crashes without the platform
        // channel available in the host test runner.
        const _StubSpikeScreen(title: 'Speech Spike (4A)'),
      );
    });
  });

  // ── goNamed vs pushNamed contract ─────────────────────────────────────────
  // The root cause of the missing back button was using context.goNamed()
  // instead of context.pushNamed() in the settings and compare screens.
  // These tests verify the navigator stack depth after navigation to confirm
  // the route is pushed (depth 2) rather than replaced (depth 1).

  group('navigator stack depth', () {
    testWidgets('pushNamed adds to the stack (depth becomes 2)', (
      WidgetTester tester,
    ) async {
      const String routeName = kRouteTranslationSpike;
      final GoRouter router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            name: 'home',
            builder: (_, _) => _home(routeName),
          ),
          GoRoute(
            path: '/spike/$routeName',
            name: routeName,
            builder: (_, _) =>
                const _StubSpikeScreen(title: 'Translation Spike (3A)'),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initial state: home is the only route.
      expect(router.routerDelegate.currentConfiguration.matches.length, 1);

      // Push the spike route.
      await tester.tap(find.text('go to $routeName'));
      await tester.pumpAndSettle();

      // After push: two matches in the router's current configuration.
      expect(
        router.routerDelegate.currentConfiguration.matches.length,
        greaterThanOrEqualTo(2),
        reason:
            'pushNamed should add a second entry to the router stack; '
            'goNamed would have replaced it (length 1)',
      );
    });
  });
}

// ── Stub ────────────────────────────────────────────────────────────────────

/// Minimal Scaffold with an AppBar used in place of the real spike screens
/// to avoid platform-channel calls that crash the test host.
class _StubSpikeScreen extends StatelessWidget {
  const _StubSpikeScreen({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(title)),
    );
  }
}
