//! The floating-point unit: a 1:1 port of the project's TypeScript model `m68k/src/fpu.ts` (chip.m68k 1.1.5): the
//! MC68881/MC68882 through the coprocessor interface (cpid 1) and the 68040's on-chip FPU, in exact
//! extended precision. Every arithmetic result is computed exactly (BigInt in TS, [`Big`] here) and
//! rounded once to the FPCR precision and rounding mode.
//!
//! JavaScript numbers that the TS uses as exponents and shift counts are `i64` here (they stay
//! far inside 2^53); `Math.*` on them is spelled out at each use.

use alloc::vec::Vec;

use crate::big::Big;
use crate::fpu_trans::{cmp_abs, one, trans, Approx, Bf, TransCache};

/// The FPU's model (fpu.ts `FpuMode`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FpuMode {
    M68881,
    M68882,
    M040,
    M040Full,
}

/// An operand's words with the missing ones as 0 (the TS's `words[i] >>> 0` of `undefined`).
fn pad3(w: &[u32]) -> [u32; 3] {
    [w.first().copied().unwrap_or(0), w.get(1).copied().unwrap_or(0), w.get(2).copied().unwrap_or(0)]
}

/// An extended-precision value: sign, biased exponent (0-32767), 64-bit mantissa. The exponent
/// is signed like the TS number: the 68040's extended format of a state frame (a state frame's ETE15 extension,
/// fpu.ts `getInternalX`) carries biased exponents below 0 and above $7FFF.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct X {
    pub s: u32,
    pub e: i32,
    pub m: u64,
}

pub(crate) const BIAS: i64 = 16383;
const INT_BIT: u64 = 1 << 63;
const QNAN_BIT: u64 = 1 << 62;
pub const DEFAULT_NAN: X = X { s: 0, e: 0x7fff, m: u64::MAX };
pub(crate) const fn zero(s: u32) -> X {
    X { s, e: 0, m: 0 }
}
pub(crate) const fn inf(s: u32) -> X {
    X { s, e: 0x7fff, m: 0 }
}
pub fn is_nan(x: &X) -> bool {
    x.e == 0x7fff && (x.m & !INT_BIT) != 0
}
pub fn is_inf(x: &X) -> bool {
    x.e == 0x7fff && (x.m & !INT_BIT) == 0
}
pub fn is_zero(x: &X) -> bool {
    x.e != 0x7fff && x.m == 0
}
pub(crate) fn is_snan(x: &X) -> bool {
    is_nan(x) && (x.m & QNAN_BIT) == 0
}

/// FPSR exception bits.
pub mod exc {
    pub const BSUN: u32 = 0x8000;
    pub const SNAN: u32 = 0x4000;
    pub const OPERR: u32 = 0x2000;
    pub const OVFL: u32 = 0x1000;
    pub const UNFL: u32 = 0x0800;
    pub const DZ: u32 = 0x0400;
    pub const INEX2: u32 = 0x0200;
    pub const INEX1: u32 = 0x0100;
}
const CC_N: u32 = 0x0800_0000;
const CC_Z: u32 = 0x0400_0000;
const CC_I: u32 = 0x0200_0000;
const CC_NAN: u32 = 0x0100_0000;

/// A rounding precision: mantissa bits, the lowest and highest leading-bit exponents, and the
/// FSGL forms' floor and tiny threshold (fpu.ts `Prec`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Prec {
    pub p: i64,
    pub emin: i64,
    pub emax: i64,
    pub floor: Option<i64>,
    pub tiny: Option<i64>,
}
pub const PREC_X: Prec = Prec { p: 64, emin: -16383, emax: 16383, floor: None, tiny: None };
pub const PREC_D: Prec = Prec { p: 53, emin: -1022, emax: 1023, floor: None, tiny: None };
pub const PREC_S: Prec = Prec { p: 24, emin: -126, emax: 127, floor: None, tiny: None };
pub(crate) const SGL_X: Prec = Prec { p: 24, emin: -16383, emax: 16383, floor: Some(-16383 - 63), tiny: Some(-16382) };
pub(crate) const SGL_D: Prec = Prec { p: 24, emin: -16383, emax: 16383, floor: Some(-1022 - 52), tiny: Some(-1022) };
pub(crate) const SGL_S: Prec = Prec { p: 24, emin: -16383, emax: 16383, floor: Some(-126 - 23), tiny: Some(-126) };

/// The smallest normal leading-bit exponent per precision (the TS compares `pr === PREC_X` by
/// identity; the FSGL forms carry `tiny`, so a value equal to PREC_X is PREC_X).
fn norm_min(pr: &Prec) -> i64 {
    pr.tiny.unwrap_or(if *pr == PREC_X { -16382 } else { pr.emin })
}

/// An exact finite value: (-1)^s * m * 2^q (fpu.ts `exact`'s result).
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Ex {
    pub s: u32,
    pub m: Big,
    pub q: i64,
}
pub(crate) fn exact(x: &X) -> Ex {
    let q = (if x.e == 0 { 1 - BIAS } else { x.e as i64 - BIAS }) - 63 - if x.e == 0 { 1 } else { 0 };
    Ex { s: x.s, m: Big::from_u64(x.m), q }
}

/// Keeps the 24 leading bits of a (non-zero) mantissa, normalised first (fpu.ts `truncSgl`).
pub(crate) fn trunc_sgl(a: &mut Ex) {
    let sh = 64 - a.m.ts_bit_len() as i64;
    if sh > 0 {
        a.m = a.m.shl(sh as u64);
        a.q -= sh;
    }
    a.m = a.m.shr(40).shl(40);
}
/// The FSGL forms' precision for an FPCR precision (fpu.ts `sglPrec`).
pub(crate) fn sgl_prec(p: &Prec) -> Prec {
    if *p == PREC_S {
        SGL_S
    } else if *p == PREC_D {
        SGL_D
    } else {
        SGL_X
    }
}

/// Integer square root (floor; fpu.ts `isqrt`).
pub(crate) fn isqrt(n: &Big) -> Big {
    if *n < Big::from_u64(2) {
        return n.clone();
    }
    let mut x = Big::pow2(n.ts_bit_len().div_ceil(2));
    loop {
        let y = x.add(&n.div(&x)).shr(1);
        if y >= x {
            return x;
        }
        x = y;
    }
}

/// The FPU's state and its rounding core (fpu.ts `M68kFpu`), fields in the TS order.
#[derive(Clone, Debug)]
pub struct M68kFpu {
    pub fp: [X; 8],
    pub fpcr: u32,
    pub fpsr: u32,
    pub fpiar: u32,
    /// FSAVE produces a null frame until the first non-conditional FP instruction.
    pub idle: bool,
    /// The 68040's state frame image (FSAVE's $30 or $60 frame), or None.
    pub frame: Option<Vec<u8>>,
    /// A restored exceptional state's vector for the next FP instruction (0: none).
    pub pend_vec: u32,
    /// Exceptions of the current instruction.
    pub(crate) exc: u32,
    pub mode: FpuMode,
    /// fpu-trans.ts's constant caches (module-level in TS; derived, never state).
    pub(crate) trans: TransCache,
}

/// The rounding core's result before packing (fpu.ts `roundAt`).
struct Rounded {
    m: Big,
    inexact: bool,
}

