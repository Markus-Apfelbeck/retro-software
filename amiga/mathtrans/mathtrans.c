/* mathtrans.library: the seventeen functions of the Amiga's transcendental library for Motorola fast
 * floating point (FFP) numbers.
 *
 * Written from public descriptions only:
 *   - Amiga ROM Kernel Reference Manual: Libraries, 3rd ed. (Addison-Wesley 1992), "Math Libraries": the FFP
 *     format, the functions, the registers and the condition codes
 *     (https://wiki.amigaos.net/wiki/Math_Libraries);
 *   - Amiga ROM Kernel Reference Manual: Includes and Autodocs, 3rd ed. (1991), "mathtrans.library".
 * The series are the textbook ones (Abramowitz and Stegun, Handbook of Mathematical Functions, 1964, 4.1-4.6).
 *
 * An FFP number is a long: the mantissa in bits 31-8, a fraction in [1/2, 1) with its top bit set; the sign in
 * bit 7; the exponent plus 64 in bits 6-0. Zero is the long 0.
 *
 * Inside, a number is a sign, a 64-bit fraction in [1/2, 1) and an exponent, so that what is lost on the way stays
 * far below the last bit of the 24-bit result, which is rounded once, to nearest. Integers only: no FPU, no
 * other library.
 *
 * Every function gets D0, D1 and a place for the condition codes and returns D0; start.s holds the registers.
 *
 * Our own code, MIT licence.
 */
typedef unsigned int u32;
typedef unsigned long long u64;
typedef unsigned short u16;

enum { CC_V = 2, CC_Z = 4, CC_N = 8 };

/* value = (neg ? -1 : 1) * m / 2^64 * 2^e; zero has m = 0 */
typedef struct { u64 m; int e; int neg; } X;

/* 64-bit shifts by a variable, without the compiler's support library */
static u64 make(u32 h, u32 l) { union { u64 q; u32 w[2]; } u;
#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
    u.w[0] = h; u.w[1] = l;
#else
    u.w[1] = h; u.w[0] = l;
#endif
    return u.q; }
static u32 high(u64 a) { union { u64 q; u32 w[2]; } u; u.q = a;
#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
    return u.w[0];
#else
    return u.w[1];
#endif
}
static u64 right(u64 a, int n) {
    u32 h = high(a), l = (u32)a;
    if (n <= 0) return a;
    if (n >= 64) return 0;
    if (n >= 32) return make(0, h >> (n - 32));
    return make(h >> n, (l >> n) | (h << (32 - n)));
}
static u64 left(u64 a, int n) {
    u32 h = high(a), l = (u32)a;
    if (n <= 0) return a;
    if (n >= 64) return 0;
    if (n >= 32) return make(l << (n - 32), 0);
    return make((h << n) | (l >> (32 - n)), l << n);
}

/* 32 x 32 -> 64 from the 68000's 16 x 16 -> 32 */
static u64 mul32(u32 a, u32 b) {
#ifdef __mc68020__
    u32 h, l;
    __asm__("mulu.l %3,%0:%1" : "=d"(h), "=d"(l) : "1"(a), "dm"(b) : "cc");
    return make(h, l);
#else
    u16 ah = a >> 16, al = a, bh = b >> 16, bl = b;
    u32 ll = (u32)al * bl, lh = (u32)al * bh, hl = (u32)ah * bl, hh = (u32)ah * bh;
    u32 mid = (ll >> 16) + (u16)lh + (u16)hl;
    return make(hh + (lh >> 16) + (hl >> 16) + (mid >> 16), (mid << 16) | (u16)ll);
#endif
}
/* the upper half of 64 x 64, short of the exact one by at most 2 */
static u64 mulh(u64 a, u64 b) {
    u32 ah = high(a), al = (u32)a, bh = high(b), bl = (u32)b;
    u64 m1 = mul32(ah, bl), m2 = mul32(al, bh);
    u64 mid = (u64)(u32)m1 + (u32)m2 + high(mul32(al, bl));
    return mul32(ah, bh) + high(m1) + high(m2) + high(mid);
}

