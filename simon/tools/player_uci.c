/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * player_uci.c -- a player that is a program of its own and speaks UCI over two pipes.
 */
#include "player.h"

#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

typedef struct { player base; FILE *to, *from; pid_t pid; char path[512]; } uci;

/* Reads up to the line that begins with `word`; a program that has gone away ends the match. */
static void await(uci *u, const char *word, char *line, size_t size, void (*each)(char *, void *), void *with)
{
    while (fgets(line, (int)size, u->from)) {
        if (!strncmp(line, word, strlen(word))) return;
        if (each) each(line, with);
    }
    fprintf(stderr, "player: %s stopped answering (waiting for %s)\n", u->path, word);
    exit(3);
}

static void info(char *line, void *with)
{
    answer *a = with;
    char *t;
    if (strncmp(line, "info ", 5) || strncmp(line, "info string", 11) == 0) return;
    if ((t = strstr(line, " depth "))) a->depth = atoi(t + 7);
    if ((t = strstr(line, " nodes "))) a->nodes = strtoull(t + 7, 0, 10);
    if ((t = strstr(line, " score cp "))) a->score = atoi(t + 10);
    if ((t = strstr(line, " score mate "))) { int m = atoi(t + 12); a->score = m > 0 ? 30000 - m : -30000 - m; }
}

static void uci_new_game(player *p, uint32_t seed)
{
    uci *u = (uci *)p;
    char line[4096];
    (void)seed;
    fputs("ucinewgame\nisready\n", u->to); fflush(u->to);
    await(u, "readyok", line, sizeof line, 0, 0);
}

static void uci_think(player *p, const char *moves, const r_pos *now, answer *out)
{
    uci *u = (uci *)p;
    char line[8192];
    (void)now;
    memset(out, 0, sizeof *out);
    fprintf(u->to, "position startpos%s%s\ngo", *moves ? " moves " : "", moves);
    if (p->nodes)  fprintf(u->to, " nodes %u", p->nodes);
    if (p->depth)  fprintf(u->to, " depth %d", p->depth);
    if (p->millis) fprintf(u->to, " movetime %u", p->millis);
    fputc('\n', u->to); fflush(u->to);
    await(u, "bestmove", line, sizeof line, info, out);
    sscanf(line, "bestmove %5s", out->move);
}

static void uci_close(player *p)
{
    uci *u = (uci *)p;
    fputs("quit\n", u->to);
    fclose(u->to); fclose(u->from);
    waitpid(u->pid, 0, 0);
    free(u);
}

player *player_uci(const char *path, char *settings, const player *budget)
{
    uci *u = calloc(1, sizeof *u);
    int down[2], up[2];
    char line[8192], *name, *value;

    if (!u || pipe(down) || pipe(up)) { perror("player"); return 0; }
    signal(SIGPIPE, SIG_IGN);
    if (!(u->pid = fork())) {
        dup2(down[0], 0); dup2(up[1], 1);
        close(down[0]); close(down[1]); close(up[0]); close(up[1]);
        execl(path, path, (char *)0);
        perror(path); _exit(127);
    }
    close(down[0]); close(up[1]);
    u->base = *budget;
    u->base.new_game = uci_new_game; u->base.think = uci_think; u->base.close = uci_close;
    u->to = fdopen(down[1], "w"); u->from = fdopen(up[0], "r");
    snprintf(u->path, sizeof u->path, "%s", path);
    fputs("uci\n", u->to); fflush(u->to);
    await(u, "uciok", line, sizeof line, 0, 0);
    while ((name = setting_next(&settings, &value))) fprintf(u->to, "setoption name %s value %s\n", name, value);
    return &u->base;
}
