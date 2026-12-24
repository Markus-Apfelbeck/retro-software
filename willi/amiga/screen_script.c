/*
 * screen_script.c -- view.h's screen for the tests, on a host and on the 68000 model: a picture in memory, and a
 * player who is a script on standard input, one line each:
 *
 *   click X Y       a click at X, Y of the screen; menu: the right button
 *   type TEXT       the characters of TEXT, then Return
 *   keys TEXT       the characters of TEXT alone; "<" is Backspace, "!" is Esc, "^" is Tab, "}" and "{" the cursor down and up
 *   sum             prints "sum" and a checksum of the picture
 *   shot            prints the picture, a row of 320 letters for each line (the inks, A to P), after "palette" and the colours
 *
 * What is written on the bottom line is printed as well ("line ..."), so that a test can read it, and each sound that is begun
 * ("sound N"). The drawing is the Amiga's own (gfx.c). Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "view.h"

static unsigned short bits[4][256][20];
static Canvas picture;
static unsigned short colours[16];
static char script[160];
static const char *next_key = "";
static int then_return;

const Canvas *screen_open(int rows)
{
    int p;
    for (p = 0; p < 4; p++)
        picture.plane[p] = (unsigned char *)bits[p];
    picture.row_bytes = 40;
    picture.height = rows ? rows : 256;
    return &picture;
}

void screen_close(void) { }
void screen_forget_clicks(void) { }
int screen_key_waits(void) { return 0; }
void screen_raw_keys(int on) { (void)on; }
void screen_tune(int on) { printf("tune %d\n", on); }
void screen_field(void) { }
void screen_sound(int sound) { printf("sound %d\n", sound); }
void screen_drawn(const char *line) { printf("line %s\n", line); }

void screen_colours(const unsigned short rgb[16])
{
    memcpy(colours, rgb, sizeof colours);
}

static int ink_at(int x, int y)
{
    int p, ink = 0;
    for (p = 0; p < 4; p++)
        ink |= (picture.plane[p][40 * y + (x >> 3)] >> (7 - (x & 7)) & 1) << p;
    return ink;
}

static void show(int shot)
{
    unsigned long sum = 0;
    int i, j;
    if (shot) {
        printf("palette");
        for (i = 0; i < 16; i++)
            printf(" %03x", colours[i]);
        printf("\n");
    }
    for (j = 0; j < picture.height; j++) {
        for (i = 0; i < 320; i++) {
            int ink = ink_at(i, j);
            sum = (sum * 31 + (unsigned long)ink) & 0xffffffffUL;
            if (shot)
                putchar('A' + ink);
        }
        if (shot)
            putchar('\n');
    }
    printf("sum %08lx\n", sum);
}

int screen_wait(int *x, int *y)
{
    for (;;) {
        if (*next_key) {
            char c = *next_key++;
            return c == '<' ? 8 : c == '!' ? 27 : c == '^' ? 9 : c == '}' ? KEY_DOWN : c == '{' ? KEY_UP : c;
        }
        if (then_return) {
            then_return = 0;
            return 13;
        }
        next_key = "";                  /* not into the line now read */
        if (!fgets(script, sizeof script, stdin))
            return HAND_END;
        if (strchr(script, '\n'))
            *strchr(script, '\n') = 0;
        if (strncmp(script, "click ", 6) == 0) {
            const char *second = strchr(script + 6, ' ');
            *x = atoi(script + 6);
            *y = second ? atoi(second) : 0;
            return HAND_CLICK;
        }
        if (strcmp(script, "menu") == 0)
            return HAND_MENU;
        if (strncmp(script, "type ", 5) == 0 || strncmp(script, "keys ", 5) == 0) {
            next_key = script + 5;
            then_return = *script == 't';
        } else if (strcmp(script, "sum") == 0 || strcmp(script, "shot") == 0)
            show(script[1] == 'h');
    }
}
