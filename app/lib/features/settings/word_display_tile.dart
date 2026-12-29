/// Settings tile that chooses how words and definitions are paired.
///
/// Architecture position: features/settings layer — used by [SettingsScreen].
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../l10n/app_localizations.dart';

/// A title above an expanded dropdown with the two word-display options:
/// "Word / Definition" ([kWordDisplayFocused]) and "Word + Definition"
/// ([kWordDisplayPair]).
///
/// The dropdown spans the full width so labels wrap safely at large font
/// scales.
class WordDisplayTile extends StatelessWidget {
  /// Creates the tile; [current] is the active mode, [onChanged] receives the
  /// newly chosen mode constant.
  const WordDisplayTile({
    super.key,
    required this.current,
    required this.onChanged,
  });

  /// Currently active mode ([kWordDisplayPair] or [kWordDisplayFocused]).
  final String current;

  /// Called with the new mode when the user picks an option.
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.settingsWordDisplay, style: theme.textTheme.bodyLarge),
          Text(
            l10n.settingsWordDisplayHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          DropdownButton<String>(
            key: const ValueKey<String>('word-display-dropdown'),
            value: current,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem(
                value: kWordDisplayPair,
                child: Text(l10n.settingsWordDisplayPair),
              ),
              DropdownMenuItem(
                value: kWordDisplayFocused,
                child: Text(l10n.settingsWordDisplayFocused),
              ),
            ],
            onChanged: (String? v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}
