//! A small arbitrary-precision signed integer with JavaScript BigInt semantics, for the FPU's exact
//! arithmetic (fpu.ts and fpu-trans.ts compute with BigInt). Sign and magnitude, 64-bit limbs,
//! least significant first, no trailing zero limbs (zero is non-negative with no limbs).
//!
//! The operations keep BigInt's rules: `>>` rounds toward negative infinity, `/` and `%` truncate
//! toward zero (the remainder has the dividend's sign), `Number(x)` rounds to the nearest double
//! (ties to even). `&` is used by the FPU on non-negative values only ([`Big::low_bits`]).

use alloc::string::String;
use alloc::vec;
use alloc::vec::Vec;
use core::cmp::Ordering;

#[derive(Clone, Debug, PartialEq, Eq, Default)]
pub struct Big {
    neg: bool,
    mag: Vec<u64>,
}

fn trim(v: &mut Vec<u64>) {
    while v.last() == Some(&0) {
        v.pop();
    }
}
fn cmp_mag(a: &[u64], b: &[u64]) -> Ordering {
    if a.len() != b.len() {
        return a.len().cmp(&b.len());
    }
    for i in (0..a.len()).rev() {
        if a[i] != b[i] {
            return a[i].cmp(&b[i]);
        }
    }
    Ordering::Equal
}
fn add_mag(a: &[u64], b: &[u64]) -> Vec<u64> {
    let (a, b) = if a.len() >= b.len() { (a, b) } else { (b, a) };
    let mut out = Vec::with_capacity(a.len() + 1);
    let mut carry = 0u64;
    for (i, &ai) in a.iter().enumerate() {
        let (s1, c1) = ai.overflowing_add(*b.get(i).unwrap_or(&0));
        let (s2, c2) = s1.overflowing_add(carry);
        out.push(s2);
        carry = (c1 as u64) + (c2 as u64);
    }
    if carry != 0 {
        out.push(carry);
    }
    out
}
/// a - b for |a| >= |b|.
fn sub_mag(a: &[u64], b: &[u64]) -> Vec<u64> {
    let mut out = Vec::with_capacity(a.len());
    let mut borrow = 0u64;
    for (i, &ai) in a.iter().enumerate() {
        let (d1, b1) = ai.overflowing_sub(*b.get(i).unwrap_or(&0));
        let (d2, b2) = d1.overflowing_sub(borrow);
        out.push(d2);
        borrow = (b1 as u64) + (b2 as u64);
    }
    trim(&mut out);
    out
}
fn mul_mag(a: &[u64], b: &[u64]) -> Vec<u64> {
    if a.is_empty() || b.is_empty() {
        return Vec::new();
    }
    let mut out = vec![0u64; a.len() + b.len()];
    for (i, &x) in a.iter().enumerate() {
        let mut carry = 0u128;
        for (j, &y) in b.iter().enumerate() {
            let t = out[i + j] as u128 + (x as u128) * (y as u128) + carry;
            out[i + j] = t as u64;
            carry = t >> 64;
        }
        let mut k = i + b.len();
        while carry != 0 {
            let t = out[k] as u128 + carry;
            out[k] = t as u64;
            carry = t >> 64;
            k += 1;
        }
    }
    trim(&mut out);
    out
}
fn bit_len_mag(a: &[u64]) -> u64 {
    match a.last() {
        None => 0,
        Some(&top) => (a.len() as u64 - 1) * 64 + (64 - top.leading_zeros() as u64),
    }
}
fn shl_mag(a: &[u64], n: u64) -> Vec<u64> {
    if a.is_empty() {
        return Vec::new();
    }
    let limbs = (n / 64) as usize;
    let bits = (n % 64) as u32;
    let mut out = vec![0u64; limbs];
    if bits == 0 {
        out.extend_from_slice(a);
    } else {
        let mut carry = 0u64;
        for &x in a {
            out.push((x << bits) | carry);
            carry = x >> (64 - bits);
        }
        if carry != 0 {
            out.push(carry);
        }
    }
    out
}
/// The magnitude shifted right, and whether nonzero bits were shifted out.
fn shr_mag(a: &[u64], n: u64) -> (Vec<u64>, bool) {
    let limbs = (n / 64) as usize;
    if limbs >= a.len() {
        return (Vec::new(), !a.is_empty());
    }
    let bits = (n % 64) as u32;
    let mut lost = a[..limbs].iter().any(|&x| x != 0);
    let mut out = Vec::with_capacity(a.len() - limbs);
    if bits == 0 {
        out.extend_from_slice(&a[limbs..]);
    } else {
        lost |= (a[limbs] & ((1u64 << bits) - 1)) != 0;
        for i in limbs..a.len() {
            let hi = if i + 1 < a.len() { a[i + 1] << (64 - bits) } else { 0 };
            out.push((a[i] >> bits) | hi);
        }
    }
    trim(&mut out);
    (out, lost)
}
/// Schoolbook long division of magnitudes (bitwise; the FPU's operands are a few hundred bits).
fn divrem_mag(a: &[u64], b: &[u64]) -> (Vec<u64>, Vec<u64>) {
    assert!(!b.is_empty(), "BigInt division by zero");
    if cmp_mag(a, b) == Ordering::Less {
        return (Vec::new(), a.to_vec());
    }
    if b.len() == 1 {
        let d = b[0] as u128;
        let mut q = vec![0u64; a.len()];
        let mut r = 0u128;
        for i in (0..a.len()).rev() {
            let cur = (r << 64) | a[i] as u128;
            q[i] = (cur / d) as u64;
            r = cur % d;
        }
        trim(&mut q);
        let mut rv = vec![r as u64];
        trim(&mut rv);
        return (q, rv);
    }
    let n = bit_len_mag(a);
    let mut q = vec![0u64; a.len()];
    let mut r: Vec<u64> = Vec::new();
    for i in (0..n).rev() {
        r = shl_mag(&r, 1);
        if (a[(i / 64) as usize] >> (i % 64)) & 1 != 0 {
            if r.is_empty() {
                r.push(1);
            } else {
                r[0] |= 1;
            }
        }
        if cmp_mag(&r, b) != Ordering::Less {
            r = sub_mag(&r, b);
            q[(i / 64) as usize] |= 1u64 << (i % 64);
        }
    }
    trim(&mut q);
    (q, r)
}

