/// Widget tests for Russian transliteration of free text and for the
/// searchable, timestamped Dictionary and Translate history views.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/lemma_repository_provider.dart';
import 'package:lexi_loom/data/models/example_sentence.dart';
import 'package:lexi_loom/data/models/translation_entry.dart';
import 'package:lexi_loom/data/repositories/history_repository.dart';
import 'package:lexi_loom/data/script_display_provider.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/favorites/history_screen.dart';
import 'package:lexi_loom/features/history/history_day_header.dart';
import 'package:lexi_loom/features/history/history_sort_mode.dart';
import 'package:lexi_loom/features/translate/translation_history_notifier.dart';
import 'package:lexi_loom/features/translate/translation_history_section.dart';
import 'package:lexi_loom/features/word_detail/example_tile.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

/// Packs are absent in these tests, so only runtime fallbacks apply.
final _noPacks = [
  for (final String l in ['ru', 'en', 'de'])
    lemmaRepositoryProvider(l).overrideWithValue(null),
];

Widget _app(ProviderContainer container, Widget home) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: home)),
      ),
    );

class _FixedHistoryRepo extends HistoryRepository {
  _FixedHistoryRepo(this.rows)
    : super(UserDatabase.forTesting(NativeDatabase.memory()));
  final List<HistoryData> rows;