impl M68kFpu {
    pub fn new(mode: FpuMode) -> Self {
        M68kFpu { fp: [DEFAULT_NAN; 8], fpcr: 0, fpsr: 0, fpiar: 0, idle: false, frame: None, pend_vec: 0, exc: 0, mode, trans: TransCache::default() }
    }
    pub fn reset(&mut self) {
        self.fp = [DEFAULT_NAN; 8];
        self.fpcr = 0;
        self.fpsr = 0;
        self.fpiar = 0;
        self.idle = false;
        self.frame = None;
        self.pend_vec = 0;
    }
    pub fn is040(&self) -> bool {
        matches!(self.mode, FpuMode::M040 | FpuMode::M040Full)
    }

    // ---- rounding ------------------------------------------------------------------------------

    pub fn prec_of(&self, over: Option<Prec>) -> Prec {
        if let Some(p) = over {
            return p;
        }
        match (self.fpcr >> 6) & 3 {
            1 => PREC_S,
            2 => PREC_D,
            _ => PREC_X,
        }
    }
    pub(crate) fn rmode(&self) -> u32 {
        (self.fpcr >> 4) & 3
    }

    /// Rounds (-1)^s * m * 2^q (`sticky`: bits below m were lost) to `pr` with rounding `mode`,
    /// setting INEX2, OVFL, UNFL.
    pub(crate) fn round(&mut self, s: u32, m: &Big, q: i64, pr: &Prec, sticky: bool, mode: u32) -> X {
        let mut m = m.clone();
        let mut q = q;
        if m.is_zero() {
            if sticky {
                m = Big::from_u64(1);
                q -= 1;
            } else {
                return zero(s);
            }
        }
        let len = m.ts_bit_len() as i64;
        let lead = q + len - 1;
        let tiny = lead < norm_min(pr);
        let mut lsb = i64::max(lead - pr.p + 1, pr.floor.unwrap_or(pr.emin - pr.p + 1));
        let r = Self::round_at(s, &m, q, lsb, sticky, mode);
        let mut rm = r.m;
        let inexact = r.inexact;
        if rm.ts_bit_len() as i64 + lsb - 1 > lead && rm.ts_bit_len() as i64 > pr.p {
            rm = rm.shr(1);
            lsb += 1;
        }
        let new_lead = if rm.is_zero() { i64::MIN } else { rm.ts_bit_len() as i64 + lsb - 1 };
        if new_lead > pr.emax {
            self.exc |= exc::OVFL | exc::INEX2;
            let to_inf = mode == 0 || (mode == 2 && s == 1) || (mode == 3 && s == 0);
            if to_inf {
                return inf(s);
            }
            return Self::pack(s, &Big::pow2(pr.p as u64).sub(&Big::from_u64(1)), pr.emax - pr.p + 1);
        }
        if tiny {
            self.exc |= exc::UNFL;
        }
        if inexact {
            self.exc |= exc::INEX2;
        }
        if rm.is_zero() {
            return zero(s);
        }
        Self::pack(s, &rm, lsb)
    }
    /// The FPCR's mode (fpu.ts `round`'s default argument).
    pub(crate) fn round_fpcr(&mut self, s: u32, m: &Big, q: i64, pr: &Prec, sticky: bool) -> X {
        let mode = self.rmode();
        self.round(s, m, q, pr, sticky, mode)
    }
    /// Rounds m*2^q to a multiple of 2^lsb.
    fn round_at(s: u32, m: &Big, q: i64, lsb: i64, sticky: bool, mode: u32) -> Rounded {
        let sh = lsb - q;
        if sh <= 0 {
            return Rounded { m: m.shl((-sh) as u64), inexact: sticky };
        }
        let sh_u = sh as u64;
        let (kept, rest, half) = if sh > m.ts_bit_len() as i64 + 2 {
            (Big::zero(), m.clone(), Big::pow2(sh_u - 1))
        } else {
            (m.shr(sh_u), m.low_bits(sh_u), Big::pow2(sh_u - 1))
        };
        let inexact = !rest.is_zero() || sticky;
        if !inexact {
            return Rounded { m: kept, inexact };
        }
        let up = match mode {
            0 => rest > half || (rest == half && (sticky || kept.bit(0))),
            1 => false,
            2 => s == 1,
            3 => s == 0,
            _ => false,
        };
        Rounded { m: if up { kept.add(&Big::from_u64(1)) } else { kept }, inexact }
    }
    /// fpu.ts `roundAt` for the FINT forms (crate use).
    pub(crate) fn round_at_pub(s: u32, m: &Big, q: i64, lsb: i64, sticky: bool, mode: u32) -> (Big, bool) {
        let r = Self::round_at(s, m, q, lsb, sticky, mode);
        (r.m, r.inexact)
    }
    /// M * 2^lsb (M fits the precision) as an extended register value.
    pub(crate) fn pack(s: u32, m: &Big, lsb: i64) -> X {
        let len = m.ts_bit_len() as i64;
        let mut e = lsb + len - 1 + BIAS;
        let mut mant = m.shl_signed(64 - len);
        if e < 1 {
            let shift = 1 - e - 1;
            mant = if shift >= 64 { Big::zero() } else { mant.shr(shift as u64) };
            e = 0;
        }
        X { s, e: e as i32, m: mant.low_u64_tc() }
    }

    /// Stores a value into FPn rounded to the FPCR precision (or `pr`), setting the condition codes.
    pub(crate) fn result(&mut self, n: usize, s: u32, m: &Big, q: i64, pr: Option<Prec>, sticky: bool) {
        let p = self.prec_of(pr);
        let x = self.round_fpcr(s, m, q, &p, sticky);
        self.fp[n] = x;
        self.set_cc(&x);
    }
    pub fn set_cc(&mut self, x: &X) {
        let mut cc = if x.s != 0 { CC_N } else { 0 };
        if is_nan(x) {
            cc |= CC_NAN;
        } else if is_inf(x) {
            cc |= CC_I;
        } else if is_zero(x) {
            cc |= CC_Z;
        }
        self.fpsr = (self.fpsr & 0x00ff_ffff) | cc;
    }

    /// A NaN result; an SNaN operand signals (the destination NaN wins when both are NaNs).
    pub(crate) fn nan_result(&mut self, a: &X, b: Option<&X>) -> X {
        if is_snan(a) || b.is_some_and(is_snan) {
            self.exc |= exc::SNAN;
        }
        let pick = match b {
            Some(b) if is_nan(b) => b,
            _ => a,
        };
        X { s: pick.s, e: 0x7fff, m: pick.m | QNAN_BIT | INT_BIT }
    }
    pub(crate) fn operr(&mut self, n: usize) {
        self.exc |= exc::OPERR;
        self.fp[n] = DEFAULT_NAN;
        let x = self.fp[n];
        self.set_cc(&x);
    }
    fn set_fp(&mut self, n: usize, x: X) {
        self.fp[n] = x;
        self.set_cc(&x);
    }

    // ---- arithmetic ----------------------------------------------------------------------------

