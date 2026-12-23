# Design

## The target decides

The first machine is an Xtensa LX6 at 240 MHz: 32-bit registers, no 64-bit ones,
a fast multiply, shift-and-add in one instruction, no useful vector unit.
Constants and most code lie in flash behind a small cache; fast memory for code
is scarce; the arena lies in internal SRAM and answers without waiting. The
engine gets one core, about 108 KB, no heap, no operating system, and must give
the processor back every few milliseconds.

## Language

C11, freestanding, with `memcpy`, `memmove` and `memset` as the only outside
functions. C rather than C++ because the interface is C, both build systems
(ESP-IDF, Arduino) take C files as they are, nothing has to be switched off, and
the layout of a structure is plain enough for an assembly routine to use it.

## Board: bytes on 0x88, with piece lists

Bitboards need 64-bit words. On this processor each is a register pair, every
shift a sequence, and the usual multiplication for sliding pieces several
instructions on top. A 0x88 board of 128 bytes with a list of the pieces of each
side needs only byte loads and small additions. The difference of two squares
names their relation, so one look at a 240-byte table tells whether a piece can
attack a square at all; only then is a line walked.

The unused half of the 0x88 board is put to work: `board[sq + 8]` holds the place
of the piece in its list, plus 16, and in the big table (next section) it holds two
more values of the same square.

Two rows of bytes below and above the board hold 16 as well. No byte outside the
board is therefore ever 0, and a line of squares ends at the first byte that is not
empty, without a test for the edge. One shift of a mask with a bit for each kind of
enemy piece then tells an enemy from an own piece and from the edge.

## One table for everything that changes with a move

`cells[piece][square]` holds, eight bytes a cell and one shift-and-add away:
material plus square value (middlegame and endgame packed into one word, added in
one step), both halves of the hash key, and the history counter of quiet moves.
12 KB, built at `op_engine_init` in the arena, so making a move reads no flash.

Pawns are also kept as one byte a file and side, a bit a rank. Doubled, isolated,
connected and passed pawns, open files and the king's shelter are then
operations on two or three bytes. Few moves touch a pawn, so what the pawns are
worth by themselves is kept for 64 pawn positions in the arena. The entry is compared
with all sixteen bytes: it is right or not used. In searches of 100,000 positions
seven of ten questions were answered from it.

## The search is a loop

Each ply has a frame of 56 bytes in the arena. The search is a loop with three
labels - enter a position, take the next move, leave with a value - instead of a
function that calls itself. Three properties follow:

- it can stop at any position and return to the firmware, and goes on there with
  the next `op_engine_step`;
- the C stack stays small and does not depend on the depth;
- the arena bounds everything: 64 plies, 1408 moves for all move lists together.
  A line that would go beyond either limit is valued as it stands.

Known techniques, as described in the literature: iterative deepening with an
aspiration window, principal variation search, transposition table, null move,
late move reductions, futility margins near the leaves, killer moves and
history, exchange evaluation for the order of captures, quiescence search.

The search of captures at the end of a line has a limit: from the fifth half-move on
only the piece that moved last may be taken. In games this costs no measurable
strength. With many queens on the board even that takes long; when 4,000 positions
have been looked at and not even the first depth is finished, the limit holds from the
third half-move on.

## Transposition table

It takes what the arena leaves, in pairs of 8-byte entries: 22 bits of key,
depth, bound, age, value and move. The pair is chosen by multiplication, so the
size need not be a power of two. The first entry of a pair keeps the deeper
search, the second the latest. A move from the table is checked for possibility
before it is made, so a wrong hit can cost quality but never legality.

## Evaluation

A small neural network values the positions; `NETWORK.md` describes it. A build with
`-DSIMON_NET=0`, and every build in an endgame where one side has only its king or
neither has a piece, uses the hand-set evaluation, which the rest of this section is about.

Integers only. All numbers are in `src/simon_weights.c`, and the evaluation is
linear in them apart from the taper between middlegame and endgame, so that they
can be fitted to results of Simon's own games. The present numbers are set by
hand.

Looking at every piece takes about two fifths of all time. It is skipped where the
search only needs to know that a value lies far outside its window: if material
and squares alone, which are kept up to date with every move, are more than two and
a half pawns outside, they are the answer. On a desktop this gives about a tenth
more positions a second in the middle game; on the ESP32 it has not been measured.

## Time

A chess clock is turned into two limits (`src/simon_time.c`). The hard limit is
never passed. The soft limit is the time after which no new depth begins; a depth
once begun may go on until the hard limit. The soft limit is stretched when the best
move changes from depth to depth, when its value drops, or when the work is spread
over several moves; it is shortened when nearly all work goes into one move, and
most of all if that move takes back a piece. A single legal move is played at once.
What a move costs outside the engine (setting `reserve`) is kept back for this move
and for all moves still expected.

Thinking on the person's time searches the position after the reply the engine
expects. If the reply comes, that search goes on as the search for the answer, and
the time it has already used counts towards the soft limit but not against the
clock. If another move comes, the search ends and only the transposition table
keeps what was learnt.

While a search runs, the board in the arena shows what the search looks at. The
position of the game waits in a copy, so questions about the game can be answered
between two slices.

## Levels

See `docs/LEVELS.md` and `src/simon_level.c`. A weak level looks less far and
overlooks some moves, the same ones as long as the same position is considered. It
does not throw in random moves. One row of numbers a level.

## Arena

| Part | Bytes |
|---|---|
| tables per piece and square | 12,288 |
| move lists | 6,528 |
| plies | 3,696 |
| weights | 1,664 |
| moves of the game, for takeback | 1,024 |
| values of pawn positions | 1,536 |
| geometry, repetition keys, position, rest | about 3,150 |
| transposition table | the rest: about 10,100 entries of 108 KB |