  @override
  Stream<List<HistoryData>> watchAll() => Stream.value(rows);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('ExampleTile shows Russian sentence in Native/Latin/Both', (
    tester,
  ) async {
    final container = ProviderContainer(overrides: _noPacks);
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);
    const sentence = ExampleSentence(
      text: 'Я очень сильно по тебе скучаю.',
      translationsByLang: {'en': 'I miss you a lot.'},
    );
    await tester.pumpWidget(
      _app(
        container,
        const ExampleTile(sentence: sentence, langCode: 'en', dictLang: 'ru'),
      ),
    );
    await tester.pumpAndSettle();
    const native = 'Я очень сильно по тебе скучаю.';
    const latin = 'Ya ochen silno po tebe skuchayu.';

    for (final mode in [
      kScriptDisplayNative,
      kScriptDisplayLatin,
      kScriptDisplayBoth,
    ]) {
      await container.read(scriptDisplayProvider.notifier).set(mode);
      await tester.pumpAndSettle();
      expect(
        find.text(native),
        mode == kScriptDisplayLatin ? findsNothing : findsOneWidget,
      );
      expect(
        find.text(latin),
        mode == kScriptDisplayNative ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('Dictionary history groups by day, shows time, searches Latin', (
    tester,
  ) async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final repo = _FixedHistoryRepo([
      HistoryData(
        id: 1,
        lemmaText: 'привет',
        lang: 'ru',
        lemmaId: null,
        viewedAt: DateTime(now.year, now.month, now.day, 14, 23),
      ),
      HistoryData(
        id: 2,
        lemmaText: 'Hund',
        lang: 'de',
        lemmaId: null,
        viewedAt: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
          9,
          5,
        ),
      ),
    ]);
    final container = ProviderContainer(
      overrides: [
        ..._noPacks,
        historyRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsWidgets);
    expect(find.text('Yesterday'), findsWidgets);
    expect(find.text('14:23'), findsOneWidget);
    expect(find.text('09:05'), findsOneWidget);
    expect(find.text('privet'), findsOneWidget);

    // A Latin query finds the Cyrillic entry through its transliteration.
    await tester.enterText(find.byType(TextField), 'priv');
    await tester.pumpAndSettle();
    expect(find.text('привет'), findsOneWidget);
    expect(find.text('Hund'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching entries.'), findsOneWidget);

    // Sort menu: alphabetical removes the day headers.
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<HistorySortMode>, 'A–Z'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HistoryDayHeader), findsNothing);
    expect(
      tester.getTopLeft(find.text('Hund')).dy <
          tester.getTopLeft(find.text('привет')).dy,
      isTrue,
    );
  });

  testWidgets('Dictionary history collapses only consecutive repeat visits', (
    tester,
  ) async {
    final DateTime time = DateTime(2026, 1, 1, 12);
    final _FixedHistoryRepo repo = _FixedHistoryRepo([
      HistoryData(
        id: 1,
        lemmaText: 'mis',
        lang: 'nl',
        lemmaId: null,
        viewedAt: time,
      ),
      HistoryData(
        id: 2,
        lemmaText: 'mis',
        lang: 'nl',
        lemmaId: null,
        viewedAt: time.add(const Duration(minutes: 1)),
      ),
      HistoryData(
        id: 3,
        lemmaText: 'kat',
        lang: 'nl',
        lemmaId: null,
        viewedAt: time.add(const Duration(minutes: 2)),
      ),
      HistoryData(
        id: 4,
        lemmaText: 'mis',
        lang: 'nl',
        lemmaId: null,
        viewedAt: time.add(const Duration(minutes: 3)),
      ),
    ]);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        ..._noPacks,
        historyRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('mis'), findsNWidgets(2));
    expect(find.textContaining('Seen 2×'), findsOneWidget);

    final DateTime latestMis = time.add(const Duration(minutes: 4));
    repo.rows.add(
      HistoryData(
        id: 5,
        lemmaText: 'mis',
        lang: 'nl',
        lemmaId: null,
        viewedAt: latestMis,
      ),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Seen 2×'), findsNWidgets(2));
  });

  testWidgets('Translate history shows Russian Latin text, time and searches', (
    tester,
  ) async {
    final container = ProviderContainer(overrides: _noPacks);
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);
    final now = DateTime.now();
    container
        .read(translationHistoryProvider.notifier)
        .add(
          TranslationEntry(
            sourceText: 'Hello',
            translatedText: 'Привет',
            fromLang: 'en',
            toLang: 'ru',
            timestamp: DateTime(now.year, now.month, now.day, 14, 23),
          ),
        );
    container
        .read(translationHistoryProvider.notifier)
        .add(
          TranslationEntry(
            sourceText: 'Dog',
            translatedText: 'Hund',
            fromLang: 'en',
            toLang: 'de',
            timestamp: DateTime(now.year, now.month, now.day, 15, 0),
          ),
        );
    await tester.pumpWidget(_app(container, const TranslationHistorySection()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('History ('));
    await tester.pumpAndSettle();

    expect(find.text('Привет'), findsOneWidget);
    expect(find.text('Privet'), findsOneWidget);
    expect(find.text('14:23'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'privet');
    await tester.pumpAndSettle();
    expect(find.text('Hund'), findsNothing);
    expect(find.text('Privet'), findsOneWidget);

    await container
        .read(scriptDisplayProvider.notifier)
        .set(kScriptDisplayLatin);
    await tester.pumpAndSettle();
    expect(find.text('Привет'), findsNothing);
    expect(find.text('Privet'), findsOneWidget);
  });

  testWidgets('Translate history removes one selected entry', (tester) async {
    final ProviderContainer container = ProviderContainer(overrides: _noPacks);
    addTearDown(container.dispose);
    await container.read(scriptDisplayProvider.future);
    final TranslationEntry first = TranslationEntry(
      sourceText: 'first',
      translatedText: 'erste',
      fromLang: 'en',
      toLang: 'de',
      timestamp: DateTime(2026, 1, 1),
    );
    final TranslationEntry second = TranslationEntry(
      sourceText: 'second',
      translatedText: 'zweite',
      fromLang: 'en',
      toLang: 'de',
      timestamp: DateTime(2026, 1, 2),
    );
    container.read(translationHistoryProvider.notifier)
      ..add(first)
      ..add(second);

    await tester.pumpWidget(_app(container, const TranslationHistorySection()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('History ('));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump();

    expect(container.read(translationHistoryProvider).entries, contains(first));
    expect(
      container.read(translationHistoryProvider).entries,
      isNot(contains(second)),
    );
  });

  test('HistoryRepository.record retains repeat visits for grouping', () async {
    final db = UserDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = HistoryRepository(db);
    await repo.record('mis', 'es');
    await repo.record('mis', 'es');
    await repo.record('mis', 'nl');
    final rows = await repo.watchAll().first;
    expect(rows.where((r) => r.lemmaText == 'mis' && r.lang == 'es').length, 2);
    expect(rows.length, 3);
  });
}
