/// Widget tests verifying that BrowseScreen and WordDetailScreen have no
/// layout overflow at 1.6× font scale.
///
/// Each test wraps the target widget in a [MediaQuery] with
/// [TextScaler.linear(1.6)] and pumps until the initial data load completes.
/// Flutter's widget-test binding converts [RenderFlex] overflow errors into
/// test failures via [FlutterError.onError], so an overflow will cause the
/// test to fail without any explicit assertion.
///
/// Provider overrides:
///   - [packManagerProvider] is replaced by [StubPackManagerNotifier], which
///     returns a [PackManager.forTest] backed by in-memory fixture databases.
///   - [settingsServiceProvider] is satisfied by the standard
///     [SettingsService.create] path using a mock [SharedPreferences] store.
///
/// Architecture position: test layer — not part of the production build.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/features/browse/browse_screen.dart';
import 'package:lexi_loom/features/browse/headword_tile.dart';
import 'package:lexi_loom/features/settings/settings_screen.dart';
import 'package:lexi_loom/features/word_detail/word_detail_args.dart';
import 'package:lexi_loom/features/word_detail/word_detail_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/fake_user_repositories.dart';
import 'fixtures/stub_pack_manager.dart';

// ── Helper ────────────────────────────────────────────────────────────────────

/// Wraps [child] in a [MaterialApp] with English localizations and a 1.6×
/// [TextScaler] applied via [MediaQuery].
///
/// Uses [Builder] so the [MediaQuery] override starts from the real view size
/// provided by [MaterialApp], rather than [const MediaQueryData()] which has
/// [Size.zero].  Widgets that read [MediaQuery.sizeOf] therefore see the
/// correct logical-pixel dimensions of the test view.
Widget _at16x(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(1.6)),
        child: child,
      ),
    ),
  );
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // Open fresh fixture databases before each test; close them after.
  late Database baseDb;
  late Database packEn;
  late Database packDe;
  late Database packEs;
  late PackManager pm;

  setUp(() {
    // Provide an empty in-memory SharedPreferences so SettingsService.create()
    // works and returns all default values (dict=en, targets=[de,es], etc.).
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
    // Close in the same order as the word-detail repo queries them.
    packEs.close();
    packDe.close();
    packEn.close();
    baseDb.close();
  });

  // ── BrowseScreen ─────────────────────────────────────────────────────────────

  group('BrowseScreen at 1.6× font scale', () {
    testWidgets('renders without overflow after initial page load', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(const BrowseScreen()),
        ),
      );

      // pumpAndSettle drains the post-frame callback, the async listHeadwords
      // call, and the subsequent letterIndex call.  Each setState triggers
      // another frame; pumpAndSettle keeps going until the tree is stable.
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // No RenderFlex overflow should have been reported.
      expect(tester.takeException(), isNull);

      // After loading the fixture 'en' pack, at least one HeadwordTile should
      // be visible (the fixture contains >10 English headwords).
      expect(find.byType(HeadwordTile), findsWidgets);
    });

    testWidgets('search field renders without overflow at 1.6×', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(const BrowseScreen()),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Type a query to switch to the search results list.
      await tester.enterText(find.byType(TextField), 'ba');
      await tester.pump(const Duration(milliseconds: 200)); // debounce
      await tester.pumpAndSettle(const Duration(seconds: 3));

      expect(tester.takeException(), isNull);
    });
  });

  // ── WordDetailScreen ──────────────────────────────────────────────────────────

  group('WordDetailScreen at 1.6× font scale', () {
    testWidgets('renders "bank" (noun + verb) without overflow', (
      tester,
    ) async {
      const WordDetailArgs args = WordDetailArgs(text: 'bank', dictLang: 'en');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(WordDetailScreen(args: args)),
        ),
      );

      // FutureProvider resolution requires a few pump cycles.
      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);

      // The AppBar title and body should both display the headword.
      expect(find.text('bank'), findsWidgets);
    });

    testWidgets('renders a word with no-translation sense without overflow', (
      tester,
    ) async {
      // 'quaint' has concept 50 which has no de/es translation in the fixture.
      const WordDetailArgs args = WordDetailArgs(
        text: 'quaint',
        dictLang: 'en',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(WordDetailScreen(args: args)),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);
      expect(find.text('quaint'), findsWidgets);
    });

    testWidgets('scrolls to bottom without overflow', (tester) async {
      const WordDetailArgs args = WordDetailArgs(text: 'bank', dictLang: 'en');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(WordDetailScreen(args: args)),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // The first SingleChildScrollView is the main body scroll; the second is
      // the sense-chip bar which only scrolls horizontally.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -5000),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  // ── SettingsScreen ────────────────────────────────────────────────────────────

  group('SettingsScreen at 1.6× font scale on 360×640 screen', () {
    testWidgets('scrolls to bottom without overflow', (tester) async {
      // Simulate a narrow phone (360 dp logical pixels wide).
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
          ],
          child: _at16x(const SettingsScreen()),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Drag the settings list all the way to the bottom so every tile is laid out.
      await tester.drag(find.byType(ListView).first, const Offset(0, -5000));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // The settings list is long enough at 1.6× that a -5000 drag fully
      // scrolls to the bottom; the absence of any RenderFlex exception above is
      // the actual test.  Items near the top (sliders) are virtualized at that
      // scroll position, so we do not assert on specific widget types here.
    });
  });

  // ── WordDetailScreen uninstalled pack filter ──────────────────────────────────

  group('WordDetailScreen uninstalled pack filter', () {
    testWidgets('no card rendered for uninstalled nl pack', (tester) async {
      // Override prefs so target languages include 'nl', which has no open pack.
      // SharedPreferences.setMockInitialValues replaces the in-memory store and
      // must be called before the ProviderScope is pumped.
      SharedPreferences.setMockInitialValues({
        'target_languages': '["de","es","nl"]',
      });

      const WordDetailArgs args = WordDetailArgs(text: 'bank', dictLang: 'en');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(WordDetailScreen(args: args)),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);

      // Installed packs (de, es) must each show their language label card.
      expect(find.text('DE'), findsWidgets);
      expect(find.text('ES'), findsWidgets);

      // The 'nl' pack is not installed — no NL card should appear.
      expect(find.text('NL'), findsNothing);
    });

    testWidgets('no card rendered for the dictionary language itself', (
      tester,
    ) async {
      // Target languages include 'en', which is also the dict language.
      // A card for 'en' must never appear on the word detail screen: showing
      // "No direct translation found" for the same language is misleading.
      SharedPreferences.setMockInitialValues({
        'target_languages': '["en","de","es"]',
      });

      const WordDetailArgs args = WordDetailArgs(text: 'bank', dictLang: 'en');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(WordDetailScreen(args: args)),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);

      // The 'en' pack is installed, but it is the dict language — no EN card.
      expect(find.text('EN'), findsNothing);

      // The other target languages (de, es) should still show their cards.
      expect(find.text('DE'), findsWidgets);
      expect(find.text('ES'), findsWidgets);
    });
  });

  // ── BrowseScreen scroll-to-bottom ─────────────────────────────────────────────

  group('BrowseScreen scroll-to-bottom at 1.6× font scale', () {
    testWidgets('scrolls to bottom without overflow', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: _at16x(const BrowseScreen()),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Drag the headword list to the bottom.
      await tester.drag(find.byType(ListView).first, const Offset(0, -5000));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  // ── BrowseScreen keyboard-open layout ─────────────────────────────────────────

  group('BrowseScreen at 360×640 with keyboard open', () {
    testWidgets(
      'search results list renders without overflow when keyboard is visible',
      (tester) async {
        // Android uses windowSoftInputMode=adjustResize (see AndroidManifest.xml):
        // the window shrinks when the keyboard appears. Simulate by reducing the
        // physical height by a typical keyboard height (300 dp).
        tester.view.physicalSize = const Size(360, 340); // 640 - 300 keyboard
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Wrap BrowseScreen in an outer Scaffold as AppShell does in production.
        // AppShell's narrow layout has a NavigationBar (~80 dp) at the bottom;
        // that leaves ~260 dp for BrowseScreen to work with.
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              packManagerProvider.overrideWith(
                () => StubPackManagerNotifier(pm),
              ),
              ...fakeUserRepoOverrides(),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              // Apply 1.6x font scale as in the other font-scale tests.
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.6)),
                child: child!,
              ),
              home: Scaffold(
                body: const BrowseScreen(),
                bottomNavigationBar: NavigationBar(
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.abc),
                      label: 'Browse',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.settings),
                      label: 'Settings',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Type a query to trigger the search results path.
        await tester.enterText(find.byType(TextField), 'bank');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle(const Duration(seconds: 3));

        // No RenderFlex overflow should be reported.
        expect(tester.takeException(), isNull);
      },
    );
  });

  // ── BrowseScreen dark mode + 1.3× ─────────────────────────────────────────────

  group('BrowseScreen dark mode at 1.3× font scale', () {
    testWidgets('renders without overflow in dark theme', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            themeMode: ThemeMode.dark,
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: const BrowseScreen(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);
      expect(find.byType(HeadwordTile), findsWidgets);
    });
  });

  // ── WordDetailScreen dark mode + 1.3× ─────────────────────────────────────────

  group('WordDetailScreen dark mode at 1.3× font scale', () {
    testWidgets('renders "bank" without overflow in dark theme', (
      tester,
    ) async {
      const WordDetailArgs args = WordDetailArgs(text: 'bank', dictLang: 'en');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            themeMode: ThemeMode.dark,
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: WordDetailScreen(args: args),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);
      expect(find.text('bank'), findsWidgets);
    });
  });
}
