/*
 * qnodes.c -- calls the quiescence search with every kind of argument, on the positions of random games.
 *
 *   qnodes POSITIONS-FILE [GAMES]
 *
 * A search asks few nodes with a mate score as bound or in the table, none near the last ply, and always says whether
 * the side to move is in check. This program asks for all of them: before each call it puts entries of any score, bound,
 * depth and age into the position's bucket. Built twice with -DKARL_QTRACE, with the C and with the assembly;
 * tests/qtrace.py compares what the two write down. It includes search.c, whose search it needs from inside. The numbers
 * are the same on every machine. Our own code, MIT licence.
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

/* A score near the evaluation, or, once in four times, a mate for either side. */
static int any_score(int near)
{
    u32 r = number();
    if (r % 4)
        return near + (int)(r >> 8) % 401 - 200;
    return r & 16 ? 29000 + (int)(r >> 8) % 1000 : -29000 - (int)(r >> 8) % 1000;
}

static void node(Board *b, const u32 *moves, int n)
{
    const int std = is_standard();      /* qsearch() asks for it, as in the search */
    TTEntry *e = &tt_table[(b->key_lo & tt_mask) * 2];
    int i, near = evaluate(b), alpha, beta, ply = number() % 8 ? (int)(number() % 60) : 120 + (int)(number() % 7);
    for (i = 0; i < 2; i++) {
        u32 r = number();
        e[i].check = r % 3 ? b->key_hi : r;
        e[i].move = r & 32 && n ? moves[(r >> 8) % (u32)n] : 0;
        e[i].score = (short)any_score(near);
        e[i].eval = (short)(near + (int)(number() % 101) - 50);
        e[i].depth = (unsigned char)(r & 64 ? 0 : r >> 28);
        e[i].bound = (unsigned char)((r >> 20) & 3);
        e[i].age = (unsigned char)(r & 128 ? tt_age : (int)(r >> 24 & 63));
    }
    alpha = number() % 8 ? any_score(near) : -INF;
    beta = number() % 2 ? alpha + 1 : alpha + 1 + (int)(number() % 300);
    if (beta <= alpha || beta > INF)
        beta = INF;
    B = b;
    stop = number() % 64 == 0;
    seldepth = (int)(number() % 40);
    nodes = number() % 64 ? 0 : 0xffffffffUL;           /* the count's low half goes round, and a poll comes */
    (void)qsearch(alpha, beta, ply, number() % 2 ? -1 : in_check(b));
}

int main(int argc, char **argv)
{
    static Board b;
    static char lines[256][128];
    int games = argc > 2 ? atoi(argv[2]) : 200, count = 0, g;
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
    if (tt_init_kb(64) != 0)
        return 2;
    for (g = 0; g < games && count; g++) {
        int turn, i;
        if (set_fen(&b, lines[g % count]) != 0)
            continue;
        tt_new_search();
        for (turn = 0; turn < 120; turn++) {
            u32 moves[MAX_MOVES];
            int n = gen_legal(&b, moves);
            for (i = 0; i < 4; i++)
                node(&b, moves, n);
            if (!n)
                break;
            make_move(&b, moves[number() % (u32)n]);
        }
    }
    return count ? 0 : 1;
}
