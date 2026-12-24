/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * simon_level.c - playing worse than possible, the way a person does.
 *
 * A strong engine that throws in random moves is an unpleasant opponent: it
 * plays like a master and then gives its queen away.  A person of modest
 * strength looks only a little ahead and, on the way, does not notice some of
 * the moves on the board, the opponent's replies above all.  A level is
 * therefore a short view (nodes, depth), a chance to overlook a move, and a
 * margin within which moves count as equally good.  And it does not see the
 * point of moving to and fro: a repetition looks worse to it than it is.
 *
 * The caps of the lowest levels only guard against extremes: a search that does
 * not even finish its first depth plays whatever move comes first.
 *
 * All numbers are preliminary until calibrated by matches.
 */
#include "simon_internal.h"

#ifndef SIMON_TUNE
const
#endif
level_t simon_levels[LEVELS] = {
    /*   nodes  depth  overlook  margin restless book */
    {     600,    1,    130,      90,    180,     2 },
    {     600,    1,    110,      75,    160,     2 },
    {     600,    1,     90,      60,    140,     3 },
    {    1000,    2,     80,      50,    125,     4 },
    {    1000,    2,     70,      42,    110,     4 },
    {    1000,    2,     60,      36,     95,     5 },
    {     900,    3,     52,      30,     80,     6 },
    {    1400,    3,     44,      26,     70,     6 },
    {    2000,    3,     37,      22,     60,     8 },
    {    3000,    4,     30,      18,     50,     8 },
    {    4500,    4,     24,      14,     40,    10 },
    {    6500,    5,     18,      11,     32,    10 },
    {   10000,    5,     13,       8,     26,    12 },
    {   15000,    6,      9,       6,     20,    12 },
    {   22000,    7,      6,       4,     14,    14 },
    {   32000,    8,      3,       0,      8,    16 },
    {   50000,    9,      0,       0,      0,    18 },
    {   75000,   10,      0,       0,      0,    20 },
    {  120000,   12,      0,       0,      0,    24 },
    {  200000,   14,      0,       0,      0,    30 },
    {       0,    0,      0,       0,      0,   255 },
};

/* For the person at the board.  The steps are ours; they have not been measured
 * against people. */
const char *const simon_level_names[LEVELS] = {
    "Beginner 1", "Beginner 2", "Beginner 3", "Beginner 4",
    "Casual 1", "Casual 2", "Casual 3", "Casual 4", "Casual 5",
    "Club 1", "Club 2", "Club 3", "Club 4", "Club 5",
    "Strong 1", "Strong 2", "Strong 3", "Strong 4", "Strong 5", "Strong 6",
    "Full strength"
};

/* Is this move not noticed in the present search?  The answer depends on
 * position, move and search, not on when it is asked, so a move overlooked
 * once stays overlooked wherever the same position turns up.  What nobody
 * overlooks: taking back on the square of the last capture, and that the own
 * king is in check. */
int simon_overlooked(const state_t *s, const frame_t *f, move_t m)
{
    if (f->in_check) return 0;
    if (f[-1].captured && TO(m) == TO(f[-1].made)) return 0;
    return (simon_scramble(s->key_lo ^ s->noise ^ m * 0x9e3779b1u) & 255) < s->overlook;
}

/* One of the root moves within the margin of the best, each equally likely. */
move_t simon_choose(state_t *s)
{
    unsigned best = 0, n = 0, pick;

    for (unsigned i = 0; i < s->root_moves; i++)
        if (s->pool[i] >> 16 > best) best = s->pool[i] >> 16;
    for (unsigned i = 0; i < s->root_moves; i++)
        n += (s->pool[i] >> 16) + s->margin >= best;
    pick = (simon_scramble(s->noise + 1) & 0xffff) * n >> 16;
    for (unsigned i = 0; i < s->root_moves; i++)
        if ((s->pool[i] >> 16) + s->margin >= best && pick-- == 0)
            return ENTRY_MOVE(s->pool[i]);
    return ENTRY_MOVE(s->pool[0]);
}
