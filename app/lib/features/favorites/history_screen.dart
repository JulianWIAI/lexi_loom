/// Screen showing recently-viewed words with browser-style history features.
///
/// Entries are grouped under day headers (Today, Yesterday, dates) with a
/// time stamp on each tile, and can be searched (native text or Latin
/// reading), sorted (newest, oldest, A–Z) and filtered by language.
/// Swipe-to-delete removes
/// a single entry and shows an undo snackbar.  An overflow menu in the AppBar
/// provides a "Clear history" action with a confirmation dialog.
///
/// Architecture position: features/favorites layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../data/repositories/history_repository.dart';
import '../../data/script_display_provider.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_typography.dart';
import '../history/history_date_format.dart';
import '../history/history_day_header.dart';
import '../history/history_entry_group.dart';
import '../history/recall_time_label.dart';
import '../history/history_rows.dart';
import '../history/history_sort_mode.dart';
import '../history/history_toolbar.dart';
import '../word_detail/latin_reading.dart';
import '../word_detail/script_display.dart';
import '../word_detail/word_detail_args.dart';

/// Full-page history list with swipe-to-delete (with undo) and clear-all.
class HistoryScreen extends ConsumerStatefulWidget {
  /// Creates the history screen.
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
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
    final HistoryRepository repo = ref.watch(historyRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navHistory),
        actions: [
          PopupMenuButton<_MenuAction>(
            onSelected: (action) {
              if (action == _MenuAction.clearAll) {
                _confirmClearAll(context, repo, l10n);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _MenuAction.clearAll,
                child: Text(l10n.settingsClearHistory),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<HistoryData>>(
        stream: repo.watchAll(),
        builder: (BuildContext context, AsyncSnapshot<List<HistoryData>> snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<HistoryEntryGroup> entries = _groupConsecutive(
            snap.requireData,
          );
          if (entries.isEmpty) {
            return Center(
              child: Text(
                l10n.historyEmpty,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }
          final List<String> languages = {
            for (final HistoryEntryGroup group in entries) group.latest.lang,
          }.toList()..sort();
          return Column(
            children: [
              HistoryToolbar(
                controller: _searchController,
                onQueryChanged: (String q) => setState(() => _query = q),
                sortMode: _sortMode,
                onSortChanged: (HistorySortMode m) =>
                    setState(() => _sortMode = m),
                languages: languages,
                selectedLanguage: languages.contains(_language)
                    ? _language
                    : null,
                onLanguageChanged: (String? l) => setState(() => _language = l),
              ),
              Expanded(
                child: _HistoryList(
                  entries: entries,
                  query: _query,
                  sortMode: _sortMode,
                  language: _language,
                  onDismissed: (HistoryEntryGroup group) =>
                      _onDismissed(context, repo, group, l10n),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Groups adjacent repeat visits after ordering events newest first.
  ///
  /// A-B-A remains two visible A rows because only an uninterrupted run is
  /// collapsed. The newest timestamp and all underlying IDs are retained.
  List<HistoryEntryGroup> _groupConsecutive(List<HistoryData> all) {
    final List<HistoryData> ordered = List<HistoryData>.of(
      all,
    )..sort((HistoryData a, HistoryData b) => b.viewedAt.compareTo(a.viewedAt));
    final List<HistoryEntryGroup> groups = [];
    for (final HistoryData entry in ordered) {
      final HistoryEntryGroup? previous = groups.lastOrNull;
      if (previous != null &&
          previous.latest.lang == entry.lang &&
          previous.latest.lemmaText == entry.lemmaText) {
        previous.entries.add(entry);
      } else {
        groups.add(HistoryEntryGroup([entry]));
      }
    }
    return groups;
  }

  /// Deletes [entry] and shows an undo snackbar.
  void _onDismissed(
    BuildContext ctx,
    HistoryRepository repo,
    HistoryEntryGroup group,
    AppLocalizations l10n,
  ) {
    for (final HistoryData entry in group.entries) {
      repo.deleteEntry(entry.id);
    }
    // Clear any queued snackbars before showing the new one so they never stack.
    ScaffoldMessenger.of(ctx).clearSnackBars();
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(l10n.historyDeletedSnackbar),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: l10n.vocabUndo,
          onPressed: () async {
            for (final HistoryData entry in group.entries) {
              await repo.record(
                entry.lemmaText,
                entry.lang,
                lemmaId: entry.lemmaId,
              );
            }
          },
        ),
      ),
    );
  }

  /// Shows a confirmation dialog, then clears all history if confirmed.
  Future<void> _confirmClearAll(
    BuildContext ctx,
    HistoryRepository repo,
    AppLocalizations l10n,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: ctx,
          builder: (BuildContext dialogCtx) => AlertDialog(
            title: Text(l10n.settingsClearHistoryConfirm),
            content: Text(l10n.settingsClearHistoryConfirmBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                child: Text(l10n.dialogClear),
              ),
            ],
          ),
        ) ??
        false;
    if (confirmed && ctx.mounted) {
      await repo.clearAll();
    }
  }
}

/// Menu actions available in the AppBar overflow menu.
enum _MenuAction { clearAll }

/// Filtered, sorted and date-grouped list of dictionary history entries.
class _HistoryList extends ConsumerWidget {
  const _HistoryList({
    required this.entries,
    required this.query,
    required this.sortMode,
    required this.language,
    required this.onDismissed,
  });

  final List<HistoryEntryGroup> entries;
  final String query;
  final HistorySortMode sortMode;
  final String? language;
  final void Function(HistoryEntryGroup) onDismissed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String mode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    // Resolve each entry's Latin reading once so search and display agree.
    final Map<int, String?> latin = {
      for (final HistoryEntryGroup group in entries)
        group.latest.id: watchLatinReading(
          ref,
          group.latest.lemmaText,
          group.latest.lang,
        ),
    };
    final List<HistoryEntryGroup> visible = [
      for (final HistoryEntryGroup group in entries)
        if ((language == null || group.latest.lang == language) &&
            matchesHistoryQuery(query, [
              group.latest.lemmaText,
              latin[group.latest.id],
            ]))
          group,
    ];
    if (visible.isEmpty) {
      return Center(child: Text(l10n.historyNoMatches));
    }

    final List<HistoryRow<HistoryEntryGroup>> rows =
        buildHistoryRows<HistoryEntryGroup>(
          items: visible,
          timeOf: (HistoryEntryGroup group) => group.latest.viewedAt,
          labelOf: (HistoryEntryGroup group) =>
              latin[group.latest.id] ?? group.latest.lemmaText,
          mode: sortMode,
        );
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (BuildContext context, int index) {
        final HistoryRow<HistoryEntryGroup> row = rows[index];
        if (row is HistoryHeaderRow<HistoryEntryGroup>) {
          return HistoryDayHeader(day: row.day);
        }
        final HistoryEntryGroup group =
            (row as HistoryItemRow<HistoryEntryGroup>).item;
        final HistoryData entry = group.latest;
        final String? latinText = latin[entry.id];
        final String primaryText = scriptDisplayText(
          nativeText: entry.lemmaText,
          latinText: latinText,
          displayMode: mode,
        );
        final String? latinSubtitle = scriptDisplaySubtitle(
          nativeText: entry.lemmaText,
          latinText: latinText,
          displayMode: mode,
        );
        // Alphabetical mode has no day headers, so show the date as well.
        final String time = historyTimeLabel(
          Localizations.localeOf(context).toLanguageTag(),
          entry.viewedAt,
        );
        final String stamp = sortMode == HistorySortMode.alphabetical
            ? '${historyDayLabel(l10n, entry.viewedAt)}\n$time'
            : time;

        return Dismissible(
          key: ValueKey('history-group-${entry.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            color: colors.error,
            padding: const EdgeInsets.only(right: 20),
            child: Icon(Icons.delete_outline, color: colors.onError),
          ),
          onDismissed: (_) => onDismissed(group),
          child: ListTile(
            leading: _LangBadge(lang: entry.lang),
            title: Text(
              primaryText,
              style: textTheme.titleMedium?.copyWith(
                fontFamily: kFraunces,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (latinSubtitle != null)
                  Text(
                    latinSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  group.count > 1
                      ? l10n.recallSeenTimes(
                          group.count,
                          recallTimeLabel(l10n, entry.viewedAt),
                        )
                      : recallTimeLabel(l10n, entry.viewedAt),
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            trailing: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  stamp,
                  textAlign: TextAlign.end,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            onTap: () => context.pushNamed(
              kRouteWordDetail,
              extra: WordDetailArgs(
                text: entry.lemmaText,
                dictLang: entry.lang,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Small circular language badge.
class _LangBadge extends StatelessWidget {
  const _LangBadge({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return CircleAvatar(
      radius: 16,
      backgroundColor: theme.colorScheme.secondaryContainer,
      child: Text(
        lang.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
