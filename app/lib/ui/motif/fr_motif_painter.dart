/// French motif painter — fine stripe-and-curve pattern.
///
/// Evokes French textile tradition (toile, fine linen): tight diagonal
/// stripes with a gentle S-curve running through them, like hand-drawn
/// fabric lines.  Cobalt blue on cream.
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Fine-stripe motif for French.
class FrMotifPainter extends MotifPainter {
  /// Creates the French motif painter.
  const FrMotifPainter();

  static const Color _cobalt = Color(0xFF2244B8);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stripe = Paint()
      ..color = _cobalt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    const double spacing = 12.0;
    final int count = (size.width / spacing).ceil() + 4;

    // Diagonal stripes at 45°.
    for (int i = -2; i < count; i++) {
      final double x0 = i * spacing;
      canvas.drawLine(
        Offset(x0, 0),
        Offset(x0 + size.height, size.height),
        stripe,
      );
    }

    // Overlay a gentle S-curve (sine wave) across the full width.
    final Paint curve = Paint()
      ..color = _cobalt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    const double amplitude = 20.0;
    const double period = 80.0;
    final Path path = Path();
    path.moveTo(0, size.height / 2);

    for (double x = 0; x <= size.width; x += 2) {
      final double y =
          size.height / 2 + amplitude * math.sin(x * 2 * math.pi / period);
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, curve);

    // A second offset curve for depth.
    curve.strokeWidth = 1.5;
    final Path path2 = Path();
    for (double x = 0; x <= size.width; x += 2) {
      final double y =
          size.height * 0.3 +
          amplitude * 0.6 * math.sin(x * 2 * math.pi / period + math.pi / 3);
      if (x == 0) {
        path2.moveTo(x, y);
      } else {
        path2.lineTo(x, y);
      }
    }
    canvas.drawPath(path2, curve);
  }
}
