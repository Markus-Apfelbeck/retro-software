/* karl_values.c: the COMMAND of early_men.py for Karl. Reads one FEN a line; prints Karl's evaluation of each, without search, from White's view in centipawns.
   Another engine needs a program like this with its own three calls.
   SPDX-License-Identifier: MIT */
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "eval.h"

int main(void)
{
    static Board board;
    char line[200];

    init_tables();
    eval_init();
    while (fgets(line, sizeof line, stdin)) {
        line[strcspn(line, "\r\n")] = 0;
        if (set_fen(&board, line) != 0) {
            fprintf(stderr, "not a position: %s\n", line);
            return 1;
        }
        printf("%d\n", board.side == WHITE ? evaluate(&board) : -evaluate(&board));      /* evaluate() speaks for the side to move */
    }
    return 0;
}
