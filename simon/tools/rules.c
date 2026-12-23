/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * rules.c -- the referee: the rules of chess, written a second time. See rules.h.
 *
 * Every move is made on a copy of the board and rejected when it leaves the king in check.
 * That is the slowest correct way and the one with the fewest special cases: pins, double
 * checks and the en passant capture that uncovers a rook need no code of their own.
 */
#include "rules.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const int KNIGHT[8][2] = {{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}};
static const int ROYAL[8][2]  = {{0,1},{1,0},{0,-1},{-1,0},{1,1},{1,-1},{-1,-1},{-1,1}};

static int is_black(char c) { return c >= 'a'; }

/* The square df files and dr ranks away from s, or -1 beyond the edge. */
static int step(int s, int df, int dr)
{
    int f = (s & 7) + df, r = (s >> 3) + dr;
    return (f | r) & ~7 ? -1 : r * 8 + f;
}

static int king_square(const r_pos *p, int black)
{
    for (int s = 0; s < 64; s++) if (p->sq[s] == (black ? 'k' : 'K')) return s;
    return -1;
}

int r_attacked(const r_pos *p, int sq, int by_black)
{
    for (int i = 0; i < 8; i++) {
        int t = step(sq, KNIGHT[i][0], KNIGHT[i][1]);
        if (t >= 0 && p->sq[t] == (by_black ? 'n' : 'N')) return 1;
        t = step(sq, ROYAL[i][0], ROYAL[i][1]);
        if (t >= 0 && p->sq[t] == (by_black ? 'k' : 'K')) return 1;
        while (t >= 0 && !p->sq[t]) t = step(t, ROYAL[i][0], ROYAL[i][1]);
        if (t < 0 || is_black(p->sq[t]) != by_black) continue;
        char c = (char)tolower((unsigned char)p->sq[t]);
        if (c == 'q' || c == (i < 4 ? 'r' : 'b')) return 1;
    }
    /* A pawn attacks towards the other side, so it stands one rank back from its target. */
    for (int df = -1; df <= 1; df += 2) {
        int t = step(sq, df, by_black ? 1 : -1);
        if (t >= 0 && p->sq[t] == (by_black ? 'p' : 'P')) return 1;
    }
    return 0;
}

int r_in_check(const r_pos *p)
{
    int k = king_square(p, p->black);
    return k >= 0 && r_attacked(p, k, !p->black);
}

void r_play(r_pos *p, r_move m)
{
    char piece = p->sq[(int)m.from], kind = (char)tolower((unsigned char)piece);
    int  capture = p->sq[(int)m.to] != 0;

    p->sq[(int)m.from] = 0;
    p->sq[(int)m.to] = !m.promo ? piece : p->black ? m.promo : (char)toupper((unsigned char)m.promo);
    if (kind == 'p' && m.to == p->ep) { p->sq[p->ep + (p->black ? 8 : -8)] = 0; capture = 1; }
    if (kind == 'k' && abs(m.to - m.from) == 2) {
        int corner = m.to > m.from ? m.from + 3 : m.from - 4;
        p->sq[(m.from + m.to) / 2] = p->sq[corner];
        p->sq[corner] = 0;
    }
    p->ep = kind == 'p' && abs(m.to - m.from) == 16 ? (m.from + m.to) / 2 : -1;

    /* A right to castle ends when the king or that rook leaves its square, or the rook is taken. */
    static const struct { int sq, bits; } HOME[] = {{4,3},{7,1},{0,2},{60,12},{63,4},{56,8}};
    for (size_t i = 0; i < sizeof HOME / sizeof *HOME; i++)
        if (m.from == HOME[i].sq || m.to == HOME[i].sq) p->castle &= ~HOME[i].bits;

    p->half = kind == 'p' || capture ? 0 : p->half + 1;
    p->full += p->black;
    p->black = !p->black;
}

static int add_if_legal(const r_pos *p, int from, int to, char promo, r_move *out, int n)
{
    r_move m = { (int8_t)from, (int8_t)to, promo };
    r_pos after = *p;
    r_play(&after, m);
    if (r_attacked(&after, king_square(&after, p->black), !p->black)) return n;
    out[n] = m;
    return n + 1;
}

static int add_pawn(const r_pos *p, int from, int to, r_move *out, int n)
{
    if (to >> 3 != (p->black ? 0 : 7)) return add_if_legal(p, from, to, 0, out, n);
    for (const char *k = "qrbn"; *k; k++) n = add_if_legal(p, from, to, *k, out, n);
    return n;
}

