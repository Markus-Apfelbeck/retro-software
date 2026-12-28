/* DataCache: switches the data cache of a 68040 on, with copyback, from the start script of a floppy of our own.
 *
 *     S/Startup-Sequence:   DataCache
 *
 * On an Amiga with a 68040 the system starts with the instruction cache alone. AmigaOS switches the data cache on later, with
 * SetPatch and 68040.library from the Workbench disk; a floppy without those files, or the free system ROM AROS, leaves it off,
 * and programs run more slowly. This command asks exec for it through its own call, CacheControl(), so the system knows. Which
 * memory may be cached stays the system's decision, by its memory map: chip memory and the custom chips are not.
 *
 * It says in one line what it did, and always returns 0, so that a script goes on. It changes nothing
 *   - unless exec is version 37 or newer (older ones have no CacheControl) and names a 68040, and no 68060;
 *   - when the data cache is on already;
 *   - when the left mouse button is held down: the way to leave the cache off;
 *   - when Workbench is running or the command was started by its icon: it is for a floppy's start only.
 *
 * Risk: an expansion card or driver that moves data past the processor without telling exec (CachePreDMA) can show faults
 * with the data cache on. That is so with SetPatch as well. The left mouse button is there for this.
 *
 * Sources: Amiga ROM Kernel Reference Manual: Includes and Autodocs, 3rd ed. (Addison-Wesley 1991): exec.library
 * CacheControl, FindTask; dos.library Output, Write; exec/execbase.h, dos/dosextens.h. Amiga Hardware Reference Manual, 3rd ed.
 * (1991), appendix F: CIA-A port A, bit 6, the left mouse button.
 *
 * Copyright (c) 2026 Markus Apfelbeck. MIT licence, see LICENSE. */
typedef unsigned int u32; typedef unsigned short u16; typedef unsigned char u8;

/* A library call: the base in A6, D0 to D3, A0 and A1; the entry points below are offsets from the base. */
extern u32 call(u32 base, int offset, u32 d0, u32 d1, u32 d2, u32 d3, u32 a0, u32 a1);
__asm__(".text\n.globl entry\nentry: bsr start\n moveq #0,%d0\n rts\n"
"call: movem.l %d2-%d7/%a2-%a6,-(%sp)\n move.l 48(%sp),%a6\n move.l %a6,%a5\n add.l 52(%sp),%a5\n movem.l 56(%sp),%d0-%d3\n"
" movem.l 72(%sp),%a0-%a1\n jsr (%a5)\n movem.l (%sp)+,%d2-%d7/%a2-%a6\n rts\n"
".balign 2\n.asciz \"$VER: DataCache 1.0 (28.12.2026)\"\n.balign 2\n");

enum { FORBID = -132, FINDTASK = -294, GETMSG = -372, REPLYMSG = -378, WAITPORT = -384, CLOSELIB = -414, OPENLIB = -552, CACHECONTROL = -648 }; /* exec */
enum { DOS_WRITE = -48, DOS_OUTPUT = -60 };
enum { LIB_VERSION = 20, ATTNFLAGS = 296, PR_MSGPORT = 92, PR_CLI = 172 };
enum { AFF_68040 = 1 << 3, AFF_68060 = 1 << 7 };
#define CACRF_ENABLEI  0x00000001u
#define CACRF_ENABLED  0x00000100u
#define CACRF_COPYBACK 0x80000000u

static void say(u32 dos, const char *s) {
    u32 n = 0, out = call(dos, DOS_OUTPUT, 0, 0, 0, 0, 0, 0);
    while (s[n]) n++;
    if (out) call(dos, DOS_WRITE, 0, out, (u32)s, n, 0, 0);
}

static const char *cache(u32 exec) {
    const u32 want = CACRF_COPYBACK | CACRF_ENABLED | CACRF_ENABLEI;
    u16 cpu = *(volatile u16 *)(exec + ATTNFLAGS);
    if (*(volatile u16 *)(exec + LIB_VERSION) < 37 || (cpu & (AFF_68040 | AFF_68060)) != AFF_68040) return "Data cache: nothing to do on this processor or system.\n";
    if (call(exec, FINDTASK, 0, 0, 0, 0, 0, (u32)"Workbench")) return "Data cache: left as it is, Workbench is running.\n";
    if (call(exec, CACHECONTROL, 0, 0, 0, 0, 0, 0) & CACRF_ENABLED) return "Data cache: on already.\n";
    if (!(*(volatile u8 *)0xbfe001 & 0x40)) return "Data cache: left off (left mouse button).\n";
    call(exec, CACHECONTROL, want, want, 0, 0, 0, 0);
    if (!(call(exec, CACHECONTROL, 0, 0, 0, 0, 0, 0) & CACRF_ENABLED)) return "Data cache: the system keeps it off.\n";
    return "Data cache: on (left mouse button at the start: off).\n";
}

void start(void) {
    u32 exec = *(volatile u32 *)4, me = call(exec, FINDTASK, 0, 0, 0, 0, 0, 0), dos;
    if (!*(volatile u32 *)(me + PR_CLI)) { /* started by an icon: take Workbench's message, change nothing, give it back at the end */
        u32 msg;
        call(exec, WAITPORT, 0, 0, 0, 0, me + PR_MSGPORT, 0);
        msg = call(exec, GETMSG, 0, 0, 0, 0, me + PR_MSGPORT, 0);
        call(exec, FORBID, 0, 0, 0, 0, 0, 0);
        call(exec, REPLYMSG, 0, 0, 0, 0, 0, msg);
        return;
    }
    dos = call(exec, OPENLIB, 0, 0, 0, 0, 0, (u32)"dos.library");
    if (!dos) return;
    say(dos, cache(exec));
    call(exec, CLOSELIB, 0, 0, 0, 0, 0, dos);
}
