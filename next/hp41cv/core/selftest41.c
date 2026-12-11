/*
 * The HP-41CV test vectors (tests/vectors41.txt) on the native core. Shared by the host test
 * (tests/vectors41.test.mjs builds this with the host's cc and compares its transcript line for
 * line with the browser HP-41's) and by the app's -selftest mode inside OPENSTEP.
 *
 * The transcript: for every test "T <name>", for every check "= <what the display shows>" or
 * "P <printed line>" (each line), "K <track kinds>", then "ok" or "FAIL <expected>".
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "selftest41.h"

struct key { const char *id; int col, row; const char *alpha; };

/* hp41/src/machine/keys41.ts: id, logical column and row, the blue alpha legend */
static const struct key KEYS[] = {
    { "on", 4, 7, 0 }, { "user", 4, 6, 0 }, { "prgm", 4, 5, 0 }, { "alpha", 4, 4, 0 },
    { "sigma", 0, 0, "A" }, { "recip", 1, 0, "B" }, { "sqrt", 2, 0, "C" }, { "log", 3, 0, "D" }, { "ln", 4, 0, "E" },
    { "xy", 0, 1, "F" }, { "rdn", 1, 1, "G" }, { "sin", 2, 1, "H" }, { "cos", 3, 1, "I" }, { "tan", 4, 1, "J" },
    { "shift", 0, 2, 0 }, { "xeq", 1, 2, "K" }, { "sto", 2, 2, "L" }, { "rcl", 3, 2, "M" }, { "sst", 4, 2, 0 },
    { "enter", 0, 3, "N" }, { "chs", 2, 3, "O" }, { "eex", 3, 3, "P" }, { "back", 4, 3, 0 },
    { "minus", 0, 4, "Q" }, { "7", 1, 4, "R" }, { "8", 2, 4, "S" }, { "9", 3, 4, "T" },
    { "plus", 0, 5, "U" }, { "4", 1, 5, "V" }, { "5", 2, 5, "W" }, { "6", 3, 5, "X" },
    { "times", 0, 6, "Y" }, { "1", 1, 6, "Z" }, { "2", 2, 6, "=" }, { "3", 3, 6, "?" },
    { "divide", 0, 7, ":" }, { "0", 1, 7, "SPACE" }, { "point", 2, 7, "," }, { "rs", 3, 7, 0 },
    { 0, 0, 0, 0 }
};

static const struct key *key_by_id(const char *id)
{
    int i;
    for (i = 0; KEYS[i].id; i++) if (!strcmp(KEYS[i].id, id)) return &KEYS[i];
    return 0;
}

static const struct key *key_by_alpha(const char *a)
{
    int i;
    for (i = 0; KEYS[i].id; i++) if (KEYS[i].alpha && !strcmp(KEYS[i].alpha, a)) return &KEYS[i];
    return 0;
}

int hp41_key_code_of(const char *id)
{
    const struct key *k = key_by_id(id);
    if (!k) return -1;
    return !strcmp(id, "on") ? HP41_KEY_ON : hp41_key_code(k->col, k->row);
}

struct run {
    struct hp41 m;
    hp41_selftest_load_fn load;
    hp41_selftest_mod_fn load_mod;
    void *ctx;
    hp41_selftest_out_fn out;
    void *octx;
    char printed[64][64];
    int nprinted;
    struct hp41_card card;
    int failures, checks;
    char line[512];
};

static void say(struct run *r, const char *s) { r->out(r->octx, s); }

/* The printer's text as the browser's heliosChar renders it (printers/src/hp82143a.ts: the 82143A
 * Owner's Handbook's table, p. 37; 94 the up arrow, #252). */
