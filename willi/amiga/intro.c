/*
 * intro.c -- the title of CalcSim Chess Amiga 500 and the program's loader in one: "c/intro board" shows the title picture with
 * the tune while the program comes from the disk, and then runs it with the same arguments. The start takes no longer for it: AmigaDOS
 * reads a file one block at a time, and this loader takes whole tracks from trackdisk.device; and it takes c/willi.pak, the same
 * program packed (tools/packhunk.py), which it unpacks while the next track comes.
 *
 * How the file is found: a lock on it names its header block (struct FileLock, fl_Key), and each data block of the disk's
 * file system carries the header block's number, its own place in the file and its length (The AmigaDOS Manual, 3rd ed.,
 * "File Structure"). So the tracks from there on are read as they come, and every block of the file is put in its place. The
 * hunks lie in memory and are linked as LoadSeg() does it, so UnLoadSeg() can free them. Whatever goes
 * otherwise than on our own disk (another drive, another file system, a file in pieces): LoadSeg() loads c/willi.
 *
 * A key or a click ends the tune and the fading. The picture stays, and the program draws its board on the same screen
 * (screen.c): so there is no flash of the empty workbench between the two, and no hole in the memory where the picture was.
 * The table for the search wants 192 KB in one piece, and a machine of 1 MB has no more than one such piece.
 *
 * On the AROS ROM the boot block starts the intro without AmigaDOS (boot.c, bare.c): the picture stands on the program's own copper list,
 * and the boot block names the file's header block.
 *
 * Our own code, MIT licence.
 */
#include "amigaos.h"
#include "bare.h"
#include "sound.h"
#include "intro_data.h"

extern unsigned long intro_waves;               /* sound.c */

typedef unsigned long ULong;
typedef unsigned short UWord;
typedef unsigned char UByte;
#define LONG_AT(block, at) (*(ULong *)((ULong)(block) + (at)))
#define WORD_AT(block, at) (*(UWord *)((ULong)(block) + (at)))
#define BYTE_AT(block, at) (*(UByte *)((ULong)(block) + (at)))

/* exec.library */
#define AllocMem -198
#define AllocAbs -204
#define FreeMem -210
#define FindTask -294
#define AllocSignal -330
#define FreeSignal -336
#define GetMsg -372
#define ReplyMsg -378
#define CloseLibrary -414
#define OpenDevice -444
#define CloseDevice -450
#define DoIO -456
#define SendIO -462
#define CheckIO -468
#define WaitIO -474
#define OpenLibrary -552
#define CopyMem -624
#define CacheClearU -636
/* dos.library */
#define Lock -84
#define UnLock -90
#define LoadSeg -150
/* intuition.library, graphics.library */
#define OpenScreen -198
#define OpenWindow -204
#define ShowTitle -282
#define LoadRGB4 -192
#define WaitTOF -270

#define CMD_READ 2
#define TD_MOTOR 9
#define SECTOR 512
#define TRACK (11 * SECTOR)
#define TRACKS 160
#define TIMES(a, b) ((ULong)(UWord)(a) * (UWord)(b))     /* the 68000's own product, no library's */
#define DATA_BYTES 488                  /* of a data block; before them six longs */
#define MEMF_CLEAR 0x10000ul

static ULong graphics, intuition, screen, window;

/* n / d, where that is below 65,536. */
static UWord quotient(ULong n, UWord d)
{
    __asm__ ("divu.w %1,%0" : "+d" (n) : "d" (d));
    return (UWord)n;
}

static int field_n, over;               /* fields since the picture came; the player has had enough */

static ULong call(ULong base, long offset, long d0, ULong a0, ULong a1)
{
    return amiga_call(base, offset, d0, 0, 0, 0, 0, 0, a0, a1);
}

static ULong exec(long offset, long d0, long d1, ULong a0, ULong a1)
{
    return amiga_call(amiga_sysbase, offset, d0, d1, 0, 0, 0, 0, a0, a1);
}

static ULong dos(long offset, long d1, long d2)
{
    return amiga_call(amiga_dosbase, offset, 0, d1, d2, 0, 0, 0, 0, 0);
}

