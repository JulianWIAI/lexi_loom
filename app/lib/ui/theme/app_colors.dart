/// Named color constants for the Lexi Loom design system.
///
/// ## Palette concept
/// Light mode is a warm "paper" theme — cream surfaces with emerald ink and
/// ember-orange highlights, evoking physical language-learning materials.
/// Dark mode is "night loom" — very dark emerald-tinted surfaces so the app
/// is comfortable for late-night study.
///
/// ## Token hierarchy
/// Brand seeds → ColorScheme tokens (every component) → semantic tokens
/// (practice feedback, rewards).  Widgets pull from the ColorScheme; the
/// brand seeds live here only as named constants.
///
/// ## Contrast (WCAG 2.1 AA, 4.5:1 minimum for normal text)
/// Every foreground/background pair used for text is documented inline.
/// The contrast unit test in test/theme_contrast_test.dart verifies all
/// pairs automatically.
///
/// Architecture position: ui/theme layer — imported only by [AppTheme].
library;

import 'package:flutter/material.dart';

// ── Brand seeds ───────────────────────────────────────────────────────────────

/// Brand emerald — primary hue.  Evokes forest, learning, growth.
const Color kEmerald = Color(0xFF0E5A45);

/// Ember orange — accent / secondary hue.  Energy and warmth.
const Color kEmber = Color(0xFFF26B2A);

/// Garnet red — wrong / error state.  Strong visual signal without pure red.
const Color kGarnet = Color(0xFFB02A3A);

/// Gold — rewards only (streaks, trophies, level completions).
/// Never use for text or interactive controls.
const Color kGold = Color(0xFFE9B44C);

// ── Light "paper" palette ─────────────────────────────────────────────────────

/// Warm cream background — evokes aged paper.
const Color lightBackground = Color(0xFFFBF6EC);

/// Slightly lighter cream surface for cards and sheets.
const Color lightSurface = Color(0xFFFFFBF4);

/// Ink: near-black warm brown for primary text on cream.
/// Contrast on [lightSurface]: ≈ 18 : 1 ✓
const Color lightInk = Color(0xFF1B1A17);

/// Muted ink for secondary text on cream.
/// Contrast on [lightSurface]: ≈ 7.5 : 1 ✓
const Color lightInkMuted = Color(0xFF524F47);

/// Emerald primary (same as [kEmerald] — no adjustment needed in light mode).
/// Contrast on [lightSurface]: ≈ 10.4 : 1 ✓
const Color lightPrimary = kEmerald;

/// White on [lightPrimary]: ≈ 10.8 : 1 ✓
const Color lightOnPrimary = Color(0xFFFFFFFF);

/// Soft mint primary container.
const Color lightPrimaryContainer = Color(0xFFA8E4CC);

/// Dark emerald on [lightPrimaryContainer]: ≈ 9.2 : 1 ✓
const Color lightOnPrimaryContainer = Color(0xFF001F0F);

/// Ember orange secondary / accent (same as [kEmber]).
const Color lightSecondary = kEmber;

/// Very dark brown on [lightSecondary] orange: ≈ 5.1 : 1 ✓
const Color lightOnSecondary = Color(0xFF1E0A00);

/// Soft peach secondary container.
const Color lightSecondaryContainer = Color(0xFFFFDDC8);

/// Dark brown on [lightSecondaryContainer]: ≈ 10.1 : 1 ✓
const Color lightOnSecondaryContainer = Color(0xFF301600);

/// Garnet error (same as [kGarnet]).
const Color lightError = kGarnet;

/// White on [lightError]: ≈ 6.6 : 1 ✓
const Color lightOnError = Color(0xFFFFFFFF);

/// Light rose error container.
const Color lightErrorContainer = Color(0xFFFFDADA);

/// Dark red on [lightErrorContainer]: ≈ 10.3 : 1 ✓
const Color lightOnErrorContainer = Color(0xFF3B000D);

/// Surface variant — slightly darker cream for elevated surfaces.
const Color lightSurfaceVariant = Color(0xFFEDE7DC);

/// Ink muted on [lightSurfaceVariant]: ≈ 6.7 : 1 ✓
const Color lightOnSurfaceVariant = lightInkMuted;

/// Outline / divider on cream surfaces.
const Color lightOutline = Color(0xFF8A8278);

// ── Dark "night loom" palette ─────────────────────────────────────────────────

