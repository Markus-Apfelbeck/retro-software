/*
 * screen.c -- view.h's screen on the Amiga: a custom screen of intuition.library, 320 x 256 in eight colours, one
 * borderless window on it for the mouse and the keys, and graphics.library's drawing. The screen takes 31 KB of
 * chip memory, which screen_close() gives back.
 *
 * The library vector offsets and the structures are those of the Amiga ROM Kernel Reference Manual's include files
 * for Kickstart 1.2 and 1.3. Every call used here was run on Kickstart 1.3 and on KickSlopStart 0.2.73, the free
 * Kickstart, with the result it should have (22 Dec 2026).
 *
 * KickSlopStart 0.2.73 gives a key typed in this window to the AmigaDOS window behind it as well, where the lines
 * would run as commands after the game. While the screen stands the console hands none over, and it keeps the
 * first 63 characters only. So on that version, and on no other, screen_close() reads as many lines as Returns were
 * typed among those 63; what is left of an unfinished line stands at the prompt. Another version may have the fault
 * mended, and the read would then wait for a line that never comes; without the read the worst is a prompt that
 * answers old moves with "unknown command".
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "amigaos.h"
#include "view.h"
#include "pieces.h"

typedef unsigned long ULong;            /* 32 bits on the 68000 */
typedef unsigned short UWord;
typedef unsigned char UByte;

/* exec.library */
#define OpenLibrary -552
#define CloseLibrary -414
#define WaitPort -384
#define ReplyMsg -378
#define GetMsg -372
/* intuition.library */
#define OpenScreen -198
#define OpenWindow -204
#define ShowTitle -282
#define CloseWindow -72
#define CloseScreen -66
/* graphics.library */
#define LoadRGB4 -192
#define WaitBlit -228
#define Move -240
#define RectFill -306
#define SetAPen -342
#define SetDrMd -354
#define Text -60
#define BltTemplate -36

struct TextAttr {
    ULong name;
    UWord size;
    UByte style, flags;
};
struct NewScreen {
    short left, top, width, height, depth;
    UByte detail_pen, block_pen;
    UWord view_modes, type;
    ULong font, title, gadgets, bitmap;
};
struct NewWindow {
    short left, top, width, height;
    UByte detail_pen, block_pen;
    ULong idcmp, flags, gadgets, check_mark, title, screen, bitmap;
    short min_width, min_height, max_width, max_height;
    UWord type;
};

#define CUSTOMSCREEN 15
#define SCREENQUIET 0x100
#define BACKDROP 0x100ul
#define BORDERLESS 0x800ul
#define ACTIVATE 0x1000ul
#define RMBTRAP 0x10000ul
#define MOUSEBUTTONS 0x8ul
#define VANILLAKEY 0x200000ul
#define SELECTDOWN 0x68
#define MEMF_CHIP_ONLY 2ul

/* fields of a Screen, a Window and an IntuiMessage */
#define SCREEN_VIEWPORT 44
#define WINDOW_RPORT 50
#define WINDOW_USERPORT 86
#define MESSAGE_CLASS 20
#define MESSAGE_CODE 24
#define MESSAGE_MOUSE_X 32
#define MESSAGE_MOUSE_Y 34

static const UWord colours[8] = { 0x233, 0xffe, 0xdca, 0x897, 0x111, 0xec5, 0x444, 0xbba };

/* KickSlopStart's small g is hardly to be told from a 9; this one is drawn on every ROM. */
static const UByte small_g[8] = { 0x00, 0x00, 0x76, 0xcc, 0xcc, 0x7c, 0x0c, 0xf8 };

static ULong graphics, intuition, screen, window, rastport;
static ULong shapes;                    /* piece_masks and the g in chip memory, where the blitter reads */
#define SHAPES_BYTES (sizeof piece_masks + 16)
static int keys_reach_console;
static int keys_typed, lines_typed;     /* lines_typed: those the console has whole */
#define CONSOLE_KEEPS 63

static ULong call(ULong base, long offset, long d0, ULong a0, ULong a1)
{
    return amiga_call(base, offset, d0, 0, 0, 0, 0, 0, a0, a1);
}

static int is_kickslopstart_0_2_73(void)
{
    return memcmp((const char *)0xfc0018, "KSS!", 4) == 0
        && memcmp((const char *)0xfc001c, "KickSlopStart v0.2.73", 22) == 0;
}

