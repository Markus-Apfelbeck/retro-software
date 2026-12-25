/*
 * netdata.c -- the data for the network that is Karl's evaluation: openings, games, positions.
 *
 *   netdata openings SEED FIRST N DEPTH LIMIT     N openings of 8 or 9 random plies: "moves<TAB>score<TAB>key"
 *   netdata games OPENINGS FIRST N DEPTH          the lines FIRST .. FIRST + N - 1, played by Karl against itself
 *   netdata games OPENINGS FIRST N DEPTH KARL     the same lines against KARL, a UCI program built from these sources with
 *                                                 NET= : in turn as it is, with Mobility and KingAttack, and as Willi I
 *   netdata positions OUT < GAMES                 the quiet positions of these games, each once, as records of 32 bytes
 *   netdata evals SHARE < RECORDS > EVALS         evaluate() of this build for the records of one share, 16 bits each
 *
 * Only our own programs play, and this build alone scores, also the positions in which the other one moves. Everything is decided by the arguments (each opening has a random sequence of its
 * own, each game starts with empty tables, the search ends by depth), so any host makes the same data again, whatever the
 * number of jobs. A game is one line: the opening's number, the result for White (2, 1, 0 in half points), the opening's
 * number of plies and then "move score" for every ply; an opening's ply has the score "-". After a score, "!" says that this
 * build's move would have been a capture or a promotion and "." that it would not, where the other program moved. Own work, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "search.h"

#define START "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define MAX_PLIES 400           /* a game that reaches them is a draw */
#define MAX_SCORE 1500          /* centipawns; beyond them the game is decided and the score teaches little */

static Board b;

/* Marsaglia's xorshift generator with 64 bits (J. Stat. Software 8/14, 2003, p. 4: shifts 13, 7, 17). */
static u64 rnd_state;
static unsigned rnd(unsigned n)
{
    rnd_state ^= rnd_state << 13;
    rnd_state ^= rnd_state >> 7;
    rnd_state ^= rnd_state << 17;
    return (unsigned)((rnd_state >> 32) % n);
}

static u32 read_move(const char *t)
{
    u32 m = parse_uci_move(&b, t);
    if (!m) {
        fprintf(stderr, "netdata: no legal move %s\n", t);
        exit(1);
    }
    return m;
}

static void think_to(int depth, SearchResult *r)
{
    SearchLimits lim;
    memset(&lim, 0, sizeof lim);
    lim.max_depth = depth;
    lim.quiet = 1;
    think(&b, &lim, r);
}

static int openings(unsigned seed, unsigned first, unsigned n, int depth, int limit)
{
    unsigned i;
    for (i = first; i < first + n; i++) {
        rnd_state = (((u64)seed << 32) | (i + 1)) * 0x9E3779B97F4A7C15ull;
        for (;;) {
            char text[80] = "", one[8];
            int plies = 8 + (int)rnd(2), k;
            u32 moves[MAX_MOVES];
            SearchResult r;
            set_fen(&b, START);
            for (k = 0; k < plies; k++) {
                int c = gen_legal(&b, moves);
                u32 m;
                if (!c)
                    break;
                m = moves[rnd((unsigned)c)];
                move_to_uci(m, one);
                sprintf(text + strlen(text), k ? " %s" : "%s", one);
                make_move(&b, m);
            }
            if (k < plies || in_check(&b) || !gen_legal(&b, moves))
                continue;
            search_clear();
            think_to(depth, &r);
            if (r.score > limit || r.score < -limit)
                continue;
            printf("%s\t%d\t%08lx%08lx\n", text, r.score, (unsigned long)b.key_hi, (unsigned long)b.key_lo);
            break;
        }
    }
    return 0;
}

/* The other program, at the ends of two pipes. */
static FILE *to_other, *from_other;

static void start_other(const char *path)
{
    int in[2], out[2];
    if (pipe(in) != 0 || pipe(out) != 0) {
        perror("pipe");
        exit(1);
    }
    switch (fork()) {
    case -1:
        perror("fork");
        exit(1);
    case 0:
        dup2(in[0], 0);
        dup2(out[1], 1);
        close(in[0]), close(in[1]), close(out[0]), close(out[1]);
        execl(path, path, (char *)0);
        perror(path);
        _exit(1);
    }
    close(in[0]);
    close(out[1]);
    to_other = fdopen(in[1], "w");
    from_other = fdopen(out[0], "r");
}

