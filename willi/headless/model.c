/* model.c -- the program of amiga.c on tools/m68k-run, for the comparison of moves and nodes (headless/test.py): the same engine objects,
 * the input from the runner, nothing heard during a search. With -DHEADLESS_HOST the same on the host, where it does hear: headless/talk.py
 * talks with it. Our own code, MIT licence. */
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#include "uci.h"
#include "a500_options.h"

#ifdef HEADLESS_HOST
#include <poll.h>
#include <time.h>
#include <unistd.h>

long uci_clock_ms(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (long)(t.tv_sec % 100000) * 1000 + t.tv_nsec / 1000000;
}

static int line_in(char *line, int size, int wait)
{
    static char part[UCI_LINE];
    static int n;
    struct pollfd p = { 0, POLLIN, 0 };
    char c;
    while (poll(&p, 1, wait ? -1 : 0) > 0) {
        if (read(0, &c, 1) != 1)
            return -1;
        if (c == '\n') {
            part[n < size ? n : size - 1] = 0;
            strcpy(line, part);
            n = 0;
            return 1;
        }
        if (n < UCI_LINE - 1)
            part[n++] = c;
    }
    return 0;
}

int uci_take_line(char *line, int size) { return line_in(line, size, 0); }
int uci_wait_line(char *line, int size) { return line_in(line, size, 1); }
#else
int uci_take_line(char *line, int size) { (void)line; (void)size; return 0; }
long uci_clock_ms(void) { return 0; }
int uci_wait_line(char *line, int size)
{
    size_t n;
    if (!fgets(line, size, stdin))
        return -1;
    for (n = strlen(line); n && line[n - 1] == '\n'; )
        line[--n] = 0;
    return 1;
}
#endif

int uci_room_for(long kilobytes) { (void)kilobytes; return 1; }

int main(void)
{
    if (!asm68k_layout_ok() || !eval_asm_layout_ok())
        return 20;
    init_tables();
    eval_init();
    search_init();
    a500_options(1);
    eval_use_tuned(1);
    return uci_loop();
}