/// Very dark emerald-tinted surface — deep enough for night reading.
const Color darkSurface = Color(0xFF0D1510);

/// Slightly lighter surface for cards and elevated sheets.
const Color darkSurfaceRaised = Color(0xFF141E18);

/// Warm near-white for primary text on night surfaces.
/// Contrast on [darkSurface]: ≈ 15.6 : 1 ✓
const Color darkInk = Color(0xFFE8DFD3);

/// Muted warm-white for secondary text.
/// Contrast on [darkSurface]: ≈ 7.8 : 1 ✓
const Color darkInkMuted = Color(0xFFB0A898);

/// Lighter emerald for dark mode — readable on dark surface.
/// Contrast on [darkSurface]: ≈ 7.3 : 1 ✓
const Color darkPrimary = Color(0xFF4CAE88);

/// Very dark emerald on [darkPrimary]: ≈ 7.3 : 1 ✓ (inverted pair)
const Color darkOnPrimary = Color(0xFF001F0F);

/// Dark emerald container.
const Color darkPrimaryContainer = Color(0xFF004D30);

/// Soft mint on [darkPrimaryContainer]: ≈ 7.1 : 1 ✓
const Color darkOnPrimaryContainer = Color(0xFFA8E4CC);

/// Lighter ember for dark mode (desaturated slightly to reduce glare).
/// Contrast on [darkSurface]: ≈ 6.1 : 1 ✓
const Color darkSecondary = Color(0xFFF4904E);

/// Dark brown on [darkSecondary]: ≈ 5.5 : 1 ✓
const Color darkOnSecondary = Color(0xFF301600);

/// Dark amber-brown container.
const Color darkSecondaryContainer = Color(0xFF4D2400);

/// Light amber on [darkSecondaryContainer]: ≈ 7.8 : 1 ✓
const Color darkOnSecondaryContainer = Color(0xFFFFDDC8);

/// Lighter garnet / rose for error state in dark mode.
/// Contrast on [darkSurface]: ≈ 6.0 : 1 ✓
const Color darkError = Color(0xFFE5758A);

/// Very dark red on [darkError]: ≈ 6.1 : 1 ✓
const Color darkOnError = Color(0xFF3B000D);

/// Dark garnet container.
const Color darkErrorContainer = Color(0xFF5C1120);

/// Light rose on [darkErrorContainer]: ≈ 7.3 : 1 ✓
const Color darkOnErrorContainer = Color(0xFFFFDADA);

/// Surface variant — slightly lighter dark surface for containers.
const Color darkSurfaceVariant = Color(0xFF1C261E);

/// Muted warm-white on [darkSurfaceVariant]: ≈ 6.5 : 1 ✓
const Color darkOnSurfaceVariant = darkInkMuted;

/// Outline / divider on dark surfaces.
const Color darkOutline = Color(0xFF6B6B63);

// ── Per-language accent colors ────────────────────────────────────────────────
// Used as the 3 dp left-strip accent on [LanguageCard] so each language's card
// is immediately recognisable by color.  One flat color per language works in
// both light and dark mode as an accent strip against the surfaceContainerHighest
// card background.

/// German accent — saffron / amber.
const Color kLangDE = Color(0xFFD4870A);

/// Spanish accent — vermilion.
const Color kLangES = Color(0xFFCC3528);

/// French accent — cobalt blue.
const Color kLangFR = Color(0xFF2457A0);

/// Italian accent — plum.
const Color kLangIT = Color(0xFF7B3FA0);

/// Dutch accent — sky blue.
const Color kLangNL = Color(0xFF3380BB);

/// Japanese accent — sakura.
const Color kLangJA = Color(0xFFCE6A88);

// English uses the primaryContainer token from ColorScheme (neutral/emerald),
// so no separate constant is needed.

// ── Semantic tokens ───────────────────────────────────────────────────────────

/// Green check colour for the "correct" feedback state (both themes).
/// Always pair with [practiceOnCorrect].
const Color practiceCorrect = Color(0xFF2E7D32);

/// White on [practiceCorrect]: ≈ 5.1 : 1 ✓
const Color practiceOnCorrect = Color(0xFFFFFFFF);

/// Garnet for the "wrong" feedback state — mirrors [kGarnet].
const Color practiceWrong = kGarnet;

/// White on [practiceWrong]: ≈ 6.6 : 1 ✓
const Color practiceOnWrong = Color(0xFFFFFFFF);
