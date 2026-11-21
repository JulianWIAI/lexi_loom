/// Pure-Dart sense-group merger; no DB access.
///
/// Groups concepts by Jaccard similarity of their translation sets across
/// the selected target languages. Concepts that share >= [kJaccardThreshold]
/// of their translations are merged into one [SenseGroup].
/// Concepts with no translation in any target language are merged into one
/// final "no direct translation" group.
///
/// kJaccardThreshold = 0.6 (named constant, must be tuned on real packs;
/// see docs/decisions-app.md).
///
/// Architecture position: data/repositories layer — called by
/// [SqliteWordDetailRepository] to assemble [PosSection]s.
library;

import '../models/concept_info.dart';
import '../models/example_sentence.dart';
import '../models/sense_group.dart';
import '../models/translation.dart';
import '../../core/text_utils.dart';

/// Jaccard similarity threshold for merging two concepts into one sense group.
///
/// Concepts A and B are merged when:
///   |translations(A) ∩ translations(B)| / |translations(A) ∪ translations(B)|
///   >= kJaccardThreshold
///
/// Value 0.6 is a placeholder; tune against real production packs in Phase 1B
/// (see docs/decisions-app.md §2026-11-18).
const double kJaccardThreshold = 0.6;

/// Maximum number of English glosses joined into a [SenseGroup] label.
const int _kMaxGlossesInLabel = 3;

/// Label used for the no-translation catch-all group.
const String _kNoTranslationLabel = 'No direct translation';

// ── Private value type ────────────────────────────────────────────────────────

/// Accumulator used during translation deduplication in [SenseMerger._buildGroup].
///
/// Tracks one distinct target lemma and how many concepts supported it.
/// [supportCount] increments each time the same [lemmaId]/text key is seen
/// across member concepts; it drives the final sort order.
class _DedupeEntry {
  /// Creates a deduplicate entry.
  _DedupeEntry({required this.translation, required this.supportCount});

  /// The first [Translation] seen for this dedup key (carries display data).
  final Translation translation;

  /// Number of member concepts that produced a translation with this key.
  final int supportCount;
}

/// Merges a list of concepts into [SenseGroup]s based on translation overlap.
///
/// This class is stateless — create a temporary instance per [merge] call or
/// call it directly as a static-method equivalent via [SenseMerger().merge].
class SenseMerger {
  /// Groups [concepts] into [SenseGroup]s.
  ///
  /// [concepts] is the ordered list of concepts for one lemma row.
  /// [translsByConceptId] maps concept ID → list of translations across all
  /// selected target languages for that concept.
  /// [exampleByConceptId] maps concept ID → best example sentence (or null).
  ///
  /// Returns an ordered list of [SenseGroup]s:
  ///   1. Translated groups, sorted by their minimum sense_rank-equivalent
  ///      (the index of the first concept in [concepts] that belongs to this
  ///      group, since [concepts] is already in sense_rank order).
  ///   2. The no-translation group at the end (if any untranslated concepts).
  List<SenseGroup> merge(
    List<ConceptInfo> concepts,
    Map<int, List<Translation>> translsByConceptId,
    Map<int, ExampleSentence?> exampleByConceptId,
  ) {
    if (concepts.isEmpty) return const [];

    // ── Step 1: partition into translated and untranslated concepts ──────────
    final List<ConceptInfo> translated = [];
    final List<ConceptInfo> untranslated = [];

    for (final ConceptInfo c in concepts) {
      final List<Translation>? transl = translsByConceptId[c.id];
      if (transl != null && transl.isNotEmpty) {
        translated.add(c);
      } else {
        untranslated.add(c);
      }
    }

    // ── Step 2: union-find on translated concepts ────────────────────────────
    // parent[i] is the root of concept translated[i] in the union-find tree.
    final List<int> parent = List<int>.generate(translated.length, (i) => i);

    int find(int i) {
      // Path-compression: point each node directly to the root.
      while (parent[i] != i) {
        parent[i] = parent[parent[i]];
        i = parent[i];
      }
      return i;
    }

    void union(int i, int j) {
      final int ri = find(i);
      final int rj = find(j);
      if (ri != rj) parent[ri] = rj;
    }

    // For each pair, compute Jaccard and merge if above threshold.
    for (int i = 0; i < translated.length; i++) {
      for (int j = i + 1; j < translated.length; j++) {
        final double jaccard = _jaccard(
          translsByConceptId[translated[i].id] ?? const [],
          translsByConceptId[translated[j].id] ?? const [],
        );
        if (jaccard >= kJaccardThreshold) {
          union(i, j);
        }
      }
    }

    // ── Step 3: build groups from union-find result ──────────────────────────
    // Map from root index → list of member indices (preserving original order).
    final Map<int, List<int>> groups = {};
    for (int i = 0; i < translated.length; i++) {
      final int root = find(i);
      groups.putIfAbsent(root, () => []).add(i);
    }

    // Sort group roots by the smallest member index (preserves sense_rank order).
    final List<int> sortedRoots = groups.keys.toList()
      ..sort((a, b) {
        final int minA = groups[a]!.reduce((x, y) => x < y ? x : y);
        final int minB = groups[b]!.reduce((x, y) => x < y ? x : y);
        return minA.compareTo(minB);
      });

    final List<SenseGroup> result = [];

    for (final int root in sortedRoots) {
      final List<int> memberIndices = groups[root]!;
      final List<ConceptInfo> memberConcepts = memberIndices
          .map((i) => translated[i])
          .toList();

      result.add(
        _buildGroup(
          memberConcepts,
          translsByConceptId,
          exampleByConceptId,
          isNoTranslation: false,
        ),
      );
    }

    // ── Step 4: append no-translation group at the end ───────────────────────
    if (untranslated.isNotEmpty) {
      result.add(
        _buildGroup(
          untranslated,
          translsByConceptId,
          exampleByConceptId,
          isNoTranslation: true,
        ),
      );
    }

    return result;
  }

