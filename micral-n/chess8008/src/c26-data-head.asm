.------------------------------------------------------------------------------------------------
. DATA: tables (one page), piece-square tables (two pages), texts, the book; then the work pages
.------------------------------------------------------------------------------------------------
. squares (rank 1 = 0, file a = 0), for the opening book
A1      EQU     00H
B1      EQU     01H
C1      EQU     02H
D1      EQU     03H
E1      EQU     04H
F1      EQU     05H
G1      EQU     06H
H1      EQU     07H
A2      EQU     10H
B2      EQU     11H
C2      EQU     12H
D2      EQU     13H
E2      EQU     14H
F2      EQU     15H
G2      EQU     16H
H2      EQU     17H
A3      EQU     20H
B3      EQU     21H
C3      EQU     22H
D3      EQU     23H
E3      EQU     24H
F3      EQU     25H
G3      EQU     26H
H3      EQU     27H
A4      EQU     30H
B4      EQU     31H
C4      EQU     32H
D4      EQU     33H
E4      EQU     34H
F4      EQU     35H
G4      EQU     36H
H4      EQU     37H
A5      EQU     40H
B5      EQU     41H
C5      EQU     42H
D5      EQU     43H
E5      EQU     44H
F5      EQU     45H
G5      EQU     46H
H5      EQU     47H
A6      EQU     50H
B6      EQU     51H
C6      EQU     52H
D6      EQU     53H
E6      EQU     54H
F6      EQU     55H
G6      EQU     56H
H6      EQU     57H
A7      EQU     60H
B7      EQU     61H
C7      EQU     62H
D7      EQU     63H
E7      EQU     64H
F7      EQU     65H
G7      EQU     66H
H7      EQU     67H
A8      EQU     70H
B8      EQU     71H
C8      EQU     72H
D8      EQU     73H
E8      EQU     74H
F8      EQU     75H
G8      EQU     76H
H8      EQU     77H
. [2200] the texts before the aligned tables (fills what the alignment would leave)
.*** opening book (2026): main lines, from-to pairs,
. 0FFH ends a line, 0FEH the book
BOOKT   DB      E2,E4,E7,E5,G1,F3,B8,C6,F1,B5,A7,A6
        DB      B5,A4,G8,F6,E1,G1,F8,E7,0FFH
        DB      E2,E4,E7,E5,G1,F3,B8,C6,F1,C4,F8,C5
        DB      C2,C3,G8,F6,D2,D4,E5,D4,0FFH
        DB      E2,E4,E7,E5,G1,F3,B8,C6,D2,D4,E5,D4
        DB      F3,D4,G8,F6,0FFH
        DB      E2,E4,E7,E5,G1,F3,G8,F6,F3,E5,D7,D6
        DB      E5,F3,F6,E4,0FFH
        DB      E2,E4,C7,C5,G1,F3,D7,D6,D2,D4,C5,D4
        DB      F3,D4,G8,F6,B1,C3,A7,A6,0FFH
        DB      E2,E4,C7,C5,G1,F3,B8,C6,D2,D4,C5,D4
        DB      F3,D4,G8,F6,B1,C3,E7,E5,0FFH
        DB      E2,E4,C7,C5,G1,F3,E7,E6,D2,D4,C5,D4
        DB      F3,D4,G8,F6,0FFH
        DB      E2,E4,E7,E6,D2,D4,D7,D5,B1,C3,G8,F6
        DB      C1,G5,F8,E7,0FFH
        DB      E2,E4,C7,C6,D2,D4,D7,D5,B1,C3,D5,E4
        DB      C3,E4,C8,F5,0FFH
        DB      E2,E4,D7,D5,E4,D5,D8,D5,B1,C3,D5,A5,0FFH
        DB      E2,E4,G8,F6,E4,E5,F6,D5,D2,D4,D7,D6,0FFH
        DB      E2,E4,D7,D6,D2,D4,G8,F6,B1,C3,G7,G6,0FFH
        DB      D2,D4,D7,D5,C2,C4,E7,E6,B1,C3,G8,F6
        DB      C1,G5,F8,E7,0FFH
        DB      D2,D4,D7,D5,C2,C4,C7,C6,G1,F3,G8,F6
        DB      B1,C3,D5,C4,0FFH
        DB      D2,D4,G8,F6,C2,C4,E7,E6,B1,C3,F8,B4
        DB      E2,E3,E8,G8,0FFH
        DB      D2,D4,G8,F6,C2,C4,G7,G6,B1,C3,F8,G7
        DB      E2,E4,D7,D6,G1,F3,E8,G8,0FFH
        DB      D2,D4,G8,F6,C2,C4,E7,E6,G1,F3,B7,B6,0FFH
        DB      D2,D4,D7,D5,G1,F3,G8,F6,C2,C4,E7,E6
        DB      B1,C3,F8,E7,0FFH
        DB      C2,C4,E7,E5,B1,C3,G8,F6,G1,F3,B8,C6,0FFH
        DB      G1,F3,D7,D5,D2,D4,G8,F6,C2,C4,E7,E6,0FFH
        DB      0FEH
