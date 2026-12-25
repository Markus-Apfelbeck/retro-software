/*
 * p6sim.c -- runs a static 32-bit Linux program of Karl's and counts what a Pentium Pro would spend on it.
 *
 *   p6sim [-f FUNCTION] [-o COUNTS] [-n] PROGRAM [ARGS...]
 *       -f FUNCTION  count only between a call of FUNCTION and its return (think: the search without start-up and
 *                    without the clearing of the tables)
 *       -o COUNTS    one line per executed instruction (tools/p6prof.py makes the tables):
 *                    address, times, micro-ops, clocks, wrong guesses, instruction cache misses, data cache misses,
 *                    stalls (partial registers and blocked loads)
 *       -n           only run the program: no clock model
 *
 * Why: today's processors guess branches better, hold more code and decode wider than the processor Karl is written
 * for, so their clocks and counters choose the wrong code. This is a MODEL built from Intel's description. It has not
 * been compared with a Pentium Pro, and its clocks are good for ranking two forms of a routine, not as a speed.
 *
 * From the Intel Architecture Optimization Manual, order number 242816-003 (1997):
 *   - three decoders, one instruction of up to four micro-ops and two of one (p. 2-6, 3-26); an instruction of more
 *     than seven bytes goes alone (p. 3-31); the micro-ops of each instruction (Appendix C);
 *   - code comes in aligned blocks of 16 bytes, one a clock (p. 2-8);
 *   - three micro-ops a clock renamed and retired, in order (figures 2-4 and 2-5), at most two reads of registers
 *     whose value is already in the register file (figure 2-4);
 *   - execution units, their ports and latencies (table 2-1, p. 2-8);
 *   - caches: code 8 KB, 4 ways; data 8 KB, 2 ways; lines of 32 bytes (p. 2-8);
 *   - branches: a buffer of 512 entries with four bits of history each (p. 2-9), a return stack; forwards not taken and
 *     backwards taken where the buffer knows nothing (p. 3-3); one clock lost for a branch taken as guessed, about
 *     five where only the decoder finds it, at least nine and the wait for the branch after a wrong guess (p. 2-9, 2-10);
 *   - a register read wider than it was written waits until the write retires, unless it was cleared by XOR or SUB
 *     (p. 3-7, 3-8);
 *   - a load of the same size and place as a store before it takes the store's data (table 2-1, note 2).
 * From D. Bhandarkar and J. Ding, "Performance Characterization of the Pentium Pro Processor", HPCA-3 (1997), p. 2: 40
 * entries in the reorder buffer, 20 in the reservation station. From L. McVoy and C. Staelin, "lmbench: Portable Tools
 * for Performance Analysis", USENIX 1996, table 6 (30 and 179 ns at 200 MHz, and one clock): 7 clocks for a load from
 * the second cache and 37 for one from memory, 3 of which are those of the first cache.
 * Assumed, where these give no figure (marked "assumed" below): 12 store buffers, the organisation of the branch buffer
 * (4 ways, 16 counters a branch), 16 return addresses, 64 data pages of 4 KB known and 10 clocks for another, 37 clocks
 * for a 32-bit division, that a load waits for the addresses of the stores before it. Code fetched after a wrong guess,
 * and what it does to the caches, is left out.
 *
 * It takes the instructions that the compiler makes for -march=pentiumpro and those of p6/, and stops at any other.
 * Needs a 64-bit little-endian host. Our own code, MIT licence.
 */
#define _GNU_SOURCE
#include <elf.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>

typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
typedef uint64_t u64;

enum { AX, CX, DX, BX, SP, BP, SI, DI };
enum { NONE, REG, MEM, IMM };
enum { O_BAD, O_ALU, O_TEST, O_MOV, O_MOVZX, O_MOVSX, O_LEA, O_INC, O_DEC, O_NOT, O_NEG, O_MUL, O_IMUL1, O_IMUL2, O_DIV,
       O_IDIV, O_PUSH, O_POP, O_SHIFT, O_SHLD, O_SHRD, O_JCC, O_JMP, O_JMPI, O_CALL, O_CALLI, O_RET, O_LEAVE, O_CDQ, O_CWDE,
       O_CBW, O_CWD, O_CMOV, O_SETCC, O_BT, O_BSF, O_BSR, O_XCHG, O_BSWAP, O_STRING, O_NOP, O_INT, O_X87, O_CLC, O_STC, O_CMC,
       O_SAHF, O_JECXZ, O_RDTSC, O_HLT, O_CLD };
enum { ADD, OR, ADC, SBB, AND, SUB, XOR, CMP };

typedef struct {
    u8 op, len, size, sub;      /* sub: which ALU operation, shift or condition */
    u8 dk, sk;                  /* kinds of the destination and the source */
    u8 dr, sr;                  /* registers; for bytes 0..3 low, 4..7 high */
    int8_t base, index;         /* of the memory operand, -1: none */
    u8 scale, uops, rep, count_cl;  /* uops: Appendix C; 0: complex */
    u32 disp, imm;
    u8 raw[2];
    /* the counts */
    u64 n, clocks;
    u32 nuops, wrong, imiss, dmiss, stall;
} Insn;

static u8 *M;                   /* the program's 4 GB */
static Insn *code;              /* one per address of the text */
static u32 text_lo, text_hi;
static u32 R[8], pc;
static u32 cf, of;              /* 0 or 1 */
static int32_t fres;            /* the last result, sign extended: zero, sign and parity */
static u32 brk_now;
static int model = 1;

#define RD(t, a) (*(t *)(M + (u32)(a)))

static void die(const char *what, u32 at)
{
    int i;
    fprintf(stderr, "p6sim: %s at %08x:", what, at);
    for (i = 0; i < 12; i++) fprintf(stderr, " %02x", M[at + i]);
    fprintf(stderr, "\n");
    exit(3);
}

/* ---- decoding ---- */

static u32 modrm(Insn *x, u32 p, int *is_mem)
{
    u8 b = M[p++], mod = b >> 6, rm = b & 7;
    x->base = x->index = -1;
    x->disp = 0;
    x->scale = 0;
    *is_mem = mod != 3;
    if (mod == 3)
        return p;
    if (rm == 4) {
        u8 s = M[p++];
        x->scale = s >> 6;
        x->index = (s >> 3 & 7) == 4 ? -1 : (s >> 3 & 7);
        x->base = s & 7;
        if (x->base == 5 && mod == 0) {
            x->base = -1;
            x->disp = RD(u32, p);
            p += 4;
        }
    } else if (rm == 5 && mod == 0) {
        x->disp = RD(u32, p);
        p += 4;
    } else
        x->base = rm;
    if (mod == 1) x->disp = (u32)(int8_t)M[p++];
    if (mod == 2) x->disp = RD(u32, p), p += 4;
    return p;
}

/* the two operands of "rm, reg" (dir 0) or "reg, rm" (dir 1) */
static u32 rm_reg(Insn *x, u32 p, int dir)
{
    u8 b = M[p];
    int mem;
    p = modrm(x, p, &mem);
    if (!dir) {
        x->dk = mem ? MEM : REG; x->dr = b & 7; x->sk = REG; x->sr = b >> 3 & 7;
    } else {
        x->dk = REG; x->dr = b >> 3 & 7; x->sk = mem ? MEM : REG; x->sr = b & 7;
    }
    return p;
}

static u32 imm(Insn *x, u32 p, int size)
{
    x->sk = IMM;
    if (size == 1) { x->imm = (u32)(int8_t)M[p]; return p + 1; }
    if (size == 2) { x->imm = (u32)(int16_t)RD(u16, p); return p + 2; }
    x->imm = RD(u32, p);
    return p + 4;
}