impl Big {
    pub fn zero() -> Big {
        Big::default()
    }
    fn make(neg: bool, mut mag: Vec<u64>) -> Big {
        trim(&mut mag);
        let neg = neg && !mag.is_empty();
        Big { neg, mag }
    }
    pub fn from_u64(v: u64) -> Big {
        Big::make(false, vec![v])
    }
    pub fn from_i64(v: i64) -> Big {
        Big::make(v < 0, vec![v.unsigned_abs()])
    }
    pub fn from_u128(v: u128) -> Big {
        Big::make(false, vec![v as u64, (v >> 64) as u64])
    }
    pub fn from_i128(v: i128) -> Big {
        let m = v.unsigned_abs();
        Big::make(v < 0, vec![m as u64, (m >> 64) as u64])
    }
    /// `BigInt(n)` of an integral JS number.
    pub fn from_f64(v: f64) -> Big {
        assert!(v.is_finite() && v == crate::js::floor(v), "BigInt of a non-integer");
        let neg = v < 0.0;
        let a = if neg { -v } else { v };
        if a < 18_446_744_073_709_551_616.0 {
            return Big::make(neg, vec![a as u64]);
        }
        let bits = a.to_bits();
        let e = ((bits >> 52) & 0x7ff) as i64 - 1075;
        let m = (bits & ((1u64 << 52) - 1)) | (1u64 << 52);
        let r = Big::from_u64(m).shl(e as u64);
        if neg { r.neg() } else { r }
    }
    /// 1 << n.
    pub fn pow2(n: u64) -> Big {
        Big::from_u64(1).shl(n)
    }
    pub fn is_zero(&self) -> bool {
        self.mag.is_empty()
    }
    pub fn is_neg(&self) -> bool {
        self.neg
    }
    pub fn neg(&self) -> Big {
        Big::make(!self.neg, self.mag.clone())
    }
    pub fn abs(&self) -> Big {
        Big::make(false, self.mag.clone())
    }
    pub fn add(&self, o: &Big) -> Big {
        if self.neg == o.neg {
            return Big::make(self.neg, add_mag(&self.mag, &o.mag));
        }
        match cmp_mag(&self.mag, &o.mag) {
            Ordering::Equal => Big::zero(),
            Ordering::Greater => Big::make(self.neg, sub_mag(&self.mag, &o.mag)),
            Ordering::Less => Big::make(o.neg, sub_mag(&o.mag, &self.mag)),
        }
    }
    pub fn sub(&self, o: &Big) -> Big {
        self.add(&o.neg())
    }
    pub fn mul(&self, o: &Big) -> Big {
        Big::make(self.neg != o.neg, mul_mag(&self.mag, &o.mag))
    }
    /// `this << n` (n >= 0).
    pub fn shl(&self, n: u64) -> Big {
        Big::make(self.neg, shl_mag(&self.mag, n))
    }
    /// `this >> n` (n >= 0): toward negative infinity, as BigInt's.
    pub fn shr(&self, n: u64) -> Big {
        let (m, lost) = shr_mag(&self.mag, n);
        if self.neg && lost {
            Big::make(true, add_mag(&m, &[1]))
        } else {
            Big::make(self.neg, m)
        }
    }
    /// BigInt `<<` with a signed count (`x << BigInt(k)`, a negative k shifting right).
    pub fn shl_signed(&self, k: i64) -> Big {
        if k >= 0 { self.shl(k as u64) } else { self.shr(k.unsigned_abs()) }
    }
    /// BigInt `>>` with a signed count.
    pub fn shr_signed(&self, k: i64) -> Big {
        if k >= 0 { self.shr(k as u64) } else { self.shl(k.unsigned_abs()) }
    }
    /// `this / o`, truncated toward zero.
    pub fn div(&self, o: &Big) -> Big {
        let (q, _) = divrem_mag(&self.mag, &o.mag);
        Big::make(self.neg != o.neg, q)
    }
    /// `this % o`, with the dividend's sign.
    pub fn rem(&self, o: &Big) -> Big {
        let (_, r) = divrem_mag(&self.mag, &o.mag);
        Big::make(self.neg, r)
    }
    /// `this ** e`.
    pub fn pow(&self, e: u32) -> Big {
        let mut r = Big::from_u64(1);
        let mut b = self.clone();
        let mut e = e;
        while e > 0 {
            if e & 1 == 1 {
                r = r.mul(&b);
            }
            b = b.mul(&b);
            e >>= 1;
        }
        r
    }
    /// The number of bits of |this| (0 for zero).
    pub fn bit_len(&self) -> u64 {
        bit_len_mag(&self.mag)
    }
    /// fpu.ts's `bitLen`: `m.toString(2).length`, which counts the minus sign of a negative value.
    pub fn ts_bit_len(&self) -> u64 {
        if self.is_zero() {
            0
        } else {
            self.bit_len() + self.neg as u64
        }
    }
    /// `this & ((1n << n) - 1n)` (a negative value in two's complement, as BigInt's `&`).
    pub fn low_bits(&self, n: u64) -> Big {
        if self.neg {
            return self.sub(&self.shr(n).shl(n));
        }
        let limbs = n.div_ceil(64) as usize;
        let mut m: Vec<u64> = self.mag.iter().take(limbs).copied().collect();
        if !n.is_multiple_of(64) && m.len() == limbs {
            let last = limbs - 1;
            m[last] &= (1u64 << (n % 64)) - 1;
        }
        Big::make(false, m)
    }
    /// Bit `i` of a non-negative value.
    pub fn bit(&self, i: u64) -> bool {
        let l = (i / 64) as usize;
        l < self.mag.len() && (self.mag[l] >> (i % 64)) & 1 == 1
    }
    /// The low 64 bits of |this| (`Number(x & 0xffff...n)` style extractions use this).
    pub fn low_u64(&self) -> u64 {
        self.mag.first().copied().unwrap_or(0)
    }
    /// `this & M64` (BigInt's `&`: a negative value in two's complement).
    pub fn low_u64_tc(&self) -> u64 {
        self.low_bits(64).low_u64()
    }
    /// The value as an i128 (it must fit).
    pub fn to_i128(&self) -> i128 {
        assert!(self.mag.len() <= 2, "to_i128 of a large BigInt");
        let m = (self.low_u64() as u128) | ((*self.mag.get(1).unwrap_or(&0) as u128) << 64);
        if self.neg { -(m as i128) } else { m as i128 }
    }
    /// `Number(this)`: the nearest double, ties to even (infinite beyond the range).
    pub fn to_f64(&self) -> f64 {
        let n = self.bit_len();
        let mag = if n <= 64 {
            self.low_u64() as f64 // Rust's u64 -> f64 rounds to nearest, ties to even
        } else if n > 1024 {
            f64::INFINITY
        } else {
            // the top 64 bits, with a sticky bit for the rest, then rounded by the conversion
            let sh = n - 64;
            let (top, lost) = shr_mag(&self.mag, sh);
            let t = top.first().copied().unwrap_or(0);
            let t = if lost { t | 1 } else { t };
            // t has 64 significant bits; rounding to 53 happens in the conversion, and the sticky
            // bit (bit 0) lies below the rounding position, so ties are resolved correctly
            let f = t as f64;
            f * pow2_f64(sh as i32)
        };
        if self.neg { -mag } else { mag }
    }
    fn cmp_big(&self, o: &Big) -> Ordering {
        match (self.neg, o.neg) {
            (false, true) => Ordering::Greater,
            (true, false) => Ordering::Less,
            (false, false) => cmp_mag(&self.mag, &o.mag),
            (true, true) => cmp_mag(&o.mag, &self.mag),
        }
    }
    /// The decimal digits (`x.toString()`).
    pub fn to_decimal(&self) -> String {
        if self.is_zero() {
            return String::from("0");
        }
        let mut digits: Vec<u8> = Vec::new();
        let mut m = self.mag.clone();
        let ten19 = 10_000_000_000_000_000_000u64;
        while !m.is_empty() {
            let (q, r) = divrem_mag(&m, &[ten19]);
            let mut r = r.first().copied().unwrap_or(0);
            m = q;
            for _ in 0..19 {
                digits.push(b'0' + (r % 10) as u8);
                r /= 10;
                if m.is_empty() && r == 0 {
                    break;
                }
            }
        }
        while digits.len() > 1 && digits.last() == Some(&b'0') {
            digits.pop();
        }
        if self.neg {
            digits.push(b'-');
        }
        digits.reverse();
        String::from_utf8(digits).expect("ascii")
    }
}

