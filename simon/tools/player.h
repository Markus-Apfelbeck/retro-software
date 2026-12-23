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
 * Settings after the comma are the engine's own, except those that belong to the match runner:
 * the budget of a move, nodes=N, depth=N or millis=N; seed=N; and a chess clock,
 *
 *   clock=BASE+INC             milliseconds for the whole game and added after each move
 *   speed=N                    the player's processor, simulated: N positions a millisecond
 *   lag=N                      microseconds each move costs that the engine does not see
 *   pause=N                    now and then the processor is away for up to N microseconds
 *
 * With speed= time is computed and not measured. The engine reads a clock that runs as it would
 * on a processor of that speed, so a game with a clock takes no longer than any other, does not
 * depend on what else the computer does, and comes out the same every time.
 */
#ifndef SIMON_PLAYER_H
#define SIMON_PLAYER_H

#include "rules.h"

typedef struct {
    char        move[6];    /* coordinate text, e7e8q; empty when the player gave none */
    int         score;      /* centipawns for the side to move */
    int         depth;
    uint64_t    nodes;
    uint64_t    micros;     /* time used, as the chess clock counts it */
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
    uint32_t clock_ms, increment_ms;        /* 0, 0 = no chess clock */
    uint32_t speed, lag, pause;
    uint64_t left;                          /* on the chess clock, microseconds; kept by the match */
};

/* Null, with the reason on stderr, when the player cannot be had. */
player *player_open(const char *spec);

/* For the backends. */
player *player_lib(const char *path, char *settings, const player *budget);
player *player_uci(const char *path, char *settings, const player *budget);
char   *setting_next(char **settings, char **value);     /* walks name=value,name=value */

#endif
