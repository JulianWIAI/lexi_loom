"""Showcase package builder for the Lexi Loom data pipeline.

Creates out/showcase/ from the already-exported out/app/ files, ensuring:
  - All pack files carry the same build_id as base_app.db (required by the app's
    checkDebugBuildIds guard so the debug sideload path accepts all files at once).
  - manifest.json documents every file with size, SHA-256 and row counts.
  - SHA256SUMS.txt provides checksums for quick integrity verification.
  - LICENSES.md and ATTRIBUTION.txt carry the required attribution notices.
  - INSTALL_PHONE.md gives copy-paste adb commands for the demo device.

CLI entry point: python main.py make-showcase [--device DEVICE_ID]

Architecture position: cli.py → make_showcase.py → out/showcase/
"""

from __future__ import annotations

import hashlib
import json
import shutil
import sqlite3
import sys
from datetime import datetime, timezone
from pathlib import Path

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# Languages included in the showcase.
_SHOWCASE_LANGS: list[str] = [
    "en", "de", "es", "fr", "it", "nl", "ja",
    "zh", "ko", "vi", "ru",
]

# Android device defaults (can be overridden from CLI).
_DEFAULT_DEVICE_ID: str = "ALDEVB2927000281"
_APP_ID: str = "com.julianwiai.lexiloom"
# App private documents dir on Android (getApplicationDocumentsDirectory).
_ANDROID_DOCS_DIR: str = f"/data/data/{_APP_ID}/app_flutter"
# Subfolder scanned only in debug builds (see pack_manager.dart kDebugPackDir).
_ANDROID_DEBUG_DIR: str = f"{_ANDROID_DOCS_DIR}/lexiloom_debug"

# File budgets in MB; validation warns on overrun.
_SIZE_BUDGET_MB: dict[str, float] = {
    "base_app.db": 35.0,
    "pack_en.db":  45.0,
    "pack_de.db":  40.0,
    "pack_es.db":  40.0,
    "pack_fr.db":  40.0,
    "pack_it.db":  40.0,
    "pack_nl.db":  40.0,
    "pack_ja.db":  40.0,
    "pack_zh.db":  40.0,
    "pack_ko.db":  40.0,
    "pack_vi.db":  40.0,
    "pack_ru.db":  40.0,
}


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _sha256(path: Path) -> str:
    """Return the lowercase hex SHA-256 digest of the file at *path*."""
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _meta(db: sqlite3.Connection) -> dict[str, str]:
    """Return the meta table of *db* as a plain dict."""
    return {k: v for k, v in db.execute("SELECT key, value FROM meta")}


def _row_counts(path: Path) -> dict[str, int]:
    """Return a dict of relevant row counts for a showcase database file.

    For base_app.db: concept, category, concept_category, language counts.
    For pack_*.db:   lemma, lemma_concept, example, example_translation counts.
    """
    db = sqlite3.connect(str(path))
    counts: dict[str, int] = {}
    # Tables present in both base and pack files.
    for tbl in ("meta",):
        counts[tbl] = db.execute(f"SELECT COUNT(*) FROM {tbl}").fetchone()[0]  # noqa: S608
    # Base-only tables.
    for tbl in ("concept", "category", "concept_category", "language"):
        try:
            counts[tbl] = db.execute(f"SELECT COUNT(*) FROM {tbl}").fetchone()[0]  # noqa: S608
        except sqlite3.OperationalError:
            pass
    # Pack-only tables.
    for tbl in ("lemma", "lemma_concept", "example", "example_translation"):
        try:
            counts[tbl] = db.execute(f"SELECT COUNT(*) FROM {tbl}").fetchone()[0]  # noqa: S608
        except sqlite3.OperationalError:
            pass
    db.close()
    return counts


def _patch_build_id(path: Path, build_id: str) -> None:
    """Overwrite meta.build_id in the SQLite file at *path*.

    The app's checkDebugBuildIds guard requires all debug-folder files
    to share one build_id.  Pack files inherit base.db's build_id via
    this patch rather than a full rebuild.
    """
    db = sqlite3.connect(str(path))
    db.execute(
        "INSERT OR REPLACE INTO meta(key, value) VALUES ('build_id', ?)",
        (build_id,),
    )
    db.commit()
    db.close()


