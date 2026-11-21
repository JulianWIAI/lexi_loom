/// Category-specific accent colors and icons for the Lexi Loom design system.
///
/// [CategoryAccent.of] maps a category key string (e.g. 'food', 'travel')
/// to a pair of muted accent colors — one for light mode, one for dark mode —
/// plus a fallback [IconData].
///
/// Usage contract:
///   - Accent colors are accents only: use them for header bands, leading icons
///     and category chips, never as the sole means to convey information.
///   - Always pair the color with a text label (accessibility rule).
///   - Keys come from the [category] table in base.db; unknown keys fall back
///     to [CategoryAccent.fallback] so new DB categories degrade gracefully.
///
/// Architecture position: ui/theme layer — imported by categories and practice
/// widgets.
library;

import 'package:flutter/material.dart';

/// Accent color pair and fallback icon for one category.
@immutable
class CategoryAccent {
  /// Creates a [CategoryAccent].
  const CategoryAccent({
    required this.light,
    required this.dark,
    required this.icon,
  });

  /// Accent color used in light mode.
  final Color light;

  /// Accent color used in dark mode (usually a lighter tint of [light]).
  final Color dark;

  /// Fallback [IconData] when the DB-provided icon name is not recognised.
  final IconData icon;

  // ── Public API ──────────────────────────────────────────────────────────────

  /// Returns the [CategoryAccent] for [key], falling back to [fallback] when
  /// the key is not in the built-in map.
  ///
  /// [key] is the stable string from the base.db [category.key] column.
  static CategoryAccent of(String key) => _map[key] ?? fallback;

  /// Returns the [CategoryAccent] for a localised display [name].
  ///
  /// Extracts the first run of lowercase ASCII letters from [name] and uses
  /// that as the lookup key.  Examples: 'Body' → 'body', 'Food & Drink' →
  /// 'food'.  Returns [fallback] when no match is found or [name] is null.
  static CategoryAccent ofCategoryName(String? name) {
    if (name == null || name.isEmpty) return fallback;
    final RegExpMatch? m =
        RegExp(r'^[a-zA-Z]+').firstMatch(name.trim());
    if (m == null) return fallback;
    return _map[m.group(0)!.toLowerCase()] ?? fallback;
  }

  /// Returns the accent color for [brightness].
  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Fallback used when a category key is not in the map.
  ///
  /// Uses the caller's theme primary so it always looks intentional even for
  /// future categories added to the DB without updating this file.
  static const CategoryAccent fallback = CategoryAccent(
    light: Color(0xFF1E5B3A), // lightPrimary from app_colors.dart
    dark: Color(0xFF5B9E78), // darkPrimary from app_colors.dart
    icon: Icons.label_outline,
  );

  // ── Built-in map ────────────────────────────────────────────────────────────

  /// All recognised category keys from base.db, mapped to accent definitions.
  ///
  /// Hues are muted so they read as accents, not backgrounds.  Each dark-mode
  /// color is a lighter tint of the same hue to stay legible on dark surfaces.
  static const Map<String, CategoryAccent> _map = {
    // Human body — Health green
    'body': CategoryAccent(
      light: Color(0xFF4E8C68),
      dark: Color(0xFF6AAE86),
      icon: Icons.accessibility,
    ),

    // Family & relationships — Warm amber
    'family': CategoryAccent(
      light: Color(0xFFC4875A),
      dark: Color(0xFFE0A47A),
      icon: Icons.people,
    ),

    // Food & drink — Terracotta
    'food': CategoryAccent(
      light: Color(0xFFB56E42),
      dark: Color(0xFFD08A5E),
      icon: Icons.restaurant,
    ),

    // Travel — Sky blue
    'travel': CategoryAccent(
      light: Color(0xFF4A7CB0),
      dark: Color(0xFF6B9ACE),
      icon: Icons.flight,
    ),

    // Numbers & quantities — Slate indigo
    'numbers': CategoryAccent(
      light: Color(0xFF6B6BA8),
      dark: Color(0xFF8E8EC8),
      icon: Icons.numbers,
    ),

    // Colors — Soft violet
    'colors': CategoryAccent(
      light: Color(0xFF8E6AAE),
      dark: Color(0xFFAE8ACE),
      icon: Icons.palette,
    ),

    // Animals — Forest green
    'animals': CategoryAccent(
      light: Color(0xFF6B8C4A),
      dark: Color(0xFF8AAE6A),
      icon: Icons.pets,
    ),

    // Home & household — Warm ochre
    'home': CategoryAccent(
      light: Color(0xFF9A7A4A),
      dark: Color(0xFFC49A6A),
      icon: Icons.home,
    ),

    // Work & professions — Steel blue
    'work': CategoryAccent(
      light: Color(0xFF5A7898),
      dark: Color(0xFF7A9AB8),
      icon: Icons.work,
    ),

    // Nature & environment — Leaf green
    'nature': CategoryAccent(
      light: Color(0xFF4A7A5A),
      dark: Color(0xFF6A9A7A),
      icon: Icons.park,
    ),

    // Emotions & feelings — Rose
    'emotions': CategoryAccent(
      light: Color(0xFFA85A72),
      dark: Color(0xFFC87A92),
      icon: Icons.sentiment_satisfied,
    ),

    // Finance & money — Olive
    'finance': CategoryAccent(
      light: Color(0xFF7A8A5A),
      dark: Color(0xFF9AAA7A),
      icon: Icons.account_balance,
    ),

    // Health & medicine — Teal
    'health': CategoryAccent(
      light: Color(0xFF3D8A82),
      dark: Color(0xFF5AABA2),
      icon: Icons.health_and_safety,
    ),

    // Clothing — Dusty mauve
    'clothing': CategoryAccent(
      light: Color(0xFF8A6878),
      dark: Color(0xFFAA88A0),
      icon: Icons.shopping_bag,
    ),

    // Time & calendar — Warm grey
    'time': CategoryAccent(
      light: Color(0xFF7A7268),
      dark: Color(0xFF9A9288),
      icon: Icons.access_time,
    ),

    // Sports & fitness — Energetic orange
    'sports': CategoryAccent(
      light: Color(0xFFB87040),
      dark: Color(0xFFD49060),
      icon: Icons.sports,
    ),

    // Education & school — Deep blue
    'education': CategoryAccent(
      light: Color(0xFF3A6A98),
      dark: Color(0xFF5A8AB8),
      icon: Icons.school,
    ),

    // Music & arts — Warm purple
    'music': CategoryAccent(
      light: Color(0xFF8A5A98),
      dark: Color(0xFFAA7AB8),
      icon: Icons.music_note,
    ),

    // Weather — Sky blue-grey
    'weather': CategoryAccent(
      light: Color(0xFF5A7A98),
      dark: Color(0xFF7A9AB8),
      icon: Icons.wb_sunny,
    ),

    // Language & communication — Teal-blue
    'language': CategoryAccent(
      light: Color(0xFF3A7882),
      dark: Color(0xFF5A98A2),
      icon: Icons.language,
    ),

    // Transport & vehicles — Dark grey-blue
    'transport': CategoryAccent(
      light: Color(0xFF4A6878),
      dark: Color(0xFF6A8898),
      icon: Icons.directions_car,
    ),
  };
}
