/*
 * bustime.c -- BUSTIME for the Atari Falcon030: how much time video and sound take from the processor.
 *
 * Interrupts off, data cache off, six loops of 16 equal instructions are timed with the MFP's timers A and B in a
 * number of video modes, and in one of them with sound playing from memory. Each loop runs for about a millisecond and
 * is timed at 20 places spread evenly over the picture field. The mean over the places is the mean over a field; the
 * single places show the lit lines and the border.
 *
 * Everything goes into BUSTIME.TXT in the current directory. Nothing else is written to a disk.
 *
 * MIT licence, see LICENSE at the top of the repository.
 * Sources: The Atari Compendium (S. Sanders, 1994), chapters 2 to 4 and appendix B; MC68901 and MC68030 user's manuals.
 */
typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned long u32;

long trap_call(long trap, const short *words, long count);
long irq_off(void);
void irq_set(long sr);
long cache_set(long cacr);
void timers_start(void);
long timers_read(void);
void loop_register(void *, long);
void loop_readword(void *, long);
void loop_readlong(void *, long);
void loop_writelong(void *, long);
void loop_nop(void *, long);

#define REG8(a) (*(volatile u8 *)(a))
#define REG16(a) (*(volatile u16 *)(a))
#define REG32(a) (*(volatile u32 *)(a))
#define HI(x) (short)((long)(x) >> 16), (short)(long)(x)
#define CALL(trap, ...) trap_call(trap, (const short[]){__VA_ARGS__}, sizeof((const short[]){__VA_ARGS__}) / 2)
#define COOKIE(a, b, c, d) ((u32)(a) << 24 | (u32)(b) << 16 | (c) << 8 | (d))
#define GEMDOS 1
#define XBIOS 14

enum { PLACES = 20, TURN = 16, SCREEN = 640 * 1024L, WORK = 32 * 1024L };

/* The report. */
static char text[32768];
static long used;

static void put(const char *s)
{
    while (*s && used < (long)sizeof text)
        text[used++] = *s++;
}

static void number(u32 n, int base, int width, char fill)
{
    char digits[12];
    int i = 0;
    do {
        digits[i++] = "0123456789ABCDEF"[n % base];
        n /= base;
    } while (n);
    for (; width > i; width--)
        put((char[]){fill, 0});
    while (i)
        put((char[]){digits[--i], 0});
}

static void hundredths(u32 n, int width)
{
    number(n / 100, 10, width - 3, ' ');
    put(".");
    number(n % 100, 10, 2, '0');
}

static void field(const char *name, u32 value, int digits)
{
    put(name);
    number(value, 16, digits, '0');
}

/* Time in steps of 4 periods of 2.4576 MHz (1.63 us), up to 20.8 ms: B gives the steps modulo 256, A the rough number. */
static long steps(long timers)
{
    long rough = ((256 - (timers >> 16 & 255)) & 255) * 50 + 25;
    long fine = (256 - (timers & 255)) & 255;
    long n = (rough & ~255L) + fine;
    if (n - rough > 128)
        n -= 256;
    else if (rough - n > 128)
        n += 256;
    return n < 0 ? 0 : n;
}

static void wait_steps(long n)
{
    timers_start();
    while (((256 - REG8(0xfffffa1f)) & 255) * 50 < n)
        ;
}

/* The next vertical blank, seen by the system's counter _frclock. */
static void wait_field(void)
{
    u32 now = REG32(0x466);
    while (REG32(0x466) == now)
        ;
}

typedef struct {
    const char *name;
    void (*run)(void *, long);
    int memory;                 /* 0 none, 1 ST RAM, 2 ROM */
    long cache;                 /* the instruction cache on (with a clear) or off, the data cache cleared and off */
    long turns;
} Loop;

static Loop loops[] = {
    {"register", loop_register, 0, 0x0809, 0},
    {"read.w", loop_readword, 1, 0x0809, 0},
    {"read.l", loop_readlong, 1, 0x0809, 0},
    {"write.l", loop_writelong, 1, 0x0809, 0},
    {"rom.l", loop_readlong, 2, 0x0809, 0},
    {"fetch", loop_nop, 0, 0x0808, 0},
};
enum { LOOPS = sizeof loops / sizeof *loops };

static u8 *work;
static long field_steps;

/* One run, `delay` steps after a vertical blank. */
static long time_loop(const Loop *l, long delay)
{
    void *memory = l->memory == 2 ? (void *)0xe00000 : work;
    long sr, cache, t;
    wait_field();
    sr = irq_off();
    cache = cache_set(l->cache);
    if (delay)
        wait_steps(delay);
    l->run(memory, 1);          /* fills the instruction cache */
    timers_start();
    l->run(memory, l->turns);
    t = steps(timers_read());
    cache_set((cache & 0x3313) | 0x0808);
    irq_set(sr);
    return t;
}

/* The turns that take about a millisecond (614 steps), found once and then kept for every mode. */
static void find_turns(Loop *l)
{
    l->turns = 8;
    while (l->turns < 256 && time_loop(l, 0) < 400)
        l->turns *= 2;
    l->turns = l->turns * 614 / time_loop(l, 0);
    if (l->turns * TURN * 4 > WORK)
        l->turns = WORK / (TURN * 4);
}

