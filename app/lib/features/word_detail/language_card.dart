/// Widget that displays translations and an example for one target language.
///
/// One [LanguageCard] appears per selected target language on the word detail
/// screen. It shows the translated word(s) with article/gender and an example
/// sentence when available. If the [SenseGroup.isNoTranslation] flag is set,
/// the card shows "No direct translation found" per CLAUDE.md §6 rule 10.
///
/// Architecture position: features/word_detail layer — rendered by
/// [PosSectionWidget] for each target language.
library;

import 'package:flutter/material.dart';

import '../../data/models/sense_group.dart';
import '../../data/models/translation.dart';
import 'example_tile.dart';

/// Displays translations and an example sentence for one target language.
class LanguageCard extends StatelessWidget {
  /// Creates a language card.
  ///
  /// [langCode] is the BCP-47 code of the target language.
  /// [senseGroup] is the currently selected sense group.
  const LanguageCard({
    super.key,
    required this.langCode,
    required this.senseGroup,
  });

  /// BCP-47 code of the target language shown in this card (e.g. 'de').
  final String langCode;

  /// The sense group whose translations and example are shown.
  final SenseGroup senseGroup;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;

    final List<Translation> translations =
        senseGroup.translationsByLang[langCode] ?? const [];

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Language label row.
            Text(
              langCode.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),

            // Translation content — or no-translation notice.
            if (senseGroup.isNoTranslation || translations.isEmpty)
              Text(
                'No direct translation found',
                style: textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: colors.onSurfaceVariant,
                ),
                semanticsLabel: 'No direct translation found',
              )
            else
              _buildTranslations(context, translations),

            // Example sentence with its translation in this card's language.
            // ExampleTile looks up translationsByLang[langCode]; hidden when
            // the example itself is absent.
            if (senseGroup.example != null) ...[
              const SizedBox(height: 8),
              ExampleTile(sentence: senseGroup.example!, langCode: langCode),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds the row of translation words with article and gender.
  Widget _buildTranslations(
    BuildContext context,
    List<Translation> translations,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    // Show comma-separated translations; include article when present.
    final String display = translations
        .map((t) {
          if (t.article != null) return '${t.article} ${t.lemmaText}';
          return t.lemmaText;
        })
        .join(', ');

    return Text(
      display,
      style: textTheme.titleMedium,
      semanticsLabel: 'Translation: $display',
    );
  }
}
