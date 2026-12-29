/// Sort modes offered by the Dictionary and Translate history views.
///
/// Architecture position: features/history layer — shared UI state value.
library;

/// How a history list is ordered.
enum HistorySortMode {
  /// Newest entries first, grouped under day headers (default).
  newestFirst,

  /// Oldest entries first, grouped under day headers.
  oldestFirst,

  /// Alphabetical by the displayed text, as one flat list without headers.
  alphabetical,
}
