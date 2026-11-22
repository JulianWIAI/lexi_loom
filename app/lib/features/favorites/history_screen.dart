/// Screen showing recently-viewed words, ordered most-recent first.
///
/// Each tile shows the headword and language badge.  Swipe-to-delete removes
/// a single entry and shows an undo snackbar.  An overflow menu in the AppBar
/// provides a "Clear history" action with a confirmation dialog.
///
/// Architecture position: features/favorites layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/repositories/history_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../word_detail/word_detail_args.dart';

/// Full-page history list with swipe-to-delete (with undo) and clear-all.
class HistoryScreen extends ConsumerStatefulWidget {
  /// Creates the history screen.
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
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
          final List<HistoryData> entries = snap.requireData;
          if (entries.isEmpty) {
            return Center(
              child: Text(
                l10n.historyEmpty,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }
          return ListView.builder(
            itemCount: entries.length,
            itemBuilder: (BuildContext context, int index) {
              final HistoryData entry = entries[index];
              return Dismissible(
                key: ValueKey(entry.id),
                direction: DismissDirection.endToStart,
                background: _deleteBg(context),
                onDismissed: (_) => _onDismissed(context, repo, entry, l10n),
                child: ListTile(
                  leading: _LangBadge(lang: entry.lang),
                  title: Text(entry.lemmaText),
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
        },
      ),
    );
  }

  Widget _deleteBg(BuildContext context) => Container(
    alignment: Alignment.centerRight,
    color: Theme.of(context).colorScheme.error,
    padding: const EdgeInsets.only(right: 20),
    child: Icon(
      Icons.delete_outline,
      color: Theme.of(context).colorScheme.onError,
    ),
  );

  /// Deletes [entry] and shows an undo snackbar.
  void _onDismissed(
    BuildContext ctx,
    HistoryRepository repo,
    HistoryData entry,
    AppLocalizations l10n,
  ) {
    repo.deleteEntry(entry.id);
    // Clear any queued snackbars before showing the new one so they never stack.
    ScaffoldMessenger.of(ctx).clearSnackBars();
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(l10n.historyDeletedSnackbar),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: l10n.vocabUndo,
          onPressed: () =>
              repo.record(entry.lemmaText, entry.lang, lemmaId: entry.lemmaId),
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
