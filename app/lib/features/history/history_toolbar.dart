/// Compact search, sort and language-filter bar for history lists.
///
/// One row holds the search field and a sort menu; a horizontally scrolling
/// chip row below offers a language filter, so the bar stays small on phones.
///
/// Architecture position: features/history layer — stateless leaf widget.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'history_sort_mode.dart';

/// Search + sort + language-filter controls shared by both history views.
class HistoryToolbar extends StatelessWidget {
  /// Creates the toolbar.
  ///
  /// [languages] are the language codes present in the list; the chip row is
  /// hidden unless there are at least two. A null [selectedLanguage] means
  /// "All".
  const HistoryToolbar({
    super.key,
    required this.controller,
    required this.onQueryChanged,
    required this.sortMode,
    required this.onSortChanged,
    required this.languages,
    required this.selectedLanguage,
    required this.onLanguageChanged,
  });

  /// Controller of the search field.
  final TextEditingController controller;

  /// Called whenever the query text changes.
  final ValueChanged<String> onQueryChanged;

  /// Active sort mode.
  final HistorySortMode sortMode;

  /// Called when the user picks another sort mode.
  final ValueChanged<HistorySortMode> onSortChanged;

  /// Language codes available as quick filters.
  final List<String> languages;

  /// Selected language filter, or null for all languages.
  final String? selectedLanguage;

  /// Called with the chosen language, or null for "All".
  final ValueChanged<String?> onLanguageChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onQueryChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.historySearchHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: controller.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.historySearchClear,
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              controller.clear();
                              onQueryChanged('');
                            },
                          ),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(24)),
                    ),
                  ),
                ),
              ),
              PopupMenuButton<HistorySortMode>(
                tooltip: l10n.historySortTooltip,
                icon: const Icon(Icons.sort),
                initialValue: sortMode,
                onSelected: onSortChanged,
                itemBuilder: (_) => [
                  for (final HistorySortMode m in HistorySortMode.values)
                    CheckedPopupMenuItem<HistorySortMode>(
                      value: m,
                      checked: m == sortMode,
                      child: Text(_sortLabel(l10n, m)),
                    ),
                ],
              ),
            ],
          ),
          if (languages.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _chip(l10n.historyFilterAll, selectedLanguage == null, null),
                  for (final String lang in languages)
                    _chip(lang.toUpperCase(), selectedLanguage == lang, lang),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, String? lang) => Padding(
    padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onLanguageChanged(lang),
    ),
  );

  String _sortLabel(AppLocalizations l10n, HistorySortMode mode) =>
      switch (mode) {
        HistorySortMode.newestFirst => l10n.historySortNewest,
        HistorySortMode.oldestFirst => l10n.historySortOldest,
        HistorySortMode.alphabetical => l10n.historySortAlphabetical,
      };
}
