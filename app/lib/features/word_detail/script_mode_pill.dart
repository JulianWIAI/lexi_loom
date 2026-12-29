/// Compact shared Native / Latin / Both display-mode control.
///
/// Architecture position: features/word_detail layer — reused by Dictionary
/// and Translate headers while persisting through [scriptDisplayProvider].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/script_display_provider.dart';
import '../../l10n/app_localizations.dart';

/// A compact pill that opens the three available script display modes.
class ScriptModePill extends ConsumerWidget {
  /// Creates a script-mode pill for the current shared preference.
  const ScriptModePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String mode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    return PopupMenuButton<String>(
      key: const ValueKey<String>('script-mode-pill'),
      tooltip: l10n.scriptModeChange,
      onSelected: (String selected) =>
          ref.read(scriptDisplayProvider.notifier).set(selected),
      itemBuilder: (BuildContext context) => [
        CheckedPopupMenuItem<String>(
          value: kScriptDisplayNative,
          checked: mode == kScriptDisplayNative,
          child: Text(l10n.settingsScriptNative),
        ),
        CheckedPopupMenuItem<String>(
          value: kScriptDisplayLatin,
          checked: mode == kScriptDisplayLatin,
          child: Text(l10n.settingsScriptLatin),
        ),
        CheckedPopupMenuItem<String>(
          value: kScriptDisplayBoth,
          checked: mode == kScriptDisplayBoth,
          child: Text(l10n.settingsScriptBoth),
        ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _label(l10n, mode),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.arrow_drop_down, size: 16),
          ],
        ),
      ),
    );
  }

  String _label(AppLocalizations l10n, String mode) => switch (mode) {
    kScriptDisplayNative => l10n.settingsScriptNative,
    kScriptDisplayLatin => l10n.settingsScriptLatin,
    _ => l10n.settingsScriptBoth,
  };
}
