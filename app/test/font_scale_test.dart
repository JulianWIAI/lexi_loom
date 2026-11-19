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
///   - [packManagerProvider] is replaced by [_StubPackManagerNotifier], which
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
import 'package:lexi_loom/features/settings/settings_screen.dart';
import 'package:lexi_loom/features/word_detail/word_detail_args.dart';
import 'package:lexi_loom/features/word_detail/word_detail_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

import 'fixtures/db_builder.dart';

// ── Test-only stub ────────────────────────────────────────────────────────────

/// Async notifier that returns a pre-built [PackManager] without touching the
/// file system or asset bundle.  Used as an override for [packManagerProvider].
///
/// Must extend [PackManagerNotifier] (not the base [AsyncNotifier]) because
/// [packManagerProvider.overrideWith] requires the exact declared notifier type.
class _StubPackManagerNotifier extends PackManagerNotifier {
  _StubPackManagerNotifier(this._pm);

  final PackManager _pm;

  @override
  Future<PackManager> build() async => _pm;
}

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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
      expect(find.byType(ListTile), findsWidgets);
    });

    testWidgets('search field renders without overflow at 1.6×', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
          ],
          child: _at16x(const SettingsScreen()),
        ),
      );

      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Drag the settings list all the way to the bottom so every tile is laid out.
      await tester.drag(find.byType(ListView).first, const Offset(0, -5000));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // The font-size slider must be reachable after the scroll.
      expect(find.byType(Slider), findsOneWidget);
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
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
  });

  // ── BrowseScreen scroll-to-bottom ─────────────────────────────────────────────

  group('BrowseScreen scroll-to-bottom at 1.6× font scale', () {
    testWidgets('scrolls to bottom without overflow', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(
              () => _StubPackManagerNotifier(pm),
            ),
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
}
