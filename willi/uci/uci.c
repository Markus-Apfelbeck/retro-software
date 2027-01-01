/*
 * uci.c -- Willi: the text front end's engine part. A subset of the Universal Chess
 * Interface (S. Meyer-Kahlen, 2000-2006) on stdin and stdout, enough for the match harness
 * and for a GUI: uci, isready, ucinewgame, setoption, position, go, quit. The search is
 * single-threaded and does not read stdin while it thinks, so "go" needs a limit (depth,
 * nodes, movetime or a clock); "stop" is accepted and ignored. A GUI that wants a move now
 * sends SIGUSR1 instead, which the search notices at its next poll.
 *
 * Every selective technique is a UCI check option (SearchOptions), so that a game or a
 * position can be replayed with one of them off. "Profile" (full, light, willi-I) sets all of
 * Willi II's options at once, as c/config.h's profiles do at build time; "HashKB" sizes the
 * table in kilobytes, for a machine with less than a megabyte to give it.
 *
 * With WILLI_READS_WHILE_THINKING (headless/, the program for AmigaOS) the search looks for input
 * at each poll: "stop", "ponderhit", "isready" and "quit" are answered while it thinks, "go infinite"
 * and "go ponder" keep their answer until they are told to give it. The host's part is uci.h's
 * uci_take_line(), which never waits, and uci_wait_line(), which does. Other hosts keep the plain loop.
 *
 * Our own code, MIT licence.
 */
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#include "tt.h"
#include "uci.h"

/* The name a GUI shows. A program of another name built from these sources sets UCI_NAME (karl/build.sh). */
#ifdef UCI_NAME
#define ENGINE_NAME UCI_NAME
#else
#define ENGINE_NAME (search_profile == WILLI_PROFILE_FULL ? "Willi III.3" \
                     : search_profile == WILLI_PROFILE_LIGHT ? "Willi II.1 light" : "Willi I")
#endif

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static struct { const char *name; int *flag; } option_table[] = {
    { "TT", &search_options.tt },
    { "PVS", &search_options.pvs },
    { "Aspiration", &search_options.aspiration },
    { "NullMove", &search_options.nullmove },
    { "VerifyNull", &search_options.verify },
    { "RFP", &search_options.rfp },
    { "Futility", &search_options.futility },
    { "LMR", &search_options.lmr },
    { "SEEQuiescence", &search_options.see_qs },
    { "Delta", &search_options.delta },
    { "CheckExtension", &search_options.check_ext },
    { "ThreatPolicy", &search_options.threat_policy },
    { "IID", &search_options.iid },
    { "ThreatMoves", &search_options.threat_moves },
    { "SafeChecks", &search_options.safe_checks },
    { "LateMovePruning", &search_options.lmp },
    { "History2", &search_options.history2 },
    { "QSearchTT", &search_options.qs_tt },
    { "TTEval", &search_options.tt_eval },
    { "ContHistory", &search_options.cont_hist },
    { "StrongerReductions", &search_options.stronger_reductions },
    { "DeepRFP", &search_options.deep_rfp },
    { "LazyEval", &search_options.lazy_eval },
    { "PartialRoot", &search_options.partial_root },
    { "GatedVerify", &search_options.gated_verify },
    { "GradedThreats", &search_options.graded_threats },
    { "Razoring", &search_options.razoring },
    { "TimeBank", &search_options.time_bank },
    { "NetMargins", &search_options.net_margins },
    { "PawnEndings", &eval_pawn_endings },
    { "KPK", &eval_kpk },
    { "BishopPair", &eval_bishop_pair },
    { "PasserKings", &eval_passer_kings },
    { "Mobility", &eval_mobility },
    { "KingAttack", &eval_king_attack },
    { "PawnStructure", &eval_pawn_structure },
    { "PieceTerms", &eval_piece_terms },
    { "TunedEval", &eval_tuned },
    { "SecondFit", &eval_second_fit },
#if WILLI_NET
    { "Net", &eval_net },
    { "BarePawns", &eval_bare_pawns },
#endif
    { 0, 0 }
};

