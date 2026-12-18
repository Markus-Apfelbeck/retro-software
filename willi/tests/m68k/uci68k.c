/*
 * uci68k.c -- Willi's UCI engine (uci/uci.c) on a 680x0 model, in the machine's own time.
 *
 * Built freestanding like the identity runs (libc.c, crt0.s, link.ld; tests/m68k/build_uci.py)
 * with -DWILLI_M68K_HZ=<the processor's clock rate> and -DWILLI_M68K_CLOCK_LINES, and run by
 * tools/m68k-run on one of its models, with the UCI commands on standard input:
 *
 *   m68k-run --cpu 68040 build/uci68k/68040-full.elf
 *
 * The engine's clock is the model's clock count at that rate (libc.c, gettimeofday), so "go
 * wtime ... winc ..." and "go movetime N" are kept in the time the real machine would take,
 * whatever the host's speed. Before each command the program reads it reports the clocks it
 * has run so far ("info string clocks HHHHHHHHLLLLLLLL"); the difference between the report
 * before a "position ... go" pair and the one after "bestmove" is the machine time of the whole
 * move, the parsing of the position and its moves included. No pondering: "go ponder" is
 * treated as a plain "go", and the program reads nothing while it searches.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "uci.h"

int asm68k_layout_ok(void);

int main(void)
{
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {    /* as uci/main.c: the routines' offsets */
        fprintf(stderr, "uci68k: the assembly routines' structure offsets do not match this build\n");
        return 3;
    }
    init_tables();
    eval_init();                    /* before the first set_fen: the board sums its tables */
    search_init();
    return uci_loop();
}
