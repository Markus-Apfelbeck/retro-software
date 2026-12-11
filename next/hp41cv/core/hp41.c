/*
 * The HP-41CV machine in portable C (C89). A port of our browser HP-41 (hp41/src/machine/,
 * printers/src/hp82143a.ts; MIT, written from HP's documents): see those files for the sources
 * of every behaviour and for what is marked UNVERIFIED there. No HP firmware is part of this file.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "hp41.h"
#include "tables41.h"

#define PFAD_DISPLAY 0xfd
#define PFAD_TIMER 0xfb
#define PFAD_CARD 0xfc
#define INSTR_PER_SECOND 6300
#define CYCLES_PER_HUNDREDTH (INSTR_PER_SECOND / 100.0)

/* ---- ROM pages ------------------------------------------------------------------------------ */

static int bus_read_rom(void *ctx, unsigned addr)
{
    struct hp41 *m = (struct hp41 *)ctx;
    struct hp41_page *p = &m->page[(addr >> 12) & 15];
    unsigned short *w = p->bank[p->active - 1];
    if (!w) w = p->bank[0];
    return w ? w[addr & 0xfff] & 0x3ff : 0;
}

void hp41_load_page(struct hp41 *m, int page, int bank, const unsigned short *words, int port)
{
    struct hp41_page *p = &m->page[page & 15];
    int i;
    if (bank < 1 || bank > HP41_BANKS) return;
    if (!p->bank[bank - 1]) p->bank[bank - 1] = (unsigned short *)malloc(4096 * sizeof(unsigned short));
    for (i = 0; i < 4096; i++) p->bank[bank - 1][i] = (unsigned short)(words[i] & 0x3ff);
    if (bank == 1) { p->active = 1; p->port = port; }
}

void hp41_clear_page(struct hp41 *m, int page)
{
    struct hp41_page *p = &m->page[page & 15];
    int b;
    for (b = 0; b < HP41_BANKS; b++) { free(p->bank[b]); p->bank[b] = 0; }
    p->active = 1;
    p->group = 0;
    p->port = 0;
}

int hp41_has_system_rom(const struct hp41 *m)
{
    return m->page[0].bank[0] && m->page[1].bank[0] && m->page[2].bank[0];
}

int hp41_parse_rom(const unsigned char *b, long size, unsigned short *out)
{
    int i, j;
    if (size == 8192) {
        for (i = 0; i < 4096; i++) out[i] = (unsigned short)(((b[2 * i] << 8) | b[2 * i + 1]) & 0x3ff);
        return 0;
    }
    if (size == 5120) {
        for (i = 0, j = 0; i < 4096; i += 4, j += 5) {
            out[i] = (unsigned short)(((b[j + 1] & 0x03) << 8) | b[j]);
            out[i + 1] = (unsigned short)(((b[j + 2] & 0x0f) << 6) | (b[j + 1] >> 2));
            out[i + 2] = (unsigned short)(((b[j + 3] & 0x3f) << 4) | (b[j + 2] >> 4));
            out[i + 3] = (unsigned short)((b[j + 4] << 2) | (b[j + 3] >> 6));
        }
        return 0;
    }
    return -1;
}

/* The MOD file (hp41.org's module format; library/mod.ts): a 729-byte header, then per page a
 * 36-byte header and the image (MOD1: 5120 bytes of packed 10-bit words, little-endian bit
 * stream; MOD2: 8192 bytes of big-endian words) and 32 spare bytes. */
static void unpack_mod1(const unsigned char *b, unsigned short *out)
{
    int i, bit, byte, shift;
    unsigned long v;
    for (i = 0; i < 4096; i++) {
        bit = i * 10; byte = bit >> 3; shift = bit & 7;
        v = (unsigned long)b[byte] | ((unsigned long)b[byte + 1] << 8) | (byte + 2 < 5120 ? (unsigned long)b[byte + 2] << 16 : 0);
        out[i] = (unsigned short)((v >> shift) & 0x3ff);
    }
}

static int page_free(struct hp41 *m, int p, int port)
{
    return p >= 0 && p <= 15 && (!m->page[p].bank[0] || (port && m->page[p].port == port));
}

void hp41_remove_port(struct hp41 *m, int port)
{
    int p;
    for (p = 0; p < 16; p++) if (m->page[p].port == port && m->page[p].bank[0]) hp41_clear_page(m, p);
}

int hp41_load_mod(struct hp41 *m, const unsigned char *b, long size, int port, char *err, int errlen)
{
    int mod2, psize, n, k, i, code, bank, bgroup, page, base, loaded = 0, order[8], placed[64];
    static int group_serial = 0;
    unsigned short words[4096];
    const unsigned char *o;
    if (size < 729 || (memcmp(b, "MOD1", 4) && memcmp(b, "MOD2", 4))) { sprintf(err, "%.*s", errlen - 1, "not a MOD file"); return -1; }
    mod2 = b[3] == '2';
    psize = 36 + (mod2 ? 8192 : 5120) + 32;
    n = b[696];
    if (n > 64 || size < 729 + (long)n * psize) { sprintf(err, "%.*s", errlen - 1, "MOD file too short"); return -1; }
    if (port) hp41_remove_port(m, port);
    base = port ? 8 + 2 * (port - 1) : 8;
    for (i = 0; i < 8; i++) order[i] = 8 + ((base - 8 + i) % 8);
    group_serial++;
    for (k = 0; k < n; k++) {
        o = b + 729 + (long)k * psize;
        code = o[29];
        bank = o[31] ? o[31] : 1;
        bgroup = o[32];
        page = -1;
        if (mod2) for (i = 0; i < 4096; i++) words[i] = (unsigned short)(((o[36 + 2 * i] << 8) | o[37 + 2 * i]) & 0x3ff);
        else unpack_mod1(o + 36, words);
        if (bank > 1) {
            /* the page of this code's bank-1 image with the same bank group */
            for (i = 0; i < k; i++) {
                const unsigned char *q = b + 729 + (long)i * psize;
                if (q[29] == code && q[32] == bgroup && (q[31] ? q[31] : 1) == 1) page = placed[i];
            }
            if (page < 0 && code <= 15) page = code;
            if (page < 0) { sprintf(err, "%.*s", errlen - 1, "bank before its bank 1"); return -1; }
            placed[k] = page;
            hp41_load_page(m, page, bank, words, port);
            if (bgroup) m->page[page].group = group_serial * 256 + bgroup;
            loaded++;
            continue;
        }
        if (code <= 15) page = page_free(m, code, port) ? code : -1;
        else if (code == 31) { for (i = 0; i < 8 && page < 0; i++) if (page_free(m, order[i], port)) page = order[i]; }
        else if (code == 47 || code == 63) {
            int want = code == 63;
            if (port) page = page_free(m, base + want, port) ? base + want : -1;
            else for (i = 8; i < 16 && page < 0; i += 2) if (page_free(m, i + want, 0)) page = i + want;
        } else if (code == 79 || code == 95) {
            for (i = 0; i < 8 && page < 0; i++) if ((order[i] & 1) == (code == 95) && page_free(m, order[i], port)) page = order[i];
        } else { sprintf(err, "%.*s", errlen - 1, "unsupported MOD page code"); return -1; }
        if (page < 0) { sprintf(err, "%.*s", errlen - 1, "no free page for the module"); return -1; }
        placed[k] = page;
        hp41_clear_page(m, page);
        hp41_load_page(m, page, 1, words, port);
        m->page[page].port = port;
        if (bgroup) m->page[page].group = group_serial * 256 + bgroup;
        loaded++;
    }
    return loaded;
}

