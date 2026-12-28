/*
 * a500.c -- CalcSim Chess Amiga 500: Willi at the AmigaDOS CLI of an Amiga 500 (Kickstart 1.3,
 * 68000 at 7.09 MHz, 512 KB chip and 512 KB slow RAM), engine Willi V (version.h).
 *
 * The engine is the tree's own (c/), built for the 68000 with its 68000 routines (m68k/68000),
 * in the light profile that c/config.h gives a 68000 build: the Willi III tree, whose full
 * profile needs a continuation-history table of 1,179,648 bytes, more than the machine's whole
 * megabyte. Willi V is that profile with eight machine defaults of this program: the
 * quiescence search probes and stores the transposition table (QSearchTT), a stored search bound
 * takes the static evaluation's place in the pruning rules (TTEval), a piece en prise spares
 * only the moves that answer the threat (GradedThreats), far below alpha next to the horizon the
 * quiescence decides (Razoring), the evaluation weights are the second fit's (SecondFit), and a small
 * network takes the place of that evaluation wherever a piece other than kings and pawns stands (Net, c/net.c), with
 * pruning constants fitted to it (NetMargins, c/tune.h); with pawns against a king alone the value is halved (BarePawns).
 * They were measured at this machine's table and its nodes a move (CHANGELOG.md); the shared
 * light profile, the DS90's included, keeps them off. The same file builds for the A500 (amiga/build.py: -DWILLI_AMIGA, the AmigaOS layer
 * of amigaos.c), for tools/m68k-run's 68000 model and for a host, so that the game logic is
 * tested where tests are cheap and the program that runs on the A500 is the one tested.
 *
 *   willi bench D [HashKB=N]   the bench positions to depth D (tests/signatures.json):
 *                              "bench total dD nodes N signature S", then the searches' time
 *   willi benchnodes N [HashKB=N]  the same, each position stopped after N nodes ("nN")
 *   willi nps SECS [HashKB=N] [-b]
 *                              one search of the start position for SECS seconds: nodes, depth,
 *                              time, nodes a second; -b: with the display's bitplanes off
 *   willi mem                  where the program's hunks and stack are, the heap's bytes, the
 *                              free chip and other memory (each: in all/the largest block)
 *   willi play [-t SECS] [-d DEPTH] [-c white|black|none] [-H KB] [-p] [-b off|FILE]
 *                              a game at the console (default 15 s a move, the engine Black)
 *                              -p: the engine also thinks on the player's time (command ponder)
 *                              -b: without the opening book, or with another one (book.c)
 *   willi board [the same] [-r 200|256]
 *                              the same game on a drawn board (view.c, screen.c), by mouse, by
 *                              its menu (right button, Tab) or by the commands below, typed on the
 *                              bottom line; -r: rows of the picture (else the machine's, PAL or NTSC)
 *
 * In a game, one command a line:
 *   e2e4, e7e8q ...   the player's move (coordinates, the promotion piece as a letter); the
 *                     engine replies when it is its turn
 *   go                the engine takes the side to move and moves
 *   new               a new game, the engine Black; new white, new black: the player's colour;
 *                     new two: two players
 *   back              takes the player's last move back, and the engine's answer
 *   fen FEN           the position FEN, the engine the side not to move (unless it plays
 *                     neither side: then neither)
 *   engine C          the engine plays white, black or none (two players); it moves at once
 *                     if it is to move
 *   time S, depth D   seconds a move (depth 0), or a fixed depth
 *   book on|off       the opening book (book.c), on from the start where the disk has it. It is not asked in a game
 *                     from a position set up (fen) or after moves typed for the engine's side, until "book on"
 *   seed N            the book's choices follow from the number N alone (matches, tests)
 *   ponder on|off     the engine thinks on the player's time as well, or only on its own;
 *                     ponder alone: the move it expects now
 *   gambits W         off (as delivered), sometimes (one game in four) or often (three in four):
 *                     the engine opens with a gambit of front/gambits.txt where the game lets it
 *   sound S, music S  on or off; the sounds of the drawn board, the tune while its menu is open
 *   colours C, flip   midnight or walnut; the board turned
 *   average on|off    the seconds a move are an average (on, as delivered: clear moves save time, others may take up to 1.14
 *                     times S out of what was saved, 17.1 s at 15 s, and all together never more than S times the moves
 *                     searched), or the most for every move (off); without a word: says which
 *   position          the position as FEN
 *   board, quit
 *
 * The mailbox. A driver that reads the machine's RAM from outside (the project's amigaserve: dump,
 * peek, watch) and types at its keyboard can play this program without reading its screen: the
 * game's state is kept in one record whose first eight bytes are "WILLIMBX" (assembled at run
 * time, so that the string is nowhere else in the program) and whose seq changes last, after
 * everything else of a change has been written and printed:
 *
 *   0  magic "WILLIMBX"        20 ply (u16, plies played)    36 lines (u32, commands read)
 *   8  version (u16, 1)        22 score (s16, centipawns, the engine's view)
 *  10  seq (u16)               24 nodes (u32)                40 fen (88 bytes, NUL-terminated)
 *  12  state (u8): 0 start, 1 thinking, 2 the player's turn, 3 game over, 4 a result line of
 *      bench, nps or mem in fen, 5 the program has ended (the record stays where it was)
 *  13  engine (u8): 0 White, 1 Black, 2 neither      28 ms (u32, the search's time)
 *  14  move (6 bytes): the engine's last move, UCI    32 depth (u8)
 *      (a gambit's or the book's move, not searched: depth, score, nodes and ms are 0)
 *  33  result (u8): 0 none, 1 1-0, 2 0-1, 3 1/2-1/2   34 reason (u8): 1 mate, 2 stalemate,
 *      3 fifty moves, 4 threefold repetition, 5 insufficient material
 *  35  input (u8): the last command 0 done, 1 an illegal move, 2 not understood
 * 128  stamp (u32): the program's start, in 1/50 s since 1 Jan 1978 (dos DateStamp): a record
 *      left by an earlier run of the program is older
 * 132  "WEND"
 * 136  ponder (u8): 0 off, 1 on, 2 on and a search for the expected reply begun and not yet used
 * 137  faults (u8): searches whose move or board was not sound and that were made again (sound()); 0 in a program without a fault
 * 138  expected (6 bytes): that reply, UCI    144 hits, misses (u16 each): the replies expected or not
 * 148  stopped (u16): how long the last search that was given up took to stop, in ms
 * All numbers big-endian, as the 68000 stores them.
 *
 * Our own code, MIT licence.
 */
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include "board.h"
#include "movegen.h"
#include "perft.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#include "tt.h"
#include "view.h"
#include "menu.h"
#include "version.h"
#include "book.h"
#include "../front/front.h"
#ifdef WILLI_AMIGA
#include "amigaos.h"
#endif

int asm68k_layout_ok(void);

const char release_name[RELEASE_ROOM] = RELEASE, engine_name[ENGINE_ROOM] = ENGINE;

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
#define MAX_GAME (MAX_HIST - MAX_PLY - 8)  /* plies a game may have: the search's history must fit */

/* The bench positions and signature of uci/main.c (and tests/m68k/identity.c), so that the
 * numbers of tests/signatures.json judge this program too. */
