/*
 * sound.c -- the A500 program's sounds and its tune, on Paula's own DMA.
 *
 * A sound is begun and then left alone: the channel's registers are read when its DMA starts, so right after the start they are
 * set to one word of silence, which the channel repeats when the sound is over. No interrupt, no handler and no timer serve a
 * sound; Paula fetches it in bus cycles that the 68000 cannot use. So a sound may ring on while the engine thinks.
 *
 * The tune needs a hand every 1/50 s: a server in exec's chain for the vertical blank, which is there
 * only while the tune plays. sound_play() ends the tune, and the front end plays it in menus alone.
 *
 * The channels are taken from audio.device, as the ROM Kernel Reference Manual asks (OpenDevice() with a request that names
 * the channels), and given back to it; between the two the registers are ours (Hardware Reference Manual, ch. 5).
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "amigaos.h"
#include "bare.h"
#include "sound.h"
#include "sound_data.h"

/* In the intro (-DTUNE_ONLY) the samples are the waves alone, in chip memory that it takes (intro_data.py). */
#ifdef TUNE_ONLY
#define WAVES_BEGIN (waves_at[0].at)
#else
#define WAVES_BEGIN 0
#endif

typedef unsigned long ULong;
typedef unsigned short UWord;
typedef unsigned char UByte;

#define CUSTOM(at) (*(volatile UWord *)(0xdff000 + (at)))
#define CUSTOM_LONG(at) (*(volatile ULong *)(0xdff000 + (at)))
#define VHPOSR 0x006
#define DMACON 0x096
#define AUDIO(channel) (0x0a0 + 16 * (channel))    /* + 0 location (long), 4 length, 6 period, 8 volume */
#define SET 0x8000

/* exec.library */
#define AllocSignal -330
#define FreeSignal -336
#define FindTask -294
#define OpenDevice -444
#define CloseDevice -450
#define AddIntServer -168
#define RemIntServer -174
#define VERTB 5

#ifdef TUNE_ONLY
ULong intro_waves;                      /* intro.c: the waves and the silence behind them, in chip memory */
#endif
static ULong samples;                   /* sounds.raw, a hunk of the program in chip memory */
static int ready, tune_on;
static ULong request[17];               /* struct IOAudio, 68 bytes; struct MsgPort, 34 bytes */
static ULong port[9];
static int port_signal = -1, device_open;
#define BYTE_AT(block, at) (*((UByte *)(block) + (at)))
#define WORD_AT(block, at) (*(UWord *)((UByte *)(block) + (at)))
#define LONG_AT(block, at) (*(ULong *)((UByte *)(block) + (at)))

static ULong exec(long offset, long d0, long d1, ULong a0, ULong a1)
{
    return amiga_call(amiga_sysbase, offset, d0, d1, 0, 0, 0, 0, a0, a1);
}

/* The four channels from audio.device: 1, or 0 when somebody else has them. */
static int take_channels(void)
{
    static const UByte all[1] = { 15 };
    if (amiga_bare)
        return 1;                       /* nobody else is there; and the AROS ROM has no audio.device to open */
    port_signal = (int)exec(AllocSignal, -1, 0, 0, 0);
    if (port_signal < 0)
        return 0;
    memset(port, 0, sizeof port);
    BYTE_AT(port, 8) = 4;               /* NT_MSGPORT */
    BYTE_AT(port, 15) = (UByte)port_signal;
    LONG_AT(port, 16) = exec(FindTask, 0, 0, 0, 0);
    LONG_AT(port, 20) = (ULong)port + 24;       /* the empty list of messages: head, tail, last */
    LONG_AT(port, 28) = (ULong)port + 20;
    memset(request, 0, sizeof request);
    BYTE_AT(request, 8) = 5;            /* NT_MESSAGE */
    LONG_AT(request, 14) = (ULong)port;
    WORD_AT(request, 18) = sizeof request;
    LONG_AT(request, 34) = (ULong)all;  /* ioa_Data, ioa_Length: the combinations of channels asked for */
    LONG_AT(request, 38) = sizeof all;
    device_open = amiga_call(amiga_sysbase, OpenDevice, 0, 0, 0, 0, 0, 0, (ULong)"audio.device", (ULong)request) == 0;
    return device_open;
}

int sound_open(void)
{
    if (ready)
        return 1;
#ifdef TUNE_ONLY
    samples = intro_waves;
#else
    /* the samples are the program's last hunk; before each hunk stands the next one's address in longs (a BPTR) */
    samples = amiga_next_hunk();
    while (LONG_AT(samples, 0))
        samples = LONG_AT(samples, 0) << 2;
    samples += 4;
#endif
    if (!samples || !take_channels()) {
        sound_close();
        return 0;
    }
    ready = 1;
    return 1;
}

void sound_close(void)
{
    if (ready) {
        tune_stop();
        CUSTOM(DMACON) = 15;
    }
    ready = 0;
    if (device_open)
        exec(CloseDevice, 0, 0, 0, (ULong)request);
    if (port_signal >= 0)
        exec(FreeSignal, port_signal, 0, 0, 0);
    device_open = 0;
    port_signal = -1;
}

