/// Riverpod providers for the [UserDatabase] and its repositories.
///
/// The [UserDatabase] is opened once and shared across the app via Riverpod.
/// Repositories are created from the same database instance.
///
/// Architecture position: data layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repositories/favorites_repository.dart';
import 'repositories/history_repository.dart';
import 'user_database.dart';

/// Global provider for the shared [UserDatabase].
///
/// Kept alive for the lifetime of the [ProviderScope].
final userDatabaseProvider = Provider<UserDatabase>(
  (_) => UserDatabase(),
);

/// Provider for the [FavoritesRepository].
final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => FavoritesRepository(ref.watch(userDatabaseProvider)),
);

/// Provider for the [HistoryRepository].
final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(userDatabaseProvider)),
);