static long measure_field(void)
{
    long sr, n = 0, i;
    for (i = 0; i < 8; i++) {
        wait_field();
        timers_start();
        wait_field();
        sr = irq_off();
        n += steps(timers_read());
        irq_set(sr);
    }
    return n / 8;
}

static void measure(const char *sound)
{
    static const u32 video[] = {0xffff820e, 0xffff8210, 0xffff8260, 0xffff8266, 0xffff82c0, 0xffff82c2, 0xffff8282,
        0xffff8284, 0xffff8286, 0xffff8288, 0xffff828a, 0xffff82a2, 0xffff82a8, 0xffff82aa};
    int i, place;
    field_steps = measure_field();
    put("registers");
    for (i = 0; i < (int)(sizeof video / sizeof *video); i++) {
        field(" ", video[i] & 0xffff, 4);
        field("=", REG16(video[i]), 4);
    }
    put("\r\nfield ");
    number(field_steps, 10, 0, ' ');
    put(" steps, sound ");
    put(sound);
    put("\r\n");
    for (i = 0; i < LOOPS; i++) {
        long total = 0, t[PLACES];
        for (place = 0; place < PLACES; place++)
            total += t[place] = time_loop(&loops[i], field_steps * place / PLACES);
        put(loops[i].name);
        for (place = 0; loops[i].name[place]; place++)
            ;
        for (; place < 9; place++)
            put(" ");
        /* clocks of 16 MHz for one instruction, in hundredths: a step is 26.11 clocks of 16.0425 MHz */
        hundredths((u32)total * 2611 / (loops[i].turns * TURN * PLACES), 6);
        put(" |");
        for (place = 0; place < PLACES; place++) {
            put(" ");
            number(t[place], 10, 0, ' ');
        }
        put("\r\n");
    }
}

/* Sound from memory: `tracks` stereo tracks of 16 bits at 49,170 Hz, played over and over; 0 stops it. */
static void play(int tracks)
{
    u32 from = (u32)work, to = from + WORK;
    REG8(0xffff8901) = 0;
    if (!tracks)
        return;
    REG8(0xffff8903) = from >> 16;
    REG8(0xffff8905) = from >> 8;
    REG8(0xffff8907) = from;
    REG8(0xffff890f) = to >> 16;
    REG8(0xffff8911) = to >> 8;
    REG8(0xffff8913) = to;
    REG8(0xffff8920) = tracks - 1;
    REG8(0xffff8921) = 0x43;            /* 16 bits, stereo */
    REG8(0xffff8935) = 1;               /* 49,170 Hz */
    REG8(0xffff8901) = 3;               /* play, and again from the beginning */
}

static u32 sound_place(void)
{
    return (u32)REG8(0xffff8909) << 16 | (u32)REG8(0xffff890b) << 8 | REG8(0xffff890d);
}

static u32 cookie(u32 name)
{
    u32 *jar = (u32 *)REG32(0x5a0);
    for (; jar && *jar; jar += 2)
        if (*jar == name)
            return jar[1];
    return 0xffffffff;
}

static void print(const char *s)
{
    CALL(GEMDOS, 9, HI(s));
}

static const struct {
    const char *name;
    short mode;
    short vga, rgb;             /* on which monitors the mode exists */
} modes[] = {
    {"640, 2 colours", 0x08, 1, 1},
    {"320, 4 colours", 0x01, 1, 1},
    {"640, 4 colours", 0x09, 1, 1},
    {"320, 16 colours", 0x02, 1, 1},
    {"640, 16 colours", 0x0a, 1, 1},
    {"320, 256 colours", 0x03, 1, 1},
    {"640, 256 colours", 0x0b, 1, 1},
    {"320, 16 bits", 0x04, 1, 1},
    {"640, 16 bits", 0x0c, 0, 1},
    {"768, 16 bits, overscan", 0x4c, 0, 1},
};