    /// dst op src for the dyadic operations; `n` is the destination register.
    pub fn dyadic(&mut self, op: u32, n: usize, src: &X, pr: Option<Prec>) {
        let dst = self.fp[n];
        if is_nan(src) || is_nan(&dst) {
            if op == 0x38 {
                self.nan_result(src, Some(&dst));
                self.set_cc(&X { s: 0, e: 0x7fff, m: u64::MAX });
                return;
            }
            let r = self.nan_result(src, Some(&dst));
            self.set_fp(n, r);
            return;
        }
        match op {
            0x22 | 0x28 | 0x38 => {
                let sub = op != 0x22;
                let bs = if sub { src.s ^ 1 } else { src.s };
                if is_inf(&dst) || is_inf(src) {
                    if is_inf(&dst) && is_inf(src) && dst.s != bs {
                        if op == 0x38 {
                            self.set_cc(&X { s: 0, e: 0x7fff, m: u64::MAX });
                            return;
                        }
                        self.operr(n);
                        return;
                    }
                    let r = if is_inf(&dst) { inf(dst.s) } else { inf(bs) };
                    if op != 0x38 {
                        self.fp[n] = r;
                    }
                    self.set_cc(&r);
                    return;
                }
                let r = self.add_exact(&dst, &X { s: bs, ..*src }, pr);
                if op != 0x38 {
                    self.fp[n] = r;
                } else {
                    self.exc &= !(exc::INEX2 | exc::OVFL | exc::UNFL);
                }
                self.set_cc(&r);
            }
            0x23 | 0x27 => {
                let s = dst.s ^ src.s;
                if is_inf(&dst) || is_inf(src) {
                    if is_zero(&dst) || is_zero(src) {
                        self.operr(n);
                        return;
                    }
                    self.set_fp(n, inf(s));
                    return;
                }
                let mut a = exact(&dst);
                let mut b = exact(src);
                if op == 0x27 {
                    trunc_sgl(&mut a);
                    trunc_sgl(&mut b);
                }
                let p = if op == 0x27 { Some(sgl_prec(&self.prec_of(None))) } else { pr };
                self.result(n, s, &a.m.mul(&b.m), a.q + b.q, p, false);
            }
            0x20 | 0x24 => {
                let s = dst.s ^ src.s;
                if is_inf(&dst) {
                    if is_inf(src) {
                        self.operr(n);
                        return;
                    }
                    self.set_fp(n, inf(s));
                    return;
                }
                if is_inf(src) {
                    self.set_fp(n, zero(s));
                    return;
                }
                if is_zero(src) {
                    if is_zero(&dst) {
                        self.operr(n);
                        return;
                    }
                    self.exc |= exc::DZ;
                    self.set_fp(n, inf(s));
                    return;
                }
                if is_zero(&dst) {
                    self.set_fp(n, zero(s));
                    return;
                }
                let mut a = exact(&dst);
                let mut b = exact(src);
                if op == 0x24 {
                    trunc_sgl(&mut a);
                    trunc_sgl(&mut b);
                }
                let extra = 70 + b.m.ts_bit_len() as i64 - a.m.ts_bit_len() as i64;
                let num = a.m.shl(i64::max(0, extra) as u64);
                let qm = num.div(&b.m);
                let rem = num.rem(&b.m);
                let p = if op == 0x24 { Some(sgl_prec(&self.prec_of(None))) } else { pr };
                self.result(n, s, &qm, a.q - i64::max(0, extra) - b.q, p, !rem.is_zero());
            }
            0x21 | 0x25 => self.mod_rem(n, &dst, src, op == 0x25),
            0x26 => {
                // FSCALE: dst * 2^int(src) (the integer part, toward zero).
                if is_inf(src) {
                    self.operr(n);
                    return;
                }
                if is_inf(&dst) || is_zero(&dst) {
                    self.set_fp(n, dst);
                    return;
                }
                let k = to_int_trunc(src);
                if k.abs() > 0x10000 {
                    self.round_fpcr(dst.s, &Big::from_u64(1), if k > 0 { 20000 } else { -20000 }, &PREC_X, false);
                }
                let a = exact(&dst);
                self.result(n, a.s, &a.m, a.q + i64::max(-40000, i64::min(40000, k)), None, false);
            }
            _ => panic!("fpu dyadic {op}"),
        }
    }

    fn add_exact(&mut self, a: &X, b: &X, pr: Option<Prec>) -> X {
        // (an unnormalized zero, mantissa 0 and exponent > 0, is taken as a zero of its sign below: it adds nothing,
        // and its exponent must not set the alignment; fpu.ts 1.1.5)
        if is_zero(a) && is_zero(b) {
            let s = if a.s == b.s {
                a.s
            } else if self.rmode() == 2 {
                1
            } else {
                0
            };
            return zero(s);
        }
        // A zero is a zero whatever its exponent field (an unnormalized zero from an extended source): x + 0 = x,
        // rounded to the precision as any other result (IEEE 754 §6.3; the FPU's zero is any operand with a zero
        // mantissa, is_zero). Against its exponent the real operand was cut to a sticky bit and the borrow made the
        // sum -1 (the native recorder's case 41396).
        let (za, zb) = (zero(a.s), zero(b.s));
        let a = if is_zero(a) { &za } else { a };
        let b = if is_zero(b) { &zb } else { b };
        let ea = exact(a);
        let eb = exact(b);
        let mut q = i64::min(ea.q, eb.q);
        let mut sticky = false;
        let top = i64::max(ea.q + ea.m.ts_bit_len() as i64, eb.q + eb.m.ts_bit_len() as i64);
        let floor = top - 200;
        let (mut ma, mut mb);
        if q < floor {
            let mut cut = |m: &Big, mq: i64| -> Big {
                if mq >= floor {
                    return m.shl((mq - floor) as u64);
                }
                let sh = (floor - mq) as u64;
                if !m.low_bits(sh).is_zero() {
                    sticky = true;
                }
                m.shr(sh)
            };
            ma = cut(&ea.m, ea.q);
            mb = cut(&eb.m, eb.q);
            q = floor;
            ma = ma.shl(2);
            mb = mb.shl(2);
            q -= 2;
        } else {
            ma = ea.m.shl((ea.q - q) as u64);
            mb = eb.m.shl((eb.q - q) as u64);
        }
        let va = if a.s != 0 { ma.neg() } else { ma };
        let vb = if b.s != 0 { mb.neg() } else { mb };
        let mut sum = va.add(&vb);
        if sum.is_zero() && !sticky {
            return zero(if self.rmode() == 2 { 1 } else { 0 });
        }
        let mut s = 0;
        if sum.is_neg() {
            s = 1;
            sum = sum.neg();
        }
        if sticky && a.s != b.s {
            let small_is_a = ea.q + (ea.m.ts_bit_len() as i64) < eb.q + (eb.m.ts_bit_len() as i64);
            let small_s = if small_is_a { a.s } else { b.s };
            if small_s != s {
                sum = sum.shl(1).sub(&Big::from_u64(1));
                q -= 1;
            }
        }
        let p = self.prec_of(pr);
        self.round_fpcr(s, &sum, q, &p, sticky)
    }

    /// FMOD (truncated quotient) and FREM (IEEE remainder): quotient byte in the FPSR.
    fn mod_rem(&mut self, n: usize, dst: &X, src: &X, ieee: bool) {
        if is_inf(dst) || is_zero(src) {
            self.operr(n);
            return;
        }
        if is_inf(src) || is_zero(dst) {
            self.fp[n] = *dst;
            self.set_quotient(dst.s ^ src.s, &Big::zero());
            self.set_cc(dst);
            return;
        }
        let a = exact(dst);
        let b = exact(src);
        let q0 = i64::min(a.q, b.q);
        let am = a.m.shl((a.q - q0) as u64);
        let bm = b.m.shl((b.q - q0) as u64);
        let mut quo = am.div(&bm);
        let mut r = am.sub(&quo.mul(&bm));
        if ieee {
            let twice = r.shl(1);
            if twice > bm || (twice == bm && quo.bit(0)) {
                quo = quo.add(&Big::from_u64(1));
                r = bm.sub(&r);
                self.rem_sign(n, dst.s ^ 1, &r, q0, dst.s ^ src.s, &quo);
                return;
            }
        }
        self.rem_sign(n, dst.s, &r, q0, dst.s ^ src.s, &quo);
    }
    fn rem_sign(&mut self, n: usize, s: u32, r: &Big, q: i64, qs: u32, quo: &Big) {
        self.set_quotient(qs, quo);
        if r.is_zero() {
            self.set_fp(n, zero(s));
            return;
        }
        self.result(n, s, r, q, Some(PREC_X), false);
    }
    fn set_quotient(&mut self, sign: u32, quo: &Big) {
        let q = (sign << 7) | (quo.low_u64() & 0x7f) as u32;
        self.fpsr = (self.fpsr & !0x00ff_0000) | (q << 16);
    }

