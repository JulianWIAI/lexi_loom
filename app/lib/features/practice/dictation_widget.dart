/// Dictation widget for the vocabulary practice feature.
///
/// The app speaks the foreign headword automatically when the card is first
/// shown and whenever the item changes.  The user types what they heard; the
/// [TypingComparator] evaluates the input and returns
/// [SessionAnswer.correct], [SessionAnswer.close] (one typo) or
/// [SessionAnswer.wrong].  A one-typo result counts as correct for SRS.
///
/// Two replay controls are always visible:
///   • Replay — speaks again at the user's global speech rate.
///   • Slow — speaks at [kDictationSlowSpeechRate] so individual sounds are
///     easier to distinguish.
///
/// Direction is ignored: dictation always tests the foreign word regardless of
/// the session direction, because the user is listening and writing what they
/// hear, not translating.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database.dart';
import '../../l10n/app_localizations.dart';
import '../../services/tts_provider.dart';
import '../../services/tts_service.dart';
import 'session_item.dart';

/// Dictation-mode card for one [SessionItem].
///
/// Auto-plays TTS on mount and on item change.
class DictationWidget extends ConsumerStatefulWidget {
  /// Creates a dictation widget.
  const DictationWidget({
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
  ConsumerState<DictationWidget> createState() => _DictationWidgetState();
}

class _DictationWidgetState extends ConsumerState<DictationWidget> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Delay until the first frame so the widget tree is fully mounted before
    // the async TTS call runs.
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak(slow: false));
  }

  @override
  void didUpdateWidget(DictationWidget old) {
    super.didUpdateWidget(old);
    if (old.item.entry.id != widget.item.entry.id) {
      _ctrl.clear();
      _focus.requestFocus();
      _speak(slow: false);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Speaks the foreign headword at the requested speed.
  Future<void> _speak({required bool slow}) async {
    if (!mounted) return;
    final TtsService tts = ref.read(ttsProvider);
    final double rate = slow
        ? kDictationSlowSpeechRate
        : (ref.read(speechRateProvider).asData?.value ?? kSpeechRateDefault);
    await tts.speak(
      widget.item.entry.headwordText,
      widget.item.entry.language,
      rate: rate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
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

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Prompt card ─────────────────────────────────────────────────────
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                children: [
                  Text(
                    entry.language.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    // The foreign word is hidden; only TTS reveals it.
                    '• • •',
                    style: theme.textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  // Replay controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Normal-speed replay — 32 dp (foreign side, always).
                      IconButton(
                        icon: const Icon(Icons.volume_up),
                        iconSize: 32,
                        tooltip: l10n.practiceDictationReplay,
                        onPressed: () => _speak(slow: false),
                      ),
                      const SizedBox(width: 8),
                      // Slow-speed replay.
                      IconButton(
                        icon: const Icon(Icons.slow_motion_video_outlined),
                        tooltip: l10n.practiceDictationSlow,
                        onPressed: () => _speak(slow: true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // ── Text input ──────────────────────────────────────────────────────
          TextField(
            controller: _ctrl,
            focusNode: _focus,
            enabled: !answered,
            decoration: InputDecoration(
              hintText: l10n.practiceDictationHint,
              border: const OutlineInputBorder(),
              filled: answered,
              fillColor: feedbackColor?.withValues(alpha: 0.3),
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: answered ? null : (_) => _submit(),
            autofocus: true,
          ),
          const SizedBox(height: 16),
          // ── Feedback ────────────────────────────────────────────────────────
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
                      // Speaker shows the correct word after reveal (32 dp).
                      IconButton(
                        icon: const Icon(Icons.volume_up),
                        iconSize: 32,
                        tooltip: l10n.practiceDictationReplay,
                        onPressed: () => _speak(slow: false),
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
    final String typed = _ctrl.text.trim();
    if (typed.isEmpty) return;
    widget.onSubmit(typed);
  }
}
