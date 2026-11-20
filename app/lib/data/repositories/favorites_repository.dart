/// Repository for the user favorites table.
///
/// Wraps Drift queries behind a plain async interface so widgets never touch
/// SQL directly.  The durable key is `lemmaText + lang`; `lemmaId` is stored
/// as an optional fast-lookup cache.
///
/// Architecture position: data/repositories layer.
library;

import 'package:drift/drift.dart';

import '../user_database.dart';

/// Provides add, remove, toggle and stream operations on the favorites table.
class FavoritesRepository {
  /// Creates a repository backed by [db].
  const FavoritesRepository(this._db);

  final UserDatabase _db;

  /// Stream of all favorites, ordered newest-first.
  Stream<List<Favorite>> watchAll() =>
      (_db.select(_db.favorites)
            ..orderBy([
              (t) => OrderingTerm.desc(t.addedAt),
            ]))
          .watch();

  /// True when [lemmaText]+[lang] is in the favorites table.
  Future<bool> isFavorite(String lemmaText, String lang) async {
    final row = await (_db.select(_db.favorites)
          ..where(
            (t) =>
                t.lemmaText.equals(lemmaText) & t.lang.equals(lang),
          ))
        .getSingleOrNull();
    return row != null;
  }

  /// Stream that emits true/false whenever the favorite status changes.
  Stream<bool> watchIsFavorite(String lemmaText, String lang) =>
      (_db.select(_db.favorites)
            ..where(
              (t) =>
                  t.lemmaText.equals(lemmaText) & t.lang.equals(lang),
            ))
          .watchSingleOrNull()
          .map((row) => row != null);

  /// Adds a favorite; no-op if already present (unique constraint).
  Future<void> add(String lemmaText, String lang, {int? lemmaId}) =>
      _db
          .into(_db.favorites)
          .insertOnConflictUpdate(
            FavoritesCompanion.insert(
              lemmaText: lemmaText,
              lang: lang,
              lemmaId: Value(lemmaId),
            ),
          );

  /// Removes the favorite for [lemmaText]+[lang].
  Future<void> remove(String lemmaText, String lang) async {
    await (_db.delete(_db.favorites)
          ..where(
            (t) =>
                t.lemmaText.equals(lemmaText) & t.lang.equals(lang),
          ))
        .go();
  }

  /// Toggles the favorite for [lemmaText]+[lang].
  ///
  /// If currently a favorite, removes it; otherwise adds it.
  Future<bool> toggle(
    String lemmaText,
    String lang, {
    int? lemmaId,
  }) async {
    final bool was = await isFavorite(lemmaText, lang);
    if (was) {
      await remove(lemmaText, lang);
    } else {
      await add(lemmaText, lang, lemmaId: lemmaId);
    }
    return !was;
  }
}
