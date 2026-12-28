/*
 * bare.c -- CalcSim Chess on a machine without AmigaDOS: the picture, the keys, the mouse, the clock and the reading of a file.
 *
 * For the AROS ROM. AmigaDOS and its window take about 205 KB of the 1 MB there, and a screen of intuition.library 58 KB of the
 * expansion memory beside its picture (measured, docs/MEASUREMENTS.md); the engine with its table of 192 KB and the network need both.
 * So on that ROM the boot block (boot.c) starts the intro itself, and the program shows its picture by a copper list of its own.
 * On Kickstart 1.3 and KickSlopStart nothing of this runs.
 *
 * The ROM still serves the machine: exec, trackdisk.device for the disk, and input.device for keys and mouse. A handler in front
 * of intuition's takes every event. A server in the chain of the vertical blank counts the time and wakes the program.
 *
 * Registers and the form of copper lists and sprites: Amiga Hardware Reference Manual, chapters 2 to 4; events and handlers:
 * Amiga ROM Kernel Reference Manual, Devices, "Input Device". The intro is built with it as well (-DTUNE_ONLY).
 *
 * Our own code, MIT licence.
 */
#include "amigaos.h"
#include "bare.h"

typedef unsigned long ULong;
typedef unsigned short UWord;
typedef unsigned char UByte;

#define CUSTOM(at) (*(volatile UWord *)(0xdff000 + (at)))
#define CUSTOM_LONG(at) (*(volatile ULong *)(0xdff000 + (at)))
#define COP1LC 0x080
#define COPJMP1 0x088
#define DMACON 0x096
#define BYTE_AT(block, at) (*((UByte *)(block) + (at)))
#define WORD_AT(block, at) (*(UWord *)((UByte *)(block) + (at)))
#define LONG_AT(block, at) (*(ULong *)((UByte *)(block) + (at)))

/* exec.library */
#define AddIntServer -168
#define RemIntServer -174
#define FindTask -294
#define AllocMem -198
#define Wait -318
#define Signal -324
#define AllocSignal -330
#define FreeSignal -336
#define CloseLibrary -414
#define OpenDevice -444
#define CloseDevice -450
#define DoIO -456
#define OpenLibrary -552
#define VERTB 5
/* graphics.library */
#define Text -60
#define InitRastPort -198
#define LoadView -222
#define Move -240
#define SetAPen -342
#define InitBitMap -390
#define DISPLAY_FLAGS 207               /* GfxBase, the low byte: bit 0 NTSC, bit 2 PAL */

static ULong shown;                     /* the display's block */
static ULong port[9], request[14];      /* struct MsgPort; struct IOExtTD's first 48 bytes, or an IOStdReq */
static ULong handler[6], server[6];     /* struct Interrupt, 22 bytes each */
static ULong task, signals;
static int signal_n = -1;
static int letters, height, ntsc;

static volatile ULong fields;
static volatile UByte tick, field_wanted;

static struct { UWord class, code; short x, y; } queue[32];
static volatile UByte put, got;
#define NEXT(n) ((UByte)(((n) + 1) & 31))

static short pointer_x, pointer_y;      /* in points */
static short rest_x, rest_y;            /* the mouse's steps not yet used: two a point */

static ULong exec(long offset, long d0, long d1, ULong a0, ULong a1)
{
    return amiga_call(amiga_sysbase, offset, d0, d1, 0, 0, 0, 0, a0, a1);
}

/* ---- the picture ---- */

/* An arrow, tip at the upper left: colour 1 (the inside) and 2 (the rim) of the sprite. */
static const UWord arrow[] = {
    0x0000, 0xc000,  0x4000, 0xa000,  0x6000, 0x9000,  0x7000, 0x8800,  0x7800, 0x8400,  0x7c00, 0x8200,
    0x7e00, 0x8100,  0x7800, 0x8700,  0x5800, 0xa400,  0x0c00, 0xd200,  0x0c00, 0x1200,  0x0000, 0x0c00
};
#define ARROW_ROWS ((int)(sizeof arrow / 4))
#define FIRST_LINE 0x2c
#define FIRST_POINT 0x81

static void place_pointer(void)
{
    UWord *s = (UWord *)(shown + BARE_POINTER);
    UWord v = (UWord)(FIRST_LINE + pointer_y), end = (UWord)(v + ARROW_ROWS), h = (UWord)(FIRST_POINT - 1 + pointer_x);
    s[0] = (UWord)(v << 8 | h >> 1);
    s[1] = (UWord)(end << 8 | (v >> 8) << 2 | (end >> 8) << 1 | (h & 1));
}

static UWord *colours_at;

