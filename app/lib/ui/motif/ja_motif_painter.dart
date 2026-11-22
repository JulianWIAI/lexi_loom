/// Japanese motif painter — seigaiha (青海波) wave scales.
///
/// Seigaiha is a classical Japanese pattern of overlapping semi-circular
/// scales, resembling stylized waves or fish scales.  It appears on
/// kimono, ceramics, and architecture since the Heian period.
/// Colors: sakura pink (#E87AA0) with indigo outlines (#2B3A67).
///
/// Architecture position: ui/motif layer — registered in [LanguageTheme].
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'motif_painter.dart';

/// Seigaiha wave-scale motif for Japanese.
class JaMotifPainter extends MotifPainter {
  /// Creates the Japanese motif painter.
  const JaMotifPainter();

  static const Color _sakura = Color(0xFFE87AA0);
  static const Color _indigo = Color(0xFF2B3A67);

  @override
  void paint(Canvas canvas, Size size) {
    const double r = 22.0;       // radius of each scale semi-circle
    const double scaleW = r * 2; // full width of one scale
    const double scaleH = r;     // height of one scale (semi-circle)

    // Row step: scales overlap by half their height.
    const double rowStep = scaleH;
    // Column step: each row is offset by half a scale width.
    const double colStep = scaleW;

    final Paint fill = Paint()
      ..color = _sakura
      ..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..color = _indigo
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final int rows = (size.height / rowStep).ceil() + 2;
    final int cols = (size.width / colStep).ceil() + 2;

    // Draw from bottom to top so foreground scales overlap background ones.
    for (int row = rows; row >= 0; row--) {
      for (int col = -1; col < cols; col++) {
        final double cx = col * colStep + (row.isOdd ? colStep / 2 : 0.0);
        final double cy = row * rowStep;

        final Rect rect = Rect.fromCenter(
          center: Offset(cx, cy),
          width: scaleW,
          height: scaleW,
        );

        // Semi-circle opening downward (from π to 2π = bottom half).
        canvas.drawArc(rect, 0, math.pi, false, fill);
        canvas.drawArc(rect, 0, math.pi, false, stroke);

        // Inner concentric arc for the layered look.
        final Rect inner = Rect.fromCenter(
          center: Offset(cx, cy),
          width: scaleW * 0.6,
          height: scaleW * 0.6,
        );
        canvas.drawArc(inner, 0, math.pi, false, stroke);
      }
    }
  }
}