static const char *const bench_fens[] = {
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

/* One board, as every program of the tree has one (the 512 KB machines). */
static Board board;

/* ---- time ---- */

static struct timeval t0;

static long now_ms(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (t.tv_sec - t0.tv_sec) * 1000L + (t.tv_usec - t0.tv_usec) / 1000L;
}

/* nodes a second from nodes and milliseconds, in integers (no floating point on the 68000) */
static unsigned long per_second(unsigned long nodes, long ms)
{
    if (ms <= 0)
        return 0;
    return nodes / (unsigned long)ms * 1000ul + nodes % (unsigned long)ms * 1000ul / (unsigned long)ms;
}

/* "HashKB=N" among the arguments: the table's size for bench and nps */
static void table_from_args(int argc, char **argv, int from)
{
    int i;
    for (i = from; i < argc; i++)
        if (strncmp(argv[i], "HashKB=", 7) == 0 && atol(argv[i] + 7) >= 32)
            tt_init_kb(atol(argv[i] + 7));
}

/* ---- the mailbox ---- */

#define ST_START 0
#define ST_THINKING 1
#define ST_PLAYER 2
#define ST_OVER 3
#define ST_REPORT 4                   /* bench, nps, mem: the result line is in fen */
#define ST_EXITED 5                   /* the program has ended; the memory is the system's again */

typedef struct {
    char magic[8];
    unsigned short version, seq;
    unsigned char state, engine;
    char move[6];
    unsigned short ply;
    short score;
    unsigned long nodes, ms;
    unsigned char depth, result, reason, input;
    unsigned long lines;
    char fen[88];
    unsigned long stamp;
    char end[4];
    unsigned char ponder, faults;
    char expected[6];
    unsigned short hits, misses, stopped;
} Mailbox;

static Mailbox mb;

static void mb_init(void)
{
    static const char tag[] = "XBMILLIW";  /* the magic backwards */
    int i;
    memset(&mb, 0, sizeof mb);
    for (i = 0; i < 8; i++)
        mb.magic[i] = tag[7 - i];
    mb.version = 1;
#ifdef WILLI_AMIGA
    mb.stamp = amiga_start_ticks();
#endif
    memcpy(mb.end, "WEND", 4);
}

/* A result line of bench, nps or mem: printed, and kept in the mailbox (state 4, the line in
 * fen) for a driver that does not read the screen. */
static void report(const char *line)
{
    size_t n = strlen(line);
    printf("%s\n", line);
    if (n > sizeof mb.fen - 1)
        n = sizeof mb.fen - 1;
    memset(mb.fen, 0, sizeof mb.fen);
    memcpy(mb.fen, line, n);
    mb.state = ST_REPORT;
    mb.lines++;
    mb.seq++;
}

/* ---- bench, nps, mem ---- */

/* The bench positions to depth D, or (depth 0) each until it has spent max_nodes nodes: as uci/main.c's
 * bench and benchnodes, whose signatures (tests/signatures.json) the program must reproduce. */
static int cmd_bench(int depth, u64 max_nodes)
{
    char line[120], tag[24];
    SearchLimits lim;
    SearchResult res;
    u64 total = 0;
    u32 sig = 0;
    long ms = 0, t;
    char num[24];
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
        set_fen(&board, bench_fens[i]);
        search_clear();
        t = now_ms();
        think(&board, &lim, &res);
        ms += now_ms() - t;
        total += res.nodes;
        sig = sig * 31u + (u32)res.nodes;
        sig = sig * 31u + res.best;
        sig = sig * 31u + (u32)res.score;
    }
    u64_to_str(total, num);
    sprintf(line, "bench total %s nodes %s signature %08lx", tag, num, (unsigned long)sig);
    sprintf(line + strlen(line), " search %ld ms %lu nodes/s", ms, per_second((unsigned long)total, ms));
    report(line);
    return 0;
}

#ifdef WILLI_AMIGA
/* The display's bitplane DMA off and on (DMACON, $DFF096: bit 8 BPLEN, bit 15 SET/CLR; Amiga
 * Hardware Reference Manual, 3rd ed., ch. 7): the screen goes blank and the 68000 meets no
 * bitplane fetches on the chip bus, which tells what the display costs a search. */
static void bitplanes(int on)
{
    *(volatile unsigned short *)0xdff096 = (unsigned short)(on ? 0x8100 : 0x0100);
}
#else
static void bitplanes(int on) { (void)on; }
#endif

static int cmd_nps(long seconds, int blank)
{
    char line[160];
    SearchLimits lim;
    SearchResult res;
    char mv[6], num[24];
    long t;

    memset(&lim, 0, sizeof lim);
    lim.movetime_ms = seconds * 1000L;
    lim.quiet = 1;
    set_fen(&board, START_FEN);
    search_clear();
    if (blank)
        bitplanes(0);
    t = now_ms();
    think(&board, &lim, &res);
    t = now_ms() - t;
    if (blank)
        bitplanes(1);
    move_to_uci(res.best, mv);
    u64_to_str(res.nodes, num);
    sprintf(line, "nps %ld s%s: nodes %s depth %d best %s time %ld ms %lu nodes/s", seconds,
            blank ? " blank" : "", num, res.depth, mv, t, per_second((unsigned long)res.nodes, t));
    report(line);
    return 0;
}

static int cmd_mem(void)
{
    char line[160];
#ifdef WILLI_AMIGA
    extern char willi_code_start[], willi_bss_start[], willi_bss_end[];
    /* code, BSS, stack: addresses; heap: bytes; chip and other: free in all/the largest block
     * (at most 87 characters, the mailbox's line) */
    sprintf(line, "mem c %lx b %lx-%lx s %lx h %lu chip %lu/%lu oth %lu/%lu",
            (unsigned long)willi_code_start, (unsigned long)willi_bss_start,
            (unsigned long)willi_bss_end, amiga_stack_base(), amiga_heap_bytes,
            amiga_availmem(MEMF_CHIP), amiga_availmem(MEMF_CHIP | MEMF_LARGEST),
            amiga_availmem(MEMF_FAST), amiga_availmem(MEMF_FAST | MEMF_LARGEST));
#else
    sprintf(line, "mem board %08lx", (unsigned long)&board);
#endif
    report(line);
    return 0;
}

/* ---- the game ---- */


#define COLUMNS 60                     /* a line of the AmigaDOS window at the start holds 61 */

static int engine_side = BLACK;        /* WHITE, BLACK, or 2: neither */
static long move_ms = 15000;
/* The level is a limit on every move, from the player's Return or click to the answer in the mailbox, the drawing
 * between them included. The search looks at the clock every WILLI_POLL nodes, on the 68000 up to 0.14 s apart,
 * and the clock has steps of 0.02 s: so much and the entry of the answer are kept back. */
#define ANSWER_MS 240
/* With the average on, the time bank counts what a move leaves of its level, and nearly all of the reserve was left. From AVERAGE_FROM on so
 * much is kept back; T_TBX (c/tune.h) leaves room for it: no move, with its drawing, passes 1.14 times the level. */
#define AVERAGE_MS 100
#define AVERAGE_FROM 15000
static long asked;                     /* when the command came that the engine answers */

static int fixed_depth = 0;
static int average_time = 1;            /* "average on": the time bank (c/search.c) in the game's searches */
static int over = 0;
static int book_on = 1;                /* the opening book, where one was read (book.c) */
static int from_start;                 /* the game began at the start position, and no one has made a move for the engine; else the
                                        * book is not asked, unless the player says "book on" */

