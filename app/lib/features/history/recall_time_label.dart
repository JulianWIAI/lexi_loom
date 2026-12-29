/// Relative, non-punitive labels for lookup and review timestamps.
///
/// Architecture position: features/history layer — pure formatting reused by
/// Dictionary History, Translate History and My Vocabulary.
library;

import '../../l10n/app_localizations.dart';

/// Formats [timestamp] relative to local [now] with forgiving clock handling.
///
/// Future or sub-day values are "Today"; calendar-day boundaries then become
/// "Yesterday", "N days ago", or "N weeks ago".
String recallTimeLabel(
  AppLocalizations? l10n,
  DateTime timestamp, {
  DateTime? now,
}) {
  final DateTime current = now ?? DateTime.now();
  final DateTime currentDay = DateTime(
    current.year,
    current.month,
    current.day,
  );
  final DateTime eventDay = DateTime(
    timestamp.year,
    timestamp.month,
    timestamp.day,
  );
  final int days = currentDay.difference(eventDay).inDays;
  if (days <= 0) {
    return l10n?.recallToday ?? 'Today';
  }
  if (days == 1) {
    return l10n?.recallYesterday ?? 'Yesterday';
  }
  if (days < 7) {
    return l10n?.recallDaysAgo(days) ??
        '$days'
            'd ago';
  }
  final int weeks = days ~/ 7;
  return l10n?.recallWeeksAgo(weeks) ??
      '$weeks'
          'w ago';
}
