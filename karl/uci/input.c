/*
 * input.c -- Karl: the lines a GUI sends, also while the engine thinks (input.h).
 *
 * The search is a single thread and looks at its input at its polls, every KARL_POLL nodes, some ten milliseconds on a Pentium
 * Pro. So "stop" is obeyed at once for a person, and nothing in the search needs to know of the input.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <string.h>
#include "input.h"

#ifndef _WIN32                          /* win32/system.c has the one for Windows */
#include <poll.h>
#include <unistd.h>

int input_bytes(char *to, int size, int wait)
{
    struct pollfd in;
    int n;

    in.fd = 0;
    in.events = POLLIN;
    in.revents = 0;
    n = poll(&in, 1, wait ? -1 : 0);
    if (n < 0)
        return 0;                       /* a signal came first: SIGUSR1, "move now" */
    if (n == 0)
        return 0;
    n = (int)read(0, to, (size_t)size);
    return n > 0 ? n : -1;
}
#endif

static char text[16384];                /* what has come and was not yet asked for */
static int length;
static int ended;

static void fetch(int wait)
{
    int n;
    if (ended || length == (int)sizeof text)
        return;
    n = input_bytes(text + length, (int)sizeof text - length, wait);
    if (n < 0)
        ended = 1;
    else
        length += n;
}

/* The bytes of the first line with its end; 0: it is not complete yet. */
static int first_line(void)
{
    char *end = memchr(text, '\n', (size_t)length);
    if (end)
        return (int)(end - text) + 1;
    return ended || length == (int)sizeof text ? length : 0;
}

static void drop(int n)
{
    length -= n;
    memmove(text, text + n, (size_t)length);
}

int input_line(char *line, int size)
{
    int n, k;
    while (!(n = first_line()) && !ended)
        fetch(1);
    if (!n)
        return 0;
    k = n < size ? n : size - 1;
    memcpy(line, text, (size_t)k);
    line[k] = 0;
    line[strcspn(line, "\r\n")] = 0;
    drop(n);
    return 1;
}

/* Is the first line, of n bytes, this word? */
static int says(int n, const char *word)
{
    int k = (int)strlen(word);
    while (n > 0 && (text[n - 1] == '\n' || text[n - 1] == '\r'))
        n--;
    return n == k && memcmp(text, word, (size_t)k) == 0;
}

/* Answers and drops each "isready" at the head of the input; 1: "stop" was next, and is dropped too. */
static int stop_is_next(void)
{
    int n;
    while ((n = first_line()) != 0) {
        if (says(n, "stop")) {
            drop(n);
            return 1;
        }
        if (!says(n, "isready"))
            break;
        drop(n);
        printf("readyok\n");
        fflush(stdout);
    }
    return 0;
}

int input_look(int endless)
{
    int n;
    fetch(0);
    if (stop_is_next())
        return 1;
    n = first_line();
    return endless && (n ? says(n, "quit") : ended);
}

int input_rest(void)
{
    if (!first_line())
        fetch(1);
    return stop_is_next() || first_line() || ended;
}
