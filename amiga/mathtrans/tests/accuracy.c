/* Every function against quadruple precision: random numbers over the whole format, the edges, and dense runs.
 * Our own code, MIT licence. */
#include <quadmath.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../mathtrans.c"
#include <sys/mman.h>
typedef __float128 Q;
static Q val(u32 a) { if (!(a >> 8)) return 0; Q v = ldexpq((Q)(a >> 8), (int)(a & 127) - 64 - 24); return a & 0x80 ? -v : v; }
static u32 want(Q v, u32 *cc) { /* the correctly rounded FFP number */
    *cc = 0; if (v == 0) { *cc = CC_Z; return 0; }
    int neg = v < 0, e; if (isinfq(v)) { *cc = CC_V | (neg ? CC_N : 0); return neg ? 0xffffffff : 0xffffff7f; } Q m = frexpq(fabsq(v), &e); u32 i = (u32)floorq(ldexpq(m, 24) + 0.5Q); if (i == 1u << 24) { i >>= 1; e++; }
    e += 64; if (e < 1) { *cc = CC_Z; return 0; } if (e > 127) { i = 0xffffff; e = 127; *cc = CC_V; }
    if (neg) *cc |= CC_N; return i << 8 | (neg ? 0x80 : 0) | e; }
static Q acosz(Q x) { return acosq(x); }
struct T { const char *n; u32 (*f)(u32, u32, u32 *); Q (*q)(Q); } T[] = {
 {"SPAtan", SPAtan_, atanq}, {"SPSin", SPSin_, sinq}, {"SPCos", SPCos_, cosq}, {"SPTan", SPTan_, tanq}, {"SPSinh", SPSinh_, sinhq}, {"SPCosh", SPCosh_, coshq},
 {"SPTanh", SPTanh_, tanhq}, {"SPExp", SPExp_, expq}, {"SPLog", SPLog_, logq}, {"SPLog10", SPLog10_, log10q}, {"SPSqrt", SPSqrt_, sqrtq}, {"SPAsin", SPAsin_, asinq}, {"SPAcos", SPAcos_, acosz}};