/* Chip memory for a while, at the upper end of it, so that no hole stays between what the program takes. */
static ULong upper(ULong size)
{
    ULong top = LONG_AT(amiga_sysbase, 62), at = 0;             /* MaxLocMem: 0 on the AROS ROM of an Amiga 4000 */
    if (top > size)
        at = exec(AllocAbs, (long)size, 0, 0, (top - size) & ~7ul);
    return at ? at : exec(AllocMem, (long)size, MEMF_CHIP, 0, 0);
}

void *memset(void *to, int c, unsigned long n)
{
    UByte *p = to;
    while (n--)
        *p++ = (UByte)c;
    return to;
}

/* ---- the picture ---- */

static void unpack(const UByte *s, UByte *to, int row_bytes, int first, int rows)
{
    static ULong lately[4][10];         /* the last four rows, on even addresses */
    UByte (*row)[40] = (UByte (*)[40])lately;
    int y = 0, x = 0, n, zero;
    memset(lately, 0, sizeof lately);
    while ((n = *s++) != 0) {
        zero = n & 128;
        n &= 127;
        while (n-- > 0) {
            if (!zero)
                row[y & 3][x] ^= *s++;
            if (++x == 40) {
                if (y >= first && y < first + rows) {
                    ULong *d = (ULong *)(to + TIMES(y - first, row_bytes)), *r = lately[y & 3];
                    for (x = 0; x < 10; x++)
                        d[x] = r[x];
                }
                x = 0;
                y++;
            }
        }
    }
}

/* The colours at a time: each group comes out of the dark in half a second, one after the other. */
static void light(void)
{
    UWord now[16];
    int i;
    if (field_n > 160)
        return;
    for (i = 0; i < 16; i++) {
        int t = field_n - 20 * groups[i], c = colours[i];
        if (over || t > 32)
            t = 32;
        if (t < 0)
            t = 0;
        now[i] = (UWord)(((c >> 8) * t / 32) << 8 | ((c >> 4 & 15) * t / 32) << 4 | (c & 15) * t / 32);
    }
    if (amiga_bare)
        bare_colours(now, 16);
    else
        call(graphics, LoadRGB4, 16, screen + 44, (ULong)now);
}

static UByte *planes[4];
static int bar_y, bar_bytes, bar_done;

static void bar(int width)
{
    int y;
    if (!screen)
        return;
    for (; bar_done < width; bar_done++)
        for (y = 0; y < BAR_H; y++) {
            int x = BAR_X + bar_done, p;
            for (p = 0; p < 4; p++) {   /* gold: ink 13 */
                UByte *b = planes[p] + TIMES(bar_y + y, bar_bytes) + (x >> 3);
                if (13 >> p & 1)
                    *b |= (UByte)(128 >> (x & 7));
                else
                    *b &= (UByte)~(128 >> (x & 7));
            }
        }
}

static void wait_field(void)
{
    if (amiga_bare)
        bare_field();
    else
        call(graphics, WaitTOF, 0, 0, 0);
}

/* One picture of the title: the light, and whether the player wants on. */
static void field(void)
{
    ULong m, class;
    UWord code;
    int x, y;
    if (!screen)
        return;
    field_n++;
    light();
    while (amiga_bare ? bare_take(&class, &code, &x, &y) : (m = call(amiga_sysbase, GetMsg, 0, LONG_AT(window, 86), 0)) != 0) {
        if (!amiga_bare) {
            class = LONG_AT(m, 20);
            code = WORD_AT(m, 24);
            call(amiga_sysbase, ReplyMsg, 0, 0, m);
        }
        if (class == 0x400 ? code < 0x60 : code == 0x68 || code == 0x69) {
            over = 1;
            tune_stop();
        }
    }
}

extern const char intro_name[];                 /* intro.s */

