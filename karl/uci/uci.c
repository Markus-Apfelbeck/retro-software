/*
 * uci.c -- Karl: the text front end's engine part. A subset of the Universal Chess
 * Interface (S. Meyer-Kahlen, 2000-2006) on stdin and stdout, enough for the match harness
 * and for a GUI: uci, isready, ucinewgame, setoption, position, go, stop, quit. The search is
 * single-threaded and looks at the input at its polls (input.c): "stop" ends it, "isready" is
 * answered. "go infinite", or a bare "go", thinks until "stop". SIGUSR1 (Ctrl+Break under
 * Windows) also means move now. There is no pondering.
 *
 * Every selective technique is a UCI check option (SearchOptions), so that a game or a
 * position can be replayed with one of them off. "Profile" (full, light, willi-I) sets all of
 * Willi II's options at once, as c/config.h's profiles do at build time; "HashKB" sizes the
 * table in kilobytes, for a machine with less than a megabyte to give it.
 *
 * Our own code, MIT licence.
 */
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/time.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "tt.h"
#include "uci.h"
#include "input.h"
#include "book.h"
#include "skill.h"
#include "version.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static int own_book;            /* play from the opening book: UCI's own name for it is OwnBook */
static int skill;               /* 1 to SKILLS: play weaker (skill.c); 0: full strength */
static u32 fixed_chance;        /* what the book and a weak Karl choose by; 0: the clock */

static struct { const char *name; int *flag; } option_table[] = {
    { "OwnBook", &own_book },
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
#ifndef KARL_NET        /* these change terms that the network has replaced */
    { "LazyEval", &search_options.lazy_eval },
#endif
    { "PartialRoot", &search_options.partial_root },
#ifdef KARL_NET         /* switches of Karl's own; the build before the network has the options of the engine it started from */
    { "ProvenRoot", &search_proven_root },
    { "ThreatsUnreduced", &search_threats_unreduced },
#endif
    { "GatedVerify", &search_options.gated_verify },
    { "GradedThreats", &search_options.graded_threats },
    { "Razoring", &search_options.razoring },
    { "PawnEndings", &eval_pawn_endings },
    { "KPK", &eval_kpk },
#ifndef KARL_NET
    { "BishopPair", &eval_bishop_pair },
#endif
    { "PasserKings", &eval_passer_kings },
#ifndef KARL_NET
    { "Mobility", &eval_mobility },
    { "KingAttack", &eval_king_attack },
    { "PawnStructure", &eval_pawn_structure },
    { "PieceTerms", &eval_piece_terms },
    { "TunedEval", &eval_tuned },
    { "SecondFit", &eval_second_fit },
#endif
    { 0, 0 }
};

/* One UCI option by name; also used by the command line (main.c: bench with options). */
/* A table smaller than asked for is said; without any table there is no search. */
static void table_made(int how)
{
    if (how < 0) {
        printf("info string no memory for the hash table\n");
        fflush(stdout);
        exit(1);
    }
    if (how > 0)
        printf("info string not enough memory: the hash table has %lu KB\n", ((unsigned long)tt_mask + 1) / 32);
}

int uci_set_option(const char *name, const char *value)
{
    int i;
#ifndef KARL_NET
    if (strcmp(name, "LazyMargin") == 0) {     /* LazyEval's margin in centipawns */
        lazy_margin = atoi(value) > 0 ? atoi(value) : 1;
        return 0;
    }
#endif
    if (strcmp(name, "Hash") == 0) {
        table_made(tt_init(atoi(value) > 0 ? atoi(value) : 1));
        return 0;
    }
    if (strcmp(name, "Chance") == 0) {         /* the same number, the same moves: for tests */
        fixed_chance = (u32)atol(value);
        return 0;
    }
    if (strcmp(name, "Skill") == 0) {
        skill = atoi(value) > 0 && atoi(value) <= SKILLS ? atoi(value) : 0;
        return 0;
    }
#ifdef KARL_NET
    if (strcmp(name, "RFPThreatFrom") == 0) {
        search_rfp_threat_from = atoi(value) > 0 ? atoi(value) : 1;
        return 0;
    }
#endif
    if (strcmp(name, "HashKB") == 0) {         /* the table in kilobytes: a machine below 1 MB */
        table_made(tt_init_kb(atol(value) >= 32 ? atol(value) : 32));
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
            if (option_table[i].flag == &eval_tuned || option_table[i].flag == &eval_second_fit)
                eval_use_tuned(eval_tuned);     /* weights, tables and pawn table at once */
            if (option_table[i].flag == &eval_pawn_structure || option_table[i].flag == &eval_passer_kings)
                eval_clear_pawn_table();        /* its entries hold the pawn terms summed without it */
            return 0;
        }
    return -1;
}