static void make_list(void)
{
    static const UWord form[] = {
        0x1fc, 0, 0x106, 0x0c00,        /* as the first chips, on a machine with later ones */
        0x100, 0x4200, 0x102, 0, 0x104, 0x0024, 0x108, 0, 0x10a, 0, 0x08e, FIRST_LINE << 8 | FIRST_POINT, 0x092, 0x0038, 0x094, 0x00d0
    };
    UWord *c = (UWord *)(shown + BARE_LIST), *s = (UWord *)(shown + BARE_POINTER);
    int i;
    for (i = 0; i < (int)(sizeof form / sizeof *form); i++)
        *c++ = form[i];
    *c++ = 0x090;
    *c++ = (UWord)(((FIRST_LINE + height) & 0xff) << 8 | 0xc1);
    for (i = 0; i < 12; i++) {          /* eight sprites, the last seven empty, and four planes */
        ULong at = i > 7 ? shown + (ULong)(i - 8) * BARE_PLANE : shown + BARE_POINTER + (i ? 4 + 4 * ARROW_ROWS : 0);
        UWord r = (UWord)(i > 7 ? 0x0e0 + 4 * (i - 8) : 0x120 + 4 * i);
        *c++ = r;
        *c++ = (UWord)(at >> 16);
        *c++ = (UWord)(r + 2);
        *c++ = (UWord)at;
    }
    for (i = 0; i < 20; i++) {
        *c++ = (UWord)(0x180 + 2 * i);
        *c++ = 0;
    }
    *c++ = 0xffff;
    *c++ = 0xfffe;
    for (i = 0; i < 2 * ARROW_ROWS; i++)
        s[2 + i] = arrow[i];
    s[2 + i] = s[3 + i] = 0;
}

void bare_colours(const unsigned short *rgb, int n)
{
    int i;
    for (i = 0; i < n; i++)
        colours_at[2 * i + 1] = rgb[i];
}

/* ---- keys and mouse ---- */

static void event(ULong class, UWord code)
{
    UByte n = NEXT(put);
    if (n == got)
        return;                         /* thirty-one wait already */
    queue[put].class = (UWord)(class >> 8 | class);     /* the four classes stay apart in a word */
    queue[put].code = code;
    queue[put].x = pointer_x;
    queue[put].y = pointer_y;
    put = n;
    exec(Signal, (long)signals, 0, 0, task);
}
#define SHORT(class) ((UWord)((class) >> 8 | (class)))

static short moved(short *rest, short by, short *at, short most)
{
    short all = (short)(*rest + by), points = (short)(all / 2);
    *rest = (short)(all - 2 * points);
    points = (short)(*at + points);
    return *at = points < 0 ? 0 : points > most ? most : points;
}

/* The keys of the American keyboard by their numbers, plain and with Shift: Kickstart's own standard. */
static const char plain[] = "`1234567890-=\\\0" "0qwertyuiop[]\0" "123asdfghjkl;'\0\0" "456\0zxcvbnm,./\0" ".789 \b\t\r\r\033\177";
static const char shifted[] = "~!@#$%^&*()_+|\0" "0QWERTYUIOP{}\0" "123ASDFGHJKL:\"\0\0" "456\0ZXCVBNM<>?\0" ".789 \b\t\r\r\033\177";
#define KEYS 0x47

/* All events since the last call, from input.device's task (amigaos.s, intro.s: amiga_input_handler). None goes on to intuition. */
void amiga_input_events(const UByte *e)
{
    for (; e; e = *(const UByte *const *)e) {
        UWord code = WORD_AT(e, 6), q = WORD_AT(e, 8);
        if (e[4] == 1 && !(code & 0x80)) {              /* a key goes down, or repeats */
            if (!letters)
                event(BARE_RAW, code);
            else if (code < KEYS || code == 0x4a) {
                UByte c = code == 0x4a ? '-' : (UByte)(q & 3 ? shifted : plain)[code];
                if (q & 4 && c >= 'a' && c <= 'z')
                    c = (UByte)(c - 32);
                if (q & 8 && c >= '@' && c < 0x7f)
                    c &= 31;
                if (c)
                    event(BARE_LETTER, c);
            }
        } else if (e[4] == 2) {                         /* the mouse */
            moved(&rest_x, (short)WORD_AT(e, 10), &pointer_x, 319);
            moved(&rest_y, (short)WORD_AT(e, 12), &pointer_y, (short)(height - 1));
            if (LONG_AT(shown, BARE_POINTER))
                place_pointer();
            if ((code & 0x7f) < 0x7f)
                event(BARE_MOUSE, code);
        }
    }
}

/* Every vertical blank, in an interrupt. */
void amiga_field_count(void)
{
    static UByte fifth;
    int wake = field_wanted;
    CUSTOM_LONG(COP1LC) = shown + BARE_LIST;    /* the ROM's own view is empty and stays away */
    fields++;
    if (++fifth == 5) {
        fifth = 0;
        tick = 1;
        wake = 1;
    }
    if (wake) {
        field_wanted = 0;
        exec(Signal, (long)signals, 0, 0, task);
    }
}

