/*
 * book.c -- the opening book of the A500 program: one file on the disk, held in chip memory.
 *
 * The file (written by tools/book/pack.py), every number big-endian:
 *
 *   0  "WILLBOOK"      8  version (u16, 1)      10  moves n (u16)      12  0 (u32)
 *  16  n records of 6 bytes, sorted by key:  the position's key (u32),
 *      the move (u16): from (6 bits, 8 x rank + file) | to (6) | weight 1-15 (4)
 *
 * A position's key is the low half of the engine's Zobrist key, with the en-passant square in it only
 * where a pawn stands ready to capture there: 1.d4 Nf6 2.c4 and 1.c4 Nf6 2.d4 are one position. The
 * book is thus a set of positions and not of lines, and a game that comes back to one of them by
 * another order of moves is in the book again. Two positions may share a key; a move is therefore
 * played only if it is legal, and the chance that a position outside the book meets one of its keys
 * is n / 2^32, about one in a million.
 *
 * Chip memory, because the search never reads the book: the expansion memory, which the custom chips
 * do not slow down in the same way, stays with the program, its stack and its tables. Where no chip
 * memory is left in one piece, any other will do. Without the file, or without room for it, the program
 * plays without a book.
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "book.h"
#ifdef WILLI_AMIGA
#include "amigaos.h"
#elif !defined(WILLI_BOOK_LINKED)
#include <stdio.h>
#include <stdlib.h>
#endif
#ifndef WILLI_AMIGA
#include <sys/time.h>
#endif

#define HEADER 16
#define RECORD 6
#define MOST 10000                      /* moves a book may have: 60 KB */

static const unsigned char *book;       /* the records, or 0 */
static int book_n;
static u32 state = 2463534242u;         /* xorshift32's (Marsaglia, J. Stat. Software 8/14, 2003) */
static int seeded;

static u32 get16(const unsigned char *p) { return ((u32)p[0] << 8) | p[1]; }
static u32 get32(const unsigned char *p) { return (get16(p) << 16) | get16(p + 2); }

static int header_moves(const unsigned char *h)
{
    int n = (int)get16(h + 10);
    return memcmp(h, "WILLBOOK", 8) == 0 && get16(h + 8) == 1 && n <= MOST ? n : 0;
}

#ifdef WILLI_AMIGA
/* dos.library: Open -30, Close -36 (Amiga ROM Kernel Reference Manual, dos/dos_lib) */
#define DOS_OPEN -30L
#define DOS_CLOSE -36L
#define MODE_OLDFILE 1005L
#define MEMF_ANY 0ul

static unsigned char *room;
static unsigned long room_size;

int book_open(const char *path)
{
    unsigned char head[HEADER];
    long fh, want, got = 0, r;
    book_close();
    fh = (long)amiga_call(amiga_dosbase, DOS_OPEN, 0, (long)path, MODE_OLDFILE, 0, 0, 0, 0, 0);
    if (!fh)
        return 0;
    if (amiga_read(fh, head, HEADER) == HEADER && (book_n = header_moves(head)) != 0) {
        want = (long)book_n * RECORD;
        room = (unsigned char *)amiga_allocmem((unsigned long)want, MEMF_CHIP);
        if (!room)
            room = (unsigned char *)amiga_allocmem((unsigned long)want, MEMF_ANY);
        if (room) {
            room_size = (unsigned long)want;
            while (got < want && (r = amiga_read(fh, room + got, want - got)) > 0)
                got += r;
            if (got == want)
                book = room;
        }
    }
    amiga_call(amiga_dosbase, DOS_CLOSE, 0, fh, 0, 0, 0, 0, 0, 0);
    if (!book)
        book_close();
    return book_n;
}

void book_close(void)
{
    if (room)
        amiga_freemem((unsigned long)room, room_size);
    room = 0;
    book = 0;
    book_n = 0;
}

