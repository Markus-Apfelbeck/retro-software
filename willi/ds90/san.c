/*
 * san.c -- dchess: moves in Standard Algebraic Notation, for the move list and for input.
 *
 * SAN as the FIDE Laws of Chess, Appendix C, define it: the piece letter (none for a pawn),
 * the file and/or rank of departure only when another piece of the same kind could reach the
 * same square (the file first, the rank if the file does not decide, both if neither does),
 * 'x' for a capture (a pawn's with its file of departure), the square of arrival, "=Q" for a
 * promotion, "O-O"/"O-O-O" for castling, and '+' or '#' for check or mate.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "san.h"

static const char letters[] = " PNBRQK";

void san_of(Board *b, u32 m, char *out)
{
    u32 moves[MAX_MOVES], reply[MAX_MOVES];
    int from = M_FROM(m), to = M_TO(m), kind = KIND(SQUARES(b)[from]);
    int capture = (M_FLAGS(m) & (F_CAPTURE | F_EP)) != 0, n, i, k = 0;
    if (M_FLAGS(m) & F_CASTLE)
        strcpy(out, FILE_OF(to) == 6 ? "O-O" : "O-O-O");
    else {
        if (kind == PAWN) {
            if (capture)
                out[k++] = (char)('a' + FILE_OF(from));
        } else {
            int same = 0, same_file = 0, same_rank = 0;
            out[k++] = letters[kind];
            n = gen_legal(b, moves);
            for (i = 0; i < n; i++) {
                int f2 = M_FROM(moves[i]);
                if (f2 == from || M_TO(moves[i]) != to || KIND(SQUARES(b)[f2]) != kind)
                    continue;
                same = 1;
                same_file |= FILE_OF(f2) == FILE_OF(from);
                same_rank |= RANK_OF(f2) == RANK_OF(from);
            }
            if (same) {
                if (!same_file)
                    out[k++] = (char)('a' + FILE_OF(from));
                else if (!same_rank)
                    out[k++] = (char)('1' + RANK_OF(from));
                else {
                    out[k++] = (char)('a' + FILE_OF(from));
                    out[k++] = (char)('1' + RANK_OF(from));
                }
            }
        }
        if (capture)
            out[k++] = 'x';
        out[k++] = (char)('a' + FILE_OF(to));
        out[k++] = (char)('1' + RANK_OF(to));
        if (M_PROMO(m)) {
            out[k++] = '=';
            out[k++] = letters[M_PROMO(m)];
        }
        out[k] = 0;
    }
    make_move(b, m);
    if (in_check(b))
        strcat(out, gen_legal(b, reply) ? "+" : "#");
    unmake_move(b);
}

/* s without the decorations a player may or may not type: check, mate, annotation marks. */
static void bare(const char *s, char *out)
{
    int k = 0;
    for (; *s && k < 11; s++)
        if (!strchr("+#!?", *s))
            out[k++] = *s == '0' ? 'O' : *s;    /* "0-0" as "O-O" */
    out[k] = 0;
}

u32 parse_move(Board *b, const char *s)
{
    u32 moves[MAX_MOVES], m;
    char want[12], have[12], name[12];
    int n, i;
    if ((m = parse_uci_move(b, s)) != 0)
        return m;
    if (strlen(s) == 4) {                       /* e7e8 for e7e8q */
        strcpy(name, s);
        strcat(name, "q");
        if ((m = parse_uci_move(b, name)) != 0)
            return m;
    }
    bare(s, want);
    n = gen_legal(b, moves);
    for (i = 0; i < n; i++) {
        san_of(b, moves[i], name);
        bare(name, have);
        if (strcmp(have, want) == 0)
            return moves[i];
    }
    return 0;
}
