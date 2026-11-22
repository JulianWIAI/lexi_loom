# Lexi Loom — Bundled Font Licenses

**Last updated:** 2026-11-22

All fonts listed here are bundled as Flutter assets in `app/assets/fonts/`.
None are downloaded at runtime (the `google_fonts` package is not a dependency;
see `app/pubspec.yaml`).  OFL-1.1 license texts are stored in
`app/assets/fonts/licenses/` and registered via `LicenseRegistry` in
`app/lib/ui/theme/font_licenses.dart` so they appear in the About dialog.

---

## Font table

| Font | Role | Weights bundled | Version / commit | Source URL | License | RFN declared | Subset |
|------|------|-----------------|------------------|------------|---------|--------------|--------|
| **Plus Jakarta Sans** | UI (title, body, label) | 400, 500, 600, 700 | v2.7.1 (master) | <https://github.com/tokotype/PlusJakartaSans> | OFL-1.1 | **No** | No |
| **Fraunces** | Display serif (headword cards, large headings) | Regular 400, Bold 700, Italic | v1.000 (master) | <https://github.com/undercasetype/Fraunces> | OFL-1.1 | **No** | No |
| **Zen Maru Gothic** | Kana (hiragana / katakana only) | Regular 400 | main branch | <https://github.com/googlefonts/zen-marugothic> | OFL-1.1 | **No** | Yes — kana only |

---

## Copyright notices

```
Plus Jakarta Sans
Copyright 2020 The Plus Jakarta Sans Project Authors
(https://github.com/tokotype/PlusJakartaSans)

Fraunces
Copyright 2018 The Fraunces Project Authors
(https://github.com/undercasetype/Fraunces)

Zen Maru Gothic
Copyright 2021 The Zen Maru Gothic Project Authors
(https://github.com/googlefonts/zen-marugothic)
```

---

## Reserved Font Name status

No Reserved Font Name is declared in any of the three OFL.txt files.
Each file's preamble contains the OFL boilerplate definition of RFN
("'Reserved Font Name' refers to any names specified as such after the
copyright statement(s)…") but does not name any reserved names after
the copyright line.

Consequence for the kana subset of Zen Maru Gothic: **the modified file
may keep the original family name**.  The pubspec.yaml family declaration
`ZenMaruGothic` and the Dart constant `kZenMaruGothic` are therefore
unchanged.

---

## APK font size budget

| File | Size |
|------|------|
| PlusJakartaSans-Regular.ttf | 126 KB |
| PlusJakartaSans-Medium.ttf | 126 KB |
| PlusJakartaSans-SemiBold.ttf | 126 KB |
| PlusJakartaSans-Bold.ttf | 126 KB |
| Fraunces-Regular.ttf | 70 KB |
| Fraunces-Bold.ttf | 70 KB |
| Fraunces-Italic.ttf | 83 KB |
| ZenMaruGothic-kana.ttf | 67 KB |
| **Total** | **794 KB** |

(Raw file sizes; the APK compresses assets, so the on-device delta is roughly
half this figure.)

---

## No-runtime-fetching confirmation

1. `google_fonts` does not appear in `app/pubspec.yaml` dependencies.
2. All font families are declared under `flutter.fonts` in `app/pubspec.yaml`
   as local asset paths — Flutter loads them from the asset bundle at startup.
3. `app/test/font_assets_test.dart` asserts that every TextTheme role resolves
   to one of the three declared family names; if a family were absent from the
   bundle it would silently fall back to the system font and that test would
   fail on a device without the system font installed.
4. `grep -r "google_fonts" app/` returns no matches.

---

## About-page attribution text

The About screen must display (verbatim or equivalent):

> **Plus Jakarta Sans** (Regular, Medium, SemiBold, Bold) — Tokotype.
> OFL-1.1. Source: github.com/tokotype/PlusJakartaSans.
>
> **Fraunces** (Regular, Bold, Italic) — Undercase Type / Phaedra Charles,
> Flavia Zimbardi. OFL-1.1. Source: github.com/undercasetype/Fraunces.
>
> **Zen Maru Gothic** (kana subset) — Yoshimichi Ohira.
> OFL-1.1. Source: github.com/googlefonts/zen-marugothic.