/*
 * A game longer than the board's history: only what is_repetition() can still ask for stays, the moves since the last capture or
 * pawn move. Of more than KEEP of them the last ones do: beyond the fifty moves every position of the search is a draw anyway.
 */
#define KEEP 200
static void forget_old_moves(Board *b)
{
    int keep = b->fifty < KEEP ? b->fifty : KEEP;
    memmove(b->hist, b->hist + b->ply - keep, (size_t)keep * sizeof b->hist[0]);
    b->ply = keep;
#ifdef KARL_NET
    net_refresh(b);             /* its sums lie by the ply */
#endif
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
            if (b->ply >= MAX_HIST - MAX_PLY - 8)
                forget_old_moves(b);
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

static int endless;             /* the search has no limit of its own */
static int asked;               /* the GUI has asked for the move */

static int look(void)
{
    if (!asked)
        asked = input_look(endless);
    return asked;
}

/* The clock's hundredths, spread over the word by Knuth's multiplier (2^32 divided by the golden ratio). */
static u32 chance(void)
{
    struct timeval t;
    if (fixed_chance)
        return fixed_chance;
    gettimeofday(&t, NULL);
    return (u32)((((u32)t.tv_sec * 100 + (u32)t.tv_usec / 10000) * 2654435769UL & 0xffffffffUL) >> 8);
}

static void go(Board *b, const char *line)
{
    SearchLimits lim;
    SearchResult res;
    char mv[6], pm[6];
    long t, remaining, inc, mtg;

    endless = strstr(line, "infinite") != 0;
    if ((own_book || skill) && !endless) {
        /* the weaker half plays without the book: good openings and then its own moves would be two players */
        u32 x = chance(), m = own_book && (!skill || skill > SKILLS / 2) ? book_move(b, x) : 0, moves[MAX_MOVES];
        const char *how = "book";
        if (!m && skill && gen_legal(b, moves))
            how = "skill", m = skill_move(b, skill, x);
        if (m) {
            move_to_uci(m, mv);
            printf("info string %s\nbestmove %s\n", how, mv);
            fflush(stdout);
            return;
        }
    }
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
    endless = !lim.max_depth && !lim.max_nodes && !lim.movetime_ms && !lim.hard_ms;
    search_look = look;
    asked = 0;
    think(b, &lim, &res);
    /* UCI: the move of an endless search is given only when it is asked for, however soon the search has come to its end. */
    while (endless && !asked && !search_stop_request && !input_rest())
        ;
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

int uci_loop(void)
{
    static Board b;
    static char line[INPUT_MAX];
    int i;

    signal(SIGUSR1, on_usr1);
    set_fen(&b, START_FEN);
    while (input_line(line, sizeof line)) {
        if (strcmp(line, "uci") == 0) {
#ifdef KARL_NET
            printf("id name %s\n", ENGINE);
#else
            printf("id name %s\n", SEARCH);
#endif
            printf("id author the CalcSim project\n");
            printf("option name Hash type spin default %d min 1 max 256\n", KARL_TT_MB);
#ifdef KARL_TT_KB
            printf("option name HashKB type spin default %d min 32 max 262144\n", KARL_TT_KB);
#else
            printf("option name HashKB type spin default %d min 32 max 262144\n", KARL_TT_MB * 1024);
#endif
#ifndef KARL_NET
            printf("option name LazyMargin type spin default %d min 1 max 1000\n", lazy_margin);
#endif
            printf("option name Profile type combo default %s var full var light var willi-I\n",
                   search_profile == KARL_PROFILE_FULL ? "full" : search_profile == KARL_PROFILE_LIGHT
                   ? "light" : "willi-I");
            printf("option name Skill type spin default 0 min 0 max %d\n", SKILLS);
#ifdef KARL_NET
            printf("option name RFPThreatFrom type spin default 1 min 1 max 7\n");
#endif
            printf("option name Chance type spin default 0 min 0 max 2147483647\n");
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
        } else if (strcmp(line, "key") == 0) {          /* our extension, for book/make.py */
            printf("key %08lx\n", (unsigned long)book_key(&b));
        } else if (strcmp(line, "quit") == 0) {
            break;
        }
        fflush(stdout);
    }
    return 0;
}
