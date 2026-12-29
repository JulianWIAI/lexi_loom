/// Breadcrumb bar shown at the top of the word detail body when the user has
/// followed related-word links from a previous word.
///
/// Displays the chain of words visited before the current one, with a
/// first-word shortcut and an ellipsis when the chain is long. Tapping a
/// crumb pops the navigation stack back to that word in one tap.
///
/// Architecture position: features/word_detail layer — rendered by
/// [_WordDetailBody] in word_detail_screen.dart.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'word_detail_args.dart';

/// Breadcrumb navigation bar for the word detail trail.
///
/// [trail] is the list of words visited before the current screen (from
/// [WordDetailArgs.trail]). The widget is invisible when [trail] is empty.
///
/// Display rules:
///   - ≤ 3 entries: show all crumbs.
///   - > 3 entries: show first + "…" + last two, so the origin is always
///     one tap away no matter how deep the chain goes.
///
/// Tapping crumb at position [i] pops `(trail.length - i)` times, which
/// lands exactly on that word's screen in the existing navigation stack.
class WordBreadcrumb extends StatelessWidget {
  /// Creates the breadcrumb bar.
  const WordBreadcrumb({super.key, required this.trail});

  /// Words visited before the current screen, in order of first visit.
  final List<WordCrumb> trail;

  @override
  Widget build(BuildContext context) {
    if (trail.isEmpty) return const SizedBox.shrink();

    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextStyle crumbStyle = Theme.of(context).textTheme.labelMedium!
        .copyWith(color: colors.primary);
    final TextStyle ellipsisStyle = Theme.of(context).textTheme.labelMedium!
        .copyWith(color: colors.onSurfaceVariant);

    // Build the list of (index, label) pairs to display, with -1 meaning "…".
    final List<(int index, String label)> visible = _buildVisible();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int v = 0; v < visible.length; v++) ...[
              if (v > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              if (visible[v].$1 == -1)
                // Non-tappable ellipsis separator.
                Text('…', style: ellipsisStyle)
              else
                _CrumbButton(
                  label: visible[v].$2,
                  popsNeeded: trail.length - visible[v].$1,
                  style: crumbStyle,
                ),
            ],
            // Static arrow pointing toward the current word.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Icon(
                Icons.chevron_right,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Returns the (trailIndex, label) pairs to display, with index -1 for "…".
  List<(int, String)> _buildVisible() {
    if (trail.length <= 3) {
      return [for (int i = 0; i < trail.length; i++) (i, trail[i].text)];
    }
    // Long chain: first + ellipsis + last two.
    return [
      (0, trail[0].text),
      (-1, '…'),
      (trail.length - 2, trail[trail.length - 2].text),
      (trail.length - 1, trail[trail.length - 1].text),
    ];
  }
}

/// A single tappable crumb that pops [popsNeeded] route entries.
class _CrumbButton extends StatelessWidget {
  const _CrumbButton({
    required this.label,
    required this.popsNeeded,
    required this.style,
  });

  final String label;
  final int popsNeeded;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        for (int i = 0; i < popsNeeded; i++) {
          context.pop();
        }
      },
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(label, style: style),
      ),
    );
  }
}
