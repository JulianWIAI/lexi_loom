/// Screen showing recently-viewed words, ordered most-recent first.
///
/// Each tile shows the headword and language badge.  Swipe-to-delete removes
/// a single entry.  Tapping opens the word detail screen.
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

/// Full-page history list.
class HistoryScreen extends ConsumerWidget {
  /// Creates the history screen.
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final HistoryRepository repo = ref.watch(historyRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navHistory)),
      body: StreamBuilder<List<HistoryData>>(
        stream: repo.watchAll(),
        builder: (
          BuildContext context,
          AsyncSnapshot<List<HistoryData>> snap,
        ) {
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
                onDismissed: (_) => repo.deleteEntry(entry.id),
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
