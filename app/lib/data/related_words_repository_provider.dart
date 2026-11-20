/// Riverpod provider for the [RelatedWordsRepository] per dictionary language.
///
/// Returns null while [packManagerProvider] is loading or when the requested
/// language pack is not installed. The family key is the BCP-47 lang code.
///
/// Architecture position: data layer — imported by [relatedWordsProvider].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager_provider.dart';
import 'repositories/related_words_repository.dart';
import 'repositories/sqlite_related_words_repository.dart';

/// Family provider returning a [RelatedWordsRepository] for [langCode], or null.
final relatedWordsRepositoryProvider =
    Provider.family<RelatedWordsRepository?, String>((ref, langCode) {
      final pm = ref.watch(packManagerProvider).asData?.value;
      if (pm == null) return null;
      final packDb = pm.packFor(langCode);
      if (packDb == null) return null;
      return SqliteRelatedWordsRepository(
        baseDb: pm.baseDb,
        packDb: packDb,
      );
    });
