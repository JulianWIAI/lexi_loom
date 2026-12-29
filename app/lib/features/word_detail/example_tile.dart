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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/models/example_sentence.dart';
import '../../data/script_display_provider.dart';
import '../../l10n/app_localizations.dart';
import 'latin_reading.dart';
import 'script_display.dart';
import 'speaker_button.dart';

/// Displays an [ExampleSentence] with the translation for [langCode] below it.
class ExampleTile extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String? translation = sentence.translationsByLang[langCode];
    final String mode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final TextStyle? latinStyle = textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final String? sentenceLatin = watchLatinReading(
      ref,
      sentence.text,
      dictLang,
    );
    final String sentencePrimary = scriptDisplayText(
      nativeText: sentence.text,
      latinText: sentenceLatin,
      displayMode: mode,
    );
    final String? sentenceSubtitle = scriptDisplaySubtitle(
      nativeText: sentence.text,
      latinText: sentenceLatin,
      displayMode: mode,
    );
    final String? translationLatin = translation == null
        ? null
        : watchLatinReading(ref, translation, langCode);
    final String? translationPrimary = translation == null
        ? null
        : scriptDisplayText(
            nativeText: translation,
            latinText: translationLatin,
            displayMode: mode,
          );
    final String? translationSubtitle = translation == null
        ? null
        : scriptDisplaySubtitle(
            nativeText: translation,
            latinText: translationLatin,
            displayMode: mode,
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sentence row: text (plus optional Latin line) and speaker button.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.exampleSentenceSource(dictLang.toUpperCase()),
                      style: textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(sentencePrimary, style: textTheme.bodyMedium),
                    if (sentenceSubtitle != null)
                      Text(sentenceSubtitle, style: latinStyle),
                  ],
                ),
              ),
              SpeakerButton(
                text: sentence.text,
                langCode: dictLang,
                semanticsLabel: l10n.exampleSentenceSpeak(
                  dictLang.toUpperCase(),
                ),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.exampleSentenceTranslation(langCode.toUpperCase()),
                        style: textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        translationPrimary!,
                        style: textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      if (translationSubtitle != null)
                        Text(translationSubtitle, style: latinStyle),
                    ],
                  ),
                ),
                SpeakerButton(
                  text: translation,
                  langCode: langCode,
                  semanticsLabel: l10n.exampleSentenceSpeak(
                    langCode.toUpperCase(),
                  ),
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