/* What the drawn board shows besides the position. */
static int drawn = 0;                  /* "willi board": the board is drawn (view.c), not printed */
static int drawn_rows = 0;             /* -r: the picture's rows; 0: the machine's own */
static char note[100];                 /* an answer to a command, on the bottom line until the next key or click */
#define KEPT 64                        /* a power of two; the list shows the last 16 pairs of these */
static char written[KEPT][8];          /* the moves in algebraic notation; move n of the game stands at n % KEPT */
static unsigned char named[KEPT];      /* the opening's name after each of them (front_find(), the last one found) */
static int moves_made;
static int black_began;                /* the position set up had Black to move */
static long used_ms[2], turn_began;    /* White's and Black's thinking time; since when the player has the move */
static long running_ms;                /* of the player's present turn, as the clock on the screen has it */
static int scored;                     /* the engine's last move: 0 none yet, 1 searched, 2 not searched */
static long white_score;               /* its score as White sees it */
static int by_hand;                    /* the move being played was clicked, so it glides; a typed one is there at once */
static int glide_from = -1, glide_to, sound_due;
static int turned_board, walnut;
static int sound_on = 1, music_on;
static unsigned char began[16];         /* the men each side had when the game began, by piece */
static int gambit_level;               /* 0 off, 1 sometimes, 2 often, 3 always (tests) */
static int gambit_wanted;              /* drawn at the start of each game */

/* An answer of one line: printed, or on the drawn board's bottom line. */
static void say(const char *text)
{
    if (drawn) {
        size_t n = strlen(text);
        if (n > sizeof note - 1)
            n = sizeof note - 1;
        memcpy(note, text, n);
        note[n] = 0;
    } else
        printf("%s\n", text);
}

/* A number that no player can foresee, for the choice among gambits: the engine never sees it. */
static u32 chance(void)
{
    static u32 state = 2463534242u;     /* xorshift32 (Marsaglia, J. Stat. Software 8/14, 2003) */
    int i;
#ifdef WILLI_AMIGA
    state ^= *(volatile unsigned short *)0xdff006;      /* VHPOSR: the beam's place on the screen */
#endif
    state ^= (u32)now_ms() << 8;
    if (!state)
        state = 1;
    for (i = 0; i < 4; i++) {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
    }
    return state >> 16;
}

static void want_gambit(void)
{
    gambit_wanted = (int)(chance() & 3) < (gambit_level == 1 ? 1 : gambit_level == 2 ? 3 : gambit_level == 3 ? 4 : 0);
}

static void play_move(u32 m, long ms)
{
    int found, flags = M_FLAGS(m), k = moves_made % KEPT, check;
    front_san(&board, m, written[k]);
    if (by_hand) {
        glide_from = 8 * RANK_OF(M_FROM(m)) + FILE_OF(M_FROM(m));
        glide_to = 8 * RANK_OF(M_TO(m)) + FILE_OF(M_TO(m));
    }
    check = written[k][strlen(written[k]) - 1];
    sound_due = check == '#' ? SOUND_MATE : check == '+' ? SOUND_CHECK : M_PROMO(m) ? SOUND_PROMOTE
              : flags & F_CASTLE ? SOUND_CASTLE : flags & (F_CAPTURE | F_EP) ? SOUND_CAPTURE : SOUND_MOVE;
    used_ms[board.side] += ms;
    make_move(&board, m);
    found = front_find(&board);
    named[k] = (unsigned char)(found ? found : moves_made ? named[(moves_made - 1) % KEPT] : 0);
    moves_made++;
    turn_began = now_ms();
    running_ms = 0;
}

/* The player's last move taken back, with the engine's answer to it; 0: there is none. */
static int take_back(void)
{
    int n = 0;
    while (moves_made && (!n || board.side == engine_side)) {
        unmake_move(&board);
        moves_made--;
        n++;
    }
    if (n) {
        over = 0;
        mb.result = mb.reason = 0;
        memset(mb.move, 0, sizeof mb.move);
        turn_began = now_ms();
        running_ms = 0;
    }
    return n;
}

/* What the engine has left of its time for this move; never 0, which think() takes for no limit. */
static long time_left(void)
{
    long left = asked + move_ms - (average_time && move_ms >= AVERAGE_FROM ? AVERAGE_MS : ANSWER_MS) - now_ms();
    return left > 100 ? left : 100;
}

static void mb_publish(int state)
{
    char fen[100];
    get_fen(&board, fen);
    memset(mb.fen, 0, sizeof mb.fen);
    memcpy(mb.fen, fen, strlen(fen) < sizeof mb.fen ? strlen(fen) : sizeof mb.fen - 1);
    mb.ply = (unsigned short)board.ply;
    mb.engine = (unsigned char)engine_side;
    mb.state = (unsigned char)state;    /* with the position there, for a reader that looks at the state alone */
    mb.seq++;                           /* last: a reader that sees it sees the rest */
}


/* Threefold repetition (FIDE 9.2.3): the position now and two more since the last
 * irreversible move, counted as uci.c's "state" counts them: an en-passant square belongs to a
 * position's key only where a capture there is possible (the engine's own key carries it after
 * every double step). Within the window no pawn moves, so the pawns on the board now tell. */
static void fide_key(const Board *b, u32 klo, u32 khi, int ep, int side, u32 *lo, u32 *hi)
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

static int repetitions(const Board *b)
{
    int i, n = 1, stop = b->ply - b->fifty;
    u32 lo, hi, klo, khi;
    if (stop < 0)
        stop = 0;
    fide_key(b, b->key_lo, b->key_hi, b->ep, b->side, &lo, &hi);
    for (i = b->ply - 2; i >= stop; i -= 2) {
        fide_key(b, b->hist[i].key_lo, b->hist[i].key_hi, b->hist[i].ep, b->side, &klo, &khi);
        if (klo == lo && khi == hi)
            n++;
    }
    return n;
}

/* 0, or the reason the game is over (mb.reason), with mb.result set */
static int game_over(Board *b)
{
    u32 moves[MAX_MOVES];
    int n = gen_legal(b, moves);
    if (n == 0) {
        if (in_check(b)) {
            mb.result = b->side == WHITE ? 2 : 1;
            return 1;
        }
        mb.result = 3;
        return 2;
    }
    mb.result = 3;
    if (b->fifty >= 100)
        return 3;
    if (repetitions(b) >= 3)
        return 4;
    if (insufficient_material(b))
        return 5;
    mb.result = 0;
    return 0;
}

static const char *const reason_text[] = {
    "", "checkmate", "stalemate", "fifty moves", "threefold repetition", "insufficient material"
};
static const char *const result_text[] = { "", "1-0", "0-1", "1/2-1/2" };

/*
 * The board as one block of text, written by one dos Write(). The console takes each Write()
 * as a packet to its handler task and back: on the A500 at 7 MHz the board's 84 printf() calls,
 * one a square, took about 1.2 s (the driver's machine time per move at 2 s a move was 3.3 s
 * against 2.05 s of search, 20 Dec 2026), and that time is the program's own in a timed game.
 *
 * Black's pieces stand in inverse video (the console's SGR sequences ESC[7m and ESC[0m) as well as in
 * small letters: in the font of KickSlopStart, the free Kickstart, a small p is hardly to be told from
 * a capital P. The blank before the letter is marked with it, for the letters touch the left edge of
 * their cells and would run into the window's colour there. The text holds 250 characters, and 8 more
 * for each marked piece.
 */
static void show_board(void)
{
    char text[24 * 11 + 64 * 8], *o = text;
    int r, f;
    if (drawn)                          /* show_view() draws what has changed */
        return;
    o += sprintf(o, "\n   +-----------------+\n");
    for (r = 7; r >= 0; r--) {
        *o++ = ' ';
        *o++ = (char)('1' + r);
        *o++ = ' ';
        *o++ = '|';
        for (f = 0; f < 8; f++) {
            int p = SQUARES(&board)[SQ(f, r)];
            char c = (char)(p == EMPTY ? ((r + f) & 1 ? ' ' : '.') : " PNBRQK"[KIND(p)]);
            if (p != EMPTY && COLOUR(p) == BLACK)
                o += sprintf(o, "\33[7m %c\33[0m", c - 'A' + 'a');
            else {
                *o++ = ' ';
                *o++ = c;
            }
        }
        o += sprintf(o, " |\n");
    }
    sprintf(o, "   +-----------------+\n     a b c d e f g h\n");
    fputs(text, stdout);
}