/* The same without AmigaDOS: the planes are the block's own. `screen` then says only that there is a picture. */
static void title_open_bare(ULong picture)
{
    int rows = bare_rows(), i;
    ULong display = upper(BARE_DISPLAY);
    if (!display)
        return;
    memset((void *)display, 0, BARE_DISPLAY);
    if (!bare_open(display, 1)) {
        bare_close();
        return;
    }
    amiga_bare->display = screen = display;
    bar_bytes = 40;
    bar_y = BAR_Y - (256 - rows) / 2;
    for (i = 0; i < 4; i++) {
        planes[i] = (UByte *)(display + TIMES(i, BARE_PLANE));
        unpack((UByte *)picture + picture_at[i], planes[i], 40, (256 - rows) / 2, rows);
    }
}

static void title_open(ULong picture)
{
    static struct { short left, top, width, height, depth; UByte pens[2]; UWord view, type; ULong font, title, gadgets, bitmap; } ns;
    static struct { short left, top, width, height; UByte pens[2]; ULong idcmp, flags, gadgets, check, title, screen, bitmap;
                    short limits[4]; UWord type; } nw;
    ULong bitmap;
    int rows, i;
    if (amiga_bare) {
        title_open_bare(picture);
        return;
    }
    graphics = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"graphics.library");
    intuition = call(amiga_sysbase, OpenLibrary, 0, 0, (ULong)"intuition.library");
    if (!graphics || !intuition)
        return;
    rows = (BYTE_AT(graphics, 207) & 5) == 1 ? 200 : 256;       /* screen.c: DISPLAY_FLAGS */
    ns.width = nw.width = 320;
    ns.height = nw.height = (short)rows;
    ns.depth = 4;
    ns.type = 15 | 0x100 | 0x80;                /* CUSTOMSCREEN, SCREENQUIET, SCREENBEHIND: unseen until it is dark */
    ns.title = (ULong)intro_name;
    screen = call(intuition, OpenScreen, 0, (ULong)&ns, 0);
    if (!screen)
        return;
    call(intuition, ShowTitle, 0, screen, 0);
    field_n = -1;
    light();
    nw.idcmp = 0x8 | 0x400;                     /* MOUSEBUTTONS, RAWKEY */
    nw.flags = 0x100ul | 0x800ul | 0x1000ul | 0x10000ul;        /* BACKDROP, BORDERLESS, ACTIVATE, RMBTRAP */
    nw.screen = screen;
    nw.type = 15;
    window = call(intuition, OpenWindow, 0, (ULong)&nw, 0);
    if (!window) {
        call(intuition, -66, 0, screen, 0);     /* CloseScreen */
        screen = 0;
        return;
    }
    bitmap = LONG_AT(LONG_AT(window, 50), 4);
    bar_bytes = WORD_AT(bitmap, 0);
    bar_y = BAR_Y - (256 - rows) / 2;
    for (i = 0; i < 4; i++) {
        planes[i] = (UByte *)LONG_AT(bitmap, 8 + 4 * i);
        unpack((UByte *)picture + picture_at[i], planes[i], bar_bytes, (256 - rows) / 2, rows);
    }
    call(intuition, -252, 0, screen, 0);        /* ScreenToFront */
}

/* ---- the disk ---- */

static ULong request[14], port[9];              /* struct IOExtTD's first 48 bytes; struct MsgPort */
static int port_signal = -1, device;

static int disk_open(void)
{
    port_signal = (int)exec(AllocSignal, -1, 0, 0, 0);
    if (port_signal < 0)
        return 0;
    BYTE_AT(port, 8) = 4;
    BYTE_AT(port, 15) = (UByte)port_signal;
    LONG_AT(port, 16) = exec(FindTask, 0, 0, 0, 0);
    LONG_AT(port, 20) = (ULong)port + 24;
    LONG_AT(port, 28) = (ULong)port + 20;
    BYTE_AT(request, 8) = 5;
    LONG_AT(request, 14) = (ULong)port;
    WORD_AT(request, 18) = sizeof request;
    device = amiga_call(amiga_sysbase, OpenDevice, 0, 0, 0, 0, 0, 0, (ULong)"trackdisk.device", (ULong)request) == 0;
    return device;
}

static void disk_close(void)
{
    if (device) {
        WORD_AT(request, 28) = TD_MOTOR;
        LONG_AT(request, 36) = 0;
        exec(DoIO, 0, 0, 0, (ULong)request);
        exec(CloseDevice, 0, 0, 0, (ULong)request);
    }
    if (port_signal >= 0)
        exec(FreeSignal, port_signal, 0, 0, 0);
}

