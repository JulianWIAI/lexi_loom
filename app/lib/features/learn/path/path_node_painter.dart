/// [CustomPainter] that draws organic connectors between lesson nodes.
///
/// Completed and active-next segments use category color. Upcoming segments stay
/// neutral, so the learner can see the current frontier without visual noise.
///
/// Architecture position: features/learn/path layer — used by [PathWindingView].
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'path_lesson_node.dart';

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
/// [nodeStates] styles the segment arriving at each destination. Completed
/// destinations receive a solid accent arc, the active destination receives an
/// accented dotted arc, and later destinations receive a neutral dotted arc.
///
/// [segmentColors] provides one color per segment (length = centers.length − 1).
///
/// [nodeRadius] is subtracted from each segment's endpoints so lines do not
/// overdraw the node circles.
class PathNodePainter extends CustomPainter {
  /// Creates the painter.
  const PathNodePainter({
    required this.centers,
    required this.nodeStates,
    required this.nodeRadius,
    required this.segmentColors,
    required this.pendingColor,
  });

  /// Centre positions of every lesson node, in path order.
  final List<Offset> centers;

  /// Visual state of each node, used to style the segment arriving at it.
  final List<LessonNodeState> nodeStates;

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

    for (int i = 0; i < centers.length - 1; i++) {
      final Offset from = centers[i];
      final Offset to = centers[i + 1];

      final Offset delta = to - from;
      final double dist = delta.distance;
      if (dist < nodeRadius * 2) continue;
      final Offset direction = delta / dist;
      final Offset perpendicular = Offset(-direction.dy, direction.dx);

      final Offset lineStart = from + direction * nodeRadius;
      final Offset lineEnd = to - direction * nodeRadius;
      final double curveAmount = math.min(24.0, (to - from).distance * 0.16);
      final double curveSign = i.isEven ? 1.0 : -1.0;
      final Path curve = Path()
        ..moveTo(lineStart.dx, lineStart.dy)
        ..cubicTo(
          lineStart.dx + perpendicular.dx * curveAmount * curveSign,
          lineStart.dy + perpendicular.dy * curveAmount * curveSign,
          lineEnd.dx + perpendicular.dx * curveAmount * curveSign,
          lineEnd.dy + perpendicular.dy * curveAmount * curveSign,
          lineEnd.dx,
          lineEnd.dy,
        );

      final LessonNodeState destinationState = nodeStates[i + 1];
      final bool completed = destinationState == LessonNodeState.completed;
      final bool activeNext = destinationState == LessonNodeState.next;
      final Color accent = i < segmentColors.length
          ? segmentColors[i]
          : pendingColor;

      if (completed) {
        canvas.drawPath(
          curve,
          Paint()
            ..color = accent
            ..strokeWidth = _kCompletedStroke
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      } else if (activeNext) {
        // A short, accented dotted arc marks the next attainable step.
        _drawDashedPath(
          canvas,
          curve,
          Paint()
            ..color = accent
            ..strokeWidth = _kCompletedStroke
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      } else {
        _drawDashedPath(
          canvas,
          curve,
          Paint()
            ..color = pendingColor
            ..strokeWidth = _kPendingStroke
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  /// Draws alternating dashes along a curved [path].
  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = math.min(distance + _kDashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += _kDashLength + _kGapLength;
      }
    }
  }

  @override
  bool shouldRepaint(PathNodePainter old) =>
      old.centers != centers ||
      old.nodeStates != nodeStates ||
      old.segmentColors != segmentColors ||
      old.pendingColor != pendingColor;
}