static void prompt(void)
{
    if (drawn)
        return;
    if (over)
        printf("Game over: %s, %s.\n'new' starts a new game.\n", result_text[mb.result],
               reason_text[mb.reason]);
    else
        printf("%s to move. Your move: ", board.side == WHITE ? "White" : "Black");
    fflush(stdout);
}

/* After a move: the end of the game, if it has come. */
static void after_move(void)
{
    int r = game_over(&board);
    if (r) {
        over = 1;
        mb.reason = (unsigned char)r;
    }
}

/* ---- thinking on the player's time ---- */

/*
 * While the player thinks, the engine searches the position after the reply that it expects to its last
 * move. If that move is played (a hit), the search goes on as the search for the engine's move, with all it has
 * found, and gets the engine's own time from then on; it answers at once where it has already
 * ended (a mate, a fixed depth). At any other move it stops within WILLI_POLL nodes, about a tenth of a
 * second on the A500, and the engine thinks as it does with the option off.
 *
 * On the Amiga the search runs in a task of its own below the program's priority (amigaos.c,
 * amiga_child_start). The program waits for keys and clicks as before, and exec gives it the processor
 * the moment one comes: no look at the player's input stands in the search, and none is delayed by it.
 * On a host and on the 68000 model, which have no tasks, the search runs at once, for the time of one
 * move: the rules of the game are the same, and the tests there reach them.
 *
 * The two sides share no state that changes: the search has its own board, and what the program does
 * meanwhile (legality, the end of a game, the drawing) keeps its state in its own board and on the stack.
 * Everything that needs the engine or clears its tables stops the search first.
 *
 * Memory: none is taken. The search's board stands in the last undo records of the game's own board, which
 * a game reaches after some 750 plies (from there on the engine thinks on its own time only), and its stack
 * is the part of the program's stack that the engine uses otherwise (amigaos.c).
 */
static int ponder_on = 0;
static int pondering;                  /* a search was begun and is neither used nor given up */
static u32 reply;                      /* the engine's last search's reply to its move, or 0: not known */
static u32 expected;                   /* the player's move that the search takes for granted */
static SearchLimits ponder_limits;
static SearchResult ponder_result;

/* The search's board: the position, the records since the last irreversible move (the repetitions), and room
 * for the search's path. */
#define PONDER_RECORDS (100 + MAX_PLY + 8)
#define PONDER_BYTES (offsetof(Board, hist) + PONDER_RECORDS * sizeof(Undo))
#define PONDER_FIRST (MAX_HIST - (int)((PONDER_BYTES + sizeof(Undo) - 1) / sizeof(Undo)))
typedef char ponder_board_fits[PONDER_FIRST > 200 ? 1 : -1];

/* Its first byte; only the functions of the engine see it as a Board, which is longer than what is there. */
static char *ponder_board(void)
{
    return (char *)&board.hist[PONDER_FIRST];
}

static void ponder_search(void)
{
    think((Board *)(void *)ponder_board(), &ponder_limits, &ponder_result);
}

static void ponder_publish(void)
{
    mb.ponder = (unsigned char)(ponder_on + pondering);
    memset(mb.expected, 0, sizeof mb.expected);
    if (pondering)
        move_to_uci(expected, mb.expected);
}

static int legal_here(u32 m)
{
    u32 moves[MAX_MOVES];
    int i, n = gen_legal(&board, moves);
    for (i = 0; i < n; i++)
        if (moves[i] == m)
            return 1;
    return 0;
}

/* The reply to expect in the position on the board: the last search's, or the table's move; 0: none. */
static u32 expected_reply(void)
{
    TTHit hit;
    u32 m = reply;
    if (!m && tt_probe(&board, 0, &hit))
        m = hit.move;
    return m && legal_here(m) ? m : 0;
}

/*
 * No move of the engine's is played unseen. A search is to leave the board as it found it and to answer with a legal move; on
 * 26 Dec 2026 one of the 68000's routines did neither, once in some sixty moves of an end game. So the position is kept while
 * a search runs, where the search on the player's time has its board otherwise, and if the men have changed or the move is not
 * legal, the position comes back, the tables are cleared and the search is made again. mb.faults counts it: the tests of whole
 * games ask for 0.
 */
static int position_kept;

static void keep_position(void)
{
    position_kept = board.ply + MAX_PLY + 8 <= PONDER_FIRST;    /* else the game's records and the path need the room */
    if (position_kept)
        memcpy(ponder_board(), &board, offsetof(Board, hist));
}

static int sound(const SearchResult *res)
{
#ifdef WILLI_TEST_FAULT             /* tests only: every so many searches go wrong */
    static int asked_for;
    if (++asked_for % WILLI_TEST_FAULT == 0)
        SQUARES(&board)[board.king[board.side]] = MAKE_PIECE(WHITE, PAWN);
#endif
    if (position_kept && memcmp(ponder_board(), &board, sizeof board.squares) != 0)
        memcpy(&board, ponder_board(), offsetof(Board, hist));
    else if (!res->best || legal_here(res->best))
        return 1;
    if (mb.faults < 255)
        mb.faults++;
    if (!drawn)
        printf("A search went wrong and is made again.\n");
    search_clear();
    return 0;
}

/* The search given up; it ends within WILLI_POLL nodes, beside what the program does next. */
static void ponder_drop(void)
{
    if (pondering)
        search_stop_request = 1;
    pondering = 0;
    ponder_publish();
}

/* The same, and it has ended: the engine, its tables and its stack are free. */
static void ponder_stop(void)
{
#ifdef WILLI_AMIGA
    if (amiga_child_runs()) {
        long t = now_ms();
        do {
            search_stop_request = 1;    /* in every turn: think() clears it when it begins */
            amiga_wait(1);
        } while (amiga_child_runs());
        mb.stopped = (unsigned short)(now_ms() - t);
    }
#endif
    ponder_drop();
}

static void ponder_start(void)
{
    char *b = ponder_board();
    int n = board.fifty < board.ply ? board.fifty : board.ply;
    if (ponder_on && !pondering && !over && moves_made && engine_side == (board.side ^ 1) && n <= 100
        && board.ply + 4 <= PONDER_FIRST && (expected = expected_reply()) != 0) {
        ponder_stop();                  /* one that was dropped may still be on its way out */
        memcpy(b, &board, offsetof(Board, hist));
        memcpy(b + offsetof(Board, hist), &board.hist[board.ply - n], (size_t)n * sizeof(Undo));
        memcpy(b + offsetof(Board, ply), &n, sizeof n);     /* set_ply(), on a board that is shorter than its type */
#if WILLI_LATE_SUMS
        n = PLY_UNDO_AT(n);
        memcpy(b + offsetof(Board, count), &n, sizeof n);
#endif
        make_move((Board *)(void *)b, expected);
        memset(&ponder_result, 0, sizeof ponder_result);
        memset(&ponder_limits, 0, sizeof ponder_limits);
        ponder_limits.quiet = 1;
        ponder_limits.max_depth = fixed_depth;
#ifdef WILLI_AMIGA
        amiga_child_start(ponder_search);
#else
        if (!fixed_depth)
            ponder_limits.movetime_ms = move_ms;
        ponder_search();
#endif
        pondering = 1;
    }
    ponder_publish();
}

