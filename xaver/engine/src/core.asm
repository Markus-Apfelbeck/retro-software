;==============================================================================
; core.asm - the Xaver chess engine of CalcSim Chess MSX, top file (2026.5: Xaver III)
;
; What this file is. The engine is a self-contained Z80 program that sits at
; 0100h-3FFFh in the MSX's RAM (16,128 bytes, CHESSENG.BIN on the disk; up to
; 2026.4 0100h-3CFFh, 15,360 bytes) and
; talks to the program around it only through the jump table below. This file
; chooses the feature set, places the code and the tables, and writes the
; binary. It is assembled on its own (sjasmplus 1.21.0):
;
;     cd engine/src && sjasmplus --sym=../build/core.sym core.asm
;
; Lineage. Peter Jennings' MicroChess (KIM-1, 6502, 1976) gave the algorithm:
; a piece list, direction tables and an exchange-counting evaluation. It was
; carried to the Intel 8080 and, in 2026, completed as CalcSim Chess Poly-88 for the
; PolyMorphic Poly-88 (full rules, alpha-beta, iterative deepening,
; quiescence). CalcSim Chess C64 rewrote that engine in 6510 code for the
; Commodore 64 and grew a modern search, one feature at a time, each kept only
; after a self-play test; its releases are LEO I to LEO V. This engine began on
; 10 December 2026 as a native Z80 port of CalcSim Chess Poly-88 and took CalcSim Chess C64's
; features over one by one. Its line is called Xaver: ENG_INIT's name string
; reads "Xaver III" in release 2026.5, "Xaver II" in 2026.4, "Xaver 1" in 2026.2
; and 2026.3; the 2026.1 disk named the same line "CHESSMSX-2026 LEO IV+".
;
; The rule that shaped the code: node identity. A feature was kept only when
; this engine searched exactly the same trees as the 6510 engine with the same
; feature set: the same move, score and node count on every test position, on
; the Z80 and on the R800, in a cycle-counting harness that runs the 6510 core
; as a black-box reference. The 6510 engine's self-play results therefore hold
; here by construction, and several defects were found on both sides because
; two independent codings disagreed (see tt.asm and search.asm).
;
; Xaver II (2026.4, the default option set XV 2) is Xaver 1 with five options
; and one layout. Each change set was kept only after a sequential test
; (PSTV 2 + FPPK + PEND 3 as one package; FPPC inside the 10 s package) against
; Xaver 1's search on a 128 KB MSX2 model (Z80, 3.58 MHz) in the project's
; cycle-counting harness; FCOLD is node-identical by gate:
;   PSTV 2    the king-side pawn shield in t11's middle-game pawn table (a pawn
;             on g3 -12, on g4, g5, h4 or h5 -20 centipawns); data only
;   FPPK      for each passed pawn in the end game, the distances of both kings
;             to its stop square (ppk.asm, run from 4E20h)
;   PEND 3    pawn endings: each pawn more earns 64 centipawns, and a passer
;             the defending king cannot catch (the rule of the square, the side
;             to move counted) 512
;   FPPC      FPPK's passers and pawn part kept between evaluations, so that a
;             change of king squares or side to move costs only the king terms
;             (the same values, fewer cycles)
;   FTHR      a quiet move that threatens a winning capture is not reduced by
;             LMR (THRT, search.asm)
; and the layout FCOLD, which moves code that runs only between moves to
; 4C00h-4DFFh (cold.asm) so that FTHR fits below 3000h. The evaluation options
; together measured +50.5 Elo [+26.2, +75.3] at 2,048 nodes a move (478 games)
; and +27.6 [+10.5, +44.8] at 10 s a move of Z80 time (1,110 games), FTHR +29.0
; [+11.3, +46.8] at 2,048 nodes (1,106 games) and +27.6 [+10.4, +44.9] at 10 s
; (1,200 games); each in self-play against Xaver 1's search, 95 % intervals.
; Xaver II as a whole against Xaver 1: +64.5 [+36.3, +93.6] at 2,048 nodes (452
; games), +30.0 [+16.9, +43.1] at 10 s of Z80 time (2,000 games), +37.5 [+9.0,
; +66.5] at 10 s of R800 time on the turbo R (400 games). It costs 5-7 % more
; time a node than Xaver 1 on both processors (Z80 18,905 against 17,882 T, R800
; 6,304 against 5,922 cycles, in the 10 s games); its search trees differ by design,
; so Xaver II is checked Z80 against R800 node for node, and Xaver 1 stays the
; reference: -DXV=1 assembles it byte for byte (engine/SIGNATURES, build.sh).
; Options built and gated but not adopted stay off: FLMP (late-move pruning),
; FQTT (the table in the quiescence), FSEEO (losing captures after the quiet
; moves; not with FPPK, whose code occupies its buffer's place).
;
; Xaver III (2026.5, the default option set XV 3) is Xaver II with the speed
; options below (FSPEED) and the layout FOVL (ovl.asm): the same trees as Xaver
; II on all 1,036 test positions (see the speed options below), a fifth to a
; quarter less time a node on game positions (Z80 -24.3 %, R800 -21.8 %), 914
; bytes free below 3000h instead of 370. At 10 s a move in self-play against
; Xaver II: +60.2 Elo [+47.7, +72.8] on the MSX2's Z80 (128 KB, 2,000 games;
; 14,568 against 18,927 T a node in those games, depth 4.02 against 3.71),
; +64.0 [+40.6, +88.1] on the turbo R's R800 (256 KB, 598 games; 5,132 against
; 6,386 cycles a node over all 600 games, the void pair included); and
; against Xaver 1 on the Z80 +140.6 [+121.3, +160.8] (1,000 games); 95 %
; intervals.
;
; Speed options (FSPEED, December 2026; on in XV 3, off in XV 1 and XV 2). Each one
; searches exactly Xaver II's trees: per position the same move, score, depth,
; node count and tree fingerprint (at every SEARCH entry the ply, the depth, the
; window and the move, and at full-width nodes the key) on the 36 go positions
; and on 1,000 positions from games, 2,048 nodes each, on the Z80 and the R800,
; and the same nodes per position at depth 5 (go) and 6 (mates). Together they
; take 24.3 % off the Z80's T-states a node on the game positions and 11.6 % on
; the go positions (R800: 21.8 % and 9.4 %); in games at 2,048 nodes a move
; 23.2 % (Z80) and 20.3 % (R800). At 10 s a move of MSX2 Z80 time, in
; self-play against Xaver II, the options without FEVI, FGCJ, FTHV, FEVF and
; SEESL's vector test scored +47.2 Elo [+27.3, +67.3] (800 games, 95 %):
;   FPPX  the kept passed-pawn term survives captures of and by pieces
;   FPPF  its recompute: one scan, per-file masks of the highest advance
;   FPPL  that scan visits only the slots CALCSC found pawns in
;   FPPS  its side-to-move key counts only at PHASE 0, where PKSQ reads it
;   FKEV  the kings' table values live in the value pages, not in EVAL
;   FEVI  EVAL's clock test and Black's negation inline
;   FMK1  at DEPTH 1 a move that leaves HMC below 3 is made without the key
;   FGCU  GENC's slot loop unrolled, FGCJ its handlers as a JP table; FSEU
;         SEE's attacker walk unrolled (SEESL tests the vector first)
;   F88   the attack tests read the board's off-board sentinel
;   FATK  ATTKD skips the steps and rays of piece kinds the side lacks
;   FTHV  THRT stores the victim only for a piece the mover's kind reaches
;   FEVF  in check, a move that cannot end the check is skipped before MAKE
;
; Speed options of Xaver III.1 (December 2026; FSPD2, off in XV 1-3). Each one
; searches exactly Xaver III's trees, by the same oracle (36 go and 1,000 game
; positions, 2,048 nodes each, Z80 and R800, and Z80 = R800), and the same
; nodes per position at depth 5 (go) and 6 (mates). FSPD2 turns on three:
;   FAKK  ATTKD's king test: one look-up of the vector to the attacking
;         king's square in ATK instead of its eight steps
;   FSEG  SEE's next attacker found from the target outward (the pawns' two
;         squares, the knights' steps, the first piece on each line, the
;         king), the slot walk's choice kept (least value, then lowest slot)
;   FCKD  CHKQ judges a pawn's double step and a promotion itself instead of
;         asking CHKME
; Together on the game positions Z80 -2.30 %, R800 -2.70 % of the time a node
; (go positions -3.80 % and -4.32 %), for 99 bytes. Built, gated and measured,
; off by default:
;   FPBB  the passed-pawn term's recompute from the pawns' placement kept as
;         rank masks by MAKE and UNMAKE in the end game (Z80 -0.94 %, R800
;         -0.90 % on the game positions; 515 bytes)
;   FTHG  THRT from the mover's side for a pawn, knight or king (-0.29 %)
;   FPKU  PICK's scan two entries a round (-0.09 %)
;   FSEA  FSEU's walk with absolute slot addresses (-0.35 %; FSEG replaces it)
; and these search options of the same work, which change the trees, each
; tested at equal time (10 s a move, Z80) in self-play against Xaver III:
; FSEEO with DEFC at 72A0h (combines with FPPK and FPPL), +19.6 Elo
; [+5.8, +33.5] over 1,470 games (accepted by its test); FCXS (see2.asm
; CXSAFE), -4.1 [-15.0, +6.7] over 1,510 games (no gain shown; not adopted).
;
;
; Xaver III.1 (2026.6, the default option set XV 4) is Xaver III with four
; changes, each kept after its own test in self-play against Xaver III on a
; 128 KB MSX2 model (Z80, 3.58 MHz) in the project's cycle-counting harness,
; 95 % intervals:
;   FSPD2  the speed options above: the same trees, Z80 -2.30 % and R800
;          -2.70 % of the time a node on game positions
;   FSEEO  a losing capture of a full-width node after the quiet moves:
;          +19.6 Elo [+5.8, +33.5] at 10 s a move (1,470 games)
;   FAVD   the root's avoid list (avoid.asm, data/avoid.txt): a move that was
;          the first error of two or more lost games is not played again in
;          that position. No loss shown at 10 s a move, +0.6 [-2.3, +3.5]
;          (1,726 games, from openings that never reach a listed position)
;   FKPS   below an end-game root of PHASE 4 or less, the K+P v K bitbase
;          scores every K+P v K node of the search, not only such a root:
;          at 10 s a move from end-game starts its sequential test stopped
;          at +7.7 [+2.0, +13.4] (904 games); all 3,998 games of that run
;          gave +4.3 [+1.8, +6.9]
; With all four, 225 bytes of the window stay free below 3000h. Xaver III.1
; against Xaver III at 10 s a move (self-play, fixed samples on unplayed
; opening lines): +18.1 [+5.7, +30.5] on the MSX2's Z80 (128 KB, 2,000 games;
; 14,712 against 14,623 T a node in those games, depth 4.04 against 4.02) and
; +6.9 [-15.5, +29.4] on the turbo R's R800 (256 KB, 600 games; 5,209 against
; 5,147 cycles a node, depth 6.06 both): no gain shown on the R800.
;
; The 2026.2 feature set, Xaver 1 (XV 1): CalcSim Chess C64's "LEO IV+"
; with LEO V's null-move pruning:
;   search   negamax alpha-beta with iterative deepening, a root aspiration
;            window, check extension, null-move pruning (null2), reverse
;            futility, futility pruning, late-move reductions, staged move
;            generation, quiescence with delta and SEE pruning and evasions,
;            killers, history, a two-slot transposition table, repetition
;            draws on the 32-bit game keys;
;   eval     tapered piece-square tables (CalcSim Chess C64's Texel-tuned set t11),
;            passed pawns, mop-up, 50-move pressure, a K+P v K bitbase;
;   book     CalcSim Chess C64's opening book.
; Measured cost on the depth-4 gate set (36 positions, 88,541 nodes, 12 Dec
; 2026): 14,765 T-states per node on the MSX's Z80 at 3.58 MHz with its M1
; wait state, 5,185 cycles per node on the R800 at 7.16 MHz with the turbo R's
; DRAM waits: 242 and 1,381 nodes per second. The speed work of 2026.2 (MAKE
; with the move in IX/IY, SEE's inline attack test, the quiet stage's own
; generator GENQ, the build-once tables moved out of the program area) took
; 11.5 % off the Z80's time per node and 14.8 % off the R800's, every step
; searching the same trees.
;
; Why one source serves both processors. The R800 executes the Z80 instruction
; set (including the undocumented IXH/IXL/IYH/IYL forms that GENC and SEE use)
; with shorter timings. Nothing in the engine tests the processor; the R800's
; MULUB/MULUW were assessed and not needed, because the evaluation is
; table-driven.
;
; Memory map (all addresses in the engine's own 32 KB, 0100h-7FFFh):
;   0100h-0129h   the API jump table (fixed; new entries only at the end)
;                 (the file: 0100h-3CFFh, with FOVL 0100h-3FFFh)
;   012Ah-CODEEND the code and its aligned tables (limit ZB2, 3000h)
;   3000h-3FFFh   ZB2: Zobrist key bytes 2-3 and the tapered end-game values,
;                 written at ENG_INIT; its piece-free pages carry SEE's code
;                 and the piece-square source tables in the file
;   4000h-7FFFh   the position, the move stack, the value pages and the
;                 engine's 1 KB stack (vars.asm)
;   8000h-BFFFh   mapper segments paged in only inside an engine call: the
;                 transposition table, the bitbase and the book
; With FOVL (ovl.asm) code also runs from 3400h-34FFh, 3C00h-3CFFh and
; 5280h-53FFh, never from a mapper segment: the engine must run on machines
; that give it none.
;
; Build flags. Each feature can be switched off with -DNAME=0 on the
; command line; the names are CalcSim Chess C64's, so a flag here means the same
; code there. The defaults are the 2026.6 release (XV 4). Earlier feature sets stay
; buildable for the reference tests, for example LEO III (the default of
; 11 Dec 2026): -DTTBNDFIX=0 -DTTFW=0 -DTTBUMP=0 -DFSEE=0 -DEPK1=4 -DEPK2=2.
;   FQS       quiescence pruning: delta margin and defended victims
;   FSTG      staged generation: captures first, quiet moves only when owed
;   FRFP      reverse futility at depth 1-3, margin 100 a ply
;   FLMR      late-move reductions from a logarithmic table
;   FTT       the transposition table
;   TTBNDFIX  the node-end table store with its intended bound (see tt.asm)
;   TTFW      2: bounds cut at any window, exact entries at a null window
;   TTBUMP    a replaced depth-preferred entry moves to the second slot
;   FSEE      static exchange evaluation decides quiescence pruning
;   TUNED     11: the tapered set t11; 4: the Texel set t4; 0: Michniewski's
;             simplified tables [1]
;   FTP       the tapered evaluation (requires TUNED 11 and FMU)
;   FMU       mop-up in pawnless endings (also keeps the piece counts, FPC);
;             weights EPK1 and EPK2 (16 and 8 in 2026.1)
;   FPP       passed pawns in the end game
;   FHM       50-move progress pressure; the FEN's half-move clock is read
;   FQSC      evasions at the first quiescence ply when in check
;   FHIST     the history heuristic
;   FGENQ     the quiet stage by its own generator GENQ (default where FHIST
;             and FSTG are on; 2026.2)
;   FNULL     null-move pruning, CalcSim Chess C64 LEO V's null2 (2026.2; -DFNULL=0
;             gives 2026.1's LEO IV+ search)
;   FSOFT     the soft stop between iterations, asked for by ENG_THINK's flag
;             bit 2 (2026.2; the program does not ask for it yet)
;   FASP      the root aspiration window (ASPD 3, ASPW 50)
;   TUSE      no "half the time used" stop between iterations
;   FKPK      the K+P v K bitbase (MSX only; active once the program loads it)
;   FBOOK     the opening book (active once the program loads it)
;   XV        the release's option set: 4 Xaver III.1 (default), 3 Xaver III,
;             2 Xaver II, 1 Xaver 1
;   PSTV, FPPK, PEND, FPPC, FTHR, FCOLD   Xaver II's options (above)
;   FSPEED    the speed options (above; FPPX ... FEVF one by one)
;   FSPD2     Xaver III.1's speed options FAKK, FSEG, FCKD (above); FPBB,
;             FTHG, FPKU, FSEA built, not in the set
;   FCXS      the check extension only for a check not lost by exchange, or
;             a discovered one (see2.asm CXSAFE); no gain shown at equal time
;   FSEEO     a losing capture of a full-width node after the quiet moves;
;             a gain at equal time (above); in Xaver III.1
;   FLMP (LMPD, LMPA), FQTT               built and gated, not adopted
;   FAVD      the root's avoid list (avoid.asm): moves that were the first
;             error of two or more lost games, taken out of the root moves in
;             exactly those positions (the data: data/avoid.txt); in
;             Xaver III.1
;   FKPS      the K+P v K bitbase at every K+P v K node below a small
;             end-game root (kpk.asm KPKEV, KPSPH); in Xaver III.1
;   FOVL      the overlay layout (ovl.asm): the book's walker and the K+P v K
;             probe in the PST source pages 3400h and 3C00h, the PV walk and
;             the game state above the search's undo records (5280h-53FFh);
;             the file then ends at 3FFFh. Node-identical, the same Z80 time
;             a node; 1,170 bytes of the window free instead of 370
;
;   Xaver IV (XV 5, in test; every option by itself at its definition):
;   FF50, FDEAD, FMVG   corrections: the fifty-move rule in the search, dead
;             material, the move stack's guard (calcsim #4519 to #4521)
;   FSTK, FUST          the 128K's stack in uncontended memory, and the
;             search's undo record on it
;   FVD8, FTHS, FPKX, FGCX, FPPY, FPST    speed options, node-identical:
;             13.4 % fewer T-states a node than Xaver III.1 on the 128K
;             (250 positions from games, 2,048 nodes each)
;   FOVS, FGAP          code moved out of the window, node-identical
;   FKPK, FKPS, FBOOK   0 on the Spectrums, whose programs load neither the
;             bitbase nor the book: their pages are free for other code
;   FSFD, FQCK          built and not played: no game speaks for them
;
; Copyright 1976 Peter Jennings, benlo.com (MicroChess); this engine
; Copyright 2026 Markus Apfelbeck. MIT License (LICENSE).
;
; [1] T. Michniewski, "Simplified Evaluation Function", Chess Programming
;     Wiki, https://www.chessprogramming.org/Simplified_Evaluation_Function
;==============================================================================

        IFNDEF XV
        DEFINE XV 4                     ; the release's option set: 4 = Xaver III.1 (2026.6), 3 = Xaver III (2026.5),
        ENDIF                           ; 2 = Xaver II (2026.4), 1 = Xaver 1 (2026.2-2026.3), each byte for byte; a -D
                                        ; of a single option below still overrides it
        IF (XV != 1) && (XV != 2) && (XV != 3) && (XV != 4) && (XV != 5)
        DISPLAY "XV: 1 (Xaver 1), 2 (Xaver II), 3 (Xaver III), 4 (Xaver III.1) or 5 (Xaver IV, in work)"
        ASSERT  0
        ENDIF
; FUN0: the undo records begin at UNDO itself, so that the 40th stays below OVLU (vars.asm UNDO0; not with FUST, whose
; records lie elsewhere). 0: as released.
        IFNDEF FUN0
        DEFINE FUN0 0
        ENDIF
; MACH, the machine, is asked from here on (its values: below, at FPOLL)
        IFNDEF MACH
        DEFINE MACH 0
        ENDIF
; CPC: 1 with MACH 2: the Amstrad CPC 6128. The 128K's engine with other addresses (CB, RB, WIN) and another port for the banks (macros.asm SEGOUT)
        IFNDEF CPC
        DEFINE CPC 0
        ENDIF
; FRING: the game's keys in a ring of 128 positions, 512 bytes instead of 2,048 (ZGK, vars.asm). Both readers look back no
; further than the last capture or pawn move, and a game is drawn 100 half-moves after it. 0: as released.
        IFNDEF FRING
        DEFINE FRING 0
        ENDIF
        IF FRING && (MACH != 1)
        DISPLAY "FRING is written for the ZX Spectrum 48K"
        ASSERT  0
        ENDIF
; FKEY1: one table of random bytes for the pieces' keys, 768 bytes, instead of four bytes a piece and square in 24 halves of a
; page (3,072 bytes). A key is the four bytes from a square's place on; the keys of neighbours overlap, shifted by a byte, so each
; byte of a sum of keys still adds up different places. The keys differ from the other builds', and with them the table's places.
; 0: as released.
        IFNDEF FKEY1
        DEFINE FKEY1 0
        ENDIF
; FNET: the network's engine (ZX Spectrum 128K and 48K; MSX with 128 KB and more). The network gives every value but the dead draws, so the engine's own
; evaluation is not built, except the mop-up: no SCORE and SCORE2 in MAKE and in the undo record, no passed pawns, no
; table sets for the root, no quiet move settled from the scores (FPMK). The record holds MAKE's from, to, flag and mover in their place: the
; network reads there which men changed. EVAL has the network's value for White in DE at EVNET (netev.asm; the harness
; puts it there until the build with the network). FNET 0 is the engine as before, byte for byte.
        IFNDEF FNET
        DEFINE FNET 0
        ENDIF
        IFNDEF NSUM
        DEFINE NSUM 32                  ; the network's sums a side, 32 or 16 (MACH 2: xnetzx.asm)
        ENDIF
        IFNDEF NCACH
        DEFINE NCACH 0                  ; 1: the network's values kept by position in RAM bank NVBANK (ncache.asm; MACH 2)
        ENDIF
        IFNDEF FNCPR
        DEFINE FNCPR 0                  ; 1: a promotion's value key by its three terms, not from the board (ncache.asm NCODD)
        ENDIF
        IFNDEF FFSK
        DEFINE FFSK 0                   ; 1: a futile quiet move ends the list when only such moves are left (FUTSK)
        ENDIF
        IFNDEF FROW
        DEFINE FROW 0                   ; 1: the rows of the last ply are found without IX (xnetzz.asm NXWHERF)
        ENDIF
        IFNDEF FNCPL
        DEFINE FNCPL 0                  ; 1: a value's key that must be made from the board goes by the 32 men's slots, not by its squares
        ENDIF
        IFNDEF NVBANK
        DEFINE NVBANK 7                 ; 4: a bank that never waits for the screen; the table, read far less, is in 7 then
        ENDIF
        IFNDEF FLATE
        DEFINE FLATE 0                  ; 1: late quiet moves near the horizon are dropped (ask.asm LATEQ)
        ENDIF
        IFNDEF NZONES
        DEFINE NZONES 1                 ; 2: mirrored views with two sets of rows each, in three RAM banks (xnetzz.asm; MACH 2)
        ENDIF
; N48: the network's engine on the ZX Spectrum 48K (xnet48.asm): 8 sums, the men's worth counted apart, the rows where the value tables and
; their keys were. The code that builds the tables at the start travels in the place of the move stack (N48B, init1.asm).
        IF (FNET = 2) && (MACH = 1)
        DEFINE N48 1
        INCLUDE "n48par.inc"            ; from the network: the scale, the products, the men's worth (netfile48.py)
        ELSE
        DEFINE N48 0
        IF NZONES = 2
        INCLUDE "znpar.inc"             ; from the network: the scale, the products, the men's worth (netzones.py)
        ENDIF
        ENDIF
NMAT    EQU     N48 || (NZONES = 2)     ; the men's worth is counted apart from the network (MATV)
        IF FNET
        IF MACH = 2
        DEFINE FUST 0
        DEFINE FOVM 1
        DEFINE FNOV 1
        ENDIF
        DEFINE FPP 0
        DEFINE PEND 0
        DEFINE FPPK 0
        DEFINE FPPX 0
        DEFINE FPPC 0
        DEFINE FPPS 0
        DEFINE FPPF 0
        DEFINE FPPL 0
        DEFINE FPPY 0
        DEFINE FPST 0
        DEFINE FRTB 0
        DEFINE FPMK 0
        DEFINE FQDC 1
        DEFINE FSEEF 1
        DEFINE FGCX 1
        DEFINE FCH0 1
        ENDIF
; FNOV: the 128K's network engine: without the value tables there is room for code in RAM bank 0 (ovl.asm), which makes the window's for the
; network's routine.
        IFNDEF FNOV
        DEFINE FNOV 0
        ENDIF
        IFNDEF FQS
        DEFINE FQS 1                    ; delta and defended-victim pruning in the quiescence (10 Dec 2026)
        ENDIF
        IFNDEF FSTG
        DEFINE FSTG 1                   ; staged generation: captures first, quiet moves only when owed
        ENDIF
        IFNDEF FRFP
        DEFINE FRFP 1                   ; reverse futility, DEPTH 1-3, margin 100 a ply
        ENDIF
        IFNDEF FTT
        DEFINE FTT 1                    ; the transposition table (CalcSim Chess C64's two-slot buckets, widened into the mapper)
        ENDIF
        IFNDEF TTBNDFIX
        DEFINE TTBNDFIX 1               ; 0 = LEO I-III's node-end bound defect, kept for reference (tt.asm)
        ENDIF
        IFNDEF TTFW
        DEFINE TTFW 2                   ; LEO IV: bounds cut off at any window, exact entries only at a null window
        ENDIF
        IFNDEF TTBUMP
        DEFINE TTBUMP 1                 ; LEO IV: a replaced slot-0 entry (same age, not deeper) moves to slot 1 first
        ENDIF
        IF (TTFW || TTBUMP) && !TTBNDFIX
        DISPLAY "the LEO IV TT schemes need TTBNDFIX=1 (right bounds), as the 6510"
        ASSERT  0
        ENDIF
        IF (TTFW != 0) && (TTFW != 2)
        DISPLAY "TTFW: 0 or 2 (the 6510's TTFW 1 is not ported)"
        ASSERT  0
        ENDIF
        IFNDEF FSEE
        DEFINE FSEE 1                   ; LEO V's first feature: the exchange decides QSPRN's rule 2 (see.asm)
        ENDIF
        IFNDEF FSOFT
        DEFINE FSOFT 1                  ; the soft stop between iterations (96 bytes, no cost a node) (CalcSim Chess C64 LEO V FAVG's THAVG), asked for by ENG_THINK flag bit 2
        ENDIF
        IFNDEF FNULL
        DEFINE FNULL 1                  ; (2026.2) CalcSim Chess C64 LEO V's null2 (NULLD 2, NULLNW 0; on the 6510 +12.9 Elo [+4.7, +21.2] in 4,944 games; adopted); -DFNULL=0 = 2026.1's LEO IV+
        ENDIF
        IF FSEE && !FQS
        DISPLAY "FSEE needs FQS"
        ASSERT  0
        ENDIF
        IFNDEF TUNED
        DEFINE TUNED 11                  ; the piece-square set: 11 = CalcSim Chess C64's tapered t11, 4 = Texel t4, 0 = Michniewski
        ENDIF
; The ZX Spectrum programs load neither the bitbase nor the book (no call of ENG_DATA), so from Xaver IV on their engines
; leave out the code that would wait for them: 481 bytes on the 128K, and EVAL's test of KPKON.
        IFDEF MACH                      ; (no MACH given: the MSX)
        IF MACH && (XV > 4)
        IFNDEF FKPK
        DEFINE FKPK 0
        ENDIF
        IFNDEF FKPS
        DEFINE FKPS 0
        ENDIF
        IFNDEF FBOOK
        DEFINE FBOOK 0
        ENDIF
        ENDIF
        ENDIF
        IFNDEF FKPK
        DEFINE FKPK 1                   ; MSX only: the K+P v K bitbase in two mapper segments, used once loaded
        ENDIF
        IFNDEF FASP
        DEFINE FASP 1                   ; the root aspiration window, as in LEO III
        ENDIF
        IFNDEF ASPD
        DEFINE ASPD 3                   ; FASP: from this iteration depth
        ENDIF
        IFNDEF ASPW
        DEFINE ASPW 50                  ; FASP: the half width
        ENDIF
        IFNDEF FMU
        DEFINE FMU 1                    ; the mop-up in pawnless endings (no K+B+N v K term, as in CalcSim Chess C64)
        ENDIF
        IFNDEF FTP
        DEFINE FTP 1                    ; the tapered evaluation: two table sets blended by the game phase
        ENDIF
        IFNDEF TUSE
        DEFINE TUSE 1                   ; no "half the time used" stop between iterations
        ENDIF
        IFNDEF FHM
        DEFINE FHM 1                    ; 50-move progress pressure (threshold 150, 2 a half-move)
        ENDIF
        IFNDEF FHIST
        DEFINE FHIST 1                  ; the history heuristic (depth squared at a quiet cut-off)
        ENDIF
        IFNDEF FQSC
        DEFINE FQSC 1                   ; CalcSim Chess C64's QSCMODE 2: evasions at the first quiescence ply
        ENDIF
        IFNDEF FPP
        DEFINE FPP 1                    ; passed pawns in the end game (end-game half only, as LEO III)
        ENDIF
; Evaluation options of Xaver II (on with XV 2; with XV 1 off, which is Xaver 1):
        IFNDEF PSTV
        IF XV >= 2
        DEFINE PSTV 2                   ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE PSTV 0                   ; 2: t11 with CalcSim Chess C64's king-side pawn deltas "ks" in the middle-game
        ENDIF
        ENDIF                           ; pawn table (pawns on g3 -12, g4 g5 h4 h5 -20: a shield not pushed); data only
        IF PSTV && !(PSTV = 2 && TUNED = 11)
        DISPLAY "PSTV 2 (ks) is a variant of TUNED 11's set"
        ASSERT  0
        ENDIF
        IFNDEF FPPK
        IF XV >= 2
        DEFINE FPPK 1                   ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE FPPK 0                   ; 1: the kings' distances to each passer's stop square, end game ("pk23")
        ENDIF
        ENDIF
PKOFS   EQU 3
        IF FPPK && !FPP
        DISPLAY "FPPK is a term of FPP's passed pawns"
        ASSERT  0
        ENDIF
        IFNDEF PEND
        IF XV >= 2
        DEFINE PEND 3                   ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE PEND 0                   ; pawn endings (PHASE 0): bit 0, each pawn more earns 2^PESS cp; bit 1, a passer
        ENDIF
        ENDIF                           ; the defending king cannot catch (the rule of the square, side to move
PESS    EQU 6                           ; counted) earns PEQH x 256 cp
PEQH    EQU 2
        IF PEND && !(FPPK && FTP)
        DISPLAY "PEND is written for FPPK (PKONE, KDIST, the kept term's king key) and FTP (PHASE kept by MAKE)"
        ASSERT  0
        ENDIF
        IFNDEF FPPC
        IF XV >= 2
        DEFINE FPPC 1                   ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE FPPC 0                   ; 1: PPEV keeps the passers and the pawn part, so other kings or another side
        ENDIF
        ENDIF                           ; to move cost PKONE over the passers only (the same values, fewer cycles)
        IF FPPC && !FPPK
        DISPLAY "FPPC is a cache of FPPK's term"
        ASSERT  0
        ENDIF
; Speed options (Xaver III work, 18 Dec 2026): each searches the same trees as the build without it (the
; node-identity oracle: move, score, node count and a tree fingerprint on the 36 go positions and on 1,000 game
; positions, Z80 and R800); default off, so XV 1 and XV 2 stay byte for byte. -DFSPEED=1 turns all of them on.
        IFNDEF FSPEED
        IF XV >= 3
        DEFINE FSPEED 1                 ; Xaver III and III.1 (XV 3, 4)
        ELSE
        DEFINE FSPEED 0
        ENDIF
        ENDIF
        IFNDEF FPPX
        DEFINE FPPX FSPEED              ; 1: the kept passed-pawn term (PPOK) survives a capture that moves and takes
        ENDIF                           ; no pawn and leaves PHASE above 0 (makemove.asm MKCORE, UNMAKE)
        IF FPPX && !(FPP && FTP)
        DISPLAY "FPPX keeps FPP's term and reads FTP's PHASE"
        ASSERT  0
        ENDIF
        IFNDEF FPPF
        DEFINE FPPF FSPEED              ; 1: PPEV's recompute scans the slots once and tests the pawns alone, on rank
        ENDIF                           ; masks by file (makemove.asm PPEV)
        IFNDEF FPPS
        DEFINE FPPS FSPEED              ; 1: the kept passed-pawn term's side-to-move key counts only at PHASE 0
        ENDIF
        IF FPPS && !(FPPK && (PEND & 2) && FTP)
        DISPLAY "FPPS is a key rule of PEND's rule of the square (FPPK, FTP's PHASE)"
        ASSERT  0
        ENDIF
        IFNDEF FGCU
        DEFINE FGCU FSPEED              ; 1: GENC's slot loop unrolled (genc.asm)
        ENDIF
        IFNDEF F88
        DEFINE F88 FSPEED               ; 1: the attack tests read BRD's off-board sentinel 80h instead of testing
        ENDIF                           ; AND 88h (AKT, ATTKD's pawns, RAYO, RAYD, CHKQ, ILLEG; movegen.asm)
        IFNDEF FSEU
        DEFINE FSEU FSPEED              ; 1: SEELVA's slot walk unrolled (see2.asm, SEESL in genc.asm's gap)
        ENDIF
        IF FSEU && !FSEE
        DISPLAY "FSEU is SEE's"
        ASSERT  0
        ENDIF
        IFNDEF FKEV
        DEFINE FKEV FSPEED              ; 1: the kings' table values live in the value pages (SCORE, SCORE2), not in EVAL
        ENDIF
        IF FKEV && !FTP
        DISPLAY "FKEV is written for FTP's two sets"
        ASSERT  0
        ENDIF
        IFNDEF FPPL
        DEFINE FPPL FSPEED              ; 1: PPEV's slot scan visits only the slots CALCSC found pawns in (PWSL)
        ENDIF
        IF FPPL && !FPPF
        DISPLAY "FPPL is a form of FPPF's scan"
        ASSERT  0
        ENDIF
        IFNDEF FEVF
        DEFINE FEVF FSPEED              ; 1: in check, a move that cannot end the check is skipped before MAKE (EVF)
        ENDIF
        IFNDEF FTHV
        DEFINE FTHV FSPEED              ; 1: THRT stores the victim's square only for a piece the mover's kind reaches
        ENDIF
        IFNDEF FEVI
        DEFINE FEVI FSPEED              ; 1: EVAL calls HMEV only at HMC > 0 and negates for Black inline
        ENDIF
        IFNDEF FGCJ
        DEFINE FGCJ FSPEED              ; 1: GENC's handler table as JP instructions (with FGCU)
        ENDIF
        IF FGCJ && !FGCU
        DISPLAY "FGCJ is a form of FGCU's dispatch"
        ASSERT  0
        ENDIF
        IFNDEF FATK
        DEFINE FATK FSPEED              ; 1: ATTKD skips the knight steps and the rays of piece kinds the colour lacks (EPCN)
        ENDIF
        IF FATK && !FMU
        DISPLAY "FATK reads the piece counts (FPC, built with FMU)"
        ASSERT  0
        ENDIF
        IFNDEF FMK1
        DEFINE FMK1 FSPEED              ; 1: at DEPTH 1 a move that leaves HMC < 3 is made without the key (MAKE1)
        ENDIF
        IF FPPF && !FPPC
        DISPLAY "FPPF lists the passers for FPPC (PPADD)"
        ASSERT  0
        ENDIF
; Speed options of Xaver III.1 (19 Dec 2026): node-identical by the same oracle; default off. -DFSPD2=1 turns
; on FAKK, FSEG and FCKD; FPBB, FTHG, FPKU and FSEA have their own switches.
        IFNDEF FSPD2
        IF XV >= 4
        DEFINE FSPD2 1                  ; Xaver III.1 (XV 4)
        ELSE
        DEFINE FSPD2 0
        ENDIF
        ENDIF
        IFNDEF FAKK
        DEFINE FAKK FSPD2                  ; 1: ATTKD's king test by one ATK look-up of the vector to the king's square
        ENDIF                           ; (movegen.asm) instead of the eight steps
        IFNDEF FSEA
        DEFINE FSEA 0                      ; 1: FSEU's slot walk with absolute addresses, one copy per side (see2.asm)
        ENDIF
        IF FSEA && !FSEU
        DISPLAY "FSEA is a form of FSEU's walk"
        ASSERT  0
        ENDIF
        IFNDEF FTHG
        DEFINE FTHG 0                   ; 1: THRT generates the mover's attacked squares instead of walking the enemy slots
        ENDIF
        IFNDEF FSEG
        DEFINE FSEG FSPD2               ; 1: SEELVA finds the attackers from the target outward (see2.asm)
        ENDIF
        IF FSEG && !(FSEE && FMU)
        DISPLAY "FSEG is SEE's and reads the piece counts (FPC, built with FMU)"
        ASSERT  0
        ENDIF
        IF FSEA && FSEG
        DISPLAY "FSEA is a form of the slot walk that FSEG replaces: one or the other"
        ASSERT  0
        ENDIF
        IFNDEF FCKD
        DEFINE FCKD FSPD2               ; 1: CHKQ judges double steps and promotions itself (movegen.asm)
        ENDIF
        IFNDEF FPKU
        DEFINE FPKU 0                   ; 1: PICK's scan two entries a round (search.asm)
        ENDIF
        IFNDEF FPBB
        DEFINE FPBB 0                      ; 1: PPEV's pawn part from the pawns' placement PBB, kept by MAKE/UNMAKE in the end
        ENDIF                           ; game, by rank masks instead of the slot scan (makemove.asm PBPASS)
        IF FPBB && !(FPPX && FPPF && FPPL && FPPC && (PEND & 1) && FTP)
        DISPLAY "FPBB computes FPPF/FPPC's pawn part (PEND's PENDA added after) and keeps PBB in FPPX's MAKE paths"
        ASSERT  0
        ENDIF
        IF FMU                          ; FPC: the piece counts by code, EPCN, kept by MAKE/UNMAKE (as the
        DEFINE FPC 1                    ; 6510's FPC: FMU or another feature that reads them)
        ELSE
        DEFINE FPC 0
        ENDIF
        IFNDEF FBOOK
        DEFINE FBOOK 1                  ; CalcSim Chess C64's opening book in a mapper segment, used once loaded
        ENDIF
        IFNDEF FLMR
        DEFINE FLMR 1                   ; late-move reductions by the logarithmic table from DEPTH 2
        ENDIF
        IFNDEF FGENQ
        IF FHIST && FSTG
        DEFINE FGENQ 1                  ; the quiet stage by GENQ (genq.asm)
        ELSE
        DEFINE FGENQ 0
        ENDIF
        ENDIF
        IF FQSC && !(FQS && FSTG && FLMR)
        DISPLAY "FQSC needs FQS, FSTG (as the 6510) and FLMR (SRQMK)"
        ASSERT  0
        ENDIF

        IF FPP && !FMU
        DISPLAY "FPP here uses the piece counts (FPC): build with FMU=1"
        ASSERT  0
        ENDIF
        IF FTP && !FMU
        DISPLAY "FTP needs the piece counts (FPC): build with FMU=1, as the 6510"
        ASSERT  0
        ENDIF
        IF (TUNED = 11) != (FTP != 0)
        DISPLAY "TUNED 11 is the tapered set t6 (pst-t11 + pst2-t11): FTP=1 and TUNED=11 go together"
        ASSERT  0
        ENDIF

        IFNDEF FCOLD
        IF XV >= 2
        DEFINE FCOLD 1                  ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE FCOLD 0                  ; 1: THINK's set-up, GENLEG and KPKSET run from 4C00h-4CFFh (cold.asm), which
        ENDIF
        ENDIF                           ; frees code room in 0100h-2FFFh for the search options below
        IFNDEF FLMP
        DEFINE FLMP 0                   ; 1: late-move pruning of quiet moves at DEPTH 1 .. LMPD (search.asm SRLOOP)
        ENDIF
        IFNDEF LMPD
        DEFINE LMPD 1                   ; FLMP: the deepest DEPTH that prunes, 1-3
        ENDIF
        IFNDEF LMPA
        DEFINE LMPA 2                   ; FLMP: added to every move count (3 + DEPTH^2 + LMPA): from the 6th move
        ENDIF
        IFNDEF FTHR
        IF XV >= 2
        DEFINE FTHR 1                   ; Xaver II and III (XV 2, 3)
        ELSE
        DEFINE FTHR 0                   ; 1: LMR leaves a quiet move unreduced when it threatens a winning capture (THRT)
        ENDIF
        ENDIF
        IF FTHR && !(FLMR && FSEE)
        DISPLAY "FTHR needs FLMR (the reduction it exempts from) and FSEE (SEEVS)"
        ASSERT  0
        ENDIF
        IF FTHG && !(FTHR && FGENQ)
        DISPLAY "FTHG is a form of FTHR's THRT (and reads GENQ's ROOKD)"
        ASSERT  0
        ENDIF
        IFNDEF FQTT
        DEFINE FQTT 0                   ; 1: the quiescence probes the transposition table (search.asm QS)
        ENDIF
        IFNDEF FAVD
        IF XV >= 4
        DEFINE FAVD 1                   ; Xaver III.1 (XV 4)
        ELSE
        DEFINE FAVD 0                   ; 1: the root's avoid list (avoid.asm, data/avoid.txt): listed (position, move)
        ENDIF                           ; pairs are taken out of the root moves before the book and the search
        ENDIF
        IFNDEF FSEEO
        IF XV >= 4
        DEFINE FSEEO 1                  ; Xaver III.1 (XV 4)
        ELSE
        DEFINE FSEEO 0                  ; 1: a losing capture (SEE < 0) of a full-width node is searched after the quiet
        ENDIF                           ; moves (search.asm SEEOD, DEFAPP)
        ENDIF
        IFNDEF FCXS
        DEFINE FCXS 0                   ; 1: the check extension only for a check not lost by exchange, or a discovered
        ENDIF                           ; check (see2.asm CXSAFE)
        IF FCXS && !FSEE
        DISPLAY "FCXS needs FSEE (SEELVA, SEE)"
        ASSERT  0
        ENDIF
        IFNDEF FOVL
        IF XV >= 3
        DEFINE FOVL 1                   ; Xaver III and III.1 (XV 3, 4)
        ELSE
        DEFINE FOVL 0                   ; 1: the overlay layout (ovl.asm): code in the PST source pages 3400h and 3C00h,
        ENDIF                           ; the sources moved to 3D00h-3EFFh, read by VTINIT from a copy (the file ends at 3FFFh)
        ENDIF
        IF FOVL && !FTP
        DISPLAY "FOVL moves PST2, the tapered evaluation's end-game page: written for FTP"
        ASSERT  0
        ENDIF
        IF FLMP && !(FSTG && FPC)
        DISPLAY "FLMP prunes the quiet stage (FSTG) and reads the piece counts (FPC)"
        ASSERT  0
        ENDIF
        IF FQTT && !FTT
        DISPLAY "FQTT probes FTT's table"
        ASSERT  0
        ENDIF
        IF FSEEO && !(FSEE && FSTG && FQS)
        DISPLAY "FSEEO needs FSEE (SEE), FSTG (the quiet stage it defers to) and FQS (QRK)"
        ASSERT  0
        ENDIF
; Xaver III.1 axis E (the end game), off in XV 1-3:
        IFNDEF FQS0
        DEFINE FQS0 (XV > 4)            ; 1: ENG_INIT clears QSTG. Before the first search nothing had written it: in RAM
        ENDIF                           ; that was not zero ADDMV dropped the captures, and the game refused a legal one
        IFNDEF FTTOB
        DEFINE FTTOB (XV > 4)           ; 1: GTAB's entries for no piece (types 0, 4) are a RET, not 0 (tables.asm GTAB)
        ENDIF
; TEMPO: what the side to move is worth, in centipawns, added to every value (makemove.asm EVSGN). The network is asked by values without it.
        IFNDEF TEMPO
        DEFINE TEMPO 0
        ENDIF
; FJMP: the form of a jump by how it falls in the search's profile: JNEAR, a JP that is mostly not taken or costs a byte for nothing, becomes a JR;
; JOFT, a JR that is mostly taken, becomes a JP. FCEL: a variable stands in the operand of its busiest reader. The same trees; clocks and bytes only.
        IFNDEF FJMP
        DEFINE FJMP 0
        ENDIF
        IFNDEF FCEL
        DEFINE FCEL 0
        ENDIF
        IFNDEF FCEL2
        DEFINE FCEL2 0                  ; 1: MVCUR and, on the 128K with the network, TSPS too
        ENDIF
; FABT: the attack test keeps the attacker's colour in D. FFUT: when the futility has pruned one plain move, the plain moves left go with it unpicked.
; FPKM: PICK's scan ends at a mark behind the list, not by a count, four entries a round. The same trees.
        IFNDEF FABT
        DEFINE FABT 0
        ENDIF
        IFNDEF FNUM
        DEFINE FNUM 0                   ; (48K, FINI) 2: the value (network and men's worth) x 1.5 with BNLO to BNHI men. 1: two numbers by the count of men, kings included, in four bands: the size of the network's
        ENDIF                           ; value with the men's worth, 1 + SZn / 16 (each asking), and the side to move, TMn centipawns (once a move)
        IFNDEF FPLY1
        DEFINE FPLY1 0                  ; 1: a search has 256 ticks beyond its limit to end the first iteration (SPACE stops it at once)
        ENDIF
        IFNDEF FSHR
        DEFINE FSHR 0                   ; (code in RAM only) 1: the soft limit's share for a settled move by how long it has stood: SHB, then SHC 64ths; 0: half
        ENDIF
        IFNDEF SHB
        DEFINE SHB 43
        ENDIF
        IFNDEF SHC
        DEFINE SHC 28
        ENDIF
        IFNDEF FNHAND
        DEFINE FNHAND 0                 ; (FNUM 2) 1: a man taken in that band is handed on to the child's value x 1.5 too
        ENDIF
        IFNDEF BNLO
        DEFINE BNLO 6
        ENDIF
        IFNDEF BNHI
        DEFINE BNHI 12
        ENDIF
        IF FNUM = 1
        IFNDEF BND1
        DEFINE BND1 5                   ; up to 5 men: SZ1, TM1; up to BND2: SZ2, TM2; up to BND3: SZ3, TM3; more: SZ4, TM4
        ENDIF
        IFNDEF BND2
        DEFINE BND2 8
        ENDIF
        IFNDEF BND3
        DEFINE BND3 12
        ENDIF
        IFNDEF SZ1
        DEFINE SZ1 0                    ; -7 to 8 sixteenths
        ENDIF
        IFNDEF SZ2
        DEFINE SZ2 0
        ENDIF
        IFNDEF SZ3
        DEFINE SZ3 0
        ENDIF
        IFNDEF SZ4
        DEFINE SZ4 0
        ENDIF
        IFNDEF TM1
        DEFINE TM1 TEMPO                ; 0 to 30 centipawns, even
        ENDIF
        IFNDEF TM2
        DEFINE TM2 TEMPO
        ENDIF
        IFNDEF TM3
        DEFINE TM3 TEMPO
        ENDIF
        IFNDEF TM4
        DEFINE TM4 TEMPO
        ENDIF
        ENDIF
        IFNDEF FNWH
        DEFINE FNWH 0                   ; (48K, FNQM) the rows of a plain move or capture found without IX, straight into LASTR; the taken man first in MOVED
        ENDIF
        IFNDEF FJPF
        DEFINE FJPF 0                   ; 1: the jumps that are taken most by the 48K's profile are JP (10 T for 12, one byte more each)
        ENDIF
        IF FJPF
        DEFINE JRF jp
        ELSE
        DEFINE JRF jr
        ENDIF
        IFNDEF FINI
        DEFINE FINI 0                   ; (48K, FNQM) ENG_INIT and what only it calls run once, before the first search: they lie in the move stack
        ENDIF
        IFNDEF FNQM
        DEFINE FNQM 0                   ; (48K, FNSA) a quiet move's rows go straight into the registers; castling's neighbours to the hidden rows
        ENDIF
        IFNDEF FNSA
        DEFINE FNSA 0                   ; (48K, 16 sums) the products of a view added in fours that count one way: the sums 8 to 11 and 15 the other (net48.py)
        ENDIF
        IFNDEF FFUT
        DEFINE FFUT 0
        ENDIF
        IFNDEF FPKM
        DEFINE FPKM 0
        ENDIF
        IFNDEF FUNR
        DEFINE FUNR 0                   ; 1: the 128K's network keeps and takes its sums in loops of half as many turns
        ENDIF
        IF FJMP
        DEFINE JNEAR jr
        DEFINE JOFT jp
        ELSE
        DEFINE JNEAR jp
        DEFINE JOFT jr
        ENDIF
; RFPM, FUTM: the margins of the reverse futility (a ply) and of the futility at DEPTH 1, in centipawns; the network is asked by them (netev.asm).
; FKLR: 1: a killer move is reduced like the other quiet moves. 0 in every released engine.
; FTUN: the margins and the reductions as one fit over all of them by games of the model left them, a set for each machine; the reductions are in init1.asm
; (LMRTT). RFM1-3: the margin of the reverse futility by DEPTH. FUTM, FUT2: of the futility at DEPTH 1 and 2. RAZ2, RAZ3: a node of a null window whose
; value lies so far below ALPHA at DEPTH 2 or 3 is left to the quiescence, whose value stands if it does not reach BETA (search.asm RAZOR). NULE: how far the
; value has to stand above BETA before a pass is tried. LMIN: the first move that may be reduced; a move the table does not reduce is not asked whether it
; checks or threatens. The margins stand in one table, MARGT (netev.asm).
        IFNDEF FTUN
        DEFINE FTUN 0
        ENDIF
; FPHAS (128K): a second set of these numbers, X..., holds while the root is a full middle game: a queen on the board and nine units or more, a queen 4, a rook 2,
; a bishop and a knight 1. The set is chosen once a move (ask.asm PHASES).
        IFNDEF FPHAS
        DEFINE FPHAS 0
        ENDIF
        IF FTUN
        INCLUDE "fitted.asm"            ; the numbers of the fit, a set for each machine
        ELSE
        DEFINE NULE 0
        DEFINE QDELTA 200
        DEFINE LMIN 4
        ENDIF
        ASSERT !FPHAS || (FTUN && FLATE && MACH = 2)
; JFIT: a jump that the 128K's fitted form has as a JR and every other build as JNEAR has it.
        IF FJMP || (FTUN && MACH = 2)
        DEFINE JFIT jr
        ELSE
        DEFINE JFIT jp
        ENDIF
        IFNDEF RFPM
        DEFINE RFPM 100
        ENDIF
        IFNDEF FUTM
        DEFINE FUTM 150
        ENDIF
        IFNDEF FKLR
        DEFINE FKLR 0
        ENDIF
; FPVS 3: from the second root move on a move is first searched in the window (RALPHA, RALPHA + 1) and only if it beats RALPHA
; again in the whole one. Marsland, "A review of game-tree pruning", ICCA Journal 9/1 (1986), 3-19. The numbers 1, 2 and 9
; were trials on the branch xaver-v/msx-pvs (the tree too; the tree and the root; a control) and are not built here.
        IFNDEF FPVS
        DEFINE FPVS 0
        ENDIF
        ASSERT (FPVS = 0) || ((FPVS = 3) && FASP)
; FRSTP: a stop inside the second search of a root move plays that move: the first search has proven it better than the iteration's best one
; (nine bytes; needs FPVS 3)
        IFNDEF FRSTP
        DEFINE FRSTP 0
        ENDIF
        ASSERT !FRSTP || (FPVS = 3)
        IFNDEF FFSTK
        DEFINE FFSTK 0                  ; 1: the 128K's small stack and its cells in fast memory, behind the code (vars.asm)
        ENDIF
        IFNDEF FNGC
        DEFINE FNGC 0                   ; 1: a new game and a set-up start as after loading: history, table and age cleared (position.asm CLRPOS, calcsim #5660)
        ENDIF
        IFNDEF FBCO
        DEFINE FBCO 0                   ; 1: bishops alone, all on squares of one colour, are a draw, however many and whose (api.asm INSUFB, calcsim #5664)
        ENDIF
        IFNDEF FMFAR
        DEFINE FMFAR 0                  ; 1: mates count 20,000 less their distance, beyond any material (vars.asm MATEL, calcsim #5457)
        ENDIF
        IFNDEF FTTE
        DEFINE FTTE 0                   ; 1: TTFIND never finds a slot whose depth byte is 0 (tt.asm TTFIND, calcsim #4710)
        ENDIF
        IFNDEF FRTF
        DEFINE FRTF 0                   ; 1: the rooks' and kings' file terms as tables filled at the root (rtab.asm)
        ENDIF
        IFNDEF FPOLL
        IF (MACH = 0) && (XV > 4)
        DEFINE FPOLL 1                  ; 1: the clock is read every 32 nodes, not 64: the same tree, one byte different
        ELSE
        DEFINE FPOLL FRTF
        ENDIF
        ENDIF
; How far a move can pass its limit is the longest time between two readings plus the way out. In one of 1,000 positions
; from games the time between two was 2.80 M T for Xaver III.1 on the 48K and 2.92 M with FRTF (128K: 2.82 and 2.88 M),
; 2.61 M for Xaver IV without the term. The second reading costs 4 T-states a node. On an MSX2 (M1 wait) the worst case is
; 0.861 s for Xaver III.1, 0.883 s for Xaver IV and 0.951 s with FRTB at 64 nodes; at 32 nodes 0.644 s and 0.668 s.
        IFNDEF FRTB
        DEFINE FRTB 0                   ; 1: piece-square tables for the root's pawns and kings, filled from a bank (rtb.asm)
        ENDIF
        IFNDEF FSEGB
        DEFINE FSEGB (FRTB && (MACH = 0))       ; 1: a 128 KB MSX2 keeps a segment for FRTB's sets and has half the table (api.asm SEGDIV)
        ENDIF
        IFNDEF FNLM
        DEFINE FNLM ((XV > 4) && (MACH = 0))    ; 1: THINK asked without a legal move ends with RKIND 3 (cold.asm THKS, calcsim #4621)
        ENDIF
        IF FNLM && !FCOLD
        DISPLAY "FNLM is in the cold THKS (FCOLD)"
        ASSERT  0
        ENDIF
        IF FRTB && (FRTF || !(FTP && FKEV && FOVL))
        DISPLAY "FRTB replaces FRTF and writes both value pages, the kings' included (FTP, FKEV)"
        ASSERT  0
        ENDIF
        IF FRTF && !(FTP && FKEV && FOVL)
        DISPLAY "FRTF writes both value pages, the kings' included (FTP, FKEV); OVLCP (FOVL) clears its record"
        ASSERT  0
        ENDIF
        IFNDEF FKPS
        IF XV >= 4
        DEFINE FKPS 1                   ; Xaver III.1 (XV 4)
        ELSE
        DEFINE FKPS 0                   ; 1: below a root of PHASE <= KPSPH the K+P v K bitbase scores every K+P v K
        ENDIF                           ; node of the search (kpk.asm KPKEV), not only a K+P v K root
        ENDIF
        IFNDEF KPSPH
        DEFINE KPSPH 4                  ; FKPS: the largest root PHASE (4: a rook each, or two minor pieces each)
        ENDIF
        IF FKPS && !(FKPK && FTP && FMU)
        DISPLAY "FKPS extends FKPK's probe and reads FTP's PHASE and the piece counts (FPC)"
        ASSERT  0
        ENDIF

; Corrections of Xaver IV (20 Dec 2026), off in XV 1-4. Each changes a search only where its rule fires:
        IFNDEF FF50
        IF XV >= 5
        DEFINE FF50 1                   ; 1: the fifty-move rule in the search (calcsim #4519): a node at a half-move
        ELSE                            ; clock of 100 or more is a draw unless its side is in check, so that a mate
        DEFINE FF50 0                   ; on the hundredth half-move counts, as for the arbiter (search.asm SEARCH)
        ENDIF
        ENDIF
        IFNDEF FDEAD
        IF XV >= 5
        DEFINE FDEAD 1                  ; 1: K v K, K + one minor v K and K + N + N v K are draws in EVAL (calcsim
        ELSE                            ; #4520; makemove.asm)
        DEFINE FDEAD 0
        ENDIF
        ENDIF
        IF FDEAD && !(FTP && FPC)
        DISPLAY "FDEAD reads FTP's PHASE and the piece counts (FPC)"
        ASSERT  0
        ENDIF
        IFNDEF FMVG
        IF XV >= 5
        DEFINE FMVG 1                   ; 1: the move stack's guard asks whether the node's own list still fits
        ELSE                            ; (calcsim #4521; search.asm MVROOM)
        DEFINE FMVG 0
        ENDIF
        ENDIF
        IF FMVG && !FPC
        DISPLAY "FMVG bounds a move list by the piece counts (FPC)"
        ASSERT  0
        ENDIF

        DEVICE NOSLOT64K
; The machine (MACH, December 2026): one engine source for every Z80 machine; a machine changes only where the
; engine lives and how it reaches more memory than 64 KB, never a search or evaluation byte's meaning.
;   MACH 0  the MSX (default): code at 0100h-3FFFh, RAM 4000h-7FFFh, mapper segments in page 2 (8000h-BFFFh)
;   MACH 2  the ZX Spectrum 128K: MACH 1's map; the table (and later other data) in the 128K's RAM banks, paged
;           in at C000h through port 7FFDh only inside the table's routines, so that the engine's RAM (bank 0 at
;           C000h) is back before any other code runs. The engine's stack, the frame tick counter TIMER and a few
;           shadow cells live in the program's RAM in bank 5 (vars.asm ZX2BLK), so the program's frame interrupt
;           never touches C000h while a table bank is in. The program hands ENG_INIT the banks (B bit 2, as an
;           MSX-DOS 2 program does): four give the MSX2 128 KB build's geometry, a table of 2 x 16 KB.
;   MACH 1  the ZX Spectrum 48K: the same 32 KB moved up by 8000h into the uncontended RAM: code at 8100h-BFFFh,
;           RAM C000h-FFFFh; no segment (the program calls ENG_INIT with B bit 1, keep page 2: no bitbase, no book,
;           and SEGOUT is empty, as the ULA owns port FEh). Without ZXTT the table is off; with -DZXTT=1 it is
;           CalcSim Chess C64's one table of 3.5 KB (14 pages, 512 entries, TTSM = TTJM = 0) at WIN = 5B00h-68FFh in
;           the program's RAM, which the program leaves to it: the geometry of the harness's flat MSX model, so the
;           two search node for node
;   MACH 3  the Toshiba T100 and Pasopia PA7010: MACH 0's map in 64 KB of plain RAM (the ROM switched out). Nothing is
;           paged: SEGOUT is empty (port FEh is not the mapper's there), and the one 16 KB table at WIN, four
;           sub-tables of 14 pages (2,048 entries, TTSM 0, TTJM 30h), is RAM like any other. The program hands
;           ENG_INIT a list of three (B bit 2, C = 3): the table takes the first, the two that SEGDIV keeps back
;           are never loaded (the K+P v K bitbase needs 24 KB the machine has not), but ENG_DATA then accepts the
;           book, which lies at BKBASE = C000h in the program's RAM. The two pages above each sub-table
;           (8E00h, 9E00h, AE00h, BE00h: 512 bytes each) are never touched by the engine and belong to the program
; CB is the code's base (ORG CB + 0100h), RB the RAM's (vars.asm), WIN the 16 KB segment window.
        IFNDEF ZXTT
        DEFINE ZXTT 0                   ; MACH 1 only: the flat table at 5B00h (below)
        ENDIF
; FSTK (MACH 2): the engine's stack in bank 0 (FB00h-FE7Fh) instead of bank 5. Bank 5 is contended on every 128K model:
; its stack cost 194 of the 199 T-states a node the engine waits for the ULA (36 positions, 12,607 T a node; on the
; +2A/+3 222 of 226). While a table bank is at C000h the stack is a small one in bank 5 (TSTKIN, TSTKOUT: 50 T a probe).
        IFNDEF FSTK
        IF (XV >= 5) && (MACH = 2)
        DEFINE FSTK 1
        ELSE
        DEFINE FSTK 0
        ENDIF
        ENDIF
; FUST: the search's undo record on the Z80 stack. MAKE copied 14 bytes to a record behind UNDOP and UNMAKE copied them
; back, 318 T-states each with the pointer's upkeep, 5.1 % of a node. Seven words pushed by the caller and popped by
; UNMAKE cost 189 and 182. REPS read its keys from the records, so MAKE stores the key by PLY (ZKH, 72 T, not in MAKEQ,
; whose moves reset the clock: REPS never looks past them). The callers outside the search keep records in memory
; (MAKEC, UNMAKEC), ten of them in place of forty: 480 bytes of the uncontended bank 0 come free.
        IFNDEF FUST
        IF (XV >= 5) && (MACH = 2)
        DEFINE FUST 1
        ELSE
        DEFINE FUST 0
        ENDIF
        ENDIF
        IF FUST && !(FTP && FPPX && FMK1 && FQS && FLMR && FOVL && (MACH = 2) && !FPBB)
        DISPLAY "FUST is written for Xaver III's options on the 128K (FTP, FPPX, FMK1, FQS, FLMR, FOVL, no FPBB)"
        ASSERT  0
        ENDIF
; FZKP (24 Dec 2026): the key is kept by PLY and not copied for every move. A full-width node and an evasion node store
; their key in ZKH once (ZKPUT); MAKE reads the parent's key there and writes the child's to ZK, so the undo record needs
; no key and UNMAKE leaves ZK stale. Whoever reads ZK after a move was taken back fetches it first (ZKGET): TTSTO, the
; root, and the second search of a reduced move. The null move's second NULLK only turns the side. Same tree; the
; record is four words and the victim's instead of six.
; FEVK: the evasions of a quiescence node are made by MAKE1: a key only when the clock stands at 3 or more (its argument
; holds one ply further down: below an evasion there are captures and queening pushes only).
        IFNDEF FZKP
        DEFINE FZKP 0
        ENDIF
        IFNDEF FEVK
        DEFINE FEVK 0
        ENDIF
; FKPM: a king move is tested before MAKE, with the king off its square, by the attack test ILLEG made after it. An
; illegal one is never made (they were 18 % of all makes), a legal one is not tested again (ILLEGS). Castling stays with
; ILLEG. Same moves searched in the same order, as with FEVF.
        IFNDEF FKPM
        DEFINE FKPM 0
        ENDIF
; FEVL: the same for every evasion: the piece is put on 'to' on the board alone, and ATTKD asks for the king. No move is
; made in check but a legal one (and e.p.).
        IFNDEF FEVL
        DEFINE FEVL 0
        ENDIF
        IF FEVL && !FKPM
        DISPLAY "FEVL extends FKPM"
        ASSERT  0
        ENDIF
; FEV1: the static evaluation of a node at DEPTH 1 to 3 once, for reverse futility, the null move and futility.
        IFNDEF FEV1
        DEFINE FEV1 0
        ENDIF
; FMKV: MKCORE asks once whether the move captures; the piece arrives as the victim is read.
        IFNDEF FMKV
        DEFINE FMKV 0
        ENDIF
; FTHM: the threat test looks at the vectors from the mover to the victims, with the other colour's attack bit: the same
; answer (every kind but the pawn goes both ways), one complement a slot less. Needs FTHS.
        IFNDEF FTHM
        DEFINE FTHM 0
        ENDIF
; FSGJ: the exchange's judges of a line's first piece reject what is neither of the two sliders with one compare; and SEE
; stops before it looks for the next taker when even his taking would leave his side below zero (SEEX's callers read the
; sign alone; SEE's number is no longer exact, so FCXS, which reads it, cannot be set).
        IFNDEF FSGJ
        DEFINE FSGJ 0
        ENDIF
        IF FSGJ && FCXS
        DISPLAY "FSGJ: SEE gives the sign, FCXS reads the number"
        ASSERT  0
        ENDIF
; FRIN: the attack test's six rays in line instead of six calls (needs FRI1). MVREST makes room in the gap before GCT.
        IFNDEF FRIN
        DEFINE FRIN 0
        ENDIF
; FGNQ: GEN's inner routines (every move, in check): a piece on no killer's square stores its quiet moves without the killer
; tests (GEN writes the choice into ADDQ's first byte), a ray or a step asks the board alone (F88's sentinel 80h), and the
; capture generator finds a captured slot (0CCh) by its sign.
        IFNDEF FGNQ
        DEFINE FGNQ 0
        ENDIF
; FNXF: the next move's step (SRNEXT) stands before the picker and runs on into it; the line test after a move (ILNK) writes
; no ATBY.
        IFNDEF FNXF
        DEFINE FNXF 0
        ENDIF
; FSOD: the search loop asks the capture stage's bit itself. In the quiet stage no move is asked for SEEOD; in the capture
; stage and for the table's move none is asked for futility: their order scores are 40h and more, or LEGAL is 0.
        IFNDEF FSOD
        DEFINE FSOD 0
        ENDIF
; FPK2: PICK scans in two loops: as long as no better entry has turned up nothing is stored, and the end of that loop is the
; end of the pick, the best move being first already (six picks in ten). Needs FPKA.
        IFNDEF FPK2
        DEFINE FPK2 0
        ENDIF
; FPKA: PICK's scan keeps the best score in A and compares it with the list (cp (hl)).
        IFNDEF FPKA
        DEFINE FPKA 0
        ENDIF
; FCKR: a node in check keeps where the checker stands from its king (its place in DIRT and ATK), in its QSEV cell: no node
; in check reads a stand pat. A move of another piece helps only on the line of the check (DIRT equal; a knight's is 0), so
; EVF drops the others before it asks for attackers.
        IFNDEF FCKR
        DEFINE FCKR 0
        ENDIF
; FDP1: a move of a DEPTH 1 node goes to its quiescence child without the reduction's cells (LMRP, LMRNO): it is never
; reduced, so nothing is searched again, and CHILD reads no reduction for it.
        IFNDEF FDP1
        DEFINE FDP1 0
        ENDIF
; FABR: no test of ABORT after each child: ENG_ABORT writes RET over the instruction behind 'ld hl,(ALPHA)' (SRABT), which
; makes of it what SRRET is. THINK puts the instruction back.
        IFNDEF FABR
        DEFINE FABR 0
        ENDIF
; FRI1: the walks one file to the right or left step with INC L / DEC L.
        IFNDEF FRI1
        DEFINE FRI1 0
        ENDIF
; RSTEP n: HL one step along a ray (FRI1); clobbers A, or keeps it for the steps 1 and -1
        MACRO   RSTEP n
        IF FRI1 && n = 1
        inc     l
        ELSE
        IF FRI1 && n = 0FFh
        dec     l
        ELSE
        ld      a,l
        add     a,n
        ld      l,a
        ENDIF
        ENDIF
        ENDM
; FRI2: a step test two files from the one before it goes there by INC L or DEC L twice (L is still that square).
        IFNDEF FRI2
        DEFINE FRI2 0
        ENDIF
; HOP from, n: L = from + n. HOPR / HOPL from, n: the same, two files right or left of the square L holds
        MACRO   HOP from, n
        ld      a,from
        add     a,n
        ld      l,a
        ENDM
        MACRO   HOPR from, n
        IF FRI2
        inc     l
        inc     l
        ELSE
        HOP     from, n
        ENDIF
        ENDM
        MACRO   HOPL from, n
        IF FRI2
        dec     l
        dec     l
        ELSE
        HOP     from, n
        ENDIF
        ENDM
; FNDI: SEARCH counts its node itself; one test covers the clock point and an abort (ENG_ABORT clears the mask SRMSK, so
; every later node takes the slow way and finds ABORT). THINK sets the mask again.
        IFNDEF FNDI
        DEFINE FNDI 0
        ENDIF
        IF FPOLL
NDMASK  EQU 1Fh                         ; the clock is compared every NDMASK + 1 nodes
        ELSE
NDMASK  EQU 3Fh
        ENDIF
; FZMV: MAKE's key a byte at a time from memory to memory, both squares of the mover in one pass, the side's term as a
; constant; a subroutine (ZKX) for the rarer terms. Same keys.
        IFNDEF FZMV
        DEFINE FZMV 0
        ENDIF
; FTT2T: a test build of the 48K, not for a release: the table at 4000h, over the program's screen and code, to measure at equal
; nodes what twice the table is worth. 1: 512 entries as at 5B00h, the control (the same tree). 2: 1,024 entries, key byte 1's
; bit 4 choosing between 4000h and 5000h.
        IFNDEF FTT2T
        DEFINE FTT2T 0
        ENDIF
; FTTS: 256 entries on the 48K: 128 buckets of two slots in the seven pages 5B00h-61FFh, slot 1 in the upper halves (tt.asm). 6200h-68FFh is
; the network's then: with N48X it has 10 sums instead of 8 (xnet48.asm).
        IFNDEF FTTS
        DEFINE FTTS 0
        ENDIF
        IFNDEF N48X
        DEFINE N48X 0
        ENDIF
        IF FTTS && !((MACH = 1) && ZXTT && !FTTE && !FZKP && TTBUMP)
        DISPLAY "FTTS is written for the 48K with its table"
        ASSERT  0
        ENDIF
; N48M: the ten sums see their view mirrored so that its own king stands on files a to d (xnet48.asm).
        IFNDEF N48M
        DEFINE N48M 0
        ENDIF
        IF N48M && !N48X
        DISPLAY "N48M is written for ten sums"
        ASSERT  0
        ENDIF
; N48Y: 12 sums. The rows of the eleventh have the table's last three pages, 5F00h-61FFh: the table keeps 128 entries in 5B00h-5E7Fh (tt.asm).
; Those of the twelfth have the first three pages of the move stack, which keeps 448 entries: 0.4 % of the nodes in positions full of queens are
; then judged without a list (MVROOM).
        IFNDEF N48Y
        DEFINE N48Y 0
        ENDIF
; N48Z: 16 sums and today's table. The rows of the six new ones lie in C7h-CCh, DDh-DFh, F0h-F5h and 7Eh-80h; what was there: the game's record
; (GAMEAT), the first position in one page, SEE's and the API's cells in CF00h, the bytes by ply in FC00h, the men's key bytes in the machine's
; ROM (2C00h-2EFFh), the start code's chunks in place. The engine's own stack is 512 bytes then (398 is the deepest use seen).
        IFNDEF N48Z
        DEFINE N48Z 0
        ENDIF
        IFNDEF GAMEAT
        DEFINE GAMEAT 5020h             ; the program's: the hidden rows of the screen
        ENDIF
        IF N48Z
        IF !N48M || N48Y || FBOOK || FPPL || FPPK || FPST || FRTF || FRTB || FPBB || FKPK
        DISPLAY "N48Z is written for mirrored views, without N48Y and the terms whose cells lie in the pages it takes"
        ASSERT  0
        ENDIF
        ENDIF
        IF N48Y && !N48M
        DISPLAY "N48Y is written for mirrored views"
        ASSERT  0
        ENDIF
        IF N48X && !FTTS
        DISPLAY "N48X needs the half of the table that FTTS leaves free"
        ASSERT  0
        ENDIF
; FTT2: 1,024 entries on the 48K, the second half in the pieces that FRING and FKEY1 leave free (tt.asm TTFIND). The same tree as
; FTT2T's 2.
        IFNDEF FTT2
        DEFINE FTT2 0
        ENDIF
        IF FTT2 && FTTS
        DISPLAY "FTT2 and FTTS are two sizes of one table"
        ASSERT  0
        ENDIF
        IF FTT2 && !((MACH = 1) && ZXTT && FKEY1 && !FTTE && !FTT2T && !FZKP && TTBUMP)
        DISPLAY "FTT2 is written for the 48K with its table, FRING and FKEY1"
        ASSERT  0
        ENDIF
        IF FTT2T && !((MACH = 1) && ZXTT)
        DISPLAY "FTT2T is a test build of the 48K with its table"
        ASSERT  0
        ENDIF
        IF FKEY1 && !(FRING && FZMV && (!FNET || N48))
        DISPLAY "FKEY1 is written for the 48K's engine with FRING and FZMV"
        ASSERT  0
        ENDIF
        IF FZMV && FUST && !FZKP
        DISPLAY "FZMV on the 128K needs FZKP (FUST's MAKE stores the parent's key)"
        ASSERT  0
        ENDIF
; FFLG: MAKE and UNMAKE ask once whether the move is a castling, e.p. or a promotion, not once for each.
        IFNDEF FFLG
        DEFINE FFLG 0
        ENDIF
        IF FZKP && !FUST
        DISPLAY "FZKP is written for FUST's keys by PLY"
        ASSERT  0
        ENDIF
; FPMK: a quiet move at DEPTH 1 whose child would end on its stand pat is settled without making it (pmk.asm).
        IFNDEF FPMK
        IF XV >= 5                      ; every machine: the Spectrums (2026.3, 2026.4) and the MSX (2026.8)
        DEFINE FPMK 1
        ELSE
        DEFINE FPMK 0
        ENDIF
        ENDIF
; FQDC: the quiescence's delta test ends the node at the first victim that is a pawn or a knight (search.asm, QSPRN).
        IFNDEF FQDC
        DEFINE FQDC FPMK
        ENDIF
; FSEEF: the exchange's sign from the first defender found, where that decides it (ovl.asm, SEEX).
        IFNDEF FSEEF
        DEFINE FSEEF FPMK
        ENDIF
        IF FSEEF && !(FSEE && FSEEO && FAKK && FOVL)
        DISPLAY "FSEEF reads ATTOPP's defender (FSEE, FSEEO, FAKK) and lives in OVLU (FOVL)"
        ASSERT  0
        ENDIF
; FGCX: GENC's handlers with one range test a square, the stores out of line (genc.asm).
        IFNDEF FGCX
        DEFINE FGCX FPMK
        ENDIF
        IF FGCX && !(FGCU && FGCJ && F88)
        DISPLAY "FGCX is written for FGCU's loop, FGCJ's table and the edge sentinel (F88)"
        ASSERT  0
        ENDIF
; FVD8: a move's change of SCORE and SCORE2 from the low bytes of the value tables (makemove.asm .mk6, pmk.asm).
        IFNDEF FVD8
        DEFINE FVD8 (XV > 4)             ; Xaver IV (the step's bound: makemove.asm .mk6)
        ENDIF
        IF FVD8 && !FTP
        DISPLAY "FVD8 is written for FTP's two sets"
        ASSERT  0
        ENDIF
; FPPY: PPEV's scan of the pawns without saving its pointer, square and slot handed on in one word (makemove.asm).
        IFNDEF FPPY
        DEFINE FPPY FVD8
        ENDIF
        IF FPPY && !(FPPF && FPPL)
        DISPLAY "FPPY is a form of FPPF's scan over FPPL's slots"
        ASSERT  0
        ENDIF
; FSFD: the soft stop looks at the finished depth as well (search.asm, FSOFT). 1: no early stop at depth 4 or less outside
; the end game; 2: and an earlier one from depth 6 on. No verdict yet.
        IFNDEF FSFD
        DEFINE FSFD 0
        ENDIF
; FQCK: 1: a futile quiet move at DEPTH 1 that gives a direct check is searched; 2: the quiet stage is also generated
; where futility would leave it out, so that every direct check is seen (search.asm; pmk.asm PMCHK, with FFUT ask.asm FCHK). With FFUT the moves
; behind the picked one are asked in the LIST'S order, not by their scores: the first check is made, and PICK goes on behind it.
        IFNDEF FQCK
        DEFINE FQCK 0
        ENDIF
        IF FQCK && MACH = 2             ; the 128K lost by it: -3.5 Elo [-6.5, -.4], 16,000 pairs of the C model at equal time (29 Dec 2026)
        DISPLAY "FQCK stays off on the ZX Spectrum 128K"
        ASSERT  0
        ENDIF
        IF FQCK && !FPMK && !(FFUT && FQCK = 2)
        DISPLAY "FQCK uses PMK's test for a check (FPMK), or FCHK (FFUT, value 2)"
        ASSERT  0
        ENDIF
; FTHS: THRT's walk over the enemy's slots by pointer, three a round (movegen.asm). FPKX: PICK's ends shortened (search.asm).
        IFNDEF FTHS
        DEFINE FTHS FVD8
        ENDIF
        IFNDEF FPKX
        DEFINE FPKX FVD8
        ENDIF
; FPST: the kept passed-pawn term is one of a stack along the path (vars.asm PPS), so a capture or pawn move taken back
; finds its parent's term again. The term itself is the same: the same trees.
        IFNDEF FPST
        DEFINE FPST (FVD8 && (MACH = 2))
        ENDIF
        IF FPST && !(FPPX && FPPC && FPPS && FPPF && FPPY && FPKX && FSEEF && FUST && PEND = 3 && !FPBB)
        DISPLAY "FPST is written for FPPX, FPPC, FPPS, FPPF, FPPY, FPKX, FSEEF, FUST and both of PEND's terms, without FPBB"
        ASSERT  0
        ENDIF
; FOVS: SIDEOK, which runs once a THINK, in OVLU instead of the window (ovl.asm), and AKSTEP left out: room for a term.
        IFNDEF FOVS
        DEFINE FOVS FPST
        ENDIF
        IF FOVS && !FPST
        DISPLAY "FOVS's chunk follows FPST's (ovl.asm)"
        ASSERT  0
        ENDIF
; FOVM: the MSX's counterpart of FOVS, which needs FUST's undo space. Routines that run once a THINK leave the window:
; SETEND behind the book's walker in page 3400h; AVOID and AVEPX, the key generator (ZRND, ZINIT: once a start) and
; ENG_BOARD into the gap before GCT's page (genc.asm).
        IFNDEF FOVM
        IF (MACH = 0) && (XV > 4)
        DEFINE FOVM FOVL
        ELSE
        DEFINE FOVM 0
        ENDIF
        ENDIF
        IF FOVM && (FOVS || !FOVL)
        DISPLAY "FOVM is FOVS's counterpart without FUST and uses the overlay pages (FOVL)"
        ASSERT  0
        ENDIF
; FNOD (27 Dec 2026): no data files (ENG_DATA answers CY) and no mapper probe: the program always hands over its segments, as the
;   Spectrum 128K's does. 217 bytes of cold code free.
        IFNDEF  FNOD
        DEFINE  FNOD 0
        ENDIF
; FASK (27 Dec 2026): a quiet move whose child would end by its stand pat, without the network, is not made (ask.asm). Same tree.
        IFNDEF  FASK
        DEFINE  FASK 0
        ENDIF
        IF FASK
        IFNDEF  NMARG
        DEFINE  NMARG 50                ; (netev.asm)
        ENDIF
        ENDIF
; FGAP: HLAST, MVREST and RSORT in the unused bytes before GCT's page (genc.asm), SCSUBV left out: more room for a term.
        IFNDEF FGAP
        IF FGCX && (FOVS || FOVM)
        DEFINE FGAP 1
        ELSE
        DEFINE FGAP 0
        ENDIF
        ENDIF
        IF (FTHS && (FTHG || !FTHR)) || (FPKX && FPKU)
        DISPLAY "FTHS replaces FTHR's slot walk (not FTHG's), FPKX PICK without FPKU"
        ASSERT  0
        ENDIF
; FCH0: a quiescence child's check test and stand pat before its frame is built (search.asm, CHILD0).
        IFNDEF FCH0
        DEFINE FCH0 FPMK
        ENDIF
        IF FCH0 && (FQTT || !(FQSC && FQS && FLMR))
        DISPLAY "FCH0 stands before QS as FQSC, FQS and FLMR leave it, without the table probe (FQTT)"
        ASSERT  0
        ENDIF
        IF FPMK && !(FTP && FKEV && FHM && FEVI)
        DISPLAY "FPMK evaluates from SCORE, SCORE2, PHASE and HMC alone (FTP, FKEV, FHM, FEVI)"
        ASSERT  0
        ENDIF
        IF MACH = 0
CB      EQU     0000h
RB      EQU     4000h
WIN     EQU     8000h
        ELSE
        IF MACH = 1
CB      EQU     8000h
RB      EQU     0C000h
        IF ZXTT && FTT2T
WIN     EQU     4000h                   ; (the harness allows writes here only to a build with this symbol)
TT2T    EQU     WIN
        ELSE
        IF ZXTT
WIN     EQU     5B00h                   ; ZXTT: the table, 14 pages in the program's RAM (5B00h-68FFh), CalcSim Chess
                                        ; C64's geometry (TTSM = TTJM = 0), switched on by ENG_INIT
        ELSE
WIN     EQU     0000h                   ; no window: TTOFF; the table's symbols point at the ROM, so a stray
                                        ; table access cannot write RAM (and traps in the harness)
        ENDIF
        ENDIF
        ELSE
        IF MACH = 2
        IF CPC
CB      EQU     0000h                   ; the Amstrad CPC 6128: MACH 2 moved down by 8000h, because the 6128 shows its second 64 KB
RB      EQU     4000h                   ; at 4000h-7FFFh alone (RAM configurations C4h-C7h). 8000h-FFFFh is never paged: the program,
WIN     EQU     4000h                   ; the screen, the cells and the small stack of vars.asm (ZX2BLK, TSTK)
        ELSE
CB      EQU     8000h                   ; MACH 2, the ZX Spectrum 128K: MACH 1's map (bank 2 at 8000h, bank 0 at
RB      EQU     0C000h                  ; C000h) and the table in RAM banks switched in at C000h (WIN) only inside
WIN     EQU     0C000h                  ; the table's routines (tt.asm, api.asm PVWALK; ZXBANK below)
        ENDIF
        ELSE
        IF MACH = 3
CB      EQU     0000h                   ; MACH 3, the Toshiba T100 and Pasopia: MACH 0's addresses, nothing paged
RB      EQU     4000h
WIN     EQU     8000h
        ELSE
        DISPLAY "MACH: 0 (MSX), 1 (ZX Spectrum 48K), 2 (ZX Spectrum 128K) or 3 (Toshiba T100)"
        ASSERT  0
        ENDIF
        ENDIF
        ENDIF
        ENDIF
        IF FNULL && !(FPC && FLMR && FTT)
        DISPLAY "FNULL needs FPC (FMU), FLMR (CHILD's reduction) and FTT"
        ASSERT  0
        ENDIF
        IFNDEF FONCE
        DEFINE FONCE 0                  ; (128K) what runs once, before the tables are built, lies in gaps of the file's table pages (macros.asm RUNONCE)
        ENDIF
        ASSERT !CPC || (MACH = 2 && FNET = 2 && NZONES = 1 && FSTK && !FFSTK && NCACH)
        INCLUDE "vars.asm"
        INCLUDE "macros.asm"
        INCLUDE "ncache.asm"

        ORG     CB + 0100h
        IF MACH = 2
; The 128K (MACH 2): two bytes of 0FEh before the jump table. The program's IM 2 vector table fills 8000h-80FFh
; with 0FEh, so with these every vector, whatever the data bus holds, reads FEFEh: a spot that is free in the
; engine's RAM (bank 0: the stack's old place, the stack being in bank 5) and in every table bank (sub-table 3's
; spare pages FEh-FFh), where the program puts its jump to the interrupt (vars.asm ZXIM2).
        DB      0FEh, 0FEh
        ENDIF
; The engine API's jump table (contracts in api.asm). Its addresses are fixed
; for good: the program calls them by number, so new entries go only at the end.
ENTRY:
API_TAB:
        jp      ENG_INIT                ; 0100h
        jp      ENG_NEW                 ; 0103h
        jp      ENG_SETFEN              ; 0106h
        jp      XLEGAL                  ; 0109h (IX, IY kept for the caller since 2026.2)
        jp      XPLAY                   ; 010Ch
        jp      XTAKE                   ; 010Fh
        jp      XTHINK                  ; 0112h
        jp      XSTATE                  ; 0115h
        jp      ENG_RESULT              ; 0118h
        jp      ENG_ABORT               ; 011Bh
        jp      ENG_SETCB               ; 011Eh
        jp      ENG_TIMER               ; 0121h
        jp      ENG_BOARD               ; 0124h (appended 11 Dec 2026)
        IF FNOD
        scf                             ; (FNOD) no data file is held
        ret
        DB      0
        ELSE
        jp      ENG_DATA                ; 0127h (appended 11 Dec 2026)
        ENDIF
        ASSERT  $ = API_TAB + 2Ah

        INCLUDE "position.asm"
        INCLUDE "movegen.asm"
        INCLUDE "ask.asm"
        INCLUDE "genc.asm"
        INCLUDE "makemove.asm"
        INCLUDE "search.asm"
        INCLUDE "zobrist.asm"
        INCLUDE "api.asm"
        IF FKPK && !FOVL
        INCLUDE "kpk.asm"               ; (FOVL: in ovl.asm)
        ENDIF
        IF FBOOK && !FOVL
        INCLUDE "book.asm"              ; (FOVL: in ovl.asm)
        ENDIF
        IF FTT
        INCLUDE "tt.asm"
        ENDIF
        INCLUDE "see2.asm"               ; FSEE's SEELVA and SEEBK (out of GCT's gap since GENQ took it)
        INCLUDE "tables.asm"
        IF FNET = 2 && MACH = 2
        IF NZONES = 2
        INCLUDE "xnetzz.asm"            ; the network's routine; its rows are in three RAM banks
        ELSE
        INCLUDE "xnetzx.asm"            ; the network's routine; its rows are in one or two RAM banks
        ENDIF
        ENDIF
        IF N48
        INCLUDE "xnet48.asm"            ; (macros; ovl.asm and N48PAGE place them)
        N48WIN
        IF FNWH
        NALPHAB                         ; (netev.asm; its place in ovl.asm is MOVED's then)
        ENDIF
        ENDIF
; FRTP: the root's table code (rtab.asm, rtb.asm) in the K+P v K probe's page OVLA2 instead of the window, where a build has
; no probe: Xaver IV on the Spectrums, whose programs load no bitbase.
        IFNDEF FRTP
        IF FKPK
        DEFINE FRTP 0
        ELSE
        DEFINE FRTP 1
        ENDIF
        ENDIF
        IF FAVD
        INCLUDE "avoid.asm"             ; FAVD: AVOID, then the list AVTAB, the last bytes of the window
        ENDIF
        IF FRTF && !FRTP
        INCLUDE "rtab.asm"              ; FRTF: the value pages for the root's pawn files
        ENDIF
        IF FRTB && !FRTP
        INCLUDE "rtb.asm"               ; FRTB: the value pages for the root's pawns and kings
        ENDIF
        IF FLATE
        LATEB                           ; (ask.asm)
        ENDIF
        IF FNCPR
        NCKEYP                          ; (ncache.asm)
        ENDIF
        IF FROW
        MODULE  NX
        NXWODD                          ; (xnetzz.asm)
        ENDMODULE
        ENDIF
        IF FFSK
; FUTSK: the move at MVCUR is futile. That test asks the node and not the move: ALPHA, DEPTH, INCHK bit 0 and LEGAL stand until a move is made, so
; every entry behind it with no flag in 87h and an order score below 40h is futile too. When no other is left, the list ends here; else the
; picking goes on as before, one move at a time. The tree is the same.
FUTSK:  ld      hl,(MVCUR)
        ld      de,(MVHI)
        inc     l
        inc     l
        inc     l                       ; the entry's score byte
.n:     inc     hl                      ; the next entry
        ld      a,l
        cp      e
        jr      nz,.t
        ld      a,h
        cp      d
        jr      z,.all
.t:     inc     l
        inc     l
        ld      a,(hl)
        and     87h
        jp      nz,SRNEXT
        inc     l
        ld      a,(hl)
        cp      40h
        jr      c,.n
        jp      SRNEXT
.all:   ld      (MVCUR),hl
        jp      SREND
        ENDIF
CODEEND:
        DISPLAY "code end ", /H, CODEEND, " (limit ZB2 3000h)"
        IF MACH >= 1
; ZX Spectrum: the bytes between the code's end and ZB2 are the program's (ZXGAP .. ZXGAPE - 1): nothing of the engine
; reads or writes them (the harness traps a write), and the program loads its title and key pages there.
ZXGAP   EQU     CODEEND
ZXGAPE  EQU     ZB2
        ENDIF
        ASSERT  CODEEND <= ZB2, "the program reaches the key tables"
        IF FSEE
; SEE lives in ZB2's page 0 after ZCE4 (3000h-3083h: 33 entries of 4 bytes,
; written by ZINIT). 3084h-30FFh is free because piece code 0 has no key
; bytes and no end-game values. On 11 Dec 2026 the code had come within 32
; bytes of ZB2; this placement let SEE in without a byte of the code area.
        ORG     ZCE4 + 4 * 33
SEEORG:
        INCLUDE "see.asm"
        IF FNULL
        INCLUDE "nullk.asm"            ; FNULL's pass keys
        ENDIF
SEEEND:
        DISPLAY "SEE ", /H, SEEORG, "-", /H, SEEEND, " (limit 3100h)"
        ASSERT  SEEEND <= ZB2 + 100h, "SEE overflows ZB2's page 0"
        ENDIF

; With FOVL, code in the PST source pages 3400h and 3C00h (ovl.asm).
        IF FOVL
        INCLUDE "ovl.asm"
        ENDIF

; The build-once code (INIT1, 2026.2: 432 bytes of code room won) sits in the upper halves
; of ZB2's piece pages, which ZINIT overwrites last: room the program area had
; used for nothing but zeros.
        INCLUDE "init1.asm"
        IF FPPK
        INCLUDE "ppk.asm"               ; the passers' king terms, copied to PKRT by INIT1 (PPCP)
        ENDIF

; With FCOLD, more code that runs only between moves travels in two more of
; those upper halves and runs from 4C00h (cold.asm).
        IF FCOLD
        INCLUDE "cold.asm"
        ENDIF

; The piece-square source pages are read only by VTINIT at ENG_INIT (and by
; EVAL for the kings), so since 11 Dec 2026 they sit as data in ZB2's
; piece-free pages (ZINIT writes only the pages of piece codes 1-3, 5-7, 9-11,
; 13-15): PSTPG1 PSTDAT, PSTPG2 KPST, with FTP PSTPG3 PST2. That move freed
; about 1 KB of code room for the tapered evaluation. The file therefore runs
; from 0100h to the last of them; ZB2's other bytes are zeros in the file.
        IF TUNED = 4
        INCLUDE "pst-t4.asm"            ; CalcSim Chess C64's Texel set t4
        ELSE
        IF TUNED = 11
        IF PSTV = 2
        INCLUDE "pst-t11ks.asm"         ; t11 with the king-side pawn deltas "ks" (PSTV 2)
        ELSE
        INCLUDE "pst-t11.asm"           ; CalcSim Chess C64's tapered set t11 (FTP)
        ENDIF
        ELSE
        INCLUDE "pst-t0.asm"            ; Michniewski's simplified tables
        ENDIF
        ENDIF
        IF FNOV
        INCLUDE "ovn.asm"               ; (over the tables, which only give names here)
        ENDIF
        IF N48
        N48PAGE                         ; (over KPST, which only gives names here)
        IF N48M
        N48FREE
        ENDIF
        ENDIF
DATAEND:
        IF FOVL
FILEEND EQU     ZB2 + 1000h             ; FOVL: ovl.asm's chunk U0 in code 15's page, 3F00h-3FFFh
        ELSE
FILEEND EQU     DATAEND
        ENDIF
        ASSERT  FILEEND <= CB + 4000h, "the engine file reaches page 1 (the program loads at most 0100h-3FFFh)"

        SAVEBIN "../build/core.bin", CB + 0100h, FILEEND - (CB + 0100h)
        IF FQCK = 2 && FFUT
; the records of the plies that the search on the 48K never reaches (SPLIM) hold the walk for quiet checks; the tape brings it with the block
        ASSERT  N48Z
        ORG     UNDO + 16 * SPLIM
        FCHKB                           ; (ask.asm)
FCHKE:  DISPLAY "FQCK: ",/D,FCHKE - FCHK," of ",/D,OVLU - (UNDO + 16 * SPLIM)," bytes at ",/H,FCHK
        ASSERT  FCHKE <= OVLU
        ENDIF
        IF N48
        IF N48Y
        SAVEBIN "../build/core.n4g", 5E80h, 80h  ; code between the table and the eleventh sum's rows
        SAVEBIN "../build/core.n4j", 6800h, 100h ; and in the page of the levels' last sums
        ELSEIF N48M
        IF N48Z
        SAVEBIN "../build/core.n4z", 0C700h, 3200h ; everything from the first new sum's rows to the game's keys, in place
        ELSE
        SAVEBIN "../build/core.n4d", N48ROOM, 300h ; code that runs where the tape puts it
        ENDIF
        ENDIF
        SAVEBIN "../build/core.n48", N48B, 0A00h ; the start code; netfile48.py puts the rows behind it
        ENDIF
        IF NCACH
        NCBANK
        SAVEBIN "../build/core.b7", NC7, NC7E - NC7
        IF NZONES = 2
        IF FVKP
        INCLUDE "viewkeep.asm"
        SAVEBIN "../build/core.b7k", NX.NC7K, NX.NC7KE - NX.NC7K
        ENDIF
        ENDIF
        ENDIF
