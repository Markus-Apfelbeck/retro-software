# Changelog

## 2026.2

A faster engine, still Franz I: it visits the same nodes and finds the same moves at the same depth. In the measurement of the README a
node takes 7.2 % fewer clocks on the 68B09E and 6.6 % fewer on the HD6309. Games saved by 2026.1 can be loaded.

A long game comes back sooner. Loading a game of 100 half-moves takes about two seconds, disk included; in 2026.1 it took 13 on the
68B09E and 10 on the HD6309. Taking moves back and going on after RESET gain the same way. While it lasts, the line under the board's
panel says "Saving the game", "Loading the game" or "Replaying the moves".

## 2026.1

The first release, with the engine Franz I.

- a disk for either processor and a cartridge file for each
- board, clocks and list of moves in 320 x 192 with 16 colours; colours for an RGB monitor and for a television
- moves and commands from the keyboard, a help page, sounds
- games saved on the disk; a game goes on after RESET
