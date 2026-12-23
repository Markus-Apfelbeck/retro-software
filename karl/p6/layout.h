/*
 * layout.h -- offsets of the engine's structures as the assembly of p6/ uses them, in bytes. c/board.c checks them at
 * compile time (KARL_LAYOUT_CHECKS). Our own code, MIT licence.
 */
#ifndef KARL_P6_LAYOUT_H
#define KARL_P6_LAYOUT_H

/* Board; the two halves of a key and the two values of a sum follow each other. */
#define B_SQ 192                /* SQUARES(b)[0] */
#define B_SIDE 896
#define B_FULLMOVE 900
#define B_KING 904
#define B_PLIST 912
#define B_PCOUNT 1040
#define B_PIDX 1048
#define B_CASTLE 1560
#define B_EP 1564
#define B_FIFTY 1568
#define B_KEY 1572
#define B_PSQ 1580
#define B_PHASE 1588
#define B_PKEY 1592
#define B_ROOKF 1600
#define B_COUNT 1608
#define B_SLOTS 1672
#define B_PLY 1736
#define B_HIST 1740

/* Undo: from castle on, the words of the board in the board's order. */
#define U_MOVE 0
#define U_CAPTURED 4
#define U_CAPSLOT 8
#define U_CASTLE 12
#define U_EP 16
#define U_FIFTY 20
#define U_KEY 24
#define U_PSQ 32
#define U_PHASE 40
#define U_PKEY 44
#define U_ROOKF 52

/* CheckInfo; c/movegen.c checks these. */
#define CI_CHECKERS 0
#define CI_CHECKER 4
#define CI_NPINS 8
#define CI_PIN_SQ 12
#define CI_PIN_DIR 44

/* PawnEntry and EvalWeights; c/eval.c checks these. A pair is the middle game's and the end game's weight. */
#define PE_KEY 0
#define PE_MG 8
#define PE_EG 10
#define PE_KING_MG 12
#define PE_KING_EG 14
#define PE_KINGS 16
#define PE_NO_PAWN 24
#define W_BISHOP_PAIR 108
#define W_ROOK_OPEN 116
#define W_ROOK_HALF 124
#define W_TEMPO 148

#define KARL_LAYOUT(type, field, at) typedef char karl_layout_##type##_##field[offsetof(type, field) == (at) ? 1 : -1]
#define KARL_LAYOUT_CHECKS \
    typedef char karl_layout_squares[offsetof(Board, squares) + SQ_MARGIN * sizeof(int) == B_SQ ? 1 : -1]; \
    typedef char karl_layout_undo[sizeof(Undo) == 60 ? 1 : -1]; \
    KARL_LAYOUT(Board, side, B_SIDE); \
    KARL_LAYOUT(Board, fullmove, B_FULLMOVE); \
    KARL_LAYOUT(Board, king, B_KING); \
    KARL_LAYOUT(Board, plist, B_PLIST); \
    KARL_LAYOUT(Board, pcount, B_PCOUNT); \
    KARL_LAYOUT(Board, pidx, B_PIDX); \
    KARL_LAYOUT(Board, castle, B_CASTLE); \
    KARL_LAYOUT(Board, ep, B_EP); \
    KARL_LAYOUT(Board, fifty, B_FIFTY); \
    KARL_LAYOUT(Board, key_lo, B_KEY); \
    KARL_LAYOUT(Board, psq_mg, B_PSQ); \
    KARL_LAYOUT(Board, phase, B_PHASE); \
    KARL_LAYOUT(Board, pkey_lo, B_PKEY); \
    KARL_LAYOUT(Board, rook_files, B_ROOKF); \
    KARL_LAYOUT(Board, count, B_COUNT); \
    KARL_LAYOUT(Board, slots, B_SLOTS); \
    KARL_LAYOUT(Board, ply, B_PLY); \
    KARL_LAYOUT(Board, hist, B_HIST); \
    KARL_LAYOUT(Undo, move, U_MOVE); \
    KARL_LAYOUT(Undo, captured, U_CAPTURED); \
    KARL_LAYOUT(Undo, capslot, U_CAPSLOT); \
    KARL_LAYOUT(Undo, castle, U_CASTLE); \
    KARL_LAYOUT(Undo, ep, U_EP); \
    KARL_LAYOUT(Undo, fifty, U_FIFTY); \
    KARL_LAYOUT(Undo, key_lo, U_KEY); \
    KARL_LAYOUT(Undo, psq_mg, U_PSQ); \
    KARL_LAYOUT(Undo, phase, U_PHASE); \
    KARL_LAYOUT(Undo, pkey_lo, U_PKEY); \
    KARL_LAYOUT(Undo, rook_files, U_ROOKF)

#endif