static X norm(u64 m, int e, int neg) {
    X r;
    if (!m) { r.m = 0; r.e = 0; r.neg = 0; return r; }
    if (!high(m)) { m = make((u32)m, 0); e -= 32; }
    while (!(high(m) & 0x80000000u)) { m += m; e--; }
    r.m = m; r.e = e; r.neg = neg;
    return r;
}
static X mul(X a, X b) { return norm(mulh(a.m, b.m), a.e + b.e, a.neg ^ b.neg); }
static X neg(X a) { if (a.m) a.neg ^= 1; return a; }
static X scale(X a, int n) { if (a.m) a.e += n; return a; }
static X add(X a, X b) {
    X t; int d; u64 s;
    if (!a.m) return b;
    if (!b.m) return a;
    if (a.e < b.e || (a.e == b.e && a.m < b.m)) { t = a; a = b; b = t; }
    d = a.e - b.e;
    s = right(b.m, d);
    if (a.neg != b.neg) return norm(a.m - s, a.e, a.neg);
    s += a.m;
    if (s < a.m) { a.m = right(s, 1) | make(0x80000000u, 0); a.e++; } else a.m = s;
    return a;
}
/* h:l / d for h < d: the 68020 and up divide so in one instruction */
static u32 divide(u32 h, u32 l, u32 d, u32 *rest) {
#if defined(__mc68020__)
    __asm__("divu.l %2,%0:%1" : "+d"(h), "+d"(l) : "dm"(d) : "cc");
    *rest = h;
    return l;
#elif defined(__m68k__)
    int i;
    for (i = 0; i < 32; i++) {
        int carry = (int)h < 0;
        h = (h << 1) | (l >> 31); l <<= 1;
        if (carry || h >= d) { h -= d; l |= 1; }
    }
    *rest = h;
    return l;
#else
    u64 a = make(h, l);
    *rest = (u32)(a % d);
    return (u32)(a / d);
#endif
}
/* one 32-bit digit of a / b, a < b (Knuth, The Art of Computer Programming 2, 4.3.1, algorithm D); a becomes the rest */
static u32 digit(u64 *a, u64 b) {
    u32 bh = high(b), ah = high(*a), q, rh; u64 p, r;
    if (ah >= bh) { q = 0xffffffffu; r = (u64)(u32)*a + bh; if (high(r)) goto fits; rh = (u32)r; }
    else q = divide(ah, (u32)*a, bh, &rh);
    p = mul32(q, (u32)b); r = make(rh, 0);
    while (p > r) {
        u64 n = r + make(bh, 0);
        q--; p -= (u32)b;
        if (n < r) { r = n; goto over; }
        r = n;
    }
    *a = r - p;
    return q;
over:
    *a = r - p;
    return q;
fits:
    p = mul32(q, (u32)b);
    *a = make((u32)r, 0) - p;
    return q;
}
/* the fractions in [1/2, 1) */
static X quot(X a, X b) {
    u32 q; int e = a.e - b.e;
    if (!a.m) return a;
    if (a.m >= b.m) { a.m = right(a.m, 1); e++; }
    q = digit(&a.m, b.m);
    return norm(make(q, digit(&a.m, b.m)), e, a.neg ^ b.neg);
}

static X ffp(u32 a) {
    X r;
    if (!(a & 0xffffff00u)) { r.m = 0; r.e = 0; r.neg = 0; return r; }
    return norm(make(a & 0xffffff00u, 0), (int)(a & 0x7f) - 64, (a >> 7) & 1);
}
/* to nearest; too large: the largest number of that sign and V; too small: zero.
 * The manual's smallest number is 2^-64, exponent 1 in the long; an argument may have exponent 0, no result has it. */
static u32 back(X a, u32 *cc) {
    u32 m, r; int e = a.e + 64;
    *cc = 0;
    if (!a.m) { *cc = CC_Z; return 0; }
    m = high(a.m);
    if (m >= 0xffffff80u) { m = 0x80000000u; e++; } else m = (m + 0x80) & 0xffffff00u;
    if (e < 1) { *cc = CC_Z; return 0; }
    if (e > 127) { *cc = CC_V; m = 0xffffff00u; e = 127; }
    r = m | (u32)e;
    if (a.neg) { r |= 0x80; *cc |= CC_N; }
    return r;
}

