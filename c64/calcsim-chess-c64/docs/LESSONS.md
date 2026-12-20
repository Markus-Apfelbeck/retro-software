# CalcSim Chess C64 – 2026.4: lessons

What the five days of CalcSim Chess C64 taught, written for the next port of this engine (the MSX edition took many
of them over). Each lesson names where it holds: **[any CPU]** for the algorithmic ones, **[6502]** for the 6510
code, **[C64]** for the machine.

## Testing and method

- **[any CPU] Speed changes need no games; they need identity.** A fixed-depth bench (move, score and node count on
  every position, the clock frozen, the book off) proves that the search is unchanged. Then only the machine time
  counts, at about one Elo point per per cent of speed, which a time-odds match measured before the rule was used.
  `tests/expected/bench-d4.txt` is that bench for LEO VII; six of its steps were
  kept on that proof alone.
- **[any CPU] A better tuning loss is not strength.** Piece-square tables fitted on 875 games lowered the held-out
  loss and lost 229 Elo: a small corpus lets the fit buy loss with volatility that fixed pruning margins cannot
  absorb. Tune on a large corpus (the released tables: 81,126 positions) and test the result in games.
- **[any CPU] A clean screen on single positions does not clear an evaluation term.** The bishop pair looked best on
  every test position and lost 9.4 Elo over 4,194 games: the program clung to its bishops when trading was right.
  Position screens decide what is worth an SPRT, never what is kept.
- **[any CPU] Deterministic engines replay games.** Two near-identical builds at a fixed machine time play the same
  game with colours swapped, and the information comes only from the few pairs that differ. Jitter the time budget
  per move (seeded and logged) and use thousands of distinct openings.
- **[any CPU] Gate on positions from real games, and timed.** On 36 test positions principal variation search cut
  the nodes by 12 %; on 150 positions from games it added nodes, and at 5 s it played worse moves at equal depth: the
  move played comes from the unfinished iteration, which fixed-depth tests never exercise.
- **[any CPU] Measure where a technique fires before testing it.** At 5 s the engine completed depth 2 to 3, and the
  textbook thresholds (null move and reductions from depth 3) never acted there. Lowering them to depth 2 made them
  count.
- **[any CPU] Provenance.** Every build that plays a test carries its commit and feature bits in RAM, and a build
  from a changed tree marks itself. The first match ran on a binary whose source had to be reconstructed.
- **[any CPU] Compare the merged tree, not the merge.** One branch dropped the bias of every lookup in the
  line-direction table; another added a lookup with the old bias. The merge was clean and searched another tree;
  perft did not see it, the bench did (30 of 42 positions differed).

## Search

- **[any CPU] A search cut short by the clock must not write into anything that outlives it.** The transposition
  table stored the unwinding nodes' scores of an aborted iteration as bounds: about 35 Elo at 5 s, invisible at fixed
  depth.
- **[any CPU] Path-dependent draws do not belong in the transposition table.** A repetition draw stored and reused in
  another path is wrong; so are cut-offs from exact entries at full-window nodes.
- **[any CPU] A fix can lose when the rest was tuned around the defect.** The table's wrong bound had been there
  from the start; fixing it alone cost 8.5 Elo until the table's use of bounds was redesigned (LEO IV, +15.2).
- **[any CPU] A technique taken from a PVS search must not assume a null window.** The null move restored the node's
  ALPHA as BETA − 1, correct only at a null-window node. Without PVS the rest of the node ran with a null window and
  returned bounds as scores. It showed because, with hand-written tables, every true score is a multiple of 5.
- **[any CPU] A search called outside the move loop must restore every cell the loop reads**, not only the window
  and the depth: the null search left a deeper node's in-check flag behind.
- **[any CPU] Never reduce a checking move.** One-ply reductions of checks lost three of four mates in 3 at depth 4.
- **[any CPU] Repetition detection is worth about 28 Elo** to a shallow searcher that has none: without it the side
  ahead walked into threefold repetitions a rook up.
- **[any CPU] Depth bought by pruning is not strength.** Late-move pruning and internal reductions added nominal
  depth and lost games.
