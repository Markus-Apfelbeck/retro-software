/* keytool.c -- the keys of front_data.h: each line of the input is a game in UCI moves; it prints the key after every
 * ply, the start's first (makefront.py). Our own code, MIT licence. */
#include <stdio.h>
#include <string.h>
#include "front.h"
#include "movegen.h"
#include "eval.h"

static Board b;

int main(void)
{
    char line[1000], *w;
    init_tables();
    eval_init();
    while (fgets(line, sizeof line, stdin)) {
        set_fen(&b, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
        printf("%08lx", (unsigned long)front_key(&b));
        for (w = strtok(line, " \n"); w; w = strtok(NULL, " \n")) {
            u32 m = parse_uci_move(&b, w);
            if (!m) {
                fprintf(stderr, "keytool: illegal move %s\n", w);
                return 1;
            }
            make_move(&b, m);
            printf(" %08lx", (unsigned long)front_key(&b));
        }
        printf("\n");
    }
    return 0;
}
