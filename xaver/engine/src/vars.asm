;==============================================================================
; vars.asm - the engine's memory map and work cells
;
; Purpose. Every fixed address of the engine is defined here, once, for every
; build. The program around the engine (CHESSMSX.BIN) and the test harness use
; the same symbol file, so nothing outside this file names a raw address.
;
;   0100h-3CFFh  the engine file: code, aligned tables, the key and
;                piece-square pages of ZB2 (3000h-3FFFh)            (page 0)
;                (with FOVL 0100h-3FFFh, ovl.asm)
;   4000h-7FFFh  engine RAM, page aligned (below)                   (page 1)
;   8000h-BFFFh  the mapper window: the transposition table, the
;                bitbase and the book, mapped only during engine
;                calls                                              (page 2)
;   C000h-FFFFh  the program and the system area                    (page 3)
;
; While an engine call runs, the program has RAM in pages 0 and 1 and keeps
; its own code and stack in pages 2 and 3 (program/src/sys.asm).
;
; Why page-aligned arrays. The Z80 forms addresses in register pairs, and
; changing H alone is one 4 T-state instruction. The board is the page BRDH;
; the piece-list slot of each occupied square is the byte at the same L one
; page up (SLTH); a piece's value is at L = square in the page VTH + code. One
; INC H moves from a square's piece to its slot while L keeps the 0x88 square
; [1]. MicroChess and MicroChess for the Poly-88 kept only the piece list and searched it; the
; 6510 edition steps an index register by 8 between parallel tables. On the
; Z80 the page trick is the cheaper form, and every hot routine uses it.
;
; The 0x88 board. Squares are rank x 16 + file, so a square is on the board
; when (sq AND 88h) = 0. The right halves of each board page are free; several
; tables live there (the Zobrist key bytes, SEE's values, the history rows).
;
; Scores are 16-bit and biased by 8000h, so an unsigned compare orders them
; and the negamax negation is a subtraction from 0 (NEGM, macros.asm).
;
; [1] Chess Programming Wiki, "0x88", https://www.chessprogramming.org/0x88
;==============================================================================

BRD     EQU RB + 0000h  ; board: [sq] = piece code or 0 (0x88 left halves only)
BRDH    EQU (RB >> 8) + 00h
SLT     EQU RB + 0100h  ; [sq] = piece-list slot of the piece on sq
SLTH    EQU (RB >> 8) + 01h
SEEVS   EQU RB + 0108h ; FSEE: SEE's exchange values, SEEVS[type] = SEEVAL[type] (8 bytes, INIT1's copy).
                    ;   SLT's right half (L AND 8) holds no slot, so code OR 8 indexes it straight from the
                    ;   board page by INC H: SEE's value look-up becomes OR / LD L,A / INC H / LD A,(HL).
                    ;   SNAPSV/SNAPLD copy the whole page and so keep it.
DIRT    EQU RB + 0200h  ; [a - b + 77h] = the line step from b towards a, or 0
DIRTH   EQU (RB >> 8) + 02h

; ---- the position block (PLIST .. SCORE+1 are saved together: POSLEN) ----
PLIST   EQU RB + 0300h  ; 32 slots: square, or 0CCh when captured
PLISTH  EQU (RB >> 8) + 03h ;   slot 0 white king, 16 black king (MicroChess's order)
STM     EQU RB + 0320h  ; side to move: 0 white, 8 black
CASTL   EQU RB + 0321h  ; 1 W O-O, 2 W O-O-O, 4 B O-O, 8 B O-O-O
EPSQ    EQU RB + 0322h  ; en passant target square, or 0CCh
HMC     EQU RB + 0323h  ; half-moves since the last capture or pawn move
        IF !FNET
SCORE   EQU RB + 0324h  ; material + PST without kings, white's view (2)
        ENDIF
POSLEN  EQU 38          ; PLIST .. SCORE+1

; ---- engine cells (one page; the names are CalcSim Chess Poly-88's, so the harness
;      drives both engines by the same symbols) ----
VARS    EQU RB + 0400h
        IF FCEL
GFROM   EQU ADDQ.gfrom - 1
        ELSE
GFROM   EQU VARS+0      ; generator: from square
        ENDIF
GCODE   EQU VARS+1      ; generator: moving piece
THRV    EQU VARS+2      ; FTHR: THRT's victim square (VARS+2 was CAPONL, GEN's captures-only switch, until 2026.2)
        IF FCEL
MVPUT   EQU GENC + 1
        ELSE
MVPUT   EQU VARS+3      ; next free move entry (2)
        ENDIF
        IF FCEL
UNDOP   EQU UNMAKE.undop - 2
        ELSE
UNDOP   EQU VARS+5      ; the last undo record (FUST: the next free one) (2)
        ENDIF
KIL1    EQU VARS+7      ; killer 1 of this node (from, to)
KIL2    EQU VARS+9      ; killer 2
        IF FCEL
ATBY    EQU ATTKD.atby - 1
        ELSE
ATBY    EQU VARS+11     ; attacking colour for ATTKD
        ENDIF
