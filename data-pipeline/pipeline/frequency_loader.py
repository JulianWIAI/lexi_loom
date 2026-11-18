"""Frequency-rank loader for the hermitdave/FrequencyWords word lists.

Parses plain-text word-frequency files in the format produced by
hermitdave/FrequencyWords (derived from OpenSubtitles subtitles):

    word1 count1
    word2 count2
    ...

The first entry has the highest count and therefore rank 1.

Loaded data is used by build_pack.py to assign ``lemma.freq_rank`` and to
determine ``lemma.is_core`` (the 3000 most-frequent lemmas with concept links).

Architecture position: imported by build_pack.py.
"""

from pathlib import Path


def load_frequency_file(path: Path) -> dict[str, tuple[int, int]]:
    """Parse a hermitdave FrequencyWords file and return a word-to-(rank, count) mapping.

    Rank 1 means the most frequent word in the list.  Words are stored
    lowercase so that the lookup in build_pack.py is case-insensitive.
    Count is the raw occurrence count from the frequency file, used to
    roll up form-of frequencies into their base lemma before recomputing ranks.

    Lines that are blank or cannot be parsed (not exactly two whitespace-
    separated fields) are silently skipped — the files are externally produced
    and may contain minor formatting irregularities.

    Args:
        path: Path to the plain-text frequency file, e.g. ``raw/freq_en.txt``.

    Returns:
        Dict mapping lowercase word string to a tuple of (1-based rank, count).
        The most common word has rank 1.

    Raises:
        FileNotFoundError: If *path* does not exist.
    """
    if not path.exists():
        raise FileNotFoundError(
            f"Frequency file not found: {path}\n"
            "Run 'python main.py fetch' first."
        )

    # First pass: collect (word, count) pairs in file order.
    word_counts: list[tuple[str, int]] = []
    seen: set[str] = set()

    with path.open(encoding='utf-8', errors='replace') as fh:
        for raw_line in fh:
            line = raw_line.strip()
            # Skip blank lines and comment lines (some files start with metadata).
            if not line or line.startswith('#'):
                continue

            parts = line.split()
            # Each line must be exactly: word count
            if len(parts) < 2:
                continue

            word = parts[0].lower()
            try:
                count = int(parts[1])
            except ValueError:
                continue

            # Keep only the first occurrence (highest rank) for duplicate words.
            if word not in seen:
                seen.add(word)
                word_counts.append((word, count))

    # Second pass: assign 1-based ranks in the order already established.
    word_to_rank_count: dict[str, tuple[int, int]] = {}
    for rank, (word, count) in enumerate(word_counts, start=1):
        word_to_rank_count[word] = (rank, count)

    return word_to_rank_count
