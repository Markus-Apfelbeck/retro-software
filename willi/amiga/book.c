/*
 * book.c -- the opening book of the A500 program: one file on the disk, held in memory.
 *
 * The file (written by tools/book/booktool.c), every number big-endian:
 *
 *   0  "WILLBOOK"      8  version (u16, 2)      10  positions p (u16)      12  moves m (u16)      14  sum (u16)
 *  16  256 pairs (u16, u16): the first position and the first move of each bucket, and a last pair p, m;
 *      a position's bucket is the upper 8 bits of its key
 *      p words, sorted by key: the next 16 bits of each position's key
 *      p bytes: the next 6 bits of the key | moves - 1 (2 bits); a zero byte where p is odd
 *      m moves (u16), those of a position together: from (6 bits, 8 x rank + file) | to (6) | weight 1-15 (4)
 *
 * The sum is that of everything after the header (book_sum()). A file that is too short, too long, of another sum or
 * not readable is not used at all: its numbers are places in memory.
 *
 * A position's key is the low half of the engine's Zobrist key, with the en-passant square in it only
 * where a pawn stands ready to capture there: 1.d4 Nf6 2.c4 and 1.c4 Nf6 2.d4 are one position. The
 * book is thus a set of positions and not of lines, and a game that comes back to one of them by
 * another order of moves is in the book again. A position outside the book meets one of its 30-bit keys with a
 * chance of p / 2^30, four in a million; so a move is played only if it is legal, and after BOOK_LAST moves of
 * a game the book is not asked any more.
 *
 * Every word of it stands at an even address: GCC 14 for the 68000 reads two neighbouring bytes as one word,
 * and at an odd address the 68000 answers that with an address error.
 *
 * In memory the part after the header lies in pages of 512 bytes, taken four at a time or one by one: beside the screen and the table an A500
 * has enough free memory for the book, but with KickSlopStart and two disk drives only in pieces of up to 7.5 KB.
 *
 * It takes its memory last, after the screen and the table. Without the file, or without room for it, the
 * program plays without a book and says so (a500.c, cmd_play()).
 *
 * Our own code, MIT licence.
 */
#include <string.h>
#include "board.h"
#include "movegen.h"
#include "book.h"
#ifdef WILLI_AMIGA
#include "amigaos.h"
#include "bare.h"
#elif !defined(WILLI_BOOK_LINKED)
#include <stdio.h>
#include <stdlib.h>
#endif
#ifndef WILLI_AMIGA
#include <sys/time.h>
#endif

#define HEADER 16
#define BUCKETS (257 * 4)
#define MOST 10000                      /* positions, and moves, a book may have */
#define BOOK_LAST 20                    /* the longest line of the book ends before this move of a game */

#define PAGE 512                        /* even, so that no word lies across two pages; small, for memory in many pieces */
#define PAGES ((int)((BOOK_BYTES - HEADER + PAGE - 1) / PAGE))
static const unsigned char *page[PAGES];        /* the file after its header; the first is 0 without a book */
static int book_n, book_positions;
static long book_low, book_list;        /* where the positions' bytes and the moves begin */
static u32 state = 2463534242u;         /* xorshift32's (Marsaglia, J. Stat. Software 8/14, 2003) */
static int seeded;

static u32 get16(const unsigned char *p) { return ((u32)p[0] << 8) | p[1]; }

/* The bytes after the header h, or 0: not a book. Sets the two counts. */
static long book_bytes(const unsigned char *h)
{
    long bytes;
    book_positions = (int)get16(h + 10);
    book_n = (int)get16(h + 12);
    if (memcmp(h, "WILLBOOK", 8) != 0 || get16(h + 8) != 2 || book_positions > MOST || book_n > MOST)
        book_n = 0;
    bytes = BUCKETS + 2L * book_positions + ((book_positions + 1) & ~1) + 2L * book_n;
    return book_n && bytes <= BOOK_BYTES - HEADER ? bytes : 0;
}

static void book_parts(void)
{
    book_low = BUCKETS + 2L * book_positions;
    book_list = book_low + ((book_positions + 1) & ~1);
}

static u32 at8(long at) { return page[at / PAGE][at % PAGE]; }
static u32 at16(long at) { return get16(page[at / PAGE] + at % PAGE); }

u32 book_sum(const unsigned char *p, long bytes, BookSum *sum)
{
    for (; bytes > 0; bytes -= 2, p += 2) {
        sum->a += get16(p);
        sum->b += sum->a;
    }
    return (sum->b ^ sum->b >> 16) & 0xffff;
}

#ifdef WILLI_BOOK_LINKED
/* The 68000 model of tools/m68k-run has no files: amiga/build.py links the book into its program. */
extern const unsigned char willi_book_data[];

int book_open(const char *path)
{
    long bytes = book_bytes(willi_book_data);
    BookSum sum = { 0, 0 };
    int i;
    (void)path;
    if (!bytes || book_sum(willi_book_data + HEADER, bytes, &sum) != get16(willi_book_data + 14)) {
        book_close();
        return BOOK_BAD;
    }
    for (i = 0; i < PAGES; i++)
        page[i] = willi_book_data + HEADER + (long)i * PAGE;
    book_parts();
    return BOOK_OPEN;
}

void book_close(void)
{
    page[0] = 0;
    book_n = 0;
}

#else
/* The few calls that differ: a file to read, and memory to hold it. */
#ifdef WILLI_AMIGA
/* dos.library: Open -30, Close -36 (Amiga ROM Kernel Reference Manual, dos/dos_lib) */
#define DOS_OPEN -30L
#define DOS_CLOSE -36L
#define MODE_OLDFILE 1005L
#define MEMF_PUBLIC 1ul
/* exec's FindTask, and in the process that it gives the window for AmigaDOS's requests (dos/dosextens.h, pr_WindowPtr):
 * with -1 there, a disk that cannot be read is an error at once and no question to the player. */
