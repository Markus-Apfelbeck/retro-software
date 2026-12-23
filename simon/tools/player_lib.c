/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * player_lib.c -- a player that is the engine itself, loaded as a library and used only through
 * the C ABI, exactly as the firmware uses it. What a match measures is therefore what the
 * board will play, apart from the budget of a move.
 *
 * The engine is one instance per program. Two versions, or one version at two levels, still
 * play in one process, because every player loads a copy of its library file under a name of
 * its own.
 *
 * Settings besides the engine's own: arena=BYTES (default 131072, the target of the contract),
 * bookfile=FILE (the bytes of an opening book).
 */
#include "player.h"
#include "simon.h"

#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define ABI(X) \
    X(op_engine_init) X(op_engine_new_game) X(op_engine_step) X(simon_begin) X(simon_make_move) \
    X(simon_state) X(simon_get_fen) X(simon_info) X(simon_set)

typedef struct {
    player base;
    void  *handle, *arena;
    size_t given;                   /* characters of the game's line the engine has been told */
#define FIELD(name) __typeof__(&name) name;
    ABI(FIELD)
#undef FIELD
} lib;

static void fault(const char *what, const char *detail)
{
    fprintf(stderr, "player: %s: %s\n", what, detail);
    exit(3);
}

static void *open_copy(const char *path)
{
    const char *dir = getenv("TMPDIR");
    char name[512], buffer[65536];
    size_t n;
    FILE *in = fopen(path, "rb"), *out;
    int fd;
    void *h;
    if (!in) { perror(path); return 0; }
    snprintf(name, sizeof name, "%s/simon-player-XXXXXX", dir ? dir : "/tmp");
    fd = mkstemp(name);
    if (fd < 0 || !(out = fdopen(fd, "wb"))) { perror(name); fclose(in); return 0; }
    while ((n = fread(buffer, 1, sizeof buffer, in))) fwrite(buffer, 1, n, out);
    fclose(in); fclose(out);
    h = dlopen(name, RTLD_NOW | RTLD_LOCAL);
    if (!h) fprintf(stderr, "player: %s\n", dlerror());
    unlink(name);                   /* the mapping stays */
    return h;
}

static void lib_new_game(player *p, uint32_t seed)
{
    lib *l = (lib *)p;
    int32_t s = (int32_t)((seed ^ p->seed) & 0x7fffffff);
    /* To the engine 0 means "another seed every time", which no match can repeat. */
    if (l->simon_set("seed", s ? s : 1) < 0) fault("setting refused", "seed");
    l->op_engine_new_game();
    l->given = 0;
}

/* Tells the engine the moves it has not heard of. Its board and its opinion on whether the
 * game is over must then be those of the referee. */
static void follow(lib *l, const char *line, const r_pos *now, r_state verdict)
{
    char ours[96], theirs[96];
    while (line[l->given]) {
        const char *t = line + l->given;
        size_t n = strcspn(t, " ");
        if (!n) { l->given++; continue; }
        op_move_t m;
        memset(&m, 0, sizeof m);
        memcpy(m.from, t, 2); memcpy(m.to, t + 2, 2);
        m.promo = n > 4 ? t[4] : 0;
        int r = l->simon_make_move(&m);
        if (r < 0) {
            fprintf(stderr, "player: %.*s refused with %d\n", (int)n, t, r);
            fault("the engine refuses a legal move of", line);
        }
        l->given += n;
    }
    r_fen(now, ours);
    if (l->simon_get_fen(theirs, sizeof theirs) < 0) fault("no FEN after", line);
    /* Board, side and castling rights; the en passant square is a matter of convention. */
    size_t same = strcspn(ours, " ");
    same += 3 + strcspn(ours + same + 3, " ") + 1;
    if (strncmp(ours, theirs, same)) { fprintf(stderr, "referee %s\nengine  %s\n", ours, theirs); fault("boards differ after", line); }
    /* The two enumerations name the same things in the same order. */
    if (l->simon_state() != (int)verdict) {
        fprintf(stderr, "referee: %s, engine: state %d\n", r_state_name(verdict), l->simon_state());
        fault("disagreement about the end after", line);
    }
}

static void lib_think(player *p, const char *line, const r_pos *now, answer *out)
{
    lib *l = (lib *)p;
    simon_limits_t lim;
    simon_info_t info;
    op_move_t m;
    int r;

    memset(out, 0, sizeof *out);
    follow(l, line, now, R_PLAYING);
    memset(&lim, 0, sizeof lim);
    memset(&m, 0, sizeof m);
    lim.base.max_depth = (uint16_t)p->depth;
    lim.base.max_millis = p->millis;
    lim.base.skill = SIMON_SKILL_FROM_SETTINGS;
    lim.max_nodes = p->nodes;
    if (l->simon_begin(&lim) != 1) return;
    while (!(r = l->op_engine_step(1000000, &m))) { }
    if (r != 1 || l->simon_info(&info) < 0) return;
    snprintf(out->move, sizeof out->move, "%.2s%.2s", m.from, m.to);
    out->move[4] = m.promo;
    out->score = info.score_cp;
    out->depth = info.depth;
    out->nodes = info.nodes;
}

static void lib_over(player *p, const char *line, const r_pos *now, r_state verdict)
{
    follow((lib *)p, line, now, verdict);
}

static void lib_close(player *p)
{
    lib *l = (lib *)p;
    dlclose(l->handle);
    free(l->arena);
    free(l);
}

static void give_book(lib *l, const char *path)
{
    /* The bytes belong to the caller for as long as the engine lives, as in flash. */
    int (*set_book)(const uint8_t *, size_t);
    FILE *f = fopen(path, "rb");
    uint8_t *bytes = malloc(1 << 20);
    size_t n;
    *(void **)&set_book = dlsym(l->handle, "simon_set_book");
    if (!f || !bytes || !set_book) fault("no book", path);
    n = fread(bytes, 1, 1 << 20, f);
    fclose(f);
    if (set_book(bytes, n) < 0) fault("the engine refuses the book", path);
}

player *player_lib(const char *path, char *settings, const player *budget)
{
    lib *l = calloc(1, sizeof *l);
    char *rest = settings, *name, *value, copy[1024];
    size_t arena = 131072;

    if (!l || !(l->handle = open_copy(path))) { free(l); return 0; }
    /* POSIX: an object pointer from dlsym may be stored into a function pointer like this. */
#define LOAD(name) if (!(*(void **)&l->name = dlsym(l->handle, #name))) fault("missing in the library", #name);
    ABI(LOAD)
#undef LOAD
    l->base = *budget;
    l->base.new_game = lib_new_game; l->base.think = lib_think;
    l->base.over = lib_over; l->base.close = lib_close;

    snprintf(copy, sizeof copy, "%s", settings);
    for (rest = copy; (name = setting_next(&rest, &value)); ) if (!strcmp(name, "arena")) arena = strtoul(value, 0, 10);
    l->arena = malloc(arena);
    if (!l->arena || l->op_engine_init(l->arena, arena) < 0) fault("the engine refuses its arena", path);
    for (rest = settings; (name = setting_next(&rest, &value)); ) {
        if (!strcmp(name, "arena")) continue;
        if (!strcmp(name, "bookfile")) give_book(l, value);
        else if (l->simon_set(name, (int32_t)strtol(value, 0, 10)) < 0) fault("the engine does not take the setting", name);
    }
    return &l->base;
}
