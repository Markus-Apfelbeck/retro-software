/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * player.h -- whoever sits at one side of the board in a match.
 *
 * A player is named by a line of text, KIND:WHAT[,name=value...]:
 *
 *   lib:./simon.so,level=7     the engine as the firmware sees it: a library behind the C ABI
 *   uci:./engine,Hash=1        any program that speaks UCI, for an outside yardstick
 *   random:                    a legal move by lot; the floor below the lowest level
 *
 * Settings after the comma are the engine's own. Four belong to the match runner and are the
 * budget of a move: nodes=N, depth=N, millis=N, and seed=N where the player has one.
 */
#ifndef SIMON_PLAYER_H
#define SIMON_PLAYER_H

#include "rules.h"

typedef struct {
    char        move[6];    /* coordinate text, e7e8q; empty when the player gave none */
    int         score;      /* centipawns for the side to move */
    int         depth;
    uint64_t    nodes;
} answer;

typedef struct player player;

struct player {
    void  (*new_game)(player *, uint32_t seed);
    /* `line` is the game so far from the starting position, moves in coordinate text. */
    void  (*think)(player *, const char *line, const r_pos *now, answer *out);
    /* The referee has ended the game; null for players that are not asked. */
    void  (*over)(player *, const char *line, const r_pos *now, r_state verdict);
    void  (*close)(player *);
    uint32_t nodes, millis, seed;
    int   depth;
};

/* Null, with the reason on stderr, when the player cannot be had. */
player *player_open(const char *spec);

/* For the backends. */
player *player_lib(const char *path, char *settings, const player *budget);
player *player_uci(const char *path, char *settings, const player *budget);
char   *setting_next(char **settings, char **value);     /* walks name=value,name=value */

#endif
