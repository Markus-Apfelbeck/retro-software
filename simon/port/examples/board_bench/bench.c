/* SPDX-License-Identifier: MIT
 * Copyright (c) 2026 Markus Apfelbeck
 *
 * bench.c - how fast is the engine on this board?
 *
 * Only a real board can say.  Four parts:
 *   1. the board: clock, flash mode, free memory
 *   2. the conformity test of the interface
 *   3. six searches of a fixed number of positions, first in one piece, then in
 *      slices of 2 ms with a pause between them, as a firmware runs them.  The
 *      check sums must be equal to the ones given here: then the chip has
 *      searched exactly what a desktop searches.
 *   4. what single steps of the processor cost: these numbers replace the
 *      assumptions in the engine's speed model.
 *
 * To be sent back: everything between the two marker lines.
 */
#include <stdio.h>
#include <stdlib.h>
#include "esp_attr.h"
#include "esp_heap_caps.h"
#include "esp_idf_version.h"
#include "esp_system.h"
#if ESP_IDF_VERSION_MAJOR >= 5
#include "esp_chip_info.h"
#endif
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"
#include "abi_port.h"
#include "bench.h"
#include "simon_esp32.h"
#include "workload.h"

#define NODES 20000u
#define SLICE_US 2000u

#define now_us simon_esp32_clock

static inline uint32_t cycles(void)
{
    uint32_t c;
    __asm__ volatile("rsr.ccount %0" : "=a"(c));
    return c;
}

/* ---- 1. The board ------------------------------------------------------------- */

static void describe_board(void)
{
    esp_chip_info_t chip;
    uint32_t t = now_us(), c = cycles();

    while (now_us() - t < 10000u) { }
    c = cycles() - c;
    esp_chip_info(&chip);
    printf("chip model %d revision %d, %d cores, ESP-IDF %s, compiler %s\n", chip.model, chip.revision,
           chip.cores, esp_get_idf_version(), __VERSION__);
    printf("processor clock, measured: %u MHz\n", (unsigned)((c + 5000u) / 10000u));
#if defined(CONFIG_ESPTOOLPY_FLASHMODE) && defined(CONFIG_ESPTOOLPY_FLASHFREQ)
    printf("flash %s %s\n", CONFIG_ESPTOOLPY_FLASHMODE, CONFIG_ESPTOOLPY_FLASHFREQ);
#endif
    printf("running on core %d, free internal memory %u bytes, largest block %u\n", xPortGetCoreID(),
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT),
           (unsigned)heap_caps_get_largest_free_block(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT));
}

/* ---- 3. The searches ------------------------------------------------------------ */

/* From a desktop, 20000 positions each, 108 KB arena, seed 1; see workload.c. */
static const uint32_t EXPECTED[WORKLOAD_POSITIONS] = {
#include "expected.h"
};

static int measure_searches(size_t arena_bytes)
{
    uint32_t total = 0;
    int i, equal = 1;

    simon_set_clock(NULL);
    for (i = 0; i < WORKLOAD_POSITIONS; i++) {
        simon_info_t info;
        uint32_t t = now_us(), sum = workload_run(i, NODES, &info);

        t = now_us() - t;
        total += t;
        equal &= sum == EXPECTED[i];
        printf("search %d: %u positions in %u us, %u a second, depth %u, sum %08x %s\n", i,
               (unsigned)info.nodes, (unsigned)t, (unsigned)((uint64_t)info.nodes * 1000000u / t),
               info.depth, (unsigned)sum, sum == EXPECTED[i] ? "ok"
               : arena_bytes != WORKLOAD_ARENA ? "(another arena size)" : "DIFFERENT");
        vTaskDelay(pdMS_TO_TICKS(20));
    }
    printf("in one piece: %u positions a second\n",
           (unsigned)((uint64_t)NODES * WORKLOAD_POSITIONS * 1000000u / total));
    return equal;
}