#ifdef WILLI_TUNE
/* The search's constants by name (c/tune.h), and the clock model's weights (search.c) as W_0, W_1, ... */
#define TUNE(name, value) extern int name;
#define TUNE2(name, value, net) extern int name;
#include "tune.h"
#undef TUNE
#undef TUNE2
#define TUNE(name, value) { #name, &name, value, value },
#define TUNE2(name, value, net) { #name, &name, value, net },
static struct { const char *name; int *v, hand, net; } tune_table[] = {
#include "tune.h"
    { 0, 0, 0, 0 }
};
#undef TUNE
#undef TUNE2
#ifdef WILLI_CLOCKS
extern long work_clocks[];
extern unsigned long work_counts[];
#endif
#endif

/* One UCI option by name; also used by the command line (main.c: bench with options). */
int uci_set_option(const char *name, const char *value)
{
    int i;
#ifdef WILLI_TUNE
    for (i = 0; tune_table[i].name; i++)
        if (strcmp(name, tune_table[i].name) == 0) {
            *tune_table[i].v = atoi(value);
            return 0;
        }
#ifdef WILLI_CLOCKS
    if (strncmp(name, "W_", 2) == 0) {
        work_clocks[atoi(name + 2)] = atol(value);
        return 0;
    }
#endif
#endif
    if (strcmp(name, "LazyMargin") == 0) {     /* LazyEval's margin in centipawns */
        lazy_margin = atoi(value) > 0 ? atoi(value) : 1;
        return 0;
    }
    if (strcmp(name, "Hash") == 0) {
        tt_init(atoi(value) > 0 ? atoi(value) : 1);
        return 0;
    }
    if (strcmp(name, "HashKB") == 0) {         /* the table in kilobytes: a machine below 1 MB */
        tt_init_kb(atol(value) >= 32 ? atol(value) : 32);
        return 0;
    }
    if (strcmp(name, "Profile") == 0) {        /* every option of a profile at once (config.h) */
        int p = profile_by_name(value);
        if (p < 0)
            return -1;
        search_set_profile(p);
        return 0;
    }
    for (i = 0; option_table[i].name; i++)
        if (strcmp(name, option_table[i].name) == 0) {
            *option_table[i].flag = strcmp(value, "true") == 0;
#ifdef WILLI_TUNE
            if (option_table[i].flag == &search_options.net_margins) {
                int k;                  /* every constant of c/tune.h at once; a T_ option after it changes one */
                for (k = 0; tune_table[k].name; k++)
                    if (tune_table[k].hand != tune_table[k].net)
                        *tune_table[k].v = search_options.net_margins ? tune_table[k].net : tune_table[k].hand;
            }
#endif
            if (option_table[i].flag == &eval_tuned || option_table[i].flag == &eval_second_fit)
                eval_use_tuned(eval_tuned);     /* weights, tables and pawn table at once */
            if (option_table[i].flag == &eval_pawn_structure)
                eval_clear_pawn_table();        /* its entries hold the pawn terms summed without it */
            if (option_table[i].flag == &search_options.cont_hist && !WILLI_CONTHIST)
                search_options.cont_hist = 0;   /* no table in this build (config.h) */
            return 0;
        }
    return -1;
}

static void set_position(Board *b, char *line)
{
    char *p = strstr(line, "moves");
    if (strncmp(line, "position startpos", 17) == 0) {
        set_fen(b, START_FEN);
    } else if (strncmp(line, "position fen ", 13) == 0) {
        char fen[256];
        size_t len = p ? (size_t)(p - (line + 13)) : strlen(line + 13);
        if (len > 255)
            len = 255;
        memcpy(fen, line + 13, len);
        fen[len] = 0;
        if (set_fen(b, fen) != 0)
            set_fen(b, START_FEN);
    }
    if (p) {
        char *tok = strtok(p + 5, " \t\r\n");
        while (tok) {
            u32 m = parse_uci_move(b, tok);
            if (!m)
                break;              /* an illegal move: keep the position before it */
#ifdef WILLI_READS_WHILE_THINKING
            if (b->ply >= MAX_HIST - MAX_PLY - 8) {
                char fen[100];              /* after 888 moves: on from here, the repetitions before it forgotten */
                get_fen(b, fen);
                set_fen(b, fen);
            }
#else
            if (b->ply >= MAX_HIST - MAX_PLY - 8)
                break;
#endif
            make_move(b, m);
            tok = strtok(NULL, " \t\r\n");
        }
    }
}