int screen_open(void)
{
    struct TextAttr topaz;
    struct NewScreen ns;
    struct NewWindow nw;
    UWord *g;
    int i;

    graphics = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"graphics.library");
    intuition = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"intuition.library");
    shapes = amiga_allocmem(SHAPES_BYTES, MEMF_CHIP_ONLY);
    if (!graphics || !intuition || !shapes) {
        screen_close();
        return 0;
    }
    memcpy((void *)shapes, piece_masks, sizeof piece_masks);
    g = (UWord *)(shapes + sizeof piece_masks);
    for (i = 0; i < 8; i++)
        g[i] = (UWord)(small_g[i] << 8);

    memset(&topaz, 0, sizeof topaz);
    topaz.name = (ULong)"topaz.font";
    topaz.size = 8;
    memset(&ns, 0, sizeof ns);
    ns.width = 320;
    ns.height = 256;
    ns.depth = 3;
    ns.block_pen = 1;
    ns.type = CUSTOMSCREEN | SCREENQUIET;
    ns.font = (ULong)&topaz;
    screen = call(intuition, OpenScreen, 0, (ULong)&ns, 0);
    if (!screen) {
        screen_close();
        return 0;
    }
    call(intuition, ShowTitle, 0, screen, 0);   /* 0: Kickstart 1.3 draws the title bar over the board otherwise */
    call(graphics, LoadRGB4, 8, screen + SCREEN_VIEWPORT, (ULong)colours);

    memset(&nw, 0, sizeof nw);
    nw.width = 320;
    nw.height = 256;
    nw.block_pen = 1;
    nw.idcmp = MOUSEBUTTONS | VANILLAKEY;
    nw.flags = BACKDROP | BORDERLESS | ACTIVATE | RMBTRAP;
    nw.screen = screen;
    nw.type = CUSTOMSCREEN;
    window = call(intuition, OpenWindow, 0, (ULong)&nw, 0);
    if (!window) {
        screen_close();
        return 0;
    }
    rastport = *(ULong *)(window + WINDOW_RPORT);
    call(graphics, SetDrMd, 0, 0, rastport);    /* JAM1: text and shapes without a ground */
    keys_reach_console = is_kickslopstart_0_2_73();
    return 1;
}

/* The lines that KickSlopStart's console has got from the keys typed here. */
static void take_console_lines(void)
{
    char c[80];
    while (lines_typed > 0) {
        long n = amiga_read(amiga_input(), c, sizeof c);
        if (n <= 0)
            break;
        if (c[n - 1] == '\n')
            lines_typed--;
    }
}

void screen_close(void)
{
    if (window)
        call(intuition, CloseWindow, 0, window, 0);
    if (screen)
        call(intuition, CloseScreen, 0, screen, 0);
    if (shapes) {
        if (graphics)
            call(graphics, WaitBlit, 0, 0, 0);
        amiga_freemem(shapes, SHAPES_BYTES);
    }
    if (intuition)
        call(amiga_sysbase, CloseLibrary, 0, 0, intuition);
    if (graphics)
        call(amiga_sysbase, CloseLibrary, 0, 0, graphics);
    window = screen = shapes = intuition = graphics = 0;
    if (keys_reach_console)
        take_console_lines();
}

static void pen(int ink)
{
    call(graphics, SetAPen, ink, 0, rastport);
}

void screen_fill(int ink, int x, int y, int w, int h)
{
    pen(ink);
    amiga_call(graphics, RectFill, x, y, x + w - 1, y + h - 1, 0, 0, 0, rastport);
}

/* BltTemplate(source, bit, modulo, rastport, x, y, width, height) */
void screen_shape(int ink, int piece, int mask, int x, int y)
{
    pen(ink);
    amiga_call(graphics, BltTemplate, 0, 4, x, y, 24, 24, shapes + (ULong)(piece * 4 + mask) * 96, rastport);
}

void screen_text(int ink, int x, int y, const char *s)
{
    pen(ink);
    while (*s) {
        int n = 0;
        while (s[n] && s[n] != 'g')
            n++;
        if (n) {
            amiga_call(graphics, Move, x, y, 0, 0, 0, 0, 0, rastport);
            call(graphics, Text, n, (ULong)s, rastport);
        } else {
            n = 1;
            amiga_call(graphics, BltTemplate, 0, 2, x, y - 6, 8, 8, shapes + sizeof piece_masks, rastport);
        }
        s += n;
        x += 8 * n;
    }
}

/* The next message of the window: a key, 0 for a click, -1 for any other, -2 for none. */
static int take_message(int *x, int *y)
{
    ULong port = *(ULong *)(window + WINDOW_USERPORT), m, class;
    UWord code;
    m = call(amiga_sysbase, GetMsg, 0, port, 0);
    if (!m)
        return -2;
    class = *(ULong *)(m + MESSAGE_CLASS);
    code = *(UWord *)(m + MESSAGE_CODE);
    *x = *(short *)(m + MESSAGE_MOUSE_X);
    *y = *(short *)(m + MESSAGE_MOUSE_Y);
    call(amiga_sysbase, ReplyMsg, 0, 0, m);
    if (class == VANILLAKEY && code) {
        if (keys_typed < CONSOLE_KEEPS) {
            keys_typed++;
            lines_typed += code == 13;
        }
        return code;
    }
    return class == MOUSEBUTTONS && code == SELECTDOWN ? 0 : -1;
}

/* Keys typed while the engine was thinking, kept when the clicks among them are dropped. */
static UByte early[64];
static int early_n, early_at;

int screen_wait(int *x, int *y)
{
    if (early_at < early_n)
        return early[early_at++];
    early_n = early_at = 0;
    for (;;) {
        int k = take_message(x, y);
        if (k >= 0)
            return k;
        if (k == -2)
            call(amiga_sysbase, WaitPort, 0, *(ULong *)(window + WINDOW_USERPORT), 0);
    }
}

void screen_forget_clicks(void)
{
    int k, x, y;
    if (early_at == early_n)
        early_n = early_at = 0;
    while ((k = take_message(&x, &y)) != -2)
        if (k > 0 && early_n < (int)sizeof early)
            early[early_n++] = (UByte)k;
}
