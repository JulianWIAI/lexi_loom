/// Sakura petal decoration painter for the kana trainer summary screen.
///
/// Architecture position: features/learn/kana layer. Used by
/// [KanaTrainerScreen._buildSummary] as a full-bleed background decoration.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

// ── Layout constants ──────────────────────────────────────────────────────────

/// Number of blossom clusters scattered across the canvas.
const int _kBlossomCount = 40;

/// Fixed seed for the deterministic pseudo-random layout.
const int _kRandomSeed = 42;

/// Minimum blossom scale factor.
const double _kScaleMin = 0.5;

/// Scale factor range added on top of [_kScaleMin].
const double _kScaleRange = 0.8;

/// Base blossom radius in dp (before scale).
const double _kBaseRadius = 14.0;

/// Minimum alpha for blossom petals.
const int _kAlphaMin = 60;

/// Range added on top of [_kAlphaMin].
const int _kAlphaRange = 100;

/// Number of petals per blossom.
const int _kPetalCount = 5;

/// Base sakura pink — traditional cherry blossom color.
const Color _kSakuraPink = Color(0xFFFFB7C5);

/// Center dot color — slightly darker than the petal base.
const Color _kCenterDot = Color(0xFFE891A8);

/// Center dot radius as a fraction of the blossom radius.
const double _kCenterDotFraction = 0.18;

// ── Painter ───────────────────────────────────────────────────────────────────

/// Draws 40 sakura blossom clusters scattered across the canvas at fixed
/// deterministic positions.
///
/// Each blossom is a five-petal flower drawn with five small filled ellipses
/// arranged in a ring, plus a small center dot.  Petals are painted in
/// [_kSakuraPink] at varying opacities and scales for a natural, uneven look.
///
/// No animation — call repaint only when size changes (which never happens
/// for a full-screen background, so repaint is effectively never needed).
class SakuraPainter extends CustomPainter {
  /// Creates the painter.  No parameters — positions are deterministic.
  const SakuraPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Use a fixed-seed Random so the layout is identical on every paint call
    // and on every device.  This avoids storing precomputed values in fields,
    // which would require a non-const constructor.
    final math.Random rng = math.Random(_kRandomSeed);

    for (int i = 0; i < _kBlossomCount; i++) {
      final double dx = rng.nextDouble(); // normalized x in [0, 1)
      final double dy = rng.nextDouble(); // normalized y in [0, 1)
      final double scale = _kScaleMin + rng.nextDouble() * _kScaleRange;
      final int alpha = _kAlphaMin + rng.nextInt(_kAlphaRange);

      final Offset center = Offset(dx * size.width, dy * size.height);
      final double r = _kBaseRadius * scale;
      final Color petalColor = _kSakuraPink.withAlpha(alpha);

      _drawBlossom(canvas, center, r, petalColor);
    }
  }

  /// Draws a single five-petal sakura blossom at [center] with petal radius [r].
  ///
  /// Each petal is a small filled ellipse whose center is offset from [center]
  /// by half [r] along its petal direction, then rotated to face outward.  A
  /// small filled circle in [_kCenterDot] is drawn on top.
  void _drawBlossom(Canvas canvas, Offset center, double r, Color color) {
    final Paint petalPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (int i = 0; i < _kPetalCount; i++) {
      // Angle for this petal, evenly distributed around the full circle.
      final double angle = i * (2 * math.pi / _kPetalCount);

      // Offset the petal center half-way along the petal axis.
      final Offset petalCenter = center +
          Offset(math.cos(angle) * r * 0.5, math.sin(angle) * r * 0.5);

      canvas.save();
      canvas.translate(petalCenter.dx, petalCenter.dy);
      // Rotate so the petal's long axis points radially outward.
      canvas.rotate(angle);
      // Draw a tall oval: width = 50 % of r, height = 100 % of r.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: r * 0.5,
          height: r,
        ),
        petalPaint,
      );
      canvas.restore();
    }

    // Center dot in a slightly darker shade to suggest the stamen cluster.
    // Preserve the same alpha as the petal color by reading it via (a * 255).
    final int dotAlpha = (color.a * 255.0).round().clamp(0, 255);
    final Paint dotPaint = Paint()
      ..color = _kCenterDot.withAlpha(dotAlpha)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, r * _kCenterDotFraction, dotPaint);
  }

  @override
  bool shouldRepaint(SakuraPainter old) => false;
}
