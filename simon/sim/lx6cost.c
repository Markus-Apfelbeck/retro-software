/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * lx6cost.c - how long would an ESP32 take for this run?  An estimate.
 *
 * The emulator executes the chip's instructions but does not know their cost.
 * It can, however, name every block of instructions it executes.  This program
 * reads that list and the disassembly, follows the run instruction by
 * instruction and adds up what each costs on a pipeline that starts one
 * instruction a cycle, in order:
 *
 *   - an instruction waits for a register that a load or a multiplication has
 *     not delivered yet;
 *   - a taken branch, a jump, a call and a return empty the front of the pipeline;
 *   - code in flash comes through a cache of 32 KB (two ways, 32 bytes a line),
 *     and a miss waits for the flash chip.
 *
 * The costs are arguments, not facts: docs/SPEED.md tells where they come from, and the
 * result is given for a favourable, a likely and an unfavourable set of them.
 *   - so do the weights of the network, if they lie in flash.  Which are read is
 *     not in the emulator's list: an EXCW, which does nothing, marks the place in
 *     the code, and a run on the desktop has written the squares in their order.
 *
 * What the model leaves out: the other core and DMA competing for the same
 * memory bank, interrupts, and waiting for data tables in flash other than the
 * literals of the code.
 *
 *   lx6cost DISASSEMBLY NODES [name=value ...] [list=function] [rows=file] < trace
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- The costs, in processor cycles -------------------------------------------- */

static struct { const char *name; int value; } costs[] = {
    {"load", 2},          /* cycles a user of a loaded value waits at most     */
    {"mul", 1},           /* the same for a product                            */
    {"div", 10},          /* a division holds up everything                    */
    {"taken", 3},         /* lost after a taken branch, jump, call, return     */
    {"unaligned", 1},     /* more if the target straddles two fetch words      */
    {"exception", 5},     /* entering a window handler                         */
    {"miss", 300},        /* a line from flash                                 */
    {"hot_in_ram", 1},    /* 1: section .iram1 functions of simon_hot.c in RAM */
    {"flush_every", 0},   /* cycles after which others have used up the cache  */
    {"weights", 1},       /* 0: in RAM; 1: in flash, a row for each view;
                             2: in flash, both views side by side              */
    {"row", 32},          /* bytes in a row of weights                         */
};
enum { LOAD, MUL, DIV, TAKEN, UNALIGNED, EXCEPTION, MISS, HOT_IN_RAM, FLUSH_EVERY, WEIGHTS, ROW };
#define COST(which) (costs[which].value)

/* ---- The program ------------------------------------------------------------------- */

typedef enum { K_ALU, K_LOAD, K_STORE, K_MUL, K_DIV, K_BRANCH, K_JUMP, K_CALL, K_RETURN,
               K_LOOP, K_LITERAL, K_OTHER, K_MARK, KINDS } kind_t;
static const char *const KIND_NAMES[KINDS] = {
    "arithmetic, moves", "loads", "stores", "multiplications", "divisions", "branches", "jumps",
    "calls", "returns", "loop starts", "literals (l32r)", "other", "marks"};

typedef struct {
    uint32_t address;
    uint32_t literal;               /* address read by l32r */
    uint16_t reads, writes;         /* a bit per register a0..a15 */
    uint8_t  kind, length;
    int16_t  function;
    uint32_t count, cycles;         /* of this run */
    char     text[40];
} insn_t;

typedef struct {
    char name[60];
    uint32_t entry;
    int in_flash;
    uint64_t calls, insns, cycles, misses;
} function_t;

#define TEXT_BYTES (512 * 1024)
static insn_t *program;
static int32_t at[TEXT_BYTES];      /* instruction at an address, -1 = none */
static uint8_t loop_end[TEXT_BYTES];
static uint32_t base;
static int insns_read, functions_read;
static function_t functions[4000];

static int is(const char *a, const char *b) { return !strcmp(a, b); }
static int begins(const char *a, const char *b) { return !strncmp(a, b, strlen(b)); }

