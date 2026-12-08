# Changelog

## 25 Nov 2026: moved to retro-software (release 2026-11-25c)

- The four movements, the credits with the chorale and the restart, double-buffered, as released on 25 Nov
  2026. The disk is byte for byte that release.
- The build needs nothing outside this repository:
  - Glory's and Rejoice's event lists are made during the build from the shared score code and Sceaux's
    sources;
  - the Pifa's sources are in `shared/messiah-score`;
  - Python's hashing is pinned.
- The test tools that run the suite in the museum's C64 emulator, and the black-box gate against VICE,
  stay with the emulator.