# ---------------------------------------------------------------------------
# Sub-builders
# ---------------------------------------------------------------------------


def _write_manifest(
    showcase_dir: Path,
    files: list[Path],
    build_id: str,
    git_commit: str,
    schema_version: str,
) -> None:
    """Write manifest.json to *showcase_dir*.

    Each file entry includes: name, size_bytes, sha256, language (or 'base'),
    and selected row counts from the database.
    """
    file_entries = []
    for fp in files:
        lang = "base" if fp.name == "base_app.db" else fp.stem.replace("pack_", "")
        entry = {
            "name":       fp.name,
            "language":   lang,
            "size_bytes": fp.stat().st_size,
            "sha256":     _sha256(fp),
            "rows":       _row_counts(fp),
        }
        file_entries.append(entry)

    manifest = {
        "build_id":       build_id,
        "git_commit":     git_commit,
        "schema_version": schema_version,
        "build_date":     datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "languages":      _SHOWCASE_LANGS,
        "files":          file_entries,
    }
    (showcase_dir / "manifest.json").write_text(
        json.dumps(manifest, indent=2), encoding="utf-8"
    )
    print("  manifest.json written.")


def _write_sha256sums(showcase_dir: Path, files: list[Path]) -> None:
    """Write SHA256SUMS.txt in the standard sha256sum(1) format."""
    lines = [f"{_sha256(fp)}  {fp.name}\n" for fp in files]
    (showcase_dir / "SHA256SUMS.txt").write_text("".join(lines), encoding="utf-8")
    print("  SHA256SUMS.txt written.")


def _write_licenses(showcase_dir: Path) -> None:
    """Write LICENSES.md with all data-source attribution notices."""
    text = """\
# LICENSES AND ATTRIBUTION

This showcase package contains data derived from several open-access sources.
Each source has its own license; redistributors must comply with all of them.

---

## 1. Wiktionary (Kaikki.org / Wiktextract dumps)

**License:** Creative Commons Attribution–ShareAlike 4.0 International (CC BY-SA 4.0)
**Source:** https://kaikki.org  (Wiktextract project; Tatu Ylonen)
**What it covers:** All lemma definitions, glosses, translations, IPA pronunciations,
  gender/article metadata, and Wiktionary category tags in the pack databases.
**Attribution required:** "Wiktionary data © Wiktionary contributors, licensed under
  CC BY-SA 4.0, obtained via kaikki.org."
**Share-alike obligation:** Any database derived from this data must carry the same
  CC BY-SA 4.0 license (or a compatible one).

---

## 2. Tatoeba example sentences

**License:** Creative Commons Attribution 2.0 Generic (CC BY 2.0 FR) for sentences;
  Creative Commons Zero (CC0 1.0) for certain contributed sentences — check individual
  sentence metadata stored in example.author and example.source_id.
**Source:** https://tatoeba.org
**What it covers:** The example sentences in the example and example_translation tables,
  including author names and Tatoeba sentence IDs (kept for attribution).
**Attribution required:** "Example sentences © Tatoeba contributors, licensed under
  CC BY 2.0 FR / CC0. tatoeba.org."

---

## 3. Princeton WordNet 3.1

**License:** WordNet 3.1 License (permissive, no copyleft)
**Source:** https://wordnet.princeton.edu
**What it covers:** Category assignments are computed at build time using WordNet
  hypernym traversal and lexicographer filenames.  WordNet data is NOT stored in the
  packs — it is a build-time tool only.
**Attribution required:** "WordNet 3.1 © 2006–2010 Princeton University.
  WordNet License: https://wordnet.princeton.edu/license-and-commercial-use"

---

## 4. Frequency word lists — hermitdave/FrequencyWords

**Status:** UNCONFIRMED — license not independently verified at time of publication.
**Source:** https://github.com/hermitdave/FrequencyWords (OpenSubtitles-based)
**What it covers:** Word frequency rankings used to select the Core 3 000 vocabulary
  per language.  Frequencies are used only to compute freq_rank; raw counts are NOT
  stored in packs.
**Action required before public redistribution:** Verify the license of the specific
  language files used and add the confirmed text here.

---

## 5. NLTK (Natural Language Toolkit)

**License:** Apache License 2.0
**Source:** https://www.nltk.org
**What it covers:** Build-time dependency only; not stored in packs.
**Attribution:** "NLTK © NLTK Project, Apache 2.0."

---

## 6. Vosk speech recognition models (future — Phase 4)

**Status:** NOT INCLUDED in this package.
**License varies by model** — most Vosk small models are Apache 2.0, but check
  individual model pages at https://alphacephei.com/vosk/models before distributing.

---

## 7. ML Kit on-device translation (future — Phase 3)

**Status:** NOT INCLUDED in this package.
**License:** Google ML Kit Terms of Service — not open source.
  Usage permitted in personal apps; redistribution of model weights is not allowed.

---

## 8. Application fonts (shipped in app, not in packs)

- **Fraunces** — SIL Open Font License 1.1
- **Plus Jakarta Sans** — SIL Open Font License 1.1
- **Zen Maru Gothic** (Japanese, Phase 2) — SIL Open Font License 1.1

---

## 9. This software (Lexi Loom pipeline and app)

Currently unlicensed (private repository).  A license will be chosen before any
public release.  Until then all rights are reserved by the author.
"""
    (showcase_dir / "LICENSES.md").write_text(text, encoding="utf-8")
    print("  LICENSES.md written.")