/* Its move after the moves of 'played' ("position startpos moves ..."). */
static u32 other_move(const char *played, int depth)
{
    char line[1024];
    fprintf(to_other, "%s\ngo depth %d\n", played, depth);
    fflush(to_other);
    while (fgets(line, sizeof line, from_other))
        if (strncmp(line, "bestmove ", 9) == 0) {
            line[9 + strcspn(line + 9, " \r\n")] = 0;
            return read_move(line + 9);
        }
    fprintf(stderr, "netdata: the other program has ended\n");
    exit(1);
}

static int games(const char *path, unsigned first, unsigned n, int depth, const char *other)
{
    static const char *const style[3] = { "", "setoption name Mobility value true\nsetoption name KingAttack value true\n",
                                          "setoption name Profile value willi-I\n" };
    static char out[MAX_PLIES * 16], played[MAX_PLIES * 6 + 40];
    char line[256], one[8], *tok;
    unsigned at = 0;
    FILE *f = fopen(path, "r");
    if (!f) {
        perror(path);
        return 1;
    }
    if (other)
        start_other(other);
    for (; at < first + n && fgets(line, sizeof line, f); at++) {
        int plies = 0, open, result = 1;
        int other_side = other ? (int)(at / 3 % 2) ^ 1 : -1;    /* this build is White in every other game with a style */
        char *o = out, *q = played + sprintf(played, "position startpos moves");
        if (at < first)
            continue;
        line[strcspn(line, "\t\r\n")] = 0;
        set_fen(&b, START);
        for (tok = strtok(line, " "); tok; tok = strtok(0, " "), plies++) {
            make_move(&b, read_move(tok));
            o += sprintf(o, " %s -", tok);
            q += sprintf(q, " %s", tok);
        }
        open = plies;
        search_clear();
        if (other)              /* the full profile takes back what the game before has set */
            fprintf(to_other, "setoption name Profile value full\n%sucinewgame\n", style[at % 3]);
        for (; plies < MAX_PLIES; plies++) {
            u32 moves[MAX_MOVES], m;
            SearchResult r;
            if (!gen_legal(&b, moves)) {
                if (in_check(&b))
                    result = b.side == WHITE ? 0 : 2;
                break;
            }
            if (b.fifty >= 100 || is_repetition(&b) || insufficient_material(&b))
                break;
            think_to(depth, &r);
            m = b.side == other_side ? other_move(played, depth) : r.best;
            move_to_uci(m, one);
            o += sprintf(o, " %s %d%s", one, r.score, b.side != other_side ? ""
                         : (M_FLAGS(r.best) & F_CAPTURE) || M_PROMO(r.best) ? "!" : ".");
            q += sprintf(q, " %s", one);
            make_move(&b, m);
        }
        printf("%u %d %d%s\n", at, result, open, out);
        fflush(stdout);
    }
    fclose(f);
    return 0;
}

/* A record: the occupied squares (a1 = bit 0), their pieces in that order (kind - 1 + 6 for Black, 4 bits each), the score
 * and the result for the side to move, that side, and the game's number modulo 10, which decides its share. */
typedef struct {
    unsigned char occupied[8], pieces[16];
    short score;
    unsigned char result, side, share, spare[3];
} Record;

static u64 *seen;              /* the positions' 64-bit keys, open addressing */
static unsigned long slots, used;
static int is_new(u64 key)
{
    unsigned long i;
    if (!key)
        key = 1;
    for (i = (unsigned long)(key % slots); seen[i]; i = (i + 1) % slots)
        if (seen[i] == key)
            return 0;
    if (++used > slots / 10 * 9) {
        fprintf(stderr, "netdata: too many positions\n");
        exit(1);
    }
    seen[i] = key;
    return 1;
}

static void pack(Record *r)
{
    int s, n = 0;
    memset(r, 0, sizeof *r);
    for (s = 0; s < 64; s++) {
        int p = SQUARES(&b)[(s >> 3) * 16 + (s & 7)];
        if (p == EMPTY)
            continue;
        r->occupied[s >> 3] |= (unsigned char)(1 << (s & 7));
        r->pieces[n >> 1] |= (unsigned char)((KIND(p) - 1 + 6 * COLOUR(p)) << (n & 1 ? 4 : 0));
        n++;
    }
}

