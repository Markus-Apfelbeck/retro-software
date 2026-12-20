LOADEND EQU     *
        ASSERT  HI(SNAP2) = HI(SNAP2+37),"the start block on one page"
.------------------------------------------------------------------------------------------------
. Work pages (not on the tape). The 8080 edition's RAM 4000H-5FFFH, rearranged by page.
.------------------------------------------------------------------------------------------------
        ALIGN   256
VPAGE   DS      256             ; the cell page: the position block, the VARS cells, the console
BRD     DS      256             ;board: [sq] piece, [sq+8] slot (00H-7FH); the start position's at +80H
DIRT    DS      256             ;line direction of a difference
MVSTK   DS      5*256           ;move entries: from,to,flag,score (320)
GAME    DS      4*256           ;moves played: from,to,flag (200 plies), then GKEYS
FRAMES  DS      2*256           ;[8008] SEARCH's and PERFT's frames: 16 bytes a ply, 16 plies a page
SCRN    DS      4*256           ;[8008] the screen: 16 rows of 64, read by the display card
UNDO    DS      MAXPLY*16       ;undo records, 16 bytes each (one a ply)
RAMEND  EQU     *
        ASSERT  RAMEND <= 4000H,"16K"
VPG     EQU     HI(VPAGE)
BRDH    EQU     HI(BRD)
DIRTH   EQU     HI(DIRT)
SNAP2H  EQU     HI(SNAP2)
GKEYS   EQU     GAME+3*MAXNP    ;position keys of the game (2 each, MAXNP+1)
        ASSERT  GKEYS+2*MAXNP+2 <= GAME+4*256,"game record and keys in four pages"
SVPG    EQU     FRPG+1          ;[8008] SAVEALL's page (the caller's H at offset L, micral.inc): the frames
.                               ; of plies 16-31, never live while the console runs (no output in a search)
FRPG    EQU     HI(FRAMES)
        ASSERT  MAXPLY <= 32,"the frames of 32 plies on two pages"
CONPG   EQU     VPG
CONB    EQU     VPAGE+0D0H      ; micral.inc's console cells (30 bytes)
TRAMP   EQU     CONB+30         ;[8008] GEN's jump: JMP lo hi, written before each use (3 bytes)
        ASSERT  HI(TRAMP+2) = VPG,"the jump in the cell page"
SNAP2   EQU     KILLS+4*MAXPLY  ;the start position's block (POSLEN): page 0 after the killers
        ASSERT  SNAP2+POSLEN <= PG0RAM+0A8H,"the start block within page 0's free bytes"
