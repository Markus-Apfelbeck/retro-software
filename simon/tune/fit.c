/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * fit.c -- fits the numbers of the evaluation to the results of Simon's own games.
 *
 *   fit [-j WORKERS] [-o simon_weights.c] [-p PRIOR] < positions.tsv
 *
 * The expected score of a position is taken as 1 / (1 + 10^(-k e / 400)) of its evaluation e
 * (P. Oesterholt, "Texel's Tuning Method", 2014, after the logistic model of Elo). The scale k
 * is fitted once to the evaluation as it is and then held, so that a pawn keeps its size.
 *
 * The evaluation is linear in its weights. This program does not know its terms; it asks the
 * engine: every weight is raised in turn, and the change of the evaluation of each position is
 * the coefficient. A new term of the evaluation therefore needs no change here beyond its name.
 *
 * With coefficients at hand the fit is an ordinary logistic regression, solved by Newton's
 * method. Each weight is held near its present value by a normal prior of PRIOR hundredths of
 * a pawn (default 30): a square that no game ever visited keeps the value set by hand.
 *
 * One game in ten is not used for the fit and tells whether the result holds for games it has
 * not seen. That is a check of the arithmetic, not of playing strength: strength is a match.
 */
#include "../src/simon_weights.h"
#include "openphantom_engine.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

simon_weights_t *simon_tune_weights(void);
void             simon_tune_refresh(void);
int              simon_tune_eval(void);

enum { P = sizeof(simon_weights_t) / sizeof(int16_t), TERMS = 160, STEP = 128, MAX_WORKERS = 32 };

typedef struct { uint16_t weight; int16_t count; } term;        /* count in 1/STEP */
typedef struct { char fen[92]; float result, eval; uint8_t held_out; uint8_t terms; term t[TERMS]; } position;

static position *pos;
static long      n;
static int       workers = 1;
static double    scale = 1, prior = 30;

