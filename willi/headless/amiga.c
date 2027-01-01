/*
 * amiga.c -- Willi for AmigaOS without a screen: a UCI program for a shell or for another program, which speaks with it
 * through its standard input and output (uci/uci.c). The system's calls are those of amiga/amigaos.s and amigaos.c.
 *
 * How it reads while it thinks. dos Read() waits, and WaitForChar() is of no use here: PIPE: does not know it (error 209,
 * measured under Workbench 3.1), and on a console each question takes 1/50 s even when there is nothing. So the handler gets
 * what Read() would have sent it, the packet ACTION_READ, but with a reply port of ours, and the program goes on. The search
 * asks for the port's signal at each poll, every 32 nodes. (The AmigaDOS Manual, 3rd ed., Bantam 1991, "Packets"; the
 * offsets are those of the include files dos/dosextens.h and exec/ports.h. All of it is in Kickstart 1.2.)
 *
 * One byte a packet where the input is no console: PIPE: answers a longer request only when it is full or the writer has
 * closed. A console answers a request of any length with one line.
 *
 * A request that is under way cannot be taken back. The program therefore never ends with one open: after "quit" there is
 * none, and after CTRL-C it waits until the line is finished or the other side closes.
 *
 * Our own code, MIT licence.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "search.h"
#include "eval.h"
#include "net.h"
#include "uci.h"
#include "amiga/amigaos.h"
#include "amiga/bare.h"
#include "a500_options.h"               /* what amiga/a500.c switches on (tests/m68k/options.py) */

/* What AmigaDOS's Version command finds. */
static const char version[] __attribute__((used)) = "$VER: Willi_UCI 27.1 (1.1.2027) alpha 1, CalcSim Chess Amiga";

/* ---- output: a line at a time (amigaos.c is built with -Damiga_write=headless_write) ---- */

long headless_write(long fh, const void *buf, long len)
{
    static char held[512];
    static long n;
    const char *s = buf;
    long i;
    for (i = 0; i < len; i++) {
        held[n++] = s[i];
        if (s[i] == '\n' || n == (long)sizeof held) {
            amiga_write(fh, held, n);
            n = 0;
        }
    }
    return len;
}

/* ---- input ---- */

#define PUTMSG (-366)
#define GETMSG (-372)
#define WAIT (-318)
#define ALLOCSIGNAL (-330)
#define FREESIGNAL (-336)
#define FINDTASK (-294)
#define SETTASKPRI (-300)
#define ISINTERACTIVE (-216)
#define ACTION_READ 82
#define CTRL_C 0x1000ul

typedef unsigned long u32_;

static struct {                         /* struct StandardPacket: a Message, and the DosPacket that its name points to */
    u32_ succ, pred;
    unsigned char type, priority;
    u32_ name, reply_port;
    unsigned short length;
    u32_ link, port;
    long action, result, error, arg[7];
} __attribute__((packed, aligned(4))) packet;

static struct {                         /* struct MsgPort */
    u32_ succ, pred;
    unsigned char type, priority;
    u32_ name;
    unsigned char flags, signal;
    u32_ task, head, tail, tail_pred;
    unsigned char list_type, pad;
} __attribute__((packed, aligned(4))) port;

static u32_ *file, port_mask;           /* struct FileHandle; the port's signal */
static int under_way, ended, broken;
static long asked_for;                  /* bytes a request */
static char came[256];                  /* the last request's bytes, */
static long came_n, came_at;            /* how many, and how many of them are used */
static char part[UCI_LINE];             /* the line that is coming */
static int part_n;

static u32_ exec(long offset, u32_ d0, u32_ d1, const void *a0, const void *a1)
{
    return amiga_call(amiga_sysbase, offset, (long)d0, (long)d1, 0, 0, 0, 0, (u32_)a0, (u32_)a1);
}

static void input_open(void)
{
    long fh = amiga_input();
    file = (u32_ *)(fh << 2);
    if (!fh || !file[2]) {              /* NIL: has no handler */
        ended = 1;
        return;
    }
    asked_for = amiga_call(amiga_dosbase, ISINTERACTIVE, 0, fh, 0, 0, 0, 0, 0, 0) ? (long)sizeof came : 1;
    port.type = 4;                      /* NT_MSGPORT */
    port.signal = (unsigned char)exec(ALLOCSIGNAL, ~0ul, 0, 0, 0);
    port.task = exec(FINDTASK, 0, 0, 0, 0);
    port.head = (u32_)&port.tail;
    port.tail_pred = (u32_)&port.head;
    port_mask = 1ul << port.signal;
}

