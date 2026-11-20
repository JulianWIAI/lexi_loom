/// Riverpod provider for the related-words section of the word detail screen.
///
/// Derives lemma IDs from the already-loaded [wordDetailProvider] result
/// (via [LemmaRow.id] on each [PosSection]) to avoid a redundant DB round-trip.
/// Returns an empty list while the detail is loading, on error, or when no
/// category links exist for the current word.
///
/// Architecture position: features/word_detail layer — consumed by
/// [RelatedWordsSection].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/models/related_word_item.dart';
import '../../data/related_words_repository_provider.dart';
import '../../data/settings_providers.dart';
import 'word_detail_args.dart';
import 'word_detail_providers.dart';

/// FutureProvider that fetches related headwords for the word described by [args].
///
/// Watches [vocabModeProvider] so the list refreshes when the user switches
/// between Core and Full mode.
final relatedWordsProvider =
    FutureProvider.family<List<RelatedWordItem>, WordDetailArgs>((
      ref,
      args,
    ) async {
      // Reuse the already-loaded word detail to extract lemma IDs — no extra query.
      final detail = ref.watch(wordDetailProvider(args)).asData?.value;
      if (detail == null || detail.posSections.isEmpty) return const [];

      final repo = ref.watch(relatedWordsRepositoryProvider(args.dictLang));
      if (repo == null) return const [];

      final String vocabMode =
          ref.watch(vocabModeProvider).asData?.value ?? kVocabModeCore;

      final List<int> lemmaIds = detail.posSections
          .map((s) => s.lemmaRow.id)
          .toList();

      return repo.fetchRelatedByCategory(
        lemmaIds: lemmaIds,
        headword: detail.text,
        coreOnly: vocabMode == kVocabModeCore,
      );
    });
