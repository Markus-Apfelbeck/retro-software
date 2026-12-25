/*
 * screen.c -- view.h's screen on the Falcon030: 640 x 480 in 16 colours, the mouse and the keyboard.
 *
 * The picture is the program's own memory, four planes in words side by side, and the processor draws into it. The
 * video mode is set with VsetMode() and the picture's address with Setscreen(-1, address, -1), which leave the
 * VDI, the text console and the desktop's picture as they are: when the program ends, the old mode and address bring
 * the desktop back. On a VGA monitor the mode is 640 x 480. A colour monitor or a television has 768 x 480 with
 * overscan and interlace, and the 640 columns stand in its middle. The ST's monochrome monitor cannot show it.
 *
 * The mouse packets come through KBDVECS' mousevec, and the pointer is drawn at the vertical blank, so that it moves
 * while the engine thinks. A drawing call takes the pointer off the picture first if it stands in the way. The system
 * does not see the packets meanwhile, so its own variables for the pointer are kept true here: whoever reads them,
 * such as an emulator that leads the pointer to a place, finds it where it is drawn. They get their old values back,
 * which are those of the pointer in the desktop's picture. Keys are
 * read with the BIOS, which knows no Control-C: GEMDOS would end the program with its interrupt routines in place.
 *
 * Calls and structures: The Atari Compendium (S. Sanders, 1994), 3.27 to 3.30, 4.78, 4.104 to 4.109, 5.10 and 8.7 to
 * 8.11; Atari, Falcon030 Developer Documentation, 1 Feb 1993. Our own code, MIT licence.
 */
#include <string.h>
#include "tos.h"
#include "view.h"
#include "pieces.h"

typedef unsigned short UWord;
typedef unsigned char UByte;

#define PLANES 4

/* VsetMode's bits */
#define MODE_16_COLOURS 0x02
#define MODE_80_COLUMNS 0x08
#define MODE_VGA 0x10
#define MODE_PAL 0x20
#define MODE_OVERSCAN 0x40
#define MODE_ST 0x80
#define MODE_INTERLACE 0x100
#define MONITOR_MONO 0
#define MONITOR_VGA 2

static const UByte colours[INK_COUNT][3] = VIEW_COLOURS;
#define COLOURS 16
static unsigned long new_colours[COLOURS], old_colours[COLOURS];    /* as VsetRGB() takes them: 0, R, G, B */
static short old_st_colours[COLOURS];   /* the ST's registers, which count in a mode compatible with the ST */

static UByte *picture;                  /* the first of the 640 columns */
static long picture_block, old_picture;
static int line_bytes, old_mode;
static int is_open;

/* ---- drawing ---- */

/* Sixteen pixels of one ink where bits has ones, from column x on. */
static void put_bits(int ink, int x, int y, unsigned bits)
{
    UWord *p = (UWord *)(picture + (long)y * line_bytes) + (x >> 4) * PLANES;
    unsigned long m = (unsigned long)(bits & 0xffff) << (16 - (x & 15));
    UWord left = (UWord)(m >> 16), right = (UWord)m;
    int i;
    for (i = 0; i < PLANES; i++) {
        if (ink >> i & 1) {
            p[i] |= left;
            if (right)
                p[i + PLANES] |= right;
        } else {
            p[i] &= (UWord)~left;
            if (right)
                p[i + PLANES] &= (UWord)~right;
        }
    }
}

/* ---- the pointer ---- */

#define POINTER 16
static const UWord pointer_edge[POINTER] = {
    0xc000, 0xe000, 0xf000, 0xf800, 0xfc00, 0xfe00, 0xff00, 0xff80, 0xffc0, 0xffe0, 0xfe00, 0xef00, 0xcf00, 0x8780,
    0x0780, 0x0300
};
static const UWord pointer_body[POINTER] = {
    0x0000, 0x4000, 0x6000, 0x7000, 0x7800, 0x7c00, 0x7e00, 0x7f00, 0x7f80, 0x7c00, 0x6c00, 0x4600, 0x0600, 0x0300,
    0x0300, 0x0000
};
static volatile int mouse_x, mouse_y;   /* set at interrupts */
static volatile int buttons;            /* as in a packet: bit 1 the left, bit 0 the right */
static volatile int pointer_held;       /* a drawing call is at work: the vertical blank leaves the picture alone */
static int pointer_drawn, drawn_x, drawn_y;
static UWord under[POINTER][2 * PLANES];

static void pointer_words(int restore)
{
    int row, i, n = drawn_x >> 4 < SCREEN_W / 16 - 1 ? 2 * PLANES : PLANES;
    for (row = 0; row < POINTER && drawn_y + row < SCREEN_H; row++) {
        UWord *p = (UWord *)(picture + (long)(drawn_y + row) * line_bytes) + (drawn_x >> 4) * PLANES;
        for (i = 0; i < n; i++)
            if (restore)
                p[i] = under[row][i];
            else
                under[row][i] = p[i];
    }
}

