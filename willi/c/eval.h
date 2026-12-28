/*
 * eval.h -- Willi: static evaluation. Our own code, MIT licence.
 */
#ifndef WILLI_EVAL_H
#define WILLI_EVAL_H

#include "board.h"

typedef struct {
    int material[7];
    int doubled_mg, doubled_eg;
    int isolated_mg, isolated_eg;
    int passed_mg[8], passed_eg[8];
    int bishop_pair_mg, bishop_pair_eg;
    int rook_open_mg, rook_open_eg;
    int rook_half_mg, rook_half_eg;
    int shield_two, shield_none;
    int mop_centre, mop_kings;
    int tempo;
    /* Appended 17 Dec 2026 (Willi II, evaluation knowledge), after every field the 68k routines
     * address, so that their offsets (m68k/layout.h) stay valid. Kinds knight..queen at 0..3. */
    int mob_mg[4], mob_eg[4];   /* mobility: cp per safe square beyond mob_base, mg and eg */
    int mob_base[4];            /* the squares a piece of the kind counts as average mobility */
    int katt_weight[4];         /* king attack: units per king-zone square a piece attacks */
    int katt_scale, katt_cap;   /* king attack: units^2 x min(attackers, 4) / katt_scale, capped */
    int connected_mg[8], connected_eg[8];  /* pawn with a neighbour or a defender, by relative rank */
    int backward_mg, backward_eg;          /* backward pawn */
    int backward_open_mg;                  /* ... and on a file without enemy pawns */
    int rook7_mg, rook7_eg, queen7_mg, queen7_eg;   /* rook, queen on the 7th rank */
    int outpost_mg[2], outpost_eg[2];      /* knight, bishop on an outpost */
    int pawn_threat_mg, pawn_threat_eg;    /* an enemy piece attacked by a pawn */
} EvalWeights;

extern EvalWeights W;

/* Evaluation switches (UCI check options), each a term under test; the defaults give the
 * evaluation as it was before the switch existed (15 Dec 2026), except for the terms that
 * Willi II accepted (18 Dec 2026), which are on. */
/* The mobility scan's results (eval.c mobility_scan(); m68k/mobscan.s writes the same 48 bytes):
 * per side the safe squares of its knights, bishops, rooks and queens, each less its base, and
 * the attack units and attackers on the enemy king's zone. */
typedef struct {
    int mob[2][4];
    int katt_units[2];
    int katt_n[2];
} MobScan;

extern int eval_tuned;                   /* TunedEval: the Texel-fitted weights of eval_tuned.c (on since Willi II) */
extern const EvalWeights eval_tuned_weights;
extern const short eval_tuned_pst[2][5][64];  /* mg, eg; pawn..queen, as the hand tables */
extern const short eval_tuned_king[2][64];    /* king mg, eg */
extern int eval_second_fit;              /* SecondFit: TunedEval's weights are the second fit's (Willi II.4 light, CalcSim Chess Amiga 500) */
void eval_use_tuned(int on);
extern int eval_bishop_pair;             /* the bishop pair bonus (on; LEO's self-play test measured it at -9.4) */
extern int eval_passer_kings;            /* the kings' distances to each passer's stop square (on since Willi II) */
extern int eval_pawn_endings;            /* extra pawn value and the rule of the square, kings and pawns only (on since Willi II) */
extern int eval_kpk;                     /* KPK bitbase: K+P v K scored exactly (on since Willi II) */
extern int eval_mobility;                /* Mobility: safe squares per piece, mg and eg (on since Willi II) */
extern int eval_king_attack;             /* KingAttack: attack units on the king zone (on since Willi II) */
extern int eval_pawn_structure;          /* PawnStructure: connected and backward pawns (off; implemented, not yet measured) */
extern int eval_piece_terms;             /* PieceTerms: 7th rank, outposts, pawn threats (off; implemented, not yet measured) */
void eval_clear_pawn_table(void);        /* after a change of the pawn terms */
int kpk_probe(const Board *b);           /* 1 pawn side wins, 0 draw, -1 not a KPK position */

void eval_init(void);                    /* the board's evaluation tables, from W */
/* evaluate(): centipawns, from the side to move's view. The C (evaluate_c) or, on the NeXT
 * built with ASM68K, the 68040 routine of m68k/evaluate.s for the common case; with
 * ASM68K_CHECK both on every call. */
int evaluate_c(const Board *b);
int evaluate_hand_c(const Board *b);
/* Willi III: after an evaluation without mobility and the king attack of the same board, the
 * evaluation with them (the sums kept, the scan's terms added); otherwise evaluate(). */
int evaluate_with_mobility(const Board *b);
extern int eval_base_mg, eval_base_eg;
extern const Board *eval_base_board;
#if defined(ASM68K_EVALUATE) && defined(ASM68K_CHECK)
int evaluate(const Board *b);
#elif defined(ASM68K_EVALUATE)
int evaluate_68k(const Board *b);
#define evaluate evaluate_68k
#else
#define evaluate evaluate_c
#endif
int eval_asm_layout_ok(void);
/* Texel tuning: the sums before the blend, and the evaluation as a linear form. */
void eval_sums(const Board *b, int *mg, int *eg);   /* White minus Black */
int eval_nparams(void);
int eval_param(int i, char *name);                  /* weight i's value; its name (>= 32 bytes) */
int eval_features(const Board *b, int *fmg, int *feg);  /* counts per weight; -1: not linear */            /* the 68040 evaluate's offsets hold (1 without ASM68K) */
int insufficient_material(const Board *b);
/* The same answer without a call in the common case (more than four pieces on the board, where
 * insufficient_material() returns 0 at once): the search asks at every node (15 Dec 2026). Nor with a pawn. */
#define INSUFFICIENT_MATERIAL(b) \
    ((b)->pcount[WHITE] + (b)->pcount[BLACK] <= 4 && !((b)->count[PAWN] | (b)->count[8 + PAWN]) \
     && insufficient_material(b))

#endif