static kind_t kind_of(const char *m)
{
    if (is(m, "l32r")) return K_LITERAL;
    if (is(m, "excw")) return K_MARK;
    if (begins(m, "l8") || begins(m, "l16") || begins(m, "l32")) return K_LOAD;
    if (begins(m, "s8i") || begins(m, "s16i") || begins(m, "s32")) return K_STORE;
    if (begins(m, "mul")) return K_MUL;
    if (begins(m, "quo") || begins(m, "rem")) return K_DIV;
    if (begins(m, "loop")) return K_LOOP;
    if (begins(m, "call")) return K_CALL;
    if (begins(m, "ret") || begins(m, "rfw") || is(m, "rfe")) return K_RETURN;
    if (is(m, "j") || is(m, "jx")) return K_JUMP;
    if (m[0] == 'b' && !is(m, "break")) return K_BRANCH;
    if (is(m, "ill") || is(m, "simcall") || begins(m, "rsr") || begins(m, "wsr") || is(m, "rsil")
        || begins(m, "rsync") || is(m, "isync") || is(m, "esync") || is(m, "dsync") || is(m, "memw"))
        return K_OTHER;
    return K_ALU;
}

static void read_insn(uint32_t address, int length, const char *mnemonic, char *operands)
{
    insn_t *i = &program[insns_read];
    kind_t kind = kind_of(mnemonic);
    int accumulates = begins(mnemonic, "mula.") || begins(mnemonic, "muls.") || begins(mnemonic, "mul.")
                      || begins(mnemonic, "umul.");           /* MAC16: no result in a register */
    uint16_t regs[4] = {0, 0, 0, 0};
    int n = 0;

    memset(i, 0, sizeof *i);
    i->address = address;
    i->length = (uint8_t)length;
    i->kind = (uint8_t)kind;
    snprintf(i->text, sizeof i->text, "%-9.9s %.28s", mnemonic, operands);
    i->function = (int16_t)(functions_read - 1);
    if (kind == K_LITERAL) {
        const char *comma = strchr(operands, ',');
        if (comma) i->literal = (uint32_t)strtoul(comma + 1, 0, 16);
    }
    if (kind == K_LOOP) {
        const char *comma = strchr(operands, ',');
        uint32_t end = comma ? (uint32_t)strtoul(comma + 1, 0, 16) : 0;
        if (end - base < TEXT_BYTES) loop_end[end - base] = 1;
    }
    for (char *t = strtok(operands, ", "); t && n < 4; t = strtok(0, ", "), n++)
        if (t[0] == 'a' && t[1] >= '0' && t[1] <= '9')
            regs[n] = (uint16_t)(1u << atoi(t + 1));
    if (accumulates || kind == K_STORE || kind == K_BRANCH || kind == K_LOOP || kind == K_JUMP || kind == K_CALL) {
        i->reads = regs[0] | regs[1] | regs[2] | regs[3];
    } else {
        i->writes = regs[0];
        i->reads = regs[1] | regs[2] | regs[3];
        if (begins(mnemonic, "mov") && (strstr(mnemonic, "eqz") || strstr(mnemonic, "nez")
                                        || strstr(mnemonic, "gez") || strstr(mnemonic, "ltz")))
            i->reads |= regs[0];                /* a conditional move keeps the old value */
    }
    at[address - base] = insns_read++;
}

static void read_program(const char *path)
{
    FILE *f = fopen(path, "r");
    char line[400], name[200], bytes[40], mnemonic[40], operands[200];
    unsigned address;

    if (!f) { perror(path); exit(1); }
    program = calloc(TEXT_BYTES / 2, sizeof *program);
    for (int i = 0; i < TEXT_BYTES; i++) at[i] = -1;
    while (fgets(line, sizeof line, f)) {
        if (sscanf(line, "%8x <%199[^>]>:", &address, name) == 2) {
            function_t *g = &functions[functions_read++];
            snprintf(g->name, sizeof g->name, "%.59s", name);
            g->entry = address;
            if (!base) base = address & ~0xfffu;
            continue;
        }
        operands[0] = 0;
        if (sscanf(line, " %x: %39[0-9a-f] %39s %199[^<\n]", &address, bytes, mnemonic, operands) >= 3
            && mnemonic[0] != '.' && functions_read && address - base < TEXT_BYTES)
            read_insn(address, (int)strlen(bytes) / 2, mnemonic, operands);
    }
    fclose(f);
}

/* ---- The flash cache ------------------------------------------------------------------ */

enum { LINE = 32, WAYS = 2, SETS = 32 * 1024 / LINE / WAYS };
static uint32_t tags[SETS][WAYS];           /* [0] is the way used last */

static int cache_misses(uint32_t address)
{
    uint32_t line = address / LINE + 1, *set = tags[line % SETS];
    if (set[0] == line) return 0;
    if (set[1] == line) { set[1] = set[0]; set[0] = line; return 0; }
    set[1] = set[0];
    set[0] = line;
    return 1;
}

/* ---- The run ------------------------------------------------------------------------------ */

