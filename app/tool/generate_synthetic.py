"""Generate a large synthetic English pack for scroll and performance testing.

Writes pack_en_perf.db into app/assets/db/.  Default is 150 000 headword rows
(configurable via --rows).  The database uses the same schema as the real pack
files (CLAUDE.md section 5.2) so PackManager and repositories work without
modification.

The generated file is gitignored.  Run after build_fixtures.py so that
assets/db/ already exists:

    python app/tool/build_fixtures.py           # creates assets/db/
    python app/tool/generate_synthetic.py       # 150 000 rows (default)
    python app/tool/generate_synthetic.py --rows 5000   # smaller test run

Python standard library only.
"""

import argparse
import random
import sqlite3
from pathlib import Path

_TOOL_DIR = Path(__file__).resolve().parent
_APP_DIR = _TOOL_DIR.parent
_OUTPUT_PATH = _APP_DIR / "assets" / "db" / "pack_en_perf.db"

# Default row count — large enough to stress-test list paging and search.
_DEFAULT_ROW_COUNT = 150_000

# Number of concept IDs available in the base fixture (1-52).
_MAX_CONCEPT_ID = 52

# A minimal set of realistic-looking POS tags.
_POS_TAGS = ["noun", "verb", "adj", "adv", "prep", "conj"]

# IPA placeholder used for all synthetic entries.
_IPA_PLACEHOLDER = "ˈsɪnθətɪk"

_DDL = """
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);

CREATE TABLE lemma(
  id INTEGER PRIMARY KEY,
  text TEXT NOT NULL,
  text_sort TEXT NOT NULL,
  text_unaccented TEXT NOT NULL,
  reading TEXT,
  romaji TEXT,
  ipa TEXT,
  pos TEXT,
  gender TEXT,
  article TEXT,
  freq_rank INTEGER,
  is_core INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE lemma_concept(
  lemma_id INTEGER,
  concept_id INTEGER,
  sense_rank INTEGER,
  PRIMARY KEY(lemma_id, concept_id)
);

CREATE TABLE example(
  id INTEGER PRIMARY KEY,
  lemma_id INTEGER NOT NULL,
  concept_id INTEGER,
  text TEXT NOT NULL,
  source TEXT,
  source_id TEXT,
  author TEXT
);

CREATE TABLE example_translation(
  example_id INTEGER NOT NULL,
  lang TEXT NOT NULL,
  text TEXT NOT NULL,
  source_id TEXT,
  PRIMARY KEY(example_id, lang)
);

CREATE VIRTUAL TABLE lemma_fts USING fts5(
  text, text_unaccented, reading, romaji,
  content='lemma', content_rowid='id', prefix='2 3 4'
);

CREATE INDEX idx_lemma_sort      ON lemma(is_core, text_sort);
CREATE INDEX idx_lemma_concept_c ON lemma_concept(concept_id);
CREATE INDEX idx_example_lemma   ON example(lemma_id);
"""

_SYLLABLES = [
    "ab", "ac", "ad", "ag", "al", "am", "an", "ap", "ar", "as", "at",
    "ba", "be", "bi", "bo", "br", "bu",
    "ca", "ce", "ch", "ci", "cl", "co", "cr", "cu",
    "da", "de", "di", "do", "dr", "du",
    "ea", "ed", "el", "em", "en", "er", "es", "et", "ev", "ex",
    "fa", "fe", "fi", "fl", "fo", "fr", "fu",
    "ga", "ge", "gi", "gl", "go", "gr", "gu",
    "ha", "he", "hi", "ho", "hu",
    "ia", "ic", "id", "ig", "il", "im", "in", "ir", "is", "it",
    "ja", "je", "jo", "ju",
    "ka", "ke", "ki", "ko", "ku",
    "la", "le", "li", "lo", "lu",
    "ma", "me", "mi", "mo", "mu",
    "na", "ne", "ni", "no", "nu",
    "ob", "oc", "od", "of", "og", "ol", "om", "on", "op", "or", "os", "ot",
    "pa", "pe", "pi", "pl", "po", "pr", "pu",
    "qu",
    "ra", "re", "ri", "ro", "ru",
    "sa", "se", "si", "sk", "sl", "sn", "so", "sp", "st", "su",
    "ta", "te", "th", "ti", "to", "tr", "tu",
    "ul", "um", "un", "up", "ur", "us", "ut",
    "va", "ve", "vi", "vo", "vu",
    "wa", "we", "wi", "wo",
    "xa", "xe",
    "ya", "ye", "yo",
    "za", "ze", "zi", "zo",
]


