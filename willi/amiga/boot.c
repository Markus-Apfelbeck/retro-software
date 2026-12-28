/*
 * boot.c -- the boot block's work. On Kickstart it is the usual one: dos.library starts, and the disk's startup-sequence runs.
 *
 * On the AROS ROM, known by its aros.library, AmigaDOS takes too much memory for the game (bare.c). There the intro is loaded
 * here: its hunk file is read block by block from the header that mkadf.py has named in the last bytes of the
 * boot block, and its hunks are laid out in memory as LoadSeg() of Kickstart 1.3 does it.
 *
 * It has to fit into 1,024 bytes, and it runs where the ROM has put it: the addresses are relative to the program counter.
 *
 * Our own code, MIT licence.
 */
typedef unsigned long ULong;

#define AllocMem -198
#define FreeMem -210
#define FindResident -96
#define DoIO -456
#define SECTOR 512
#define DATA_BYTES 488
#define LONG_AT(at) (*(ULong *)(at))

/* A routine of exec's, with d0, d1 and a1 (boot.s). */
ULong exec(ULong base, long offset, ULong d0, ULong d1, ULong a1);

static int read_block(ULong base, ULong request, ULong n, ULong to)
{
    *(unsigned short *)(request + 28) = 2;      /* CMD_READ */
    LONG_AT(request + 36) = SECTOR;
    LONG_AT(request + 40) = to;
    LONG_AT(request + 44) = n << 9;
    return (char)exec(base, DoIO, 0, 0, request) == 0;
}

/* 0: AmigaDOS starts at *entry; 1: the intro does; -1: neither. */
int boot(ULong base, ULong request, ULong *entry, const ULong *keys)
{
    ULong resident = exec(base, FindResident, 0, 0, (ULong)"aros.library"), sector, file, size, n, at, hunk[4];
    const ULong *f;
    int i, k, hunks;
    if (!resident) {
        resident = exec(base, FindResident, 0, 0, (ULong)"dos.library");
        if (!resident)
            return -1;
        *entry = LONG_AT(resident + 22);        /* rt_Init */
        return 0;
    }
    entry[2] = keys[0];
    entry[3] = keys[1];
    entry[4] = keys[2];
    sector = exec(base, AllocMem, SECTOR, 2, 0);
    if (!sector || !read_block(base, request, keys[0], sector))
        return -1;
    size = LONG_AT(sector + 324) + DATA_BYTES;
    file = exec(base, AllocMem, size, 2, 0);    /* chip memory: the program needs nearly all of the other */
    if (!file)
        return -1;
    for (at = file; (n = LONG_AT(sector + 16)) != 0; at += DATA_BYTES) {
        if (!read_block(base, request, n, sector))
            return -1;
        for (i = 0; i < DATA_BYTES; i += 4)
            LONG_AT(at + i) = LONG_AT(sector + 24 + i);
    }
    f = (const ULong *)file + 2;                /* HUNK_HEADER, no names; how many, the first, the last, their sizes */
    hunks = (int)*f;
    f += 3;
    for (i = 0; i < hunks; i++) {
        n = ((*f & 0x3fffffff) << 2) + 8;
        hunk[i] = exec(base, AllocMem, n, *f++ & 0x40000000 ? 0x10002 : 0x10001, 0);
        if (!hunk[i])
            return -1;
        LONG_AT(hunk[i]) = n;
        hunk[i] += 8;
        if (i)
            LONG_AT(hunk[i - 1] - 4) = (hunk[i] - 4) >> 2;
    }
    for (i = 0; i < hunks; f++)
        switch (*f & 0xffff) {
        case 0x3e9:                             /* code, data: a length and as many longs */
        case 0x3ea:
            n = *++f;
            for (at = hunk[i]; n; n--, at += 4)
                LONG_AT(at) = *++f;
            break;
        case 0x3eb:                             /* BSS: clear already */
            f++;
            break;
        case 0x3ec:                             /* longs that hold an address: how many, in which hunk, where */
            while ((n = *++f) != 0)
                for (k = (int)*++f; n; n--)
                    LONG_AT(hunk[i] + *++f) += hunk[k];
            break;
        default:                                /* HUNK_END */
            i++;
        }
    exec(base, FreeMem, size, 0, file);
    exec(base, FreeMem, SECTOR, 0, sector);
    *entry = hunk[0] + 4;
    return 1;
}
