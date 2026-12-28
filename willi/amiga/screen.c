/*
 * screen.c -- view.h's screen on the Amiga: a custom screen of intuition.library, 320 points wide in sixteen colours, one
 * borderless window on it for the mouse and the keys. The drawing goes straight into the screen's bit planes (gfx.c); the ROM
 * draws nothing here but the pointer. 256 rows on a PAL machine, 200 on an NTSC one. The picture takes 40 KB of chip
 * memory, which screen_close() gives back. In low resolution the display reads up to four planes in bus cycles that the 68000
 * cannot use, so the sixteen colours take no time from the engine (measured, CHANGELOG.md).
 *
 * The library vector offsets and the structures are those of the Amiga ROM Kernel Reference Manual's include files
 * for Kickstart 1.2 and 1.3.
 *
 * KickSlopStart 0.2.73 gives a key typed in this window to the AmigaDOS window behind it as well, where the lines
 * would run as commands after the game. While the screen stands the console hands none over, and it keeps the
 * first 63 characters only. So on that version, and on no other, screen_close() reads as many lines as Returns were
 * typed among those 63; what is left of an unfinished line stands at the prompt. Another version may have the fault
 * mended, and the read would then wait for a line that never comes; without the read the worst is a prompt that
 * answers old moves with "unknown command".
 *
 * On a machine without AmigaDOS (bare.c) the picture is the block that the intro has made, and keys, clicks and ticks come from there.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "amigaos.h"
#include "bare.h"
#include "view.h"
#include "sound.h"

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
#define ModifyIDCMP -150
#define CloseScreen -66
/* graphics.library */
#define LoadRGB4 -192
#define WaitTOF -270
#define DISPLAY_FLAGS 207               /* GfxBase, the low byte: bit 0 NTSC, bit 2 PAL */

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
#define RAWKEY 0x400ul
#define INTUITICKS 0x400000ul           /* ten a second, one at a time: the next comes after the answer to the last */
#define SELECTDOWN 0x68
#define MENUDOWN 0x69

/* fields of a Screen, a Window and an IntuiMessage */
#define SCREEN_VIEWPORT 44
#define SCREEN_HEIGHT 14
#define SCREEN_FIRST_WINDOW 4
#define SCREEN_TITLE 22
#define FIRST_SCREEN 60                 /* of IntuitionBase */
#define WINDOW_RPORT 50
#define WINDOW_USERPORT 86
#define RPORT_BITMAP 4
#define BITMAP_ROWBYTES 0
#define BITMAP_PLANES 8
#define MESSAGE_CLASS 20
#define PORT_MESSAGES 20                /* of a MsgPort: the list's first node, whose first long is 0 at the end */
#define MESSAGE_CODE 24
#define MESSAGE_MOUSE_X 32
#define MESSAGE_MOUSE_Y 34

static ULong graphics, intuition, screen, window;
static Canvas picture;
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

/* The title picture that the intro has left standing (intro.c), found by its name, and its window. */
static void find_intro(void)
{
    static const char title[] = "CalcSim Chess";
    ULong s = *(ULong *)(intuition + FIRST_SCREEN);
    for (; s; s = *(ULong *)s) {
        const char *name = *(const char **)(s + SCREEN_TITLE);
        if (name && strcmp(name, "willi.intro") == 0) {
            screen = s;
            window = *(ULong *)(s + SCREEN_FIRST_WINDOW);
            *(const char **)(s + SCREEN_TITLE) = *(const char **)(s + SCREEN_TITLE + 4) = title;     /* and the default one */
            return;
        }
    }
}

static void bare_picture(void)
{
    int i;
    for (i = 0; i < 4; i++)
        picture.plane[i] = (UByte *)(amiga_bare->display + (ULong)i * BARE_PLANE);
    picture.row_bytes = 40;
    picture.height = bare_rows();
}

static void close_both(void)
{
    if (window)
        call(intuition, CloseWindow, 0, window, 0);
    if (screen)
        call(intuition, CloseScreen, 0, screen, 0);
    window = screen = 0;
}

#define EVENTS (MOUSEBUTTONS | INTUITICKS)

