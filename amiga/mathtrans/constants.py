#!/usr/bin/env python3
"""constants.h for mathtrans.c, computed here to 90 digits: pi by Machin's formula, ln 2 and ln 10 by artanh series.
A series' coefficients are halved, so that every one of them is a fraction below one. Our own code, MIT licence."""
from decimal import Decimal as D, getcontext
from math import factorial
getcontext().prec = 90
def odd(x, alt):
    s, t, n = D(0), x, 1
    while abs(t) > D(10) ** -88: s += t / n; t *= -x * x if alt else x * x; n += 2
    return s
pi = 4 * (4 * odd(D(1) / 5, 1) - odd(D(1) / 239, 1)); ln2 = 2 * odd(D(1) / 3, 0); ln10 = 3 * ln2 + 2 * odd(D(1) / 9, 0)
def x(name, v):
    e = 0
    while v >= 1: v /= 2; e += 1
    while v < D(1) / 2: v *= 2; e -= 1
    m = int(v * 2 ** 64 + D(1) / 2); print("static const X %s = C(0x%08x, 0x%08x, %d);" % (name, m >> 32, m & 0xffffffff, e))
def row(name, count, vals):
    print("enum { %s = %d };" % count if isinstance(count, tuple) else "", end="\n" if count else "")
    print("static const u64 %s[] = {" % name); [print("    0x%016xull," % int(v * 2 ** 64 + D(1) / 2)) for v in vals]; print("};")
print("/* made by constants.py; do not edit */")
x("LN2", ln2); x("INVLN2", 1 / ln2); x("INVLN10", 1 / ln10); x("HALFPI", pi / 2); x("QUARTER", pi / 4); x("SIXTH", pi / 6)
x("SQRT3", D(3).sqrt()); x("TAN15", 2 - D(3).sqrt())
print("#define SQRTHALF 0x%016xull" % int(D(2).sqrt() / 2 * 2 ** 64))
row("EXPC", ("NEXPC", 16), [D(1) / 2 / factorial(k + 1) for k in range(16)])
row("ODD", None, [min(D(1) / 2, D(1) / 2) / (2 * k + 1) for k in range(13)]); print("enum { NLOG = 10, NATAN = 13 };")
row("SINC", ("NSIN", 9), [D(1) / 2 / factorial(2 * k + 1) for k in range(9)])
row("COSC", ("NCOS", 10), [D(1) / 2 / factorial(2 * k) for k in range(10)])
t = int(2 / pi * 2 ** 256); print("static const u32 TWOPI[8] = {", ", ".join("0x%08xu" % (t >> (224 - 32 * i) & 0xffffffff) for i in range(8)), "};")
