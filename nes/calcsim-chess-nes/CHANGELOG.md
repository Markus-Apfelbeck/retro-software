# Changelog

Each published part of CalcSim Chess NES is listed here with its version.

## Source, 19 Dec 2026 (no new release)

- The engine copy (`src/b0/`, the flag chain `src/b0core*.a`, `src/c64/`) is gone: the cartridge builds from
  `../../leo/engine`, LEO's one source for the C64, C128, VC 20, PET and NES programs, with the NES's engine map
  `engine/mach/nes.a`, the version LEO VII (LV 70; on 14 Dec 2026 its core was called LEO VI.3, the same engine) and
  the chain's switches written flat in `src/nes/core-engine.a`; the books moved to `src/book/`. The cartridge is byte
  for byte 2026.1's.

## 2026.1, 14 Dec 2026: the chess program (engine LEO VI.3)

- The first release of the chess program: CHESS64's engine with the core of LEO VI.3, unchanged, on an MMC5
  cartridge with 64 KB of PRG-ROM, 8 KB of CHR-RAM and 64 KB of work RAM; one image for NTSC and PAL.
- Played with the joypad: the cursor, pick and place, take-back and replay, a hint, "move now", the program playing
  either side or both, seven levels from 1 to 60 seconds a move, the opening books of the C64 release 2026.1.
- Checked in emulation only; no report from a real cartridge yet.

## MMC5 cartridge self-test 1, 14 Dec 2026: the first public part

- Twelve checks of what the chess program will need from an MMC5 cartridge with 64 KB of work RAM, ending on one
  screen that can be read from a photograph: a green PASS, or a red FAIL with the check, the RAM bank, the address
  window, the address and the bytes expected and read.
- **Check 08, the RAM lock, does not stop the run.** Every other failure is shown at once. In the development form
  of the test, a failing 08 also stopped the run, and so hid checks 09 to 12: the mapper's extra RAM, its multiplier
  and its scanline interrupt, all of which the chess program uses. A flash cartridge's MMC5 may well leave the lock
  out: one published FPGA core decodes the two lock registers but never lets them block a write. Since the chess
  program never locks its RAM, a failing 08 is now kept and shown only after 09 to 12 have passed. A tester's photo
  of FAIL 08 therefore means that everything else passed.
- One image for NTSC and PAL: the test measures the console's timing itself (check 01) and shows it.
- Checked in emulation only (README, "Run it, for testers"); reports from real cartridges are welcome.
