/// Spanish motif painter — azulejo tile pattern.
///
/// Inspired by the hand-painted ceramic tiles (azulejos) found on walls and
/// floors throughout Spain and Portugal.  Each tile is a 4-petal flower
/// with four-fold symmetry; tiles are arranged in an offset grid.
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Azulejo-tile motif for Spanish.
class EsMotifPainter extends MotifPainter {
  /// Creates the Spanish motif painter.
  const EsMotifPainter();

  static const Color _vermilion = Color(0xFFE4572E);
  static const Color _cobalt = Color(0xFF2244B8);

  @override
  void paint(Canvas canvas, Size size) {
    const double tileSize = 36.0;
    final Paint fillV = Paint()
      ..color = _vermilion
      ..style = PaintingStyle.fill;
    final Paint fillC = Paint()
      ..color = _cobalt
      ..style = PaintingStyle.fill;

    final int cols = (size.width / tileSize).ceil() + 1;
    final int rows = (size.height / tileSize).ceil() + 1;

    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        final double cx = col * tileSize + (row.isOdd ? tileSize / 2 : 0.0);
        final double cy = row * tileSize;
        // Alternate fill colors in a checkerboard pattern.
        final Paint p = (col + row) % 2 == 0 ? fillV : fillC;
        _drawFlowerTile(canvas, cx, cy, tileSize * 0.42, p);
      }
    }
  }

  /// Draws a 4-petal azulejo flower centered at ([cx], [cy]).
  ///
  /// Each petal is a circular arc drawn with two curved Bézier segments,
  /// creating the characteristic rounded-petal form of azulejo tiles.
  void _drawFlowerTile(
    Canvas canvas,
    double cx,
    double cy,
    double r,
    Paint paint,
  ) {
    final Path path = Path();
    // Four petals at 0°, 90°, 180°, 270°.
    for (int i = 0; i < 4; i++) {
      final double angle = i * math.pi / 2;
      final double petalX = cx + r * math.cos(angle);
      final double petalY = cy + r * math.sin(angle);
      path.addOval(
        Rect.fromCenter(
          center: Offset(petalX, petalY),
          width: r * 1.0,
          height: r * 1.0,
        ),
      );
    }
    // Small center circle.
    path.addOval(
      Rect.fromCenter(center: Offset(cx, cy), width: r * 0.4, height: r * 0.4),
    );
    canvas.drawPath(path, paint);
  }
}
