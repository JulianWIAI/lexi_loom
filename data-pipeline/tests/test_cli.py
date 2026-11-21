"""Tests for pipeline/cli.py — argument parsing and command dispatch.

These tests verify the CLI parses commands and flags correctly.  They do NOT
execute the real pipeline commands (which require large downloaded files);
those are integration tests run manually.  The structural tests (no-command
and unknown-command) are retained because they exercise argparse wiring.

Execution tests are verified by importing cli internals directly rather than
spawning a subprocess so there is no risk of accidentally triggering a real
network download.
"""

import argparse
import subprocess
import sys
from pathlib import Path

import pytest


def _run_no_network(args: list[str]) -> subprocess.CompletedProcess:
    """Run main.py and return the result.  Only call with safe arguments.

    Args:
        args: Command-line arguments that must NOT trigger a real download
              or database build, e.g. [] or ['bogus'].

    Returns:
        CompletedProcess with stdout, stderr, and returncode.
    """
    pipeline_dir = Path(__file__).resolve().parent.parent
    return subprocess.run(
        [sys.executable, "main.py", *args],
        capture_output=True,
        text=True,
        cwd=str(pipeline_dir),
        timeout=10,
    )


# ---------------------------------------------------------------------------
# Structural / argument-parsing tests
# ---------------------------------------------------------------------------


def test_no_command_exits_nonzero() -> None:
    """'python main.py' with no command exits non-zero (argparse error)."""
    result = _run_no_network([])
    assert result.returncode != 0


def test_unknown_command_exits_nonzero() -> None:
    """'python main.py bogus' exits non-zero (argparse rejects unknown command)."""
    result = _run_no_network(["bogus"])
    assert result.returncode != 0


def test_build_pack_missing_lang_exits_nonzero() -> None:
    """'python main.py build-pack' without LANG argument exits non-zero."""
    result = _run_no_network(["build-pack"])
    assert result.returncode != 0


# ---------------------------------------------------------------------------
# Parser unit tests (no subprocess needed)
# ---------------------------------------------------------------------------


def _make_parser() -> argparse.ArgumentParser:
    """Return the CLI argument parser (re-imported fresh each test)."""
    from pipeline.cli import _build_parser
    return _build_parser()


def test_parser_accepts_fetch() -> None:
    """Parser accepts 'fetch' command without error."""
    args = _make_parser().parse_args(["fetch"])
    assert args.command == "fetch"


def test_parser_accepts_build_base() -> None:
    """Parser accepts 'build-base' command without error."""
    args = _make_parser().parse_args(["build-base"])
    assert args.command == "build-base"


def test_parser_accepts_build_pack_with_lang() -> None:
    """Parser accepts 'build-pack en' and stores langs attribute as a list."""
    args = _make_parser().parse_args(["build-pack", "en"])
    assert args.command == "build-pack"
    assert args.langs == ["en"]


def test_parser_accepts_build_pack_multi_lang() -> None:
    """Parser accepts multiple LANG args and stores them all in langs."""
    args = _make_parser().parse_args(["build-pack", "en", "de", "fr", "--jobs", "3"])
    assert args.langs == ["en", "de", "fr"]
    assert args.jobs == 3


def test_parser_accepts_validate() -> None:
    """Parser accepts 'validate' command without error."""
    args = _make_parser().parse_args(["validate"])
    assert args.command == "validate"


def test_parser_rejects_unknown() -> None:
    """Parser raises SystemExit for an unknown command."""
    with pytest.raises(SystemExit):
        _make_parser().parse_args(["unknown_cmd"])
