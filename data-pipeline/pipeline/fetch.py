"""Download raw source files for the Polyglot Pocket pipeline.

Responsibility: fetch all upstream data dumps (Kaikki.org Wiktextract,
Tatoeba sentence exports, frequency word lists) into data-pipeline/raw/.
Downloads are resumable via HTTP Range requests and are verified with
checksums so the pipeline is re-runnable without re-downloading.

Architecture position: cli.py → fetch.py → data-pipeline/raw/

Implemented in Phase 0B.
"""
