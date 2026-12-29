/// English motif painter — neutral ink dots.
///
/// English is the pivot / UI language and carries no strong single visual
/// tradition, so its motif is minimal: an evenly-spaced grid of small
/// dots in the accent ink color.  Clean, legible, unobtrusive.
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Minimal dot-grid motif for English.
class EnMotifPainter extends MotifPainter {
  /// Creates the English motif painter.
  const EnMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const double spacing = 24.0;
    const double radius = 1.5;

    final Paint dot = Paint()
      ..color =
          const Color(0xFF1B1A17) // ink
      ..style = PaintingStyle.fill;

    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, dot);
      }
    }
  }
}
