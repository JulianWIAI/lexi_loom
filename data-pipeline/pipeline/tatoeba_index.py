"""Tatoeba sentence loader and lookup index.

Downloads of sentences.csv and links.csv from https://downloads.tatoeba.org/exports/
are loaded once into memory, indexed by language and by unaccented word token,
so that build_pack.py can look up one example sentence per lemma quickly.

Tatoeba file formats
--------------------
sentences.csv:  TAB-separated, three columns: sentence_id, lang, text
                lang is a 3-letter ISO 639-3 code (eng, deu, spa, ...)
links.csv:      TAB-separated, two columns: sentence_id, translation_id
                Both IDs reference rows in sentences.csv.

Architecture position: imported by build_pack.py.
"""

from __future__ import annotations

import re
from pathlib import Path

from pipeline.normalizer import text_unaccented

# Map from BCP-47 language codes (used in the app) to Tatoeba's 3-letter codes.
LANG_TO_TATOEBA: dict[str, str] = {
    'en': 'eng',
    'de': 'deu',
    'fr': 'fra',
    'es': 'spa',
    'nl': 'nld',
    'it': 'ita',
    'ja': 'jpn',
}

# Minimum and maximum sentence length (in characters) for example selection.
# Too-short sentences are likely fragments; too-long ones overwhelm the UI.
_MIN_CHARS: int = 10
_MAX_CHARS: int = 120


def _tokenize(text: str) -> list[str]:
    """Split *text* into lowercase unaccented word tokens.

    Splits on any sequence of non-alphabetic characters (spaces, punctuation,
    hyphens, digits).  Returns only tokens of two or more characters to avoid
    matching single-letter false positives.

    Args:
        text: Sentence string.

    Returns:
        List of lowercase unaccented word tokens.
    """
    # Split on anything that is not a Unicode letter or apostrophe.
    raw_tokens = re.split(r"[^\w']+", text, flags=re.UNICODE)
    return [text_unaccented(t) for t in raw_tokens if len(t) >= 2]


