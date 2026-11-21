/// Arguments passed to the practice route via GoRouter `extra`.
///
/// Carries optional language and category filters so the session uses only
/// entries that match the filters the user had active on the Vocab tab.
///
/// [operator==] and [hashCode] are implemented so the args can be used as a
/// Riverpod family key without spurious provider rebuilds.
///
/// Architecture position: features/practice layer.
library;

/// Filters applied when building a practice session.
class PracticeSessionArgs {
  /// Creates practice session args.
  ///
  /// Both [language] and [category] are optional.  Null means "all".
  const PracticeSessionArgs({this.language, this.category});

  /// BCP-47 language code, e.g. 'de', or null for all languages.
  final String? language;

  /// Category name, [kVocabUncategorized], or null for all categories.
  final String? category;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PracticeSessionArgs &&
          other.language == language &&
          other.category == category;

  @override
  int get hashCode => Object.hash(language, category);
}
