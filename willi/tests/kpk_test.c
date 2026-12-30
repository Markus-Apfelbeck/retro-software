/* kpk_test DIR: kpk_probe() on every position of king and pawn against king, both colours and all files, beside the tables that
 * tools/kpkgen.py wrote into DIR (kpk-a.bin, kpk-d.bin). Our own code, MIT licence. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "eval.h"
static unsigned char table[2][12288];

int main(int argc, char **argv)
{
    static Board b;
    static const char *const name[2] = { "kpk-d.bin", "kpk-a.bin" };
    unsigned long seen[2] = { 0, 0 }, won[2] = { 0, 0 };
    int side, colour, p, wk, bk, i;
    for (i = 0; i < 2; i++) {
        char path[1000];
        FILE *f;
        sprintf(path, "%s/%s", argv[argc - 1], name[i]);
        f = fopen(path, "rb");
        if (!f || fread(table[i], 1, 12288, f) != 12288)
            return 2;
        fclose(f);
    }
    init_tables();
    eval_init();
    for (colour = 0; colour < 2; colour++)
    for (p = 8; p < 56; p++)
    for (wk = 0; wk < 64; wk++)
    for (bk = 0; bk < 64; bk++)
    for (side = 0; side < 2; side++) {          /* 1: the pawn side to move */
        char sq[64], fen[100], *o = fen;
        int r, f, n, x, turn = colour ? 56 : 0, flip = (p & 7) > 3 ? 7 : 0, want, got;
        if (wk == bk || wk == p || bk == p)
            continue;
        memset(sq, 0, sizeof sq);
        sq[p ^ turn] = colour ? 'p' : 'P';
        sq[wk ^ turn] = colour ? 'k' : 'K';
        sq[bk ^ turn] = colour ? 'K' : 'k';
        for (r = 7; r >= 0; r--) {
            for (f = n = 0; f < 8; f++)
                if (sq[8 * r + f]) {
                    if (n)
                        *o++ = (char)('0' + n);
                    n = 0;
                    *o++ = sq[8 * r + f];
                } else
                    n++;
            if (n)
                *o++ = (char)('0' + n);
            *o++ = r ? '/' : ' ';
        }
        sprintf(o, "%c - - 0 1", side != colour ? 'w' : 'b');
        if (set_fen(&b, fen))                   /* kings side by side, or the side that has moved in check */
            continue;
        x = (((p ^ flip) & 7) * 6 + (p >> 3) - 1) * 4096 + (wk ^ flip) * 64 + (bk ^ flip);
        want = table[side][x >> 3] >> (x & 7) & 1;
        got = kpk_probe(&b);
        if (got != want) {
            printf("kpk_test: %s: %d, the table %d\n", fen, got, want);
            return 1;
        }
        seen[side]++;
        won[side] += want;
    }
    printf("kpk_test: all equal: %lu positions with the pawn side to move, %lu won, %lu with the defender to move, %lu won\n", seen[1], won[1], seen[0], won[0]);
    return 0;
}
