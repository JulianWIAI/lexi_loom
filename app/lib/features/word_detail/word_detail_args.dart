/// Route argument for the word detail screen.
///
/// Passed as [GoRouterState.extra] when navigating to [kRouteWordDetail].
/// Both fields are required so the detail screen always knows which word to
/// look up and in which dictionary language.
///
/// Architecture position: features/word_detail layer — created by any widget
/// that navigates to the word detail route (e.g. [HeadwordTile]).
library;

import 'package:flutter/foundation.dart';

/// Immutable argument bundle for the word detail route.
@immutable
class WordDetailArgs {
  /// Creates the route argument.
  ///
  /// [text] is the headword display form (e.g. 'bank').
  /// [dictLang] is the BCP-47 code of the dictionary language (e.g. 'en').
  const WordDetailArgs({required this.text, required this.dictLang});

  /// The headword to look up (e.g. 'bank', 'Hand').
  final String text;

  /// BCP-47 code of the dictionary language to look the word up in.
  final String dictLang;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetailArgs &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          dictLang == other.dictLang;

  @override
  int get hashCode => Object.hash(text, dictLang);

  @override
  String toString() => 'WordDetailArgs(text: $text, dictLang: $dictLang)';
}