static void measure_slices(void)
{
    uint32_t inside = 0, slices = 0, worst = 0, late = 0, nodes = 0;
    int i;

    simon_set_clock(now_us);
    for (i = 0; i < WORKLOAD_POSITIONS; i++) {
        simon_limits_t limits = {{0, 0, 20}, 0, 0, NODES, 0};
        op_move_t move;
        simon_info_t info;
        int done;

        op_engine_new_game();
        op_engine_set_position_fen(workload_positions[i]);
        if (simon_begin(&limits) != 1) continue;
        do {
            uint32_t t = now_us();
            done = op_engine_step(SLICE_US, &move);
            t = now_us() - t;
            inside += t;
            slices++;
            if (t > worst) worst = t;
            late += t > SLICE_US + 200u;
            vTaskDelay(1);
        } while (!done);
        simon_info(&info);
        nodes += info.nodes;
    }
    printf("in slices of %u us: %u slices, worst %u us, %u later than 200 us, %u positions a second\n",
           (unsigned)SLICE_US, (unsigned)slices, (unsigned)worst, (unsigned)late,
           (unsigned)((uint64_t)nodes * 1000000u / inside));
    simon_set_clock(NULL);
}

/* ---- 4. Single steps of the processor -------------------------------------------- */

/* Each function runs its lines ROUNDS times in internal memory with interrupts
 * off.  The loop instruction itself costs nothing, so the difference to the
 * plain version, divided by the eight repetitions, is the cost looked for. */
#define ROUNDS 1000
#define MEASURE(name, body)                                                       \
    static IRAM_ATTR __attribute__((noinline)) uint32_t name(uint32_t *memory)    \
    {                                                                             \
        uint32_t begun, x = 1, y = 1, n = ROUNDS;                                 \
        portDISABLE_INTERRUPTS();                                                 \
        begun = cycles();                                                         \
        __asm__ volatile("loop %2, 9f\n" body "\n nop\n9:\n"                      \
                         : "+a"(x), "+a"(y), "+a"(n) : "a"(memory) : "memory");   \
        begun = cycles() - begun;                                                 \
        portENABLE_INTERRUPTS();                                                  \
        return begun;                                                             \
    }
#define EIGHT(line) line line line line line line line line

MEASURE(two_adds,      EIGHT("add %0, %1, %1\n add %1, %0, %0\n"))
MEASURE(load_then_add, EIGHT("l32i %0, %3, 0\n add %1, %0, %0\n"))
MEASURE(byte_then_add, EIGHT("l8ui %0, %3, 1\n add %1, %0, %0\n"))
MEASURE(mul_then_add,  EIGHT("mull %0, %1, %1\n add %1, %0, %0\n"))
MEASURE(store_and_add, EIGHT("s32i %0, %3, 4\n add %1, %0, %0\n"))
MEASURE(jump_and_add,  EIGHT("j 1f\n .align 4\n1: add %1, %0, %0\n"))
MEASURE(taken_and_add, EIGHT("beq %0, %0, 1f\n .align 4\n1: add %1, %0, %0\n"))
MEASURE(not_taken,     EIGHT("bne %0, %0, 1f\n1: add %1, %0, %0\n"))

static IRAM_ATTR __attribute__((noinline)) int32_t dot_c(const int16_t *a, const int16_t *b, int n)
{
    int32_t sum = 0;
    while (n--) sum += *a++ * *b++;
    return sum;
}

/* The same with the 16-bit multiplier and accumulator: each instruction adds one
 * product and loads two values for a later one.  n is a multiple of 4. */
static IRAM_ATTR __attribute__((noinline)) int32_t dot_mac16(const int16_t *a, const int16_t *b, int n)
{
    int32_t sum;
    n >>= 2;
    __asm__ volatile(
        "movi.n %0, 0\n wsr.acclo %0\n wsr.acchi %0\n"
        "addi %1, %1, -4\n addi %2, %2, -4\n"     /* the loads count up first */
        "ldinc m0, %1\n ldinc m2, %2\n"
        "addi.n %3, %3, -1\n"
        "loopnez %3, 1f\n"
        "mula.dd.ll.ldinc m1, %1, m0, m2\n"
        "mula.dd.hh.ldinc m3, %2, m0, m2\n"
        "mula.dd.ll.ldinc m0, %1, m1, m3\n"
        "mula.dd.hh.ldinc m2, %2, m1, m3\n"
        "1:\n"
        "ldinc m1, %1\n ldinc m3, %2\n"
        "mula.dd.ll m0, m2\n mula.dd.hh m0, m2\n mula.dd.ll m1, m3\n mula.dd.hh m1, m3\n"
        "rsr.acclo %0\n"
        : "=&a"(sum), "+a"(a), "+a"(b), "+a"(n) : : "memory");
    return sum;
}