/* Waits for n lines of the picture, 64 microseconds each. */
static void lines(int n)
{
    while (n-- > 0) {
        UWord line = CUSTOM(VHPOSR) & 0xff00;
        while ((CUSTOM(VHPOSR) & 0xff00) == line)
            ;
    }
}

#ifndef TUNE_ONLY
void sound_play(int sound)
{
    const SoundAt *s = &sounds_at[sound - 1];
    int c;
    if (!ready || sound < 1 || sound > (int)(sizeof sounds_at / sizeof *sounds_at))
        return;
    tune_stop();
    /* one channel at the left and one at the right, so that the sound stands in the middle */
    CUSTOM(DMACON) = 3;
    lines(2 + s->period / 64);          /* until the channels have seen that their DMA is off: two points of the last sound */
    for (c = 0; c < 2; c++) {
        CUSTOM_LONG(AUDIO(c)) = samples + s->at;
        CUSTOM(AUDIO(c) + 4) = s->words;
        CUSTOM(AUDIO(c) + 6) = s->period;
        CUSTOM(AUDIO(c) + 8) = 64;
    }
    CUSTOM(DMACON) = SET | 3;
    lines(3);                           /* the registers have been read: now what comes after the sound */
    for (c = 0; c < 2; c++) {
        CUSTOM_LONG(AUDIO(c)) = samples + SILENCE_AT;
        CUSTOM(AUDIO(c) + 4) = 1;
    }
}

#endif

/* ---- the tune ---- */

enum { BASS, LEAD, CHORD, ECHO, VOICES };
static struct {
    UWord period;
    short level, fall;                  /* the volume in 1/16, what it loses each tick */
    short age;
} voice[VOICES];
static int row, tick;
#define ECHO_ROWS 3

static void begin(int v, int n, int level, int fall)
{
    if (n > 1) {
        voice[v].period = (UWord)(v == BASS ? periods[n - TUNE_LOW] >> 2 : periods[n - TUNE_LOW]);
        voice[v].level = (short)(level * 16);
        voice[v].fall = (short)fall;
        voice[v].age = 0;
    } else if (n == 1)
        voice[v].fall = 40;
}

/* Every vertical blank, in an interrupt (amigaos.s, amiga_tune_server): the notes, their fading, the lead's vibrato. */
void amiga_tune_tick(void)
{
    static const signed char sway[8] = { 0, 1, 2, 1, 0, -1, -2, -1 };
    int v;
    if (tick == 0) {
        const unsigned char *r = tune_rows[row];
        int late = row < ECHO_ROWS ? row + TUNE_ROWS - ECHO_ROWS : row - ECHO_ROWS;
        begin(BASS, r[0], 56, 14);
        begin(LEAD, r[1], 52, 9);
        begin(CHORD, r[2], 22, 16);
        begin(ECHO, tune_rows[late][1], 20, 5);
        if (++row == TUNE_ROWS)
            row = 0;
    }
    if (++tick == TUNE_TICKS)
        tick = 0;
    for (v = 0; v < VOICES; v++) {
        int p = voice[v].period;
        if (v == LEAD && voice[v].age > 12)
            p += sway[voice[v].age & 7] * (p >> 8 ? 2 : 1);
        if (p)
            CUSTOM(AUDIO(v) + 6) = (UWord)p;
        CUSTOM(AUDIO(v) + 8) = (UWord)(voice[v].level >> 4);
        voice[v].age++;
        voice[v].level = (short)(voice[v].level > voice[v].fall ? voice[v].level - voice[v].fall : 0);
    }
}

extern void amiga_tune_server(void);
static ULong server[6];                 /* struct Interrupt, 22 bytes */

void tune_play(void)
{
    static const UByte of_voice[VOICES] = { 0, 1, 2, 1 };
    int v;
    if (!ready || tune_on)
        return;
    memset(voice, 0, sizeof voice);
    row = tick = 0;
    CUSTOM(DMACON) = 15;
    lines(12);
    for (v = 0; v < VOICES; v++) {
        const SoundAt *w = &waves_at[of_voice[v]];
        CUSTOM_LONG(AUDIO(v)) = samples + w->at - WAVES_BEGIN;
        CUSTOM(AUDIO(v) + 4) = w->words;
        CUSTOM(AUDIO(v) + 6) = 500;
        CUSTOM(AUDIO(v) + 8) = 0;
    }
    CUSTOM(DMACON) = SET | 15;
    memset(server, 0, sizeof server);
    BYTE_AT(server, 8) = 2;             /* NT_INTERRUPT */
    LONG_AT(server, 10) = (ULong)"willi.tune";
    LONG_AT(server, 18) = (ULong)amiga_tune_server;
    exec(AddIntServer, VERTB, 0, 0, (ULong)server);
    tune_on = 1;
}

void tune_stop(void)
{
    if (!tune_on)
        return;
    exec(RemIntServer, VERTB, 0, 0, (ULong)server);
    CUSTOM(DMACON) = 15;
    tune_on = 0;
}
