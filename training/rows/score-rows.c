/*
 * score-rows.c -- gives rows without a score the score of a UCI engine, and keeps the quiet ones.
 *
 *   cc -O2 -std=gnu99 -o score-rows score-rows.c
 *   score-rows ENGINE LIMIT IN.bin OUT.bin [FIRST COUNT]      LIMIT: "nodes 5000", "depth 5"
 *
 * ENGINE is a path or a name that the shell would find. OUT.bin appears only when all is done; until then it is called OUT.bin.part. A row knows neither
 * castling nor en passant rights, so the engine is asked without them.
 *
 * The engine is a separate program behind two pipes; nothing of it is in here. One process, one thread, started afresh for every call, so that OUT depends
 * on nothing but the arguments. To use several processor cores, give each call its own FIRST and COUNT and join the files in order.
 *
 * Left out: positions in check, positions whose best move captures or promotes, scores of 1,500 centipawns and more, mates. A network that is asked only when
 * the captures are over must not learn what a capture brings. About half of the positions out of a search go this way.
 *
 * SPDX-License-Identifier: MIT
 */
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

typedef unsigned char U8;
static FILE *to, *from;
static char line[65536];

static int start(const char *path)
{
    int a[2], b[2];
    if (pipe(a) || pipe(b))
        return 1;
    if (!fork()) {
        dup2(a[0], 0);
        dup2(b[1], 1);
        close(a[0]), close(a[1]), close(b[0]), close(b[1]);
        execlp(path, path, (char *)0);
        _exit(127);
    }
    close(a[0]);
    close(b[1]);
    to = fdopen(a[1], "w");
    from = fdopen(b[0], "r");
    return !to || !from;
}

static void ended(void)
{
    fprintf(stderr, "score-rows: the engine did not start, or has ended; no complete file was written\n");
    exit(3);
}

static void await(const char *word)
{
    fflush(to);
    do
        if (!fgets(line, sizeof line, from))
            ended();
    while (strncmp(line, word, strlen(word)));
}

/* The board, a1 first, and the FEN. */
static void fen(const U8 *r, char *board, char *o)
{
    int s, n = 0, rank, file, gap;
    memset(board, 0, 64);
    for (s = 0; s < 64; s++)
        if (r[s >> 3] >> (s & 7) & 1) {
            board[s] = "PNBRQKpnbrqk"[r[8 + (n >> 1)] >> (n & 1 ? 4 : 0) & 15];
            n++;
        }
    for (rank = 7; rank >= 0; rank--) {
        for (gap = file = 0; file < 8; file++)
            if (board[8 * rank + file]) {
                if (gap)
                    *o++ = (char)('0' + gap);
                gap = 0;
                *o++ = board[8 * rank + file];
            } else
                gap++;
        if (gap)
            *o++ = (char)('0' + gap);
        *o++ = rank ? '/' : ' ';
    }
    strcpy(o, r[27] ? "b - - 0 1" : "w - - 0 1");
}

static int attacked(const char *b, int s, int black)            /* is square s attacked by Black, or by White? */
{
    static const int kn[8][2] = { { 1, 2 }, { 2, 1 }, { 2, -1 }, { 1, -2 }, { -1, -2 }, { -2, -1 }, { -2, 1 }, { -1, 2 } };
    int f = s & 7, r = s >> 3, d, k, x, y;
    char low = black ? 32 : 0;
#define AT(X, Y) ((X) < 0 || (X) > 7 || (Y) < 0 || (Y) > 7 ? 0 : b[8 * (Y) + (X)])
    for (d = 0; d < 8; d++)
        if (AT(f + kn[d][0], r + kn[d][1]) == ('N' | low))
            return 1;
    y = black ? r + 1 : r - 1;
    if (AT(f - 1, y) == ('P' | low) || AT(f + 1, y) == ('P' | low))
        return 1;
    for (d = 0; d < 9; d++)
        for (k = 1; d != 4 && k < 8; k++) {
            char c;
            x = f + k * (d % 3 - 1);
            y = r + k * (d / 3 - 1);
            if (x < 0 || x > 7 || y < 0 || y > 7)
                break;
            if (!(c = b[8 * y + x]))
                continue;
            if (c == ('Q' | low) || (k == 1 && c == ('K' | low)) || c == ((d & 1 ? 'R' : 'B') | low))
                return 1;
            break;
        }
    return 0;
}

int main(int argc, char **v)
{
    long first = argc == 7 ? atol(v[5]) : 0, count = argc == 7 ? atol(v[6]) : -1, i, kept = 0, check = 0, tactical = 0, decided = 0;
    U8 r[32];
    char board[64], text[128], part[1024];
    FILE *in, *out;
    if ((argc != 5 && argc != 7) || !(in = fopen(v[3], "rb")) || snprintf(part, sizeof part, "%s.part", v[4]) >= (int)sizeof part || !(out = fopen(part, "wb")) || start(v[1])) {
        fprintf(stderr, "usage: score-rows ENGINE LIMIT IN.bin OUT.bin [FIRST COUNT]\n");
        return 2;
    }
    signal(SIGPIPE, SIG_IGN);
    fseek(in, 32 * first, SEEK_SET);
    fputs("uci\n", to);
    await("uciok");
    fputs("ucinewgame\nisready\n", to);
    await("readyok");
    for (i = 0; i != count && fread(r, 32, 1, in) == 1; i++) {
        int score = 0, known = 0, s;
        fen(r, board, text);
        for (s = 0; s < 64 && board[s] != (r[27] ? 'k' : 'K'); s++)
            ;
        if (s == 64)
            return 5;
        if (attacked(board, s, !r[27])) {
            check++;
            continue;
        }
        fprintf(to, "position fen %s\ngo %s\n", text, v[2]);
        fflush(to);
        for (;;) {
            char *p;
            if (!fgets(line, sizeof line, from))
                ended();
            if (!strncmp(line, "bestmove ", 9))
                break;
            if (!(p = strstr(line, " score ")) || strstr(line, "bound"))
                continue;
            known = sscanf(p, " score cp %d", &score) == 1;
        }
        {
            int a = line[9] - 'a' + 8 * (line[10] - '1'), b = line[11] - 'a' + 8 * (line[12] - '1');
            if (a < 0 || a > 63 || b < 0 || b > 63) {
                decided++;
                continue;
            }
            if (board[b] || (line[13] >= 'a' && line[13] <= 'z') || ((board[a] | 32) == 'p' && ((a ^ b) & 7))) {
                tactical++;
                continue;
            }
        }
        if (!known || score >= 1500 || score <= -1500) {
            decided++;
            continue;
        }
        r[24] = (U8)(score & 255);
        r[25] = (U8)(score >> 8 & 255);
        if (fwrite(r, 32, 1, out) != 1)
            return 6;
        kept++;
    }
    fputs("quit\n", to);
    fclose(to);
    wait(0);
    printf("rows %ld: in check %ld, capture or promotion best %ld, decided %ld; kept %ld\n", i, check, tactical, decided, kept);
    return fclose(out) != 0 || !kept || rename(part, v[4]) != 0;
}
