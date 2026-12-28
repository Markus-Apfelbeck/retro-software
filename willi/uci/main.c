/*
 * main.c -- Willi's command-line program: perft, divide, the tree self-test and the
 * perft suite with the identity checksum.
 *
 *   willi perft  D [FEN]            leaf count, checksum, CPU time, rate
 *   willi divide D [FEN]            per root move counts (for bisecting a disagreement)
 *   willi verify D [FEN]            full tree self-test (see perft.c)
 *   willi suite  FILE [MAXD [MAXN]] every "fen ;D<k> <count>" line of FILE, depths <= MAXD
 *                                      whose published count is <= MAXN
 *   willi [uci]                     the UCI engine (uci.c)
 *   willi search D [FEN]            one fixed-depth search with UCI info lines
 *   willi bench  D [NAME=VALUE...] fixed-depth searches of the bench positions: nodes, moves
 *                                      and a signature, for the identity gate of every build
 *   willi abtest D FILE             correctness gate: for each FEN in FILE, the main search
 *                                      with no selectivity against plain alpha-beta
 *
 * Times are CPU seconds of this process (getrusage). In the NeXT exhibit that is machine
 * time, independent of the host's load. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <sys/resource.h>
#include "board.h"
#include "movegen.h"
#include "perft.h"
#include "search.h"
#include "eval.h"
#include "uci.h"
#include "see.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static double cpu_seconds(void)
{
    struct rusage ru;
    getrusage(RUSAGE_SELF, &ru);
    return ru.ru_utime.tv_sec + ru.ru_stime.tv_sec
        + (ru.ru_utime.tv_usec + ru.ru_stime.tv_usec) / 1e6;
}

/* Join argv[from..] into one FEN, or use the start position. */
static const char *fen_from_args(int argc, char **argv, int from, char *buf, int size)
{
    int i, len = 0;
    if (from >= argc)
        return START_FEN;
    buf[0] = 0;
    for (i = from; i < argc; i++) {
        int l = (int)strlen(argv[i]);
        if (len + l + 2 > size)
            break;
        if (len)
            buf[len++] = ' ';
        memcpy(buf + len, argv[i], (size_t)l + 1);
        len += l;
    }
    return buf;
}

static void report(const char *label, int depth, u64 nodes, double secs)
{
    char num[24];
    u64_to_str(nodes, num);
    printf("%s d%d %s sum %08x cpu %.2f s", label, depth, num, perft_sum, secs);
    if (secs > 0.05)
        printf(" %.0f leaves/s", u64_to_double(nodes) / secs);
    printf("\n");
}

static int cmd_suite(const char *file, int maxd, double maxn)
{
    FILE *f = fopen(file, "r");
    static Board b;
    char line[512];
    int checks = 0, fails = 0, lineno = 0;
    u32 total_sum = 0;
    double t_all = 0;

    if (!f) {
        perror(file);
        return 2;
    }
    while (fgets(line, sizeof line, f)) {
        char *semi = strchr(line, ';'), *tok;
        lineno++;
        if (line[0] == '#' || !semi)
            continue;
        *semi = 0;
        if (set_fen(&b, line) != 0) {
            printf("line %d: bad FEN\n", lineno);
            fails++;
            continue;
        }
        for (tok = strtok(semi + 1, ";"); tok; tok = strtok(NULL, ";")) {
            int d;
            char want[32], got[24];
            double t0, secs;
            u64 n;
            if (sscanf(tok, " D%d %31s", &d, want) != 2 || d > maxd || atof(want) > maxn)
                continue;
            perft_sum = 0;
            t0 = cpu_seconds();
            n = perft(&b, d);
            secs = cpu_seconds() - t0;
            t_all += secs;
            u64_to_str(n, got);
            checks++;
            total_sum = total_sum * 31u + perft_sum;
            printf("pos %d d%d want %s got %s sum %08x cpu %.2f s%s\n", lineno, d, want, got,
                   perft_sum, secs, strcmp(want, got) ? "  FAIL" : "");
            if (strcmp(want, got))
                fails++;
            fflush(stdout);
        }
    }
    fclose(f);
    printf("suite: %d checks, %d failures, combined sum %08x, cpu %.2f s\n",
           checks, fails, total_sum, t_all);
    return fails ? 1 : 0;
}

