//! fpu.ts's conversions and the FPSP-style helpers (lines 946-1063 of fpu.ts at the pin):
//! `rndSigned`, the decimal tables, `pow10Table`, `toIntTrunc`, `fromInt`, `fromSingle`,
//! `fromDoubleBits`, `fromDouble`, `toDouble`.

use crate::big::Big;
use crate::fpu::{exact, is_inf, is_nan, is_zero, zero, X, BIAS};

const INT_BIT: u64 = 1 << 63;

/// fpu.ts `rndSigned`'s result.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Rs {
    pub n: Big,
    pub q: i64,
    pub inexact: bool,
}

/// Rounds the signed value n * 2^q to 64 significant bits toward `mode`; no exponent range.
pub(crate) fn rnd_signed(n: &Big, q: i64, mode: u32, sticky: bool) -> Rs {
    let neg = n.is_neg();
    let mut a = n.abs();
    let mut q = q;
    if a.is_zero() {
        return Rs { n: Big::zero(), q, inexact: sticky };
    }
    let mut sh = a.ts_bit_len() as i64 - 64;
    if sh < 0 {
        a = a.shl((-sh) as u64);
        q += sh;
        sh = 0;
    }
    let mut kept = a.shr(sh as u64);
    let rest = a.sub(&kept.shl(sh as u64));
    let inexact = !rest.is_zero() || sticky;
    let mut up = false;
    if inexact {
        if mode == 0 {
            let half = if sh > 0 { Big::pow2(sh as u64 - 1) } else { Big::from_u64(1) };
            up = sh > 0 && (rest > half || (rest == half && (sticky || kept.bit(0))));
        } else if mode == 2 {
            up = neg;
        } else if mode == 3 {
            up = !neg;
        }
    }
    let mut qq = q + sh;
    if up {
        kept = kept.add(&Big::from_u64(1));
        if kept.ts_bit_len() > 64 {
            kept = kept.shr(1);
            qq += 1;
        }
    }
    Rs { n: if neg { kept.neg() } else { kept }, q: qq, inexact }
}

/// log10(2) rounded down and up (bindec's LOG2 and LOG2UP1).
pub(crate) const LOG2_DN: u64 = 0x9a20_9a84_fbcf_f798;
pub(crate) const LOG2_UP: u64 = 0x9a20_9a84_fbcf_f799;
/// bindec's rounding direction for 10^|ISCALE|.
pub(crate) const BINDEC_RTABLE: [u32; 16] = [0, 0, 0, 0, 3, 3, 2, 2, 3, 2, 2, 3, 2, 3, 3, 2];
/// decbin's rounding direction for the power of ten.
pub(crate) const DECBIN_RTABLE: [u32; 16] = [0, 0, 0, 0, 2, 3, 2, 3, 2, 3, 3, 2, 3, 2, 2, 3];

/// fpu.ts `{ m, q }` pairs.
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Mq {
    pub m: Big,
    pub q: i64,
}

/// 10^(2^bit) rounded to extended precision toward `mode` (the FPSP's PTENRN/PTENRM/PTENRP).
/// (The TS caches the table; it is computed afresh here, with the same result.)
pub(crate) fn pow10_table(mode: u32, bit: u32) -> Mq {
    let v = Big::from_u64(10).pow(1u32 << bit);
    let len = v.ts_bit_len() as i64;
    if len <= 64 {
        return Mq { m: v, q: 0 };
    }
    let sh = (len - 64) as u64;
    let mut m = v.shr(sh);
    let rest = v.sub(&m.shl(sh));
    let half = Big::pow2(sh - 1);
    if !rest.is_zero() && (mode == 3 || (mode == 0 && (rest > half || (rest == half && m.bit(0))))) {
        m = m.add(&Big::from_u64(1));
    }
    if m.ts_bit_len() > 64 {
        m = m.shr(1);
        Mq { m, q: sh as i64 + 1 }
    } else {
        Mq { m, q: sh as i64 }
    }
}

/// The integer part toward zero of a finite X as a JS number, capped at 2^40 (fpu.ts `toIntTrunc`).
pub(crate) fn to_int_trunc(x: &X) -> i64 {
    let a = exact(x);
    let cap = Big::pow2(40);
    let v = if a.q >= 0 {
        if a.q > 40 { cap.clone() } else { a.m.shl(a.q as u64) }
    } else {
        a.m.shr((-a.q) as u64)
    };
    let v = if v > cap { cap } else { v };
    let n = v.to_i128() as i64;
    if a.s != 0 { -n } else { n }
}

/// fpu.ts `fromInt` (an integer JS number).
pub fn from_int(v: i64) -> X {
    if v == 0 {
        return zero(0);
    }
    let s = if v < 0 { 1 } else { 0 };
    let m = v.unsigned_abs();
    let len = 64 - m.leading_zeros() as i64;
    X { s, e: (len - 1 + BIAS) as i32, m: m << (64 - len) }
}
/// fpu.ts `fromSingle`.
pub fn from_single(w: u32) -> X {
    let s = w >> 31;
    let e = (w >> 23) & 0xff;
    let f = (w & 0x7f_ffff) as u64;
    if e == 0xff {
        return X { s, e: 0x7fff, m: if f == 0 { 0 } else { INT_BIT | (f << 40) } };
    }
    if e == 0 {
        if f == 0 {
            return zero(s);
        }
        let len = 64 - f.leading_zeros() as i64;
        return X { s, e: ((-126 - 23 + len - 1) + BIAS) as i32, m: f << (64 - len) };
    }
    X { s, e: (e as i64 - 127 + BIAS) as i32, m: INT_BIT | (f << 40) }
}
/// fpu.ts `fromDoubleBits`.
pub fn from_double_bits(hi: u32, lo: u32) -> X {
    let s = hi >> 31;
    let e = (hi >> 20) & 0x7ff;
    let f = (((hi & 0xfffff) as u64) << 32) | lo as u64;
    if e == 0x7ff {
        return X { s, e: 0x7fff, m: if f == 0 { 0 } else { INT_BIT | (f << 11) } };
    }
    if e == 0 {
        if f == 0 {
            return zero(s);
        }
        let len = 64 - f.leading_zeros() as i64;
        return X { s, e: ((-1022 - 52 + len - 1) + BIAS) as i32, m: f << (64 - len) };
    }
    X { s, e: (e as i64 - 1023 + BIAS) as i32, m: INT_BIT | (f << 11) }
}
/// fpu.ts `fromDouble`.
pub fn from_double(d: f64) -> X {
    let b = d.to_bits();
    from_double_bits((b >> 32) as u32, b as u32)
}

pub(crate) use crate::big::js_pow2 as pow2;

/// fpu.ts `toDouble`.
pub fn to_double(x: &X) -> f64 {
    if is_nan(x) {
        return f64::NAN;
    }
    if is_inf(x) {
        return if x.s != 0 { f64::NEG_INFINITY } else { f64::INFINITY };
    }
    if is_zero(x) {
        return if x.s != 0 { -0.0 } else { 0.0 };
    }
    let a = exact(x);
    // Math.trunc(a.q / 2)
    let h = a.q / 2;
    let v = (a.m.to_f64() * pow2(h)) * pow2(a.q - h);
    if a.s != 0 { -v } else { v }
}
