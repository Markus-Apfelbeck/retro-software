/*
 * book.c -- the opening book of the A500 program: one file on the disk, held in memory.
 *
 * The file (written by tools/book/booktool.c), every number big-endian:
 *
 *   0  "WILLBOOK"      8  version (u16, 2)      10  positions p (u16)      12  moves m (u16)      14  0 (u16)
 *  16  256 pairs (u16, u16): the first position and the first move of each bucket, and a last pair p, m;
 *      a position's bucket is the upper 8 bits of its key
 *      p words, sorted by key: the next 16 bits of each position's key
 *      p bytes: the next 6 bits of the key | moves - 1 (2 bits); a zero byte where p is odd
 *      m moves (u16), those of a position together: from (6 bits, 8 x rank + file) | to (6) | weight 1-15 (4)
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
 * It takes its memory last, after the screen and the table. Without the file, or without room for it, the
 * program plays without a book.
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
#define BUCKETS (257 * 4)
#define MOST 10000                      /* positions, and moves, a book may have */
#define BOOK_LAST 20                    /* the longest line of the book ends before this move of a game */

static const unsigned char *book;       /* the file after its header, or 0 */
static int book_n, book_positions;
static const unsigned char *book_low, *book_list;      /* the positions' bytes, and the moves */
static u32 state = 2463534242u;         /* xorshift32's (Marsaglia, J. Stat. Software 8/14, 2003) */
static int seeded;

static u32 get16(const unsigned char *p) { return ((u32)p[0] << 8) | p[1]; }

/* The bytes after the header h, or 0: not a book. Sets the two counts. */
static long book_bytes(const unsigned char *h)
{
    book_positions = (int)get16(h + 10);
    book_n = (int)get16(h + 12);
    if (memcmp(h, "WILLBOOK", 8) != 0 || get16(h + 8) != 2 || book_positions > MOST || book_n > MOST)
        book_n = 0;
    return book_n ? BUCKETS + 2L * book_positions + ((book_positions + 1) & ~1) + 2L * book_n : 0;
}

static void book_at(const unsigned char *p)
{
    book = p;
    book_low = p + BUCKETS + 2L * book_positions;
    book_list = book_low + ((book_positions + 1) & ~1);
}

#ifdef WILLI_AMIGA
/* dos.library: Open -30, Close -36 (Amiga ROM Kernel Reference Manual, dos/dos_lib) */
#define DOS_OPEN -30L
#define DOS_CLOSE -36L
#define MODE_OLDFILE 1005L
#define MEMF_PUBLIC 1ul

static unsigned char *room;
static unsigned long room_size;

int book_open(const char *path)
{
    unsigned short words[HEADER / 2];
    unsigned char *head = (unsigned char *)words;
    long fh, want, got = 0, r;
    book_close();
    fh = (long)amiga_call(amiga_dosbase, DOS_OPEN, 0, (long)path, MODE_OLDFILE, 0, 0, 0, 0, 0);
    if (!fh)
        return 0;
    if (amiga_read(fh, head, HEADER) == HEADER && (want = book_bytes(head)) != 0) {
        room = (unsigned char *)amiga_allocmem((unsigned long)want, MEMF_PUBLIC);
        if (room) {
            room_size = (unsigned long)want;
            while (got < want && (r = amiga_read(fh, room + got, want - got)) > 0)
                got += r;
            if (got == want)
                book_at(room);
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

/* The time since the start and the video beam's place on the screen (VHPOSR, $DFF006; Amiga Hardware
 * Reference Manual): a player's moves come at no fixed time, so neither repeats from game to game. */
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
    book = 0;
    if (book_bytes(willi_book_data))
        book_at(willi_book_data + HEADER);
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
    unsigned short words[HEADER / 2];
    unsigned char *head = (unsigned char *)words;
    long want;
    FILE *f;
    book_close();
    f = fopen(path, "rb");
    if (!f)
        return 0;
    if (fread(head, 1, HEADER, f) == HEADER && (want = book_bytes(head)) != 0) {
        room = (unsigned char *)malloc((size_t)want);
        if (room && fread(room, 1, (size_t)want, f) == (size_t)want)
            book_at(room);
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
    u32 moves[MAX_MOVES], fits[4], weight[4], sum = 0, key, r;
    const unsigned char *bucket, *high, *low, *move;
    int left, count = 0, n, k = 0, i;
    if (!book || b->fullmove > BOOK_LAST)
        return 0;
    key = book_key(b) >> 2;
    bucket = book + (key >> 22) * 4;
    high = book + BUCKETS + 2 * get16(bucket);
    low = book_low + get16(bucket);
    move = book_list + 2 * get16(bucket + 2);
    key &= 0x3fffff;
    for (left = (int)(get16(bucket + 4) - get16(bucket)); left > 0; left--, high += 2, low++) {     /* about 15 */
        count = (*low & 3) + 1;
        if ((get16(high) << 6 | *low >> 2) == key)
            break;
        move += 2 * count;
    }
    if (left <= 0)
        return 0;
    n = gen_legal((Board *)b, moves);
    for (; count > 0; count--, move += 2) {
        u32 rec = get16(move);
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
