/// Tests that [VocabEntryRow] honours the Word / Definition display option.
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
import 'package:lexi_loom/features/vocab/vocab_entry_row.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';

VocabEntry _entry({required String gloss, String? definition}) => VocabEntry(
  id: 1,
  language: 'de',
  headwordText: 'Hand',
  lemmaId: 1,
  englishGloss: gloss,
  senseLabel: null,
  senseDefinition: definition,
  categoryName: null,
  addedAt: DateTime(2026, 1, 15),
  note: null,
  box: 0,
  streak: 0,
  dueAt: null,
  lastReviewedAt: null,
  masteredAt: null,
);

Future<void> _pump(WidgetTester tester, String mode, VocabEntry entry) async {
  SharedPreferences.setMockInitialValues({kPrefWordDisplay: mode});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsServiceProvider.overrideWith(
          (ref) async => SettingsService(prefs),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: VocabEntryRow(entry: entry)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const String def = 'body part at the end of the arm';

  testWidgets('pair mode shows translation and definition', (tester) async {
    await _pump(
      tester,
      kWordDisplayPair,
      _entry(gloss: 'hand', definition: def),
    );
    expect(find.text('hand'), findsOneWidget);
    expect(find.text(def), findsOneWidget);
  });

  testWidgets('focused mode shows only the translation', (tester) async {
    await _pump(
      tester,
      kWordDisplayFocused,
      _entry(gloss: 'hand', definition: def),
    );
    expect(find.text('hand'), findsOneWidget);
    expect(find.text(def), findsNothing);
  });

  testWidgets('definition-only entry shows it once in both modes', (
    tester,
  ) async {
    for (final String mode in [kWordDisplayPair, kWordDisplayFocused]) {
      await _pump(tester, mode, _entry(gloss: '', definition: def));
      expect(find.text(def), findsOneWidget);
    }
  });
}
