"""Build pack_<lang>.db — a language-specific dictionary pack.

Responsibility: for a given language code, produce
data-pipeline/out/pack_<lang>.db with the schema defined in CLAUDE.md
section 5.2: meta, lemma, lemma_concept, example, lemma_fts, indexes.

Core lemmas (is_core=1) are the 3000 most frequent lemmas that have at
least one concept link in base.db. The full pack includes all lemmas.

Architecture position: cli.py → build_pack.py → data-pipeline/out/pack_<lang>.db

Implemented in Phase 0B.
"""
