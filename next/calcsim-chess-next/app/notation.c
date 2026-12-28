/*
 * notation.c -- CalcSim Chess NeXT: SAN, PGN and the end of the game by the rules (see notation.h).
 * Our own code, MIT licence. C89, for NeXT's cc 2.7.2.1 and the host's gcc alike.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "board.h"
#include "movegen.h"
#include "eval.h"
#include "notation.h"

#define START_FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

static const char piece_letter[] = " PNBRQK";

void san_of(Board *b, u32 m, char *out)
{
    u32 moves[MAX_MOVES];
    int from = M_FROM(m), to = M_TO(m), kind = KIND(SQUARES(b)[from]);
    int capture = (M_FLAGS(m) & (F_CAPTURE | F_EP)) != 0;
    char *p = out;
    int n, i;

    if (M_FLAGS(m) & F_CASTLE) {
        strcpy(p, FILE_OF(to) == 6 ? "O-O" : "O-O-O");
        p += strlen(p);
    } else {
        if (kind == PAWN) {
            if (capture)
                *p++ = (char)('a' + FILE_OF(from));
        } else {
            /* disambiguation: other pieces of the kind that can reach the square legally */
            int others = 0, same_file = 0, same_rank = 0;
            *p++ = piece_letter[kind];
            n = gen_legal(b, moves);
            for (i = 0; i < n; i++) {
                int f2 = M_FROM(moves[i]);
                if (moves[i] == m || M_TO(moves[i]) != to || f2 == from
                    || KIND(SQUARES(b)[f2]) != kind)
                    continue;
                others++;
                if (FILE_OF(f2) == FILE_OF(from)) same_file = 1;
                if (RANK_OF(f2) == RANK_OF(from)) same_rank = 1;
            }
            if (others) {
                if (!same_file)
                    *p++ = (char)('a' + FILE_OF(from));
                else if (!same_rank)
                    *p++ = (char)('1' + RANK_OF(from));
                else {
                    *p++ = (char)('a' + FILE_OF(from));
                    *p++ = (char)('1' + RANK_OF(from));
                }
            }
        }
        if (capture)
            *p++ = 'x';
        *p++ = (char)('a' + FILE_OF(to));
        *p++ = (char)('1' + RANK_OF(to));
        if (M_PROMO(m)) {
            *p++ = '=';
            *p++ = piece_letter[M_PROMO(m)];
        }
    }
    make_move(b, m);
    if (in_check(b)) {
        n = gen_legal(b, moves);
        *p++ = n ? '+' : '#';
    }
    unmake_move(b);
    *p = 0;
}

/* SAN without its decorations: check and mate signs, annotations, "e.p.", and the
 * promotion's "=" (some programs write e8Q); zeros for castling become letters. */
static void san_clean(const char *s, char *out, int size)
{
    int n = 0;
    for (; *s && n < size - 1; s++) {
        if (*s == '+' || *s == '#' || *s == '!' || *s == '?' || *s == '=')
            continue;
        if (strncmp(s, "e.p.", 4) == 0)
            break;
        out[n++] = *s == '0' ? 'O' : *s;
    }
    out[n] = 0;
}

u32 san_parse(Board *b, const char *s)
{
    u32 moves[MAX_MOVES];
    char want[16], have[16], san[12];
    int n, i;
    u32 m;

    if ((m = parse_uci_move(b, s)) != 0)
        return m;
    san_clean(s, want, sizeof want);
    if (!want[0])
        return 0;
    n = gen_legal(b, moves);
    for (i = 0; i < n; i++) {
        san_of(b, moves[i], san);
        san_clean(san, have, sizeof have);
        if (strcmp(want, have) == 0)
            return moves[i];
    }
    /* over-disambiguated input ("Ngf3" where "Nf3" is enough, or "Pe4"): compare after
     * dropping the piece letter's qualifiers is not safe in general, so accept only the
     * exact long form: piece, origin square, optional x, target */
    for (i = 0; i < n; i++) {
        char lng[12], *p = lng;
        int from = M_FROM(moves[i]), to = M_TO(moves[i]), kind = KIND(SQUARES(b)[from]);
        if (kind != PAWN)
            *p++ = piece_letter[kind];
        *p++ = (char)('a' + FILE_OF(from));
        *p++ = (char)('1' + RANK_OF(from));
        if (M_FLAGS(moves[i]) & (F_CAPTURE | F_EP))
            *p++ = 'x';
        *p++ = (char)('a' + FILE_OF(to));
        *p++ = (char)('1' + RANK_OF(to));
        if (M_PROMO(moves[i]))
            *p++ = piece_letter[M_PROMO(moves[i])];
        *p = 0;
        if (strcmp(want, lng) == 0)
            return moves[i];
    }
    return 0;
}