static const char *bench_fens[] = {
    START_FEN,
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
    "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10",
    "r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4",
    "r2q1rk1/ppp2ppp/2n1bn2/2bpp3/4P3/2PP1NN1/PP2BPPP/R1BQ1RK1 w - - 0 9",
    "8/8/4k3/3p4/3P4/4K3/8/8 w - - 0 1",
    "6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1",
    0
};

/* The bench positions to depth D (max_nodes 0), or each searched until it has spent max_nodes
 * nodes (depth 0): a search stopped in an iteration, the only kind in which what is done with that
 * iteration (PartialRoot, Willi II.1 light) changes the move; the fixed-depth bench never stops. */
static int cmd_bench(int depth, u64 max_nodes)
{
    static Board b;
    SearchLimits lim;
    SearchResult res;
    u64 total = 0;
    u32 sig = 0;
    double t0 = cpu_seconds(), secs, t_clear, t_search = 0;
    char mv[6], num[24], tag[24];
    int i;

    memset(&lim, 0, sizeof lim);
    lim.max_depth = depth;
    lim.max_nodes = max_nodes;
    lim.quiet = 1;
    if (max_nodes) {
        tag[0] = 'n';
        u64_to_str(max_nodes, tag + 1);
    } else
        sprintf(tag, "d%d", depth);
    for (i = 0; bench_fens[i]; i++) {
        set_fen(&b, bench_fens[i]);
        search_clear();             /* every position from the same empty tables */
        t_clear = cpu_seconds();
        think(&b, &lim, &res);
        t_search += cpu_seconds() - t_clear;
        total += res.nodes;
        sig = sig * 31u + (u32)res.nodes;
        sig = sig * 31u + res.best;
        sig = sig * 31u + (u32)res.score;
        move_to_uci(res.best, mv);
        u64_to_str(res.nodes, num);
        printf("bench %d %s best %s score %d nodes %s\n", i + 1, tag, mv, res.score, num);
    }
    secs = cpu_seconds() - t0;
    u64_to_str(total, num);
    printf("bench total %s nodes %s signature %08x cpu %.2f s", tag, num, sig, secs);
    if (secs > 0.05)
        printf(" %.0f nodes/s", u64_to_double(total) / secs);
    printf("\n");
    /* The same without the table clears between the positions (the 8 MB table costs ~0.3 s
     * a clear on the 68040): the search's own speed, which is what a game sees. */
    if (t_search > 0.05)
        printf("bench search cpu %.2f s %.0f nodes/s\n", t_search, u64_to_double(total) / t_search);
    return 0;
}

static int cmd_abtest(int depth, const char *file)
{
    FILE *f = fopen(file, "r");
    static Board b;
    char line[256];
    int checks = 0, fails = 0;
    u64 n_ref, n_main, sum_ref = 0, sum_main = 0;
    char a[24], c[24];

    if (!f) {
        perror(file);
        return 2;
    }
    /* Delta pruning compares against alpha, so its result depends on the window and the
     * minimax value is no longer window-independent; it is off for both sides of the gate.
     * SEE pruning in the quiescence depends only on the position and stays on. */
    search_options.delta = 0;
    while (fgets(line, sizeof line, f)) {
        int vr, vm;
        u32 bm;
        if (line[0] == '#' || set_fen(&b, line) != 0)
            continue;
        n_ref = 0;
        vr = alphabeta_reference(&b, -INF, INF, depth, 0, &n_ref);
        vm = search_fixed_nosel(&b, depth, &n_main, &bm);
        checks++;
        sum_ref += n_ref;
        sum_main += n_main;
        if (vr != vm) {
            fails++;
            printf("DIFF d%d reference %d main %d  %s", depth, vr, vm, line);
        }
    }
    fclose(f);
    u64_to_str(sum_ref, a);
    u64_to_str(sum_main, c);
    printf("abtest d%d: %d positions, %d differ; nodes reference %s, main %s\n", depth, checks, fails, a, c);
    return fails ? 1 : 0;
}