static void ask(void)
{
    packet.type = 5;                    /* NT_MESSAGE */
    packet.name = (u32_)&packet.link;
    packet.reply_port = packet.port = (u32_)&port;
    packet.length = sizeof packet;
    packet.link = (u32_)&packet;
    packet.action = ACTION_READ;
    packet.arg[0] = (long)file[9];      /* fh_Arg1: the handler's own name for the file */
    packet.arg[1] = (long)came;
    packet.arg[2] = asked_for;
    under_way = 1;
    exec(PUTMSG, 0, 0, (const void *)file[2], &packet);
}

/* The answer, if it has come. */
static int answered(void)
{
    if (!(amiga_setsignal(0, 0) & port_mask))
        return 0;
    amiga_setsignal(0, port_mask);
    if (!exec(GETMSG, 0, 0, &port, 0))
        return 0;
    under_way = 0;
    came_at = 0;
    came_n = packet.result;
    if (came_n <= 0)
        ended = 1;
    return 1;
}

static void look_for_break(void)
{
    if (amiga_setsignal(0, CTRL_C) & CTRL_C)
        broken = 1;
}

/* A whole line out of what has come. */
static int line_done(char *line, int size)
{
    while (came_at < came_n) {
        char c = came[came_at++];
        if (c == '\n') {
            int n = part_n < size ? part_n : size - 1;
            while (n && (part[n - 1] == '\r' || part[n - 1] == ' '))
                n--;
            memcpy(line, part, (size_t)n);
            line[n] = 0;
            part_n = 0;
            return 1;
        }
        if (part_n < UCI_LINE - 1)
            part[part_n++] = c;
    }
    return 0;
}

int uci_take_line(char *line, int size)
{
    look_for_break();
    for (;;) {
        if (line_done(line, size))
            return 1;
        if (broken || ended)
            return -1;
        if (!under_way)
            ask();
        if (!answered())
            return 0;
    }
}

int uci_wait_line(char *line, int size)
{
    int got;
    while ((got = uci_take_line(line, size)) == 0) {
        u32_ s = exec(WAIT, port_mask | CTRL_C, 0, 0, 0);
        if (s & CTRL_C)
            broken = 1;
        if (s & port_mask)
            amiga_setsignal(port_mask, port_mask);      /* Wait() has taken it; answered() asks for it */
    }
    return got;
}

static void input_close(void)
{
    if (under_way && asked_for > 1)
        printf("Return ends the program.\n");
    while (under_way && !answered())
        amiga_setsignal(exec(WAIT, port_mask, 0, 0, 0) & port_mask, port_mask);
    if (port_mask)
        exec(FREESIGNAL, port.signal, 0, 0, 0);     /* the shell's process runs the next program, too */
}

long uci_clock_ms(void)
{
    return (long)amiga_ticks() * 20;
}

#define FOR_THE_SYSTEM (256 * 1024ul)
int uci_room_for(long kilobytes)
{
    u32_ bytes = (u32_)kilobytes * 1024;
    return amiga_availmem(MEMF_LARGEST) >= bytes + 64 && amiga_availmem(0) >= bytes + FOR_THE_SYSTEM;
}

/* ---- the program ---- */

/* As in amiga/a500.c, whose words on it hold here: 72 of the stack's 96 KB for the search's frames. */
#define SEARCH_STACK (72L * 1024)

int main(int argc, char **argv)
{
    char here;
    void *task;
    long priority;
    (void)argc;
    (void)argv;
    search_stack_floor = (char *)((u32_)&here - SEARCH_STACK);
    search_stack_low = search_stack_floor - SEARCH_QUIET;
    if (!asm68k_layout_ok() || !eval_asm_layout_ok()) {
        printf("info string this build's routines do not fit its data\n");
        return 20;
    }
    init_tables();
    eval_init();
    search_init();
    a500_options(1);
    eval_use_tuned(1);                  /* builds the tables of the second fit */
    input_open();
    /* One step below the program that it works for. At the same priority a listener that reads its pipe letter by letter gets the
     * processor back only after 4/50 s for each: the answer to "isready" took 15 s to arrive (measured, emulated Amiga 4000). */
    task = (void *)exec(FINDTASK, 0, 0, 0, 0);
    priority = (long)exec(SETTASKPRI, ~0ul, 0, 0, task);
    uci_loop();
    input_close();
    exec(SETTASKPRI, (u32_)priority, 0, 0, task);
    return 0;
}

/* What amigaos.s and amigaos.c ask of a program with a screen: this one has none, and never runs without AmigaDOS. */
void screen_leave(void) { }
void bare_field(void) { }
void bare_say(const char *text) { (void)text; }
unsigned long bare_ticks(void) { return 0; }
void amiga_tune_tick(void) { }
void amiga_input_events(void) { }
void amiga_field_count(void) { }
