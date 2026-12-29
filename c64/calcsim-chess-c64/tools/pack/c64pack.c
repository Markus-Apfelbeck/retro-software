/* c64pack.c: packs a C64 program file for the unpacker in unpack.a.
 *
 *   c64pack IN.prg STREAM.bin PARAMS.a [FROM TO]
 *
 * A stock C64 loads about 400 bytes a second from a 1541, so every byte taken out of the file saves 2.5 ms of waiting.
 *
 * The coding. The program is written as a row of single bytes and of copies from what is already unpacked (J. Ziv and A. Lempel,
 * "A universal algorithm for sequential data compression", 1977; the bit in front of every item: J. A. Storer and T. G. Szymanski,
 * "Data compression via textual substitution", 1982). Bits are taken from the top of a byte, and whole bytes stand between them:
 *
 *   1, byte                    the byte itself
 *   0, length, class, distance a copy of 2 to 256 bytes from 1 to 65535 bytes before
 *   0, 1 1 1 1 1 1 1 1 ...     a length above 255: the end
 *
 * The length less one is written in Elias's gamma code (P. Elias, "Universal codeword sets and representations of the integers", 1975),
 * its bits interleaved: from 1 upward, "1 b" appends the bit b, "0" ends. The distance has a class of two bits and that class's number
 * of further bits (the plan of RFC 1951, section 3.2.5). There are four classes for copies of two bytes and four for longer ones; their
 * widths are fitted to the file and written into the unpacker. Of 8 or more further bits the last eight are a whole byte.
 *
 * The parsing is exact for given widths: the cheapest way from every position to the end, found from the end backwards. For each length
 * the nearest earlier place is enough, because a nearer one never costs more. The widths are then changed one at a time as long as the
 * file gets shorter.
 *
 * With FROM and TO (hex) the program lies in two pieces, up to FROM and from TO on, and what the file has between them is left out: the
 * RAM there is the unpacker's or lies under the I/O chips. The end's code stands behind each piece. A copy never reaches from one piece
 * into the other, since their distance in memory is another one.
 *
 * Where it is unpacked: the unpacker first moves the stream up so that it ends below TOP and then writes the program from below. The
 * tool unpacks the result itself and checks that no byte is written over a part of the stream that is still to be read. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { MAXN = 65536, MAXLEN = 256, TOP = 0xcf00 };
static unsigned char in[MAXN + 2], *d = in + 2, out[2 * MAXN], chk[MAXN];
static int n, mid, to, *near_[MAXN], longest[MAXN], cost[MAXN + 1], len[MAXN], width[8], base[8], pairs[8] = {4, 6, 8, 11, 5, 8, 11, 14};
static unsigned char bits_of[2][MAXN];

static int gamma_bits(int v) { int b = 0; while (v >> (b + 1)) b++; return 2 * b + 1; }

/* cls(l, o): the class of distance o for a copy of l bytes, -1: too far */
static int cls(int l, int o) { for (int c = l == 2 ? 0 : 4, e = c + 4; c < e; c++) if (o >= base[c] && o < base[c] + (1 << width[c])) return c; return -1; }

static void matches(void)
{
    static int head[65536], prev[MAXN];
    memset(head, -1, sizeof head);
    for (int i = 0; i < n; i++) {
        int best = 1;
        near_[i] = calloc(MAXLEN + 1, sizeof(int));
        if (i == mid) memset(head, -1, sizeof head);
        if (i + 1 < (i < mid ? mid : n)) {
            int k = d[i] | d[i + 1] << 8;
            for (int j = head[k]; j >= 0 && best < MAXLEN && i + best < (i < mid ? mid : n); j = prev[j]) {
                int l = 0;
                if (d[j + best] != d[i + best]) continue;
                while (l < MAXLEN && i + l < (i < mid ? mid : n) && d[j + l] == d[i + l]) l++;
                for (int x = best + 1; x <= l; x++) near_[i][x] = i - j;
                if (l > best) best = l;
            }
            prev[i] = head[k];
            head[k] = i;
        }
        longest[i] = best;
    }
}

static int parse(void)
{
    for (int t = 0; t < 2; t++) {
        for (int c = 4 * t, b = 1; c < 4 * t + 4; c++) { base[c] = b; b += 1 << width[c]; }
        for (int o = 1; o < n; o++) { int c = cls(2 + t, o); bits_of[t][o] = c < 0 ? 255 : 2 + width[c]; }
    }
    cost[n] = 1 + 17;
    for (int i = n - 1; i >= 0; i--) {
        cost[i] = 9 + cost[i + 1];
        len[i] = 1;
        for (int l = 2; l <= longest[i]; l++) {
            int b = bits_of[l > 2][near_[i][l]], c = 1 + gamma_bits(l - 1) + b + cost[i + l];
            if (b < 255 && c < cost[i]) { cost[i] = c; len[i] = l; }
        }
    }
    return cost[0];
}

