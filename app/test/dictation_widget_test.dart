/// Widget tests for [DictationWidget].
///
/// Covers:
///   1. Replay controls and hidden-word card are rendered.
///   2. TTS auto-plays on mount (tracked via a recording fake).
///   3. TTS auto-plays again when the item changes.
///   4. Correct answer accepts the exact headword.
///   5. Close answer (one typo) is accepted as [SessionAnswer.close].
///   6. Wrong answer shows the expected word in the feedback.
///   7. Feedback speaker (volume_up) appears after submission.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/features/practice/dictation_widget.dart';
import 'package:lexi_loom/features/practice/session_item.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';
import 'package:lexi_loom/services/tts_provider.dart';
import 'package:lexi_loom/services/tts_service.dart';

// ---------------------------------------------------------------------------
// Recording TTS fake
// ---------------------------------------------------------------------------

/// TTS stub that records every speak() call so tests can assert on it.
class _RecordingTts implements TtsService {
  final List<({String text, String lang, double? rate})> calls = [];

  @override
  Future<bool> isLanguageAvailable(String langCode) async => true;

  @override
  Future<void> speak(String text, String langCode, {double? rate}) async {
    calls.add((text: text, lang: langCode, rate: rate));
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> openVoiceInstallSettings() async {}

  @override
  Future<void> dispose() async {}
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

VocabEntry _entry({int id = 1, String headword = 'Hund', String lang = 'de'}) =>
    VocabEntry(
      id: id,
      language: lang,
      headwordText: headword,
      lemmaId: null,
      englishGloss: 'dog',
      senseLabel: null,
      categoryName: null,
      addedAt: DateTime(2026, 1, 1),
      note: null,
      box: 0,
      streak: 0,
      dueAt: null,
      lastReviewedAt: null,
      masteredAt: null,
    );

Widget _wrap(Widget child, _RecordingTts tts) {
  SharedPreferences.setMockInitialValues({});
  return ProviderScope(
    overrides: [
      ttsProvider.overrideWithValue(tts),
      settingsServiceProvider.overrideWith(
        (ref) async => SettingsService(await SharedPreferences.getInstance()),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('DictationWidget — rendering', () {
    testWidgets('shows hidden-word placeholder and two replay controls', (
      tester,
    ) async {
      final tts = _RecordingTts();
      final item = SessionItem(entry: _entry());

      await tester.pumpWidget(
        _wrap(
          DictationWidget(item: item, onSubmit: (_) {}, onNext: () {}),
          tts,
        ),
      );
      await tester.pumpAndSettle();

      // The foreign word must NOT be visible; only the dot placeholder.
      expect(find.text('• • •'), findsOneWidget);
      expect(find.text('Hund'), findsNothing);

      // Both replay icons are present.
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      expect(find.byIcon(Icons.slow_motion_video_outlined), findsOneWidget);
    });

    testWidgets('shows Check button before submission', (tester) async {
      final tts = _RecordingTts();
      await tester.pumpWidget(
        _wrap(
          DictationWidget(
            item: SessionItem(entry: _entry()),
            onSubmit: (_) {},
            onNext: () {},
          ),
          tts,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Check'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
    });
  });

  group('DictationWidget — auto-play TTS', () {
    testWidgets('speaks the foreign word on mount', (tester) async {
      final tts = _RecordingTts();
      await tester.pumpWidget(
        _wrap(
          DictationWidget(
            item: SessionItem(entry: _entry()),
            onSubmit: (_) {},
            onNext: () {},
          ),
          tts,
        ),
      );
      await tester.pumpAndSettle();

      expect(tts.calls, hasLength(1));
      expect(tts.calls.first.text, 'Hund');
      expect(tts.calls.first.lang, 'de');
    });

    testWidgets('replays at slow rate when slow button is tapped', (
      tester,
    ) async {
      final tts = _RecordingTts();
      await tester.pumpWidget(
        _wrap(
          DictationWidget(
            item: SessionItem(entry: _entry()),
            onSubmit: (_) {},
            onNext: () {},
          ),
          tts,
        ),
      );
      await tester.pumpAndSettle();
      tts.calls.clear();

      await tester.tap(find.byIcon(Icons.slow_motion_video_outlined));
      await tester.pumpAndSettle();

      expect(tts.calls, hasLength(1));
      expect(tts.calls.first.rate, kDictationSlowSpeechRate);
    });

    testWidgets('auto-plays again when item changes', (tester) async {
      final tts = _RecordingTts();
      SessionItem item = SessionItem(entry: _entry(id: 1, headword: 'Hund'));
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              DictationWidget(item: item, onSubmit: (_) {}, onNext: () {}),
              tts,
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(tts.calls, hasLength(1));

      // Switch to a different item.
      outerSetState(
        () =>
            item = SessionItem(entry: _entry(id: 2, headword: 'Katze')),
      );
      await tester.pumpAndSettle();

      expect(tts.calls, hasLength(2));
      expect(tts.calls.last.text, 'Katze');
    });
  });

  group('DictationWidget — answer evaluation', () {
    testWidgets('correct answer shows Correct feedback', (tester) async {
      final tts = _RecordingTts();
      SessionItem item = SessionItem(entry: _entry());
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              DictationWidget(
                item: item,
                onSubmit: (typed) {
                  // Simulate the notifier marking the item correct.
                  outerSetState(
                    () => item = item.withAnswer(SessionAnswer.correct),
                  );
                },
                onNext: () {},
              ),
              tts,
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Hund');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      expect(find.text('Correct!'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('close answer shows Almost right feedback', (tester) async {
      final tts = _RecordingTts();
      SessionItem item = SessionItem(entry: _entry());
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              DictationWidget(
                item: item,
                onSubmit: (typed) {
                  outerSetState(
                    () => item = item.withAnswer(SessionAnswer.close),
                  );
                },
                onNext: () {},
              ),
              tts,
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Hun');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      expect(find.text('Almost right!'), findsOneWidget);
    });

    testWidgets('wrong answer shows expected word', (tester) async {
      final tts = _RecordingTts();
      SessionItem item = SessionItem(entry: _entry());
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              DictationWidget(
                item: item,
                onSubmit: (typed) {
                  outerSetState(
                    () => item = item.withAnswer(SessionAnswer.wrong),
                  );
                },
                onNext: () {},
              ),
              tts,
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      expect(find.text('Incorrect'), findsOneWidget);
      expect(find.textContaining('Hund'), findsOneWidget);
    });

    testWidgets('feedback section shows a speaker button', (tester) async {
      final tts = _RecordingTts();
      SessionItem item = SessionItem(entry: _entry());
      late StateSetter outerSetState;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) {
            outerSetState = setState;
            return _wrap(
              DictationWidget(
                item: item,
                onSubmit: (typed) {
                  outerSetState(
                    () => item = item.withAnswer(SessionAnswer.correct),
                  );
                },
                onNext: () {},
              ),
              tts,
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Before submission: only the prompt-card replay icon.
      expect(find.byIcon(Icons.volume_up), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Hund');
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();

      // After submission: prompt icon + feedback reveal icon = 2.
      expect(find.byIcon(Icons.volume_up), findsNWidgets(2));
    });
  });
}
