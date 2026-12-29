/// go_router configuration for Lexi Loom.
///
/// Declares all named routes and exports [appRouter] — a [GoRouter] instance
/// consumed by [LexiLoomApp] in app.dart. The shell route wraps Browse,
/// Categories, Translate and Settings inside [AppShell], which provides the
/// responsive bottom navigation bar or navigation rail depending on screen width.
///
/// Route hierarchy:
///   /splash            — SplashScreen (pack init; no shell)
///   /                  — AppShell
///     /browse          — BrowseScreen  (A-Z tab)
///     /categories      — CategoriesScreen
///     /translate        — TranslateScreen (Phase 3B)
///     /settings        — SettingsScreen
///
/// Architecture position: core layer — imported by app.dart only.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/browse/browse_screen.dart';
import '../features/browse/explore_screen.dart';
import '../features/browse/frequency_level_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/learn/learn_screen.dart';
import '../features/categories/category_detail_args.dart';
import '../features/categories/category_detail_screen.dart';
import '../features/compare/compare_screen.dart';
import '../features/favorites/history_screen.dart';
import '../features/practice/practice_screen.dart';
import '../features/practice/practice_session_args.dart';
import '../features/practice/practice_session_notifier.dart';
import '../features/vocab/vocab_screen.dart';
import '../features/settings/about_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/speech_models_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/translate/translate_screen.dart';
import '../features/learn/kana/kana_chart_screen.dart';
import '../features/learn/kana/kana_trainer_screen.dart';
import '../features/learn/lesson/lesson_args.dart';
import '../features/learn/lesson/lesson_flow_notifier.dart';
import '../features/learn/lesson/lesson_screen.dart';
import '../features/learn/path/path_overview_screen.dart';
import '../features/word_detail/word_detail_args.dart';
import '../features/word_detail/word_detail_screen.dart';
import '../spike/speech_spike_screen.dart';
import '../spike/translation_spike_screen.dart';
import 'app_shell.dart';

// ── Route name constants ───────────────────────────────────────────────────────
// Use these names with context.goNamed() rather than raw path strings.

/// Route name for the splash / initialisation screen.
const String kRouteSplash = 'splash';

/// Route name for the Explore screen (default Dictionary landing view).
const String kRouteExplore = 'explore';

/// Route name for the A-Z browse screen.
const String kRouteBrowse = 'browse';

/// Route name for one Most Common frequency band.
const String kRouteFrequencyLevel = 'frequency-level';

/// Route name for the categories screen.
const String kRouteCategories = 'categories';

/// Route name for the settings screen.
const String kRouteSettings = 'settings';

/// Route name for the word detail screen.
const String kRouteWordDetail = 'word-detail';

/// Route name for the category detail screen (headword list for one category).
const String kRouteCategoryDetail = 'category-detail';

/// Route name for the compare screen (side-by-side word grid).
const String kRouteCompare = 'compare';

/// Route name for the translate screen (Phase 3B).
const String kRouteTranslate = 'translate';

/// Route name for the Phase 3A translation spike screen (debug only).
const String kRouteTranslationSpike = 'translation-spike';

/// Route name for the Phase 4A speech recognition spike screen (debug only).
const String kRouteSpeechSpike = 'speech-spike';

/// Route name for the speech models settings screen.
const String kRouteSpeechModels = 'speech-models';

/// Route name for the vocabulary screen (saved words).
const String kRouteVocab = 'vocab';

/// Route name for the history screen (recently viewed words).
const String kRouteHistory = 'history';

/// Route name for the vocabulary practice screen.
const String kRoutePractice = 'practice';

/// Route name for the Learn tab (vocabulary + practice entry points).
const String kRouteLearn = 'learn';

/// Route name for the lesson screen (structured learning path).
///
/// Must match [kRouteLesson] in constants.dart — both are 'lesson'.
// ignore: prefer_const_declarations (kept here so router.dart is self-contained)
const String kRouteLesson = 'lesson';

