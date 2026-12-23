/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * mistakes.c -- what does a level do wrong, and how does it look to the person opposite?
 *
 *   mistakes -e JUDGE [-n GAMES] [-p FILE.pgn] < games.jsonl
 *
 * Every move of both players is put before a judge, the full engine with a larger budget (a
 * player as in player.h, e.g. lib:build/simon-now.so,nodes=20000). Every position of the game is
 * searched once. What a move costs is the value of the position before it less that of the
 * position after it, both seen by the player who moved; the judge's own move costs nothing. A
 * move that costs MISTAKE or more is sorted by what a person would say about it:
 *
 *   mate missed      the judge mates, the move does not
 *   walks into mate  after the move the other side mates
 *   capture missed   the judge's move takes something, the move played does not take there
 *   leaves hanging   the best answer to the move is a capture
 *   other            a loss that takes longer to show
 *
 * Moves in games that are decided anyway (the judge sees DECIDED or more for either side) are
 * counted apart: careless play in a won game is no measure of strength.
 */
#include "../tools/player.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum { MISTAKE = 150, DECIDED = 700, MATE_SEEN = 25000, KINDS = 5 };
static const char *const KIND[KINDS] = { "mate missed", "walks into mate", "capture missed", "leaves hanging", "other" };

enum { MAX_PLIES = 512 };

typedef struct {
    char   name[24];
    long   moves;               /* in games not yet decided */
    long   mistakes[KINDS];
    long   chances, taken;      /* the judge's move wins material by a capture; it was played */
    double cost;
} account;

static account who[64];
static int     accounts;

static account *account_of(const char *spec)
{
    char name[24] = "full";
    const char *t = strstr(spec, "level=");
    if (t) snprintf(name, sizeof name, "level %d", atoi(t + 6));
    if (!strncmp(spec, "random:", 7)) strcpy(name, "lots");
    for (int i = 0; i < accounts; i++) if (!strcmp(who[i].name, name)) return &who[i];
    strcpy(who[accounts].name, name);
    return &who[accounts++];
}

static int clamp(int v, int bound) { return v > bound ? bound : v < -bound ? -bound : v; }

static int takes(const r_pos *p, r_move m)
{
    return p->sq[(int)m.to] != 0 || (m.to == p->ep && (p->sq[(int)m.from] | 32) == 'p');
}

static int kind_of(const r_pos *before, r_move best, r_move played, int value, int value_after,
                   const r_pos *after, r_move answer)
{
    if (value > MATE_SEEN) return 0;
    if (value_after > MATE_SEEN) return 1;
    if (takes(before, best) && best.to != played.to) return 2;
    if (takes(after, answer)) return 3;
    return 4;
}

/* The game as the referee and the judge see it. */
static r_pos  pos[MAX_PLIES + 1];
static r_move played[MAX_PLIES], best[MAX_PLIES + 1];
static int    value[MAX_PLIES + 1];         /* for the side to move there */

static void look_at_all(player *judge, char *moves, int *plies)
{
    static char line[MAX_PLIES * 6];
    int n = 0;
    line[0] = 0;
    r_parse(&pos[0], R_START);
    judge->new_game(judge, 1);
    for (char *t = strtok(moves, " "); ; t = strtok(0, " ")) {
        r_state s = r_judge(pos, n + 1);
        if (s == R_PLAYING) {
            answer a;
            judge->think(judge, line, &pos[n], &a);
            if (!r_from_uci(&pos[n], a.move, &best[n])) { fprintf(stderr, "mistakes: the judge plays \"%s\"\n", a.move); exit(1); }
            value[n] = a.score;
        } else value[n] = s == R_CHECKMATE ? -30000 : 0;
        if (!t || n == MAX_PLIES) break;
        if (!r_from_uci(&pos[n], t, &played[n])) { fprintf(stderr, "mistakes: illegal %s\n", t); exit(1); }
        pos[n + 1] = pos[n];
        r_play(&pos[n + 1], played[n]);
        size_t used = strlen(line);
        snprintf(line + used, sizeof line - used, "%s%s", used ? " " : "", t);
        n++;
    }
    *plies = n;
}