#define FIND_TASK -294L
#define PROCESS_WINDOW 184

typedef long File;
static File file_open(const char *path)
{
    if (amiga_bare)
        return bare_file(amiga_bare->key[2]);   /* the disk has one book */
    return (long)amiga_call(amiga_dosbase, DOS_OPEN, 0, (long)path, MODE_OLDFILE, 0, 0, 0, 0, 0);
}
static void file_close(File f)
{
    if (amiga_bare)
        bare_file_end();
    else
        amiga_call(amiga_dosbase, DOS_CLOSE, 0, f, 0, 0, 0, 0, 0, 0);
}
static long file_read(File f, unsigned char *to, long n) { return amiga_bare ? bare_read(to, n) : amiga_read(f, to, n); }
static unsigned char *room_take(long n) { return (unsigned char *)amiga_allocmem((unsigned long)n, MEMF_PUBLIC); }
static void room_give(unsigned char *p, long n) { amiga_freemem((unsigned long)p, (unsigned long)n); }
static long questions(long window)
{
    long *at, was;
    if (amiga_bare)
        return 0;
    at = (long *)(amiga_call(amiga_sysbase, FIND_TASK, 0, 0, 0, 0, 0, 0, 0, 0) + PROCESS_WINDOW);
    was = *at;
    *at = window;
    return was;
}
#else
typedef FILE *File;
static File file_open(const char *path) { return fopen(path, "rb"); }
static void file_close(File f) { fclose(f); }
static long file_read(File f, unsigned char *to, long n) { return (long)fread(to, 1, (size_t)n, f); }
static unsigned char *room_take(long n) { return (unsigned char *)malloc((size_t)n); }
static void room_give(unsigned char *p, long n) { (void)n; free(p); }
static long questions(long window) { return window; }
#endif

/* KickSlopStart gives a few pieces of 2 KB with less loss than many of 512 bytes, so four pages are taken as one
 * piece as long as there is one. */
#define BLOCK 4
static unsigned char whole[PAGES / BLOCK + 1];  /* this block of pages is one piece */

static long page_size(long rest) { return rest < PAGE ? rest : PAGE; }

static int read_all(File f, unsigned char *to, long n)
{
    long r;
    while (n > 0 && (r = file_read(f, to, n)) > 0) {
        to += r;
        n -= r;
    }
    return n == 0;
}

static int read_book(File f)
{
    unsigned short words[HEADER / 2];
    unsigned char *head = (unsigned char *)words;
    BookSum sum = { 0, 0 };
    u32 is = 0;
    long rest;
    int i;
    if (!read_all(f, head, HEADER) || (rest = book_bytes(head)) == 0)
        return BOOK_BAD;
    for (i = 0; rest > 0; i++, rest -= PAGE) {
        unsigned char *p;
        if (i % BLOCK == 0)
            whole[i / BLOCK] = rest > (BLOCK - 1) * PAGE && (page[i] = room_take(BLOCK * PAGE)) != 0;
        if (!whole[i / BLOCK])
            page[i] = room_take(PAGE);
        else if (i % BLOCK)
            page[i] = page[i - 1] + PAGE;
        p = (unsigned char *)page[i];
        if (!p)
            return BOOK_NO_ROOM;
        if (!read_all(f, p, page_size(rest)))
            return BOOK_BAD;
        is = book_sum(p, page_size(rest), &sum);
    }
    if (is != get16(head + 14))
        return BOOK_BAD;
    book_parts();
    return BOOK_OPEN;
}

int book_open(const char *path)
{
    long was = questions(-1);
    int is = BOOK_NONE;
    File f;
    book_close();
    f = file_open(path);
    if (f) {
        is = read_book(f);
        file_close(f);
    }
    questions(was);
    if (is != BOOK_OPEN)
        book_close();
    return is;
}

void book_close(void)
{
    int i;
    for (i = 0; i < PAGES; i++) {
        if (page[i] && (!whole[i / BLOCK] || i % BLOCK == 0))
            room_give((unsigned char *)page[i], whole[i / BLOCK] ? BLOCK * PAGE : PAGE);
        page[i] = 0;
    }
    book_n = 0;
}
#endif

#ifdef WILLI_AMIGA
/* The time since the start and the video beam's place on the screen (VHPOSR, $DFF006; Amiga Hardware
 * Reference Manual): a player's moves come at no fixed time, so neither repeats from game to game. */
static u32 chance(void)
{
    return ((u32)amiga_ticks() << 16) ^ *(volatile unsigned short *)0xdff006;
}

#else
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
    u32 moves[MAX_MOVES], fits[4], weight[4], sum = 0, key, r;
    long bucket, high, low, move;
    int left, count = 0, n, k = 0, i;
    if (!page[0] || b->fullmove > BOOK_LAST)
        return 0;
    key = book_key(b) >> 2;
    bucket = (long)(key >> 22) * 4;
    high = BUCKETS + 2 * (long)at16(bucket);
    low = book_low + (long)at16(bucket);
    move = book_list + 2 * (long)at16(bucket + 2);
    key &= 0x3fffff;
    for (left = (int)(at16(bucket + 4) - at16(bucket)); left > 0; left--, high += 2, low++) {     /* about 15 */
        count = (int)(at8(low) & 3) + 1;
        if ((at16(high) << 6 | at8(low) >> 2) == key)
            break;
        move += 2 * count;
    }
    if (left <= 0)
        return 0;
    n = gen_legal((Board *)b, moves);
    for (; count > 0; count--, move += 2) {
        u32 rec = at16(move);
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