    /// The monadic operations on `src` into FPn.
    pub fn monadic(&mut self, op: u32, n: usize, src: &X, pr: Option<Prec>) {
        if is_nan(src) {
            let r = self.nan_result(src, None);
            self.set_fp(n, r);
            return;
        }
        let base = op & 0x3f;
        match base {
            0x00 | 0x18 | 0x1a => {
                let s = match base {
                    0x18 => 0,
                    0x1a => src.s ^ 1,
                    _ => src.s,
                };
                if is_inf(src) {
                    self.set_fp(n, inf(s));
                    return;
                }
                if is_zero(src) {
                    self.set_fp(n, zero(s));
                    return;
                }
                let a = exact(src);
                self.result(n, s, &a.m, a.q, pr, false);
            }
            0x04 => {
                if is_zero(src) {
                    self.set_fp(n, zero(src.s));
                    return;
                }
                if src.s != 0 {
                    self.operr(n);
                    return;
                }
                if is_inf(src) {
                    self.set_fp(n, inf(0));
                    return;
                }
                let a = exact(src);
                let mut m = a.m;
                let mut q = a.q;
                if q & 1 != 0 {
                    m = m.shl(1);
                    q -= 1;
                }
                let extra = 140 - m.ts_bit_len() as i64;
                let sh = extra + (extra & 1);
                m = m.shl_signed(sh);
                q -= sh;
                let r = isqrt(&m);
                let sticky = r.mul(&r) != m;
                self.result(n, 0, &r, q / 2, pr, sticky);
            }
            0x01 | 0x03 => {
                if is_inf(src) || is_zero(src) {
                    self.set_fp(n, *src);
                    return;
                }
                let a = exact(src);
                if a.q >= 0 {
                    self.result(n, a.s, &a.m, a.q, Some(PREC_X), false);
                    return;
                }
                let mode = if base == 0x03 { 1 } else { self.rmode() };
                let r = Self::round_at(a.s, &a.m, a.q, 0, false, mode);
                if r.inexact {
                    self.exc |= exc::INEX2;
                }
                if r.m.is_zero() {
                    self.set_fp(n, zero(a.s));
                    return;
                }
                self.result(n, a.s, &r.m, 0, Some(PREC_X), false);
            }
            0x1e => {
                if is_inf(src) {
                    self.operr(n);
                    return;
                }
                if is_zero(src) {
                    self.set_fp(n, *src);
                    return;
                }
                let a = exact(src);
                let e = a.q + a.m.ts_bit_len() as i64 - 1;
                self.result(n, if e < 0 { 1 } else { 0 }, &Big::from_u64(e.unsigned_abs()), 0, Some(PREC_X), false);
            }
            0x1f => {
                if is_inf(src) {
                    self.operr(n);
                    return;
                }
                if is_zero(src) {
                    self.set_fp(n, *src);
                    return;
                }
                let a = exact(src);
                self.result(n, a.s, &a.m, 1 - a.m.ts_bit_len() as i64, Some(PREC_X), false);
            }
            _ => self.transcendental(base, n, src, pr),
        }
    }
}

/// The integer part toward zero of a finite X as a JS number (fpu.ts `toIntTrunc`): see the TS.
pub(crate) fn to_int_trunc(x: &X) -> i64 {
    crate::fpu_conv::to_int_trunc(x)
}

/// What `transRound` evaluates: a TRANS function by opcode, or pi/2 with a sign (piHalf).
#[derive(Clone, Copy)]
enum TransFn {
    Op(u32),
    HalfPi(u32),
}

impl M68kFpu {
    /// The transcendental functions: finite nonzero operands to extended precision, rounded once.
    fn transcendental(&mut self, op: u32, n: usize, src: &X, pr: Option<Prec>) {
        if is_inf(src) || is_zero(src) {
            self.transcendental_special(op, n, src, pr);
            return;
        }
        let a = exact(src);
        let x = Bf { m: if a.s != 0 { a.m.neg() } else { a.m.clone() }, e: a.q };
        let c1 = cmp_abs(&x, &one());
        match op {
            0x0c | 0x1c => {
                if c1 > 0 {
                    self.operr(n);
                    return;
                }
            }
            0x0d => {
                if c1 > 0 {
                    self.operr(n);
                    return;
                }
                if c1 == 0 {
                    self.exc |= exc::DZ;
                    self.set_fp(n, inf(src.s));
                    return;
                }
            }
            0x06 => {
                if src.s != 0 && c1 > 0 {
                    self.operr(n);
                    return;
                }
                if src.s != 0 && c1 == 0 {
                    self.exc |= exc::DZ;
                    self.set_fp(n, inf(1));
                    return;
                }
            }
            0x14..=0x16 if src.s != 0 => {
                self.operr(n);
                return;
            }
            _ => {}
        }
        if self.mode == FpuMode::M040Full && self.fpsp_rule(op, n, src, &x, pr) {
            return;
        }
        if (0x30..=0x37).contains(&op) {
            let c = self.trans_round(TransFn::Op(0x1d), &x, pr);
            self.fp[(op & 7) as usize] = c;
            let v = self.trans_round(TransFn::Op(0x0e), &x, pr);
            self.set_fp(n, v);
            return;
        }
        assert!(matches!(op, 0x02 | 0x06 | 0x08..=0x0a | 0x0c..=0x12 | 0x14..=0x16 | 0x19 | 0x1c | 0x1d), "fpu op {op}");
        let v = self.trans_round(TransFn::Op(op), &x, pr);
        self.set_fp(n, v);
    }

    /// "040-full": the FPSP's measured rules (see fpu.ts `fpspRule`); true when the result was stored.
    fn fpsp_rule(&mut self, op: u32, n: usize, src: &X, x: &Bf, pr: Option<Prec>) -> bool {
        let e = x.e + x.m.bit_len() as i64 - 1;
        let prec = self.prec_of(pr);
        let as_arg = |f: &mut M68kFpu| {
            let a = exact(src);
            let v = f.round_fpcr(a.s, &a.m, a.q, &prec, false);
            f.exc |= exc::INEX2;
            v
        };
        let is_int_src = |a: &Ex| a.q >= 0 || a.m.low_bits((-a.q) as u64).is_zero();
        match op {
            0x0e | 0x0a | 0x09 | 0x0c | 0x0d | 0x02 => {
                if e < -40 {
                    let v = as_arg(self);
                    self.set_fp(n, v);
                    return true;
                }
                if op == 0x0c && cmp_abs(x, &one()) == 0 {
                    let v = self.pi_half_nearest(src.s, &prec);
                    self.set_fp(n, v);
                    return true;
                }
                return false;
            }
            0x0f => {
                if e < -31 {
                    let v = as_arg(self);
                    self.set_fp(n, v);
                    return true;
                }
                return false;
            }
            0x1c => {
                if e < -40 {
                    let v = self.pi_half_nearest(0, &prec);
                    self.set_fp(n, v);
                    return true;
                }
                return false;
            }
            0x15 => {
                let a = exact(src);
                if src.s != 0 || !is_int_src(&a) {
                    return false;
                }
                let v = if a.q >= 0 { a.m.shl(a.q as u64) } else { a.m.shr((-a.q) as u64) }.to_decimal();
                let b = v.as_bytes();
                if !(b[0] == b'1' && b[1..].iter().all(|&c| c == b'0')) {
                    return false;
                }
                let r = self.trans_round(TransFn::Op(0x15), x, pr);
                self.exc |= exc::INEX2;
                self.set_fp(n, r);
                return true;
            }
            0x19 => {
                if e < -32 {
                    self.exc |= exc::INEX2;
                    self.set_fp(n, X { s: 0, e: BIAS as i32, m: INT_BIT });
                    return true;
                }
                return false;
            }
            0x12 => {
                let a = exact(src);
                if !is_int_src(&a) || src.s != 0 {
                    return false;
                }
                let v = self.trans_round(TransFn::Op(0x12), x, pr);
                self.exc |= exc::INEX2;
                self.set_fp(n, v);
                return true;
            }
            _ => {}
        }
        if (0x30..=0x37).contains(&op) && e < -40 {
            let c = self.trans_round(TransFn::Op(0x1d), x, pr);
            self.fp[(op & 7) as usize] = c;
            let v = as_arg(self);
            self.set_fp(n, v);
            return true;
        }
        false
    }

