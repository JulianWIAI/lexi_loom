"""Tests for pipeline/frequency_loader.py.

Uses tmp_path fixtures to create small in-memory frequency files
without touching the real data-pipeline/raw/ directory.

load_frequency_file now returns {word_lower: (rank, count)} tuples.
"""

import pytest
from pathlib import Path
from pipeline.frequency_loader import load_frequency_file


@pytest.fixture()
def freq_file(tmp_path: Path) -> Path:
    """Write a small frequency file and return its path."""
    content = "the 5000000\nyou 4000000\nbank 300000\nhaus 100000\n"
    p = tmp_path / "freq_test.txt"
    p.write_text(content, encoding='utf-8')
    return p


def test_rank_order(freq_file: Path) -> None:
    """Most frequent word gets rank 1; returned as (rank, count) tuple."""
    freq = load_frequency_file(freq_file)
    # Each value is (rank, count).
    assert freq["the"][0] == 1
    assert freq["you"][0] == 2
    assert freq["bank"][0] == 3


def test_count_returned(freq_file: Path) -> None:
    """Raw counts are preserved in the second element of the tuple."""
    freq = load_frequency_file(freq_file)
    assert freq["the"][1] == 5_000_000
    assert freq["bank"][1] == 300_000


def test_lowercased(freq_file: Path) -> None:
    """All words are stored lowercase."""
    freq = load_frequency_file(freq_file)
    assert "the" in freq
    # Ensure no uppercase keys leaked through.
    assert "The" not in freq


def test_case_insensitive_lookup(tmp_path: Path) -> None:
    """Words in the file that are uppercase are stored lowercase."""
    p = tmp_path / "upper.txt"
    p.write_text("The 999\nBank 500\n", encoding='utf-8')
    freq = load_frequency_file(p)
    assert freq["the"][0] == 1
    assert freq["bank"][0] == 2


def test_blank_lines_skipped(tmp_path: Path) -> None:
    """Blank lines do not affect ranks."""
    p = tmp_path / "blanks.txt"
    p.write_text("\nword1 100\n\nword2 50\n\n", encoding='utf-8')
    freq = load_frequency_file(p)
    assert freq["word1"][0] == 1
    assert freq["word2"][0] == 2


def test_missing_file_raises(tmp_path: Path) -> None:
    """FileNotFoundError is raised for a non-existent path."""
    with pytest.raises(FileNotFoundError):
        load_frequency_file(tmp_path / "nonexistent.txt")


def test_duplicate_word_keeps_first(tmp_path: Path) -> None:
    """If a word appears twice, the first (higher-rank) entry is kept."""
    p = tmp_path / "dup.txt"
    p.write_text("bank 1000\nother 500\nbank 200\n", encoding='utf-8')
    freq = load_frequency_file(p)
    # 'bank' appears at rank 1 (first occurrence); should stay 1, not 3.
    assert freq["bank"][0] == 1
