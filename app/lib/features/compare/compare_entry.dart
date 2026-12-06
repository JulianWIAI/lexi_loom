/// Model representing one word in the compare tray.
///
/// A [CompareEntry] carries the headword text and the dictionary language it
/// was looked up in. Two entries with the same text and dictLang are
/// considered identical (see [==]).
///
/// Architecture position: features/compare layer — created by any widget that
/// adds a word to the compare tray (e.g. [WordDetailScreen]) and stored in
/// [CompareTrayNotifier].
library;

import 'package:flutter/foundation.dart';

/// Immutable identifier for one word in the compare grid.
@immutable
class CompareEntry {
  /// Creates a compare entry.
  ///
  /// [text] is the headword display form (e.g. 'bank').
  /// [dictLang] is the BCP-47 code of the dictionary language (e.g. 'en').
  const CompareEntry({required this.text, required this.dictLang});

  /// The headword display form.
  final String text;

  /// BCP-47 code of the dictionary language this headword was looked up in.
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CompareEntry &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          dictLang == other.dictLang;

  @override
  int get hashCode => Object.hash(text, dictLang);

  @override
  String toString() => 'CompareEntry($dictLang: $text)';
}
