/// Vertical letter-index strip widget for the A-Z Browse screen.
///
/// Renders a narrow column of letter labels on the right side of the screen.
/// Touch and drag gestures detect which letter the finger is over and invoke
/// [onLetterSelected]. While dragging, a large letter bubble is displayed
/// centered on screen as feedback.
///
/// Architecture position: features/browse layer — rendered as a fixed-width
/// side widget inside [BrowseScreen].
library;

import 'package:flutter/material.dart';

/// A vertical strip of letter labels for fast scrolling.
///
/// 24 dp wide. Responds to taps and vertical drags.
class LetterStrip extends StatefulWidget {
  /// Creates a letter strip.
  ///
  /// [letters] is the list of available letter characters (e.g. ['a','b',…]).
  /// [onLetterSelected] is called with the tapped/dragged-to letter character.
  const LetterStrip({
    super.key,
    required this.letters,
    required this.onLetterSelected,
  });

  /// Available letter characters in display order (A-Z for most languages).
  final List<String> letters;

  /// Called whenever the user taps or drags to a letter.
  final void Function(String letter) onLetterSelected;

  @override
  State<LetterStrip> createState() => _LetterStripState();
}

class _LetterStripState extends State<LetterStrip> {
  /// Letter currently highlighted during a drag, or null when not dragging.
  String? _activeLetter;

  // ── Geometry helpers ────────────────────────────────────────────────────────

  /// Returns the letter character at the given [localY] position within the
  /// strip, clamped to the available [letters] range.
  String? _letterAtY(double localY, double totalHeight) {
    if (widget.letters.isEmpty) return null;
    final double itemHeight = totalHeight / widget.letters.length;
    final int index = (localY / itemHeight).floor().clamp(
      0,
      widget.letters.length - 1,
    );
    return widget.letters[index];
  }

  void _handlePointerAt(Offset localPosition, BoxConstraints constraints) {
    final String? letter = _letterAtY(localPosition.dy, constraints.maxHeight);
    if (letter != null && letter != _activeLetter) {
      setState(() => _activeLetter = letter);
      widget.onLetterSelected(letter);
    }
  }

  void _endDrag() {
    setState(() => _activeLetter = null);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: 'Letter index, A to Z',
      child: LayoutBuilder(
        builder: (context, constraints) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handlePointerAt(d.localPosition, constraints),
          onVerticalDragStart: (d) =>
              _handlePointerAt(d.localPosition, constraints),
          onVerticalDragUpdate: (d) =>
              _handlePointerAt(d.localPosition, constraints),
          onVerticalDragEnd: (_) => _endDrag(),
          onVerticalDragCancel: _endDrag,
          child: Stack(
            children: [
              // ── Letter column ──────────────────────────────────────────────
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    for (final String letter in widget.letters)
                      Expanded(
                        child: Semantics(
                          label: 'Jump to $letter',
                          excludeSemantics: true,
                          child: Center(
                            child: Text(
                              letter.toUpperCase(),
                              style: textTheme.labelSmall?.copyWith(
                                color: _activeLetter == letter
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                fontWeight: _activeLetter == letter
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Floating letter bubble shown while dragging ────────────────
              // Rendered as an overlay attached to the strip widget; it appears
              // centred horizontally on screen at the mid-height of the strip.
              if (_activeLetter != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.center,
                      child: Material(
                        // Circular badge that floats over the list content.
                        shape: const CircleBorder(),
                        color: colors.primary,
                        elevation: 4,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Text(
                              _activeLetter!.toUpperCase(),
                              style: textTheme.headlineSmall?.copyWith(
                                color: colors.onPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
