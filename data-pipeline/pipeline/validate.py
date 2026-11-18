"""Validate the generated SQLite databases for integrity and coverage.

Responsibility: open data-pipeline/out/base.db and each pack_<lang>.db and
report the metrics required by CLAUDE.md section 6 rule 4:
  - Row counts per table
  - % of core lemmas with at least one concept link
  - % of concepts with translations in each other pack
  - % of core lemmas with an example sentence
  - Orphan rows (referential integrity violations)

Exits with code 1 if any referential error is found.

Architecture position: cli.py → validate.py → data-pipeline/out/*.db (read-only)

Implemented in Phase 0B.
"""
