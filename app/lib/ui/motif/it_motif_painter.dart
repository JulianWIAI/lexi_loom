/// Italian motif painter — terrazzo speckle.
///
/// Terrazzo floors are ubiquitous in Italian architecture: small marble or
/// stone chips embedded in colored cement, creating a confetti-like surface.
/// This painter places random elliptical chips in plum, warm white, and
/// terracotta across the canvas.
///
/// The random layout is seeded so the same canvas size always produces
/// the same pattern (deterministic across builds).
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Terrazzo-speckle motif for Italian.
class ItMotifPainter extends MotifPainter {
  /// Creates the Italian motif painter.
  const ItMotifPainter();

  static const Color _plum = Color(0xFF8E3B9A);
  static const Color _terracotta = Color(0xFFC4552A);
  static const Color _warmWhite = Color(0xFFF0E8DC);
  static const Color _slate = Color(0xFF6A6A80);

  static const List<Color> _chips = [
    _plum,
    _terracotta,
    _warmWhite,
    _slate,
    _plum,
    _terracotta,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Fixed seed so the chip positions are identical for the same size.
    final math.Random rng = math.Random(42);
    final Paint paint = Paint()..style = PaintingStyle.fill;

    // Scatter ~120 chips across the canvas; density ≈ 1 per 300 px².
    final int count = ((size.width * size.height) / 300).clamp(40, 200).toInt();

    for (int i = 0; i < count; i++) {
      final double x = rng.nextDouble() * size.width;
      final double y = rng.nextDouble() * size.height;
      final double w = 4 + rng.nextDouble() * 8;
      final double h = 3 + rng.nextDouble() * 5;
      final double angle = rng.nextDouble() * math.pi;

      paint.color = _chips[i % _chips.length];

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        paint,
      );
      canvas.restore();
    }
  }
}