/*
 * The threat-move rule's test data: random legal games from the start position
 * (a fixed LCG, so the run is reproducible). For every position
 * "E fen|eval|eval with PasserKings|phase|eval with PawnEndings", and for every quiet move "T fen|move|threatens()", for
 * tools/check_flags.py to judge against python-chess. Not a search: positions and moves only.
 */
static void print_evals(Board *b, const char *fen)
{
    int off, pk, pend;
    off = evaluate(b);
    eval_passer_kings = 1;
    pk = evaluate(b);
    eval_passer_kings = 0;
    eval_pawn_endings = 1;
    pend = evaluate(b);
    eval_pawn_endings = 0;
    printf("E %s|%d|%d|%d|%d\n", fen, off, pk, b->phase > 24 ? 24 : b->phase, pend);
}

/* The same E lines for FENs read from stdin (positions the random games rarely reach). */
static int cmd_evaldump(void)
{
    static Board b;
    char line[256], fen[128];
    while (fgets(line, sizeof line, stdin)) {
        if (set_fen(&b, line) != 0)
            continue;
        get_fen(&b, fen);
        print_evals(&b, fen);
    }
    return 0;
}

/*
 * Self-play games for the Texel data (15 Dec 2026): "texelgames N NODES FIRST OPENINGS".
 * Game g starts from line (FIRST + g) mod n of the n lines of OPENINGS ("uci moves", optionally
 * followed by a tab and a comment; '#' lines are skipped) and is played by this engine against
 * itself at a fixed node budget a move, tables cleared at the start of each game. It ends by
 * mate, stalemate, the fifty-move rule, a repetition (the first, as the search scores it), dead
 * material, or at 300 plies (a draw). Every position after the opening is written as "FEN|R",
 * R the result for White (1, 0.5, 0); texeldump picks the quiet ones. Only our own engine
 * plays; nothing foreign enters the set.
 *
 * 17 Dec 2026: the lines are read without a cap (until then the first 4,096), and game g takes
 * line FIRST + g instead of SEED + 7919 g, so that jobs given disjoint ranges of FIRST play
 * disjoint openings; each game's positions are flushed when it ends, so that a job stopped at
 * a deadline loses at most the game in progress. The tuning openings must not be those of the
 * strength tests: a fit to the test openings would measure the fit, not the evaluation.
 */
static int cmd_texelgames(int games, long nodes, unsigned first, const char *path)
{
    static Board b;
    static char fens[400][100];
    char (*lines)[160] = 0;
    FILE *f = fopen(path, "r");
    char line[512];
    int nlines = 0, cap = 0, g;
    SearchLimits lim;
    SearchResult res;

    if (!f) {
        fprintf(stderr, "texelgames: cannot read %s\n", path);
        return 2;
    }
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\t\r\n")] = 0;
        if (line[0] == '#' || !line[0])
            continue;
        if (nlines == cap) {
            cap = cap ? 2 * cap : 4096;
            lines = (char (*)[160])realloc(lines, (size_t)cap * sizeof *lines);
            if (!lines) {
                fprintf(stderr, "texelgames: out of memory\n");
                return 2;
            }
        }
        sprintf(lines[nlines], "%.159s", line);
        nlines++;
    }
    fclose(f);
    if (!nlines) {
        fprintf(stderr, "texelgames: no lines in %s\n", path);
        return 2;
    }
    memset(&lim, 0, sizeof lim);
    lim.max_nodes = (u64)nodes;
    lim.quiet = 1;
    for (g = 0; g < games; g++) {
        char buf[160], *tok;
        u32 moves[MAX_MOVES];
        int nf = 0, ply, i;
        const char *result = "1/2";
        set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        strcpy(buf, lines[(first + (unsigned)g) % (unsigned)nlines]);
        for (tok = strtok(buf, " "); tok; tok = strtok(0, " ")) {
            u32 m = parse_uci_move(&b, tok);
            if (!m)
                break;
            make_move(&b, m);
        }
        search_clear();
        for (ply = 0; ply < 300; ply++) {
            int n = gen_legal(&b, moves);
            if (n == 0) {
                result = in_check(&b) ? (b.side == WHITE ? "0" : "1") : "1/2";
                break;
            }
            if (b.fifty >= 100 || is_repetition(&b) || insufficient_material(&b))
                break;
            get_fen(&b, fens[nf++]);
            think(&b, &lim, &res);
            if (!res.best)
                break;
            make_move(&b, res.best);
        }
        if (strcmp(result, "1/2") == 0)
            result = "0.5";
        for (i = 0; i < nf; i++)
            printf("%s|%s\n", fens[i], result);
        fflush(stdout);
    }
    free(lines);
    return 0;
}

