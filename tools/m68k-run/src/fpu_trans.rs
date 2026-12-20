//! The FPU's transcendental functions to extended precision: a 1:1 port of the project's
//! TypeScript model `m68k/src/fpu-trans.ts` (chip.m68k 1.1.2), written there from the functions' mathematical
//! definitions (series, identities, argument reduction by ln 2 and pi/2 with constants computed by
//! series). Each function returns an approximation at working precision P and a bound on its
//! error; the FPU asks again with twice the precision until the interval rounds to one result.
//!
//! One deviation: the TS caches PI, LN2 and LN10 at module level (the largest precision asked for
//! so far, process-wide); here the cache is [`TransCache`], one per FPU. A result can depend on
//! the cache's state only through the series' last bits, and only when two FPUs of one process
//! interleave; a machine has one FPU.

use crate::big::Big;

/// A binary floating-point value m * 2^e; m signed.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Bf {
    pub m: Big,
    pub e: i64,
}
/// A function's answer: the approximation, the exponent of its error bound (|error| < 2^err), or
/// `exact` when y is the exact value.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Approx {
    pub y: Bf,
    pub err: i64,
    pub exact: bool,
}

pub fn bit_len(m: &Big) -> i64 {
    m.bit_len() as i64
}
/// The exponent of the leading bit (i64::MIN for zero: the TS's -Infinity).
pub fn top(a: &Bf) -> i64 {
    if a.m.is_zero() { i64::MIN } else { a.e + bit_len(&a.m) - 1 }
}

fn norm(m: Big, e: i64, p: i64) -> Bf {
    let n = bit_len(&m);
    if n > p {
        let s = n - p;
        return Bf { m: m.shr(s as u64), e: e + s };
    }
    Bf { m, e }
}
fn bf(n: i64, e: i64) -> Bf {
    Bf { m: Big::from_i64(n), e }
}
fn bfb(m: Big, e: i64) -> Bf {
    Bf { m, e }
}
pub fn one() -> Bf {
    bf(1, 0)
}
fn neg(a: &Bf) -> Bf {
    Bf { m: a.m.neg(), e: a.e }
}
fn abs(a: &Bf) -> Bf {
    if a.m.is_neg() { neg(a) } else { a.clone() }
}
fn scale(a: &Bf, k: i64) -> Bf {
    Bf { m: a.m.clone(), e: a.e + k }
}
/// Sum to P bits (the smaller operand is kept to 8 bits below the result's last).
fn add(a: &Bf, b: &Bf, p: i64) -> Bf {
    if a.m.is_zero() {
        return norm(b.m.clone(), b.e, p);
    }
    if b.m.is_zero() {
        return norm(a.m.clone(), a.e, p);
    }
    let f = i64::max(top(a), top(b)) - p - 8;
    let am = if a.e >= f { a.m.shl((a.e - f) as u64) } else { a.m.shr((f - a.e) as u64) };
    let bm = if b.e >= f { b.m.shl((b.e - f) as u64) } else { b.m.shr((f - b.e) as u64) };
    norm(am.add(&bm), f, p)
}
fn sub(a: &Bf, b: &Bf, p: i64) -> Bf {
    add(a, &neg(b), p)
}
/// The exact sum.
fn add_exact(a: &Bf, b: &Bf) -> Bf {
    let f = i64::min(a.e, b.e);
    Bf { m: a.m.shl((a.e - f) as u64).add(&b.m.shl((b.e - f) as u64)), e: f }
}
fn mul(a: &Bf, b: &Bf, p: i64) -> Bf {
    norm(a.m.mul(&b.m), a.e + b.e, p)
}
fn div(a: &Bf, b: &Bf, p: i64) -> Bf {
    let sh = i64::max(0, p + 2 + bit_len(&b.m) - bit_len(&a.m));
    norm(a.m.shl(sh as u64).div(&b.m), a.e - sh - b.e, p)
}
fn isqrt(n: &Big) -> Big {
    if *n < Big::from_u64(2) {
        return n.clone();
    }
    let mut x = Big::pow2((bit_len(n) as u64).div_ceil(2));
    loop {
        let y = x.add(&n.div(&x)).shr(1);
        if y >= x {
            return x;
        }
        x = y;
    }
}
fn sqrt(a: &Bf, p: i64) -> Bf {
    let mut sh = i64::max(0, 2 * p + 2 - bit_len(&a.m));
    if (a.e - sh) & 1 != 0 {
        sh += 1;
    }
    norm(isqrt(&a.m.shl(sh as u64)), (a.e - sh) / 2, p)
}
/// Compares |a| with |b|.
pub fn cmp_abs(a: &Bf, b: &Bf) -> i32 {
    let ta = top(&abs(a));
    let tb = top(&abs(b));
    if ta != tb {
        return if ta < tb { -1 } else { 1 };
    }
    let f = i64::min(a.e, b.e);
    let am = a.m.abs().shl((a.e - f) as u64);
    let bm = b.m.abs().shl((b.e - f) as u64);
    match am.cmp(&bm) {
        core::cmp::Ordering::Less => -1,
        core::cmp::Ordering::Greater => 1,
        core::cmp::Ordering::Equal => 0,
    }
}
fn to_number(a: &Bf) -> f64 {
    if a.m.is_zero() {
        return 0.0;
    }
    let n = bit_len(&a.m);
    let sh = i64::max(0, n - 60);
    let v = a.m.shr(sh as u64).to_f64();
    let e = a.e + sh;
    if e > 2000 {
        return if v > 0.0 { f64::INFINITY } else { f64::NEG_INFINITY };
    }
    if e < -2000 {
        return 0.0;
    }
    v * crate::big::js_pow2(e)
}
fn is_int(a: &Bf) -> bool {
    a.e >= 0 || {
        // (a.m & ((1n << -e) - 1n)) === 0n, two's complement for a negative m: the low bits of
        // -|m| are zero exactly when those of |m| are
        a.m.abs().low_bits((-a.e) as u64).is_zero()
    }
}
fn to_bigint(a: &Bf) -> Big {
    if a.e >= 0 { a.m.shl(a.e as u64) } else { a.m.shr((-a.e) as u64) }
}

