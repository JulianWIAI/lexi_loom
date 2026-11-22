/// Abstract base for all language-motif [CustomPainter]s.
///
/// Subclasses draw a purely decorative geometric pattern that evokes the
/// language's visual culture.  The [LanguageMotifHeader] widget wraps them
/// in an [Opacity] widget at 6–10 % so painters render at full saturation
/// and do not need to handle transparency themselves.
///
/// Contract:
///   - Implementations must have a `const` constructor.
///   - [shouldRepaint] must return `false` (motifs are stateless).
///   - Clipping to [Canvas.clipRect] is not required; overflow is clipped
///     by the [RepaintBoundary] in the host widget.
///
/// Architecture position: ui/motif layer — subclasses imported by
/// [LanguageTheme].
library;

import 'package:flutter/rendering.dart';

/// Stateless decorative [CustomPainter] shared by all language motifs.
///
/// Provides the [shouldRepaint] override so subclasses don't repeat it.
abstract class MotifPainter extends CustomPainter {
  /// Const constructor — motifs carry no mutable state.
  const MotifPainter();

  /// Never repaint: motifs are deterministic and stateless.
  @override
  bool shouldRepaint(covariant MotifPainter old) => false;
}