static void decode(Insn *x, u32 at)
{
    u32 p = at;
    u8 b;
    int opsize = 4, mem, w;
    x->op = O_BAD;
    x->dk = x->sk = NONE;
    x->base = x->index = -1;
    x->uops = 1;
    for (;; p++) {
        if (M[p] == 0x66) opsize = 2;
        else if (M[p] == 0xf3 || M[p] == 0xf2) x->rep = M[p];
        else if (M[p] == 0x2e || M[p] == 0x3e || M[p] == 0x26 || M[p] == 0x36) ;  /* segments: flat */
        else break;
    }
    b = M[p++];
    w = b & 1;
    x->size = w ? opsize : 1;
    x->raw[0] = b;
    x->raw[1] = M[p];
    if (b < 0x40 && (b & 7) < 6) {
        x->op = O_ALU; x->sub = b >> 3;
        if ((b & 7) < 4) p = rm_reg(x, p, b >> 1 & 1);
        else { x->dk = REG; x->dr = AX; p = imm(x, p, x->size); }
    } else if (b >= 0x40 && b < 0x50) {
        x->op = b < 0x48 ? O_INC : O_DEC; x->dk = REG; x->dr = b & 7; x->size = opsize;
    } else if (b >= 0x50 && b < 0x58) { x->op = O_PUSH; x->sk = REG; x->sr = b & 7; x->size = 4; }
    else if (b >= 0x58 && b < 0x60) { x->op = O_POP; x->dk = REG; x->dr = b & 7; x->size = 4; }
    else if (b == 0x68 || b == 0x6a) { x->op = O_PUSH; p = imm(x, p, b == 0x6a ? 1 : 4); x->size = 4; }
    else if (b == 0x69 || b == 0x6b) {
        x->op = O_IMUL2; x->size = opsize; p = rm_reg(x, p, 1); x->rep = 1;
        x->imm = b == 0x6b ? (u32)(int8_t)M[p] : opsize == 2 ? (u32)(int16_t)RD(u16, p) : RD(u32, p);
        p += b == 0x6b ? 1 : opsize;
    } else if ((b & 0xf0) == 0x70) { x->op = O_JCC; x->sub = b & 15; x->imm = (u32)(int8_t)M[p]; p++; x->imm += p; }
    else if (b == 0x80 || b == 0x81 || b == 0x83) {
        x->op = O_ALU; x->sub = M[p] >> 3 & 7; x->dr = M[p] & 7;
        p = modrm(x, p, &mem); x->dk = mem ? MEM : REG;
        p = imm(x, p, b == 0x81 ? opsize : 1);
    } else if (b == 0x84 || b == 0x85) { x->op = O_TEST; p = rm_reg(x, p, 0); }
    else if (b == 0x86 || b == 0x87) { x->op = O_XCHG; p = rm_reg(x, p, 0); }
    else if (b >= 0x88 && b <= 0x8b) { x->op = O_MOV; p = rm_reg(x, p, b >> 1 & 1); }
    else if (b == 0x8d) { x->op = O_LEA; x->size = 4; p = rm_reg(x, p, 1); }
    else if (b == 0x8f) { x->op = O_POP; x->size = 4; p = modrm(x, p, &mem); x->dk = mem ? MEM : REG; }
    else if (b == 0x90) x->op = O_NOP;
    else if (b > 0x90 && b < 0x98) { x->op = O_XCHG; x->size = opsize; x->dk = x->sk = REG; x->dr = b & 7; x->sr = AX; }
    else if (b == 0x98) { x->op = opsize == 2 ? O_CBW : O_CWDE; }
    else if (b == 0x99) { x->op = opsize == 2 ? O_CWD : O_CDQ; }
    else if (b == 0x9e) x->op = O_SAHF;
    else if (b >= 0xa0 && b <= 0xa3) {
        x->op = O_MOV; x->disp = RD(u32, p); p += 4;
        if (b < 0xa2) { x->dk = REG; x->dr = AX; x->sk = MEM; } else { x->dk = MEM; x->sk = REG; x->sr = AX; }
    } else if (b >= 0xa4 && b <= 0xaf && b != 0xa8 && b != 0xa9) { x->op = O_STRING; x->sub = b & 0xfe; }
    else if (b == 0xa8 || b == 0xa9) { x->op = O_TEST; x->dk = REG; x->dr = AX; p = imm(x, p, x->size); }
    else if (b >= 0xb0 && b < 0xb8) { x->op = O_MOV; x->size = 1; x->dk = REG; x->dr = b & 7; p = imm(x, p, 1); }
    else if (b >= 0xb8 && b < 0xc0) { x->op = O_MOV; x->size = opsize; x->dk = REG; x->dr = b & 7; p = imm(x, p, opsize); }
    else if (b == 0xc0 || b == 0xc1 || (b >= 0xd0 && b <= 0xd3)) {
        x->op = O_SHIFT; x->sub = M[p] >> 3 & 7; x->dr = M[p] & 7;
        p = modrm(x, p, &mem); x->dk = mem ? MEM : REG;
        if (b < 0xd0) x->imm = M[p++] & 31; else if (b < 0xd2) x->imm = 1; else x->count_cl = 1;
    } else if (b == 0xc2) { x->op = O_RET; x->imm = RD(u16, p); p += 2; }
    else if (b == 0xc3) x->op = O_RET;
    else if (b == 0xc6 || b == 0xc7) {
        x->op = O_MOV; x->dr = M[p] & 7; p = modrm(x, p, &mem); x->dk = mem ? MEM : REG; p = imm(x, p, x->size);
    } else if (b == 0xc9) x->op = O_LEAVE;
    else if (b == 0xcd) { x->op = O_INT; x->imm = M[p++]; }
    else if (b >= 0xd8 && b <= 0xdf) { x->op = O_X87; p = modrm(x, p, &mem); x->dk = mem ? MEM : NONE; }
    else if (b == 0xe3) { x->op = O_JECXZ; x->imm = (u32)(int8_t)M[p]; p++; x->imm += p; }
    else if (b == 0xe8) { x->op = O_CALL; x->imm = RD(u32, p); p += 4; x->imm += p; }
    else if (b == 0xe9) { x->op = O_JMP; x->imm = RD(u32, p); p += 4; x->imm += p; }
    else if (b == 0xeb) { x->op = O_JMP; x->imm = (u32)(int8_t)M[p]; p++; x->imm += p; }
    else if (b == 0xf4) x->op = O_HLT;
    else if (b == 0xf5) x->op = O_CMC;
    else if (b == 0xf8) x->op = O_CLC;
    else if (b == 0xf9) x->op = O_STC;
    else if (b == 0xfc) x->op = O_CLD;
    else if (b == 0xf6 || b == 0xf7) {
        static const u8 ops[8] = { O_TEST, O_TEST, O_NOT, O_NEG, O_MUL, O_IMUL1, O_DIV, O_IDIV };
        x->sub = M[p] >> 3 & 7; x->op = ops[x->sub]; x->dr = x->sr = M[p] & 7;
        p = modrm(x, p, &mem);
        if (x->sub < 4) { x->dk = mem ? MEM : REG; if (x->sub < 2) p = imm(x, p, x->size); }
        else x->sk = mem ? MEM : REG;
    } else if (b == 0xfe || b == 0xff) {
        static const u8 ops[8] = { O_INC, O_DEC, O_CALLI, O_BAD, O_JMPI, O_BAD, O_PUSH, O_BAD };
        x->sub = M[p] >> 3 & 7; x->op = ops[x->sub]; x->dr = x->sr = M[p] & 7;
        p = modrm(x, p, &mem);
        if (x->sub < 2) x->dk = mem ? MEM : REG; else { x->sk = mem ? MEM : REG; x->size = 4; }
    } else if (b == 0x0f) {
        b = M[p++];
        x->raw[1] = b;
        x->size = opsize;
        if ((b & 0xf0) == 0x40) { x->op = O_CMOV; x->sub = b & 15; p = rm_reg(x, p, 1); }
        else if ((b & 0xf0) == 0x80) { x->op = O_JCC; x->sub = b & 15; x->imm = RD(u32, p); p += 4; x->imm += p; }
        else if ((b & 0xf0) == 0x90) { x->op = O_SETCC; x->sub = b & 15; x->size = 1; x->dr = M[p] & 7; p = modrm(x, p, &mem); x->dk = mem ? MEM : REG; }
        else if (b == 0x1f || b == 0x0d) { x->op = O_NOP; p = modrm(x, p, &mem); }
        else if (b == 0x31) x->op = O_RDTSC;
        else if (b == 0xaf) { x->op = O_IMUL2; p = rm_reg(x, p, 1); }
        else if (b == 0xb6 || b == 0xb7 || b == 0xbe || b == 0xbf) {
            x->op = b < 0xb8 ? O_MOVZX : O_MOVSX; p = rm_reg(x, p, 1); x->sub = b & 1 ? 2 : 1;      /* the source's size */
        } else if (b == 0xa3 || b == 0xab || b == 0xb3 || b == 0xbb) { x->op = O_BT; x->sub = b >> 3 & 3; p = rm_reg(x, p, 0); }
        else if (b == 0xba) { x->op = O_BT; x->sub = M[p] >> 3 & 3; x->dr = M[p] & 7; p = modrm(x, p, &mem); x->dk = mem ? MEM : REG; p = imm(x, p, 1); }
        else if (b == 0xa4 || b == 0xa5 || b == 0xac || b == 0xad) {
            x->op = b < 0xa8 ? O_SHLD : O_SHRD; p = rm_reg(x, p, 0);
            if (b & 1) x->count_cl = 1; else x->imm = M[p++] & 31;
        } else if (b == 0xbc || b == 0xbd) { x->op = b == 0xbc ? O_BSF : O_BSR; p = rm_reg(x, p, 1); }
        else if (b >= 0xc8) { x->op = O_BSWAP; x->dk = REG; x->dr = b & 7; }
    }
    if (x->op == O_BAD) die("not an instruction this program knows", at);
    x->len = (u8)(p - at);
    /* Appendix C */
    {
        int dm = x->dk == MEM, sm = x->sk == MEM, u = 1;
        switch (x->op) {
        case O_ALU: u = x->sub == CMP ? 1 + (dm || sm) : dm ? 4 : 1 + sm + (x->sub == ADC || x->sub == SBB); break;
        case O_TEST: u = 1 + (dm || sm); break;
        case O_MOV: u = dm ? 2 : 1; break;
        case O_INC: case O_DEC: case O_NOT: case O_NEG: case O_SHIFT: u = dm ? 4 : 1; break;
        case O_SHLD: case O_SHRD: u = dm ? 4 : 2; break;
        case O_MUL: case O_IMUL1: u = 3 + sm; break;
        case O_IMUL2: u = 1 + sm; break;
        case O_DIV: case O_IDIV: u = 4; break;
        case O_PUSH: u = sm ? 4 : 3; break;
        case O_POP: u = dm ? 0 : x->dr == SP ? 3 : 2; break;
        case O_JMPI: u = 1 + sm; break;
        case O_JECXZ: u = 2; break;
        case O_CALL: case O_RET: u = 4; break;
        case O_LEAVE: u = 3; break;
        case O_CMOV: u = 2 + sm; break;
        case O_SETCC: u = dm ? 3 : 1; break;
        case O_BSF: case O_BSR: u = 2 + sm; break;
        case O_BT: u = !dm ? 1 : x->sk == REG ? 0 : x->sub ? 4 : 2; break;
        case O_XCHG: u = dm ? 0 : 3; break;
        case O_BSWAP: u = 2; break;
        case O_CALLI: case O_STRING: case O_INT: case O_RDTSC: case O_HLT: u = 0; break;
        case O_CLD: u = 4; break;
        case O_X87: u = 2; break;
        default: break;
        }
        x->uops = (u8)u;
    }
}

