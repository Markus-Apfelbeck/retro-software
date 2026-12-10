/*
 * The HP-41's "Nut" processor in portable C: a port of hp41/src/cpu/nut.ts (our own model,
 * written from HP's service manual, HP's VASM listings and the 1LF5 description). The decode,
 * the field selects and the quirks follow that file line for line; see its comments for the
 * sources and for what is marked UNVERIFIED there.
 */
#include <string.h>
#include "nut.h"

static const int TEF[15] = { 3, 4, 5, 10, 8, 6, 11, 14, 2, 9, 7, 13, 1, 12, 0 };

unsigned long nut_digits(const unsigned char *r, int lo, int hi)
{
    unsigned long v = 0;
    int i;
    for (i = hi; i >= lo; i--) v = v * 16 + r[i];
    return v;
}

void nut_set_digits(unsigned char *r, int lo, int hi, unsigned long v)
{
    int i;
    for (i = lo; i <= hi; i++) { r[i] = (unsigned char)(v & 15); v >>= 4; }
}

void nut_reset(struct nut *cpu)
{
    struct nut_bus bus = cpu->bus;
    memset(cpu, 0, sizeof *cpu);
    cpu->bus = bus;
    cpu->awake = 1;
    cpu->selp = -1;
}

void nut_init(struct nut *cpu, const struct nut_bus *bus)
{
    memset(cpu, 0, sizeof *cpu);
    cpu->bus = *bus;
    nut_reset(cpu);
}

/* "PT= 14" (class 0 word 0734) sets a pointer no digit has (issue #430). The value is
 * kept (as the browser's model keeps it) but never used as an index past digit 13. */
static int get_pt(struct nut *cpu) { return cpu->ptq ? cpu->q : cpu->p; }
static int pt_digit(struct nut *cpu) { int pt = get_pt(cpu); return pt > 13 ? 13 : pt; }
static void set_pt(struct nut *cpu, int v) { if (cpu->ptq) cpu->q = v; else cpu->p = v; }

void nut_wake(struct nut *cpu)
{
    if (cpu->awake) return;
    cpu->awake = 1;
    cpu->pc = 0;
    cpu->carry = !cpu->display_on;
}

void nut_press(struct nut *cpu, int code)
{
    int i, k = 0;
    code &= 0xff;
    for (i = 0; i < cpu->nheld; i++) if (cpu->held[i] != code) cpu->held[k++] = cpu->held[i];
    cpu->nheld = k;
    if (cpu->nheld < 8) cpu->held[cpu->nheld++] = code;
    cpu->ky = code;
    cpu->key_flag = 1;
    cpu->key_down = 1;
    if (!cpu->awake && (cpu->display_on || code == 0x18)) nut_wake(cpu);
}

void nut_release(struct nut *cpu, int code)
{
    int i, k = 0;
    if (code < 0) cpu->nheld = 0;
    else {
        for (i = 0; i < cpu->nheld; i++) if (cpu->held[i] != (code & 0xff)) cpu->held[k++] = cpu->held[i];
        cpu->nheld = k;
    }
    if (cpu->nheld) {
        cpu->ky = cpu->held[cpu->nheld - 1];
        cpu->key_flag = 1;
        cpu->key_down = 1;
    } else cpu->key_down = 0;
}

/* ---- fields and arithmetic ------------------------------------------------------------- */

static void field(struct nut *cpu, int f, int *lo, int *hi)
{
    int pt = pt_digit(cpu);
    switch (f) {
    case 0: *lo = pt; *hi = pt; break;
    case 1: *lo = 0; *hi = 2; break;
    case 2: *lo = 0; *hi = pt; break;
    case 3: *lo = 0; *hi = 13; break;
    case 4: *lo = cpu->p > 13 ? 13 : cpu->p; *hi = cpu->q >= cpu->p && cpu->q <= 13 ? cpu->q : 13; break;  /* UNVERIFIED for Q < P */
    case 5: *lo = 2; *hi = 2; break;
    case 6: *lo = 3; *hi = 12; break;
    default: *lo = 13; *hi = 13; break;
    }
}

static int add(struct nut *cpu, unsigned char *dst, const unsigned char *x, const unsigned char *y, int cin, int lo, int hi)
{
    int base = cpu->decimal ? 10 : 16, carry = cin, i, s;
    for (i = lo; i <= hi; i++) {
        s = (x ? x[i] : 0) + (y ? y[i] : 0) + carry;
        if (s >= base) { s = (s - base) & 15; carry = 1; } else carry = 0;
        dst[i] = (unsigned char)s;
    }
    return carry;
}

