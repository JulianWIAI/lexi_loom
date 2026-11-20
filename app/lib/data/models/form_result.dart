/// Immutable model returned by [LemmaRepository.searchForms].
///
/// A [FormResult] pairs an inflected surface form (e.g. "ran") with the
/// headword lemma it belongs to (e.g. "run").  The Browse search screen uses
/// these to show "ran → run (past tense)" entries when the user's query
/// matches a known inflection rather than a headword directly.
///
/// Architecture position: data/models layer — produced by
/// [SqliteLemmaRepository] from the optional form_index table.
library;

import 'package:flutter/foundation.dart' show immutable;

/// One hit from the form_index table: inflected form → headword lemma.
@immutable
class FormResult {
  /// Creates a form result.
  ///
  /// [form] is the inflected surface form (e.g. "ran").
  /// [lemmaId] is the primary key of the target headword lemma row.
  /// [lemmaText] is the display text of the target headword (e.g. "run").
  /// [pos] is the part of speech for this inflection relation.
  /// [features] is an optional grammatical description (e.g. "past tense").
  const FormResult({
    required this.form,
    required this.lemmaId,
    required this.lemmaText,
    required this.pos,
    this.features,
  });

  /// The inflected surface form that matched the user's query (e.g. "ran").
  final String form;

  /// Primary key of the headword lemma row this form belongs to.
  final int lemmaId;

  /// Display text of the headword lemma (e.g. "run").
  ///
  /// Joined from the lemma table at query time so the UI can show
  /// "ran → run" without a separate round-trip.
  final String lemmaText;

  /// Part of speech of this inflection relation (e.g. "verb").
  final String pos;

  /// Grammatical feature description (e.g. "past tense", "plural"), or null.
  final String? features;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormResult &&
          form == other.form &&
          lemmaId == other.lemmaId &&
          lemmaText == other.lemmaText &&
          pos == other.pos &&
          features == other.features;

  @override
  int get hashCode => Object.hash(form, lemmaId, lemmaText, pos, features);
}
