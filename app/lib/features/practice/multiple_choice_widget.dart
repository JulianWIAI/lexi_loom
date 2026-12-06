/// Multiple-choice widget for the vocabulary practice feature.
///
/// Displays the question (a word or gloss depending on [direction]) and four
/// option buttons built from [item.choiceOptions].  Tapping an option calls
/// [onSelect]; the widget then shows color feedback (green = correct,
/// red = wrong) and reveals the [onNext] button.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/user_database.dart';
import '../word_detail/speaker_button.dart';
import 'session_item.dart';

/// A multiple-choice question card for one [SessionItem].
///
/// Stateful to manage the local `selectedEntryId` for feedback display.
class MultipleChoiceWidget extends StatefulWidget {
  /// Creates a multiple-choice widget.
  const MultipleChoiceWidget({
    super.key,
    required this.item,
    required this.direction,
    required this.onSelect,
    required this.onNext,
  });

  /// The current session item (must have [SessionItem.choiceOptions] non-empty).
  final SessionItem item;

  /// Practice direction ([kPracticeDirectionForeignFirst] or
  /// [kPracticeDirectionEnFirst]).
  final String direction;

  /// Called with the selected entry's id when the user taps an option.
  final void Function(int entryId) onSelect;

  /// Called when the user taps "Next" after feedback is shown.
  final VoidCallback onNext;

  @override
  State<MultipleChoiceWidget> createState() => _MultipleChoiceWidgetState();
}

class _MultipleChoiceWidgetState extends State<MultipleChoiceWidget> {
  /// The entry id the user tapped, or null if no answer yet.
  int? _selectedId;

  @override
  void didUpdateWidget(MultipleChoiceWidget old) {
    super.didUpdateWidget(old);
    // Reset local selection when the item changes (new question).
    if (old.item.entry.id != widget.item.entry.id) {
      _selectedId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final VocabEntry correct = widget.item.entry;
    final bool foreignFirst =
        widget.direction == kPracticeDirectionForeignFirst;

    // Question text: show the foreign word (foreign_first) or gloss (en_first).
    final String questionText = foreignFirst
        ? correct.headwordText
        : (correct.englishGloss.isEmpty ? '—' : correct.englishGloss);
    final String questionLabel = foreignFirst
        ? correct.language.toUpperCase()
        : 'English';

    // Option text: pick the other side.
    String optionText(VocabEntry e) => foreignFirst
        ? (e.englishGloss.isEmpty ? '—' : e.englishGloss)
        : e.headwordText;

    final bool answered = _selectedId != null || widget.item.isAnswered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Question card
                Card(
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          questionLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          questionText,
                          style: theme.textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        // Speaker speaks the QUESTION text in its own language.
                        // Foreign-side button is larger (32 dp) so it's easy to tap
                        // before reading the options; English side uses the default.
                        SpeakerButton(
                          text: questionText,
                          langCode: foreignFirst ? correct.language : 'en',
                          iconSize: foreignFirst ? 32 : null,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  foreignFirst
                      ? 'What does this mean?'
                      : 'How do you say this?',
                  style: theme.textTheme.titleSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                // Option buttons
                ...widget.item.choiceOptions.map((option) {
                  final bool isCorrect = option.id == correct.id;
                  final bool isSelected = _selectedId == option.id;

                  Color? bg;
                  Color? fg;
                  if (answered) {
                    if (isCorrect) {
                      bg = theme.colorScheme.primaryContainer;
                      fg = theme.colorScheme.onPrimaryContainer;
                    } else if (isSelected && !isCorrect) {
                      bg = theme.colorScheme.errorContainer;
                      fg = theme.colorScheme.onErrorContainer;
                    }
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      onPressed: answered
                          ? null
                          : () {
                              setState(() => _selectedId = option.id);
                              widget.onSelect(option.id);
                            },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: bg,
                        foregroundColor: fg,
                        disabledBackgroundColor: bg,
                        disabledForegroundColor: fg,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(
                        optionText(option),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        if (answered)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: widget.onNext,
                  child: const Text('Next'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