/* ---- the program ---- */

#define MOST_HUNKS 8
static ULong hunk[MOST_HUNKS], hunk_size[MOST_HUNKS];
static UByte empty[MOST_HUNKS];                 /* BSS: nothing in the file */
static int hunks;

/* The packed file, as far as it has come, and the stream that is being unpacked. */
static const UByte *in, *in_end;
static int all_in;                              /* the file is here to its end */
static UByte *out, *out_end;
static int part, unpacked;                      /* the hunk that is filled, or `hunks`: the relocations; all is done */
static ULong relocs, relocs_size;
#define ITEM_MOST 129

/* Numbers at odd addresses, a byte at a time: volatile, for GCC joins the bytes into one read otherwise, and the 68000 stops at that. */
static UWord byte_word(const volatile UByte *p)
{
    UWord high = p[0];
    return (UWord)(high << 8 | p[1]);
}

static ULong byte_long(const volatile UByte *p)
{
    ULong high = byte_word(p);
    return high << 16 | byte_word(p + 2);
}

/* The hunks' memory from the file's first words, before the file's own: so they lie where LoadSeg() would have put them. */
static int hunks_open(const ULong *f)
{
    int i;
    if (f[0] != 0x57504b31 || f[1] > MOST_HUNKS)        /* "WPK1" */
        return 0;
    for (i = 0; i < (int)f[1]; i++) {
        ULong size = (f[2 + i] & 0x3ffffffful) * 4 + 8, at;
        at = exec(AllocMem, (long)size, (long)(MEMF_CLEAR | (f[2 + i] >> 30 & 1 ? MEMF_CHIP : 1ul)), 0, 0);
        if (!at)
            return 0;
        hunk[hunks] = at;
        hunk_size[hunks++] = size;
        LONG_AT(at, 0) = size;                  /* as dos.library keeps it: the size, the next hunk, the contents */
        if (i)
            LONG_AT(hunk[i - 1], 4) = (at + 4) >> 2;
        empty[i] = (UByte)(f[2 + i] >> 31);
    }
    return 1;
}

static void hunks_free(void)
{
    while (hunks > 0) {
        hunks--;
        exec(FreeMem, (long)hunk_size[hunks], 0, 0, hunk[hunks]);
    }
}


/* The next stream: a hunk's contents, or the relocations. */
static int next_part(void)
{
    ULong n;
    if (part == hunks) {
        unpacked = 1;
        return 0;
    }
    do
        part++;
    while (part < hunks && empty[part]);
    n = byte_long(in);
    in += 4;
    if (part < hunks) {
        if (n > hunk_size[part] - 8)
            return 0;
        out = (UByte *)hunk[part] + 8;
    } else {
        relocs_size = n;
        relocs = exec(AllocMem, (long)n, 1, 0, 0);
        if (!relocs)
            return 0;
        out = (UByte *)relocs;
    }
    out_end = out + n;
    return 1;
}

/* Some items more; 0: nothing to do until more of the file is here (or at the end). */
static int unpack_items(int items)
{
    while (items-- > 0) {
        int c;
        long back;
        if (unpacked || (!all_in && in_end - in < ITEM_MOST) || in >= in_end)
            return unpacked = unpacked || (out == out_end && part == hunks), 0;
        if (out == out_end && !next_part())
            return 0;
        c = *in++;
        if (c < 128) {
            const UByte *s = in;
            UByte *d = out;
            in += c + 1;
            out += c + 1;
            do
                *d++ = *s++;
            while (--c >= 0);
        } else {
            const UByte *s;
            UByte *d = out;
            if (c < 192) {
                back = *in++ + 1;
                c -= 128 - 1;                   /* bytes less one, as above */
            } else {
                back = byte_word(in) + 1L;
                in += 2;
                c -= 192 - 2;
            }
            s = d - back;
            out += c + 1;
            do
                *d++ = *s++;
            while (--c >= 0);
        }
    }
    return 1;
}