void bare_letters(int on) { letters = on; }

int bare_take(unsigned long *class, unsigned short *code, int *x, int *y)
{
    if (put != got) {
        UWord k = queue[got].class;
        *class = k == SHORT(BARE_MOUSE) ? BARE_MOUSE : k == SHORT(BARE_RAW) ? BARE_RAW : BARE_LETTER;
        *code = queue[got].code;
        *x = queue[got].x;
        *y = queue[got].y;
        got = NEXT(got);
        return 1;
    }
    if (!tick)
        return 0;
    tick = 0;
    *class = BARE_TICK;
    *code = 0;
    *x = pointer_x;
    *y = pointer_y;
    return 1;
}

int bare_key_waits(void)
{
    UByte n;
    for (n = got; n != put; n = NEXT(n))
        if (queue[n].class != SHORT(BARE_MOUSE))
            return 1;
    return 0;
}

void bare_sleep(void)
{
    while (put == got && !tick)
        exec(Wait, (long)signals, 0, 0, 0);
}

void bare_field(void)
{
    ULong n = fields;
    while (fields == n) {
        field_wanted = 1;
        exec(Wait, (long)signals, 0, 0, 0);
    }
}

#ifndef TUNE_ONLY
unsigned long bare_ticks(void)
{
    ULong n = fields;
    return ntsc ? n - n / 6 : n;
}
#endif

/* ---- the devices ---- */

static int make_port(void)
{
    signal_n = (int)exec(AllocSignal, -1, 0, 0, 0);
    if (signal_n < 0)
        return 0;
    signals = 1ul << signal_n;
    task = exec(FindTask, 0, 0, 0, 0);
    return 1;
}

/* An open request for a device. Its answers come with the program's one signal, which every waiting here takes as a hint only. */
static int device_open(const char *name)
{
    int i;
    for (i = 0; i < 9; i++)
        port[i] = 0;
    for (i = 0; i < 14; i++)
        request[i] = 0;
    BYTE_AT(port, 8) = 4;
    BYTE_AT(port, 15) = (UByte)signal_n;
    LONG_AT(port, 16) = task;
    LONG_AT(port, 20) = (ULong)port + 24;
    LONG_AT(port, 28) = (ULong)port + 20;
    BYTE_AT(request, 8) = 5;
    LONG_AT(request, 14) = (ULong)port;
    WORD_AT(request, 18) = sizeof request;
    return amiga_call(amiga_sysbase, OpenDevice, 0, 0, 0, 0, 0, 0, (ULong)name, (ULong)request) == 0;
}

static void device_close(void)
{
    exec(CloseDevice, 0, 0, 0, (ULong)request);
}

static int device_do(int command, long length, ULong data, ULong offset)
{
    WORD_AT(request, 28) = (UWord)command;
    LONG_AT(request, 36) = (ULong)length;
    LONG_AT(request, 40) = data;
    LONG_AT(request, 44) = offset;
    return (exec(DoIO, 0, 0, 0, (ULong)request) & 0xff) == 0;
}

/* input.device: IND_ADDHANDLER 9, IND_REMHANDLER 10 */
static int hand(int command)
{
    int done;
    if (!device_open("input.device"))
        return 0;
    done = device_do(command, 0, (ULong)handler, 0);
    device_close();
    return done;
}

extern void amiga_input_handler(void), amiga_field_server(void);

int bare_rows(void)
{
    ULong graphics = exec(OpenLibrary, 0, 0, 0, (ULong)"graphics.library");
    ntsc = graphics && (BYTE_AT(graphics, DISPLAY_FLAGS) & 5) == 1;
    if (graphics)
        exec(CloseLibrary, 0, 0, 0, graphics);
    return ntsc ? 200 : 256;
}

int bare_open(unsigned long display, int fresh)
{
    ULong graphics;
    height = bare_rows();
    if (!make_port())
        return 0;
    shown = display;
    colours_at = (UWord *)(display + BARE_LIST) + 2 * (10 + 1 + 24);
    if (fresh) {
        make_list();
        graphics = exec(OpenLibrary, 0, 0, 0, (ULong)"graphics.library");
        if (graphics) {
            amiga_call(graphics, LoadView, 0, 0, 0, 0, 0, 0, 0, 0);
            exec(CloseLibrary, 0, 0, 0, graphics);
        }
    }
    pointer_x = 160;
    pointer_y = (short)(height / 2);
    if (!fresh)                         /* the title has no pointer */
        place_pointer();
    put = got = tick = 0;
    BYTE_AT(server, 8) = BYTE_AT(handler, 8) = 2;               /* NT_INTERRUPT */
    BYTE_AT(server, 9) = 10;
    BYTE_AT(handler, 9) = 60;                                   /* before intuition's, 50 */
    LONG_AT(server, 10) = LONG_AT(handler, 10) = (ULong)"willi";
    LONG_AT(server, 18) = (ULong)amiga_field_server;
    LONG_AT(handler, 18) = (ULong)amiga_input_handler;
    exec(AddIntServer, VERTB, 0, 0, (ULong)server);
    bare_field();
    if (fresh) {
        CUSTOM(COPJMP1) = 0;
        CUSTOM(DMACON) = 0x83a0;                                /* planes, copper and sprites */
    }
    return hand(9);
}