/* A hit: the search goes on for the time of a move, and its result is the engine's. */
static void ponder_finish(SearchResult *res)
{
#ifdef WILLI_AMIGA
    while (amiga_child_runs()) {
        long left = asked + move_ms - ANSWER_MS - now_ms();
        if (!fixed_depth && left <= 0)
            search_stop_request = 1;
        /* a tenth of a second at most, for a search that ends by itself; the last wait ends in time */
        amiga_wait(left >= 100 || fixed_depth ? 5 : left >= 40 ? left / 20 : 1);
    }
#endif
    *res = ponder_result;
    pondering = 0;
    ponder_publish();
}

static void show_view(const char *typed, int selected, int promoting);

/* The engine's move m is made and entered in the mailbox; its figures are the caller's. */
static void engine_plays(u32 m, char *mv, long ms)
{
    move_to_uci(m, mv);
    by_hand = drawn;                    /* it glides, after the mailbox has it */
    play_move(m, ms);
    by_hand = 0;
    memset(mb.move, 0, sizeof mb.move);
    memcpy(mb.move, mv, strlen(mv));
    mb.ms = (unsigned long)ms;
}

/* hit: the player's move was the expected one, and the search for its answer has begun already */
static void engine_move(int hit)
{
    SearchLimits lim;
    SearchResult res;
    const char *source = "gambit";
    char mv[6], num[24], line[100];
    long t;
    u32 m;
    int tries;

    mb_publish(ST_THINKING);
    m = gambit_wanted ? front_gambit_move(&board, chance()) : 0;
    if (!m && book_on && from_start) {
        m = book_move(&board);
        source = "book";
    }
    if (m) {
        if (drawn)
            show_view("", NO_SQ, 0);    /* the player's move first */
        ponder_stop();
        engine_plays(m, mv, 0);
        mb.score = 0;
        mb.nodes = 0;
        mb.depth = 0;
        scored = 2;
        show_board();
        if (!drawn)
            printf("Willi plays %s (%s)\n", mv, source);
        after_move();
        return;
    }
    memset(&lim, 0, sizeof lim);
    lim.quiet = 1;
    if (fixed_depth > 0)
        lim.max_depth = fixed_depth;
    if (drawn) {
        say(text(TXT_THINKING));
        show_view("", NO_SQ, 0);
        note[0] = 0;
    }
    if (!hit)
        ponder_stop();
    if (fixed_depth <= 0)
        lim.movetime_ms = time_left();
    position_kept = 0;                  /* a hit's search had a board of its own, and only its move is asked */
    if (hit)
        ponder_finish(&res);            /* at most the seconds a move; what is saved for hard moves stays */
    else {
        keep_position();
        search_options.time_bank = average_time;    /* only here: the bench and nps commands have fixed limits */
        think(&board, &lim, &res);
        search_options.time_bank = 0;
    }
    for (tries = 0; tries < 3 && !sound(&res); tries++) {
        if (fixed_depth <= 0)
            lim.movetime_ms = move_ms / 8 + 100;
        keep_position();
        think(&board, &lim, &res);
    }
    if (tries == 3 && !sound(&res)) {   /* not seen yet: any legal move is better than none */
        u32 moves[MAX_MOVES];
        res.best = gen_legal(&board, moves) ? moves[0] : 0;
        res.ponder = 0;
    }
    t = now_ms() - asked;
    if (drawn)
        view_forget_clicks();
    if (!res.best) {                    /* not reached: game_over() saw no legal move first */
        over = 1;
        return;
    }
    engine_plays(res.best, mv, t);
    reply = res.ponder;
    mb.score = (short)res.score;
    mb.nodes = (unsigned long)res.nodes;
    white_score = engine_side == WHITE ? res.score : -(long)res.score;
    scored = 1;
    mb.depth = (unsigned char)res.depth;
    u64_to_str(res.nodes, num);
    show_board();
    sprintf(line, "Willi plays %s (depth %d, score %d, %s nodes, %ld.%02ld s)", mv, res.depth, res.score,
            num, t / 1000, t % 1000 / 10);
    if (strlen(line) > COLUMNS)
        *(strchr(line, '(') - 1) = '\n';  /* the figures on a line of their own */
    if (!drawn)
        printf("%s\n", line);
    after_move();
    mb.ms = (unsigned long)(now_ms() - asked);  /* only the mailbox's state is still to be entered */
}

static void new_game(const char *fen, int engine)
{
    char before[100], answer[180];
    int i;
    ponder_stop();
    reply = 0;
    get_fen(&board, before);
    if (set_fen(&board, fen) != 0) {
        /* a FEN that set_fen() refuses leaves the board undefined: the position before it
         * comes back (without its history, which only the repetition count misses) */
        set_fen(&board, before);
        mb.input = 2;
        sprintf(answer, "not a position: %.150s", fen);
        say(answer);
        return;
    }
    for (i = 0; i < 16; i++)
        began[i] = (unsigned char)board.count[i];
    search_clear();
    engine_side = engine;
    from_start = 1;
    over = 0;
    moves_made = 0;
    black_began = board.side == BLACK;
    used_ms[WHITE] = used_ms[BLACK] = 0;
    turn_began = now_ms();
    running_ms = 0;
    scored = 0;
    glide_from = -1;
    sound_due = 0;
    want_gambit();
    mb.result = mb.reason = 0;
    memset(mb.move, 0, sizeof mb.move);
    after_move();
    show_board();
}