/* Each long of the lists (tools/packhunk.py) gets its hunk's address added. */
static void relocate(void)
{
    const UByte *r = (const UByte *)relocs;
    int from, to;
    for (from = 0; from < hunks; from++)
        for (to = 0; !empty[from] && to < hunks; to++) {
            ULong at = hunk[from] + 8 - 2;
            int d;
            while ((d = *r++) != 0) {
                if (d == 255) {
                    d = byte_word(r);
                    r += 2;
                }
                at += (ULong)(UWord)d << 1;
                if (d != 0xffff)
                    LONG_AT(at, 0) += hunk[to] + 8;
            }
        }
}

/* The beam is above where it was: another field has begun. */
static int new_field(void)
{
    static UWord last;
    UWord now = (UWord)(*(volatile ULong *)0xdff004 >> 8 & 0x1ff);
    int is = now < last;
    last = now;
    return is;
}

/* Reads a track; meanwhile what is here is unpacked and the picture goes on. 0: an error. */
static int track(int n, ULong to)
{
    int before = field_n;
    WORD_AT(request, 28) = CMD_READ;
    LONG_AT(request, 36) = TRACK;
    LONG_AT(request, 40) = to;
    LONG_AT(request, 44) = TIMES(n, TRACK);
    exec(SendIO, 0, 0, 0, (ULong)request);
    while (!exec(CheckIO, 0, 0, 0, (ULong)request)) {
        if (new_field())
            field();
        if (!hunks || !unpack_items(16)) {
            wait_field();
            field();
        }
    }
    exec(WaitIO, 0, 0, 0, (ULong)request);
    if (field_n == before) {            /* KickSlopStart comes back only with the track read: the time that this took */
        field_n += 12;
        field();
        if (hunks)
            unpack_items(4000);
    }
    return BYTE_AT(request, 31) == 0;
}

/* The packed file by whole tracks; the program's first hunk as a BPTR, or 0. */
static ULong load(const char *name)
{
    ULong lock = 0, header, buffer = 0, file = 0, size = 0, room = 0, got = 0, first = 0;
    int t, s;
    if (amiga_bare)
        header = amiga_bare->key[1];
    else {
        lock = dos(Lock, (long)name, -2);
        if (!lock)
            return 0;
        header = LONG_AT(lock << 2, 4);         /* fl_Key */
        dos(UnLock, (long)lock, 0);
    }
    if (header < 2 || header >= TRACKS * 11 || !disk_open())
        return 0;
    buffer = upper(TRACK);
    for (t = quotient(header, 11); buffer && t < TRACKS && !all_in && track(t, buffer); t++) {
        for (s = 0; s < 11; s++) {
            ULong b = buffer + s * SECTOR, n;
            if (TIMES(t, 11) + s == header) {
                if (LONG_AT(b, 0) != 2 || LONG_AT(b, 4) != header || LONG_AT(b, 508) != (ULong)-3)
                    break;
                size = LONG_AT(b, 324);
                room = (size + DATA_BYTES + 3) & ~3ul;
            }
            if (!size || all_in || LONG_AT(b, 0) != 8 || LONG_AT(b, 4) != header)
                continue;
            if (!file) {                        /* the file's first words */
                if (!hunks_open((ULong *)(b + 24)))
                    break;
                file = exec(AllocMem, (long)room, 1, 0, 0);
                in = (UByte *)file + 8 + 4 * hunks;
                part = -1;
            }
            n = LONG_AT(b, 12);
            if (!file || TIMES(LONG_AT(b, 8) - 1, DATA_BYTES) != got || n > DATA_BYTES || got + n > size)
                break;                          /* not the block that follows */
            exec(CopyMem, DATA_BYTES, 0, b + 24, file + got);
            got += n;
            in_end = (UByte *)file + got;
            all_in = got == size;
        }
        if (s < 11)
            break;
        bar(quotient(TIMES(got >> 7, BAR_W), (UWord)((size >> 7) + 1)));
    }
    disk_close();
    while (all_in && unpack_items(100))
        if (new_field())
            field();
    if (unpacked) {
        relocate();
        if (WORD_AT(amiga_sysbase, 20) >= 37)
            exec(CacheClearU, 0, 0, 0, 0);      /* the program came as data, and a 68040 may hold it back */
        bar(BAR_W);
        first = (hunk[0] + 4) >> 2;
    } else
        hunks_free();
    if (relocs)
        exec(FreeMem, (long)relocs_size, 0, 0, relocs);
    if (file)
        exec(FreeMem, (long)room, 0, 0, file);
    if (buffer)
        exec(FreeMem, TRACK, 0, 0, buffer);
    return first;
}

