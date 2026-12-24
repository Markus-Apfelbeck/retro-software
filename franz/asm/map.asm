; map.asm: where everything lies, and the ply's page.
;
; H6309 = 1 builds the HD6309 form (native mode), H6309 = 0 the form for the 68B09E that a Color Computer 3 is sold
; with. Routines whose two forms differ carry both, one after the other; the rest is common code.
        IF H6309
        CPU 6309
        ELSE
        CPU 6809
        ENDIF

; ---- fixed memory ----------------------------------------------------------------------------------------------------
STACK   EQU $0300       ; the system stack grows down from here to $0100; $0000 holds the jump of the trap
; Tables by slot: White's sixteen are $10-$1F, Black's $20-$2F; the kings are $10 and $20.
PL      EQU $0300       ; square, $80 when captured
MVV     EQU $0330       ; order score of capturing it: $40 + 8 * kind
PPAGE   EQU $0360       ; high byte of the piece's records
CODES   EQU $0390       ; the piece: kind (1 P, 2 N, 3 K, 5 B, 6 R, 7 Q), + 8 for Black
PHS     EQU $03C0       ; its phase weight
BRD     EQU $0440       ; 0x88 board of slots: 0 empty, $80 off the board; margins of 33 cells below and above
KMASK   EQU $0500       ; by slot: the A_ bits of the kinds of attack the piece has
SEEV    EQU $0530       ; by slot: its exchange value
SATK    EQU $0680       ; A_ bits by (target - from), centre of the page: who can attack over this difference
DIRT    EQU $0780       ; step from `from` towards `target` by the same difference, 0 if on no line
HIST    EQU $0800       ; history, 128 bytes a piece code
MVW     EQU $1000       ; the move stack's words, upwards
MVWLIM  EQU MVW+2*640   ; a node that starts above it is evaluated
MVS     EQU $1B00       ; the moves' order scores, downwards: entry i at MVS - 1 - i
VARS    EQU $1B00
GKEYS   EQU $1C00       ; the game's keys, a ring of 256
REC     EQU $2000       ; records: 512 bytes a piece; at 4 * square the key (4), at 4 * square + 32 mg (2) and eg - mg (2)
PAWNREC EQU REC         ; the pieces' order: P, K, N, B, R, Q, White's then Black's of each
KINGREC EQU REC+$400
OFFREC  EQU REC+$800    ; from here on neither pawn nor king
CRM     EQU $3800       ; 128: castling rights kept by a move from or to a square
CKEY    EQU $3880       ; 16 x 4: castling keys
EPK     EQU $38C0       ; 8 x 4: e.p. key of a file, with the key of "none" in it
RPG     EQU $38E0       ; 16: records' page by piece code
CPH     EQU $38F0       ; 16: phase weight by code
CMASK   EQU $3900       ; 16: A_ bits by code
CSEE    EQU $3910       ; 16: exchange value by code
RATK    EQU $3A80       ; SATK by (from - target), so that `from` can be the index
ALLINE  EQU $3D00       ; 128 bytes not 0: KLINE of a node in check, where every move needs a look
DIST    EQU $3B80       ; the distance of two squares in king's moves, by their difference (centre of the page)
RANKW   EQU $3C00       ; 10: White's pawns by file + 1, a bit a rank
RANKB   EQU $3C10       ; 10: Black's
FRAMES  EQU $4000       ; a page for each ply, 0 to 40
SETB    EQU $6900       ; what SETUP reads: 32 squares by slot (bit 7: none), 32 codes, side (0, 8), rights, e.p., clock
SNAP    EQU $6A00       ; 768: the board and the tables by slot as they are at the root
CODE    EQU $6DE0

; Kinds of attack.
A_WP    EQU $01
A_BP    EQU $02
A_N     EQU $04
A_K     EQU $08
A_DN    EQU $10         ; next square on a diagonal
A_ON    EQU $20         ; next square on a file or rank
A_DF    EQU $40         ; further on: the squares between must be empty
A_OF    EQU $80
A_FAR   EQU A_DF+A_OF
A_DIAG  EQU A_DN+A_DF
A_ORTH  EQU A_ON+A_OF