  // ── Private helpers ─────────────────────────────────────────────────────────

  /// Builds one [SenseGroup] from [members].
  ///
  /// Translations are deduplicated per language by [Translation.lemmaId]
  /// (falling back to `lower(lemmaText)` when the ID is absent).  When the
  /// same target lemma is linked by multiple concepts, only one entry is kept;
  /// the [_DedupeEntry.supportCount] records how many concepts supported it.
  /// The final list per language is sorted: support-count descending, then
  /// freq_rank ascending (lower rank = more frequent).
  SenseGroup _buildGroup(
    List<ConceptInfo> members,
    Map<int, List<Translation>> translsByConceptId,
    Map<int, ExampleSentence?> exampleByConceptId, {
    required bool isNoTranslation,
  }) {
    final String label = isNoTranslation
        ? _kNoTranslationLabel
        : _buildLabel(members);

    // Accumulate translations per language, deduplicating by lemmaId/text.
    // byLangByKey: lang → (dedupeKey → _DedupeEntry)
    final Map<String, Map<String, _DedupeEntry>> byLangByKey = {};

    for (final ConceptInfo c in members) {
      final List<Translation> transl = translsByConceptId[c.id] ?? const [];
      for (final Translation t in transl) {
        // Use lemmaId when available; fall back to lowercased text to handle
        // translations built from fixture data that pre-dates the lemmaId field.
        final String key = t.lemmaId != null
            ? 'id_${t.lemmaId}'
            : 'text_${t.lemmaText.toLowerCase()}';
        final langMap = byLangByKey.putIfAbsent(t.langCode, () => {});
        final existing = langMap[key];
        langMap[key] = existing == null
            ? _DedupeEntry(translation: t, supportCount: 1)
            : _DedupeEntry(
                translation: existing.translation,
                supportCount: existing.supportCount + 1,
              );
      }
    }

    // Sort entries per language: highest support count first, then by
    // freq_rank ascending (nulls last) so the most-established translation
    // appears at the top of the card.
    final Map<String, List<Translation>> byLang = {};
    for (final MapEntry<String, Map<String, _DedupeEntry>> langEntry
        in byLangByKey.entries) {
      final List<_DedupeEntry> entries = langEntry.value.values.toList()
        ..sort((a, b) {
          final int cmp = b.supportCount.compareTo(a.supportCount);
          if (cmp != 0) return cmp;
          final int? rA = a.translation.freqRank;
          final int? rB = b.translation.freqRank;
          if (rA == null && rB == null) return 0;
          if (rA == null) return 1;
          if (rB == null) return -1;
          return rA.compareTo(rB);
        });
      byLang[langEntry.key] = [for (final e in entries) e.translation];
    }

    // Pick the first non-null example across member concepts.
    ExampleSentence? example;
    for (final ConceptInfo c in members) {
      example = exampleByConceptId[c.id];
      if (example != null) break;
    }

    // Extract up to 3 English headword texts for the englishGloss vocab key.
    // byLang['en'] is populated only when the English pack was included in the
    // query (see SqliteWordDetailRepository Step 4).  Translations are already
    // sorted (support-count desc, freq_rank asc) so the most useful word leads.
    final List<String> englishHeadwords = byLang['en']
            ?.take(3)
            .map((t) => t.lemmaText)
            .toList() ??
        const [];

    return SenseGroup(
      conceptIds: {for (final c in members) c.id},
      label: label,
      englishHeadwords: englishHeadwords,
      translationsByLang: byLang,
      example: example,
      isNoTranslation: isNoTranslation,
    );
  }

  /// Builds a display label from up to [_kMaxGlossesInLabel] English glosses.
  String _buildLabel(List<ConceptInfo> concepts) {
    final List<String> glosses = concepts
        .map((c) => c.glossEn)
        .whereType<String>()
        .take(_kMaxGlossesInLabel)
        .toList();
    if (glosses.isEmpty) return concepts.first.stableKey;
    return glosses.join(', ');
  }

  /// Computes the Jaccard similarity between two translation sets.
  ///
  /// Normalises each translation text via [TextUtils.stripAccents] before
  /// comparison so that accented variants are treated as equivalent.
  /// Returns 0.0 when both sets are empty (identical, but uninformative).
  double _jaccard(List<Translation> a, List<Translation> b) {
    if (a.isEmpty && b.isEmpty) return 0.0;

    // Normalise: strip accents on lemmaText for language-agnostic comparison.
    final Set<String> setA = {
      for (final t in a) '${t.langCode}:${TextUtils.stripAccents(t.lemmaText)}',
    };
    final Set<String> setB = {
      for (final t in b) '${t.langCode}:${TextUtils.stripAccents(t.lemmaText)}',
    };

    // Intersection and union sizes.
    final int intersectionSize = setA.intersection(setB).length;
    final int unionSize = setA.union(setB).length;

    // Guard against divide-by-zero (should not happen since at least one set
    // is non-empty after the early-return above).
    if (unionSize == 0) return 0.0;
    return intersectionSize / unionSize;
  }
}