ALPHA   EQU VARS+14     ; search window, biased by 8000h (2)
BETA    EQU VARS+16     ; (2)
DEPTH   EQU VARS+18     ; remaining depth
LEGAL   EQU VARS+19     ; legal moves searched (word with DEPTH)
INCHK   EQU VARS+20     ; bit 0 in check, bit 7: only 0-scored moves left
PLY     EQU VARS+21     ; (word with INCHK)
        IF FCEL2
MVCUR   EQU SRNEXT + 1
        ELSE
MVCUR   EQU VARS+22     ; current move entry (2)
        ENDIF
MVHI    EQU VARS+24     ; end of this node's moves (2)
NODES   EQU VARS+26     ; node count (4)
TSTART  EQU VARS+30     ; clock at the start of THINK (2)
TLIMIT  EQU VARS+32     ; ticks allowed for the move (2)
ABORT   EQU VARS+34     ; 1: time is up, unwind
        IF FCEL
ENDG    EQU EVNET + 1
        ELSE
ENDG    EQU VARS+35     ; king table: 08h middle game, 80h end game
        ENDIF
; The key and MAKE's cells. The undo record is one block copy (LDI) of
; CASTL .. MCSL (UNDLEN = 11 bytes; with FTP .. PHASE, 14): the state before
; the move (CASTL EPSQ HMC SCORE ZK) and the victim (MCAP MCSL). UNMAKE takes
; from, to and flag from the move entry and re-derives the rest, so MFROM ..
; MCSQ are MAKE's cells only (ILLEG, CHKQ). When the key arrived on 10 Dec
; 2026 the record grew to 16 bytes and the depth-3 bench to 11,374 T-states
; per node (+9.8 %); cutting the record to 11 bytes brought it to 11,165.
        IF FNET
; FNET: the record is CASTL .. PHASE and the move's four cells behind them, 14 bytes; UNMAKE takes the first ten back.
; FNET 2: VAL between them, 16 bytes; UNMAKE takes back twelve (netev.asm).
ZK      EQU RB + 0324h
MCAP    EQU RB + 0328h
MCSL    EQU RB + 0329h
PHASE   EQU RB + 032Ah
        IF FNET = 2
VAL     EQU PHASE + 1   ; the value handed on (2): White's view + VBIAS
MFROM   EQU VAL + 2
        ELSE
MFROM   EQU PHASE + 1
        ENDIF
UNDLEN  EQU MFROM - CASTL
MTO     EQU MFROM + 1
MFLAG   EQU MFROM + 2
MPC     EQU MFROM + 3
MCSQ    EQU MFROM + 4
        ELSE
        IF FZKP
ZK      EQU RB + 032Bh  ; FZKP: the key behind the record (4)
        ELSE
ZK      EQU RB + 0326h  ; the 32-bit Zobrist key of the position (4)
        ENDIF
        IF FZKP
MCAP    EQU RB + 0329h  ; FZKP: CASTL .. PHASE are four words
MCSL    EQU RB + 032Ah
        ELSE
        IF FUST
MCAP    EQU RB + 032Dh  ; FUST: the victim last; CASTL .. PHASE are six words, pushed before the move (UPUSH)
MCSL    EQU RB + 032Eh
        ELSE
MCAP    EQU RB + 032Ah  ; captured piece or 0
MCSL    EQU RB + 032Bh  ; captured piece's slot
        ENDIF
        ENDIF
; FTP's two cells follow in the record: the end-game score and the phase (UNDLEN 14 with FTP; the
; bytes are reserved in every build, the symbols exist only with FTP, so the harness's incremental check
; compares them only where they exist)
        IF FTP
        IF FZKP
SCORE2  EQU RB + 0326h
PHASE   EQU RB + 0328h
UNDLEN  EQU MCSL + 1 - CASTL
        ELSE
        IF FUST
SCORE2  EQU RB + 032Ah
PHASE   EQU RB + 032Ch
UNDLEN  EQU MCSL + 1 - CASTL
        ELSE
SCORE2  EQU RB + 032Ch  ; FTP: the end-game set's material + PST, kings excluded, white's view (2)
PHASE   EQU RB + 032Eh  ; FTP: N + B + 2 R + 4 Q of both sides (uncapped), as the 6510's PHASE
UNDLEN  EQU PHASE + 1 - CASTL
        ENDIF
        ENDIF
        ELSE
UNDLEN  EQU MCSL + 1 - CASTL
        ENDIF
MFROM   EQU RB + 032Fh
MTO     EQU RB + 0330h
MFLAG   EQU RB + 0331h
MPC     EQU RB + 0332h  ; moving piece
MCSQ    EQU RB + 0333h  ; captured piece's square (differs from MTO for e.p.)
        ENDIF
        IF MACH = 2
