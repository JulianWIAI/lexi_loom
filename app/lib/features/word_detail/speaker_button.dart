/// Speaker button widget for text-to-speech playback.
///
/// Shows an icon button that speaks [text] in [langCode] when tapped.  If the
/// language voice is not installed on the device, the button shows a [SnackBar]
/// with guidance on how to install it; it never crashes.
///
/// Used on the word detail screen: on the headword (via [PosSectionWidget]),
/// on each language card (via [LanguageCard]), and on the example sentence
/// (via [ExampleTile]).
///
/// Architecture position: features/word_detail layer — leaf widget, no state.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_providers.dart';
import '../../services/tts_provider.dart';
import '../../services/tts_service.dart';

/// An icon button that speaks [text] in [langCode] via [TtsService].
///
/// [semanticsLabel] is used for the button tooltip and screen-reader label.
/// When omitted it defaults to 'Speak'.
class SpeakerButton extends ConsumerWidget {
  /// Creates a speaker button.
  const SpeakerButton({
    super.key,
    required this.text,
    required this.langCode,
    this.semanticsLabel,
    this.iconSize,
  });

  /// The text to speak.  Should be the word or sentence in [langCode].
  final String text;

  /// BCP-47 language code that determines which TTS voice is used.
  final String langCode;

  /// Tooltip and screen-reader label for the button.  Defaults to 'Speak'.
  final String? semanticsLabel;

  /// Icon size in logical pixels.  Defaults to the theme icon size.
  final double? iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String label = semanticsLabel ?? 'Speak';

    return IconButton(
      icon: const Icon(Icons.volume_up),
      iconSize: iconSize,
      tooltip: label,
      // Provide an accessible label even when no visual text is nearby.
      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      onPressed: () => _onTap(context, ref),
    );
  }

  /// Attempts to speak [text] and handles the unavailable-voice case.
  Future<void> _onTap(BuildContext context, WidgetRef ref) async {
    final TtsService tts = ref.read(ttsProvider);
    final double rate = ref.read(speechRateProvider).asData?.value ?? 0.5;

    // Check voice availability before speaking.
    final bool available = await tts.isLanguageAvailable(langCode);
    if (!available) {
      // The widget might have been unmounted while awaiting; guard before
      // calling ScaffoldMessenger which needs a live BuildContext.
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No voice installed for ${langCode.toUpperCase()}. '
            'Install it in Settings > Accessibility > Text-to-speech.',
          ),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    await tts.speak(text, langCode, rate: rate);
  }
}
