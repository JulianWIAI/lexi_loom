/// Date and time labels for history lists.
///
/// Architecture position: features/history layer — formatting helpers.
library;

import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'history_rows.dart';

/// Returns "Today", "Yesterday", or a localized date such as "Nov 25, 2026".
///
/// [now] is injectable so tests do not depend on the clock.
String historyDayLabel(AppLocalizations l10n, DateTime day, {DateTime? now}) {
  final DateTime today = dayOf(now ?? DateTime.now());
  final DateTime target = dayOf(day);
  if (target == today) return l10n.historyToday;
  if (target == DateTime(today.year, today.month, today.day - 1)) {
    return l10n.historyYesterday;
  }
  return DateFormat.yMMMd(l10n.localeName).format(target);
}

/// Returns the time of day of [t] as "14:23" in the style of [locale].
String historyTimeLabel(String locale, DateTime t) =>
    DateFormat.Hm(locale).format(t);
