"""Build base.db — the shared concept and category database.

Responsibility: read processed Wiktextract data and produce
data-pipeline/out/base.db with the schema defined in CLAUDE.md section 5.1:
meta, language, concept, category, category_name, concept_category.

The concept stable_key is derived from the English Wiktionary sense so that
it remains stable across pipeline rebuilds.

Architecture position: cli.py → build_base.py → data-pipeline/out/base.db

Implemented in Phase 0B.
"""