static const char *helios(int c, char *buf)
{
    static const char *special[32] = {
        "\xe2\x97\x86", "\xc3\x97", "x\xcc\x84", "\xe2\x86\x90", "\xce\xb1", "\xce\xb2", "\xce\x93", "\xe2\x86\x93",
        "\xce\x94", "\xcf\x83", "\xe2\x97\x86", "\xce\xbb", "\xce\xbc", "\xe2\x88\xa1", "\xcf\x84", "\xce\xa6",
        "\xce\x98", "\xce\xa9", "\xce\xb4", "\xc3\x85", "\xc3\xa5", "\xc3\x84", "\xc3\xa4", "\xc3\x96",
        "\xc3\xb6", "\xc3\x9c", "\xc3\xbc", "\xc3\x86", "\xc3\xa6", "\xe2\x89\xa0", "\xc2\xa3", "\xe2\x96\x92" };
    c &= 0x7f;
    if (c < 32) return special[c];
    if (c == 94) return "\xe2\x86\x91";
    if (c == 126) return "\xce\xa3";
    if (c == 127) return "\xe2\x8a\xa6";
    buf[0] = (char)c; buf[1] = 0;
    return buf;
}

static void on_line(void *ctx, const struct hp41_print_line *l)
{
    struct run *r = (struct run *)ctx;
    char buf[4];
    int i, n = 0;
    const char *s;
    if (r->nprinted >= 64) return;
    for (i = 0; i < l->ntext && n < 60; i++) {
        s = helios((unsigned char)l->text[i], buf);
        while (*s && n < 62) r->printed[r->nprinted][n++] = *s++;
    }
    r->printed[r->nprinted][n] = 0;
    r->nprinted++;
}

static void trim(char *s)
{
    char *p = s;
    int n;
    while (*p == ' ') p++;
    memmove(s, p, strlen(p) + 1);
    n = (int)strlen(s);
    while (n > 0 && (s[n - 1] == ' ' || s[n - 1] == '\n' || s[n - 1] == '\r')) s[--n] = 0;
}

/* the LCD's text, on or off (as hp41rom.test.ts reads it) */
static void shown(struct run *r, char *out, int len)
{
    hp41_display_text(&r->m, out, len);
    trim(out);
}

static void press_play(struct run *r, int code)
{
    hp41_press(&r->m, code);
    hp41_run(&r->m, 3000);
    hp41_release(&r->m, code);
    hp41_run(&r->m, 60000);
}

static int play_id(struct run *r, const char *id)
{
    int code = hp41_key_code_of(id);
    if (code < 0) return -1;
    press_play(r, code);
    return 0;
}

/* the keys that type one character in ALPHA mode (headless.ts alphaKeys) */
static int play_alpha_char(struct run *r, char ch)
{
    char a[2];
    const struct key *k;
    if (ch == ' ') return play_id(r, "0");
    if (ch == ',') return play_id(r, "point");
    a[0] = (char)(ch >= 'a' && ch <= 'z' ? ch - 32 : ch); a[1] = 0;
    k = key_by_alpha(a);
    if (k) {
        if (ch >= 'a' && ch <= 'e') play_id(r, "shift");
        return play_id(r, k->id);
    }
    if (ch >= '0' && ch <= '9') { a[0] = ch; play_id(r, "shift"); return play_id(r, a); }
    if (ch == '+') { play_id(r, "shift"); return play_id(r, "plus"); }
    if (ch == '-') { play_id(r, "shift"); return play_id(r, "minus"); }
    if (ch == '*') { play_id(r, "shift"); return play_id(r, "times"); }
    if (ch == '/') { play_id(r, "shift"); return play_id(r, "divide"); }
    if (ch == '.') { play_id(r, "shift"); return play_id(r, "point"); }
    return -1;
}

static int play_step(struct run *r, const char *s)
{
    const char *p;
    if (!strncmp(s, "xeq:", 4)) {
        play_id(r, "xeq"); play_id(r, "alpha");
        for (p = s + 4; *p; p++) if (play_alpha_char(r, *p)) return -1;
        return play_id(r, "alpha");
    }
    if (!strncmp(s, "alpha:", 6)) {
        play_id(r, "alpha");
        for (p = s + 6; *p; p++) if (play_alpha_char(r, *p)) return -1;
        return play_id(r, "alpha");
    }
    if (!strncmp(s, "a:", 2)) {
        const struct key *k = key_by_alpha(s + 2);
        return k ? play_id(r, k->id) : -1;
    }
    return play_id(r, s);
}

