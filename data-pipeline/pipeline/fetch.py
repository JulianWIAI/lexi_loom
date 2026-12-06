"""Download raw source files for the Lexi Loom pipeline.

Downloads all upstream data needed by build_base.py and build_pack.py into
data-pipeline/raw/.  Every download is resumable via HTTP Range requests and
re-runs are skipped when the local file already matches the server's
Content-Length.

Sources fetched:
  - Kaikki.org Wiktextract dumps: single all-languages EN dump (covers EN/DE/ES/FR/NL/IT)
  - Tatoeba: sentences.csv, links.csv
  - hermitdave/FrequencyWords: en, de, es, fr, nl, it 50k frequency lists

Architecture position: cli.py → fetch.py → data-pipeline/raw/
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

import requests

# ---------------------------------------------------------------------------
# Download manifest
# ---------------------------------------------------------------------------

# Each entry: (local_filename, url, description)
# URLs verified against source pages on 2026-11-18; re-verify before large runs.
_DOWNLOADS: list[tuple[str, str, str]] = [
    # Kaikki.org / Wiktextract JSONL dump ------------------------------------
    # The English Wiktionary extract contains entries for ALL languages
    # (English Wiktionary has pages for German, Spanish, etc. words too).
    # Each entry carries a 'lang_code' field (e.g. 'en', 'de', 'es') so
    # build_base and build_pack can filter to the language they need.
    # This single file replaces the previously planned separate DE/ES dumps
    # whose URLs returned 404. See docs/DECISIONS.md.
    # WARNING: ~2.9 GB compressed, ~10 GB uncompressed. Allow 30–90 min.
    (
        "kaikki_en.jsonl.gz",
        "https://kaikki.org/dictionary/raw-wiktextract-data.jsonl.gz",
        "Kaikki Wiktextract all-languages (~2.9 GB)",
    ),
    # Tatoeba sentence corpus ---------------------------------------------
    # Full sentence list; build_pack filters to eng/deu/spa rows.
    (
        "tatoeba_sentences.csv",
        "https://downloads.tatoeba.org/exports/sentences.csv",
        "Tatoeba sentences (~762 MB)",
    ),
    # Translation links between sentences (used to find EN translations).
    (
        "tatoeba_links.csv",
        "https://downloads.tatoeba.org/exports/links.csv",
        "Tatoeba links (~459 MB)",
    ),
    # hermitdave/FrequencyWords (OpenSubtitles-based) ---------------------
    # Plain-text word-frequency lists; replaces wordfreq (Python 3.14 incompatible).
    (
        "freq_en.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/en/en_50k.txt",
        "EN frequency list (hermitdave)",
    ),
    (
        "freq_de.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2016/de/de_50k.txt",
        "DE frequency list (hermitdave)",
    ),
    (
        "freq_es.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/es/es_50k.txt",
        "ES frequency list (hermitdave)",
    ),
    (
        "freq_fr.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/fr/fr_50k.txt",
        "FR frequency list (hermitdave)",
    ),
    (
        "freq_nl.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/nl/nl_50k.txt",
        "NL frequency list (hermitdave)",
    ),
    (
        "freq_it.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/it/it_50k.txt",
        "IT frequency list (hermitdave)",
    ),
    # Japanese: OpenSubtitles-based, pre-segmented by MeCab (hermitdave 2016).
    # Note: top entries are single-kana morphemes (particles, verb stems); the
    # pack build filters these via POS and content checks during entry ingestion.
    (
        "freq_ja.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2016/ja/ja_50k.txt",
        "JA frequency list (hermitdave)",
    ),
    (
        "freq_zh_cn.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/zh_cn/zh_cn_50k.txt",
        "ZH-CN frequency list (hermitdave)",
    ),
    (
        "freq_ko.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ko/ko_50k.txt",
        "KO frequency list (hermitdave)",
    ),
    (
        "freq_vi.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/vi/vi_50k.txt",
        "VI frequency list (hermitdave)",
    ),
    (
        "freq_ru.txt",
        "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ru/ru_50k.txt",
        "RU frequency list (hermitdave)",
    ),
]

# Chunk size for streaming downloads (8 MB per read).
_CHUNK_BYTES: int = 8 * 1024 * 1024


def _get_remote_size(url: str) -> int | None:
    """Return the Content-Length of *url* via a HEAD request, or None.

    Args:
        url: Remote URL to query.

    Returns:
        Integer byte count, or None if the server does not report a size.
    """
    try:
        resp = requests.head(url, timeout=15, allow_redirects=True)
        resp.raise_for_status()
        length = resp.headers.get("Content-Length")
        return int(length) if length else None
    except Exception:
        return None


def _download(url: str, dest: Path, description: str) -> None:
    """Download *url* to *dest* with resume support and progress display.

    If *dest* already exists:
    - If its size equals the remote Content-Length, the download is skipped.
    - Otherwise, a Range request is used to resume from the existing file size.

    Args:
        url:         Remote URL.
        dest:        Local destination path.
        description: Human-readable label shown in progress output.

    Raises:
        requests.HTTPError: If the server returns a non-2xx response.
        IOError:            If the local file cannot be written.
    """
    remote_size = _get_remote_size(url)
    local_size = dest.stat().st_size if dest.exists() else 0

    if remote_size is not None and local_size == remote_size:
        print(f"  [skip] {description} — already complete ({local_size:,} bytes)")
        return

    if local_size > 0:
        print(f"  [resume] {description} — continuing from byte {local_size:,}")
        headers = {"Range": f"bytes={local_size}-"}
        mode = "ab"  # append to resume
    else:
        print(f"  [download] {description}")
        headers = {}
        mode = "wb"

    with requests.get(url, headers=headers, stream=True, timeout=60) as resp:
        if resp.status_code not in (200, 206):
            resp.raise_for_status()

        # If we requested a range but got 200, the server sent the full file.
        # Appending it would corrupt the existing partial — restart from scratch.
        if resp.status_code == 200 and local_size > 0:
            print(f"  [restart] Server ignored Range header (200 not 206); restarting.")
            mode = "wb"
            downloaded = 0
        else:
            downloaded = local_size

        with dest.open(mode) as fh:
            for chunk in resp.iter_content(chunk_size=_CHUNK_BYTES):
                if chunk:
                    fh.write(chunk)
                    downloaded += len(chunk)
                    # Simple one-line progress: overwrite the same terminal line.
                    if remote_size:
                        pct = downloaded * 100 // remote_size
                        sys.stdout.write(
                            f"\r    {pct:3d}%  {downloaded:>12,} / {remote_size:,} bytes"
                        )
                    else:
                        sys.stdout.write(f"\r    {downloaded:>12,} bytes")
                    sys.stdout.flush()

    sys.stdout.write("\n")
    print(f"  [done]   {description}")


def run_fetch(raw_dir: Path) -> None:
    """Download all source files into *raw_dir*.

    Creates *raw_dir* if it does not exist.  Skips files that are already
    fully downloaded.  For large files (Kaikki EN dump ~2.9 GB) this command
    may take 30–90 minutes depending on connection speed.

    Args:
        raw_dir: Directory to save downloaded files, e.g. data-pipeline/raw/.

    Raises:
        requests.HTTPError: If any download fails with a non-retryable error.
    """
    raw_dir.mkdir(parents=True, exist_ok=True)
    print(f"Fetching {len(_DOWNLOADS)} source files into {raw_dir} …\n")

    for filename, url, description in _DOWNLOADS:
        dest = raw_dir / filename
        try:
            _download(url, dest, description)
        except Exception as exc:
            # Print the error but continue so other files can be fetched.
            print(f"\n  [ERROR] {description}: {exc}", file=sys.stderr)

    print("\nFetch complete.  Run 'python main.py build-base' next.")
