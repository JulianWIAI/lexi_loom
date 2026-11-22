/// Trophy badge shown at the bottom of each level in the winding path view.
///
/// When [lit] is true (all lessons in the level are complete) the trophy uses
/// a gold tint and a filled icon; otherwise it uses the disabled surface colour
/// with an outlined icon so the two states are distinguishable at a glance.
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathWindingView].
library;

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// Gold used for a completed-level trophy in both light and dark modes.
///
/// A fixed colour is acceptable here because gold carries universal "success"
/// meaning and is always clearly distinct from both light and dark surfaces.
const Color _kTrophyGold = Color(0xFFD4A017);

/// Trophy icon shown at the bottom of each level.
///
/// [level] is the 1-based level number.  [lit] is true when every lesson in
/// the level has been completed.
class PathLevelTrophy extends StatelessWidget {
  /// Creates a trophy widget.
  const PathLevelTrophy({
    super.key,
    required this.level,
    required this.lit,
  });

  /// 1-based level number displayed below the icon.
  final int level;

  /// Whether all lessons in this level are complete (lights up the trophy).
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    final Color iconColor =
        lit ? _kTrophyGold : theme.colorScheme.outlineVariant;

    // Level label text, e.g. "Level 1".
    final String levelLabel = l10n.learnPathLevel(level);

    // A glowing aura behind the lit trophy: a soft radial BoxShadow on a
    // slightly oversized circle container.  The glow is suppressed for unlit
    // trophies so only completed levels draw the eye.
    // Container is sized to exactly hold the 32dp icon.  The BoxShadow's
    // blurRadius extends the glow visually beyond the container bounds without
    // affecting layout, so no overflow is introduced.
    final Widget iconWidget = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: lit
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _kTrophyGold.withAlpha(90),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ],
            )
          : null,
      child: Icon(
        lit ? Icons.emoji_events_rounded : Icons.emoji_events_outlined,
        size: 32,
        color: iconColor,
      ),
    );

    return Semantics(
      // Describe the trophy state so screen readers understand progress.
      label: lit
          ? '$levelLabel — complete'
          : '$levelLabel — in progress',
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            const SizedBox(height: 2),
            Text(
              levelLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