static unsigned long long s = 88172645463325252ull; static u32 rnd(void) { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s >> 16; }
static long idx(u32 a) { long v = (long)(a & 127) << 23 | ((a >> 8) & 0x7fffff); if (!(a >> 8)) v = -1; return a & 0x80 ? -v : v; }
int main(int ac, char **av) {
    long N = ac > 1 ? atol(av[1]) : 2000000; int bad = 0;
    for (unsigned t = 0; t < sizeof T / sizeof *T; t++) {
        long wrong = 0, ccw = 0, worst = 0; u32 at = 0, atc = 0; Q far = 0;
        for (long i = 0; i < N; i++) {
            u32 r = rnd(), a = (r | 0x80000000u), c, k; int m = i & 3, name = 0; (void)name;
            if (m == 1) a = (a & 0xffffff80u) | (60 + rnd() % 10);           /* near one */
            if (m == 2) a = (a & 0x80) | 0x80000000u | (rnd() % 64) << 8 | (rnd() % 2 ? 0x40 + rnd() % 3 : a & 127);
            if (m == 3) a = (a & 0x80) | 0xffffc000u | (rnd() % 64) << 8 | (rnd() % 2 ? 0x3f + rnd() % 3 : a & 127);
            if (i == 0) a = 0;
            Q x = val(a), y; if ((t == 8 || t == 9 || t == 10) && (x < 0 || (x == 0 && t != 10))) continue; if (t >= 11 && fabsq(x) > 1) continue;
            y = T[t].q(x); u32 w = want(y, &k), g = T[t].f(a, 0, &c);
            if (t >= 1 && t <= 3 && (a & 127) > 84 && a >> 8) k |= CC_V;
            if (c != k) { if (!ccw++) atc = a; }
            if (g != w) { long d = labs(idx(g) - idx(w)); wrong++; if (d > worst) worst = d, at = a; }
            if (y != 0 && !(k & CC_Z) && fabsq(y) < val(0xffffff7f)) { Q e = fabsq(val(g) - y) / ldexpq(1, (int)(w & 127) - 64 - 24); if (e > far) far = e; }
        }
        printf("%-8s %ld values: %ld not the nearest (worst %ld steps, at %08x), error at most %.6f of the last bit; condition codes wrong %ld (%08x)\n", T[t].n, N, wrong, worst, at, (double)far, ccw, atc);
        bad += worst > 1 || ccw || far > 0.50001Q;
    }
    long wr = 0; u32 at0 = 0, at1 = 0, c, k; Q far = 0;
    for (long i = 0; i < N; i++) { u32 b = (rnd() | 0x80000000u) & 0xffffff7fu, e = rnd() | 0x80000000u; e = (e & 0xffffff80u) | (rnd() % 72); if (i & 1) b = (b & 0xffffff00u) | (56 + rnd() % 16); if ((i & 7) == 7) { b = (rnd() & 1 ? 0x80000000u | (rnd() % 99) << 8 | 65 : 0xffffff00u - ((rnd() % 99) << 8) | 64); e = (e & 0xffffff80u) | (64 + rnd() % 30); }
        Q y = powq(val(b), val(e)); u32 w = want(y, &k), g = SPPow_(b, e, &c); if (g != w || c != k) { if (!wr++) at0 = e, at1 = b; } if (!(k & 6)) { Q z = fabsq(val(g) - y) / ldexpq(1, (int)(w & 127) - 88); if (z > far) far = z; } }
    printf("SPPow    %ld pairs: %ld not the nearest or codes wrong (%08x ^ %08x), error at most %.6f of the last bit\n", N, wr, at1, at0, (double)far); bad += far > 0.50001Q;
    u32 *out = mmap((void *)0x20000000, 4096, 3, 0x32, -1, 0); wr = 0;
    for (long i = 0; i < N; i++) { u32 a = rnd() | 0x80000000u, c2, g = SPSincos_(a, (u32)(unsigned long)out, &c), c1; wr += g != SPSin_(a, 0, &c1) || c != c1 || *out != SPCos_(a, 0, &c2); }
    printf("SPSincos %ld values: %ld unlike SPSin and SPCos\n", N, wr); bad += wr != 0; wr = 0; long w2 = 0;
    for (long i = 0; i < N; i++) { u32 a = rnd() | 0x80000000u, g = SPTieee_(a, 0, &c), h; float f; if (!(a & 127)) continue; memcpy(&f, &g, 4); wr += (Q)f != val(a) || c != (a & 0x80 ? CC_N : 0); h = SPFieee_(g, 0, &c); w2 += h != a;
        g = rnd() ^ rnd() << 9; memcpy(&f, &g, 4); if (f != f || f - f != 0) continue; h = want(f, &k); w2 += SPFieee_(g, 0, &c) != h || c != k; }
    printf("SPTieee  %ld wrong; SPFieee %ld wrong\n", wr, w2); bad += wr || w2;
    /* the steps inside: the product and the quotient of two fractions, against 128 bits */
    { long wm = 0, wq = 0, we = 0; for (long i = 0; i < N; i++) { X a = norm((u64)rnd() << 32 | rnd() | 1ull << 63, 0, 0), b = norm((u64)rnd() << 32 | rnd() | 1ull << 63, 0, 0); if (i % 3 == 1) b.m = a.m + (int)(rnd() % 5) - 2 | 1ull << 63; if (i % 3 == 2) b.m |= 0x7fffffffull << 32, a.m &= ~(u64)0 << 20;
        unsigned __int128 p = (unsigned __int128)a.m * b.m; u64 hi = p >> 64, d = hi - mulh(a.m, b.m); wm += d > 2; X q = quot(a, b); unsigned __int128 n = (unsigned __int128)a.m << 63, w = a.m >= b.m ? n / b.m : ((unsigned __int128)a.m << 64) / b.m; long long z = (long long)(q.m - (u64)w); wq += (z > 2 || z < -2 || q.e != (a.m >= b.m)) && !(a.m == b.m && q.m >= ~1ull); }
      for (int i = -120; i < 120; i++) { X x = norm((u64)(i < 0 ? -i : i) << 56, 8, i < 0), r = expo(x); Q y = expq((Q)i / 2 * 2), g = ldexpq((Q)r.m, r.e - 64); we += fabsq(g / y - 1) > 4e-15Q; X l = i > 0 ? loga(x) : one(), t = i > 0 ? arc(x) : one(); if (i > 0) { we += i > 1 && fabsq(ldexpq((Q)l.m, l.e - 64) / logq(i) - 1) > 4e-15Q; we += fabsq(ldexpq((Q)t.m, t.e - 64) / atanq(i) - 1) > 4e-15Q; } }
      printf("inside: %ld products, %ld quotients, %ld series wrong\n", wm, wq, we); bad += wm || wq || we; }
    /* the edges: function, D0, D1, the result, the condition codes */
    static const struct { const char *n; u32 (*f)(u32, u32, u32 *), a, b, r, c; } E[] = {
        {"ln 0", SPLog_, 0, 0, 0xffffffff, 10}, {"ln -1", SPLog_, 0x800000c1, 0, 0, 6}, {"log 0", SPLog10_, 0, 0, 0xffffffff, 10}, {"ln -4", SPLog_, 0x800000c3, 0, 0xb1721841, 2},
        {"sqrt -4", SPSqrt_, 0x800000c3, 0, 0x80000042, 2}, {"sqrt 0", SPSqrt_, 0, 0, 0, 4}, {"asin 2", SPAsin_, 0x80000042, 0, 0xffffffff, 10}, {"acos -2", SPAcos_, 0x800000c2, 0, 0xffffffff, 10},
        {"asin -1", SPAsin_, 0x800000c1, 0, 0xc90fdbc1, 8}, {"acos -1", SPAcos_, 0x800000c1, 0, 0xc90fdb42, 0}, {"0^0", SPPow_, 0, 0, 0x80000041, 0}, {"0^2", SPPow_, 0, 0x80000042, 0, 4}, {"0^-1", SPPow_, 0, 0x800000c1, 0xffffff7f, 2},
        {"-2^2", SPPow_, 0x800000c2, 0x80000042, 0x80000043, 2}, {"2^3", SPPow_, 0x80000042, 0xc0000042, 0x80000044, 0}, {"2^64", SPPow_, 0x80000042, 0x80000047, 0xffffff7f, 2}, {"e^0", SPExp_, 0, 0, 0x80000041, 0},
        {"e^50", SPExp_, 0xc8000046, 0, 0xffffff7f, 2}, {"e^-50", SPExp_, 0xc80000c6, 0, 0, 4}, {"sinh -50", SPSinh_, 0xc80000c6, 0, 0xffffffff, 10}, {"inf", SPFieee_, 0x7f800000, 0, 0xffffff7f, 2}, {"-inf", SPFieee_, 0xff800000, 0, 0xffffffff, 10}, {"tanh 60", SPTanh_, 0xf0000046, 0, 0x80000041, 0} };
    for (unsigned i = 0; i < sizeof E / sizeof *E; i++) { u32 g = E[i].f(E[i].a, E[i].b, &c); if (g != E[i].r || c != E[i].c) { printf("edge %s: %08x cc%x, not %08x cc%x\n", E[i].n, g, c, E[i].r, E[i].c); bad++; } }
    printf("%d edges\n", (int)(sizeof E / sizeof *E));
    puts(bad ? "FAILED" : "all good"); return bad; }
