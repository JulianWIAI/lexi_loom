/// Abstract interface for the learning path repository.
///
/// Returns a fully-generated [LearningPath] for a given language pack.  The
/// implementation queries the pack and base databases, assembles [PathWord]
/// rows and delegates to [PathGenerator].
///
/// A null result means no pack is installed for the language or the pack
/// contains too few core words to form even one lesson.
///
/// Architecture position: features/learn/path layer — implemented by
/// [SqlitePathRepository], consumed by [pathRepositoryProvider].
library;

import 'learning_path.dart';

/// Source-of-truth for the structured learning path for one language.
abstract class PathRepository {
  /// Builds and returns the learning path for [language].
  ///
  /// Queries core vocabulary from the language pack and category data from
  /// base.db, then delegates to [PathGenerator.generate].
  ///
  /// Returns null when the pack is not installed, the pack contains no core
  /// lemmas, or the generated path would be empty (zero levels).
  Future<LearningPath?> buildPath(String language);
}
