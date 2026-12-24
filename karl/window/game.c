/*
 * game.c -- the game on the window's board (game.h). The rules are the engine's: its board and its move generator.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "movegen.h"
#include "game.h"

typedef struct {
    u32 move;
    char text[12];
    u32 position[2];                    /* a number for the position after the move, for the count of repetitions */
} Played;

static Board board;
static Played played[GAME_MOVES + 1];   /* [0] is the start */
static int count;
static char start[100];                 /* the position the game began with, if not the usual one */
static int first, first_side, time_over;

static const char usual[] = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

/*
 * A position in the sense of the rule of repetition (FIDE Laws of Chess, 9.2): the pieces, the side to move, the rights to
 * castle, and an en-passant square only where a pawn can take there. Two FNV-1a sums with different starts.
 */
static void number(u32 *n)
{
    u32 moves[MAX_MOVES];
    unsigned char it[67];
    int i, k = gen_legal(&board, moves), ep = 0;

    for (i = 0; i < k; i++)
        if (M_FLAGS(moves[i]) & F_EP)
            ep = board.ep + 1;
    for (i = 0; i < 64; i++)
        it[i] = (unsigned char)SQUARES(&board)[SQ(i & 7, i >> 3)];
    it[64] = (unsigned char)board.side;
    it[65] = (unsigned char)board.castle;
    it[66] = (unsigned char)ep;
    n[0] = 2166136261u;
    n[1] = 1610612741u;
    for (i = 0; i < 67; i++) {
        n[0] = (n[0] ^ it[i]) * 16777619u;
        n[1] = (n[1] ^ it[i]) * 16777619u;
    }
}

/* What set_fen() lets pass and no game can reach: more than one king, a pawn on the first or last rank, a king left in check. */
static int possible(void)
{
    int s, kings = 0;
    for (s = 0; s < 128; s++) {
        int kind;
        if (OFFBOARD(s))
            continue;
        kind = KIND(SQUARES(&board)[s]);
        kings += kind == KING;
        if (kind == PAWN && (RANK_OF(s) == 0 || RANK_OF(s) == 7))
            return 0;
    }
    return kings == 2 && !attacked(&board, board.king[!board.side], board.side);
}

/* Rights that the pieces do not bear out are dropped: the move generator, and Karl, take them at their word. */
static void rights(void)
{
    const int *q = SQUARES(&board);
    int s = board.ep, back = board.side == WHITE ? -16 : 16;
    if (q[SQ(4, 0)] != MAKE_PIECE(WHITE, KING) || q[SQ(7, 0)] != MAKE_PIECE(WHITE, ROOK)) board.castle &= ~CASTLE_WK;
    if (q[SQ(4, 0)] != MAKE_PIECE(WHITE, KING) || q[SQ(0, 0)] != MAKE_PIECE(WHITE, ROOK)) board.castle &= ~CASTLE_WQ;
    if (q[SQ(4, 7)] != MAKE_PIECE(BLACK, KING) || q[SQ(7, 7)] != MAKE_PIECE(BLACK, ROOK)) board.castle &= ~CASTLE_BK;
    if (q[SQ(4, 7)] != MAKE_PIECE(BLACK, KING) || q[SQ(0, 7)] != MAKE_PIECE(BLACK, ROOK)) board.castle &= ~CASTLE_BQ;
    if (s != NO_SQ && (RANK_OF(s) != (board.side == WHITE ? 5 : 2) || q[s] != EMPTY || q[s - back] != EMPTY
                       || q[s + back] != MAKE_PIECE(!board.side, PAWN)))
        board.ep = NO_SQ;
    if (board.fifty < 0 || board.fifty > 100)
        board.fifty = 0;
    if (board.fullmove < 1 || board.fullmove > 5000)
        board.fullmove = 1;
}

int game_set(const char *fen)
{
    char clean[100];
    static Board kept;
    static int ready;
    if (!ready)
        init_tables();
    ready = 1;
    kept = board;
    if (set_fen(&board, fen) || !possible()) {
        board = kept;
        return 0;
    }
    rights();
    get_fen(&board, clean);
    set_fen(&board, clean);                     /* once more, for the keys */
    strcpy(start, strcmp(clean, usual) ? clean : "");
    first = board.fullmove;
    first_side = board.side;
    count = time_over = 0;
    number(played[0].position);
    return 1;
}

