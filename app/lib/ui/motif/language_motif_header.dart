/// Widget that renders a language motif as a decorative header background.
///
/// Wraps the motif [CustomPainter] in a [RepaintBoundary] so it paints on
/// its own layer, then applies a low [opacity] (default 8 %) so the motif
/// is a subtle background texture rather than a dominant element.
///
/// When the user switches the dictionary language the accent color and the
/// motif cross-fade over 300 ms.  When the system accessibility setting
/// "reduce motion" is enabled, both transitions are instant (0 ms).
///
/// ## Usage
/// ```dart
/// LanguageMotifHeader(
///   languageCode: dictLang,
///   height: 120,
///   child: Padding(
///     padding: const EdgeInsets.all(16),
///     child: headwordText,
///   ),
/// )
/// ```
///
/// Architecture position: ui/motif layer — used by browse, word-detail,
/// and learn screens to anchor the active language world.
library;

import 'package:flutter/material.dart';

import '../theme/language_theme.dart';

/// Decorative header with the active language's motif at low opacity.
///
/// [languageCode] selects which [LanguageThemeData] is used.
/// [child] is rendered on top of the tinted motif background.
/// [opacity] controls how strongly the motif shows through (default 0.08).
class LanguageMotifHeader extends StatelessWidget {
  /// Creates a language motif header.
  const LanguageMotifHeader({
    super.key,
    required this.languageCode,
    required this.child,
    this.height,
    this.opacity = 0.08,
  });

  /// IETF language code that selects the motif and accent (e.g. `'de'`).
  final String languageCode;

  /// Widget rendered on top of the motif background.
  final Widget child;

  /// Fixed height of the header in logical pixels.  Null = wrap content.
  final double? height;

  /// Opacity of the motif layer (0.0–1.0).  Default is 0.08 (8 %).
  final double opacity;

  /// Duration of the cross-fade when [languageCode] changes.
  static const Duration _fadeDuration = Duration(milliseconds: 300);

  @override
  Widget build(BuildContext context) {
    final LanguageThemeData data = LanguageTheme.of(languageCode);
    final Brightness brightness = Theme.of(context).brightness;
    final Color accent = data.accentFor(brightness);

    // Respect the system "reduce motion" setting — instant when true.
    final bool reduceMotion =
        MediaQuery.of(context).disableAnimations;
    final Duration duration = reduceMotion ? Duration.zero : _fadeDuration;

    return AnimatedContainer(
      duration: duration,
      height: height,
      // Tint the background very faintly toward the language accent.
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Motif layer (RepaintBoundary isolates the CustomPaint) ─────────
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedOpacity(
                duration: duration,
                opacity: opacity,
                // AnimatedSwitcher cross-fades between different painters
                // when the language changes.
                child: AnimatedSwitcher(
                  duration: duration,
                  child: CustomPaint(
                    key: ValueKey(languageCode),
                    painter: data.motifPainter,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          // ── Content on top of the motif ────────────────────────────────────
          child,
        ],
      ),
    );
  }
}
