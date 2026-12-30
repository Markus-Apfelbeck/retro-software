/*
 * net-check.c -- does net-form.h compute what the engine computes? To be asked before anything is taught, and of every finished network.
 *
 *   cc -O2 -std=gnu99 -DNET='"weights.h"' -o net-check net-check.c -lm
 *   net-check ROWS.bin SHARE VALUES [plant]          VALUES: the engine's own value of the rows of one share, 16 bits each (karl: netdata evals SHARE)
 *
 * Every value has to be the same whole number. With "plant" one weight is changed by one first, and the check has to find it: a check that has never found
 * anything proves nothing.
 * SPDX-License-Identifier: MIT
 */
#include "net-form.h"

int main(int argc, char **argv)
{
    int net[FIRST], share, planted = argc == 5 && !strcmp(argv[4], "plant");
    long n, i, seen = 0, bad = 0;
    Row *r;
    FILE *f;
    if ((argc != 4 && !planted) || !(f = fopen(argv[3], "rb"))) {
        fprintf(stderr, "usage: net-check ROWS.bin SHARE VALUES [plant]\n");
        return 2;
    }
    r = load_rows(argv[1], &n);
    share = atoi(argv[2]);
    load_net(net);
    if (planted) {                      /* the own king on g1, in the sum with the heaviest output */
        int j, k = 0;
        for (j = 0; j < H; j++)
            if (abs(file_out[j]) > abs(file_out[k]))
                k = j;
        net[(5 * 64 + 6) * H + k]++;
    }
    for (i = 0; i < n; i++) {
        int in[2][33], m;
        short v;
        if (r[i].share != share)
            continue;
        if (fread(&v, sizeof v, 1, f) != 1)
            return 3;
        m = inputs(&r[i], in);
        bad += v != whole_value(net, in, m);
        seen++;
    }
    printf("%ld positions, %ld values differ from the engine's%s\n", seen, bad, planted ? bad ? ": the planted fault is found" : ": THE PLANTED FAULT IS NOT FOUND" : "");
    return !seen || (planted ? !bad : bad != 0);
}
