/// Widget that displays one headword entry in the Browse list.
///
/// Shows the headword text in body-large style. When the headword has more
/// than one part of speech, small POS labels are shown below the main text.
/// Uses [ListTile] to ensure a minimum 48 dp touch target (Material spec).
///
/// Architecture position: features/browse layer — rendered by [BrowseScreen]'s
/// [ListView.builder].
library;

import 'package:flutter/material.dart';

import '../../data/models/headword.dart';

/// List tile for one headword in the A-Z browse list.
class HeadwordTile extends StatelessWidget {
  /// Creates a headword tile.
  ///
  /// [headword] provides the display text, POS list and core flag.
  /// [onTap] is called when the user taps the tile.
  const HeadwordTile({super.key, required this.headword, required this.onTap});

  /// The headword to display.
  final Headword headword;

  /// Callback invoked when the tile is tapped.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    // Build the optional subtitle only when there are multiple POS entries.
    // A single-POS word does not need the subtitle row.
    Widget? subtitle;
    if (headword.posList.length > 1) {
      subtitle = Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Wrap(
          spacing: 4,
          children: [
            for (final String pos in headword.posList)
              Text(
                pos,
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      );
    }

    return Semantics(
      // Announce the full headword with POS list to screen readers.
      label: headword.posList.length > 1
          ? '${headword.text}, ${headword.posList.join(', ')}'
          : headword.text,
      button: true,
      child: ListTile(
        // ListTile guarantees a minimum 48 dp touch target.
        title: Text(headword.text, style: textTheme.bodyLarge),
        subtitle: subtitle,
        onTap: () {
          // Ignore taps that arrive while a route is being pushed above this
          // one. ModalRoute.isCurrent becomes false as soon as the navigator
          // adds a new route, preventing double-navigation on rapid taps.
          if (ModalRoute.of(context)?.isCurrent == false) return;
          onTap();
        },
        dense: false,
      ),
    );
  }
}