static long arg_long(const char *line, const char *key)
{
    const char *p = strstr(line, key);
    size_t k = strlen(key);
    while (p) {
        if ((p == line || p[-1] == ' ') && p[k] == ' ')
            return atol(p + k + 1);
        p = strstr(p + 1, key);
    }
    return -1;
}

#ifdef WILLI_READS_WHILE_THINKING
static struct {
    int searching;                  /* between "go" and "bestmove" */
    int held;                       /* the answer waits for "stop" (infinite), or for that or "ponderhit" (ponder) */
    int ponder;
    long budget_ms, hard_at_ms;     /* the time of the move after "ponderhit"; when it is over, 0: no limit */
    int quit;
    char next[UCI_LINE];            /* a command that came too early: it ends the search and is done after it */
} think_now;

/* A line that came during a search. Anything that a GUI may send only to an engine at rest ends the search first. */
static void heard(const char *line)
{
    if (strcmp(line, "isready") == 0) {
        printf("readyok\n");
        fflush(stdout);
    } else if (strcmp(line, "ponderhit") == 0) {
        if (think_now.ponder) {
            think_now.ponder = think_now.held = 0;
            if (think_now.budget_ms)
                think_now.hard_at_ms = uci_clock_ms() + think_now.budget_ms;
        }
    } else if (strcmp(line, "stop") == 0) {
        think_now.held = 0;
        search_stop_request = 1;
    } else if (strcmp(line, "quit") == 0) {
        think_now.quit = 1;
        think_now.held = 0;
        search_stop_request = 1;
    } else if (strncmp(line, "go", 2) == 0 || strncmp(line, "position", 8) == 0 || strcmp(line, "ucinewgame") == 0) {
        strcpy(think_now.next, line);
        think_now.held = 0;
        search_stop_request = 1;
    }
}

void uci_poll(void)
{
    static char line[UCI_LINE];
    int got = 0;
    if (!think_now.searching)
        return;
    while (!think_now.next[0] && !think_now.quit && (got = uci_take_line(line, sizeof line)) > 0)
        heard(line);
    if (got < 0) {                  /* the other side has gone, or CTRL-C */
        think_now.quit = 1;
        think_now.held = 0;
    }
    if (think_now.quit || (think_now.hard_at_ms && uci_clock_ms() >= think_now.hard_at_ms))
        search_stop_request = 1;
}
#endif

static void go(Board *b, const char *line)
{
    SearchLimits lim;
    SearchResult res;
    char mv[6], pm[6];
    long t, remaining, inc, mtg;

    memset(&lim, 0, sizeof lim);
    memset(&res, 0, sizeof res);    /* without a legal move think() leaves the reply unset */
    if ((t = arg_long(line, "depth")) > 0)
        lim.max_depth = (int)t;
    if ((t = arg_long(line, "nodes")) > 0)
        lim.max_nodes = (u64)t;
    if ((t = arg_long(line, "movetime")) > 0)
        lim.movetime_ms = t;
    remaining = arg_long(line, b->side == WHITE ? "wtime" : "btime");
    inc = arg_long(line, b->side == WHITE ? "winc" : "binc");
    mtg = arg_long(line, "movestogo");
    if (remaining >= 0) {
        /* LEO's time rule: target t = remaining / (moves to go + 2), or remaining / 30
         * in sudden death, plus 0.8 x increment; no new iteration after t / 2; hard limit 3t,
         * and never more than a third of what is left. */
        long target = (mtg > 0 ? remaining / (mtg + 2) : remaining / 30) + (inc > 0 ? inc * 4 / 5 : 0);
        long hard = target * 3;
        if (hard > remaining / 3)
            hard = remaining / 3;
        if (hard > 50)
            hard -= 30;             /* the pipe and the process switch */
        lim.soft_ms = target / 2 > 1 ? target / 2 : 1;
        lim.hard_ms = hard > 1 ? hard : 1;
    }
    if (!lim.max_depth && !lim.max_nodes && !lim.movetime_ms && !lim.hard_ms)
        lim.max_depth = 64;         /* "go infinite" or a bare "go": a limit is needed */

#ifdef WILLI_READS_WHILE_THINKING
    think_now.ponder = strstr(line, " ponder") != NULL;
    think_now.held = think_now.ponder || strstr(line, " infinite") != NULL;
    think_now.budget_ms = think_now.hard_at_ms = 0;
    if (think_now.ponder) {         /* the clock runs from "ponderhit" on */
        think_now.budget_ms = lim.movetime_ms ? lim.movetime_ms : lim.soft_ms * 2;
        lim.movetime_ms = lim.soft_ms = lim.hard_ms = 0;
        if (!lim.max_depth && !lim.max_nodes)
            lim.max_depth = 64;
    }
    think_now.searching = 1;
    think(b, &lim, &res);
    while (think_now.held && !think_now.quit) {     /* a mate, or the last depth, before the word to answer */
        static char late[UCI_LINE];
        if (uci_wait_line(late, sizeof late) <= 0)
            think_now.quit = 1;
        else
            heard(late);
    }
    think_now.searching = 0;
#else
    think(b, &lim, &res);
#endif
#ifdef WILLI_CLOCKS
    if (T_SHOW) {
        int i;
        printf("info string nodes %ld work", (long)res.nodes);
        for (i = 0; i < 14; i++)
            printf(" %lu", work_counts[i]);
        printf("\n");
    }
#endif
    move_to_uci(res.best, mv);
    if (res.ponder) {
        move_to_uci(res.ponder, pm);
        printf("bestmove %s ponder %s\n", res.best ? mv : "0000", pm);
    } else {
        printf("bestmove %s\n", res.best ? mv : "0000");
    }
    fflush(stdout);
}