static uint64_t now, ready[16], kinds[KINDS], waits_load, waits_jump, waits_miss, last_flush, total;
static uint32_t last_line;

static FILE *rows_read;             /* the number of each row, low byte first */
static uint64_t row_misses, rows_seen;

static void read_row(function_t *g)
{
    unsigned char r[2];
    uint32_t address, bytes = (uint32_t)COST(ROW);

    if (!rows_read || fread(r, 1, 2, rows_read) != 2) { fprintf(stderr, "no row for a mark\n"); exit(1); }
    rows_seen++;
    if (!COST(WEIGHTS)) return;
    address = 0x3f400000u + (r[0] + 256u * r[1]) * bytes;
    for (uint32_t a = address & ~(LINE - 1u); a < address + bytes; a += LINE)
        if (cache_misses(a)) {
            now += (unsigned)COST(MISS);
            waits_miss += (unsigned)COST(MISS);
            g->cycles += (unsigned)COST(MISS);
            row_misses++;
        }
}

static void execute(insn_t *i)
{
    function_t *g = &functions[i->function];
    uint64_t begun = now, start = now;

    if (i->kind == K_MARK) { read_row(g); return; }
    if (g->in_flash) {
        /* A line is asked for once while the run stays inside it. */
        for (uint32_t a = i->address; a <= i->address + i->length - 1u; a += i->length - 1u)
            if (a / LINE != last_line) {
                last_line = a / LINE;
                if (cache_misses(a)) { start += (unsigned)COST(MISS); g->misses++; }
            }
        if (i->kind == K_LITERAL && cache_misses(i->literal)) {
            start += (unsigned)COST(MISS);
            g->misses++;
        }
        waits_miss += start - now;
    }
    now = start;
    for (int r = 0; r < 16; r++)
        if (i->reads >> r & 1 && ready[r] > start) start = ready[r];
    waits_load += start - now;
    now = start + 1 + (i->kind == K_DIV ? (unsigned)COST(DIV) : 0);
    for (int r = 0; r < 16; r++)
        if (i->writes >> r & 1)
            ready[r] = now + (i->kind == K_LOAD || i->kind == K_LITERAL ? (unsigned)COST(LOAD)
                              : i->kind == K_MUL ? (unsigned)COST(MUL) : 0);
    kinds[i->kind]++;
    total++;
    g->insns++;
    g->cycles += now - begun;
    i->count++;
    i->cycles += (uint32_t)(now - begun);
}

/* After a transfer of control to `to`. */
static void redirect(insn_t *from, const insn_t *to, unsigned more)
{
    unsigned lost = (unsigned)COST(TAKEN) + more;
    if ((to->address & 3) + to->length > 4) lost += (unsigned)COST(UNALIGNED);
    now += lost;
    waits_jump += lost;
    functions[from->function].cycles += lost;
    from->cycles += lost;
    if (from->kind == K_CALL || from->kind == K_RETURN)     /* the window turns, a new set of names */
        for (int r = 0; r < 16; r++) ready[r] = 0;
}

static insn_t *look_up(uint32_t address)
{
    int32_t k = address - base < TEXT_BYTES ? at[address - base] : -1;
    return k < 0 ? 0 : &program[k];
}

/* Executes from `first` to the start of the next block.  An emulated block ends
 * at the latest with a transfer of control, but may end earlier. */
static void run_block(insn_t *first, const insn_t *next)
{
    insn_t *i = first;

    for (;;) {
        insn_t *after = look_up(i->address + i->length);
        int transfers = i->kind == K_BRANCH || i->kind == K_JUMP || i->kind == K_CALL || i->kind == K_RETURN;
        execute(i);
        if (transfers) {
            if (after != next) redirect(i, next, 0);
            break;
        }
        if (after == next) break;
        if (loop_end[i->address + i->length - base]) break;     /* round the loop: free */
        if (!after) break;
        i = after;
    }
    if (i->kind != K_CALL && i->kind != K_RETURN && next->function != i->function
        && next->address < base + 0x180)
        redirect(i, next, (unsigned)COST(EXCEPTION));           /* a window handler */
}

static int by_cycles(const void *a, const void *b)
{
    const function_t *x = a, *y = b;
    return (x->cycles < y->cycles) - (x->cycles > y->cycles);
}

