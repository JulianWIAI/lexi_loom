/// Rows of a browser-style history list: day headers and entries.
///
/// Pure grouping/sorting/filtering logic shared by the Dictionary history and
/// the Translate history, so both behave identically and can be unit tested
/// without widgets.
///
/// Architecture position: features/history layer — pure Dart.
library;

import '../../core/text_utils.dart';
import 'history_sort_mode.dart';

/// One row in a flattened history list.
sealed class HistoryRow<T> {
  const HistoryRow();
}

/// A day header row (time of day is ignored).
class HistoryHeaderRow<T> extends HistoryRow<T> {
  /// Creates a header for [day].
  const HistoryHeaderRow(this.day);

  /// Midnight of the day this header introduces.
  final DateTime day;
}

/// An entry row.
class HistoryItemRow<T> extends HistoryRow<T> {
  /// Creates a row for [item].
  const HistoryItemRow(this.item);

  /// The wrapped history entry.
  final T item;
}

/// Returns true when [query] matches any of [fields].
///
/// Matching is case- and accent-insensitive substring search, so a Latin
/// query like "privet" finds a Cyrillic entry through its Latin reading.
bool matchesHistoryQuery(String query, Iterable<String?> fields) {
  final String needle = TextUtils.stripAccents(query.trim());
  if (needle.isEmpty) return true;
  return fields.any(
    (String? f) => f != null && TextUtils.stripAccents(f).contains(needle),
  );
}

/// Drops the time of day from [t].
DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Sorts [items] by [mode] and inserts day headers for the time-based modes.
///
/// [timeOf] gives an entry's timestamp and [labelOf] the text used for
/// alphabetical ordering.
List<HistoryRow<T>> buildHistoryRows<T>({
  required List<T> items,
  required DateTime Function(T) timeOf,
  required String Function(T) labelOf,
  required HistorySortMode mode,
}) {
  final List<T> sorted = List<T>.of(items);
  switch (mode) {
    case HistorySortMode.newestFirst:
      sorted.sort((a, b) => timeOf(b).compareTo(timeOf(a)));
    case HistorySortMode.oldestFirst:
      sorted.sort((a, b) => timeOf(a).compareTo(timeOf(b)));
    case HistorySortMode.alphabetical:
      sorted.sort(
        (a, b) =>
            TextUtils.stripAccents(labelOf(a))
                .compareTo(TextUtils.stripAccents(labelOf(b))),
      );
      return [for (final T i in sorted) HistoryItemRow<T>(i)];
  }

  final List<HistoryRow<T>> rows = [];
  DateTime? currentDay;
  for (final T item in sorted) {
    final DateTime day = dayOf(timeOf(item));
    if (currentDay != day) {
      rows.add(HistoryHeaderRow<T>(day));
      currentDay = day;
    }
    rows.add(HistoryItemRow<T>(item));
  }
  return rows;
}
