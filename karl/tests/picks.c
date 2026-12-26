/*
 * picks.c -- asks the staged picker for whole move lists and compares them with its specification.
 *
 *   picks POSITIONS-FILE [GAMES]
 *
 * The specification is a single list: every legal move with the score of score_moves(), highest first, equal scores in
 * generation order. The staged picker makes the same order piece by piece, asks a capture for its exchange only when its
 * turn comes and, in the assembly build, sorts words (p6/picker.S). A search seldom needs a list to its end; this program
 * always does, on the positions of random games, with any table move, killers and countermove, and with histories that
 * are full of equal values. In the check build each assembly list is compared with its C as well. It includes search.c,
 * whose picker it needs from inside. The numbers are the same on every machine. Our own code, MIT licence.
 */
#include "../c/search.c"

static u32 seed = 1;

static u32 number(void)
{
    seed ^= seed << 13;
    seed ^= (seed & 0xffffffffUL) >> 17;
    seed ^= seed << 5;
    return seed & 0xffffffffUL;
}

/* A bounded history value: often one of a few, so that many moves are equal, and sometimes a bound itself. */
static int any_history(void)
{
    u32 r = number();
    int h = r & 1 ? (int)(r >> 4) % 5 - 2 : (int)(r >> 4) % (2 * HIST_MAX + 1) - HIST_MAX;
    return r % 16 == 6 ? HIST_MAX : r % 16 == 8 ? -HIST_MAX : h;
}

static u32 any_move(const u32 *moves, int n)
{
    u32 r = number();
    return n && r % 8 ? moves[(r >> 8) % (u32)n] : r % 16 ? 0 : (r >> 8) & 0x1fffff;
}

static int picks(Board *b, const int std)
{
    static u32 moves[MAX_MOVES];
    static int scores[MAX_MOVES];
    static Picker pk;
    static CheckInfo ci;
    int n = gen_legal(b, moves), ply = 2, i, k, legal_tt = 0, incheck = in_check(b);
    u32 tt = any_move(moves, n), prev = number() % 8 ? number() & 0x3fff & ~0x88U & ~(0x88U << 7) : 0, m;

    pd[ply - 1].move = prev;
    pd[ply - 2].move = number() % 4 ? prev : 0;
    pd[ply].killer[0] = any_move(moves, n);
    pd[ply].killer[1] = any_move(moves, n);
    if (prev)
        countermove[SQUARES(b)[M_TO(prev)] & 15][M_TO(prev)] = any_move(moves, n);
    cont_row1[ply - 1] = conthist[number() % 8];
    for (i = 0; i < 400; i++)
        history[number() % 16][number() % 128] = any_history();
    for (i = 0; i < 400; i++)
        ((short *)conthist)[number() % (sizeof conthist / sizeof(short))] = (short)any_history();
    for (i = 0; i < n; i++)
        legal_tt |= moves[i] == tt;
    check_info(b, &ci);
    if (!legal_tt)
        tt = 0;                         /* the search's table move is one that was legal in the position of its key */
    picker_init(&pk, b, tt, ply, incheck, std);
    if (prev && cont_row1[ply])
        for (i = 0; i < n; i++)         /* the row in use gets values, too */
            cont_row1[ply][CONT_KEY(SQUARES(b)[M_FROM(moves[i])], M_TO(moves[i]))] = (short)any_history();
    if (incheck)
        picker_init(&pk, b, tt, ply, incheck, std);     /* scores its list at once, now with these values */
    score_moves(b, moves, scores, n, tt, ply, std);
    for (i = 0; i <= n; i++) {
        if (i < n)
            pick_stable(moves, scores, n, i);
        m = next_move(&pk, b, std);
        if (m != (i < n ? moves[i] : 0)) {
            printf("picks: move %d of %d is %05lx, expected %05lx\n", i + 1, n, (unsigned long)m,
                   (unsigned long)(i < n ? moves[i] : 0));
            exit(1);
        }
        k = i < n && (scores[i] >= S_COUNTER);
        if (m && pk.special != k) {
            printf("picks: move %d of %d is marked %d, expected %d\n", i + 1, n, pk.special, k);
            exit(1);
        }
    }
    return n;
}

int main(int argc, char **argv)
{
    static Board b;
    static char lines[256][128];
    int games = argc > 2 ? atoi(argv[2]) : 200, count = 0, g;
    unsigned long lists = 0, picked = 0;
    FILE *f = argc < 2 ? 0 : fopen(argv[1], "r");

    if (!f)
        return 2;
    while (count < 256 && fgets(lines[count], sizeof lines[0], f)) {
        lines[count][strcspn(lines[count], "#;\r\n")] = 0;
        if (lines[count][0])
            count++;
    }
    fclose(f);
    init_tables();
    eval_init();
    search_init();
    for (g = 0; g < games && count; g++) {
        int ply;
        if (set_fen(&b, lines[g % count]) != 0)
            continue;
        for (ply = 0; ply < 120; ply++) {
            u32 moves[MAX_MOVES];
            int n = gen_legal(&b, moves);
            if (!n)
                break;
            picked += (unsigned long)picks(&b, 1);
            search_options.history2 = number() % 4 != 0;
            picked += (unsigned long)picks(&b, 0);
            search_options.history2 = 1;
            lists += 2;
            make_move(&b, moves[number() % (u32)n]);
        }
    }
    printf("picks: %d games, %lu lists, %lu moves, no difference\n", games, lists, picked);
    return count ? 0 : 1;
}
