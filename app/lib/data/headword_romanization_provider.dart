/// Riverpod family provider for exact headword Latin readings.
///
/// The reading is loaded from the language pack for translator output,
/// vocabulary rows, and flashcards.
///
/// Architecture position: data layer — resolves a reading through the
/// language-specific lemma repository.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lemma_repository_provider.dart';

/// Resolves the pack-provided romanization for an exact headword.
///
/// Returns null while the pack is unavailable or when the lemma has no Latin
/// reading.
final headwordRomanizationProvider = FutureProvider.autoDispose
    .family<String?, ({String text, String langCode})>((ref, args) async {
      final repo = ref.watch(lemmaRepositoryProvider(args.langCode));
      if (repo == null) return null;
      return repo.romanizationForText(args.text);
    });