    /// Rounds a function's value once its whole error interval rounds to one result, else again
    /// with twice the working precision (fpu.ts `transRound`).
    fn trans_round(&mut self, f: TransFn, x: &Bf, pr: Option<Prec>) -> X {
        let prec = self.prec_of(pr);
        let mut p: i64 = 128;
        loop {
            let r: Approx = match f {
                TransFn::Op(op) => trans(op, &mut self.trans, x, p).expect("a TRANS function"),
                TransFn::HalfPi(sign) => {
                    let h = self.trans.pi(p + 8);
                    let err = h.e - 1 + h.m.bit_len() as i64 - p;
                    Approx { y: Bf { m: if sign != 0 { h.m.neg() } else { h.m }, e: h.e - 1 }, err, exact: false }
                }
            };
            let s = if r.y.m.is_neg() { 1 } else { 0 };
            let m = r.y.m.abs();
            if r.exact {
                return self.round_fpcr(s, &m, r.y.e, &prec, false);
            }
            let fq = i64::min(r.y.e, r.err - 2);
            let big_m = m.shl((r.y.e - fq) as u64);
            let big_e = Big::pow2((r.err - fq) as u64);
            if p >= 2048 {
                return self.round_fpcr(s, &big_m, fq, &prec, true);
            }
            let saved = self.exc;
            let lo = self.round_fpcr(s, &big_m.sub(&big_e), fq, &prec, true);
            let hi = self.round_fpcr(s, &big_m.add(&big_e), fq, &prec, true);
            self.exc = saved;
            if lo == hi {
                return self.round_fpcr(s, &big_m, fq, &prec, true);
            }
            p *= 2;
        }
    }

    /// Zero and infinite operands: each instruction's special-case results.
    fn transcendental_special(&mut self, op: u32, n: usize, src: &X, pr: Option<Prec>) {
        let infinite = is_inf(src);
        let s = src.s;
        let one_x = X { s: 0, e: BIAS as i32, m: INT_BIT };
        if (0x30..=0x37).contains(&op) {
            if infinite {
                self.operr(n);
                self.fp[(op & 7) as usize] = DEFAULT_NAN;
                return;
            }
            self.fp[(op & 7) as usize] = one_x;
            self.set_fp(n, zero(s));
            return;
        }
        match op {
            0x0e | 0x0f | 0x1d => {
                if infinite {
                    self.operr(n);
                    return;
                }
                self.set_fp(n, if op == 0x1d { one_x } else { zero(s) });
            }
            0x0c | 0x0d => {
                if infinite {
                    self.operr(n);
                    return;
                }
                self.set_fp(n, zero(s));
            }
            0x1c => {
                if infinite {
                    self.operr(n);
                    return;
                }
                let v = self.pi_half(0, pr);
                self.set_fp(n, v);
            }
            0x0a => {
                let v = if infinite { self.pi_half(s, pr) } else { zero(s) };
                self.set_fp(n, v);
            }
            0x02 => self.set_fp(n, if infinite { inf(s) } else { zero(s) }),
            0x19 => self.set_fp(n, if infinite { inf(0) } else { one_x }),
            0x09 => self.set_fp(n, if infinite { X { s, ..one_x } } else { zero(s) }),
            0x10..=0x12 => self.set_fp(n, if !infinite { one_x } else if s != 0 { zero(0) } else { inf(0) }),
            0x08 => self.set_fp(n, if !infinite { zero(s) } else if s != 0 { X { s: 1, ..one_x } } else { inf(0) }),
            0x06 => {
                if infinite && s != 0 {
                    self.operr(n);
                    return;
                }
                self.set_fp(n, if infinite { inf(0) } else { zero(s) });
            }
            0x14..=0x16 => {
                if infinite && s != 0 {
                    self.operr(n);
                    return;
                }
                if !infinite {
                    self.exc |= exc::DZ;
                    self.set_fp(n, inf(1));
                    return;
                }
                self.set_fp(n, inf(0));
            }
            _ => panic!("fpu op {op}"),
        }
    }
    /// +-pi/2 rounded to nearest at the precision whatever the mode, inexact.
    fn pi_half_nearest(&mut self, sign: u32, prec: &Prec) -> X {
        let h = self.trans.pi(200);
        let v = self.round(sign, &h.m, h.e - 1, prec, true, 0);
        self.exc |= exc::INEX2;
        v
    }
    /// +-pi/2, inexact: rounded to the precision and mode; on "040-full" the FPSP's constant.
    fn pi_half(&mut self, sign: u32, pr: Option<Prec>) -> X {
        self.exc |= exc::INEX2;
        if self.mode == FpuMode::M040Full {
            return X { s: sign, e: BIAS as i32, m: 0xc90f_daa2_2168_c235 };
        }
        self.trans_round(TransFn::HalfPi(sign), &one(), pr)
    }
}

// ---- conversions (fpu.ts 556-724; toPacked and bindec040 from line 726 on: TODO) ---------------

impl M68kFpu {
    /// A memory operand (format 0 L, 1 S, 2 X, 4 W, 5 D, 6 B) to extended, exactly. Words are the
    /// TS's numbers as 32-bit patterns.
    pub fn from_format(&self, fmt: u32, w: &[u32]) -> X {
        use crate::fpu_conv::{from_double_bits, from_int, from_single};
        // A Dn source of a D or X operand gives one word: the TS reads the missing ones as
        // `undefined >>> 0`, i.e. 0.
        let w = &pad3(w);
        match fmt {
            0 => from_int(w[0] as i32 as i64),
            4 => from_int(w[0] as u16 as i16 as i64),
            6 => from_int(w[0] as u8 as i8 as i64),
            1 => from_single(w[0]),
            5 => from_double_bits(w[0], w[1]),
            2 => X { s: w[0] >> 31, e: ((w[0] >> 16) & 0x7fff) as i32, m: ((w[1] as u64) << 32) | w[2] as u64 },
            _ => panic!("fpu format {fmt}"),
        }
    }