class TatoebaIndex:
    """In-memory index of Tatoeba sentences for fast per-lemma lookup.

    Usage::

        idx = TatoebaIndex()
        idx.load(sentences_path, links_path, lang_codes=['en', 'de', 'es'])
        result = idx.find_example('de', 'bank')
        if result:
            text, translation_en, sentence_id = result

    Only the languages listed in *lang_codes* are kept in memory to limit RAM
    usage; call load() once before any find_example() calls.
    """

    def __init__(self) -> None:
        """Initialise an empty index.  Call load() before find_example()."""
        # sentence_id → (lang_bcp47, text)
        self._sentences: dict[int, tuple[str, str]] = {}
        # (lang_bcp47, unaccented_token) → sentence_id of the shortest good sentence
        self._token_index: dict[tuple[str, str], int] = {}
        # sentence_id → list of linked sentence_ids (all languages)
        self._links: dict[int, list[int]] = {}
        # Tatoeba 3-letter code → BCP-47 code for the loaded languages
        self._tatoeba_to_bcp: dict[str, str] = {}

    def load(
        self,
        sentences_path: Path,
        links_path: Path,
        lang_codes: list[str],
    ) -> None:
        """Load and index sentences and translation links for *lang_codes*.

        This method reads both files sequentially.  With the full sentences.csv
        (762 MB) the first pass takes ~30 s; subsequent pack builds share the
        same TatoebaIndex instance so loading happens once per pipeline run.

        Args:
            sentences_path: Path to sentences.csv (TAB-separated, uncompressed).
            links_path:     Path to links.csv (TAB-separated, uncompressed).
            lang_codes:     BCP-47 codes to load, e.g. ['en', 'de', 'es'].

        Raises:
            FileNotFoundError: If either file does not exist.
        """
        for p in (sentences_path, links_path):
            if not p.exists():
                raise FileNotFoundError(
                    f"Tatoeba file not found: {p}\n"
                    "Run 'python main.py fetch' first."
                )

        # Build the reverse map: tatoeba code → bcp47
        for bcp, tat in LANG_TO_TATOEBA.items():
            if bcp in lang_codes:
                self._tatoeba_to_bcp[tat] = bcp

        wanted_tatoeba_codes = set(self._tatoeba_to_bcp.keys())
        print(f"  Loading Tatoeba sentences for {sorted(wanted_tatoeba_codes)} …")

        # --- Pass 1: load sentences -----------------------------------------
        # sentences.csv columns: sentence_id <TAB> lang <TAB> text
        sentence_lengths: dict[int, int] = {}
        with sentences_path.open(encoding='utf-8', errors='replace') as fh:
            for line in fh:
                line = line.rstrip('\n')
                parts = line.split('\t', 2)
                if len(parts) < 3:
                    continue
                try:
                    sid = int(parts[0])
                except ValueError:
                    continue  # skip header or malformed line
                lang_tat = parts[1]
                text = parts[2]
                if lang_tat not in wanted_tatoeba_codes:
                    continue
                if not (_MIN_CHARS <= len(text) <= _MAX_CHARS):
                    continue
                bcp = self._tatoeba_to_bcp[lang_tat]
                self._sentences[sid] = (bcp, text)
                sentence_lengths[sid] = len(text)

        print(f"  Loaded {len(self._sentences):,} sentences.")

        # --- Pass 2: load links ---------------------------------------------
        # links.csv columns: sentence_id <TAB> translation_id
        # We only keep links where both endpoints are in our sentence set.
        print("  Loading Tatoeba links …")
        link_count = 0
        with links_path.open(encoding='utf-8', errors='replace') as fh:
            for line in fh:
                parts = line.strip().split('\t')
                if len(parts) < 2:
                    continue
                try:
                    sid = int(parts[0])
                    tid = int(parts[1])
                except ValueError:
                    continue
                if sid in self._sentences and tid in self._sentences:
                    self._links.setdefault(sid, []).append(tid)
                    link_count += 1
        print(f"  Loaded {link_count:,} relevant links.")

        # --- Pass 3: build token index --------------------------------------
        # For each sentence keep only the shortest sentence per token so that
        # find_example() returns concise examples without iterating.
        print("  Building token index …")
        for sid, (bcp, text) in self._sentences.items():
            tokens = _tokenize(text)
            for token in set(tokens):  # deduplicate tokens within one sentence
                key = (bcp, token)
                existing = self._token_index.get(key)
                if existing is None or sentence_lengths[sid] < sentence_lengths.get(existing, 999):
                    self._token_index[key] = sid
        print(f"  Token index has {len(self._token_index):,} entries.")

    def find_example(
        self,
        lang_code: str,
        lemma_unaccented: str,
    ) -> tuple[str, str | None, str] | None:
        """Return one example sentence for *lemma_unaccented* in *lang_code*.

        Performs a whole-word match: the unaccented lemma must appear as a
        standalone token in the sentence (not as a substring of another word).
        Prioritises the shortest sentence that matched during indexing.

        Args:
            lang_code:        BCP-47 language code, e.g. 'de'.
            lemma_unaccented: Lemma in unaccented lowercase form, e.g. 'bank'.

        Returns:
            Tuple of (sentence_text, english_translation_or_None, source_id)
            where source_id is the Tatoeba sentence_id as a string.
            Returns None if no suitable sentence is found.
        """
        key = (lang_code, lemma_unaccented)
        sid = self._token_index.get(key)
        if sid is None:
            return None

        _, text = self._sentences[sid]
        translation_en: str | None = None

        # Look for an English translation of this sentence via the links table.
        if lang_code != 'en':
            for linked_sid in self._links.get(sid, []):
                linked_bcp, linked_text = self._sentences.get(linked_sid, (None, ''))
                if linked_bcp == 'en':
                    translation_en = linked_text
                    break

        return text, translation_en, str(sid)
