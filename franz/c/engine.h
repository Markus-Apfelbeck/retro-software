/*
 * engine.h: franz's reference engine in portable C.
 *
 * What it is for. The engine for the Tandy Color Computer 3 with an HD6309 is written in machine code; this program
 * defines what that code has to do. Both must visit the same nodes in the same order and return the same moves and
 * scores, so a fault on either side shows as a different node count.
 *
 * Where the search comes from. It is the search of LEO VII.2 (leo/engine/engine.a), the project's 6502 engine, written
 * a second time from its source. With the settings of this file it reproduces LEO's own test core position by
 * position: move, score and node count (tests/). What the new machine changes comes on top as options, each with
 * signatures of its own.
 *
 * Conventions
 *   - Squares are 0x88: rank * 16 + file; a square is off the board when (s & 0x88) != 0.
 *   - A piece is a kind (1 pawn, 2 knight, 3 king, 5 bishop, 6 rook, 7 queen) plus 8 for Black. Bishop and queen have
 *     bit 0, rook and queen bit 1 among the sliders (kinds from 5 up).
 *   - A side is 0 (White) or 8 (Black), the piece's colour bit.
 *   - Scores are centipawns from the view of the side to move, in the range of a signed 16-bit word.
 *   - C89, no library in the engine's own files.
 */
#ifndef FRANZ_ENGINE_H
#define FRANZ_ENGINE_H

typedef unsigned char u8;
typedef unsigned int u32;       /* 32 bits on every host this is built on */

enum { EMPTY, PAWN, KNIGHT, KING, UNUSED_KIND, BISHOP, ROOK, QUEEN };
#define WHITE 0
#define BLACK 8
#define KIND(p) ((p) & 7)
#define SIDE(p) ((p) & 8)
#define OFF(s) ((s) & 0x88)

#define SLOTS 32                /* White's sixteen, then Black's; slot 0 and slot 16 are the kings */
#define FIRST_SLOT(side) ((side) << 1)
#define GONE 0xCC               /* a captured piece's square; also "no en-passant square" */

/* Move flags; the low three bits are the kind promoted to. */
#define F_PROMOTION 0x07
#define F_DOUBLE 0x20
#define F_CASTLE 0x40
#define F_EP 0x80

#define MAX_PLY 40              /* a node this deep is evaluated */
#define MOVE_LIMIT 640          /* and one that finds this many moves on the stack */
#define MOVE_STACK (MOVE_LIMIT + 256)
#define MAX_GAME 1024

#define MATE 7000               /* the score of being mated is -MATE + ply */
#define MATE_BOUND 6000         /* scores beyond it are mates */
#define INFINITE 30000          /* the widest window */

typedef struct {
    u8 from, to, flag;
    u8 score;                   /* the order in which the move is tried */
} Move;

typedef struct {
    Move move;
    u8 piece, slot;
    u8 captured, captured_slot, captured_square;
    u8 castling, ep, clock, phase;
    int mg, eg;
    u32 key;
} Undo;

typedef struct {
    u8 board[128];              /* piece by square */
    u8 slot_on[128];            /* its slot */
    u8 square[SLOTS];           /* square by slot, or GONE */
    u8 count[16];               /* pieces by code */
    u8 side, castling, ep, clock;       /* clock: half-moves since a capture or a pawn move */
    u8 phase;                   /* 24 with all pieces on the board */
    int mg;                     /* material and tables, White's view, middle game */
    int eg;                     /* the end-game value less mg */
    u32 key;
    int endgame;                /* set at the root: the evaluation's end-game terms are on */
    int made;                   /* moves made since the root */
    Undo undo[MAX_PLY + 24];
    int game_length;            /* positions before the root */
    u32 game_key[MAX_GAME + 1];
} Position;

/* Generation: what is wanted. */
enum { GEN_ALL, GEN_CAPTURES, GEN_QUIETS, GEN_CHECKS };

typedef struct {
    int max_depth;
    u32 max_nodes;              /* 0: no limit; the search stops at the first node beyond it */
} Limits;

typedef struct {
    Move best;
    int score, depth;
    u32 nodes;
} Result;

/*
 * What a search does beyond LEO VII.2, each a switch. All off is LEO VII.2, node for node; the first three on is LEO
 * VII.4, node for node. The others belong to this machine.
 */
typedef struct {
    int losers_last;            /* a capture that loses material waits until the quiet moves are done (search.c) */
    int two_banks;              /* a table of 1,024 entries instead of 512 (table.c) */
    int root_tables;            /* the pieces' tables made for the root's pawns and kings (roottab.c) */
    int banks;                  /* the CoCo 3's table: this many banks of 8 KB, a power of two up to 32; 0: LEO's table */
    int quiet_table;            /* the quiescence probes and stores the table as well (search.c) */
    int exact_blend;            /* the two halves of the evaluation blended over 24 phases, not 8 (eval.c) */
    int own_order;              /* a queening among the captures is ordered by the pawn's own history and the node's own
                                 * killers (movegen.c) */
    int ply_keys;               /* repetitions are looked up by the ply, so also behind a null move (search.c) */
    int evasions;               /* in check only moves that can end the check are listed, in one stage (movegen.c) */
    int big_victims;            /* far below alpha the quiescence lists only the captures that can reach it (movegen.c) */
} Options;
extern Options options;

extern Position pos;
extern const int step[8], knight_step[8];
extern const u8 exchange_value[8];

/* position.c */
void init_tables(void);
int set_position(const char *fen);      /* 0 on success */
void compute_state(void);               /* scores, counts, phase and key from the board */
void make(const Move *m);
void unmake(void);
void make_null(u8 *saved_ep);
void unmake_null(u8 saved_ep);
int attacked(int square, int by);
int in_check(void);                     /* the side to move */
int left_in_check(void);                /* the side that has just moved: its move was illegal */
int step_between(int from, int to);     /* the unit step of a queen's line, or 0 */
int reaches(int piece, int from, int to);       /* by geometry alone */
int line_open(int from, int to);        /* the squares between two on a line are empty */
int value_mg(int kind);
void prepare_root(void);                /* the piece tables for this root, then compute_state() */

/* movegen.c */
extern Move moves[MOVE_STACK];
extern int move_top;                    /* the next free entry */
extern Move killer[2];                  /* the killers the generator orders by */
extern u8 history[16][128];
int generate(int what);                 /* the side's moves; 1 if a queening is among captures */
void generate_piece(int slot);
int generate_big_captures(int need);    /* the captures of pieces worth more than need; 0: not done, a queening is near */
void generate_evasions(void);           /* the side to move is in check: what can end it */
int generate_legal(void);               /* from the bottom of the stack; returns their number */

/* eval.c */
int evaluate(void);

/* roottab.c */
void root_table_terms(int side, int term[4][128]);      /* what the root adds to a piece on a square, centipawns */
int root_table_kind(int i);

/* see.c */
int exchange(const Move *m);            /* what a capture wins or loses, in exchange_value units */
int check_is_sound(void);               /* the check just given does not simply lose the checking piece */
int threatens(void);                    /* the piece that has just moved threatens to win material */

/* table.c */
#define BOUND_UPPER 1
#define BOUND_LOWER 2
#define BOUND_EXACT 3
void table_clear(void);
void table_new_search(void);
int table_probe(int ply, int depth, int alpha, int beta, int *score, int *from, int *to);
void table_store(int ply, int depth, int bound, int score, int from, int to);

/* search.c */
void search_reset(void);                /* forgets everything a search leaves behind */
void think(const Limits *limits, Result *result);

#endif
