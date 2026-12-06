/// Per-language accent colors and decorative motif factories.
///
/// Each supported dictionary language has a fixed branding accent color and a
/// [CustomPainter] that draws a subtle geometric motif.  Both are used in the
/// [ExploreHeader] to give the screen a distinct visual identity per language.
///
/// Architecture position: core layer — imported by both features/browse and
/// the explore_header widget.
library;

import 'package:flutter/material.dart';

import '../features/browse/language_motif_painter.dart';

/// Branding data for a single dictionary language.
///
/// [accentColor] is a fixed color (not derived from the app theme) that is
/// legible and attractive in both light and dark mode.  [createPainter]
/// returns a fresh [CustomPainter] for the decorative motif background.
class LanguageThemeData {
  /// Creates language theme data.
  const LanguageThemeData({
    required this.accentColor,
    required this.createPainter,
  });

  /// The fixed branding accent color for this language.
  final Color accentColor;

  /// Factory that returns a [CustomPainter] drawing the decorative motif.
  ///
  /// The painter uses [accentColor] at low opacity so it blends naturally with
  /// both light and dark card surfaces.
  final CustomPainter Function(Color accent) createPainter;
}

/// Branding data keyed by BCP-47 language code.
///
/// Returns a neutral fallback for unrecognised language codes.
LanguageThemeData languageThemeFor(String langCode) =>
    _themes[langCode] ?? _fallback;

// ── Per-language definitions ───────────────────────────────────────────────────

const Color _enAccent = Color(0xFF3D5A80); // steel blue   — maritime, classic
const Color _deAccent = Color(0xFFB5540A); // burnt amber  — Bauhaus, autumn
const Color _frAccent = Color(0xFF1A237E); // deep indigo  — tricolor blue
const Color _esAccent = Color(0xFFC62828); // crimson      — flamenco, sun
const Color _nlAccent = Color(0xFFE65100); // deep orange  — House of Orange
const Color _itAccent = Color(0xFF2E7D32); // forest green — hills, olive
const Color _jaAccent = Color(0xFFAD1457); // sakura pink  — cherry blossom

// Function tear-offs are not const in Dart, so this map is a final top-level.
final Map<String, LanguageThemeData> _themes = {
  'en': LanguageThemeData(
    accentColor: _enAccent,
    createPainter: EnglishMotifPainter.new,
  ),
  'de': LanguageThemeData(
    accentColor: _deAccent,
    createPainter: GermanMotifPainter.new,
  ),
  'fr': LanguageThemeData(
    accentColor: _frAccent,
    createPainter: FrenchMotifPainter.new,
  ),
  'es': LanguageThemeData(
    accentColor: _esAccent,
    createPainter: SpanishMotifPainter.new,
  ),
  'nl': LanguageThemeData(
    accentColor: _nlAccent,
    createPainter: DutchMotifPainter.new,
  ),
  'it': LanguageThemeData(
    accentColor: _itAccent,
    createPainter: ItalianMotifPainter.new,
  ),
  'ja': LanguageThemeData(
    accentColor: _jaAccent,
    createPainter: JapaneseMotifPainter.new,
  ),
};

final LanguageThemeData _fallback = LanguageThemeData(
  accentColor: const Color(0xFF455A64), // blue-grey
  createPainter: (_) => _NullPainter(),
);

/// No-op painter used for unrecognised language codes.
class _NullPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(_NullPainter old) => false;
}
