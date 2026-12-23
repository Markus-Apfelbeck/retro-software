/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * rules.c - see rules.h.
 */
#include "rules.h"

static int is_white(char c) { return c >= 'A' && c <= 'Z'; }
static int is_black(char c) { return c >= 'a' && c <= 'z'; }
static int is_own(char c, int black) { return black ? is_black(c) : is_white(c); }
static char kind_of(char c) { return is_black(c) ? (char)(c - 'a' + 'A') : c; }

/* The square `df` files and `dr` ranks away, or -1 beyond the edge. */
static int shifted(int square, int df, int dr)
{
    int file = (square & 7) + df, rank = (square >> 3) + dr;
    return (file | rank) & ~7 ? -1 : rank * 8 + file;
}

static const int8_t KNIGHT[8][2] = {{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}};
/* Rook directions first, bishop directions second. */
static const int8_t LINES[8][2]  = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}};

static int attacked(const rules_position_t *p, int square, int by_black)
{
    int i, s;
    for (i = 0; i < 8; i++) {
        s = shifted(square, KNIGHT[i][0], KNIGHT[i][1]);
        if (s >= 0 && is_own(p->board[s], by_black) && kind_of(p->board[s]) == 'N')
            return 1;
    }
    for (i = 0; i < 8; i++) {
        int distance = 1;
        for (s = shifted(square, LINES[i][0], LINES[i][1]); s >= 0;
             s = shifted(s, LINES[i][0], LINES[i][1]), distance++) {
            char c = p->board[s], k = kind_of(c);
            if (!c)
                continue;
            if (is_own(c, by_black)
                && (k == 'Q' || k == (i < 4 ? 'R' : 'B') || (k == 'K' && distance == 1)))
                return 1;
            break;
        }
    }
    for (i = -1; i <= 1; i += 2) {          /* a pawn stands one rank behind its target */
        s = shifted(square, i, by_black ? 1 : -1);
        if (s >= 0 && p->board[s] == (by_black ? 'p' : 'P'))
            return 1;
    }
    return 0;
}

int rules_in_check(const rules_position_t *p, int black)
{
    int s;
    for (s = 0; s < 64; s++)
        if (p->board[s] == (black ? 'k' : 'K'))
            return attacked(p, s, !black);
    return 0;
}

void rules_make(rules_position_t *p, rules_move_t m)
{
    /* A right is lost as soon as anything moves from or to one of its squares. */
    static const struct { uint8_t square, rights; } CORNERS[6] = {
        { 4, RULES_CASTLE_WK | RULES_CASTLE_WQ}, { 0, RULES_CASTLE_WQ}, { 7, RULES_CASTLE_WK},
        {60, RULES_CASTLE_BK | RULES_CASTLE_BQ}, {56, RULES_CASTLE_BQ}, {63, RULES_CASTLE_BK}};
    char piece = p->board[m.from], kind = kind_of(piece);
    int i, two_files = (m.to & 7) - (m.from & 7);

    p->halfmoves = (uint16_t)(kind == 'P' || p->board[m.to] ? 0 : p->halfmoves + 1);
    if (kind == 'P' && m.to == p->ep)
        p->board[(m.from & 56) | (m.to & 7)] = 0;
    p->ep = -1;
    if (kind == 'P' && (m.to - m.from == 16 || m.from - m.to == 16))
        p->ep = (int8_t)((m.from + m.to) / 2);
    if (kind == 'K' && (two_files == 2 || two_files == -2)) {
        int rook_from = (m.from & 56) | (two_files > 0 ? 7 : 0);
        p->board[(m.from + m.to) / 2] = p->board[rook_from];
        p->board[rook_from] = 0;
    }
    p->board[m.to] = piece;
    if (m.promo)
        p->board[m.to] = p->black_to_move ? m.promo : (char)(m.promo - 'a' + 'A');
    p->board[m.from] = 0;
    for (i = 0; i < 6; i++)
        if (m.from == CORNERS[i].square || m.to == CORNERS[i].square)
            p->castling &= (uint8_t)~CORNERS[i].rights;
    p->black_to_move ^= 1;
}

/* Adds the move, as four promotions where due, unless it leaves the king in check. */
static int add(const rules_position_t *p, rules_move_t *list, int n, int from, int to)
{
    static const char PROMOTIONS[4] = {'q', 'r', 'b', 'n'};
    rules_position_t after = *p;
    rules_move_t m;
    int i;

    m.from = (uint8_t)from; m.to = (uint8_t)to; m.promo = 0;
    rules_make(&after, m);
    if (rules_in_check(&after, p->black_to_move))
        return n;
    if (kind_of(p->board[from]) != 'P' || ((to >> 3) != 0 && (to >> 3) != 7)) {
        list[n++] = m;
        return n;
    }
    for (i = 0; i < 4; i++) {
        m.promo = PROMOTIONS[i];
        list[n++] = m;
    }
    return n;
}

