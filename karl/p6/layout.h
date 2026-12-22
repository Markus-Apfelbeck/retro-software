/*
 * layout.h -- offsets of the engine's structures as the assembly of p6/ uses them, in bytes. c/board.c checks them at
 * compile time (KARL_LAYOUT_CHECKS). Our own code, MIT licence.
 */
#ifndef KARL_P6_LAYOUT_H
#define KARL_P6_LAYOUT_H

#define B_SQ 192                /* SQUARES(b)[0] */
#define B_SIDE 896
#define B_KING 904
#define B_COUNT 1608

#define KARL_LAYOUT_CHECKS \
    typedef char karl_layout_sq[offsetof(Board, squares) + SQ_MARGIN * sizeof(int) == B_SQ ? 1 : -1]; \
    typedef char karl_layout_side[offsetof(Board, side) == B_SIDE ? 1 : -1]; \
    typedef char karl_layout_king[offsetof(Board, king) == B_KING ? 1 : -1]; \
    typedef char karl_layout_count[offsetof(Board, count) == B_COUNT ? 1 : -1]

#endif