/* 40 KB of flash, more than the cache holds. */
#define FLASH_LINES 1280
static const uint32_t in_flash[FLASH_LINES * 8] = {1};

static IRAM_ATTR __attribute__((noinline)) uint32_t read_lines(const uint32_t *from, int n)
{
    volatile const uint32_t *p = from;
    uint32_t begun = cycles();
    while (n--) { (void)*p; p += 8; }
    return cycles() - begun;
}

static void print_cost(const char *what, uint32_t measured, uint32_t plain)
{
    int32_t hundredths = ((int32_t)measured - (int32_t)plain) / (8 * ROUNDS / 100);
    printf("%s: %s%d.%02d cycles more than an addition\n", what, hundredths < 0 ? "-" : "",
           (int)(abs(hundredths) / 100), (int)(abs(hundredths) % 100));
}

static void measure_processor(void)
{
    static uint32_t memory[4];
    static int16_t a[256], b[256];
    uint32_t plain, c, m;
    int32_t sum_c, sum_m;
    int i;

    plain = two_adds(memory);                   /* 16 additions and a nop a round */
    printf("16 additions and a nop: %u.%02u cycles\n", (unsigned)(plain / ROUNDS),
           (unsigned)(plain % ROUNDS / 10));
    print_cost("load, then use", load_then_add(memory), plain);
    print_cost("byte load, then use", byte_then_add(memory), plain);
    print_cost("multiplication, then use", mul_then_add(memory), plain);
    print_cost("store", store_and_add(memory), plain);
    print_cost("jump", jump_and_add(memory), plain);
    print_cost("branch taken", taken_and_add(memory), plain);
    print_cost("branch not taken", not_taken(memory), plain);

    for (i = 0; i < 256; i++) { a[i] = (int16_t)(i * 7 - 900); b[i] = (int16_t)(500 - i * 3); }
    dot_c(a, b, 256);
    c = cycles(); sum_c = dot_c(a, b, 256); c = cycles() - c;
    m = cycles(); sum_m = dot_mac16(a, b, 256); m = cycles() - m;
    printf("256 products of 16 bits summed: C %u cycles, MAC16 %u cycles, results %s\n",
           (unsigned)c, (unsigned)m, sum_c == sum_m ? "equal" : "DIFFERENT");

    read_lines(in_flash, FLASH_LINES);
    portDISABLE_INTERRUPTS();
    c = read_lines(in_flash, FLASH_LINES);      /* every line has been displaced again */
    read_lines(in_flash, 64);
    m = read_lines(in_flash, 64);               /* and here none */
    portENABLE_INTERRUPTS();
    printf("line of 32 bytes from flash: %u cycles, from the cache %u\n",
           (unsigned)(c / FLASH_LINES), (unsigned)(m / 64));
}

/* ----------------------------------------------------------------------------------- */

void bench_run(void)
{
    size_t bytes;
    void *arena;
    int failed, equal = 0;

    printf("\n===== SIMON BENCH BEGIN =====\n%s\n", op_engine_name());
    describe_board();
    measure_processor();
    /* First of the engine's parts: it looks at calls before op_engine_init, too. */
    printf("conformity: ");
    failed = abi_test_run(0);

    arena = simon_esp32_take_arena(&bytes);
    if (arena) {
        printf("arena %u bytes\n", (unsigned)bytes);
        if (op_engine_init(arena, bytes) == 0) {
            equal = measure_searches(bytes);
            measure_slices();
        }
        heap_caps_free(arena);
    }
    printf("stack of this task never used: %u bytes\n", (unsigned)uxTaskGetStackHighWaterMark(NULL));
    printf("result: conformity %s, searches %s\n", failed ? "FAILED" : "ok",
           equal ? "equal to the desktop"
           : bytes != WORKLOAD_ARENA ? "not comparable, arena smaller than 108 KB" : "DIFFERENT");
    printf("===== SIMON BENCH END =====\n");
}