static int wp, bp, left; /* the next free byte, the byte that takes bits, its free bits */
static void bit(int b) { if (!left) { bp = wp++; out[bp] = 0; left = 8; } out[bp] |= b << --left; }
static void bits(int v, int k) { while (k--) bit(v >> k & 1); }
static void put_gamma(int v) { int b = 0; while (v >> (b + 1)) b++; while (b--) { bit(1); bit(v >> b & 1); } bit(0); }

static void die(const char *s) { fprintf(stderr, "c64pack: %s\n", s); exit(1); }

/* The unpacker's steps on the host: compare, and find how near the writing comes to the reading. */
static int rp, rb, rn;
static int rbit(void) { if (!rn) { rb = out[rp++]; rn = 8; } return rb >> --rn & 1; }
static int unpack(int stream, int load)
{
    int p = 0, gap = 1 << 20;
    for (;;) {
        if (rbit()) chk[p++] = out[rp++];
        else {
            int v = 1, c, w, o = 0;
            while (rbit()) if ((v = 2 * v + rbit()) > 255) break;
            if (v > 255 && p == mid && mid < n) { load = to - mid; continue; }
            if (v > 255) { if (p != n || memcmp(chk, d, n)) die("the stream does not unpack to the input"); return gap; }
            c = (v > 1 ? 4 : 0) + 2 * rbit(); c += rbit(); w = width[c];
            for (int k = w > 7 ? w - 8 : w; k; k--) o = 2 * o + rbit();
            if (w > 7) o = o << 8 | out[rp++];
            for (o += base[c], v++; v; v--, p++) chk[p] = chk[p - o];
        }
        if (load + p < TOP && stream + rp - (load + p) < gap) gap = stream + rp - (load + p);
    }
}

int main(int argc, char **argv)
{
    FILE *f;
    int best, better = 1, from, load, pages, gap, copies = 0;
    if (argc < 4 || argc > 6 || !(f = fopen(argv[1], "rb"))) die("usage: c64pack IN.prg STREAM.bin PARAMS.a [TOP | FROM TO]");	/* TOP, hexadecimal: where the program must end, for an unpacker elsewhere (the C128's) */
    n = fread(in, 1, MAXN, f) - 2;
    fclose(f);
    if (n < 2) die("no program");
    load = in[0] | in[1] << 8;
    mid = n;
    if (argc == 6) {
        from = strtol(argv[4], 0, 16) - load; to = strtol(argv[5], 0, 16);
        if (from < 2 || to - load < from || to - load >= n) die("no such pieces");
        memmove(d + from, d + to - load, n - (to - load));
        n -= to - load - from; mid = from;
    }
    if (load + mid > (argc == 5 ? (int)strtol(argv[4], NULL, 16) : TOP)) die("the program reaches the unpacker");
    matches();
    memcpy(width, pairs, sizeof width);
    best = parse();
    while (better) {
        better = 0;
        for (int c = 0; c < 8; c++)
            for (int s = -1; s < 2; s += 2) {
                int x = width[c];
                if (x + s < 0 || x + s > 15) continue;
                width[c] = x + s;
                if ((x = parse()) < best) { best = x; better = 1; } else width[c] -= s;
            }
    }
    parse();
    for (int i = 0; i < n; i += len[i]) {
        int l = len[i];
        if (i == mid) { bit(0); for (int k = 0; k < 8; k++) { bit(1); bit(1); } }
        if (l == 1) { bit(1); out[wp++] = d[i]; continue; }
        int o = near_[i][l], c = cls(l, o), w = width[c], r = o - base[c];
        copies++;
        bit(0); put_gamma(l - 1); bits(c & 3, 2);
        if (w > 7) { bits(r >> 8, w - 8); out[wp++] = r & 255; } else bits(r, w);
    }
    bit(0);
    for (int k = 0; k < 8; k++) { bit(1); bit(1); }
    pages = (wp + 255) / 256;
    gap = unpack(TOP - 256 * pages, load);
    if (gap < 0 && argc != 5) die("the program would overwrite its own stream");
    f = fopen(argv[2], "wb"); fwrite(out, 1, wp, f); fclose(f);
    char second[60] = "";
    if (mid < n) sprintf(second, "PART2 = $%04x\n", to);
    f = fopen(argv[3], "w");
    fprintf(f, "; written by c64pack from %d bytes at $%04x\n%sLOADAT = $%04x\nPAGES = %d\nTOP = $%04x\n!macro widths { !byte ", n, load, second, load, pages, TOP);
    for (int c = 0; c < 8; c++) fprintf(f, "%d%s", width[c], c < 7 ? ", " : " }\n!macro baselo { !byte ");
    for (int c = 0; c < 8; c++) fprintf(f, "%d%s", base[c] & 255, c < 7 ? ", " : " }\n!macro basehi { !byte ");
    for (int c = 0; c < 8; c++) fprintf(f, "%d%s", base[c] >> 8, c < 7 ? ", " : " }\n");
    fclose(f);
    printf("%d bytes -> %d (%.1f %%), %d copies, least distance from writing to reading %d bytes\n", n, wp, 100.0 * wp / n, copies, gap);
    return 0;
}
