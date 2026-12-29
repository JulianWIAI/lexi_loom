/// Unit tests for history grouping, sorting, searching and date labels.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:lexi_loom/features/history/history_date_format.dart';
import 'package:lexi_loom/features/history/history_rows.dart';
import 'package:lexi_loom/features/history/history_sort_mode.dart';
import 'package:lexi_loom/l10n/app_localizations_en.dart';

class _Item {
  const _Item(this.label, this.time);
  final String label;
  final DateTime time;
}

List<String> _describe(List<HistoryRow<_Item>> rows) => [
  for (final HistoryRow<_Item> r in rows)
    switch (r) {
      HistoryHeaderRow<_Item>(:final DateTime day) => '#${day.day}',
      HistoryItemRow<_Item>(:final _Item item) => item.label,
    },
];

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  final items = [
    _Item('banana', DateTime(2026, 11, 24, 9, 0)),
    _Item('Äpfel', DateTime(2026, 11, 25, 8, 0)),
    _Item('cherry', DateTime(2026, 11, 25, 14, 23)),
  ];

  List<String> rows(HistorySortMode mode) => _describe(
    buildHistoryRows<_Item>(
      items: items,
      timeOf: (i) => i.time,
      labelOf: (i) => i.label,
      mode: mode,
    ),
  );

  test('newest first groups by day with the latest entry on top', () {
    expect(rows(HistorySortMode.newestFirst), [
      '#25',
      'cherry',
      'Äpfel',
      '#24',
      'banana',
    ]);
  });

  test('oldest first reverses days and entries', () {
    expect(rows(HistorySortMode.oldestFirst), [
      '#24',
      'banana',
      '#25',
      'Äpfel',
      'cherry',
    ]);
  });

  test('alphabetical is flat and accent-insensitive', () {
    expect(rows(HistorySortMode.alphabetical), ['Äpfel', 'banana', 'cherry']);
  });

  test('search ignores case and accents and checks every field', () {
    expect(matchesHistoryQuery('APFEL', ['Äpfel']), isTrue);
    expect(matchesHistoryQuery('privet', ['Привет', 'Privet']), isTrue);
    expect(matchesHistoryQuery('xyz', ['Привет', null]), isFalse);
    expect(matchesHistoryQuery('  ', ['anything']), isTrue);
  });

  test('day labels use Today, Yesterday, then a full date', () {
    final l10n = AppLocalizationsEn();
    final now = DateTime(2026, 11, 25, 15);
    expect(historyDayLabel(l10n, DateTime(2026, 11, 25, 1), now: now), 'Today');
    expect(
      historyDayLabel(l10n, DateTime(2026, 11, 24, 23), now: now),
      'Yesterday',
    );
    expect(
      historyDayLabel(l10n, DateTime(2026, 11, 20), now: now),
      'Nov 20, 2026',
    );
    expect(historyTimeLabel('en', DateTime(2026, 11, 25, 14, 23)), '14:23');
  });
}
