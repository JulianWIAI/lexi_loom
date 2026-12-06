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

---

# Third-party licenses — Data pipeline

This section records the licenses of third-party data and software used by the
data pipeline.  See also `docs/DATA_SOURCES.md` for source URLs and versions.

---

## Princeton WordNet 3.1

Used by: `data-pipeline/pipeline/wordnet_categories.py` (via NLTK) for
supplementary semantic category assignment during `build-base`.

WordNet is not distributed with this repository.  It is downloaded at build
time by NLTK's downloader (`python -m nltk.downloader wordnet`).  The
generated `base.db` and language packs are derived from WordNet data and
therefore carry this license obligation.

**License (WordNet 3.1 License):**

```
WordNet Release 3.1

This software and database is being provided to you, the LICENSEE, by Princeton
University under the following license. By obtaining, using and/or copying this
software and database, you agree that you have read, understood, and will comply
with these terms and conditions.:

Permission to use, copy, modify and distribute this software and database and
its documentation for any purpose and without fee or royalty is hereby granted,
provided that you agree to comply with the following copyright notice and
statements, including the disclaimer, and that the same appear on ALL copies of
the software, database and documentation, including modifications that you make
for internal use or for distribution.

WordNet 3.1 Copyright 2011 by Princeton University. All rights reserved.

THIS SOFTWARE AND DATABASE IS PROVIDED "AS IS" AND PRINCETON UNIVERSITY MAKES NO
REPRESENTATIONS OR WARRANTIES, EXPRESS OR IMPLIED. BY WAY OF EXAMPLE, BUT NOT
LIMITATION, PRINCETON UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES OF
MERCHANT- ABILITY OR FITNESS FOR ANY PARTICULAR PURPOSE OR THAT THE USE OF THE
LICENSED SOFTWARE, DATABASE OR DOCUMENTATION WILL NOT INFRINGE ANY THIRD PARTY
PATENTS, COPYRIGHTS, TRADEMARKS OR OTHER RIGHTS.

The name of Princeton University or Princeton may not be used in advertising or
publicity pertaining to distribution of the software and/or database. Title to
copyright in this software, database and any associated documentation shall at
all times remain with Princeton University and LICENSEE agrees to preserve same.
```

**Attribution requirement:** The About page of the app must include the text:
"Portions of this software use WordNet 3.1, Copyright 2011 by Princeton
University. All rights reserved. See <https://wordnet.princeton.edu/>."

---

## NLTK (Natural Language Toolkit)

Used by: `data-pipeline/pipeline/wordnet_categories.py` to access WordNet.

NLTK is a build-time tool only; it is not bundled with the app or the
generated database files.  No attribution is required in the app itself.

License: Apache License 2.0  
Homepage: <https://www.nltk.org/>