    /// FMOVE out: FPn to format 0 L, 1 S, 2 X, 4 W, 5 D, 6 B; returns 32-bit words (the TS's
    /// numbers, negative ones as their two's complement).
    pub fn to_format(&mut self, fmt: u32, x: &X) -> Vec<u32> {
        match fmt {
            0 | 4 | 6 => {
                let bits: u32 = match fmt {
                    0 => 32,
                    4 => 16,
                    _ => 8,
                };
                let max: i64 = (1i64 << (bits - 1)) - 1;
                let min: i64 = -(1i64 << (bits - 1));
                if is_nan(x) {
                    self.exc |= exc::OPERR | if is_snan(x) { exc::SNAN } else { 0 };
                    // Number((m >> (64 - bits)) & mask) | 0
                    let v = (x.m >> (64 - bits)) & if bits == 32 { 0xffff_ffff } else { (1u64 << bits) - 1 };
                    return alloc::vec![v as u32];
                }
                if is_inf(x) {
                    self.exc |= exc::OPERR;
                    return alloc::vec![(if x.s != 0 { min } else { max }) as u32];
                }
                if is_zero(x) {
                    return alloc::vec![0];
                }
                let a = exact(x);
                let v = if a.q >= 0 {
                    a.m.shl(i64::min(a.q, 80) as u64)
                } else {
                    let mode = self.rmode();
                    let r = Self::round_at(a.s, &a.m, a.q, 0, false, mode);
                    if r.inexact {
                        self.exc |= exc::INEX2;
                    }
                    r.m
                };
                let sv = if a.s != 0 { v.neg() } else { v };
                if sv > Big::from_i64(max) || sv < Big::from_i64(min) {
                    self.exc |= exc::OPERR;
                    self.exc &= !exc::INEX2;
                    return alloc::vec![(if a.s != 0 { min } else { max }) as u32];
                }
                alloc::vec![sv.to_i128() as i64 as u32]
            }
            2 => alloc::vec![(x.s << 31) | ((x.e as u32) << 16), (x.m >> 32) as u32, x.m as u32],
            1 => alloc::vec![self.to_ieee(x, 8, 23).1],
            5 => {
                let r = self.to_ieee(x, 11, 52);
                alloc::vec![r.0, r.1]
            }
            _ => panic!("fpu format {fmt}"),
        }
    }

    /// Rounds to an IEEE single or double (with its own denormals); returns (hi, lo) words.
    #[allow(clippy::wrong_self_convention)]
    fn to_ieee(&mut self, x: &X, ebits: u32, fbits: u32) -> (u32, u32) {
        let bias: i64 = (1 << (ebits - 1)) - 1;
        let pack = |s: u32, e: u64, f: &Big| -> (u32, u32) {
            let v = Big::from_u64(s as u64).shl((ebits + fbits) as u64).add(&Big::from_u64(e).shl(fbits as u64)).add(f);
            let v = v.to_i128() as u64;
            if fbits == 23 { (0, v as u32) } else { ((v >> 32) as u32, v as u32) }
        };
        let emax_field = (1u64 << ebits) - 1;
        if is_nan(x) {
            if is_snan(x) {
                self.exc |= exc::SNAN;
            }
            let fv = ((x.m & !INT_BIT) >> (63 - fbits)) | (1u64 << (fbits - 1));
            return pack(x.s, emax_field, &Big::from_u64(fv));
        }
        if is_inf(x) {
            return pack(x.s, emax_field, &Big::zero());
        }
        if is_zero(x) {
            return pack(x.s, 0, &Big::zero());
        }
        let pr = Prec { p: fbits as i64 + 1, emin: 1 - bias, emax: bias, floor: None, tiny: None };
        let a = exact(x);
        let r = self.round_fpcr(a.s, &a.m, a.q, &pr, false);
        if is_inf(&r) {
            return pack(r.s, emax_field, &Big::zero());
        }
        if is_zero(&r) {
            return pack(r.s, 0, &Big::zero());
        }
        let ra = exact(&r);
        let lead = ra.q + ra.m.ts_bit_len() as i64 - 1;
        if lead < 1 - bias {
            let f = ra.m.shr_signed((1 - bias - fbits as i64) - ra.q);
            return pack(r.s, 0, &f);
        }
        let f = ra.m.shr_signed(ra.m.ts_bit_len() as i64 - 1 - fbits as i64).low_bits(fbits as u64);
        pack(r.s, (lead + bias) as u64, &f)
    }

    /// A packed decimal real (three longs) to extended: exact, rounded once; INEX1 for an inexact
    /// conversion (fpu.ts `fromPacked`).
    pub fn from_packed(&mut self, w: &[u32]) -> X {
        let w = &pad3(w); // missing words read as 0 (`undefined >>> 0` in the TS), as in from_format
        let sm = (w[0] >> 31) & 1;
        let se = (w[0] >> 30) & 1;
        let exp_field = (w[0] >> 16) & 0xfff;
        let frac = ((w[1] as u64) << 32) | w[2] as u64;
        if exp_field == 0xfff && (w[0] & 0x3000_0000) == 0x3000_0000 && se != 0 {
            if frac == 0 {
                return inf(sm);
            }
            return X { s: sm, e: 0x7fff, m: frac };
        }
        let ten = Big::from_u64(10);
        let mut d = Big::from_u64((w[0] & 0xf) as u64);
        for i in (0..16).rev() {
            d = d.mul(&ten).add(&Big::from_u64((frac >> (4 * i)) & 0xf));
        }
        if d.is_zero() {
            return zero(sm);
        }
        if self.is040() {
            return self.decbin040(w, &d);
        }
        let exp = ((exp_field >> 8) & 0xf) * 100 + ((exp_field >> 4) & 0xf) * 10 + (exp_field & 0xf);
        let e10 = (if se != 0 { -(exp as i64) } else { exp as i64 }) - 16;
        let before = self.exc;
        let x = if e10 >= 0 {
            self.round_big(sm, &d.mul(&ten.pow(e10 as u32)))
        } else {
            self.round_ratio(sm, &d, &ten.pow((-e10) as u32))
        };
        if self.exc & exc::INEX2 != 0 && before & exc::INEX2 == 0 {
            self.exc &= !exc::INEX2;
            self.exc |= exc::INEX1;
        }
        x
    }