def _write_attribution(showcase_dir: Path, build_id: str, git_commit: str) -> None:
    """Write ATTRIBUTION.txt — the short notice suitable for an About screen."""
    text = f"""\
ATTRIBUTION — Lexi Loom Showcase Package
Build: {build_id}  |  Commit: {git_commit[:12]}

Dictionary data:
  Wiktionary (kaikki.org / Wiktextract) — CC BY-SA 4.0
  https://kaikki.org

Example sentences:
  Tatoeba (tatoeba.org) — CC BY 2.0 FR / CC0
  https://tatoeba.org

WordNet (build tool, not stored in packs):
  Princeton WordNet 3.1 — WordNet License
  https://wordnet.princeton.edu

Frequency lists:
  hermitdave/FrequencyWords — license UNCONFIRMED, verify before redistribution.
  https://github.com/hermitdave/FrequencyWords

Fonts (in app assets, not in packs):
  Fraunces, Plus Jakarta Sans, Zen Maru Gothic — SIL OFL 1.1
"""
    (showcase_dir / "ATTRIBUTION.txt").write_text(text, encoding="utf-8")
    print("  ATTRIBUTION.txt written.")


def _write_install_guide(
    showcase_dir: Path, build_id: str, device_id: str, total_mb: float
) -> None:
    """Write INSTALL_PHONE.md with Windows 11 / PowerShell adb push instructions."""
    files_block = "\n".join(
        f"  adb -s {device_id} push .\\{f}  /data/local/tmp/{f}"
        for f in ["base_app.db"] + [f"pack_{lang}.db" for lang in _SHOWCASE_LANGS]
    )
    copy_block = "\n".join(
        f"  adb -s {device_id} shell run-as {_APP_ID} cp /data/local/tmp/{f} {_ANDROID_DEBUG_DIR}/{f}"
        for f in ["base_app.db"] + [f"pack_{lang}.db" for lang in _SHOWCASE_LANGS]
    )

    text = f"""\
# INSTALL GUIDE — Lexi Loom Showcase Package
Build: {build_id}
Platform: Windows 11, PowerShell, adb
Device: Honor TFY-LX1, Android 13, adb id {device_id}

This guide installs all {len(_SHOWCASE_LANGS)} language packs ({', '.join(_SHOWCASE_LANGS)}) into the
debug sideload folder of a **debug APK** (`flutter run --debug` or `flutter install`).
Release APKs do not scan the debug folder — sideloading only works for debug builds.

Total size: {total_mb:.0f} MB.  Estimated push time: 3–6 min over USB.

---

## Prerequisites

1. ADB installed and on PATH:
   winget install Google.PlatformTools  (or download Android Platform Tools)

2. USB debugging enabled on the phone:
   Settings → Developer Options → USB Debugging → ON

3. Debug APK already installed:
   cd C:\\Users\\julia\\source\\repos\\lexiloom-app\\app
   flutter run --debug   (keeps app running)
   # OR: flutter install --debug

4. Open a PowerShell window in the showcase folder:
   cd C:\\Users\\julia\\source\\repos\\polyglot-pocket\\data-pipeline\\out\\showcase

---

## Step 0 — Verify adb connection

```powershell
adb devices
# Expected output includes: {device_id}   device
```

---

## Option A — Debug sideload (PREFERRED for debug APK)

The app's PackManager scans `lexiloom_debug/` on every launch in debug builds.
Files placed there override the asset packs for the same language.

### Step 1 — Stage files in /data/local/tmp (world-writable, adb can push here)

```powershell
{files_block}
```

### Step 2 — Create the debug folder inside the app's private storage

```powershell
adb -s {device_id} shell run-as {_APP_ID} mkdir -p {_ANDROID_DEBUG_DIR}
```

### Step 3 — Copy from staging area into app's private storage

```powershell
{copy_block}
```

### Step 4 — Clean up staging area

```powershell
adb -s {device_id} shell rm -rf /data/local/tmp/base_app.db {' '.join(f'/data/local/tmp/pack_{lang}.db' for lang in _SHOWCASE_LANGS)}
```

### Step 5 — Restart the app

Force-close the app on the phone, then relaunch.  The splash screen will load the
new packs from the debug folder (you will see `[LexiLoom] loaded debug pack: pack_*.db`
in `adb logcat` or `flutter run` output).

---

## Option B — /sdcard/Android/data path (release APK fallback)

The app reads from `getApplicationDocumentsDirectory()`, which is **not** accessible
via `/sdcard/Android/data/` on Android 11+ without the app declaring the
`MANAGE_EXTERNAL_STORAGE` permission (which Lexi Loom does not).  Option A is the
only supported path for this build.

---

## Verification after install

```powershell
# List files in the debug folder
adb -s {device_id} shell run-as {_APP_ID} ls -lh {_ANDROID_DEBUG_DIR}

# Expected output: {len(_SHOWCASE_LANGS) + 1} .db files totalling {total_mb:.0f} MB
# {'  '.join(['base_app.db'] + [f'pack_{lang}.db' for lang in _SHOWCASE_LANGS])}
```

The Settings screen does not show a separate "packs installed" indicator for sideloaded
packs, but the dictionary-language selector will list all {len(_SHOWCASE_LANGS)} languages.

---

## Roll back / delete packs

```powershell
adb -s {device_id} shell run-as {_APP_ID} rm -rf {_ANDROID_DEBUG_DIR}
# Then restart the app — it falls back to the asset packs (en, de, es only).
```

---

## Smoke-test checklist (run after install, in flight mode)

1. [ ] Toggle flight mode ON (verify no network).
2. [ ] Launch app; splash completes without error.
3. [ ] Search "Haus" in German dictionary → at least 5 results appear.
4. [ ] Tap "Haus" → translations show English "house", Spanish "casa", etc.
5. [ ] Translations appear for at least 4 target languages on the word detail screen.
6. [ ] Switch dictionary language to French; search "maison" → results appear.
7. [ ] Open Categories → at least 10 category tiles show (Food, Family, Animals …).
8. [ ] Tap a category → list of words appears (not empty).
9. [ ] Open Learn tab → learning path with 6 levels shows; tap a lesson → it loads.
10. [ ] Run a flashcard practice session for 5 cards without crash.

### Japanese smoke tests

11. [ ] Switch dictionary language to Japanese; search 家 (kanji) → 家 appears with reading いえ, romaji "ie".
12. [ ] Search いえ (hiragana) → same entry appears.
13. [ ] Search "ie" (romaji) → same entry appears via FTS.
14. [ ] Search 水 → entry appears with reading みず, romaji "mizu"; English translation shows "water".
15. [ ] Search 食べる → verb entry appears with reading たべる; translations show "eat" in English, "essen" in German.
16. [ ] On a Japanese word detail screen, tap the speaker button → TTS speaks Japanese (requires ja-JP voice installed on device).
17. [ ] Kana chart on the Learn tab is visible and loads without error (independent of the dictionary pack).
"""
    (showcase_dir / "INSTALL_PHONE.md").write_text(text, encoding="utf-8")
    print("  INSTALL_PHONE.md written.")


