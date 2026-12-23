/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * match.c -- plays two players against each other and says how sure the result is.
 *
 *   match -a PLAYER -b PLAYER -o OPENINGS -g GAMES.jsonl [-n PAIRS] [-f FIRST] [-j WORKERS]
 *         [-t elo0:elo1[:alpha:beta]] [-s SEED]
 *
 * Each line of OPENINGS (coordinate moves from the starting position, anything after a tab is
 * ignored) is one pair: two games, A first with White, then with Black. No line is used twice,
 * because engines that repeat themselves would play the same game again and count it as news.
 *
 * With -t the match is a sequential test. Its bounds are written into the first line of GAMES
 * before a game is played. Pairs are judged in the order of the openings, whatever order the
 * workers finish in: short games finish first, and a test that listened to them first would be
 * biased towards whoever wins quickly.
 *
 * The referee (rules.c) checks every move and names every result. A game ends by checkmate,
 * stalemate, threefold repetition, fifty moves or dead material, and as a draw after MAX_PLIES;
 * nobody resigns and no score decides. A player with a clock (see player.h) also loses when its
 * time runs out. An illegal move loses the game and makes the whole match
 * FAULTY (exit 1), since such a result measures a bug.
 */
#include "player.h"
#include "stats.h"

#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum { MAX_PLIES = 400, MAX_WORKERS = 64, RECORD = 24576, SILENCE_S = 300 };

static const char *spec[2];
static char (*opening)[256];
static long openings;
static uint32_t seed = 1;

/* ---- one game, in a worker ---- */

static void hung(int sig)
{
    static const char why[] = "match: a player has been silent for five minutes\n";
    (void)sig;
    if (write(2, why, sizeof why - 1) < 0) _exit(4);
    _exit(3);
}

/* Plays opening `pair` with A as White (game 0) or Black (game 1); writes one JSON line. */
static int play(player *side[2], long pair, int game, char *json)
{
    static r_pos h[MAX_PLIES + 2];
    static char line[MAX_PLIES * 6 + 8];
    int score[MAX_PLIES], depth[MAX_PLIES], n = 1, half_points = 1, book;
    uint64_t nodes[2] = {0, 0}, least[2];
    char copy[256], *o = json;
    const char *end = "length";
    r_state state;
    r_move m;

    r_parse(&h[0], R_START);
    line[0] = 0;
    snprintf(copy, sizeof copy, "%s", opening[pair]);
    for (char *t = strtok(copy, " "); t; t = strtok(0, " ")) {
        if (!r_from_uci(&h[n - 1], t, &m)) { fprintf(stderr, "match: opening %ld: illegal %s\n", pair, t); _exit(2); }
        sprintf(line + strlen(line), "%s%s", n > 1 ? " " : "", t);
        h[n] = h[n - 1]; r_play(&h[n], m); n++;
    }
    book = n - 1;
    /* The seed differs from game to game but not from run to run. */
    for (int i = 0; i < 2; i++) {
        side[i]->new_game(side[i], seed * 1000003u + (uint32_t)pair * 2 + (uint32_t)game);
        least[i] = side[i]->left = (uint64_t)side[i]->clock_ms * 1000;
    }

    while ((state = r_judge(h, n)) == R_PLAYING && n <= MAX_PLIES) {
        int who = h[n - 1].black ^ game;       /* 0 = A */
        answer a;
        alarm(SILENCE_S);
        side[who]->think(side[who], line, &h[n - 1], &a);
        alarm(0);
        if (!r_from_uci(&h[n - 1], a.move, &m)) {
            char fen[96];
            r_fen(&h[n - 1], fen);
            fprintf(stderr, "match: %c plays \"%s\" in %s: ILLEGAL\n", 'A' + who, a.move, fen);
            end = "illegal";
            half_points = who ? 2 : 0;
            break;
        }
        nodes[who] += a.nodes;
        if (side[who]->clock_ms) {
            if (a.micros > side[who]->left) {
                end = "time"; half_points = who ? 2 : 0; least[who] = 0;
                break;
            }
            side[who]->left -= a.micros;
            if (side[who]->left < least[who]) least[who] = side[who]->left;
            side[who]->left += (uint64_t)side[who]->increment_ms * 1000;
        }
        score[n - 1] = a.score; depth[n - 1] = a.depth;
        sprintf(line + strlen(line), "%s%s", n > 1 ? " " : "", a.move);
        h[n] = h[n - 1]; r_play(&h[n], m); n++;
    }
    if (state != R_PLAYING) {
        end = r_state_name(state);
        for (int i = 0; i < 2; i++) if (side[i]->over) side[i]->over(side[i], line, &h[n - 1], state);
        if (state == R_CHECKMATE) half_points = h[n - 1].black ^ game ? 2 : 0;   /* the side to move is mated */
    }
    o += sprintf(o, "{\"pair\":%ld,\"game\":%d,\"a\":\"%s\",\"score\":%g,\"end\":\"%s\",\"book\":%d,\"plies\":%d,"
                 "\"nodes\":[%llu,%llu],\"least_ms\":[%llu,%llu],\"moves\":\"%s\",\"cp\":[", pair, game, game ? "black" : "white",
                 half_points / 2.0, end, book, n - 1, (unsigned long long)nodes[0], (unsigned long long)nodes[1],
                 (unsigned long long)least[0] / 1000, (unsigned long long)least[1] / 1000, line);
    for (int i = book; i < n - 1; i++) o += sprintf(o, "%s%d", i > book ? "," : "", score[i]);
    o += sprintf(o, "],\"depth\":[");
    for (int i = book; i < n - 1; i++) o += sprintf(o, "%s%d", i > book ? "," : "", depth[i]);
    sprintf(o, "]}\n");
    return half_points;
}

