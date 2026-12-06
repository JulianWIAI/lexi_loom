# Lexi Loom — Design Specification

**Round D1 — Foundations** · 2026-11-22

---

## 1. Concept

Lexi Loom is a personal language-learning tool. Its visual language is *warm*, *scholarly*, and *world-aware* — evoking the pleasure of handling a well-made physical dictionary while making each language feel distinctly itself.

Three principles:
1. **Paper and ink.** Warm cream surfaces and deep emerald-ink typography, not clinical white and grey.
2. **Language worlds.** Every language has its own accent color and geometric motif drawn from its visual culture. The world transitions when you switch languages.
3. **Calm focus.** Motion is purposeful and brief. Errors are garnet (not shrieking red). Rewards are gold but quiet.

---

## 2. Color Tokens

### 2.1 Brand seeds

| Token | Hex | Use |
|-------|-----|-----|
| Emerald | `#0E5A45` | Primary (all interactive elements) |
| Ember | `#F26B2A` | Secondary / accent (CTAs, highlights) |
| Garnet | `#B02A3A` | Wrong answers / error states |
| Gold | `#E9B44C` | Rewards **only** — streaks, trophies, level completions. Never for text or controls. |

### 2.2 Paper theme (light)

| Role | Hex | Notes |
|------|-----|-------|
| Background | `#FBF6EC` | Warm cream — evokes aged paper |
| Surface | `#FFFBF4` | Card and sheet surfaces |
| onSurface (ink) | `#1B1A17` | Primary text — 18:1 on surface ✓ |
| onSurface muted | `#524F47` | Secondary text — 7.5:1 ✓ |
| Primary | `#0E5A45` | Emerald — 10.4:1 on surface ✓ |
| Secondary | `#F26B2A` | Ember — accent, NOT text on white |
| Error | `#B02A3A` | Garnet — 6.6:1 white on garnet ✓ |

### 2.3 Night-loom theme (dark)

| Role | Hex | Notes |
|------|-----|-------|
| Background | `#0D1510` | Deep emerald-black |
| Surface | `#141E18` | Raised card surfaces |
| onSurface | `#E8DFD3` | Warm near-white — 15.6:1 ✓ |
| Primary | `#4CAE88` | Lighter emerald — 7.3:1 ✓ |
| Secondary | `#F4904E` | Lighter ember — 6.1:1 ✓ |
| Error | `#E5758A` | Lighter garnet — 6.0:1 ✓ |

### 2.4 Elevation

Material 3 tinted elevation is used throughout. `ColorScheme.surfaceTint` is set to the brand primary (emerald) so elevated cards pick up a warm green tint instead of grey. No drop shadows on interactive surfaces; use tint + border to indicate depth.

---

## 3. Typography

Three font roles, all OFL-1.1-licensed and listed on the About page.
No fonts are downloaded at runtime; all are bundled as APK assets.

| Role | Family | Weights | Sizes | Use |
|------|--------|---------|-------|-----|
| UI | **Plus Jakarta Sans** (OFL-1.1) | 400, 500, 600, 700 | 11–22 sp | Labels, body, controls — all title/body/label TextTheme roles |
| Display serif | **Fraunces** (OFL-1.1) | Regular, Bold, Italic | 24–57 sp | Headword cards, large kana display, section headings |
| Kana | **Zen Maru Gothic** kana subset (OFL-1.1) | Regular | Any | Hiragana/katakana; kanji fall through to system CJK |

**Font bundling**
- `assets/fonts/PlusJakartaSans-Regular.ttf` … `-Bold.ttf` (4 × ~126 KB)
- `assets/fonts/Fraunces-Regular.ttf`, `-Bold.ttf`, `-Italic.ttf` (~70–83 KB each)
- `assets/fonts/ZenMaruGothic-kana.ttf` — 67 KB kana-only subset produced with `pyftsubset` covering U+3041–U+309F (hiragana), U+30A0–U+30FF (katakana), U+31F0–U+31FF (phonetic extensions), U+0020–U+007E (ASCII fallback)
- OFL-1.1 license texts: `assets/fonts/licenses/OFL-{PlusJakartaSans,Fraunces,ZenMaruGothic}.txt`

**TextTheme mapping**
- `displayLarge` → `displaySmall`, `headlineLarge` → `headlineSmall`: Fraunces
- All other roles: system UI font

**Applying the kana font in widgets**
```dart
Text(
  entry.reading,
  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
    fontFamily: kZenMaruGothic,
  ),
)
```

---

## 4. Language Worlds

Every supported language has a `LanguageThemeData` that provides:
- **accentLight / accentDark** — a hue calibrated for ≥ 4.5:1 contrast on the respective surface
- **motifPainter** — a `CustomPainter` with a culturally-inspired geometric pattern