#define C(h, l, e) { ((u64)(h##u) << 32) | (l##u), e, 0 }
#include "constants.h"

static X one(void) { X r; r.m = make(0x80000000u, 0); r.e = 1; r.neg = 0; return r; }

/* c[0] + c[1] z + c[2] z^2 ..., the signs alternating when alt is set; 0 <= z < 1, every c <= 1: fixed point, 2^-64 */
static u64 series(const u64 *c, int n, u64 z, int alt) {
    u64 s = c[--n];
    while (n--) { u64 t = mulh(s, z); s = alt ? c[n] - t : c[n] + t; }
    return s;
}
static u64 fixed(X a) { return right(a.m, -a.e); }          /* 0 <= a < 1 */

/* e^x */
static X expo(X x) {
    X k, r; u32 n; u64 f;
    if (!x.m) return one();
    if (x.e > 8) { r = one(); r.e = x.neg ? -1000 : 1000; return r; }
    if (x.e < -60) return one();
    /* x = n ln 2 + r, 0 <= r < ln 2 */
    k = mul(x, INVLN2);
    n = k.e > 0 ? high(right(k.m, 32 - k.e)) : 0;
    if (x.neg) n++;
    r = add(x, neg(mul(norm(make(n, 0), 32, x.neg), LN2)));
    if (r.neg) { r = add(r, LN2); n = x.neg ? n + 1 : n - 1; }
    f = series(EXPC, NEXPC, fixed(r), 0);                    /* (e^r - 1) / 2 / ... : see constants.py */
    r = add(one(), mul(r, norm(f, 1, 0)));
    r.e += x.neg ? -(int)n : (int)n;
    return r;
}

/* ln x, x > 0: m in [sqrt 1/2, sqrt 2), 2 artanh((m - 1) / (m + 1)) + e ln 2 */
static X loga(X x) {
    int e = x.e; X s, z, r;
    x.e = 0;
    if (x.m < SQRTHALF) { x.e = 1; e--; }
    s = quot(add(x, neg(one())), add(x, one()));
    z = mul(s, s);
    r = scale(mul(s, norm(series(ODD, NLOG, fixed(z), 0), 0, 0)), 2);  /* ODD holds halves */
    if (e) r = add(r, mul(norm(make((u32)(e < 0 ? -e : e), 0), 32, e < 0), LN2));
    return r;
}

/* atan x, any x */
static X arc(X x) {
    int sign = x.neg, inv = 0, third = 0; X z, r;
    x.neg = 0;
    if (!x.m) return x;
    if (x.e > 0) { x = quot(one(), x); inv = 1; }
    if (x.e > 0) { r = QUARTER; r.neg = sign; return r; }    /* exactly 1 */
    if (x.m && (x.e > TAN15.e || (x.e == TAN15.e && x.m > TAN15.m))) {
        x = quot(add(mul(x, SQRT3), neg(one())), add(x, SQRT3)); third = 1;
    }
    z = mul(x, x);
    r = scale(mul(x, norm(series(ODD, NATAN, fixed(z), 1), 0, 0)), 1);
    if (third) r = add(r, SIXTH);
    if (inv) r = add(HALFPI, neg(r));
    r.neg ^= sign;
    return r;
}

static X root(X x) {
    /* bit by bit: the largest q of 56 bits with q^2 <= m; m is halved when the exponent is odd, and what is left over
     * makes the last bit odd, so that the rounding sees it */
    u64 m = x.m, rem = 0, q = 0; int i, e = x.e;
    if (!x.m) return x;
    if (e & 1) { m = right(m, 1); e++; }
    for (i = 0; i < 56; i++) {
        u64 t;
        rem = left(rem, 2) | (high(m) >> 30); m = left(m, 2);
        t = left(q, 2) | 1; q += q;
        if (rem >= t) { rem -= t; q |= 1; }
    }
    m = left(q, 8);
    if (rem) m |= 1;
    return norm(m, e / 2, 0);
}

