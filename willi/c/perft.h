/*
 * perft.h -- Willi, the engine core: perft, identity checksum, tree self-test.
 * Our own code, MIT licence.
 */
#ifndef WILLI_PERFT_H
#define WILLI_PERFT_H

#include "board.h"
#include "movegen.h"

extern u32 perft_sum;          /* order-sensitive identity checksum, see perft.c */

u64 perft(Board *b, int depth);
u64 verify_tree(Board *b, int depth, const char **err);
void u64_to_str(u64 v, char *out);
double u64_to_double(u64 v);

#endif