int main(int argc, char **argv)
{
    static char line[65536];
    char spec[2][512] = {"", ""};
    const char *judge_spec = 0, *pgn_path = 0;
    long games = 1L << 30;
    int c;
    while ((c = getopt(argc, argv, "e:n:p:")) != -1) {
        if (c == 'e') judge_spec = optarg;
        if (c == 'n') games = atol(optarg);
        if (c == 'p') pgn_path = optarg;
    }
    player *judge = judge_spec ? player_open(judge_spec) : 0;
    FILE *pgn = pgn_path ? fopen(pgn_path, "w") : 0;
    if (!judge || (pgn_path && !pgn)) {
        fprintf(stderr, "usage: mistakes -e JUDGE [-n games] [-p out.pgn] < games.jsonl\n");
        return 2;
    }

    while (fgets(line, sizeof line, stdin)) {
        char *a = strstr(line, "\"a\":\"");
        if (!strncmp(line, "{\"match\"", 8)) {
            sscanf(a, "\"a\":\"%511[^\"]", spec[0]);
            sscanf(strstr(line, "\"b\":\""), "\"b\":\"%511[^\"]", spec[1]);
            continue;
        }
        if (games-- <= 0) break;
        int a_black = !strncmp(a + 5, "black", 5), book = atoi(strstr(line, "\"book\":") + 7), plies;
        double score = atof(strstr(line, "\"score\":") + 8);
        account *side[2] = { account_of(spec[a_black]), account_of(spec[!a_black]) };
        char *end = strstr(line, "\"end\":\"") + 7, *moves = strstr(line, "\"moves\":\"") + 9;
        const char *result = score == 0.5 ? "1/2-1/2" : (score > 0.5) == !a_black ? "1-0" : "0-1";
        end[strcspn(end, "\"")] = 0; moves[strcspn(moves, "\"")] = 0;
        look_at_all(judge, moves, &plies);

        if (pgn) fprintf(pgn, "[White \"Simon, %s\"]\n[Black \"Simon, %s\"]\n[Result \"%s\"]\n[Termination \"%s\"]\n\n",
                         side[0]->name, side[1]->name, result, end);
        for (int i = 0; i < plies; i++) {
            account *w = side[pos[i].black];
            int cost = 0, kind = -1, same = best[i].from == played[i].from && best[i].to == played[i].to;
            if (i >= book) {
                if (!same) cost = clamp(value[i], 1000) - clamp(-value[i + 1], 1000);
                if (cost < 0) cost = 0;
                if (cost >= MISTAKE)
                    kind = kind_of(&pos[i], best[i], played[i], value[i], value[i + 1], &pos[i + 1], best[i + 1]);
                if (abs(value[i]) < DECIDED || kind == 0) {
                    w->moves++;
                    w->cost += cost;
                    if (kind >= 0) w->mistakes[kind]++;
                    if (takes(&pos[i], best[i]) && value[i] > 0) { w->chances++; w->taken += same; }
                }
            }
            if (pgn) {
                char san[12];
                r_to_san(&pos[i], played[i], san);
                if (!pos[i].black) fprintf(pgn, "%d. ", i / 2 + 1);
                fprintf(pgn, "%s%s", san, kind >= 0 ? cost >= 300 ? "??" : "?" : "");
                if (kind >= 0) {
                    r_to_san(&pos[i], best[i], san);
                    fprintf(pgn, " {%s; %s was better}%s", KIND[kind], san, pos[i].black || i + 1 == plies ? "" : " ");
                    if (!pos[i].black && i + 1 < plies) fprintf(pgn, "%d...", i / 2 + 1);
                }
                fputc(i % 10 == 9 ? '\n' : ' ', pgn);
            }
        }
        if (pgn) fprintf(pgn, "%s\n\n", result);
    }
    printf("%-9s %7s %9s %8s", "player", "moves", "cost/move", "capture");
    for (int k = 0; k < KINDS; k++) printf(" %16s", KIND[k]);
    puts("\n(cost in hundredths of a pawn; capture = the good capture on the board was made; mistakes in 40 moves)");
    for (int i = 0; i < accounts; i++) {
        account *w = &who[i];
        double m = w->moves ? (double)w->moves : 1;
        printf("%-9s %7ld %9.1f %6.0f %%", w->name, w->moves, w->cost / m, w->chances ? 100.0 * (double)w->taken / (double)w->chances : 0);
        for (int k = 0; k < KINDS; k++) printf(" %16.2f", 40 * (double)w->mistakes[k] / m);
        puts("");
    }
    if (pgn) fclose(pgn);
    judge->close(judge);
    return 0;
}
