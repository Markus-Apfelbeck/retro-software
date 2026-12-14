# Changelog

CalcSim Chess NES is in progress. Each published part is listed here with its version.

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