static int castling_moves(const rules_position_t *p, rules_move_t *list, int n)
{
    int black = p->black_to_move, e = black ? 60 : 4;
    int rights = black ? p->castling >> 2 : p->castling;
    char king = black ? 'k' : 'K', rook = black ? 'r' : 'R';
    const char *b = p->board;

    if (!(rights & 3) || b[e] != king || attacked(p, e, !black))
        return n;
    if ((rights & 1) && b[e + 3] == rook && !b[e + 1] && !b[e + 2] && !attacked(p, e + 1, !black))
        n = add(p, list, n, e, e + 2);
    if ((rights & 2) && b[e - 4] == rook && !b[e - 1] && !b[e - 2] && !b[e - 3]
        && !attacked(p, e - 1, !black))
        n = add(p, list, n, e, e - 2);
    return n;
}

int rules_moves(const rules_position_t *p, rules_move_t *list)
{
    int n = 0, from, to, i, black = p->black_to_move;

    for (from = 0; from < 64; from++) {
        char kind = kind_of(p->board[from]);
        if (!is_own(p->board[from], black))
            continue;
        if (kind == 'P') {
            int up = black ? -1 : 1;
            to = shifted(from, 0, up);
            if (to >= 0 && !p->board[to]) {
                n = add(p, list, n, from, to);
                to = shifted(from, 0, 2 * up);
                if ((from >> 3) == (black ? 6 : 1) && !p->board[to])
                    n = add(p, list, n, from, to);
            }
            for (i = -1; i <= 1; i += 2) {
                to = shifted(from, i, up);
                if (to >= 0 && (is_own(p->board[to], !black)
                                || (to == p->ep && (to >> 3) == (black ? 2 : 5) && !p->board[to]
                                    && p->board[(from & 56) | (to & 7)] == (black ? 'P' : 'p'))))
                    n = add(p, list, n, from, to);
            }
            continue;
        }
        for (i = 0; i < 8; i++) {
            const int8_t *step = kind == 'N' ? KNIGHT[i] : LINES[i];
            if ((kind == 'R' && i >= 4) || (kind == 'B' && i < 4))
                continue;
            for (to = shifted(from, step[0], step[1]); to >= 0; to = shifted(to, step[0], step[1])) {
                if (!is_own(p->board[to], black))
                    n = add(p, list, n, from, to);
                if (p->board[to] || kind == 'N' || kind == 'K')
                    break;
            }
        }
    }
    return castling_moves(p, list, n);
}

uint32_t rules_perft(const rules_position_t *p, int depth)
{
    rules_move_t list[RULES_MAX_MOVES];
    uint32_t total = 0;
    int i, n = rules_moves(p, list);

    if (depth <= 1)
        return (uint32_t)n;
    for (i = 0; i < n; i++) {
        rules_position_t after = *p;
        rules_make(&after, list[i]);
        total += rules_perft(&after, depth - 1);
    }
    return total;
}

int rules_parse(rules_position_t *p, const char *fen)
{
    int file = 0, rank = 7, i;

    for (i = 0; i < 64; i++)
        p->board[i] = 0;
    for (; *fen && *fen != ' '; fen++) {
        if (*fen == '/') {
            if (file != 8 || --rank < 0)
                return -1;
            file = 0;
        } else if (*fen >= '1' && *fen <= '8') {
            file += *fen - '0';
        } else {
            if (file > 7)
                return -1;
            p->board[rank * 8 + file++] = *fen;
        }
        if (file > 8)
            return -1;
    }
    if (rank != 0 || file != 8 || *fen++ != ' ')
        return -1;
    p->black_to_move = *fen == 'b';
    if ((*fen != 'w' && *fen != 'b') || *++fen != ' ')
        return -1;
    p->castling = 0;
    for (fen++; *fen && *fen != ' '; fen++)
        p->castling |= (uint8_t)(*fen == 'K' ? RULES_CASTLE_WK : *fen == 'Q' ? RULES_CASTLE_WQ
                               : *fen == 'k' ? RULES_CASTLE_BK : *fen == 'q' ? RULES_CASTLE_BQ : 0);
    if (*fen++ != ' ')
        return -1;
    p->ep = -1;
    if (*fen >= 'a' && *fen <= 'h' && (fen[1] == '3' || fen[1] == '6')) {
        p->ep = (int8_t)((fen[1] - '1') * 8 + (*fen - 'a'));
        fen++;
    }
    if (*fen)
        fen++;
    p->halfmoves = 0;
    if (*fen == ' ')
        for (fen++; *fen >= '0' && *fen <= '9'; fen++)
            p->halfmoves = (uint16_t)(p->halfmoves * 10 + (*fen - '0'));
    return 0;
}