static void pointer_erase(void)
{
    if (pointer_drawn)
        pointer_words(1);
    pointer_drawn = 0;
}

static void pointer_draw(void)
{
    int row, right = SCREEN_W - 1 - mouse_x;
    unsigned inside = right >= 15 ? 0xffffu : 0xffffu << (15 - right);
    drawn_x = mouse_x;
    drawn_y = mouse_y;
    pointer_words(0);
    for (row = 0; row < POINTER && drawn_y + row < SCREEN_H; row++) {
        put_bits(INK_BLACK, drawn_x, drawn_y + row, pointer_edge[row] & inside);
        put_bits(INK_WHITE, drawn_x, drawn_y + row, pointer_body[row] & inside);
    }
    pointer_drawn = 1;
}

/* The vertical blank (tos.s). */
void vertical_blank(void)
{
    if (pointer_held || (pointer_drawn && drawn_x == mouse_x && drawn_y == mouse_y))
        return;
    pointer_erase();
    pointer_draw();
}

/* Before something is drawn in a rectangle, and after it. */
static void hold_pointer(int x, int y, int w, int h)
{
    pointer_held = 1;
    if (pointer_drawn && x < drawn_x + POINTER && drawn_x < x + w && y < drawn_y + POINTER && drawn_y < y + h)
        pointer_erase();
}

static void free_pointer(void)
{
    pointer_held = 0;
}

/* ---- the system's variables for the pointer ---- */

/* Line-A's variables as words from its address (Compendium, 8.3 to 8.5) */
#define GCURX (-602 / 2)
#define GCURY (-600 / 2)
#define MOUSE_BT (-596 / 2)             /* bit 0 the left button, bit 1 the right */
#define V_HID_CNT (-346 / 2)            /* 0: the text cursor is shown */
#define V_REZ_HZ (-12 / 2)
#define V_REZ_VT (-4 / 2)
#define BYTES_LIN (-2 / 2)
#define LA_PLANES 0
#define LA_WIDTH (2 / 2)

static const short kept_at[] = { GCURX, GCURY, MOUSE_BT, V_REZ_HZ, V_REZ_VT, BYTES_LIN, LA_PLANES, LA_WIDTH };
#define KEPT ((int)(sizeof kept_at / sizeof kept_at[0]))
static short kept[KEPT];
static volatile short *line_a;
static int left_columns;                /* the screen's columns to the left of the picture's 640 */

static void tell_pointer(void)
{
    line_a[GCURX] = (short)(mouse_x + left_columns);
    line_a[GCURY] = (short)mouse_y;
    line_a[MOUSE_BT] = (short)((buttons >> 1 & 1) | (buttons & 1) << 1);
}

/* The size of the screen is told as well where it is not the desktop's. The text cursor's blinking reckons with it,
 * so that it stays as it is if that cursor is shown. */
static void tell_system(void)
{
    int i, width = SCREEN_W + 2 * left_columns;
    for (i = 0; i < KEPT; i++)
        kept[i] = line_a[kept_at[i]];
    if (line_a[V_HID_CNT] && (line_a[V_REZ_HZ] != width || line_a[V_REZ_VT] != SCREEN_H)) {
        line_a[V_REZ_HZ] = (short)width;
        line_a[V_REZ_VT] = SCREEN_H;
        line_a[BYTES_LIN] = line_a[LA_WIDTH] = (short)line_bytes;
        line_a[LA_PLANES] = PLANES;
    }
    tell_pointer();
}

static void untell_system(void)
{
    int i;
    for (i = 0; i < KEPT; i++)
        line_a[kept_at[i]] = kept[i];
}

/* ---- the mouse's packets ---- */

#define CLICKS 16                       /* a power of two */
static volatile struct { short x, y, last_key; } click[CLICKS];
static volatile unsigned clicks_made, clicks_taken;

/* The keyboard's buffer (Iorec; The Atari Compendium, chapter 4). The system puts a key in at `last`, Bconin takes one at
 * `first`; both are byte offsets, equal when no key waits. A click notes `last`, so that keys and clicks keep their order. */
static const volatile struct { long buffer; short size, first, last; } *keys;

static int bounded(int v, int limit)
{
    return v < 0 ? 0 : v >= limit ? limit - 1 : v;
}

