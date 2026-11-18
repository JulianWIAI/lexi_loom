/// Model representing one part-of-speech section on the word detail screen.
///
/// When a headword has multiple lemma rows (e.g. the noun "bank" and the verb
/// "bank"), each row produces one [PosSection]. The word detail screen renders
/// a POS chip or badge and then the [senseGroups] for that part of speech.
///
/// Architecture position: data/models layer — stored inside [WordDetail] and
/// consumed by [PosSectionWidget].
library;

import 'package:flutter/foundation.dart';

import 'lemma_row.dart';
import 'sense_group.dart';

/// Immutable representation of one POS section in the word detail view.
@immutable
class PosSection {
  /// Creates a POS section.
  ///
  /// [pos] is the part of speech label (e.g. 'noun', 'verb').
  /// [lemmaRow] is the specific [LemmaRow] for this POS (carries IPA, gender,
  /// article, etc.).
  /// [senseGroups] is the ordered list of sense groups produced by [SenseMerger].
  const PosSection({
    required this.pos,
    required this.lemmaRow,
    required this.senseGroups,
  });

  /// Part of speech label (e.g. 'noun', 'verb', 'adj').
  final String pos;

  /// The lemma row for this POS entry (provides IPA, gender, article, etc.).
  final LemmaRow lemmaRow;

  /// Ordered list of sense groups built by [SenseMerger].
  ///
  /// Groups are sorted by the minimum sense_rank of their concepts; the
  /// no-translation group (if any) is always last.
  final List<SenseGroup> senseGroups;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PosSection &&
          runtimeType == other.runtimeType &&
          pos == other.pos &&
          lemmaRow == other.lemmaRow;

  @override
  int get hashCode => Object.hash(pos, lemmaRow);

  @override
  String toString() => 'PosSection(pos: $pos, groups: ${senseGroups.length})';
}
