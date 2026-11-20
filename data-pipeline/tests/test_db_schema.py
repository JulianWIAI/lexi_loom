"""Tests for pipeline/db_schema.py.

Verifies that create_base_db() and create_pack_db() produce databases with the
exact table and index structure required by CLAUDE.md section 5.
Tests use in-memory SQLite databases so no files are created on disk.
"""

import sqlite3
import pytest
from pipeline.db_schema import create_base_db, create_pack_db, populate_fts


@pytest.fixture()
def base_conn() -> sqlite3.Connection:
    """Return an in-memory SQLite connection with the base.db schema applied."""
    conn = sqlite3.connect(":memory:")
    create_base_db(conn)
    return conn


@pytest.fixture()
def pack_conn() -> sqlite3.Connection:
    """Return an in-memory SQLite connection with the pack schema applied."""
    conn = sqlite3.connect(":memory:")
    create_pack_db(conn)
    return conn


def _table_names(conn: sqlite3.Connection) -> set[str]:
    """Return the set of user-defined table names in the database."""
    rows = conn.execute(
        "SELECT name FROM sqlite_master WHERE type IN ('table', 'shadow')"
    ).fetchall()
    return {r[0] for r in rows}


def _index_names(conn: sqlite3.Connection) -> set[str]:
    """Return the set of user-defined index names in the database."""
    rows = conn.execute(
        "SELECT name FROM sqlite_master WHERE type = 'index'"
    ).fetchall()
    return {r[0] for r in rows}


class TestBaseDbSchema:
    """Schema tests for base.db."""

    def test_all_required_tables_exist(self, base_conn: sqlite3.Connection) -> None:
        """All six base.db tables must be present."""
        tables = _table_names(base_conn)
        for required in ('meta', 'language', 'concept', 'category',
                         'category_name', 'concept_category', 'pending_link'):
            assert required in tables, f"Missing table: {required}"

    def test_meta_accepts_key_value(self, base_conn: sqlite3.Connection) -> None:
        """meta table accepts and returns key-value rows."""
        base_conn.execute("INSERT INTO meta(key, value) VALUES ('test', '1')")
        result = base_conn.execute("SELECT value FROM meta WHERE key = 'test'").fetchone()
        assert result[0] == '1'

    def test_concept_stable_key_unique(self, base_conn: sqlite3.Connection) -> None:
        """concept.stable_key has a UNIQUE constraint."""
        base_conn.execute(
            "INSERT INTO concept(stable_key, gloss_en, pos) VALUES ('en:bank:noun:abc', 'A bank', 'noun')"
        )
        with pytest.raises(sqlite3.IntegrityError):
            base_conn.execute(
                "INSERT INTO concept(stable_key, gloss_en, pos) VALUES ('en:bank:noun:abc', 'Dup', 'noun')"
            )

    def test_pending_link_index_exists(self, base_conn: sqlite3.Connection) -> None:
        """pending_link lookup index is present."""
        assert 'idx_pending_link_lang_word' in _index_names(base_conn)

    def test_pending_link_has_pos_and_entry_key(self, base_conn: sqlite3.Connection) -> None:
        """pending_link accepts rows with pos and entry_key columns (schema v3).

        entry_key replaces the former entry_idx (INTEGER ordinal) with a stable
        TEXT hash so concept assignments survive form-of detector changes.
        """
        base_conn.execute(
            "INSERT INTO concept(stable_key, gloss_en, pos) VALUES ('en:bank:noun:abc', 'A bank', 'noun')"
        )
        concept_id = base_conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        # Insert a pending link with the new (pos, entry_key) columns.
        base_conn.execute(
            "INSERT INTO pending_link(lang_code, word_lower, pos, entry_key, concept_id) "
            "VALUES ('de', 'bank', 'noun', 'a3f8c021b7d4', ?)",
            (concept_id,),
        )
        row = base_conn.execute(
            "SELECT pos, entry_key FROM pending_link WHERE lang_code = 'de'"
        ).fetchone()
        assert row == ('noun', 'a3f8c021b7d4')