| Language | Accent (light) | Accent (dark) | Motif |
|----------|---------------|---------------|-------|
| en | Ink `#1B1A17` | Near-white `#E8DFD3` | Dot grid |
| de | Dark saffron `#8C5E00` | Bright saffron `#F2C240` | Bauhaus geometry |
| es | Dark vermilion `#C04020` | Vermilion `#E4572E` | Azulejo tile flowers |
| fr | Deep cobalt `#2244B8` | Cobalt `#6680EE` | Diagonal stripes + sine curve |
| it | Dark plum `#702880` | Plum `#B06EC0` | Terrazzo speckle |
| nl | Deep sky `#007AAA` | Sky `#30BADE` | De Stijl / Mondrian grid |
| ja | Deep sakura `#C04870` | Sakura `#E87AA0` | Seigaiha wave scales |

**Note:** The brand saffron `#F2A900` and other saturated brand hues are reserved for decorative use at ≤ 10 % opacity. The `accentLight` values are darker, calibrated versions for use on text and interactive elements.

### 4.1 Motif opacity

Motif painters render at full color saturation. The `LanguageMotifHeader` widget applies 8 % opacity via `Opacity` around a `RepaintBoundary`. Use `LanguageMotifHeader` on:
- Dictionary headword card headers
- Category screen banners
- Empty-state illustrations
- Learn screen hero areas

### 4.2 Cross-fade behavior

When `languageCode` changes on `LanguageMotifHeader`:
- Both the background tint and the motif `AnimatedSwitcher` fade in 300 ms
- When `MediaQueryData.disableAnimations` is true, transitions are instant (0 ms)

---

## 5. Motion Rules

| Transition | Duration | Curve |
|------------|----------|-------|
| Language world (accent + motif) | 300 ms | `Curves.easeInOut` |
| Screen push/pop (go_router) | 300 ms | `Curves.easeInOut` |
| Feedback chip appear | 200 ms | `Curves.easeOut` |
| Answer correct/wrong color | 150 ms | `Curves.easeIn` |
| Bottom sheet open | 250 ms | `Curves.easeOut` |
| Ripple / splash | 120 ms | Material default |

**Reduce-motion**: all durations become 0 when `MediaQuery.of(context).disableAnimations` is true. Check this in every animated widget; never hard-code a non-zero duration without the guard.

**Spring curves**: reserve `Curves.elasticOut` for celebratory moments (level-up trophy, streak milestone) only. Do not use springs for navigation or standard state transitions.

---

## 6. Haptic Rules

| Event | Haptic | Note |
|-------|--------|------|
| Correct answer | `HapticFeedback.lightImpact` | Positive confirmation |
| Wrong answer | `HapticFeedback.mediumImpact` | Stronger signal |
| Level-up / milestone | `HapticFeedback.heavyImpact` | Celebratory |
| Navigation tap | None | Do not add haptics to ordinary navigation |
| Long press (compare tray) | `HapticFeedback.selectionClick` | Standard long-press feedback |

Always wrap haptic calls in `if (!mounted) return` guards in async contexts.

---

## 7. Do / Don't

| Do | Don't |
|----|-------|
| Use `ColorScheme` tokens for all colors | Hard-code hex values in widget files |
| Use Fraunces for headwords and large display text | Use Fraunces for body text or labels |
| Apply the kana font with `copyWith(fontFamily: kZenMaruGothic)` | Bundle the full Zen Maru Gothic (3.7 MB) |
| Use `LanguageMotifHeader` for culturally-tinted headers | Draw motif colors at > 10 % opacity |
| Use `AppColorExtension.gold` for rewards exclusively | Use gold for buttons, text, error states |
| Test every new color pair with `contrastRatio()` from `theme_contrast_test.dart` | Assume a color passes without measuring |
| Use `Theme.of(context).extension<AppColorExtension>()!` for semantic tokens | Access practice/reward colors as literals |
| Set `duration: Duration.zero` when `MediaQuery.disableAnimations` is true | Hardcode non-zero durations unconditionally |
| Write `shouldRepaint` returning `false` for all stateless motif painters | Let motif painters return `true` unnecessarily |

---

## 8. Font Attribution (About page)

The About screen must display (see `docs/LICENSES.md` for full detail):

> **Plus Jakarta Sans** (Regular, Medium, SemiBold, Bold) — Tokotype. OFL-1.1. Source: github.com/tokotype/PlusJakartaSans.
>
> **Fraunces** (Regular, Bold, Italic) — Undercase Type / Phaedra Charles, Flavia Zimbardi. OFL-1.1. Source: github.com/undercasetype/Fraunces.
>
> **Zen Maru Gothic** (kana subset) — Yoshimichi Ohira. OFL-1.1. Source: github.com/googlefonts/zen-marugothic.