/*
 * "state" (our extension, for the referee of tools/sprt_runner.py, which plays on hosts that
 * have no python-chess): the current position's legal moves and the facts a game's end
 * depends on, judged by this engine's perft-verified move generator.
 *   state legal N check C reps R fifty F insufficient I moves M1 M2 ...
 * R counts the current position among those since the last irreversible move (itself
 * included), the same window is_repetition() uses.
 */
/*
 * A position's key for the repetition count as FIDE (Art. 9.2.3) and python-chess define it:
 * an en-passant square counts only if a capture there is possible. The engine's own key always
 * includes it after a double step, so the position after 1.e4 e5 would never equal its
 * repetition after 2.Nf3 Nc6 3.Ng1 Nb8. Within the window since the last irreversible move no
 * pawn moves, so whether a capture was possible in an earlier position of the window is read
 * from the pawns on the board now. 'side' is the side to move in that position (positions an
 * even number of plies apart share it). Pins are not considered (pseudo-legal).
 */
static void state_key(const Board *b, u32 klo, u32 khi, int ep, int side, u32 *lo, u32 *hi)
{
    *lo = klo;
    *hi = khi;
    if (ep != NO_SQ) {
        int pawn = MAKE_PIECE(side, PAWN), back = side == WHITE ? -16 : 16;
        if (SQUARES(b)[ep + back - 1] != pawn && SQUARES(b)[ep + back + 1] != pawn) {
            *lo ^= z_ep_lo[FILE_OF(ep)];
            *hi ^= z_ep_hi[FILE_OF(ep)];
        }
    }
}

static void print_state(Board *b)
{
    u32 moves[MAX_MOVES];
    char mv[6];
    int n = gen_legal(b, moves), reps = 1, i, stop = b->ply - b->fifty;
    u32 lo, hi, klo, khi;
    if (stop < 0)
        stop = 0;
    state_key(b, b->key_lo, b->key_hi, b->ep, b->side, &lo, &hi);
    for (i = b->ply - 2; i >= stop; i -= 2) {
        state_key(b, b->hist[i].key_lo, b->hist[i].key_hi, b->hist[i].ep, b->side, &klo, &khi);
        if (klo == lo && khi == hi)
            reps++;
    }
    printf("state legal %d check %d reps %d fifty %d insufficient %d moves", n, in_check(b), reps,
           b->fifty, insufficient_material(b));
    for (i = 0; i < n; i++) {
        move_to_uci(moves[i], mv);
        printf(" %s", mv);
    }
    printf("\n");
}

static void on_usr1(int sig)
{
    (void)sig;
    search_stop_request = 1;
}

#ifdef WILLI_READS_WHILE_THINKING
/* "setoption name Hash": the largest table up to so many megabytes that the machine has room for. */
static long hash_kb = WILLI_TT_KB;