/// JavaScript's `2 ** k` for an integer k: exact, 0 below the subnormals, infinity above.
pub fn js_pow2(k: i64) -> f64 {
    if k > 1023 {
        f64::INFINITY
    } else if k >= -1022 {
        f64::from_bits(((k + 1023) as u64) << 52)
    } else if k >= -1074 {
        f64::from_bits(1u64 << (k + 1074))
    } else {
        0.0
    }
}

/// 2^k as a double (k within the double range).
fn pow2_f64(k: i32) -> f64 {
    let mut r = 1.0f64;
    let mut b = if k >= 0 { 2.0f64 } else { 0.5 };
    let mut e = k.unsigned_abs();
    while e > 0 {
        if e & 1 == 1 {
            r *= b;
        }
        b *= b;
        e >>= 1;
    }
    r
}

impl PartialOrd for Big {
    fn partial_cmp(&self, o: &Big) -> Option<Ordering> {
        Some(Ord::cmp(self, o))
    }
}
impl Ord for Big {
    fn cmp(&self, o: &Big) -> Ordering {
        self.cmp_big(o)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn b(v: i128) -> Big {
        Big::from_i128(v)
    }
    #[test]
    fn negative_values_and_and_tostring2_length_as_bigint() {
        // (-1n) & 0xffn = 0xffn; (-256n) & 0xffn = 0n; (-5n) & M64; (-1n).toString(2).length = 2
        assert_eq!(Big::from_i64(-1).low_bits(8), Big::from_u64(0xff));
        assert_eq!(Big::from_i64(-256).low_bits(8), Big::zero());
        assert_eq!(Big::from_i64(-5).low_u64_tc(), (-5i64) as u64);
        assert_eq!(Big::from_i64(-1).ts_bit_len(), 2);
        assert_eq!(Big::from_i64(4).ts_bit_len(), 3);
        assert_eq!(Big::zero().ts_bit_len(), 0);
    }
    #[test]
    fn arithmetic_matches_i128() {
        let vals: [i128; 9] = [0, 1, -1, 7, -7, 1 << 70, -(1 << 70) + 12345, 0x1234_5678_9abc_def0_1122, -0xffff_ffff_ffff_ffff];
        for &x in &vals {
            for &y in &vals {
                assert_eq!(b(x).add(&b(y)).to_i128(), x + y, "{x} + {y}");
                assert_eq!(b(x).sub(&b(y)).to_i128(), x - y, "{x} - {y}");
                if x.unsigned_abs() < 1 << 60 && y.unsigned_abs() < 1 << 60 {
                    assert_eq!(b(x).mul(&b(y)).to_i128(), x * y, "{x} * {y}");
                }
                if y != 0 {
                    assert_eq!(b(x).div(&b(y)).to_i128(), x / y, "{x} / {y}");
                    assert_eq!(b(x).rem(&b(y)).to_i128(), x % y, "{x} % {y}");
                }
                assert_eq!(b(x).cmp(&b(y)), x.cmp(&y));
            }
            for s in [0u64, 1, 3, 63, 64, 65, 100] {
                assert_eq!(b(x).shr(s).to_i128(), if s >= 127 { if x < 0 { -1 } else { 0 } } else { x >> s }, "{x} >> {s}");
            }
        }
    }
    #[test]
    fn shifts_bits_and_conversions() {
        let x = Big::pow2(200).sub(&Big::from_u64(1));
        assert_eq!(x.bit_len(), 200);
        assert_eq!(x.shl(10).shr(10), x);
        assert_eq!(x.low_bits(64).low_u64(), u64::MAX);
        assert_eq!(x.low_bits(3).low_u64(), 7);
        assert_eq!(Big::from_u64(1).neg().shr(5).to_i128(), -1);
        assert_eq!(Big::from_u64(10).pow(30).to_decimal(), "1000000000000000000000000000000");
        assert_eq!(Big::from_i64(-1234567).to_decimal(), "-1234567");
        assert_eq!(Big::pow2(100).to_f64(), 1.2676506002282294e30);
        // a tie at the double's precision rounds to even
        let t = Big::pow2(53).add(&Big::from_u64(1)).shl(11);
        assert_eq!(t.to_f64(), 9007199254740992.0 * 2048.0);
        assert_eq!(Big::from_f64(-1.5e30).to_f64(), -1.5e30);
        let big = Big::pow2(130).add(&Big::from_u64(3));
        assert_eq!(big.div(&Big::pow2(70)), Big::pow2(60));
        assert_eq!(big.rem(&Big::pow2(70)).to_i128(), 3);
    }
}