/* ---- the clock model ---- */

#define ROB 40
#define RS 20
#define STORES 12               /* assumed */
#define L2_CLOCKS 4             /* beyond a hit in the first cache */
#define MEM_CLOCKS 34
#define WALK_CLOCKS 10          /* assumed */
#define DIV_CLOCKS 37           /* assumed */
#define FRONT 5                 /* stages from the fetch to the decoders' output (figure 2-3: IFU0 to ID1) */

typedef struct { u32 tag; u32 used; } Way;
static Way l1i[64][4], l1d[128][2], l2[2048][4], tlb[16][4];
static u32 tick;

static int cached(Way *set, int ways, u32 tag)
{
    int w, v = 0;
    for (w = 0; w < ways; w++) {
        if (set[w].tag == tag) { set[w].used = ++tick; return 1; }
        if (set[w].used < set[v].used) v = w;
    }
    set[v].tag = tag;
    set[v].used = ++tick;
    return 0;
}

static int line_clocks(u32 line) { return cached(l2[line & 2047], 4, line) ? L2_CLOCKS : MEM_CLOCKS; }

static struct { u32 tag, used, target; u8 hist, count[16]; } btb[128][4];
static u32 rsb[16];
static unsigned rsb_top;

/* What the front end makes of a branch: 0 guessed right by the buffer, 1 right but found only by the decoder, 2 wrong. */
static int branch(u32 at, u32 end, int cond, int taken, u32 target, int is_call, int is_ret)
{
    u32 set = end >> 4 & 127;       /* the entry belongs to the branch's last byte (assumed) */
    int w, v = 0, hit, guess, r;
    for (w = 0; w < 4; w++) {
        if (btb[set][w].tag == end) break;
        if (btb[set][w].used < btb[set][v].used) v = w;
    }
    hit = w < 4;
    guess = !cond ? 1 : hit ? btb[set][w].count[btb[set][w].hist] >= 2 : target <= at;
    if (guess != taken) r = 2;
    else if (!taken) r = 0;
    else if (is_ret) r = rsb[(rsb_top - 1) & 15] == target ? (hit ? 0 : 1) : 2;
    else if (hit) r = btb[set][w].target == target ? 0 : 2;
    else r = cond || is_call < 2 ? 1 : 2;       /* an indirect branch without an entry is a wrong guess */
    if (is_call) rsb[rsb_top++ & 15] = end;
    if (is_ret) rsb_top--;
    /* "Once the branch is executed, the BTB is updated" (p. 2-9). One not taken and guessed so is as well off without an
     * entry (the Pentium's rule, p. 2-3; for this processor assumed). */
    if (!hit && (taken || r == 2)) {
        w = v;
        memset(&btb[set][w], 0, sizeof btb[set][w]);
        memset(btb[set][w].count, 2, 16);
        btb[set][w].tag = end;
        hit = 1;
    }
    if (hit) {
        u8 *c = &btb[set][w].count[btb[set][w].hist];
        if (cond) {
            if (taken && *c < 3) ++*c;
            if (!taken && *c > 0) --*c;
            btb[set][w].hist = (u8)((btb[set][w].hist << 1 | taken) & 15);
        }
        if (taken) btb[set][w].target = target;
        btb[set][w].used = ++tick;
    }
    return r;
}

static u64 block_at;            /* when the current 16 bytes reach the decoders */
static u32 block;               /* their address / 16 */
static u64 block_used;          /* the clock their first instruction was decoded */
static u64 dec_clock;           /* the current decode group's clock */
static int dec_n, dec_seq;      /* instructions in it; 1: this instruction needs a new group */

static u64 al_clock;            /* renaming: the clock, micro-ops and old registers read in it */
static int al_n, al_old;
static u64 rob[ROB], rs[RS];
static unsigned rob_i;
static u64 ret_clock;           /* retirement: the clock and the micro-ops in it */
static int ret_n;
static u64 total_stall;

static struct { u64 ready, retired; u8 part, clean; } reg[8];   /* part: 1 low, 2 high byte, 4 word written last */
static u64 fl_ready, cf_ready, fl_retired;
static int cf_stale;            /* the flags were last written by INC or DEC, which leave CF */

#define HORIZON 4096
static u8 port[5][HORIZON];     /* busy marks, by clock modulo HORIZON; cleared as the time moves on */
static u64 port_from;
static u64 div_free;

static struct { u32 a; u8 n; u64 sta, std, commit; } st[16];
static unsigned st_i;
static u64 st_commit, st_addr;  /* the last store's commit; the latest dispatch of a store's address */

static Insn *cur;

/* Forget the marks before clock 'to'; no micro-op can still go there, for only 40 are under way. */
static void ports_forward(u64 to)
{
    u64 c;
    int i;
    if (to - port_from >= HORIZON)
        memset(port, 0, sizeof port);
    else
        for (c = port_from; c < to; c++)
            for (i = 0; i < 5; i++) port[i][c % HORIZON] = 0;
    port_from = to;
}

static u64 dispatch(int p, u64 at)
{
    if (at < port_from) at = port_from;
    if (at > port_from + HORIZON - 512) ports_forward(at - HORIZON / 2);
    if (p == 0) {               /* an operation either integer unit can do */
        while (port[0][at % HORIZON] && port[1][at % HORIZON]) at++;
        port[port[0][at % HORIZON] ? 1 : 0][at % HORIZON] = 1;
    } else {
        int q = p == 5 ? 0 : p;     /* 5: port 0 alone (shift, LEA, multiply) */
        while (port[q][at % HORIZON]) at++;
        port[q][at % HORIZON] = 1;
    }
    return at;
}

/* One micro-op through renaming; old: registers it reads from the register file. Returns the clock it is renamed. */
static u64 rename_uop(int old, u64 not_before)
{
    u64 at = dec_clock + 1;
    int i, slot = 0;
    if (at < not_before) at = not_before;
    if (at <= rob[rob_i % ROB]) at = rob[rob_i % ROB] + 1;
    for (i = 1; i < RS; i++) if (rs[i] < rs[slot]) slot = i;
    if (at <= rs[slot]) at = rs[slot] + 1;
    if (at > al_clock) al_clock = at, al_n = al_old = 0;
    if (al_n == 3 || al_old + old > 2) al_clock++, al_n = al_old = 0;
    al_n++;
    al_old += old;
    rs[slot] = al_clock + 1000000;          /* until the caller knows the dispatch (rs_leave) */
    return al_clock;
}