const Canvas *screen_open(int rows)
{
    static const UWord dark[20];
    struct TextAttr topaz;
    struct NewScreen ns;
    struct NewWindow nw;
    ULong bitmap;
    int i;

    if (amiga_bare) {
        if (!bare_open(amiga_bare->display, 0))
            return 0;
        bare_letters(1);
        bare_colours(dark, 20);
        bare_picture();
        sound_open();
        return &picture;
    }
    graphics = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"graphics.library");
    intuition = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"intuition.library");
    if (!graphics || !intuition) {
        screen_close();
        return 0;
    }
    if (!rows)
        rows = (*(UByte *)(graphics + DISPLAY_FLAGS) & 5) == 1 ? 200 : 256;

    /* The intro's screen has the form of the board's: it stays. Either screen is dark until the board is drawn. */
    find_intro();
    if (screen && window && *(short *)(screen + SCREEN_HEIGHT) == rows) {
        ULong m;
        call(intuition, ModifyIDCMP, EVENTS | VANILLAKEY, window, 0);
        while ((m = call(amiga_sysbase, GetMsg, 0, *(ULong *)(window + WINDOW_USERPORT), 0)) != 0)
            call(amiga_sysbase, ReplyMsg, 0, 0, m);
        goto have_both;
    }
    close_both();

    memset(&topaz, 0, sizeof topaz);
    topaz.name = (ULong)"topaz.font";
    topaz.size = 8;
    memset(&ns, 0, sizeof ns);
    ns.width = 320;
    ns.height = (short)rows;
    ns.depth = 4;
    ns.type = CUSTOMSCREEN | SCREENQUIET;
    ns.font = (ULong)&topaz;
    screen = call(intuition, OpenScreen, 0, (ULong)&ns, 0);
    if (!screen) {
        screen_close();
        return 0;
    }
    call(intuition, ShowTitle, 0, screen, 0);   /* 0: Kickstart 1.3 draws the title bar over the board otherwise */

    memset(&nw, 0, sizeof nw);
    nw.width = 320;
    nw.height = (short)rows;
    nw.idcmp = EVENTS | VANILLAKEY;
    nw.flags = BACKDROP | BORDERLESS | ACTIVATE | RMBTRAP;
    nw.screen = screen;
    nw.type = CUSTOMSCREEN;
    window = call(intuition, OpenWindow, 0, (ULong)&nw, 0);
    if (!window) {
        screen_close();
        return 0;
    }
have_both:
    call(graphics, LoadRGB4, 20, screen + SCREEN_VIEWPORT, (ULong)dark);
    bitmap = *(ULong *)(*(ULong *)(window + WINDOW_RPORT) + RPORT_BITMAP);
    for (i = 0; i < 4; i++)
        picture.plane[i] = *(UByte **)(bitmap + BITMAP_PLANES + 4 * i);
    picture.row_bytes = *(UWord *)(bitmap + BITMAP_ROWBYTES);
    picture.height = rows;
    keys_reach_console = is_kickslopstart_0_2_73();
    sound_open();
    return &picture;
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
    sound_close();
    if (amiga_bare) {
        bare_close();
        return;
    }
    if (intuition) {
        close_both();
        call(amiga_sysbase, CloseLibrary, 0, 0, intuition);
    }
    if (graphics)
        call(amiga_sysbase, CloseLibrary, 0, 0, graphics);
    intuition = graphics = 0;
    if (keys_reach_console)
        take_console_lines();
}

/* For every end of the program: the board, or a title picture that no board has taken over, goes. */
void screen_leave(void)
{
    if (!screen && !amiga_bare) {
        intuition = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"intuition.library");
        if (!intuition)
            return;
        find_intro();
    }
    screen_close();
}

/* The men's and the board's colours, and the pointer's three (17 to 19, sprite 0). */
void screen_colours(const unsigned short rgb[16])
{
    UWord all[20];
    int i;
    for (i = 0; i < 16; i++)
        all[i] = rgb[i];
    all[16] = 0;
    all[17] = rgb[INK_RED];
    all[18] = rgb[INK_LINE];
    all[19] = rgb[INK_WHITE];
    if (amiga_bare)
        bare_colours(all, 20);
    else
        call(graphics, LoadRGB4, 20, screen + SCREEN_VIEWPORT, (ULong)all);
}

