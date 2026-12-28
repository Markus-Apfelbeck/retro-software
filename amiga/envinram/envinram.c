/* EnvInRam: makes the directory RAM:Env and assigns ENV: to it, as Workbench's start script does, for a start floppy that has no
 * Workbench on it. Does nothing if ENV: is there already. Calls: dos.library CreateDir, Lock, UnLock, AssignLock, AmigaDOS Manual,
 * 3rd ed. (Bantam 1991). Our own code, MIT licence. */
typedef unsigned int u32;
extern u32 call(u32 base, int off, u32 d0, u32 d1, u32 d2, u32 d3, u32 a1);
__asm__(".text\n.globl entry\nentry: bsr start\n moveq #0,%d0\n rts\n"
"call: movem.l %d2-%d7/%a2-%a6,-(%sp)\n move.l 48(%sp),%a6\n move.l %a6,%a5\n add.l 52(%sp),%a5\n movem.l 56(%sp),%d0-%d3\n move.l 72(%sp),%a1\n jsr (%a5)\n movem.l (%sp)+,%d2-%d7/%a2-%a6\n rts\n");
void start(void) {
    u32 exec = *(volatile u32 *)4, dos = call(exec, -552, 37, 0, 0, 0, (u32)"dos.library"), me, old, l;
    if (!dos) return;
    me = call(exec, -294, 0, 0, 0, 0, 0); old = *(volatile u32 *)(me + 184); *(volatile u32 *)(me + 184) = ~0u; /* pr_WindowPtr: no requester while looking */
    l = call(dos, -84, 0, (u32)"ENV:", (u32)-2, 0, 0);
    *(volatile u32 *)(me + 184) = old;
    if (l) call(dos, -90, 0, l, 0, 0, 0);
    else {
        l = call(dos, -120, 0, (u32)"RAM:Env", 0, 0, 0);
        if (l) { call(dos, -90, 0, l, 0, 0, 0); l = call(dos, -84, 0, (u32)"RAM:Env", (u32)-2, 0, 0); }
        if (l && !call(dos, -612, 0, (u32)"ENV", l, 0, 0)) call(dos, -90, 0, l, 0, 0, 0);
    }
    call(exec, -414, 0, 0, 0, 0, dos);
}