static int sub(struct nut *cpu, unsigned char *dst, const unsigned char *x, const unsigned char *y, int bin, int lo, int hi)
{
    int base = cpu->decimal ? 10 : 16, borrow = bin, i, d;
    for (i = lo; i <= hi; i++) {
        d = (x ? x[i] : 0) - (y ? y[i] : 0) - borrow;
        if (d < 0) { d = (d + base) & 15; borrow = 1; } else borrow = 0;
        dst[i] = (unsigned char)d;
    }
    return borrow;
}

static int is_zero(const unsigned char *r, int lo, int hi)
{
    int i;
    for (i = lo; i <= hi; i++) if (r[i]) return 0;
    return 1;
}

static int less(const unsigned char *x, const unsigned char *y, int lo, int hi)
{
    int i;
    for (i = hi; i >= lo; i--) if (x[i] != y[i]) return x[i] < y[i];
    return 0;
}

/* ---- execution -------------------------------------------------------------------------- */

static int fetch(struct nut *cpu)
{
    int w = cpu->bus.read_rom ? cpu->bus.read_rom(cpu->bus.ctx, cpu->pc) & 0x3ff : 0;
    cpu->pc = (cpu->pc + 1) & 0xffff;
    return w;
}

static void push(struct nut *cpu, unsigned addr)
{
    cpu->stack[3] = cpu->stack[2];
    cpu->stack[2] = cpu->stack[1];
    cpu->stack[1] = cpu->stack[0];
    cpu->stack[0] = addr & 0xffff;
}

static unsigned pop(struct nut *cpu)
{
    unsigned v = cpu->stack[0];
    cpu->stack[0] = cpu->stack[1];
    cpu->stack[1] = cpu->stack[2];
    cpu->stack[2] = cpu->stack[3];
    cpu->stack[3] = 0;
    return v;
}

static void set_st(struct nut *cpu, int n, int v)
{
    if (v) cpu->st |= 1 << n; else cpu->st &= ~(1 << n);
}

static void class1(struct nut *cpu, int w1, int carry)
{
    int w2 = fetch(cpu), kind, cond;
    unsigned target;
    cpu->cycles++;
    target = ((unsigned)((w2 >> 2) & 0xff) << 8) | ((w1 >> 2) & 0xff);
    kind = w2 & 3;
    cond = (kind & 1) ? carry : !carry;
    if (!cond) return;
    if (kind < 2) { push(cpu, cpu->pc); cpu->jsb_taken = 1; }
    cpu->pc = target;
}

static void class3(struct nut *cpu, int w, int carry)
{
    int off = (w >> 3) & 0x7f;
    int cond = (w & 4) ? carry : !carry;
    if (off & 0x40) off -= 0x80;
    if (cond) cpu->pc = (cpu->pc - 1 + off) & 0xffff;
}

static void class2(struct nut *cpu, int w)
{
    int op = (w >> 5) & 31, lo, hi, i, t;
    unsigned char *a = cpu->a, *b = cpu->b, *c = cpu->c, *x = 0, *y = 0;
    field(cpu, (w >> 2) & 7, &lo, &hi);
    if (op >= 9 && op <= 27 && hi == 13) cpu->last = NUT_LAST_ARITH13;
    switch (op) {
    case 0: memset(a + lo, 0, hi - lo + 1); break;
    case 1: memset(b + lo, 0, hi - lo + 1); break;
    case 2: memset(c + lo, 0, hi - lo + 1); break;
    case 3: x = a; y = b; goto exch;
    case 4: for (i = lo; i <= hi; i++) b[i] = a[i]; break;
    case 5: x = a; y = c; goto exch;
    case 6: for (i = lo; i <= hi; i++) c[i] = b[i]; break;
    case 7: x = b; y = c; goto exch;
    case 8: for (i = lo; i <= hi; i++) a[i] = c[i]; break;
    case 9: cpu->carry = add(cpu, a, a, b, 0, lo, hi); break;
    case 10: cpu->carry = add(cpu, a, a, c, 0, lo, hi); break;
    case 11: cpu->carry = add(cpu, a, a, 0, 1, lo, hi); break;
    case 12: cpu->carry = sub(cpu, a, a, b, 0, lo, hi); break;
    case 13: cpu->carry = sub(cpu, a, a, 0, 1, lo, hi); break;
    case 14: cpu->carry = sub(cpu, a, a, c, 0, lo, hi); break;
    case 15: cpu->carry = add(cpu, c, c, c, 0, lo, hi); break;
    case 16: cpu->carry = add(cpu, c, a, c, 0, lo, hi); break;
    case 17: cpu->carry = add(cpu, c, c, 0, 1, lo, hi); break;
    case 18: cpu->carry = sub(cpu, c, a, c, 0, lo, hi); break;
    case 19: cpu->carry = sub(cpu, c, c, 0, 1, lo, hi); break;
    case 20: cpu->carry = sub(cpu, c, 0, c, 0, lo, hi); break;
    case 21: cpu->carry = sub(cpu, c, 0, c, 1, lo, hi); break;
    case 22: cpu->carry = !is_zero(b, lo, hi); break;
    case 23: cpu->carry = !is_zero(c, lo, hi); break;
    case 24: cpu->carry = less(a, c, lo, hi); break;
    case 25: cpu->carry = less(a, b, lo, hi); break;
    case 26: cpu->carry = !is_zero(a, lo, hi); break;
    case 27: t = 0; for (i = lo; i <= hi; i++) if (a[i] != c[i]) t = 1; cpu->carry = t; break;
    case 28: x = a; goto sr;
    case 29: x = b; goto sr;
    case 30: x = c; goto sr;
    default: /* shift A left */
        for (i = hi; i > lo; i--) a[i] = a[i - 1];
        a[lo] = 0;
        break;
    }
    return;
exch:
    for (i = lo; i <= hi; i++) { t = x[i]; x[i] = y[i]; y[i] = (unsigned char)t; }
    return;
sr:
    for (i = lo; i < hi; i++) x[i] = x[i + 1];
    x[hi] = 0;
}