/*
 * Texel tuning data (15 Dec 2026). Reads "FEN|R" lines (R: the game result for White,
 * 1, 0.5 or 0) and writes, for each quiet position, "R PHASE T|i:n ...|i:n ...": the phase
 * (capped at 24), T = +1 or -1 for the tempo bonus (White or Black to move), then the
 * non-zero middle-game and end-game counts of eval_features(). Not quiet, and skipped: a side
 * to move in check, or with a capture that wins material by SEE. Each written position's
 * counts are multiplied out against the weights in use and compared with eval_sums(); a
 * difference aborts the dump (the linear form and the evaluation have drifted apart).
 * "texeldump weights" writes the weights instead: "i name value", and last the tempo bonus as
 * "n tempo value" (n = eval_nparams(); the tempo is not part of the linear form, the tuner fits
 * it from the T column).
 */
static int cmd_texeldump(const char *what)
{
    static Board b;
    static int fmg[2048], feg[2048], w[2048];
    char line[256], name[64];
    int n = eval_nparams(), i, kept = 0, skipped = 0;

    /* main() leaves stdout unbuffered (for the UCI dialogue); a dump of millions of lines
     * would make a system call per count. */
    static char obuf[1 << 16];
    setvbuf(stdout, obuf, _IOFBF, sizeof obuf);  /* a buffer of its own: glibc keeps a 1-byte one */
    if (n > 2048) {
        fprintf(stderr, "texeldump: %d weights, room for 2048\n", n);
        return 2;
    }
    for (i = 0; i < n; i++)
        w[i] = eval_param(i, name);
    if (strcmp(what, "weights") == 0) {
        for (i = 0; i < n; i++)
            printf("%d %s %d\n", i, (eval_param(i, name), name), w[i]);
        printf("%d tempo %d\n", n, W.tempo);        /* outside the blend: the dump's T column */
        return 0;
    }
    while (fgets(line, sizeof line, stdin)) {
        char *bar = strchr(line, '|');
        u32 moves[MAX_MOVES];
        int k, quiet = 1, mg, eg, smg = 0, seg = 0, phase;
        if (!bar)
            continue;
        *bar = 0;
        if (set_fen(&b, line) != 0 || eval_features(&b, fmg, feg) != 0) {
            skipped++;
            continue;
        }
        if (in_check(&b))
            quiet = 0;
        else {
            k = gen_tactical(&b, moves);
            for (i = 0; i < k && quiet; i++)
                if (see_ge(&b, moves[i], 1))
                    quiet = 0;
        }
        if (!quiet) {
            skipped++;
            continue;
        }
        eval_sums(&b, &mg, &eg);
        for (i = 0; i < n; i++) {
            smg += fmg[i] * w[i];
            seg += feg[i] * w[i];
        }
        if (smg != mg || seg != eg) {
            fprintf(stderr, "texeldump: linear form %d/%d, eval_sums %d/%d: %s\n", smg, seg,
                    mg, eg, line);
            abort();
        }
        phase = b.phase > 24 ? 24 : b.phase;
        printf("%s %d %d|", strtok(bar + 1, " \r\n"), phase, b.side == WHITE ? 1 : -1);
        for (i = 0, k = 0; i < n; i++)
            if (fmg[i])
                printf(k++ ? " %d:%d" : "%d:%d", i, fmg[i]);
        printf("|");
        for (i = 0, k = 0; i < n; i++)
            if (feg[i])
                printf(k++ ? " %d:%d" : "%d:%d", i, feg[i]);
        printf("\n");
        kept++;
    }
    fprintf(stderr, "texeldump: %d positions written, %d skipped\n", kept, skipped);
    return 0;
}