- **[any CPU] Tie the in-check test to the last move.** A position can be in check only from the piece that moved or
  along the line it left (castling and en passant take the full test): the same answer as a full scan, at a fraction
  of the cost.
- **[any CPU] Staged generation pays in cycles, not in nodes,** and must be checked as a set identity: the stages
  together are exactly the full move list.

## The 6510 code

- **[6502] Measure before optimising.** 89 % of the nodes at 5 s were quiescence nodes, and more than half of all
  nodes ran a full move generation. Shaving the slider loop gained 0.2 %; removing work per node gained 6 %.
- **[6502] Undo records as byte planes indexed by X.** Sixteen planes of 64 bytes put every field of a record at one
  absolute,X address: five cycles a byte instead of a pointer per record. One layout, one constant, every copy
  running over the named fields.
- **[6502] A 16-bit copy needs adjacent bytes.** A macro copied a value's low byte and the byte after it, but the high
  byte lived elsewhere; the stale byte changed with unrelated code, and the same source searched different trees on
  two bases. Declare 16-bit temporaries as pairs.
- **[6502] Self-modifying code makes a filter free.** The quiet stage switches the capture store routine off by
  writing RTS into its first byte and restores it afterwards. A self-modified operand needs its invariant at every
  entry, not only at its last writer.
- **[6502] One table lookup for material and piece-square value**, built by the evaluator itself at start, and the
  end-game score kept as a difference, so one byte per square and piece type carries both.
- **[6502] Zero page is scarce.** The engine and the shell share it; the allocation is written down in one place and
  the build checks the overlaps (`tools/memmap.txt`).
- **[6502] Unroll where the loop's own work is the cost (LEO VII.2).** The capture generator's slot loop spent most of
  its cycles on its count and its end test; sixteen copies with the side's first slot in Y need neither. Measured as
  2-4 % of a whole node, the largest single gain of the speed release, for 325 bytes.
- **[6502] A guard of the form (1 - X) is not "X is 0".** A switch with the values 0, 1 and 2 made (1 - X) nonzero for
  2 as well, so a routine meant only for X = 0 stayed in the forms with X = 2: 17 dead bytes. Write X = 0.
- **[6502] Long branches.** A conditional branch reaches ±127 bytes; the sources write a longer one as the inverse
  branch over a JMP. Name the targets around such a construct, and collapse old ones after the code shrinks.

## The C64

- **[C64] The display interrupt costs search time.** One raster interrupt per sprite-filled board row cost 18.5 % of
  the processor; listing only the rows with fills brought it to 7.7 %, and the board without fill sprites saved
  6-7 % more. Every interface change since is measured against the search (at most 0.05 % of its cycles a node).
- **[C64] Arm the next raster stage first.** A stage that drew the clock before arming the next line made the VIC
  raise that line a frame late, and the keyboard scan lost a frame: short key presses were missed, on NTSC only.
- **[C64] Sprite DMA during a stock KERNAL serial load can hang it.** The first title screen had two expanded sprites;
  one PAL load in three hung in the KERNAL's serial receive loop. The serial protocol is bit-timed around the bad
  lines, and sprite DMA can push a bit past its window. The title is characters only.
- **[C64] Reads of RAM under I/O cost the keyboard.** Reading the font under I/O, one banked byte at a time, lost key
  presses; keeping only the 128 glyphs drawn, in plain RAM, freed the same space with no banking.
- **[C64] The emulator's RAM is zero; the C64's is not.** A new flag that only the search set was left uncleared at
  start, and in the program the typed-move check kept only checks. Every new state byte is cleared at start, and the
  program's own tests run before any engine change is accepted.
- **[C64] The VIC reads the top of its bank.** In bank 3 the VIC's idle fetch reads $FFFF, the interrupt vector's
  high byte, which is therefore also a picture byte: it stays $00.
- **[C64] The 1541 is a second processor behind a slow pipe.** Its 6502 and 2 KB served a disk opening book well;
  but its code had to live in the C64's memory too, and when the search needed the room the helper went.
- **[C64] Pondering is a product feature, measured small:** about one ply over four ponder hits at 15 s. Its value is
  in games against people and online, where the opponent's time is otherwise idle.