class TestPackDbSchema:
    """Schema tests for pack_<lang>.db."""

    def test_all_required_tables_exist(self, pack_conn: sqlite3.Connection) -> None:
        """All pack tables must be present (including virtual lemma_fts and example_translation)."""
        tables = _table_names(pack_conn)
        for required in ('meta', 'lemma', 'lemma_concept', 'example', 'example_translation'):
            assert required in tables, f"Missing table: {required}"

    def test_lemma_fts_virtual_table_exists(self, pack_conn: sqlite3.Connection) -> None:
        """lemma_fts virtual FTS5 table must be present."""
        # FTS5 tables appear in sqlite_master with type 'table'.
        all_names = pack_conn.execute(
            "SELECT name FROM sqlite_master"
        ).fetchall()
        names = {r[0] for r in all_names}
        assert 'lemma_fts' in names

    def test_lemma_sort_index_exists(self, pack_conn: sqlite3.Connection) -> None:
        """idx_lemma_sort index must be present for Browse performance."""
        assert 'idx_lemma_sort' in _index_names(pack_conn)

    def test_lemma_concept_index_exists(self, pack_conn: sqlite3.Connection) -> None:
        """idx_lemma_concept_c index must be present for cross-language lookup."""
        assert 'idx_lemma_concept_c' in _index_names(pack_conn)

    def test_insert_and_query_lemma(self, pack_conn: sqlite3.Connection) -> None:
        """A lemma row can be inserted and retrieved."""
        pack_conn.execute(
            """INSERT INTO lemma(text, text_sort, text_unaccented, ipa, pos, is_core)
               VALUES ('Bank', 'bank', 'bank', '/baŋk/', 'noun', 0)"""
        )
        row = pack_conn.execute(
            "SELECT text, pos FROM lemma WHERE text_unaccented = 'bank'"
        ).fetchone()
        assert row == ('Bank', 'noun')

    def test_example_has_author_column(self, pack_conn: sqlite3.Connection) -> None:
        """example table has author column (Phase 0C: replaces single translation_en)."""
        pack_conn.execute(
            """INSERT INTO lemma(text, text_sort, text_unaccented, is_core)
               VALUES ('test', 'test', 'test', 0)"""
        )
        lemma_id = pack_conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        # Insert with author=NULL (sentences_detailed not yet loaded).
        pack_conn.execute(
            """INSERT INTO example(lemma_id, text, source, source_id, author)
               VALUES (?, 'Test sentence.', 'tatoeba', '12345', NULL)""",
            (lemma_id,),
        )
        row = pack_conn.execute(
            "SELECT text, author FROM example WHERE lemma_id = ?", (lemma_id,)
        ).fetchone()
        assert row == ('Test sentence.', None)

    def test_example_translation_insert(self, pack_conn: sqlite3.Connection) -> None:
        """example_translation rows can be inserted and retrieved."""
        pack_conn.execute(
            """INSERT INTO lemma(text, text_sort, text_unaccented, is_core)
               VALUES ('casa', 'casa', 'casa', 0)"""
        )
        lemma_id = pack_conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        pack_conn.execute(
            "INSERT INTO example(lemma_id, text) VALUES (?, 'La casa es grande.')",
            (lemma_id,),
        )
        ex_id = pack_conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        pack_conn.execute(
            "INSERT INTO example_translation(example_id, lang, text) VALUES (?, 'en', 'The house is big.')",
            (ex_id,),
        )
        row = pack_conn.execute(
            "SELECT lang, text FROM example_translation WHERE example_id = ?", (ex_id,)
        ).fetchone()
        assert row == ('en', 'The house is big.')

    def test_example_translation_index_exists(self, pack_conn: sqlite3.Connection) -> None:
        """idx_example_translation index must be present."""
        assert 'idx_example_translation' in _index_names(pack_conn)

    def test_populate_fts_does_not_crash(self, pack_conn: sqlite3.Connection) -> None:
        """populate_fts() can be called on an empty lemma table without error."""
        # Insert one lemma so the FTS rebuild has content.
        pack_conn.execute(
            """INSERT INTO lemma(text, text_sort, text_unaccented, is_core)
               VALUES ('test', 'test', 'test', 0)"""
        )
        pack_conn.commit()
        populate_fts(pack_conn)  # should not raise