void game_new(void) { game_set(usual); }
const char *game_start(void) { return *start ? start : 0; }
int game_first(void) { return first; }
int game_first_side(void) { return first_side; }
void game_time_over(void) { time_over = 1; }
int game_check(void) { return attacked(&board, board.king[board.side], !board.side); }

int game_can_mate(int side)
{
    int s;
    for (s = 0; s < 128; s++)
        if (!OFFBOARD(s) && SQUARES(&board)[s] != EMPTY && COLOUR(SQUARES(&board)[s]) == side && KIND(SQUARES(&board)[s]) != KING)
            return 1;
    return 0;
}

Board *game_board(void) { return &board; }
int game_count(void) { return count; }
u32 game_move(int i) { return played[i + 1].move; }
const char *game_text(int i) { return played[i + 1].text; }

/* Neither side can mate: bare kings, one knight or bishop more, or bishops on squares of one colour only. */
static int too_little(void)
{
    int s, others = 0, light = 0, dark = 0;
    for (s = 0; s < 128; s++) {
        int kind;
        if (OFFBOARD(s) || SQUARES(&board)[s] == EMPTY)
            continue;
        kind = KIND(SQUARES(&board)[s]);
        if (kind == PAWN || kind == ROOK || kind == QUEEN)
            return 0;
        if (kind == KNIGHT)
            others++;
        if (kind == BISHOP)
            (FILE_OF(s) + RANK_OF(s)) & 1 ? light++ : dark++;
    }
    return others ? others + light + dark == 1 : !light || !dark;
}

int game_state(void)
{
    u32 moves[MAX_MOVES];
    int i, same = 0;
    if (!gen_legal(&board, moves))
        return game_check() ? GAME_MATE : GAME_STALEMATE;
    if (time_over)
        return GAME_TIME;
    if (too_little())
        return GAME_MATERIAL;
    if (board.fifty >= 100)
        return GAME_FIFTY;
    for (i = 0; i <= count; i++)
        same += memcmp(played[i].position, played[count].position, sizeof played[i].position) == 0;
    if (same >= 3)
        return GAME_REPETITION;
    return count >= GAME_MOVES ? GAME_LONG : GAME_ON;
}

int game_targets(int from, u32 *moves)
{
    u32 all[MAX_MOVES];
    int i, n = 0, k = gen_legal(&board, all);
    for (i = 0; i < k; i++)
        if (M_FROM(all[i]) == from && (!M_PROMO(all[i]) || M_PROMO(all[i]) == QUEEN))
            moves[n++] = all[i];
    return n;
}

u32 game_find(int from, int to, int promotion)
{
    u32 all[MAX_MOVES];
    int i, k = gen_legal(&board, all);
    for (i = 0; i < k; i++)
        if (M_FROM(all[i]) == from && M_TO(all[i]) == to && M_PROMO(all[i]) == promotion)
            return all[i];
    return 0;
}

int game_promotes(int from, int to)
{
    return game_find(from, to, QUEEN) != 0;
}

/* The move's text before it is made, without the sign of check. */
static char *notation(u32 m, char *t)
{
    static const char letters[] = " PNBRQK";
    u32 all[MAX_MOVES];
    int from = M_FROM(m), to = M_TO(m), kind = KIND(SQUARES(&board)[from]), i, k, more = 0, file = 0, rank = 0;

    if (M_FLAGS(m) & F_CASTLE)
        return strcpy(t, to > from ? "O-O" : "O-O-O") + (to > from ? 3 : 5);
    if (kind == PAWN) {
        if (M_FLAGS(m) & (F_CAPTURE | F_EP))
            *t++ = (char)('a' + FILE_OF(from));
    } else {
        *t++ = letters[kind];
        k = gen_legal(&board, all);
        for (i = 0; i < k; i++) {       /* another piece of the kind that can go there */
            int f = M_FROM(all[i]);
            if (f == from || M_TO(all[i]) != to || SQUARES(&board)[f] != SQUARES(&board)[from])
                continue;
            more = 1;
            file |= FILE_OF(f) == FILE_OF(from);
            rank |= RANK_OF(f) == RANK_OF(from);
        }
        if (more && (!file || rank))
            *t++ = (char)('a' + FILE_OF(from));
        if (more && file)
            *t++ = (char)('1' + RANK_OF(from));
    }
    if (M_FLAGS(m) & (F_CAPTURE | F_EP))
        *t++ = 'x';
    *t++ = (char)('a' + FILE_OF(to));
    *t++ = (char)('1' + RANK_OF(to));
    if (M_PROMO(m)) {
        *t++ = '=';
        *t++ = letters[M_PROMO(m)];
    }
    return t;
}

