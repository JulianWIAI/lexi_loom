# DECISIONS.md — Architecture and Design Decision Log

This file is append-only. Every decision that is not obvious from the code, that
involves a trade-off, or that future contributors might question must be recorded
here with its date, rationale, and alternatives considered.

---

## Format

```
## YYYY-MM-DD — Short title

**Decision:** What was decided.
**Rationale:** Why this was the right call given the constraints.
**Alternatives considered:** What else was evaluated and why it was rejected.
**Follow-up:** Any open questions or expected revisits.
```

---

## 2026-11-18 — Project directory location

**Decision:** Repository created at `C:\Users\julia\source\repos\polyglot-pocket` (renamed to lexi_loom on GitHub; local path kept as-is).
**Rationale:** `source\repos` is the existing convention on this machine.
**Alternatives considered:** `C:\Users\julia\Projects` (did not exist).
**Follow-up:** None.

---

## 2026-11-18 — Python version

**Decision:** Use Python 3.14.3 (system default) for the data pipeline.
**Rationale:** 3.14 satisfies the CLAUDE.md requirement of Python 3.11+.
**Alternatives considered:** None; this is the system Python.
**Follow-up:** Verify that `wordfreq` supports Python 3.14 before `pip install`.
  If it does not, consider a frequency source that ships pre-built wheels for 3.14,
  or install a secondary Python 3.12/3.11 environment.

---

## 2026-11-18 — Single Wiktextract dump for all languages

**Decision:** Use only `kaikki_en.jsonl.gz` (English Wiktextract) as the source for all languages (EN, DE, ES). Filter by `entry["lang_code"]` to extract German and Spanish headword entries.
**Rationale:** The planned separate German (`de-extract.jsonl.gz`) and Spanish (`es-extract.jsonl.gz`) dumps returned HTTP 404. English Wiktionary already contains headword entries for words in other languages (e.g. "Bank (German)" with `lang_code='de'`, IPA, gender tags), so no data quality is lost for the core vocabulary.
**Alternatives considered:** Finding correct kaikki.org DE/ES dump URLs — rejected because page-scraping returned ambiguous results and the single-file approach is simpler.
**Follow-up:** Coverage report after `validate` will confirm whether English Wiktionary DE/ES entries cover the core 3000. If <60%, revisit native-language dumps or supplement with Open Multilingual WordNet.

---