static void rs_leave(u64 at)
{
    int i;
    for (i = 0; i < RS; i++) if (rs[i] >= al_clock + 1000000) { rs[i] = at; return; }
}

static u64 retire(u64 done, int first)
{
    u64 at = done + 1;
    if (at < ret_clock) at = ret_clock;
    if (at > ret_clock) ret_clock = at, ret_n = 0;
    if (ret_n == 3 || (first && ret_n)) ret_clock++, ret_n = 0;
    ret_n++;
    rob[rob_i++ % ROB] = ret_clock;
    if (cur) cur->nuops++;
    return ret_clock;
}

/* A micro-op on unit p with its operands ready at 'ready': its result's clock; *r its retirement. */
static u64 uop(int p, int latency, u64 ready, int old, u64 not_before, u64 *r)
{
    u64 at = rename_uop(old, not_before) + 2, done;
    if (at < ready) at = ready;
    if (p == 6) {                           /* the divider, not pipelined */
        if (at < div_free) at = div_free;
        at = dispatch(5, at);
        div_free = at + latency;
    } else
        at = dispatch(p, at);
    rs_leave(at);
    done = at + latency;
    *r = retire(done, 0);
    return done;
}

/* The clock the register's value can be used, and what reading it costs the renamer. */
static u64 use(int r, int size, int high, int *old, u64 *not_before)
{
    int p = reg[r].part, wide = 0;
    if (p && !reg[r].clean) wide = size == 4 ? 1 : size == 2 ? p != 4 : p == 4 ? 0 : (high ? p == 1 : p == 2);
    if (size == 1 && !high && p == 2) wide = 0;     /* AL after a write of AH: its own older value */
    if (size == 1 && high && p == 1) wide = 0;
    if (wide && reg[r].retired >= dec_clock + 1) {
        if (reg[r].retired + 1 > *not_before) *not_before = reg[r].retired + 1;
        if (al_clock + 7 > *not_before) *not_before = al_clock + 7;     /* at least 7 clocks (p. 3-7) */
        cur->stall++;
        total_stall++;
    }
    if (reg[r].retired < al_clock) ++*old;
    return reg[r].ready;
}

static void set(int r, int size, int high, u64 ready, u64 retired, int cleared)
{
    if (size == 4) reg[r].part = 0, reg[r].clean = (u8)cleared;
    else {
        int p = size == 2 ? 4 : high ? 2 : 1;
        if (reg[r].clean && size == 1 && high) reg[r].clean = 0;
        reg[r].part = (u8)p;
    }
    reg[r].ready = ready;
    reg[r].retired = retired;
}

static u64 data_miss(u32 a)
{
    u32 line = a >> 5, page = a >> 12;
    u64 extra = 0;
    if (!cached(tlb[page & 15], 4, page)) extra += WALK_CLOCKS;
    if (!cached(l1d[line & 127], 2, line)) { extra += line_clocks(line); cur->dmiss++; }
    return extra;
}

static u64 load(u32 a, int n, u64 ready, int old, u64 not_before, u64 *r)
{
    u64 at = rename_uop(old, not_before) + 2, done = 0;
    int i;
    if (at < ready) at = ready;
    /* A load may start in the clock of the store that it reads (table 2-1, notes 2 and 3). Assumed: it waits until the
     * addresses of all stores before it are known. */
    if (at + 1 < st_addr) at = st_addr - 1;
    for (i = 1; i <= 16; i++) {
        unsigned k = (st_i - i) & 15;
        if (!st[k].n || st[k].commit <= at) continue;
        if (a < st[k].a + st[k].n && st[k].a < a + n) {
            if (a == st[k].a && n <= st[k].n) {
                at = dispatch(2, at);
                done = (at + 1 > st[k].std ? at + 1 : st[k].std) + 2;
            } else {                        /* other size or place: wait until the store has reached the cache */
                at = st[k].commit + 1;
                cur->stall++;
                total_stall++;
            }
            break;
        }
    }
    if (!done) {
        u64 miss = data_miss(a);
        at = dispatch(2, at);
        done = at + 3 + miss;
        if (((a ^ (a + n - 1)) >> 5) != 0) done += 9;   /* across two lines: 9 to 12 clocks (p. 3-11) */
    }
    rs_leave(at);
    *r = retire(done, 0);
    return done;
}

static void store(u32 a, int n, u64 addr_ready, u64 data_ready, int old_a, int old_d, u64 not_before)
{
    u64 r, sta, std;
    unsigned k = st_i & 15, last = (st_i - STORES) & 15;
    if (st[last].n && st[last].commit > al_clock && st[last].commit > not_before) not_before = st[last].commit;
    sta = uop(3, 1, addr_ready, old_a, not_before, &r);
    std = uop(4, 1, data_ready, old_d, 0, &r);
    if (sta > st_addr) st_addr = sta;
    st_commit = (st_commit > r ? st_commit : r) + 1 + data_miss(a);
    st[k].a = a; st[k].n = (u8)n; st[k].sta = sta; st[k].std = std; st[k].commit = st_commit;
    st_i++;
}

static void fetch(u32 at, Insn *x)
{
    u32 last = (at + x->len - 1) >> 4;
    u64 c;
    while (block != last) {
        u64 next = block_at + 1;
        block++;
        if (block_used > next) next = block_used;       /* two blocks are held (figure 2-4) */
        if (!(block & 1)) {
            u32 line = block >> 1;
            if (!cached(l1i[line & 63], 4, line)) { next += line_clocks(line); x->imiss++; }
        }
        block_at = next;
        block_used = 0;
    }
    c = dec_clock;
    if (dec_seq || dec_n == 3 || (dec_n && (x->uops != 1 || x->len > 7))) c++, dec_n = 0;
    if (c < block_at) c = block_at, dec_n = 0;
    if (c < al_clock - (al_clock > 2 ? 2 : al_clock)) c = al_clock - 2, dec_n = 0;    /* the queue between them is short */
    dec_clock = c;
    if (!block_used) block_used = c;
    dec_seq = x->len > 7 || x->uops == 0;
    dec_n++;
}

/* The code goes on at 'target': as guessed (how 0), found by the decoder (1), or after a wrong guess (2) at 'done'. */
static void redirect(u32 target, int how, u64 done)
{
    u32 line = target >> 5;
    u64 at = how == 0 ? block_at + 2 : how == 1 ? dec_clock + 6 : done + 1 + FRONT;
    if (how == 0 && at < block_used) at = block_used;
    if (!cached(l1i[line & 63], 4, line)) { at += line_clocks(line); cur->imiss++; }
    block = target >> 4;
    block_at = at;
    block_used = 0;
    dec_seq = 1;
}

/* ---- running ---- */

static u32 ea(const Insn *x)
{
    u32 a = x->disp;
    if (x->base >= 0) a += R[x->base];
    if (x->index >= 0) a += R[x->index] << x->scale;
    return a;
}

static u32 getr(int r, int size) { return size == 4 ? R[r] : size == 2 ? R[r] & 0xffff : r < 4 ? R[r] & 0xff : R[r - 4] >> 8 & 0xff; }
static void putr(int r, int size, u32 v)
{
    if (size == 4) R[r] = v;
    else if (size == 2) R[r] = (R[r] & 0xffff0000u) | (v & 0xffff);
    else if (r < 4) R[r] = (R[r] & 0xffffff00u) | (v & 0xff);
    else R[r - 4] = (R[r - 4] & 0xffff00ffu) | (v & 0xff) << 8;
}
static u32 getm(u32 a, int size) { return size == 4 ? RD(u32, a) : size == 2 ? RD(u16, a) : RD(u8, a); }
static void putm(u32 a, int size, u32 v) { if (size == 4) RD(u32, a) = v; else if (size == 2) RD(u16, a) = (u16)v; else RD(u8, a) = (u8)v; }
static int32_t sx(u32 v, int size) { return size == 4 ? (int32_t)v : size == 2 ? (int16_t)v : (int8_t)v; }

