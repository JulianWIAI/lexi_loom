"""Entry point of the data pipeline. Contains startup code only.

This module's sole responsibility is to hand control to the command-line
interface. All argument definitions, command logic, and business logic live
in the pipeline/ package (pipeline/cli.py and its siblings).

Architecture position: top-level entry point → pipeline/cli.py → pipeline/*.py
"""

from pipeline.cli import run

if __name__ == "__main__":
    # Hand over control to the command-line interface.
    run()
