/// Per-language visual identity for Lexi Loom.
///
/// Each language the app supports has a [LanguageThemeData] entry that
/// provides:
///   - [accentLight] / [accentDark]: a hue distinct from the brand emerald
///     and ember, chosen to evoke the culture.
///   - [motifPainter]: a [CustomPainter] that draws a culturally-inspired
///     geometric motif at low opacity (6–10 %) in headers, empty-state
///     backgrounds, and card decorations.
///
/// ## Active world selection
/// [LanguageTheme.of] looks up the data by IETF language code.  When the
/// user switches the dictionary language the [LanguageMotifHeader] widget
/// cross-fades both the accent and the motif over 300 ms (or instantly
/// when reduce-motion is enabled in accessibility settings).
///
/// ## Motif opacity contract
/// Painters must render at their natural colors.  The wrapping widget
/// applies opacity (6–10 %) via [RepaintBoundary] + [Opacity] so painters
/// themselves need not handle transparency.  Painting outside the canvas
/// bounds is a no-op; overflow is intentionally ignored.
///
/// Architecture position: ui/theme layer — imported by
/// [LanguageMotifHeader] and any widget that needs the accent color.
library;

import 'package:flutter/material.dart';

import '../motif/de_motif_painter.dart';
import '../motif/en_motif_painter.dart';
import '../motif/es_motif_painter.dart';
import '../motif/fr_motif_painter.dart';
import '../motif/it_motif_painter.dart';
import '../motif/ja_motif_painter.dart';
import '../motif/nl_motif_painter.dart';

// ── LanguageThemeData ─────────────────────────────────────────────────────────

/// Visual identity for one language.
@immutable
class LanguageThemeData {
  /// Creates the visual identity for one language.
  const LanguageThemeData({
    required this.accentLight,
    required this.accentDark,
    required this.motifPainter,
  });

  /// Accent color used in light mode (must pass 4.5:1 on the cream surface).
  final Color accentLight;

  /// Accent color used in dark mode (must pass 4.5:1 on the dark surface).
  final Color accentDark;

  /// Painter that draws the decorative motif; apply at 6–10 % opacity.
  final CustomPainter motifPainter;

  /// Returns [accentLight] or [accentDark] according to [brightness].
  Color accentFor(Brightness brightness) =>
      brightness == Brightness.dark ? accentDark : accentLight;
}

// ── LanguageTheme ─────────────────────────────────────────────────────────────

/// Registry of [LanguageThemeData] keyed by IETF language code.
///
/// Usage:
/// ```dart
/// final data = LanguageTheme.of('de');
/// final accent = data.accentFor(Theme.of(context).brightness);
/// ```
abstract final class LanguageTheme {
  /// Returns the [LanguageThemeData] for [languageCode].
  ///
  /// Falls back to the English entry when the code is not registered, so
  /// future language additions degrade gracefully without crashing.
  static LanguageThemeData of(String languageCode) =>
      _map[languageCode] ?? _map['en']!;

  /// All supported languages and their visual identities.
  static final Map<String, LanguageThemeData> _map = {
    // ── English — neutral ink, minimal motif ────────────────────────────────
    'en': LanguageThemeData(
      accentLight: const Color(0xFF1B1A17), // ink — readable on cream
      accentDark: const Color(0xFFE8DFD3),  // warm near-white on dark
      motifPainter: const EnMotifPainter(),
    ),

    // ── German — Bauhaus saffron gold ───────────────────────────────────────
    // accentLight is calibrated for 4.5:1 on the cream surface; bright #F2A900
    // is reserved for purely decorative use (motif, opaque backgrounds).
    'de': LanguageThemeData(
      accentLight: const Color(0xFF8C5E00), // dark saffron-gold — 5.5:1 ✓
      accentDark: const Color(0xFFF2C240),  // bright saffron on dark — 11.6:1 ✓
      motifPainter: const DeMotifPainter(),
    ),

    // ── Spanish — vermilion / terracotta ─────────────────────────────────────
    'es': LanguageThemeData(
      accentLight: const Color(0xFFC04020), // dark vermilion on cream
      accentDark: const Color(0xFFE4572E),  // vermilion on dark
      motifPainter: const EsMotifPainter(),
    ),

    // ── French — cobalt blue ─────────────────────────────────────────────────
    'fr': LanguageThemeData(
      accentLight: const Color(0xFF2244B8), // deep cobalt on cream
      accentDark: const Color(0xFF6680EE),  // lighter cobalt on dark
      motifPainter: const FrMotifPainter(),
    ),

    // ── Italian — plum / aubergine ───────────────────────────────────────────
    'it': LanguageThemeData(
      accentLight: const Color(0xFF702880), // dark plum on cream
      accentDark: const Color(0xFFB06EC0),  // lighter plum on dark
      motifPainter: const ItMotifPainter(),
    ),

    // ── Dutch — sky blue ─────────────────────────────────────────────────────
    'nl': LanguageThemeData(
      accentLight: const Color(0xFF007AAA), // deep sky on cream
      accentDark: const Color(0xFF30BADE),  // bright sky on dark
      motifPainter: const NlMotifPainter(),
    ),

    // ── Japanese — sakura pink with indigo depth ─────────────────────────────
    'ja': LanguageThemeData(
      accentLight: const Color(0xFFC04870), // deep sakura on cream
      accentDark: const Color(0xFFE87AA0),  // soft sakura on dark
      motifPainter: const JaMotifPainter(),
    ),
  };

  /// All registered language codes.
  static Iterable<String> get supportedCodes => _map.keys;
}