; ---- the ply's page ----------------------------------------------------------------------------------------------------
LINEALL EQU $40         ; what DIRT has for the king's own square and ALLINE everywhere: the full test
        SETDP 0
KEY     EQU $00         ; 4
MG      EQU $04         ; 2  White's view
EG      EQU $06         ; 2  end game less middle game
HMC     EQU $08         ; 1
CASTL   EQU $09         ; 1  1 WK, 2 WQ, 4 BK, 8 BQ
EPSQ    EQU $0A         ; 1  $80 none
PHASE   EQU $0B         ; 1
CHILD   EQU $0C         ; 2  the next ply's page
PARENT  EQU $0E         ; 2  the one before
ALPHA   EQU $10         ; 2
BETA    EQU $12         ; 2
DEPTH   EQU $14         ; 1
NFLAGS  EQU $15         ; 1
MOVE    EQU $16         ; 2  the move made from this node
MFROM   EQU $16
MTO     EQU $17
MSLOT   EQU $18         ; 1  its piece
MCAP    EQU $19         ; 1  its victim, 0 none (together with MSLOT one word)
LCUR    EQU $1A         ; 2  the node's list: the next word,
SCUR    EQU $1C         ; 2  and its score, which lies below this address (LCUR and SCUR step together)
LEND    EQU $1E         ; 2  the list's end, the next free word,
SEND    EQU $20         ; 2  and the last score written (LEND and SEND go to the child together)
KIL1    EQU $22         ; 2
KIL2    EQU $24         ; 2
TTMOVE  EQU $26         ; 2
; the side to move, the same for every node at this ply of a search
KSLOT   EQU $28         ; 1  the king's slot, the side's first: $10, $20
EMASK   EQU $29         ; 1  the enemy's colour bit: $20, $10
ATTV    EQU $2A         ; 2  is the square X = BRD + B attacked by the enemy?
BLACKTM EQU $2C         ; 1  not 0: Black is to move
; the kings' lines, for the quick tests of quick.asm; the low bytes are set with the node, the high bytes stay
KLINE   EQU $68         ; 2  + square: DIRT from the own king to it, not 0: a move from there needs a look
ELINE   EQU $6A         ; 2  the same from the enemy's king
EATK    EQU $6C         ; 2  + square: RATK of the enemy's king: what attacks it from there
; the generator
GMODE   EQU $30
GFROM   EQU $31
GSLOT   EQU $32
GKIND   EQU $33
GHIST   EQU $34         ; 2
GSTEP   EQU $36         ; 1
GCNT    EQU $37         ; 1
GPTR    EQU $38         ; 2  BRD + from
GTO     EQU $3A         ; 1
GFLAG   EQU $3B         ; 1
GSAVE   EQU $3C         ; 2
TMP     EQU $40         ; 8
; the search
LEGAL   EQU $48         ; 1  legal moves tried
STAND   EQU $4C         ; 2  the quiescence's static score
FUTB    EQU $4E         ; 2  what a quiet move can reach at depth 1
FUTON   EQU $50         ; 1  futility is on
PUTOFF  EQU $51         ; 1  losing captures put off
TRIED   EQU $52         ; 2  the table's move once it has been searched, else $FFFF
BESTM   EQU $54         ; 2  the best move, else $FFFF
REDUCE  EQU $56         ; 1
OLDEP   EQU $57         ; 1  the null move: e.p. square and clock of the node
SCORE   EQU $58         ; 2
CHKKNOW EQU $5A         ; 1  in check? 0 not known, 1 no, 3 yes (quick.asm)
PKNOWN  EQU $5B         ; 1  PINFO holds for this node (eval.asm)
PINFO   EQU $5C         ; 2  the page with the analysis of the pawns
PCOUNT  EQU $5E         ; 1
; kept from node to node at the same ply
SPLIT   EQU $60         ; 1  the depth of the last node here with a legal move
QPLY    EQU $61         ; 1  plies below the full-width search
K1      EQU $62         ; 2  killers
K2      EQU $64         ; 2
; the exchange and the evaluation
SQT     EQU $70         ; 1  the target square
SBEST   EQU $71         ; 1
SFROM   EQU $72         ; 1
SDEPTH  EQU $73         ; 1
SSIDE   EQU $74         ; 1  the side to capture: its first slot
SNEXT   EQU $75         ; 1  the value of the piece on the target
SOFF    EQU $76         ; 2  the stack of pieces taken off
SLIM    EQU $78         ; 1  LEASTL stops at a piece worth this or less
SSWAP   EQU $79         ; 1  LOSS: the capturer's value less the victim's
SFIRST  EQU $7A         ; 2  LOSS: the capturer's square and slot
SGAIN   EQU $80         ; 34 the gains
SOFFS   EQU $A2         ; 68 the pieces taken off: square, slot