static void group6(struct nut *cpu, int n)
{
    unsigned char *c = cpu->c, t[NUT_DIGITS];
    int pt = pt_digit(cpu), g0, g1, lo, hi, x, y, c13, c12, c0;
#define SETG(l, h) (cpu->g = ((l) & 15) | (((h) & 15) << 4))
    if (n >= 1 && n <= 3) {
        g0 = cpu->g & 15;
        g1 = (cpu->g >> 4) & 15;
        if (pt == 13 && cpu->prev == NUT_LAST_PT13) {
            if (n == 1) SETG(g1, c[13]);
            else if (n == 2) { SETG(g1, g0); c[13] = (unsigned char)g1; }
            else { c13 = c[13]; SETG(g1, c13); c[13] = (unsigned char)g0; }
            return;
        }
        if (pt == 12 && cpu->prev == NUT_LAST_PT13TO12) {
            if (n == 1) SETG(c[12], c[13]);
            else if (n == 2) { SETG(g1, g0); c[12] = (unsigned char)g1; c[13] = (unsigned char)g0; c[0] = c[13]; }
            else { c13 = c[13]; c12 = c[12]; c0 = c[0]; SETG(c12, c13); c[12] = (unsigned char)g1; c[0] = (unsigned char)g0; c[13] = (unsigned char)c0; }
            return;
        }
        lo = pt == 13 ? 0 : pt;
        hi = pt == 13 ? 13 : pt + 1;
        if (n == 1) SETG(c[lo], c[hi]);
        else if (n == 2) { c[lo] = (unsigned char)g0; c[hi] = (unsigned char)g1; }
        else { x = c[lo]; y = c[hi]; c[lo] = (unsigned char)g0; c[hi] = (unsigned char)g1; SETG(x, y); }
        return;
    }
#undef SETG
    switch (n) {
    case 5: memcpy(cpu->m, c, NUT_DIGITS); break;
    case 6: memcpy(c, cpu->m, NUT_DIGITS); break;
    case 7: memcpy(t, cpu->m, NUT_DIGITS); memcpy(cpu->m, c, NUT_DIGITS); memcpy(c, t, NUT_DIGITS); break;
    case 9: cpu->fo = cpu->st & 0xff; if (cpu->bus.flag_out) cpu->bus.flag_out(cpu->bus.ctx, cpu->fo); break;
    case 10: cpu->st = (cpu->st & ~0xff) | cpu->fo; break;
    case 11: x = cpu->fo; cpu->fo = cpu->st & 0xff; cpu->st = (cpu->st & ~0xff) | x;
        if (cpu->bus.flag_out) cpu->bus.flag_out(cpu->bus.ctx, cpu->fo);
        break;
    case 13: cpu->st = (cpu->st & ~0xff) | (c[0] | (c[1] << 4)); break;
    case 14: c[0] = (unsigned char)(cpu->st & 15); c[1] = (unsigned char)((cpu->st >> 4) & 15); break;
    case 15: x = c[0] | (c[1] << 4); c[0] = (unsigned char)(cpu->st & 15); c[1] = (unsigned char)((cpu->st >> 4) & 15);
        cpu->st = (cpu->st & ~0xff) | x;
        break;
    default: break;
    }
}

