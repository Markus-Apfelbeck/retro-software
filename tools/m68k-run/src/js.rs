//! The two JavaScript number functions the interpreter's clock and FPU paths use (`Math.floor`,
//! `Math.round`), exactly as the project's JavaScript-compatibility helpers define them: the
//! interpreter was ported from a TypeScript model, and its arithmetic must round as that model's.

/// `Math.floor`: the largest integer not above `x`; NaN, the infinities and -0 unchanged.
pub fn floor(x: f64) -> f64 {
    const BIG: f64 = 4_503_599_627_370_496.0; // 2^52
    if x.is_nan() || x <= -BIG || x >= BIG {
        return x; // NaN, infinities, and doubles that have no fraction
    }
    if x == 0.0 {
        return x; // keeps -0
    }
    let t = (x as i64) as f64; // truncation towards 0
    let f = if t > x { t - 1.0 } else { t };
    if f == 0.0 && x < 0.0 { -0.0 } else { f }
}

/// `Math.round`: halves round towards +infinity; -0 kept for -0.5 < x <= -0.
pub fn round(x: f64) -> f64 {
    const BIG: f64 = 4_503_599_627_370_496.0; // 2^52: no fraction at or above
    if x.is_nan() || x <= -BIG || x >= BIG {
        return x;
    }
    let f = floor(x);
    let r = if x - f >= 0.5 { f + 1.0 } else { f };
    if r == 0.0 && x < 0.0 { -0.0 } else { r }
}

/// ECMAScript ToInt32: the double taken modulo 2^32 into the signed 32-bit range (the operand
/// conversion of `|`, `&`, `^`, `<<`, `>>`).
#[inline]
pub fn to_int32(x: f64) -> i32 {
    // Below 2^63 in magnitude the truncation fits an i64 exactly, and its low 32 bits are the
    // value modulo 2^32 (two's complement). NaN and the rest take the general path.
    if x.abs() < 9_223_372_036_854_775_808.0 {
        return x as i64 as u32 as i32;
    }
    if !x.is_finite() {
        return 0;
    }
    let t = if x < 0.0 { -floor(-x) } else { floor(x) }; // truncate
    // t is an integer-valued double; reduce modulo 2^32 exactly
    let m = t % 4_294_967_296.0;
    let m = if m < 0.0 { m + 4_294_967_296.0 } else { m };
    (m as u64 as u32) as i32
}
