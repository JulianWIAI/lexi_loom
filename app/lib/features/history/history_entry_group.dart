/// A consecutive run of identical Dictionary history events.
///
/// Architecture position: features/history layer — display model for grouped
/// visits, never persisted separately.
library;

import '../../data/user_database.dart';

/// One visible history row backed by one or more stored visit events.
class HistoryEntryGroup {
  /// Creates a group ordered newest-first.
  HistoryEntryGroup(this.entries)
    : assert(entries.isNotEmpty, 'A history group requires at least one entry');

  /// Consecutive entries represented by this group.
  final List<HistoryData> entries;

  /// Newest event, used for display and sorting.
  HistoryData get latest => entries.first;

  /// Number of repeated consecutive lookups.
  int get count => entries.length;
}
