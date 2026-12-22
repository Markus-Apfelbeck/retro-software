/*
 * screen_script.c -- view.h's screen for the tests, on a host and on the 68000 model: a picture in memory, and a
 * player who is a script on standard input, one line each:
 *
 *   click X Y       a click at X, Y of the 640 x 480 screen
 *   type TEXT       the characters of TEXT, then Return
 *   keys TEXT       the characters of TEXT alone; "<" is Backspace, "!" is Esc
 *   sum             prints "sum" and a checksum of the picture
 *   shot            prints the picture, 480 lines of 640 letters (the inks, "a" the first)
 *
 * Text is drawn as a pattern that depends on the character: a machine's font is its own. What is written on
 * the bottom line and on the button for the time is printed as well ("line ...", "level ..."), so that a test can
 * read it. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "view.h"
#include "pieces.h"
#include "machine.h"

#define W SCREEN_W
#define H SCREEN_H
static unsigned char picture[H][W];
static char script[160];
static const char *next_key = "";
static int then_return;

unsigned long machine_start_stamp(void) { return 0; }

int screen_open(void) { return 1; }
void screen_close(void) { }
void screen_forget_clicks(void) { }

static void dot(int ink, int x, int y)
{
    if (x < 0 || x >= W || y < 0 || y >= H) {
        printf("drawn outside the screen: %d, %d\n", x, y);
        exit(20);
    }
    picture[y][x] = (unsigned char)ink;
}

void screen_fill(int ink, int x, int y, int w, int h)
{
    int i, j;
    for (j = 0; j < h; j++)
        for (i = 0; i < w; i++)
            dot(ink, x + i, y + j);
}

void screen_shape(int ink, int piece, int mask, int x, int y)
{
    int i, j;
    for (j = 0; j < PIECE_SIZE; j++)
        for (i = 0; i < PIECE_SIZE; i++)
            if (piece_masks[piece][mask][j][i >> 4] >> (15 - (i & 15)) & 1)
                dot(ink, x + i, y + j);
}

void screen_text(int ink, int x, int y, const char *s)
{
    int j;
    if (y == 460)
        printf("line %s\n", s);
    if (y == 367)
        printf("level %s\n", s);
    for (; *s; s++, x += 8)
        for (j = 0; j < 14; j++)
            if (*s >> j / 2 & 1)
                dot(ink, x + j / 2, y + j);
}

int screen_wait(int *x, int *y)
{
    for (;;) {
        if (*next_key) {
            char c = *next_key++;
            return c == '<' ? 8 : c == '!' ? 27 : c;
        }
        if (then_return) {
            then_return = 0;
            return 13;
        }
        next_key = "";                  /* not into the line now read */
        if (!fgets(script, sizeof script, stdin))
            return -1;
        if (strchr(script, '\n'))
            *strchr(script, '\n') = 0;
        if (strncmp(script, "click ", 6) == 0) {
            const char *second = strchr(script + 6, ' ');
            *x = atoi(script + 6);
            *y = second ? atoi(second) : 0;
            return 0;
        }
        if (strncmp(script, "type ", 5) == 0 || strncmp(script, "keys ", 5) == 0) {
            next_key = script + 5;
            then_return = *script == 't';
        } else if (strcmp(script, "sum") == 0 || strcmp(script, "shot") == 0) {
            unsigned long sum = 0;
            int i, j;
            for (j = 0; j < H; j++) {
                for (i = 0; i < W; i++) {
                    sum = (sum * 31 + picture[j][i]) & 0xffffffffUL;
                    if (script[1] == 'h')
                        putchar('a' + picture[j][i]);
                }
                if (script[1] == 'h')
                    putchar('\n');
            }
            printf("sum %08lx\n", sum);
        }
    }
}