. [2200] the book and the first texts before the aligned tables; the other texts after the piece-square tables (the image a page shorter)
. texts (1979, 2026, 2200)
H0B6D   DB      0CH,'MicroChess          (C) 1977.',13
H0B93   DB      'By P. Jennings & T. O',27H,'Brien.',13
H0BB9   DB      '------------------------------',13
H0BDF   DB      'Which mode ? (S,B,N,L,X) ',13
H0BF5   DB      'Do you want WHITE ? (Y,N) ',13
H0C10   DB      'CMD: ',13
H0C23   DB      'Input error.',13
H0C30   DB      'CHECKMATE - YOU WIN!!!',13
H0C47   DB      'Play again ? (Y,N) ',13
H0C5B   DB      'Thanks for the game. MicroChess.',13
H0C7E   DB      'You resigned - I WIN!!!',13
H0C96   DB      '  CHECKMATE - I WIN!!!!',13
H0CAE   DB      ' CHECK!',13
H0CB6   DB      '+------ MicroChess -------+',13
H0CEE   DB      '+------ Challenger -------+',13
.*** texts (2026) ***
EDTXT1  DB      'Completed edition of 2026-12-01:',13
EDTXT2  DB      'not a 1970s original.',13
COLDIG  DB      '  0  1  2  3  4  5  6  7',13
        ALIGN   256
TABLES  EQU     *
TABPG   EQU     HI(TABLES)
. small tables (2026); kept inside page 20H
DIRS    DB      01H,0FFH,10H,0F0H       ;rook (MOVEX, 1977)
        DB      11H,0FH,0EFH,0F1H       ;bishop
        DB      0
KNOFF   DB      21H,1FH,12H,0EH,0F2H,0EEH,0E1H,0DFH,0
. per piece type: table offset, page, material (2)
PSTIX   DB      0,0,0,0                 ;-
        DB      0,PSTH,100,0             ;1 P   100
        DB      8,PSTH,40H,1             ;2 N   320
        DB      8,PSTH+1,0,0               ;3 K (EVAL)
        DB      0,0,0,0                 ;-
        DB      80H,PSTH,4AH,1           ;5 B   330
        DB      88H,PSTH,0F4H,1          ;6 R   500
        DB      0,PSTH+1,84H,3             ;7 Q   900
GTAB    DW      GPAWN,GKNI,GKING,0,GBIS,GROOK,GQUEEN
PLET    DB      ' PNK BRQ'              ;letters by type
. castling rights lost when a move touches a square
CRTAB   DB      A1,0FDH,E1,0FCH,H1,0FEH
        DB      A8,0F7H,E8,0F3H,H8,0FBH,0FFH
. start position: piece, square (white; black mirrored)
SETUP   DB      3,E1,7,D1,6,A1,6,H1,5,C1,5,F1,2,B1,2,G1
        DB      1,A2,1,B2,1,C2,1,D2,1,E2,1,F2,1,G2,1,H2
CRCHK   DB      1,H1,6,1,E1,3,2,A1,6,2,E1,3
        DB      4,H8,0EH,4,E8,0BH,8,A8,0EH,8,E8,0BH,0
        ASSERT  HI(*-1) = TABPG,"the small tables on one page"
. [2200] texts in the small tables' page's free bytes (the image a page shorter)
TXCOPY  DB      'Copyright 1976 Peter Jennings',13   ;[8008] the dialogue: 32 columns
TXCOP2  DB      'benlo.com (MIT licence)',13
TXPORT  DB      'Micral N port, 2026 ed. H=help',13
TXOO    DB      'O-O',13
TXOOO   DB      'O-O-O',13
        ASSERT  HI(*-1) = TABPG,"the texts on the tables' page"
        ALIGN   256