static void bus_bank(void *ctx, int n, unsigned pc)
{
    struct hp41 *m = (struct hp41 *)ctx;
    int page = (pc >> 12) & 15, g = m->page[page].group, p;
    if (!g) { if (m->page[page].bank[n - 1]) m->page[page].active = n; return; }
    for (p = 0; p < 16; p++) if (m->page[p].group == g && m->page[p].bank[n - 1]) m->page[p].active = n;
}

/* ---- data storage ----------------------------------------------------------------------------- */

int hp41_ram_exists(const struct hp41 *m, unsigned a)
{
    (void)m;
    return a < 0x010 || (a >= 0x0c0 && a <= 0x1ff);   /* the HP-41CV */
}

static int bus_read_ram(void *ctx, unsigned a, nut_reg out)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (!hp41_ram_exists(m, a)) return 0;
    memcpy(out, m->ram[a], NUT_DIGITS);
    return 1;
}

static void bus_write_ram(void *ctx, unsigned a, const nut_reg v)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (hp41_ram_exists(m, a)) memcpy(m->ram[a], v, NUT_DIGITS);
}

/* ---- the LCD driver (display41.ts) ------------------------------------------------------------ */

static void sr(unsigned char *r, int v) { memmove(r + 1, r, HP41_LCD - 1); r[0] = (unsigned char)v; }
static void sl(unsigned char *r, int v) { memmove(r, r + 1, HP41_LCD - 1); r[HP41_LCD - 1] = (unsigned char)v; }
static int rot_r(unsigned char *r) { int v = r[HP41_LCD - 1]; sr(r, v); return v; }
static int rot_l(unsigned char *r) { int v = r[0]; sl(r, v); return v; }

static void lcd_write(struct hp41 *m, int n, const nut_reg c)
{
    unsigned char *a = m->lcd_a, *b = m->lcd_b, *cr = m->lcd_c;
    int i;
    switch (n) {
    case -1: m->ann = c[0] | (c[1] << 4) | (c[2] << 8); break;
    case 0: for (i = 0; i < 12; i++) sr(a, c[i]); break;
    case 1: for (i = 0; i < 12; i++) sr(b, c[i]); break;
    case 2: for (i = 0; i < 12; i++) sr(cr, c[i] & 1); break;
    case 3: for (i = 0; i < 6; i++) { sr(a, c[2 * i]); sr(b, c[2 * i + 1]); } break;
    case 4: for (i = 0; i < 4; i++) { sr(a, c[3 * i]); sr(b, c[3 * i + 1]); sr(cr, c[3 * i + 2] & 1); } break;
    case 5: for (i = 0; i < 6; i++) { sl(a, c[2 * i]); sl(b, c[2 * i + 1]); } break;
    case 6: for (i = 0; i < 4; i++) { sl(a, c[3 * i]); sl(b, c[3 * i + 1]); sl(cr, c[3 * i + 2] & 1); } break;
    case 7: sr(a, c[0]); break;
    case 8: sr(b, c[0]); break;
    case 9: sr(cr, c[0] & 1); break;
    case 10: sl(a, c[0]); break;
    case 11: sl(b, c[0]); break;
    case 12: sr(a, c[0]); sr(b, c[1]); break;
    case 13: sl(a, c[0]); sl(b, c[1]); break;
    case 14: sr(a, c[0]); sr(b, c[1]); sr(cr, c[2] & 1); break;
    default: sl(a, c[0]); sl(b, c[1]); sl(cr, c[2] & 1); break;
    }
    m->display_version++;
}

static int lcd_read(struct hp41 *m, int n, nut_reg c)
{
    unsigned char *a = m->lcd_a, *b = m->lcd_b, *cr = m->lcd_c;
    int i, k = 0;
    memset(c, 0, NUT_DIGITS);
    switch (n) {
    case 0: for (i = 0; i < 12; i++) c[k++] = (unsigned char)rot_l(a); break;
    case 1: for (i = 0; i < 12; i++) c[k++] = (unsigned char)rot_l(b); break;
    case 2: for (i = 0; i < 12; i++) c[k++] = (unsigned char)rot_l(cr); break;
    case 3: for (i = 0; i < 6; i++) { c[k++] = (unsigned char)rot_l(a); c[k++] = (unsigned char)rot_l(b); } break;
    case 4: for (i = 0; i < 4; i++) { c[k++] = (unsigned char)rot_l(a); c[k++] = (unsigned char)rot_l(b); c[k++] = (unsigned char)rot_l(cr); } break;
    case 5: c[0] = (unsigned char)(m->ann & 15); c[1] = (unsigned char)((m->ann >> 4) & 15); c[2] = (unsigned char)((m->ann >> 8) & 15); break;
    case 6: c[0] = (unsigned char)rot_l(cr); break;
    case 7: c[0] = (unsigned char)rot_r(a); break;
    case 8: c[0] = (unsigned char)rot_r(b); break;
    case 9: c[0] = (unsigned char)rot_r(cr); break;
    case 10: c[0] = (unsigned char)rot_l(a); break;
    case 11: c[0] = (unsigned char)rot_l(b); break;
    case 12: c[0] = (unsigned char)rot_r(a); c[1] = (unsigned char)rot_r(b); break;
    case 13: c[0] = (unsigned char)rot_l(a); c[1] = (unsigned char)rot_l(b); break;
    case 14: c[0] = (unsigned char)rot_r(a); c[1] = (unsigned char)rot_r(b); c[2] = (unsigned char)rot_r(cr); break;
    default: c[0] = (unsigned char)rot_l(a); c[1] = (unsigned char)rot_l(b); c[2] = (unsigned char)rot_l(cr); break;
    }
    if (n != 5) m->display_version++;
    return 1;
}

