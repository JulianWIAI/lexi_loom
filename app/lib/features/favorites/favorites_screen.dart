/// Screen showing all starred words, ordered newest-first.
///
/// Each tile shows the headword text and language badge. Swipe-to-delete
/// removes a favorite. Tapping a tile opens the word detail screen.
///
/// Architecture position: features/favorites layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/repositories/favorites_repository.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../word_detail/word_detail_args.dart';

/// Full-page favorites list.
class FavoritesScreen extends ConsumerWidget {
  /// Creates the favorites screen.
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final FavoritesRepository repo = ref.watch(favoritesRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navFavorites)),
      body: StreamBuilder<List<Favorite>>(
        stream: repo.watchAll(),
        builder: (BuildContext context, AsyncSnapshot<List<Favorite>> snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<Favorite> favorites = snap.requireData;
          if (favorites.isEmpty) {
            return Center(
              child: Text(
                l10n.favoritesEmpty,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          }
          return ListView.builder(
            itemCount: favorites.length,
            itemBuilder: (BuildContext context, int index) {
              final Favorite fav = favorites[index];
              return Dismissible(
                key: ValueKey('${fav.lang}:${fav.lemmaText}'),
                direction: DismissDirection.endToStart,
                background: _deleteBg(context),
                onDismissed: (_) => repo.remove(fav.lemmaText, fav.lang),
                child: ListTile(
                  leading: _LangBadge(lang: fav.lang),
                  title: Text(fav.lemmaText),
                  onTap: () => context.pushNamed(
                    kRouteWordDetail,
                    extra: WordDetailArgs(
                      text: fav.lemmaText,
                      dictLang: fav.lang,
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