#ifdef SAMPLE_PROFILE
/*
 * A sampling profiler for the NeXT (15 Dec 2026, the speed work's first measurement): the
 * kernel's profil(2) PC histogram, which is what gprof reads, but without -pg. No code in the
 * engine is instrumented, so the profile is that of the production build (the gprof runs of
 * 14 Dec spent 35 % of their time in mcount and moncount). One 16-bit counter per 4 bytes of
 * text (scale 0x8000) from address 0 to PROF_TEXT; the kernel adds one at each clock tick
 * that finds the process in user mode at that PC. Ticks in the shared libraries (memset,
 * memcpy) fall outside the buffer and are not counted: their share is the CPU time minus the
 * counted ticks. A first version with setitimer(ITIMER_PROF) and SIGPROF delivered 60 signals
 * in 419 s of CPU on the emulated NeXT, too few to use. tools/profmap.py maps the buckets with nm.
 */
#define PROF_TEXT 0x20000
#ifdef NeXT
extern int profil();
#else
#include <unistd.h>          /* glibc: for a host syntax check only */
#endif
static unsigned short prof_buf[PROF_TEXT / 4];

static int cmd_profbench(int depth, const char *out)
{
    FILE *f;
    long i, total = 0;
    int r;
    profil((void *)prof_buf, sizeof prof_buf, 0, 0x8000);
    r = cmd_bench(depth, 0);
    profil((void *)prof_buf, sizeof prof_buf, 0, 0);   /* scale 0: off */
    f = fopen(out, "w");
    if (!f)
        return 2;
    for (i = 0; i < PROF_TEXT / 4; i++)
        total += prof_buf[i];
    fprintf(f, "# profil buckets of 4 bytes from 0, total %ld\n", total);
    for (i = 0; i < PROF_TEXT / 4; i++)
        if (prof_buf[i])
            fprintf(f, "%lx %u\n", (unsigned long)(i * 4), prof_buf[i]);
    fclose(f);
    printf("profbench: %ld ticks in the text -> %s\n", total, out);
    return r;
}
#endif

/*
 * The KPK gate: FILE holds "W|fen" and "D|fen" lines (tools/kpkgen.py's test set, random
 * legal positions in every orientation with their results). The probe must agree on every
 * one, and the evaluation with KPK on must be 0 exactly for the draws and favour the pawn
 * side for the wins.
 */
static int cmd_kpkcheck(const char *file)
{
    static Board b;
    char line[256];
    int n = 0, bad = 0, wins = 0;
    FILE *f = fopen(file, "r");
    if (!f) {
        perror(file);
        return 2;
    }
    while (fgets(line, sizeof line, f)) {
        int want, got, e, pawn_side_white;
        if (line[1] != '|' || set_fen(&b, line + 2) != 0)
            continue;
        want = line[0] == 'W';
        got = kpk_probe(&b);
        eval_kpk = 1;
        e = evaluate(&b);
        eval_kpk = 0;
        pawn_side_white = b.count[MAKE_PIECE(WHITE, PAWN)] != 0;
        if (b.side == BLACK)
            e = -e;                 /* White's view */
        n++;
        wins += want;
        if (got != want || (want == 0 && e != 0) || (want == 1 && (pawn_side_white ? e <= 0 : e >= 0))) {
            if (bad++ < 10)
                printf("KPK DIFF want %d probe %d eval %d  %s", want, got, e, line + 2);
        }
    }
    fclose(f);
    printf("kpkcheck: %d positions (%d wins), %d differences\n", n, wins, bad);
    return bad ? 1 : 0;
}

