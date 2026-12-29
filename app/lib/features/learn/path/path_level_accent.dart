/// Provides the restrained color identity for one learning-path level.
///
/// Architecture position: features/learn/path layer — shared by level headers,
/// winding-path surfaces and the path overview.
library;

import 'package:flutter/material.dart';

/// Immutable light and dark accent pair for a learning-path level.
@immutable
class PathLevelAccent {
  /// Creates a level accent.
  const PathLevelAccent({required this.light, required this.dark});

  /// Accent used on light surfaces.
  final Color light;

  /// Accent used on dark surfaces.
  final Color dark;

  /// Returns the accent for the supplied theme [brightness].
  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Resolves a stable accent for a 1-based [level], falling back gracefully.
  static PathLevelAccent of(int level) => _colors[(level - 1) % _colors.length];

  static const List<PathLevelAccent> _colors = [
    PathLevelAccent(light: Color(0xFF32755B), dark: Color(0xFF78B89A)),
    PathLevelAccent(light: Color(0xFF56789A), dark: Color(0xFF8EADC8)),
    PathLevelAccent(light: Color(0xFF9A7043), dark: Color(0xFFD0A779)),
    PathLevelAccent(light: Color(0xFF80658F), dark: Color(0xFFB79CC7)),
    PathLevelAccent(light: Color(0xFF3E7D82), dark: Color(0xFF78B6BA)),
    PathLevelAccent(light: Color(0xFF9A5B68), dark: Color(0xFFD08E9B)),
  ];
}
