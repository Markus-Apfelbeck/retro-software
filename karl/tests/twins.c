/*
 * twins.c -- calls the assembly routines beside their C with every argument, on the positions of random games.
 *
 *   twins POSITIONS-FILE [GAMES [SEED]]        ("-": the positions come from the standard input)
 *
 * Linked with the check build (asm.h: KARL_ASM_CHECK), whose routines stop the program at the first difference. A search
 * asks for few promotions, few captures en passant and few bounds; this program asks for all of them. The file holds
 * one FEN a line, what follows a semicolon or a # is ignored; each game starts from the next one and makes up to
 * 120 random legal moves. The numbers are the same on every machine. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "movegen.h"
#include "eval.h"
#include "see.h"

static u32 seed = 1;

static u32 number(void)
{
    seed ^= seed << 13;
    seed ^= (seed & 0xffffffffUL) >> 17;
    seed ^= seed << 5;
    return seed;
}

static unsigned long calls;

static void position(Board *b)
{
    static const int bounds[] = { -900, -100, -1, 0, 1, 10, 100, 101, 170, 180, 320, 330, 400, 500, 580, 900 };
    u32 moves[MAX_MOVES];
    CheckInfo ci;
    static u32 last_lo, last_hi;
    static int odd;
    u32 lo = b->pkey_lo, hi = b->pkey_hi;
    int n, i, k, s;

    /* the last position's pawns are in the table: where only a king has moved, its terms are another king's */
    k = evaluate(b);

    /* The last position's entry is still there. This position's pawns under a key that differs from theirs in
     * one half alone, by turns the high and the low one, must not be taken for them. 1 << 20 does not change the place
     * in the table. */
    odd ^= 1;
    b->pkey_lo = odd ? last_lo : last_lo ^ (u32)1 << 20;
    b->pkey_hi = odd ? last_hi ^ 1 : last_hi;
    (void)evaluate(b);
    b->pkey_lo = last_lo = lo;
    b->pkey_hi = last_hi = hi;

    /* the pawn table's kept terms (eval.c) against the same terms summed anew */
    (void)evaluate(b);
    if (evaluate(b) != k) {
        printf("evaluate: the pawn table changed the value\n");
        exit(1);
    }
    eval_clear_pawn_table();
    if (evaluate(b) != k) {
        printf("evaluate: the pawn table changed the value\n");
        exit(1);
    }
    for (s = 0; s < 128; s++)
        if (!OFFBOARD(s)) {
            (void)attacked(b, s, WHITE);
            (void)attacked(b, s, BLACK);
            calls += 2;
        }
    for (s = 0; s < 128; s++)
        if (!OFFBOARD(s) && SQUARES(b)[s] != EMPTY) {
            (void)en_prise(b, s);
            calls++;
        }
    calls += 2;
    (void)gen_pseudo_captures(b, moves);
    check_info(b, &ci);
    n = gen_pseudo(b, &ci, moves);
    for (i = 0; i < n; i++) {
        if (KIND(SQUARES(b)[M_TO(moves[i])]) == KING)
            continue;
        if (!ci.checkers) {
            (void)legal_not_in_check(b, moves[i]);
            calls++;
        }
        for (k = 0; k < (int)(sizeof bounds / sizeof bounds[0]); k++)
            (void)see_ge(b, moves[i], bounds[k]);
        /* the exact balance and its neighbours: the bounds where the answer changes */
        k = see(b, moves[i]);
        if ((see_ge(b, moves[i], k) & ~see_ge(b, moves[i], k + 1)) != 1) {
            printf("see_ge does not agree with see\n");
            exit(1);
        }
        make_move(b, moves[i]);
        unmake_move(b);
        calls += sizeof bounds / sizeof bounds[0] + 4;
    }
}

int main(int argc, char **argv)
{
    static Board b;
    static char lines[256][128];
    int games = argc > 2 ? atoi(argv[2]) : 200, count = 0, g;
    unsigned long positions = 0;
    FILE *f = argc < 2 ? 0 : strcmp(argv[1], "-") == 0 ? stdin : fopen(argv[1], "r");

    if (!f)
        return 2;
    if (argc > 3)
        seed = (u32)atoi(argv[3]);
    while (count < 256 && fgets(lines[count], sizeof lines[0], f)) {
        lines[count][strcspn(lines[count], "#;\r\n")] = 0;
        if (lines[count][0])
            count++;
    }
    fclose(f);
    init_tables();
    eval_init();
    for (g = 0; g < games && count; g++) {
        int ply;
        if (set_fen(&b, lines[g % count]) != 0)
            continue;
        for (ply = 0; ply < 120; ply++) {
            u32 moves[MAX_MOVES];
            int n, i;
            position(&b);
            positions++;
            n = gen_legal(&b, moves);           /* check_info() and legal_filter() */
            if (!n)
                break;
            for (i = 0; i < n; i++)
                (void)gives_check(&b, moves[i]);
            calls += (unsigned long)n + 2;
            make_move(&b, moves[number() % (unsigned)n]);
        }
    }
    printf("twins: %d games, %lu positions, %lu calls, no difference\n", games, positions, calls);
    return count ? 0 : 1;
}
