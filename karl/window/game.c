/*
 * game.c -- the game on the window's board (game.h). The rules are the engine's: its board and its move generator.
 *
 * Our own code, MIT licence.
 */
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

void game_new(void)
{
    static int ready;
    if (!ready)
        init_tables();
    ready = 1;
    set_fen(&board, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
    count = 0;
    number(played[0].position);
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
        return attacked(&board, board.king[board.side], !board.side) ? GAME_MATE : GAME_STALEMATE;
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
    if (attacked(&board, board.king[board.side], !board.side))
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
    return 1;
}
