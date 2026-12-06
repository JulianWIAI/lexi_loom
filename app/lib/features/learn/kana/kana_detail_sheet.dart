/// Bottom sheet showing detail for one kana character.
///
/// Displays the character at large size, its romaji, the memory hint, a list
/// of characters it is commonly confused with, and a TTS speaker button.
///
/// The TTS button follows the missing-voice rule from the word detail screen:
/// if the platform has no Japanese voice installed a SnackBar guides the user
/// to the system TTS settings instead of crashing.
///
/// Architecture position: features/learn/kana layer — shown as a modal bottom
/// sheet by [KanaChartScreen].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/kana_entry.dart';
import '../../../data/settings_providers.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/tts_provider.dart';
import '../../../services/tts_service.dart';

/// Modal bottom sheet with detail for one [KanaEntry].
class KanaDetailSheet extends ConsumerWidget {
  /// Creates the kana detail sheet for [entry].
  const KanaDetailSheet({super.key, required this.entry});

  /// The kana character to display.
  final KanaEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Character + romaji + speaker ──────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  entry.character,
                  style: theme.textTheme.displayMedium,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.romaji,
                        style: theme.textTheme.headlineMedium,
                      ),
                      if (entry.romajiVariants.isNotEmpty)
                        Text(
                          'also: ${entry.romajiVariants.join(', ')}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                _SpeakerButton(
                  character: entry.character,
                  onError: (String msg) =>
                      _showError(context, msg),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Memory hint ───────────────────────────────────────────────
            Text(
              l10n.kanaDetailHintLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(entry.hint, style: theme.textTheme.bodyMedium),

            // Badge when the hint has not been human-reviewed.
            if (entry.reviewStatus == 'generated') ...[
              const SizedBox(height: 4),
              Text(
                l10n.kanaDetailReviewGenerated,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],

            // ── Confused-with ─────────────────────────────────────────────
            if (entry.confusedWith.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                l10n.kanaDetailConfusedLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final String c in entry.confusedWith)
                    Chip(
                      label: Text(
                        c,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showError(BuildContext context, String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

// ── Private speaker button ────────────────────────────────────────────────────

/// Icon button that speaks the kana [character] in Japanese via TTS.
///
/// Shows a SnackBar if the Japanese TTS voice is not installed instead of
/// silently failing.
class _SpeakerButton extends ConsumerWidget {
  const _SpeakerButton({
    required this.character,
    required this.onError,
  });

  final String character;
  final void Function(String message) onError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return IconButton(
      icon: const Icon(Icons.volume_up),
      tooltip: l10n.kanaDetailSpeak,
      onPressed: () => _speak(context, ref, l10n),
    );
  }

  Future<void> _speak(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final TtsService tts = ref.read(ttsProvider);
    final double rate = ref.read(speechRateProvider).asData?.value ?? 0.5;
    final bool available = await tts.isLanguageAvailable('ja');
    if (!available) {
      onError(
        'No Japanese voice installed. Install it in '
        'Settings → Accessibility → Text-to-speech.',
      );
      return;
    }
    await tts.speak(character, 'ja', rate: rate);
  }
}