static int positions(const char *path)
{
    static char line[MAX_PLIES * 16];
    unsigned long n_games = 0, all = 0, check = 0, tactical = 0, decided = 0, other = 0, twice = 0, kept = 0, by_share[10];
    long half[3];
    FILE *out = fopen(path, "wb");
    if (!out) {
        perror(path);
        return 1;
    }
    memset(by_share, 0, sizeof by_share);
    memset(half, 0, sizeof half);
    slots = 80000023ul;         /* a prime; 640 MB */
    seen = (u64 *)calloc(slots, sizeof *seen);
    if (!seen)
        return 1;
    while (fgets(line, sizeof line, stdin)) {
        unsigned number = (unsigned)atol(strtok(line, " "));
        int result = atoi(strtok(0, " ")), open = atoi(strtok(0, " ")), ply;
        char *mt, *st;
        n_games++;
        half[result]++;
        set_fen(&b, START);
        for (ply = 0; (mt = strtok(0, " \n")) != 0; ply++) {
            u32 m = read_move(mt);
            int score, mark;
            st = strtok(0, " \n");
            if (ply >= open) {
                all++;
                score = atoi(st);
                mark = st[strlen(st) - 1];
                if (in_check(&b))
                    check++;
                else if (mark == '!' || (mark != '.' && ((M_FLAGS(m) & F_CAPTURE) || M_PROMO(m))))
                    tactical++;
                else if (score >= MAX_SCORE || score <= -MAX_SCORE)
                    decided++;
                else if (b.phase == 0 || b.pcount[WHITE] == 1 || b.pcount[BLACK] == 1)
                    other++;            /* these keep Karl's own evaluation */
                else if (!is_new(((u64)b.key_hi << 32) | b.key_lo))
                    twice++;
                else {
                    Record r;
                    pack(&r);
                    r.score = (short)score;
                    r.side = (unsigned char)b.side;
                    r.result = (unsigned char)(b.side == WHITE ? result : 2 - result);
                    r.share = (unsigned char)(number % 10);
                    by_share[number % 10]++;
                    kept++;
                    fwrite(&r, sizeof r, 1, out);
                }
            }
            make_move(&b, m);
        }
    }
    printf("games %lu: White won %ld, drawn %ld, Black won %ld\n", n_games, half[2], half[1], half[0]);
    printf("positions %lu; in check %lu, capture or promotion best %lu, decided %lu, own evaluation kept %lu, seen before %lu\n",
           all, check, tactical, decided, other, twice);
    printf("kept %lu; share 8 %lu, share 9 %lu\n", kept, by_share[8], by_share[9]);
    if (fclose(out) != 0) {
        perror(path);
        return 1;
    }
    return 0;
}

/* The position is set up from its text, as any other: this is the evaluation that the search uses. */
static int evals(int share)
{
    Record r;
    while (fread(&r, sizeof r, 1, stdin) == 1) {
        char fen[100], *f = fen;
        int row, col, n[8], k = 0, i;
        short v;
        if (r.share != share)
            continue;
        for (i = 0; i < 8; i++)
            for (n[i] = 0, col = 0; col < 8; col++)
                n[i] += r.occupied[i] >> col & 1;
        for (row = 7; row >= 0; row--) {
            int gap = 0;
            for (k = 0, i = 0; i < row; i++)
                k += n[i];
            for (col = 0; col < 8; col++) {
                if (!(r.occupied[row] >> col & 1)) {
                    gap++;
                    continue;
                }
                if (gap)
                    *f++ = (char)('0' + gap);
                gap = 0;
                *f++ = "PNBRQKpnbrqk"[r.pieces[k >> 1] >> (k & 1 ? 4 : 0) & 15];
                k++;
            }
            if (gap)
                *f++ = (char)('0' + gap);
            *f++ = row ? '/' : ' ';
        }
        strcpy(f, r.side == WHITE ? "w - - 0 1" : "b - - 0 1");
        if (set_fen(&b, fen) != 0) {
            fprintf(stderr, "netdata: %s\n", fen);
            return 1;
        }
        v = (short)evaluate(&b);
        fwrite(&v, sizeof v, 1, stdout);
    }
    return 0;
}

int main(int argc, char **argv)
{
    init_tables();
    eval_init();
    search_init();
    if (argc == 7 && strcmp(argv[1], "openings") == 0)
        return openings((unsigned)atol(argv[2]), (unsigned)atol(argv[3]), (unsigned)atol(argv[4]), atoi(argv[5]), atoi(argv[6]));
    if ((argc == 6 || argc == 7) && strcmp(argv[1], "games") == 0)
        return games(argv[2], (unsigned)atol(argv[3]), (unsigned)atol(argv[4]), atoi(argv[5]), argc == 7 ? argv[6] : 0);
    if (argc == 3 && strcmp(argv[1], "positions") == 0)
        return positions(argv[2]);
    if (argc == 3 && strcmp(argv[1], "evals") == 0)
        return evals(atoi(argv[2]));
    fprintf(stderr, "usage: netdata openings SEED FIRST N DEPTH LIMIT | games OPENINGS FIRST N DEPTH [KARL] | positions OUT < GAMES\n               | evals SHARE < RECORDS\n");
    return 2;
}
