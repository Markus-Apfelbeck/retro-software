# Chess on the IBM 5100

*A chess program for a 1975 portable computer, written in 2026 in the machine's own BASIC, then in its machine code
and in its APL; and how the same machine can run machine code without any modification.*

## A machine without a chess program

The IBM 5100 Portable Computer of 1975 runs IBM's BASIC and APL from read-only storage. It has 16 to 64 KiB of
storage, a 64 x 16 character screen and a tape unit for IBM data cartridges. IBM sold it with libraries for business
analysis, mathematics and statistics. Its catalogues, the 5110/5120 bibliography of 1980, the 1985 5120 software
catalogue and ten Datapro reports from 1975 to 1982 list no game at all.

The clearest evidence comes from a user. In the January/February 1977 issue of *Personal Computing*, an owner of a
32K APL and BASIC 5100 describes his collection of 30 to 35 games: Star Trek, blackjack, hangman, biorhythms,
checkers. Then he adds: "I'd like to put in chess also." There was no chess program to obtain. A 1977 book of
machine-independent BASIC programs contains a chess game that a modern game database lists under the 5100. It is
written in a BASIC dialect the 5100 does not accept (`MID$`, double-quoted strings), and the book names no machine.

CalcSim Chess IBM 5100 is therefore not a reconstruction. It is a new program for an old machine. It is held to what
the machine can do, and the machine's limits are measured rather than assumed.

## Measuring the machine

The program was developed on the project's IBM 5100 emulator. The emulator runs IBM's own ROS: the PALM processor
executes IBM's code, which in turn interprets BASIC. A headless driver types on the emulated keyboard and reads the
screen. Every time below is on the 5100's own clock.

| Statement (in a loop of 500) | Time each |
|---|---|
| `GOTO 30` | 1.5 ms |
| `GOSUB 100` + `RETURN` | 3.7 ms |
| `A=A+1` | 10.6 ms |
| `A=INT(I/16)` | 21 ms |
| `IF B(I/5+1)<>0 THEN 30` | 24 ms |
| `A=B(I/5+1)+B(I/5+2)*3-B(I/5+3)` | 71 ms |

Jumps are cheap and arithmetic is dear: the 5100's BASIC computes in 13-digit decimal floating point. A chess program
on this machine executes about 60 statements a second.

Storage is the second limit. On a 32 KiB machine BASIC leaves 28,265 bytes of work area. Each typed line costs about
27 bytes, because a line holds one statement. A numeric array element costs 8 bytes and a scalar 12.

The language sets the rest:
- one statement a line, at most 64 characters;
- `IF ... THEN line` and no ELSE;
- names of one letter and one digit;
- GOSUB nesting that fails between 20 and 30 levels.

`INPUT A$` accepts only a quoted string; typing `E2E4` without quotes gives ERROR 159. Moves are therefore four
digits, `5254` for e2-e4, entered on the numeric keypad.

## The design

**The board** is a 10 x 12 mailbox, `B(120)`, with a1 at 22 and h8 at 99. White pieces are 1-6 and black ones -1 to
-6. The squares around the board hold 0.5. With the side to move in `C` (+1 or -1), one product classifies any
square: `Q*C` is 0 for empty, at most -1 for an enemy, and at least +0.5 for one's own piece or the edge. The edge
value never equals a piece, so it cannot be captured or mistaken for one.

**Piece lists** (`L(1-16)` white, `L(17-32)` black) let the move generator visit 16 slots instead of 64 squares. On
this machine that saves about 2.5 seconds per generation. The two king squares are kept up to date as well. "Is the
king attacked?" then costs one call of an attack routine, about 70 statements, instead of a full move generation of
about 600.

**The evaluation** is material plus a piece-square value per piece type and square, in `T(7,78)`. The index
`39.5+C*(S-60.5)` maps a white piece's square to S-21 and a black piece's to 100-S. The tables are symmetric between
the files, so turning the board equals mirroring it. A table of 224 values in DATA statements would cost about 3 KB of
a 32 KiB machine, so the values come from formulas at start-up instead. For example, a knight scores 12 times its
distance from the edges, after T. Michniewski's "Simplified Evaluation Function". The evaluation is updated with every
move, so a position at the end of the search costs nothing to score.