// ---- constants, fixed point with W fractional bits, cached at the largest W asked for --------

/// atan(1/n) (hyper false) or atanh(1/n) (hyper true) times 2^W.
fn arctan_inv(n: u64, w: i64, hyper: bool) -> Big {
    let nb = Big::from_u64(n);
    let mut term = Big::pow2(w as u64).div(&nb);
    let n2 = nb.mul(&nb);
    let mut sum = Big::zero();
    let mut k = 1u64;
    let mut plus = true;
    while !term.is_zero() {
        let t = term.div(&Big::from_u64(k));
        sum = if hyper || plus { sum.add(&t) } else { sum.sub(&t) };
        term = term.div(&n2);
        k += 2;
        plus = !plus;
    }
    sum
}

/// One constant's cache (fpu-trans.ts `cached`).
#[derive(Clone, Debug, Default)]
struct Cached {
    w: i64,
    v: Big,
}
/// The constants' caches (PI, LN2, LN10), one per FPU (see the module note).
#[derive(Clone, Debug, Default)]
pub struct TransCache {
    pi: Cached,
    ln2: Cached,
    ln10: Cached,
}
fn cached(c: &mut Cached, p: i64, make: fn(i64) -> Big) -> Bf {
    if p + 32 > c.w {
        c.w = i64::max(p + 32, 2 * c.w);
        c.v = make(c.w + 32).shr(32);
    }
    norm(c.v.clone(), -c.w, p)
}
fn make_pi(w: i64) -> Big {
    arctan_inv(5, w, false).mul(&Big::from_u64(16)).sub(&arctan_inv(239, w, false).mul(&Big::from_u64(4)))
}
fn make_ln2(w: i64) -> Big {
    arctan_inv(3, w, true).mul(&Big::from_u64(2))
}
fn make_ln10(w: i64) -> Big {
    arctan_inv(3, w, true).mul(&Big::from_u64(6)).add(&arctan_inv(9, w, true).mul(&Big::from_u64(2)))
}
impl TransCache {
    /// pi = 16 atan(1/5) - 4 atan(1/239) (Machin).
    pub fn pi(&mut self, p: i64) -> Bf {
        cached(&mut self.pi, p, make_pi)
    }
    /// ln 2 = 2 atanh(1/3).
    pub fn ln2(&mut self, p: i64) -> Bf {
        cached(&mut self.ln2, p, make_ln2)
    }
    /// ln 10 = 3 ln 2 + 2 atanh(1/9).
    pub fn ln10(&mut self, p: i64) -> Bf {
        cached(&mut self.ln10, p, make_ln10)
    }
}