int main(int argc, char **argv)
{
    char line[256];
    insn_t *previous = 0;
    const char *list = 0;
    int counting = 0, sections = 0;
    uint64_t section_total = 0, section_now = 0;
    double nodes = argc > 2 ? atof(argv[2]) : 0;

    if (argc < 3) { fprintf(stderr, "usage: lx6cost DISASSEMBLY NODES [name=value ...] < trace\n"); return 1; }
    for (int i = 3; i < argc; i++) {
        size_t k, n = sizeof costs / sizeof costs[0];
        if (begins(argv[i], "list=")) { list = argv[i] + 5; continue; }
        if (begins(argv[i], "rows=")) { rows_read = fopen(argv[i] + 5, "rb"); continue; }
        char *equals = strchr(argv[i], '=');
        for (k = 0; equals && k < n; k++)
            if (!strncmp(argv[i], costs[k].name, (size_t)(equals - argv[i])) && !costs[k].name[equals - argv[i]])
                break;
        if (!equals || k == n) { fprintf(stderr, "unknown cost: %s\n", argv[i]); return 1; }
        costs[k].value = atoi(equals + 1);
    }
    read_program(argv[1]);
    for (int g = 0; g < functions_read; g++) {
        const char *name = functions[g].name;
        /* What simon_port_esp32.h puts into RAM; the handlers are always there. */
        static const char *const HOT[] = {"simon_attacked", "simon_ray_opened", "simon_gives_check",
            "simon_captures", "simon_quiets", "simon_make", "simon_unmake", "_Window", "mem", 0};
        functions[g].in_flash = 1;
        for (int k = 0; HOT[k]; k++)
            if (begins(name, HOT[k]) && (COST(HOT_IN_RAM) || k >= 7)) functions[g].in_flash = 0;
    }

    while (fgets(line, sizeof line, stdin)) {
        const char *slash = strchr(line, '/');
        insn_t *next;
        if (!begins(line, "Trace") || !slash) continue;
        next = look_up((uint32_t)strtoull(slash + 1, 0, 16));
        if (!next) { previous = 0; continue; }
        if (is(functions[next->function].name, "sim_start")) counting = 1;
        if (is(functions[next->function].name, "sim_stop") && counting) {
            counting = 0;
            printf("section %d: %llu instructions, %llu cycles\n", sections++,
                   (unsigned long long)(total - section_total), (unsigned long long)(now - section_now));
            section_total = total;
            section_now = now;
        }
        if (counting && previous) {
            if (COST(FLUSH_EVERY) && now - last_flush > (unsigned)COST(FLUSH_EVERY)) {
                memset(tags, 0, sizeof tags);
                last_flush = now;
            }
            run_block(previous, next);
            if (next->address == functions[next->function].entry) functions[next->function].calls++;
        }
        previous = next;
    }

    printf("instructions %llu, cycles %llu, %.2f cycles per instruction\n",
           (unsigned long long)total, (unsigned long long)now, (double)now / (double)total);
    printf("waiting: for loads %.1f %%, after jumps %.1f %%, for flash %.1f %%\n",
           100.0 * (double)waits_load / (double)now, 100.0 * (double)waits_jump / (double)now,
           100.0 * (double)waits_miss / (double)now);
    if (nodes > 0)
        printf("per position: %.0f instructions, %.0f cycles; at 240 MHz %.1f positions per ms\n",
               (double)total / nodes, (double)now / nodes, 240000.0 * nodes / (double)now);
    if (rows_seen && nodes > 0)
        printf("rows of weights: %.2f a position, %.2f lines from flash\n", (double)rows_seen / nodes,
               (double)row_misses / nodes);
    for (int k = 0; k < KINDS; k++)
        printf("  %-20s %5.1f %%\n", KIND_NAMES[k], 100.0 * (double)kinds[k] / (double)total);
    for (int k = 0; list && k < insns_read; k++)
        if (is(functions[program[k].function].name, list))
            printf("%08x %8.3f %8.2f  %s\n", (unsigned)program[k].address, (double)program[k].count / nodes,
                   (double)program[k].cycles / nodes, program[k].text);
    qsort(functions, (size_t)functions_read, sizeof functions[0], by_cycles);
    printf("%-26s %7s %9s %9s %8s\n", "function", "share", "entered/n", "instr/n", "cycles/n");
    for (int g = 0; g < functions_read && g < 24 && functions[g].cycles; g++)
        printf("%-26s %5.1f %% %9.2f %9.1f %8.1f%s\n", functions[g].name,
               100.0 * (double)functions[g].cycles / (double)now, (double)functions[g].calls / nodes,
               (double)functions[g].insns / nodes, (double)functions[g].cycles / nodes,
               functions[g].in_flash ? "" : "  RAM");
    return 0;
}
