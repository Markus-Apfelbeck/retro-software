# CalcSim Chess IBM 5100 PALM: design notes

## The machine and the way in

PALM, the 5100's controller, has four program levels of sixteen 16-bit registers each. R0 is the instruction address
and R1 the link register. The ALU works on low bytes: ADD and SUB carry into or borrow from the high byte, and AND,
OR and XOR act on the low byte. Halfwords and bytes are loaded and stored indirectly with an address change of +1 to
+4 or -1 to -4. A conditional jump that is taken skips the next word; one that is not taken writes R1. One
microinstruction takes about 1 to 2 microseconds (an I phase of 14 MCC at 66.2 ns, plus one to five E cycles).

A stock 5100 runs user machine code through IBM's service program DCP1:
1. C CMD 8 loads a tape file into storage;
2. Branch starts it at an address in read/write storage (MIM5100 pp. 3-17 to 3-26).

The program runs on level 0. The ROS keeps the display (level 2, from X'0200') and the keyboard (level 3).

## Memory (16 KiB: X'0000'-X'3FFF')

| Address | Contents |
|---|---|
| X'0200'-X'05FF' | the screen: 16 rows of 64 display codes (A-Z X'01'-X'1A', 0-9 X'1B'-X'24', blank X'00') |
| X'00A0'-X'00A5' | the ROS keyboard routine's state (see *The keyboard*) |
| X'1000'-X'238A' | the program |
| X'2800'-X'2877' | the board: a 10 x 12 mailbox, a1 = 21, h8 = 98; 0 empty, 1-6 P N B R Q K White, 9-14 Black, X'FF' off the board |
| X'2880'-X'28BF' | variables: side to move, en passant square, castling rights, king squares, pointers, the root's best move |
| X'2900'-X'2977' | castling masks: the rights a move from or to a square keeps (X'FF' except a1, e1, h1, a8, e8, h8) |
| X'2B00'-X'30FF' | piece-square tables, one 256-byte page a piece type, the word of square s at 2s |
| X'3100'-X'38FF' | the move stack (4 bytes a move: from, to, flags, order score) |
| X'3900'-X'39FF' | the undo stack (16 bytes a ply) |
| X'3A00'-X'3AFF' | the search frames (16 bytes a ply) |
| X'3F00'-X'3FFF' | the call stack (R15, growing down) |

## Conventions

The source uses a macro step (`tools/palmpp`) that expands to plain microinstructions:
- `CALL` loads R2 with the return address and jumps; a routine that calls others saves R2 on the stack;
- `PUSH`, `POP` and `LI` (load a halfword);
- `B.cc` and `FB.cc` branch: a test of the opposite condition skips a one-word `JR`, or a two-word `JMP` for any
  distance.

R12 holds the board page in its low byte. A square pointer has the page in its high byte and the square in its low
byte. After adding a direction byte (a negative direction is 256 - d), `LTH Rx,R12` puts the page back.

## Moves, evaluation, search

The engine follows the BASIC program's design (`../basic/DESIGN.md`); PALM's speed lets it search deeper.

- **Generation** is pseudo-legal and covers castling (rights, empty squares, king and crossed square not attacked),
  en passant and promotion to any piece. The order score of a capture is 128 + 16 x victim - attacker.
  `CAPONLY` limits a generation to captures and queening, for the quiescence search.
- **Make and unmake** keep a 16-byte undo record: the move, the captured piece and its square, the en passant square,
  the castling rights, the moved piece, the evaluation and the mover's king square. Legality is "the mover's king is
  not attacked" after the move (`ATTBYOPP`: knights, sliding pieces with the king next to the square, pawns).
- **Evaluation** is material plus piece-square value, in the same formulas as the BASIC program (`src/mkpst.py`). It
  is updated in MAKE by the moved piece's two table values and the captured piece's, as 16-bit arithmetic built from
  byte operations.
- **Search** is negamax alpha-beta.
  - Each ply's frame holds alpha, beta, the best value, the move list's bounds, the current move, the depth, the
    count of legal moves and the quiescence flag.
  - Moves are picked best score first by selection.
  - At depth 0 the quiescence search stands pat and then tries captures and queening, down to ply 14.
  - A ply without a legal move returns -30000 + ply when in check and 0 otherwise, so mate and stalemate are
    exact.
  - Values are signed 16-bit and are compared with the sign bits turned over (`CMPGT`).

## The keyboard

After DCP1's Branch, the ROS keyboard routine has its keyboard state at X'00A4' = X'1220'. In that state any key
other than CMD+ATTN sends level 3 into the ROS's wait loop at X'0600' (CTL 0,X'30'; MVM2 R0,R0), and the program on
level 0 stops. This was measured on the emulator with IBM's ROS.

The program therefore first sets X'00A4' to X'1004', the state BASIC's keyboard input uses. In that state the ROS
routine translates each key and leaves its display code in X'00A1', with EXECUTE as X'E3', and level 0 continues.
`GETKEY` writes X'FF' to X'00A1' and waits for a different value. The program echoes what is typed itself.

## Times (the 5100's clock)

| Search | Time |
|---|---|
| Depth 3 from the start | 3 seconds |
| Depth 4 from the start | 34 seconds |
| Depth 5 from the start | 7.7 minutes |
| Kiwipete, depth 4 | 2.4 minutes |
| A mate in two, depth 4 | 14 seconds |

| Perft | Time |
|---|---|
| Depth 4 from the start (197,281) | 3.6 minutes |
| Depth 4 of kiwipete (4,085,603) | 70 minutes |

For comparison, the BASIC program needs 7.9 hours for perft depth 3.

## Limits

There is no repetition or 50-move rule and no taking back. The node counter is 16 bits. The board shows no castling
rights or move history.
