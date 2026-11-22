/// Golden tests for four key screens in both paper (light) and night-loom
/// (dark) themes.
///
/// Screens under test:
///   1. [BrowseScreen] — Dictionary A-Z tab
///   2. [LearnScreen] — Learn tab (empty lists, en dictionary)
///   3. [FlashcardWidget] — front face of a flashcard (shows question)
///   4. [SettingsScreen] — Settings tab
///
/// Each screen is rendered on a 390×844 logical-pixel canvas (iPhone 14 / common
/// Android mid-range) at the default text scale (1.0×).  Golden files land in
/// `test/goldens/` and are committed as part of the Design D1 round.
///
/// Run `flutter test --update-goldens test/golden_test.dart` to regenerate the
/// reference images after intentional visual changes.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/browse/browse_screen.dart';
import 'package:lexi_loom/features/browse/explore_screen.dart';
import 'package:lexi_loom/features/learn/learn_screen.dart';
import 'package:lexi_loom/features/practice/flashcard_widget.dart';
import 'package:lexi_loom/features/settings/settings_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/speech_model_manager.dart';
import 'package:lexi_loom/services/speech_model_manager_provider.dart';
import 'package:lexi_loom/services/speech_model_status.dart';
import 'package:lexi_loom/ui/theme/app_theme.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/fake_user_repositories.dart';
import 'fixtures/stub_pack_manager.dart';

// ── Stub speech model manager ─────────────────────────────────────────────────

/// [SpeechModelManagerNotifier] that skips the filesystem scan so tests
/// never hit the platform [path_provider] channel.
class _StubSpeechModelManager extends SpeechModelManagerNotifier {
  @override
  Map<String, SpeechModelStatus> build() {
    // Return every catalog language as notDownloaded with no async scan.
    return {
      for (final MapEntry<String, VoskModelInfo> e
          in kVoskModelCatalog.entries)
        e.key: SpeechModelStatus(
          stage: SpeechModelStage.notDownloaded,
          approxBytes: e.value.approxBytes,
          modelName: e.value.name,
        ),
    };
  }
}

// ── Channel stubs ─────────────────────────────────────────────────────────────

/// Registers a no-op handler for the [speech_to_text] platform channel so
/// [BrowseScreen._initPlatformStt] never throws [MissingPluginException].
///
/// Returns `false` from `initialize` (feature unavailable) rather than
/// throwing; this causes [_platformSttReady] to stay false, which is the
/// correct fallback state in tests.
void _stubSpeechToTextChannel() {
  const MethodChannel sttChannel =
      MethodChannel('plugin.csdcorp.com/speech_to_text');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(sttChannel, (MethodCall call) async {
    if (call.method == 'initialize') return false; // unavailable
    return null;
  });
}

// ── Canvas setup ──────────────────────────────────────────────────────────────

/// Logical size used for all golden renders — 390×844 dp (common mid-range).
const Size _kGoldenSize = Size(390, 844);

// ── Helper ────────────────────────────────────────────────────────────────────

/// Wraps [child] in a localised [MaterialApp] using [themeData], sized to
/// [_kGoldenSize] via [MediaQuery].
Widget _wrap(Widget child, ThemeData themeData) {
  return MaterialApp(
    theme: themeData,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    debugShowCheckedModeBanner: false,
    home: MediaQuery(
      data: const MediaQueryData(size: _kGoldenSize),
      child: child,
    ),
  );
}

/// Returns a minimal [VocabEntry] suitable for flashcard goldens.
VocabEntry _vocabEntry() => VocabEntry(
  id: 1,
  language: 'de',
  headwordText: 'Hand',
  lemmaId: 42,
  englishGloss: 'hand',
  senseLabel: 'Body',
  senseDefinition: 'body part at the end of the arm',
  categoryName: 'Body',
  addedAt: DateTime(2026, 1, 15),
  note: null,
  box: 0,
  streak: 0,
  dueAt: null,
  lastReviewedAt: null,
  masteredAt: null,
);