static void group8(struct nut *cpu, int n, int carry)
{
    switch (n) {
    case 0: pop(cpu); break;
    case 1: cpu->pc = (cpu->pc + 1) & 0xffff; cpu->awake = 0; if (cpu->bus.power_off) cpu->bus.power_off(cpu->bus.ctx); break;
    case 2: cpu->ptq = 0; break;
    case 3: cpu->ptq = 1; break;
    case 4: cpu->carry = cpu->p == cpu->q; break;
    case 5: cpu->carry = 0; break;
    case 6: memset(cpu->a, 0, NUT_DIGITS); memset(cpu->b, 0, NUT_DIGITS); memset(cpu->c, 0, NUT_DIGITS); break;
    case 7: cpu->pc = (unsigned)nut_digits(cpu->c, 3, 6); break;
    case 8: nut_set_digits(cpu->c, 3, 4, (unsigned long)cpu->ky); break;
    case 9: cpu->decimal = 0; break;
    case 10: cpu->decimal = 1; break;
    case 11: cpu->display_on = 0; if (cpu->bus.display) cpu->bus.display(cpu->bus.ctx, 0); break;
    case 12: cpu->display_on = !cpu->display_on; if (cpu->bus.display) cpu->bus.display(cpu->bus.ctx, 1); break;
    case 13: if (carry) cpu->pc = pop(cpu); break;
    case 14: if (!carry) cpu->pc = pop(cpu); break;
    default: cpu->pc = pop(cpu); break;
    }
}

static void write_data(struct nut *cpu)
{
    if (cpu->pfad) { if (cpu->bus.periph_write) cpu->bus.periph_write(cpu->bus.ctx, cpu->pfad, -1, cpu->c); return; }
    if (cpu->bus.write_ram) cpu->bus.write_ram(cpu->bus.ctx, cpu->ram_addr, cpu->c);
}

static void write_reg(struct nut *cpu, int n)
{
    if (cpu->pfad) { if (cpu->bus.periph_write) cpu->bus.periph_write(cpu->bus.ctx, cpu->pfad, n, cpu->c); return; }
    cpu->ram_addr = (cpu->ram_addr & 0x3f0) | n;
    if (cpu->bus.write_ram) cpu->bus.write_ram(cpu->bus.ctx, cpu->ram_addr, cpu->c);
}

static void read_reg(struct nut *cpu, int n)
{
    if (cpu->pfad) {
        if (!cpu->bus.periph_read || !cpu->bus.periph_read(cpu->bus.ctx, cpu->pfad, n, cpu->c)) memset(cpu->c, 0, NUT_DIGITS);
        return;
    }
    cpu->ram_addr = n == 0 ? cpu->ram_addr : ((cpu->ram_addr & 0x3f0) | n);
    if (!cpu->bus.read_ram || !cpu->bus.read_ram(cpu->bus.ctx, cpu->ram_addr, cpu->c)) memset(cpu->c, 0, NUT_DIGITS);
}

static void group12(struct nut *cpu, int n)
{
    unsigned char *c = cpu->c, t[NUT_DIGITS];
    int i, v;
    switch (n) {
    case 1: memcpy(cpu->n, c, NUT_DIGITS); break;
    case 2: memcpy(c, cpu->n, NUT_DIGITS); break;
    case 3: memcpy(t, cpu->n, NUT_DIGITS); memcpy(cpu->n, c, NUT_DIGITS); memcpy(c, t, NUT_DIGITS); break;
    case 4: v = fetch(cpu); cpu->cycles++; nut_set_digits(c, 0, 2, (unsigned long)v); break;
    case 5: push(cpu, (unsigned)nut_digits(c, 3, 6)); break;
    case 6: nut_set_digits(c, 3, 6, pop(cpu)); break;
    case 8: cpu->pc = (cpu->pc & 0xff00) | cpu->ky; break;
    case 9: cpu->ram_addr = (unsigned)nut_digits(c, 0, 2) & 0x3ff; cpu->pfad = 0; break;
    case 11: write_data(cpu); break;
    case 12: v = cpu->bus.read_rom ? cpu->bus.read_rom(cpu->bus.ctx, (unsigned)nut_digits(c, 3, 6)) & 0x3ff : 0;
        nut_set_digits(c, 0, 2, (unsigned long)v);
        break;
    case 13: case 14:
        for (i = 0; i < NUT_DIGITS; i++) c[i] = (unsigned char)(n == 13 ? (c[i] | cpu->a[i]) : (c[i] & cpu->a[i]));
        if (cpu->prev == NUT_LAST_ARITH13) { c[13] = c[0]; cpu->a[13] = c[0]; }
        break;
    case 15: cpu->pfad = (int)nut_digits(c, 0, 1); break;
    default: break;
    }
}

