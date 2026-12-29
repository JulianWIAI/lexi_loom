/// German motif painter — Bauhaus geometric composition.
///
/// Inspired by the Bauhaus school (Dessau, 1920s): bold primary-colored
/// geometric shapes — circles, rectangles, diagonals — arranged on a grid
/// with mathematical precision.  Palette: Bauhaus saffron (#F2A900),
/// primary red and blue used as accents.
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Bauhaus-geometry motif for German.
class DeMotifPainter extends MotifPainter {
  /// Creates the German motif painter.
  const DeMotifPainter();

  // Bauhaus palette references.
  static const Color _saffron = Color(0xFFF2A900);
  static const Color _red = Color(0xFFCC2222);
  static const Color _blue = Color(0xFF1A3A8A);
  static const Color _black = Color(0xFF1B1A17);

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.width / 6;

    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Large saffron circle — upper-left quadrant.
    fill.color = _saffron;
    canvas.drawCircle(Offset(unit, unit), unit * 0.9, fill);

    // Red filled rectangle — lower-right.
    fill.color = _red;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width - unit * 2.2,
        size.height - unit * 2.2,
        unit * 2.0,
        unit * 2.0,
      ),
      fill,
    );

    // Blue stroked circle — mid-right.
    stroke.color = _blue;
    canvas.drawCircle(
      Offset(size.width - unit * 1.0, unit * 2.5),
      unit * 0.7,
      stroke,
    );

    // Black diagonal lines — across the canvas.
    stroke.color = _black;
    stroke.strokeWidth = 1.5;
    for (int i = -2; i < 8; i++) {
      final double offset = i * unit;
      canvas.drawLine(
        Offset(offset, 0),
        Offset(offset + size.height, size.height),
        stroke,
      );
    }

    // Small black squares on the grid.
    fill.color = _black;
    for (int col = 1; col < 6; col++) {
      for (int row = 1; row < 5; row++) {
        if ((col + row) % 3 == 0) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(col * unit, row * (size.height / 4)),
              width: unit * 0.3,
              height: unit * 0.3,
            ),
            fill,
          );
        }
      }
    }

    // Saffron arc — lower-left.
    stroke.color = _saffron;
    stroke.strokeWidth = 3.0;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(unit * 0.5, size.height - unit * 0.5),
        width: unit * 3,
        height: unit * 3,
      ),
      -math.pi / 2,
      math.pi / 2,
      false,
      stroke,
    );
  }
}
