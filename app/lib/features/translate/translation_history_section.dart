/// Expandable translation history with search, sorting and date grouping.
///
/// Replaces the former plain "last 5 entries" list: entries are grouped under
/// day headers, show a time stamp (see [TranslationHistoryCard]) and can be
/// searched across native text, Latin readings and translations.
///
/// Architecture position: features/translate layer — consumes
/// [translationHistoryProvider].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/translation_entry.dart';
import '../../l10n/app_localizations.dart';
import '../history/history_day_header.dart';
import '../history/history_rows.dart';
import '../history/history_sort_mode.dart';
import '../history/history_toolbar.dart';
import '../word_detail/latin_reading.dart';
import 'translation_history_card.dart';
import 'translation_history_notifier.dart';

/// History expansion tile for the Translate tab.
class TranslationHistorySection extends ConsumerStatefulWidget {
  /// Creates the section.
  const TranslationHistorySection({super.key});

  @override
  ConsumerState<TranslationHistorySection> createState() =>
      _TranslationHistorySectionState();
}

class _TranslationHistorySectionState
    extends ConsumerState<TranslationHistorySection> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  HistorySortMode _sortMode = HistorySortMode.newestFirst;
  String? _language;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final List<TranslationEntry> entries = ref
        .watch(translationHistoryProvider)
        .entries;
    final List<String> languages = {
      for (final TranslationEntry e in entries) ...[e.fromLang, e.toLang],
    }.toList()..sort();
    final String? language = languages.contains(_language) ? _language : null;

    return ExpansionTile(
      title: Text(l10n.translateHistory(entries.length)),
      children: [
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(l10n.translateHistoryEmpty),
          )
        else ...[
          HistoryToolbar(
            controller: _searchController,
            onQueryChanged: (String q) => setState(() => _query = q),
            sortMode: _sortMode,
            onSortChanged: (HistorySortMode m) => setState(() => _sortMode = m),
            languages: languages,
            selectedLanguage: language,
            onLanguageChanged: (String? l) => setState(() => _language = l),
          ),
          ..._rows(l10n, entries, language),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () =>
                  ref.read(translationHistoryProvider.notifier).clear(),
              child: Text(l10n.translateHistoryClear),
            ),
          ),
        ],
      ],
    );
  }

  /// Builds the filtered, sorted and grouped list of header and card widgets.
  List<Widget> _rows(
    AppLocalizations l10n,
    List<TranslationEntry> entries,
    String? language,
  ) {
    final List<TranslationEntry> visible = [
      for (final TranslationEntry e in entries)
        if ((language == null ||
                e.fromLang == language ||
                e.toLang == language) &&
            matchesHistoryQuery(_query, [
              e.sourceText,
              e.translatedText,
              watchLatinReading(ref, e.sourceText, e.fromLang),
              watchLatinReading(ref, e.translatedText, e.toLang),
            ]))
          e,
    ];
    if (visible.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(l10n.historyNoMatches),
        ),
      ];
    }
    final List<HistoryRow<TranslationEntry>> rows =
        buildHistoryRows<TranslationEntry>(
          items: visible,
          timeOf: (TranslationEntry e) => e.timestamp,
          labelOf: (TranslationEntry e) => e.sourceText,
          mode: _sortMode,
        );
    return [
      for (final HistoryRow<TranslationEntry> row in rows)
        switch (row) {
          HistoryHeaderRow<TranslationEntry>(:final DateTime day) =>
            HistoryDayHeader(day: day),
          HistoryItemRow<TranslationEntry>(:final TranslationEntry item) =>
            TranslationHistoryCard(
              entry: item,
              onRemove: () =>
                  ref.read(translationHistoryProvider.notifier).remove(item),
            ),
        },
    ];
  }
}
