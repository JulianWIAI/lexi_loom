/// Riverpod providers for the [UserDatabase] and its repositories.
///
/// The [UserDatabase] is opened once and shared across the app via Riverpod.
/// Repositories are created from the same database instance.
///
/// Architecture position: data layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repositories/drift_vocab_repository.dart';
import 'repositories/history_repository.dart';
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