void bare_close(void)
{
    if (signal_n < 0)
        return;
    hand(10);
    exec(RemIntServer, VERTB, 0, 0, (ULong)server);
    exec(FreeSignal, signal_n, 0, 0, 0);
    signal_n = -1;
}

/* Text on an empty picture in the ROM's letters, and then nothing until a key or a click. Without memory even for the
 * picture the background is red. */
void bare_say(const char *text)
{
    static ULong bitmap[10], rastport[25];      /* struct BitMap, 40 bytes; struct RastPort, 100 */
    static const UWord two[2] = { 0x112, 0xfff };
    ULong graphics = exec(OpenLibrary, 0, 0, 0, (ULong)"graphics.library"), class, *p;
    UWord code;
    int i, x, y;
    if (!amiga_bare->display)
        amiga_bare->display = exec(AllocMem, BARE_DISPLAY, MEMF_CHIP, 0, 0);
    if (!graphics || !amiga_bare->display || (signal_n < 0 && !bare_open(amiga_bare->display, 1)))
        for (;;)
            CUSTOM(0x180) = 0xf00;
    for (p = (ULong *)shown, i = BARE_LIST / 4; i > 0; i--)
        *p++ = 0;
    bare_colours(two, 2);
    amiga_call(graphics, InitBitMap, 4, 320, 256, 0, 0, 0, (ULong)bitmap, 0);
    for (i = 0; i < 4; i++)
        bitmap[2 + i] = shown + (ULong)i * BARE_PLANE;
    amiga_call(graphics, InitRastPort, 0, 0, 0, 0, 0, 0, 0, (ULong)rastport);
    rastport[1] = (ULong)bitmap;
    amiga_call(graphics, SetAPen, 1, 0, 0, 0, 0, 0, 0, (ULong)rastport);
    for (y = 80; *text; y += 12) {
        for (i = 0; text[i] && text[i] != '\n'; i++)
            ;
        amiga_call(graphics, Move, 8, y, 0, 0, 0, 0, 0, (ULong)rastport);
        amiga_call(graphics, Text, i, 0, 0, 0, 0, 0, (ULong)text, (ULong)rastport);
        text += i + (text[i] == '\n');
    }
    do
        bare_sleep();
    while (!bare_take(&class, &code, &x, &y) || class == BARE_TICK || (code & 0x80));
}

/* ---- a file ---- */

#ifndef TUNE_ONLY
/* The blocks of AmigaDOS's first file system one after the other (The AmigaDOS Manual, "File Structure"): a file's header names
 * its first data block, and each data block, 488 bytes behind six longs, its length and the next. */
#define SECTOR 512
static ULong sector;                    /* chip memory, for trackdisk.device */
static ULong next_block, at, left;

static int read_block(ULong n)
{
    return n && n < 1760 && device_do(2, SECTOR, sector, n << 9);
}

int bare_file(unsigned long key)
{
    sector = amiga_allocmem(SECTOR, MEMF_CHIP);
    if (!sector || !device_open("trackdisk.device")) {
        if (sector)
            amiga_freemem(sector, SECTOR);
        return 0;
    }
    left = 0;
    next_block = read_block(key) && LONG_AT(sector, 0) == 2 ? LONG_AT(sector, 16) : 0;
    if (!next_block)
        bare_file_end();
    return next_block != 0;
}

long bare_read(unsigned char *to, long n)
{
    long done = 0;
    while (done < n) {
        if (!left) {
            if (!next_block)
                break;
            if (!read_block(next_block) || LONG_AT(sector, 0) != 8 || LONG_AT(sector, 12) > SECTOR - 24)
                return -1;
            next_block = LONG_AT(sector, 16);
            left = LONG_AT(sector, 12);
            at = sector + 24;
        }
        for (; left && done < n; left--, done++)
            *to++ = *(UByte *)at++;
    }
    return done;
}

void bare_file_end(void)
{
    device_do(9, 0, 0, 0);              /* the motor */
    device_close();
    amiga_freemem(sector, SECTOR);
}
#endif