/* A relative report: 0xf8 and the buttons (bit 1 the left, bit 0 the right), then x and y as signed bytes. */
void mouse_packet(const UByte *packet)
{
    int now = packet[0] & 3;
    if ((packet[0] & 0xfc) != 0xf8)
        return;
    mouse_x = bounded(mouse_x + (signed char)packet[1], SCREEN_W);
    mouse_y = bounded(mouse_y + (signed char)packet[2], SCREEN_H);
    if ((now & 2) && !(buttons & 2) && clicks_made - clicks_taken < CLICKS) {
        click[clicks_made % CLICKS].x = (short)mouse_x;
        click[clicks_made % CLICKS].y = (short)mouse_y;
        click[clicks_made % CLICKS].last_key = keys->last;
        clicks_made++;
    }
    buttons = now;
    tell_pointer();
}

/* ---- the system's calls ---- */

static void wait_blank(void)
{
    tos_none(TOS_XBIOS, 37);
}

static int video_mode(int mode)         /* -1: asks only */
{
    return (int)tos_word(TOS_XBIOS, 88, mode);
}

static void show_picture(long address)
{
    TosScreen t;
    t.op = 5;
    t.log = -1;
    t.phys = address;
    t.rez = -1;
    tos_call(TOS_XBIOS, &t, sizeof t);
}

static void palette(int op, const unsigned long *rgb)   /* VsetRGB, VgetRGB */
{
    TosWordsLong t;
    t.op = (short)op;
    t.a = 0;
    t.b = COLOURS;
    t.c = (long)rgb;
    tos_call(TOS_XBIOS, &t, sizeof t);
}

static short st_colour(int i, int value)                /* Setcolor; -1 asks only */
{
    struct { short op, a, b; } t;
    t.op = 7;
    t.a = (short)i;
    t.b = (short)value;
    return (short)tos_call(TOS_XBIOS, &t, sizeof t);
}

/* The system's vectors, in supervisor mode. */
#define MOUSEVEC 4                      /* the fifth long of KBDVECS */
#define NVBLS (*(volatile short *)0x454)
#define VBLQUEUE (*(long *volatile *)0x456)
#define CONTERM (*(volatile UByte *)0x484)
#define KEY_REPEAT 2
static long *kbdvecs, old_mousevec;
static int blank_slot;
static UByte old_conterm;

static long take_vectors(void)
{
    long *queue = VBLQUEUE;
    for (blank_slot = 0; blank_slot < NVBLS && queue[blank_slot]; blank_slot++)
        ;
    if (blank_slot == NVBLS)
        return 0;
    tell_system();
    old_mousevec = kbdvecs[MOUSEVEC];
    kbdvecs[MOUSEVEC] = (long)tos_mousevec;
    queue[blank_slot] = (long)tos_vbl;
    old_conterm = CONTERM;
    CONTERM = old_conterm & ~KEY_REPEAT;
    return 1;
}

static long give_vectors_back(void)
{
    kbdvecs[MOUSEVEC] = old_mousevec;
    untell_system();
    VBLQUEUE[blank_slot] = 0;
    CONTERM = old_conterm;
    return 0;
}

/* ---- view.h's calls ---- */

#define FONT_ROWS 16
static const UByte *font;
static int font_bytes, font_first;

/* The system's own 8 x 16 characters, found among Line-A's font headers; the fields by their offsets. */
static int find_font(void)
{
    const UByte *const *fonts = (const UByte *const *)tos_fonts();
    for (; *fonts; fonts++) {
        const UWord *header = (const UWord *)*fonts;
        if (header[52 / 2] == 8 && header[82 / 2] == FONT_ROWS) {
            font_first = header[36 / 2];
            font_bytes = header[80 / 2];
            font = *(const UByte *const *)(*fonts + 76);
            return 1;
        }
    }
    return 0;
}

int screen_open(void)
{
    int monitor = (int)tos_none(TOS_XBIOS, 89), mode;
    long size;
    int i;
    for (i = 0; i < INK_COUNT; i++)
        new_colours[i] = (unsigned long)colours[i][0] << 16 | (unsigned long)colours[i][1] << 8 | colours[i][2];
    old_mode = video_mode(-1);
    mode = MODE_16_COLOURS | MODE_80_COLUMNS | (old_mode & MODE_PAL);
    line_bytes = SCREEN_W / 8 * PLANES;
    left_columns = 0;
    if (monitor == MONITOR_VGA)
        mode |= MODE_VGA;
    else {
        mode |= MODE_OVERSCAN | MODE_INTERLACE;
        line_bytes = 768 / 8 * PLANES;
        left_columns = (768 - SCREEN_W) / 2;
    }
    size = (long)line_bytes * SCREEN_H;
    if (monitor == MONITOR_MONO || !find_font())
        return 0;
    picture_block = tos_alloc(size + 255, TOS_ST_RAM);
    if (picture_block <= 0)
        return 0;
    picture = (UByte *)((picture_block + 255) & ~255L);
    memset(picture, 0, (size_t)size);
    kbdvecs = (long *)tos_none(TOS_XBIOS, 34);
    keys = (const void *)tos_word(TOS_XBIOS, 14, 1);
    old_picture = tos_none(TOS_XBIOS, 2);
    palette(94, old_colours);
    if (old_mode & MODE_ST)
        for (i = 0; i < COLOURS; i++)
            old_st_colours[i] = st_colour(i, -1);
    wait_blank();
    show_picture((long)picture);
    video_mode(mode);
    palette(93, new_colours);
    picture += left_columns / 8 * PLANES;
    line_a = tos_line_a();
    mouse_x = SCREEN_W / 2;
    mouse_y = SCREEN_H / 2;
    pointer_drawn = pointer_held = buttons = 0;
    clicks_made = clicks_taken = 0;
    if (!tos_supervisor(take_vectors)) {
        is_open = 2;
        screen_close();
        return 0;
    }
    is_open = 1;
    return 1;
}