int hp41_display_code(const struct hp41 *m, int pos)
{
    return m->lcd_a[pos] | (m->lcd_b[pos] << 4) | ((m->lcd_c[pos] & 1) << 8);
}

int hp41_annunciators(const struct hp41 *m) { return m->ann; }

/* The character a code shows (display41.ts charOf, a full-nut display), as UTF-8. */
static const char *char_of(int code, char *buf)
{
    int c6 = code & 0x3f;
    if (code & 0x100) {
        if (c6 >= 1 && c6 <= 5) { buf[0] = (char)(96 + c6); buf[1] = 0; return buf; }
        if (c6 == 0x00) return "\xe2\x94\x9c";      /* the append mark */
        if (c6 == 0x06) return "\xe2\x80\xbe";      /* overbar */
        if (c6 == 0x0e) return "\xce\xa3";          /* Sigma */
        if (c6 == 0x07) return "\xe2\x8a\xa4";      /* the "lazy T" */
        if (c6 < 0x10) return "\xe2\x96\xaf";
        return " ";
    }
    buf[0] = (char)(c6 < 32 ? 64 + c6 : c6);
    buf[1] = 0;
    return buf;
}

void hp41_display_text(const struct hp41 *m, char *out, int outlen)
{
    char buf[4];
    int i, code, p, n = 0, l;
    const char *s;
    for (i = 0; i < HP41_LCD; i++) {
        code = hp41_display_code(m, i);
        s = char_of(code, buf);
        l = (int)strlen(s);
        if (n + l + 2 >= outlen) break;
        memcpy(out + n, s, l); n += l;
        p = (code >> 6) & 3;
        if (p) out[n++] = ".:,"[p - 1];
    }
    out[n] = 0;
}

/* ---- the 82143A printer (printer41.ts, printers/src/hp82143a.ts) ------------------------------ */

static void print_end(struct hp41 *m, int right)
{
    struct hp41_printer *pr = &m->printer;
    struct hp41_print_line line;
    int n = pr->ncols, i, len, pad = 0;
    memset(&line, 0, sizeof line);
    if (n > HP41_PRINT_COLS) n = HP41_PRINT_COLS;
    memcpy(line.cols + (right ? HP41_PRINT_COLS - n : 0), pr->cols, n);
    len = pr->ntext;
    while (len > 0 && pr->text[len - 1] == ' ') len--;
    if (right) { pad = HP41_PRINT_CHARS - len; if (pad < 0) pad = 0; }
    for (i = 0; i < pad; i++) line.text[i] = ' ';
    memcpy(line.text + pad, pr->text, len);
    line.ntext = pad + len;
    if (pr->on_line) pr->on_line(pr->ctx, &line);
    pr->ncols = 0;
    pr->ntext = 0;
}

static void print_push(struct hp41 *m, int col)
{
    struct hp41_printer *pr = &m->printer;
    int i, n = pr->wide ? 2 : 1;
    for (i = 0; i < n; i++) {
        if (pr->ncols >= HP41_PRINT_COLS) print_end(m, 0);
        pr->cols[pr->ncols++] = (unsigned char)(col & 0x7f);
    }
}

static void print_text(struct hp41 *m, int ch)
{
    struct hp41_printer *pr = &m->printer;
    if (pr->ntext < (int)sizeof pr->text - 1) pr->text[pr->ntext++] = (unsigned char)ch;
}

static void print_byte(struct hp41 *m, int b)
{
    struct hp41_printer *pr = &m->printer;
    int i, k, c;
    b &= 0xff;
    if (b < 0x80) {
        if (pr->column) { print_push(m, b); print_text(m, ' '); return; }
        c = b & 0x7f;
        if (pr->lower && c >= 0x41 && c <= 0x5a) c += 0x20;
        if (pr->ncols + (pr->wide ? 14 : 7) > HP41_PRINT_COLS) print_end(m, 0);
        for (k = 0; k < 5; k++) print_push(m, GLYPH82143A[c][k]);
        print_push(m, 0);
        print_push(m, 0);
        print_text(m, c);
        return;
    }
    if (b >= 0xa0 && b <= 0xb7) {
        for (i = 0; i < b - 0xa0; i++) { for (k = 0; k < 7; k++) print_push(m, 0); print_text(m, ' '); }
        return;
    }
    if (b >= 0xb8 && b <= 0xbf) { for (i = 0; i < b - 0xb8; i++) print_push(m, 0); return; }
    if (b >= 0xd0 && b <= 0xd7) { pr->lower = b & 1; pr->column = (b & 2) != 0; pr->wide = (b & 4) != 0; return; }
    if (b == 0xe0) { if (pr->ncols) print_end(m, 0); }
    else if (b == 0xe8) print_end(m, 1);
}

static int printer_status(struct hp41 *m)
{
    struct hp41_printer *pr = &m->printer;
    int b1 = 3 | (pr->out_of_paper ? 8 : 0) | pr->keys | (pr->mode == 1 ? 0x40 : 0) | (pr->mode == 2 ? 0x80 : 0);
    int b2 = (pr->wide ? 0x20 : 0) | (pr->column ? 0x40 : 0) | (pr->lower ? 0x80 : 0);
    return (b1 << 8) | b2;
}

