"""Command-line interface for the Lexi Loom data pipeline.

Parses the top-level command name from sys.argv and dispatches to the
appropriate pipeline module.  All heavy logic lives in the modules; this file
only handles argument parsing and directory resolution.

Architecture position: main.py → cli.py → fetch / build_base / build_pack / validate / export_app / make_showcase
"""

from __future__ import annotations

import argparse
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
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


def _build_pack_one(lang: str, raw_dir: Path, out_dir: Path) -> tuple[str, float]:
    """Build a single pack and return (lang, elapsed_seconds).

    Designed for use as a subprocess target via ProcessPoolExecutor so that
    each language builds in isolation with its own Python interpreter state.

    Args:
        lang:    BCP-47 language code.
        raw_dir: Path to the raw downloads directory.
        out_dir: Path to the output directory.

    Returns:
        A (lang, elapsed_seconds) tuple for the caller's timing report.
    """
    from pipeline.build_pack import run_build_pack
    t0 = time.perf_counter()
    run_build_pack(lang, raw_dir, out_dir)
    return lang, time.perf_counter() - t0


def _cmd_build_pack(args: argparse.Namespace) -> None:
    """Dispatch the 'build-pack' command to pipeline.build_pack.run_build_pack.

    Builds data-pipeline/out/pack_<lang>.db for every LANG given.  When
    multiple languages are requested, --jobs controls how many build in
    parallel (default 1 = sequential).

    Args:
        args: Parsed command-line arguments.  Expected attributes:
              args.langs (list[str]) — one or more BCP-47 language codes.
              args.jobs  (int)       — maximum parallel worker processes.
    """
    langs = args.langs
    jobs  = max(1, args.jobs)

    if len(langs) == 1 or jobs == 1:
        # Sequential path: simpler stack traces and no subprocess overhead.
        for lang in langs:
            _build_pack_one(lang, _RAW_DIR, _OUT_DIR)
    else:
        # Parallel path: each language gets its own process.
        wall_start = time.perf_counter()
        results: dict[str, float] = {}
        with ProcessPoolExecutor(max_workers=jobs) as pool:
            futures = {
                pool.submit(_build_pack_one, lang, _RAW_DIR, _OUT_DIR): lang
                for lang in langs
            }
            for fut in as_completed(futures):
                lang_done, elapsed = fut.result()
                results[lang_done] = elapsed
                print(f"[jobs] {lang_done} finished in {elapsed:.1f}s")

        wall = time.perf_counter() - wall_start
        print(f"\nAll {len(langs)} packs built in {wall:.1f}s wall time "
              f"(sum of individual: {sum(results.values()):.1f}s).")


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


def _cmd_make_showcase(args: argparse.Namespace) -> None:
    """Dispatch the 'make-showcase' command to pipeline.make_showcase.run_make_showcase.

    Creates out/showcase/ from the already-exported out/app/ files.  Patches
    build_ids to be consistent across all files, then writes manifest.json,
    SHA256SUMS.txt, LICENSES.md, ATTRIBUTION.txt and INSTALL_PHONE.md.

    Args:
        args: Parsed command-line arguments.  Expected attribute:
              args.device (str) — adb device serial for the install guide.
    """
    import subprocess  # noqa: PLC0415

    # Resolve the current git commit for embedding in the manifest.
    try:
        git_commit = subprocess.check_output(
            ["git", "rev-parse", "HEAD"],
            cwd=_PIPELINE_DIR,
            text=True,
        ).strip()
    except Exception:
        git_commit = "unknown"

    from pipeline.make_showcase import run_make_showcase
    run_make_showcase(_OUT_DIR, device_id=args.device, git_commit=git_commit)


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
        help="Build pack_<lang>.db for one or more languages (use --jobs for parallel builds).",
    )
    build_pack_parser.add_argument(
        "langs",
        metavar="LANG",
        nargs="+",
        help="One or more BCP-47 language codes, e.g. 'en de es fr nl it'.",
    )
    build_pack_parser.add_argument(
        "--jobs",
        metavar="N",
        type=int,
        default=1,
        help=(
            "Number of parallel worker processes (default: 1). "
            "Each language gets its own process. Only effective with 2+ languages."
        ),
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

    # -- make-showcase --
    showcase_parser = subparsers.add_parser(
        "make-showcase",
        help=(
            "Create out/showcase/ from the exported out/app/ files: patches "
            "build_ids for consistency, writes manifest.json, SHA256SUMS.txt, "
            "LICENSES.md, ATTRIBUTION.txt and INSTALL_PHONE.md."
        ),
    )
    showcase_parser.add_argument(
        "--device",
        metavar="DEVICE_ID",
        default="ALDEVB2927000281",
        help="adb device serial embedded in INSTALL_PHONE.md (default: ALDEVB2927000281).",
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
        "fetch":          _cmd_fetch,
        "build-base":     _cmd_build_base,
        "build-pack":     _cmd_build_pack,
        "validate":       _cmd_validate,
        "export-app":     _cmd_export_app,
        "make-showcase":  _cmd_make_showcase,
    }

    handler = dispatch.get(args.command)
    if handler is None:
        # Should never happen because argparse enforces valid commands.
        print(f"Unknown command: {args.command}", file=sys.stderr)
        sys.exit(1)

    handler(args)
