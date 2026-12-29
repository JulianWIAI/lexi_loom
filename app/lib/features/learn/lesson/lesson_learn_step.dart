/// Learn-step widget for the lesson flow.
///
/// Displays one flippable word card at a time. The front shows the headword
/// and the back shows its meaning. The last card offers "Start Quiz".
/// Progress is shown as a linear bar at the top of the card.
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/kana_to_romaji.dart';
import '../../../data/script_display_provider.dart';
import '../../../data/word_display_provider.dart';
import '../../../l10n/app_localizations.dart';
import '../../word_detail/script_display.dart';
import '../../word_detail/word_meaning.dart';
import '../path/path_word.dart';
import 'lesson_flow_notifier.dart';
import 'lesson_flow_state.dart';

/// Shows a single learn card and a Next / Start Quiz button.
class LessonLearnStep extends ConsumerWidget {
  /// Creates the learn step.
  const LessonLearnStep({super.key, required this.state});

  /// Current learning state (provides [wordIndex] and [totalWords]).
  final LessonLearning state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final args = ref.read(lessonArgsProvider);
    final PathWord word = args.words[state.wordIndex];
    final bool isChecked = state.checkedWordIds.contains(word.lemmaId);

    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final String? latinText =
        word.romaji ??
        (args.language == 'ja' && word.reading != null
            ? kanaToRomaji(word.reading!)
            : null);
    final String displayText = scriptDisplayText(
      nativeText: word.text,
      latinText: latinText,
      displayMode: displayMode,
    );
    final String? latinSubtitle = scriptDisplaySubtitle(
      nativeText: word.text,
      latinText: latinText,
      displayMode: displayMode,
    );

    final bool isPair =
        (ref.watch(wordDisplayProvider).asData?.value ?? kWordDisplayDefault) ==
        kWordDisplayPair;
    final WordMeaning meaning = resolveWordMeaning(
      translation: word.translation,
      definition: word.definition,
      mode: isPair ? kWordDisplayPair : kWordDisplayFocused,
    );

    return Column(
      children: [
        // ── Progress bar ───────────────────────────────────────────────────
        LinearProgressIndicator(
          value: (state.wordIndex + 1) / state.totalWords,
          minHeight: 4,
        ),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // ── Word counter ─────────────────────────────────────────
                Text(
                  '${state.wordIndex + 1} / ${state.totalWords}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),

                // ── Word card ────────────────────────────────────────────
                Card(
                  elevation: 2,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () =>
                        ref.read(lessonFlowProvider.notifier).flipLearnCard(),
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (child, animation) =>
                            FadeTransition(opacity: animation, child: child),
                        child: state.isFlipped
                            ? Column(
                                key: const ValueKey<String>('meaning'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Word + Definition shows the word above its
                                  // meaning so the card is a complete pairing.
                                  if (isPair) ...[
                                    Text(
                                      displayText,
                                      key: const ValueKey<String>(
                                        'lesson-pair-word',
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                    if (latinSubtitle != null)
                                      Text(
                                        latinSubtitle,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (meaning.primary != null)
                                    Text(
                                      meaning.primary!,
                                      key: const ValueKey<String>(
                                        'lesson-meaning-primary',
                                      ),
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                  if (meaning.secondary != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      meaning.secondary!,
                                      key: const ValueKey<String>(
                                        'lesson-meaning-secondary',
                                      ),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                  if (word.categoryName != null) ...[
                                    const SizedBox(height: 12),
                                    Chip(
                                      label: Text(
                                        word.categoryName!,
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : Column(
                                key: const ValueKey<String>('headword'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    displayText,
                                    style: theme.textTheme.displaySmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (latinSubtitle != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      latinSubtitle,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                  if (word.pos.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      word.pos,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: 24),
                                  const Divider(),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),
                Text(
                  l10n.lessonCardFlipHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),

                if (state.isFlipped) ...[
                  OutlinedButton.icon(
                    onPressed: state.isSavingWord || isChecked
                        ? null
                        : () async {
                            try {
                              await ref
                                  .read(lessonFlowProvider.notifier)
                                  .markCurrentWordLearned();
                            } catch (error) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    l10n.lessonMarkLearnedFailed(
                                      error.toString(),
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                    icon: state.isSavingWord
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            isChecked
                                ? Icons.check_circle_outline
                                : Icons.playlist_add_check,
                          ),
                    label: Text(
                      state.isSavingWord
                          ? l10n.lessonSavingWord
                          : isChecked
                          ? l10n.lessonWordLearned
                          : l10n.lessonMarkWordLearned,
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const SizedBox(height: 12),

                // ── Next / Start Quiz button ──────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: state.isSavingWord
                        ? null
                        : () => ref
                              .read(lessonFlowProvider.notifier)
                              .advanceLearn(),
                    child: Text(
                      state.isLastWord
                          ? l10n.lessonStartQuiz
                          : l10n.lessonNextWord,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
