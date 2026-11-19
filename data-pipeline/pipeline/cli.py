"""Command-line interface for the Lexi Loom data pipeline.

Parses the top-level command name from sys.argv and dispatches to the
appropriate pipeline module.  All heavy logic lives in the modules; this file
only handles argument parsing and directory resolution.

Architecture position: main.py → cli.py → fetch / build_base / build_pack / validate / export_app
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

# Base directory of the data-pipeline project (the directory containing main.py).
# Using __file__ makes paths work regardless of the working directory the user
# runs the script from.
_PIPELINE_DIR: Path = Path(__file__).resolve().parent.parent
_RAW_DIR: Path = _PIPELINE_DIR / 'raw'
_OUT_DIR: Path = _PIPELINE_DIR / 'out'


# ---------------------------------------------------------------------------
# Command handlers
# ---------------------------------------------------------------------------


def _cmd_fetch(args: argparse.Namespace) -> None:
    """Dispatch the 'fetch' command to pipeline.fetch.run_fetch.

    Downloads all raw source files (Kaikki.org Wiktextract dumps, Tatoeba
    exports, hermitdave frequency lists) into data-pipeline/raw/.
    Downloads are resumable and already-complete files are skipped.

    Args:
        args: Parsed command-line arguments (no additional fields used).
    """
    from pipeline.fetch import run_fetch
    run_fetch(_RAW_DIR)


def _cmd_build_base(args: argparse.Namespace) -> None:
    """Dispatch the 'build-base' command to pipeline.build_base.run_build_base.

    Streams the English Wiktextract dump to create data-pipeline/out/base.db
    with the shared concept space, language metadata, and categories.

    Args:
        args: Parsed command-line arguments (no additional fields used).
    """
    from pipeline.build_base import run_build_base
    run_build_base(_RAW_DIR, _OUT_DIR)


def _cmd_build_pack(args: argparse.Namespace) -> None:
    """Dispatch the 'build-pack' command to pipeline.build_pack.run_build_pack.

    Builds data-pipeline/out/pack_<lang>.db for the language given by
    args.lang (e.g. 'en', 'de', 'es').

    Args:
        args: Parsed command-line arguments.  Expected attribute:
              args.lang (str) — BCP-47 language code.
    """
    from pipeline.build_pack import run_build_pack
    run_build_pack(args.lang, _RAW_DIR, _OUT_DIR)


def _cmd_validate(args: argparse.Namespace) -> None:
    """Dispatch the 'validate' command to pipeline.validate.run_validate.

    Opens the generated databases in data-pipeline/out/ and reports coverage
    statistics.  Exits with code 1 on any referential integrity error.

    Args:
        args: Parsed command-line arguments (no additional fields used).
    """
    from pipeline.validate import run_validate
    run_validate(_OUT_DIR)


def _cmd_export_app(args: argparse.Namespace) -> None:
    """Dispatch the 'export-app' command to pipeline.export_app.run_export_app.

    Writes app-ready trimmed databases to data-pipeline/out/app/:
      - base_app.db: base.db with pending_link removed and concepts filtered
        to those referenced by the exported packs.
      - pack_<lang>.db for each exported language: non-core rows without any
        cross-language concept are removed; FTS is rebuilt; file is VACUUMed.

    If no languages are given, all pack_<lang>.db files in out/ are included.

    Args:
        args: Parsed command-line arguments.  Expected attribute:
              args.langs (list[str] | None) — optional list of BCP-47 codes.
    """
    from pipeline.export_app import run_export_app
    run_export_app(_OUT_DIR, args.langs or None)


# ---------------------------------------------------------------------------
# Argument parser
# ---------------------------------------------------------------------------


def _build_parser() -> argparse.ArgumentParser:
    """Build and return the top-level argument parser with all subcommands.

    Returns:
        A configured ArgumentParser ready to parse sys.argv[1:].
    """
    parser = argparse.ArgumentParser(
        prog="main.py",
        description="Lexi Loom data pipeline — builds SQLite dictionary packs.",
    )

    subparsers = parser.add_subparsers(dest="command", metavar="COMMAND")
    subparsers.required = True  # print help if no command given

    # -- fetch --
    subparsers.add_parser(
        "fetch",
        help="Download raw source files into data-pipeline/raw/.",
    )

    # -- build-base --
    subparsers.add_parser(
        "build-base",
        help="Build data-pipeline/out/base.db (concepts, categories, languages).",
    )

    # -- build-pack --
    build_pack_parser = subparsers.add_parser(
        "build-pack",
        help="Build data-pipeline/out/pack_<lang>.db for one language.",
    )
    build_pack_parser.add_argument(
        "lang",
        metavar="LANG",
        help="BCP-47 language code, e.g. 'en', 'de', 'es'.",
    )

    # -- validate --
    subparsers.add_parser(
        "validate",
        help="Run integrity and coverage checks on the generated databases.",
    )

    # -- export-app --
    export_app_parser = subparsers.add_parser(
        "export-app",
        help=(
            "Write app-ready trimmed databases to out/app/. "
            "Drops pipeline-only data, trims non-core rows without cross-language "
            "translations, rebuilds FTS, and VACUUMs each file."
        ),
    )
    export_app_parser.add_argument(
        "langs",
        metavar="LANG",
        nargs="*",
        help=(
            "BCP-47 language codes to include, e.g. 'en de es'. "
            "If omitted, all pack_<lang>.db files in out/ are used."
        ),
    )

    return parser


# ---------------------------------------------------------------------------
# Public entry point called from main.py
# ---------------------------------------------------------------------------


def run() -> None:
    """Parse sys.argv and dispatch to the matching command function.

    This is the single public function in this module.  main.py calls it and
    nothing else.
    """
    parser = _build_parser()
    args = parser.parse_args()

    dispatch = {
        "fetch":       _cmd_fetch,
        "build-base":  _cmd_build_base,
        "build-pack":  _cmd_build_pack,
        "validate":    _cmd_validate,
        "export-app":  _cmd_export_app,
    }

    handler = dispatch.get(args.command)
    if handler is None:
        # Should never happen because argparse enforces valid commands.
        print(f"Unknown command: {args.command}", file=sys.stderr)
        sys.exit(1)

    handler(args)
