# Changelog

## Unreleased

- 12 Dec 2026: Phase A, the English machine: `patches/turbor-english.rompatch` sets the ID byte 002BH to 11h
  (international character set, month-day-year dates, 60 Hz) and copies the international character set from the
  Toshiba HX-10 ROM over the Japanese one; `build.sh` applies it after rom-check to both firmware images; the HX-10
  ROM's placeholder and manifest entry; `rompatch.py` with its tests; TRANSLATION.md, the journal.

- 12 Dec 2026: the folder is reserved for the translation: README, PROVENANCE, the ROM manifest and placeholders for
  the two Japanese firmware images, `build.sh` (which checks the ROMs and stops while `patches/` is empty).
