/// Dutch motif painter — De Stijl / Mondrian grid.
///
/// Inspired by Piet Mondrian and the De Stijl movement (Netherlands, 1917):
/// a composition of thick black grid lines dividing the canvas into
/// rectangular fields filled with primary colors (red, blue, yellow)
/// and white/grey.
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// De Stijl / Mondrian-grid motif for Dutch.
class NlMotifPainter extends MotifPainter {
  /// Creates the Dutch motif painter.
  const NlMotifPainter();

  static const Color _sky = Color(0xFF1BA6D9);
  static const Color _red = Color(0xFFCC2222);
  static const Color _yellow = Color(0xFFF2C240);
  static const Color _black = Color(0xFF1B1A17);
  static const Color _lightGrey = Color(0xFFE8E0D8);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint grid = Paint()
      ..color = _black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    // Proportional grid lines — columns and rows as fractions of canvas size.
    final double c1 = size.width * 0.28;
    final double c2 = size.width * 0.65;
    final double r1 = size.height * 0.35;
    final double r2 = size.height * 0.68;

    // Fill rectangular blocks.
    final List<_Block> blocks = [
      _Block(0, 0, c1, r1, _sky),
      _Block(c1, 0, c2 - c1, r1, _lightGrey),
      _Block(c2, 0, size.width - c2, r2, _red),
      _Block(0, r1, c1, r2 - r1, _yellow),
      _Block(c1, r1, c2 - c1, r2 - r1, _lightGrey),
      _Block(0, r2, c2, size.height - r2, _lightGrey),
      _Block(c2, r2, size.width - c2, size.height - r2, _sky),
    ];

    for (final _Block b in blocks) {
      fill.color = b.color;
      canvas.drawRect(Rect.fromLTWH(b.x, b.y, b.w, b.h), fill);
    }

    // Draw the grid lines on top.
    canvas.drawLine(Offset(c1, 0), Offset(c1, size.height), grid);
    canvas.drawLine(Offset(c2, 0), Offset(c2, size.height), grid);
    canvas.drawLine(Offset(0, r1), Offset(size.width, r1), grid);
    canvas.drawLine(Offset(0, r2), Offset(size.width, r2), grid);

    // Outer border.
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), grid);
  }
}

/// Lightweight data class for one colored rectangle.
class _Block {
  const _Block(this.x, this.y, this.w, this.h, this.color);

  final double x, y, w, h;
  final Color color;
}