**Castling rights** need six squares watched: a1, h1, e1, a8, h8, e8. Pawns never stand on the first or last rank,
so the pawn row of the evaluation table has free cells on exactly those squares. They hold the codes -1 to -6. A move
touches the rights only if `T(1,F-21)` or `T(1,T-21)` is negative: two comparisons per move and no extra array.

**Move generation** is pseudo-legal. Each ply owns a region of 70 entries:
- captures are stored upward from its bottom;
- quiet moves are stored downward from its top.

Captures therefore come first without any sorting, and both kinds share one fixed region. Every piece kind has two
code paths, one for all moves and one for captures only. In the capture-only path a sliding piece costs three
statements per empty square:

```
CS1: IF B(T)<>0 THEN @CS2
T=T+D1
GOTO @CS1
```

A move that leaves its own king attacked is caught one ply later, when the generator finds the king capturable. The
generator then stops at once and the search scores the position as lost for the side that moved into it.

**The search** is negamax alpha-beta. It recurses through `GOSUB`, two levels per ply, with every ply's state in
arrays indexed by the ply. Captures are tried most valuable victim first.

At the last full ply a quiet move is not even made when its static value, the evaluation plus its own table gain,
cannot raise alpha. Nothing after it can raise the value: the quiescence below may only lower it. This pruning waits
until one legal move has been found at that node, so a position without legal moves is still searched completely,
and mate is recognised.

After the last full ply comes a quiescence step. Level 1 lets the opponent capture and then tests whether the
capturing piece can be taken back. Levels 2 and 3 use only that recapture test. A full capture search there would
about triple the time of a level 2 move (measured: 95,000 statements instead of 31,000).

An eight-line opening book covers the first four plies.

## The source and the machine

The source is written with labels instead of line numbers. A small tool numbers it into the program as typed: one
statement a line, `GOSUB 2600`, `IF V<=A(D) THEN 2699`. The same source yields two builds:
- the play build, which fits a 32 KiB machine with 188 bytes to spare after a game;
- a test build with position set-up and perft, which needs 64 KiB.

Typing the program in takes 47 minutes on the 5100's clock. Order matters: the 5100 declares an array the moment a
typed line mentions it, so the `DIM` lines must come first, or a later `DIM` fails with ERROR 153.

`SAVE n,SOURCE` writes the program to tape as the 5100 lists it, not as it was typed:
- `THEN` becomes `GOTO`;
- `<>`, `<=` and `>=` become single characters;
- `RETURN`, `STOP`, a bare `PRINT` and `NEXT X` gain a trailing blank;
- each line ends with X'E3';
- the lines run as one stream across 512-byte records, and the last record is written twice, the second time as
  the end-of-data record.

The project's tape tool reproduces these records byte for byte from the program text. The published cartridge is
therefore built from the source alone, yet it is exactly what the 5100 would have written. On the machine, `LOAD 1`
reads it in 94 seconds and `RUN` starts the game.

## Results

Perft counts the legal move sequences of a given depth from a position. The published counts for standard test
positions catch every rule error: castling through check, en passant, under-promotion, pins.

The test build ran perft on the 5100 for seven positions at depths 1 and 2, and all 14 counts match. The start
position at depth 3, 8,902, took 7.9 hours on the 5100's clock. The project's host interpreter of this BASIC subset
gives all seven positions correct at depth 3.

| Level | Time a move (opening, 5100 clock) | Sees |
|---|---|---|
| 1 | 1 to 3.5 minutes | captures and recaptures after its own move |
| 2 | 7 to 15 minutes | the opponent's best reply, mates in one |
| 3 | half an hour to hours | three full plies |

At level 2 the program finds mates in one, wins a hanging queen or rook, saves an attacked knight, promotes and
recaptures.

## Machine code on a stock 5100

The 5100's BASIC and APL have no PEEK, POKE or CALL. The machine itself has a door. Its executable ROS contains DCP1,
IBM's diagnostic control program for service engineers. The 5100 Maintenance Information Manual (SY31-0405-3, pp.
3-17 to 3-26) documents four of its functions:

