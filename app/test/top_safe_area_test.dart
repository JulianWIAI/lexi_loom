/// Verifies that sub-screens keep their back button and title below the
/// system status-bar inset, both inside the navigation shell and as full-screen
/// root routes, and that the back button stays tappable.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:lexi_loom/core/app_media_query.dart';
import 'package:lexi_loom/core/app_shell.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

const double _kTopInset = 40;

Page<void> _page(Widget child) => MaterialPage<void>(child: child);

Widget _subScreen(String title) => Scaffold(
  appBar: AppBar(title: Text(title)),
  body: const SizedBox.expand(),
);

Future<GoRouter> _pumpApp(WidgetTester tester) async {
  final GoRouter router = GoRouter(
    initialLocation: '/browse',
    routes: [
      GoRoute(
        path: '/root-detail',
        pageBuilder: (c, s) => _page(_subScreen('Root detail')),
      ),
      ShellRoute(
        builder: (c, s, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/browse',
            pageBuilder: (c, s) => _page(_subScreen('Browse')),
          ),
          GoRoute(
            path: '/categories',
            pageBuilder: (c, s) => _page(_subScreen('Shell detail')),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // Simulates a phone with a 40 dp status bar / cutout.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: _kTopInset),
            viewPadding: const EdgeInsets.only(top: _kTopInset),
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void _expectClearOfStatusBar(WidgetTester tester, String title) {
  expect(
    tester.getTopLeft(find.text(title)).dy,
    greaterThanOrEqualTo(_kTopInset),
  );
  final Finder back = find.byType(BackButton);
  expect(back, findsOneWidget);
  final Rect rect = tester.getRect(
    find.descendant(of: back, matching: find.byType(IconButton)),
  );
  expect(rect.top, greaterThanOrEqualTo(_kTopInset));
  expect(rect.width, greaterThanOrEqualTo(48));
  expect(rect.height, greaterThanOrEqualTo(48));
}

void main() {
  testWidgets('AppMediaQuery follows later inset changes and keeps font scale', (
    tester,
  ) async {
    double? top;
    double? scale;
    await tester.pumpWidget(
      AppMediaQuery(
        fontScale: 1.4,
        child: Builder(
          builder: (context) {
            top = MediaQuery.paddingOf(context).top;
            scale = MediaQuery.textScalerOf(context).scale(10);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(top, 0);
    expect(scale, closeTo(14, 0.001));

    // The status-bar inset arrives after the first frame.
    tester.view.padding = const FakeViewPadding(top: 40);
    tester.view.viewPadding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pump();
    expect(top, 40 / tester.view.devicePixelRatio);
    expect(scale, closeTo(14, 0.001));
  });

  testWidgets('root-route detail screen clears the status bar', (tester) async {
    final GoRouter router = await _pumpApp(tester);
    router.push('/root-detail');
    await tester.pumpAndSettle();
    _expectClearOfStatusBar(tester, 'Root detail');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Browse'), findsWidgets);
    expect(find.text('Root detail'), findsNothing);
  });

  testWidgets('shell-hosted sub-screen clears the status bar', (tester) async {
    final GoRouter router = await _pumpApp(tester);
    router.push('/categories');
    await tester.pumpAndSettle();
    _expectClearOfStatusBar(tester, 'Shell detail');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Shell detail'), findsNothing);
  });
}
