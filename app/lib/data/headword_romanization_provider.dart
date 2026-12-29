/// Riverpod family provider that resolves a pack-stored Latin romanization for
/// an exact headword in a given language.
///
/// Used by the translate screen to show a Latin hint below the target-language
/// output when the translated word matches a headword in the installed pack.
/// Returns null when the pack is unavailable or the lemma has no Latin reading.
///
/// Architecture position: data layer — delegates to
/// [LemmaRepository.romanizationForText] on the target-language pack.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lemma_repository_provider.dart';

/// Resolves the pack-provided romanization for an exact headword.
///
/// [args] is a record of [text] (the headword display form) and [langCode]
/// (BCP-47 language code). Returns null while the pack is unavailable or when
/// the lemma has no Latin reading in the [romaji] column.
final headwordRomanizationProvider =
    FutureProvider.autoDispose
        .family<String?, ({String text, String langCode})>((ref, args) async {
          final repo = ref.watch(lemmaRepositoryProvider(args.langCode));
          if (repo == null) return null;
          return repo.romanizationForText(args.text);
        });