int game_play(u32 m)
{
    char *t;
    int state;
    if (!m || game_state() != GAME_ON || game_find(M_FROM(m), M_TO(m), M_PROMO(m)) != m)
        return 0;
    t = notation(m, played[count + 1].text);
    make_move(&board, m);
    count++;
    played[count].move = m;
    number(played[count].position);
    state = game_state();
    if (game_check())
        *t++ = state == GAME_MATE ? '#' : '+';
    *t = 0;
    return 1;
}

int game_back(void)
{
    if (!count)
        return 0;
    unmake_move(&board);
    count--;
    time_over = 0;
    return 1;
}

u32 game_read(const char *text)
{
    static const char letters[] = " PNBRQK";
    u32 all[MAX_MOVES], found = 0, m;
    char t[12];
    const char *p;
    int i, k, n = 0, kind = PAWN, promotion = 0, file = -1, rank = -1, to;

    for (; *text && n < 11; text++)             /* what does not tell moves apart is left out */
        if (!strchr("x+#!?=-:", *text))
            t[n++] = *text;
    t[n] = 0;
    k = gen_legal(&board, all);
    if (!strcmp(t, "OO") || !strcmp(t, "00") || !strcmp(t, "OOO") || !strcmp(t, "000")) {
        for (i = 0; i < k; i++)
            if ((M_FLAGS(all[i]) & F_CASTLE) && (M_TO(all[i]) > M_FROM(all[i])) == (n == 2))
                return all[i];
        return 0;
    }
    if ((m = parse_uci_move(&board, t)) != 0)
        return m;
    p = strchr(letters + 1, *t);
    i = 0;
    if (*t && p)
        kind = (int)(p - letters), i = 1;
    if (n > 2 && kind == PAWN && (p = strchr(letters + KNIGHT, t[n - 1])) != 0)
        promotion = (int)(p - letters), n--;
    if (n - i < 2 || n - i > 4 || t[n - 2] < 'a' || t[n - 2] > 'h' || t[n - 1] < '1' || t[n - 1] > '8')
        return 0;
    to = SQ(t[n - 2] - 'a', t[n - 1] - '1');
    for (; i < n - 2; i++) {
        if (t[i] >= 'a' && t[i] <= 'h')
            file = t[i] - 'a';
        else if (t[i] >= '1' && t[i] <= '8')
            rank = t[i] - '1';
        else
            return 0;
    }
    for (i = 0; i < k; i++) {
        int f = M_FROM(all[i]);
        if (M_TO(all[i]) != to || M_PROMO(all[i]) != promotion || KIND(SQUARES(&board)[f]) != kind
            || (file >= 0 && FILE_OF(f) != file) || (rank >= 0 && RANK_OF(f) != rank))
            continue;
        if (found)
            return 0;
        found = all[i];
    }
    return found;
}

void game_line(const char *moves, char *out, int size)
{
    char m[8], t[24];
    int n, made = 0, used = 0;
    u32 move;

    *out = 0;
    while (made < MAX_PLY && sscanf(moves, "%7s%n", m, &n) == 1 && (move = parse_uci_move(&board, m)) != 0) {
        char *e = t;
        if (board.side == WHITE || !made)
            e += sprintf(e, board.side == WHITE ? "%d." : "%d...", board.fullmove);
        e = notation(move, e);
        make_move(&board, move);
        made++;
        if (game_check()) {
            u32 all[MAX_MOVES];
            *e++ = gen_legal(&board, all) ? '+' : '#';
        }
        *e = 0;
        if (used + (int)strlen(t) + 2 > size)
            break;
        used += sprintf(out + used, "%s%s", used ? " " : "", t);
        moves += n;
    }
    while (made--)
        unmake_move(&board);
}
