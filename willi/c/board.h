/*
 * board.h -- Willi, the engine core: board representation, moves, make/unmake.
 *
 * Representation: a 0x88 mailbox with piece lists.
 *
 *   - 0x88: square = 16 * rank + file; a square index s is off the board exactly when
 *     (s & 0x88) != 0, so ray walks need one AND per step and no border table. The
 *     difference of two on-board squares is unique for every (file, rank) displacement,
 *     which lets a single 239-entry table answer "are these two squares aligned, and with
 *     which unit step" (see dir_between[] in board.c).
 *   - Piece lists: the generator visits the side's at most 16 pieces instead of scanning
 *     64 squares. pidx[] maps a square to its slot so that captures remove in O(1).
 *
 * Integer widths: everything that must be bit-identical between the host (LP64 gcc) and
 * the 68k machines (NeXT cc 2.7.2.1 on the 68040, D-CC on the 68010; ILP32) is declared
 * u32 = unsigned int, which is 32 bits on all of them. Node counters are 64 bits ("long long",
 * accepted by gcc and NeXT cc) where the compiler has such a type, else 32 (config.h); they
 * are only ever added to and printed by our own routine, so the engine needs no 64-bit
 * division helpers from the target's runtime library.
 *
 * C89 with block comments only, so that it builds unchanged with NeXT's compiler and with
 * the 1989 Diab D-CC.
 * Our own code, MIT licence.
 */
#ifndef WILLI_BOARD_H
#define WILLI_BOARD_H

#include "config.h"             /* the target's settings (WILLI_*) */
#include "asm68k.h"             /* which routines are 68k assembly (ASM68K_*) */

typedef unsigned int u32;
#if WILLI_HAVE_U64
typedef unsigned long long u64;
#define U64_HI(v) ((u32)((v) >> 32))
#else
/* A compiler without a 64-bit integer (config.h): counters stay below 2^32 on such machines. */
typedef unsigned int u64;
#define U64_HI(v) 0u
#endif

/* Colours and piece kinds. A piece is kind | (colour << 3); 0 is an empty square. */
#define WHITE 0
#define BLACK 1
#define EMPTY 0
#define PAWN 1
#define KNIGHT 2
#define BISHOP 3
#define ROOK 4
#define QUEEN 5
#define KING 6
#define MAKE_PIECE(c, k) (((c) << 3) | (k))
#define COLOUR(p) ((p) >> 3)
#define KIND(p) ((p) & 7)

#define OFFBOARD(s) ((s) & 0x88)
/*
 * Every square a step can reach that is not on the board holds OFF: the 0x88 squares of
 * files 8-15, and a margin of three ranks (48 entries, more than the knight's longest step,
 * 33) below rank 1 and above rank 8. A ray or a knight's step then ends on its first
 * non-empty square without an OFFBOARD test. OFF is neither colour (COLOUR(OFF) = 2) and
 * no kind (KIND(OFF) = 7), so every comparison with a piece fails on it.
 */
#define OFF 0x17
#define SQ_MARGIN 48
#define SQUARES(b) ((b)->squares + SQ_MARGIN)
#define SQ(file, rank) ((rank) * 16 + (file))
#define FILE_OF(s) ((s) & 7)
#define RANK_OF(s) ((s) >> 4)
#define NO_SQ 127               /* 0x7f & 0x88 != 0: "no square" is itself off the board */

/* Castling rights. */
#define CASTLE_WK 1
#define CASTLE_WQ 2
#define CASTLE_BK 4
#define CASTLE_BQ 8

/*
 * Move encoding, one u32: from (7 bits) | to (7) | promotion kind (3) | flags (5).
 * 0 is never a legal move (from == to == a1), so it doubles as "no move".
 */
#define F_CAPTURE 1
#define F_EP 2
#define F_CASTLE 4
#define F_DOUBLE 8
#define MOVE(from, to, promo, flags) \
    ((u32)(from) | ((u32)(to) << 7) | ((u32)(promo) << 14) | ((u32)(flags) << 17))
#define M_FROM(m) ((int)((m) & 127))
#define M_TO(m) ((int)(((m) >> 7) & 127))
#define M_PROMO(m) ((int)(((m) >> 14) & 7))
#define M_FLAGS(m) ((int)((m) >> 17))

#define MAX_HIST 1024           /* moves made since set_fen: a long game plus the search path */
#define MAX_PLY 128             /* search plies from the root */
#define MAX_MOVES 256           /* the known maximum of legal moves is 218 */

typedef struct {
    u32 move;
    int captured;               /* piece captured (also for en passant), or EMPTY */
    int capslot;                /* its slot in the opponent's piece list */
    int castle, ep, fifty;      /* state before the move */
    u32 key_lo, key_hi;         /* Zobrist key before the move */
    /* The evaluation's running sums before the move (15 Dec 2026): unmake_move() copies
     * them back instead of reversing each piece's update. Seven words written per make, where
     * unmake read two to four piece-square records and branched on the piece kinds. */
    int psq_mg, psq_eg, phase;
    u32 pkey_lo, pkey_hi;
    u32 rook_files[2];
} Undo;

