# Changelog

## 8 Dec 2026: imported into retro-software (release 2026-11-25c)

- The four movements, the credits with the chorale and the restart, as released on 25 Nov 2026; the disk is byte
  for byte that release.
- The build needs nothing outside this repository but its tools (Python, ACME, `c1541`):
  - Glory's and Rejoice's event lists are made during the build from the shared score code and the edition's
    sources (`../../shared/messiah-score`);
  - Python's hashing is pinned (`PYTHONHASHSEED=0`);
  - the credits screen is kept as data (`demo/data/credits.asm`), because its lettering comes from the C64's
    character ROM; `C64_CHARGEN` makes it again and checks it.
- `build.sh` builds in a temporary folder and checks the disk byte for byte.

## 25 Nov 2026: release 2026-11-25c

- Double-buffered panels (no tears); the four movements in Handel's order, the end credits at the very end,
  "press any key to restart".
