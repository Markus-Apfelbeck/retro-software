# Changelog

## 8 Dec 2026: imported into retro-software (1.0.0)

- The sources, the build and the ready cartridge; the programme is complete: For unto us, the Pifa, Glory to God,
  Rejoice greatly, the credits with the chorale and the restart.
- The build needs nothing outside this repository but its tools (Python, Node.js, the pinned ASM80), and it always
  runs with `PYTHONHASHSEED=0`: before, two builds of the same sources could give different bytes, because the scenes'
  rectangles followed a set's hash order.
- `build.sh` builds in a temporary folder and checks the cartridge byte for byte.