static int cond(int c)
{
    int z = fres == 0, s = fres < 0, r;
    switch (c >> 1) {
    case 0: r = of; break;
    case 1: r = cf; break;
    case 2: r = z; break;
    case 3: r = cf | z; break;
    case 4: r = s; break;
    case 5: r = !(__builtin_popcount(fres & 0xff) & 1); break;
    case 6: r = s != (int)of; break;
    default: r = z || s != (int)of; break;
    }
    return r ^ (c & 1);
}
static int reads_cf(int c) { return (c >> 1) == 1 || (c >> 1) == 3; }

static u32 alu(int op, u32 a, u32 b, int size)
{
    u32 bits = size * 8, mask = size == 4 ? 0xffffffffu : (1u << bits) - 1, r;
    u64 w;
    a &= mask; b &= mask;
    switch (op) {
    case ADD: case ADC:
        w = (u64)a + b + (op == ADC ? cf : 0); r = (u32)w & mask; cf = (u32)(w >> bits) & 1; of = ((a ^ r) & (b ^ r)) >> (bits - 1) & 1; break;
    case SUB: case CMP: case SBB:
        w = (u64)a - b - (op == SBB ? cf : 0); r = (u32)w & mask; cf = (u32)(w >> 63); of = ((a ^ b) & (a ^ r)) >> (bits - 1) & 1; break;
    case AND: r = a & b; cf = of = 0; break;
    case OR: r = a | b; cf = of = 0; break;
    default: r = a ^ b; cf = of = 0; break;
    }
    fres = sx(r, size);
    return r;
}

static u32 shift(int op, u32 a, unsigned n, int size)
{
    unsigned bits = size * 8;
    u32 mask = size == 4 ? 0xffffffffu : (1u << bits) - 1, r;
    a &= mask;
    if (!n) return a;
    switch (op) {
    case 0: n %= bits; r = n ? (a << n | a >> (bits - n)) & mask : a; cf = r & 1; of = (r >> (bits - 1) ^ cf) & 1; return r;
    case 1: n %= bits; r = n ? (a >> n | a << (bits - n)) & mask : a; cf = r >> (bits - 1) & 1; of = (r >> (bits - 1) ^ r >> (bits - 2)) & 1; return r;
    case 4: case 6: cf = n <= bits ? (u32)((u64)a << n >> bits) & 1 : 0; r = n >= bits ? 0 : a << n & mask; of = (r >> (bits - 1) ^ cf) & 1; break;
    case 5: cf = n <= bits ? (u32)((u64)a >> (n - 1)) & 1 : 0; r = n >= bits ? 0 : a >> n; of = a >> (bits - 1) & 1; break;
    case 7: { int32_t s = sx(a, size); cf = (u32)((int64_t)s >> (n - 1)) & 1; r = (u32)((int64_t)s >> n) & mask; of = 0; break; }
    default: die("rotate through carry", pc); return 0;
    }
    fres = sx(r, size);
    return r;
}

/* The few x87 forms of the printed rates, on the host's long double. */
static long double fst[8];
static unsigned ftop;
static u16 fcw = 0x37f, fsw;
#define ST(i) fst[(ftop + (i)) & 7]
static void fpush(long double v) { ftop--; ST(0) = v; }
static long double arith(int op, long double a, long double b)
{
    switch (op) {
    case 0: return a + b;
    case 1: return a * b;
    case 4: return a - b;
    case 5: return b - a;
    case 6: return a / b;
    default: return b / a;
    }
}
static void fcompare(long double a, long double b) { fsw = (u16)((fsw & ~0x4700) | (a < b ? 0x100 : a == b ? 0x4000 : a > b ? 0 : 0x4500)); }
static void x87(const Insn *x, u32 a)
{
    u8 b = x->raw[0], m = x->raw[1], op = m >> 3 & 7;
    if (x->dk == MEM) {
        long double v = 0;
        switch (b) {
        case 0xd8: v = RD(float, a); goto ar;
        case 0xdc: v = RD(double, a); goto ar;
        case 0xda: v = RD(int32_t, a); goto ar;
        case 0xde: v = RD(int16_t, a);
        ar:
            if (op == 2 || op == 3) { fcompare(ST(0), v); if (op == 3) ftop++; } else ST(0) = arith(op, ST(0), v);
            return;
        case 0xd9:
            if (op == 0) { fpush(RD(float, a)); return; }
            if (op == 2 || op == 3) { RD(float, a) = (float)ST(0); if (op == 3) ftop++; return; }
            if (op == 5) { fcw = RD(u16, a); return; }
            if (op == 7) { RD(u16, a) = fcw; return; }
            break;
        case 0xdb:
            if (op == 0) { fpush(RD(int32_t, a)); return; }
            if (op == 2 || op == 3) { RD(int32_t, a) = (int32_t)((fcw >> 10 & 3) == 3 ? ST(0) : __builtin_rintl(ST(0))); if (op == 3) ftop++; return; }
            if (op == 5) { long double v2 = 0; memcpy(&v2, M + a, 10); fpush(v2); return; }
            if (op == 7) { memcpy(M + a, &ST(0), 10); ftop++; return; }
            break;
        case 0xdd:
            if (op == 0) { fpush(RD(double, a)); return; }
            if (op == 2 || op == 3) { RD(double, a) = (double)ST(0); if (op == 3) ftop++; return; }
            break;
        case 0xdf:
            if (op == 5) { fpush(RD(int64_t, a)); return; }
            if (op == 7) { RD(int64_t, a) = (int64_t)((fcw >> 10 & 3) == 3 ? ST(0) : __builtin_rintl(ST(0))); ftop++; return; }
            break;
        }
    } else {
        int i = m & 7;
        if (b == 0xd8 && op != 2 && op != 3) { ST(0) = arith(op, ST(0), ST(i)); return; }
        if (b == 0xdc || b == 0xde) {       /* the reversed forms change places here */
            if (b == 0xde && m == 0xd9) { fcompare(ST(0), ST(1)); ftop += 2; return; }
            if (op != 2 && op != 3) { ST(i) = arith(op, ST(0), ST(i)); if (op >= 4) { } if (b == 0xde) ftop++; return; }
        }
        if (b == 0xd9 && m < 0xc8) { fpush(ST(i)); return; }
        if (b == 0xd9 && m >= 0xc8 && m < 0xd0) { long double t = ST(0); ST(0) = ST(i); ST(i) = t; return; }
        if (b == 0xd9 && m == 0xe8) { fpush(1); return; }
        if (b == 0xd9 && m == 0xee) { fpush(0); return; }
        if (b == 0xd9 && m == 0xe0) { ST(0) = -ST(0); return; }
        if (b == 0xdd && (op == 2 || op == 3)) { ST(i) = ST(0); if (op == 3) ftop++; return; }
        if (b == 0xdf && m == 0xe0) { putr(AX, 2, (u16)((fsw & ~0x3800) | (ftop & 7) << 11)); return; }
        if ((b == 0xdb || b == 0xdf) && (op == 5 || op == 6)) {
            long double p = ST(0), q = ST(i);
            cf = p < q; fres = p == q ? 0 : 1; of = 0;
            if (b == 0xdf) ftop++;
            return;
        }
    }
    die("an x87 instruction this program does not know", pc);
}

static u32 count_sp;            /* with -f: the stack pointer behind the function's return, 0 outside */
static int counting;
static u64 c_insns, c_start, c_clocks;

static void linux_call(void)
{
    static const int fds[3] = { 0, 1, 2 };
    switch (R[AX]) {
    case 1: case 252: return;
    case 3: R[AX] = (u32)read(fds[R[BX] % 3], M + R[CX], R[DX]); return;
    case 4: R[AX] = (u32)write(fds[R[BX] % 3], M + R[CX], R[DX]); return;
    case 45: if (R[BX]) brk_now = R[BX]; R[AX] = brk_now; return;
    default: fprintf(stderr, "p6sim: system call %u\n", R[AX]); exit(3);
    }
}

#define RB(r, size) ((size) == 1 ? (r) & 3 : (r))
#define HI(r, size) ((size) == 1 && (r) > 3)