static int castling(const r_pos *p, r_move *out, int n)
{
    int k = p->black ? 60 : 4, rights = p->black ? p->castle >> 2 : p->castle & 3;
    char king = p->black ? 'k' : 'K', rook = p->black ? 'r' : 'R';
    if (!rights || p->sq[k] != king || r_attacked(p, k, !p->black)) return n;
    if (rights & 1 && p->sq[k + 3] == rook && !p->sq[k + 1] && !p->sq[k + 2]
        && !r_attacked(p, k + 1, !p->black)) n = add_if_legal(p, k, k + 2, 0, out, n);
    if (rights & 2 && p->sq[k - 4] == rook && !p->sq[k - 1] && !p->sq[k - 2] && !p->sq[k - 3]
        && !r_attacked(p, k - 1, !p->black)) n = add_if_legal(p, k, k - 2, 0, out, n);
    return n;
}

int r_legal(const r_pos *p, r_move *out)
{
    int n = 0;
    for (int s = 0; s < 64; s++) {
        char c = p->sq[s], kind = (char)tolower((unsigned char)c);
        if (!c || is_black(c) != p->black) continue;
        if (kind == 'p') {
            int up = p->black ? -1 : 1, t = step(s, 0, up);
            if (t >= 0 && !p->sq[t]) {
                n = add_pawn(p, s, t, out, n);
                int t2 = step(t, 0, up);
                if (s >> 3 == (p->black ? 6 : 1) && !p->sq[t2]) n = add_if_legal(p, s, t2, 0, out, n);
            }
            for (int df = -1; df <= 1; df += 2) {
                t = step(s, df, up);
                if (t >= 0 && (t == p->ep || (p->sq[t] && is_black(p->sq[t]) != p->black)))
                    n = add_pawn(p, s, t, out, n);
            }
            continue;
        }
        const int (*d)[2] = kind == 'n' ? KNIGHT : ROYAL;
        int first = kind == 'b' ? 4 : 0, last = kind == 'r' ? 4 : 8, slides = kind != 'n' && kind != 'k';
        for (int i = first; i < last; i++)
            for (int t = step(s, d[i][0], d[i][1]); t >= 0; t = step(t, d[i][0], d[i][1])) {
                if (p->sq[t] && is_black(p->sq[t]) == p->black) break;
                n = add_if_legal(p, s, t, 0, out, n);
                if (p->sq[t] || !slides) break;
            }
    }
    return castling(p, out, n);
}

/* ---- the end of a game ---- */

static int ep_possible(const r_pos *p)
{
    r_move m[R_MAXMOVES];
    if (p->ep < 0) return 0;
    for (int i = r_legal(p, m); i-- > 0; )
        if (m[i].to == p->ep && tolower((unsigned char)p->sq[(int)m[i].from]) == 'p') return 1;
    return 0;
}

int r_same(const r_pos *a, const r_pos *b)
{
    if (a->black != b->black || a->castle != b->castle || memcmp(a->sq, b->sq, 64)) return 0;
    if (a->ep == b->ep) return 1;
    /* An en passant square that no pawn can use does not make a position another one. */
    int ea = ep_possible(a) ? a->ep : -1, eb = ep_possible(b) ? b->ep : -1;
    return ea == eb;
}

int r_dead_material(const r_pos *p)
{
    int knights = 0, bishops[2] = {0, 0};
    for (int s = 0; s < 64; s++) switch (tolower((unsigned char)p->sq[s])) {
        case 0: case 'k': break;
        case 'n': knights++; break;
        case 'b': bishops[((s >> 3) + s) & 1]++; break;
        default: return 0;
    }
    if (knights) return knights == 1 && !bishops[0] && !bishops[1];
    return !bishops[0] || !bishops[1];      /* any number of bishops on one colour of squares */
}

r_state r_judge(const r_pos *history, int n)
{
    const r_pos *p = &history[n - 1];
    r_move m[R_MAXMOVES];
    if (!r_legal(p, m)) return r_in_check(p) ? R_CHECKMATE : R_STALEMATE;
    if (r_dead_material(p)) return R_MATERIAL;
    int seen = 1;
    for (int i = n - 3; i >= 0 && i >= n - 1 - p->half; i -= 2) seen += r_same(&history[i], p);
    return seen >= 3 ? R_REPETITION : p->half >= 100 ? R_FIFTY : R_PLAYING;
}

const char *r_state_name(r_state s)
{
    static const char *const NAME[] =
        { "playing", "checkmate", "stalemate", "repetition", "fifty moves", "material" };
    return NAME[s];
}

/* ---- text ---- */