ZXIM2   EQU RB + 3EFEh      ; the 128K: the program's IM 2 entry, a JR to ZXIM2J (2 bytes), and ZXIM2J a JP to the
ZXIM2J  EQU RB + 3E80h      ;   interrupt (3 bytes): in bank 0 (FB00h-FEFFh, unused: the stack is in bank 5) and in
                        ;   each table bank (pages FEh-FFh, sub-table 3's spare pages); the engine writes neither
        ENDIF
        IF MACH = 1
        IF N48Z
ZXIM2   EQU 0FFF4h      ; 16 sums: weights lie in 8000h-80FFh. I = 39h: the ROM holds 0FFh there, so every vector reads 0FFFFh; the program
                        ;   has 18h (JR) there, whose step is the ROM's first byte, 0F3h: to 0FFF4h, its JP. LMRT leaves the page's end free
        ELSE
ZXIM2   EQU RB + 03C3h
        ENDIF
                        ; ZX Spectrum 48K: the program's IM 2 entry (a JP, 3 bytes), in the position page's free part
                        ;   above MCSQ (LAYOUT's reserve R-P, which no engine code writes; the harness traps a write).
                        ;   Why here: the I register may not point into 4000h-7FFFh (the ULA's refresh snow), so the
                        ;   program's vector table fills 8000h-80FFh with C3h (8100h is the jump table's first JP,
                        ;   C3h too), and every vector, whatever the data bus holds, reads C3C3h.
        ENDIF
MTMP    EQU VARS+44
PKBEST  EQU VARS+45     ; PICK: best entry so far (2)
GCRT    EQU VARS+47     ; castling: rights of the side
GCBS    EQU VARS+48     ; castling: base square of the side's back rank
RMLO    EQU VARS+49     ; root moves: first entry (2)
RMHI    EQU VARS+51     ; root moves: end (2)
RIDX    EQU VARS+53     ; root move being searched (2)
RBI     EQU VARS+55     ; best root move so far (2)
RALPHA  EQU VARS+57     ; root alpha (2)
CDEP    EQU VARS+59     ; depth of the current iteration
RBEST   EQU VARS+60     ; chosen move: from, to, flag
RSC     EQU VARS+64     ; its score, biased (2)
RDEP    EQU VARS+66     ; depth completed (0: book)
RKIND   EQU VARS+67     ; 0 search, 1 book, 2 only move, 3 no legal move (FNLM)
MODE    EQU VARS+70     ; ticks (1/60 s) per move (2)
NPLY    EQU VARS+72     ; plies in GAME (2)
BOOKOK  EQU VARS+74     ; 1: the game began at the start position
PCNT    EQU VARS+75     ; perft leaf count (4)
TMPW    EQU VARS+86     ; scratch word (2)
        IF FCEL
HCUR    EQU ADDQ.hcur - 2
        ELSE
HCUR    EQU VARS+88     ; FHIST: the history row of the piece GEN works on: L bits, H page (2); the
        ENDIF
                        ;   6510's AMH/AQH operand, patched by every full generation (GEN, GENONE) and by
                        ;   nothing else, so GENC's queening pushes read a stale row, as on the 6510
RLAST   EQU VARS+123    ; 1: the last iteration was cut short
FUTV    EQU VARS+126    ; futility bound, biased (2)
FUTON   EQU VARS+128    ; 1: futility pruning active at this node
        IF MACH = 2
; MACH 2 (the 128K): cells in the program's RAM in bank 5, which is never paged out: the program's frame interrupt
; may run while a table bank is at C000h (it touches only these and its own memory), and the table's routines read
; and write them while the engine's RAM is out (ZX2BLK 7AF0h-7AFFh; the engine's stack 7B00h-7EFFh, STKTOP below).
        IF CPC
ZX2BLK  EQU 80F0h       ; the CPC: the cells at 80F0h-80FFh, the small stack below them (TSTK)
        ELSE
ZX2BLK  EQU 7AF0h
        ENDIF
TIMER   EQU ZX2BLK+0    ; the frame tick count (2)
        IF FFSTK
BANKSH  EQU CODEEND + 2 ; the last value written to 7FFDh (SEGOUT), in fast memory
        ELSE
BANKSH  EQU ZX2BLK+2    ; the last value written to 7FFDh (SEGOUT)
        ENDIF
TTHB    EQU ZX2BLK+3    ; FTT: TTFIND's sub-table plane-0 page B
ZKS     EQU ZX2BLK+4    ; FTT: ZK bytes 2, 3 (the check), TTFIND's copy (2)
TTDS    EQU ZX2BLK+6    ; FTT: DEPTH, TTSTO's copy
TTMFS   EQU ZX2BLK+7    ; FTT: TTMF, TTMT, TTSTO's copies (2)
        IF CPC
ZXRAM   EQU 0C0h        ; the RAM configuration with the first 64 KB; + 4 to 7: that bank of the second 64 KB at 4000h
        ELSE
ZXRAM   EQU 50h         ; 7FFDh's value with the engine's RAM (bank 0) at C000h
        ENDIF
TTDEPR  EQU TTDS        ; the cells the table's routines read while a table bank is in
TTMFR   EQU TTMFS
TTMTR   EQU TTMFS+1
ZKR     EQU ZKS
        ELSE
TIMER   EQU VARS+130    ; frame tick count (the program's interrupt feeds it through ENG_TIMER) (2)
TTDEPR  EQU DEPTH       ; (the table's routines read these: MACH 2 reads copies in bank 5)
TTMFR   EQU TTMF
TTMTR   EQU TTMT
ZKR     EQU ZK+2
        ENDIF
SPSAV   EQU VARS+132    ; (2)
LMRNO   EQU VARS+137    ; FLMR: 1 for the full-depth re-search of a reduced move (no reduction)
LMRP    EQU VARS+0C0h   ; FLMR: the reduction of the move being searched, by PLY (40 bytes; L = 0C0h + PLY)
TTMF    EQU VARS+138    ; FTT: the table's move for this node (from, to; from 0FFh: none)
TTMT    EQU VARS+139
TTGEN   EQU VARS+140    ; FTT: the search generation (THINK count); bit 0 is the entries' age
TTD     EQU VARS+141    ; FTT: TTPRB's depth/bound/age byte
TTSM    EQU VARS+142    ; FTT: the segment mask on key byte 1 (0, 1, 3, 7, 15; 0 = one segment)
TTJM    EQU VARS+143    ; FTT: the sub-table mask on key byte 1 (0 = the 6510's geometry, 30h = 4 x 16 pages)
        IF MACH != 2
TTHB    EQU VARS+144    ; FTT: TTFIND's sub-table plane-0 page B
        ENDIF
RWIDE   EQU VARS+149    ; FPVS 3: 1 while a root move is searched with the whole window
RBETA   EQU VARS+150    ; FASP: the root's upper bound, biased (2)
RASPF   EQU VARS+152    ; FASP: 1 while this pass of the iteration runs in the aspiration window (FPVS 3: and no move has passed its lower edge)
RASPR   EQU VARS+153    ; FASP: 1 once a root move scored above the window's lower edge
MUA     EQU VARS+154    ; FMU: MUEV's material of white, in pawn units (N, B 3, R 5, Q 9)
MUB     EQU VARS+155    ; FMU: and of black
PPW     EQU VARS+0A0h   ; FPP: the white pawns' rank bits by file + 1 (10 bytes; 0 and 9 stay 0)
PPB     EQU VARS+0AAh   ; FPP: the black pawns' (10 bytes, to VARS+0B3h)
PPRK    EQU VARS+0B4h   ; FPP: PPSLOT's pawn rank
PPOK    EQU VARS+0B5h   ; FPP: 1 while PPCV holds the passed-pawn term of the current pawns
MATV    EQU VARS+0B6h   ; N48: the men's worth, White's less Black's (2; FPP is off there)
PPCV    EQU VARS+0B6h   ; FPP: that term, white's view (2)
VTPB    EQU VARS+156    ; VTINIT's pass: the value pages' base (VTH, or VT2H for FTP's end-game set)
VTPIX   EQU VARS+157    ;   and its index table (PSTIX or PSTIX2) (2)
PHW     EQU VARS+0E8h   ; FTP: the phase weight by type 0-7 (0 0 1 0 0 1 2 4; L = 0E8h OR type), from
PHWH    EQU (RB >> 8) + 04h ;   PHWT at INITT (free above LMRP, below EPCN)
PHWL    EQU 0E8h
        IF FPC          ; (defined only in FPC builds: the harness compares EPCN where the symbol exists)
EPCN    EQU VARS+0F0h   ; FPC: the pieces on the board by code (16 bytes, 44F0h-44FFh; L = 0F0h OR code),
EPCNH   EQU (RB >> 8) + 04h ;   as the 6510's EPCN: CALCSC counts them, MAKE/UNMAKE change them at captures and
EPCNL   EQU 0F0h        ;   promotions. Free above LMRP (VARS+0C0h .. 0E7h).
        ENDIF
TTPLY   EQU RB + 1E00h + 1E00h * N48Z ; FTT: per-ply bytes, one page (L = PLY + plane): TTBF (+0) the move that raised alpha
TTPLYH  EQU HIGH TTPLY ;   (from; 0FFh none), TTBT (+40h) its 'to', TTSF (+80h) the table move tried in the TT
                        ;   stage (from; 0FFh none), TTST (+0C0h) its 'to'. (5E00h-5EFFh: free above MVLIM)
TTB     EQU WIN         ; FTT: the table, 14 pages: plane f of slot s at page TTBH + 2 f + s, L = key byte 0
TTBH    EQU WIN >> 8    ;   (planes: check lo = key byte 2, check hi = key byte 3, from, to, score lo, score hi,
                        ;   depth 0-4 | bound << 5 | age << 7). On the MSX a mapper segment is paged in
                        ;   here during the search; the harness has flat RAM in its place.
QSTG    EQU VARS+136    ; FSTG: 1 while the quiet stage is generated (ADDMV drops the capture stage's moves)
ZTMP    EQU VARS+134    ; MAKE's and ZFULL's scratch (2; GENLEG holds TMPW across MAKE)

; ---- the API's cells (api.asm), page 5F00h (free above MVLIM) ----
        IF N48Z
APIA    EQU RB + 0F00h - 30h
APIB    EQU RB + 0F10h - 5Ch ; (N48Z: the cells in two pieces, without the segments' list between them)
RESBLK  EQU 68D0h       ; read and written between searches only
        ELSE
APIA    EQU RB + 1F00h
APIB    EQU APIA
RESBLK  EQU RB + 1F00h
        ENDIF
                        ; RESBLK, the result block (38 bytes): best (3), score (2), depth, kind, nodes (4), ticks (2),
                        ;   PV length, PV (8 x 3)
APIF    EQU APIA + 30h  ; 1 while ENG_THINK runs (APIIT and the PV)
CBADR   EQU APIA + 31h  ; the iteration callback or 0 (2)
NBUDG   EQU APIA + 33h  ; the node budget or 0 (2)
ETSP    EQU APIA + 35h  ; the program's SP during ENG_THINK (2)
UISEG   EQU APIA + 37h  ; the program's page-2 segment, put back after each engine call
TTOFF   EQU APIA + 38h  ; 1: no transposition table (too few mapper segments, or page 2 kept)
PVN     EQU APIA + 39h  ; PV moves in RESBLK
AFRATE  EQU APIA + 3Ah  ; ENG_INIT's frame rate
AFLAGS  EQU APIA + 3Bh  ; ENG_INIT's flags
ATHFL   EQU APIA + 3Ch  ; ENG_THINK's flags
APTMP   EQU APIA + 3Dh  ; scratch (3)
ESEGL   EQU APIA + 40h  ; the engine's mapper segments (ESEGMX bytes); the table's are the first ETTN
ESEGMX  EQU 28
ESEGN   EQU APIB + 5Ch  ; how many segments the engine holds
ETTN    EQU APIB + 5Dh  ; of which the table's (TTSM + 1; 0 = no table)
KPKON   EQU APIB + 5Eh  ; FKPK: 1 while THINK's root is K+P v K with the tables loaded
KPKOK   EQU APIB + 5Fh  ; FKPK: bit 0 kpk-a, bit 1 kpk-d loaded (ENG_DATA)
KPKSA   EQU APIB + 60h  ; FKPK: the segment of kpk-a (the pawn side to move); 0FFh none
KPKSD   EQU APIB + 61h  ; FKPK: the segment of kpk-d (the defender to move); 0FFh none
        IF FRTB && MACH = 0
RTSEG   EQU RB + 1F62h  ; FRTB: the segment with the table sets (rtb.asm), 0 = none loaded: the plain set is played. Beside BKLD:
                        ;   ENG_INIT clears both with one store
BKSEG   EQU RB + 1F6Ch  ; FBOOK: the book's segment, as below
        ELSE
BKSEG   EQU APIB + 62h  ; FBOOK: the book's segment (ESEGL[ETTN + 1], the file at B000h after kpk-d)
        ENDIF
BKLD    EQU APIB + 63h  ; FBOOK: 1 = the book file is loaded and its header checked (ENG_DATA id 3)
NCAND   EQU APIB + 64h  ; FBOOK: the offers kept in CAND
BKNP    EQU APIB + 65h  ; FBOOK: the game's plies (NPLY, < 40) during the walk
ASOFT   EQU APIB + 66h  ; FSOFT: the soft time limit in UI ticks, ENG_THINK's BC with flag bit 2 (2)
APREV   EQU APIB + 68h  ; FSOFT: the last finished iteration's best move (from, to; from 0FFh: none yet) (2)
APSC    EQU APIB + 6Ah  ; FSOFT: its score, biased (2)
CAND    EQU RB + 1F70h  ; FBOOK: up to 16 offers (from, to), 32 bytes
        IF MACH = 3
BKBASE  EQU 0C000h      ; FBOOK on the T100: the book file in the program's RAM, 4 KB at most
BKEND   EQU 0D0h        ;   (its walk stops at this page: a damaged file)
        ELSE
BKBASE  EQU WIN + 3000h ; FBOOK: the book file in its segment (page 2), after kpk-d.bin
BKEND   EQU 0C0h        ;   (the segment's end)
        ENDIF
LBUF    EQU RB + 1FA0h  ; FBOOK: the line being walked, 40 plies (from, to), 80 bytes (to 5FEFh)

; FPST: the path's kept passed-pawn terms, PPSN places of 32 bytes: +0 1 while kept, +1 the kings (2), +3 the side to move,
; +4 the term (2), +6 its pawn part (2), +8 the passers' slots, a count first (17). The page is INBUF's: a FEN is read only
; outside a search, and CALCSC after it empties the stack.
PPS     EQU RB + 0500h
PPSN    EQU 8
PPLV    EQU RB + 0E00h  ; FPST: the level (PKKW's cell, which FPST leaves free)
PPSP    EQU RB + 0E02h  ; FPST: the address of the level's place (2)
INBUF   EQU RB + 0500h  ; the FEN being parsed, CR-terminated, 128 bytes
KILLS   EQU RB + 0600h  ; killers, 4 bytes per ply (one page)
QSEV    EQU RB + 06A0h  ; FQS: the quiescence node's stand pat per ply, 2 bytes (L = 0A0h + 2 x PLY; KILLS' page)
        IF N48Z
GAME    EQU GAMEAT
        ELSE
GAME    EQU RB + 0700h
        ENDIF
                        ; game record: from, to, flag per ply (MAXNP x 3)
                        ; 4C00h-4F1Fh: GKEYS until 2026.2 (the 16-bit game keys, replaced by ZGK): free
                        ; (FCOLD: 4C00h-4DFFh hold the cold code, cold.asm)
PKKW    EQU RB + 0E00h  ; FPPK: the kings PPCV's kept term was made for (PKKW white's, PKKB black's; read only
PKKB    EQU RB + 0E01h  ;   while PPOK = 1, which only PPEV sets)
PKST    EQU RB + 0E02h  ; PEND: the side to move the kept term was made for (the rule of the square reads it)
PPCV0   EQU RB + 0E03h  ; FPPC: PPEV's kept pawn part (2), then PPLST: the kept passers' slots, a count first
PPLST   EQU RB + 0E05h  ;   (17 bytes, to 4E15h)
        ASSERT  (PPLST >> 8) == ((PPLST + 16) >> 8)
PKRT    EQU RB + 0E20h  ; FPPK: the run address of ppk.asm (to 4F7Fh at most; the history rows start at 4F80h)
        IF FUST
ZKH     EQU RB + 1000h  ; FUST: the keys on the search path, 4 bytes by PLY (0 .. MAXPLY: to 10A3h), for REPS
UNDO    EQU RB + 10B0h  ; undo records of the callers outside the search (MAKEC), ten of 16 bytes: the PV walk holds
UNDO0   EQU UNDO        ; (UNDOP with no move made: MAKEC writes there and goes on after it)
UNDOE   EQU UNDO + 160  ;   nine at most, the root one
        ASSERT  (ZKH & 0FFh) == 0 && ZKH + 4 * (MAXPLY + 1) <= UNDO && (UNDO & 0Fh) == 0
        ELSE
UNDO    EQU RB + 1000h  ; undo records, 16 bytes apart (64; the search uses MAXPLY of them: a node at PLY >= MAXPLY
                        ;   makes no move, so UNDOP stays at or below UNDO + 16 x MAXPLY)
UNDO0   EQU UNDO - 16 * FUN0 ; UNDOP with no move made. MAKE goes on by 16 before it writes: with FUN0 the first record lies at
                        ;   UNDO; without it 16 higher, and the 40th covers OVLU's first 14 bytes (calcsim #5127).
        ENDIF
        IF FOVL
        IF FUST
OVLU    EQU UNDOE
        ELSE
OVLU    EQU UNDO + 16 * MAXPLY  ; FOVL: 5280h-53FFh, above the records the search can reach, hold code copied there
        ENDIF
OVLUE   EQU RB + 1400h          ;   by INIT1 (ovl.asm, OVLCP)
        ENDIF
        IF N48Z
MVSTK   EQU RB + 1600h  ; (two pages of code before)
        ELSEIF N48M
MVSTK   EQU RB + 1700h  ; (mirrored views: code lies in the three pages before, or a sum's rows, N48Y)
        ELSE
MVSTK   EQU RB + 1400h  ; move entries: from, to, flag, order score
        ENDIF
MVLIM   EQU RB + 1E00h - 100h * N48Z - 100h * FPHAS ; no new node above this (CalcSim Chess Poly-88's limit: 640 entries; FPHAS: 576, the page behind them is code, ncache.asm)
MVSAFE  EQU MVLIM-0400h ; FMVG: a node that starts below this has room for 256 entries: more than any position needs
                        ;   (218 legal moves at most, and a deferred capture's second entry)
        ASSERT  (MVSAFE & 0FFh) == 0
VT      EQU RB + 2000h  ; value tables: page VTH+code, [sq] low, [sq+8] high
VTH     EQU (RB >> 8) + 20h
; The Zobrist key tables (zobrist.asm). The key of piece code p on square s: bytes 0 and 1
; in p's value page at [s OR 80h] and [s OR 88h] (the upper half VT leaves free); bytes 2 and 3 in page ZB2H + p
; at [s OR 80h] and [s OR 88h]. ZB2's page 0 (no piece) holds ZCE4: the castling (0-15), e.p. (16 + file, 28 =
; none) and side-to-move (32) keys, 4 bytes each. ZGK: the game's keys, byte b of position n at ZGK + 200h b + n.
PSTPG2  EQU ZB2 + 800h  ; the PST source pages in ZB2's piece-free pages (codes 4, 8, 12): PSTDAT,
        IF FOVL         ;   KPST, and with FTP PST2 (tables.asm, pst-tN.asm)
PSTPG1  EQU ZB2 + 0D00h ; FOVL: PSTDAT and PST2 travel in the file in the pages of codes 13 and 14 (VT2 and key
PSTPG3  EQU ZB2 + 0E00h ;   bytes at run time; the file ends at 3EFFh); INIT1's PSTCP copies them to the move
PSTRD1  EQU MVSTK       ;   stack (free during INIT1), where VTINIT reads them (PSTH, PST2H). Their own pages,
PSTRD3  EQU MVSTK + 100h ;  3400h and 3C00h, hold code from the file on (ovl.asm, OVLA1, OVLA2).
OVLA1   EQU ZB2 + 400h
OVLA2   EQU ZB2 + 0C00h
        ELSE
PSTPG1  EQU ZB2 + 400h
PSTPG3  EQU ZB2 + 0C00h
PSTRD1  EQU PSTPG1      ; (VTINIT reads the pages where they are)
PSTRD3  EQU PSTPG3
        ENDIF
        IF FRING
        IFDEF KTRAM
KT      EQU KTRAM       ; the Jupiter Ace, which has no such ROM: 768 free bytes, filled by ZINIT's own generator (macros.asm)
        ASSERT  LOW KT = 0
        ELSEIF N48Z
KT      EQU 2C00h       ; the ROM's own bytes: with these three pages two moves of a man never give the same key
        ELSE
KT      EQU RB + 3300h
        ENDIF
                        ; FKEY1: the pieces' key bytes, 7300h-75FFh: a row of 64 places a code (KRT, tables.asm), L = square OR row
TT2D    EQU RB + 3600h  ; FTT2: the second table's depth bytes, 7600h-77FFh (tt.asm)
ZGK     EQU RB + 3900h  ; FRING: two pages, 7900h-7AFFh; 7300h-78FFh are free (7600h-78FFh with FKEY1). Position n at L = 2 (n AND 7Fh): bytes 0 and 1
        ASSERT  (ZGK & 0FFh) == 0 ;   of its key in the first page, 2 and 3 in the second, so that L wraps by itself
        ELSE
ZGK     EQU RB + 3300h  ; 7300h-7AFFh, below the 1 KB stack (moved from 2800h on 10 Dec 2026 for the API's code)
        ENDIF
ZB2     EQU CB + 3000h
ZB2H    EQU (CB >> 8) + 30h
VT2H    EQU ZB2H    ; FTP: the end-game set's value tables in the lower halves of ZB2's pages: page VT2H +
                    ; code, low byte at [sq], high at [sq + 8], as VT (ZINIT writes only the upper halves)
ZCE4    EQU ZB2
CRMH    EQU VTH+4       ; castling-right masks by square (the page of unused code 4)
ATKH    EQU VTH+8       ; [to - king + 77h]: the piece bits that attack along that vector
                        ; (page of unused code 8); [0F0h + code]: the piece's bit (CHKQ)
; FHIST: HIST, the history counters, 12 piece codes x 64 squares, CalcSim Chess C64's 1 KB in 768 bytes. A code's
; row is 64 bytes at page P, L = sq OR bits (bits 00h, 08h, 80h or 88h: the 0x88 square leaves bits 3 and 7 free),
; P and bits per code from HCT (tables.asm). The rows sit where nothing else is: the VT pages of the unused codes
; 0 (6000h) and 12 (6C00h), whole; the upper halves of CRM's page (6480h; INITT fills CRM's whole page with 0FFh
; first, CRM is read at squares only) and of 4F00h (GKEYS ended at 4F1Fh; free since 2026.2). HCLR clears them (INITT), HHALF halves
; them (THINK).
HISTP0  EQU (RB >> 8) + 20h
HISTP1  EQU (RB >> 8) + 2Ch
HISTP2  EQU (RB >> 8) + 0Fh
HISTP3  EQU (RB >> 8) + 24h
        IF N48Z
SNAP    EQU RB + 3B00h  ; one page: the slots in the board's right halves
SEEP0   EQU RB + 0F00h  ; the page of SEE's cells
SNAPP   EQU COLDRT + 100h ; (in cold.asm's third chunk, which holds the move generator's test in other builds)
        ELSE
SNAP    EQU RB + 3000h
SEEP0   EQU RB + 3200h
SNAPP   EQU RB + 3200h
        ENDIF
                        ; SNAP, the game's start: board page, slot page (7100h),
                        ;   (7200h) SNAPP, the position block (POSLEN bytes)
; FSEE: SEE's cells after the snapshot's position block (7226h-72FFh is free); the squares and pieces
; the exchange empties ride on the Z80 stack, the value on the target is IYL, the side IYH
SEET    EQU SEEP0 + 30h + 39h * N48Z ; the target square
SEEP    EQU SEET + 1    ; the low byte of SEEG + d (the gain list's depth d)
SEEBS   EQU SEET + 2    ; FSEU: SEELVA's best square so far
PWSL    EQU SEEP0 + 70h ; FPPL: the slots that held a pawn at CALCSC, 0-terminated (at most 16 + 1 bytes)
CXMV    EQU SEET + 4    ; FCXS: CXSAFE's move entry for SEE (the taker, MTO; 2 bytes)
PBB     EQU RB + 32D0h  ; FPBB: the pawns' placement, a byte per rank and colour (2 x rank + colour, colour 1 = Black), a
                        ;   bit per file; kept by MAKE/UNMAKE while ENDG = 80h, built by PHSET (16 bytes, 16-aligned)
PBBIT   EQU RB + 32E0h  ; FPBB: the file bits 01h .. 80h (8 bytes, PBB's page; written by PBSET)
PBON    EQU RB + 32E8h  ; FPBB: 1 while PBB is kept (PBSET at THINK in the end game; CALCSC clears it)
        IF FRTF
RTD     EQU RB + 32D0h  ; FRTF: what the root's pawn files have added to the value pages, white's view: white rook, white
                        ;   king, black rook, black king by file (32 bytes, to 72EFh, in FPBB's place; OVLCP clears it)
        ASSERT  !FPBB
        ASSERT  (RTD >> 8) == ((RTD + 31) >> 8)
        ENDIF
        IF FRTB
RTKEY   EQU RB + 32C0h + 20h ; FRTB: the root whose tables the value pages hold (32 bytes, to 72FFh; rtb.asm); its first
                        ;   byte, ENDG, is 0 while they hold the plain set (OVLCP)
        ASSERT  !FPBB
        ENDIF
DEFC    EQU SEEP0 + 0A0h - 80h * N48Z ; FSEEO: the losing captures a node deferred, by PLY (MAXPLY bytes, to 72C7h), in the free
                        ;   rest of SEE's page after PWSL (until Xaver III at 4E40h, inside FPPK's PKRT run area)
SEEG    EQU SEEP0 + 40h + 8 * N48Z ; the gain list (signed pawn units; d + 1 <= 32: 33 bytes, to 7260h)
LMRT    EQU RB + 3F00h  ; FLMR: the LMR table, one page, made by LMRINI at INITT (above the stack)
        IF MACH = 2
        IF FSTK
STKTOP  EQU ZXIM2J          ; FSTK: FE80h down to FB00h, above the game's keys (ZGK), below the IM 2 jumps: bank 0 is
        IF FFSTK
TSTK    EQU ZXGAPE          ; FFSTK: the small stack in the engine's free bytes below ZB2: bank 5 waits for the screen
        IF FCEL2
TSPS    EQU NX.NVSP + 1
        ELSE
TSPS    EQU CODEEND
        ENDIF
        ASSERT  TSTK - CODEEND >= 4 + 40
        ELSE
        IF CPC
TSTK    EQU ZX2BLK
        ELSE
TSTK    EQU 7F00h           ;   uncontended. The stack while a table bank is in: 7E80h-7EFFh (the interrupt's pushes);
        ENDIF
TSPS    EQU ZX2BLK+9        ;   TSPS holds SP meanwhile (2). The program has 7B00h-7E7Fh.
        ENDIF
        ELSE
STKTOP  EQU 7F00h       ; MACH 2: the engine's stack in bank 5 (7B00h-7EFFh), so an interrupt while a table bank is in
        ENDIF                   ; pushes nothing into the table
        ELSE
STKTOP  EQU RB + 3F00h  ; the engine stack top (ENG_THINK); 1 KB down to 7B00h (ZGK below)
        ENDIF

MAXPLY  EQU 40
        IFNDEF SPLIM
        DEFINE SPLIM MAXPLY             ; the deepest ply a line may reach; with 16 sums a ply the 48K's stack holds 30 (calcsim #5527)
        ENDIF
        ASSERT  SPLIM <= MAXPLY
        ASSERT  (DEFC >> 8) == ((DEFC + MAXPLY - 1) >> 8)       ; FSEEO's DEFC: one page, above PWSL's 17 bytes
        ASSERT  N48Z || DEFC >= PWSL + 17
        ASSERT  (PBB & 0Fh) == 0 && (PBBIT >> 8) == (PBB >> 8) && (PBBIT & 7) == 0 && PBB >= DEFC + MAXPLY
MAXNP   EQU 400         ; game length limit (plies)
SHRT1   EQU RESBLK + 70h    ; FPHAS: the free end of the result block's page (CAND and LBUF, which no book uses here)
SHRT2   EQU GAME + 3 * MAXNP ;   and the one behind the game record
        IF FUST
; The stack's floor is the end of the game's keys: with FUST these are 4 bytes a position (0 .. MAXNP) instead of four
; planes of 512, which gives the stack 444 bytes more. Its need: 28 bytes a ply (CHILD's six words and return address,
; the record's seven), and 200 for THINK's frame, the deepest routine of a node (SEE) and the program's interrupt.
STKLIM  EQU ZGK + 4 * (MAXNP + 1)
        IF FSTK
        ASSERT  STKTOP - STKLIM >= 28 * MAXPLY + 200
        ELSE
        DISPLAY "FUST needs FSTK: bank 5 has 1 KB for the stack"
        ASSERT  0
        ENDIF
        ENDIF
LOWB    EQU 0AD0h       ; -30000, biased
HIGHB   EQU 0F530h      ; +30000, biased
; Mates. A value of MATING or more is a mate given, one below MATED a mate received, and the search stops at either. The limits have to lie
; beyond everything the evaluation can reach: nine queens, two rooks, two bishops and two knights make about 11,000 centipawns. FMFAR 0 has
; them at 6,000, which seven queens pass: the search then stops early and stalemates (calcsim #5457). Constants only: no byte more, no clock more.
        IF FMFAR
MATEL   EQU 31E0h       ; mated (-20000, biased); + ply
        IF MACH = 1 || MACH = 2
MATED   EQU 3600h       ; below: the side is mated (to -18945)
MATING  EQU 0CA01h      ; from here: it mates (+18945)
        ELSE
MATED   EQU 8000h - 19000
MATING  EQU 8000h + 19000
        ENDIF
        ELSE
MATEL   EQU 64A8h       ; mated (-7000, biased); + ply
MATED   EQU 6891h       ; below: the side is mated (to -6000)
MATING  EQU 9770h       ; from here: it mates (+6000)
        ENDIF