static const char *track_kind(const struct hp41_card *c, int t)
{
    /* cards41.ts trackKind41 reads the header word's top digit; here the coarse kind by length */
    if (c->ntrack[t] < 0) return "none";
    return c->ntrack[t] ? "written" : "empty";
}

static void check(struct run *r, int ok, const char *expected)
{
    r->checks++;
    if (ok) say(r, "ok");
    else { r->failures++; sprintf(r->line, "FAIL %s", expected); say(r, r->line); }
}

static void fresh(struct run *r)
{
    unsigned short w[4096];
    int p;
    hp41_free(&r->m);
    hp41_init(&r->m);
    /* HP's system pages: page0-2.rom (built from HP's listing), else hp41.org's NUT-CV.MOD (the
     * same words: hp41/README.md) */
    for (p = 0; p < 3; p++) {
        char name[16], err[96];
        sprintf(name, "page%d.rom", p);
        if (!r->load(r->ctx, name, w)) { hp41_load_page(&r->m, p, 1, w, 0); continue; }
        if (p == 0 && r->load_mod(r->ctx, "NUT-CV.MOD", &r->m, 0, err, sizeof err) == 3) break;
        sprintf(r->line, "FAIL cannot load %s or NUT-CV.MOD", name); say(r, r->line); r->failures++; return;
    }
    r->m.printer.on_line = on_line;
    r->m.printer.ctx = r;
    r->nprinted = 0;
    hp41_card_blank(&r->card);
}

static char *next_word(char **s)
{
    char *w;
    while (**s == ' ') (*s)++;
    if (!**s) return 0;
    w = *s;
    while (**s && **s != ' ') (*s)++;
    if (**s) *(*s)++ = 0;
    return w;
}

