/// Named color constants for the Lexi Loom design system.
///
/// Every color in the app derives from these constants.  Widgets never
/// use hex literals or [Colors] directly — they pull from the
/// [ColorScheme] that [AppTheme] builds from these values.
///
/// Contrast notes (WCAG 2.1, 4.5:1 minimum for normal text):
///   - [lightOnSecondary] is **dark** because white on [lightSecondary]
///     orange only reaches ~2.8 : 1, which fails.
///   - [darkOnSecondary] is **dark brown** because white on
///     [darkSecondary] light orange only reaches ~2.0 : 1.
///
/// Architecture position: ui/theme layer — imported only by [AppTheme].
library;

import 'package:flutter/material.dart';

// ── Light palette ─────────────────────────────────────────────────────────────

/// Primary deep green (light mode).
const Color lightPrimary = Color(0xFF1E5B3A);

/// Text / icon on [lightPrimary] — white passes at ≈ 7.0 : 1.
const Color lightOnPrimary = Color(0xFFFFFFFF);

/// Muted green tint for containers that use the primary hue.
const Color lightPrimaryContainer = Color(0xFFB6E5CB);

/// Dark green for text on [lightPrimaryContainer].
const Color lightOnPrimaryContainer = Color(0xFF001F0C);

/// Accent orange (secondary, light mode).
const Color lightSecondary = Color(0xFFE07A1F);

/// Dark text on [lightSecondary] — white fails (≈ 2.8 : 1); dark passes at ≈ 5.7 : 1.
const Color lightOnSecondary = Color(0xFF1C1B1F);

/// Muted orange tint for secondary containers.
const Color lightSecondaryContainer = Color(0xFFFFDDB3);

/// Dark brown for text on [lightSecondaryContainer].
const Color lightOnSecondaryContainer = Color(0xFF2C1700);

/// Brick red for error / wrong states.
const Color lightError = Color(0xFFB3261E);

/// White on [lightError] passes at ≈ 6.1 : 1.
const Color lightOnError = Color(0xFFFFFFFF);

/// Light red tint for error containers.
const Color lightErrorContainer = Color(0xFFFFDAD6);

/// Dark red text on [lightErrorContainer].
const Color lightOnErrorContainer = Color(0xFF410002);

/// Warm off-white surface / background.
const Color lightSurface = Color(0xFFFBF7F0);

/// Near-black on [lightSurface] — passes at ≈ 15.5 : 1.
const Color lightOnSurface = Color(0xFF1C1B1F);

/// Slightly darker off-white for surface variants (e.g. cards).
const Color lightSurfaceVariant = Color(0xFFEDE8E0);

/// Medium grey for secondary text on [lightSurfaceVariant].
const Color lightOnSurfaceVariant = Color(0xFF49454E);

/// Outline / divider color.
const Color lightOutline = Color(0xFF7A7580);

// ── Dark palette ──────────────────────────────────────────────────────────────

/// Lighter green that remains readable on a dark background.
const Color darkPrimary = Color(0xFF5B9E78);

/// Very dark green on [darkPrimary] — passes at ≈ 5.4 : 1.
const Color darkOnPrimary = Color(0xFF002112);

/// Dark green container for the primary hue.
const Color darkPrimaryContainer = Color(0xFF004225);

/// Light green on [darkPrimaryContainer].
const Color darkOnPrimaryContainer = Color(0xFFB6E5CB);

/// Lighter orange that keeps the accent personality at night.
const Color darkSecondary = Color(0xFFF4A261);

/// Dark brown on [darkSecondary] — white fails (≈ 2.0 : 1); dark brown passes at ≈ 7.4 : 1.
const Color darkOnSecondary = Color(0xFF3D1E00);

/// Dark orange-brown container.
const Color darkSecondaryContainer = Color(0xFF5A3200);

/// Light orange on [darkSecondaryContainer].
const Color darkOnSecondaryContainer = Color(0xFFFFDDB3);

/// Light pink-red for error in dark mode.
const Color darkError = Color(0xFFFFB4AB);

/// Very dark red on [darkError].
const Color darkOnError = Color(0xFF690005);

/// Dark red container.
const Color darkErrorContainer = Color(0xFF93000A);

/// Light red on [darkErrorContainer].
const Color darkOnErrorContainer = Color(0xFFFFDAD6);

/// Dark green-black surface.
const Color darkSurface = Color(0xFF0D1510);

/// Light lavender-grey on [darkSurface] — passes at ≈ 14.4 : 1.
const Color darkOnSurface = Color(0xFFE5E1E6);

/// Slightly lighter dark surface for variants.
const Color darkSurfaceVariant = Color(0xFF1E2920);

/// Muted grey for secondary text on [darkSurfaceVariant].
const Color darkOnSurfaceVariant = Color(0xFFCAC4D0);

/// Dark-mode outline / divider.
const Color darkOutline = Color(0xFF948F99);

// ── Semantic tokens (practice feedback) ──────────────────────────────────────

/// Green used for the "correct" / right answer button.  Applied in both
/// themes — always check contrast against the button's foreground color.
const Color practiceCorrect = Color(0xFF2E7D32);

/// White text on [practiceCorrect] passes at ≈ 5.1 : 1.
const Color practiceOnCorrect = Color(0xFFFFFFFF);

/// Orange-red for the "wrong" answer button.  Uses [lightError] palette.
const Color practiceWrong = Color(0xFFB3261E);

/// White text on [practiceWrong] passes at ≈ 6.1 : 1.
const Color practiceOnWrong = Color(0xFFFFFFFF);
