; CHESS 5100 in PALM machine code (2026, MIT licence). Source for tools/palmpp.py, then the PALM assembler.
; Started by IBM's DCP1: C CMD 8 (tape file to storage at X'1000'), BR MEM@ 1000 (MIM5100 pp. 3-21, 3-26).
;
; Registers: R0 instruction address, R1 link (written by every jump not taken: never data), R2 return address,
; R15 stack pointer (grows down, R15 = next free halfword), R12 = board page (lo X'28'), R11 = side (lo 0 or 8).
; Board: X'2800'-X'2877', a 10x12 mailbox, a1 = 21, h8 = 98; 0 empty, 1-6 P N B R Q K white, 9-14 black, X'FF' off.
; A square pointer has hi = X'28', lo = the square; after adding a direction (a byte, negative as 256-d) the hi
; byte is put back with LTH Rx,R12.
; Move entry, 4 bytes: from, to, flags (bits 0-2 promotion piece, X'10' double step, X'20' castling,
; X'40' en passant), order score.

BOARD   EQU   X'2800'
VARS    EQU   X'2880'
SIDE    EQU   X'2880'          ; byte: 0 white, 8 black (the side to move)
EPSQ    EQU   X'2881'          ; byte: en passant square or 0
CASTLE  EQU   X'2882'          ; byte: 1 WK, 2 WQ, 4 BK, 8 BQ
KSQ     EQU   X'2884'          ; bytes: KSQ+0 white king square, KSQ+8 black king square
MSP     EQU   X'2890'          ; word: move stack write pointer
UNDOP   EQU   X'2892'          ; word: undo stack pointer
NODES   EQU   X'2894'          ; word, word: perft count (high word first)
PDEPTH  EQU   X'2898'          ; byte: perft depth
CAPONLY EQU   X'2899'          ; byte: 1 = generate captures (and queening) only
EVAL    EQU   X'289A'          ; word: material + position, White's view
DTMP    EQU   X'289C'          ; word: scratch
PLY     EQU   X'289E'          ; byte: the search ply
MODE    EQU   X'289F'          ; byte: 0 perft, 1 search (host harness)
RESULT  EQU   X'28A0'          ; word: the value SEARCH returns
BESTF   EQU   X'28A2'          ; bytes: the root's best move: from, to, flags
BESTT   EQU   X'28A3'
BESTFL  EQU   X'28A4'
BESTS   EQU   X'28A6'          ; word: its value
CMASK   EQU   X'2900'          ; 120 bytes: castling rights kept when a move touches the square
MOVES   EQU   X'3100'          ; the move stack
UNDO    EQU   X'3900'          ; the undo stack, 16 bytes a ply
FRAMES  EQU   X'3A00'          ; search frames, 16 bytes a ply: 0 alpha, 2 beta, 4 best, 6 first, 8 end,
;                                10 current move, 12 depth, 13 legal moves, 14 quiescence flag
STACK   EQU   X'3FFE'          ; the call stack's first halfword
MATE    EQU   30000
INF     EQU   32000

        ORG   X'1000'
START   JMP   GAME             ; BR MEM@ 1000 starts the game
ENTRY    LDHI  R15,R0,+2   ; the host harness's entry (perft / search)
        DW    STACK
         LDHI  R2,R0,+2
        DW    PP1
        JMP   INIT
PP1
        JMP   MAIN

; INIT: the castling masks: X'FF' everywhere, the six rook and king squares clear their rights
INIT     LDHI  R9,R0,+2
        DW    CMASK
        EMIT  R8,120
        EMIT  R13,X'FF'
IN1     STBI  R13,R9,+1
        SUBI  R8,0
         JNO   R8
        JR    IN1
         LDHI  R9,R0,+2
        DW    CMASK+21
        EMIT  R13,X'FD'
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CMASK+25
        EMIT  R13,X'FC'
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CMASK+28
        EMIT  R13,X'FE'
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CMASK+91
        EMIT  R13,X'F7'
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CMASK+95
        EMIT  R13,X'F3'
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CMASK+98
        EMIT  R13,X'FB'
        STBI  R13,R9
         MOVE  R0,R2

; ---------------------------------------------------------------------------------------------------------
; Direction tables (bytes): knight 8, king and queen 8 (diagonals first, then orthogonals), so bishop = the
; first 4 of KINGD and rook = the last 4.
KNIGHTD DB    256-21,256-19,256-12,256-8,8,12,19,21
KINGD   DB    256-11,256-9,9,11,256-10,256-1,1,10
        EVEN

; ---------------------------------------------------------------------------------------------------------
; GEN: the pseudo-legal moves of SIDE, appended at MSP (MSP moves on). CAPONLY = 1: captures and queening only.
; Uses R3-R14 (R12 board page, R11 side are set here). Keeps R2 on the stack.
GEN      STHI  R2,R15,-2
         LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9           ; R11 lo = side
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R10,R9           ; R10 = move write pointer
        EMIT  R3,21            ; from = a1
        LTH   R3,R12
GLOOP   LDBI  R5,R3            ; R5 = piece on the from square
         JSB   R5
        JR    GNEXTSQ
         JSN   R5
        JR    GNEXTSQ
        MOVE  R9,R5
        XOR   R9,R11
        EMIT  R13,X'08'
         JNOM  R9,R13   ; not the side's piece
        JR    GNEXTSQ
        MOVE  R9,R5
        CLRI  R9,X'F8'         ; R9 = piece type 1-6
        EMIT  R13,1
         JEQ   R9,R13
        JR    PP2
        JMP   GPAWN
PP2
        EMIT  R13,2
         JEQ   R9,R13
        JR    PP3
        JMP   GKNIGHT
PP3
        EMIT  R13,6
         JEQ   R9,R13
        JR    PP4
        JMP   GKING
PP4
        EMIT  R13,3
         JEQ   R9,R13
        JR    PP5
        JMP   GBISHOP
PP5
        EMIT  R13,4
         JEQ   R9,R13
        JR    PP6
        JMP   GROOK
PP6
        JMP   GQUEEN
GNEXTSQ MVP1  R3,R3
        EMIT  R13,99
         JHE   R3,R13
        JR    GLOOP
         LDHI  R9,R0,+2
        DW    MSP
        STHI  R10,R9
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; the steppers: R7 = direction table, R8 = count
GKNIGHT  LDHI  R7,R0,+2
        DW    KNIGHTD
        EMIT  R8,8
        JMP   GSTEP
GKING    LDHI  R7,R0,+2
        DW    KINGD
        EMIT  R8,8
         LDHI  R2,R0,+2
        DW    PP7
        JMP   GSTEPS
PP7
        JMP   GCASTLE
GSTEP    LDHI  R2,R0,+2
        DW    PP8
        JMP   GSTEPS
PP8
        JMP   GNEXTSQ
