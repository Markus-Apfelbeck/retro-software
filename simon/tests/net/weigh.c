/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * weigh.c - the output layer of the network in assembly against its C twin.
 *
 * Random sums, mostly near the limits of the clipping, among them the borders
 * and pairs whose lower half is negative; random weights far larger than real
 * ones.  Says something only where simon_net.c has the assembly: `make esp32`.
 */
#include <stdio.h>
#include "simon_internal.h"

static uint32_t next(void)
{
    static uint32_t x = 1;
    x ^= x << 13;
    x ^= x >> 17;
    return x ^= x << 5;
}

int main(void)
{
    static const uint32_t border[6] = { 0x007f007f, 0x00800080, 0xffff0000,
                                        0x0000ffff, 0x80007fff, 0x7fff8000 };
    static _Alignas(4) int16_t w[NET_H];
    static uint32_t sums[NET_WORDS];
    int wrong = 0, not_zero = 0, cases = 200000;

    for (int n = 0; n < cases; n++) {
        for (int i = 0; i < NET_H; i++) w[i] = (int16_t)((int)(next() % 4001) - 2000);
        for (int i = 0; i < NET_WORDS; i++) {
            uint32_t kind = next() % 16;
            int first = (int)(next() % 700) - 300, second = (int)(next() % 700) - 300;
            sums[i] = kind == 0 ? border[next() % 6]
                    : kind < 3  ? next() : (uint32_t)(first + second * 65536);
        }
        int expected = simon_net_weigh_c(sums, w);
        wrong += simon_net_weigh(sums, w) != expected;
        not_zero += expected != 0;
    }
    printf("output layer, %d sums, %s: %d of %d cases wrong\n", NET_H,
           SIMON_ASM ? "assembly" : "C only", wrong, cases);
    return wrong != 0 || not_zero < cases / 2;
}
