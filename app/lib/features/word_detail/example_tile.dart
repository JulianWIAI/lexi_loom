/// Widget that displays one example sentence and its optional translation.
///
/// Used inside [LanguageCard] to show a sentence demonstrating the headword
/// in context. The translation (if available) is shown below in a lighter
/// text style.
///
/// Architecture position: features/word_detail layer — leaf widget, no state.
library;

import 'package:flutter/material.dart';

import '../../data/models/example_sentence.dart';

/// Displays an [ExampleSentence] with the translation for [langCode] below it.
class ExampleTile extends StatelessWidget {
  /// Creates an example tile.
  ///
  /// [sentence] must not be null; callers must guard against null before
  /// constructing this widget.
  /// [langCode] is the BCP-47 code of the language whose translation to show
  /// (e.g. 'de' for the German LanguageCard). When no translation is available
  /// for [langCode], the translation row is omitted entirely.
  const ExampleTile({
    super.key,
    required this.sentence,
    required this.langCode,
  });

  /// The example sentence to display.
  final ExampleSentence sentence;

  /// BCP-47 code of the target language shown by the enclosing [LanguageCard].
  ///
  /// Used to look up [ExampleSentence.translationsByLang] for this language.
  final String langCode;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    final String? translation = sentence.translationsByLang[langCode];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Source-language sentence in body style.
          Text(sentence.text, style: textTheme.bodyMedium),
          // Translation in the card language; only shown when present.
          if (translation != null) ...[
            const SizedBox(height: 2),
            Text(
              translation,
              style: textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