static int printer_instr(struct hp41 *m, int word, struct nut *cpu)
{
    struct hp41_printer *pr = &m->printer;
    int s;
    switch (word) {
    case 0003: return 0;
    case 0103: return pr->on;
    case 0203: return pr->on;
    case 0007: if (pr->on && !pr->out_of_paper) print_byte(m, cpu->c[0] | (cpu->c[1] << 4)); return 0;
    case 0072:
        s = printer_status(m);
        cpu->c[13] = (unsigned char)((s >> 12) & 15);
        cpu->c[12] = (unsigned char)((s >> 8) & 15);
        cpu->c[11] = (unsigned char)((s >> 4) & 15);
        cpu->c[10] = (unsigned char)(s & 15);
        pr->request = pr->keys != 0;
        return 0;
    default: return 0;
    }
}

/* ---- the 82104A card reader (cardreader41.ts) ---------------------------------------------- */

#define CARD_CYCLES_PER_WORD (28 * 6)
#define CARD_HEAD_DELAY 400
#define CARD_TRACK_WORDS 40
#define CARD_EXIT_DELAY 400

static void reader_finish(struct hp41 *m)
{
    struct hp41_cardreader *r = &m->reader;
    int i;
    if (!r->has_card) return;
    if (r->nwritten) {
        r->card.ntrack[r->track] = r->nwritten;
        for (i = 0; i < r->nwritten; i++) r->card.track[r->track][i] = r->written[i];
    }
    r->has_card = 0;
    r->phase = 3;
    r->motor = 0;
    if (r->on_eject) r->on_eject(r->ctx, &r->card, r->wrote);
}

static void reader_update(struct hp41 *m)
{
    struct hp41_cardreader *r = &m->reader;
    unsigned long t = m->cpu.cycles, head_at, lim;
    int i;
    if (r->phase != 2 || !r->has_card) return;
    head_at = r->motor_at + CARD_HEAD_DELAY;
    if (t < head_at) return;
    if (r->head_open_at == 0) {
        r->head_open_at = head_at + CARD_TRACK_WORDS * CARD_CYCLES_PER_WORD;
        r->next_word_at = head_at + CARD_CYCLES_PER_WORD;
    }
    lim = t < r->head_open_at ? t : r->head_open_at;
    while (r->next_word_at <= lim) {
        if (r->writing) {
            if (r->nbuf) {
                if (r->nwritten < HP41_TRACK_WORDS) r->written[r->nwritten++] = r->buffer[0];
                for (i = 1; i < r->nbuf; i++) r->buffer[i - 1] = r->buffer[i];
                r->nbuf--;
                r->wrote = 1;
            }
        } else if (r->reading) {
            int n = r->card.ntrack[r->track];
            if (n > 0 && r->read_pos < n && r->nbuf < 8) r->buffer[r->nbuf++] = r->card.track[r->track][r->read_pos++];
            if (r->nbuf > 3) { for (i = 1; i < r->nbuf; i++) r->buffer[i - 1] = r->buffer[i]; r->nbuf--; }
        }
        r->next_word_at += CARD_CYCLES_PER_WORD;
    }
    if (t >= r->head_open_at + CARD_EXIT_DELAY) reader_finish(m);
}

static int reader_head_closed(struct hp41 *m)
{
    struct hp41_cardreader *r = &m->reader;
    unsigned long t = m->cpu.cycles;
    return r->phase == 2 && t >= r->motor_at + CARD_HEAD_DELAY && (r->head_open_at == 0 || t < r->head_open_at);
}

static int reader_inserted(struct hp41 *m) { return m->reader.phase == 1 || m->reader.phase == 2; }

static int reader_flag(struct hp41 *m, int n)
{
    struct hp41_cardreader *r = &m->reader;
    if (n == 13) return r->request;
    if (n != 1 || m->cpu.pfad != PFAD_CARD) return 0;
    reader_update(m);
    switch (r->sel) {
    case 5: return r->has_card && r->card.clipped && reader_inserted(m);
    case 7: return reader_head_closed(m);
    case 9: return reader_inserted(m);
    case 11:
        if (!reader_head_closed(m)) return 0;
        return r->writing ? r->nbuf <= 1 : r->nbuf == 0;
    default: return 0;
    }
}

static void reader_write(struct hp41 *m, int n, const nut_reg c)
{
    struct hp41_cardreader *r = &m->reader;
    reader_update(m);
    if (n == -1) {
        if (r->nbuf < 8) r->buffer[r->nbuf++] = nut_digits(c, 7, 13);
        return;
    }
    switch (n) {
    case 0: r->writing = 0; r->reading = 0; r->nbuf = 0; break;
    case 1: r->writing = 1; r->reading = 0; break;
    case 2: r->request = 0; break;
    case 3: r->reading = 1; r->writing = 0; break;
    case 12: r->motor = 0; break;
    case 13:
        r->request = 0;
        if (!r->motor && r->phase == 1) { r->phase = 2; r->motor_at = m->cpu.cycles; r->head_open_at = 0; r->read_pos = 0; }
        r->motor = 1;
        break;
    default: r->sel = n; break;
    }
}

static int reader_read(struct hp41 *m, int n, nut_reg c)
{
    struct hp41_cardreader *r = &m->reader;
    unsigned long w = 0;
    int i;
    reader_update(m);
    memset(c, 0, NUT_DIGITS);
    if (n == 0) {
        if (r->nbuf) { w = r->buffer[0]; for (i = 1; i < r->nbuf; i++) r->buffer[i - 1] = r->buffer[i]; r->nbuf--; }
        nut_set_digits(c, 0, 6, w);
        nut_set_digits(c, 7, 13, w);
    }
    return 1;
}

void hp41_card_blank(struct hp41_card *card)
{
    memset(card, 0, sizeof *card);
    card->ntrack[0] = card->ntrack[1] = -1;
}

void hp41_reader_insert(struct hp41 *m, const struct hp41_card *card, int track)
{
    struct hp41_cardreader *r = &m->reader;
    r->card = *card;
    r->has_card = 1;
    r->track = track ? 1 : 0;
    r->phase = 1;
    r->request = 1;
    r->motor = 0;
    r->nwritten = 0;
    r->nbuf = 0;
    r->wrote = 0;
    if (!m->cpu.awake && hp41_has_system_rom(m)) { m->cpu.display_on = m->display_on; nut_wake(&m->cpu); }
}

/* ---- the timer chip (timer41.ts) -------------------------------------------------------------- */