static int cmd_flagdump(int games, unsigned seed)
{
    static Board b;
    u32 moves[MAX_MOVES];
    char fen[128], mv[6];
    int g, ply, n, i;
    for (g = 0; g < games; g++) {
        set_fen(&b, START_FEN);
        for (ply = 0; ply < 200; ply++) {
            n = gen_legal(&b, moves);
            if (n == 0 || b.fifty >= 100)
                break;
            get_fen(&b, fen);
            print_evals(&b, fen);
            for (i = 0; i < n; i++) {
                if ((M_FLAGS(moves[i]) & F_CAPTURE) || M_PROMO(moves[i]))
                    continue;
                make_move(&b, moves[i]);
                move_to_uci(moves[i], mv);
                printf("T %s|%s|%d\n", fen, mv, threatens(&b, M_TO(moves[i])));
                unmake_move(&b);
            }
            seed = seed * 1103515245u + 12345u;
            make_move(&b, moves[(seed >> 8) % (unsigned)n]);
        }
    }
    return 0;
}

/* argv[from..]: NAME=VALUE with the UCI option names; 0 when all are known. */
static int set_options(int argc, char **argv, int from)
{
    int i;
    for (i = from; i < argc; i++) {
        char name[64];
        const char *eq = strchr(argv[i], '=');
        size_t len = eq ? (size_t)(eq - argv[i]) : 0;
        if (!eq || len >= sizeof name) {
            fprintf(stderr, "%s: not NAME=VALUE: %s\n", argv[1], argv[i]);
            return 2;
        }
        memcpy(name, argv[i], len);
        name[len] = 0;
        if (uci_set_option(name, eq + 1) != 0) {
            fprintf(stderr, "%s: unknown option %s\n", argv[1], name);
            return 2;
        }
    }
    return 0;
}

#if defined(NeXT) || defined(__NeXT__) || defined(WILLI_STACK_FLOOR)
/*
 * The floor of the search's frames (search.c, search_stack_floor) from this process's own stack
 * limit. OPENSTEP 4.2 gives a process 512 KB; a frame of search() takes about 9 KB there, and
 * iterative deepening inside a node stacks half the depth in frames at one node. In a position
 * whose iterations cost next to nothing (the engine is mated next move) the search passes depth
 * 115 within two seconds, and the frame that crossed the limit left the process spinning, without
 * a move and deaf to "quit" (22 Dec 2026). A node below the floor is scored like one at the ply
 * limit; above it nothing changes, node for node. STACK_RESERVE is left for what lies above
 * main()'s frame (the arguments, the environment) and for the quiescence below the deepest frame.
 */
#define STACK_RESERVE (96L * 1024)
static void set_stack_floor(char *here)
{
    struct rlimit rl;
    if (getrlimit(RLIMIT_STACK, &rl) == 0 && rl.rlim_cur != RLIM_INFINITY && (long)rl.rlim_cur > 2 * STACK_RESERVE)
        search_stack_floor = here - ((long)rl.rlim_cur - STACK_RESERVE), search_stack_low = search_stack_floor - STACK_RESERVE / 2;
}
#endif

int main(int argc, char **argv)
{
    static Board b;
    char fenbuf[256];
    const char *fen;
    int depth;

#if defined(NeXT) || defined(__NeXT__) || defined(WILLI_STACK_FLOOR)
    char here;
    set_stack_floor(&here);
#endif
    setbuf(stdout, NULL);
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        fprintf(stderr, "willi: the 68040 routines' Board offsets do not match this build\n");
        return 3;
    }
    init_tables();
    eval_init();                    /* before the first set_fen: the board sums its tables */
    search_init();
    if (argc < 2 || strcmp(argv[1], "uci") == 0)
        return uci_loop();
    if (strcmp(argv[1], "evaldump") == 0)
        return cmd_evaldump();
    /* The Texel commands take options too (17 Dec 2026), after their arguments: the games of an
     * evaluation under test, the weights and the linear form of the tuned set. */
    if (strcmp(argv[1], "texelgames") == 0 && argc > 5)
        return set_options(argc, argv, 6) ? 2
             : cmd_texelgames(atoi(argv[2]), atol(argv[3]), (unsigned)atol(argv[4]), argv[5]);
    if (strcmp(argv[1], "texeldump") == 0) {
        int opt = argc > 2 && !strchr(argv[2], '=') ? 3 : 2;
        return set_options(argc, argv, opt) ? 2 : cmd_texeldump(opt == 3 ? argv[2] : "positions");
    }
    if (argc < 3) {
        fprintf(stderr, "usage: %s perft|divide|verify D [FEN] | suite FILE [MAXD [MAXN]]\n",
                argv[0]);
        return 2;
    }