    /// Packed decimal input on the 68040 as the FPSP computes it (fpu.ts `decbin040`).
    fn decbin040(&mut self, w: &[u32], d: &Big) -> X {
        use crate::fpu_conv::{pow10_table, DECBIN_RTABLE};
        let sm = (w[0] >> 31) & 1;
        let digits = (((w[0] >> 24) & 0xf) * 100 + ((w[0] >> 20) & 0xf) * 10 + ((w[0] >> 16) & 0xf)) as i64;
        let e = (if (w[0] >> 30) & 1 != 0 { -digits } else { digits }) - 16;
        let mut se: u32 = if e < 0 { 1 } else { 0 };
        let mut mag = e.abs();
        let mut m = d.clone();
        let nib = |v: u32, i: u32| (v >> (28 - 4 * i)) & 0xf;
        let ten = Big::from_u64(10);
        if mag > 27 {
            let mut c: i64 = 0;
            if se == 0 {
                if (w[0] & 0xf) == 0 {
                    c = 1;
                    let mut lw = w[1];
                    if lw == 0 {
                        c += 8;
                        lw = w[2];
                    }
                    let mut i = 0;
                    while i < 8 && nib(lw, i) == 0 {
                        c += 1;
                        i += 1;
                    }
                }
                mag -= c;
                if mag < 0 {
                    mag = -mag;
                    se = 1;
                }
                m = m.mul(&ten.pow(c as u32));
            } else {
                let mut lw = w[2];
                if lw == 0 {
                    c = 8;
                    lw = w[1];
                }
                let mut i: i32 = 7;
                while i >= 0 && nib(lw, i as u32) == 0 {
                    c += 1;
                    i -= 1;
                }
                mag -= c;
                if mag <= 0 {
                    mag = -mag;
                    se = 0;
                }
                m = m.div(&ten.pow(c as u32));
            }
        }
        let mode = DECBIN_RTABLE[(((self.fpcr >> 4) & 3) * 4 + sm * 2 + se) as usize];
        let before = self.exc;
        let mut p = Ex { s: 0, m: Big::from_u64(1), q: 0 };
        let mut bit = 0u32;
        let mut k = mag;
        while k != 0 {
            if k & 1 != 0 {
                let t = pow10_table(mode, bit);
                let r = self.round(0, &p.m.mul(&t.m), p.q + t.q, &PREC_X, false, mode);
                p = exact(&r);
            }
            bit += 1;
            k >>= 1;
        }
        self.exc = before;
        let x = if se == 0 {
            self.round(sm, &m.mul(&p.m), p.q, &PREC_X, false, mode)
        } else {
            let sh = i64::max(0, 70 + p.m.ts_bit_len() as i64 - m.ts_bit_len() as i64);
            let num = m.shl(sh as u64);
            let sticky = !num.rem(&p.m).is_zero();
            self.round(sm, &num.div(&p.m), -sh - p.q, &PREC_X, sticky, mode)
        };
        if self.exc & exc::INEX2 != 0 && before & exc::INEX2 == 0 {
            self.exc &= !exc::INEX2;
            self.exc |= exc::INEX1;
        }
        x
    }
    /// Rounds the integer `m` to extended precision.
    fn round_big(&mut self, s: u32, m: &Big) -> X {
        self.round_fpcr(s, m, 0, &PREC_X, false)
    }
    /// Rounds num/den to extended precision.
    fn round_ratio(&mut self, s: u32, num: &Big, den: &Big) -> X {
        let extra = 70 + den.ts_bit_len() as i64 - num.ts_bit_len() as i64;
        let sh = i64::max(0, extra);
        let n2 = num.shl(sh as u64);
        let q = n2.div(den);
        let sticky = !n2.rem(den).is_zero();
        self.round_fpcr(s, &q, -sh, &PREC_X, sticky)
    }
}

/// Operand tags (STAG/DTAG, MC68040UM §9.8).
pub(crate) const TAG_NORM: u32 = 0;
pub(crate) const TAG_ZERO: u32 = 1;
pub(crate) const TAG_INF: u32 = 2;
pub(crate) const TAG_NAN: u32 = 3;
pub(crate) const TAG_XDEN: u32 = 4;
pub(crate) const TAG_SDDEN: u32 = 5;
/// The state-frame tag of an extended value (fpu.ts `tagX`).
pub fn tag_x(x: &X) -> u32 {
    if x.e == 0x7fff {
        return if (x.m & !INT_BIT) == 0 { TAG_INF } else { TAG_NAN };
    }
    if x.e == 0 {
        return if x.m == 0 { TAG_ZERO } else { TAG_XDEN };
    }
    if (x.m & INT_BIT) == 0 { TAG_XDEN } else { TAG_NORM }
}
/// The tag byte (fpu.ts `tagByte`).
pub(crate) fn tag_byte(tag: u32, x: Option<&X>) -> u32 {
    (tag << 5) | if x.is_some_and(|x| x.e <= 0x3fff) { 0x10 } else { 0 }
}

// ---- packed decimal output, exception bookkeeping, the condition predicate (fpu.ts 726-937) -----

impl M68kFpu {
    /// Extended to packed decimal with the k-factor (fpu.ts `toPacked`).
    pub fn to_packed(&mut self, x: &X, k: i64) -> [u32; 3] {
        let mut k = k;
        if k > 17 {
            self.exc |= exc::OPERR;
            k = 17;
        }
        let sm = x.s;
        if is_nan(x) || is_inf(x) {
            if is_snan(x) {
                self.exc |= exc::SNAN;
            }
            let m = if is_inf(x) { 0 } else { x.m };
            return [(sm << 31) | 0x7fff_0000, (m >> 32) as u32, m as u32];
        }
        if is_zero(x) {
            return [sm << 31, 0, 0];
        }
        if self.is040() {
            return self.bindec040(x, k);
        }
        let a = exact(x);
        let mut num = a.m.clone();
        let mut den = Big::from_u64(1);
        if a.q >= 0 {
            num = num.shl(a.q as u64);
        } else {
            den = den.shl((-a.q) as u64);
        }
        let ten = Big::from_u64(10);
        let d = (num.ts_bit_len() as i64 - den.ts_bit_len() as i64) as f64;
        let mut ilog = crate::js::floor(d * core::f64::consts::LOG10_E * core::f64::consts::LN_2) as i64;
        let ge = |e: i64| if e >= 0 { num >= den.mul(&ten.pow(e as u32)) } else { num.mul(&ten.pow((-e) as u32)) >= den };
        while ge(ilog + 1) {
            ilog += 1;
        }
        while !ge(ilog) {
            ilog -= 1;
        }
        let digits_for = |il: i64| i64::max(1, i64::min(17, if k > 0 { k } else { il + 1 - k }));
        let mut len = digits_for(ilog);
        let mode = self.rmode();
        let scaled = |il: i64, n: i64| -> (Big, bool) {
            let p = il + 1 - n;
            let (mut nu, mut de) = (num.clone(), den.clone());
            if p >= 0 {
                de = de.mul(&ten.pow(p as u32));
            } else {
                nu = nu.mul(&ten.pow((-p) as u32));
            }
            let mut q = nu.div(&de);
            let r = nu.sub(&q.mul(&de));
            if r.is_zero() {
                return (q, false);
            }
            let twice = r.shl(1);
            let up = match mode {
                0 => twice > de || (twice == de && q.bit(0)),
                2 => sm == 1,
                3 => sm == 0,
                _ => false,
            };
            if up {
                q = q.add(&Big::from_u64(1));
            }
            (q, true)
        };
        let mut r = scaled(ilog, len);
        if k <= 0 && ilog < k {
            ilog = k;
            len = 1;
            r = scaled(k, 1);
            if r.0.is_zero() {
                if r.1 {
                    self.exc |= exc::INEX2;
                }
                return [(sm << 31) | (if k < 0 { 1 << 30 } else { 0 }) | (1 << 16), 0, 0];
            }
        } else if r.0 >= ten.pow(len as u32) {
            ilog += 1;
            len = digits_for(ilog);
            r = scaled(ilog, len);
        }
        let _ = len;
        if r.1 {
            self.exc |= exc::INEX2;
        }
        self.pack_words(sm, if ilog < 0 { 1 } else { 0 }, ilog.unsigned_abs() as u32, &r.0, 0)
    }
    /// The packed words (fpu.ts `packWords`).
    fn pack_words(&mut self, sm: u32, se: u32, e: u32, mant: &Big, len: usize) -> [u32; 3] {
        let mut digits: alloc::string::String = mant.to_decimal();
        while digits.len() < len {
            digits.insert(0, '0');
        }
        while digits.len() < 17 {
            digits.push('0');
        }
        digits.truncate(17);
        let d = digits.as_bytes();
        if e > 999 {
            self.exc |= exc::OPERR;
        }
        let ed = [(e / 1000) % 10, (e / 100) % 10, (e / 10) % 10, e % 10];
        let dig = |i: usize| (d[i] - b'0') as u32;
        let w0 = (sm << 31) | (se << 30) | (ed[1] << 24) | (ed[2] << 20) | (ed[3] << 16) | (ed[0] << 12) | dig(0);
        let mut w1 = 0u32;
        let mut w2 = 0u32;
        for i in 0..8 {
            w1 = (w1 << 4) | dig(1 + i);
            w2 = (w2 << 4) | dig(9 + i);
        }
        [w0, w1, w2]
    }