- **Alter** writes hexadecimal data into any storage location. In IBM's words it "allows you to enter a program that
  can be executed immediately".
- **Branch** (`BR MEM@ xxxx`) starts execution there.
- **Storage dump to tape** (`C CMD 9`) writes a storage range to a tape file.
- **Tape to storage** (`C CMD 8`) loads such a file back to any address.

On the emulator with IBM's ROS, a 22-byte PALM program went in through Alter at X'1000'. It writes `CHESS 5100` into
the screen buffer at X'0200' and then waits. Branch started it, and the text appeared. CMD 9 then saved it to tape.
After RESTART, CMD 8 loaded it and Branch ran it again.

The only cost is IBM's own rule: once DCP1's diagnostic mode is entered, the machine cannot return to BASIC without
RESTART.

A machine-code version of the chess engine can therefore ship the way IBM shipped its diagnostics: as a tape file,
loaded and started with the service program every 5100 carries.

## The engine in PALM

CalcSim Chess IBM 5100 PALM is file 3 of the same cartridge, a storage dump in the format DCP1's CMD 9 writes. CMD 8
loads it at X'1000' on a 16 KiB machine, and Branch starts it. The project's PALM assembler uses IBM's mnemonics; it
is the exact inverse of the project's disassembler, tested on all 65,536 instruction words. A small macro step adds
`CALL`, `PUSH`, `POP` and conditional branches. They are needed because a taken PALM jump skips just one word, so
every branch is a test followed by a one-word jump.

PALM's arithmetic works on bytes. The board therefore sits in one 256-byte page, and a square pointer carries the
page in its high byte. After a step in a negative direction, written as 256 - d, one instruction puts the page back.
The evaluation's 16-bit sums are built from byte additions with the carry; signed comparisons turn the sign bits over
and then compare without sign.

The engine follows the BASIC design:
- a 10 x 12 board and pseudo-legal moves;
- an incremental material-and-position evaluation;
- alpha-beta with a real quiescence search.

One problem was the machine's, not chess's. After DCP1's Branch, the ROS's keyboard routine treats every key except
CMD+ATTN as a request to stop, and holds the processor's level 3 in a wait loop. The program therefore first puts the
routine into the state BASIC uses for its input line. From then on the routine translates each key and leaves its
display code at X'00A1', where the program picks it up.

Perft on the PALM model gives all 21 counts at depth 3 on seven positions. At depth 4 it gives 197,281 from the
start and 4,085,603 for kiwipete. On the 5100's clock, depth 4 from the start position takes 34 seconds, where the
BASIC program needs 7.9 hours for perft at depth 3.

## The engine in APL

CalcSim Chess IBM 5100 APL is file 4 of the cartridge: a workspace that `)LOAD 4 CHESSAPL` brings in on a 32 KiB
5100 with the switch at APL, and that starts itself. It was written as a showcase of array programming, and it is
deliberately small and shallow.

APL on the 5100 is an interpreter in IBM's ROS, as BASIC is. Measured on the emulator, a primitive costs about 3.5 to
4 ms an element, and a function line about 0.1 s. Finding the knights by comparing the 120-cell board with 2 and
compressing its indices takes 1.5 seconds. Every design decision follows from that number: keep arrays short, never
loop over squares.

The board is a 120-element vector, always seen from the side to move. After each move one expression, `B←-B[FL]`,
turns it over for the other side: it mirrors the ranks and changes the signs. One move generator therefore serves
both colours. The generator itself has no loop over pieces:

- the knights' and the king's targets are one outer product of their squares with the eight offsets;
- all rooks, bishops and queens step along their rays together, one step per pass of a short loop, and only the rays
  that still stand on an empty square go on;
- pawns push and capture all at once.

Legality comes from one look along the king's eight rays: the first piece on a ray may be a checker, an own piece
followed by an enemy slider is pinned. One expression then filters all moves:

    J←(~X)∧(NC<2)∧BL[T]∧(PR[F]=0)∨PR[F]=PL[T]

An attack map gives, for every square, the value of its cheapest attacker and the number of attackers. From the two
maps of a position the program scores every legal move in a single expression: what it captures, what it rescues
from attack, what it puts en prise. That is level 1. Level 2 makes the six best of those moves, and from the maps of
each new position takes the opponent's best capture, again for all replies at once.