int main(int argc, char **argv)
{
    const char *fn = 0, *out = 0;
    u32 fn_at = 0, sp;
    Elf32_Ehdr *eh;
    u8 *file;
    long size;
    int i, k;
    u64 insns = 0;
    FILE *f;

    while ((i = getopt(argc, argv, "+f:o:n")) != -1)
        switch (i) {
        case 'f': fn = optarg; break;
        case 'o': out = optarg; break;
        case 'n': model = 0; break;
        default: return 2;
        }
    if (optind >= argc || !(f = fopen(argv[optind], "rb"))) { fprintf(stderr, "p6sim: no program\n"); return 2; }
    fseek(f, 0, SEEK_END);
    size = ftell(f);
    rewind(f);
    file = malloc(size);
    if (fread(file, 1, size, f) != (size_t)size) return 2;
    fclose(f);
    M = mmap(0, (1ul << 32) + 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    eh = (Elf32_Ehdr *)file;
    if (M == MAP_FAILED || memcmp(eh->e_ident, ELFMAG, 4) || eh->e_machine != EM_386 || eh->e_type != ET_EXEC) {
        fprintf(stderr, "p6sim: not a static 32-bit program\n");
        return 2;
    }
    text_lo = ~0u;
    for (i = 0; i < eh->e_phnum; i++) {
        Elf32_Phdr *p = (Elf32_Phdr *)(file + eh->e_phoff) + i;
        if (p->p_type != PT_LOAD) continue;
        memcpy(M + p->p_vaddr, file + p->p_offset, p->p_filesz);
        if (p->p_vaddr + p->p_memsz > brk_now) brk_now = p->p_vaddr + p->p_memsz;
        if (p->p_flags & PF_X) {
            if (p->p_vaddr < text_lo) text_lo = p->p_vaddr;
            if (p->p_vaddr + p->p_memsz > text_hi) text_hi = p->p_vaddr + p->p_memsz;
        }
    }
    brk_now = (brk_now + 4095) & ~4095u;
    if (fn)
        for (i = 0; i < eh->e_shnum; i++) {
            Elf32_Shdr *s = (Elf32_Shdr *)(file + eh->e_shoff) + i, *str = (Elf32_Shdr *)(file + eh->e_shoff) + s->sh_link;
            Elf32_Sym *y = (Elf32_Sym *)(file + s->sh_offset);
            if (s->sh_type != SHT_SYMTAB) continue;
            for (k = 0; k < (int)(s->sh_size / sizeof *y); k++)
                if (!strcmp((char *)file + str->sh_offset + y[k].st_name, fn)) fn_at = y[k].st_value;
        }
    if (fn && !fn_at) { fprintf(stderr, "p6sim: no function %s\n", fn); return 2; }
    code = calloc(text_hi - text_lo, sizeof *code);

    /* the stack as Linux starts a program: argc, argv, no environment */
    sp = 0xbffff000u;
    {
        u32 at[64];
        int n = argc - optind;
        for (i = 0; i < n && i < 60; i++) { sp -= (u32)strlen(argv[optind + i]) + 1; strcpy((char *)M + sp, argv[optind + i]); at[i] = sp; }
        sp = (sp & ~15u) - 16;
        sp -= 4; sp -= 4;               /* auxiliary vector, environment: empty */
        for (i = n; i >= 0; i--) { sp -= 4; RD(u32, sp) = i == n ? 0 : at[i]; }
        sp -= 4;
        RD(u32, sp) = (u32)n;
    }
    R[SP] = sp;
    pc = eh->e_entry;
    counting = !fn;

    for (;;) {
        Insn *x;
        u32 a = 0, next, v, w;
        u32 kept[5];
        int taken = 0;
        if (pc - text_lo >= text_hi - text_lo) { fprintf(stderr, "p6sim: outside the text: %08x after %llu instructions\n", pc, (unsigned long long)insns); return 3; }
        x = &code[pc - text_lo];
        if (!x->len) decode(x, pc);
        if (fn && pc == fn_at && !counting) { counting = 1; count_sp = R[SP]; c_start = ret_clock; }
        next = pc + x->len;
        if (x->dk == MEM || x->sk == MEM) a = ea(x);
        insns++;

#define DST() (x->dk == REG ? getr(x->dr, x->size) : getm(a, x->size))
#define SRC() (x->sk == IMM ? x->imm : x->sk == REG ? getr(x->sr, x->size) : getm(a, x->size))
#define PUT(val) do { u32 v_ = (val); if (x->dk == REG) putr(x->dr, x->size, v_); else putm(a, x->size, v_); } while (0)

        /* the timing reads the registers' numbers and the address only, so it can come first; branches follow below */
        cur = x;
        kept[0] = x->nuops, kept[1] = x->wrong, kept[2] = x->imiss, kept[3] = x->dmiss, kept[4] = x->stall;
        if (model && x->op != O_NOP) {
            u64 r = 0, nb = 0, ra = 0, rdata = 0, rs1 = 0, done = 0, before = ret_clock;
            int oa = 0, o1 = 0;
            fetch(pc, x);
            if (x->dk == MEM || x->sk == MEM || x->op == O_LEA) {
                if (x->base >= 0) ra = use(x->base, 4, 0, &oa, &nb);
                if (x->index >= 0) { u64 t = use(x->index, 4, 0, &oa, &nb); if (t > ra) ra = t; }
            }
#define USE(rr, sz) do { u64 t_ = use(RB(rr, sz), sz, HI(rr, sz), &o1, &nb); if (t_ > rs1) rs1 = t_; } while (0)
#define FLAGS(d, rt) (fl_ready = (d), fl_retired = (rt), cf_ready = (d), cf_stale = 0)
#define CFSTALL() do { if (cf_stale && fl_retired >= dec_clock + 1) { if (fl_retired + 1 > nb) nb = fl_retired + 1; x->stall++; total_stall++; } } while (0)
            switch (x->op) {
            case O_ALU: case O_TEST: {
                int same = x->op == O_ALU && x->dk == REG && x->sk == REG && x->dr == x->sr && (x->sub == XOR || x->sub == SUB);
                if (x->dk == REG) USE(x->dr, x->size);
                if (x->sk == REG && !same) USE(x->sr, x->size);
                if (x->op == O_ALU && (x->sub == ADC || x->sub == SBB)) { CFSTALL(); if (cf_ready > rs1) rs1 = cf_ready; }
                if (x->dk == MEM || x->sk == MEM) { rdata = load(a, x->size, ra, oa, nb, &r); nb = 0; if (rdata > rs1) rs1 = rdata; }
                done = uop(0, 1, rs1, o1, nb, &r);
                if (x->op == O_ALU && (x->sub == ADC || x->sub == SBB)) done = uop(0, 1, done, 0, 0, &r);
                FLAGS(done, r);
                if (x->op == O_ALU && x->sub != CMP) {
                    if (x->dk == REG) set(RB(x->dr, x->size), x->size, HI(x->dr, x->size), done, r, same);
                    else store(a, x->size, ra, done, oa, 0, 0);
                }
                break; }
            case O_MOV: case O_MOVZX: case O_MOVSX: {
                int ss = x->op == O_MOV ? x->size : x->sub;
                if (x->sk == REG) USE(x->sr, ss);
                if (x->dk == MEM) store(a, x->size, ra, rs1, oa, o1, nb);
                else {
                    done = x->sk == MEM ? load(a, ss, ra, oa, nb, &r) : uop(0, 1, rs1, o1, nb, &r);
                    set(RB(x->dr, x->size), x->size, HI(x->dr, x->size), done, r, 0);
                }
                break; }
            case O_LEA: done = uop(5, 1, ra, oa, nb, &r); set(x->dr, 4, 0, done, r, 0); break;
            case O_INC: case O_DEC: case O_NOT: case O_NEG: case O_SHIFT:
                if (x->dk == REG) USE(x->dr, x->size); else { rs1 = load(a, x->size, ra, oa, nb, &r); nb = 0; }
                if (x->op == O_SHIFT && x->count_cl) USE(CX, 1);
                done = uop(x->op == O_SHIFT ? 5 : 0, 1, rs1, o1, nb, &r);
                if (x->op == O_INC || x->op == O_DEC) { fl_ready = done; fl_retired = r; cf_stale = 1; }
                else if (x->op != O_NOT) FLAGS(done, r);
                if (x->dk == REG) set(RB(x->dr, x->size), x->size, HI(x->dr, x->size), done, r, 0); else store(a, x->size, ra, done, oa, 0, 0);
                break;
            case O_SHLD: case O_SHRD: case O_BT: case O_BSF: case O_BSR: case O_BSWAP:
                if (x->dk == REG && x->op != O_BSF && x->op != O_BSR) USE(x->dr, x->size);
                if (x->sk == REG) USE(x->sr, x->size);
                if (x->count_cl) USE(CX, 1);
                if (x->dk == MEM || x->sk == MEM) { rdata = load(a, x->size, ra, oa, nb, &r); nb = 0; if (rdata > rs1) rs1 = rdata; }
                done = uop(5, 1, rs1, o1, nb, &r);
                if (x->op != O_BT) done = uop(5, 1, done, 0, 0, &r);
                if (x->op != O_BSWAP) FLAGS(done, r);
                if (!(x->op == O_BT && !x->sub)) { if (x->dk == REG) set(x->dr, x->size, 0, done, r, 0); else store(a, x->size, ra, done, oa, 0, 0); }
                break;
            case O_MUL: case O_IMUL1: case O_IMUL2: case O_DIV: case O_IDIV:
                if (x->sk == REG) USE(x->sr, x->size);
                if (x->op == O_IMUL2 ? !x->rep : 1) USE(x->op == O_IMUL2 ? x->dr : AX, x->size);
                if (x->op == O_DIV || x->op == O_IDIV) USE(DX, x->size);
                if (x->sk == MEM) { rdata = load(a, x->size, ra, oa, nb, &r); nb = 0; if (rdata > rs1) rs1 = rdata; }
                if (x->op == O_DIV || x->op == O_IDIV) { done = uop(6, DIV_CLOCKS, rs1, o1, nb, &r); uop(0, 1, done, 0, 0, &r); done = uop(0, 1, done, 0, 0, &r); }
                else done = uop(5, 4, rs1, o1, nb, &r);
                if (x->op == O_MUL || x->op == O_IMUL1) { uop(0, 1, done, 0, 0, &r); done = uop(0, 1, done, 0, 0, &r); }
                FLAGS(done, r);
                if (x->op == O_IMUL2) set(x->dr, x->size, 0, done, r, 0);
                else { set(AX, 4, 0, done, r, 0); set(DX, 4, 0, done, r, 0); }
                break;
            case O_PUSH: case O_CALL: case O_CALLI: {
                int osp = 0;
                u64 rsp = use(SP, 4, 0, &osp, &nb);
                if (x->sk == REG) USE(x->sr, 4);
                if (x->sk == MEM) { rs1 = load(a, 4, ra, oa, nb, &r); nb = 0; }
                if (x->op == O_PUSH) store(R[SP] - 4, 4, rsp, rs1, osp, o1, nb); else store(R[SP] - 4, 4, rsp, 0, osp, 0, nb);
                done = uop(0, 1, rsp, 0, 0, &r);
                set(SP, 4, 0, done, r, 0);
                break; }
            case O_POP: case O_RET: case O_LEAVE: {
                int s = x->op == O_LEAVE ? BP : SP;
                u64 rsp = use(s, 4, 0, &oa, &nb);
                done = load(R[s], 4, rsp, oa, nb, &r);
                if (x->op == O_POP && x->dk == REG) set(x->dr, 4, 0, done, r, 0);
                if (x->op == O_LEAVE) set(BP, 4, 0, done, r, 0);
                rs1 = done;
                done = uop(0, 1, rsp, 0, 0, &r);
                if (x->op == O_LEAVE) done = uop(0, 1, done, 0, 0, &r);
                if (!(x->op == O_POP && x->dk == REG && x->dr == SP)) set(SP, 4, 0, done, r, 0);
                if (x->op == O_POP && x->dk == MEM) store(a, 4, ra, rs1, 0, 0, 0);
                break; }
            case O_CMOV: case O_SETCC:
                if (reads_cf(x->sub)) CFSTALL();
                if (x->op == O_CMOV) {
                    USE(x->dr, x->size);
                    if (x->sk == REG) USE(x->sr, x->size);
                    else { rdata = load(a, x->size, ra, oa, nb, &r); nb = 0; if (rdata > rs1) rs1 = rdata; }
                }
                if (fl_ready > rs1) rs1 = fl_ready;
                if (reads_cf(x->sub) && cf_ready > rs1) rs1 = cf_ready;
                done = uop(0, 1, rs1, o1, nb, &r);
                if (x->op == O_CMOV) { done = uop(0, 1, done, 0, 0, &r); set(x->dr, x->size, 0, done, r, 0); }
                else if (x->dk == REG) set(RB(x->dr, 1), 1, HI(x->dr, 1), done, r, 0);
                else store(a, 1, ra, done, oa, 0, 0);
                break;
            case O_CDQ: case O_CWD: USE(AX, 4); done = uop(0, 1, rs1, o1, nb, &r); set(DX, 4, 0, done, r, 0); break;
            case O_CWDE: case O_CBW: USE(AX, 2); done = uop(0, 1, rs1, o1, nb, &r); set(AX, 4, 0, done, r, 0); break;
            case O_XCHG:
                if (x->dk == MEM) { rs1 = load(a, x->size, ra, oa, nb, &r); store(a, x->size, ra, reg[RB(x->sr, x->size)].ready, 0, 0, 0); set(RB(x->sr, x->size), x->size, HI(x->sr, x->size), rs1, r, 0); break; }
                USE(x->dr, x->size); USE(x->sr, x->size);
                uop(0, 1, rs1, o1, nb, &r); uop(0, 1, rs1, 0, 0, &r); done = uop(0, 1, rs1 + 1, 0, 0, &r);
                set(RB(x->dr, x->size), x->size, HI(x->dr, x->size), done, r, 0); set(RB(x->sr, x->size), x->size, HI(x->sr, x->size), done, r, 0);
                break;
            case O_STRING: {            /* assumed: 12 micro-ops to start, then one element a clock */
                u32 n = x->rep ? R[CX] : 1, q;
                for (i = 0; i < 12; i++) done = uop(0, 1, 0, 0, 0, &r);
                for (q = 0; q < n * x->size; q += 32) { if ((x->sub & 0xfe) != 0xaa) done += data_miss(R[SI] + q); if (x->sub != 0xac) done += data_miss(R[DI] + q); }
                uop(0, (int)n, done, 0, 0, &r);
                done = r;
                set(DI, 4, 0, done, r, 0); set(SI, 4, 0, done, r, 0); set(CX, 4, 0, done, r, 0);
                break; }
            case O_JCC:
                if (reads_cf(x->sub)) CFSTALL();
                rs1 = fl_ready;
                if (reads_cf(x->sub) && cf_ready > rs1) rs1 = cf_ready;
                break;
            case O_JECXZ: USE(CX, 4); uop(0, 1, rs1, o1, nb, &r); break;
            case O_JMPI: if (x->sk == REG) USE(x->sr, 4); else rs1 = load(a, 4, ra, oa, nb, &r); break;
            case O_X87: uop(5, 3, 0, 0, 0, &r); uop(5, 3, 0, 0, 0, &r); break;
            case O_JMP: break;
            default: uop(0, 1, 0, 0, 0, &r); break;
            }
            /* the branches: guess, execute on port 1, and go on */
            if (x->op == O_JCC || x->op == O_JMP || x->op == O_JMPI || x->op == O_CALL || x->op == O_CALLI || x->op == O_RET || x->op == O_JECXZ) {
                u32 t = x->op == O_RET ? RD(u32, R[SP]) : x->op == O_JMPI || x->op == O_CALLI ? (x->sk == REG ? R[x->sr] : getm(a, 4)) : x->imm;
                int how;
                taken = x->op == O_JCC ? cond(x->sub) : x->op == O_JECXZ ? R[CX] == 0 : 1;
                how = branch(pc, next, x->op == O_JCC || x->op == O_JECXZ, taken, t, x->op == O_CALL ? 1 : x->op == O_CALLI ? 2 : x->op == O_JMPI ? 3 : 0, x->op == O_RET);
                if (x->op == O_JMPI) rsb_top--;     /* branch() took it for a call: no return address */
                done = uop(1, 1, rs1, 0, nb, &r);
                if (how == 2) x->wrong++;
                if (taken || how == 2) redirect(taken ? t : next, how, done);
            }
            x->clocks += counting ? ret_clock - before : 0;
        } else if (model)
            fetch(pc, x), uop(0, 0, 0, 0, 0, &(u64){ 0 });
        if (counting) c_insns++, x->n++;
        else x->nuops = kept[0], x->wrong = kept[1], x->imiss = kept[2], x->dmiss = kept[3], x->stall = kept[4];

        switch (x->op) {
        case O_ALU: v = alu(x->sub, DST(), SRC(), x->size); if (x->sub != CMP) PUT(v); break;
        case O_TEST: alu(AND, DST(), SRC(), x->size); break;
        case O_MOV: PUT(SRC()); break;
        case O_MOVZX: PUT(x->sk == REG ? getr(x->sr, x->sub) : getm(a, x->sub)); break;
        case O_MOVSX: PUT((u32)sx(x->sk == REG ? getr(x->sr, x->sub) : getm(a, x->sub), x->sub)); break;
        case O_LEA: R[x->dr] = ea(x); break;
        case O_INC: case O_DEC: { u32 c = cf; v = alu(x->op == O_INC ? ADD : SUB, DST(), 1, x->size); cf = c; PUT(v); break; }
        case O_NOT: PUT(~DST()); break;
        case O_NEG: v = DST(); PUT(alu(SUB, 0, v, x->size)); break;
        case O_MUL: case O_IMUL1:
            v = x->sk == REG ? getr(x->sr, x->size) : getm(a, x->size);
            if (x->size == 4) { u64 p = x->op == O_MUL ? (u64)R[AX] * v : (u64)((int64_t)(int32_t)R[AX] * (int32_t)v); R[AX] = (u32)p; R[DX] = (u32)(p >> 32); cf = of = x->op == O_MUL ? R[DX] != 0 : (int64_t)p != (int32_t)p; }
            else if (x->size == 2) { u32 p = x->op == O_MUL ? (R[AX] & 0xffff) * v : (u32)((int16_t)R[AX] * (int16_t)v); putr(AX, 2, p); putr(DX, 2, p >> 16); cf = of = (p >> 16) != 0; }
            else { putr(AX, 2, x->op == O_MUL ? (R[AX] & 0xff) * v : (u32)((int8_t)R[AX] * (int8_t)v)); cf = of = (R[AX] >> 8 & 0xff) != 0; }
            break;
        case O_IMUL2: v = x->sk == REG ? getr(x->sr, x->size) : getm(a, x->size); w = x->rep ? x->imm : getr(x->dr, x->size);
            { int64_t p = (int64_t)sx(v, x->size) * sx(w, x->size); putr(x->dr, x->size, (u32)p); cf = of = p != sx((u32)p, x->size); } break;
        case O_DIV: case O_IDIV:
            v = x->sk == REG ? getr(x->sr, x->size) : getm(a, x->size);
            if (!v) die("division by zero", pc);
            if (x->size == 4 && x->op == O_DIV) { u64 n = (u64)R[DX] << 32 | R[AX]; R[AX] = (u32)(n / v); R[DX] = (u32)(n % v); }
            else if (x->size == 4) { int64_t n = (int64_t)((u64)R[DX] << 32 | R[AX]); R[AX] = (u32)(n / (int32_t)v); R[DX] = (u32)(n % (int32_t)v); }
            else if (x->size == 2 && x->op == O_DIV) { u32 n = R[DX] << 16 | (R[AX] & 0xffff); putr(AX, 2, n / v); putr(DX, 2, n % v); }
            else if (x->size == 2) { int32_t n = (int32_t)(R[DX] << 16 | (R[AX] & 0xffff)); putr(AX, 2, (u32)(n / (int16_t)v)); putr(DX, 2, (u32)(n % (int16_t)v)); }
            else if (x->op == O_DIV) { u32 n = R[AX] & 0xffff; putr(AX, 2, (n % v) << 8 | n / v); }
            else die("IDIV of a byte", pc);
            break;
        case O_PUSH: v = SRC(); R[SP] -= 4; RD(u32, R[SP]) = v; break;
        case O_POP: v = RD(u32, R[SP]); R[SP] += 4; if (x->dk == REG) R[x->dr] = v; else RD(u32, ea(x)) = v; break;
        case O_SHIFT: v = x->count_cl ? R[CX] & 31 : x->imm; PUT(shift(x->sub, DST(), v, x->size)); break;
        case O_SHLD: case O_SHRD:
            v = x->count_cl ? R[CX] & 31 : x->imm;
            if (x->size != 4) die("SHLD of a word", pc);
            if (v) { u32 d = DST(), s = R[x->sr], q = x->op == O_SHLD ? d << v | s >> (32 - v) : d >> v | s << (32 - v); cf = x->op == O_SHLD ? d >> (32 - v) & 1 : d >> (v - 1) & 1; of = (q ^ d) >> 31; fres = (int32_t)q; PUT(q); }
            break;
        case O_JCC: if (cond(x->sub)) next = x->imm; break;
        case O_JECXZ: if (!R[CX]) next = x->imm; break;
        case O_JMP: next = x->imm; break;
        case O_JMPI: next = SRC(); break;
        case O_CALL: R[SP] -= 4; RD(u32, R[SP]) = next; next = x->imm; break;
        case O_CALLI: v = SRC(); R[SP] -= 4; RD(u32, R[SP]) = next; next = v; break;
        case O_RET: next = RD(u32, R[SP]); R[SP] += 4 + x->imm; if (counting && fn && R[SP] == count_sp + 4) { counting = 0; c_clocks += ret_clock - c_start; } break;
        case O_LEAVE: R[SP] = R[BP] + 4; R[BP] = RD(u32, R[BP]); break;
        case O_CDQ: R[DX] = (u32)((int32_t)R[AX] >> 31); break;
        case O_CWD: putr(DX, 2, (u32)((int16_t)R[AX] >> 15)); break;
        case O_CWDE: R[AX] = (u32)(int16_t)R[AX]; break;
        case O_CBW: putr(AX, 2, (u32)(int8_t)R[AX]); break;
        case O_CMOV: v = SRC(); if (cond(x->sub)) putr(x->dr, x->size, v); break;
        case O_SETCC: PUT((u32)cond(x->sub)); break;
        case O_BT:
            w = SRC();
            if (x->dk == MEM && x->sk == REG) { a += (u32)((int32_t)w >> 5) * 4; }
            v = DST(); w &= x->size * 8 - 1; cf = v >> w & 1;
            if (x->sub) PUT(x->sub == 1 ? v | 1u << w : x->sub == 2 ? v & ~(1u << w) : v ^ 1u << w);
            break;
        case O_BSF: case O_BSR: v = SRC(); fres = v != 0; if (v) putr(x->dr, x->size, (u32)(x->op == O_BSF ? __builtin_ctz(v) : 31 - __builtin_clz(v))); break;
        case O_XCHG: v = DST(); w = SRC(); PUT(w); putr(x->sr, x->size, v); break;
        case O_BSWAP: R[x->dr] = __builtin_bswap32(R[x->dr]); break;
        case O_STRING: {
            u32 n = x->rep ? R[CX] : 1, s = x->size;
            for (; n; n--) {
                if (x->sub == 0xa4) { putm(R[DI], s, getm(R[SI], s)); R[SI] += s; R[DI] += s; }
                else if (x->sub == 0xaa) { putm(R[DI], s, R[AX]); R[DI] += s; }
                else if (x->sub == 0xac) { putr(AX, s, getm(R[SI], s)); R[SI] += s; }
                else if (x->sub == 0xa6) { alu(CMP, getm(R[SI], s), getm(R[DI], s), s); R[SI] += s; R[DI] += s; }
                else { alu(CMP, R[AX], getm(R[DI], s), s); R[DI] += s; }
                if (x->rep && x->sub != 0xa4 && x->sub != 0xaa && (fres == 0) != (x->rep == 0xf3)) { n--; break; }
            }
            if (x->rep) R[CX] = n;
            break; }
        case O_INT:
            if (x->imm != 0x80) die("interrupt", pc);
            if (R[AX] == 1 || R[AX] == 252) goto end;
            linux_call();
            break;
        case O_X87: x87(x, a); break;
        case O_CLC: cf = 0; break;
        case O_STC: cf = 1; break;
        case O_CMC: cf ^= 1; break;
        case O_SAHF: v = R[AX] >> 8; cf = v & 1; fres = v & 0x40 ? 0 : v & 0x80 ? -1 : 1; break;
        case O_RDTSC: R[AX] = (u32)ret_clock; R[DX] = (u32)(ret_clock >> 32); break;
        default: break;
        }
        pc = next;
    }
end:
    if (!fn) c_clocks = ret_clock;
    if (out && (f = fopen(out, "w"))) {
        fprintf(f, "# %llu instructions %llu clocks\n", (unsigned long long)c_insns, (unsigned long long)c_clocks);
        for (pc = text_lo; pc < text_hi; pc++) {
            Insn *x = &code[pc - text_lo];
            if (x->n) fprintf(f, "%x %llu %u %llu %u %u %u %u\n", pc, (unsigned long long)x->n, x->nuops, (unsigned long long)x->clocks, x->wrong, x->imiss, x->dmiss, x->stall);
        }
        fclose(f);
    }
    fprintf(stderr, "p6sim: %llu instructions, %llu of them counted, %llu clocks\n", (unsigned long long)insns, (unsigned long long)c_insns, (unsigned long long)c_clocks);
    return (int)(R[BX] & 255);
}