    /// Packed decimal output on the 68040 as the FPSP computes it (fpu.ts `bindec040`).
    fn bindec040(&mut self, x: &X, k: i64) -> [u32; 3] {
        use crate::fpu_conv::{pow10_table, rnd_signed, BINDEC_RTABLE, LOG2_DN, LOG2_UP};
        let sm = x.s;
        let um = self.rmode();
        let mut m = x.m;
        let mut e = x.e as i64;
        let mut den = false;
        if tag_x(x) == TAG_XDEN {
            loop {
                e -= 1;
                m <<= 1;
                if !(m != 0 && (m & INT_BIT) == 0) {
                    break;
                }
            }
            if m == 0 {
                return self.pack_words(sm, 0, 0, &Big::zero(), 0);
            }
            den = e <= 0;
        }
        let mb = Big::from_u64(m);
        let q = e - BIAS - 63;
        let mut ilog: i64 = if den {
            -4933
        } else {
            let t1 = rnd_signed(&mb.add(&Big::from_i64(e - BIAS).shl(63)), -63, 2, false);
            let t2 = rnd_signed(&t1.n.sub(&Big::pow2((-t1.q) as u64)), t1.q, 2, false);
            let lg = if !t2.n.is_neg() { LOG2_DN } else { LOG2_UP };
            let t3 = rnd_signed(&t2.n.mul(&Big::from_u64(lg)), t2.q - 65, 2, false);
            let v = if t3.q >= 0 { t3.n.shl(t3.q as u64) } else { t3.n.shr((-t3.q) as u64) };
            v.to_i128() as i64
        };
        let ten = Big::from_u64(10);
        let mut inexact = false;
        let mut ictr = false;
        let mut yint;
        let mut len: i64;
        loop {
            len = if k > 0 { k } else { ilog + 1 - k };
            if len <= 0 {
                len = 1;
            } else if len > 17 {
                len = 17;
            }
            if k <= 0 && ilog < k {
                ilog = k;
            }
            let mut iscale = ilog + 1 - len;
            let mut d2 = 0;
            let lambda: u32 = if iscale < 0 { 1 } else { 0 };
            if iscale <= -4908 {
                iscale += 24;
                d2 = 24;
            }
            let iscale = iscale.abs();
            let tm = BINDEC_RTABLE[(um * 4 + lambda * 2 + sm) as usize];
            let mut pn = Big::from_u64(1);
            let mut pq: i64 = 0;
            let mut bit = 0u32;
            let mut v = iscale;
            while v != 0 {
                if v & 1 != 0 {
                    let t = pow10_table(tm, bit);
                    let r = rnd_signed(&pn.mul(&t.m), pq + t.q, tm, false);
                    pn = r.n;
                    pq = r.q;
                }
                bit += 1;
                v >>= 1;
            }
            let mut y = if lambda == 0 {
                let sh = i64::max(0, 70 + pn.ts_bit_len() as i64 - mb.ts_bit_len() as i64);
                let num = mb.shl(sh as u64);
                let sticky = !num.rem(&pn).is_zero();
                rnd_signed(&num.div(&pn), q - sh - pq, 1, sticky)
            } else if den {
                let mut y = rnd_signed(&mb.mul(&pn), q + pq, 1, false);
                let a = pow10_table(0, 3);
                let b = pow10_table(0, 4);
                y = rnd_signed(&y.n.mul(&a.m), y.q + a.q, 1, false);
                rnd_signed(&y.n.mul(&b.m), y.q + b.q, 1, false)
            } else {
                let mut yn = mb.clone();
                let mut yq = q;
                if d2 != 0 {
                    let a = pow10_table(0, 3);
                    let b = pow10_table(0, 4);
                    let mut r = rnd_signed(&yn.mul(&a.m), yq + a.q, 1, false);
                    r = rnd_signed(&r.n.mul(&b.m), r.q + b.q, 1, false);
                    yn = r.n;
                    yq = r.q;
                }
                rnd_signed(&yn.mul(&pn), yq + pq, 1, false)
            };
            if y.inexact {
                // y.n | 1n (y.n is non-negative here)
                if !y.n.bit(0) {
                    y.n = y.n.add(&Big::from_u64(1));
                }
            }
            let (fm, finexact) = Self::round_at_pub(sm, &y.n, y.q, 0, false, um);
            if finexact {
                inexact = true;
            }
            yint = fm;
            let lo = ten.pow((len - 1) as u32);
            let hi = lo.mul(&ten);
            if !ictr {
                if !den && yint < lo {
                    ilog -= 1;
                    ictr = true;
                    continue;
                }
                if yint > hi {
                    ilog += 1;
                    ictr = true;
                    continue;
                }
                if yint == hi {
                    yint = yint.div(&ten);
                    ilog += 1;
                }
            } else if yint == hi {
                yint = yint.div(&ten);
                ilog += 1;
                len += 1;
            }
            break;
        }
        if inexact {
            self.exc |= exc::INEX2;
        }
        let emag = if !yint.is_zero() {
            ilog.unsigned_abs() as u32
        } else if den {
            if k < 0 { ilog.unsigned_abs() as u32 } else { 4933 }
        } else {
            1
        };
        self.pack_words(sm, if ilog < 0 { 1 } else { 0 }, emag, &yint, len as usize)
    }

    /// Starts an arithmetic instruction: clears the exception byte.
    pub fn begin(&mut self) {
        self.exc = 0;
        self.idle = true;
    }
    /// Ends it: exception byte, accrued byte; the vector of an enabled exception or 0.
    pub fn end(&mut self) -> u32 {
        let e = self.exc;
        let mut acc = self.fpsr & 0xf8;
        if e & (exc::SNAN | exc::OPERR) != 0 {
            acc |= 0x80;
        }
        if e & exc::OVFL != 0 {
            acc |= 0x40;
        }
        if e & exc::UNFL != 0 && e & exc::INEX2 != 0 {
            acc |= 0x20;
        }
        if e & exc::DZ != 0 {
            acc |= 0x10;
        }
        if e & (exc::INEX1 | exc::INEX2 | exc::OVFL) != 0 {
            acc |= 0x08;
        }
        self.fpsr = (self.fpsr & 0xffff_0000) | (e & 0xff00) | acc;
        let en = e & self.fpcr & 0xff00;
        if en == 0 {
            return 0;
        }
        if en & exc::BSUN != 0 {
            48
        } else if en & exc::SNAN != 0 {
            54
        } else if en & exc::OPERR != 0 {
            52
        } else if en & exc::OVFL != 0 {
            53
        } else if en & exc::UNFL != 0 {
            51
        } else if en & exc::DZ != 0 {
            50
        } else {
            49
        }
    }
    pub fn add_exc(&mut self, bits: u32) {
        self.exc |= bits;
    }
    /// The FPU condition predicate, setting BSUN.
    pub fn test(&mut self, pred: u32) -> bool {
        let cc = self.fpsr;
        let n = cc & CC_N != 0;
        let z = cc & CC_Z != 0;
        let nan = cc & CC_NAN != 0;
        if pred & 0x10 != 0 && nan {
            self.exc |= exc::BSUN;
        }
        match pred & 0xf {
            0 => false,
            1 => z,
            2 => !(nan || z || n),
            3 => z || !(nan || n),
            4 => n && !(nan || z),
            5 => z || (n && !nan),
            6 => !(nan || z),
            7 => !nan,
            8 => nan,
            9 => nan || z,
            10 => nan || !(n || z),
            11 => nan || z || !n,
            12 => nan || (n && !z),
            13 => nan || z || n,
            14 => !z,
            _ => true,
        }
    }
}
