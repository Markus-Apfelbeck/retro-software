/*
 * screen.c -- view.h's screen on the X68000: 768 x 512 at 31 kHz with 16 colours of graphics, the board's
 * 640 x 480 in its middle. A pixel is a word of the graphics memory at $C00000, 1024 to a line, its low four bits
 * the colour (Programmer's Manual, appendix 4.2); ink n is colour n + 1, for colour 0 of the graphics lets the
 * text planes' ground through. The mouse pointer is the ROM's, on the text planes over the
 * graphics, so nothing drawn here disturbs it; the letters are the machine's own 8 x 16, asked from the ROM once.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "view.h"
#include "pieces.h"
#include "x68os.h"

#define GRAPHICS ((unsigned short *)0xc00000)
#define LINE 1024
#define LEFT ((768 - SCREEN_W) / 2)
#define TOP ((512 - SCREEN_H) / 2)

static const unsigned char colours[INK_COUNT][3] = VIEW_COLOURS;
static unsigned char letters[96][16];   /* ' ' to 127 */
static long mode_before, keys_before;
static int button_down;                 /* the left button at the last look */

static unsigned short *pixel(int x, int y)
{
    return GRAPHICS + (long)(y + TOP) * LINE + x + LEFT;
}

/* Green, red and blue of five bits each, and the bit that is common to them (appendix 4.1, table 4). */
static unsigned short x68_colour(const unsigned char *rgb)
{
    return (unsigned short)((rgb[1] >> 3) << 11 | (rgb[0] >> 3) << 6 | (rgb[2] >> 3) << 1);
}

int screen_open(void)
{
    struct { short w, h; unsigned char row[16]; } font;
    int i;

    if (x68_iocs(TGUSEMD, 0, -1, 0) == 1)
        return 0;                       /* the graphics memory is the system's, for a RAM disk */
    for (i = 0; i < 96; i++) {
        x68_iocs(FNTGET, 8L << 16 | (i + ' '), 0, &font);
        memcpy(letters[i], font.row, 16);
    }
    mode_before = x68_conctrl(SCREEN_MODE, 1);
    keys_before = x68_conctrl(FUNCTION_KEY_LINE, 2);
    x68_conctrl(CURSOR_OFF, 0);
    x68_iocs(TGUSEMD, 0, 2, 0);
    x68_iocs(G_CLR_ON, 0, 0, 0);
    for (i = 0; i < INK_COUNT; i++)
        x68_iocs(GPALET, i + 1, x68_colour(colours[i]), 0);
    screen_fill(INK_GROUND, -LEFT, -TOP, 768, 512);     /* around the board's 640 x 480 too */
    x68_iocs(MS_INIT, 0, 0, 0);
    x68_iocs(SKEY_MOD, 0, 0, 0);        /* no soft keyboard at the right button */
    x68_iocs(MS_LIMIT, 0, 767L << 16 | 511, 0);
    x68_iocs(MS_CURST, 560L << 16 | 300, 0, 0);
    x68_iocs(MS_CURON, 0, 0, 0);
    screen_forget_clicks();
    return 1;
}

void screen_close(void)
{
    x68_iocs(MS_CUROF, 0, 0, 0);
    x68_iocs(SKEY_MOD, -1, 0, 0);
    x68_iocs(G_CLR_ON, 0, 0, 0);
    x68_iocs(TGUSEMD, 0, 3, 0);         /* used by a program, and free */
    x68_conctrl(SCREEN_MODE, mode_before);
    x68_conctrl(FUNCTION_KEY_LINE, keys_before);
    x68_conctrl(CURSOR_ON, 0);
}

void screen_fill(int ink, int x, int y, int w, int h)
{
    unsigned long two = (unsigned long)(ink + 1) * 0x10001ul;
    for (; h > 0; h--, y++) {
        unsigned short *p = pixel(x, y);
        int n = w;
        if (n & 1) {
            *p++ = (unsigned short)two;
            n--;
        }
        for (; n >= 16; n -= 16, p += 16) {
            unsigned long *q = (unsigned long *)p;
            q[0] = two; q[1] = two; q[2] = two; q[3] = two;
            q[4] = two; q[5] = two; q[6] = two; q[7] = two;
        }
        for (; n > 0; n -= 2, p += 2)
            *(unsigned long *)p = two;
    }
}

/* The pixels of one word of a mask, the leftmost first. */
static void set_bits(unsigned short *p, unsigned short bits, int ink)
{
    short b = (short)bits;              /* the leftmost pixel is the sign */
    unsigned short colour = (unsigned short)(ink + 1);
    while (b) {
        if (b < 0)
            *p = colour;
        p++;
        b = (short)(b << 1);
    }
}

void screen_shape(int ink, int piece, int mask, int x, int y)
{
    const unsigned short *m = piece_masks[piece][mask][0];
    unsigned short *p = pixel(x, y);
    int i;
    for (i = 0; i < PIECE_SIZE; i++, p += LINE, m += 3) {
        set_bits(p, m[0], ink);
        set_bits(p + 16, m[1], ink);
        set_bits(p + 32, m[2], ink);
    }
}

void screen_text(int ink, int x, int y, const char *s)
{
    for (; *s; s++, x += 8) {
        const unsigned char *l = letters[(*s & 0x7f) < ' ' ? 0 : (*s & 0x7f) - ' '];
        unsigned short *p = pixel(x, y);
        int i;
        for (i = 0; i < 16; i++, p += LINE)
            set_bits(p, (unsigned short)(l[i] << 8), ink);
    }
}

static int left_button(void)
{
    return (x68_iocs(MS_GETDT, 0, 0, 0) & 0xff00) != 0;
}

int screen_wait(int *x, int *y)
{
    for (;;) {
        int was = button_down;
        if (x68_iocs(B_KEYSNS, 0, 0, 0)) {
            int c = (int)(x68_iocs(B_KEYINP, 0, 0, 0) & 0xff);
            if (c)
                return c;
        }
        button_down = left_button();
        if (button_down && !was) {
            long at = x68_iocs(MS_CURGT, 0, 0, 0);
            *x = (int)(at >> 16) - LEFT;
            *y = (int)(short)at - TOP;
            return 0;
        }
    }
}

/* The ROM keeps no clicks; only a button still held must not count as one. */
void screen_forget_clicks(void)
{
    button_down = left_button();
}