/* The time since the start and the video beam's place on the screen (VHPOSR, $DFF006): a player's
 * moves come at no fixed time, so neither repeats from game to game. */
static u32 chance(void)
{
    return ((u32)amiga_ticks() << 16) ^ *(volatile unsigned short *)0xdff006;
}

#elif defined(WILLI_BOOK_LINKED)
/* The 68000 model of tools/m68k-run has no files: amiga/build.py links the book into its program. */
extern const unsigned char willi_book_data[];

int book_open(const char *path)
{
    (void)path;
    book_n = header_moves(willi_book_data);
    book = book_n ? willi_book_data + HEADER : 0;
    return book_n;
}

void book_close(void)
{
    book = 0;
    book_n = 0;
}

#else

static unsigned char *room;

int book_open(const char *path)
{
    unsigned char head[HEADER];
    FILE *f;
    book_close();
    f = fopen(path, "rb");
    if (!f)
        return 0;
    if (fread(head, 1, HEADER, f) == HEADER && (book_n = header_moves(head)) != 0) {
        room = (unsigned char *)malloc((size_t)book_n * RECORD);
        if (room && fread(room, RECORD, (size_t)book_n, f) == (size_t)book_n)
            book = room;
    }
    fclose(f);
    if (!book)
        book_close();
    return book_n;
}

void book_close(void)
{
    free(room);
    room = 0;
    book = 0;
    book_n = 0;
}
#endif

#ifndef WILLI_AMIGA
static u32 chance(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (u32)t.tv_sec * 1000003u ^ (u32)t.tv_usec;
}
#endif

int book_moves(void) { return book_n; }

void book_seed(u32 seed)
{
    state = seed ^ 2463534242u;
    if (!state)
        state = 1;
    seeded = 1;
}

/* A number from 0 to n - 1, n at most 65,536 (no long division on the 68000). */
static u32 draw(u32 n)
{
    int i;
    if (!seeded) {
        state ^= chance();
        if (!state)
            state = 1;
    }
    for (i = 0; i < 4; i++) {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
    }
    return ((state >> 16) * n) >> 16;
}

u32 book_key(const Board *b)
{
    u32 k = b->key_lo;
    if (b->ep != NO_SQ) {
        int pawn = MAKE_PIECE(b->side, PAWN), back = b->side == WHITE ? -16 : 16;
        if (SQUARES(b)[b->ep + back - 1] != pawn && SQUARES(b)[b->ep + back + 1] != pawn)
            k ^= z_ep_lo[FILE_OF(b->ep)];
    }
    return k;
}

u32 book_move(const Board *b)
{
    u32 moves[MAX_MOVES], fits[16], weight[16], sum = 0, key, r;
    int lo = 0, hi = book_n, n, k = 0, i;
    if (!book)
        return 0;
    key = book_key(b);
    while (lo < hi) {                   /* the first record whose key is not below the position's */
        int mid = (lo + hi) >> 1;
        if (get32(book + mid * RECORD) < key)
            lo = mid + 1;
        else
            hi = mid;
    }
    if (lo == book_n || get32(book + lo * RECORD) != key)
        return 0;
    n = gen_legal((Board *)b, moves);
    for (; lo < book_n && k < 16 && get32(book + lo * RECORD) == key; lo++) {
        u32 rec = get16(book + lo * RECORD + 4);
        int from = SQ((int)(rec >> 10) & 7, (int)(rec >> 13)), to = SQ((int)(rec >> 4) & 7, (int)(rec >> 7) & 7);
        for (i = 0; i < n; i++)
            if (M_FROM(moves[i]) == from && M_TO(moves[i]) == to && !M_PROMO(moves[i])) {
                fits[k] = moves[i];
                sum += weight[k++] = rec & 15;
            }
    }
    if (!sum)
        return 0;
    r = draw(sum);
    for (i = 0; r >= weight[i]; i++)
        r -= weight[i];
    return fits[i];
}
