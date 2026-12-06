/// [CustomPainter] that draws the winding connector lines between lesson nodes.
///
/// Completed segments are drawn as 4 dp solid lines in their unit's accent
/// color (from [segmentColors]).  Pending segments are drawn as 2 dp dashed
/// lines in [pendingColor].
///
/// Architecture position: features/learn/path layer — used by [PathWindingView].
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

// ── Stroke constants ──────────────────────────────────────────────────────────

/// Stroke width for completed (done) segments.
const double _kCompletedStroke = 4.0;

/// Stroke width for pending (not-yet-done) segments.
const double _kPendingStroke = 2.0;

/// Length of each dash in a pending segment.
const double _kDashLength = 6.0;

/// Length of the gap between dashes in a pending segment.
const double _kGapLength = 4.0;

// ── Painter ───────────────────────────────────────────────────────────────────

/// Paints the winding path lines connecting consecutive lesson nodes.
///
/// [centers] holds the centre [Offset] of every lesson node in layout order.
/// [completedCount] indicates how many nodes from the start are in the
/// completed state; segments 0→1, 1→2, … up to (completedCount−1)→completedCount
/// are drawn as solid 4 dp lines in their unit accent color; the rest are drawn
/// as 2 dp dashed lines in [pendingColor].
///
/// [segmentColors] provides one color per segment (length = centers.length − 1).
/// When a segment's index is within the completed range, its color is taken from
/// [segmentColors[i]]; otherwise [pendingColor] is used.
///
/// [nodeRadius] is subtracted from each segment's endpoints so lines do not
/// overdraw the node circles.
class PathNodePainter extends CustomPainter {
  /// Creates the painter.
  const PathNodePainter({
    required this.centers,
    required this.completedCount,
    required this.nodeRadius,
    required this.segmentColors,
    required this.pendingColor,
  });

  /// Centre positions of every lesson node, in path order.
  final List<Offset> centers;

  /// Number of nodes (from the front) that are in the completed state.
  final int completedCount;

  /// Radius of each node circle; lines start/end [nodeRadius] from each centre.
  final double nodeRadius;

  /// Per-segment accent colors, one entry per segment (length = centers.length − 1).
  ///
  /// Used for completed segments so each unit's thread matches its category hue.
  final List<Color> segmentColors;

  /// Stroke color for pending (not-yet-done) segments.
  final Color pendingColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    final Paint pendPaint = Paint()
      ..color = pendingColor
      ..strokeWidth = _kPendingStroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < centers.length - 1; i++) {
      final Offset from = centers[i];
      final Offset to = centers[i + 1];

      final Offset delta = to - from;
      final double dist = delta.distance;
      if (dist < nodeRadius * 2) continue;
      final Offset dir = delta / dist;

      final Offset lineStart = from + dir * nodeRadius;
      final Offset lineEnd = to - dir * nodeRadius;

      // Segment i connects node i and node i+1.  It is "done" when both
      // endpoints are completed, i.e. when i+1 ≤ completedCount.
      final bool done = (i + 1 <= completedCount);

      if (done) {
        // Solid thick line in the unit's accent color.
        final Color segColor =
            i < segmentColors.length ? segmentColors[i] : pendingColor;
        final Paint donePaint = Paint()
          ..color = segColor
          ..strokeWidth = _kCompletedStroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(lineStart, lineEnd, donePaint);
      } else {
        // Dashed thin line for pending segments.
        _drawDashed(canvas, lineStart, lineEnd, pendPaint);
      }
    }
  }

  /// Draws a dashed line from [start] to [end] using [paint].
  ///
  /// Alternates [_kDashLength] dp drawn segments with [_kGapLength] dp gaps.
  void _drawDashed(Canvas canvas, Offset start, Offset end, Paint paint) {
    final Offset delta = end - start;
    final double totalDist = delta.distance;
    if (totalDist == 0) return;
    final Offset dir = delta / totalDist;

    double drawn = 0;
    bool painting = true; // true = draw, false = gap

    while (drawn < totalDist) {
      final double segLen = painting ? _kDashLength : _kGapLength;
      final double next = math.min(drawn + segLen, totalDist);
      if (painting) {
        canvas.drawLine(start + dir * drawn, start + dir * next, paint);
      }
      drawn = next;
      painting = !painting;
    }
  }

  @override
  bool shouldRepaint(PathNodePainter old) =>
      old.centers != centers ||
      old.completedCount != completedCount ||
      old.segmentColors != segmentColors ||
      old.pendingColor != pendingColor;
}
