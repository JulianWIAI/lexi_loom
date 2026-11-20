"""Utility functions shared by build_base.py and build_pack.py.

Provides stable key generation for Wiktextract entry identification, used
to create pending_link.entry_key values that survive re-runs and form-of
detector changes without shifting concept assignments.

Architecture position: imported by build_base.py and build_pack.py.
"""

from __future__ import annotations

import hashlib


def stable_entry_key(word: str, pos: str, first_gloss: str) -> str:
    """Return a stable 12-hex-char key identifying a specific Wiktextract entry.

    The key is derived from the content of the entry (word, POS, first gloss)
    so that it remains constant across pipeline re-runs even when the form-of
    detector or entry ordering changes.  It replaces the ordinal entry_idx in
    pending_link so that concept–lemma assignments survive form-of rule updates.

    Two entries that share the same (word, pos, first_gloss) will produce the
    same key and have their concepts merged — this is a degenerate case that
    is extremely unlikely in practice.

    For target-language translation links (DE/ES/FR/NL/IT), build_base uses
    the sentinel value ``"0"`` as the entry_key because the target entry in
    the target-language dump is not inspected during the base build.

    Args:
        word:        Headword string exactly as it appears in the dump.
        pos:         Part-of-speech tag, e.g. ``'noun'``, ``'verb'``.
        first_gloss: First non-empty gloss across all senses of the entry.

    Returns:
        12-character lowercase hex string, e.g. ``'a3f8c021b7d4'``.
    """
    # Use null bytes as separators to prevent collisions between
    # (word="ab", pos="c", gloss=…) and (word="a", pos="bc", gloss=…).
    raw = f"{word}\x00{pos}\x00{first_gloss}".encode()
    return hashlib.sha256(raw).hexdigest()[:12]
