/* CopyDrawer FROM TO: copies a drawer or a whole disk, with everything in it, into a new drawer: CopyDrawer DF1: RAM:Name
 * For a start floppy: a program from a write-protected disk then stands in a place where it can save. The first fault ends it
 * with return code 10 and a line that names the file. The protection bits are copied, dates and comments are not.
 * Calls: dos.library, The AmigaDOS Manual, 3rd ed. (Bantam, 1991). Our own code, MIT licence. */
typedef unsigned int u32;

/* a system call by its offset, with the registers that the calls here use */
extern u32 call(u32 base, int off, u32 d0, u32 d1, u32 d2, u32 d3, u32 a1);
/* the shell gives the arguments in A0 */
__asm__(".text\n.globl entry\nentry: move.l %a0,-(%sp)\n bsr start\n addq.l #4,%sp\n rts\n"
"call: movem.l %d2-%d7/%a2-%a6,-(%sp)\n move.l 48(%sp),%a6\n move.l %a6,%a5\n add.l 52(%sp),%a5\n movem.l 56(%sp),%d0-%d3\n move.l 72(%sp),%a1\n jsr (%a5)\n movem.l (%sp)+,%d2-%d7/%a2-%a6\n rts\n");

enum { OPEN = -30, CLOSE = -36, READ = -42, WRITE = -48, OUTPUT = -60, LOCK = -84, UNLOCK = -90, EXAMINE = -102, EXNEXT = -108,
       CREATEDIR = -120, IOERR = -132, SETPROTECTION = -186, OLDFILE = 1005, NEWFILE = 1006, SHARED = -2, NO_MORE_ENTRIES = 232 };
enum { PATH = 256, CHUNK = 32768 };

typedef struct { u32 key; int type; char name[108]; u32 protection, rest[35]; } Info;    /* struct FileInfoBlock */
typedef struct { u32 dos; char from[PATH], to[PATH]; char chunk[CHUNK]; } Work;

static int length(const char *s) { int n = 0; while (s[n]) n++; return n; }
static void say(Work *w, const char *s) { call(w->dos, WRITE, 0, call(w->dos, OUTPUT, 0, 0, 0, 0, 0), (u32)s, length(s), 0); }

/* the name behind the path of length n; 0 when it does not fit */
static int append(char *path, int n, const char *name) {
    int i, m = length(name);
    if (n + m + 2 > PATH) return 0;
    if (path[n - 1] != ':' && path[n - 1] != '/') path[n++] = '/';
    for (i = 0; i <= m; i++) path[n + i] = name[i];
    return 1;
}

static int copy_file(Work *w) {
    u32 in = call(w->dos, OPEN, 0, (u32)w->from, OLDFILE, 0, 0), out;
    int n = -1;
    if (!in) return 0;
    out = call(w->dos, OPEN, 0, (u32)w->to, NEWFILE, 0, 0);
    if (out) {
        while ((n = call(w->dos, READ, 0, in, (u32)w->chunk, CHUNK, 0)) > 0)
            if ((int)call(w->dos, WRITE, 0, out, (u32)w->chunk, n, 0) != n) { n = -1; break; }
        call(w->dos, CLOSE, 0, out, 0, 0, 0);
    }
    call(w->dos, CLOSE, 0, in, 0, 0, 0);
    return n == 0;
}

/* w->from to w->to, which is made here; both paths are as before afterwards */
static int copy_drawer(Work *w) {
    Info info __attribute__((aligned(4)));
    int n = length(w->from), m = length(w->to), ok;
    u32 made = call(w->dos, CREATEDIR, 0, (u32)w->to, 0, 0, 0), here;
    if (!made) return 0;
    call(w->dos, UNLOCK, 0, made, 0, 0, 0);
    here = call(w->dos, LOCK, 0, (u32)w->from, (u32)SHARED, 0, 0);
    if (!here) return 0;
    ok = call(w->dos, EXAMINE, 0, here, (u32)&info, 0, 0) && info.type > 0;
    while (ok && call(w->dos, EXNEXT, 0, here, (u32)&info, 0, 0)) {
        ok = append(w->from, n, info.name) && append(w->to, m, info.name) && (info.type > 0 ? copy_drawer(w) : copy_file(w))
            && call(w->dos, SETPROTECTION, 0, (u32)w->to, info.protection, 0, 0);
        w->from[n] = w->to[m] = 0;
        if (!ok) { say(w, "CopyDrawer: cannot copy "); say(w, info.name); say(w, "\n"); }
    }
    if (ok) ok = call(w->dos, IOERR, 0, 0, 0, 0, 0) == NO_MORE_ENTRIES;
    call(w->dos, UNLOCK, 0, here, 0, 0, 0);
    return ok;
}

/* the next word of the line into a path; 0 when there is none or it is too long */
static int word(const char **line, char *path) {
    const char *s = *line; int n = 0;
    while (*s == ' ') s++;
    for (; *s && *s != ' ' && *s != '\n'; path[n++] = *s++) if (n == PATH - 1) return 0;
    path[n] = 0; *line = s;
    return n;
}

int start(const char *line) {
    u32 exec = *(volatile u32 *)4, dos = call(exec, -552, 37, 0, 0, 0, (u32)"dos.library");   /* OpenLibrary */
    Work *w; int ok = 0;
    if (!dos) return 20;
    w = (Work *)call(exec, -684, sizeof *w, 1, 0, 0, 0);                                       /* AllocVec, MEMF_PUBLIC */
    if (w) {
        w->dos = dos;
        if (!word(&line, w->from) || !word(&line, w->to)) say(w, "Use: CopyDrawer FROM TO\n");
        else ok = copy_drawer(w);
        call(exec, -690, 0, 0, 0, 0, (u32)w);                                                  /* FreeVec */
    }
    call(exec, -414, 0, 0, 0, 0, dos);                                                         /* CloseLibrary */
    return ok ? 0 : 10;
}