static void *shared(size_t bytes)
{
    void *p = mmap(0, bytes, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    if (p == MAP_FAILED) { perror("fit"); exit(2); }
    return p;
}

/* Runs job(from, to, worker) on all positions, each worker in a process of its own, since the
 * engine exists once per process. */
static void everywhere(void (*job)(long, long, int))
{
    int status, bad = 0;
    fflush(0);
    for (int w = 0; w < workers; w++) if (!fork()) { job(n * w / workers, n * (w + 1) / workers, w); _exit(0); }
    for (int w = 0; w < workers; w++) { wait(&status); bad += status != 0; }
    if (bad) { fprintf(stderr, "fit: %d workers failed\n", bad); exit(1); }
}

static int evaluate(const position *p)
{
    if (op_engine_set_position_fen(p->fen) < 0) { fprintf(stderr, "fit: refused %s\n", p->fen); _exit(1); }
    return simon_tune_eval();
}

static void start_engine(void)
{
    enum { ARENA = 110592 };
    if (op_engine_init(malloc(ARENA), ARENA) < 0) _exit(1);
    op_engine_new_game();
}

static void coefficients(long from, long to, int worker)
{
    (void)worker;
    start_engine();
    int16_t *w = (int16_t *)simon_tune_weights();
    for (long i = from; i < to; i++) { pos[i].eval = (float)evaluate(&pos[i]); pos[i].terms = 0; }
    for (int k = 0; k < P; k++) {
        w[k] = (int16_t)(w[k] + STEP);
        simon_tune_refresh();
        for (long i = from; i < to; i++) {
            int d = evaluate(&pos[i]) - (int)pos[i].eval;
            if (!d) continue;
            if (pos[i].terms == TERMS) { fprintf(stderr, "fit: more than %d terms\n", TERMS); _exit(1); }
            pos[i].t[pos[i].terms++] = (term){ (uint16_t)k, (int16_t)d };
        }
        w[k] = (int16_t)(w[k] - STEP);
    }
    simon_tune_refresh();
}

/* Sums over the positions of one worker, in shared memory. */
typedef struct { double loss, held_loss; long used, held; double g[P], h[P][P]; } sums;
static sums   *part[MAX_WORKERS];
static double *change;                                      /* weights less their start */

static void accumulate(long from, long to, int worker)
{
    sums *s = part[worker];
    double unit = scale * log(10) / 400;
    memset(s, 0, sizeof *s);
    for (long i = from; i < to; i++) {
        const position *q = &pos[i];
        double e = q->eval, expected, y = q->result, loss;
        for (int k = 0; k < q->terms; k++) e += change[q->t[k].weight] * q->t[k].count / STEP;
        expected = 1 / (1 + exp(-unit * e));
        expected = fmin(fmax(expected, 1e-9), 1 - 1e-9);
        loss = -(y * log(expected) + (1 - y) * log(1 - expected));
        if (q->held_out) { s->held_loss += loss; s->held++; continue; }
        s->loss += loss; s->used++;
        double slope = (expected - y) * unit / STEP, bend = expected * (1 - expected) * unit * unit / (STEP * STEP);
        for (int a = 0; a < q->terms; a++) {
            double ca = q->t[a].count;
            double *row = s->h[q->t[a].weight];
            s->g[q->t[a].weight] += slope * ca;
            for (int b = 0; b <= a; b++) row[q->t[b].weight] += bend * ca * q->t[b].count;
        }
    }
}

static void add_up(void)
{
    everywhere(accumulate);
    for (int w = 1; w < workers; w++) {
        part[0]->loss += part[w]->loss; part[0]->held_loss += part[w]->held_loss;
        part[0]->used += part[w]->used; part[0]->held += part[w]->held;
        for (int a = 0; a < P; a++) {
            part[0]->g[a] += part[w]->g[a];
            for (int b = 0; b <= a; b++) part[0]->h[a][b] += part[w]->h[a][b];
        }
    }
}

/* Solves h x = g for a symmetric positive h (lower half given) by Cholesky's method. */
static void solve(double (*h)[P], double *x)
{
    for (int i = 0; i < P; i++) for (int j = 0; j <= i; j++) {
        double v = h[i][j];
        for (int k = 0; k < j; k++) v -= h[i][k] * h[j][k];
        h[i][j] = i == j ? sqrt(v) : v / h[j][j];
    }
    for (int i = 0; i < P; i++) { for (int k = 0; k < i; k++) x[i] -= h[i][k] * x[k]; x[i] /= h[i][i]; }
    for (int i = P; i-- > 0; )  { for (int k = i + 1; k < P; k++) x[i] -= h[k][i] * x[k]; x[i] /= h[i][i]; }
}

static double loss_at(double k) { scale = k; add_up(); return part[0]->loss / (double)part[0]->used; }

static void fit_scale(void)
{
    double low = 0.2, high = 3;
    for (int i = 0; i < 24; i++) {              /* the loss has one minimum in k */
        double a = low + (high - low) / 3, b = high - (high - low) / 3;
        if (loss_at(a) < loss_at(b)) high = b; else low = a;
    }
    scale = (low + high) / 2;
}

static void write_table(FILE *f, const int16_t t[64], const char *lead)
{
    for (int r = 0; r < 8; r++) {
        fprintf(f, "%s", r ? "             " : lead);
        for (int c = 0; c < 8; c++) fprintf(f, "%5d%s", t[r * 8 + c], r == 7 && c == 7 ? " },\n" : ",");
        if (r < 7) fputc('\n', f);
    }
}

static void write_weights(const char *path, const simon_weights_t *w)
{
    static const char *const PIECE[6] = { "pawn", "knight", "bishop", "rook", "queen", "king" };
    FILE *f = fopen(path, "w");
    if (!f) { perror(path); exit(2); }
    fprintf(f, "/* SPDX-License-Identifier: MIT\n * Copyright (c) 2026 Markus Apfelbeck\n *\n"
               " * simon_weights.c - the numbers of the evaluation.\n *\n"
               " * Written by tune/fit.c, not by hand: fitted to the results of Simon's own games.\n"
               " * No game, evaluation or table of another program went into them.\n */\n"
               "#include \"simon_weights.h\"\n\n"
               "/* The first row of each table is the first rank, seen from White. */\n"
               "const simon_weights_t simon_weights_default = {\n    .material = {");
    for (int i = 0; i < 6; i++) fprintf(f, " { %d, %d }%s", w->material[i][0], w->material[i][1], i < 5 ? "," : " },\n");
    fprintf(f, "    .square = {\n");
    for (int i = 0; i < 6; i++) {
        fprintf(f, "        { /* %s */\n", PIECE[i]);
        write_table(f, w->square[i][0], "            {");
        write_table(f, w->square[i][1], "            {");
        fprintf(f, "        },\n");
    }
    fprintf(f, "    },\n");
#define PAIRS(name, count) do { fprintf(f, "    ." #name " = {"); \
        for (int i = 0; i < count; i++) fprintf(f, " { %d, %d }%s", w->name[i][0], w->name[i][1], i < count - 1 ? "," : " },\n"); } while (0)
#define ONE(name) fprintf(f, "    ." #name " = { %d, %d },\n", w->name[0], w->name[1])
    PAIRS(mobility, 4); PAIRS(king_ring, 4);
    ONE(bishop_pair); ONE(rook_open); ONE(rook_half_open);
    ONE(pawn_isolated); ONE(pawn_doubled); ONE(pawn_connected);
    PAIRS(pawn_passed, 8);
    ONE(passed_blocked); ONE(passed_supported);
    ONE(passed_own_king); ONE(passed_enemy_king);
    ONE(threat_minor); ONE(threat_major); ONE(outpost); ONE(outpost_supported);
    ONE(shelter_missing); ONE(shelter_far); ONE(tempo);
    fprintf(f, "};\n");
    fclose(f);
}