typedef struct {
    int squares[SQ_MARGIN + 128 + SQ_MARGIN];  /* piece on each 0x88 square, SQUARES(b)[s] */
    int side;                   /* side to move */
    int fullmove;
    int king[2];                /* king squares, kept current by make/unmake */
    int plist[2][16];           /* squares of each side's pieces */
    int pcount[2];
    int pidx[128];              /* slot of the piece on a square in its plist */
    /*
     * The state an undo record keeps, together and in the record's order (castle .. rook_files,
     * twelve words; 17 Dec 2026): the 68000's make and unmake copy it with one MOVEM each way.
     */
    int castle;                 /* CASTLE_* rights */
    int ep;                     /* en-passant target square or NO_SQ */
    int fifty;                  /* half-moves since the last capture or pawn move */
    u32 key_lo, key_hi;         /* 64-bit Zobrist key as two 32-bit halves */
    /* Kept current by the piece primitives for the evaluation (eval.c), so that it does not
     * walk the board for what changes a little each move: */
    int psq_mg, psq_eg;         /* material + piece-square values, White minus Black; with
                                 * WILLI_LATE_SUMS only what hand_sums() counted last */
    int phase;                  /* game phase: the sum of phase_weight_of[] over the pieces */
    u32 pkey_lo, pkey_hi;       /* Zobrist key of the pawns alone (the pawn table's key) */
    u32 rook_files[2];          /* rooks per file, a 4-bit count per file (file f at bits 4f..4f+3),
                                 * for the rook-file terms without a piece-list scan */
    int count[16];              /* pieces on the board by piece code; count[EMPTY]: UNDO_AT */
    int ply;                    /* number of moves made since set_fen */
    Undo hist[MAX_HIST];
} Board;

/*
 * With WILLI_LATE_SUMS the board carries the place of hist[ply], in bytes from the board's start. An offset and no
 * pointer, because boards are copied. It lies in the one place of count[] that counts nothing, so that every other
 * offset the 68k routines know stays the same in both kinds of program. Whoever sets ply sets it too: set_ply().
 */
#if WILLI_LATE_SUMS
#define UNDO_AT(b) ((b)->count[0])
#define PLY_UNDO_AT(n) ((int)((const char *)&((const Board *)0)->hist[n] - (const char *)0))
#define set_ply(b, n) ((b)->ply = (n), UNDO_AT(b) = PLY_UNDO_AT(n))
#define NEXT_PLY(b) ((b)->ply++, UNDO_AT(b) += (int)sizeof(Undo))
#define LAST_PLY(b) ((b)->ply--, UNDO_AT(b) -= (int)sizeof(Undo))
#define UNDO_HERE(b) ((Undo *)(void *)((char *)(b) + UNDO_AT(b)))
#else
#define set_ply(b, n) ((b)->ply = (n))
#define NEXT_PLY(b) ((b)->ply++)
#define LAST_PLY(b) ((b)->ply--)
#define UNDO_HERE(b) (&(b)->hist[(b)->ply])
#endif

/*
 * What a piece on a square adds: its Zobrist key (two 32-bit halves, filled deterministically
 * by init_tables()) and its material + piece-square values (White's positive, Black's
 * negative; filled by eval_init() in eval.c before the first set_fen()). One record of 16
 * bytes, the 68040's cache line, per piece code and square, so that adding or lifting a piece
 * reads one line where four separate tables of 8 KB each read four (15 Dec
 * 2026: a layout change, its gain depends on the data cache).
 */
typedef struct {
    u32 lo, hi;                 /* Zobrist key */
    int mg, eg;                 /* material + piece-square value, middle game and end game */
} PieceSquare;
extern PieceSquare piece_sq[16][128];

/* The other Zobrist keys. */
extern u32 z_castle_lo[16], z_castle_hi[16];
extern u32 z_ep_lo[8], z_ep_hi[8];
extern u32 z_side_lo, z_side_hi;

extern int phase_weight_of[16];

/* Geometry tables, indexed by (to - from + 119). */
extern signed char dir_between[239];    /* unit step from 'from' towards 'to', or 0 */

void init_king_reach(void);                 /* movegen.c; init_tables() calls it when dir_between[] stands */
void init_tables(void);
int set_fen(Board *b, const char *fen);  /* 0 on success, -1 on a malformed FEN */
void get_fen(const Board *b, char *out); /* out needs >= 100 bytes */
/*
 * make_move() and unmake_move(): the C (make_move_c, unmake_move_c) or, on the NeXT built with
 * ASM68K, the 68040 routines of m68k/makemove.s, which handle every move
 * without a promotion, en passant or castling and hand those to the C. With ASM68K_CHECK,
 * each call runs the routine and the C from the same board and compares the boards.
 */
void make_move_c(Board *b, u32 m);
void unmake_move_c(Board *b);
#if defined(ASM68K_MAKEMOVE) && defined(ASM68K_CHECK)
void make_move(Board *b, u32 m);
void unmake_move(Board *b);
#elif defined(ASM68K_MAKEMOVE)
void make_move_68k(Board *b, u32 m);
void unmake_move_68k(Board *b);
#define make_move make_move_68k
#define unmake_move unmake_move_68k
#else
#define make_move make_move_c
#define unmake_move unmake_move_c
#endif
/* attacked(): the C (attacked_c) or, with ASM68K, m68k/attacked.s; both with ASM68K_CHECK. */
int attacked_c(const Board *b, int s, int by);
#if defined(ASM68K_ATTACKED) && defined(ASM68K_CHECK)
int attacked(const Board *b, int s, int by);
#elif defined(ASM68K_ATTACKED)
int attacked_68k(const Board *b, int s, int by);
#define attacked attacked_68k
#else
#define attacked attacked_c
#endif
void compute_key(const Board *b, u32 *lo, u32 *hi);
void hand_sums(const Board *b, int *mg, int *eg);   /* material + piece-square values, counted from the lists */
int check_board(const Board *b);         /* 0 if all redundant state is consistent */
void move_to_uci(u32 m, char *out);      /* out needs >= 6 bytes */
void make_null(Board *b);
void unmake_null(Board *b);
int in_check(const Board *b);            /* is the side to move in check? */
int is_repetition(const Board *b);       /* has the current position occurred before (since the last irreversible move)? */

#endif