#define T_ALARM_BITS 0x1f
#define T_PUS (1 << 5)
#define T_CKAEN (1 << 6)
#define T_CKBEN (1 << 7)
#define T_ALAEN (1 << 8)
#define T_ALBEN (1 << 9)
#define T_ITEN (1 << 10)

static int is_bcd(const unsigned char *r) { int i; for (i = 0; i < 14; i++) if (r[i] > 9) return 0; return 1; }

/* compares two BCD registers: -1, 0, 1 */
static int bcd_cmp(const unsigned char *x, const unsigned char *y)
{
    int i;
    for (i = 13; i >= 0; i--) if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
    return 0;
}

static int bcd_add(unsigned char *r, unsigned long n)
{
    int i, carry = 0, d, v;
    for (i = 0; i < 14; i++) {
        d = (int)(n % 10); n /= 10;
        v = r[i] + d + carry;
        if (v >= 10) { v = (v - 10) & 15; carry = 1; } else carry = 0;
        r[i] = (unsigned char)v;
        if (n == 0 && carry == 0) return 0;
    }
    return carry;
}

static int timer_pending(struct hp41 *m)
{
    int s = m->timer.status;
    return (s & T_ALARM_BITS & ~T_PUS) != 0 && !(s & T_PUS);
}

static double timer_rate(struct hp41 *m) { return m->timer.status & (1 << 12) ? 32768.0 / 112 / 100 : 1.0; }

static int timer_advance(struct hp41 *m, unsigned long n)
{
    struct hp41_timer *t = &m->timer;
    int before = t->status & T_ALARM_BITS, after, k, hit;
    nut_reg old;
    if (!n) return 0;
    for (k = 0; k < 2; k++) {
        if (!(t->status & (k ? T_CKBEN : T_CKAEN))) continue;
        memcpy(old, t->clock[k], NUT_DIGITS);
        if (bcd_add(t->clock[k], n)) t->status |= k ? 1 << 3 : 1 << 1;
        if (t->status & (k ? T_ALBEN : T_ALAEN)) {
            if (is_bcd(old) && is_bcd(t->alarm[k])) {
                int a_old = bcd_cmp(old, t->alarm[k]), a_now = bcd_cmp(t->clock[k], t->alarm[k]), wrapped = bcd_cmp(t->clock[k], old) < 0;
                hit = (a_old < 0 && a_now >= 0) || (wrapped && (a_old > 0 || a_now <= 0));
            } else hit = is_bcd(t->alarm[k]) && !memcmp(t->clock[k], t->alarm[k], NUT_DIGITS);
            if (hit) t->status |= k ? 1 << 2 : 1 << 0;
        }
    }
    if ((t->status & T_ITEN) && t->interval > 0) {
        t->interval_count += n;
        if (t->interval_count >= t->interval) { t->interval_count %= t->interval; t->status |= 1 << 4; }
    }
    after = t->status & T_ALARM_BITS;
    return after != 0 && after != before && !(t->status & T_PUS);
}

static void timer_write(struct hp41 *m, int n, const nut_reg c)
{
    struct hp41_timer *t = &m->timer;
    int k = t->ptr_b, i, bits;
    switch (n) {
    case 0: case 1: memcpy(t->clock[k], c, NUT_DIGITS); break;
    case 2: memcpy(t->alarm[k], c, NUT_DIGITS); break;
    case 3:
        if (!t->ptr_b) { bits = (c[0] | (c[1] << 4)) & 0x3f; t->status = (t->status & ~0x3f) | (t->status & bits); }
        else t->af = (c[1] | (c[2] << 4) | (c[3] << 8) | ((c[4] & 1) << 12)) & 0x1fff;
        break;
    case 4: memcpy(t->scratch[k], c, NUT_DIGITS); break;
    case 5:
        t->interval_raw = nut_digits(c, 0, 4);
        t->interval = 0;
        for (i = 0; i < 5 && c[i] <= 9; i++) ;
        if (i == 5) for (i = 4; i >= 0; i--) t->interval = t->interval * 10 + c[i];
        t->interval_count = 0;
        t->status |= T_ITEN;
        break;
    case 7: t->status &= ~T_ITEN; break;
    case 8: t->status &= ~(k ? 1 << 12 : 1 << 11); break;
    case 9: t->status |= k ? 1 << 12 : 1 << 11; break;
    case 10: t->status &= ~(k ? T_ALBEN : T_ALAEN); break;
    case 11: t->status |= k ? T_ALBEN : T_ALAEN; break;
    case 12: t->status &= ~(k ? T_CKBEN : T_CKAEN); break;
    case 13: t->status |= k ? T_CKBEN : T_CKAEN; break;
    case 14: t->ptr_b = 1; break;
    case 15: t->ptr_b = 0; break;
    default: break;
    }
}

static int timer_read(struct hp41 *m, int n, nut_reg c)
{
    struct hp41_timer *t = &m->timer;
    int k = t->ptr_b;
    memset(c, 0, NUT_DIGITS);
    switch (n) {
    case 0: case 1: memcpy(c, t->clock[k], NUT_DIGITS); break;
    case 2: memcpy(c, t->alarm[k], NUT_DIGITS); break;
    case 3:
        if (!t->ptr_b) { c[0] = (unsigned char)(t->status & 15); c[1] = (unsigned char)((t->status >> 4) & 15); c[2] = (unsigned char)((t->status >> 8) & 15); c[3] = (unsigned char)((t->status >> 12) & 1); }
        else { c[1] = (unsigned char)(t->af & 15); c[2] = (unsigned char)((t->af >> 4) & 15); c[3] = (unsigned char)((t->af >> 8) & 15); c[4] = (unsigned char)((t->af >> 12) & 1); }
        break;
    case 4: memcpy(c, t->scratch[k], NUT_DIGITS); break;
    case 5: nut_set_digits(c, 0, 4, t->interval_raw); break;
    default: break;
    }
    return 1;
}

static void timer_reset(struct hp41 *m)
{
    struct hp41_timer *t = &m->timer;
    int present = t->present;
    memset(t, 0, sizeof *t);
    t->present = present;
    t->status = T_PUS;
}