/// Route name for the About & Legal screen.
const String kRouteAbout = 'about';

/// Route name for the kana chart screen (hiragana and katakana reference).
const String kRouteKanaChart = 'kana-chart';

/// Route name for the path overview screen (all 6 levels, progress rings).
// ignore: prefer_const_declarations (kept here so router.dart is self-contained)
const String kRoutePathOverview = 'path-overview';

/// Route name for the kana trainer screen (hiragana and katakana practice).
const String kRouteKanaTrainer = 'kana-trainer';

// ── Router instance ────────────────────────────────────────────────────────────

/// The application-level [GoRouter].
///
/// Starts at /splash so the app always initialises the PackManager before
/// routing to content. The shell wraps the three main tabs.
final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    // Splash is outside the shell so it has no navigation chrome.
    GoRoute(
      path: '/splash',
      name: kRouteSplash,
      builder: (BuildContext context, GoRouterState state) =>
          const SplashScreen(),
    ),

    // Word detail is outside the shell so it shows its own AppBar without
    // the bottom navigation bar or navigation rail.
    GoRoute(
      path: '/word-detail',
      name: kRouteWordDetail,
      builder: (BuildContext context, GoRouterState state) {
        final WordDetailArgs args = state.extra! as WordDetailArgs;
        return WordDetailScreen(args: args);
      },
    ),

    // Category detail is outside the shell for the same reason as word detail.
    GoRoute(
      path: '/category-detail',
      name: kRouteCategoryDetail,
      builder: (BuildContext context, GoRouterState state) {
        final CategoryDetailArgs args = state.extra! as CategoryDetailArgs;
        return CategoryDetailScreen(args: args);
      },
    ),

    // Compare screen is outside the shell — it has its own AppBar and no
    // bottom navigation bar, matching word detail and category detail.
    GoRoute(
      path: '/compare',
      name: kRouteCompare,
      builder: (BuildContext context, GoRouterState state) =>
          const CompareScreen(),
    ),

    // Translation spike screen (Phase 3A) — debug-only, outside the shell so it
    // has its own full-screen AppBar. Remove after the Phase 3A decision.
    GoRoute(
      path: '/spike/translation',
      name: kRouteTranslationSpike,
      builder: (BuildContext context, GoRouterState state) =>
          const TranslationSpikeScreen(),
    ),

    // Speech spike screen (Phase 4A) — debug-only, outside the shell.
    // Remove after the Phase 4A spike report is recorded in DECISIONS.md.
    GoRoute(
      path: '/spike/speech',
      name: kRouteSpeechSpike,
      builder: (BuildContext context, GoRouterState state) =>
          const SpeechSpikeScreen(),
    ),

    // Speech models settings screen — outside the shell so it has its own
    // AppBar without the bottom navigation bar.
    GoRoute(
      path: '/settings/speech-models',
      name: kRouteSpeechModels,
      builder: (BuildContext context, GoRouterState state) =>
          const SpeechModelsScreen(),
    ),

    // About & Legal screen — outside the shell so it has its own AppBar.
    GoRoute(
      path: '/about',
      name: kRouteAbout,
      builder: (BuildContext context, GoRouterState state) =>
          const AboutScreen(),
    ),

    // Kana chart screen — outside the shell so it has its own AppBar without
    // the bottom navigation bar.
    GoRoute(
      path: '/kana-chart',
      name: kRouteKanaChart,
      builder: (BuildContext context, GoRouterState state) =>
          const KanaChartScreen(),
    ),

    // Kana trainer screen — outside the shell.  Auto-disposes on pop so the
    // user always starts from the setup view on re-entry.
    GoRoute(
      path: '/kana-trainer',
      name: kRouteKanaTrainer,
      builder: (BuildContext context, GoRouterState state) =>
          const KanaTrainerScreen(),
    ),

    // Path overview screen — full-screen push outside the shell, language
    // passed via GoRouterState.extra as a BCP-47 String.
    GoRoute(
      path: '/path-overview',
      name: kRoutePathOverview,
      builder: (BuildContext context, GoRouterState state) {
        final String language = state.extra! as String;
        return PathOverviewScreen(language: language);
      },
    ),

    // Lesson screen — full-screen push outside the shell so it has its own
    // AppBar without the bottom navigation bar.  Navigation args are passed
    // via GoRouterState.extra as a LessonArgs instance.  A scoped ProviderScope
    // overrides [lessonArgsProvider] so LessonFlowNotifier can read the args
    // without them being passed down through the widget tree.
    GoRoute(
      path: '/lesson',
      name: kRouteLesson,
      builder: (BuildContext context, GoRouterState state) {
        final LessonArgs args = state.extra! as LessonArgs;
        return ProviderScope(
          overrides: [
            lessonArgsProvider.overrideWithValue(args),
            // lessonFlowProvider must also be scoped here: without this
            // override Riverpod builds the notifier in the outer container
            // where lessonArgsProvider is not overridden, causing an
            // UnimplementedError when LessonFlowNotifier.build() reads it.
            lessonFlowProvider.overrideWith(LessonFlowNotifier.new),
          ],
          child: const LessonScreen(),
        );
      },
    ),

    // Practice screen — full-screen push outside the shell.  Wraps in a
    // scoped ProviderScope so the session notifier receives its filter args
    // and is isolated from other practice sessions if the user somehow opens
    // two (unlikely, but safe by design).
    GoRoute(
      path: '/practice',
      name: kRoutePractice,
      builder: (BuildContext context, GoRouterState state) {
        final args =
            state.extra as PracticeSessionArgs? ?? const PracticeSessionArgs();
        return ProviderScope(
          overrides: [
            practiceSessionArgsProvider.overrideWithValue(args),
            practiceSessionProvider.overrideWith(PracticeSessionNotifier.new),
          ],
          child: const PracticeScreen(),
        );
      },
    ),

    // Shell route: owns the NavigationBar / NavigationRail and renders its
    // child routes in its body. The shell widget itself lives in app_shell.dart.
    ShellRoute(
      builder: (BuildContext context, GoRouterState state, Widget child) =>
          AppShell(child: child),
      routes: [
        GoRoute(
          path: '/explore',
          name: kRouteExplore,
          builder: (BuildContext context, GoRouterState state) =>
              const ExploreScreen(),
        ),
        GoRoute(
          path: '/browse',
          name: kRouteBrowse,
          builder: (BuildContext context, GoRouterState state) =>
              const BrowseScreen(),
        ),
        GoRoute(
          path: '/browse-level/:level',
          name: kRouteFrequencyLevel,
          builder: (BuildContext context, GoRouterState state) =>
              FrequencyLevelScreen(
                level: int.parse(state.pathParameters['level']!),
              ),
        ),
        GoRoute(
          path: '/categories',
          name: kRouteCategories,
          builder: (BuildContext context, GoRouterState state) =>
              const CategoriesScreen(),
        ),
        GoRoute(
          path: '/translate',
          name: kRouteTranslate,
          builder: (BuildContext context, GoRouterState state) =>
              const TranslateScreen(),
        ),
        GoRoute(
          path: '/vocab',
          name: kRouteVocab,
          builder: (BuildContext context, GoRouterState state) =>
              const VocabScreen(),
        ),
        GoRoute(
          path: '/history',
          name: kRouteHistory,
          builder: (BuildContext context, GoRouterState state) =>
              const HistoryScreen(),
        ),
        GoRoute(
          path: '/learn',
          name: kRouteLearn,
          builder: (BuildContext context, GoRouterState state) =>
              const LearnScreen(),
        ),
        GoRoute(
          path: '/settings',
          name: kRouteSettings,
          builder: (BuildContext context, GoRouterState state) =>
              const SettingsScreen(),
        ),
      ],
    ),
  ],
);
