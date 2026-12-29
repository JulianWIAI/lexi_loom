/// Golden tests for key screens in both paper (light) and night-loom
/// (dark) themes.
///
/// Screens under test:
///   1. [BrowseScreen] — Dictionary A-Z tab
///   2. [LearnScreen] — Learn tab (empty lists, en dictionary)
///   3. [FlashcardWidget] — front face of a flashcard (shows question)
///   4. [SettingsScreen] — Settings tab
///   5. [FlashcardWidget] — back face (answer) — added in D3 round
///   6. [KanaTrainerScreen] — session phase, choice mode — added in D3 round
///   7. [PathWindingView] — winding path — added in D3 round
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
import 'package:lexi_loom/data/models/kana_entry.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/browse/browse_screen.dart';
import 'package:lexi_loom/features/browse/explore_screen.dart';
import 'package:lexi_loom/features/learn/kana/kana_trainer_notifier.dart';
import 'package:lexi_loom/features/learn/kana/kana_trainer_screen.dart';
import 'package:lexi_loom/features/learn/kana/kana_trainer_state.dart';
import 'package:lexi_loom/features/learn/learn_screen.dart';
import 'package:lexi_loom/features/learn/path/learning_path.dart';
import 'package:lexi_loom/features/learn/path/path_lesson.dart';
import 'package:lexi_loom/features/learn/path/path_level.dart';
import 'package:lexi_loom/features/learn/path/path_unit.dart';
import 'package:lexi_loom/features/learn/path/path_winding_view.dart';
import 'package:lexi_loom/features/learn/path/path_word.dart';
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
      for (final MapEntry<String, VoskModelInfo> e in kVoskModelCatalog.entries)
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
  const MethodChannel sttChannel = MethodChannel(
    'plugin.csdcorp.com/speech_to_text',
  );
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
        ProviderScope(
          child: _wrap(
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
        ProviderScope(
          child: _wrap(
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

  // ── FlashcardWidget back face ─────────────────────────────────────────────

  group('FlashcardWidget back face golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          child: _wrap(
            Scaffold(
              body: FlashcardWidget(
                entry: _vocabEntry(),
                direction: kPracticeDirectionForeignFirst,
                flipped: true,
                onFlip: () {},
                onCorrect: () {},
                onWrong: () {},
              ),
            ),
            AppTheme.light,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(FlashcardWidget),
        matchesGoldenFile('goldens/flashcard_back_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          child: _wrap(
            Scaffold(
              body: FlashcardWidget(
                entry: _vocabEntry(),
                direction: kPracticeDirectionForeignFirst,
                flipped: true,
                onFlip: () {},
                onCorrect: () {},
                onWrong: () {},
              ),
            ),
            AppTheme.dark,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(FlashcardWidget),
        matchesGoldenFile('goldens/flashcard_back_dark.png'),
      );
    });
  });

  // ── KanaTrainerScreen session golden ──────────────────────────────────────

  group('KanaTrainerScreen session golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            kanaTrainerNotifierProvider.overrideWith(
              () => _FixedKanaTrainerNotifier(),
            ),
          ],
          child: _wrap(const KanaTrainerScreen(), AppTheme.light),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(KanaTrainerScreen),
        matchesGoldenFile('goldens/kana_trainer_session_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            kanaTrainerNotifierProvider.overrideWith(
              () => _FixedKanaTrainerNotifier(),
            ),
          ],
          child: _wrap(const KanaTrainerScreen(), AppTheme.dark),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(KanaTrainerScreen),
        matchesGoldenFile('goldens/kana_trainer_session_dark.png'),
      );
    });
  });

  // ── PathWindingView golden ────────────────────────────────────────────────

  group('PathWindingView golden', () {
    testWidgets('light theme', (tester) async {
      _setGoldenView(tester);
      final LearningPath path = _buildGoldenPath();
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: PathWindingView(
                path: path,
                completedLessons: const {},
                language: 'de',
              ),
            ),
          ),
          AppTheme.light,
        ),
      );
      await tester.pump();

      await expectLater(
        find.byType(PathWindingView),
        matchesGoldenFile('goldens/path_winding_light.png'),
      );
    });

    testWidgets('dark theme', (tester) async {
      _setGoldenView(tester);
      final LearningPath path = _buildGoldenPath();
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: PathWindingView(
                path: path,
                completedLessons: const {},
                language: 'de',
              ),
            ),
          ),
          AppTheme.dark,
        ),
      );
      await tester.pump();

      await expectLater(
        find.byType(PathWindingView),
        matchesGoldenFile('goldens/path_winding_dark.png'),
      );
    });
  });
}