INBUF   EQU     MVSTK+5*256-101 ;input line (1979: H0D0A), 101 bytes: the top of the move stack (the search's slack)
        ASSERT  INBUF >= MVSTK+4*218,"the input line above any GENLEG list (the search may overwrite it: no input is read then)"
        ASSERT  HI(INBUF) = HI(INBUF+100),"the input line on one page"
KILLS   EQU     PG0RAM          ;killers, 4 bytes a ply: page 0 after the clock's vector (MAXPLY plies)
MVLIM   EQU     MVSTK+256*4     ;no new node above this (64 entries' slack, as the 8080's)
TNODEV  EQU     1254            ;[8008] a node's machine time in 1/256 of 1/60 s: 81.7 ms (the 36 gate positions, depth 3, 500 kHz)
MAXPLY  EQU     32              ;[2200: 32; 8080: 40]
MAXNP   EQU     200             ;game length limit (plies) [2200: 200; 8080: 400]
LOWB    EQU     0AD0H           ;-30000 biased
HIGHB   EQU     0F530H          ;+30000 biased
MATEL   EQU     64A8H           ;mated (-7000 biased) + ply
POSLEN  EQU     38              ;PLIST..SCORE+1
PLISTH  EQU     VPG
PLIST   EQU     VPAGE+00H       ;32 slots: square or 0CCH
STM     EQU     VPAGE+20H       ;side to move: 0 white, 8 black
CASTL   EQU     VPAGE+21H       ;1 W O-O 2 W O-O-O 4 B O-O 8 B O-O-O
EPSQ    EQU     VPAGE+22H       ;en passant square or 0CCH
HMC     EQU     VPAGE+23H       ;half moves since capture/pawn
SCORE   EQU     VPAGE+24H       ;material+tables, white's view
TIMER   EQU     VPAGE+28H       ;[2200] the 60 Hz tick count (Poly-88 monitor: 0C00H)
TFRAC   EQU     VPAGE+2AH       ;[8008] TIMER's fraction (1/256 tick): the counted clock
TNODE   EQU     VPAGE+2BH       ;[8008] a node's machine time in 1/256 ticks (2); 0: the clock frozen
SVC     EQU     VPAGE+2DH       ;[2200] ADDMV: C, D, E kept
SVD     EQU     VPAGE+2EH
SVE     EQU     VPAGE+2FH
SCPC    EQU     VPAGE+30H       ;[2200] SCADD/SCSUB: the piece (PUSH PSW)
PSIX    EQU     VPAGE+31H       ;[2200] PSQV: the PSTIX entry
GSLOT   EQU     VPAGE+32H       ;[2200] GEN: the slot (PUSH B)
SRSC    EQU     VPAGE+33H       ;[2200] SEARCH: the child's score (PUSH D), 2
IDSC    EQU     VPAGE+35H       ;[2200] ID2: the score (PUSH H), 2
BKSTRT  EQU     VPAGE+37H       ;[2200] BOOK: the line's start (PUSH H), 2
RFSV    EQU     VPAGE+39H       ;[2200] RFRONT: the entry (PUSH B, PUSH D), 4
RFCNT   EQU     VPAGE+3DH       ;[2200] RFRONT: the count (B:C), 2
VARS    EQU     VPAGE+40H
GFROM   EQU     VARS            ;generator: from square
GCODE   EQU     VARS+1          ;generator: piece
CAPONL  EQU     VARS+2          ;1: captures and queening only
MVPUT   EQU     VARS+3          ;next free move entry
UNDOP   EQU     VARS+5          ;next free undo record
KIL1    EQU     VARS+7          ;killers of this ply (from,to)
KIL2    EQU     VARS+9
ATBY    EQU     VARS+11         ;attacking colour
AKCNT   EQU     VARS+12
AKDIR   EQU     VARS+13
ALPHA   EQU     VARS+14         ;search window (biased)
BETA    EQU     VARS+16
DEPTH   EQU     VARS+18         ;remaining depth
LEGAL   EQU     VARS+19         ;legal moves tried (with DEPTH)
INCHK   EQU     VARS+20         ;1 in check, +80H rest unsorted
PLY     EQU     VARS+21         ;(with INCHK)
MVCUR   EQU     VARS+22         ;current move entry
MVHI    EQU     VARS+24         ;end of this node's moves
NODES   EQU     VARS+26         ;4 bytes
TSTART  EQU     VARS+30
TLIMIT  EQU     VARS+32
ABORT   EQU     VARS+34
ENDG    EQU     VARS+35         ;king table: 08H middle 80H end
MFROM   EQU     VARS+36         ;MAKE: from (8 bytes saved)
MTO     EQU     VARS+37
MFLAG   EQU     VARS+38
MPC     EQU     VARS+39         ;moving piece
MSLOT   EQU     VARS+40
MCAP    EQU     VARS+41         ;captured piece or 0
MCSL    EQU     VARS+42
MCSQ    EQU     VARS+43
MTMP    EQU     VARS+44
PKBEST  EQU     VARS+45
GCRT    EQU     VARS+47
GCBS    EQU     VARS+48
RMLO    EQU     VARS+49         ;root moves
RMHI    EQU     VARS+51
RIDX    EQU     VARS+53
RBI     EQU     VARS+55
RALPHA  EQU     VARS+57
CDEP    EQU     VARS+59
RBEST   EQU     VARS+60         ;chosen move (from,to,flag)
RSC     EQU     VARS+64         ;its score
RDEP    EQU     VARS+66         ;depth completed (0 book)
RKIND   EQU     VARS+67         ;0 search 1 book 2 only move
HUMAN   EQU     VARS+68         ;human's colour (board view)
AUTO    EQU     VARS+69         ;show board after moves
MODE    EQU     VARS+70         ;ticks per move (2)
NPLY    EQU     VARS+72         ;moves in GAME (2)
BOOKOK  EQU     VARS+74         ;game began at the start
PCNT    EQU     VARS+75         ;perft count (4)
INP     EQU     VARS+79         ;parser pointer (2)
PFROM   EQU     VARS+81
PTO     EQU     VARS+82
PPRO    EQU     VARS+83
PSUF    EQU     VARS+84
XMASK   EQU     VARS+85         ;display <-> board squares
TMPW    EQU     VARS+86         ;2
DIGF    EQU     VARS+88
NCAND   EQU     VARS+89
CAND    EQU     VARS+90         ;16 book candidates (2 each)
RAWIN   EQU     VARS+122
RLAST   EQU     VARS+123        ;1: last iteration not complete
SPSAV   EQU     VARS+124        ;2
FUTV    EQU     VARS+126        ;futility bound (2)
FUTON   EQU     VARS+128
RTIME   EQU     VARS+129        ;think time in ticks (2)
RFP     EQU     VARS+131        ;[2200] RFRONT: the source (2)
PRP     EQU     VARS+133        ;[2200] PRD32: the pointer (PUSH H)
PRC     EQU     VARS+134        ;[2200] PRD32: the count (PUSH B)
FNP     EQU     VARS+135        ;[2200] FEN: the line pointer (PUSH H)
GMHL    EQU     VARS+136        ;[8008] GAMEMV: the move entry (PUSH H), 2
TBHL    EQU     VARS+138        ;[8008] TBACK: the input pointer (PUSH H), 2
PSREM   EQU     VARS+140        ;[8008] PRSC/PRTIM: the remainder (PUSH D), 2
ILSV    EQU     VARS+142        ;[8008] GENLEG: ILLEG's result (PUSH PSW)
        ASSERT  ILSV < CONB,"the cells below the console's"
