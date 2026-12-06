/// Widget that displays one example sentence and its optional translation.
///
/// Used inside [LanguageCard] to show a sentence demonstrating the headword
/// in context. The translation (if available) is shown below in a lighter
/// text style. A speaker button lets the user hear the sentence in its source
/// language.
///
/// Architecture position: features/word_detail layer — leaf widget, no state.
library;

import 'package:flutter/material.dart';

import '../../data/models/example_sentence.dart';
import 'speaker_button.dart';

/// Displays an [ExampleSentence] with the translation for [langCode] below it.
class ExampleTile extends StatelessWidget {
  /// Creates an example tile.
  ///
  /// [sentence] must not be null; callers must guard against null before
  /// constructing this widget.
  /// [langCode] is the BCP-47 code of the language whose translation to show
  /// (e.g. 'de' for the German LanguageCard). When no translation is available
  /// for [langCode], the translation row is omitted entirely.
  /// [dictLang] is the BCP-47 code of the sentence's source language, used for
  /// TTS playback of [sentence.text].
  const ExampleTile({
    super.key,
    required this.sentence,
    required this.langCode,
    required this.dictLang,
  });

  /// The example sentence to display.
  final ExampleSentence sentence;

  /// BCP-47 code of the target language shown by the enclosing [LanguageCard].
  ///
  /// Used to look up [ExampleSentence.translationsByLang] for this language.
  final String langCode;

  /// BCP-47 code of the sentence's source language (the dictionary language).
  ///
  /// The sentence text is in this language; the speaker button uses it.
  final String dictLang;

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
          // Sentence row: text and speaker button side by side.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: Text(sentence.text, style: textTheme.bodyMedium)),
              SpeakerButton(
                text: sentence.text,
                langCode: dictLang,
                semanticsLabel: 'Speak example sentence',
                iconSize: 18,
              ),
            ],
          ),
          // Translation in the card language; only shown when present.
          // Each translation line gets its own speaker button in langCode so
          // the user can hear both the source sentence and its translation.
          if (translation != null) ...[
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    translation,
                    style: textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                SpeakerButton(
                  text: translation,
                  langCode: langCode,
                  semanticsLabel: 'Speak translation',
                  iconSize: 18,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