/* One command from the player; the engine's reply when it is due. */
static int command(char *line)
{
    char answer[200];
    size_t n = strlen(line);
    u32 m;
    asked = now_ms();
    while (n && (line[n - 1] == '\n' || line[n - 1] == '\r' || line[n - 1] == ' '))
        line[--n] = 0;
    while (*line == ' ')
        line++;
    mb.lines++;
    mb.input = 0;
    if (strcmp(line, "quit") == 0)
        return 1;
    if (*line == 0 || strcmp(line, "board") == 0) {
        if (drawn)
            view_redraw();
        show_board();
    } else if (strcmp(line, "position") == 0) {
        char fen[100];
        get_fen(&board, fen);
        printf("position %s\n", fen);
        if (drawn)                      /* longer than the bottom line */
            say("Printed in the window behind.");
    } else if (strcmp(line, "new") == 0 || strcmp(line, "new white") == 0) {
        new_game(START_FEN, BLACK);
    } else if (strcmp(line, "new two") == 0) {
        new_game(START_FEN, 2);
    } else if (strcmp(line, "new black") == 0) {
        new_game(START_FEN, WHITE);
        engine_move(0);
    } else if (strcmp(line, "back") == 0) {
        ponder_drop();                  /* the moves are taken back on the game's board, which the search does not read */
        reply = 0;
        if (take_back())
            show_board();
        else
            say(text(TXT_NOTHING_TO_TAKE_BACK));
    } else if (strncmp(line, "gambits ", 8) == 0) {
        const char *w = line + 8;
        gambit_level = strcmp(w, "sometimes") == 0 ? 1 : strcmp(w, "often") == 0 ? 2 : strcmp(w, "always") == 0 ? 3 : 0;
        want_gambit();
    } else if (strcmp(line, "sound on") == 0 || strcmp(line, "sound off") == 0) {
        sound_on = line[7] == 'n';
    } else if (strcmp(line, "music on") == 0 || strcmp(line, "music off") == 0) {
        music_on = line[7] == 'n';
    } else if (strcmp(line, "flip") == 0) {
        turned_board ^= 1;
    } else if (strcmp(line, "colours midnight") == 0 || strcmp(line, "colours walnut") == 0) {
        walnut = line[8] == 'w';
        if (drawn)
            view_colours(walnut);
    } else if (strncmp(line, "fen ", 4) == 0) {
        /* the engine takes the side not to move: the FEN's second field */
        const char *f = strchr(line + 4, ' ');
        int side = f && f[1] == 'b' ? BLACK : WHITE;
        new_game(line + 4, engine_side == 2 ? 2 : side ^ 1);
        from_start = 0;
    } else if (strncmp(line, "engine ", 7) == 0) {
        ponder_stop();
        engine_side = strcmp(line + 7, "white") == 0 ? WHITE : strcmp(line + 7, "black") == 0 ? BLACK : 2;
        if (!over && board.side == engine_side)
            engine_move(0);
    } else if (strncmp(line, "time ", 5) == 0 && atol(line + 5) > 0) {
        if (fixed_depth)
            ponder_stop();              /* its depth is limited; begun again below */
        move_ms = atol(line + 5) * 1000L;
        fixed_depth = 0;
    } else if (strcmp(line, "average on") == 0 || strcmp(line, "average off") == 0 || strcmp(line, "average") == 0) {
        if (n > 7)
            average_time = line[9] == 'n';
        say(average_time ? "Time a move: on average, at most 1.14 times it for one move." : "Time a move: at most.");
    } else if (strncmp(line, "depth ", 6) == 0 && atoi(line + 6) > 0) {
        ponder_stop();
        fixed_depth = atoi(line + 6);
    } else if (strcmp(line, "ponder on") == 0 || strcmp(line, "ponder off") == 0) {
        ponder_on = line[8] == 'n';
        if (!ponder_on)
            ponder_drop();
        say(ponder_on ? "Willi now thinks on your time as well." : "Willi thinks on its own time only.");
    } else if (strcmp(line, "ponder") == 0) {
        if (pondering)
            sprintf(answer, "Willi expects %s (%u of %u right).", mb.expected, mb.hits, mb.hits + mb.misses);
        say(pondering ? answer : "Willi expects no move.");
    } else if (strcmp(line, "book on") == 0 || strcmp(line, "book off") == 0) {
        book_on = from_start = line[6] == 'n';
        if (book_on && !book_moves())
            say("No opening book on this disk: Willi plays without.");        /* the start's words (front/text.h): the linker keeps them once */
        else
            say(book_on ? "The opening book is on." : "The opening book is off.");
    } else if (strncmp(line, "seed ", 5) == 0) {
        book_seed((u32)atol(line + 5));
    } else if (strcmp(line, "go") == 0) {
        if (!over) {
            engine_side = board.side;
            engine_move(0);
        }
    } else {
        char lower[8];
        size_t i;
        for (i = 0; i < n && i < sizeof lower - 1; i++)
            lower[i] = (char)(line[i] >= 'A' && line[i] <= 'Z' ? line[i] - 'A' + 'a' : line[i]);
        lower[i] = 0;
        m = (n >= 4 && n <= 5 && !over) ? parse_uci_move(&board, lower) : 0;
        if (!m || board.ply >= MAX_GAME) {
            mb.input = (unsigned char)(n >= 4 && n <= 5 ? 1 : 2);
            sprintf(answer, "%.160s: %s", line, mb.input == 1 ? "not a legal move here" : "not understood");
            say(answer);
        } else {
            int hit = pondering && m == expected;
            if (pondering) {
                mb.hits += hit;
                mb.misses += !hit;
                if (!hit)
                    ponder_drop();      /* it ends while the move is drawn */
            }
            reply = 0;
            if (board.side == engine_side || engine_side == 2)
                from_start = 0;
            play_move(m, now_ms() - turn_began);
            after_move();
            if (!over && board.side == engine_side)
                engine_move(hit);
            else {
                ponder_stop();
                show_board();
            }
        }
    }
    mb_publish(over ? ST_OVER : ST_PLAYER);
    prompt();
    ponder_start();
    return 0;
}

/* ---- the drawn board ---- */

/* Minutes and seconds, "2:15", and from the first hour on "1:02:15"; the hours stop at 9. */
static void time_text(char *out, long ms)
{
    static const char form[] = "0:00:00";
    static const unsigned short unit[] = { 3600, 0, 600, 60, 0, 10, 1 };
    unsigned short s;                   /* 16 bits, which the 68000 divides itself */
    int i;
    if (ms > 35999999)
        ms = 35999999;
    s = (unsigned short)(ms > 0 ? ms / 1000 : 0);
    strcpy(out, form);
    for (i = 0; form[i]; i++)
        if (unit[i]) {
            out[i] = (char)('0' + s / unit[i]);
            s = (unsigned short)(s % unit[i]);
        }
    while (out[4] && (out[0] == '0' || out[0] == ':'))
        memmove(out, out + 1, strlen(out));
}

/* The last pairs of moves, the newest on the lowest row. */
static void move_list(View *v)
{
    int pairs = (moves_made + black_began + 1) / 2, first = pairs > VIEW_ROWS ? pairs - VIEW_ROWS : 0, i;
    v->rows = pairs - first;
    memset(v->move, 0, sizeof v->move);
    for (i = 0; i < v->rows; i++) {
        int n = 2 * (first + i) - black_began;
        unsigned short number = (unsigned short)((first + i + 1) % 1000);
        char *o = v->move[i].number;
        if (number > 99)                /* not sprintf(): 16 of them are felt on the clock */
            *o++ = (char)('0' + number / 100);
        if (number > 9)
            *o++ = (char)('0' + number / 10 % 10);
        *o = (char)('0' + number % 10);
        strcpy(v->move[i].white, n < 0 ? "..." : written[n % KEPT]);
        if (n + 1 < moves_made)
            strcpy(v->move[i].black, written[(n + 1) % KEPT]);
    }
}

/* The engine's score as White sees it, and its part of the bar. */
static void score_text(View *v)
{
    long s = white_score, size = s < 0 ? -s : s;
    v->balance = -1;
    v->value[0] = v->depth[0] = 0;
    if (scored == 2)
        strcpy(v->depth, text(TXT_FROM_BOOK));
    if (scored != 1)
        return;
    v->balance = (int)(36 + 36 * s / (size + 150));
    if (size >= MATE_BOUND)
        sprintf(v->value, "%c#%ld", s < 0 ? '-' : '+', (MATE - size + 1) / 2);
    else
        sprintf(v->value, "%c%ld.%02ld", s < 0 ? '-' : '+', size / 100 % 100, size % 100);
    sprintf(v->depth, text(TXT_DEPTH), mb.depth);
}

static void bottom_line(View *v, const char *typed)
{
    char line[220];
    const char *from = line;
    size_t n;
    v->idle = 0;
    if (note[0])
        strcpy(line, note);
    else if (over && !typed[0])
        sprintf(line, "%s, %s.", result_text[mb.result], reason_text[mb.reason]);
    else if (strlen(typed) > 5)
        sprintf(line, "%s_", typed);
    else {
        sprintf(line, text(engine_side != 2 && board.side != engine_side ? TXT_YOUR_MOVE : board.side == WHITE ? TXT_WHITE_MOVES : TXT_BLACK_MOVES), typed);
        v->idle = !typed[0];
    }
    n = strlen(line);
    if (n > VIEW_LINE) {                /* the beginning of an answer, the end of what is being typed */
        if (!note[0])
            from += n - VIEW_LINE;
        n = VIEW_LINE;
    }
    memcpy(v->line, from, n);
    v->line[n] = 0;
}

