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
ENTRY   LI    R15,STACK        ; the host harness's entry (perft / search)
        CALL  INIT
        JMP   MAIN

; INIT: the castling masks: X'FF' everywhere, the six rook and king squares clear their rights
INIT    LI    R9,CMASK
        EMIT  R8,120
        EMIT  R13,X'FF'
IN1     STBI  R13,R9,+1
        SUBI  R8,0
        B.NZ  R8,IN1
        LI    R9,CMASK+21
        EMIT  R13,X'FD'
        STBI  R13,R9
        LI    R9,CMASK+25
        EMIT  R13,X'FC'
        STBI  R13,R9
        LI    R9,CMASK+28
        EMIT  R13,X'FE'
        STBI  R13,R9
        LI    R9,CMASK+91
        EMIT  R13,X'F7'
        STBI  R13,R9
        LI    R9,CMASK+95
        EMIT  R13,X'F3'
        STBI  R13,R9
        LI    R9,CMASK+98
        EMIT  R13,X'FB'
        STBI  R13,R9
        RET

; ---------------------------------------------------------------------------------------------------------
; Direction tables (bytes): knight 8, king and queen 8 (diagonals first, then orthogonals), so bishop = the
; first 4 of KINGD and rook = the last 4.
KNIGHTD DB    256-21,256-19,256-12,256-8,8,12,19,21
KINGD   DB    256-11,256-9,9,11,256-10,256-1,1,10
        EVEN

; ---------------------------------------------------------------------------------------------------------
; GEN: the pseudo-legal moves of SIDE, appended at MSP (MSP moves on). CAPONLY = 1: captures and queening only.
; Uses R3-R14 (R12 board page, R11 side are set here). Keeps R2 on the stack.
GEN     PUSH  R2
        LI    R12,X'0028'
        LI    R9,SIDE
        LDBI  R11,R9           ; R11 lo = side
        LI    R9,MSP
        LDHI  R10,R9           ; R10 = move write pointer
        EMIT  R3,21            ; from = a1
        LTH   R3,R12
GLOOP   LDBI  R5,R3            ; R5 = piece on the from square
        B.Z   R5,GNEXTSQ
        B.FF  R5,GNEXTSQ
        MOVE  R9,R5
        XOR   R9,R11
        EMIT  R13,X'08'
        B.SOME R9,R13,GNEXTSQ  ; not the side's piece
        MOVE  R9,R5
        CLRI  R9,X'F8'         ; R9 = piece type 1-6
        EMIT  R13,1
        FB.EQ R9,R13,GPAWN
        EMIT  R13,2
        FB.EQ R9,R13,GKNIGHT
        EMIT  R13,6
        FB.EQ R9,R13,GKING
        EMIT  R13,3
        FB.EQ R9,R13,GBISHOP
        EMIT  R13,4
        FB.EQ R9,R13,GROOK
        JMP   GQUEEN
GNEXTSQ MVP1  R3,R3
        EMIT  R13,99
        B.LO  R3,R13,GLOOP
        LI    R9,MSP
        STHI  R10,R9
        POP   R2
        RET

; the steppers: R7 = direction table, R8 = count
GKNIGHT LI    R7,KNIGHTD
        EMIT  R8,8
        JMP   GSTEP
GKING   LI    R7,KINGD
        EMIT  R8,8
        CALL  GSTEPS
        JMP   GCASTLE
GSTEP   CALL  GSTEPS
        JMP   GNEXTSQ
