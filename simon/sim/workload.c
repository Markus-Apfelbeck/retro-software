/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * workload.c - what the speed estimate and the board bench measure.
 *
 * Searches of a fixed number of positions from six stages of a game, without a
 * clock and with a fixed seed: the same instructions on every machine, and a
 * check sum that says so.  Built for the emulator by sim/estimate.sh.
 */
#include <stdio.h>
#include "workload.h"

const char *const workload_positions[WORKLOAD_POSITIONS] = {
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
    "r1bqkb1r/pp3ppp/2n1pn2/2pp4/3P4/2N1PN2/PPP1BPPP/R1BQK2R w KQkq - 0 7",
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "2r2rk1/pp1bqppp/2n1p3/3pP3/3P4/P1NQ1N2/1P3PPP/2R2RK1 b - - 0 16",
    "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1",
    "8/5pk1/3r2p1/1p5p/1P2R2P/5PP1/6K1/8 w - - 0 40"};

uint32_t workload_run(int position, uint32_t nodes, simon_info_t *info)
{
    simon_limits_t limits = {{0, 0, 20}, 0, 0, 0, 0};
    op_move_t move = {{0}, {0}, 0};
    uint32_t sum;

    limits.max_nodes = nodes;
    simon_set("seed", 1);
    simon_set("book", 0);
    op_engine_new_game();
    op_engine_set_position_fen(workload_positions[position]);
    if (simon_begin(&limits) != 1) return 0;
    while (op_engine_step(1000000, &move) == 0) { }
    simon_info(info);
    sum = info->nodes * 31u + (uint32_t)info->score_cp;
    sum = sum * 31u + info->depth;
    sum = sum * 31u + (uint32_t)(move.from[0] << 24 | move.from[1] << 16 | move.to[0] << 8 | move.to[1]);
    return sum;
}

#ifdef SIM_MAIN
/* lx6cost counts between these two. */
static int counting;
__attribute__((noinline)) void sim_start(void) { counting = 1; __asm__ volatile(""); }
__attribute__((noinline)) void sim_stop(void) { counting = 0; __asm__ volatile(""); }

#ifndef __XTENSA__
/* For sim_port.h: the rows of the network in the order they are read. */
void sim_row(int number)
{
    if (counting) {
        putchar(number & 255);
        putchar(number >> 8);
    }
}
#endif

int main(void)
{
    static _Alignas(8) unsigned char arena[WORKLOAD_ARENA];
    simon_info_t info;

    if (op_engine_init(arena, sizeof arena)) return 1;
    for (int i = 0; i < WORKLOAD_POSITIONS; i++) {
        uint32_t sum;
        sim_start();
        sum = workload_run(i, SIM_NODES, &info);
        sim_stop();
        fprintf(stderr, "%d: nodes %u depth %d score %d sum %08x\n", i, (unsigned)info.nodes, info.depth,
                (int)info.score_cp, (unsigned)sum);
    }
    return 0;
}
#endif
