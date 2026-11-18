"""Tests for pipeline/cli.py — argument parsing and command dispatch.

These tests verify that the CLI correctly parses each command and routes
to the right handler without error. They do not test the command implementations
(those are stubs at this stage).
"""

import subprocess
import sys


def _run(args: list[str]) -> subprocess.CompletedProcess:
    """Run main.py with the given arguments and return the result.

    Args:
        args: Command-line arguments, e.g. ['fetch'] or ['build-pack', 'en'].

    Returns:
        CompletedProcess with stdout, stderr, and returncode.
    """
    return subprocess.run(
        [sys.executable, "main.py", *args],
        capture_output=True,
        text=True,
        # Run from the data-pipeline directory so imports resolve correctly.
        cwd=".",
    )


def test_fetch_prints_not_implemented() -> None:
    """'python main.py fetch' should exit 0 and print a stub message."""
    result = _run(["fetch"])
    assert result.returncode == 0
    assert "not implemented yet" in result.stdout


def test_build_base_prints_not_implemented() -> None:
    """'python main.py build-base' should exit 0 and print a stub message."""
    result = _run(["build-base"])
    assert result.returncode == 0
    assert "not implemented yet" in result.stdout


def test_build_pack_prints_not_implemented() -> None:
    """'python main.py build-pack en' should exit 0 and print a stub message."""
    result = _run(["build-pack", "en"])
    assert result.returncode == 0
    assert "not implemented yet" in result.stdout


def test_validate_prints_not_implemented() -> None:
    """'python main.py validate' should exit 0 and print a stub message."""
    result = _run(["validate"])
    assert result.returncode == 0
    assert "not implemented yet" in result.stdout


def test_no_command_exits_nonzero() -> None:
    """'python main.py' with no command should exit non-zero (argparse error)."""
    result = _run([])
    assert result.returncode != 0


def test_unknown_command_exits_nonzero() -> None:
    """'python main.py bogus' should exit non-zero (argparse rejects it)."""
    result = _run(["bogus"])
    assert result.returncode != 0
