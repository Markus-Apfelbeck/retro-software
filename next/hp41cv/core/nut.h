/*
 * The HP-41's "Nut" processor, in portable C (C89: it builds with OPENSTEP 4.2's cc and any
 * current compiler). A port of our own browser model (hp41/src/cpu/nut.ts, MIT, written from
 * HP's documents); the comments there give the sources for each behaviour.
 *
 * A 56-bit register is 14 four-bit digits, digit 0 the least significant.
 */
#ifndef NUT_H
#define NUT_H

#define NUT_DIGITS 14

typedef unsigned char nut_reg[NUT_DIGITS];

struct nut;

/* The bus outside the processor. Every hook may be NULL. */
struct nut_bus {
    void *ctx;
    int (*read_rom)(void *ctx, unsigned addr);              /* ten-bit word, 0 where none */
    int (*read_ram)(void *ctx, unsigned addr, nut_reg out);  /* 0: no chip answers */
    void (*write_ram)(void *ctx, unsigned addr, const nut_reg v);
    void (*periph_write)(void *ctx, int pfad, int n, const nut_reg c);
    int (*periph_read)(void *ctx, int pfad, int n, nut_reg c);
    int (*flag_in)(void *ctx, int n);
    int (*selp)(void *ctx, int n);
    int (*periph_instr)(void *ctx, int n, int word, struct nut *cpu);
    void (*display)(void *ctx, int toggle);                 /* 0: off, 1: toggle */
    void (*power_off)(void *ctx);
    void (*bank)(void *ctx, int n, unsigned pc);
    void (*flag_out)(void *ctx, int fo);
    void (*write_rom)(void *ctx, unsigned addr, int word);
};

enum { NUT_LAST_NONE, NUT_LAST_PT13, NUT_LAST_PT13TO12, NUT_LAST_ARITH13 };

struct nut {
    nut_reg a, b, c, m, n;
    int g, p, q, ptq;
    unsigned pc;
    unsigned stack[4];
    int st, fo, carry, decimal;
    int ky, key_flag, key_down;
    int held[8], nheld;
    unsigned ram_addr;
    int pfad, awake, display_on;
    int selp, jsb_taken, last, prev;
    unsigned long cycles;
    struct nut_bus bus;
};

void nut_init(struct nut *cpu, const struct nut_bus *bus);
void nut_reset(struct nut *cpu);
/* Runs one instruction; returns 0 when the processor is asleep. */
int nut_step(struct nut *cpu);
void nut_press(struct nut *cpu, int code);
void nut_release(struct nut *cpu, int code);   /* code < 0: all keys */
void nut_wake(struct nut *cpu);

/* Register helpers. */
unsigned long nut_digits(const unsigned char *r, int lo, int hi);
void nut_set_digits(unsigned char *r, int lo, int hi, unsigned long v);

#endif