void bustime(void)
{
    long stack, screen, log, phys, old, monitor, i, handle, cache, sr;
    u8 mfp[4], sound[10];
    static const u32 sound_register[10] = {0xffff8901, 0xffff8920, 0xffff8921, 0xffff8935, 0xffff8930, 0xffff8931,
        0xffff8932, 0xffff8933, 0xffff8936, 0xffff8937};
    monitor = CALL(XBIOS, 89);
    print("\033EBUSTIME for the Atari Falcon030\r\n\r\n");
    stack = CALL(GEMDOS, 32, 0, 0);
    if (cookie(COOKIE('_', 'M', 'C', 'H')) != 0x00030000) {
        CALL(GEMDOS, 32, HI(stack));
        print("This program needs a Falcon030.\r\n");
        CALL(GEMDOS, 7);
        return;
    }
    CALL(GEMDOS, 32, HI(stack));
    if (monitor == 0) {
        print("A colour or VGA monitor is needed.\r\n");
        CALL(GEMDOS, 7);
        return;
    }
    print("It measures for about two minutes.\r\nThe screen changes and flickers.\r\n"
          "The loudspeaker may crackle:\r\nplease turn the sound down.\r\n\r\n"
          "The result goes into BUSTIME.TXT.\r\n\r\nAny key starts it.\r\n");
    CALL(GEMDOS, 7);
    screen = CALL(GEMDOS, 68, HI(SCREEN + WORK + 256), 0);
    if (screen <= 0) {
        print("Not enough memory.\r\n");
        CALL(GEMDOS, 7);
        return;
    }
    screen = (screen + 255) & ~255L;
    work = (u8 *)(screen + SCREEN);
    phys = CALL(XBIOS, 2);
    log = CALL(XBIOS, 3);
    old = CALL(XBIOS, 88, -1);

    stack = CALL(GEMDOS, 32, 0, 0);
    for (i = 0; i < (SCREEN + WORK) / 4; i++)
        ((u32 *)screen)[i] = 0;
    put("BUSTIME 1 for the Atari Falcon030\r\n\r\nBoard revision, accelerator, memory card (please fill in):\r\n\r\n");
    field("monitor ", monitor, 1);
    field("  mode ", old & 0xffff, 4);
    field("  _VDO ", cookie(COOKIE('_', 'V', 'D', 'O')), 8);
    field("  _CPU ", cookie(COOKIE('_', 'C', 'P', 'U')), 8);
    field("  _FPU ", cookie(COOKIE('_', 'F', 'P', 'U')), 8);
    field("\r\nFF8006 ", REG16(0xffff8006), 4);
    field("  TOS ", REG16(REG32(0x4f2) + 2), 4);
    field("  date ", REG32(REG32(0x4f2) + 24), 8);
    field("  memory ", REG32(0x42e), 8);
    put("\r\n\r\nFor each loop: clocks of 16 MHz for one instruction, mean over the field; then the 20 times,\r\n"
        "in steps of 1.628 us, at 20 places from one vertical blank to the next.\r\n\r\n");

    sr = irq_off();
    mfp[0] = REG8(0xfffffa07);
    mfp[1] = REG8(0xfffffa13);
    mfp[2] = REG8(0xfffffa19);
    mfp[3] = REG8(0xfffffa1b);
    REG8(0xfffffa07) = mfp[0] & ~0x21;
    REG8(0xfffffa13) = mfp[1] & ~0x21;
    irq_set(sr);
    for (i = 0; i < 10; i++)
        sound[i] = REG8(sound_register[i]);
    play(0);
    cache = cache_set(0x0809);

    for (i = 0; i < LOOPS; i++)
        find_turns(&loops[i]);
    put("instructions ");
    for (i = 0; i < LOOPS; i++) {
        put(loops[i].name);
        put(" ");
        number(loops[i].turns * TURN, 10, 0, ' ');
        put("  ");
    }
    put("\r\n");
    for (i = 0; i < (long)(sizeof modes / sizeof *modes); i++) {
        short mode = modes[i].mode | (old & 0x30);
        if (monitor == 2 ? !modes[i].vga : !modes[i].rgb)
            continue;
        CALL(XBIOS, 5, HI(screen), HI(screen), 3, mode);
        wait_field();
        wait_field();
        put("\r\n== ");
        put(modes[i].name);
        field(", mode ", (u16)mode, 4);
        put("\r\n");
        measure("off");
        if (modes[i].mode == 0x04) {
            static const char *const label[] = {"", "1 track", "", "", "4 tracks"};
            int tracks;
            REG16(0xffff8930) = 0x0001;         /* DMA output: 25.175 MHz clock, no handshake */
            REG16(0xffff8932) = 0x0001;         /* the converter listens to the DMA output */
            for (tracks = 1; tracks <= 4; tracks += 3) {
                u32 a, b;
                play(tracks);
                wait_field();
                a = sound_place();
                wait_field();
                b = sound_place();
                put("\r\n");
                measure(label[tracks]);
                put("sound address moved by ");
                number((b - a) & (WORK - 1), 10, 0, ' ');
                put(" bytes in a field\r\n");
            }
            play(0);
        }
    }

    for (i = 9; i >= 0; i--)
        REG8(sound_register[i]) = sound[i];
    sr = irq_off();
    REG8(0xfffffa19) = mfp[2];
    REG8(0xfffffa1b) = mfp[3];
    REG8(0xfffffa07) = mfp[0];
    REG8(0xfffffa13) = mfp[1];
    irq_set(sr);
    cache_set((cache & 0x3313) | 0x0808);
    CALL(GEMDOS, 32, HI(stack));
    CALL(XBIOS, 5, HI(log), HI(phys), 3, (short)old);
    put("\r\nend\r\n");

    handle = CALL(GEMDOS, 60, HI("BUSTIME.TXT"), 0);
    if (handle >= 0) {
        i = CALL(GEMDOS, 64, (short)handle, HI(used), HI(text));
        CALL(GEMDOS, 62, (short)handle);
    }
    print("\033E");
    print(handle >= 0 && i == used ? "Done. The result is in BUSTIME.TXT.\r\n" : "BUSTIME.TXT could not be written.\r\n");
    print("Any key ends the program.\r\n");
    CALL(GEMDOS, 7);
}
