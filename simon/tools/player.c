/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * player.c -- opening a player by its name, and the one who draws lots. See player.h.
 */
#include "player.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { player base; uint32_t state; } lots;

static void lots_new_game(player *p, uint32_t seed)
{
    ((lots *)p)->state = (seed ^ p->seed) * 2654435761u | 1u;
}

static void lots_think(player *p, const char *line, const r_pos *now, answer *out)
{
    lots *l = (lots *)p;
    r_move m[R_MAXMOVES];
    int n = r_legal(now, m);
    (void)line;
    memset(out, 0, sizeof *out);
    /* xorshift32; the high bits choose */
    l->state ^= l->state << 13; l->state ^= l->state >> 17; l->state ^= l->state << 5;
    r_to_uci(m[(uint64_t)l->state * (uint32_t)n >> 32], out->move);
    out->nodes = 1;
}

static void lots_close(player *p) { free(p); }

char *setting_next(char **settings, char **value)
{
    char *name = *settings, *end;
    if (!name || !*name) return 0;
    end = strchr(name, ',');
    if (end) *end++ = 0;
    *settings = end;
    *value = strchr(name, '=');
    if (*value) *(*value)++ = 0; else *value = name + strlen(name);
    return name;
}

player *player_open(const char *spec)
{
    static char text[1024];
    char engine[1024] = "", *path, *settings, *name, *value;
    player b = {0};
    player *made = 0;

    snprintf(text, sizeof text, "%s", spec);
    path = strchr(text, ':');
    if (!path) { fprintf(stderr, "player: KIND:WHAT expected, not \"%s\"\n", spec); return 0; }
    *path++ = 0;
    settings = strchr(path, ',');
    if (settings) *settings++ = 0;
    while ((name = setting_next(&settings, &value))) {
        uint32_t v = (uint32_t)strtoul(value, 0, 10);
        if      (!strcmp(name, "nodes"))  b.nodes = v;
        else if (!strcmp(name, "millis")) b.millis = v;
        else if (!strcmp(name, "depth"))  b.depth = (int)v;
        else if (!strcmp(name, "seed"))   b.seed = v;
        else if (!strcmp(name, "speed"))  b.speed = v;
        else if (!strcmp(name, "lag"))    b.lag = v;
        else if (!strcmp(name, "pause"))  b.pause = v;
        else if (!strcmp(name, "clock"))  sscanf(value, "%u+%u", &b.clock_ms, &b.increment_ms);
        else {
            size_t used = strlen(engine);
            snprintf(engine + used, sizeof engine - used, "%s%s=%s", used ? "," : "", name, value);
        }
    }
    if (!strcmp(text, "random")) {
        lots *l = calloc(1, sizeof *l);
        if (l) { l->base = b; l->base.new_game = lots_new_game; l->base.think = lots_think; l->base.close = lots_close; }
        return l ? &l->base : 0;
    }
    if (!b.nodes && !b.millis && !b.depth && !b.clock_ms) {
        fprintf(stderr, "player: \"%s\" has no budget (nodes=, depth=, millis= or clock=)\n", spec);
        return 0;
    }
    if (!strcmp(text, "lib")) made = player_lib(path, engine, &b);
    else if (!strcmp(text, "uci")) made = player_uci(path, engine, &b);
    else fprintf(stderr, "player: no such kind: %s\n", text);
    return made;
}
