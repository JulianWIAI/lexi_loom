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

/// Displays an [ExampleSentence] with an optional translation below it.
class ExampleTile extends StatelessWidget {
  /// Creates an example tile.
  ///
  /// [sentence] must not be null; a null sentence should be handled by the
  /// caller by not rendering this widget at all.
  const ExampleTile({super.key, required this.sentence});

  /// The example sentence to display.
  final ExampleSentence sentence;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Source-language sentence in body style.
          Text(sentence.text, style: textTheme.bodyMedium),
          // Translation in a lighter style; only shown when present.
          if (sentence.translationText != null) ...[
            const SizedBox(height: 2),
            Text(
              sentence.translationText!,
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