The functions take about 12 KB of the 32 KiB machine's 25,924-byte workspace, more than twice their text. In a first
version, the set-up function still in the workspace made the machine run out of workspace in the third move.
Without it, a 30-ply game ends with 10,064 bytes free.

A saved workspace is APL's own storage image, so no tool can write it from the source. The program was typed into the
emulated 5100 (about 21 minutes), and the 5100 itself saved it with `)MARK` and `)SAVE`. The project's cartridge tool
copies those records unchanged, and the cartridge it builds has the same 121 records, with the same CRCs, as the
one the 5100 wrote. One detail turned up: APL's `)MARK` leaves the records it marks with the CRC X'0000', where
BASIC's MARK gives them the CRC of a header.

Perft at depths 1 and 2 matches the published counts from the start position and on three test positions (kiwipete,
positions 3 and 4), 8 of 8: 400 from the start in 15.9 minutes, 2,039 for kiwipete in 46.8 minutes. At both levels
it takes a hanging queen and rook, saves an attacked queen, leaves a defended pawn alone, promotes and recaptures.

![CalcSim Chess IBM 5100 APL after 1.e4 e5 2.Nf3 Nc6; Black's pieces are underscored letters](chess5100a-game.png)

## Three versions compared

All three versions run on the same machine with IBM's ROS; the times are on the 5100's clock.

| | BASIC | PALM | APL |
|---|---|---|---|
| Storage | 32 KiB (test build 64 KiB) | 16 KiB | 32 KiB |
| Started by | `LOAD 1`, `RUN` | DCP1: C CMD 8, `BR 1000` | `)LOAD 4 CHESSAPL` |
| Program | 677 lines, 18 KB of work area | 8,704-byte image | 16 functions, about 12 KB of workspace |
| Board | 10 x 12, piece lists | 10 x 12 in one 256-byte page | 10 x 12 vector, turned over after each move |
| Legality | pseudo-legal moves, the king capture refutes | each move made, then the own king tested for attack | all moves at once, by checks and pins along the king's rays |
| Search | alpha-beta, levels 1 to 3, recapture test | alpha-beta, depths 1 to 5, quiescence | one ply, or two with capture replies by static exchange |
| A move | level 1: 1 to 3.5 minutes; level 2: 7 to 15 minutes | depth 4: about 34 seconds from the start | level 1: 1.5 to 2 minutes; level 2: 3.5 to 6 minutes |
| Perft from the start | depth 2: 21.6 minutes; depth 3: 7.9 hours | depth 4 (197,281): 3.6 minutes | depth 2: 15.9 minutes |

The APL version is the slowest of the three for the depth it searches. A level-2 move of 3.5 to 6 minutes looks at
seven positions. In 7 to 15 minutes the BASIC version's level 2 searches two full plies with alpha-beta and a
recapture test, and the PALM version searches four plies in about half a minute.

The reason is the interpreter's cost per element, not the array style. APL does the most work per line and the
least bookkeeping per move: it filters every move of a position for legality at once, where the BASIC and PALM
engines test a move only when the search reaches it.
For a game tree, which branches and stops early, that whole-array work is spent on moves the search would never
look at.

## Sources

- IBM 5100 BASIC Reference Manual, SA21-9217-3 (July 1977).
- IBM 5100 APL Reference Manual, SA21-9213 (third edition, May 1976).
- IBM 5100 Maintenance Information Manual, SY31-0405-3 (Oct 1979): pp. 3-17 to 3-27 (DCP1), pp. 4-31 to 4-37 (tape),
  Appendix C (PALM microinstructions).
- *Personal Computing*, January/February 1977, p. 34: "What Your Wife Doesn't Know ...", an interview
  with an owner of a 32K APL and BASIC 5100.
- Scientific Research Instruments, *BASIC Software Library, Volume VII: Professional Programs* (R. W. Brown, 1977).
- T. Michniewski, "Simplified Evaluation Function", chessprogramming wiki; "Perft Results", chessprogramming wiki.

*Text CC BY 4.0. The program is MIT.*
