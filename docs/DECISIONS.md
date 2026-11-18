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

**Decision:** Repository created at `C:\Users\julia\source\repos\polyglot-pocket`.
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
