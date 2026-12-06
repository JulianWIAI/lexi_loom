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
    'zh': 'zho',
    'ko': 'kor',
    'vi': 'vie',
    'ru': 'rus',
}

# Minimum and maximum sentence length in characters for initial sentence loading.
# Too-short sentences are likely fragments; too-long ones overwhelm the UI.
_MIN_CHARS: int = 10
_MAX_CHARS: int = 120

# Quality selection: prefer sentences in the 4–15 word range (split by whitespace).
_MIN_WORDS: int = 4
_MAX_WORDS: int = 15

# Maximum number of candidate sentence IDs kept per token to bound memory use.
_MAX_CANDIDATES_PER_TOKEN: int = 5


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


def _word_count(text: str) -> int:
    """Return the number of whitespace-delimited words in *text*.

    Args:
        text: Sentence string.

    Returns:
        Integer word count.
    """
    return len(text.split())


class TatoebaIndex:
    """In-memory index of Tatoeba sentences for fast per-lemma lookup.

    Usage::

        idx = TatoebaIndex()
        idx.load(sentences_path, links_path, lang_codes=['en', 'de', 'es'])
        result = idx.find_example('de', 'Bank', 'bank')
        if result:
            text, translations, source_id, author = result

    Only the languages listed in *lang_codes* are kept in memory to limit RAM
    usage; call load() once before any find_example() calls.
    """

    def __init__(self) -> None:
        """Initialise an empty index.  Call load() before find_example()."""
        # sentence_id → (lang_bcp47, text)
        self._sentences: dict[int, tuple[str, str]] = {}
        # (lang_bcp47, unaccented_token) → list of candidate sentence_ids,
        # sorted by quality: sentences with translations first, then by length.
        # At most _MAX_CANDIDATES_PER_TOKEN entries to bound memory.
        self._token_index: dict[tuple[str, str], list[int]] = {}
        # sentence_id → list of linked sentence_ids (all languages)
        self._links: dict[int, list[int]] = {}
        # Tatoeba 3-letter code → BCP-47 code for the loaded languages
        self._tatoeba_to_bcp: dict[str, str] = {}
        # BCP-47 codes of all loaded languages (used for translation preference).
        self._lang_codes: set[str] = set()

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

        self._lang_codes = set(lang_codes)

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
        # For each (lang, token) keep up to _MAX_CANDIDATES_PER_TOKEN sentence IDs.
        # Quality ordering: sentences with at least one linked translation in our
        # language set come first (sorted by length within that group), then
        # sentences without translations (also sorted by length).
        print("  Building token index …")
        for sid, (bcp, text) in self._sentences.items():
            tokens = _tokenize(text)
            # Sentence is "good" if it has the preferred 4–15 word range.
            wc = _word_count(text)
            is_good_length = _MIN_WORDS <= wc <= _MAX_WORDS
            # A sentence has translations if any linked sentence is in our lang set.
            has_translation = any(
                self._sentences.get(tid, ('', ''))[0] in self._lang_codes
                for tid in self._links.get(sid, [])
            )
            for token in set(tokens):  # deduplicate tokens within one sentence
                key = (bcp, token)
                if key not in self._token_index:
                    self._token_index[key] = []
                candidates = self._token_index[key]
                if len(candidates) < _MAX_CANDIDATES_PER_TOKEN:
                    candidates.append(sid)
                else:
                    # Try to replace a worse candidate:
                    # Prefer sentences with translations and good length.
                    # Score: 2 = good length + has translation, 1 = either, 0 = neither.
                    def _score(s: int) -> int:
                        """Compute a quality score for sentence *s*."""
                        sc_wc = _word_count(self._sentences[s][1])
                        sc_good = _MIN_WORDS <= sc_wc <= _MAX_WORDS
                        sc_trans = any(
                            self._sentences.get(t, ('', ''))[0] in self._lang_codes
                            for t in self._links.get(s, [])
                        )
                        return (1 if sc_good else 0) + (1 if sc_trans else 0)

                    new_score = (1 if is_good_length else 0) + (1 if has_translation else 0)
                    # Find the worst existing candidate.
                    worst_idx = min(range(len(candidates)), key=lambda i: _score(candidates[i]))
                    if _score(candidates[worst_idx]) < new_score:
                        candidates[worst_idx] = sid

        print(f"  Token index has {len(self._token_index):,} entries.")

    def find_example(
        self,
        lang_code: str,
        lemma_text: str,
        lemma_text_unaccented: str,
    ) -> tuple[str, dict[str, str], str, str | None] | None:
        """Find the best example sentence for a lemma.

        Selection strategy:
        - Use the exact written form for German (capitalized nouns) and
          the unaccented form for other languages for token matching.
        - Among candidates prefer sentences with 4–15 words.
        - Among qualifying sentences prefer those with at least one translation
          in the loaded language set.
        - Among equally good candidates pick the shortest.
        - Fall back to any sentence if none qualify by the above criteria.

        Args:
            lang_code:             BCP-47 language code, e.g. 'de'.
            lemma_text:            Display form of the lemma, e.g. 'Bank'.
                                   Used as exact match token for German.
            lemma_text_unaccented: Unaccented lowercase form, e.g. 'bank'.
                                   Used for all non-German languages.

        Returns:
            Tuple of (sentence_text, translations_dict, source_id, author) or None.
            translations_dict maps lang_code -> sentence_text for available
            translations in the loaded language set.
            author is None when sentences_detailed data is not loaded.
        """
        # German uses exact written form (preserves capitalisation for nouns).
        # All other languages use accent-insensitive unaccented form.
        if lang_code == 'de':
            # Exact token match: unaccented form of the display word so that
            # the lookup key is still normalised, but the display form is used
            # to prefer sentences containing the exact surface form.
            lookup_token = text_unaccented(lemma_text)
        else:
            lookup_token = lemma_text_unaccented

        key = (lang_code, lookup_token)
        candidates = self._token_index.get(key)
        if not candidates:
            return None

        # Pick the best candidate: prefer good length + has translation, then shortest.
        best_sid: int | None = None
        best_score = -1
        best_len = 999999

        for sid in candidates:
            if sid not in self._sentences:
                continue
            _, text = self._sentences[sid]
            wc = _word_count(text)
            is_good = _MIN_WORDS <= wc <= _MAX_WORDS
            has_trans = any(
                self._sentences.get(tid, ('', ''))[0] in self._lang_codes
                for tid in self._links.get(sid, [])
            )
            score = (1 if is_good else 0) + (1 if has_trans else 0)
            # Prefer higher score; break ties by shorter sentence.
            if score > best_score or (score == best_score and len(text) < best_len):
                best_score = score
                best_sid = sid
                best_len = len(text)

        if best_sid is None:
            return None

        _, text = self._sentences[best_sid]

        # Collect all available translations from the links table.
        translations: dict[str, str] = {}
        for linked_sid in self._links.get(best_sid, []):
            linked_bcp, linked_text = self._sentences.get(linked_sid, ('', ''))
            if linked_bcp and linked_bcp != lang_code:
                # Keep only the first translation per language.
                translations.setdefault(linked_bcp, linked_text)

        # author is NULL pending sentences_detailed.csv download.
        return text, translations, str(best_sid), None