. piece-square tables (Michniewski), 0x88 layout
PST     DS      0
        DB      0,0,0,0,0,0,0,0 ;P 1
        DB      -50,-40,-30,-30,-30,-30,-40,-50 ;N 1
        DB      5,10,10,-20,-20,10,10,5 ;P 2
        DB      -40,-20,0,5,5,0,-20,-40 ;N 2
        DB      5,-5,-10,0,0,-10,-5,5   ;P 3
        DB      -30,5,10,15,15,10,5,-30 ;N 3
        DB      0,0,0,20,20,0,0,0       ;P 4
        DB      -30,0,15,20,20,15,0,-30 ;N 4
        DB      5,5,10,25,25,10,5,5     ;P 5
        DB      -30,5,15,20,20,15,5,-30 ;N 5
        DB      10,10,20,30,30,20,10,10 ;P 6
        DB      -30,0,10,15,15,10,0,-30 ;N 6
        DB      50,50,50,50,50,50,50,50 ;P 7
        DB      -40,-20,0,0,0,0,-20,-40 ;N 7
        DB      0,0,0,0,0,0,0,0 ;P 8
        DB      -50,-40,-30,-30,-30,-30,-40,-50 ;N 8
        DB      -20,-10,-10,-10,-10,-10,-10,-20 ;B 1
        DB      0,0,0,5,5,0,0,0 ;R 1
        DB      -10,5,0,0,0,0,5,-10     ;B 2
        DB      -5,0,0,0,0,0,0,-5       ;R 2
        DB      -10,10,10,10,10,10,10,-10       ;B 3
        DB      -5,0,0,0,0,0,0,-5       ;R 3
        DB      -10,0,10,10,10,10,0,-10 ;B 4
        DB      -5,0,0,0,0,0,0,-5       ;R 4
        DB      -10,5,5,10,10,5,5,-10   ;B 5
        DB      -5,0,0,0,0,0,0,-5       ;R 5
        DB      -10,0,5,10,10,5,0,-10   ;B 6
        DB      -5,0,0,0,0,0,0,-5       ;R 6
        DB      -10,0,0,0,0,0,0,-10     ;B 7
        DB      5,10,10,10,10,10,10,5   ;R 7
        DB      -20,-10,-10,-10,-10,-10,-10,-20 ;B 8
        DB      0,0,0,0,0,0,0,0 ;R 8
        DB      -20,-10,-10,-5,-5,-10,-10,-20   ;Q 1
        DB      20,30,10,0,0,10,30,20   ;K 1
        DB      -10,0,5,0,0,0,0,-10     ;Q 2
        DB      20,20,0,0,0,0,20,20     ;K 2
        DB      -10,5,5,5,5,5,0,-10     ;Q 3
        DB      -10,-20,-20,-20,-20,-20,-20,-10 ;K 3
        DB      0,0,5,5,5,5,0,-5        ;Q 4
        DB      -20,-30,-30,-40,-40,-30,-30,-20 ;K 4
        DB      -5,0,5,5,5,5,0,-5       ;Q 5
        DB      -30,-40,-40,-50,-50,-40,-40,-30 ;K 5
        DB      -10,0,5,5,5,5,0,-10     ;Q 6
        DB      -30,-40,-40,-50,-50,-40,-40,-30 ;K 6
        DB      -10,0,0,0,0,0,0,-10     ;Q 7
        DB      -30,-40,-40,-50,-50,-40,-40,-30 ;K 7
        DB      -20,-10,-10,-5,-5,-10,-10,-20   ;Q 8
        DB      -30,-40,-40,-50,-50,-40,-40,-30 ;K 8
        DB      -50,-30,-30,-30,-30,-30,-30,-50 ;KE 1
        DB      0,0,0,0,0,0,0,0 ;- 1
        DB      -30,-30,0,0,0,0,-30,-30 ;KE 2
        DB      0,0,0,0,0,0,0,0 ;- 2
        DB      -30,-10,20,30,30,20,-10,-30     ;KE 3
        DB      0,0,0,0,0,0,0,0 ;- 3
        DB      -30,-10,30,40,40,30,-10,-30     ;KE 4
        DB      0,0,0,0,0,0,0,0 ;- 4
        DB      -30,-10,30,40,40,30,-10,-30     ;KE 5
        DB      0,0,0,0,0,0,0,0 ;- 5
        DB      -30,-10,20,30,30,20,-10,-30     ;KE 6
        DB      0,0,0,0,0,0,0,0 ;- 6
        DB      -30,-20,-10,0,0,-10,-20,-30     ;KE 7
        DB      0,0,0,0,0,0,0,0 ;- 7
        DB      -50,-40,-30,-20,-20,-30,-40,-50 ;KE 8
        DB      0,0,0,0,0,0,0,0 ;- 8
.
PSTH    EQU     HI(PST)
        ASSERT  * = PST+512,"two pages"
TXSTAL  DB      'STALEMATE - DRAW.',13
TXD50   DB      'DRAW - THE 50 MOVES RULE.',13
TXDREP  DB      'DRAW - THREEFOLD REPETITION.',13
TXDMAT  DB      'DRAW - NOT ENOUGH MATERIAL.',13
TXILL   DB      'Illegal move.',13
TXMC    DB      'MC : ',13
TXDEP   DB      '  d',13             ;[8008] the dialogue: 32 columns
TXNOD   DB      ', n ',13
TXSEC   DB      ' s, ',13
TXBOOK  DB      '  (opening book)',13
TXONLY  DB      '  (only move)',13
TXMATE  DB      'mate',13
TXPART  DB      '+',13
TXNODES DB      ' nodes, ',13
TXS     DB      ' s',13
TXFULL  DB      'Game too long.',13
TXHELP  DB      'Moves: 64-44 or E2E4, O-O, O-O-O',13   ;[8008] lines of at most 32 (the dialogue)
        DB      'M after a move: no reply.',13
        DB      'Promote: 16-06=N or E7E8N.',13
        DB      'Commands, then END OF LINE:',13
        DB      'G you move  D board  E exchange',13
        DB      'S speed  B take back  R resign',13
        DB      'A/N board on/off  P n perft',13
        DB      'F fen, .P = a black pawn',13
        DB      0