#ifdef SAMPLE_PROFILE
    if (strcmp(argv[1], "profbench") == 0)
        return cmd_profbench(atoi(argv[2]), argc > 3 ? argv[3] : "pcs.txt");
#endif
    if (strcmp(argv[1], "kpkcheck") == 0)
        return cmd_kpkcheck(argv[2]);
    if (strcmp(argv[1], "flagdump") == 0)
        return cmd_flagdump(atoi(argv[2]), argc > 3 ? (unsigned)atol(argv[3]) : 1215u);
    if (strcmp(argv[1], "bench") == 0) {
        /* Options after the depth, NAME=VALUE with the UCI names: the bench of a flag under test. */
        if (set_options(argc, argv, 3) != 0)
            return 2;
        return cmd_bench(atoi(argv[2]), 0);
    }
    if (strcmp(argv[1], "benchnodes") == 0) {
        if (set_options(argc, argv, 3) != 0)
            return 2;
        if (atol(argv[2]) <= 0) {
            fprintf(stderr, "benchnodes N: N nodes a position, N > 0\n");
            return 2;
        }
        return cmd_bench(0, (u64)atol(argv[2]));
    }
    if (strcmp(argv[1], "abtest") == 0 && argc > 3)
        return cmd_abtest(atoi(argv[2]), argv[3]);
    if (strcmp(argv[1], "suite") == 0)
        return cmd_suite(argv[2], argc > 3 ? atoi(argv[3]) : 99, argc > 4 ? atof(argv[4]) : 1e30);

    depth = atoi(argv[2]);
    fen = fen_from_args(argc, argv, 3, fenbuf, sizeof fenbuf);
    if (set_fen(&b, fen) != 0) {
        fprintf(stderr, "bad FEN: %s\n", fen);
        return 2;
    }

    if (strcmp(argv[1], "perft") == 0) {
        double t0 = cpu_seconds();
        u64 n;
        perft_sum = 0;
        n = perft(&b, depth);
        report("perft", depth, n, cpu_seconds() - t0);
    } else if (strcmp(argv[1], "divide") == 0) {
        u32 moves[MAX_MOVES];
        int i, cnt = gen_legal(&b, moves);
        u64 total = 0, n;
        char uci[6], num[24];
        for (i = 0; i < cnt; i++) {
            make_move(&b, moves[i]);
            n = perft(&b, depth - 1);
            unmake_move(&b);
            total += n;
            move_to_uci(moves[i], uci);
            u64_to_str(n, num);
            printf("%s %s\n", uci, num);
        }
        u64_to_str(total, num);
        printf("total %s\n", num);
    } else if (strcmp(argv[1], "search") == 0) {
        SearchLimits lim;
        SearchResult res;
        char mv[6];
        memset(&lim, 0, sizeof lim);
        lim.max_depth = depth;
        think(&b, &lim, &res);
        move_to_uci(res.best, mv);
        printf("bestmove %s\n", mv);
    } else if (strcmp(argv[1], "verify") == 0) {
        const char *err = NULL;
        double t0 = cpu_seconds();
        u64 n = verify_tree(&b, depth, &err);
        if (err) {
            char out[100];
            get_fen(&b, out);
            printf("verify d%d FAILED: %s at %s\n", depth, err, out);
            return 1;
        }
        report("verify", depth, n, cpu_seconds() - t0);
    } else {
        fprintf(stderr, "unknown command %s\n", argv[1]);
        return 2;
    }
    return 0;
}
