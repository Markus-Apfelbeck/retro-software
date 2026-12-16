# MicroChess on the Poly-88: an unfinished 1979 port, restored as in 1977, and completed with 2026 techniques

> **In short.** A Poly-88 cassette from 1979 held CHESS51, an unfinished 8080 transcription of MicroChess: board and commands, but no move generator and no search. **MicroChess for the Poly-88** completes it as MicroChess itself did, after the published MicroChess algorithm of 1976, at the same addresses; it assembles with the period assembler ASM G03 once a one-byte symbol-table limit is raised from the front panel. **CalcSim Chess Poly-88** keeps the face and adds a complete engine (legal chess, alpha-beta, iterative deepening, move ordering, piece-square tables, an opening book) in 8 KB of 8080 code. On the Poly-88's 1.8 MHz it searches about 110 positions a second, passes every perft test, and beat the MicroChess algorithm in 10 of 12 games (2 draws), and in a side-by-side showdown by 22.Qxc8#.

> **Background.** MicroChess was written by Peter Jennings for the KIM-1 in 1976; 8080 versions followed. His own account, "History of Microchess", is at [benlo.com/microchess](https://www.benlo.com/microchess/index.html); his site is [Benlo Park](https://www.benlo.com/).

## Where CHESS51 came from

A collector shared recordings of PolyMorphic Systems Poly-88 cassettes (contributed tape 999). One side holds a file named **CHESS51**, an assembler source of 7,075 bytes whose first line reads `;** CHESS **  VER 0.51  02/24/79`. All 31 tape records were read with both checksums holding. The source assembles with the period assembler ASM G03 (`LOADP /CHESS51/`, `ASMB 7000`, `CALL 7000`) and shows the MicroChess title, "Written by: P. Jennings & T. O'Brien.", the question "Do you want WHITE ?", the board and the prompt `CMD:`. Asked to move, it answers "O-O" and moves nothing.

![Poly-88 screen: a text chess board framed by '+------ MicroChess -------+' and '+------ Challenger -------+'.](../calcsim-chess-poly88/media/CHESS51-board.png)

*Fig. 1 — The CHESS51 transcription assembled with ASM G03 and started: MicroChess' board on the Poly-88's 64 x 16 screen.*

## What was missing, and how it was found

CHESS51 turned out to be a partial transcription of an 8080 version of MicroChess. Its labels are the addresses of the original program (`H00D7`, `H047D`, `H09ED` …), and every routine sits behind an `ORG START+…` at its original address. Reading the source against the published MicroChess algorithm showed:

- **Present:** the command loop (G, D, E, S, O, R, A, N), the board display, move entry in MicroChess' two-digit squares (`14-34`), the second stack used to take moves back (`MOVE` at `H086D`), the routine that turns the board around (`REVERSE` at `H05C3`) and the MicroChess tables: the 32-slot piece table `BOARD`, the start position `SETW`, the move directions `MOVEX` and the piece values `POINTS`.
- **Missing:** the whole move generator and evaluation. `GO` at `H047D` is a bare `RET` marked TEMP, two calls in the G command are `DB 0,0,0 ;*** TEMP ***`, the O command jumps to "Input error", and the address ranges 05DDH–071CH, 071FH–085FH, 0862H–086CH and 08ACH–09BEH are empty ORG gaps.
- **The "always O-O" bug:** the G command tests `LDA H0075+3` before printing O-O. `H0075+3` is the byte 21H of an instruction, never zero. The same routine clears the castling flag at 0A78H right after printing; the transcription dropped an "A" (0078H for 0A78H).

The work cells give the layout away: the 25 bytes at 0A5BH–0A73H are the 6502 version's zero-page counters $DC–$F4 in the same order, and the leftover values 15H, 16H and 14H sit exactly where the mobility counters BMOB, WMOB and PMOB belong. Two earlier drafts on another tape of the same collection, CHESS03 and "CHESS03A, 2nd part", show the porter splitting the source into two files joined by `EQU`s; version 0.51 is one file again.

## Two editions

The work produced two completions. The recovered transcription stays unchanged beside them.

| Program | What it is | Runs at | Size |
|---|---|---|---|
| **CHESS51** | the transcription as recovered, byte for byte | 7000H (32K) | 1,643 bytes assembled, gaps empty |
| **MicroChess for the Poly-88** | restored 1977 edition: the gaps filled as MicroChess does it | 7000H–7E0FH (32K), the transcription's own footprint | 2,863 bytes assembled |
| **CalcSim Chess Poly-88** | enhanced edition: the same face, a complete engine written in 2026 | 2000H–3FC1H, work area 4000H–5FFFH (16K, 32K or 48K) | 7,994 bytes assembled |

![Poly-88 screen with the MicroChess board, black pieces at the top, white at the bottom.](../calcsim-chess-poly88/media/CHESS8080-start.png)

*Fig. 2 — MicroChess for the Poly-88, the restored 1977 edition, after "Do you want WHITE ? Y": the player's pieces at the bottom.*

![Poly-88 screen with the chess board seen from black, digits 0-7 and files h to a under it, prompt CMD:.](../calcsim-chess-poly88/media/CHESS8080-2026-start.png)

*Fig. 3 — CalcSim Chess Poly-88 after "N" and mode N: the same frames, with row digits and ranks on the right, column digits and files below.*

## MicroChess for the Poly-88: the restoration

No 8080 MicroChess listing was available. The reconstruction follows the published 6502 MicroChess by Peter Jennings (written for the KIM-1 in 1976) as given in the Apple I source listing (port by Daryl Rictor, 2002), routine by routine, in new 8080 code that uses the transcription's own tables and work cells. Each reconstructed routine carries an `[R]` comment naming the 6502 routine it follows.

- **GO:** the opening book, then a pass in STATE 0CH (the present position's counts) and one in STATE 4 (every legal move, each judged by ON4).
- **JANUS, ON4, TREE:** after each generated move: count mobility and captures, generate the replies, the continuation and the capture exchanges.
- **GNM, CMOVE, CHKCHK, LINE, SNGMV, PAWN:** the move generator; legality by generating all replies and looking for a king capture.
- **STRATGY, CKMATE:** the weighted sum of the counts with the same additions and subtractions in the same order; the 6502 `SBC` chains become `SUB`/`SBB` chains.
- **8080 specifics:** the 8080 has no overflow flag, so the capture flag that the 6502 code passes in V lives in the work cell 0A52H.

*MicroChess for the Poly-88: CMOVE and CHKCHK, after the 6502 routine by Jim Butterfield (excerpt), lines 964–1015:*

```asm
CMOVE	LDA	H0A55	** CMOVE **
	MOV	E,A
	MVI	D,0
	LXI	H,H0A2C
	DAD	D
	LDA	H0A4E
	ADD	M
	STA	H0A4E
	ANI	88H
	JNZ	ILLEGL
	LDA	H0A4E
	LXI	H,H0A0C
	MVI	C,20H
CMLOOP	DCR	C
	JM	CMNO
	CMP	M
	DCX	H
	JNZ	CMLOOP
	MOV	A,C
	CPI	10H
	JC	ILLEGL
	MVI	A,1
	JMP	SPX
CMNO	XRA	A
SPX	STA	H0A52
	LDA	H0A54
	ORA	A
	JM	RETL
	CPI	8
	JNC	RETL
	LDA	H0A52	** CHKCHK **
	PUSH	PSW
	LDA	H0A54
	PUSH	PSW
	MVI	A,0F9H
	STA	H0A54
	STA	H0A53
	CALL	H086D
	CALL	H05C3
	CALL	GNM
	CALL	RUM
	POP	PSW
	STA	H0A54
	POP	PSW
	STA	H0A52
	LDA	H0A53
	ORA	A
	JM	RETL
	MVI	A,0FFH
	ORA	A
	STC
	RET
```

The `S` command of the transcription already wrote two bytes, at 071EH and 0861H. These match the MicroChess KIM-1 level patches (Super blitz / Blitz / Normal). In the restored edition they are the operands of `MVI A,08H` in ON4 (continuation on or off) and of `MVI A,0FBH` in TREE (how many capture levels are examined).

**Weaknesses kept on purpose.** The computer neither castles (except from its book), nor captures en passant, nor promotes. Its pawn on the last rank stays a pawn. The player's moves are not checked. A double pawn step is not tried when the single step is refused. Pawn captures do not extend the exchange tree. Stalemate is not recognised.

**Test against its own rules.** The move generator was run on the 8080 core and compared with a reference that applies MicroChess' rules (no castling, no en passant, no promotion, and no double step where the single step is refused). Every count agrees:

| Position | Depth | Reference | MicroChess for the Poly-88 | Equal |
|---|---|---|---|---|
| start | 1 | 20 | 20 | yes |
| start | 2 | 400 | 400 | yes |
| start | 3 | 8,902 | 8,902 | yes |
| start | 4 | 197,277 | 197,277 | yes |
| kiwipete, castling rights removed | 1 | 46 | 46 | yes |
| kiwipete, castling rights removed | 2 | 1,865 | 1,865 | yes |
| kiwipete, castling rights removed | 3 | 86,585 | 86,585 | yes |
| position 3 | 1 | 14 | 14 | yes |
| position 3 | 2 | 191 | 191 | yes |
| position 3 | 3 | 2,810 | 2,810 | yes |
| position 3 | 4 | 43,087 | 43,087 | yes |
| italian middlegame | 1 | 37 | 37 | yes |
| italian middlegame | 2 | 1,183 | 1,183 | yes |
| italian middlegame | 3 | 42,968 | 42,968 | yes |
| black to move, pins | 1 | 42 | 42 | yes |
| black to move, pins | 2 | 1,723 | 1,723 | yes |
| black to move, pins | 3 | 69,738 | 69,738 | yes |
| checks and evasions | 1 | 1 | 1 | yes |
| checks and evasions | 2 | 27 | 27 | yes |
| checks and evasions | 3 | 544 | 544 | yes |
| checks and evasions | 4 | 12,742 | 12,742 | yes |

*Table 1 — MicroChess for the Poly-88's own move generator (GNM, CMOVE, CHKCHK at STATE 4) against a reference under MicroChess' rules.*

## The ASM G03 finding: 128 symbols

ASM G03 assembled the original CHESS51 (126 symbols) without complaint. MicroChess for the Poly-88 stopped with **"Symbol table overflow - assembly aborted!"**. The table's size is a single byte in the assembler: **2006H = 80H, 128 entries of 10 bytes each**. ASM G03 reads it once, when it starts (code at 204FH multiplies it by ten to place the source text above the table). MicroChess for the Poly-88 has **217 symbols**. The assembler's manual allows values up to 254 (FEH) and says to restart at 2000H after changing it.

On a real Poly-88 the change takes four front-panel commands (steps 1–4) and is undone by reloading ASM G03. The whole build runs as follows:

1. `MNTR` (from the ASM G03 prompt `*`): the front panel with registers and a memory window.
2. `L2006` RETURN: the window points at 2006H, which shows `80`.
3. `FE` RETURN: 2006H now holds FEH (254 entries).
4. `SP`, `J2000` RETURN, `G`: the program counter is set to 2000H and ASM G03 restarts with the larger table.
5. `LOADP /S8080/`, then `ASMB 7000 9000`: assembled for 7000H; the object goes to 9000H, because the source text now reaches past 7000H.
6. A 22-byte copy routine typed in at 0C80H (`21 00 90 11 00 70 01 10 0E 7E 12 23 13 0B 78 B1 C2 89 0C C3 00 70`) moves the object to 7000H and jumps there.

![Hex memory dump on the Poly-88 screen; the arrow points at address 2006 holding 80.](../calcsim-chess-poly88/media/G03-2006-before.png)

*Fig. 4 — The ASM G03 front panel with the memory window at 2006H, before the change: 80H, a symbol table of 128 entries.*

![Hex memory dump; the arrow at address 2006 now shows FE.](../calcsim-chess-poly88/media/G03-2006-after.png)

*Fig. 5 — The same window after "FE" RETURN: 2006H holds FEH, 254 entries; ASM G03 is then restarted at 2000H.*

![Poly-88 screen with the MicroChess board after the computer's first move.](../calcsim-chess-poly88/media/CHESS8080-G03-first-move.png)

*Fig. 6 — MicroChess for the Poly-88 as assembled by ASM G03, copied to 7000H and started: the computer (white) opens from its book, MC : 13-33, that is e2-e4.*

The object ASM G03 writes this way is byte for byte the object of the shipped MicroChess for the Poly-88 binary. The original CHESS51, at 126 symbols, sits just under the limit. A completed program in one file needs more. The two-part draft CHESS03/CHESS03A suggests the porter was already working around the assembler's limits.

[![Video 1: poster frame](../calcsim-chess-poly88/media/CHESS8080-build-G03-poster.png)](../calcsim-chess-poly88/media/CHESS8080-build-G03.mp4)

*Video 1 — Assembling MicroChess for the Poly-88 with ASM G03 on a 32K Poly-88: ASM G03 loads from tape, the front-panel change at 2006H, LOADP /S8080/, ASMB 7000 9000 with its listing, the copy routine at 0C80H, the start and the first move. Time-lapsed: tape loading and the listing x60, typing x4, marked in the picture.*

## CalcSim Chess Poly-88: the enhanced edition

The 2026 edition keeps the program's face: the title, "Do you want WHITE ?", `CMD:`, the board with its MicroChess and Challenger frames, the two-digit squares and the commands. Underneath, the engine is new. It plays legal chess: castling, en passant, all promotions, check, checkmate, stalemate, the 50-move rule, threefold repetition and insufficient material. Moves can also be entered in algebraic form (`e2e4`, `e7e8q`). New commands are B (take back), F (set up a position in FEN), P (perft) and H (help).

### Board and move generation

A 0x88 board holds the piece on `[square]` and its piece-list slot on `[square+8]` of the same 256-byte page, so one register pair reaches both. The piece codes P1 N2 K3 B5 R6 Q7 (+8 for black) make the slider tests single masks: a diagonal slider is `(code AND 5) = 5`, a straight one `(code AND 6) = 6`.

*CalcSim Chess Poly-88: the attack test's knight, king and straight-line part (excerpt), lines 1401–1463:*

```asm
AK2	LDA	ATBY
	ORI	2
	MOV	B,A
	LXI	D,KNOFF
	CALL	AKSTEP
	RNZ
	LDA	ATBY
	ORI	3
	MOV	B,A
	LXI	D,DIRS
	CALL	AKSTEP
	RNZ
	LDA	ATBY
	ORI	6
	MOV	B,A
	LXI	D,DIRS
	MVI	A,4
	STA	AKCNT
AK3	LDAX	D
	STA	AKDIR
	MOV	L,C
AK4	LDA	AKDIR
	ADD	L
	MOV	L,A
	ANI	88H
	JNZ	AK5
	MOV	A,M
	ORA	A
	JZ	AK4
	ANI	0EH
	CMP	B
	JZ	AKYES
AK5	INX	D
	LDA	AKCNT
	DCR	A
	STA	AKCNT
	JNZ	AK3
	LDA	ATBY
	ORI	5
	MOV	B,A
	MVI	A,4
	STA	AKCNT
AK6	LDAX	D
	STA	AKDIR
	MOV	L,C
AK7	LDA	AKDIR
	ADD	L
	MOV	L,A
	ANI	88H
	JNZ	AK8
	MOV	A,M
	ORA	A
	JZ	AK7
	ANI	0DH
	CMP	B
	JZ	AKYES
AK8	INX	D
	LDA	AKCNT
	DCR	A
	STA	AKCNT
	JNZ	AK6
	XRA	A
	RET
```

### Legality without a full attack test

After a move, the side that moved must not be in check. The full test walks eight lines and checks knights, pawns and the king. Most moves avoid it: if the mover was not in check, did not move the king and did not capture en passant, only the line from the king through the square just left can have opened. A 256-byte table built at start-up (`DIRT`) gives the direction of any square difference, so the test becomes one lookup and one walk.

*CalcSim Chess Poly-88: ILLEG, legality with one table lookup (excerpt), lines 1479–1545:*

```asm
;*** ILLEG: after MAKE, NZ if the mover's king is
; attacked. 2026 shortcut: when the mover was not in
; check and did not move the king (nor capture en
; passant), only the line from the king through the
; square left can have opened: one lookup in DIRT and
; one walk along that line instead of a full test.
ILLEG	LDA	STM
	STA	ATBY
	XRI	8
	ADD	A
	MOV	L,A
	MVI	H,PLISTH
	MOV	C,M
	LDA	MFLAG
	ORA	A
	JM	ILFULL
	LDA	MPC
	ANI	7
	CPI	3
	JZ	ILFULL
	LDA	INCHK
	ANI	1
	JNZ	ILFULL
	LDA	MFROM
	SUB	C
	ADI	77H
	MOV	L,A
	MVI	H,DIRTH
	MOV	A,M
	ORA	A
	RZ
	MOV	D,A
	MVI	H,BRDH
	MOV	L,C
IL1	MOV	A,L
	ADD	D
	MOV	L,A
	ANI	88H
	JNZ	ILOK
	MOV	A,M
	ORA	A
	JZ	IL1
	MOV	E,A
	MOV	A,D
	CPI	1
	JZ	ILORTH
	CPI	0FFH
	JZ	ILORTH
	CPI	10H
	JZ	ILORTH
	CPI	0F0H
	JZ	ILORTH
	LDA	ATBY
	ORI	5
	MOV	B,A
	MOV	A,E
	ANI	0DH
	JMP	ILCMP
ILORTH	LDA	ATBY
	ORI	6
	MOV	B,A
	MOV	A,E
	ANI	0EH
ILCMP	CMP	B
	JZ	AKYES
ILOK	XRA	A
	RET
```

### Search

The search is negamax alpha-beta with the node's state in fixed cells, pushed onto the stack around each child. The 8080 has few registers, so this is its native style. Scores are kept with a bias of 8000H: an unsigned compare orders them, and `0 − x` negates them.

- **Iterative deepening** to a time limit read from the monitor's 60 Hz clock at 0C00H (S 5 s, B 15 s, N 45 s); the best move of each depth is searched first in the next.
- **Move ordering:** captures by MVV-LVA (most valuable victim, least valuable attacker), queening, two killer moves per ply, then the rest.
- **Quiescence search** of captures with stand-pat, a **check extension**, and **futility pruning** of quiet moves one ply from the leaves (margin 1.5 pawns).
- **Evaluation:** material plus piece-square tables (values after Tomasz Michniewski's "Simplified Evaluation Function"), kept up to date move by move; king tables for middle game and endgame.
- **Opening book:** 20 main lines from the start position, for both colours; one is chosen by the clock.

*CalcSim Chess Poly-88: the move loop of SEARCH: futility, make, legality, recursion (excerpt), lines 2446–2545:*

```asm
SRLOOP	CALL	PICK
	JZ	SREND
	LDA	DEPTH
	CPI	1
	JNZ	SRMK
	LDA	FUTON
	ORA	A
	JZ	SRMK
	LDA	LEGAL
	ORA	A
	JZ	SRMK
	LHLD	MVCUR
	INX	H
	INX	H
	MOV	A,M
	INX	H
	MOV	B,M
	ANI	87H
	JNZ	SRMK
	MOV	A,B
	CPI	40H
	JNC	SRMK
	LHLD	ALPHA
	XCHG
	LHLD	FUTV
	MOV	A,E
	SUB	L
	MOV	A,D
	SBB	H
	JNC	SRNEXT		;pruned
SRMK	LHLD	MVCUR
	CALL	MAKE
	CALL	ILLEG
	JNZ	SRSKIP
	LXI	H,LEGAL
	INR	M
	LHLD	ALPHA
	PUSH	H
	LHLD	BETA
	PUSH	H
	LHLD	DEPTH
	PUSH	H
	LHLD	INCHK
	PUSH	H
	LHLD	MVCUR
	PUSH	H
	LHLD	MVHI
	PUSH	H
	LHLD	ALPHA
	CALL	NEGHL
	XCHG
	LHLD	BETA
	CALL	NEGHL
	SHLD	ALPHA
	XCHG
	SHLD	BETA
	LXI	H,DEPTH
	MOV	A,M
	ORA	A
	JZ	SR2
	DCR	M
SR2	LXI	H,PLY
	INR	M
	CALL	SEARCH
	CALL	NEGHL
	XCHG
	POP	H
	SHLD	MVHI
	SHLD	MVPUT
	POP	H
	SHLD	MVCUR
	POP	H
	SHLD	INCHK
	POP	H
	SHLD	DEPTH
	POP	H
	SHLD	BETA
	POP	H
	SHLD	ALPHA
	PUSH	D
	CALL	UNMAKE
	POP	D
	LDA	ABORT
	ORA	A
	JNZ	SRRET
	LHLD	ALPHA
	MOV	A,L
	SUB	E
	MOV	A,H
	SBB	D
	JNC	SRNEXT
	LHLD	BETA
	MOV	A,E
	SUB	L
	MOV	A,D
	SBB	H
	JNC	SRCUT
	XCHG
	SHLD	ALPHA
	JMP	SRNEXT
```

**Why it fits a 1.8 MHz 8080.** The whole program is 7,994 bytes plus 8 KB of work area. The undo record of a move is written with seven `PUSH` and read with seven `POP` instructions, with interrupts off for those few microseconds. The search runs at about **110 nodes per second**. That is enough for depth 3 in 15 seconds and depth 3–4 in 45 seconds, plus captures.

### Move generator check (perft)

The generator was checked with **perft**: the number of positions after n plies, compared with the published reference counts for the standard test positions. The edition's own `P n` command counted them on the 8080 core. All 24 counts agree:

| Position | Depth | Reference | CalcSim Chess Poly-88 | Seconds |
|---|---|---|---|---|
| start | 1 | 20 | 20 | 0.0 |
| start | 2 | 400 | 400 | 1.0 |
| start | 3 | 8,902 | 8,902 | 22.5 |
| start | 4 | 197,281 | 197,281 | - |
| kiwipete | 1 | 48 | 48 | 0.1 |
| kiwipete | 2 | 2,039 | 2,039 | 5.2 |
| kiwipete | 3 | 97,862 | 97,862 | 238.9 |
| kiwipete | 4 | 4,085,603 | 4,085,603 | - |
| position 3 | 1 | 14 | 14 | 0.0 |
| position 3 | 2 | 191 | 191 | 0.6 |
| position 3 | 3 | 2,812 | 2,812 | 8.1 |
| position 3 | 4 | 43,238 | 43,238 | - |
| position 4 | 1 | 6 | 6 | 0.1 |
| position 4 | 2 | 264 | 264 | 0.8 |
| position 4 | 3 | 9,467 | 9,467 | 25.3 |
| position 4 | 4 | 422,333 | 422,333 | - |
| position 5 | 1 | 44 | 44 | 0.1 |
| position 5 | 2 | 1,486 | 1,486 | 3.7 |
| position 5 | 3 | 62,379 | 62,379 | 170.2 |
| position 5 | 4 | 2,103,487 | 2,103,487 | - |
| position 6 | 1 | 46 | 46 | 0.1 |
| position 6 | 2 | 2,079 | 2,079 | 4.5 |
| position 6 | 3 | 89,890 | 89,890 | 194.1 |
| position 6 | 4 | 3,894,594 | 3,894,594 | - |

*Table 2 — Perft of CalcSim Chess Poly-88 (its P command on the 8080 core) against the published counts; time on the Poly-88 clock (depth 4 runs exceed the 16-bit tick counter and are not timed).*

[![Video 2: poster frame](../calcsim-chess-poly88/media/CHESS8080-2026-game-poster.png)](../calcsim-chess-poly88/media/CHESS8080-2026-game.mp4)

*Video 2 — CalcSim Chess Poly-88 on a 16K Poly-88 plays the whole showdown game as white, to 22.Qxc8# and "CHECKMATE - I WIN!!!!". Time-lapsed: think time x60, typing x4, marked in the picture.*

## Measured: the MicroChess algorithm against the 2026 engine

**Think times.** MicroChess for the Poly-88 takes 40 to 180 seconds a move, at all three levels. The cost is MicroChess' legality test: every reply is itself tested by generating all of its replies. CalcSim Chess Poly-88 uses its time limit (5, 15 or 45 s).

**Test positions.** Ten positions with known answers: seven mates in one, one mate in two, and two material wins (each answer checked by brute force).

| Position | Task | 2026 move | s | 1977 move | s |
|---|---|---|---|---|---|
| back-rank mate | mate in 1 | d1d8 ✓ | 0.5 | d1d8 ✓ | 11.7 |
| mate on f7 | mate in 1 | h5f7 ✓ | 1.9 | h5f7 ✓ | 120.6 |
| rook mate | mate in 1 | h1h8 ✓ | 0.4 | h1h8 ✓ | 3.5 |
| back-rank mate, black | mate in 1 | d8d1 ✓ | 0.4 | d8d1 ✓ | 8.3 |
| smothered mate | mate in 1 | g5f7 ✓ | 1.0 | g5f7 ✓ | 20.4 |
| rook ladder | mate in 2 | a2a7 ✓ | 45.2 | b1b8 ✗ | 6.5 |
| queen and rook | mate in 1 | a2a8 ✓ | 1.0 | b1b8 ✓ | 27.3 |
| rook and king | mate in 1 | a7a8 ✓ | 0.5 | a7a8 ✓ | 4.5 |
| win the queen | material | d2d5 ✓ | 45.1 | d2d5 ✓ | 15.4 |
| knight fork | material | b5d6 ✓ | 29.0 | b5d6 ✓ | 4.8 |

*Table 3 — Test positions: the move each edition chose and its think time on the Poly-88 clock (CalcSim Chess Poly-88 in mode N, MicroChess for the Poly-88 at Normal). Solved: 10 of 10 and 9 of 10.*

**Head-to-head.** Twelve games on the 8080 core at the Poly-88's clock rate, with colours alternating and MicroChess for the Poly-88 always at its Normal level. Both programs are deterministic, so each pairing of colour and level repeats its game; there are six distinct games.

| Game | 2026 level | White | Black | Result | End | 2026 s/move | 1977 s/move |
|---|---|---|---|---|---|---|---|
| 1 | N (45 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | 1-0 | checkmate | 32 | 123 |
| 2 | N (45 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 40 | 55 |
| 3 | N (45 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | 1-0 | checkmate | 32 | 123 |
| 4 | N (45 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 40 | 55 |
| 5 | B (15 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | 1-0 | checkmate | 12 | 112 |
| 6 | B (15 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 12 | 96 |
| 7 | B (15 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | 1-0 | checkmate | 12 | 112 |
| 8 | B (15 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 12 | 96 |
| 9 | S (5 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | ½–½ | threefold repetition | 5 | 141 |
| 10 | S (5 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 4 | 60 |
| 11 | S (5 s) | CalcSim Chess Poly-88 | MicroChess for the Poly-88 | ½–½ | threefold repetition | 5 | 141 |
| 12 | S (5 s) | MicroChess for the Poly-88 | CalcSim Chess Poly-88 | 0-1 | checkmate | 4 | 60 |

*Table 4 — Head-to-head: twelve games, colours alternating; mean think time per move in machine seconds. Result: 10 wins and 2 draws for CalcSim Chess Poly-88.*

The two draws at 5 seconds come from repetition. At that speed the 2026 edition reaches depth 1–2, and it sees repetitions only at the game level, not inside the search.

### The showdown

One game was played on two Poly-88 exhibits, side by side: CalcSim Chess Poly-88 (white, 16K machine, 45 s) against MicroChess for the Poly-88 (black, 32K machine, Normal). Each machine's move was typed into the other.

**1. e4 e5 2. Nf3 Qf6 3. Nc3 Bb4 4. Nd5 Qd6 5. a3 Ba5 6. b4 Bb6 7. Nxb6 axb6 8. Bb2 Nc6 9. d4 exd4 10. b5 Nce7 11. e5 Qd5 12. Qxd4 Qe6 13. O-O-O Qh6+ 14. Kb1 c5 15. bxc6 e.p. Nxc6 16. Qxb6 d5 17. exd6 e.p. Bf5 18. Qxb7 Bxc2+ 19. Kxc2 Qg6+ 20. Bd3 Nd4+ 21. Nxd4 Rc8+ 22. Qxc8# 1–0**

| Move | CalcSim Chess Poly-88 | s | depth | MicroChess for the Poly-88 | s |
|---|---|---|---|---|---|
| 1 | e4 | 1 (book) | - | e5 | 52 |
| 2 | Nf3 | 2 (book) | - | Qf6 | 76 |
| 3 | Nc3 | 46 | 3 | Bb4 | 104 |
| 4 | Nd5 | 24 | 3 | Qd6 | 137 |
| 5 | a3 | 46 | 3 | Ba5 | 118 |
| 6 | b4 | 46 | 2 | Bb6 | 98 |
| 7 | Nxb6 | 47 | 2+ | axb6 | 98 |
| 8 | Bb2 | 32 | 3 | Nc6 | 102 |
| 9 | d4 | 47 | 2 | exd4 | 109 |
| 10 | b5 | 28 | 2 | Nce7 | 124 |
| 11 | e5 | 46 | 3 | Qd5 | 96 |
| 12 | Qxd4 | 45 | 3 | Qe6 | 119 |
| 13 | O-O-O | 46 | 2 | Qh6+ | 128 |
| 14 | Kb1 | 46 | 3 | c5 | 124 |
| 15 | bxc6 | 47 | 3 | Nxc6 | 124 |
| 16 | Qxb6 | 24 | 3 | d5 | 144 |
| 17 | exd6 | 46 | 2 | Bf5 | 157 |
| 18 | Qxb7 | 47 | 2 | Bxc2+ | 184 |
| 19 | Kxc2 | 47 | 3 | Qg6+ | 141 |
| 20 | Bd3 | 47 | 3 | Nd4+ | 180 |
| 21 | Nxd4 | 48 | 3 | Rc8+ | 112 |
| 22 | Qxc8# | 2 | 2 |  |  |

*Table 5 — The showdown move by move: think time in seconds on each machine's clock and the depth CalcSim Chess Poly-88 completed. Totals: CalcSim Chess Poly-88 13.6 min (mean 37 s), MicroChess for the Poly-88 42.1 min (mean 120 s).*

[![Video 3: poster frame](../calcsim-chess-poly88/media/SHOWDOWN-poster.png)](../calcsim-chess-poly88/media/SHOWDOWN.mp4)

*Video 3 — The showdown: CalcSim Chess Poly-88 (left, white) against MicroChess for the Poly-88 (right, black) on two Poly-88 exhibits; each move is typed into the other machine. The real think times are in Table 5. Time-lapsed: think time x120, marked in the picture; the first and the last moves at real speed.*

[![Video 4: poster frame](../calcsim-chess-poly88/media/CHESS8080-game-poster.png)](../calcsim-chess-poly88/media/CHESS8080-game.mp4)

*Video 4 — The same game from MicroChess for the Poly-88's machine: its long thinking, and at the end "CHECKMATE - YOU WIN!!!". Time-lapsed: think time x120, typing x4, marked in the picture.*

## Start it in the emulator

- MicroChess for the Poly-88 (restored 1977 edition) in the public Poly-88 exhibit: <https://exhibit.nullo.de/exhibit/poly88?software=poly88.software.chess8080&do=start>
- CalcSim Chess Poly-88 (enhanced edition) in the public Poly-88 exhibit: <https://exhibit.nullo.de/exhibit/poly88?software=poly88.software.chess8080-2026&do=start>

## Sources

- MicroChess, Peter Jennings, 1976 (Copyright 1976 Peter Jennings benlo.com, MIT License): the algorithm, the tables and the KIM-1 levels, as published in the 6502 source listing "MicroChess (c) 1996-2002 Peter Jennings" (Apple I port by Daryl Rictor, 2002).
- Peter Jennings, "History of Microchess": <https://www.benlo.com/microchess/index.html>; Benlo Park: <https://www.benlo.com/>.
- CHESS51: the 8080 transcription of 02/24/79 on a contributed Poly-88 cassette (tape 999, side A) ("Written by: P. Jennings & T. O'Brien").
- PolyMorphic Systems: Assembler V4 manual (symbol table at 2006H), System 88 User's Manual (front panel), Poly-88 System Volumes I and II.
- Intel 8080 Microcomputer Systems User's Manual (1975).
- Tomasz Michniewski, "Simplified Evaluation Function", chessprogramming wiki (piece-square values).
- Perft reference counts: chessprogramming wiki, "Perft Results".

## The three listings

All three are derivations of MicroChess. The MicroChess history page states: "Derivations from the original code are now open source and subject to the MIT license and should contain the reference Copyright 1976 Peter Jennings benlo.com and the MIT License text." MicroChess for the Poly-88 and CalcSim Chess Poly-88 carry that line and the MIT License text in their header comments; the 2026 additions carry the same licence. CHESS51 is kept byte for byte as found, so its notice sits beside it in [LICENSE](../calcsim-chess-poly88/LICENSE).

- **CHESS51**, the transcription as recovered (byte for byte, CR line ends): [`original/CHESS51.ASM`](../calcsim-chess-poly88/original/CHESS51.ASM).
- **MicroChess for the Poly-88**, the restored 1977 edition: [`chess8080/CHESS8080.ASM`](../calcsim-chess-poly88/chess8080/CHESS8080.ASM), written from CHESS51 by [`tools/mkrestored.py`](../calcsim-chess-poly88/tools/mkrestored.py); every change in [`chess8080/CHANGES.txt`](../calcsim-chess-poly88/chess8080/CHANGES.txt).
- **CalcSim Chess Poly-88**, the enhanced edition: [`chess8080-2026/CHESS8080-2026.ASM`](../calcsim-chess-poly88/chess8080-2026/CHESS8080-2026.ASM), joined from [`chess8080-2026/src/`](../calcsim-chess-poly88/chess8080-2026/src); every routine in [`chess8080-2026/CHANGES.txt`](../calcsim-chess-poly88/chess8080-2026/CHANGES.txt).

How to load, play and rebuild each edition: [`../calcsim-chess-poly88/README.md`](../calcsim-chess-poly88/README.md).

*This article is licensed CC BY 4.0. The program listings it quotes are MIT, as above.*
