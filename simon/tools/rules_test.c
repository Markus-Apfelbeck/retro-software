/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * rules_test.c -- is the referee right? The perft counts are the published ones of the usual
 * test positions; the ends of games are positions whose verdict is plain from the laws.
 */
#include "rules.h"

#include <stdio.h>
#include <string.h>

static int failed;
static void check(int ok, const char *what) { if (!ok) failed++, printf("FAILED  %s\n", what); }

static r_state judge_line(const char *fen, const char *line)
{
    static r_pos h[512];
    char copy[2048];
    int n = 1;
    check(!r_parse(&h[0], fen), fen);
    snprintf(copy, sizeof copy, "%s", line);
    for (char *t = strtok(copy, " "); t; t = strtok(0, " ")) {
        r_move m;
        if (!r_from_uci(&h[n - 1], t, &m)) { check(0, t); return R_PLAYING; }
        h[n] = h[n - 1]; r_play(&h[n], m); n++;
    }
    return r_judge(h, n);
}

int main(void)
{
    static const struct { const char *fen; int depth; uint64_t count; } PERFT[] = {
        { R_START, 4, 197281 },
        { "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862 },
        { "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 5, 674624 },
        { "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 4, 422333 },
        { "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379 },
        { "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", 3, 89890 },
    };
    for (size_t i = 0; i < sizeof PERFT / sizeof *PERFT; i++) {
        r_pos p;
        char fen[96];
        check(!r_parse(&p, PERFT[i].fen), PERFT[i].fen);
        r_fen(&p, fen);
        check(!strcmp(fen, PERFT[i].fen), "FEN written back as it was read");
        check(r_perft(&p, PERFT[i].depth) == PERFT[i].count, PERFT[i].fen);
    }
    check(judge_line(R_START, "f2f3 e7e5 g2g4 d8h4") == R_CHECKMATE, "the shortest mate");
    check(judge_line("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1", "") == R_STALEMATE, "stalemate");
    check(judge_line(R_START, "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1") == R_PLAYING, "twice only");
    check(judge_line(R_START, "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8") == R_REPETITION, "three times");
    /* After e2e4 no black pawn can take en passant, so the position does occur three times. */
    check(judge_line(R_START, "e2e4 g8f6 g1f3 f6g8 f3g1 g8f6 g1f3 f6g8 f3g1") == R_REPETITION,
          "an en passant square without a pawn to use it");
    /* Here one can: the first occurrence is another position, and two are not enough. */
    check(judge_line("4k3/8/8/8/3p4/8/4P3/4K3 w - - 0 1",
                     "e2e4 e8e7 e1e2 e7e8 e2e1 e8e7 e1e2 e7e8 e2e1") == R_PLAYING, "a usable en passant square");
    /* The rook goes out and back: the king may no longer castle, so the start does not count. */
    check(judge_line("r3k3/8/8/8/8/8/8/4K2R w Kq - 0 1",
                     "h1g1 a8b8 g1h1 b8a8 h1g1 a8b8 g1h1 b8a8") == R_PLAYING, "castling rights lost");
    check(judge_line("4k3/8/8/8/8/8/8/R3K3 w - - 99 80", "a1a2") == R_FIFTY, "fifty moves");
    check(judge_line("6k1/8/6K1/8/8/8/8/R7 w - - 99 80", "a1a8") == R_CHECKMATE, "mate goes before fifty moves");
    check(judge_line("4k3/8/8/8/8/8/8/2B1K3 w - - 0 1", "") == R_MATERIAL, "king and bishop");
    check(judge_line("4kb2/8/8/8/8/8/8/2B1K3 w - - 0 1", "") == R_MATERIAL, "bishops on one colour");
    check(judge_line("2b1k3/8/8/8/8/8/8/2B1K3 w - - 0 1", "") == R_PLAYING, "bishops on both colours");
    check(judge_line("4k3/8/8/8/8/8/8/1NN1K3 w - - 0 1", "") == R_PLAYING, "two knights");

    r_pos p; r_move m; char san[12];
    r_parse(&p, "4k3/8/8/8/8/2N5/8/N3K1N1 w - - 0 1");
    r_from_uci(&p, "g1e2", &m); r_to_san(&p, m, san); check(!strcmp(san, "Nge2"), san);
    r_parse(&p, "4k3/P7/8/8/8/8/8/R3K2R w KQ - 0 1");
    r_from_uci(&p, "a7a8q", &m); r_to_san(&p, m, san); check(!strcmp(san, "a8=Q+"), san);
    r_from_uci(&p, "e1c1", &m); r_to_san(&p, m, san); check(!strcmp(san, "O-O-O"), san);
    check(!r_from_uci(&p, "a7a8", &m), "a promotion needs its piece");

    printf("referee: %s\n", failed ? "FAULTY" : "all checks hold");
    return failed != 0;
}