void pv_to_san(Board *b, const char *uci_pv, char *out, int size)
{
    char word[8], san[12];
    int made = 0, len = 0, w;
    out[0] = 0;
    while (*uci_pv) {
        u32 m;
        while (*uci_pv == ' ')
            uci_pv++;
        for (w = 0; *uci_pv && *uci_pv != ' ' && w < 7; w++)
            word[w] = *uci_pv++;
        word[w] = 0;
        if (!w || !(m = parse_uci_move(b, word)))
            break;
        san_of(b, m, san);
        if (len + (int)strlen(san) + 2 >= size)
            break;
        if (len)
            out[len++] = ' ';
        strcpy(out + len, san);
        len += (int)strlen(san);
        make_move(b, m);
        made++;
    }
    while (made--)
        unmake_move(b);
}

/* ---- the end of the game ---- */

int material_can_mate(const Board *b, int side)
{
    /* FIDE 6.9: after a flag fall the game is drawn if the other side cannot mate by any
     * series of legal moves. Decided here by material alone, the usual approximation: a lone
     * king, or a king and one minor piece against a bare king, cannot. (K+N against K+P can
     * mate, which the rule respects: only the bare-king case is a draw for the minor.) */
    int c = side, o = !side, i, kinds[7] = { 0 }, okinds = 0;
    for (i = 0; i < b->pcount[c]; i++)
        kinds[KIND(SQUARES(b)[b->plist[c][i]])]++;
    okinds = b->pcount[o];
    if (kinds[PAWN] || kinds[ROOK] || kinds[QUEEN])
        return 1;
    if (kinds[KNIGHT] + kinds[BISHOP] == 0)
        return 0;
    if (kinds[KNIGHT] + kinds[BISHOP] == 1 && okinds == 1)
        return 0;
    return 1;
}

int game_end(Board *b)
{
    u32 moves[MAX_MOVES];
    int i, reps = 0;
    if (gen_legal(b, moves) == 0)
        return in_check(b) ? END_MATE : END_STALEMATE;
    if (b->fifty >= 100)
        return END_FIFTY;
    if (insufficient_material(b))
        return END_MATERIAL;
    /* threefold: the position before move i (hist[i].key) is the position after i moves;
     * with the same side to move every second ply, back to the last irreversible move */
    for (i = b->ply - 2; i >= 0 && i >= b->ply - b->fifty; i -= 2)
        if (b->hist[i].key_lo == b->key_lo && b->hist[i].key_hi == b->key_hi)
            reps++;
    return reps >= 2 ? END_REPETITION : 0;
}

/* ---- PGN ---- */

const char *pgn_tag(const PgnGame *g, const char *name)
{
    int i;
    for (i = 0; i < g->ntags; i++)
        if (strcmp(g->tag[i][0], name) == 0)
            return g->tag[i][1];
    return NULL;
}

void pgn_set_tag(PgnGame *g, const char *name, const char *value)
{
    int i;
    for (i = 0; i < g->ntags && strcmp(g->tag[i][0], name) != 0; i++)
        ;
    if (i == PGN_MAX_TAGS)
        return;
    if (i == g->ntags)
        g->ntags++;
    strncpy(g->tag[i][0], name, PGN_TAG_LEN - 1);
    g->tag[i][0][PGN_TAG_LEN - 1] = 0;
    strncpy(g->tag[i][1], value, PGN_TAG_LEN - 1);
    g->tag[i][1][PGN_TAG_LEN - 1] = 0;
}

static Board scratch;                   /* large (the undo history): not on the stack */

