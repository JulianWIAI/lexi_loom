/// Abstract interface for the word detail repository.
///
/// Defines the contract for fetching all data needed to render the word detail
/// screen: lemma rows, their concepts, translations from target packs, and
/// the best available example sentence.
///
/// Architecture position: data/repositories layer — consumed by
/// [wordDetailRepositoryProvider] and [wordDetailProvider].
library;

import '../models/word_detail.dart';

/// Repository contract for fetching the full word detail for one headword.
abstract class WordDetailRepository {
  /// Fetches all data needed to render the word detail screen for [text].
  ///
  /// [text] is the headword display form (e.g. 'bank', 'Hand').
  /// [langCode] is the BCP-47 code of the dictionary language (e.g. 'en').
  /// [targetLangCodes] is the list of target languages whose translations
  /// should be shown on the word detail screen.
  ///
  /// Returns a [WordDetail] with an empty [WordDetail.posSections] when no
  /// lemma rows are found for [text] in [langCode].
  Future<WordDetail> fetchWordDetail({
    required String text,
    required String langCode,
    required List<String> targetLangCodes,
  });
}
