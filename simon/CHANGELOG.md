# Changelog

Changes to `include/simon.h` are additive, or named here under "Interface".

## Unreleased (0.1)

- First complete engine: rules, search, evaluation, levels, settings, opening
  book, all inside one arena.
- Interface: `simon_set_book` and the settings `book` and `variety` are new since
  the first draft of the header.
- Weak levels avoid moving to and fro, and always finish their first look.
- Interface: the preset of `level` is 8, not 20, until the levels are calibrated.