; GSTEPS: one step in each of R8 directions from R3 (R7 table); returns to R2 (R2 saved by the caller's CALL)
GSTEPS   STHI  R2,R15,-2
GST1    LDBI  R9,R7,+1         ; direction
        MOVE  R4,R3
        ADD   R4,R9
        LTH   R4,R12
        LDBI  R6,R4            ; target
         JSN   R6
        JR    GST2
         JSB   R6
        JR    GSTQ
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
         JSM   R9,R13   ; own piece
        JR    GST2
         LDHI  R2,R0,+2
        DW    PP9
        JMP   ADDCAP
PP9
        JR    GST2
GSTQ     LDHI  R2,R0,+2
        DW    PP10
        JMP   ADDQUIET
PP10
GST2    SUBI  R8,0
         JNO   R8
        JR    GST1
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; the sliders: R7 = table, R8 = count
GBISHOP  LDHI  R7,R0,+2
        DW    KINGD
        EMIT  R8,4
        JR    GSLIDE
GROOK    LDHI  R7,R0,+2
        DW    KINGD+4
        EMIT  R8,4
        JR    GSLIDE
GQUEEN   LDHI  R7,R0,+2
        DW    KINGD
        EMIT  R8,8
GSLIDE  LDBI  R14,R7,+1        ; R14 = direction
        MOVE  R4,R3
GSL1    ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
         JSN   R6
        JR    GSL3
         JSB   R6
        JR    GSL2
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
         JSM   R9,R13   ; own piece: stop
        JR    GSL3
         LDHI  R2,R0,+2
        DW    PP11
        JMP   ADDCAP
PP11
        JR    GSL3
GSL2     LDHI  R2,R0,+2
        DW    PP12
        JMP   ADDQUIET
PP12
        JR    GSL1
GSL3    SUBI  R8,0
         JNO   R8
        JR    GSLIDE
        JMP   GNEXTSQ

; ADDQUIET / ADDCAP: the move R3 -> R4 (flags 0); ADDCAP scores it by the victim R6 and the mover R5.
ADDQUIET LDHI  R9,R0,+2
        DW    CAPONLY
        LDBI  R9,R9
         JNO   R9
        JR    ADQ9
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
        STBI  R9,R10,+1
ADQ9     MOVE  R0,R2
ADDCAP  STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
        MOVE  R9,R6            ; score: 128 + 16 x victim type + (8 - mover type)
        CLRI  R9,X'F8'
        ROTR  R9,4             ; x 16 (rotate right 4 of a value below 16)
        SETI  R9,X'88'
        MOVE  R13,R5
        CLRI  R13,X'F8'
        SUB   R9,R13
        STBI  R9,R10,+1
         MOVE  R0,R2

; the pawn: forward 10 (white) or -10 (black); start rank 3x (white) / 8x (black); last rank 9x / 2x
GPAWN   EMIT  R14,10
        EMIT  R13,8
         JEQ   R11,R13
        JR    GP1
        EMIT  R14,256-10
GP1     MOVE  R4,R3
        ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
         JNO   R6   ; blocked
        JR    GPCAPS
         LDHI  R2,R0,+2   ; R9 = 1 if R4 is on the last rank
        DW    PP13
        JMP   PROMOK
PP13
         JSB   R9
        JR    GP2
         LDHI  R2,R0,+2   ; queening even in CAPONLY
        DW    PP14
        JMP   ADDPROMO
PP14
        JR    GPCAPS
GP2      LDHI  R2,R0,+2
        DW    PP15
        JMP   ADDQUIET
PP15
         LDHI  R2,R0,+2   ; R9 = 1 if R3 is on the start rank
        DW    PP16
        JMP   STARTRK
PP16
         JSB   R9
        JR    GPCAPS
        ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
         JNO   R6
        JR    GPCAPS
         LDHI  R9,R0,+2
        DW    CAPONLY
        LDBI  R9,R9
         JNO   R9
        JR    GPCAPS
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,X'10'         ; double step
        STBI  R9,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
GPCAPS  EMIT  R7,1             ; the two diagonals: forward -1 and +1
         LDHI  R2,R0,+2
        DW    PP17
        JMP   GPC
PP17
        EMIT  R7,256-1
         LDHI  R2,R0,+2
        DW    PP18
        JMP   GPC
PP18
        JMP   GNEXTSQ
; GPC: the pawn capture towards forward (R14) + R7
GPC      STHI  R2,R15,-2
        MOVE  R4,R3
        ADD   R4,R14
        LTH   R4,R12
        ADD   R4,R7
        LTH   R4,R12
        LDBI  R6,R4
         JSN   R6
        JR    GPC9
         JSB   R6
        JR    GPCEP
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
         JSM   R9,R13   ; own piece
        JR    GPC9
         LDHI  R2,R0,+2
        DW    PP19
        JMP   PROMOK
PP19
         JSB   R9
        JR    GPC1
         LDHI  R2,R0,+2
        DW    PP20
        JMP   ADDPROMO
PP20
        JR    GPC9
GPC1     LDHI  R2,R0,+2
        DW    PP21
        JMP   ADDCAP
PP21
        JR    GPC9
GPCEP    LDHI  R9,R0,+2
        DW    EPSQ
        LDBI  R9,R9
         JSB   R9
        JR    GPC9
         JEQ   R9,R4
        JR    GPC9
        STBI  R3,R10,+1        ; en passant: scored as a pawn capture
        STBI  R4,R10,+1
        EMIT  R9,X'40'
        STBI  R9,R10,+1
        EMIT  R9,X'9F'
        STBI  R9,R10,+1
GPC9     MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; PROMOK: R9 = 1 when lo R4 is on rank 8 (91-98) or rank 1 (21-28)
PROMOK  EMIT  R9,0
        EMIT  R13,90
         JLE   R4,R13
        JR    PRK1
        EMIT  R13,29
         JLO   R4,R13
        JR    PRK9
PRK1    EMIT  R9,1
PRK9     MOVE  R0,R2
; STARTRK: R9 = 1 when R3 is on rank 2 (white, 31-38) or rank 7 (black, 81-88)
STARTRK EMIT  R9,0
        EMIT  R6,8
         JHL   R11,R6
        JR    STK2
        EMIT  R6,30
         JHI   R3,R6
        JR    STK9
        EMIT  R6,39
         JLO   R3,R6
        JR    STK9
        EMIT  R9,1
         MOVE  R0,R2
STK2    EMIT  R6,80
         JHI   R3,R6
        JR    STK9
        EMIT  R6,89
         JLO   R3,R6
        JR    STK9
        EMIT  R9,1
STK9     MOVE  R0,R2
; ADDPROMO: four moves R3 -> R4 promoting to Q (score 255), N, R, B
ADDPROMO STHI  R2,R15,-2
        EMIT  R13,5
        EMIT  R9,255
         LDHI  R2,R0,+2
        DW    PP22
        JMP   ADDP1
PP22
        EMIT  R13,2
        EMIT  R9,0
         LDHI  R2,R0,+2
        DW    PP23
        JMP   ADDP1
PP23
        EMIT  R13,4
         LDHI  R2,R0,+2
        DW    PP24
        JMP   ADDP1
PP24
        EMIT  R13,3
         LDHI  R2,R0,+2
        DW    PP25
        JMP   ADDP1
PP25
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
ADDP1   STBI  R3,R10,+1
        STBI  R4,R10,+1
        STBI  R13,R10,+1
        STBI  R9,R10,+1
         MOVE  R0,R2

; castling: the king on its square, the right, empty squares, the king and the crossed square not attacked
GCASTLE  LDHI  R9,R0,+2
        DW    CAPONLY
        LDBI  R9,R9
         JSB   R9
        JR    PP26
        JMP   GNEXTSQ
PP26
         LDHI  R9,R0,+2
        DW    CASTLE
        LDBI  R14,R9           ; R14 = rights
        EMIT  R9,25            ; e1
        EMIT  R13,8
         JEQ   R11,R13
        JR    GC1
        EMIT  R9,95            ; e8
        ROTR  R14,1            ; the black rights to bits 0-1 (rotate right 2)
        ROTR  R14,1
GC1      JHL   R3,R9
        JR    PP27
        JMP   GNEXTSQ
PP27
        MOVE  R9,R14
        CLRI  R9,X'FC'
         JNO   R9   ; no right left
        JR    PP28
        JMP   GNEXTSQ
PP28
         LDHI  R2,R0,+2   ; R9 = 1 if the side's king is attacked
        DW    PP29
        JMP   INCHECK
PP29
         JSB   R9
        JR    PP30
        JMP   GNEXTSQ
PP30
        EMIT  R9,1
         JSM   R14,R9   ; no king's side right
        JR    GC5
        MOVE  R4,R3
        MVP1  R4,R4
        LDBI  R6,R4
         JNO   R6
        JR    GC5
        MVP1  R4,R4
        LDBI  R6,R4
         JNO   R6
        JR    GC5
        MOVE  R4,R3            ; the crossed square f1/f8 not attacked
        MVP1  R4,R4
         LDHI  R2,R0,+2
        DW    PP31
        JMP   ATTBYOPP
PP31
         JNO   R9
        JR    GC5
        MOVE  R4,R3
        MVP2  R4,R4
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,X'20'
        STBI  R9,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
GC5     EMIT  R9,2
         JNOM  R14,R9   ; no queen's side right
        JR    PP32
        JMP   GNEXTSQ
PP32
        MOVE  R4,R3
        MVM1  R4,R4
        LDBI  R6,R4
         JSB   R6
        JR    PP33
        JMP   GNEXTSQ
PP33
        MVM1  R4,R4
        LDBI  R6,R4
         JSB   R6
        JR    PP34
        JMP   GNEXTSQ
PP34
        MVM1  R4,R4
        LDBI  R6,R4
         JSB   R6
        JR    PP35
        JMP   GNEXTSQ
PP35
        MOVE  R4,R3
        MVM1  R4,R4
         LDHI  R2,R0,+2
        DW    PP36
        JMP   ATTBYOPP
PP36
         JSB   R9
        JR    PP37
        JMP   GNEXTSQ
PP37
        MOVE  R4,R3
        MVM2  R4,R4
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,X'20'
        STBI  R9,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
        JMP   GNEXTSQ

; ---------------------------------------------------------------------------------------------------------
; INCHECK: R9 = 1 if the king of side R11 is attacked by the other side. ATTBYOPP: R9 = 1 if square R4 is
; attacked by the side other than R11. Both keep R3, R4, R5, R7, R8, R10, R11, R12, R14; use R6, R9, R13 and
; the stack.
INCHECK  STHI  R4,R15,-2
         LDHI  R4,R0,+2
        DW    KSQ
        ADD   R4,R11
        LDBI  R4,R4
        LTH   R4,R12
         STHI  R2,R15,-2
         LDHI  R2,R0,+2
        DW    PP38
        JMP   ATTBYOPP
PP38
         MVP2  R15,R15
        LDHI  R2,R15
         MVP2  R15,R15
        LDHI  R4,R15
         MOVE  R0,R2
ATTBYOPP STHI  R2,R15,-2
         STHI  R3,R15,-2
         STHI  R7,R15,-2
         STHI  R8,R15,-2
         STHI  R14,R15,-2
        MOVE  R13,R11          ; R13 = the attacker's colour bit
        EMIT  R6,8
        XOR   R13,R6
        ; knights
         LDHI  R7,R0,+2
        DW    KNIGHTD
        EMIT  R8,8
        MOVE  R14,R13
        SETI  R14,2            ; an attacking knight
AT1     LDBI  R9,R7,+1
        MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
         JEQ   R6,R14
        JR    PP39
        JMP   ATYES
PP39
        SUBI  R8,0
         JNO   R8
        JR    AT1
        ; king and sliders: 8 directions
         LDHI  R7,R0,+2
        DW    KINGD
        EMIT  R8,8
AT2     LDBI  R9,R7,+1         ; direction
        MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
        MOVE  R14,R13
        SETI  R14,6
         JEQ   R6,R14   ; the king next to it
        JR    PP40
        JMP   ATYES
PP40
AT3      JNO   R6
        JR    AT4
        ADD   R3,R9            ; slide over empty squares
        LTH   R3,R12
        LDBI  R6,R3
        JR    AT3
AT4     MOVE  R14,R13
        SETI  R14,5
         JEQ   R6,R14   ; queen
        JR    PP41
        JMP   ATYES
PP41
        MOVE  R14,R13
        SETI  R14,3            ; bishop on the first four (diagonal) directions
        EMIT  R9,4
         JLE   R8,R9
        JR    AT5
        MOVE  R14,R13
        SETI  R14,4
AT5      JEQ   R6,R14
        JR    PP42
        JMP   ATYES
PP42
        SUBI  R8,0
         JSB   R8
        JR    PP43
        JMP   AT2
PP43
        ; pawns: a white attacker stands at s-9 / s-11, a black one at s+9 / s+11
        MOVE  R14,R13
        SETI  R14,1
        EMIT  R9,256-9
        EMIT  R7,256-11
         JSB   R13
        JR    AT6
        EMIT  R9,9
        EMIT  R7,11
AT6     MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
         JEQ   R6,R14
        JR    PP44
        JMP   ATYES
PP44
        MOVE  R3,R4
        ADD   R3,R7
        LTH   R3,R12
        LDBI  R6,R3
         JEQ   R6,R14
        JR    PP45
        JMP   ATYES
PP45
        EMIT  R9,0
        JR    ATRET
ATYES   EMIT  R9,1
ATRET    MVP2  R15,R15
        LDHI  R14,R15
         MVP2  R15,R15
        LDHI  R8,R15
         MVP2  R15,R15
        LDHI  R7,R15
         MVP2  R15,R15
        LDHI  R3,R15
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; ---------------------------------------------------------------------------------------------------------
; MAKE: the move at R10 (4 bytes). Saves an undo record at UNDOP (16 bytes) and moves UNDOP on; flips SIDE.
; Undo record: 0 from, 1 to, 2 flags, 3 captured piece, 4 captured square, 5 old EPSQ, 6 old CASTLE, 7 moved
; piece, 8-9 old EVAL, 10 old KSQ of the mover. Uses R3-R9, R13, R14; R10 kept; R11, R12 set.
MAKE     STHI  R2,R15,-2
         LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
         LDHI  R13,R0,+2
        DW    UNDOP
        LDHI  R14,R13          ; R14 = undo record
        MOVE  R9,R10
        LDBI  R3,R9,+1         ; from
        LDBI  R4,R9,+1         ; to
        LDBI  R7,R9            ; flags
        STBI  R3,R14,+1
        STBI  R4,R14,+1
        STBI  R7,R14,+1
        LTH   R3,R12
        LTH   R4,R12
        LDBI  R5,R3            ; moved piece
        LDBI  R6,R4            ; captured piece (0 if none)
        MOVE  R8,R4            ; captured square
        EMIT  R9,X'40'
         JSM   R7,R9
        JR    MK1
        EMIT  R9,10            ; en passant: the pawn behind the target square
         JSB   R11
        JR    MKEP
        EMIT  R9,256-10
MKEP    MOVE  R8,R4
        SUB   R8,R9
        LTH   R8,R12
        LDBI  R6,R8
        EMIT  R9,0
        STBI  R9,R8
MK1     STBI  R6,R14,+1        ; captured piece
        STBI  R8,R14,+1        ; captured square
         LDHI  R9,R0,+2
        DW    EPSQ
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old EPSQ
        EMIT  R13,0
        STBI  R13,R9           ; EPSQ = 0
         LDHI  R9,R0,+2
        DW    CASTLE
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old CASTLE
        STBI  R5,R14,+1        ; moved piece
         LDHI  R9,R0,+2
        DW    EVAL
        LDHI  R13,R9
        STHI  R13,R14,+2       ; old EVAL
         LDHI  R9,R0,+2
        DW    KSQ
        ADD   R9,R11
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old king square
        ADDI  R14,4            ; to the record's end (16 bytes)
         LDHI  R9,R0,+2
        DW    UNDOP
        STHI  R14,R9
        ; the board
        MOVE  R9,R5
        MOVE  R13,R7
        CLRI  R13,X'F8'
         JSB   R13
        JR    MK2
        MOVE  R9,R13           ; promotion: the new piece in the side's colour
        ORB   R9,R11
MK2     STBI  R9,R4
        EMIT  R9,0
        STBI  R9,R3
         LDHI  R2,R0,+2
        DW    PP46
        JMP   EVALMV
PP46
        ; the king: its square, and the rook when castling
        MOVE  R9,R5
        CLRI  R9,X'F8'
        EMIT  R13,6
         JEQ   R9,R13
        JR    MK4
         LDHI  R9,R0,+2
        DW    KSQ
        ADD   R9,R11
        STBI  R4,R9
        EMIT  R9,X'20'
         JSM   R7,R9
        JR    MK4
        MOVE  R8,R4            ; castling: rook from h (to+1) to f (to-1), or from a (to-2) to d (to+1)
        MVP1  R8,R8
        MOVE  R9,R4
        MVM1  R9,R9
         JLE   R4,R3
        JR    MK3
        MOVE  R8,R4
        MVM2  R8,R8
        MOVE  R9,R4
        MVP1  R9,R9
MK3     LDBI  R13,R8
        STBI  R13,R9
        EMIT  R13,0
        STBI  R13,R8
MK4     EMIT  R9,X'10'         ; double step: the en passant square between
         JSM   R7,R9
        JR    MK5
        MOVE  R9,R3
        ADD   R9,R4
        SHFTR R9,1
         LDHI  R13,R0,+2
        DW    EPSQ
        STBI  R9,R13
MK5      LDHI  R9,R0,+2   ; rights: AND the masks of both squares
        DW    CMASK
        ORB   R9,R3
        LDBI  R8,R9
         LDHI  R9,R0,+2
        DW    CMASK
        ORB   R9,R4
        LDBI  R6,R9
        AND   R8,R6
         LDHI  R9,R0,+2
        DW    CASTLE
        LDBI  R6,R9
        AND   R6,R8
        STBI  R6,R9
         LDHI  R9,R0,+2   ; the other side to move
        DW    SIDE
        EMIT  R13,8
        XOR   R11,R13
        STBI  R11,R9
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; UNMAKE: takes back the last move made (the undo record before UNDOP).
UNMAKE   LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R13,R0,+2
        DW    UNDOP
        LDHI  R14,R13
        SUBI  R14,15           ; back 16 bytes
        STHI  R14,R13
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
        STBI  R11,R9           ; the mover again
        LDBI  R3,R14,+1        ; from
        LDBI  R4,R14,+1        ; to
        LDBI  R7,R14,+1        ; flags
        LTH   R3,R12
        LTH   R4,R12
        LDBI  R6,R14,+1        ; captured piece
        LDBI  R8,R14,+1        ; captured square
        LTH   R8,R12
        LDBI  R9,R14,+1
         LDHI  R13,R0,+2
        DW    EPSQ
        STBI  R9,R13
        LDBI  R9,R14,+1
         LDHI  R13,R0,+2
        DW    CASTLE
        STBI  R9,R13
        LDBI  R5,R14,+1        ; moved piece
        LDHI  R9,R14,+2
         LDHI  R13,R0,+2
        DW    EVAL
        STHI  R9,R13
        LDBI  R9,R14,+1        ; old king square
         LDHI  R13,R0,+2
        DW    KSQ
        ADD   R13,R11
        STBI  R9,R13
        STBI  R5,R3            ; the piece back
        EMIT  R9,0
        STBI  R9,R4
        STBI  R6,R8            ; the captured piece back (en passant: its own square)
        EMIT  R9,X'20'         ; castling: the rook back
         JSM   R7,R9
        JR    UM9
        MOVE  R8,R4
        MVP1  R8,R8
        MOVE  R9,R4
        MVM1  R9,R9
         JLE   R4,R3
        JR    UM3
        MOVE  R8,R4
        MVM2  R8,R8
        MOVE  R9,R4
        MVP1  R9,R9
UM3     LDBI  R13,R9
        STBI  R13,R8
        EMIT  R13,0
        STBI  R13,R9
UM9      MOVE  R0,R2

; ---------------------------------------------------------------------------------------------------------
; PERFT: NODES = the number of legal move sequences of PDEPTH plies from the position.
PERFT    STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    MSP
         LDHI  R13,R0,+2
        DW    MOVES
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    UNDOP
         LDHI  R13,R0,+2
        DW    UNDO
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    CAPONLY
        EMIT  R13,0
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    PDEPTH
        LDBI  R8,R9
         LDHI  R2,R0,+2
        DW    PP47
        JMP   PF
PP47
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; PF: R8 = plies left (>= 1)
PF       STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R10,R9           ; the first move of this ply
         STHI  R10,R15,-2   ; kept to free the ply's moves at the end
         STHI  R10,R15,-2   ; the current move
         STHI  R8,R15,-2
         LDHI  R2,R0,+2
        DW    PP48
        JMP   GEN
PP48
         MVP2  R15,R15
        LDHI  R8,R15
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R13,R9
         STHI  R13,R15,-2   ; the end of this ply's moves
PF1      MVP2  R15,R15
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R10,R15
         STHI  R10,R15,-2
         STHI  R13,R15,-2
         JEQ   R10,R13
        JR    PF2
        MOVE  R9,R10           ; compare the high bytes too
        HTL   R9,R9
        MOVE  R6,R13
        HTL   R6,R6
         JHL   R9,R6
        JR    PF9
PF2      STHI  R8,R15,-2
         LDHI  R2,R0,+2
        DW    PP49
        JMP   MAKE
PP49
         LDHI  R9,R0,+2   ; legal if the mover's king is not attacked: R11 = mover
        DW    SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
         LDHI  R2,R0,+2
        DW    PP50
        JMP   INCHECK
PP50
         JNO   R9
        JR    PF5
         MVP2  R15,R15
        LDHI  R8,R15
         STHI  R8,R15,-2
        SUBI  R8,0
         JNO   R8
        JR    PF4
         LDHI  R9,R0,+2   ; count
        DW    NODES+2
        LDHI  R13,R9
        MVP1  R13,R13
        STHI  R13,R9
         JNO   R13
        JR    PF5
        HTL   R6,R13
         JNO   R6
        JR    PF5
         LDHI  R9,R0,+2
        DW    NODES
        LDHI  R13,R9
        MVP1  R13,R13
        STHI  R13,R9
        JR    PF5
PF4      LDHI  R2,R0,+2
        DW    PP51
        JMP   PF
PP51
PF5      LDHI  R2,R0,+2
        DW    PP52
        JMP   UNMAKE
PP52
         MVP2  R15,R15
        LDHI  R8,R15
         MVP2  R15,R15   ; next move
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R10,R15
        ADDI  R10,3
         STHI  R10,R15,-2
         STHI  R13,R15,-2
        JMP   PF1
PF9      MVP2  R15,R15
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R10,R15
         MVP2  R15,R15   ; the first move
        LDHI  R10,R15
         LDHI  R9,R0,+2   ; free this ply's moves
        DW    MSP
        STHI  R10,R9
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2


; ---------------------------------------------------------------------------------------------------------
; PSTVAL: R9 = the value (material + position, from its own side's view) of piece R9 on square lo R13.
; Uses R13, R14.
PSTVAL  MOVE  R14,R9
        CLRI  R14,X'F7'        ; the colour bit
         JSB   R14
        JR    PV1
        EMIT  R14,119          ; black reads the turned board
        SUB   R14,R13
        MOVE  R13,R14
PV1     ADD   R13,R13          ; 2 x square
        CLRI  R9,X'F8'
        EMIT  R14,X'2A'
        ADD   R14,R9           ; the table's page
        LTH   R13,R14
        LDHI  R9,R13
         MOVE  R0,R2
; EVALMV (from MAKE): EVAL changes by the move R3 -> R4 of piece R5, capturing R6 on R8; side R11.
EVALMV   STHI  R2,R15,-2
         STHI  R7,R15,-2
        LDBI  R9,R4            ; the piece now standing on the to square (a promotion's new piece)
        MOVE  R13,R4
         LDHI  R2,R0,+2
        DW    PP53
        JMP   PSTVAL
PP53
        MOVE  R7,R9            ; R7 = its new value
        MOVE  R9,R5
        MOVE  R13,R3
         LDHI  R2,R0,+2
        DW    PP54
        JMP   PSTVAL
PP54
        SUB   R7,R9            ; R7 -= the old value (16 bits)
        HTL   R13,R9
        HTL   R14,R7
        SUB   R14,R13
        LTH   R7,R14
         JSB   R6
        JR    EV1
        MOVE  R9,R6            ; + the captured piece's value
        MOVE  R13,R8
         LDHI  R2,R0,+2
        DW    PP55
        JMP   PSTVAL
PP55
        ADD   R7,R9
        HTL   R13,R9
        HTL   R14,R7
        ADD   R14,R13
        LTH   R7,R14
EV1      LDHI  R13,R0,+2
        DW    EVAL
        LDHI  R9,R13
         JNO   R11
        JR    EV2
        ADD   R9,R7            ; White moved: EVAL += D
        HTL   R13,R7
        HTL   R14,R9
        ADD   R14,R13
        LTH   R9,R14
        JR    EV3
EV2     SUB   R9,R7            ; Black moved: EVAL -= D
        HTL   R13,R7
        HTL   R14,R9
        SUB   R14,R13
        LTH   R9,R14
EV3      LDHI  R13,R0,+2
        DW    EVAL
        STHI  R9,R13
         MVP2  R15,R15
        LDHI  R7,R15
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; EVALALL: EVAL from the board (white pieces add, black subtract)
EVALALL  STHI  R2,R15,-2
         LDHI  R12,R0,+2
        DW    X'0028'
        EMIT  R7,0
        LTH   R7,R7            ; R7 = 0: the sum
        EMIT  R3,21
        LTH   R3,R12
EA1     LDBI  R9,R3
         JSB   R9
        JR    EA3
         JSN   R9
        JR    EA3
        MOVE  R5,R9
        MOVE  R13,R3
         LDHI  R2,R0,+2
        DW    PP56
        JMP   PSTVAL
PP56
        EMIT  R13,8
         JNOM  R5,R13
        JR    EA2
        ADD   R7,R9
        HTL   R13,R9
        HTL   R14,R7
        ADD   R14,R13
        LTH   R7,R14
        JR    EA3
EA2     SUB   R7,R9
        HTL   R13,R9
        HTL   R14,R7
        SUB   R14,R13
        LTH   R7,R14
EA3     MVP1  R3,R3
        EMIT  R13,99
         JHE   R3,R13
        JR    EA1
         LDHI  R13,R0,+2
        DW    EVAL
        STHI  R7,R13
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; SCORE: R9 = EVAL from the view of the side to move. Uses R13, R14.
SCORE    LDHI  R13,R0,+2
        DW    EVAL
        LDHI  R9,R13
         LDHI  R13,R0,+2
        DW    SIDE
        LDBI  R13,R13
         JSB   R13
        JR    SC9
NEG9    EMIT  R14,X'FF'        ; R9 = -R9
        XOR   R9,R14
        HTL   R13,R9
        XOR   R13,R14
        LTH   R9,R13
        MVP1  R9,R9
SC9      MOVE  R0,R2
; CMPGT: R13 = 1 if R9 > R14 (signed 16 bits). Keeps R9, R14; uses R6, R7 (saved).
CMPGT    STHI  R6,R15,-2
         STHI  R7,R15,-2
        HTL   R6,R9
        EMIT  R13,X'80'
        XOR   R6,R13
        HTL   R7,R14
        XOR   R7,R13
        EMIT  R13,0
         JLE   R6,R7
        JR    CG1
         JHE   R6,R7
        JR    CG9
         JHI   R9,R14
        JR    CG9
CG1     EMIT  R13,1
CG9      MVP2  R15,R15
        LDHI  R7,R15
         MVP2  R15,R15
        LDHI  R6,R15
         MOVE  R0,R2
; GETFP: R13 = the frame of PLY. Uses R9.
GETFP    LDHI  R9,R0,+2
        DW    PLY
        LDBI  R9,R9
        ROTR  R9,4             ; x 16 (ply < 16)
         LDHI  R13,R0,+2
        DW    FRAMES
        ORB   R13,R9
         MOVE  R0,R2

; ---------------------------------------------------------------------------------------------------------
; SEARCH: negamax with alpha-beta. The frame of PLY holds depth, alpha, beta; the value goes to RESULT.
; Depth 0: the quiescence search (stand pat, then captures and queening).
SEARCH   STHI  R2,R15,-2
         LDHI  R2,R0,+2
        DW    PP57
        JMP   GETFP
PP57
        MOVE  R3,R13           ; R3 = frame
        EMIT  R9,0
        MOVE  R4,R3
        ADDI  R4,13            ; +14
        STBI  R9,R4            ; quiescence flag = 0
        MOVE  R4,R3
        ADDI  R4,11            ; +12 depth
        LDBI  R9,R4
         LDHI  R6,R0,+2   ; count the node
        DW    NODES+2
        LDHI  R7,R6
        MVP1  R7,R7
        STHI  R7,R6
         JSB   R9
        JR    PP58
        JMP   SFULL
PP58
        ; quiescence: stand pat
        EMIT  R9,1
        MOVE  R4,R3
        ADDI  R4,13
        STBI  R9,R4            ; quiescence flag = 1
         LDHI  R2,R0,+2
        DW    PP59
        JMP   SCORE
PP59
        MOVE  R4,R3
        ADDI  R4,3             ; +4 best = stand pat
        STHI  R9,R4
         LDHI  R6,R0,+2   ; deep enough: the stand pat value
        DW    PLY
        LDBI  R6,R6
        EMIT  R7,14
         JHE   R6,R7
        JR    PP60
        JMP   SRET
PP60
        MOVE  R4,R3
        MVP2  R4,R4            ; +2 beta
        LDHI  R14,R4
         LDHI  R2,R0,+2   ; stand pat > beta - 1 ... (>= beta): cut
        DW    PP61
        JMP   CMPGT
PP61
         JSB   R13
        JR    PP62
        JMP   SRET
PP62
        LDHI  R13,R4           ; equal to beta also cuts
         JEQ   R9,R13
        JR    SQ1
        HTL   R6,R9
        HTL   R7,R13
         JEQ   R6,R7
        JR    PP63
        JMP   SRET
PP63
SQ1     LDHI  R14,R3           ; alpha
         LDHI  R2,R0,+2
        DW    PP64
        JMP   CMPGT
PP64
         JSB   R13
        JR    SQ2
        STHI  R9,R3            ; alpha = stand pat
SQ2     EMIT  R9,1
        JR    SGEN
SFULL    LDHI  R9,R0,+2   ; best = -infinity
        DW    -INF
        MOVE  R4,R3
        ADDI  R4,3
        STHI  R9,R4
        EMIT  R9,0
SGEN     LDHI  R6,R0,+2
        DW    CAPONLY
        STBI  R9,R6
        EMIT  R9,0
        MOVE  R4,R3
        ADDI  R4,12            ; +13 legal = 0
        STBI  R9,R4
         LDHI  R6,R0,+2
        DW    MSP
        LDHI  R10,R6
        MOVE  R4,R3
        ADDI  R4,5             ; +6 first
        STHI  R10,R4,+2        ; and +8 ...
        STHI  R10,R4,+2        ; ... (overwritten below) and +10 current
        STHI  R10,R4
         STHI  R3,R15,-2
         LDHI  R2,R0,+2
        DW    PP65
        JMP   GEN
PP65
         MVP2  R15,R15
        LDHI  R3,R15
         LDHI  R6,R0,+2
        DW    MSP
        LDHI  R10,R6
        MOVE  R4,R3
        ADDI  R4,7             ; +8 end
        STHI  R10,R4
SLOOP    LDHI  R2,R0,+2
        DW    PP66
        JMP   GETFP
PP66
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9             ; +10 current
        LDHI  R10,R4
        MOVE  R4,R3
        ADDI  R4,7             ; +8 end
        LDHI  R7,R4
         JEQ   R10,R7
        JR    SL1
        HTL   R6,R10
        HTL   R9,R7
         JEQ   R6,R9
        JR    PP67
        JMP   SDONE
PP67
SL1      LDHI  R2,R0,+2   ; the best-scored remaining move to the current place
        DW    PP68
        JMP   PICK
PP68
         LDHI  R2,R0,+2
        DW    PP69
        JMP   MAKE
PP69
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13          ; the mover
         LDHI  R2,R0,+2
        DW    PP70
        JMP   INCHECK
PP70
         JSB   R9
        JR    PP71
        JMP   SILLEG
PP71
         LDHI  R2,R0,+2
        DW    PP72
        JMP   GETFP
PP72
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,12            ; legal + 1
        LDBI  R9,R4
        MVP1  R9,R9
        STBI  R9,R4
        ; the child frame: depth - 1 (0 stays 0), alpha = -beta, beta = -alpha
        MOVE  R4,R3
        ADDI  R4,11
        LDBI  R8,R4            ; depth
         JSB   R8
        JR    SC1
        SUBI  R8,0
SC1     MOVE  R5,R3
        ADDI  R5,15            ; the child frame
        MOVE  R4,R5
        ADDI  R4,11
        STBI  R8,R4
        MOVE  R4,R3
        MVP2  R4,R4
        LDHI  R9,R4            ; beta
         LDHI  R2,R0,+2
        DW    PP73
        JMP   NEG9
PP73
        STHI  R9,R5            ; child alpha
        LDHI  R9,R3            ; alpha
         LDHI  R2,R0,+2
        DW    PP74
        JMP   NEG9
PP74
        MOVE  R4,R5
        MVP2  R4,R4
        STHI  R9,R4            ; child beta
         LDHI  R9,R0,+2
        DW    PLY
        LDBI  R13,R9
        MVP1  R13,R13
        STBI  R13,R9
         LDHI  R2,R0,+2
        DW    PP75
        JMP   SEARCH
PP75
         LDHI  R9,R0,+2
        DW    PLY
        LDBI  R13,R9
        MVM1  R13,R13
        STBI  R13,R9
         LDHI  R2,R0,+2
        DW    PP76
        JMP   GETFP
PP76
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9
        LDHI  R10,R4           ; the move just searched
         LDHI  R2,R0,+2
        DW    PP77
        JMP   UNMAKE
PP77
         LDHI  R9,R0,+2
        DW    RESULT
        LDHI  R9,R9
         LDHI  R2,R0,+2   ; v = -child
        DW    PP78
        JMP   NEG9
PP78
        MOVE  R5,R9
         LDHI  R2,R0,+2   ; (GETFP uses R9)
        DW    PP79
        JMP   GETFP
PP79
        MOVE  R3,R13
        MOVE  R9,R5
        MOVE  R4,R3
        ADDI  R4,3
        LDHI  R14,R4           ; best
         LDHI  R2,R0,+2
        DW    PP80
        JMP   CMPGT
PP80
         JSB   R13
        JR    SN2
        STHI  R9,R4            ; best = v
         LDHI  R6,R0,+2
        DW    PLY
        LDBI  R6,R6
         JNO   R6
        JR    SN2
        MOVE  R4,R3            ; at the root: the best move
        ADDI  R4,9
        LDHI  R6,R4
        LDBI  R7,R6,+1
         LDHI  R13,R0,+2
        DW    BESTF
        STBI  R7,R13,+1
        LDBI  R7,R6,+1
        STBI  R7,R13,+1
        LDBI  R7,R6
        STBI  R7,R13
SN2     LDHI  R14,R3           ; alpha
         LDHI  R2,R0,+2
        DW    PP81
        JMP   CMPGT
PP81
         JSB   R13
        JR    SNEXT
        STHI  R9,R3            ; alpha = v
        MOVE  R4,R3
        MVP2  R4,R4
        LDHI  R14,R4           ; beta
         LDHI  R2,R0,+2
        DW    PP82
        JMP   CMPGT
PP82
         JSB   R13   ; v > beta: cut
        JR    PP83
        JMP   SDONE
PP83
        LDHI  R13,R4
         JEQ   R9,R13   ; v = beta: cut too
        JR    SNEXT
        HTL   R6,R9
        HTL   R7,R13
         JEQ   R6,R7
        JR    PP84
        JMP   SDONE
PP84
        JR    SNEXT
SILLEG   LDHI  R2,R0,+2
        DW    PP85
        JMP   GETFP
PP85
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9
        LDHI  R10,R4
         LDHI  R2,R0,+2
        DW    PP86
        JMP   UNMAKE
PP86
SNEXT    LDHI  R2,R0,+2
        DW    PP87
        JMP   GETFP
PP87
        MOVE  R4,R13
        ADDI  R4,9
        LDHI  R10,R4
        ADDI  R10,3            ; the next move
        STHI  R10,R4
        JMP   SLOOP
SDONE    LDHI  R2,R0,+2
        DW    PP88
        JMP   GETFP
PP88
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,13
        LDBI  R9,R4
         JNO   R9   ; quiescence: no mate test
        JR    SD2
        MOVE  R4,R3
        ADDI  R4,12
        LDBI  R9,R4
         JNO   R9   ; a legal move was found
        JR    SD2
         LDHI  R9,R0,+2   ; no legal move: mate or stalemate
        DW    SIDE
        LDBI  R11,R9
         LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R2,R0,+2
        DW    PP89
        JMP   INCHECK
PP89
        EMIT  R13,0
        LTH   R13,R13          ; stalemate: 0
         JSB   R9
        JR    SD1
         LDHI  R13,R0,+2   ; mated: -MATE + ply
        DW    -MATE
         LDHI  R9,R0,+2
        DW    PLY
        LDBI  R9,R9
        ADD   R13,R9
SD1     MOVE  R4,R3
        ADDI  R4,3
        STHI  R13,R4
SD2     MOVE  R4,R3            ; free the moves
        ADDI  R4,5
        LDHI  R10,R4
         LDHI  R9,R0,+2
        DW    MSP
        STHI  R10,R9
SRET     LDHI  R2,R0,+2
        DW    PP90
        JMP   GETFP
PP90
        MOVE  R4,R13
        ADDI  R4,3
        LDHI  R9,R4
         LDHI  R13,R0,+2
        DW    RESULT
        STHI  R9,R13
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; PICK: among the moves from the frame's current one (R10) to its end (frame + 8), the one with the highest order
; score is swapped into the current place. Keeps R10; uses R3-R9, R13.
PICK     STHI  R2,R15,-2
        MOVE  R4,R10           ; best so far
        MOVE  R5,R10
        ADDI  R5,2             ; +3 its score
        LDBI  R6,R5            ; best score
        MOVE  R3,R10
         LDHI  R2,R0,+2
        DW    PP91
        JMP   GETFP
PP91
        ADDI  R13,7
        LDHI  R7,R13           ; end
PK1     ADDI  R3,3             ; next candidate
         JEQ   R3,R7
        JR    PK2
        HTL   R8,R3
        HTL   R9,R7
         JHL   R8,R9
        JR    PK5
PK2     MOVE  R5,R3
        ADDI  R5,2
        LDBI  R8,R5
         JHI   R8,R6
        JR    PK1
        MOVE  R6,R8
        MOVE  R4,R3
        JR    PK1
PK5      JEQ   R4,R10   ; the best is the current one: nothing to do
        JR    PK6
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
PK6     LDHI  R8,R4            ; swap the 4 bytes
        LDHI  R9,R10
        STHI  R8,R10
        STHI  R9,R4
        MVP2  R4,R4
        MOVE  R5,R10
        MVP2  R5,R5
        LDHI  R8,R4
        LDHI  R9,R5
        STHI  R8,R5
        STHI  R9,R4
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; SEARCHROOT: depth PDEPTH from the position; the best move to BESTF/BESTT/BESTFL, its value to BESTS.
SEARCHROOT STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    BESTF
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    PLY
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    MSP
         LDHI  R13,R0,+2
        DW    MOVES
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    UNDOP
         LDHI  R13,R0,+2
        DW    UNDO
        STHI  R13,R9
         LDHI  R2,R0,+2
        DW    PP92
        JMP   EVALALL
PP92
SRT2     LDHI  R3,R0,+2
        DW    FRAMES
         LDHI  R9,R0,+2
        DW    -INF
        STHI  R9,R3            ; alpha
         LDHI  R9,R0,+2
        DW    INF
        MOVE  R4,R3
        MVP2  R4,R4
        STHI  R9,R4            ; beta
         LDHI  R9,R0,+2
        DW    PDEPTH
        LDBI  R9,R9
        MOVE  R4,R3
        ADDI  R4,11
        STBI  R9,R4
         LDHI  R2,R0,+2
        DW    PP93
        JMP   SEARCH
PP93
         LDHI  R9,R0,+2
        DW    RESULT
        LDHI  R9,R9
         LDHI  R13,R0,+2
        DW    BESTS
        STHI  R9,R13
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2


; ---------------------------------------------------------------------------------------------------------
; The user interface. Screen: X'0200'-X'05FF', 16 rows of 64 display codes (A-Z X'01'-X'1A', 0-9 X'1B'-X'24',
; blank X'00', '*' X'3C', '.' X'2C', '-' X'52', '?' unknown: X'4C' is '='). Keyboard: the ROS's level 3 routine in
; BASIC's keyboard state (X'00A4' = X'1004') leaves each key's display code in X'00A1' (EXECUTE = X'E3').
SCREEN  EQU   X'4000'          ; 5110: the shadow screen (5100 codes); SYNC shows it at X'0200'
SCREEN5 EQU   X'0200'
KEYST   EQU   X'00A4'
KEYC    EQU   X'00A1'
LEVEL   EQU   X'28A8'          ; byte: search depth 1-5
CSIDE   EQU   X'28A9'          ; byte: the side the 5100 plays (0, 8, or X'FF' none)
INBUF   EQU   X'28B0'          ; 8 bytes: the typed move
INLEN   EQU   X'28B8'          ; byte

; PUTS: the text at R6 (display codes, X'FF' ends it) to the screen at R5 (moves on). Uses R9.
PUTS    LDBI  R9,R6,+1
         JSN   R9
        JR    PU9
        STBI  R9,R5,+1
        JR    PUTS
PU9      MOVE  R0,R2
; ROWADR: R5 = the screen address of row lo R9, column 0. Uses R13.
ROWADR   LDHI  R5,R0,+2
        DW    SCREEN
        MOVE  R13,R9           ; row x 64 = (row x 4) x 16
        ADD   R13,R13
        ADD   R13,R13
        ROTR  R13,4            ; x 16 within the byte: the low nibble goes up, the high nibble down
        MOVE  R14,R13
        CLRI  R13,X'0F'        ; (row x 64) low byte
        CLRI  R14,X'F0'        ; (row x 64) high byte
        ADD   R5,R13
        HTL   R13,R5
        ADD   R13,R14
        LTH   R5,R13
         MOVE  R0,R2
; CLRROW: blanks rows lo R9 .. 15. Uses R5, R8, R13, R14.
CLRROW   STHI  R2,R15,-2
         LDHI  R2,R0,+2
        DW    PP94
        JMP   ROWADR
PP94
        EMIT  R13,0
         LDHI  R14,R0,+2
        DW    X'4400'
CR1     STBI  R13,R5,+1
         JEQ   R5,R14
        JR    CR1
        HTL   R8,R5
        HTL   R9,R14
         JEQ   R8,R9
        JR    CR1
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; SHOWB: the board, rank 8 at the top (rows 0-7), files and digits (rows 8-9).
SHOWB    STHI  R2,R15,-2
        EMIT  R9,0
         LDHI  R2,R0,+2
        DW    PP95
        JMP   CLRROW
PP95
        EMIT  R3,91            ; a8
         LDHI  R12,R0,+2
        DW    X'0028'
        LTH   R3,R12
        EMIT  R7,0             ; row
SB1     MOVE  R9,R7
         LDHI  R2,R0,+2
        DW    PP96
        JMP   ROWADR
PP96
        EMIT  R9,8             ; the rank digit: 8 - row
        SUB   R9,R7            ; rank = 8 - row
        ADDI  R9,X'1A'         ; + X'1B' - 0 ... display code of the digit
        STBI  R9,R5,+1
        EMIT  R9,0
        STBI  R9,R5,+1
        EMIT  R8,8
SB2     LDBI  R9,R3,+1         ; the piece
        EMIT  R13,0
        STBI  R13,R5,+1        ; a blank
         JSB   R9
        JR    SB4
        MOVE  R14,R9
        CLRI  R14,X'F7'
        EMIT  R13,0
         JSB   R14
        JR    SB3
        EMIT  R13,X'3C'        ; '*' marks Black
SB3     STBI  R13,R5,+1
        CLRI  R9,X'F8'
         LDHI  R14,R0,+2
        DW    PCODES-1
        ADD   R14,R9
        LDBI  R13,R14
        JR    SB5
SB4     EMIT  R13,0
        STBI  R13,R5,+1
        EMIT  R13,X'2C'        ; '.' for an empty square
SB5     STBI  R13,R5,+1
        SUBI  R8,0
         JNO   R8
        JR    SB2
        SUBI  R3,17            ; back 8, down a rank: -18 ... (+1 x 8 = 8 forward, then -18)
        MVP1  R7,R7
        EMIT  R13,8
         JEQ   R7,R13
        JR    SB1
        EMIT  R9,8
         LDHI  R2,R0,+2
        DW    PP97
        JMP   ROWADR
PP97
         LDHI  R6,R0,+2
        DW    FILESTX
         LDHI  R2,R0,+2
        DW    PP98
        JMP   PUTS
PP98
        EMIT  R9,9
         LDHI  R2,R0,+2
        DW    PP99
        JMP   ROWADR
PP99
         LDHI  R6,R0,+2
        DW    DIGITSTX
         LDHI  R2,R0,+2
        DW    PP100
        JMP   PUTS
PP100
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
PCODES  DB    X'10',X'0E',X'02',X'12',X'11',X'0B'   ; P N B R Q K
FILESTX DB    0,0,0,0,X'01',0,0,X'02',0,0,X'03',0,0,X'04',0,0,X'05',0,0,X'06',0,0,X'07',0,0,X'08',X'FF'
DIGITSTX DB   0,0,0,0,X'1C',0,0,X'1D',0,0,X'1E',0,0,X'1F',0,0,X'20',0,0,X'21',0,0,X'22',0,0,X'23',X'FF'
        EVEN

; MSG: the text R6 on row 11 (row 11 cleared first); MSG2: on row 12.
MSG      STHI  R2,R15,-2
        EMIT  R9,11
         LDHI  R2,R0,+2
        DW    PP101
        JMP   CLRROW
PP101
        EMIT  R9,11
         LDHI  R2,R0,+2
        DW    PP102
        JMP   ROWADR
PP102
         LDHI  R2,R0,+2
        DW    PP103
        JMP   PUTS
PP103
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
MSG2     STHI  R2,R15,-2
        EMIT  R9,12
         LDHI  R2,R0,+2
        DW    PP104
        JMP   ROWADR
PP104
         LDHI  R2,R0,+2
        DW    PP105
        JMP   PUTS
PP105
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; GETKEY: R9 = the display code of the next key (the ROS routine's X'00A1'). Uses R13.
GETKEY   STHI  R2,R15,-2
         LDHI  R2,R0,+2
        DW    PP106
        JMP   SYNC
PP106
         MVP2  R15,R15
        LDHI  R2,R15
         LDHI  R13,R0,+2   ; 5110: the ROS leaves each key's EBCDIC code in X'00B1' (EXECUTE X'2E')
        DW    X'00B1'
        EMIT  R9,0
        STBI  R9,R13
GK1     LDBI  R9,R13
         JSB   R9
        JR    GK1
         LDHI  R13,R0,+2
        DW    FROMEBC
        ADD   R13,R9
        LDBI  R9,R13
         JSB   R9   ; a key without a meaning here: wait for the next
        JR    GETKEY
         MOVE  R0,R2
; SYNC: the shadow screen X'4000'-X'43FF' (5100 codes) to the 5110's screen X'0200'-X'05FF' (EBCDIC).
SYNC     STHI  R3,R15,-2
         STHI  R4,R15,-2
         STHI  R6,R15,-2
         STHI  R8,R15,-2
         STHI  R13,R15,-2
         STHI  R14,R15,-2
         LDHI  R3,R0,+2
        DW    SCREEN
         LDHI  R4,R0,+2
        DW    SCREEN5
         LDHI  R8,R0,+2
        DW    X'4400'
SY1     LDBI  R13,R3,+1
         LDHI  R6,R0,+2
        DW    TOEBC
        ADD   R6,R13
        LDBI  R13,R6
        STBI  R13,R4,+1
         JEQ   R3,R8
        JR    SY1
        HTL   R13,R3
        HTL   R14,R8
         JEQ   R13,R14
        JR    SY1
         MVP2  R15,R15
        LDHI  R14,R15
         MVP2  R15,R15
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R8,R15
         MVP2  R15,R15
        LDHI  R6,R15
         MVP2  R15,R15
        LDHI  R4,R15
         MVP2  R15,R15
        LDHI  R3,R15
         MOVE  R0,R2
TOEBC   DB    X'40',X'C1',X'C2',X'C3',X'C4',X'C5',X'C6',X'C7',X'C8',X'C9',X'D1',X'D2',X'D3',X'D4',X'D5',X'D6'
        DB    X'D7',X'D8',X'D9',X'E2',X'E3',X'E4',X'E5',X'E6',X'E7',X'E8',X'E9',X'F0',X'F1',X'F2',X'F3',X'F4'
        DB    X'F5',X'F6',X'F7',X'F8',X'F9',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'4B',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'5C',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'7E',X'40',X'40',X'40'
        DB    X'40',X'40',X'60',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
        DB    X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40',X'40'
FROMEBC DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'E3',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'01',X'02',X'03',X'04',X'05',X'06',X'07',X'08',X'09',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'0A',X'0B',X'0C',X'0D',X'0E',X'0F',X'10',X'11',X'12',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'00',X'00',X'13',X'14',X'15',X'16',X'17',X'18',X'19',X'1A',X'00',X'00',X'00',X'00',X'00',X'00'
        DB    X'1B',X'1C',X'1D',X'1E',X'1F',X'20',X'21',X'22',X'23',X'24',X'00',X'00',X'00',X'00',X'00',X'00'
        EVEN

; READMV: reads a line into INBUF (at most 6 characters) with an echo on row 14; EXECUTE ends it.
READMV   STHI  R2,R15,-2
        EMIT  R9,14
         LDHI  R2,R0,+2
        DW    PP107
        JMP   CLRROW
PP107
        EMIT  R9,14
         LDHI  R2,R0,+2
        DW    PP108
        JMP   ROWADR
PP108
         LDHI  R6,R0,+2
        DW    PROMPT
         LDHI  R2,R0,+2
        DW    PP109
        JMP   PUTS
PP109
         LDHI  R3,R0,+2
        DW    INBUF
        EMIT  R7,0
RM1      STHI  R5,R15,-2
         LDHI  R2,R0,+2
        DW    PP110
        JMP   GETKEY
PP110
         MVP2  R15,R15
        LDHI  R5,R15
        EMIT  R13,X'E3'
         JHL   R9,R13
        JR    RM9
        EMIT  R13,6
         JLO   R7,R13   ; full: ignore
        JR    RM1
        STBI  R9,R3,+1
        STBI  R9,R5,+1         ; echo
        MVP1  R7,R7
        JR    RM1
RM9      LDHI  R13,R0,+2
        DW    INLEN
        STBI  R7,R13
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
PROMPT  DB    X'19',X'0F',X'15',X'12',0,X'0D',X'0F',X'16',X'05',X'4C',0,X'FF'  ; YOUR MOVE=
        EVEN

; SQIN: R9 = the square typed at R3 (file letter A-H or digit 1-8, then a rank digit 1-8), R3 moves on 2;
; R9 = 0 if not a square. Uses R13, R14.
SQIN    LDBI  R13,R3,+1        ; the file
        EMIT  R14,X'1C'
         JHE   R13,R14   ; a letter (A-H = 1-8)
        JR    SQ1L
        SUBI  R13,X'1A'        ; a digit '1'-'8' (X'1C'-X'23') -> 1-8: - X'1B'
SQ1L     JSB   R13
        JR    SQBAD
        EMIT  R14,9
         JLO   R13,R14
        JR    SQBAD
        LDBI  R14,R3,+1        ; the rank digit
        SUBI  R14,X'1B'        ; X'1C' -> 0 ... - X'1C'
        EMIT  R9,8
         JLO   R14,R9
        JR    SQBAD
        EMIT  R9,20            ; square = 21 + file - 1 + 10 x rank = 20 + file + 10 x rank
        ADD   R9,R13
SQ2L     JSB   R14
        JR    SQ3L
        ADDI  R9,9             ; + 10
        SUBI  R14,0
        JR    SQ2L
SQ3L     MOVE  R0,R2
SQBAD   EMIT  R9,0
         MOVE  R0,R2

; SQOUT: the square lo R9 as a letter and a digit at R5 (moves on). Uses R13, R14.
SQOUT   MOVE  R13,R9
        EMIT  R14,0            ; rank counter
SO1     EMIT  R9,30
         JHE   R13,R9
        JR    SO2
        SUBI  R13,9            ; - 10
        MVP1  R14,R14
        JR    SO1
SO2     SUBI  R13,X'13'        ; file letter: square 21-28 -> 1-8: - 20
        STBI  R13,R5,+1
        ADDI  R14,X'1B'        ; rank digit: + X'1C'
        STBI  R14,R5,+1
         MOVE  R0,R2

; LEGALS: R7 = the number of legal moves of the side to move (from a fresh list at MSP); keeps MSP.
LEGALS   STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R10,R9
         STHI  R10,R15,-2   ; the first (to free the list)
         STHI  R10,R15,-2   ; the current
         LDHI  R9,R0,+2
        DW    CAPONLY
        EMIT  R13,0
        STBI  R13,R9
         LDHI  R2,R0,+2
        DW    PP111
        JMP   GEN
PP111
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R13,R9
         STHI  R13,R15,-2
        EMIT  R7,0
LG1      MVP2  R15,R15
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R10,R15
         JEQ   R10,R13
        JR    LG2
        HTL   R6,R10
        HTL   R9,R13
         JHL   R6,R9
        JR    LG9
LG2      STHI  R10,R15,-2
         STHI  R13,R15,-2
         STHI  R7,R15,-2
         LDHI  R2,R0,+2
        DW    PP112
        JMP   MAKE
PP112
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
         LDHI  R2,R0,+2
        DW    PP113
        JMP   INCHECK
PP113
         MVP2  R15,R15
        LDHI  R7,R15
         JNO   R9
        JR    LG3
        MVP1  R7,R7
LG3      STHI  R7,R15,-2
         LDHI  R2,R0,+2
        DW    PP114
        JMP   UNMAKE
PP114
         MVP2  R15,R15
        LDHI  R7,R15
         MVP2  R15,R15
        LDHI  R13,R15
         MVP2  R15,R15
        LDHI  R10,R15
        ADDI  R10,3
         STHI  R10,R15,-2
         STHI  R13,R15,-2
        JR    LG1
LG9      MVP2  R15,R15   ; the first: free the list
        LDHI  R10,R15
         LDHI  R9,R0,+2
        DW    MSP
        STHI  R10,R9
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; FINDMV: R10 = the address of the legal move from lo R3 to lo R4 (promotion piece R8, 0 = queen) in a fresh list,
; or 0. The list stays at MSP (the caller frees it).
FINDMV   STHI  R2,R15,-2
         STHI  R3,R15,-2
         STHI  R4,R15,-2
         STHI  R8,R15,-2
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R10,R9
         STHI  R10,R15,-2
         LDHI  R9,R0,+2
        DW    CAPONLY
        EMIT  R13,0
        STBI  R13,R9
         LDHI  R2,R0,+2
        DW    PP115
        JMP   GEN
PP115
         MVP2  R15,R15   ; the first
        LDHI  R10,R15
         MVP2  R15,R15
        LDHI  R8,R15
         MVP2  R15,R15
        LDHI  R4,R15
         MVP2  R15,R15
        LDHI  R3,R15
         LDHI  R9,R0,+2
        DW    MSP
        LDHI  R7,R9            ; the end
FM1      JEQ   R10,R7
        JR    FM2
        HTL   R6,R10
        HTL   R9,R7
         JHL   R6,R9
        JR    FM8
FM2     MOVE  R6,R10
        LDBI  R9,R6,+1
         JEQ   R9,R3
        JR    FM5
        LDBI  R9,R6,+1
         JEQ   R9,R4
        JR    FM5
        LDBI  R9,R6            ; promotion: the piece must match (Q if none given)
        CLRI  R9,X'F8'
         JSB   R9
        JR    FM7
        MOVE  R13,R8
         JNO   R13
        JR    FM3
        EMIT  R13,5
FM3      JHL   R9,R13
        JR    FM7
FM5     ADDI  R10,3
        JR    FM1
FM7      MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
FM8     EMIT  R10,0
        LTH   R10,R10
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2

; NEWGAME: the starting position.
NEWGAME  STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    BOARD
        EMIT  R8,120
        EMIT  R13,X'FF'
NG1     STBI  R13,R9,+1
        SUBI  R8,0
         JNO   R8
        JR    NG1
         LDHI  R9,R0,+2
        DW    BOARD+21
         LDHI  R6,R0,+2
        DW    BACKRANK
         LDHI  R2,R0,+2
        DW    PP116
        JMP   NGROW
PP116
         LDHI  R9,R0,+2
        DW    BOARD+31
         LDHI  R6,R0,+2
        DW    PAWNS
         LDHI  R2,R0,+2
        DW    PP117
        JMP   NGROW
PP117
        EMIT  R7,4
NG2     MOVE  R6,R9
        ADDI  R9,1             ; next rank (+2: the two off-board squares)
         LDHI  R6,R0,+2
        DW    EMPTY8
         STHI  R7,R15,-2
         LDHI  R2,R0,+2
        DW    PP118
        JMP   NGROW
PP118
         MVP2  R15,R15
        LDHI  R7,R15
        SUBI  R7,0
         JNO   R7
        JR    NG2
        ADDI  R9,1
         LDHI  R6,R0,+2
        DW    BPAWNS
         LDHI  R2,R0,+2
        DW    PP119
        JMP   NGROW
PP119
        ADDI  R9,1
         LDHI  R6,R0,+2
        DW    BBACK
         LDHI  R2,R0,+2
        DW    PP120
        JMP   NGROW
PP120
         LDHI  R9,R0,+2
        DW    SIDE
        EMIT  R13,0
        STBI  R13,R9,+1        ; SIDE = 0
        STBI  R13,R9,+1        ; EPSQ = 0
        EMIT  R13,15
        STBI  R13,R9           ; CASTLE = all
         LDHI  R9,R0,+2
        DW    KSQ
        EMIT  R13,25
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    KSQ+8
        EMIT  R13,95
        STBI  R13,R9
         MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
NGROW   EMIT  R7,8             ; 8 bytes from R6 to R9 (R9 moves on 8)
NR1     LDBI  R13,R6,+1
        STBI  R13,R9,+1
        SUBI  R7,0
         JNO   R7
        JR    NR1
         MOVE  R0,R2
BACKRANK DB   4,2,3,5,6,3,2,4
PAWNS   DB    1,1,1,1,1,1,1,1
EMPTY8  DB    0,0,0,0,0,0,0,0
BPAWNS  DB    9,9,9,9,9,9,9,9
BBACK   DB    12,10,11,13,14,11,10,12
        EVEN

; texts (display codes, X'FF' ends)
TTITLE  DB    X'03',X'08',X'05',X'13',X'13',0,X'20',X'1C',X'1C',X'1B',0,X'10',X'01',X'0C',X'0D',X'FF'  ; CHESS 5100 PALM
TILLEG  DB    X'09',X'0C',X'0C',X'05',X'07',X'01',X'0C',0,X'0D',X'0F',X'16',X'05',X'FF'                 ; ILLEGAL MOVE
TTHINK  DB    X'14',X'08',X'09',X'0E',X'0B',X'09',X'0E',X'07',X'FF'                                      ; THINKING
TIMOVE  DB    X'09',0,X'0D',X'0F',X'16',X'05',0,X'FF'                                                   ; I MOVE
TMATE   DB    X'03',X'08',X'05',X'03',X'0B',X'0D',X'01',X'14',X'05',X'FF'                                ; CHECKMATE
TSTALE  DB    X'13',X'14',X'01',X'0C',X'05',X'0D',X'01',X'14',X'05',X'FF'                                ; STALEMATE
TCHECK  DB    X'03',X'08',X'05',X'03',X'0B',X'FF'                                                        ; CHECK
THELP   DB    X'05',X'1D',X'05',X'1F',0,X'0F',X'12',0,X'20',X'1D',X'20',X'1F',X'52',X'10',X'0C',X'01',X'19',0
        DB    X'1B',X'52',X'07',X'0F',0,X'1C',X'52',X'20',X'52',X'0C',X'05',X'16',X'05',X'0C',0
        DB    X'0E',X'52',X'0E',X'05',X'17',X'FF'          ; E2E4 OR 5254-PLAY 0-GO 1-5-LEVEL N-NEW
        EVEN

; GAME: the game loop (the 5100 plays Black at first; 0 = it plays the side to move).
GAME     LDHI  R15,R0,+2
        DW    STACK
         LDHI  R9,R0,+2   ; BASIC's keyboard state: the ROS routine leaves each key in X'00A1'
        DW    KEYST
         LDHI  R13,R0,+2   ; 5110: the ROS's keyboard state that leaves each key in X'00B0'/X'00B1'
        DW    X'0103'
        STHI  R13,R9
         LDHI  R2,R0,+2
        DW    PP121
        JMP   INIT
PP121
         LDHI  R9,R0,+2
        DW    LEVEL
        EMIT  R13,3
        STBI  R13,R9
         LDHI  R9,R0,+2
        DW    CSIDE
        EMIT  R13,8
        STBI  R13,R9
GNEW     LDHI  R2,R0,+2
        DW    PP122
        JMP   NEWGAME
PP122
         LDHI  R9,R0,+2
        DW    MSP
         LDHI  R13,R0,+2
        DW    MOVES
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    UNDOP
         LDHI  R13,R0,+2
        DW    UNDO
        STHI  R13,R9
         LDHI  R2,R0,+2
        DW    PP123
        JMP   EVALALL
PP123
         LDHI  R2,R0,+2
        DW    PP124
        JMP   SHOWB
PP124
         LDHI  R6,R0,+2
        DW    TTITLE
         LDHI  R2,R0,+2
        DW    PP125
        JMP   MSG
PP125
        EMIT  R9,13
         LDHI  R2,R0,+2
        DW    PP126
        JMP   ROWADR
PP126
         LDHI  R6,R0,+2
        DW    THELP
         LDHI  R2,R0,+2
        DW    PP127
        JMP   PUTS
PP127
GTURN    LDHI  R2,R0,+2   ; mate or stalemate?
        DW    PP128
        JMP   LEGALS
PP128
         JNO   R7
        JR    GT1
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
         LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R2,R0,+2
        DW    PP129
        JMP   INCHECK
PP129
         LDHI  R6,R0,+2
        DW    TSTALE
         JSB   R9
        JR    GT0
         LDHI  R6,R0,+2
        DW    TMATE
GT0      LDHI  R2,R0,+2
        DW    PP130
        JMP   MSG
PP130
         LDHI  R9,R0,+2   ; game over: the 5100 stops playing
        DW    CSIDE
        EMIT  R13,X'FF'
        STBI  R13,R9
        JMP   GHUMAN
GT1      LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
         LDHI  R9,R0,+2
        DW    CSIDE
        LDBI  R9,R9
         JHL   R11,R9
        JR    PP131
        JMP   GHUMAN
PP131
        ; the 5100's move
         LDHI  R6,R0,+2
        DW    TTHINK
         LDHI  R2,R0,+2
        DW    PP132
        JMP   MSG
PP132
         LDHI  R2,R0,+2
        DW    PP133
        JMP   SYNC
PP133
         LDHI  R9,R0,+2
        DW    LEVEL
        LDBI  R13,R9
         LDHI  R9,R0,+2
        DW    PDEPTH
        STBI  R13,R9
         LDHI  R2,R0,+2
        DW    PP134
        JMP   SEARCHROOT2
PP134
         LDHI  R9,R0,+2
        DW    BESTF
        LDBI  R3,R9
         LDHI  R9,R0,+2
        DW    BESTT
        LDBI  R4,R9
         LDHI  R9,R0,+2
        DW    BESTFL
        LDBI  R8,R9
        CLRI  R8,X'F8'
         LDHI  R2,R0,+2
        DW    PP135
        JMP   FINDMV
PP135
         LDHI  R2,R0,+2
        DW    PP136
        JMP   MAKE
PP136
         LDHI  R2,R0,+2
        DW    PP137
        JMP   RESETST
PP137
         LDHI  R2,R0,+2
        DW    PP138
        JMP   SHOWB
PP138
         LDHI  R6,R0,+2
        DW    TIMOVE
         LDHI  R2,R0,+2
        DW    PP139
        JMP   MSG
PP139
         LDHI  R9,R0,+2
        DW    BESTF
        LDBI  R9,R9
         LDHI  R2,R0,+2
        DW    PP140
        JMP   SQOUT
PP140
         LDHI  R9,R0,+2
        DW    BESTT
        LDBI  R9,R9
         LDHI  R2,R0,+2
        DW    PP141
        JMP   SQOUT
PP141
         LDHI  R2,R0,+2
        DW    PP142
        JMP   CHKMSG
PP142
        JMP   GTURN
GHUMAN   LDHI  R2,R0,+2
        DW    PP143
        JMP   READMV
PP143
         LDHI  R9,R0,+2
        DW    INLEN
        LDBI  R7,R9
         LDHI  R3,R0,+2
        DW    INBUF
        LDBI  R9,R3
        EMIT  R13,1
         JHL   R7,R13   ; one character: a command
        JR    PP144
        JMP   GH4
PP144
        EMIT  R13,X'1B'        ; 0: the 5100 plays the side to move
         JEQ   R9,R13
        JR    GH1
         LDHI  R13,R0,+2
        DW    SIDE
        LDBI  R13,R13
         LDHI  R14,R0,+2
        DW    CSIDE
        STBI  R13,R14
        JMP   GTURN
GH1     EMIT  R13,X'0E'        ; N: new game
         JEQ   R9,R13
        JR    PP145
        JMP   GNEW
PP145
        EMIT  R13,X'1C'        ; 1-5: level
         JHE   R9,R13
        JR    GHBAD
        EMIT  R13,X'21'
         JLO   R9,R13
        JR    GHBAD
        SUBI  R9,X'1A'
         LDHI  R13,R0,+2
        DW    LEVEL
        STBI  R9,R13
        JMP   GHUMAN
GH4     EMIT  R13,4
         JHE   R7,R13
        JR    GHBAD
         LDHI  R2,R0,+2
        DW    PP146
        JMP   SQIN
PP146
         JSB   R9
        JR    GHBAD
        MOVE  R4,R9
         STHI  R4,R15,-2
         LDHI  R2,R0,+2
        DW    PP147
        JMP   SQIN
PP147
         MVP2  R15,R15
        LDHI  R4,R15
         JSB   R9
        JR    GHBAD
        MOVE  R13,R4           ; R3 = from, R4 = to
        MOVE  R3,R13
        MOVE  R4,R9
        EMIT  R8,0             ; a promotion letter or digit (Q R B N or 5 4 3 2)
        EMIT  R13,5
         JHE   R7,R13
        JR    GH6
         LDHI  R13,R0,+2
        DW    INBUF+4
        LDBI  R13,R13
         LDHI  R2,R0,+2
        DW    PP148
        JMP   PROMOIN
PP148
GH6      LDHI  R2,R0,+2
        DW    PP149
        JMP   FINDMV
PP149
         JNO   R10   ; found: a move's address (B.Z tests the low byte only, and the list starts at
        JR    GH7
        HTL   R13,R10          ; X'3100': the first move's address has a zero low byte, so the high byte decides)
         JSB   R13
        JR    GHNO
GH7      STHI  R10,R15,-2
         LDHI  R2,R0,+2
        DW    PP150
        JMP   MAKE
PP150
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
         LDHI  R2,R0,+2
        DW    PP151
        JMP   INCHECK
PP151
         MVP2  R15,R15
        LDHI  R10,R15
         JSB   R9
        JR    GH8
         LDHI  R2,R0,+2
        DW    PP152
        JMP   UNMAKE
PP152
        JR    GHFREE
GH8      LDHI  R2,R0,+2
        DW    PP153
        JMP   RESETST
PP153
         LDHI  R2,R0,+2
        DW    PP154
        JMP   SHOWB
PP154
         LDHI  R2,R0,+2
        DW    PP155
        JMP   CHKMSG
PP155
        JMP   GTURN
GHNO    MOVE  R10,R10
GHFREE   LDHI  R2,R0,+2
        DW    PP156
        JMP   RESETST
PP156
GHBAD    LDHI  R6,R0,+2
        DW    TILLEG
         LDHI  R2,R0,+2
        DW    PP157
        JMP   MSG
PP157
        JMP   GHUMAN
; RESETST: the move list and the undo stack empty (game moves are never taken back)
RESETST  LDHI  R9,R0,+2
        DW    MSP
         LDHI  R13,R0,+2
        DW    MOVES
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    UNDOP
         LDHI  R13,R0,+2
        DW    UNDO
        STHI  R13,R9
         MOVE  R0,R2
; PROMOIN: R8 = the piece type for the display code R13 (Q 5, R 4, B 3, N 2 or the digit), 0 if none
PROMOIN EMIT  R8,5
        EMIT  R9,X'11'
         JHL   R13,R9
        JR    PI9
        EMIT  R8,4
        EMIT  R9,X'12'
         JHL   R13,R9
        JR    PI9
        EMIT  R8,3
        EMIT  R9,X'02'
         JHL   R13,R9
        JR    PI9
        EMIT  R8,2
        EMIT  R9,X'0E'
         JHL   R13,R9
        JR    PI9
        MOVE  R8,R13
        SUBI  R8,X'1A'         ; a digit 2-5
PI9      MOVE  R0,R2
; CHKMSG: CHECK on row 12 if the side to move is in check
CHKMSG   STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    SIDE
        LDBI  R11,R9
         LDHI  R12,R0,+2
        DW    X'0028'
         LDHI  R2,R0,+2
        DW    PP158
        JMP   INCHECK
PP158
         JSB   R9
        JR    CK9
         LDHI  R6,R0,+2
        DW    TCHECK
         LDHI  R2,R0,+2
        DW    PP159
        JMP   MSG2
PP159
CK9      MVP2  R15,R15
        LDHI  R2,R15
         MOVE  R0,R2
; SEARCHROOT2: SEARCHROOT without resetting MSP/UNDOP (the game's move list and undo stack continue).
SEARCHROOT2 STHI  R2,R15,-2
         LDHI  R9,R0,+2
        DW    NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    BESTF
        STHI  R13,R9
         LDHI  R9,R0,+2
        DW    PLY
        STBI  R13,R9
        JMP   SRT2

; ---------------------------------------------------------------------------------------------------------
; MAIN: for now a perft service for the host harness: it calls PERFT and parks at DONE.
MAIN     LDHI  R9,R0,+2
        DW    MODE
        LDBI  R9,R9
         JNO   R9
        JR    MAIN2
         LDHI  R2,R0,+2
        DW    PP160
        JMP   PERFT
PP160
        JR    DONE
MAIN2    LDHI  R2,R0,+2
        DW    PP161
        JMP   SEARCHROOT
PP161
DONE    JR    DONE

; piece-square tables (material + position, White's view; black reads square 119-s): generated by mkpst
        ORG   X'2B00'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0064',X'0064',X'0064'
        DW    X'0064',X'0064',X'0064',X'0064',X'0064',X'0000',X'0000',X'0069'
        DW    X'0069',X'0069',X'006E',X'006E',X'0069',X'0069',X'0069',X'0000'
        DW    X'0000',X'006E',X'006E',X'006E',X'0078',X'0078',X'006E',X'006E'
        DW    X'006E',X'0000',X'0000',X'0073',X'0073',X'0073',X'0082',X'0082'
        DW    X'0073',X'0073',X'0073',X'0000',X'0000',X'0078',X'0078',X'0078'
        DW    X'008C',X'008C',X'0078',X'0078',X'0078',X'0000',X'0000',X'007D'
        DW    X'007D',X'007D',X'0096',X'0096',X'007D',X'007D',X'007D',X'0000'
        DW    X'0000',X'00A0',X'00A0',X'00A0',X'00BE',X'00BE',X'00A0',X'00A0'
        DW    X'00A0',X'0000',X'0000',X'0087',X'0087',X'0087',X'00AA',X'00AA'
        DW    X'0087',X'0087',X'0087',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        ORG   X'2C00'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'010E',X'011A',X'0126'
        DW    X'0132',X'0132',X'0126',X'011A',X'010E',X'0000',X'0000',X'011A'
        DW    X'0126',X'0132',X'013E',X'013E',X'0132',X'0126',X'011A',X'0000'
        DW    X'0000',X'0126',X'0132',X'013E',X'014A',X'014A',X'013E',X'0132'
        DW    X'0126',X'0000',X'0000',X'0132',X'013E',X'014A',X'0156',X'0156'
        DW    X'014A',X'013E',X'0132',X'0000',X'0000',X'0132',X'013E',X'014A'
        DW    X'0156',X'0156',X'014A',X'013E',X'0132',X'0000',X'0000',X'0126'
        DW    X'0132',X'013E',X'014A',X'014A',X'013E',X'0132',X'0126',X'0000'
        DW    X'0000',X'011A',X'0126',X'0132',X'013E',X'013E',X'0132',X'0126'
        DW    X'011A',X'0000',X'0000',X'010E',X'011A',X'0126',X'0132',X'0132'
        DW    X'0126',X'011A',X'010E',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        ORG   X'2D00'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0136',X'013B',X'0140'
        DW    X'0145',X'0145',X'0140',X'013B',X'0136',X'0000',X'0000',X'013B'
        DW    X'0140',X'0145',X'014A',X'014A',X'0145',X'0140',X'013B',X'0000'
        DW    X'0000',X'0140',X'0145',X'014A',X'014F',X'014F',X'014A',X'0145'
        DW    X'0140',X'0000',X'0000',X'0145',X'014A',X'014F',X'0154',X'0154'
        DW    X'014F',X'014A',X'0145',X'0000',X'0000',X'0145',X'014A',X'014F'
        DW    X'0154',X'0154',X'014F',X'014A',X'0145',X'0000',X'0000',X'0140'
        DW    X'0145',X'014A',X'014F',X'014F',X'014A',X'0145',X'0140',X'0000'
        DW    X'0000',X'013B',X'0140',X'0145',X'014A',X'014A',X'0145',X'0140'
        DW    X'013B',X'0000',X'0000',X'0136',X'013B',X'0140',X'0145',X'0145'
        DW    X'0140',X'013B',X'0136',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        ORG   X'2E00'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'01F4',X'01F4',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'0000',X'0000',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'0000'
        DW    X'0000',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4'
        DW    X'01F4',X'0000',X'0000',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'0000',X'0000',X'01F4',X'01F4',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'0000',X'0000',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4',X'0000'
        DW    X'0000',X'01FE',X'01FE',X'01FE',X'01FE',X'01FE',X'01FE',X'01FE'
        DW    X'01FE',X'0000',X'0000',X'01F4',X'01F4',X'01F4',X'01F4',X'01F4'
        DW    X'01F4',X'01F4',X'01F4',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        ORG   X'2F00'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0370',X'0374',X'0378'
        DW    X'037C',X'037C',X'0378',X'0374',X'0370',X'0000',X'0000',X'0374'
        DW    X'0378',X'037C',X'0380',X'0380',X'037C',X'0378',X'0374',X'0000'
        DW    X'0000',X'0378',X'037C',X'0380',X'0384',X'0384',X'0380',X'037C'
        DW    X'0378',X'0000',X'0000',X'037C',X'0380',X'0384',X'0388',X'0388'
        DW    X'0384',X'0380',X'037C',X'0000',X'0000',X'037C',X'0380',X'0384'
        DW    X'0388',X'0388',X'0384',X'0380',X'037C',X'0000',X'0000',X'0378'
        DW    X'037C',X'0380',X'0384',X'0384',X'0380',X'037C',X'0378',X'0000'
        DW    X'0000',X'0374',X'0378',X'037C',X'0380',X'0380',X'037C',X'0378'
        DW    X'0374',X'0000',X'0000',X'0370',X'0374',X'0378',X'037C',X'037C'
        DW    X'0378',X'0374',X'0370',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        ORG   X'3000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'001E',X'0014',X'000A'
        DW    X'0000',X'0000',X'000A',X'0014',X'001E',X'0000',X'0000',X'000A'
        DW    X'0000',X'FFF6',X'FFEC',X'FFEC',X'FFF6',X'0000',X'000A',X'0000'
        DW    X'0000',X'FFF6',X'FFEC',X'FFE2',X'FFD8',X'FFD8',X'FFE2',X'FFEC'
        DW    X'FFF6',X'0000',X'0000',X'FFE2',X'FFD8',X'FFCE',X'FFCE',X'FFCE'
        DW    X'FFCE',X'FFD8',X'FFE2',X'0000',X'0000',X'FFCE',X'FFCE',X'FFCE'
        DW    X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'0000',X'0000',X'FFCE'
        DW    X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'0000'
        DW    X'0000',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE'
        DW    X'FFCE',X'0000',X'0000',X'FFCE',X'FFCE',X'FFCE',X'FFCE',X'FFCE'
        DW    X'FFCE',X'FFCE',X'FFCE',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'
        DW    X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000',X'0000'