static void worker(volatile long *next, long last, int out)
{
    static char text[2 * RECORD];
    player *side[2] = { player_open(spec[0]), player_open(spec[1]) };
    if (!side[0] || !side[1]) _exit(2);
    signal(SIGALRM, hung);
    for (long pair; (pair = __sync_fetch_and_add(next, 1)) < last; ) {
        size_t size = 0, done = 0;
        /* The parent reads "PAIR HALFPOINTS", then the two records. */
        int first = play(side, pair, 0, text), second = play(side, pair, 1, text + strlen(text));
        char head[64];
        int len = snprintf(head, sizeof head, "%ld %d\n", pair, first + second);
        size = strlen(text);
        if (write(out, head, (size_t)len) != len) _exit(4);
        while (done < size) {
            ssize_t w = write(out, text + done, size - done);
            if (w <= 0) _exit(4);
            done += (size_t)w;
        }
    }
    side[0]->close(side[0]); side[1]->close(side[1]);
    _exit(0);
}

/* ---- the parent ---- */

typedef struct { int points; char *text; } finished;

static void load_openings(const char *path)
{
    FILE *f = fopen(path, "r");
    char line[1024];
    long room = 0;
    if (!f) { perror(path); exit(2); }
    while (fgets(line, sizeof line, f)) {
        line[strcspn(line, "\t\r\n")] = 0;
        if (line[0] == '#') continue;
        if (openings == room) {
            room = room ? 2 * room : 1024;
            opening = realloc(opening, (size_t)room * sizeof *opening);
            if (!opening) { perror("match"); exit(2); }
        }
        if (strlen(line) >= sizeof *opening) { fprintf(stderr, "match: opening too long: %s\n", line); exit(2); }
        strcpy(opening[openings++], line);
    }
    fclose(f);
}

static void report(const char *when, const pairs *p, double elo0, double elo1, int test)
{
    estimate e = judge_pairs(p);
    printf("%s %ld pairs  score %.2f %%  Elo %+.1f [%+.1f, %+.1f]  pairs 0:%ld 1/2:%ld 1:%ld 3/2:%ld 2:%ld",
           when, e.n, 100 * e.score, e.elo, e.low, e.high,
           p->count[0], p->count[1], p->count[2], p->count[3], p->count[4]);
    if (test) printf("  llr %.2f", llr_of(p, elo0, elo1));
    puts(""); fflush(stdout);
}