// ---- results that differ from a representable value by far less than an extended ulp ---------

fn nudge(x: &Bf, dir: i64) -> Approx {
    let t = top(x);
    let f = i64::min(x.e, t - 72);
    let m = x.m.shl((x.e - f) as u64).add(&Big::from_i64(dir).mul(&Big::pow2((t - 70 - f) as u64)));
    Approx { y: Bf { m, e: f }, err: t - 72, exact: false }
}
fn err_of(y: &Bf, p: i64) -> i64 {
    if y.m.is_zero() { -1_000_000_000 } else { top(y) - p + 40 }
}
fn approx(y: Bf, p: i64) -> Approx {
    let err = err_of(&y, p);
    Approx { y, err, exact: false }
}
fn exact_of(y: Bf) -> Approx {
    Approx { y, err: -1_000_000_000, exact: true }
}
fn over() -> Bf {
    bf(1, 16400)
}
fn under() -> Bf {
    bf(1, -16600)
}
fn over_approx() -> Approx {
    Approx { y: over(), err: 16400 - 8, exact: false }
}
fn under_approx() -> Approx {
    Approx { y: under(), err: -16600 - 8, exact: false }
}

// ---- the series -------------------------------------------------------------------------------

fn exp_small(r: &Bf, p: i64) -> Bf {
    let s = 12;
    let w = p + s + 8;
    let x = scale(r, -s);
    let mut term = one();
    let mut sum = one();
    for n in 1..400 {
        term = div(&mul(&term, &x, w), &bf(n, 0), w);
        if term.m.is_zero() || top(&term) < -w - 4 {
            break;
        }
        sum = add(&sum, &term, w);
    }
    for _ in 0..s {
        sum = mul(&sum, &sum, w);
    }
    norm(sum.m, sum.e, p)
}
fn expm1_series(x: &Bf, p: i64) -> Bf {
    let w = p + 8;
    let mut term = x.clone();
    let mut sum = x.clone();
    for n in 2..400 {
        term = div(&mul(&term, x, w), &bf(n, 0), w);
        if term.m.is_zero() || top(&term) < top(&sum) - w - 4 {
            break;
        }
        sum = add(&sum, &term, w);
    }
    sum
}
fn atanh_series(z: &Bf, p: i64) -> Bf {
    let w = p + 8;
    let z2 = mul(z, z, w);
    let mut pow = z.clone();
    let mut sum = z.clone();
    let mut k = 3;
    while k < 4000 {
        pow = mul(&pow, &z2, w);
        let t = div(&pow, &bf(k, 0), w);
        if t.m.is_zero() || top(&t) < top(&sum) - w - 4 {
            break;
        }
        sum = add(&sum, &t, w);
        k += 2;
    }
    sum
}
fn atan_series(z: &Bf, p: i64) -> Bf {
    let w = p + 8;
    let z2 = mul(z, z, w);
    let mut pow = z.clone();
    let mut sum = z.clone();
    let mut k = 3;
    let mut sg = -1;
    while k < 4000 {
        pow = mul(&pow, &z2, w);
        let t = div(&pow, &bf(sg * k, 0), w);
        if t.m.is_zero() || top(&t) < top(&sum) - w - 4 {
            break;
        }
        sum = add(&sum, &t, w);
        k += 2;
        sg = -sg;
    }
    sum
}
fn sin_cos_small(r: &Bf, p: i64) -> (Bf, Bf) {
    let w = p + 8;
    let r2 = mul(r, r, w);
    let mut ts = r.clone();
    let mut s = r.clone();
    let mut tc = one();
    let mut c = one();
    for n in 1..400i64 {
        ts = div(&mul(&ts, &r2, w), &bf(-(2 * n) * (2 * n + 1), 0), w);
        tc = div(&mul(&tc, &r2, w), &bf(-(2 * n - 1) * (2 * n), 0), w);
        let small = |t: &Bf, v: &Bf| t.m.is_zero() || top(t) < top(v) - w - 4;
        let ds = small(&ts, &s);
        let dc = small(&tc, &c);
        if !ds {
            s = add(&s, &ts, w);
        }
        if !dc {
            c = add(&c, &tc, w);
        }
        if ds && dc {
            break;
        }
    }
    (s, c)
}