def _random_word(rng: random.Random, min_syllables: int = 2, max_syllables: int = 4) -> str:
    """Generate a plausible-looking English-ish word from random syllables."""
    n = rng.randint(min_syllables, max_syllables)
    return "".join(rng.choice(_SYLLABLES) for _ in range(n))


def _parse_args() -> argparse.Namespace:
    """Parse command-line arguments."""
    parser = argparse.ArgumentParser(
        description="Generate a synthetic English performance pack.",
    )
    parser.add_argument(
        "--rows",
        type=int,
        default=_DEFAULT_ROW_COUNT,
        metavar="N",
        help=f"Number of headword rows to generate (default: {_DEFAULT_ROW_COUNT})",
    )
    return parser.parse_args()


def main() -> None:
    """Generate the performance test pack and write it to assets/db/."""
    args = _parse_args()
    row_count: int = args.rows

    rng = random.Random(42)  # Fixed seed for reproducible output.

    print(f"Generating {row_count} synthetic lemmas -> {_OUTPUT_PATH}")

    _OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    if _OUTPUT_PATH.exists():
        _OUTPUT_PATH.unlink()

    conn = sqlite3.connect(_OUTPUT_PATH)
    try:
        conn.executescript(_DDL)

        conn.execute("INSERT INTO meta VALUES('lang',           'en')")
        conn.execute("INSERT INTO meta VALUES('schema_version', '1')")
        conn.execute("INSERT INTO meta VALUES('build_date',     '2026-11-18')")
        conn.execute("INSERT INTO meta VALUES('mode',           'full')")
        conn.execute("INSERT INTO meta VALUES('sources',        'synthetic')")

        lemma_rows: list[tuple] = []
        concept_rows: list[tuple] = []
        seen_texts: set[str] = set()

        for i in range(1, row_count + 1):
            # Ensure uniqueness by appending an index suffix when needed.
            base = _random_word(rng)
            text = base if base not in seen_texts else f"{base}{i}"
            seen_texts.add(text)
            text_sort = text.lower()
            pos = rng.choice(_POS_TAGS)
            freq_rank = i
            # First 3 000 headwords are core (frequency-ordered), regardless
            # of total row count so the core/full switch always works.
            is_core = 1 if i <= 3_000 else 0
            lemma_rows.append((
                i, text, text_sort, text_sort,
                None, None, _IPA_PLACEHOLDER,
                pos, None, None, freq_rank, is_core,
            ))
            # Each lemma links to one concept (cycled through available concepts).
            concept_id = (i % _MAX_CONCEPT_ID) + 1
            concept_rows.append((i, concept_id, 1))

        conn.executemany(
            "INSERT INTO lemma VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
            lemma_rows,
        )
        conn.executemany(
            "INSERT INTO lemma_concept VALUES(?,?,?)",
            concept_rows,
        )

        # Rebuild the FTS index from the inserted lemma rows.
        conn.execute("""
            INSERT INTO lemma_fts(rowid, text, text_unaccented, reading, romaji)
              SELECT id, text, text_unaccented, reading, romaji FROM lemma
        """)
        conn.commit()

    finally:
        conn.close()

    size_kb = _OUTPUT_PATH.stat().st_size // 1024
    print(f"Done. {_OUTPUT_PATH.name}  ({size_kb} KB, {row_count} rows)")


if __name__ == "__main__":
    main()