void hp41_timer_set_now(struct hp41 *m, int year, int month, int day, int hour, int min, int sec)
{
    /* hundredths of a second since 1 January 1900, 00:00 (the Time Module's origin) */
    static const int mdays[12] = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 };
    long days = 0;
    int y, mo, i;
    nut_reg r;
    double h;
    for (y = 1900; y < year; y++) days += (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 366 : 365;
    for (mo = 1; mo < month; mo++) days += mdays[mo - 1] + (mo == 2 && (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)));
    days += day - 1;
    h = ((double)days * 86400.0 + hour * 3600.0 + min * 60.0 + sec) * 100.0;
    for (i = 0; i < 14; i++) { double q = (double)(long)(h / 10); r[i] = (unsigned char)(h - q * 10); h = q; }
    memcpy(m->timer.clock[0], r, NUT_DIGITS);
    m->timer.status = (m->timer.status & ~T_PUS) | T_CKAEN;
}

/* ---- the bus ---------------------------------------------------------------------------------- */

static void bus_periph_write(void *ctx, int pfad, int n, const nut_reg c)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (pfad == PFAD_DISPLAY) lcd_write(m, n, c);
    else if (pfad == PFAD_TIMER && m->timer.present) timer_write(m, n, c);
    else if (pfad == PFAD_CARD && m->reader.present) reader_write(m, n, c);
}

static int bus_periph_read(void *ctx, int pfad, int n, nut_reg c)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (pfad == PFAD_DISPLAY) return lcd_read(m, n, c);
    if (pfad == PFAD_TIMER && m->timer.present) return timer_read(m, n, c);
    if (pfad == PFAD_CARD && m->reader.present) return reader_read(m, n, c);
    return 0;
}

static int bus_flag_in(void *ctx, int n)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (m->printer.present && n == 13 && m->printer.request) return 1;
    if (m->reader.present && reader_flag(m, n)) return 1;
    if (m->timer.present) {
        if (n == 13 && timer_pending(m)) return 1;
        if (n == 12 && timer_pending(m) && m->cpu.pfad == PFAD_TIMER) return 1;
    }
    return 0;
}

static int bus_selp(void *ctx, int n) { struct hp41 *m = (struct hp41 *)ctx; return n == 9 && m->printer.present; }

static int bus_periph_instr(void *ctx, int n, int word, struct nut *cpu)
{
    struct hp41 *m = (struct hp41 *)ctx;
    return n == 9 && m->printer.present ? printer_instr(m, word, cpu) : 0;
}

static void bus_display(void *ctx, int toggle)
{
    struct hp41 *m = (struct hp41 *)ctx;
    m->display_on = toggle ? !m->display_on : 0;
    m->display_version++;
}

static void bus_flag_out(void *ctx, int fo)
{
    struct hp41 *m = (struct hp41 *)ctx;
    if (m->on_tone) m->on_tone(m->tone_ctx, fo);
}

void hp41_init(struct hp41 *m)
{
    struct nut_bus bus;
    int p;
    memset(m, 0, sizeof *m);
    memset(&bus, 0, sizeof bus);
    bus.ctx = m;
    bus.read_rom = bus_read_rom;
    bus.read_ram = bus_read_ram;
    bus.write_ram = bus_write_ram;
    bus.periph_write = bus_periph_write;
    bus.periph_read = bus_periph_read;
    bus.flag_in = bus_flag_in;
    bus.selp = bus_selp;
    bus.periph_instr = bus_periph_instr;
    bus.display = bus_display;
    bus.flag_out = bus_flag_out;
    bus.bank = bus_bank;
    nut_init(&m->cpu, &bus);
    for (p = 0; p < HP41_PAGES; p++) m->page[p].active = 1;
    m->printer.on = 1;
    hp41_card_blank(&m->reader.card);
}

void hp41_free(struct hp41 *m)
{
    int p;
    for (p = 0; p < HP41_PAGES; p++) hp41_clear_page(m, p);
}

void hp41_cold_start(struct hp41 *m)
{
    if (m->timer.present) timer_reset(m);
    nut_reset(&m->cpu);
    m->cpu.awake = 0;
    m->cpu.display_on = 0;
    memset(m->ram, 0, sizeof m->ram);
    memset(m->lcd_a, 0, sizeof m->lcd_a);
    memset(m->lcd_b, 0, sizeof m->lcd_b);
    memset(m->lcd_c, 0, sizeof m->lcd_c);
    m->ann = 0;
    m->display_on = 0;
    m->display_version++;
}

void hp41_press(struct hp41 *m, int code) { nut_press(&m->cpu, code); }
void hp41_release(struct hp41 *m, int code) { nut_release(&m->cpu, code); }

long hp41_run(struct hp41 *m, long n)
{
    long i;
    unsigned long c0;
    double per, h;
    if (!hp41_has_system_rom(m)) return 0;
    for (i = 0; i < n; i++) {
        c0 = m->cpu.cycles;
        if (!nut_step(&m->cpu)) break;
        if (m->timer.present) {
            m->timer.carry += (double)(m->cpu.cycles - c0);
            per = CYCLES_PER_HUNDREDTH / timer_rate(m);
            if (m->timer.carry >= per) {
                h = (double)(long)(m->timer.carry / per);
                m->timer.carry -= h * per;
                timer_advance(m, (unsigned long)h);
            }
        }
        if (m->reader.present && m->reader.phase == 2) reader_update(m);
    }
    m->display_on = m->cpu.display_on;
    return i;
}

void hp41_idle(struct hp41 *m, long ms)
{
    double h;
    int fired;
    if (!m->timer.present) return;
    h = ms / 10.0 * timer_rate(m) + m->timer.carry / CYCLES_PER_HUNDREDTH;
    m->timer.carry = 0;
    fired = timer_advance(m, (unsigned long)h);
    if ((fired || timer_pending(m)) && !m->cpu.awake && hp41_has_system_rom(m)) nut_wake(&m->cpu);
}

/* ---- peripherals in and out ------------------------------------------------------------------- */

void hp41_printer_attach(struct hp41 *m, int on) { m->printer.present = 1; m->printer.on = on; }
void hp41_printer_detach(struct hp41 *m) { m->printer.present = 0; }

void hp41_printer_key(struct hp41 *m, int adv)
{
    m->printer.keys |= adv ? 0x10 : 0x20;
    m->printer.request = 1;
    if (!m->cpu.awake && hp41_has_system_rom(m)) { m->cpu.display_on = m->display_on; nut_wake(&m->cpu); }
}