/// Configures [tester]'s view to [_kGoldenSize] at 1:1 pixel ratio and
/// registers teardowns to reset both values after the test.
void _setGoldenView(WidgetTester tester) {
  tester.view.physicalSize = _kGoldenSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  // ── Shared pack setup ─────────────────────────────────────────────────────

  late Database baseDb;
  late Database packEn;
  late Database packDe;
  late Database packEs;
  late PackManager pm;

  setUp(() {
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

  // ── ExploreScreen ─────────────────────────────────────────────────────────

  group('ExploreScreen golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            speechModelManagerProvider.overrideWith(
              () => _StubSpeechModelManager(),
            ),
            ...fakeUserRepoOverrides(),
          ],
          child: _wrap(const ExploreScreen(), AppTheme.light),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(ExploreScreen),
        matchesGoldenFile('goldens/explore_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            speechModelManagerProvider.overrideWith(
              () => _StubSpeechModelManager(),
            ),
            ...fakeUserRepoOverrides(),
          ],
          child: _wrap(const ExploreScreen(), AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(ExploreScreen),
        matchesGoldenFile('goldens/explore_dark.png'),
      );
    });
  });

  // ── BrowseScreen ──────────────────────────────────────────────────────────

  group('BrowseScreen golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      _stubSpeechToTextChannel();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            speechModelManagerProvider.overrideWith(
              () => _StubSpeechModelManager(),
            ),
            // ExploreHeader watches historyRepositoryProvider → userDatabaseProvider
            // → path_provider.  Inject fakes to avoid the platform channel.
            ...fakeUserRepoOverrides(),
          ],
          child: _wrap(const BrowseScreen(), AppTheme.light),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(BrowseScreen),
        matchesGoldenFile('goldens/browse_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      _stubSpeechToTextChannel();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            speechModelManagerProvider.overrideWith(
              () => _StubSpeechModelManager(),
            ),
            // ExploreHeader watches historyRepositoryProvider → userDatabaseProvider
            // → path_provider.  Inject fakes to avoid the platform channel.
            ...fakeUserRepoOverrides(),
          ],
          child: _wrap(const BrowseScreen(), AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(BrowseScreen),
        matchesGoldenFile('goldens/browse_dark.png'),
      );
    });
  });

  // ── LearnScreen ───────────────────────────────────────────────────────────

  group('LearnScreen golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
            ...fakeVocabListRepoOverrides(),
          ],
          child: _wrap(const LearnScreen(), AppTheme.light),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(LearnScreen),
        matchesGoldenFile('goldens/learn_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
            ...fakeUserRepoOverrides(),
            ...fakeVocabListRepoOverrides(),
          ],
          child: _wrap(const LearnScreen(), AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(LearnScreen),
        matchesGoldenFile('goldens/learn_dark.png'),
      );
    });
  });

  // ── FlashcardWidget ───────────────────────────────────────────────────────

  group('FlashcardWidget golden', () {
    testWidgets('light theme — front face (question)', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: FlashcardWidget(
              entry: _vocabEntry(),
              direction: kPracticeDirectionForeignFirst,
              flipped: false,
              onFlip: () {},
              onCorrect: () {},
              onWrong: () {},
            ),
          ),
          AppTheme.light,
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(FlashcardWidget),
        matchesGoldenFile('goldens/flashcard_light.png'),
      );
    });

    testWidgets('dark theme — front face (question)', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: FlashcardWidget(
              entry: _vocabEntry(),
              direction: kPracticeDirectionForeignFirst,
              flipped: false,
              onFlip: () {},
              onCorrect: () {},
              onWrong: () {},
            ),
          ),
          AppTheme.dark,
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(FlashcardWidget),
        matchesGoldenFile('goldens/flashcard_dark.png'),
      );
    });
  });

  // ── SettingsScreen ────────────────────────────────────────────────────────

  group('SettingsScreen golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
          ],
          child: _wrap(const SettingsScreen(), AppTheme.light),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(SettingsScreen),
        matchesGoldenFile('goldens/settings_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
          ],
          child: _wrap(const SettingsScreen(), AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));

      await expectLater(
        find.byType(SettingsScreen),
        matchesGoldenFile('goldens/settings_dark.png'),
      );
    });
  });
}