// ── KanaTrainerScreen golden helpers ──────────────────────────────────────────

/// Fixed kana choices used for the [KanaTrainerScreen] session golden.
const List<KanaEntry> _kGoldenChoices = [
  KanaEntry(
    character: 'あ',
    script: 'hiragana',
    romaji: 'a',
    romajiVariants: [],
    type: 'basic',
    row: 'a',
    hint: '',
    confusedWith: [],
    reviewStatus: 'generated',
  ),
  KanaEntry(
    character: 'い',
    script: 'hiragana',
    romaji: 'i',
    romajiVariants: [],
    type: 'basic',
    row: 'a',
    hint: '',
    confusedWith: [],
    reviewStatus: 'generated',
  ),
  KanaEntry(
    character: 'う',
    script: 'hiragana',
    romaji: 'u',
    romajiVariants: [],
    type: 'basic',
    row: 'a',
    hint: '',
    confusedWith: [],
    reviewStatus: 'generated',
  ),
  KanaEntry(
    character: 'え',
    script: 'hiragana',
    romaji: 'e',
    romajiVariants: [],
    type: 'basic',
    row: 'a',
    hint: '',
    confusedWith: [],
    reviewStatus: 'generated',
  ),
];

/// The first entry from [_kGoldenChoices], used as the [KanaTrainerState.current]
/// value in [_FixedKanaTrainerNotifier].
///
/// Declared as a top-level const so it is usable inside a const constructor
/// call — list indexing ([list][i]) is not a valid const expression in Dart.
const KanaEntry _kGoldenCurrent = KanaEntry(
  character: 'あ',
  script: 'hiragana',
  romaji: 'a',
  romajiVariants: [],
  type: 'basic',
  row: 'a',
  hint: '',
  confusedWith: [],
  reviewStatus: 'generated',
);

/// A [KanaTrainerNotifier] that returns a deterministic session state,
/// bypassing all asset and SharedPreferences I/O so the golden is stable.
class _FixedKanaTrainerNotifier extends KanaTrainerNotifier {
  @override
  KanaTrainerState build() => const KanaTrainerState(
    phase: KanaTrainerPhase.session,
    mode: 'choice',
    script: 'hiragana',
    weakOnly: false,
    sessionLength: 4,
    current: _kGoldenCurrent,
    choices: _kGoldenChoices,
    answered: false,
    lastCorrect: false,
    correctCount: 0,
    totalInSession: 4,
    queue: [],
  );
}

// ── PathWindingView golden helper ─────────────────────────────────────────────

/// Creates a minimal [PathWord].
PathWord _goldenWord(String text, int rank) => PathWord(
  lemmaId: rank,
  text: text,
  pos: 'noun',
  freqRank: rank,
  englishGloss: '$text meaning',
);

/// Returns a [LearningPath] with one level and two units for path goldens.
///
/// Kept minimal so the golden renders quickly and fits within the viewport.
LearningPath _buildGoldenPath() {
  final bodyWords = List.generate(10, (i) => _goldenWord('Hand$i', i + 1));
  final everydayWords = List.generate(10, (i) => _goldenWord('Word$i', i + 11));

  return LearningPath(
    language: 'de',
    levels: [
      PathLevel(
        number: 1,
        rankFrom: 1,
        rankTo: 500,
        units: [
          PathUnit(
            key: 'body',
            name: 'Body',
            categoryKey: 'body',
            lessons: [PathLesson(index: 0, unitName: 'Body', words: bodyWords)],
          ),
          PathUnit(
            key: 'everyday',
            name: 'Everyday words',
            categoryKey: null,
            lessons: [
              PathLesson(
                index: 0,
                unitName: 'Everyday words',
                words: everydayWords,
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
