/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * uci_main.c -- a small UCI front end, so that Simon can be played against on a desktop. The
 * search runs in slices of a few milliseconds and stdin is looked at in between: the same
 * way in which the firmware shares its processor between the engine and everything else.
 */
#include "simon.h"

#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { SLICE_US = 5000 };

/* The working memory of the target, so that a desktop plays as the board does. */
static unsigned char arena[108 * 1024] __attribute__((aligned(16)));

static uint32_t now_us(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint32_t)((uint64_t)t.tv_sec * 1000000u + (uint64_t)t.tv_nsec / 1000u);
}

static void print_move(const op_move_t *m)
{
    printf("%s%s", m->from, m->to);
    if (m->promo) putchar(m->promo);
}

static void print_options(void)
{
    const simon_setting_t *s;
    for (int i = 0; (s = simon_setting(i)); i++) switch (s->kind) {
        case SIMON_SWITCH:
            printf("option name %s type check default %s\n", s->name, s->preset ? "true" : "false");
            break;
        case SIMON_CHOICE:
            printf("option name %s type combo default %s", s->name, s->choices[s->preset - s->min]);
            for (int32_t v = s->min; v <= s->max; v++) printf(" var %s", s->choices[v - s->min]);
            putchar('\n');
            break;
        default:
            printf("option name %s type spin default %ld min %ld max %ld\n",
                   s->name, (long)s->preset, (long)s->min, (long)s->max);
    }
}

/* setoption name NAME value VALUE; a choice may be given by its text or its number. */
static void set_option(char *line)
{
    char *name = strstr(line, "name "), *value = strstr(line, " value ");
    const simon_setting_t *s;
    if (!name || !value) return;
    *value = 0; value += 7; name += 5;
    for (int i = 0; (s = simon_setting(i)); i++) {
        int32_t v;
        char *end;
        if (strcmp(s->name, name)) continue;
        v = (int32_t)strtol(value, &end, 10);
        if (*end || end == value) {
            v = !strcmp(value, "true");
            if (s->kind == SIMON_CHOICE)
                for (v = s->min; v < s->max && strcmp(s->choices[v - s->min], value); ) v++;
        }
        if (simon_set(name, v) < 0) printf("info string %s does not take %s\n", name, value);
        return;
    }
    printf("info string no setting %s\n", name);
}

static void set_position(char *line)
{
    char *moves = strstr(line, " moves "), *fen = strstr(line, "fen ");
    if (moves) { *moves = 0; moves += 7; }
    op_engine_new_game();
    if (fen && op_engine_set_position_fen(fen + 4) < 0) { puts("info string not a position"); return; }
    for (char *t = moves ? strtok(moves, " ") : 0; t; t = strtok(0, " ")) {
        op_move_t m;
        memset(&m, 0, sizeof m);
        if (strlen(t) < 4) continue;
        memcpy(m.from, t, 2); memcpy(m.to, t + 2, 2); m.promo = t[4];
        if (simon_make_move(&m) < 0) { printf("info string illegal move %s\n", t); return; }
    }
}

static uint32_t number_after(const char *line, const char *word)
{
    const char *t = strstr(line, word);
    return t ? (uint32_t)strtoul(t + strlen(word), 0, 10) : 0;
}

static void print_info(const simon_info_t *i)
{
    printf("info depth %d seldepth %d score ", i->depth, i->seldepth);
    if (i->mate_in) printf("mate %d", i->mate_in); else printf("cp %ld", (long)i->score_cp);
    printf(" nodes %lu time %lu", (unsigned long)i->nodes, (unsigned long)(i->micros / 1000));
    if (i->micros) printf(" nps %llu", (unsigned long long)i->nodes * 1000000u / i->micros);
    if (i->pv_length) printf(" pv");
    for (int k = 0; k < i->pv_length; k++) { putchar(' '); print_move(&i->pv[k]); }
    putchar('\n');
}

/* A complete line that has arrived meanwhile, without waiting for one. */
static int line_waiting(void)
{
    struct pollfd p = { 0, POLLIN, 0 };
    return poll(&p, 1, 0) > 0;
}

/* Returns 0 when the program should end. */
static int go(const char *line)
{
    simon_limits_t lim;
    simon_info_t info;
    op_move_t m;
    char word[4096];
    int black = simon_side_to_move() == 1, r, shown = 0, stay = 1;

    memset(&lim, 0, sizeof lim);
    memset(&m, 0, sizeof m);
    lim.base.skill = SIMON_SKILL_FROM_SETTINGS;
    lim.base.max_depth = (uint16_t)number_after(line, " depth ");
    lim.base.max_millis = number_after(line, " movetime ");
    lim.max_nodes = number_after(line, " nodes ");
    lim.remaining_ms = number_after(line, black ? " btime " : " wtime ");
    lim.increment_ms = number_after(line, black ? " binc " : " winc ");
    lim.moves_to_go = (uint16_t)number_after(line, " movestogo ");
    if (strstr(line, " infinite")) lim.base.max_depth = 64;

    r = simon_begin(&lim);
    if (r == 1) while (!(r = op_engine_step(SLICE_US, &m))) {
        if (simon_info(&info) >= 0 && info.depth > shown) { shown = info.depth; print_info(&info); fflush(stdout); }
        if (!line_waiting()) continue;
        if (!fgets(word, sizeof word, stdin) || !strncmp(word, "quit", 4)) stay = 0;
        if (!strncmp(word, "isready", 7)) { puts("readyok"); fflush(stdout); continue; }
        if (!stay || !strncmp(word, "stop", 4)) { r = simon_abort(&m); break; }
    }
    if (r == 1) {
        if (simon_info(&info) >= 0) print_info(&info);
        printf("bestmove "); print_move(&m); putchar('\n');
    } else puts("bestmove 0000");
    fflush(stdout);
    return stay;
}

int main(void)
{
    char line[16384];
    setvbuf(stdin, 0, _IONBF, 0);       /* line_waiting() asks the system, not stdio */
    simon_set_clock(now_us);
    if (op_engine_init(arena, sizeof arena) < 0) { fprintf(stderr, "arena refused\n"); return 1; }
    while (fgets(line, sizeof line, stdin)) {
        line[strcspn(line, "\r\n")] = 0;
        if (!strcmp(line, "uci")) {
            printf("id name %s\nid author Markus Apfelbeck\n", op_engine_name());
            print_options();
            puts("uciok");
        } else if (!strcmp(line, "isready")) puts("readyok");
        else if (!strcmp(line, "ucinewgame")) op_engine_new_game();
        else if (!strncmp(line, "setoption ", 10)) set_option(line);
        else if (!strncmp(line, "position ", 9)) set_position(line);
        else if (!strcmp(line, "go") || !strncmp(line, "go ", 3)) { if (!go(line)) break; }
        else if (!strcmp(line, "quit")) break;
        fflush(stdout);
    }
    return 0;
}