void hp41_reader_attach(struct hp41 *m) { m->reader.present = 1; }
void hp41_reader_detach(struct hp41 *m) { m->reader.present = 0; m->reader.has_card = 0; m->reader.phase = 0; }
void hp41_timer_attach(struct hp41 *m) { if (!m->timer.present) { m->timer.present = 1; timer_reset(m); } }
void hp41_timer_detach(struct hp41 *m) { m->timer.present = 0; }

int hp41_key_code(int col, int row)
{
    static const int colcode[5] = { 0x1, 0x3, 0x7, 0x8, 0xc };
    return (colcode[col] << 4) | row;
}

/* ---- continuous memory ------------------------------------------------------------------------ */

#define STATE_MAGIC "HP41CV-STATE-1\n"

static void put32(unsigned char **p, unsigned long v)
{
    (*p)[0] = (unsigned char)(v >> 24); (*p)[1] = (unsigned char)(v >> 16); (*p)[2] = (unsigned char)(v >> 8); (*p)[3] = (unsigned char)v;
    *p += 4;
}

static unsigned long get32(const unsigned char **p)
{
    unsigned long v = ((unsigned long)(*p)[0] << 24) | ((unsigned long)(*p)[1] << 16) | ((unsigned long)(*p)[2] << 8) | (*p)[3];
    *p += 4;
    return v;
}

static void put_reg(unsigned char **p, const unsigned char *r) { memcpy(*p, r, NUT_DIGITS); *p += NUT_DIGITS; }
static void get_reg(const unsigned char **p, unsigned char *r) { memcpy(r, *p, NUT_DIGITS); *p += NUT_DIGITS; }

long hp41_save_state(const struct hp41 *m, unsigned char *out, long outlen)
{
    unsigned char buf[32768], *p = buf;
    const struct nut *c = &m->cpu;
    int i, k;
    long n;
    memcpy(p, STATE_MAGIC, 15); p += 15;
    put_reg(&p, c->a); put_reg(&p, c->b); put_reg(&p, c->c); put_reg(&p, c->m); put_reg(&p, c->n);
    put32(&p, (unsigned long)c->g); put32(&p, (unsigned long)c->p); put32(&p, (unsigned long)c->q); put32(&p, (unsigned long)c->ptq);
    put32(&p, c->pc);
    for (i = 0; i < 4; i++) put32(&p, c->stack[i]);
    put32(&p, (unsigned long)c->st); put32(&p, (unsigned long)c->fo); put32(&p, (unsigned long)c->carry); put32(&p, (unsigned long)c->decimal);
    put32(&p, (unsigned long)c->ky); put32(&p, c->ram_addr); put32(&p, (unsigned long)c->pfad); put32(&p, (unsigned long)c->awake);
    put32(&p, (unsigned long)c->display_on);
    for (i = 0; i < HP41_LCD; i++) { *p++ = m->lcd_a[i]; *p++ = m->lcd_b[i]; *p++ = m->lcd_c[i]; }
    put32(&p, (unsigned long)m->ann); put32(&p, (unsigned long)m->display_on);
    /* the registers that exist and are not all zero */
    for (i = 0; i < HP41_RAM; i++) {
        int nz = 0;
        if (!hp41_ram_exists(m, (unsigned)i)) continue;
        for (k = 0; k < NUT_DIGITS; k++) if (m->ram[i][k]) nz = 1;
        if (nz) { put32(&p, (unsigned long)i); put_reg(&p, m->ram[i]); }
    }
    put32(&p, 0xffffffffUL);
    put32(&p, (unsigned long)m->timer.present);
    if (m->timer.present) {
        for (k = 0; k < 2; k++) { put_reg(&p, m->timer.clock[k]); put_reg(&p, m->timer.alarm[k]); put_reg(&p, m->timer.scratch[k]); }
        put32(&p, (unsigned long)m->timer.af); put32(&p, m->timer.interval); put32(&p, m->timer.interval_raw);
        put32(&p, m->timer.interval_count); put32(&p, (unsigned long)m->timer.status); put32(&p, (unsigned long)m->timer.ptr_b);
    }
    n = (long)(p - buf);
    if (out) { if (outlen < n) return -1; memcpy(out, buf, n); }
    return n;
}

int hp41_load_state(struct hp41 *m, const unsigned char *data, long size)
{
    const unsigned char *p = data, *end = data + size;
    struct nut *c = &m->cpu;
    unsigned long a;
    int i, k;
    if (size < 15 || memcmp(p, STATE_MAGIC, 15)) return -1;
    p += 15;
    get_reg(&p, c->a); get_reg(&p, c->b); get_reg(&p, c->c); get_reg(&p, c->m); get_reg(&p, c->n);
    c->g = (int)get32(&p); c->p = (int)get32(&p); c->q = (int)get32(&p); c->ptq = (int)get32(&p);
    c->pc = (unsigned)get32(&p);
    for (i = 0; i < 4; i++) c->stack[i] = (unsigned)get32(&p);
    c->st = (int)get32(&p); c->fo = (int)get32(&p); c->carry = (int)get32(&p); c->decimal = (int)get32(&p);
    c->ky = (int)get32(&p); c->ram_addr = (unsigned)get32(&p); c->pfad = (int)get32(&p); c->awake = (int)get32(&p);
    c->display_on = (int)get32(&p);
    c->nheld = 0; c->key_down = 0; c->key_flag = 0; c->selp = -1; c->jsb_taken = 0;
    for (i = 0; i < HP41_LCD; i++) { m->lcd_a[i] = *p++; m->lcd_b[i] = *p++; m->lcd_c[i] = *p++; }
    m->ann = (int)get32(&p); m->display_on = (int)get32(&p);
    memset(m->ram, 0, sizeof m->ram);
    for (;;) {
        if (p + 4 > end) return -1;
        a = get32(&p);
        if (a == 0xffffffffUL) break;
        if (a >= HP41_RAM || p + NUT_DIGITS > end) return -1;
        get_reg(&p, m->ram[a]);
    }
    if (p + 4 <= end && get32(&p) && p + 6 * NUT_DIGITS + 24 <= end) {
        hp41_timer_attach(m);
        for (k = 0; k < 2; k++) { get_reg(&p, m->timer.clock[k]); get_reg(&p, m->timer.alarm[k]); get_reg(&p, m->timer.scratch[k]); }
        m->timer.af = (int)get32(&p); m->timer.interval = get32(&p); m->timer.interval_raw = get32(&p);
        m->timer.interval_count = get32(&p); m->timer.status = (int)get32(&p); m->timer.ptr_b = (int)get32(&p);
    }
    m->display_version++;
    return 0;
}

