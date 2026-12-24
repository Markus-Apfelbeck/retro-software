/*
 * front.c -- the shared part of Willi's drawn front ends (front.h). Our own code, MIT licence.
 */
#include <string.h>
#include "front.h"
#include "movegen.h"

u32 front_key(const Board *b)
{
    u32 k = b->key_lo;
    if (b->ep != NO_SQ) {
        int pawn = MAKE_PIECE(b->side, PAWN), back = b->side == WHITE ? -16 : 16;
        if (SQUARES(b)[b->ep + back - 1] != pawn && SQUARES(b)[b->ep + back + 1] != pawn)
            k ^= z_ep_lo[FILE_OF(b->ep)];
    }
    return k;
}

#ifndef FRONT_KEYS_ONLY           /* keytool.c makes front_data.h with front_key() alone */
#include "front_data.h"

const int front_gambit_count = GAMBITS;

#define TEXT_STRING(name, english) english,
static const char *const english[] = { TEXTS(TEXT_STRING) };

const char *text(int id) { return english[id]; }

/* A byte from 128 on stands for two others, each a letter or such a byte again (Gage's byte pairs, C Users Journal 12/2, 1994). */
char *front_long(int text, char *to)
{
    const unsigned char *s = long_texts;
    unsigned char later[16];
    char *o = to;
    int n = 0;
    while (text > 0)
        text -= !*s++;
    while (n || *s) {
        int c = n ? later[--n] : *s++;
        while (c > 127) {
            later[n++] = long_pairs[c - 128][1];
            c = long_pairs[c - 128][0];
        }
        *o++ = (char)c;
    }
    *o = 0;
    return to;
}

int front_find(const Board *b)
{
    u32 key = front_key(b);
    int lo = 0, hi = NAMES_AT;
    while (lo < hi) {
        int mid = (lo + hi) >> 1;
        if (name_keys[mid] < key)
            lo = mid + 1;
        else
            hi = mid;
    }
    return lo < NAMES_AT && name_keys[lo] == key ? names_at[lo] + 1 : 0;
}

int front_gambit_of(int found) { return found > OPENINGS ? found - OPENINGS - 1 : -1; }

const char *front_name(int found)
{
    int g = front_gambit_of(found);
    return !found ? "" : g >= 0 ? front_gambits[g].name : opening_names[found - 1];
}

u32 front_gambit_move(Board *b, u32 random)
{
    u32 moves[MAX_MOVES], fits[8], key = front_key(b);
    int i, j, n, k = 0, sum = 0;
    unsigned char weight[8];
    for (i = 0; i < MOVES_AT && move_keys[i] < key; i++)
        ;
    if (i == MOVES_AT || move_keys[i] != key)
        return 0;
    n = gen_legal(b, moves);
    for (; i < MOVES_AT && k < 8 && move_keys[i] == key; i++) {
        unsigned int m = moves_at[i];
        int from = SQ(FROM16(m) & 7, FROM16(m) >> 3), to = SQ(TO16(m) & 7, TO16(m) >> 3);
        for (j = 0; j < n; j++)
            if (M_FROM(moves[j]) == from && M_TO(moves[j]) == to) {
                fits[k] = moves[j];
                sum += weight[k++] = (unsigned char)(m & 15);
                break;
            }
    }
    if (!sum)
        return 0;
    n = (int)(((random & 0xffff) * (u32)sum) >> 16);
    for (i = 0; n >= weight[i]; i++)
        n -= weight[i];
    return fits[i];
}

#define P(from, to) (unsigned short)((from) << 10 | (to) << 4)
#define AT(file, rank) (8 * (rank) - 8 + (file) - 'a')
const LessonStep front_lesson[] = {
    { 0, { 0, 0 } },
    { 2, { P(AT('d', 2), AT('d', 4)), P(AT('d', 7), AT('d', 5)) } },
    { 1, { P(AT('c', 2), AT('c', 4)), 0 } },
    { 1, { P(AT('d', 5), AT('c', 4)), 0 } },
    { 1, { P(AT('e', 2), AT('e', 3)), 0 } },
    { 2, { P(AT('g', 8), AT('f', 6)), P(AT('f', 1), AT('c', 4)) } },
    { 0, { 0, 0 } }
};
const int front_lesson_steps = sizeof front_lesson / sizeof *front_lesson;

void front_apply(char piece[64], unsigned int move)
{
    int from = FROM16(move), to = TO16(move);
    char p = piece[from];
    if ((p == 'K' || p == 'k') && (to - from == 2 || from - to == 2)) {
        int rook = to > from ? from + 3 : from - 4;
        piece[(from + to) / 2] = piece[rook];
        piece[rook] = ' ';
    }
    if ((p == 'P' || p == 'p') && ((from ^ to) & 7) && piece[to] == ' ')
        piece[(from & 56) | (to & 7)] = ' ';    /* en passant */
    piece[to] = p;
    piece[from] = ' ';
}

void front_san(Board *b, u32 m, char *out)
{
    static const char letter[] = " PNBRQK";
    int from = M_FROM(m), to = M_TO(m), kind = KIND(SQUARES(b)[from]), i, n;
    u32 moves[MAX_MOVES];
    if (M_FLAGS(m) & F_CASTLE)
        out = strcpy(out, FILE_OF(to) == 6 ? "O-O" : "O-O-O") + (FILE_OF(to) == 6 ? 3 : 5);
    else {
        if (kind != PAWN) {
            int others = 0, file = 0, rank = 0;
            *out++ = letter[kind];
            n = gen_legal(b, moves);
            for (i = 0; i < n; i++) {
                int f = M_FROM(moves[i]);
                if (f == from || M_TO(moves[i]) != to || SQUARES(b)[f] != SQUARES(b)[from])
                    continue;
                others = 1;
                file |= FILE_OF(f) == FILE_OF(from);
                rank |= RANK_OF(f) == RANK_OF(from);
            }
            if (others && (!file || rank))
                *out++ = (char)('a' + FILE_OF(from));
            if (file)
                *out++ = (char)('1' + RANK_OF(from));
        }
        if (M_FLAGS(m) & (F_CAPTURE | F_EP)) {
            if (kind == PAWN)
                *out++ = (char)('a' + FILE_OF(from));
            *out++ = 'x';
        }
        *out++ = (char)('a' + FILE_OF(to));
        *out++ = (char)('1' + RANK_OF(to));
        if (M_PROMO(m))
            *out++ = letter[M_PROMO(m)];
    }
    make_move(b, m);
    if (in_check(b))
        *out++ = gen_legal(b, moves) ? '+' : '#';
    unmake_move(b);
    *out = 0;
}

int front_lost(const Board *b, const unsigned char began[16], int colour, char out[16])
{
    static const unsigned char worth[] = { 0, 1, 3, 3, 5, 9 };
    int kind, i, n = 0, value = 0;
    for (kind = PAWN; kind <= QUEEN; kind++) {
        int own = b->count[MAKE_PIECE(colour, kind)];
        value += worth[kind] * (b->count[MAKE_PIECE(colour ^ 1, kind)] - own);
        for (i = own; i < began[MAKE_PIECE(colour, kind)] && n < 15; i++)
            out[n++] = " PNBRQ"[kind];
    }
    out[n] = 0;
    return value;
}
#endif
