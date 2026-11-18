"""pipeline package — one module per pipeline responsibility.

Modules:
  cli        Argument parsing and command dispatch
  fetch      Download raw source files (cached, resumable)
  build_base Build the shared base.db (concepts, categories, languages)
  build_pack Build a language-specific pack_<lang>.db
  validate   Integrity and coverage report for generated databases
"""
