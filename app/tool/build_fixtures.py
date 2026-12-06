"""Build fixture SQLite databases for local development.

Reads the hand-written .sql files from app/test/fixtures/ and writes
ready-to-use .db files into app/assets/db/ so that `flutter run` and
`flutter build` pick them up without requiring the full data pipeline.

The generated .db files are gitignored (see app/.gitignore); only the .sql
sources are committed. Run this script once after cloning, and again
whenever a fixture .sql file changes.

Each output database has its meta.build_date overwritten with the current
ISO timestamp (YYYY-MM-DDTHH:MM:SS).  PackManager._copyAssetIfNewer compares
build_date lexicographically to decide whether the installed copy on-device
needs updating; using a full timestamp ensures that two back-to-back
build_fixtures.py runs on the same day also sort correctly, and that any
fresh run produces a file treated as "newer" than a previous install.

Usage (from the repo root):
    python app/tool/build_fixtures.py

Python standard library only; no third-party dependencies required.
"""

import datetime
import sqlite3
import sys
from pathlib import Path


# Paths are resolved relative to this script's location so the script works
# regardless of the working directory it is called from.
_TOOL_DIR = Path(__file__).resolve().parent
_APP_DIR = _TOOL_DIR.parent
_FIXTURES_DIR = _APP_DIR / "test" / "fixtures"
_OUTPUT_DIR = _APP_DIR / "assets" / "db"

# Each entry maps the output .db filename to the .sql source file.
_FIXTURE_FILES: dict[str, str] = {
    "base.db":    "base.sql",
    "pack_en.db": "pack_en.sql",
    "pack_de.db": "pack_de.sql",
    "pack_es.db": "pack_es.sql",
}


def build_db(sql_path: Path, db_path: Path) -> None:
    """Create or overwrite a SQLite database from a .sql script.

    Args:
        sql_path: Path to the .sql file containing DDL and seed INSERT statements.
        db_path:  Destination path for the generated .db file.
    """
    if not sql_path.exists():
        print(f"  ERROR: source file not found: {sql_path}", file=sys.stderr)
        sys.exit(1)

    # Remove any stale database so the schema starts clean.
    if db_path.exists():
        db_path.unlink()

    sql = sql_path.read_text(encoding="utf-8")

    conn = sqlite3.connect(db_path)
    try:
        # executescript runs the entire file as a series of statements.
        # It implicitly commits any open transaction before executing.
        conn.executescript(sql)
        # Overwrite build_date with the current ISO timestamp so PackManager
        # always treats a freshly built fixture as newer than any previously
        # installed copy.  Using datetime (not date) gives second-level
        # precision, so two back-to-back builds on the same day also sort
        # correctly when compared lexicographically.
        now = datetime.datetime.now().isoformat(timespec='seconds')
        conn.execute(
            "UPDATE meta SET value = ? WHERE key = 'build_date'",
            (now,),
        )
        conn.commit()
    finally:
        conn.close()

    # Quick sanity check: open read-only and verify at least the meta table exists.
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        row = conn.execute("SELECT value FROM meta WHERE key='schema_version'").fetchone()
        schema_version = row[0] if row else "?"
    finally:
        conn.close()

    print(f"  OK  {db_path.name}  (schema_version={schema_version})")


def main() -> None:
    """Entry point: build all fixture databases."""
    print(f"Building fixture databases -> {_OUTPUT_DIR}")
    _OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    for db_name, sql_name in _FIXTURE_FILES.items():
        sql_path = _FIXTURES_DIR / sql_name
        db_path  = _OUTPUT_DIR / db_name
        print(f"  {sql_name} -> {db_name}")
        build_db(sql_path, db_path)

    print("Done.")


if __name__ == "__main__":
    main()