void screen_close(void)
{
    int i;
    if (!is_open)
        return;
    if (is_open == 1) {
        for (i = 0; i < 100 && buttons; i++)    /* the desktop is not to see a button's release alone */
            wait_blank();
        tos_supervisor(give_vectors_back);
    }
    wait_blank();
    video_mode(old_mode);
    show_picture(old_picture);
    palette(93, old_colours);
    wait_blank();
    if (old_mode & MODE_ST)
        for (i = 0; i < COLOURS; i++)
            st_colour(i, old_st_colours[i]);
    wait_blank();
    tos_free(picture_block);
    is_open = 0;
}

void screen_fill(int ink, int x, int y, int w, int h)
{
    int row, i, first = x >> 4, last = (x + w - 1) >> 4;
    unsigned left = 0xffffu >> (x & 15), right = 0xffffu << (15 - ((x + w - 1) & 15)) & 0xffffu;
    if (w <= 0 || h <= 0)
        return;
    hold_pointer(x, y, w, h);
    for (row = y; row < y + h; row++) {
        if (first == last) {
            put_bits(ink, first << 4, row, left & right);
            continue;
        }
        put_bits(ink, first << 4, row, left);
        put_bits(ink, last << 4, row, right);
        {
            unsigned long *p = (unsigned long *)(picture + (long)row * line_bytes) + (first + 1) * (PLANES / 2);
            unsigned long a = (ink & 1 ? 0xffff0000ul : 0) | (ink & 2 ? 0xffff : 0);
            unsigned long b = (ink & 4 ? 0xffff0000ul : 0) | (ink & 8 ? 0xffff : 0);
            for (i = first + 1; i < last; i++) {
                *p++ = a;
                *p++ = b;
            }
        }
    }
    free_pointer();
}

void screen_shape(int ink, int piece, int mask, int x, int y)
{
    int row, i;
    hold_pointer(x, y, PIECE_SIZE, PIECE_SIZE);
    for (row = 0; row < PIECE_SIZE; row++)
        for (i = 0; i < PIECE_SIZE / 16; i++)
            if (piece_masks[piece][mask][row][i])
                put_bits(ink, x + 16 * i, y + row, piece_masks[piece][mask][row][i]);
    free_pointer();
}

void screen_text(int ink, int x, int y, const char *s)
{
    int row;
    hold_pointer(x, y, 8 * (int)strlen(s), FONT_ROWS);
    for (; *s; s++, x += 8)
        for (row = 0; row < FONT_ROWS; row++)
            put_bits(ink, x, y + row, (unsigned)font[(long)row * font_bytes + (UByte)*s - font_first] << 8);
    free_pointer();
}

/* 1: a key waits that was struck before the oldest click. Without a key in the buffer the click is always next. */
static int key_is_next(void)
{
    if (!tos_word(TOS_BIOS, 1, 2))
        return 0;
    return clicks_taken == clicks_made || keys->first != click[clicks_taken % CLICKS].last_key;
}

/* A key's character, or 0. Keys and mouse packets share one serial line, and a packet that has lost its first byte
 * reads as keys: a movement of 100 is the numeric pad's ")", whose release never comes. The system's key repeat is
 * therefore off while the game has the screen, and only the characters of moves and commands are taken. */
static int take_key(void)
{
    int c;
    while (key_is_next()) {
        c = (int)(tos_word(TOS_BIOS, 2, 2) & 0xff);
        if ((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c && strchr(" /-\r\b\033\177", c)))
            return c;
    }
    return 0;
}

/* Keys and clicks in the order in which they were made: a click may choose nothing and still ends a selection, and a
 * line typed right after it must not lose its first letters to it. */
int screen_wait(int *x, int *y)
{
    for (;;) {
        int key = take_key();
        if (key)
            return key;
        if (clicks_taken != clicks_made) {
            *x = click[clicks_taken % CLICKS].x;
            *y = click[clicks_taken % CLICKS].y;
            clicks_taken++;
            return 0;
        }
        wait_blank();
    }
}

void screen_forget_clicks(void)
{
    clicks_taken = clicks_made;
}