/* A hunk as LoadSeg() of Kickstart 1.3 lays it out: before the BPTR to the next stands the size of its block. */
static int is_hunk(ULong at, ULong contents)
{
    ULong size = LONG_AT(at, -4);
    return size >= contents + 8 && size <= contents + 16;
}

/* Nothing to play: the picture goes, for the words stand on the screen behind it. */
static void give_up(void)
{
    static const char words[] = "CalcSim Chess: not enough free memory, or the disk cannot be read.\n"
        "It runs on an Amiga with 1 MB and Kickstart 1.3 or KickSlopStart.\n";
    if (amiga_bare) {
        bare_say("CalcSim Chess: not enough free\nmemory, or the disk cannot be read.\nIt runs on an Amiga with 1 MB.\n\nA click starts the machine again.");
        return;
    }
    if (window)
        call(intuition, -72, 0, window, 0);     /* CloseWindow */
    if (screen)
        call(intuition, -66, 0, screen, 0);     /* CloseScreen */
    window = screen = 0;
    amiga_call(amiga_dosbase, -48, 0, (long)dos(-60, 0, 0), (long)words, sizeof words - 1, 0, 0, 0, 0);     /* Write(Output()) */
}

ULong intro_known;                              /* intro.s: the intro's own hunks may be given back */

ULong intro(void)
{
    ULong bss = amiga_next_hunk(), data = LONG_AT(bss, 0) << 2, size = LONG_AT(data, -4), first, picture;
    int old = amiga_bare || WORD_AT(amiga_dosbase, 20) == 34;         /* lib_Version: Kickstart 1.3's, whose disk's blocks load() reads */
    int known = is_hunk(data, RAW_BYTES);              /* then the intro can give its hunks back */
    intro_waves = exec(AllocMem, WAVES_BYTES, MEMF_CHIP, 0, 0);
    if (intro_waves)
        exec(CopyMem, WAVES_BYTES, 0, data + 4, intro_waves);
    /* The packed picture goes out of the way of the program's hunks: its own, the last, is given back at once. */
    picture = known ? upper(size) : 0;
    if (picture) {
        exec(CopyMem, (long)size - 8, 0, data + 4, picture);
        LONG_AT(bss, 0) = 0;
        exec(FreeMem, (long)size, 0, 0, data - 4);
        title_open(picture);
        exec(FreeMem, (long)size, 0, 0, picture);
    } else {
        title_open(data + 4);
        if (known) {
            LONG_AT(bss, 0) = 0;
            exec(FreeMem, (long)size, 0, 0, data - 4);
        }
    }
    sound_open();
    tune_play();
    first = old ? load("c/willi.pak") : 0;
    if (!first && !amiga_bare) {                       /* nothing moves while AmigaDOS loads: the picture at once in its full light */
        field_n = 160;
        if (screen)
            light();
        first = dos(LoadSeg, (long)"c/willi", 0);
    }
    while (screen && field_n < 100 && !over) {          /* from a fast disk: time for the light to come up */
        wait_field();
        field();
    }
    sound_close();
    if (amiga_bare) {
        if (!screen)
            first = 0;                  /* no picture, no board */
        if (!first)
            give_up();
        bare_close();
    }
    if (!first && !amiga_bare)
        give_up();
    intro_known = (ULong)known;
    if (intro_waves)
        exec(FreeMem, WAVES_BYTES, 0, 0, intro_waves);
    /* the screen and its window stay: the program takes them for its board */
    if (intuition)
        call(amiga_sysbase, CloseLibrary, 0, 0, intuition);
    if (graphics)
        call(amiga_sysbase, CloseLibrary, 0, 0, graphics);
    return first;
}