/* the quadrant and the rest of |x| by pi/2: 24 bits of mantissa times the bits of 2/pi that matter */
static int turn(X *x) {
    X r; int q, w, b; u32 m, p[5], c; int i; u64 t;
    if (x->e < 0 || (x->e == 0 && x->m <= QUARTER.m)) return 0;   /* below pi/4 (its exponent is 0) */
    m = high(x->m) >> 8;                                      /* x = m 2^(e-24) */
    /* 2/pi = sum TWOPI[i] 2^-32(i+1); drop the words that give whole turns: bits above 2^(24 - e + 2) */
    b = x->e - 24 - 2;
    if (b < 0) b = 0;
    w = b >> 5; b &= 31;
    c = 0;
    for (i = 4; i >= 0; i--) {
        u32 v = TWOPI[w + i];
        if (b) v = (v << b) | (TWOPI[w + i + 1] >> (32 - b));
        t = mul32(v, m) + c; p[i] = (u32)t; c = high(t);
    }
    /* c.p[0..4] = m 2^(32 w + b) 2/pi (its whole turns gone); the point lies at bit: */
    i = x->e - 24 - 32 * w - b;                               /* times 2^i: -24 < i <= 2 */
    if (i >= 0) { q = (c << i) | (i ? p[0] >> (32 - i) : 0); }
    else q = i > -32 ? (int)(c >> -i) : 0;
    /* the fraction: 64 bits and more after the point */
    {
        u32 a[6]; int k, s = i < 0 ? 32 + i : i, o = i < 0 ? 0 : 1; u64 hi, lo; X l;
        a[0] = c; for (k = 0; k < 5; k++) a[k + 1] = p[k];
#define WORD(n) (s ? (a[o + (n)] << s) | (a[o + (n) + 1] >> (32 - s)) : a[o + (n)])
        hi = make(WORD(0), WORD(1)); lo = make(WORD(2), WORD(3 - (o ? 1 : 0)));
#undef WORD
        if (o) lo &= make(0xffffffffu, 0);
        r = norm(hi, 0, 0); l = norm(lo, -64, 0);
        r = add(r, l);
    }
    if (r.m && r.e == 0) { q++; r = add(r, neg(one())); }      /* more than half: from the next one */
    *x = mul(r, HALFPI);
    return q & 3;
}
static X sine(X x) { X z = mul(x, x); return x.m ? mul(x, norm(series(SINC, NSIN, fixed(z), 1), 1, 0)) : x; }
static X cosine(X x) { X z = mul(x, x); return norm(series(COSC, NCOS, fixed(z), 1), 1, 0); }
static void both(X x, X *s, X *c) {
    int sign = x.neg, q; X a, b;
    x.neg = 0; q = turn(&x);
    a = sine(x); b = cosine(x);
    if (q & 1) { X t = a; a = b; b = t; }
    if (q == 2 || q == 3) a = neg(a);
    if (q == 1 || q == 2) b = neg(b);
    if (sign) a = neg(a);
    *s = a; *c = b;
}

/* sinh x below 1/2 by its series, so that nothing cancels */
static X sinhx(X x) {
    X p;
    if (x.e < 0) { X z = mul(x, x); return x.m ? mul(x, norm(series(SINC, NSIN, fixed(z), 0), 1, 0)) : x; }
    p = expo(x);
    return scale(add(p, neg(quot(one(), p))), -1);
}
static X coshx(X x) { X p; x.neg = 0; p = expo(x); return scale(add(p, quot(one(), p)), -1); }

#define F(name) u32 name(u32 d0, u32 d1 __attribute__((unused)), u32 *cc)