static View v;                          /* what the player sees */
static char idea[FRONT_LONGEST];        /* of the gambit on the board */

static void show_view(const char *typed, int selected, int promoting)
{
    int i, c, name = moves_made ? named[(moves_made - 1) % KEPT] : 0, gambit = front_gambit_of(name), ahead;
    for (i = 0; i < 64; i++) {
        int p = SQUARES(&board)[SQ(i & 7, i >> 3)];
        v.piece[i] = (char)(p == EMPTY ? ' ' : (COLOUR(p) == WHITE ? " PNBRQK" : " pnbrqk")[KIND(p)]);
    }
    memset(v.legal, 0, sizeof v.legal);
    v.mark[0] = v.mark[1] = v.chosen = v.check = -1;
    if (moves_made) {
        u32 last = board.hist[board.ply - 1].move;
        v.mark[0] = 8 * RANK_OF(M_FROM(last)) + FILE_OF(M_FROM(last));
        v.mark[1] = 8 * RANK_OF(M_TO(last)) + FILE_OF(M_TO(last));
    }
    if (in_check(&board))
        v.check = 8 * RANK_OF(board.king[board.side]) + FILE_OF(board.king[board.side]);
    if (selected != NO_SQ) {
        u32 moves[MAX_MOVES];
        int n = gen_legal(&board, moves);
        v.chosen = 8 * RANK_OF(selected) + FILE_OF(selected);
        for (i = 0; i < n; i++)
            if (M_FROM(moves[i]) == selected)
                v.legal[8 * RANK_OF(M_TO(moves[i])) + FILE_OF(M_TO(moves[i]))] = 1;
    }
    v.choice = !promoting ? 0 : board.side == WHITE ? 'w' : 'b';
    v.flip = (engine_side == WHITE) ^ turned_board;
    v.slide_from = glide_from;
    v.slide_to = glide_to;
    v.sound = sound_on ? sound_due : 0;
    glide_from = -1;
    sound_due = 0;
    v.to_move = over ? 2 : board.side;
    ahead = front_lost(&board, began, WHITE, v.lost[WHITE]);   /* what White is short of */
    front_lost(&board, began, BLACK, v.lost[BLACK]);
    v.ahead[WHITE][0] = v.ahead[BLACK][0] = 0;
    if (ahead)
        sprintf(v.ahead[ahead > 0], "+%d", ahead > 0 ? ahead : -ahead);
    for (c = 0; c < 2; c++) {
        v.name[c] = text(engine_side == 2 ? (c == WHITE ? TXT_WHITE_SIDE : TXT_BLACK_SIDE) : c == engine_side ? TXT_ENGINE : TXT_YOU);
        time_text(v.time[c], used_ms[c] + (c == board.side ? running_ms : 0));
    }
    move_list(&v);
    v.side_text = gambit >= 0 ? front_long(LONG_GAMBIT(gambit, LONG_IDEA), idea) : 0;
    v.page = 0;
    v.button = text(TXT_MENU);
    score_text(&v);
    v.opening = front_name(name);
    bottom_line(&v, typed);
    view_show(&v);
}

/* The menu: each choice is a command, as if typed; the switches keep it open. */
static int menu_loop(void)
{
    char line[40];
    int row = 0;
    for (;;) {
        MenuState m;
        int stays;
        m.seconds = fixed_depth ? 0 : move_ms / 1000;
        m.average = average_time;
        m.sound = sound_on;
        m.music = music_on;
        m.gambits = gambit_level > 2 ? 2 : gambit_level;
        m.walnut = walnut;
        m.ponder = ponder_on;
        if (music_on)
            screen_tune(1);
        stays = menu_choose(&m, &row, line);
        if (!stays || strcmp(line, "music off") == 0)
            screen_tune(0);
        if (!line[0])
            return 0;
        if (command(line))
            return 1;
        if (!stays)
            return 0;
    }
}

/* The player's clicks and keys become the lines that command() reads: a piece and its target the move,
 * a promotion after its choice of a piece. A click never plays an illegal move, for command() checks it as
 * it checks a typed one. */
static void board_loop(void)
{
    char typed[100], move[8];
    int n = 0, selected = NO_SQ, promoting = 0, plain = 0;
    typed[0] = 0;
    for (;;) {
        ViewEvent e;
        if (plain) {
            bottom_line(&v, typed);
            view_typed(&v);
        } else
            show_view(typed, selected, promoting);
        plain = 0;
        do {
            view_wait(&e);
            if (e.kind == EV_TICK && !over && moves_made && (now_ms() - turn_began) / 1000 != running_ms / 1000) {
                running_ms = now_ms() - turn_began;
                break;
            }
        } while (e.kind == EV_TICK || e.kind == EV_ELSEWHERE);
        if (e.kind == EV_TICK)
            continue;
        plain = e.kind == EV_KEY && selected == NO_SQ && e.value != 13 && e.value != 9 && e.value != KEY_HELP;
        note[0] = 0;
        if (e.kind == EV_END)
            return;
        if (e.kind == EV_MENU || e.kind == EV_BUTTON || (e.kind == EV_KEY && (e.value == 9 || e.value == KEY_HELP))) {
            selected = NO_SQ;
            promoting = 0;
            if (menu_loop())
                return;
            typed[n = 0] = 0;
        } else if (promoting) {
            int c = e.kind == EV_KEY && e.value >= 'A' && e.value <= 'Z' ? e.value - 'A' + 'a' : e.value;
            promoting = 0;
            selected = NO_SQ;
            if ((e.kind == EV_KEY || e.kind == EV_CHOICE) && c > 0 && c < 128 && strchr("qrbn", c)) {
                move[4] = (char)c;
                move[5] = 0;
                by_hand = 1;
                command(move);
                by_hand = 0;
            }
        } else if (e.kind == EV_SQUARE) {
            int sq = SQ(e.value & 7, e.value >> 3), p = SQUARES(&board)[sq];
            int own = !over && p != EMPTY && COLOUR(p) == board.side;
            if (selected == NO_SQ && !own)
                continue;                       /* a click that chooses nothing leaves the typed line alone */
            typed[n = 0] = 0;
            if (over || sq == selected)
                selected = NO_SQ;
            else if (own)
                selected = sq;
            else {
                move[0] = (char)('a' + FILE_OF(selected));
                move[1] = (char)('1' + RANK_OF(selected));
                move[2] = (char)('a' + FILE_OF(sq));
                move[3] = (char)('1' + RANK_OF(sq));
                strcpy(move + 4, "q");
                if (KIND(SQUARES(&board)[selected]) == PAWN && parse_uci_move(&board, move)) {
                    promoting = 1;
                    say(text(TXT_PROMOTE));
                } else {
                    move[4] = 0;
                    selected = NO_SQ;
                    by_hand = 1;
                    command(move);
                    by_hand = 0;
                }
            }
        } else if (e.kind == EV_KEY) {
            selected = NO_SQ;
            if (e.value == 13) {
                n = 0;
                if (command(typed))
                    return;
                typed[0] = 0;
            } else if (e.value == 27)
                typed[n = 0] = 0;
            else if (e.value == 8 || e.value == 127)
                typed[n ? --n : 0] = 0;
            else if (e.value >= ' ' && e.value < 127 && n < (int)sizeof typed - 1) {
                typed[n++] = (char)e.value;
                typed[n] = 0;
            }
        }
    }
}

/* "willi play" and "willi board": the same game and commands, printed or drawn. Without memory for the
 * drawn board's screen the game is printed. */