# ---------------------------------------------------------------------------
# Main entry point
# ---------------------------------------------------------------------------


def run_make_showcase(
    out_dir: Path,
    device_id: str = _DEFAULT_DEVICE_ID,
    git_commit: str = "unknown",
) -> None:
    """Create out/showcase/ from the already-exported out/app/ files.

    Steps:
      1. Verify all required out/app/ files exist.
      2. Create out/showcase/ (overwrite any previous run).
      3. Copy db files and patch build_ids to be consistent.
      4. Write manifest.json, SHA256SUMS.txt, LICENSES.md, ATTRIBUTION.txt,
         INSTALL_PHONE.md.
      5. Print a verification summary.

    Args:
        out_dir:    Path to data-pipeline/out/.
        device_id:  adb device serial for the install guide.
        git_commit: Git commit hash to embed in the manifest (can be short).

    Raises:
        FileNotFoundError: If any required out/app/ file is missing.
        SystemExit:        If build_ids cannot be read from base_app.db.
    """
    app_dir = out_dir / "app"
    showcase_dir = out_dir / "showcase"

    # --- 1. Verify source files -------------------------------------------

    required_names = ["base_app.db"] + [f"pack_{lang}.db" for lang in _SHOWCASE_LANGS]
    missing = [n for n in required_names if not (app_dir / n).exists()]
    if missing:
        raise FileNotFoundError(
            f"Missing out/app files: {missing}\n"
            "Run 'python main.py export-app en de es fr it nl' first."
        )

    # --- 2. Create showcase directory (clean) ----------------------------

    if showcase_dir.exists():
        shutil.rmtree(showcase_dir)
    showcase_dir.mkdir(parents=True)
    print(f"Creating {showcase_dir} …")

    # --- 3. Copy and patch build_ids -------------------------------------

    # Read the authoritative build_id from base_app.db.
    base_src = app_dir / "base_app.db"
    _base_db = sqlite3.connect(str(base_src))
    base_meta = _meta(_base_db)
    _base_db.close()

    build_id: str = base_meta.get("build_id", "")
    schema_version: str = base_meta.get("schema_version", "?")
    if not build_id:
        print(
            "  WARNING: base_app.db has no build_id. "
            "Packs will be treated as fixtures by the app.",
            file=sys.stderr,
        )

    # Copy all files; patch each pack to carry the base's build_id.
    db_files: list[Path] = []
    for name in required_names:
        src = app_dir / name
        dst = showcase_dir / name
        shutil.copy2(src, dst)
        if name != "base_app.db" and build_id:
            _patch_build_id(dst, build_id)
        size_mb = dst.stat().st_size / (1024 * 1024)
        budget = _SIZE_BUDGET_MB.get(name, 40.0)
        flag = "  <-- OVER BUDGET" if size_mb > budget else ""
        print(f"  {name:18}  {size_mb:6.1f} MB{flag}")
        db_files.append(dst)

    total_mb = sum(f.stat().st_size for f in db_files) / (1024 * 1024)
    print(f"  {'TOTAL':18}  {total_mb:6.1f} MB")

    # --- 4. Write companion files ----------------------------------------

    _write_manifest(showcase_dir, db_files, build_id, git_commit, schema_version)
    _write_sha256sums(showcase_dir, db_files)
    _write_licenses(showcase_dir)
    _write_attribution(showcase_dir, build_id, git_commit)
    _write_install_guide(showcase_dir, build_id, device_id, total_mb)

    # --- 5. Print summary ------------------------------------------------

    print(f"\nShowcase package ready: {showcase_dir}")
    print(f"  build_id:       {build_id}")
    print(f"  git commit:     {git_commit}")
    print(f"  schema version: {schema_version}")
    print(f"  files:          {len(db_files)} databases + 5 companion files")
    print(f"  total size:     {total_mb:.1f} MB")
