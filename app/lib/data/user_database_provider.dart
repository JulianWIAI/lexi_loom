/// Riverpod providers for the [UserDatabase] and its repositories.
///
/// The [UserDatabase] is opened once and shared across the app via Riverpod.
/// Repositories are created from the same database instance.
///
/// Architecture position: data layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager_provider.dart';
import 'repositories/drift_vocab_list_repository.dart';
import 'repositories/drift_vocab_repository.dart';
import 'repositories/history_repository.dart';
import 'repositories/path_progress_repository.dart';
import 'repositories/vocab_list_repository.dart';
import 'repositories/vocab_re_resolver.dart';
import 'repositories/vocab_repository.dart';
import 'user_database.dart';

/// Global provider for the shared [UserDatabase].
///
/// Kept alive for the lifetime of the [ProviderScope].
final userDatabaseProvider = Provider<UserDatabase>((_) => UserDatabase());

/// Provider for the [VocabRepository].
///
/// Backed by [DriftVocabRepository]; swap the implementation here to change
/// the backing store (e.g. for testing or a future cloud backend).
final vocabRepositoryProvider = Provider<VocabRepository>(
  (ref) => DriftVocabRepository(ref.watch(userDatabaseProvider)),
);

/// Provider for the [HistoryRepository].
final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(userDatabaseProvider)),
);

/// Provider for the [PathProgressRepository].
final pathProgressRepositoryProvider = Provider<PathProgressRepository>(
  (ref) => PathProgressRepository(ref.watch(userDatabaseProvider)),
);

/// Provider for the [VocabListRepository].
///
/// Backed by [DriftVocabListRepository]; swap the implementation here for
/// testing or a future cloud backend.
final vocabListRepositoryProvider = Provider<VocabListRepository>(
  (ref) => DriftVocabListRepository(ref.watch(userDatabaseProvider)),
);

/// FutureProvider that runs [VocabReResolver.reResolve] once after packs load.
///
/// Resolves English headwords for pre-schema-v3 vocab entries.  The operation
/// is idempotent — entries that already have senseDefinition set are skipped,
/// so subsequent launches are a cheap no-op.  The provider depends on
/// [packManagerProvider] so it only runs after packs are ready.
final vocabReResolveProvider = FutureProvider<int>((ref) async {
  // Wait for packs to be ready before attempting any pack queries.
  final packManager = await ref.watch(packManagerProvider.future);
  final db = ref.watch(userDatabaseProvider);
  return VocabReResolver(db: db, packManager: packManager).reResolve();
});