; GSTEPS: one step in each of R8 directions from R3 (R7 table); returns to R2 (R2 saved by the caller's CALL)
GSTEPS  PUSH  R2
GST1    LDBI  R9,R7,+1         ; direction
        MOVE  R4,R3
        ADD   R4,R9
        LTH   R4,R12
        LDBI  R6,R4            ; target
        B.FF  R6,GST2
        B.Z   R6,GSTQ
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
        B.NONE R9,R13,GST2     ; own piece
        CALL  ADDCAP
        JR    GST2
GSTQ    CALL  ADDQUIET
GST2    SUBI  R8,0
        B.NZ  R8,GST1
        POP   R2
        RET

; the sliders: R7 = table, R8 = count
GBISHOP LI    R7,KINGD
        EMIT  R8,4
        JR    GSLIDE
GROOK   LI    R7,KINGD+4
        EMIT  R8,4
        JR    GSLIDE
GQUEEN  LI    R7,KINGD
        EMIT  R8,8
GSLIDE  LDBI  R14,R7,+1        ; R14 = direction
        MOVE  R4,R3
GSL1    ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
        B.FF  R6,GSL3
        B.Z   R6,GSL2
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
        B.NONE R9,R13,GSL3     ; own piece: stop
        CALL  ADDCAP
        JR    GSL3
GSL2    CALL  ADDQUIET
        JR    GSL1
GSL3    SUBI  R8,0
        B.NZ  R8,GSLIDE
        JMP   GNEXTSQ

; ADDQUIET / ADDCAP: the move R3 -> R4 (flags 0); ADDCAP scores it by the victim R6 and the mover R5.
ADDQUIET LI   R9,CAPONLY
        LDBI  R9,R9
        B.NZ  R9,ADQ9
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
        STBI  R9,R10,+1
ADQ9    RET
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
        RET

; the pawn: forward 10 (white) or -10 (black); start rank 3x (white) / 8x (black); last rank 9x / 2x
GPAWN   EMIT  R14,10
        EMIT  R13,8
        B.NE  R11,R13,GP1
        EMIT  R14,256-10
GP1     MOVE  R4,R3
        ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
        B.NZ  R6,GPCAPS        ; blocked
        CALL  PROMOK           ; R9 = 1 if R4 is on the last rank
        B.Z   R9,GP2
        CALL  ADDPROMO         ; queening even in CAPONLY
        JR    GPCAPS
GP2     CALL  ADDQUIET
        CALL  STARTRK          ; R9 = 1 if R3 is on the start rank
        B.Z   R9,GPCAPS
        ADD   R4,R14
        LTH   R4,R12
        LDBI  R6,R4
        B.NZ  R6,GPCAPS
        LI    R9,CAPONLY
        LDBI  R9,R9
        B.NZ  R9,GPCAPS
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,X'10'         ; double step
        STBI  R9,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
GPCAPS  EMIT  R7,1             ; the two diagonals: forward -1 and +1
        CALL  GPC
        EMIT  R7,256-1
        CALL  GPC
        JMP   GNEXTSQ
; GPC: the pawn capture towards forward (R14) + R7
GPC     PUSH  R2
        MOVE  R4,R3
        ADD   R4,R14
        LTH   R4,R12
        ADD   R4,R7
        LTH   R4,R12
        LDBI  R6,R4
        B.FF  R6,GPC9
        B.Z   R6,GPCEP
        MOVE  R9,R6
        XOR   R9,R11
        EMIT  R13,X'08'
        B.NONE R9,R13,GPC9     ; own piece
        CALL  PROMOK
        B.Z   R9,GPC1
        CALL  ADDPROMO
        JR    GPC9
GPC1    CALL  ADDCAP
        JR    GPC9
GPCEP   LI    R9,EPSQ
        LDBI  R9,R9
        B.Z   R9,GPC9
        B.NE  R9,R4,GPC9
        STBI  R3,R10,+1        ; en passant: scored as a pawn capture
        STBI  R4,R10,+1
        EMIT  R9,X'40'
        STBI  R9,R10,+1
        EMIT  R9,X'9F'
        STBI  R9,R10,+1
GPC9    POP   R2
        RET
; PROMOK: R9 = 1 when lo R4 is on rank 8 (91-98) or rank 1 (21-28)
PROMOK  EMIT  R9,0
        EMIT  R13,90
        B.HI  R4,R13,PRK1
        EMIT  R13,29
        B.HS  R4,R13,PRK9
PRK1    EMIT  R9,1
PRK9    RET
; STARTRK: R9 = 1 when R3 is on rank 2 (white, 31-38) or rank 7 (black, 81-88)
STARTRK EMIT  R9,0
        EMIT  R6,8
        B.EQ  R11,R6,STK2
        EMIT  R6,30
        B.LS  R3,R6,STK9
        EMIT  R6,39
        B.HS  R3,R6,STK9
        EMIT  R9,1
        RET
STK2    EMIT  R6,80
        B.LS  R3,R6,STK9
        EMIT  R6,89
        B.HS  R3,R6,STK9
        EMIT  R9,1
STK9    RET
; ADDPROMO: four moves R3 -> R4 promoting to Q (score 255), N, R, B
ADDPROMO PUSH R2
        EMIT  R13,5
        EMIT  R9,255
        CALL  ADDP1
        EMIT  R13,2
        EMIT  R9,0
        CALL  ADDP1
        EMIT  R13,4
        CALL  ADDP1
        EMIT  R13,3
        CALL  ADDP1
        POP   R2
        RET
ADDP1   STBI  R3,R10,+1
        STBI  R4,R10,+1
        STBI  R13,R10,+1
        STBI  R9,R10,+1
        RET

; castling: the king on its square, the right, empty squares, the king and the crossed square not attacked
GCASTLE LI    R9,CAPONLY
        LDBI  R9,R9
        FB.NZ R9,GNEXTSQ
        LI    R9,CASTLE
        LDBI  R14,R9           ; R14 = rights
        EMIT  R9,25            ; e1
        EMIT  R13,8
        B.NE  R11,R13,GC1
        EMIT  R9,95            ; e8
        ROTR  R14,1            ; the black rights to bits 0-1 (rotate right 2)
        ROTR  R14,1
GC1     FB.NE R3,R9,GNEXTSQ
        MOVE  R9,R14
        CLRI  R9,X'FC'
        FB.Z  R9,GNEXTSQ       ; no right left
        CALL  INCHECK          ; R9 = 1 if the side's king is attacked
        FB.NZ R9,GNEXTSQ
        EMIT  R9,1
        B.NONE R14,R9,GC5      ; no king's side right
        MOVE  R4,R3
        MVP1  R4,R4
        LDBI  R6,R4
        B.NZ  R6,GC5
        MVP1  R4,R4
        LDBI  R6,R4
        B.NZ  R6,GC5
        MOVE  R4,R3            ; the crossed square f1/f8 not attacked
        MVP1  R4,R4
        CALL  ATTBYOPP
        B.NZ  R9,GC5
        MOVE  R4,R3
        MVP2  R4,R4
        STBI  R3,R10,+1
        STBI  R4,R10,+1
        EMIT  R9,X'20'
        STBI  R9,R10,+1
        EMIT  R9,0
        STBI  R9,R10,+1
GC5     EMIT  R9,2
        FB.NONE R14,R9,GNEXTSQ ; no queen's side right
        MOVE  R4,R3
        MVM1  R4,R4
        LDBI  R6,R4
        FB.NZ R6,GNEXTSQ
        MVM1  R4,R4
        LDBI  R6,R4
        FB.NZ R6,GNEXTSQ
        MVM1  R4,R4
        LDBI  R6,R4
        FB.NZ R6,GNEXTSQ
        MOVE  R4,R3
        MVM1  R4,R4
        CALL  ATTBYOPP
        FB.NZ R9,GNEXTSQ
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
INCHECK PUSH  R4
        LI    R4,KSQ
        ADD   R4,R11
        LDBI  R4,R4
        LTH   R4,R12
        PUSH  R2
        CALL  ATTBYOPP
        POP   R2
        POP   R4
        RET
ATTBYOPP PUSH R2
        PUSH  R3
        PUSH  R7
        PUSH  R8
        PUSH  R14
        MOVE  R13,R11          ; R13 = the attacker's colour bit
        EMIT  R6,8
        XOR   R13,R6
        ; knights
        LI    R7,KNIGHTD
        EMIT  R8,8
        MOVE  R14,R13
        SETI  R14,2            ; an attacking knight
AT1     LDBI  R9,R7,+1
        MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
        FB.EQ R6,R14,ATYES
        SUBI  R8,0
        B.NZ  R8,AT1
        ; king and sliders: 8 directions
        LI    R7,KINGD
        EMIT  R8,8
AT2     LDBI  R9,R7,+1         ; direction
        MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
        MOVE  R14,R13
        SETI  R14,6
        FB.EQ R6,R14,ATYES     ; the king next to it
AT3     B.NZ  R6,AT4
        ADD   R3,R9            ; slide over empty squares
        LTH   R3,R12
        LDBI  R6,R3
        JR    AT3
AT4     MOVE  R14,R13
        SETI  R14,5
        FB.EQ R6,R14,ATYES     ; queen
        MOVE  R14,R13
        SETI  R14,3            ; bishop on the first four (diagonal) directions
        EMIT  R9,4
        B.HI  R8,R9,AT5
        MOVE  R14,R13
        SETI  R14,4
AT5     FB.EQ R6,R14,ATYES
        SUBI  R8,0
        FB.NZ R8,AT2
        ; pawns: a white attacker stands at s-9 / s-11, a black one at s+9 / s+11
        MOVE  R14,R13
        SETI  R14,1
        EMIT  R9,256-9
        EMIT  R7,256-11
        B.Z   R13,AT6
        EMIT  R9,9
        EMIT  R7,11
AT6     MOVE  R3,R4
        ADD   R3,R9
        LTH   R3,R12
        LDBI  R6,R3
        FB.EQ R6,R14,ATYES
        MOVE  R3,R4
        ADD   R3,R7
        LTH   R3,R12
        LDBI  R6,R3
        FB.EQ R6,R14,ATYES
        EMIT  R9,0
        JR    ATRET
ATYES   EMIT  R9,1
ATRET   POP   R14
        POP   R8
        POP   R7
        POP   R3
        POP   R2
        RET

; ---------------------------------------------------------------------------------------------------------
; MAKE: the move at R10 (4 bytes). Saves an undo record at UNDOP (16 bytes) and moves UNDOP on; flips SIDE.
; Undo record: 0 from, 1 to, 2 flags, 3 captured piece, 4 captured square, 5 old EPSQ, 6 old CASTLE, 7 moved
; piece, 8-9 old EVAL, 10 old KSQ of the mover. Uses R3-R9, R13, R14; R10 kept; R11, R12 set.
MAKE    PUSH  R2
        LI    R12,X'0028'
        LI    R9,SIDE
        LDBI  R11,R9
        LI    R13,UNDOP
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
        B.NONE R7,R9,MK1
        EMIT  R9,10            ; en passant: the pawn behind the target square
        B.Z   R11,MKEP
        EMIT  R9,256-10
MKEP    MOVE  R8,R4
        SUB   R8,R9
        LTH   R8,R12
        LDBI  R6,R8
        EMIT  R9,0
        STBI  R9,R8
MK1     STBI  R6,R14,+1        ; captured piece
        STBI  R8,R14,+1        ; captured square
        LI    R9,EPSQ
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old EPSQ
        EMIT  R13,0
        STBI  R13,R9           ; EPSQ = 0
        LI    R9,CASTLE
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old CASTLE
        STBI  R5,R14,+1        ; moved piece
        LI    R9,EVAL
        LDHI  R13,R9
        STHI  R13,R14,+2       ; old EVAL
        LI    R9,KSQ
        ADD   R9,R11
        LDBI  R13,R9
        STBI  R13,R14,+1       ; old king square
        ADDI  R14,4            ; to the record's end (16 bytes)
        LI    R9,UNDOP
        STHI  R14,R9
        ; the board
        MOVE  R9,R5
        MOVE  R13,R7
        CLRI  R13,X'F8'
        B.Z   R13,MK2
        MOVE  R9,R13           ; promotion: the new piece in the side's colour
        ORB   R9,R11
MK2     STBI  R9,R4
        EMIT  R9,0
        STBI  R9,R3
        CALL  EVALMV
        ; the king: its square, and the rook when castling
        MOVE  R9,R5
        CLRI  R9,X'F8'
        EMIT  R13,6
        B.NE  R9,R13,MK4
        LI    R9,KSQ
        ADD   R9,R11
        STBI  R4,R9
        EMIT  R9,X'20'
        B.NONE R7,R9,MK4
        MOVE  R8,R4            ; castling: rook from h (to+1) to f (to-1), or from a (to-2) to d (to+1)
        MVP1  R8,R8
        MOVE  R9,R4
        MVM1  R9,R9
        B.HI  R4,R3,MK3
        MOVE  R8,R4
        MVM2  R8,R8
        MOVE  R9,R4
        MVP1  R9,R9
MK3     LDBI  R13,R8
        STBI  R13,R9
        EMIT  R13,0
        STBI  R13,R8
MK4     EMIT  R9,X'10'         ; double step: the en passant square between
        B.NONE R7,R9,MK5
        MOVE  R9,R3
        ADD   R9,R4
        SHFTR R9,1
        LI    R13,EPSQ
        STBI  R9,R13
MK5     LI    R9,CMASK         ; rights: AND the masks of both squares
        ORB   R9,R3
        LDBI  R8,R9
        LI    R9,CMASK
        ORB   R9,R4
        LDBI  R6,R9
        AND   R8,R6
        LI    R9,CASTLE
        LDBI  R6,R9
        AND   R6,R8
        STBI  R6,R9
        LI    R9,SIDE          ; the other side to move
        EMIT  R13,8
        XOR   R11,R13
        STBI  R11,R9
        POP   R2
        RET

; UNMAKE: takes back the last move made (the undo record before UNDOP).
UNMAKE  LI    R12,X'0028'
        LI    R13,UNDOP
        LDHI  R14,R13
        SUBI  R14,15           ; back 16 bytes
        STHI  R14,R13
        LI    R9,SIDE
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
        LI    R13,EPSQ
        STBI  R9,R13
        LDBI  R9,R14,+1
        LI    R13,CASTLE
        STBI  R9,R13
        LDBI  R5,R14,+1        ; moved piece
        LDHI  R9,R14,+2
        LI    R13,EVAL
        STHI  R9,R13
        LDBI  R9,R14,+1        ; old king square
        LI    R13,KSQ
        ADD   R13,R11
        STBI  R9,R13
        STBI  R5,R3            ; the piece back
        EMIT  R9,0
        STBI  R9,R4
        STBI  R6,R8            ; the captured piece back (en passant: its own square)
        EMIT  R9,X'20'         ; castling: the rook back
        B.NONE R7,R9,UM9
        MOVE  R8,R4
        MVP1  R8,R8
        MOVE  R9,R4
        MVM1  R9,R9
        B.HI  R4,R3,UM3
        MOVE  R8,R4
        MVM2  R8,R8
        MOVE  R9,R4
        MVP1  R9,R9
UM3     LDBI  R13,R9
        STBI  R13,R8
        EMIT  R13,0
        STBI  R13,R9
UM9     RET

; ---------------------------------------------------------------------------------------------------------
; PERFT: NODES = the number of legal move sequences of PDEPTH plies from the position.
PERFT   PUSH  R2
        LI    R9,NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
        LI    R9,MSP
        LI    R13,MOVES
        STHI  R13,R9
        LI    R9,UNDOP
        LI    R13,UNDO
        STHI  R13,R9
        LI    R9,CAPONLY
        EMIT  R13,0
        STBI  R13,R9
        LI    R9,PDEPTH
        LDBI  R8,R9
        CALL  PF
        POP   R2
        RET
; PF: R8 = plies left (>= 1)
PF      PUSH  R2
        LI    R9,MSP
        LDHI  R10,R9           ; the first move of this ply
        PUSH  R10              ; kept to free the ply's moves at the end
        PUSH  R10              ; the current move
        PUSH  R8
        CALL  GEN
        POP   R8
        LI    R9,MSP
        LDHI  R13,R9
        PUSH  R13              ; the end of this ply's moves
PF1     POP   R13
        POP   R10
        PUSH  R10
        PUSH  R13
        B.NE  R10,R13,PF2
        MOVE  R9,R10           ; compare the high bytes too
        HTL   R9,R9
        MOVE  R6,R13
        HTL   R6,R6
        B.EQ  R9,R6,PF9
PF2     PUSH  R8
        CALL  MAKE
        LI    R9,SIDE          ; legal if the mover's king is not attacked: R11 = mover
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
        CALL  INCHECK
        B.NZ  R9,PF5
        POP   R8
        PUSH  R8
        SUBI  R8,0
        B.NZ  R8,PF4
        LI    R9,NODES+2       ; count
        LDHI  R13,R9
        MVP1  R13,R13
        STHI  R13,R9
        B.NZ  R13,PF5
        HTL   R6,R13
        B.NZ  R6,PF5
        LI    R9,NODES
        LDHI  R13,R9
        MVP1  R13,R13
        STHI  R13,R9
        JR    PF5
PF4     CALL  PF
PF5     CALL  UNMAKE
        POP   R8
        POP   R13              ; next move
        POP   R10
        ADDI  R10,3
        PUSH  R10
        PUSH  R13
        JMP   PF1
PF9     POP   R13
        POP   R10
        POP   R10              ; the first move
        LI    R9,MSP           ; free this ply's moves
        STHI  R10,R9
        POP   R2
        RET


; ---------------------------------------------------------------------------------------------------------
; PSTVAL: R9 = the value (material + position, from its own side's view) of piece R9 on square lo R13.
; Uses R13, R14.
PSTVAL  MOVE  R14,R9
        CLRI  R14,X'F7'        ; the colour bit
        B.Z   R14,PV1
        EMIT  R14,119          ; black reads the turned board
        SUB   R14,R13
        MOVE  R13,R14
PV1     ADD   R13,R13          ; 2 x square
        CLRI  R9,X'F8'
        EMIT  R14,X'2A'
        ADD   R14,R9           ; the table's page
        LTH   R13,R14
        LDHI  R9,R13
        RET
; EVALMV (from MAKE): EVAL changes by the move R3 -> R4 of piece R5, capturing R6 on R8; side R11.
EVALMV  PUSH  R2
        PUSH  R7
        LDBI  R9,R4            ; the piece now standing on the to square (a promotion's new piece)
        MOVE  R13,R4
        CALL  PSTVAL
        MOVE  R7,R9            ; R7 = its new value
        MOVE  R9,R5
        MOVE  R13,R3
        CALL  PSTVAL
        SUB   R7,R9            ; R7 -= the old value (16 bits)
        HTL   R13,R9
        HTL   R14,R7
        SUB   R14,R13
        LTH   R7,R14
        B.Z   R6,EV1
        MOVE  R9,R6            ; + the captured piece's value
        MOVE  R13,R8
        CALL  PSTVAL
        ADD   R7,R9
        HTL   R13,R9
        HTL   R14,R7
        ADD   R14,R13
        LTH   R7,R14
EV1     LI    R13,EVAL
        LDHI  R9,R13
        B.NZ  R11,EV2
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
EV3     LI    R13,EVAL
        STHI  R9,R13
        POP   R7
        POP   R2
        RET
; EVALALL: EVAL from the board (white pieces add, black subtract)
EVALALL PUSH  R2
        LI    R12,X'0028'
        EMIT  R7,0
        LTH   R7,R7            ; R7 = 0: the sum
        EMIT  R3,21
        LTH   R3,R12
EA1     LDBI  R9,R3
        B.Z   R9,EA3
        B.FF  R9,EA3
        MOVE  R5,R9
        MOVE  R13,R3
        CALL  PSTVAL
        EMIT  R13,8
        B.SOME R5,R13,EA2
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
        B.LO  R3,R13,EA1
        LI    R13,EVAL
        STHI  R7,R13
        POP   R2
        RET
; SCORE: R9 = EVAL from the view of the side to move. Uses R13, R14.
SCORE   LI    R13,EVAL
        LDHI  R9,R13
        LI    R13,SIDE
        LDBI  R13,R13
        B.Z   R13,SC9
NEG9    EMIT  R14,X'FF'        ; R9 = -R9
        XOR   R9,R14
        HTL   R13,R9
        XOR   R13,R14
        LTH   R9,R13
        MVP1  R9,R9
SC9     RET
; CMPGT: R13 = 1 if R9 > R14 (signed 16 bits). Keeps R9, R14; uses R6, R7 (saved).
CMPGT   PUSH  R6
        PUSH  R7
        HTL   R6,R9
        EMIT  R13,X'80'
        XOR   R6,R13
        HTL   R7,R14
        XOR   R7,R13
        EMIT  R13,0
        B.HI  R6,R7,CG1
        B.LO  R6,R7,CG9
        B.LS  R9,R14,CG9
CG1     EMIT  R13,1
CG9     POP   R7
        POP   R6
        RET
; GETFP: R13 = the frame of PLY. Uses R9.
GETFP   LI    R9,PLY
        LDBI  R9,R9
        ROTR  R9,4             ; x 16 (ply < 16)
        LI    R13,FRAMES
        ORB   R13,R9
        RET

; ---------------------------------------------------------------------------------------------------------
; SEARCH: negamax with alpha-beta. The frame of PLY holds depth, alpha, beta; the value goes to RESULT.
; Depth 0: the quiescence search (stand pat, then captures and queening).
SEARCH  PUSH  R2
        CALL  GETFP
        MOVE  R3,R13           ; R3 = frame
        EMIT  R9,0
        MOVE  R4,R3
        ADDI  R4,13            ; +14
        STBI  R9,R4            ; quiescence flag = 0
        MOVE  R4,R3
        ADDI  R4,11            ; +12 depth
        LDBI  R9,R4
        LI    R6,NODES+2       ; count the node
        LDHI  R7,R6
        MVP1  R7,R7
        STHI  R7,R6
        FB.NZ R9,SFULL
        ; quiescence: stand pat
        EMIT  R9,1
        MOVE  R4,R3
        ADDI  R4,13
        STBI  R9,R4            ; quiescence flag = 1
        CALL  SCORE
        MOVE  R4,R3
        ADDI  R4,3             ; +4 best = stand pat
        STHI  R9,R4
        LI    R6,PLY           ; deep enough: the stand pat value
        LDBI  R6,R6
        EMIT  R7,14
        FB.HS R6,R7,SRET
        MOVE  R4,R3
        MVP2  R4,R4            ; +2 beta
        LDHI  R14,R4
        CALL  CMPGT            ; stand pat > beta - 1 ... (>= beta): cut
        FB.NZ R13,SRET
        LDHI  R13,R4           ; equal to beta also cuts
        B.NE  R9,R13,SQ1
        HTL   R6,R9
        HTL   R7,R13
        FB.EQ R6,R7,SRET
SQ1     LDHI  R14,R3           ; alpha
        CALL  CMPGT
        B.Z   R13,SQ2
        STHI  R9,R3            ; alpha = stand pat
SQ2     EMIT  R9,1
        JR    SGEN
SFULL   LI    R9,-INF          ; best = -infinity
        MOVE  R4,R3
        ADDI  R4,3
        STHI  R9,R4
        EMIT  R9,0
SGEN    LI    R6,CAPONLY
        STBI  R9,R6
        EMIT  R9,0
        MOVE  R4,R3
        ADDI  R4,12            ; +13 legal = 0
        STBI  R9,R4
        LI    R6,MSP
        LDHI  R10,R6
        MOVE  R4,R3
        ADDI  R4,5             ; +6 first
        STHI  R10,R4,+2        ; and +8 ...
        STHI  R10,R4,+2        ; ... (overwritten below) and +10 current
        STHI  R10,R4
        PUSH  R3
        CALL  GEN
        POP   R3
        LI    R6,MSP
        LDHI  R10,R6
        MOVE  R4,R3
        ADDI  R4,7             ; +8 end
        STHI  R10,R4
SLOOP   CALL  GETFP
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9             ; +10 current
        LDHI  R10,R4
        MOVE  R4,R3
        ADDI  R4,7             ; +8 end
        LDHI  R7,R4
        B.NE  R10,R7,SL1
        HTL   R6,R10
        HTL   R9,R7
        FB.EQ R6,R9,SDONE
SL1     CALL  PICK             ; the best-scored remaining move to the current place
        CALL  MAKE
        LI    R9,SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13          ; the mover
        CALL  INCHECK
        FB.NZ R9,SILLEG
        CALL  GETFP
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
        B.Z   R8,SC1
        SUBI  R8,0
SC1     MOVE  R5,R3
        ADDI  R5,15            ; the child frame
        MOVE  R4,R5
        ADDI  R4,11
        STBI  R8,R4
        MOVE  R4,R3
        MVP2  R4,R4
        LDHI  R9,R4            ; beta
        CALL  NEG9
        STHI  R9,R5            ; child alpha
        LDHI  R9,R3            ; alpha
        CALL  NEG9
        MOVE  R4,R5
        MVP2  R4,R4
        STHI  R9,R4            ; child beta
        LI    R9,PLY
        LDBI  R13,R9
        MVP1  R13,R13
        STBI  R13,R9
        CALL  SEARCH
        LI    R9,PLY
        LDBI  R13,R9
        MVM1  R13,R13
        STBI  R13,R9
        CALL  GETFP
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9
        LDHI  R10,R4           ; the move just searched
        CALL  UNMAKE
        LI    R9,RESULT
        LDHI  R9,R9
        CALL  NEG9             ; v = -child
        MOVE  R5,R9
        CALL  GETFP            ; (GETFP uses R9)
        MOVE  R3,R13
        MOVE  R9,R5
        MOVE  R4,R3
        ADDI  R4,3
        LDHI  R14,R4           ; best
        CALL  CMPGT
        B.Z   R13,SN2
        STHI  R9,R4            ; best = v
        LI    R6,PLY
        LDBI  R6,R6
        B.NZ  R6,SN2
        MOVE  R4,R3            ; at the root: the best move
        ADDI  R4,9
        LDHI  R6,R4
        LDBI  R7,R6,+1
        LI    R13,BESTF
        STBI  R7,R13,+1
        LDBI  R7,R6,+1
        STBI  R7,R13,+1
        LDBI  R7,R6
        STBI  R7,R13
SN2     LDHI  R14,R3           ; alpha
        CALL  CMPGT
        B.Z   R13,SNEXT
        STHI  R9,R3            ; alpha = v
        MOVE  R4,R3
        MVP2  R4,R4
        LDHI  R14,R4           ; beta
        CALL  CMPGT
        FB.NZ R13,SDONE        ; v > beta: cut
        LDHI  R13,R4
        B.NE  R9,R13,SNEXT     ; v = beta: cut too
        HTL   R6,R9
        HTL   R7,R13
        FB.EQ R6,R7,SDONE
        JR    SNEXT
SILLEG  CALL  GETFP
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,9
        LDHI  R10,R4
        CALL  UNMAKE
SNEXT   CALL  GETFP
        MOVE  R4,R13
        ADDI  R4,9
        LDHI  R10,R4
        ADDI  R10,3            ; the next move
        STHI  R10,R4
        JMP   SLOOP
SDONE   CALL  GETFP
        MOVE  R3,R13
        MOVE  R4,R3
        ADDI  R4,13
        LDBI  R9,R4
        B.NZ  R9,SD2           ; quiescence: no mate test
        MOVE  R4,R3
        ADDI  R4,12
        LDBI  R9,R4
        B.NZ  R9,SD2           ; a legal move was found
        LI    R9,SIDE          ; no legal move: mate or stalemate
        LDBI  R11,R9
        LI    R12,X'0028'
        CALL  INCHECK
        EMIT  R13,0
        LTH   R13,R13          ; stalemate: 0
        B.Z   R9,SD1
        LI    R13,-MATE        ; mated: -MATE + ply
        LI    R9,PLY
        LDBI  R9,R9
        ADD   R13,R9
SD1     MOVE  R4,R3
        ADDI  R4,3
        STHI  R13,R4
SD2     MOVE  R4,R3            ; free the moves
        ADDI  R4,5
        LDHI  R10,R4
        LI    R9,MSP
        STHI  R10,R9
SRET    CALL  GETFP
        MOVE  R4,R13
        ADDI  R4,3
        LDHI  R9,R4
        LI    R13,RESULT
        STHI  R9,R13
        POP   R2
        RET

; PICK: among the moves from the frame's current one (R10) to its end (frame + 8), the one with the highest order
; score is swapped into the current place. Keeps R10; uses R3-R9, R13.
PICK    PUSH  R2
        MOVE  R4,R10           ; best so far
        MOVE  R5,R10
        ADDI  R5,2             ; +3 its score
        LDBI  R6,R5            ; best score
        MOVE  R3,R10
        CALL  GETFP
        ADDI  R13,7
        LDHI  R7,R13           ; end
PK1     ADDI  R3,3             ; next candidate
        B.NE  R3,R7,PK2
        HTL   R8,R3
        HTL   R9,R7
        B.EQ  R8,R9,PK5
PK2     MOVE  R5,R3
        ADDI  R5,2
        LDBI  R8,R5
        B.LS  R8,R6,PK1
        MOVE  R6,R8
        MOVE  R4,R3
        JR    PK1
PK5     B.NE  R4,R10,PK6       ; the best is the current one: nothing to do
        POP   R2
        RET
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
        POP   R2
        RET

; SEARCHROOT: depth PDEPTH from the position; the best move to BESTF/BESTT/BESTFL, its value to BESTS.
SEARCHROOT PUSH R2
        LI    R9,NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
        LI    R9,BESTF
        STHI  R13,R9
        LI    R9,PLY
        STBI  R13,R9
        LI    R9,MSP
        LI    R13,MOVES
        STHI  R13,R9
        LI    R9,UNDOP
        LI    R13,UNDO
        STHI  R13,R9
        CALL  EVALALL
SRT2    LI    R3,FRAMES
        LI    R9,-INF
        STHI  R9,R3            ; alpha
        LI    R9,INF
        MOVE  R4,R3
        MVP2  R4,R4
        STHI  R9,R4            ; beta
        LI    R9,PDEPTH
        LDBI  R9,R9
        MOVE  R4,R3
        ADDI  R4,11
        STBI  R9,R4
        CALL  SEARCH
        LI    R9,RESULT
        LDHI  R9,R9
        LI    R13,BESTS
        STHI  R9,R13
        POP   R2
        RET


; ---------------------------------------------------------------------------------------------------------
; The user interface. Screen: X'0200'-X'05FF', 16 rows of 64 display codes (A-Z X'01'-X'1A', 0-9 X'1B'-X'24',
; blank X'00', '*' X'3C', '.' X'2C', '-' X'52', '?' unknown: X'4C' is '='). Keyboard: the ROS's level 3 routine in
; BASIC's keyboard state (X'00A4' = X'1004') leaves each key's display code in X'00A1' (EXECUTE = X'E3').
SCREEN  EQU   X'0200'
KEYST   EQU   X'00A4'
KEYC    EQU   X'00A1'
LEVEL   EQU   X'28A8'          ; byte: search depth 1-5
CSIDE   EQU   X'28A9'          ; byte: the side the 5100 plays (0, 8, or X'FF' none)
INBUF   EQU   X'28B0'          ; 8 bytes: the typed move
INLEN   EQU   X'28B8'          ; byte

; PUTS: the text at R6 (display codes, X'FF' ends it) to the screen at R5 (moves on). Uses R9.
PUTS    LDBI  R9,R6,+1
        B.FF  R9,PU9
        STBI  R9,R5,+1
        JR    PUTS
PU9     RET
; ROWADR: R5 = the screen address of row lo R9, column 0. Uses R13.
ROWADR  LI    R5,SCREEN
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
        RET
; CLRROW: blanks rows lo R9 .. 15. Uses R5, R8, R13, R14.
CLRROW  PUSH  R2
        CALL  ROWADR
        EMIT  R13,0
        LI    R14,X'0600'
CR1     STBI  R13,R5,+1
        B.NE  R5,R14,CR1
        HTL   R8,R5
        HTL   R9,R14
        B.NE  R8,R9,CR1
        POP   R2
        RET
; SHOWB: the board, rank 8 at the top (rows 0-7), files and digits (rows 8-9).
SHOWB   PUSH  R2
        EMIT  R9,0
        CALL  CLRROW
        EMIT  R3,91            ; a8
        LI    R12,X'0028'
        LTH   R3,R12
        EMIT  R7,0             ; row
SB1     MOVE  R9,R7
        CALL  ROWADR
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
        B.Z   R9,SB4
        MOVE  R14,R9
        CLRI  R14,X'F7'
        EMIT  R13,0
        B.Z   R14,SB3
        EMIT  R13,X'3C'        ; '*' marks Black
SB3     STBI  R13,R5,+1
        CLRI  R9,X'F8'
        LI    R14,PCODES-1
        ADD   R14,R9
        LDBI  R13,R14
        JR    SB5
SB4     EMIT  R13,0
        STBI  R13,R5,+1
        EMIT  R13,X'2C'        ; '.' for an empty square
SB5     STBI  R13,R5,+1
        SUBI  R8,0
        B.NZ  R8,SB2
        SUBI  R3,17            ; back 8, down a rank: -18 ... (+1 x 8 = 8 forward, then -18)
        MVP1  R7,R7
        EMIT  R13,8
        B.NE  R7,R13,SB1
        EMIT  R9,8
        CALL  ROWADR
        LI    R6,FILESTX
        CALL  PUTS
        EMIT  R9,9
        CALL  ROWADR
        LI    R6,DIGITSTX
        CALL  PUTS
        POP   R2
        RET
PCODES  DB    X'10',X'0E',X'02',X'12',X'11',X'0B'   ; P N B R Q K
FILESTX DB    0,0,0,0,X'01',0,0,X'02',0,0,X'03',0,0,X'04',0,0,X'05',0,0,X'06',0,0,X'07',0,0,X'08',X'FF'
DIGITSTX DB   0,0,0,0,X'1C',0,0,X'1D',0,0,X'1E',0,0,X'1F',0,0,X'20',0,0,X'21',0,0,X'22',0,0,X'23',X'FF'
        EVEN

; MSG: the text R6 on row 11 (row 11 cleared first); MSG2: on row 12.
MSG     PUSH  R2
        EMIT  R9,11
        CALL  CLRROW
        EMIT  R9,11
        CALL  ROWADR
        CALL  PUTS
        POP   R2
        RET
MSG2    PUSH  R2
        EMIT  R9,12
        CALL  ROWADR
        CALL  PUTS
        POP   R2
        RET

; GETKEY: R9 = the display code of the next key (the ROS routine's X'00A1'). Uses R13.
GETKEY  LI    R13,KEYC
        EMIT  R9,X'FF'
        STBI  R9,R13
GK1     LDBI  R9,R13
        B.FF  R9,GK1
        RET

; READMV: reads a line into INBUF (at most 6 characters) with an echo on row 14; EXECUTE ends it.
READMV  PUSH  R2
        EMIT  R9,14
        CALL  CLRROW
        EMIT  R9,14
        CALL  ROWADR
        LI    R6,PROMPT
        CALL  PUTS
        LI    R3,INBUF
        EMIT  R7,0
RM1     PUSH  R5
        CALL  GETKEY
        POP   R5
        EMIT  R13,X'E3'
        B.EQ  R9,R13,RM9
        EMIT  R13,6
        B.HS  R7,R13,RM1       ; full: ignore
        STBI  R9,R3,+1
        STBI  R9,R5,+1         ; echo
        MVP1  R7,R7
        JR    RM1
RM9     LI    R13,INLEN
        STBI  R7,R13
        POP   R2
        RET
PROMPT  DB    X'19',X'0F',X'15',X'12',0,X'0D',X'0F',X'16',X'05',X'4C',0,X'FF'  ; YOUR MOVE=
        EVEN

; SQIN: R9 = the square typed at R3 (file letter A-H or digit 1-8, then a rank digit 1-8), R3 moves on 2;
; R9 = 0 if not a square. Uses R13, R14.
SQIN    LDBI  R13,R3,+1        ; the file
        EMIT  R14,X'1C'
        B.LO  R13,R14,SQ1L     ; a letter (A-H = 1-8)
        SUBI  R13,X'1A'        ; a digit '1'-'8' (X'1C'-X'23') -> 1-8: - X'1B'
SQ1L    B.Z   R13,SQBAD
        EMIT  R14,9
        B.HS  R13,R14,SQBAD
        LDBI  R14,R3,+1        ; the rank digit
        SUBI  R14,X'1B'        ; X'1C' -> 0 ... - X'1C'
        EMIT  R9,8
        B.HS  R14,R9,SQBAD
        EMIT  R9,20            ; square = 21 + file - 1 + 10 x rank = 20 + file + 10 x rank
        ADD   R9,R13
SQ2L    B.Z   R14,SQ3L
        ADDI  R9,9             ; + 10
        SUBI  R14,0
        JR    SQ2L
SQ3L    RET
SQBAD   EMIT  R9,0
        RET

; SQOUT: the square lo R9 as a letter and a digit at R5 (moves on). Uses R13, R14.
SQOUT   MOVE  R13,R9
        EMIT  R14,0            ; rank counter
SO1     EMIT  R9,30
        B.LO  R13,R9,SO2
        SUBI  R13,9            ; - 10
        MVP1  R14,R14
        JR    SO1
SO2     SUBI  R13,X'13'        ; file letter: square 21-28 -> 1-8: - 20
        STBI  R13,R5,+1
        ADDI  R14,X'1B'        ; rank digit: + X'1C'
        STBI  R14,R5,+1
        RET

; LEGALS: R7 = the number of legal moves of the side to move (from a fresh list at MSP); keeps MSP.
LEGALS  PUSH  R2
        LI    R9,MSP
        LDHI  R10,R9
        PUSH  R10              ; the first (to free the list)
        PUSH  R10              ; the current
        LI    R9,CAPONLY
        EMIT  R13,0
        STBI  R13,R9
        CALL  GEN
        LI    R9,MSP
        LDHI  R13,R9
        PUSH  R13
        EMIT  R7,0
LG1     POP   R13
        POP   R10
        B.NE  R10,R13,LG2
        HTL   R6,R10
        HTL   R9,R13
        B.EQ  R6,R9,LG9
LG2     PUSH  R10
        PUSH  R13
        PUSH  R7
        CALL  MAKE
        LI    R9,SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
        CALL  INCHECK
        POP   R7
        B.NZ  R9,LG3
        MVP1  R7,R7
LG3     PUSH  R7
        CALL  UNMAKE
        POP   R7
        POP   R13
        POP   R10
        ADDI  R10,3
        PUSH  R10
        PUSH  R13
        JR    LG1
LG9     POP   R10              ; the first: free the list
        LI    R9,MSP
        STHI  R10,R9
        POP   R2
        RET

; FINDMV: R10 = the address of the legal move from lo R3 to lo R4 (promotion piece R8, 0 = queen) in a fresh list,
; or 0. The list stays at MSP (the caller frees it).
FINDMV  PUSH  R2
        PUSH  R3
        PUSH  R4
        PUSH  R8
        LI    R9,MSP
        LDHI  R10,R9
        PUSH  R10
        LI    R9,CAPONLY
        EMIT  R13,0
        STBI  R13,R9
        CALL  GEN
        POP   R10              ; the first
        POP   R8
        POP   R4
        POP   R3
        LI    R9,MSP
        LDHI  R7,R9            ; the end
FM1     B.NE  R10,R7,FM2
        HTL   R6,R10
        HTL   R9,R7
        B.EQ  R6,R9,FM8
FM2     MOVE  R6,R10
        LDBI  R9,R6,+1
        B.NE  R9,R3,FM5
        LDBI  R9,R6,+1
        B.NE  R9,R4,FM5
        LDBI  R9,R6            ; promotion: the piece must match (Q if none given)
        CLRI  R9,X'F8'
        B.Z   R9,FM7
        MOVE  R13,R8
        B.NZ  R13,FM3
        EMIT  R13,5
FM3     B.EQ  R9,R13,FM7
FM5     ADDI  R10,3
        JR    FM1
FM7     POP   R2
        RET
FM8     EMIT  R10,0
        LTH   R10,R10
        POP   R2
        RET

; NEWGAME: the starting position.
NEWGAME PUSH  R2
        LI    R9,BOARD
        EMIT  R8,120
        EMIT  R13,X'FF'
NG1     STBI  R13,R9,+1
        SUBI  R8,0
        B.NZ  R8,NG1
        LI    R9,BOARD+21
        LI    R6,BACKRANK
        CALL  NGROW
        LI    R9,BOARD+31
        LI    R6,PAWNS
        CALL  NGROW
        EMIT  R7,4
NG2     MOVE  R6,R9
        ADDI  R9,1             ; next rank (+2: the two off-board squares)
        LI    R6,EMPTY8
        PUSH  R7
        CALL  NGROW
        POP   R7
        SUBI  R7,0
        B.NZ  R7,NG2
        ADDI  R9,1
        LI    R6,BPAWNS
        CALL  NGROW
        ADDI  R9,1
        LI    R6,BBACK
        CALL  NGROW
        LI    R9,SIDE
        EMIT  R13,0
        STBI  R13,R9,+1        ; SIDE = 0
        STBI  R13,R9,+1        ; EPSQ = 0
        EMIT  R13,15
        STBI  R13,R9           ; CASTLE = all
        LI    R9,KSQ
        EMIT  R13,25
        STBI  R13,R9
        LI    R9,KSQ+8
        EMIT  R13,95
        STBI  R13,R9
        POP   R2
        RET
NGROW   EMIT  R7,8             ; 8 bytes from R6 to R9 (R9 moves on 8)
NR1     LDBI  R13,R6,+1
        STBI  R13,R9,+1
        SUBI  R7,0
        B.NZ  R7,NR1
        RET
BACKRANK DB   4,2,3,5,6,3,2,4
PAWNS   DB    1,1,1,1,1,1,1,1
EMPTY8  DB    0,0,0,0,0,0,0,0
BPAWNS  DB    9,9,9,9,9,9,9,9
BBACK   DB    12,10,11,13,14,11,10,12
        EVEN

; texts (display codes, X'FF' ends)
TTITLE  DB    X'03',X'08',X'05',X'13',X'13',0,X'20',X'1C',X'1B',X'1B',0,X'10',X'01',X'0C',X'0D',X'FF'  ; CHESS 5100 PALM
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
GAME    LI    R15,STACK
        LI    R9,KEYST         ; BASIC's keyboard state: the ROS routine leaves each key in X'00A1'
        LI    R13,X'1004'
        STHI  R13,R9
        CALL  INIT
        LI    R9,LEVEL
        EMIT  R13,3
        STBI  R13,R9
        LI    R9,CSIDE
        EMIT  R13,8
        STBI  R13,R9
GNEW    CALL  NEWGAME
        LI    R9,MSP
        LI    R13,MOVES
        STHI  R13,R9
        LI    R9,UNDOP
        LI    R13,UNDO
        STHI  R13,R9
        CALL  EVALALL
        CALL  SHOWB
        LI    R6,TTITLE
        CALL  MSG
        EMIT  R9,13
        CALL  ROWADR
        LI    R6,THELP
        CALL  PUTS
GTURN   CALL  LEGALS           ; mate or stalemate?
        B.NZ  R7,GT1
        LI    R9,SIDE
        LDBI  R11,R9
        LI    R12,X'0028'
        CALL  INCHECK
        LI    R6,TSTALE
        B.Z   R9,GT0
        LI    R6,TMATE
GT0     CALL  MSG
        LI    R9,CSIDE         ; game over: the 5100 stops playing
        EMIT  R13,X'FF'
        STBI  R13,R9
        JMP   GHUMAN
GT1     LI    R9,SIDE
        LDBI  R11,R9
        LI    R9,CSIDE
        LDBI  R9,R9
        FB.NE R11,R9,GHUMAN
        ; the 5100's move
        LI    R6,TTHINK
        CALL  MSG
        LI    R9,LEVEL
        LDBI  R13,R9
        LI    R9,PDEPTH
        STBI  R13,R9
        CALL  SEARCHROOT2
        LI    R9,BESTF
        LDBI  R3,R9
        LI    R9,BESTT
        LDBI  R4,R9
        LI    R9,BESTFL
        LDBI  R8,R9
        CLRI  R8,X'F8'
        CALL  FINDMV
        CALL  MAKE
        CALL  RESETST
        CALL  SHOWB
        LI    R6,TIMOVE
        CALL  MSG
        LI    R9,BESTF
        LDBI  R9,R9
        CALL  SQOUT
        LI    R9,BESTT
        LDBI  R9,R9
        CALL  SQOUT
        CALL  CHKMSG
        JMP   GTURN
GHUMAN  CALL  READMV
        LI    R9,INLEN
        LDBI  R7,R9
        LI    R3,INBUF
        LDBI  R9,R3
        EMIT  R13,1
        FB.NE R7,R13,GH4       ; one character: a command
        EMIT  R13,X'1B'        ; 0: the 5100 plays the side to move
        B.NE  R9,R13,GH1
        LI    R13,SIDE
        LDBI  R13,R13
        LI    R14,CSIDE
        STBI  R13,R14
        JMP   GTURN
GH1     EMIT  R13,X'0E'        ; N: new game
        FB.EQ R9,R13,GNEW
        EMIT  R13,X'1C'        ; 1-5: level
        B.LO  R9,R13,GHBAD
        EMIT  R13,X'21'
        B.HS  R9,R13,GHBAD
        SUBI  R9,X'1A'
        LI    R13,LEVEL
        STBI  R9,R13
        JMP   GHUMAN
GH4     EMIT  R13,4
        B.LO  R7,R13,GHBAD
        CALL  SQIN
        B.Z   R9,GHBAD
        MOVE  R4,R9
        PUSH  R4
        CALL  SQIN
        POP   R4
        B.Z   R9,GHBAD
        MOVE  R13,R4           ; R3 = from, R4 = to
        MOVE  R3,R13
        MOVE  R4,R9
        EMIT  R8,0             ; a promotion letter or digit (Q R B N or 5 4 3 2)
        EMIT  R13,5
        B.LO  R7,R13,GH6
        LI    R13,INBUF+4
        LDBI  R13,R13
        CALL  PROMOIN
GH6     CALL  FINDMV
        B.NZ  R10,GH7          ; found: a move's address (B.Z tests the low byte only, and the list starts at
        HTL   R13,R10          ; X'3100': the first move's address has a zero low byte, so the high byte decides)
        B.Z   R13,GHNO
GH7     PUSH  R10
        CALL  MAKE
        LI    R9,SIDE
        LDBI  R11,R9
        EMIT  R13,8
        XOR   R11,R13
        CALL  INCHECK
        POP   R10
        B.Z   R9,GH8
        CALL  UNMAKE
        JR    GHFREE
GH8     CALL  RESETST
        CALL  SHOWB
        CALL  CHKMSG
        JMP   GTURN
GHNO    MOVE  R10,R10
GHFREE  CALL  RESETST
GHBAD   LI    R6,TILLEG
        CALL  MSG
        JMP   GHUMAN
; RESETST: the move list and the undo stack empty (game moves are never taken back)
RESETST LI    R9,MSP
        LI    R13,MOVES
        STHI  R13,R9
        LI    R9,UNDOP
        LI    R13,UNDO
        STHI  R13,R9
        RET
; PROMOIN: R8 = the piece type for the display code R13 (Q 5, R 4, B 3, N 2 or the digit), 0 if none
PROMOIN EMIT  R8,5
        EMIT  R9,X'11'
        B.EQ  R13,R9,PI9
        EMIT  R8,4
        EMIT  R9,X'12'
        B.EQ  R13,R9,PI9
        EMIT  R8,3
        EMIT  R9,X'02'
        B.EQ  R13,R9,PI9
        EMIT  R8,2
        EMIT  R9,X'0E'
        B.EQ  R13,R9,PI9
        MOVE  R8,R13
        SUBI  R8,X'1A'         ; a digit 2-5
PI9     RET
; CHKMSG: CHECK on row 12 if the side to move is in check
CHKMSG  PUSH  R2
        LI    R9,SIDE
        LDBI  R11,R9
        LI    R12,X'0028'
        CALL  INCHECK
        B.Z   R9,CK9
        LI    R6,TCHECK
        CALL  MSG2
CK9     POP   R2
        RET
; SEARCHROOT2: SEARCHROOT without resetting MSP/UNDOP (the game's move list and undo stack continue).
SEARCHROOT2 PUSH R2
        LI    R9,NODES
        EMIT  R13,0
        LTH   R13,R13
        STHI  R13,R9,+2
        STHI  R13,R9
        LI    R9,BESTF
        STHI  R13,R9
        LI    R9,PLY
        STBI  R13,R9
        JMP   SRT2

; ---------------------------------------------------------------------------------------------------------
; MAIN: for now a perft service for the host harness: it calls PERFT and parks at DONE.
MAIN    LI    R9,MODE
        LDBI  R9,R9
        B.NZ  R9,MAIN2
        CALL  PERFT
        JR    DONE
MAIN2   CALL  SEARCHROOT
DONE    JR    DONE

        INCLUDE_PST
