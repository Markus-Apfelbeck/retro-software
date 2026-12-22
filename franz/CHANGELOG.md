# Changelog

A version of Franz names a search, not a build: it is defined by the signatures in `tests/signatures.json`, and both forms of
the machine code must search it node for node. A change of play makes a new version only after a registered self-play test
against the version before.

## Franz I, in work

- The search is LEO VII.4's (reference in C, node for node LEO's own core on 1,269 positions), with two corrections:
  a queening among the captures is ordered by the pawn's own history (calcsim #4830), and a repetition behind a null move
  is seen; in check only the moves that can end the check are listed.
- Machine code for the MC6809 and the HD6309 from one source, node for node the reference, with a clock and a game record.
- The program: board in 320 x 192, clocks, list of moves, keyboard, sounds, colours for a monitor or a television, help page, both sides by hand, a game that goes on after RESET; a
  disk for both processors, on which games can be saved, and a cartridge for a machine with 128 KB, one form for each processor.
- Not decided yet: the table in the quiescence, the evaluation blended over 24 phases.
- No game of a registered test has been played.
