/// Typing widget for the vocabulary practice feature.
///
/// Shows the English gloss as a prompt and asks the user to type the foreign
/// headword.  The [TypingComparator] evaluates the input and returns
/// [SessionAnswer.correct], [SessionAnswer.close] (one typo), or
/// [SessionAnswer.wrong].
///
/// After submission, feedback and the expected answer are shown.  The user
/// taps "Next" to advance.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';

import '../../data/user_database.dart';
import '../word_detail/speaker_button.dart';
import 'session_item.dart';

/// Typing-mode card for one [SessionItem].
class TypingWidget extends StatefulWidget {
  /// Creates a typing widget.
  const TypingWidget({
    super.key,
    required this.item,
    required this.onSubmit,
    required this.onNext,
  });

  /// The current session item.
  final SessionItem item;

  /// Called with the user's typed string when they tap "Check".
  final void Function(String typed) onSubmit;

  /// Called when the user taps "Next" after seeing feedback.
  final VoidCallback onNext;

  @override
  State<TypingWidget> createState() => _TypingWidgetState();
}

class _TypingWidgetState extends State<TypingWidget> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(TypingWidget old) {
    super.didUpdateWidget(old);
    // Clear the field when the item changes (new question).
    if (old.item.entry.id != widget.item.entry.id) {
      _ctrl.clear();
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final VocabEntry entry = widget.item.entry;
    final bool answered = widget.item.isAnswered;
    final SessionAnswer answer = widget.item.answer;

    // Feedback color and label.
    Color? feedbackColor;
    String feedbackLabel = '';
    if (answered) {
      switch (answer) {
        case SessionAnswer.correct:
          feedbackColor = theme.colorScheme.primaryContainer;
          feedbackLabel = 'Correct!';
        case SessionAnswer.close:
          feedbackColor = theme.colorScheme.tertiaryContainer;
          feedbackLabel = 'Almost right!';
        case SessionAnswer.wrong:
          feedbackColor = theme.colorScheme.errorContainer;
          feedbackLabel = 'Incorrect';
        case SessionAnswer.unanswered:
          break;
      }
    }

    final String prompt = entry.englishGloss.isEmpty
        ? entry.headwordText
        : entry.englishGloss;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Prompt card
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(
                    'Translate to ${entry.language.toUpperCase()}:',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    prompt,
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Text input
          TextField(
            controller: _ctrl,
            focusNode: _focus,
            enabled: !answered,
            decoration: InputDecoration(
              hintText: 'Type your answer',
              border: const OutlineInputBorder(),
              filled: answered,
              fillColor: feedbackColor?.withValues(alpha: 0.3),
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: answered ? null : (_) => _submit(),
            autofocus: true,
          ),
          const SizedBox(height: 16),
          // Feedback row
          if (answered) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: feedbackColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          feedbackLabel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      // Speaker so the user can hear the correct pronunciation
                      // after submitting their answer.
                      SpeakerButton(
                        text: entry.headwordText,
                        langCode: entry.language,
                      ),
                    ],
                  ),
                  if (answer != SessionAnswer.correct)
                    Text(
                      'Expected: ${entry.headwordText}',
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: widget.onNext, child: const Text('Next')),
          ] else
            FilledButton(onPressed: _submit, child: const Text('Check')),
        ],
      ),
    );
  }

  void _submit() {
    final typed = _ctrl.text.trim();
    if (typed.isEmpty) return;
    widget.onSubmit(typed);
  }
}
