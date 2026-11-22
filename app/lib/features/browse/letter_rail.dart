/// Horizontal letter-index rail for the A-Z Browse screen.
///
/// Renders a compact scrollable row of letter buttons across the top of the
/// word list.  Each button shows the letter and, when [letterCounts] is
/// provided, a small count badge below it.  Tapping a letter invokes
/// [onLetterSelected] so the list can scroll to the first headword under that
/// letter.
///
/// Architecture position: features/browse layer — rendered by [BrowseScreen].
library;

import 'package:flutter/material.dart';

/// A horizontally scrolling row of letter buttons for fast A-Z navigation.
class LetterRail extends StatelessWidget {
  /// Creates a letter rail.
  ///
  /// [letters] is the ordered list of available letter characters.
  /// [onLetterSelected] is called with the tapped letter character.
  /// [activeLetter] is the letter currently visible at the top of the list;
  ///   its button is highlighted.
  /// [letterCounts] optionally maps each letter to a word count shown beneath
  ///   the letter label.  When null or when a letter has no entry, no count
  ///   is shown.
  const LetterRail({
    super.key,
    required this.letters,
    required this.onLetterSelected,
    this.activeLetter,
    this.letterCounts,
  });

  /// Available letter characters in display order.
  final List<String> letters;

  /// Called when the user taps a letter button.
  final void Function(String letter) onLetterSelected;

  /// The letter currently at the top of the visible list area; highlighted.
  final String? activeLetter;

  /// Optional map from letter to headword count shown as a small badge.
  final Map<String, int>? letterCounts;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      height: 48,
      color: colors.surfaceContainerHighest,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: letters.length,
        itemBuilder: (context, index) {
          final String letter = letters[index];
          final bool isActive = letter == activeLetter;
          final int? count = letterCounts?[letter];

          return Semantics(
            label: 'Jump to $letter',
            button: true,
            child: InkWell(
              onTap: () => onLetterSelected(letter),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 32,
                alignment: Alignment.center,
                decoration: isActive
                    ? BoxDecoration(
                        color: colors.primary.withAlpha(28),
                        borderRadius: BorderRadius.circular(8),
                      )
                    : null,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      letter.toUpperCase(),
                      style: textTheme.labelMedium?.copyWith(
                        color: isActive
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontWeight: isActive
                            ? FontWeight.w700
                            : FontWeight.normal,
                      ),
                    ),
                    if (count != null)
                      Text(
                        _formatCount(count),
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 9,
                          color: isActive
                              ? colors.primary
                              : colors.onSurfaceVariant.withAlpha(160),
                          height: 1.0,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Formats a count for display: values ≥ 1000 become "1k", "2k", etc.
  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).floor()}k';
    return '$count';
  }
}
