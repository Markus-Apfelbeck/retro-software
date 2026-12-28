/*
 * replay.c -- games and positions searched with everything that one search leaves to the next, on the 68000 (tests/m68k/replay.py).
 *
 * It reads the command files of integrity.c (T, C, s, m, b, a; n and the like pass) and plays them as that does. After every search it
 * writes a line: nodes, move, reply, score, depth, and a sum over each table that the next search finds: the transposition table, the
 * history, the countermoves, the killers, the age. replay.py builds it with the A500 program's routines and in C alone, and the lines
 * must be the same. "h N" fills the history before the next search: think() halves it at its start, so that the values then stand at the
 * bounds, +-HIST_MAX, just inside them, and at small numbers of either sign, which no short game reaches. (net_memo[] is left out: it holds values of positions, and the routines keep some there that the C does not.)
 *
 * There is no limit for the stack here, unlike in the A500 program: a frame of the C is larger than one of the routines, and the same
 * limit in bytes would cut the two at different plies, in mates that go on to a hundred iterations.
 *
 * search.c is included, not linked: its tables are static in some builds. Our own code, MIT licence.
 */
#include "board.h"
#include "movegen.h"
#include "see.h"
#include "call68k.h"
#ifdef REPLAY_C_SEARCH                  /* as in stop.c: the search in C on the routines, to tell where a difference comes from */
#ifdef WILLI_CALL68K
#undef WILLI_CALL68K
static int (gives_check)(const Board *b, u32 m) { return gives_check_68k((Board *)b, m); }
static void (make_move)(Board *b, u32 m) { make_move_68k(b, m); }
static void (unmake_move)(Board *b) { unmake_move_68k(b); }
static int (legal_not_in_check)(Board *b, u32 m) { return legal_not_in_check_68k(b, m); }
#endif
#endif
#include "search.c"
#include "a500_options.h"

static Board board;
static SearchResult res;
static u32 state;
static long line_no;

static u32 below(int n)
{
    state ^= state << 13, state ^= state >> 17, state ^= state << 5;
    return (state >> 8) % (u32)n;
}

static u32 sum(const void *p, long n)
{
    const unsigned char *c = (const unsigned char *)p;
    u32 h = 2166136261u;
    while (n-- > 0)
        h = (h ^ *c++) * 16777619u;
    return h;
}

static u32 sum_table(void)
{
    u32 h = 2166136261u, i;
    for (i = 0; i < (tt_mask + 1) * 2; i++)
        if (E_BOUND(&tt_table[i]))      /* the last byte of an entry of 16 is not used */
            h = (h ^ sum(tt_table + i, WILLI_TT12 ? 12 : 15)) * 16777619u + i;
    return h;
}

static u32 sum_killers(void)
{
    u32 h = 1;
    int i;
    for (i = 0; i < MAX_PLY; i++)
        h = (h * 31 + pd[i].killer[0]) * 31 + pd[i].killer[1];
    return h;
}

/* What stands in the history when the next search has halved it: the bounds, their neighbours, small numbers, and any. */
static void fill_history(u32 seed)
{
    static const int special[12] = { HIST_MAX, -HIST_MAX, HIST_MAX - 1, 1 - HIST_MAX, HIST_MAX - 3, 3 - HIST_MAX, 1, -1, 2, -3, 0, HIST_MAX / 2 };
    int p, t;
    state = seed;
    for (p = 0; p < 16; p++)
        for (t = 0; t < 128; t++)
            if (!(t & 0x88))
                history[p][t] = 2 * (below(4) ? special[below(12)] : (int)below(2 * HIST_MAX + 1) - HIST_MAX) + (int)below(2);
}

static void search_it(long limit)
{
    int p, t, least = 0, most = 0;
    SearchLimits lim;
    memset(&lim, 0, sizeof lim);
    memset(&res, 0, sizeof res);
    lim.max_nodes = limit;
    lim.quiet = 1;
    think(&board, &lim, &res);
    for (p = 0; p < 16; p++)
        for (t = 0; t < 128; t++) {
            if (history[p][t] < least)
                least = history[p][t];
            if (history[p][t] > most)
                most = history[p][t];
        }
    printf("= %ld limit %ld nodes %lu move %lx reply %lx score %d depth %d table %08lx history %08lx counter %08lx killers %08lx age %d least %d most %d\n",
           line_no, limit, (unsigned long)res.nodes, (unsigned long)res.best, (unsigned long)res.ponder, res.score, res.depth,
           (unsigned long)sum_table(), (unsigned long)sum(history, sizeof history), (unsigned long)sum(countermove, sizeof countermove),
           (unsigned long)sum_killers(), tt_age, least, most);
}

static int play(u32 m)
{
    u32 moves[MAX_MOVES];
    int i, n = gen_legal(&board, moves);
    for (i = 0; i < n && moves[i] != m; i++) ;
    if (n)
        make_move(&board, moves[i < n ? i : 0]);
    return n;
}

int main(void)
{
    static char line[256];
    u32 moves[MAX_MOVES];
    char name[8];
    int i, n;
    init_tables();
    eval_init();
    search_init();
    a500_options(1);                    /* those of amiga/a500.c (options.py) */
    eval_init();
    while (fgets(line, sizeof line, stdin)) {
        line_no++;
        for (i = 0; line[i] && line[i] != '\n' && line[i] != '\r'; i++) ;
        line[i] = 0;
        if (line[0] == 'T' || line[0] == 'C') {
            if (line[0] == 'T')
                search_clear();
            if (set_fen(&board, line + 4) != 0)
                printf("? line %ld: %s\n", line_no, line);
        } else if (line[0] == 'h') {
            fill_history((u32)atol(line + 2) | 1);
        } else if (line[0] == 's') {
            search_it(atol(line + 2));
        } else if (line[0] == 'b') {
            play(res.best);
        } else if (line[0] == 'm') {
            n = gen_legal(&board, moves);
            for (i = 0; i < n; i++) {
                move_to_uci(moves[i], name);
                if (strcmp(name, line + 2) == 0)
                    break;
            }
            if (i == n)
                printf("? line %ld: no legal move %s\n", line_no, line + 2);
            else
                make_move(&board, moves[i]);
        } else if (line[0] == 'a') {
            long limit = atol(line + 2), plies;
            char *p = strchr(line + 2, ' ');
            plies = p ? atol(p + 1) : 0;
            p = p ? strchr(p + 1, ' ') : 0;
            state = p ? (u32)atol(p + 1) : 1;
            while (plies-- > 0 && board.fifty < 100 && board.ply < 900) {
                search_it(limit / 2 + (long)below((int)limit));
                n = gen_legal(&board, moves);
                if (!n)
                    break;
                play(below(8) ? res.best : moves[below(n)]);
            }
        }
    }
    if (a500_options(0)) {
        printf("? an option of amiga/a500.c is no longer on\n");
        return 6;
    }
    printf("E\n");
    return 0;
}
