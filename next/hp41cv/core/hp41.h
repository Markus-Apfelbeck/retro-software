/*
 * The HP-41CV around the Nut processor, in portable C: ROM pages with banks, data storage, the
 * LCD driver, the keyboard, and the peripherals of our browser HP-41's module set: the 82143A
 * printer, the 82104A card reader and the 82182A Time Module's timer chip. A port of hp41/src/
 * (machine41.ts, display41.ts, printer41.ts, cardreader41.ts, timer41.ts, pages41.ts, mod.ts;
 * our own code, MIT) for the native NeXTSTEP/OPENSTEP application. No HP firmware is part of it:
 * ROM pages and MOD files are loaded at run time.
 */
#ifndef HP41_H
#define HP41_H

#include "nut.h"

#define HP41_PAGES 16
#define HP41_BANKS 4
#define HP41_RAM 0x400
#define HP41_LCD 12
#define HP41_PRINT_COLS 168
#define HP41_PRINT_CHARS 24
#define HP41_TRACK_WORDS 64

/* One printed line: dot columns (bit 0 the top dot of 7) and the text as sent (character codes:
 * ASCII, and the HP-41's special characters as 0-31, 126, 127; code 0 is a character, so the text
 * has a length rather than a terminator). */
struct hp41_print_line {
    unsigned char cols[HP41_PRINT_COLS];
    unsigned char text[HP41_PRINT_CHARS * 2 + 1];
    int ntext;
};

/* A magnetic card (the browser's "hp41-card" file): each track as 28-bit words. */
struct hp41_card {
    char title[64];
    char labels[5][16];
    int clipped;
    int ntrack[2];                          /* -1: never written */
    unsigned long track[2][HP41_TRACK_WORDS];
};

struct hp41;

typedef void (*hp41_line_fn)(void *ctx, const struct hp41_print_line *line);
typedef void (*hp41_card_fn)(void *ctx, const struct hp41_card *card, int wrote);
typedef void (*hp41_tone_fn)(void *ctx, int fo);

struct hp41_page {
    unsigned short *bank[HP41_BANKS];        /* NULL: no image; owned by the machine */
    int active;                              /* 1-4 */
    int group;                               /* bank group id (0: none) */
    int port;                                /* 0: fixed, 1-4: a port module's page */
};

struct hp41_printer {
    int present, on, out_of_paper, mode;    /* mode 0 MAN, 1 NORM, 2 TRACE */
    int keys, request;
    int lower, column, wide;
    unsigned char cols[HP41_PRINT_COLS];
    int ncols;
    unsigned char text[HP41_PRINT_CHARS * 2 + 1];
    int ntext;
    hp41_line_fn on_line;
    void *ctx;
};

struct hp41_cardreader {
    int present;
    struct hp41_card card;
    int has_card, track;                     /* track 0 or 1 faces the head */
    int phase;                               /* 0 idle, 1 inserted, 2 moving, 3 done */
    int request, motor, writing, reading, sel, wrote;
    unsigned long motor_at, next_word_at, head_open_at;
    int read_pos;
    unsigned long buffer[8];
    int nbuf;
    unsigned long written[HP41_TRACK_WORDS];
    int nwritten;
    hp41_card_fn on_eject;
    void *ctx;
};

struct hp41_timer {
    int present;
    nut_reg clock[2], alarm[2], scratch[2];
    int af;
    unsigned long interval, interval_raw, interval_count;
    int status, ptr_b;
    double rate;                             /* hundredths per hundredth of real time (1.0) */
    double carry;                            /* processor cycles not yet counted */
};

struct hp41 {
    struct nut cpu;
    struct hp41_page page[HP41_PAGES];
    nut_reg ram[HP41_RAM];
    unsigned char ram_used[HP41_RAM];
    /* the LCD driver */
    unsigned char lcd_a[HP41_LCD], lcd_b[HP41_LCD], lcd_c[HP41_LCD];
    int ann, display_on;
    unsigned long display_version;
    struct hp41_printer printer;
    struct hp41_cardreader reader;
    struct hp41_timer timer;
    hp41_tone_fn on_tone;
    void *tone_ctx;
};

void hp41_init(struct hp41 *m);
void hp41_free(struct hp41 *m);
/* Batteries in: everything cleared, the processor asleep until ON. */
void hp41_cold_start(struct hp41 *m);
int hp41_ram_exists(const struct hp41 *m, unsigned addr);

/* A 4K image (4096 ten-bit words) on a page; bank 1-4. Copies the words. */
void hp41_load_page(struct hp41 *m, int page, int bank, const unsigned short *words, int port);
void hp41_clear_page(struct hp41 *m, int page);
/* A ROM file: 8192 bytes (16-bit big-endian words) or 5120 (packed 10-bit). 0 on success. */
int hp41_parse_rom(const unsigned char *data, long size, unsigned short *words);
/* A MOD1/MOD2 file into a port (1-4) or its fixed pages (port 0). Returns the number of pages
 * loaded, or -1 with the reason in err. */
int hp41_load_mod(struct hp41 *m, const unsigned char *data, long size, int port, char *err, int errlen);
/* Takes out what a port holds. */
void hp41_remove_port(struct hp41 *m, int port);
int hp41_has_system_rom(const struct hp41 *m);

void hp41_press(struct hp41 *m, int code);
void hp41_release(struct hp41 *m, int code);   /* code < 0: all keys */
/* Runs up to n instructions (stops when the processor sleeps); returns the number run. */
long hp41_run(struct hp41 *m, long n);
/* Real time passing while the processor sleeps (milliseconds): the timer runs, alarms wake. */
void hp41_idle(struct hp41 *m, long ms);

/* The display: text with punctuation (UTF-8 for the special characters), and per position the
 * nine-bit character code. */
void hp41_display_text(const struct hp41 *m, char *out, int outlen);
int hp41_display_code(const struct hp41 *m, int pos);
/* Annunciator bits: BAT 11, USER 10, G 9, RAD 8, SHIFT 7, 0-4 at 6-2, PRGM 1, ALPHA 0. */
int hp41_annunciators(const struct hp41 *m);

/* Peripherals. */
void hp41_printer_attach(struct hp41 *m, int on);
void hp41_printer_detach(struct hp41 *m);
void hp41_printer_key(struct hp41 *m, int adv);  /* 0 PRINT, 1 ADV */
void hp41_reader_attach(struct hp41 *m);
void hp41_reader_detach(struct hp41 *m);
void hp41_reader_insert(struct hp41 *m, const struct hp41_card *card, int track);
void hp41_card_blank(struct hp41_card *card);
/* The browser's card file (JSON, "hp41-card" version 1). 0 on success. */
int hp41_card_from_json(const char *json, struct hp41_card *card, char *err, int errlen);
int hp41_card_to_json(const struct hp41_card *card, char *out, int outlen);
void hp41_timer_attach(struct hp41 *m);
void hp41_timer_detach(struct hp41 *m);
/* Sets the timer's clock A to a calendar time (local), as the Time Module expects. */
void hp41_timer_set_now(struct hp41 *m, int year, int month, int day, int hour, int min, int sec);

/* Continuous memory: the machine's whole state as bytes (RAM, processor, display, timer). The
 * pages are not part of it. Returns the size written (or needed when out is NULL). */
long hp41_save_state(const struct hp41 *m, unsigned char *out, long outlen);
int hp41_load_state(struct hp41 *m, const unsigned char *data, long size);

/* Key codes: the HP-41's eight-bit row/column code for a logical column 0-4 and row 0-7. */
int hp41_key_code(int col, int row);
#define HP41_KEY_ON 0x18

#endif
