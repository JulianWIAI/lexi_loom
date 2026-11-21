/// [CustomPainter] that draws the winding connector lines between lesson nodes.
///
/// Given a list of node centres in the [Stack]'s coordinate space, it draws a
/// straight line segment from the edge of each node to the edge of the next.
/// Lines for completed segments use [completedColor]; pending segments use
/// [pendingColor].
///
/// Architecture position: features/learn/path layer — used by [PathWindingView].
library;

import 'package:flutter/material.dart';

/// Paints the winding path lines connecting consecutive lesson nodes.
///
/// [centers] holds the centre [Offset] of every lesson node in layout order.
/// [completedCount] indicates how many nodes from the start are in the
/// completed state; segments 0→1, 1→2, … up to (completedCount-1)→completedCount
/// are drawn with [completedColor], the rest with [pendingColor].
/// [nodeRadius] is subtracted from each end of a segment so lines do not
/// overdraw the node circles.
class PathNodePainter extends CustomPainter {
  /// Creates the painter.
  const PathNodePainter({
    required this.centers,
    required this.completedCount,
    required this.nodeRadius,
    required this.completedColor,
    required this.pendingColor,
  });

  /// Centre positions of every lesson node, in path order.
  final List<Offset> centers;

  /// Number of nodes (from the front) that are in the completed state.
  final int completedCount;

  /// Radius of each node circle; lines start/end [nodeRadius] away from each
  /// centre so they do not overlap the node fill.
  final double nodeRadius;

  /// Stroke colour for segments that connect two completed nodes.
  final Color completedColor;

  /// Stroke colour for segments that lead to or between pending nodes.
  final Color pendingColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    // Build paints once — reused across segments of the same colour.
    final Paint donePaint = Paint()
      ..color = completedColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Paint pendPaint = Paint()
      ..color = pendingColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < centers.length - 1; i++) {
      final Offset from = centers[i];
      final Offset to = centers[i + 1];

      // Unit vector along the segment, used to clip the line to node edges.
      final Offset delta = to - from;
      final double dist = delta.distance;
      if (dist < nodeRadius * 2) continue; // nodes overlap; skip the segment
      final Offset dir = delta / dist;

      final Offset lineStart = from + dir * nodeRadius;
      final Offset lineEnd = to - dir * nodeRadius;

      // A segment is "done" when both endpoints are completed.
      // The segment from node i to node i+1 is done when i+1 ≤ completedCount.
      final Paint paint = (i + 1 <= completedCount) ? donePaint : pendPaint;
      canvas.drawLine(lineStart, lineEnd, paint);
    }
  }

  @override
  bool shouldRepaint(PathNodePainter old) =>
      old.centers != centers ||
      old.completedCount != completedCount ||
      old.completedColor != completedColor ||
      old.pendingColor != pendingColor;
}