/* Kickstart 1.3 hands over characters or key numbers, not both: with VANILLAKEY the cursor keys say nothing. */
void screen_raw_keys(int on)
{
    static int raw;
    if (amiga_bare)
        bare_letters(!on);
    else if (raw != on)
        call(intuition, ModifyIDCMP, EVENTS | (on ? RAWKEY : VANILLAKEY), window, 0);
    raw = on;
}

void screen_field(void)
{
    if (amiga_bare)
        bare_field();
    else
        call(graphics, WaitTOF, 0, 0, 0);
}

void screen_tune(int on)
{
    if (on)
        tune_play();
    else
        tune_stop();
}

void screen_sound(int sound)
{
    sound_play(sound);
}

void screen_drawn(const char *line)
{
    (void)line;
}

/* The next message of the window: a key, one of HAND_..., or 1 more than NOTHING for a message that says nothing here. */
#define NOTHING -100
#define OTHER -99
static int take_message(int *x, int *y)
{
    ULong m, class;
    UWord code;
    if (amiga_bare) {
        if (!bare_take(&class, &code, x, y))
            return NOTHING;
    } else {
        m = call(amiga_sysbase, GetMsg, 0, *(ULong *)(window + WINDOW_USERPORT), 0);
        if (!m)
            return NOTHING;
        class = *(ULong *)(m + MESSAGE_CLASS);
        code = *(UWord *)(m + MESSAGE_CODE);
        *x = *(short *)(m + MESSAGE_MOUSE_X);
        *y = *(short *)(m + MESSAGE_MOUSE_Y);
        call(amiga_sysbase, ReplyMsg, 0, 0, m);
    }
    if (class == VANILLAKEY && code) {
        if (keys_typed < CONSOLE_KEEPS) {
            keys_typed++;
            lines_typed += code == 13;
        }
        return code;
    }
    if (class == RAWKEY) {              /* in menus; releases have bit 7 set */
        static const UByte raw[] = { 0x4c, 0x4d, 0x4f, 0x4e, 0x5f, 0x44, 0x43, 0x45, 0x40, 0x42, 0x41 };
        static const short key[] = { KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_HELP, 13, 13, 27, ' ', 9, 8 };
        int i;
        for (i = 0; i < (int)sizeof raw; i++)
            if (raw[i] == code)
                return key[i];
        return OTHER;
    }
    if (class == INTUITICKS)
        return HAND_TICK;
    return class != MOUSEBUTTONS ? OTHER : code == SELECTDOWN ? HAND_CLICK : code == MENUDOWN ? HAND_MENU : OTHER;
}

/* 1: a key has been typed that no one has read yet. The port's list of messages is only looked at. */
int screen_key_waits(void)
{
    ULong m;
    if (amiga_bare)
        return bare_key_waits();
    m = *(ULong *)(*(ULong *)(window + WINDOW_USERPORT) + PORT_MESSAGES);
    for (; *(ULong *)m; m = *(ULong *)m)
        if (*(ULong *)(m + MESSAGE_CLASS) & (VANILLAKEY | RAWKEY))
            return 1;
    return 0;
}

/* Keys typed while the engine was thinking, kept when the clicks among them are dropped. */
static short early[64];
static int early_n, early_at;

int screen_wait(int *x, int *y)
{
    if (early_at < early_n)
        return early[early_at++];
    early_n = early_at = 0;
    for (;;) {
        int k = take_message(x, y);
        if (k > OTHER)
            return k;
        if (k == NOTHING && amiga_bare)
            bare_sleep();
        else if (k == NOTHING)
            call(amiga_sysbase, WaitPort, 0, *(ULong *)(window + WINDOW_USERPORT), 0);
    }
}

void screen_forget_clicks(void)
{
    int k, x, y;
    if (early_at == early_n)
        early_n = early_at = 0;
    while ((k = take_message(&x, &y)) != NOTHING)
        if (k > 0 && early_n < (int)(sizeof early / sizeof *early))
            early[early_n++] = (short)k;
}
