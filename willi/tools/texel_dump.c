/*
 * texel_dump.c -- the evaluation's linear form on quiet positions of played games, in binary, for the refit of the
 * weights (tools/texel_refit.py). The second fit of 21 Dec 2026 (c/eval_fit2.h) was made with it.
 *
 *   texel_dump SKIP STEP OUT < GAMES     GAMES: one game a line, "RESULT uci uci ...", RESULT 1, 0.5 or 0 for White
 *
 * It takes every STEP-th position from ply SKIP on (where it starts varies from game to game, so that no ply is
 * preferred), never one of a game's last two, and keeps the quiet ones: not in check, and no capture or promotion that
 * wins material (SEE), as "willi texeldump" does. Positions without pieces are left out: the PawnEndings rules score
 * them outside the linear form.
 *
 * The kings' distance to passed pawns (PasserKings) is on in the program that plays, but it is not linear in the fitted
 * weights. Its value is written beside each position as an offset, so that the fit sees the evaluation the program uses.
 *
 * OUT.pos: float result, offset, side to move (+1 White, -1 Black), int32 phase, count, for each position; OUT.idx
 * (uint16) and OUT.val (float32): its non-zero counts, blended by phase. Build it with the engine's own sources:
 *   cc -O2 -Ic -I. -DWILLI_PROFILE=1 -o texel_dump tools/texel_dump.c c/board.c c/eval.c c/eval_tuned.c c/kpk_data.c \
 *      c/movegen.c c/perft.c c/search.c c/see.c c/tt.c
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "perft.h"
#include "eval.h"
#include "see.h"
static u32 find(Board *b, const char *t)
{
    u32 m[MAX_MOVES]; int n = gen_legal(b, m), i; char s[8];
    for (i = 0; i < n; i++) { move_to_uci(m[i], s); if (!strcmp(s, t)) return m[i]; }
    return 0;
}
static int fmg[2048], feg[2048], w[2048];
int main(int argc, char **argv)
{
    static Board b; static char line[8192], path[512]; int skip = atoi(argv[1]), step = atoi(argv[2]), P, i;
    long g = 0, out = 0, bad = 0, quietless = 0, ph0 = 0; char name[64];
    FILE *fp, *fi, *fv;
    (void)argc; init_tables(); eval_init();
    sprintf(path, "%s.pos", argv[3]); fp = fopen(path, "wb"); sprintf(path, "%s.idx", argv[3]); fi = fopen(path, "wb");
    sprintf(path, "%s.val", argv[3]); fv = fopen(path, "wb");
    P = eval_nparams();
    for (i = 0; i < P; i++) w[i] = eval_param(i, name);
    while (fgets(line, sizeof line, stdin)) {
        char *tok = strtok(line, " \n"), *mv[400]; float r; int n = 0, off = (int)(g++ % step);
        if (!tok) continue;
        r = (float)atof(tok);
        while (n < 400 && (tok = strtok(0, " \n"))) mv[n++] = tok;
        set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        for (i = 0; i < n; i++) {
            u32 m;
            if (i >= skip && i < n - 2 && (i - skip) % step == off) {
                u32 moves[MAX_MOVES]; int k, j, quiet = !in_check(&b), phase = b.phase > 24 ? 24 : b.phase, mg, eg, nz = 0;
                double lin = 0, full; float rec[3]; int rec2[2];
                if (quiet) { k = gen_tactical(&b, moves); for (j = 0; j < k && quiet; j++) if (see_ge(&b, moves[j], 1)) quiet = 0; }
                if (!quiet) quietless++;
                else if (phase == 0) ph0++;
                else {
                    int pe = eval_pawn_endings, pk = eval_passer_kings;
                    eval_pawn_structure = 0;
                    eval_sums(&b, &mg, &eg);        /* as played: the passer-king term included */
                    full = (phase * (double)mg + (24 - phase) * (double)eg) / 24.0;
                    eval_passer_kings = eval_pawn_endings = 0; eval_pawn_structure = 1;
                    if (eval_features(&b, fmg, feg) != 0) abort();
                    eval_passer_kings = pk; eval_pawn_endings = pe; eval_pawn_structure = 0;
                    for (j = 0; j < P; j++)
                        if (fmg[j] || feg[j]) {
                            float v = (float)((phase * (double)fmg[j] + (24 - phase) * (double)feg[j]) / 24.0);
                            unsigned short u = (unsigned short)j;
                            if (strncmp((eval_param(j, name), name), "connected", 9) && strncmp(name, "backward", 8)) lin += v * w[j];
                            if (v != 0) { fwrite(&u, 2, 1, fi); fwrite(&v, 4, 1, fv); nz++; }
                        }
                    rec[0] = r; rec[1] = (float)(full - lin); rec[2] = b.side == WHITE ? 1.f : -1.f;
                    rec2[0] = phase; rec2[1] = nz;
                    fwrite(rec, 4, 3, fp); fwrite(rec2, 4, 2, fp); out++;
                }
            }
            m = find(&b, mv[i]);
            if (!m) { bad++; break; }
            make_move(&b, m);
        }
    }
    fclose(fp); fclose(fi); fclose(fv);
    fprintf(stderr, "games %ld, kept %ld, not quiet %ld, pawn endings %ld, broken games %ld\n", g, out, quietless, ph0, bad);
    return 0;
}
