"""Command-line interface for the Polyglot Pocket data pipeline.

Parses the top-level command name from sys.argv, validates it, and dispatches
to the appropriate pipeline module. Each command is a stub that prints
"not implemented yet" until its module is written.

Architecture position: main.py → cli.py → fetch / build_base / build_pack / validate
"""

import argparse
import sys


# ---------------------------------------------------------------------------
# Command stubs
# Each function will be replaced by an import and call to its own module
# once that module is implemented (Phase 0B).
# ---------------------------------------------------------------------------


def _cmd_fetch(args: argparse.Namespace) -> None:
    """Stub for the 'fetch' command.

    Will download raw source files (Kaikki.org Wiktextract dumps, Tatoeba
    exports, frequency lists) into data-pipeline/raw/, with resumable
    downloads and checksum verification.

    Args:
        args: Parsed command-line arguments (currently unused).
    """
    print("fetch: not implemented yet")


def _cmd_build_base(args: argparse.Namespace) -> None:
    """Stub for the 'build-base' command.

    Will build data-pipeline/out/base.db containing the shared concept space,
    language metadata, and category definitions used by all language packs.

    Args:
        args: Parsed command-line arguments (currently unused).
    """
    print("build-base: not implemented yet")


def _cmd_build_pack(args: argparse.Namespace) -> None:
    """Stub for the 'build-pack' command.

    Will build data-pipeline/out/pack_<lang>.db for the language given by
    args.lang (e.g. 'en', 'de', 'es').

    Args:
        args: Parsed command-line arguments. Expected attribute:
              args.lang (str) — BCP-47 language code.
    """
    print(f"build-pack {args.lang}: not implemented yet")


def _cmd_validate(args: argparse.Namespace) -> None:
    """Stub for the 'validate' command.

    Will open the generated databases in data-pipeline/out/ and report:
    row counts, % of core lemmas with concept links, % of concepts with
    cross-language translations, % of core lemmas with example sentences,
    and any referential integrity errors.

    Args:
        args: Parsed command-line arguments (currently unused).
    """
    print("validate: not implemented yet")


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
        description="Polyglot Pocket data pipeline — builds SQLite dictionary packs.",
    )

    # Each pipeline phase is a subcommand so that 'python main.py fetch' works.
    subparsers = parser.add_subparsers(dest="command", metavar="COMMAND")
    subparsers.required = True  # Print help if no command given.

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

    return parser


# ---------------------------------------------------------------------------
# Public entry point called from main.py
# ---------------------------------------------------------------------------


def run() -> None:
    """Parse sys.argv and dispatch to the matching command function.

    This is the single public function in this module. main.py calls it and
    nothing else. All command logic lives in the _cmd_* stubs above (later
    replaced by imports from their own modules).
    """
    parser = _build_parser()
    args = parser.parse_args()

    # Dispatch table maps command name → handler function.
    # Using a dict avoids a long if/elif chain and makes adding commands easy.
    dispatch = {
        "fetch": _cmd_fetch,
        "build-base": _cmd_build_base,
        "build-pack": _cmd_build_pack,
        "validate": _cmd_validate,
    }

    handler = dispatch.get(args.command)
    if handler is None:
        # Should never happen because argparse enforces valid commands.
        print(f"Unknown command: {args.command}", file=sys.stderr)
        sys.exit(1)

    handler(args)