int main(int argc, char **argv)
{
    const char *games = 0, *lines = 0, *verdict = 0;
    long first = 0, count = 0;
    int workers = 1, test = 0, c, open_pipes, faults = 0;
    double elo0 = 0, elo1 = 0, alpha = 0.05, beta = 0.05, lower, upper;

    while ((c = getopt(argc, argv, "a:b:o:g:n:f:j:t:s:")) != -1) switch (c) {
        case 'a': spec[0] = optarg; break;
        case 'b': spec[1] = optarg; break;
        case 'o': lines = optarg; break;
        case 'g': games = optarg; break;
        case 'n': count = atol(optarg); break;
        case 'f': first = atol(optarg); break;
        case 'j': workers = atoi(optarg); break;
        case 's': seed = (uint32_t)strtoul(optarg, 0, 10); break;
        case 't': test = sscanf(optarg, "%lf:%lf:%lf:%lf", &elo0, &elo1, &alpha, &beta) >= 2; if (test) break; /* fall through */
        default: fprintf(stderr, "see the head of match.c for the usage\n"); return 2;
    }
    if (!spec[0] || !spec[1] || !lines || !games || workers < 1 || workers > MAX_WORKERS) {
        fprintf(stderr, "match: -a, -b, -o and -g are needed, -j is 1..%d\n", MAX_WORKERS);
        return 2;
    }
    load_openings(lines);
    if (!count) count = openings - first;
    if (first < 0 || first + count > openings) { fprintf(stderr, "match: only %ld openings\n", openings); return 2; }
    lower = log(beta / (1 - alpha)); upper = log((1 - beta) / alpha);

    FILE *out = fopen(games, "w");
    if (!out) { perror(games); return 2; }
    fprintf(out, "{\"match\":{\"a\":\"%s\",\"b\":\"%s\",\"openings\":\"%s\",\"first\":%ld,\"pairs\":%ld,\"seed\":%u",
            spec[0], spec[1], lines, first, count, seed);
    if (test) fprintf(out, ",\"test\":{\"elo0\":%g,\"elo1\":%g,\"alpha\":%g,\"beta\":%g,\"lower\":%.4f,\"upper\":%.4f}",
                      elo0, elo1, alpha, beta, lower, upper);
    fprintf(out, "}}\n"); fflush(out);

    long *next = mmap(0, sizeof *next, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANON, -1, 0);
    finished *done = calloc((size_t)count, sizeof *done);
    struct pollfd fd[MAX_WORKERS];
    FILE *from[MAX_WORKERS];
    pid_t pid[MAX_WORKERS];
    if (next == MAP_FAILED || !done) { perror("match"); return 2; }
    *next = first;
    for (int w = 0; w < workers; w++) {
        int p[2];
        if (pipe(p)) { perror("match"); return 2; }
        fflush(0);
        if (!(pid[w] = fork())) { close(p[0]); worker(next, first + count, p[1]); }
        close(p[1]);
        fd[w].fd = p[0]; fd[w].events = POLLIN;
        from[w] = fdopen(p[0], "r");
        setvbuf(from[w], 0, _IONBF, 0);     /* poll() must not miss what stdio has already taken */
    }

    pairs score = {{0}};
    long judged = 0, on_time = 0;
    time_t begun = time(0);
    for (open_pipes = workers; open_pipes && !verdict && judged < count; ) {
        if (poll(fd, (nfds_t)workers, -1) < 0) continue;
        for (int w = 0; w < workers && !verdict; w++) {
            static char record[2 * RECORD];
            long pair; int points; size_t used = 0;
            if (fd[w].fd < 0 || !(fd[w].revents & (POLLIN | POLLHUP))) continue;
            if (!fgets(record, sizeof record, from[w]) || sscanf(record, "%ld %d", &pair, &points) != 2) {
                int status;
                waitpid(pid[w], &status, 0);
                if (status) { fprintf(stderr, "match: worker %d ended with status %d\n", w, status); faults++; }
                fd[w].fd = -1; pid[w] = 0; open_pipes--;
                continue;
            }
            for (int g = 0; g < 2; g++) {
                if (!fgets(record + used, (int)(sizeof record - used), from[w])) break;
                used += strlen(record + used);
            }
            done[pair - first].points = points;
            done[pair - first].text = strdup(record);
            while (judged < count && done[judged].text) {
                finished *f = &done[judged++];
                fputs(f->text, out);
                faults += strstr(f->text, "\"end\":\"illegal\"") != 0;
                for (char *t = f->text; (t = strstr(t, "\"end\":\"time\"")); t++) on_time++;
                free(f->text); f->text = 0;
                score.count[f->points]++;
                if (judged % 100 == 0) { report("...", &score, elo0, elo1, test); fflush(out); }
                if (!test) continue;
                double llr = llr_of(&score, elo0, elo1);
                if (llr >= upper) verdict = "PASSED: A is better";
                if (llr <= lower) verdict = "FAILED: the gain is not there";
                if (verdict) break;
            }
        }
    }
    for (int w = 0; w < workers; w++) if (pid[w]) { kill(pid[w], verdict ? SIGTERM : 0); waitpid(pid[w], 0, 0); }
    fclose(out);
    printf("A %s\nB %s\n", spec[0], spec[1]);
    report("RESULT", &score, elo0, elo1, test);
    if (test) printf("TEST [%g, %g] bounds %.2f %.2f: %s\n", elo0, elo1, lower, upper, verdict ? verdict : "no decision");
    if (on_time) printf("LOST ON TIME: %ld games\n", on_time);
    printf("time %ld s, %d workers\n", (long)(time(0) - begun), workers);
    if (faults || (!verdict && judged < count)) { printf("FAULTY: %d faults, %ld of %ld pairs\n", faults, judged, count); return 1; }
    return 0;
}
