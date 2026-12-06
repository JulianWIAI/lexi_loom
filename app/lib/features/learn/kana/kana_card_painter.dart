/// Custom painters for the kana trainer card — paper texture and hanko seal.
///
/// Architecture position: features/learn/kana layer. Used by
/// [KanaTrainerScreen] to add decorative visual treatment to the character
/// card and to show a stamp seal after a correct answer.
library;

import 'package:flutter/material.dart';

// ── Layout constants ──────────────────────────────────────────────────────────

/// Gap in dp between diagonal fiber lines on the paper texture.
const double _kFiberSpacing = 12.0;

/// Stroke width of the paper fiber lines.
const double _kFiberStrokeWidth = 0.8;

/// Alpha value (0–255) for the paper fiber lines — very faint.
const int _kFiberAlpha = 12;

/// Outer radius reduction factor — the seal outer circle is 90 % of the half-width.
const double _kSealOuterFactor = 0.9;

/// Gap in dp between the outer and inner seal circles.
const double _kSealRingGap = 6.0;

/// Stroke width for the hanko seal circles and tick marks.
const double _kSealStrokeWidth = 2.0;

/// Length in dp of the inner tick marks on the hanko seal.
const double _kSealTickLength = 4.0;

// ── Paper texture ─────────────────────────────────────────────────────────────

/// Draws a subtle warm-paper texture on the kana character card background.
///
/// Paints a grid of faint diagonal fiber lines at alpha [_kFiberAlpha] using
/// the [color] (usually `onSurface`).  The lines run at 45° from bottom-left
/// to top-right at [_kFiberSpacing] dp intervals.
class KanaCardPaperPainter extends CustomPainter {
  /// Creates the painter with [color] as the fiber line color.
  const KanaCardPaperPainter(this.color);

  /// The line color — usually `Theme.of(context).colorScheme.onSurface`.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color.withAlpha(_kFiberAlpha)
      ..strokeWidth = _kFiberStrokeWidth
      ..style = PaintingStyle.stroke;

    // Draw 45° diagonal lines spanning the full card area.
    // Start from -size.height so lines cover the left edge of the card.
    for (double dx = -size.height; dx < size.width; dx += _kFiberSpacing) {
      canvas.drawLine(
        Offset(dx, 0),
        Offset(dx + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(KanaCardPaperPainter old) => old.color != color;
}

// ── Hanko seal ────────────────────────────────────────────────────────────────

/// Draws a Japanese hanko-style stamp seal — a double red circle with four
/// short inner tick marks.
///
/// Shown on the character card after a correct answer.  The seal color is a
/// fixed traditional red ([_kHankoRed]) — hanko stamps are always red in
/// Japanese practice, so this is not a theme color.
class HankoSealPainter extends CustomPainter {
  /// Creates the painter.  No parameters — the seal always uses [_kHankoRed].
  const HankoSealPainter();

  /// Traditional Japanese hanko red.  Intentionally not a theme color: hanko
  /// stamps are culturally always red.
  static const Color _kHankoRed = Color(0xFFCC2222);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double r = (size.width / 2) * _kSealOuterFactor;

    final Paint paint = Paint()
      ..color = _kHankoRed
      ..style = PaintingStyle.stroke
      ..strokeWidth = _kSealStrokeWidth;

    // Outer circle.
    canvas.drawCircle(center, r, paint);

    // Inner circle — [_kSealRingGap] dp smaller radius.
    final double innerR = r - _kSealRingGap;
    canvas.drawCircle(center, innerR, paint);

    // Four tick marks at cardinal directions (N, E, S, W), drawn from the
    // inner circle inward toward the center.
    final List<Offset> directions = [
      const Offset(0, -1), // north
      const Offset(0, 1),  // south
      const Offset(1, 0),  // east
      const Offset(-1, 0), // west
    ];

    for (final Offset dir in directions) {
      // Start point: on the inner circle edge.
      final Offset start = center + dir * innerR;
      // End point: [_kSealTickLength] dp closer to the center.
      final Offset end = center + dir * (innerR - _kSealTickLength);
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(HankoSealPainter old) => false;
}