int main(int argc, char **argv)
{
    const char *out = "simon_weights.c";
    char line[256];
    long room = 1 << 22;                        /* pages are taken only when used */
    int c;
    while ((c = getopt(argc, argv, "j:o:p:")) != -1) switch (c) {
        case 'j': workers = atoi(optarg); break;
        case 'o': out = optarg; break;
        case 'p': prior = atof(optarg); break;
        default: return 2;
    }
    if (workers < 1 || workers > MAX_WORKERS || prior <= 0) return 2;
    pos = shared((size_t)room * sizeof *pos);
    change = shared(P * sizeof *change);
    for (int w = 0; w < workers; w++) part[w] = shared(sizeof(sums));

    while (n < room && fgets(line, sizeof line, stdin)) {
        char *fen = strchr(line, '\t'), *result = fen ? strchr(fen + 1, '\t') : 0;
        if (!result) continue;
        *fen++ = 0; *result++ = 0;
        /* Endings where one side has no pawn follow rules of their own, not the weights. */
        size_t board = strcspn(fen, " ");
        if (!memchr(fen, 'P', board) || !memchr(fen, 'p', board)) continue;
        snprintf(pos[n].fen, sizeof pos[n].fen, "%s", fen);
        pos[n].result = (float)atof(result);
        pos[n].held_out = atol(line) % 10 == 9;
        n++;
    }
    fprintf(stderr, "fit: %ld positions, %d weights\n", n, P);
    if (n < 1000) return 1;
    everywhere(coefficients);
    fit_scale();
    add_up();
    printf("scale %.4f\nstart    loss %.6f  unseen %.6f  (%ld and %ld positions)\n", scale,
           part[0]->loss / (double)part[0]->used, part[0]->held_loss / (double)part[0]->held, part[0]->used, part[0]->held);

    static double x[P];
    for (int round = 1; round <= 8; round++) {
        double most = 0;
        sums *s = part[0];                      /* holds the sums at the present weights */
        for (int k = 0; k < P; k++) { s->h[k][k] += 1 / (prior * prior); x[k] = s->g[k] + change[k] / (prior * prior); }
        solve(s->h, x);
        for (int k = 0; k < P; k++) { change[k] -= x[k]; most = fmax(most, fabs(x[k])); }
        add_up();
        printf("round %d  loss %.6f  unseen %.6f  largest step %.2f\n", round,
               s->loss / (double)s->used, s->held_loss / (double)s->held, most);
        if (most < 0.05) break;
    }

    simon_weights_t w = simon_weights_default;
    for (int k = 0; k < P; k++) ((int16_t *)&w)[k] = (int16_t)lround(((int16_t *)&w)[k] + change[k]);
    write_weights(out, &w);
    return 0;
}
