/// Riverpod providers scoped to the word detail feature.
///
/// [wordDetailProvider] fetches the full [WordDetail] for a given
/// [WordDetailArgs] and caches the result per (text, dictLang) pair.
///
/// Architecture position: features/word_detail layer — imported by
/// [WordDetailScreen].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/word_detail.dart';
import '../../data/settings_providers.dart';
import '../../data/word_detail_repository_provider.dart';
import 'word_detail_args.dart';

/// FutureProvider that loads the [WordDetail] for [args].
///
/// Throws [StateError] when the pack for the requested language is not
/// available (i.e. not installed). The word detail screen handles this error
/// state with a friendly message.
///
/// Re-fetches automatically when [targetLanguagesProvider] changes so that
/// switching target languages updates the translation cards without navigating
/// away.
final wordDetailProvider = FutureProvider.family<WordDetail, WordDetailArgs>((
  ref,
  args,
) async {
  final repo = ref.watch(wordDetailRepositoryProvider(args.dictLang));
  if (repo == null) {
    throw StateError('Pack not available for ${args.dictLang}');
  }
  // Watch target languages so the detail refreshes when the user changes them.
  final targetLangs = await ref.watch(targetLanguagesProvider.future);
  return repo.fetchWordDetail(
    text: args.text,
    langCode: args.dictLang,
    targetLangCodes: targetLangs,
  );
});
