/// Tests for header script-mode switching and contextual recall cues.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/data/script_display_provider.dart';
import 'package:lexi_loom/features/browse/browse_screen.dart';
import 'package:lexi_loom/features/history/recall_time_label.dart';
import 'package:lexi_loom/features/vocab/vocab_entry_row.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/data/user_database.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/fake_user_repositories.dart';
import 'fixtures/stub_pack_manager.dart';

void main() {
  testWidgets(
    'Dictionary script pill persists Latin mode without clearing search',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        kPrefDictLanguage: 'ja',
        kPrefScriptDisplay: kScriptDisplayBoth,
      });
      final Database base = DbBuilder.buildFromFixture('base');
      final Database pack = DbBuilder.buildFromFixture('pack_en');
      addTearDown(base.close);
      addTearDown(pack.close);
      final PackManager manager = PackManager.forTest(
        baseDb: base,
        packDbs: {'ja': pack},
        availableLanguages: const [],
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(manager),
          ),
          ...fakeUserRepoOverrides(),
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
      await tester.pumpAndSettle(const Duration(seconds: 3));
      await tester.enterText(find.byType(TextField), '猫');
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const ValueKey<String>('script-mode-pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Latin').last);
      await tester.pumpAndSettle();

      expect(
        await container.read(scriptDisplayProvider.future),
        kScriptDisplayLatin,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '猫',
      );
    },
  );

  test('recall time handles today, clock skew, days and weeks', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final DateTime now = DateTime(2026, 11, 25, 12);
    expect(recallTimeLabel(l10n, DateTime(2026, 11, 25, 8), now: now), 'Today');
    expect(recallTimeLabel(l10n, DateTime(2026, 11, 26), now: now), 'Today');
    expect(
      recallTimeLabel(l10n, DateTime(2026, 11, 24), now: now),
      'Yesterday',
    );
    expect(recallTimeLabel(l10n, DateTime(2026, 11, 22), now: now), '3d ago');
    expect(recallTimeLabel(l10n, DateTime(2026, 11, 10), now: now), '2w ago');
  });

  testWidgets('vocabulary row shows review recency on a narrow viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final DateTime now = DateTime.now();
    final VocabEntry entry = VocabEntry(
      id: 1,
      language: 'ja',
      headwordText: '猫',
      englishGloss: 'cat',
      reading: 'ねこ',
      romanization: 'neko',
      addedAt: now.subtract(const Duration(days: 10)),
      lastReviewedAt: now
          .subtract(const Duration(days: 2))
          .millisecondsSinceEpoch,
      box: 1,
      streak: 1,
    );
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: VocabEntryRow(entry: entry)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reviewed 2d ago'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