int pgn_write(char *out, int size, const PgnGame *g)
{
    static const char *seven[] = { "Event", "Site", "Date", "Round", "White", "Black", "Result" };
    char line[256], san[12], word[24];
    int len = 0, col = 0, i, k;
    const char *v;

#define EMIT(s) do { int l_ = (int)strlen(s); if (len + l_ >= size) return -1; \
                     memcpy(out + len, s, (size_t)l_ + 1); len += l_; } while (0)
    /* the seven tag roster first, in its order, then the others as given */
    for (k = 0; k < 7; k++) {
        v = pgn_tag(g, seven[k]);
        sprintf(line, "[%s \"%s\"]\n", seven[k], v ? v : (k == 6 ? g->result : "?"));
        EMIT(line);
    }
    for (i = 0; i < g->ntags; i++) {
        for (k = 0; k < 7 && strcmp(g->tag[i][0], seven[k]) != 0; k++)
            ;
        if (k < 7)
            continue;
        sprintf(line, "[%s \"%s\"]\n", g->tag[i][0], g->tag[i][1]);
        EMIT(line);
    }
    if (g->fen[0] && strcmp(g->fen, START_FEN) != 0) {
        sprintf(line, "[SetUp \"1\"]\n[FEN \"%s\"]\n", g->fen);
        EMIT(line);
    }
    EMIT("\n");
    set_fen(&scratch, g->fen[0] ? g->fen : START_FEN);
    for (i = 0; i < g->nmoves; i++) {
        san_of(&scratch, g->moves[i], san);
        if (scratch.side == WHITE)
            sprintf(word, "%d. %s", scratch.fullmove, san);
        else if (i == 0)
            sprintf(word, "%d... %s", scratch.fullmove, san);
        else
            strcpy(word, san);
        /* lines of at most 79 characters (the standard's export format says 80) */
        if (col && col + 1 + (int)strlen(word) > 79) {
            EMIT("\n");
            col = 0;
        } else if (col) {
            EMIT(" ");
            col++;
        }
        EMIT(word);
        col += (int)strlen(word);
        make_move(&scratch, g->moves[i]);
    }
    if (col && col + 1 + (int)strlen(g->result) > 79)
        EMIT("\n");
    else if (col)
        EMIT(" ");
    EMIT(g->result);
    EMIT("\n");
#undef EMIT
    return len;
}

int pgn_read(const char *s, PgnGame *g)
{
    char tok[PGN_TAG_LEN];
    int depth = 0, n;

    memset(g, 0, sizeof *g);
    strcpy(g->result, "*");
    /* tags */
    for (;;) {
        while (isspace((unsigned char)*s))
            s++;
        if (*s == '%' || *s == ';') {           /* escape and comment lines */
            while (*s && *s != '\n')
                s++;
            continue;
        }
        if (*s != '[')
            break;
        {
            char name[PGN_TAG_LEN], value[PGN_TAG_LEN];
            int k = 0;
            s++;
            while (isspace((unsigned char)*s))
                s++;
            while (*s && !isspace((unsigned char)*s) && *s != '"' && k < PGN_TAG_LEN - 1)
                name[k++] = *s++;
            name[k] = 0;
            while (*s && *s != '"' && *s != ']')
                s++;
            k = 0;
            if (*s == '"') {
                s++;
                while (*s && *s != '"' && k < PGN_TAG_LEN - 1) {
                    if (*s == '\\' && s[1])
                        s++;
                    value[k++] = *s++;
                }
            }
            value[k] = 0;
            while (*s && *s != ']')
                s++;
            if (*s)
                s++;
            if (!name[0])
                return -1;
            pgn_set_tag(g, name, value);
        }
    }
    if (pgn_tag(g, "FEN")) {
        strncpy(g->fen, pgn_tag(g, "FEN"), sizeof g->fen - 1);
        if (set_fen(&scratch, g->fen) != 0)
            return -1;
    } else
        set_fen(&scratch, START_FEN);
    /* movetext */
    while (*s) {
        if (isspace((unsigned char)*s) || *s == '.') {
            s++;
            continue;
        }
        if (*s == '{') {                        /* comment */
            while (*s && *s != '}')
                s++;
            if (*s)
                s++;
            continue;
        }
        if (*s == ';') {
            while (*s && *s != '\n')
                s++;
            continue;
        }
        if (*s == '(') { depth++; s++; continue; }
        if (*s == ')') { depth--; s++; continue; }
        if (*s == '[')                          /* the next game's tags */
            break;
        for (n = 0; *s && !isspace((unsigned char)*s) && !strchr("{}();[", *s) && n < PGN_TAG_LEN - 1; )
            tok[n++] = *s++;
        tok[n] = 0;
        if (depth > 0 || tok[0] == '$')
            continue;                           /* variations and annotation glyphs */
        if (!strcmp(tok, "1-0") || !strcmp(tok, "0-1") || !strcmp(tok, "1/2-1/2") || !strcmp(tok, "*")) {
            strcpy(g->result, tok);
            break;
        }
        {
            char *t = tok;
            u32 m;
            while (isdigit((unsigned char)*t))  /* a move number glued to its move: "12.Nf3" */
                t++;
            while (*t == '.')
                t++;
            if (!*t)
                continue;
            if (g->nmoves >= MAX_HIST - MAX_PLY - 2)
                return g->nmoves + 1;
            m = san_parse(&scratch, t);
            if (!m)
                return g->nmoves + 1;
            g->moves[g->nmoves++] = m;
            make_move(&scratch, m);
        }
    }
    return 0;
}
