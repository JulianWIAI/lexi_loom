/// Arguments passed to the practice route via GoRouter `extra`.
///
/// Carries optional language, category and list-id filters so the session uses
/// only entries that match the filters the user had active on the Vocab tab or
/// selected in the practice start sheet.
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
  /// All filters are optional.  Null means "all" for language, category and
  /// listId.  When [listId] is non-null the session is restricted to entries
  /// that belong to that vocabulary list; language and category filters are
  /// ignored in that case (the list is the authoritative scope).
  const PracticeSessionArgs({
    this.language,
    this.category,
    this.listId,
    this.listName,
  });

  /// BCP-47 language code, e.g. 'de', or null for all languages.
  final String? language;

  /// Category name, [kVocabUncategorized], or null for all categories.
  final String? category;

  /// Auto-generated id of the [VocabList] to practice from, or null for all.
  ///
  /// When set, [language] and [category] are ignored by the session notifier.
  final int? listId;

  /// Display name of the list (e.g. 'Travel words').
  ///
  /// Used for display-only purposes on the session summary screen.  Not
  /// included in [operator==] or [hashCode] because it does not affect the
  /// set of entries loaded.
  final String? listName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PracticeSessionArgs &&
          other.language == language &&
          other.category == category &&
          other.listId == listId;

  @override
  int get hashCode => Object.hash(language, category, listId);
}