// ---- the functions (x finite and nonzero; P the working precision) ------------------------------

fn sign_pos(x: &Bf) -> bool {
    !x.m.is_neg() && !x.m.is_zero()
}

pub fn exp(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    let xd = to_number(x);
    if xd > 11400.0 {
        return over_approx();
    }
    if xd < -11500.0 {
        return under_approx();
    }
    if top(x) < -70 {
        return nudge(&one(), if sign_pos(x) { 1 } else { -1 });
    }
    let w = p + 40;
    let kk = crate::js::round(xd / core::f64::consts::LN_2) as i64;
    let ln2 = k.ln2(w + 16);
    let r = sub(x, &mul(&bf(kk, 0), &ln2, w + 16), w);
    approx(scale(&exp_small(&r, w), kk), p)
}
pub fn expm1(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(x) < -40 {
        return nudge(x, 1);
    }
    let xd = to_number(x);
    if xd < -64.0 {
        return nudge(&bf(-1, 0), 1);
    }
    let w = p + 40;
    if xd.abs() < 0.5 {
        return approx(expm1_series(x, w), p);
    }
    let e = exp(k, x, w).y;
    approx(sub(&e, &one(), w), p)
}
pub fn twotox(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    let xd = to_number(x);
    if xd > 16400.0 {
        return over_approx();
    }
    if xd < -16600.0 {
        return under_approx();
    }
    if is_int(x) {
        return exact_of(bf(1, to_bigint(x).to_f64() as i64));
    }
    let w = p + 40;
    let n = crate::js::round(xd) as i64;
    let f = add_exact(x, &bf(-n, 0));
    let ln2 = k.ln2(w + 16);
    let e = exp(k, &mul(&f, &ln2, w + 16), w);
    if e.exact {
        return e;
    }
    Approx { y: scale(&e.y, n), err: e.err + n, exact: false }
}
pub fn tentox(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    let xd = to_number(x);
    if xd > 4940.0 {
        return over_approx();
    }
    if xd < -5000.0 {
        return under_approx();
    }
    if is_int(x) && sign_pos(x) {
        let e = to_bigint(x);
        return exact_of(bfb(Big::from_u64(10).pow(e.to_i128() as u32), 0));
    }
    let w = p + 40;
    let ln10 = k.ln10(w + 16);
    exp(k, &mul(x, &ln10, w + 16), p)
}
pub fn log(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    let w = p + 40;
    let mut kk = top(x);
    let mut m = scale(x, -kk);
    let mm = m.m.mul(&m.m);
    let lim = Big::pow2((2 * bit_len(&m.m) - 1) as u64);
    if mm > lim {
        kk += 1;
        m = scale(&m, -1);
    }
    if kk == 0 && cmp_abs(&m, &one()) == 0 {
        return exact_of(bf(0, 0));
    }
    let z = div(&add_exact(&m, &bf(-1, 0)), &add_exact(&m, &one()), w);
    let mut y = scale(&atanh_series(&z, w), 1);
    if kk != 0 {
        let ln2 = k.ln2(w + 16);
        y = add(&y, &mul(&bf(kk, 0), &ln2, w + 16), w);
    }
    approx(y, p)
}
pub fn log1p(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(x) < -40 {
        return nudge(x, -1);
    }
    let w = p + 40;
    let xd = to_number(x);
    if xd.abs() < 0.5 {
        return approx(scale(&atanh_series(&div(x, &add_exact(x, &bf(2, 0)), w), w), 1), p);
    }
    log(k, &add(x, &one(), w + 16), p)
}
pub fn log2(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    // (x.m & (x.m - 1n)) === 0n: a power of two (x > 0 here)
    if x.m.low_bits(x.m.bit_len().saturating_sub(1)).is_zero() {
        return exact_of(bf(top(x), 0));
    }
    let w = p + 40;
    let l = log(k, x, w).y;
    let ln2 = k.ln2(w);
    approx(div(&l, &ln2, w), p)
}
pub fn log10(k: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if is_int(x) {
        let s = to_bigint(x).to_decimal();
        let b = s.as_bytes();
        if !b.is_empty() && b[0] == b'1' && b[1..].iter().all(|&c| c == b'0') {
            return exact_of(bf(s.len() as i64 - 1, 0));
        }
    }
    let w = p + 40;
    let l = log(k, x, w).y;
    let ln10 = k.ln10(w);
    approx(div(&l, &ln10, w), p)
}
/// x reduced by k pi/2; returns (k, r, W).
fn reduce(c: &mut TransCache, x: &Bf, p: i64) -> (Big, Bf) {
    let ax = abs(x);
    if top(&ax) < -1 {
        return (Big::zero(), x.clone());
    }
    let mut w = p + 64 + i64::max(0, top(&ax));
    loop {
        let half = scale(&c.pi(w + 8), -1);
        let f = w + 8 - top(&half);
        let h = if half.e >= -f { half.m.shl((half.e + f) as u64) } else { half.m.shr((-f - half.e) as u64) };
        let xx = if ax.e >= -f { ax.m.shl((ax.e + f) as u64) } else { ax.m.shr((-f - ax.e) as u64) };
        let k = xx.add(&h.div(&Big::from_u64(2))).div(&h);
        let mut r = xx.sub(&k.mul(&h));
        if x.m.is_neg() {
            r = r.neg();
        }
        if bit_len(&r) - bit_len(&k) >= p + 48 || w > p + 64 + i64::max(0, top(&ax)) + 2048 {
            return (if x.m.is_neg() { k.neg() } else { k }, Bf { m: r, e: -f });
        }
        w += 256;
    }
}
#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Want {
    Sin,
    Cos,
    Tan,
}
pub fn sin_cos(c: &mut TransCache, x: &Bf, p: i64, want: Want) -> Approx {
    if top(&abs(x)) < -40 {
        if want == Want::Cos {
            return nudge(&one(), -1);
        }
        let pos = sign_pos(x);
        return nudge(x, if want == Want::Sin { if pos { -1 } else { 1 } } else if pos { 1 } else { -1 });
    }
    let w = p + 40;
    let (k, r) = reduce(c, x, w);
    let (sin, cos) = sin_cos_small(&norm(r.m, r.e, w), w);
    let four = Big::from_u64(4);
    let q = k.rem(&four).add(&four).rem(&four).low_u64() as usize;
    let sx = [sin.clone(), cos.clone(), neg(&sin), neg(&cos)][q].clone();
    let cx = [cos.clone(), neg(&sin), neg(&cos), sin.clone()][q].clone();
    match want {
        Want::Sin => approx(sx, p),
        Want::Cos => approx(cx, p),
        Want::Tan => approx(div(&sx, &cx, w), p),
    }
}
pub fn atan(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(x, if sign_pos(x) { -1 } else { 1 });
    }
    let w = p + 40;
    let neg_x = x.m.is_neg();
    let mut z = abs(x);
    let big1 = cmp_abs(&z, &one()) > 0;
    if big1 {
        z = div(&one(), &z, w);
    }
    let mut h = 0;
    while top(&z) > -10 {
        z = div(&z, &add(&one(), &sqrt(&add(&one(), &mul(&z, &z, w), w), w), w), w);
        h += 1;
    }
    let mut y = scale(&atan_series(&z, w), h);
    if big1 {
        let pi = c.pi(w);
        y = sub(&scale(&pi, -1), &y, w);
    }
    approx(if neg_x { neg(&y) } else { y }, p)
}
pub fn asin(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(x, if sign_pos(x) { 1 } else { -1 });
    }
    let w = p + 40;
    if cmp_abs(x, &one()) == 0 {
        let h = scale(&c.pi(w), -1);
        return approx(if x.m.is_neg() { neg(&h) } else { h }, p);
    }
    let d = mul(&add_exact(&one(), &neg(x)), &add_exact(&one(), x), w);
    atan(c, &div(x, &sqrt(&d, w), w), p)
}
pub fn acos(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    let w = p + 40;
    if cmp_abs(x, &one()) == 0 {
        return if sign_pos(x) { exact_of(bf(0, 0)) } else { approx(c.pi(w), p) };
    }
    if top(&abs(x)) < -70 {
        let pi = c.pi(w);
        return approx(sub(&scale(&pi, -1), x, w), p);
    }
    let t = sqrt(&div(&add_exact(&one(), &neg(x)), &add_exact(&one(), x), w), w);
    let a = atan(c, &t, w);
    approx(scale(&a.y, 1), p)
}
pub fn sinh(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(x, if sign_pos(x) { 1 } else { -1 });
    }
    let w = p + 40;
    let negx = x.m.is_neg();
    let ax = abs(x);
    let y = if to_number(&ax) < 1.0 {
        let x2 = mul(&ax, &ax, w);
        let mut t = ax.clone();
        let mut yy = ax.clone();
        for n in 1..400i64 {
            t = div(&mul(&t, &x2, w), &bf((2 * n) * (2 * n + 1), 0), w);
            if t.m.is_zero() || top(&t) < top(&yy) - w - 4 {
                break;
            }
            yy = add(&yy, &t, w);
        }
        yy
    } else {
        let e = exp(c, &ax, w).y;
        if e == over() {
            return Approx { y: if negx { neg(&over()) } else { over() }, err: 16400 - 8, exact: false };
        }
        scale(&sub(&e, &div(&one(), &e, w), w), -1)
    };
    approx(if negx { neg(&y) } else { y }, p)
}
pub fn cosh(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(&one(), 1);
    }
    let w = p + 40;
    let e = exp(c, &abs(x), w).y;
    if e == over() {
        return over_approx();
    }
    approx(scale(&add(&e, &div(&one(), &e, w), w), -1), p)
}
pub fn tanh(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(x, if sign_pos(x) { -1 } else { 1 });
    }
    let s: i64 = if x.m.is_neg() { -1 } else { 1 };
    let ax = abs(x);
    let xd = to_number(&ax);
    if xd > 50.0 {
        return nudge(&bf(s, 0), -s);
    }
    let w = p + 40;
    let y = if xd < 0.5 {
        let t = expm1(c, &scale(&ax, 1), w).y;
        div(&t, &add(&t, &bf(2, 0), w), w)
    } else {
        let e = exp(c, &scale(&ax, 1), w).y;
        div(&sub(&e, &one(), w), &add(&e, &one(), w), w)
    };
    approx(if s < 0 { neg(&y) } else { y }, p)
}
pub fn atanh(c: &mut TransCache, x: &Bf, p: i64) -> Approx {
    if top(&abs(x)) < -40 {
        return nudge(x, if sign_pos(x) { 1 } else { -1 });
    }
    let w = p + 40;
    let a = log1p(c, &div(&scale(x, 1), &add_exact(&one(), &neg(x)), w), w);
    approx(scale(&a.y, -1), p)
}