static int cmd_play(int argc, char **argv)
{
    const char *book = BOOK_FILE;
    int no_book = BOOK_OPEN;
    long table_kb;
    char line[160];
    int i, engine = BLACK;
    for (i = 2; i < argc; i++) {
        if (strcmp(argv[i], "-t") == 0 && i + 1 < argc)
            move_ms = atol(argv[++i]) * 1000L;
        else if (strcmp(argv[i], "-d") == 0 && i + 1 < argc)
            fixed_depth = atoi(argv[++i]);
        else if (strcmp(argv[i], "-H") == 0 && i + 1 < argc)
            tt_init_kb(atol(argv[++i]));
        else if (strcmp(argv[i], "-b") == 0 && i + 1 < argc)
            book = argv[++i];
        else if (strcmp(argv[i], "-p") == 0)
            ponder_on = 1;
        else if (strcmp(argv[i], "-r") == 0 && i + 1 < argc)
            drawn_rows = atoi(argv[++i]) == 200 ? 200 : 256;
        else if (strcmp(argv[i], "-c") == 0 && i + 1 < argc) {
            i++;
            engine = strcmp(argv[i], "white") == 0 ? WHITE : strcmp(argv[i], "none") == 0 ? 2 : BLACK;
        }
    }
    drawn = strcmp(argv[1], "board") == 0 && view_open(drawn_rows);
    table_kb = (long)((tt_mask + 1) * 2 * sizeof(TTEntry) / 1024);
    if (strcmp(book, "off") != 0)       /* the last to ask for memory: the program can do without it */
        no_book = book_open(book);
    if (!drawn)
        printf("CalcSim Chess Amiga 500 %s, engine %s\n"
               "White: capital letters. Black: small letters, marked.\n"
               "Moves: e2e4, e7e8q. Also: go, new, fen F, time S, depth D,\n"
               "engine white|black|none, book on|off, position, board, quit,\n"
               "ponder on|off: thinks on your time as well, or not.\n", release_name, engine_name);
    new_game(START_FEN, engine);
    asked = now_ms();
    if (engine == WHITE)
        engine_move(0);
    if (table_kb < WILLI_TT_KB || no_book != BOOK_OPEN) {
        if (table_kb < WILLI_TT_KB)
            sprintf(line, text(no_book == BOOK_OPEN ? TXT_SMALL_TABLE : TXT_SMALL_NO_BOOK), table_kb, (long)WILLI_TT_KB);
        else
            strcpy(line, text(no_book == BOOK_NONE ? TXT_BOOK_NONE : no_book == BOOK_BAD ? TXT_BOOK_BAD : TXT_BOOK_MEMORY));
        say(line);
        if (drawn)
            show_view("", NO_SQ, 0);
    }
    mb_publish(over ? ST_OVER : ST_PLAYER);
    ponder_start();
    if (drawn) {
        board_loop();
        ponder_stop();
        view_close();
        printf("Typed at the prompt, 'willi board' starts the game again\nand 'willi play' the game with a printed board.\n");
        return 0;
    }
    prompt();
    while (fgets(line, sizeof line, stdin))
        if (command(line))
            break;
    ponder_stop();
    return 0;
}

static int dispatch(int argc, char **argv)
{
    if (argc >= 3 && strcmp(argv[1], "bench") == 0) {
        table_from_args(argc, argv, 3);
        return cmd_bench(atoi(argv[2]), 0);
    }
    if (argc >= 3 && strcmp(argv[1], "benchnodes") == 0 && atol(argv[2]) > 0) {
        table_from_args(argc, argv, 3);
        return cmd_bench(0, (u64)atol(argv[2]));
    }
    if (argc >= 3 && strcmp(argv[1], "nps") == 0) {
        int i, blank = 0;
        for (i = 3; i < argc; i++)
            blank |= strcmp(argv[i], "-b") == 0;
        table_from_args(argc, argv, 3);
        return cmd_nps(atol(argv[2]), blank);
    }
    if (argc >= 2 && strcmp(argv[1], "mem") == 0)
        return cmd_mem();
    if (argc >= 2 && (strcmp(argv[1], "play") == 0 || strcmp(argv[1], "board") == 0))
        return cmd_play(argc, argv);
    printf("usage: willi bench D [HashKB=N] | nps SECS [HashKB=N] [-b] | mem\n"
           "willi play|board [-t S] [-d D] [-c white|black|none] [-H KB] [-r 200|256] [-p] [-b off|FILE]\n");
    return 5;
}

/* How far the search's frames may go below main's (search.c, search_stack_floor): the A500's stack
 * is 96 KB (amigaos.s, STACK_BYTES); the 24 KB under the floor take the quiescence and the
 * evaluation below the deepest search frame. The 68000 model's build sets the same floor, so that
 * the tests there meet it as the A500 does. */
#define SEARCH_STACK (72L * 1024)
/* ... and the quiescence's SEARCH_QUIET below that (search.h). Under it lie 5,715 bytes of the stack. By the code one frame more with the deepest call
 * from it takes 2,150 of them, and where that call asks Kickstart 1.3 for the time some 3,250: DateStamp() alone uses about 1,600. */

int main(int argc, char **argv)
{
    char here;
    int r;
    search_stack_floor = (char *)((unsigned long)&here - SEARCH_STACK);
    search_stack_low = search_stack_floor - SEARCH_QUIET;
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        fprintf(stderr, "willi: offsets\n");           /* the assembly routines' structure offsets are not this build's */
        return 20;
    }
    gettimeofday(&t0, NULL);
    mb_init();
#ifdef WILLI_AMIGA
    if (amiga_availmem(MEMF_LARGEST) < TABLE_LEAST) {
        amiga_no_memory(TABLE_LEAST);
        return 20;
    }
#endif
    init_tables();
    eval_init();
    search_init();
    /* Willi II.2 light (21 Dec 2026): QSearchTT on, this machine's default and not the light
     * profile's. Its probes and stores have no 68000 routine and run in C, about 8 % more clocks
     * a node, and it reaches a depth with fewer nodes; at the 256 KB table of that time and equal
     * 68000 time it gains +18.6 Elo [+14.9, +22.4] (CHANGELOG.md, Willi II.2 light; the first
     * figure, +39.4, was measured at equal nodes). */
    search_options.qs_tt = 1;
    /* Willi II.3 light (21 Dec 2026): TTEval and GradedThreats on, again this machine's defaults
     * and not the light profile's. Together, against Willi II.2 light in self-play at equal 68000
     * time, +50.9 Elo [+42.8, +59.1] (CHANGELOG.md, Willi II.3 light). */
    search_options.tt_eval = search_options.graded_threats = 1;
    /* Willi II.4 light (21 Dec 2026): Razoring and the second fit of the evaluation weights on as well.
     * With TTEval and GradedThreats, against Willi II.2 light in self-play at equal 68000 time,
     * +96.8 Elo [+92.4, +101.3] (CHANGELOG.md, Willi II.4 light). */
    search_options.razoring = 1;
    eval_second_fit = 1;
    /* Willi IV.1 NN64 (25 Dec 2026): the network in the hand-set evaluation's place (c/net.c;
     * CHANGELOG.md, Willi IV.1 NN64). The bench and benchnodes lines of this program are its own
     * (tests/signatures.json). */
    eval_net = 1;
    search_options.net_margins = 1; /* and the pruning constants fitted with it (c/tune.h) */
    eval_bare_pawns = 1;            /* pawns against a king alone: promote (c/net.c, bare_pawns()) */
    eval_use_tuned(1);              /* builds the tables of the second fit */
    r = dispatch(argc, argv);
    book_close();
    mb.state = ST_EXITED;
    mb.seq++;
    return r;
}