static void class0(struct nut *cpu, int w, int carry)
{
    int s = (w >> 2) & 15, n = (w >> 6) & 15, k, i;
    unsigned char *c = cpu->c, t[NUT_DIGITS];
    switch (s) {
    case 0:
        if (cpu->bus.bank && (n == 4 || n == 6 || n == 5 || n == 7))
            cpu->bus.bank(cpu->bus.ctx, n == 4 ? 1 : n == 6 ? 2 : n == 5 ? 3 : 4, cpu->pc - 1);
        else if (n == 1 && cpu->bus.write_rom)
            cpu->bus.write_rom(cpu->bus.ctx, (unsigned)nut_digits(c, 3, 6), (int)nut_digits(c, 0, 2) & 0x3ff);
        break;
    case 1: if (n == 15) cpu->st &= ~0xff; else set_st(cpu, TEF[n], 0); break;
    case 2: if (n == 15) { if (!cpu->key_down) cpu->key_flag = 0; } else set_st(cpu, TEF[n], 1); break;
    case 3: if (n == 15) cpu->carry = cpu->key_flag; else cpu->carry = (cpu->st >> TEF[n]) & 1; break;
    case 4: k = get_pt(cpu); c[k > 13 ? 13 : k] = (unsigned char)n; set_pt(cpu, (k + 13) % 14); break;
    case 5: if (n == 15) set_pt(cpu, (get_pt(cpu) + 13) % 14); else cpu->carry = get_pt(cpu) == TEF[n]; break;
    case 6: group6(cpu, n); break;
    case 7: if (n == 15) set_pt(cpu, (get_pt(cpu) + 1) % 14); else set_pt(cpu, TEF[n]); break;
    case 8: group8(cpu, n, carry); break;
    case 9: cpu->selp = n; break;
    case 10: write_reg(cpu, n); break;
    case 11: if (n < 15) cpu->carry = cpu->bus.flag_in ? cpu->bus.flag_in(cpu->bus.ctx, TEF[n]) : 0; break;
    case 12: group12(cpu, n); break;
    case 13: break;
    case 14: read_reg(cpu, n); break;
    default:
        if (n == 15) break;
        k = TEF[n];
        memcpy(t, c, NUT_DIGITS);
        for (i = 0; i < NUT_DIGITS; i++) c[i] = t[(i + k) % NUT_DIGITS];
        break;
    }
}

int nut_step(struct nut *cpu)
{
    int w, prev_carry, pt0, g, n, flag;
    if (!cpu->awake) return 0;
    w = fetch(cpu);
    cpu->cycles++;
    if (cpu->jsb_taken) {
        cpu->jsb_taken = 0;
        if (w == 0 && cpu->selp < 0) { cpu->carry = 0; cpu->pc = pop(cpu); return 1; }
    }
    if (cpu->selp >= 0) {
        cpu->carry = 0;
        flag = 0;
        if (cpu->bus.selp && cpu->bus.selp(cpu->bus.ctx, cpu->selp) && cpu->bus.periph_instr)
            flag = cpu->bus.periph_instr(cpu->bus.ctx, cpu->selp, w, cpu);
        cpu->carry = flag;
        if (w & 1) cpu->selp = -1;
        return 1;
    }
    prev_carry = cpu->carry;
    cpu->carry = 0;
    cpu->prev = cpu->last;
    cpu->last = NUT_LAST_NONE;
    pt0 = get_pt(cpu);
    switch (w & 3) {
    case 0: class0(cpu, w, prev_carry); break;
    case 1: class1(cpu, w, prev_carry); break;
    case 2: class2(cpu, w); break;
    default: class3(cpu, w, prev_carry); break;
    }
    if ((w & 3) == 0 && cpu->last == NUT_LAST_NONE) {
        g = (w >> 2) & 15;
        n = (w >> 6) & 15;
        if ((g == 7 || (g == 5 && n == 15)) && get_pt(cpu) == 13) cpu->last = NUT_LAST_PT13;
        else if (g == 5 && n == 15 && pt0 == 13 && get_pt(cpu) == 12) cpu->last = NUT_LAST_PT13TO12;
    }
    return 1;
}