int r_parse(r_pos *p, const char *fen)
{
    char board[80], side[2], castle[8], ep[4];
    int half = 0, full = 1;
    memset(p, 0, sizeof *p);
    if (sscanf(fen, "%79s %1s %7s %3s %d %d", board, side, castle, ep, &half, &full) < 4) return -1;
    int f = 0, r = 7;
    for (const char *c = board; *c; c++) {
        if (*c == '/') { if (f != 8 || --r < 0) return -1; f = 0; }
        else if (*c >= '1' && *c <= '8') f += *c - '0';
        else if (strchr("PNBRQKpnbrqk", *c) && f < 8) p->sq[r * 8 + f++] = *c;
        else return -1;
        if (f > 8) return -1;
    }
    if (r || f != 8 || !strchr("wb", side[0])) return -1;
    p->black = side[0] == 'b';
    for (const char *c = castle; *c; c++) {
        const char *k = "KQkq", *at = strchr(k, *c);
        if (at) p->castle |= 1 << (at - k); else if (*c != '-') return -1;
    }
    p->ep = ep[0] == '-' ? -1 : (ep[1] - '1') * 8 + ep[0] - 'a';
    if (p->ep > 63 || p->ep < -1) return -1;
    p->half = half; p->full = full;
    if (king_square(p, 0) < 0 || king_square(p, 1) < 0) return -1;
    return r_attacked(p, king_square(p, !p->black), p->black) ? -1 : 0;
}

void r_fen(const r_pos *p, char out[96])
{
    char *o = out;
    for (int r = 7; r >= 0; r--) {
        int gap = 0;
        for (int f = 0; f < 8; f++) {
            char c = p->sq[r * 8 + f];
            if (!c) { gap++; continue; }
            if (gap) { *o++ = (char)('0' + gap); gap = 0; }
            *o++ = c;
        }
        if (gap) *o++ = (char)('0' + gap);
        *o++ = r ? '/' : ' ';
    }
    *o++ = p->black ? 'b' : 'w'; *o++ = ' ';
    for (int i = 0; i < 4; i++) if (p->castle >> i & 1) *o++ = "KQkq"[i];
    if (!p->castle) *o++ = '-';
    *o++ = ' ';
    if (p->ep < 0) *o++ = '-';
    else { *o++ = (char)('a' + (p->ep & 7)); *o++ = (char)('1' + (p->ep >> 3)); }
    sprintf(o, " %d %d", p->half, p->full);
}

void r_to_uci(r_move m, char out[6])
{
    sprintf(out, "%c%c%c%c", 'a' + (m.from & 7), '1' + (m.from >> 3), 'a' + (m.to & 7), '1' + (m.to >> 3));
    out[4] = m.promo; out[5] = 0;
}

int r_from_uci(const r_pos *p, const char *text, r_move *m)
{
    r_move all[R_MAXMOVES];
    char t[6];
    for (int i = r_legal(p, all); i-- > 0; ) {
        r_to_uci(all[i], t);
        if (!strcmp(t, text)) { *m = all[i]; return 1; }
    }
    return 0;
}

void r_to_san(const r_pos *p, r_move m, char out[12])
{
    char *o = out, piece = (char)toupper((unsigned char)p->sq[(int)m.from]);
    int takes = p->sq[(int)m.to] != 0 || (piece == 'P' && m.to == p->ep);
    if (piece == 'K' && abs(m.to - m.from) == 2) o += sprintf(o, m.to > m.from ? "O-O" : "O-O-O");
    else {
        if (piece != 'P') {
            r_move all[R_MAXMOVES];
            int rival = 0, file = 0, rank = 0;
            for (int i = r_legal(p, all); i-- > 0; ) {
                if (all[i].to != m.to || all[i].from == m.from || p->sq[(int)all[i].from] != p->sq[(int)m.from])
                    continue;
                rival = 1;
                file |= (all[i].from & 7) == (m.from & 7);
                rank |= all[i].from >> 3 == m.from >> 3;
            }
            *o++ = piece;
            if (rival && (!file || rank)) *o++ = (char)('a' + (m.from & 7));
            if (rival && file) *o++ = (char)('1' + (m.from >> 3));
        } else if (takes) *o++ = (char)('a' + (m.from & 7));
        if (takes) *o++ = 'x';
        *o++ = (char)('a' + (m.to & 7)); *o++ = (char)('1' + (m.to >> 3));
        if (m.promo) { *o++ = '='; *o++ = (char)toupper((unsigned char)m.promo); }
    }
    r_pos after = *p;
    r_move reply[R_MAXMOVES];
    r_play(&after, m);
    if (r_in_check(&after)) *o++ = r_legal(&after, reply) ? '+' : '#';
    *o = 0;
}

uint64_t r_perft(const r_pos *p, int depth)
{
    r_move m[R_MAXMOVES];
    int n = r_legal(p, m);
    if (depth <= 1) return depth ? (uint64_t)n : 1;
    uint64_t sum = 0;
    for (int i = 0; i < n; i++) { r_pos q = *p; r_play(&q, m[i]); sum += r_perft(&q, depth - 1); }
    return sum;
}