/// The functions by their FPU opcode (fpu-trans.ts `TRANS`); None for an opcode without one.
pub fn trans(op: u32, c: &mut TransCache, x: &Bf, p: i64) -> Option<Approx> {
    Some(match op {
        0x02 => sinh(c, x, p),
        0x06 => log1p(c, x, p),
        0x08 => expm1(c, x, p),
        0x09 => tanh(c, x, p),
        0x0a => atan(c, x, p),
        0x0c => asin(c, x, p),
        0x0d => atanh(c, x, p),
        0x0e => sin_cos(c, x, p, Want::Sin),
        0x0f => sin_cos(c, x, p, Want::Tan),
        0x10 => exp(c, x, p),
        0x11 => twotox(c, x, p),
        0x12 => tentox(c, x, p),
        0x14 => log(c, x, p),
        0x15 => log10(c, x, p),
        0x16 => log2(c, x, p),
        0x19 => cosh(c, x, p),
        0x1c => acos(c, x, p),
        0x1d => sin_cos(c, x, p, Want::Cos),
        _ => return None,
    })
}


#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn constants_by_series() {
        let mut c = TransCache::default();
        let pi = c.pi(64);
        assert_eq!((pi.m.low_u64(), top(&pi)), (0xc90f_daa2_2168_c234, 1));
        let ln2 = c.ln2(64);
        assert_eq!((ln2.m.low_u64(), top(&ln2)), (0xb172_17f7_d1cf_79ab, -1));
        let ln10 = c.ln10(64);
        assert_eq!((ln10.m.low_u64(), top(&ln10)), (0x935d_8ddd_aaa8_ac16, 1));
    }
    #[test]
    fn exact_cases() {
        let mut c = TransCache::default();
        assert!(log2(&mut c, &bf(8, 0), 128).exact);
        assert_eq!(log2(&mut c, &bf(8, 0), 128).y, bf(3, 0));
        assert_eq!(log10(&mut c, &bf(1000, 0), 128).y, bf(3, 0));
        assert_eq!(tentox(&mut c, &bf(3, 0), 128).y, bf(1000, 0));
    }
}