int hp41_selftest(const char *vectors, hp41_selftest_load_fn load, hp41_selftest_mod_fn load_mod, void *ctx,
                  hp41_selftest_out_fn out, void *octx)
{
    static struct run run;
    struct run *r = &run;
    char *text = (char *)malloc(strlen(vectors) + 1), *line, *nl, *rest, *cmd, *w;
    char disp[128];
    int started = 0;
    memset(r, 0, sizeof *r);
    hp41_init(&r->m);
    r->load = load; r->load_mod = load_mod; r->ctx = ctx; r->out = out; r->octx = octx;
    strcpy(text, vectors);
    for (line = text; line && *line; line = nl) {
        nl = strchr(line, '\n');
        if (nl) *nl++ = 0;
        trim(line);
        if (!*line || line[0] == '#') continue;
        rest = line;
        cmd = next_word(&rest);
        if (!cmd) continue;
        while (*rest == ' ') rest++;
        if (!strcmp(cmd, "test")) {
            fresh(r);
            hp41_cold_start(&r->m);
            started = 0;
            sprintf(r->line, "T %s", rest); say(r, r->line);
        } else if (!strcmp(cmd, "printer")) {
            unsigned short w6[4096];
            char err[96];
            if (!r->load(r->ctx, "page6.rom", w6)) { hp41_load_page(&r->m, 6, 1, w6, 0); hp41_printer_attach(&r->m, 1); }
            else if (r->load_mod(r->ctx, "PRINTER.MOD", &r->m, 0, err, sizeof err) > 0) hp41_printer_attach(&r->m, 1);
            else { say(r, "FAIL cannot load page6.rom or PRINTER.MOD"); r->failures++; }
            hp41_cold_start(&r->m);
        } else if (!strcmp(cmd, "reader") || !strcmp(cmd, "mod")) {
            char err[128];
            const char *file = !strcmp(cmd, "reader") ? "CARD-RDR.MOD" : next_word(&rest);
            int port = !strcmp(cmd, "reader") ? 0 : atoi(rest);
            if (load_mod(r->ctx, file, &r->m, port, err, sizeof err) < 0) { sprintf(r->line, "FAIL %s: %s", file, err); say(r, r->line); r->failures++; }
            if (!strcmp(cmd, "reader")) hp41_reader_attach(&r->m);
            hp41_cold_start(&r->m);
        } else if (!strcmp(cmd, "timer")) {
            int y, mo, d, h, mi, s;
            hp41_timer_attach(&r->m);
            hp41_cold_start(&r->m);
            if (sscanf(rest, "%d %d %d %d %d %d", &y, &mo, &d, &h, &mi, &s) == 6) hp41_timer_set_now(&r->m, y, mo, d, h, mi, s);
        } else if (!strcmp(cmd, "keys")) {
            started = 1;
            while ((w = next_word(&rest)) != 0) if (play_step(r, w)) { sprintf(r->line, "FAIL no key %s", w); say(r, r->line); r->failures++; }
        } else if (!strcmp(cmd, "when") || !strcmp(cmd, "unless")) {
            /* when|unless ANNUNCIATOR key...: keys only if the annunciator is (not) lit */
            static const char *ann[12] = { "ALPHA", "PRGM", "4", "3", "2", "1", "0", "SHIFT", "RAD", "G", "USER", "BAT" };
            int bit = -1, i, lit;
            w = next_word(&rest);
            for (i = 0; i < 12 && w; i++) if (!strcmp(ann[i], w)) bit = i;
            lit = bit >= 0 && ((hp41_annunciators(&r->m) >> bit) & 1);
            if (lit == !strcmp(cmd, "when")) while ((w = next_word(&rest)) != 0) play_step(r, w);
        } else if (!strcmp(cmd, "press")) {
            w = next_word(&rest);
            if (w) hp41_press(&r->m, hp41_key_code_of(w));
        } else if (!strcmp(cmd, "release")) {
            w = next_word(&rest);
            hp41_release(&r->m, w ? hp41_key_code_of(w) : -1);
        } else if (!strcmp(cmd, "run")) {
            hp41_run(&r->m, atol(rest));
        } else if (!strcmp(cmd, "until")) {
            char what[64];
            long max = 0, n;
            if (sscanf(rest, "%63s %ld", what, &max) == 2)
                for (n = 0; n < max; n += 100) { shown(r, disp, sizeof disp); if (strstr(disp, what)) break; hp41_run(&r->m, 100); }
        } else if (!strcmp(cmd, "expect")) {
            shown(r, disp, sizeof disp);
            sprintf(r->line, "= %s", disp); say(r, r->line);
            if (rest[0] == '~') check(r, !strncmp(disp, rest + 1, strlen(rest + 1)), rest);
            else check(r, !strcmp(disp, rest), rest);
        } else if (!strcmp(cmd, "printed")) {
            char want[1024], got[1024];
            int i;
            got[0] = 0;
            for (i = 0; i < r->nprinted; i++) { char t[64]; strcpy(t, r->printed[i]); trim(t); sprintf(r->line, "P %s", t); say(r, r->line); if (i) strcat(got, " | "); strcat(got, t); }
            strcpy(want, rest);
            check(r, !strcmp(got, want), want);
        } else if (!strcmp(cmd, "card")) {
            w = next_word(&rest);
            if (w && !strcmp(w, "blank")) hp41_card_blank(&r->card);
            else if (w && !strcmp(w, "pass")) {
                int i;
                hp41_reader_insert(&r->m, &r->card, atoi(rest));
                for (i = 0; i < 40 && (r->m.reader.phase == 1 || r->m.reader.phase == 2 || r->m.cpu.awake); i++) hp41_run(&r->m, 2000);
                if (r->m.reader.phase == 3) r->card = r->m.reader.card;
                sprintf(r->line, "K %s %s", track_kind(&r->card, 0), track_kind(&r->card, 1)); say(r, r->line);
            }
        } else { sprintf(r->line, "FAIL unknown command %s", cmd); say(r, r->line); r->failures++; }
        (void)started;
    }
    sprintf(r->line, "summary %d checks, %d failures", r->checks, r->failures);
    say(r, r->line);
    hp41_free(&r->m);
    free(text);
    return r->failures;
}
