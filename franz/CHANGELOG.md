# Changelog

A version of Franz names a search, not a build: it is defined by the signatures in `tests/signatures.json`, and both forms of
the machine code must search it node for node. A change of play makes a new version only after a registered self-play test
against the version before.

## Franz I, faster (CalcSim Chess CoCo 2026.2, December 2026)

- The same search, node for node, in fewer clocks: 2,677 a node on the 68B09E and 2,274 on the HD6309, where 2026.1 took 2,883 and
  2,435 (`DESIGN.md`, section 6, has the changes).
- A game that is replayed (after loading, taking back or RESET) is drawn once, at its end, and the replies to a move are listed only
  when it gives check, to tell mate from check: 100 half-moves come from the disk in about two seconds, before in 11 to 13.
- No game of a registered test has been played.

## Franz I (CalcSim Chess CoCo 2026.1, December 2026)

- The search is LEO VII.4's (reference in C, node for node LEO's own core on 1,269 positions), with two corrections:
  a queening among the captures is ordered by the pawn's own history (calcsim #4830), and a repetition behind a null move
  is seen; in check only the moves that can end the check are listed.
- Machine code for the MC6809 and the HD6309 from one source, node for node the reference, with a clock and a game record.
- The program: board in 320 x 192, clocks, list of moves, keyboard, sounds, colours for a monitor or a television, help page, both
  sides by hand, a game that goes on after RESET; a disk for both processors, on which games can be saved, and a cartridge file for each.
- Not decided yet: the table in the quiescence, the evaluation blended over 24 phases.
- No game of a registered test has been played.
