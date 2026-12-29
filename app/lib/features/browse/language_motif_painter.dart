/// Decorative background painters for the per-language ExploreHeader motif.
///
/// Each class is a [CustomPainter] that draws a subtle geometric pattern using
/// a single accent color at low opacity (alpha ≈ 18–28).  The patterns are
/// intentionally abstract and understated — they give the header visual
/// identity without distracting from the content.
///
/// Architecture position: features/browse layer — instantiated by
/// [LanguageThemeData.createPainter] in core/language_theme.dart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

// ── English — diagonal crosshatch ─────────────────────────────────────────────

/// Subtle diagonal crosshatch lines evoke maritime charts and classic atlases.
class EnglishMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const EnglishMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 20.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(20)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const double gap = 20.0;
    // Draw diagonal lines at 45° from bottom-left to top-right.
    for (double d = -size.height; d < size.width; d += gap) {
      canvas.drawLine(
        Offset(d, size.height),
        Offset(d + size.height, 0),
        paint,
      );
    }
    // Second set at −45°.
    for (double d = 0; d < size.width + size.height; d += gap) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d - size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(EnglishMotifPainter old) => old.accent != accent;
}

// ── German — small diamond grid ───────────────────────────────────────────────

/// Small outlined diamonds arranged in a regular grid recall Bauhaus geometry.
class GermanMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const GermanMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 22.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(22)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const double step = 24.0;
    const double half = 7.0;

    for (double x = step / 2; x < size.width; x += step) {
      for (double y = step / 2; y < size.height; y += step) {
        // Draw a diamond (rotated square) centred on (x, y).
        final Path diamond = Path()
          ..moveTo(x, y - half)
          ..lineTo(x + half, y)
          ..lineTo(x, y + half)
          ..lineTo(x - half, y)
          ..close();
        canvas.drawPath(diamond, paint);
      }
    }
  }

  @override
  bool shouldRepaint(GermanMotifPainter old) => old.accent != accent;
}

// ── French — scattered dot clusters ───────────────────────────────────────────

/// Small dots arranged in loose fleur-inspired triangular clusters.
class FrenchMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const FrenchMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 24.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(24)
      ..style = PaintingStyle.fill;

    const double stepX = 36.0;
    const double stepY = 36.0;

    // Three-dot cluster: one on top, two below — a simple fleur pattern.
    for (double x = 0; x < size.width + stepX; x += stepX) {
      for (double y = 0; y < size.height + stepY; y += stepY) {
        canvas.drawCircle(Offset(x, y - 7), 2.0, paint);
        canvas.drawCircle(Offset(x - 5, y + 3), 2.0, paint);
        canvas.drawCircle(Offset(x + 5, y + 3), 2.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(FrenchMotifPainter old) => old.accent != accent;
}

// ── Spanish — radial sun rays ──────────────────────────────────────────────────

/// Radial lines from the top-right corner suggest a rising sun / flamenco fan.
class SpanishMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const SpanishMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 18.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(18)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const Offset origin = Offset(0, 0); // top-left corner
    const int rayCount = 18;
    // Fan rays spread over a 90° quarter of the card area.
    for (int i = 0; i <= rayCount; i++) {
      final double angle = (math.pi / 2) * i / rayCount;
      final double length = size.width * 1.2;
      canvas.drawLine(
        origin,
        Offset(math.cos(angle) * length, math.sin(angle) * length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SpanishMotifPainter old) => old.accent != accent;
}

// ── Dutch — windmill blades ────────────────────────────────────────────────────

/// Four thick strokes radiating from a fixed point form a stylised windmill.
class DutchMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const DutchMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 20.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(20)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Draw two overlapping windmills tiled across the card.
    const double tileX = 60.0;
    const double tileY = 60.0;
    const double arm = 20.0;

    for (double x = tileX / 2; x < size.width; x += tileX) {
      for (double y = tileY / 2; y < size.height; y += tileY) {
        final Offset c = Offset(x, y);
        for (int i = 0; i < 4; i++) {
          final double angle = math.pi / 4 + (math.pi / 2) * i;
          canvas.drawLine(
            c,
            c + Offset(math.cos(angle) * arm, math.sin(angle) * arm),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(DutchMotifPainter old) => old.accent != accent;
}

// ── Italian — arch curves ──────────────────────────────────────────────────────

/// Semicircular arches in a regular grid evoke Roman and Renaissance arcades.
class ItalianMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const ItalianMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 20.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(20)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const double stepX = 28.0;
    const double stepY = 20.0;
    const double r = 10.0; // arch radius

    for (double x = stepX / 2; x < size.width; x += stepX) {
      for (double y = stepY; y < size.height + stepY; y += stepY) {
        // Draw a semicircle opening upward.
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          math.pi, // start at 180° (left of centre)
          math.pi, // sweep 180° clockwise
          false,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(ItalianMotifPainter old) => old.accent != accent;
}

// ── Japanese — seigaiha (overlapping wave scales) ─────────────────────────────

/// Overlapping semicircles in a fish-scale (seigaiha 青海波) arrangement.
///
/// The pattern is traditional in Japanese textiles and ceramics.
class JapaneseMotifPainter extends CustomPainter {
  /// Creates the painter with [accent] color drawn at low opacity.
  const JapaneseMotifPainter(this.accent);

  /// The language accent color; drawn at alpha 22.
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = accent.withAlpha(22)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const double r = 14.0; // scale radius
    const double stepX = r; // horizontal step = radius (scales overlap by half)
    const double stepY = r; // vertical step

    int row = 0;
    for (double y = 0; y < size.height + r; y += stepY) {
      // Odd rows are offset by half a step for the fish-scale interlocking.
      final double offsetX = (row % 2 == 0) ? 0 : stepX;
      for (double x = offsetX; x < size.width + r; x += stepX * 2) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          math.pi, // upper semicircle
          math.pi,
          false,
          paint,
        );
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(JapaneseMotifPainter old) => old.accent != accent;
}
