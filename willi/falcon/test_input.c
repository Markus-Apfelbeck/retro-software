/*
 * test_input.c -- screen_wait() of screen.c on a host: keys and clicks come out in the order in which they were made.
 *
 *   cc -w -Ifalcon -Iboard68k -Ic -I. -o test_input falcon/test_input.c && ./test_input
 *
 * screen.c is compiled in; tos_call() answers the BIOS and XBIOS calls of its input from a keyboard buffer with the
 * layout and the two offsets of TOS (Iorec), and mouse packets go to mouse_packet() as the interrupt hands them over.
 * Each case says what is struck (a letter) and clicked (a '*') and must read the same; before it the buffer's offsets are
 * moved to another place, so that every case also runs across the buffer's end. Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include "screen.c"

#define SIZE 64                         /* 16 keys of four bytes; one place stays free */
static struct { long buffer; short size, first, last; } record = { 0, SIZE, 0, 0 };
static unsigned char waiting[SIZE];
static int blanks;

void tos_mousevec(void) { }
void tos_vbl(void) { }
long tos_alloc(long bytes, int kind) { return 0; }
void tos_free(long address) { }
short *tos_line_a(void) { static short v[1024]; return v + 512; }
const void *const *tos_fonts(void) { return 0; }

long tos_call(long trap, const void *args, long bytes)
{
    int op = ((const TosNone *)args)->op;
    if (trap == TOS_BIOS && op == 1)
        return record.first != record.last ? -1 : 0;
    if (trap == TOS_BIOS && op == 2) {
        if (record.first == record.last) {
            printf("a key read from an empty buffer\n");
            exit(1);
        }
        record.first = (short)((record.first + 4) % SIZE);
        return waiting[record.first];
    }
    if (trap == TOS_XBIOS && op == 37 && ++blanks < 3)
        return 0;
    printf("nothing left to read\n");
    exit(1);
}

static void strike(int c)
{
    record.last = (short)((record.last + 4) % SIZE);
    waiting[record.last] = (unsigned char)c;
}

static void press(void)
{
    UByte down[3] = { 0xfa, 0, 0 }, up[3] = { 0xf8, 0, 0 };
    mouse_packet(down);
    mouse_packet(up);
}

int main(void)
{
    /* '^' is a key that the game does not take, as a broken mouse packet leaves one */
    static const char *const cases[] = { "e2e4\r", "*e2e4\r", "e2e4\r*", "e2*e4\r", "**e2e4\r*", "*e*2*e*4*\r*", "^*e2e4\r",
        "*^e2e4\r", "e^*^2", "*", "***************", 0 };
    static short line_a_words[1024];
    int i, start, bad = 0, n = 0;
    line_a = line_a_words + 512;
    keys = (const void *)&record;
    for (i = 0; cases[i]; i++)
        for (start = 0; start < SIZE; start += 4) {
            const char *p;
            char got[64];
            int k = 0, want = 0, x, y;
            record.first = record.last = (short)start;
            for (p = cases[i]; *p; p++) {
                want += *p != '^';
                if (*p == '*')
                    press();
                else
                    strike(*p);
            }
            while (k < want) {
                int c;
                blanks = 0;
                c = screen_wait(&x, &y);
                got[k++] = (char)(c ? c : '*');
            }
            got[k] = 0;
            for (p = cases[i], k = 0; *p; p++)
                if (*p != '^' && got[k++] != *p)
                    break;
            n++;
            if (*p) {
                bad++;
                printf("FAIL case %d from offset %d\n", i, start);
            }
        }
    printf("falcon input: %d orders of keys and clicks, %d wrong\n", n, bad);
    return bad != 0;
}
