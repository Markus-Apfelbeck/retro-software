# Changelog

## 25 Nov 2026: moved to retro-software

- The sources, the score sources, the build and the ready cartridge, from the museum's repository (branch
  `msx/messiah-demo` at 071dca448). The programme is complete: For unto us, the Pifa, Glory to God, Rejoice
  greatly, the credits with the chorale.
- The build needs nothing outside this repository, and it now always runs with `PYTHONHASHSEED=0`. Before
  this, two builds of the same sources gave different bytes, because the scenes' rectangles followed a set's
  hash order.