PNW     EQU $E8         ; 1  pawns, White's and
PNB     EQU $E9         ; 1  Black's
PPW     EQU $EA         ; 1  passed pawns, White's and
PPB     EQU $EB         ; 1  Black's
PPL     EQU $EC         ; 16 their squares

F_CHECK EQU $01         ; NFLAGS: in check
F_QUEEN EQU $10         ; the captures hold a queening
F_CAPTS EQU $20         ; captures owed
F_QUIET EQU $40         ; quiet moves owed
F_SORTD EQU $80         ; only scores of 0 are left

G_ALL   EQU 0
G_CAPT  EQU 1
G_QUIET EQU 2
G_CHECK EQU 3

; ---- globals -----------------------------------------------------------------------------------------------------------
NODES   EQU VARS        ; 4
RNG     EQU VARS+4      ; 4
NOTUSED EQU VARS+8      ; (perft.asm: STAGED)
ENDGAME EQU VARS+9      ; 1: the end game's terms are on
NULLPLY EQU VARS+10     ; 1: the page of the node after a null move
MAXDEP  EQU VARS+11     ; 1: THINK's last iteration
RCOUNT  EQU VARS+12     ; 1: root moves
RDEPTH  EQU VARS+13     ; 1: the iteration
RALPHA  EQU VARS+14     ; 2
RBETA   EQU VARS+16     ; 2
RNARROW EQU VARS+18     ; 1
RRAISED EQU VARS+19     ; 1
RBESTI  EQU VARS+20     ; 1
RI      EQU VARS+21     ; 1
BESTMOV EQU VARS+22     ; 2: the result: the move,
BESTSC  EQU VARS+24     ; 2: its score,
BESTDEP EQU VARS+26     ; 1: the depth done
AGE     EQU VARS+27     ; 1: $80 or 0
GAMELEN EQU VARS+28     ; 1: positions of the game before the root (ring index)
NLEFT   EQU VARS+32     ; 1: nodes to the next look at the clock
NLIMIT  EQU VARS+34     ; 4: the search stops at this node, a multiple of 16; 0: no limit
TICKS   EQU VARS+38     ; 2: the machine's clock, 60 a second
TSTART  EQU VARS+40     ; 2: its state when the search began
TLIMIT  EQU VARS+42     ; 2: the ticks a search may take; $FFFF: no limit
THINKS  EQU VARS+44     ; 2: the stack pointer of THINK, for the way out of a stopped search
LONGGAM EQU VARS+46     ; 1: the game has more positions than GAMELEN counts
RTON    EQU VARS+47     ; 1: the records hold the terms of a root (roottab.asm)
SAVES   EQU VARS+30     ; 2: the stack pointer while the scores are pushed
QUEENED EQU VARS+29     ; 1: the capture generator met a queening
MATE    EQU 7000
MATEB   EQU 6000
INFIN   EQU 30000

; NEGATE: D = -D
NEGATE  MACRO
        IF H6309
        NEGD
        ELSE
        COMA
        NEGB
        SBCA #255
        ENDIF
        ENDM