/* ---- the card file (cards41.ts: JSON, "hp41-card" version 1) ---------------------------------- */

static const char *json_skip(const char *s) { while (*s == ' ' || *s == '\n' || *s == '\r' || *s == '\t') s++; return s; }

/* a JSON string into out (ASCII kept, \uXXXX below 128 decoded, others as '?') */
static const char *json_str(const char *s, char *out, int outlen)
{
    int n = 0;
    if (*s != '"') return 0;
    s++;
    while (*s && *s != '"') {
        int ch = (unsigned char)*s++;
        if (ch == '\\') {
            ch = *s++;
            if (ch == 'n') ch = '\n'; else if (ch == 't') ch = '\t';
            else if (ch == 'u') { unsigned v = 0; int i; for (i = 0; i < 4 && *s; i++, s++) v = v * 16 + (unsigned)(*s <= '9' ? *s - '0' : (*s | 32) - 'a' + 10); ch = v < 128 ? (int)v : '?'; }
        }
        if (out && n < outlen - 1) out[n++] = (char)ch;
    }
    if (out) out[n] = 0;
    return *s == '"' ? s + 1 : 0;
}

static const char *json_value_end(const char *s)
{
    int depth = 0;
    s = json_skip(s);
    if (*s == '"') return json_str(s, 0, 0);
    for (; *s; s++) {
        if (*s == '"') { s = json_str(s, 0, 0); if (!s) return 0; s--; continue; }
        if (*s == '[' || *s == '{') depth++;
        else if (*s == ']' || *s == '}') { if (!depth) return s; depth--; if (!depth) return s + 1; }
        else if (!depth && *s == ',') return s;
    }
    return s;
}

int hp41_card_from_json(const char *json, struct hp41_card *card, char *err, int errlen)
{
    const char *s = json_skip(json);
    char key[32], val[256];
    int have_format = 0, version = 0;
    hp41_card_blank(card);
    if (*s != '{') { sprintf(err, "%.*s", errlen - 1, "not an HP-41 card file"); return -1; }
    s++;
    for (;;) {
        s = json_skip(s);
        if (*s == '}') break;
        s = json_str(s, key, sizeof key);
        if (!s) break;
        s = json_skip(s);
        if (*s != ':') break;
        s = json_skip(s + 1);
        if (!strcmp(key, "format")) { if (!json_str(s, val, sizeof val)) break; have_format = !strcmp(val, "hp41-card"); }
        else if (!strcmp(key, "version")) version = atoi(s);
        else if (!strcmp(key, "title")) json_str(s, card->title, sizeof card->title);
        else if (!strcmp(key, "clipped")) card->clipped = !strncmp(s, "true", 4);
        else if (!strcmp(key, "labels") && *s == '[') {
            const char *q = json_skip(s + 1);
            int i = 0;
            while (*q == '"' && i < 5) { q = json_str(q, card->labels[i++], sizeof card->labels[0]); if (!q) break; q = json_skip(q); if (*q == ',') q = json_skip(q + 1); }
        } else if (!strcmp(key, "tracks") && *s == '[') {
            const char *q = json_skip(s + 1);
            int t;
            for (t = 0; t < 2; t++) {
                if (!strncmp(q, "null", 4)) { card->ntrack[t] = -1; q += 4; }
                else if (*q == '"') {
                    static char words[HP41_TRACK_WORDS * 8 + 8];
                    const char *w;
                    int n = 0;
                    q = json_str(q, words, sizeof words);
                    if (!q) break;
                    for (w = words; *w && n < HP41_TRACK_WORDS; ) {
                        while (*w == ' ') w++;
                        if (!*w) break;
                        card->track[t][n++] = strtoul(w, (char **)&w, 16);
                    }
                    card->ntrack[t] = n;
                } else break;
                q = json_skip(q);
                if (*q == ',') q = json_skip(q + 1);
            }
        }
        s = json_value_end(s);
        if (!s) break;
        s = json_skip(s);
        if (*s == ',') s++;
    }
    if (!have_format) { sprintf(err, "%.*s", errlen - 1, "not an HP-41 card file"); return -1; }
    if (version != 1) { sprintf(err, "%.*s", errlen - 1, "card file version not supported"); return -1; }
    return 0;
}

static int json_put_str(char *out, int n, int outlen, const char *s)
{
    if (n < outlen) out[n++] = '"';
    for (; *s; s++) {
        if (*s == '"' || *s == '\\') { if (n < outlen) out[n++] = '\\'; }
        if ((unsigned char)*s < 32) continue;
        if (n < outlen) out[n++] = *s;
    }
    if (n < outlen) out[n++] = '"';
    return n;
}

int hp41_card_to_json(const struct hp41_card *card, char *out, int outlen)
{
    int n = 0, i, t;
    char w[16];
    n += sprintf(out + n, "{\n  \"format\": \"hp41-card\",\n  \"version\": 1,\n  \"title\": ");
    n = json_put_str(out, n, outlen, card->title);
    n += sprintf(out + n, ",\n  \"labels\": [");
    for (i = 0; i < 5; i++) { if (i) out[n++] = ','; n = json_put_str(out, n, outlen, card->labels[i]); }
    n += sprintf(out + n, "],\n  \"clipped\": %s,\n  \"tracks\": [", card->clipped ? "true" : "false");
    for (t = 0; t < 2; t++) {
        if (t) out[n++] = ',';
        if (card->ntrack[t] < 0) { n += sprintf(out + n, "null"); continue; }
        out[n++] = '"';
        for (i = 0; i < card->ntrack[t]; i++) { sprintf(w, "%s%07lx", i ? " " : "", card->track[t][i] & 0xfffffffUL); n += sprintf(out + n, "%s", w); }
        out[n++] = '"';
    }
    n += sprintf(out + n, "]\n}\n");
    return n;
}
