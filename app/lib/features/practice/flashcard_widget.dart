/// Flashcard widget for the vocabulary practice feature.
///
/// Renders a two-sided card for the current session item.  The front face
/// shows the question side (determined by [direction]) and the back face shows
/// the answer.  The user taps "Reveal" to see the back, then taps "Correct"
/// or "Wrong" to record their answer.
///
/// Answer recording triggers [onCorrect] / [onWrong]; both auto-advance to
/// the next item in the session.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/user_database.dart';
import '../word_detail/speaker_button.dart';

/// A two-sided flashcard for one [VocabEntry].
class FlashcardWidget extends StatelessWidget {
  /// Creates a flashcard widget.
  const FlashcardWidget({
    super.key,
    required this.entry,
    required this.direction,
    required this.flipped,
    required this.onFlip,
    required this.onCorrect,
    required this.onWrong,
  });

  /// The vocabulary entry being tested.
  final VocabEntry entry;

  /// Practice direction ([kPracticeDirectionForeignFirst] or
  /// [kPracticeDirectionEnFirst]).
  final String direction;

  /// Whether the card is currently showing its back (answer) face.
  final bool flipped;

  /// Called when the user taps "Reveal".
  final VoidCallback onFlip;

  /// Called when the user taps "Correct".
  final VoidCallback onCorrect;

  /// Called when the user taps "Wrong".
  final VoidCallback onWrong;

  @override
  Widget build(BuildContext context) {
    final bool foreignFirst = direction == kPracticeDirectionForeignFirst;
    final String frontText = foreignFirst
        ? entry.headwordText
        : (entry.englishGloss.isEmpty ? '—' : entry.englishGloss);
    final String backText = foreignFirst
        ? (entry.englishGloss.isEmpty ? '—' : entry.englishGloss)
        : entry.headwordText;

    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Expanded(
            child: Card(
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: flipped ? null : onFlip,
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: flipped
                            ? _CardFace(
                                key: const ValueKey('back'),
                                text: backText,
                                label: foreignFirst
                                    ? 'English'
                                    : entry.language.toUpperCase(),
                                color: theme.colorScheme.primaryContainer,
                                // Show the sense definition as a secondary hint
                                // on the English-answer side so the user can
                                // confirm they recalled the right meaning.
                                definition: foreignFirst
                                    ? entry.senseDefinition
                                    : null,
                              )
                            : _CardFace(
                                key: const ValueKey('front'),
                                text: frontText,
                                label: foreignFirst
                                    ? entry.language.toUpperCase()
                                    : 'English',
                                color:
                                    theme.colorScheme.surfaceContainerHighest,
                                hint: 'Tap to reveal',
                              ),
                      ),
                      // Speaker always speaks the foreign word so the user
                      // can hear pronunciation regardless of which side is shown.
                      SpeakerButton(
                        text: entry.headwordText,
                        langCode: entry.language,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (!flipped)
            FilledButton.tonal(onPressed: onFlip, child: const Text('Reveal'))
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onWrong,
                    icon: const Icon(Icons.close),
                    label: const Text('Wrong'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onCorrect,
                    icon: const Icon(Icons.check),
                    label: const Text('Correct'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// One face of a flashcard (front or back).
class _CardFace extends StatelessWidget {
  const _CardFace({
    super.key,
    required this.text,
    required this.label,
    required this.color,
    this.hint,
    this.definition,
  });

  final String text;
  final String label;
  final Color color;

  /// Secondary prompt shown on the front face before the user reveals the answer.
  final String? hint;

  /// Sense definition shown below the answer on the back face.
  final String? definition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          if (hint != null) ...[
            const SizedBox(height: 16),
            Text(
              hint!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (definition != null) ...[
            const SizedBox(height: 8),
            Text(
              definition!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