static void set_hash(long kb)
{
    long want = kb < 32 ? 32 : kb;
    if (want == hash_kb)
        return;                     /* clearing 64 MB again takes seconds */
    tt_init_kb(32);                 /* the old table's memory first */
    for (kb = want; kb > 32 && (!uci_room_for(kb) || tt_init_kb(kb) != 0); kb /= 2)
        ;
    if (kb <= 32 && tt_init_kb(kb = 32) != 0) {
        printf("info string no memory for the smallest table\n");
        exit(20);
    }
    hash_kb = kb;
    if (kb < want)
        printf("info string Hash: room for %ld KB, not for %ld\n", kb, want);
}

int uci_loop(void)
{
    static Board b;
    static char line[UCI_LINE];
    int searched = 0;               /* since the tables were last cleared */

    set_fen(&b, START_FEN);
    while (!think_now.quit) {
        if (think_now.next[0]) {
            strcpy(line, think_now.next);
            think_now.next[0] = 0;
        } else if (uci_wait_line(line, sizeof line) <= 0)
            break;
        if (strcmp(line, "uci") == 0) {
            printf("id name %s\nid author the CalcSim project\n", ENGINE_NAME);
            printf("option name Hash type spin default %d min 1 max %d\n", WILLI_TT_KB >= 1024 ? WILLI_TT_KB / 1024 : 1, UCI_HASH_MAX);
            printf("option name Ponder type check default false\nuciok\n");
        } else if (strcmp(line, "isready") == 0) {
            printf("readyok\n");
        } else if (strcmp(line, "ucinewgame") == 0) {
            if (searched)
                search_clear();
            searched = 0;
        } else if (strncmp(line, "setoption name Hash value ", 26) == 0) {
            set_hash(atol(line + 26) * 1024);
        } else if (strncmp(line, "position", 8) == 0) {
            set_position(&b, line);
        } else if (strncmp(line, "go", 2) == 0) {
            searched = 1;
            go(&b, line);
        } else if (strcmp(line, "quit") == 0)
            break;
        fflush(stdout);
    }
    return 0;
}
#else
int uci_loop(void)
{
    static Board b;
    char line[8192];
    int i;

    signal(SIGUSR1, on_usr1);
    set_fen(&b, START_FEN);
    while (fgets(line, sizeof line, stdin)) {
        char *nl = strchr(line, '\n');
        if (nl)
            *nl = 0;
        nl = strchr(line, '\r');
        if (nl)
            *nl = 0;
        if (strcmp(line, "uci") == 0) {
            printf("id name %s\nid author the CalcSim project\n", ENGINE_NAME);
            printf("option name Hash type spin default %d min 1 max 256\n", WILLI_TT_MB);
#ifdef WILLI_TT_KB
            printf("option name HashKB type spin default %d min 32 max 262144\n", WILLI_TT_KB);
#else
            printf("option name HashKB type spin default %d min 32 max 262144\n", WILLI_TT_MB * 1024);
#endif
            printf("option name LazyMargin type spin default %d min 1 max 1000\n", lazy_margin);
            printf("option name Profile type combo default %s var full var light var willi-I\n",
                   search_profile == WILLI_PROFILE_FULL ? "full" : search_profile == WILLI_PROFILE_LIGHT
                   ? "light" : "willi-I");
            for (i = 0; option_table[i].name; i++)
                printf("option name %s type check default %s\n", option_table[i].name,
                       *option_table[i].flag ? "true" : "false");
            printf("uciok\n");
            /* for a GUI that cannot learn its child's pid (OPENSTEP 4.2's NSTask has no
             * processIdentifier) and wants to signal "move now" (SIGUSR1) */
            printf("info string pid %d\n", (int)getpid());
        } else if (strcmp(line, "isready") == 0) {
            printf("readyok\n");
        } else if (strcmp(line, "ucinewgame") == 0) {
            search_clear();
        } else if (strncmp(line, "setoption name ", 15) == 0) {
            char *v = strstr(line, " value ");
            if (v) {
                *v = 0;
                v += 7;
                uci_set_option(line + 15, v);
            }
        } else if (strncmp(line, "position", 8) == 0) {
            set_position(&b, line);
        } else if (strncmp(line, "go", 2) == 0) {
            go(&b, line);
        } else if (strcmp(line, "state") == 0) {
            print_state(&b);
        } else if (strcmp(line, "quit") == 0) {
            break;
        }
        fflush(stdout);
    }
    return 0;
}
#endif
