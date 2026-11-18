# Polyglot Pocket — Data Pipeline

This directory contains the Python pipeline that downloads raw linguistic data,
processes it, and produces the SQLite dictionary packs consumed by the Flutter app.

---

## Requirements

- Python 3.11 or later (tested on 3.14)
- pip

## Setup

```bash
# Create and activate a virtual environment (recommended)
python -m venv .venv
# Windows:
.venv\Scripts\activate
# macOS / Linux:
source .venv/bin/activate

# Install dependencies
pip install -r requirements.txt
```

> **Note:** `wordfreq` may not yet publish wheels for Python 3.14. If `pip install`
> fails, try installing without `wordfreq` first and use an OpenSubtitles-based
> frequency list instead (see `docs/DECISIONS.md`).

## Commands

All commands are run through `main.py`:

```bash
# Download raw source files (cached, resumable)
python main.py fetch

# Build the shared concept database
python main.py build-base

# Build a language pack (e.g. English)
python main.py build-pack en

# Validate the generated databases
python main.py validate
```

## Directory layout

```
data-pipeline/
  main.py          Entry point — startup code only
  pipeline/
    cli.py         Argument parsing and command dispatch
    fetch.py       Download raw sources
    build_base.py  Build base.db
    build_pack.py  Build pack_<lang>.db
    validate.py    Integrity and coverage report
  tests/           pytest test suite
  raw/             Cached raw downloads (gitignored)
  out/             Generated .db files (gitignored)
```

## Running tests

```bash
pytest
```
