# Good first tasks

Each task stands alone and needs no knowledge of the whole repository. An issue with one sentence ("working on this")
avoids doing it twice. [`CONTRIBUTING.md`](CONTRIBUTING.md) describes the way to a pull request.

## With an old machine, without programming

1. **Try a chess program on the real machine.** These have so far been checked in emulation only. A report with machine
   model, memory, drive or cartridge, what worked and a photo of the screen is a real contribution. The form is *Report
   from a real machine*.

   | Program | Needed |
   |---|---|
   | [CalcSim Chess PET](pet/calcsim-chess-pet/README.md) | PET 4032 or 8032 with BASIC 4 and 32 KB |
   | [CalcSim Chess VC 20](vc20/calcsim-chess-vc20/README.md) | VC 20 with 32 KB of expansion |
   | [CalcSim Chess NES](nes/calcsim-chess-nes/README.md) | a cartridge with MMC5 and 64 KB of work RAM |
   | [CalcSim Chess C128](c128/calcsim-chess-c128/README.md) | C128 with an 80-column monitor |
   | [CalcSim Chess CoCo](coco3/calcsim-chess-coco/README.md) | Color Computer 3 |
   | [CalcSim Chess PC-1500](pc1500/calcsim-chess-pc1500/README.md) | PC-1500A with the CE-161 |
   | [CalcSim Chess Amiga 500](willi/README.md#calcsim-chess-amiga-500) | Amiga 500 with 1 MB and Kickstart 1.3 |

2. **Two open questions on the Color Computer 3:** how far the chess clocks run slow on a PAL machine, and whether a
   write-protected disk gives the message "Write protected".

## With an emulator

3. **PET and VC 20 in another emulator.** Both programs still have to be tried in an emulator other than the one used for
   their tests. Does the program load, draw its board and play a game? The report needs the emulator's name and version.

## Texts

4. **The version of Simon in the top README.** It says version 0.1, Simon's own README says 0.6. The new sentence should
   not have to be changed at every release.
5. **References that lead nowhere.** Several files, for example the READMEs of `xaver/` and `zx/calcsim-chess-zx/`, point
   to entries of a list of faults that is not public ("calcsim" and a number). For each one: say in half a sentence what
   the fault was, from the text around it or the changelog, and drop the number. One file for each pull request is
   enough. Comments in source files stay as they are.
6. **Follow a README by the letter.** Take one folder, start from a fresh clone and do exactly what its README says.
   Every place where that is not enough is worth a correction.

## Programming

The next three need the C model of an engine, its folder `model/`. An engine without one gets it with its next release.

7. **The C models with another compiler or system.** Build a model with clang or on macOS and run its first example. The
   results must be the same as with gcc on Linux. Warnings and differences are worth an issue.
8. **More positions for the proof.** The comparison between a model and its machine code gets better with rare positions.
   Add a kind that is missing, for example two possible en passant captures at once or a promotion that gives mate, made
   by a program or by hand, not taken from a collection.
9. **One setting, one test.** Choose a rule from a model's list, change its value, and take it through
   [`METHOD.md`](METHOD.md) up to the screen. A clear "not shown" is a good result for a first test.