F(SPAtan_) { return back(arc(ffp(d0)), cc); }
/* from 2^20 on the argument's last bit is too coarse for an angle: V, beside the right value for the number given */
static u32 angle(X r, u32 d0, u32 *cc) { u32 v = back(r, cc); if ((d0 & 0x7f) > 84 && (d0 & 0xffffff00u)) *cc |= CC_V; return v; }
F(SPSin_) { X s, c; both(ffp(d0), &s, &c); return angle(s, d0, cc); }
F(SPCos_) { X s, c; both(ffp(d0), &s, &c); return angle(c, d0, cc); }
F(SPTan_) { X s, c; both(ffp(d0), &s, &c); return angle(quot(s, c), d0, cc); }
F(SPSincos_) { X s, c; u32 skip; both(ffp(d0), &s, &c); *(u32 *)(__UINTPTR_TYPE__)d1 = back(c, &skip); return angle(s, d0, cc); }
F(SPSinh_) { return back(sinhx(ffp(d0)), cc); }
F(SPCosh_) { return back(coshx(ffp(d0)), cc); }
F(SPTanh_) { X x = ffp(d0); if (x.e > 5) { X r = one(); r.neg = x.neg; return back(r, cc); } return back(quot(sinhx(x), coshx(x)), cc); }
F(SPExp_) { return back(expo(ffp(d0)), cc); }
/* no logarithm: the lowest number and V */
static u32 nolog(u32 *cc) { *cc = CC_N | CC_V; return 0xffffffffu; }
F(SPLog_) { X x = ffp(d0); if (!x.m) return nolog(cc); { u32 r, v = x.neg ? CC_V : 0; x.neg = 0; r = back(loga(x), cc); *cc |= v; return r; } }
F(SPLog10_) { X x = ffp(d0); if (!x.m) return nolog(cc); { u32 r, v = x.neg ? CC_V : 0; x.neg = 0; r = back(mul(loga(x), INVLN10), cc); *cc |= v; return r; } }
/* D0 to the power D1 (one table of the manual has the two the other way round; programs call it so) */
F(SPPow_) {
    X x = ffp(d0), y = ffp(d1); u32 r, v = 0;
    if (!y.m) return back(one(), cc);
    if (!x.m) { if (!y.neg) { *cc = CC_Z; return 0; } *cc = CC_V; return 0xffffff7fu; }
    if (x.neg) { v = CC_V; x.neg = 0; }
    r = back(expo(mul(y, loga(x))), cc); *cc |= v; return r;
}
F(SPSqrt_) { X x = ffp(d0); u32 r, v = x.neg ? CC_V : 0; x.neg = 0; r = back(root(x), cc); *cc |= v; return r; }
F(SPTieee_) {
    u32 r;
    if (!(d0 & 0xffffff00u)) { *cc = CC_Z; return 0; }
    r = ((d0 & 0x80) << 24) | (((d0 & 0x7f) + 62) << 23) | ((d0 >> 8) & 0x7fffff);
    *cc = d0 & 0x80 ? CC_N : 0;
    return r;
}
F(SPFieee_) {
    int e = (int)((d0 >> 23) & 0xff) - 62; u32 r;
    if (e < 1) { *cc = CC_Z; return 0; }                     /* zero, and what is too small */
    r = (d0 << 8) | 0x80000000u;
    *cc = 0;
    if (e > 127) { r = 0xffffff00u; e = 127; *cc = CC_V; }
    r |= (u32)e;
    if (d0 & 0x80000000u) { r |= 0x80; *cc |= CC_N; }
    return r;
}
/* no such angle */
static u32 domain(u32 *cc) { *cc = CC_N | CC_V; return 0xffffffffu; }
F(SPAsin_) {
    X x = ffp(d0), a = x, c;
    a.neg = 0;
    if (a.e > 1 || (a.e == 1 && a.m > one().m)) return domain(cc);
    if (a.e == 1) { c = HALFPI; c.neg = x.neg; return back(c, cc); }
    return back(arc(quot(x, root(mul(add(one(), neg(a)), add(one(), a))))), cc);
}
F(SPAcos_) {
    X x = ffp(d0), a = x;
    a.neg = 0;
    if (a.e > 1 || (a.e == 1 && a.m > one().m)) return domain(cc);
    if (a.e == 1) { if (!x.neg) return back(add(a, neg(a)), cc); return back(scale(HALFPI, 1), cc); }
    return back(scale(arc(root(quot(add(one(), neg(x)), add(one(), x)))), 1), cc);
}
