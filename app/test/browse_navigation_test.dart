/// Widget tests for BrowseScreen navigation behaviour (bugs A1 and A2).
///
/// A1 — Back-button in word detail:
///   Verifies that tapping a [HeadwordTile] *pushes* the word detail screen
///   rather than replacing the navigation stack.  After the push, the AppBar
///   must show a [BackButton] and tapping it must return to browse with the
///   original search text intact.
///
/// A2 — Dictionary-language reactivity:
///   Verifies that changing [dictLanguageProvider] immediately refreshes the
///   headword list without requiring a tab switch.  The list must show the new
///   language's headwords and hide the old language's headwords.
///
/// Architecture position: test layer — not part of the production build.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/router.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/features/browse/browse_screen.dart';
import 'package:lexi_loom/features/browse/headword_tile.dart';
import 'package:lexi_loom/features/word_detail/word_detail_args.dart';
import 'package:lexi_loom/features/word_detail/word_detail_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/fake_user_repositories.dart';
import 'fixtures/stub_pack_manager.dart';

// ── Shared helper ─────────────────────────────────────────────────────────────

/// Minimal test router that starts at /browse and includes only the two routes
/// needed for the round-trip navigation tests.
///
/// Skips the splash flow so tests do not depend on async pack initialisation.
GoRouter _makeTestRouter() => GoRouter(
  initialLocation: '/browse',
  routes: [
    GoRoute(
      path: '/browse',
      name: kRouteBrowse,
      builder: (context, state) => const BrowseScreen(),
    ),
    GoRoute(
      path: '/word-detail',
      name: kRouteWordDetail,
      builder: (_, state) =>
          WordDetailScreen(args: state.extra! as WordDetailArgs),
    ),
  ],
);

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  late Database baseDb;
  late Database packEn;
  late Database packDe;
  late Database packEs;
  late PackManager pm;

  setUp(() {
    // Fresh SharedPreferences for each test: defaults are dict=en, targets=[de,es].
    SharedPreferences.setMockInitialValues({});
    baseDb = DbBuilder.buildFromFixture('base');
    packEn = DbBuilder.buildFromFixture('pack_en');
    packDe = DbBuilder.buildFromFixture('pack_de');
    packEs = DbBuilder.buildFromFixture('pack_es');
    pm = PackManager.forTest(
      baseDb: baseDb,
      packDbs: {'en': packEn, 'de': packDe, 'es': packEs},
      availableLanguages: const [],
    );
  });

  tearDown(() {
    packEs.close();
    packDe.close();
    packEn.close();
    baseDb.close();
  });

  // ── A1: Back button ─────────────────────────────────────────────────────────

  group('A1 — word detail back navigation', () {
    testWidgets('word detail has AppBar back arrow after tapping a tile', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: MaterialApp.router(
            routerConfig: _makeTestRouter(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );

      // Wait for the browse screen's initial data load.
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(HeadwordTile), findsWidgets);

      // Tap the first headword tile.
      await tester.tap(find.byType(HeadwordTile).first);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // The word detail AppBar must show a back button.  This fails before the
      // fix because context.goNamed() replaces the navigation stack rather than
      // pushing onto it, so Navigator.canPop() is false and no BackButton appears.
      expect(find.byType(BackButton), findsOneWidget);
    });

    testWidgets('tapping back button returns to browse screen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: MaterialApp.router(
            routerConfig: _makeTestRouter(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));
      await tester.tap(find.byType(HeadwordTile).first);
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Tap the back button to return.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // The search TextField is a unique landmark of the browse screen.
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets(
      'search text is preserved after navigating to word detail and back',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              packManagerProvider.overrideWith(
                () => StubPackManagerNotifier(pm),
              ),
            ],
            child: MaterialApp.router(
              routerConfig: _makeTestRouter(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );

        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Type a search query so the search results list is shown.
        await tester.enterText(find.byType(TextField), 'bank');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        // Tap the first search result to open word detail.
        await tester.tap(find.byType(HeadwordTile).first);
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Return to browse.
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        // The search query must still be in the TextField after the pop.
        // This works because push() preserves the BrowseScreen's widget state,
        // which holds the TextEditingController.
        final TextField tf = tester.widget(find.byType(TextField));
        expect(tf.controller?.text, 'bank');
      },
    );
  });

  // ── A2: Dictionary-language reactivity ─────────────────────────────────────

  group('A2 — dictionary language reactivity', () {
    testWidgets(
      'headword list refreshes immediately when dict language changes',
      (tester) async {
        // Use a ProviderContainer directly so the test can call notifier.set()
        // without going through the UI's language-picker bottom sheet.
        final container = ProviderContainer(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const BrowseScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Initial English list must contain 'bank' (a core English headword).
        expect(find.text('bank'), findsWidgets);

        // Change dict language to German.  This must trigger an immediate list
        // reload without any tab switch.  The fix adds a ref.listen on
        // dictLanguageProvider so the BrowseScreen reloads when it fires.
        await container.read(dictLanguageProvider.notifier).set('de');
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // 'Auge' (das Auge, eye.noun) is a core German headword (is_core=1 in
        // the fixture).  It is absent from the English fixture pack, so its
        // presence confirms the list was reloaded from the German pack.
        // This fails before the fix because the dictLanguageProvider change is
        // not watched: the existing ref.listen on lemmaRepositoryProvider(dictLang)
        // does not fire when the new lang's repo is already cached as non-null.
        expect(find.text('Auge'), findsWidgets);

        // The lowercase 'bank' (English headword) must have disappeared.
        // The German pack has 'Bank' (capital B) but not 'bank' (lowercase).
        expect(find.text('bank'), findsNothing);
      },
    );
  });
}
