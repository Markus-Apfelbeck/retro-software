//! fpu.ts's decode and execute (from line 1065 at the pin): the FMOVECR constants, the operand
//! moves, `execFpu` and its instruction classes, the 68040's FPSP interface (state frames,
//! unimplemented and unsupported traps), FSAVE/FRESTORE, `attachFpu`.
//!
//! The FPU lives in `FamilyState::fpu`; the CPU takes it out for an F-line word and puts it back
//! ([`M68k::fpu_exec`]); nothing an FP instruction does through the CPU reads the FPU.

use alloc::vec::Vec;

use crate::big::Big;
use crate::cpu::{Bus, M68k, R};
use crate::cpu::vec as v;
use crate::fpu::{exc, inf, is_snan, tag_byte, tag_x, zero, FpuMode, M68kFpu, X, PREC_D, PREC_S, TAG_INF, TAG_NAN, TAG_SDDEN, TAG_XDEN, TAG_ZERO};
use crate::ops::{ea, ea_ok, privileged, trap_here};

// ---- FMOVECR constants, computed exactly (the TS caches them once; same values) ------------------

const CONST_BITS: u64 = 160;
fn atanh_inv(k: u64) -> Big {
    let one = Big::pow2(CONST_BITS);
    let kb = Big::from_u64(k);
    let mut term = one.div(&kb);
    let mut sum = term.clone();
    let mut n = Big::from_u64(1);
    let k2 = kb.mul(&kb);
    while !term.is_zero() {
        term = term.div(&k2);
        n = n.add(&Big::from_u64(2));
        sum = sum.add(&term.div(&n));
    }
    sum
}
fn atan_inv(k: u64) -> Big {
    let one = Big::pow2(CONST_BITS);
    let kb = Big::from_u64(k);
    let mut term = one.div(&kb);
    let mut sum = term.clone();
    let mut n = Big::from_u64(1);
    let mut sign = Big::from_i64(-1);
    let k2 = kb.mul(&kb);
    while !term.is_zero() {
        term = term.div(&k2);
        n = n.add(&Big::from_u64(2));
        sum = sum.add(&sign.mul(&term.div(&n)));
        sign = sign.neg();
    }
    sum
}
/// The FMOVECR constant at ROM offset `off` as (m, q), value m * 2^q, or None.
pub(crate) fn constant(off: u32) -> Option<(Big, i64)> {
    let one = Big::pow2(CONST_BITS);
    let pi = atan_inv(5).mul(&Big::from_u64(16)).sub(&atan_inv(239).mul(&Big::from_u64(4)));
    let ln2 = atanh_inv(3).mul(&Big::from_u64(2));
    let ln10 = ln2.mul(&Big::from_u64(3)).add(&atanh_inv(9).mul(&Big::from_u64(2)));
    let fx = |v: Big| Some((v, -(CONST_BITS as i64)));
    match off {
        0x00 => fx(pi),
        0x0b => fx(ln2.shl(CONST_BITS).div(&ln10)),
        0x0c => {
            let mut e = Big::zero();
            let mut t = one.clone();
            let mut k = 1u64;
            while !t.is_zero() {
                e = e.add(&t);
                t = t.div(&Big::from_u64(k));
                k += 1;
            }
            fx(e)
        }
        0x0d => fx(one.shl(CONST_BITS).div(&ln2)),
        0x0e => fx(one.shl(CONST_BITS).div(&ln10)),
        0x30 => fx(ln2),
        0x31 => fx(ln10),
        0x32..=0x3f => {
            const POW10: [u32; 14] = [0, 1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096];
            Some((Big::from_u64(10).pow(POW10[(off - 0x32) as usize]), 0))
        }
        _ => None,
    }
}

// ---- decode and execute -------------------------------------------------------------------------

pub(crate) const FMT_BYTES: [u32; 8] = [4, 4, 12, 12, 2, 8, 1, 12];
/// The 68040's hardware opmodes (everything else in 0x00-0x3f is Table 9-10).
pub(crate) fn hw040(op: u32) -> bool {
    matches!(
        op,
        0x00 | 0x04
            | 0x18
            | 0x1a
            | 0x20
            | 0x22
            | 0x23
            | 0x28
            | 0x38
            | 0x3a
            | 0x40
            | 0x44
            | 0x41
            | 0x45
            | 0x58
            | 0x5c
            | 0x5a
            | 0x5e
            | 0x60
            | 0x64
            | 0x62
            | 0x66
            | 0x63
            | 0x67
            | 0x68
            | 0x6c
            | 0x24
            | 0x27
    )
}

/// Reads an FP memory operand at an effective address (Dn for B/W/L/S).
pub(crate) fn read_operand<B: Bus>(c: &mut M68k<B>, mode: u32, reg: u32, fmt: u32) -> R<Vec<u32>> {
    let bytes = FMT_BYTES[fmt as usize];
    if mode == 0 {
        let v = c.r[reg as usize];
        return Ok(alloc::vec![match fmt {
            4 => v & 0xffff,
            6 => v & 0xff,
            _ => v,
        }]);
    }
    if mode == 7 && reg == 4 {
        if bytes == 1 {
            return Ok(alloc::vec![c.ext()? & 0xff]);
        }
        if bytes == 2 {
            return Ok(alloc::vec![c.ext()?]);
        }
        let mut out = Vec::new();
        for _ in 0..bytes / 4 {
            out.push(c.ext32()?);
        }
        return Ok(out);
    }
    let sz = match bytes {
        1 => 0,
        2 => 1,
        _ => 2,
    };
    let a = c.ea_addr(mode, reg, sz, 2)?;
    c.f().fp_ea = a;
    if bytes == 1 {
        return Ok(alloc::vec![c.read8(a)?]);
    }
    if bytes == 2 {
        return Ok(alloc::vec![c.read16(a)?]);
    }
    let mut out = Vec::new();
    for i in 0..bytes / 4 {
        out.push(c.read32(a.wrapping_add(4 * i))?);
    }
    Ok(out)
}
pub(crate) fn write_operand<B: Bus>(c: &mut M68k<B>, mode: u32, reg: u32, fmt: u32, words: &[u32]) -> R<()> {
    let bytes = FMT_BYTES[fmt as usize];
    let sz = match bytes {
        1 => 0,
        2 => 1,
        _ => 2,
    };
    if mode == 0 {
        c.set_d(reg as usize, words[0], sz);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, sz, 2)?;
    if bytes > 4 && (mode == 3 || mode == 4) {
        let an = 8 + reg as usize;
        if mode == 3 {
            c.r[an] = a.wrapping_add(bytes);
        } else {
            let na = a.wrapping_add(4).wrapping_sub(bytes);
            c.r[an] = na;
            return write_words(c, na, bytes, words);
        }
    }
    write_words(c, a, bytes, words)
}
pub(crate) fn write_words<B: Bus>(c: &mut M68k<B>, a: u32, bytes: u32, words: &[u32]) -> R<()> {
    if bytes == 1 {
        c.write8(a, words[0])
    } else if bytes == 2 {
        c.write16(a, words[0])
    } else {
        for i in 0..bytes / 4 {
            c.write32(a.wrapping_add(4 * i), words[i as usize])?;
        }
        Ok(())
    }
}
pub(crate) fn read_mem<B: Bus>(c: &mut M68k<B>, mode: u32, reg: u32, fmt: u32) -> R<Vec<u32>> {
    let bytes = FMT_BYTES[fmt as usize];
    if bytes > 4 && (mode == 3 || mode == 4) {
        let an = 8 + reg as usize;
        c.keep_reg(an);
        let a;
        if mode == 3 {
            a = c.r[an];
            c.r[an] = a.wrapping_add(bytes);
        } else {
            a = c.r[an].wrapping_sub(bytes);
            c.r[an] = a;
            c.pins.clock += 2.0;
        }
        c.f().fp_ea = a;
        let mut out = Vec::new();
        for i in 0..bytes / 4 {
            out.push(c.read32(a.wrapping_add(4 * i))?);
        }
        return Ok(out);
    }
    let mut w = read_operand(c, mode, reg, fmt)?;
    // A Dn source of a D, X or P operand is one word; the TS reads the missing words as
    // `undefined`, which every use turns into 0 (`>>> 0`, `|`, put32's shifts).
    while w.len() < (bytes / 4) as usize {
        w.push(0);
    }
    Ok(w)
}

/// Ends an FP instruction: the enabled arithmetic exception after it, else the prefetch.
pub(crate) fn finish<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>) -> R<()> {
    let vec = f.end();
    if vec == 0 {
        return c.prefetch();
    }
    let pc = c.pc.wrapping_sub(2);
    if f.is040() {
        let ea = c.fr().fp_ea;
        c.exception_format3(vec, pc, ea)
    } else {
        c.exception(vec, pc, 4)
    }
}

/// fpu.ts `execFpu`: an F-line word with coprocessor id 1; false if it is not an FPU instruction.
pub(crate) fn exec_fpu<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, op: u32) -> R<bool> {
    let ty = (op >> 6) & 7;
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    if ty < 4 && f.frame.is_some() {
        if f.pend_vec != 0 {
            let v = f.pend_vec;
            f.pend_vec = 0;
            let ipc = c.instr_pc;
            c.exception(v, ipc, 4)?;
            return Ok(true);
        }
        f.frame = None;
    }
    match ty {
        0 => general(f, c, op, mode, reg),
        1 if !fpu_ea_ok(f, op, 0) => {
            trap_here(c, v::LINE_F)?;
            Ok(true)
        }
        1 => conditional(f, c, op, mode, reg),
        2 | 3 => branch(f, c, op),
        4 | 5 if !fpu_ea_ok(f, op, 0) => {
            trap_here(c, v::LINE_F)?;
            Ok(true)
        }
        4 => fsave(f, c, mode, reg),
        5 => frestore(f, c, mode, reg),
        _ => Ok(false),
    }
}

/// The opmodes of the general instruction the MC68881/MC68882 define (PRM §5, the opmode table); the MC68040 adds
/// its single- and double-rounding forms (OPMODE_040). Any other is an undefined command word (MC68881/MC68882UM
/// §4.7.1.7). fpu.ts 1.1.5 OPMODE_881, OPMODE_040.
const OPMODE_881: [u32; 45] = [
    0x00, 0x01, 0x02, 0x03, 0x04, 0x06, 0x08, 0x09, 0x0a, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x12, 0x14, 0x15, 0x16, 0x18,
    0x19, 0x1a, 0x1c, 0x1d, 0x1e, 0x1f, 0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x30, 0x31, 0x32, 0x33, 0x34,
    0x35, 0x36, 0x37, 0x38, 0x3a,
];
const OPMODE_040: [u32; 16] = [0x40, 0x41, 0x44, 0x45, 0x58, 0x5a, 0x5c, 0x5e, 0x60, 0x62, 0x63, 0x64, 0x66, 0x67, 0x68, 0x6c];
/// The formats a data register can hold: L, S, W, B (PRM §5: Dn only for these).
const fn dn_format(spec: u32) -> bool {
    matches!(spec, 0 | 1 | 4 | 6)
}

/// Whether an FPU instruction's effective address (and, for the general instruction, its opmode) is one the
/// instruction allows (PRM §5); fpu.ts 1.1.5 `fpuEaOk`. One that fails is no valid instruction: on a 68020/68030 the
/// MPU aborts the FPCP and takes the F-line emulator exception, vector 11, pre-instruction (MC68881/MC68882UM §6.2.2,
/// an invalid addressing mode; §4.7.1.7, undefined command words); the MC68040 its F-line illegal exception, vector
/// 11, format $0 (MC68040UM §9). Either way it never reaches the EA decoder or the operation's dispatch (the
/// TypeScript model threw "eaAddr: mode 0 reg 0" for FSAVE D0, an undefined opmode a panic here). `e` is the command word (type 0 only).
pub fn fpu_ea_ok(f: &M68kFpu, op: u32, e: u32) -> bool {
    let ty = (op >> 6) & 7;
    let mode = (op >> 3) & 7;
    if ty == 4 {
        return ea_ok(op, ea::CTL_ALT) || mode == 4; // FSAVE: control alterable or -(An)
    }
    if ty == 5 {
        return ea_ok(op, ea::CTL) || mode == 3; // FRESTORE: control or (An)+
    }
    if ty == 1 {
        // cpScc / cpDBcc / cpTRAPcc (PRM §5 FScc, FDBcc, FTRAPcc): mode 1 is FDBcc, mode 7 registers 2-4
        // FTRAPcc with a word, a long or no operand, every other mode FScc's data alterable <ea>; mode 7
        // registers 5-7 are no addressing mode at all (the TS's eaAddr threw on them, and
        // this port panicked in eaAddr, a trap of the whole web module)
        return !(mode == 7 && (op & 7) >= 5);
    }
    if ty != 0 {
        return true;
    }
    let opclass = e >> 13;
    match opclass {
        0 | 2 => {
            let rm = opclass == 2;
            let spec = (e >> 10) & 7;
            let opmode = e & 0x7f;
            if rm && spec == 7 {
                return true; // FMOVECR
            }
            if !OPMODE_881.contains(&opmode) && !(f.is040() && OPMODE_040.contains(&opmode)) {
                return false;
            }
            if !rm {
                return true;
            }
            ea_ok(op, ea::DATA) && (mode != 0 || dn_format(spec))
        }
        3 => ea_ok(op, ea::DATA_ALT) && (mode != 0 || dn_format((e >> 10) & 7)), // FMOVE FPn,<ea>
        4 | 5 => {
            // FMOVE(M) of the control registers: Dn for one register, An for FPIAR alone (PRM §5 FMOVEM)
            let regs = (e >> 10) & 7;
            let one = regs == 1 || regs == 2 || regs == 4;
            if !ea_ok(op, if opclass == 4 { ea::ALL } else { ea::ALT }) {
                return false;
            }
            match mode {
                0 => one,
                1 => regs == 1,
                _ => true,
            }
        }
        6 => ea_ok(op, ea::CTL) || mode == 3, // FMOVEM <ea>,FPn list: control or (An)+
        7 => ea_ok(op, ea::CTL_ALT) || mode == 4, // FMOVEM FPn list,<ea>: control alterable or -(An)
        _ => true,
    }
}

// ---- the 68040's FPSP interface: state frames (fpu.ts 1201-1391) ---------------------------------

const T_ETEMP: usize = 12;
const T_FPTEMP: usize = 24;
const T_TBYTE: usize = 27;
const T_EBYTE: usize = 28;
const T_DTAG: usize = 32;
const T_CMD1B: usize = 36;
const T_STAG: usize = 40;
const T_NMNEXC: usize = 44;
const T_FPSRSH: usize = 64;
const T_FPIARCU: usize = 60;
const T_CUSAVEPC: usize = 92;
const E_E1: u8 = 0x04;
pub(crate) const E_E3: u8 = 0x02;
pub(crate) const T_XFLAG: u8 = 0x80;
const T_UFLAG: u8 = 0x20;
const T_TFLAG: u8 = 0x10;
pub const FRAME_UNIMP: usize = 0x30;
pub const FRAME_BUSY: usize = 0x60;
/// The unsupported-data-type vector.
const VEC_UNSUPP: u32 = 55;

// The frame images are the TS's Uint8Arrays: a write past the end is dropped and a read past it
// gives `undefined`, 0 in every expression that uses it (a restored frame's size is the guest's).
fn put16(b: &mut [u8], o: usize, val: u32) {
    if let Some(x) = b.get_mut(o) {
        *x = (val >> 8) as u8;
    }
    if let Some(x) = b.get_mut(o + 1) {
        *x = val as u8;
    }
}
fn put32(b: &mut [u8], o: usize, val: u32) {
    put16(b, o, val >> 16);
    put16(b, o + 2, val & 0xffff);
}
fn get16(b: &[u8], o: usize) -> u32 {
    ((b.get(o).copied().unwrap_or(0) as u32) << 8) | b.get(o + 1).copied().unwrap_or(0) as u32
}
fn get32(b: &[u8], o: usize) -> u32 {
    (get16(b, o) << 16) | get16(b, o + 2)
}
fn put_x(b: &mut [u8], o: usize, x: &X) {
    put32(b, o, (x.s << 31) | (((x.e & 0x7fff) as u32) << 16));
    put32(b, o + 4, (x.m >> 32) as u32);
    put32(b, o + 8, x.m as u32);
}
/// An operand in the frame's frame form back to a value (fpu.ts `getInternalX`).
fn get_internal_x(b: &[u8], o: usize, tb: u32) -> X {
    let w = get32(b, o);
    let s = w >> 31;
    let ete = (w >> 16) & 0x7fff;
    let m = ((get32(b, o + 4) as u64) << 32) | get32(b, o + 8) as u64;
    match tb >> 5 {
        TAG_ZERO => return zero(s),
        TAG_INF => return inf(s),
        TAG_NAN => return X { s, e: 0x7fff, m },
        _ => {}
    }
    let val = (((tb >> 4) & 1) << 15) | ete;
    // (((v ^ 0x4000) << 16) >> 16) + 0x4000: the 16-bit value sign-extended, then rebiased
    let e = ((val ^ 0x4000) as u16 as i16) as i32 + 0x4000;
    X { s, e, m }
}

/// A state frame image (fpu.ts `stateFrame`).
#[allow(clippy::too_many_arguments)]
fn state_frame(size: usize, cmd: u32, src: Option<&X>, stag: u32, dst: Option<&X>, dtag: u32, e_byte: u8, t_byte: u8) -> Vec<u8> {
    let mut b = alloc::vec![0u8; 4 + size];
    let top = 4 + size;
    b[0] = 0x41;
    b[1] = size as u8;
    put16(&mut b, top - T_CMD1B, cmd);
    b[top - T_STAG] = tag_byte(stag, src) as u8;
    b[top - T_DTAG] = tag_byte(dtag, dst) as u8;
    b[top - T_EBYTE] = e_byte;
    b[top - T_TBYTE] = t_byte;
    if let Some(d) = dst {
        put_x(&mut b, top - T_FPTEMP, d);
    }
    if let Some(s) = src {
        put_x(&mut b, top - T_ETEMP, s);
    }
    b
}

/// A memory source operand as the 68040's conversion unit sees it (fpu.ts `memSource`).
pub(crate) fn mem_source(f: &M68kFpu, fmt: u32, w: &[u32]) -> (X, u32) {
    if fmt == 1 && ((w[0] >> 23) & 0xff) == 0 && (w[0] & 0x7f_ffff) != 0 {
        return (X { s: w[0] >> 31, e: 0x3f81, m: ((w[0] & 0x7f_ffff) as u64) << 40 }, TAG_SDDEN);
    }
    if fmt == 5 && ((w[0] >> 20) & 0x7ff) == 0 && ((w[0] & 0xfffff) | w[1]) != 0 {
        return (X { s: w[0] >> 31, e: 0x3c01, m: ((((w[0] & 0xfffff) as u64) << 32) | w[1] as u64) << 11 }, TAG_SDDEN);
    }
    let x = f.from_format(fmt, w);
    let t = tag_x(&x);
    (x, t)
}

/// Dyadic in the FPSP's sense: command bit 5 set and bit 4 clear, or FCMP.
pub(crate) fn is_dyadic(opmode: u32) -> bool {
    (opmode & 0x20) != 0 && ((opmode & 0x10) == 0 || opmode == 0x38)
}

/// Vector 11, format $2; the unimplemented-instruction state (fpu.ts `unimp040`).
pub(crate) fn unimp040<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, e: u32, src: Option<&X>, stag: u32, packed: Option<&[u32]>) -> R<bool> {
    f.fpiar = c.instr_pc;
    f.idle = true;
    let dst = f.fp[((e >> 7) & 7) as usize];
    let mut b = state_frame(
        FRAME_UNIMP,
        e,
        if packed.is_some() { None } else { src },
        if packed.is_some() { 0 } else { stag },
        Some(&dst),
        tag_x(&dst),
        if packed.is_some() { E_E1 } else { 0 },
        T_UFLAG,
    );
    if let Some(p) = packed {
        let top = 4 + FRAME_UNIMP;
        put32(&mut b, top - T_FPTEMP + 8, p[0]);
        put32(&mut b, top - T_ETEMP + 4, p[1]);
        put32(&mut b, top - T_ETEMP + 8, p[2]);
    }
    f.frame = Some(b);
    f.pend_vec = 0;
    let pc = c.pc.wrapping_sub(2);
    let ea = c.fr().fp_ea;
    c.exception_format2(v::LINE_F, pc, ea)?;
    Ok(true)
}

/// The busy state of an unsupported data type (fpu.ts `busy040`).
#[allow(clippy::too_many_arguments)]
fn busy040<B: Bus>(f: &M68kFpu, c: &M68k<B>, e: u32, src: Option<&X>, stag: u32, dst: Option<&X>, dtag: u32, out: bool) -> Vec<u8> {
    let cmd = if (e & 0x7f) == 0x04 { (e & !0x7f) | 0x05 } else { e };
    let mut b = state_frame(FRAME_BUSY, cmd, src, stag, dst, dtag, E_E1, if out { T_TFLAG } else { 0 });
    let top = 4 + FRAME_BUSY;
    b[top - T_NMNEXC] = 0x02;
    put32(&mut b, top - T_FPSRSH, f.fpsr);
    put32(&mut b, top - T_FPIARCU, c.instr_pc);
    b
}

/// Vector 55 before an opclass 0/2 instruction (fpu.ts `unsupp040`).
pub(crate) fn unsupp040<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, e: u32, src: Option<&X>, stag: u32, packed: Option<&[u32]>) -> R<bool> {
    f.fpiar = c.instr_pc;
    f.idle = true;
    let dst = f.fp[((e >> 7) & 7) as usize];
    let mut b = busy040(f, c, e, if packed.is_some() { None } else { src }, if packed.is_some() { 0 } else { stag }, Some(&dst), tag_x(&dst), false);
    if let Some(p) = packed {
        let top = 4 + FRAME_BUSY;
        put32(&mut b, top - T_FPTEMP + 8, p[0]);
        put32(&mut b, top - T_ETEMP + 4, p[1]);
        put32(&mut b, top - T_ETEMP + 8, p[2]);
    }
    f.frame = Some(b);
    f.pend_vec = 0;
    let pc = c.pc.wrapping_sub(2);
    c.exception(VEC_UNSUPP, pc, 4)?;
    Ok(true)
}

/// Vector 55 after an FMOVE out (fpu.ts `unsuppOut040`).
#[allow(clippy::too_many_arguments)]
pub(crate) fn unsupp_out040<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, e: u32, mode: u32, reg: u32, fmt: u32, src: usize) -> R<bool> {
    f.fpiar = c.instr_pc;
    f.idle = true;
    let x = f.fp[src];
    let mut ea = 0;
    if mode != 0 {
        let bytes = FMT_BYTES[fmt as usize];
        let sz = match bytes {
            1 => 0,
            2 => 1,
            _ => 2,
        };
        ea = c.ea_addr(mode, reg, sz, 2)?;
        if bytes > 4 && (mode == 3 || mode == 4) {
            if mode == 3 {
                c.r[8 + reg as usize] = ea.wrapping_add(bytes);
            } else {
                ea = ea.wrapping_add(4).wrapping_sub(bytes);
                c.r[8 + reg as usize] = ea;
            }
        }
    }
    let b = busy040(f, c, e, Some(&x), tag_x(&x), None, 0, true);
    f.frame = Some(b);
    f.pend_vec = 0;
    let pc = c.pc.wrapping_sub(2);
    c.exception_format3(VEC_UNSUPP, pc, ea)?;
    Ok(true)
}

/// The exception a restored E1/E3 state reports (fpu.ts `restoredVector`).
pub(crate) fn restored_vector(f: &M68kFpu, b: &[u8]) -> u32 {
    let top = b.len();
    let status = if b[1] as usize == FRAME_BUSY { get32(b, top - T_FPSRSH) } else { f.fpsr };
    let e = status & 0xff00;
    let mut en = e & f.fpcr & 0xff00;
    if en == 0 && (e & exc::OVFL) != 0 && (f.fpcr & exc::INEX2) != 0 {
        en = exc::INEX2;
    }
    if en & exc::BSUN != 0 {
        return 48;
    }
    if en & exc::SNAN != 0 {
        return 54;
    }
    if en & exc::OPERR != 0 {
        return 52;
    }
    if en & exc::OVFL != 0 {
        return 53;
    }
    if en & exc::UNFL != 0 {
        return 51;
    }
    if en & exc::DZ != 0 {
        return 50;
    }
    if en != 0 {
        return 49;
    }
    if b[1] as usize == FRAME_BUSY && (b[top - T_NMNEXC] & 0x02) != 0 {
        return VEC_UNSUPP;
    }
    0
}

/// FRESTORE of a continuation frame: the FPU completes CMDREG1B's instruction (fpu.ts `complete040`).
pub(crate) fn complete040(f: &mut M68kFpu, b: &[u8]) {
    let top = b.len();
    let cmd = get16(b, top - T_CMD1B);
    let opmode = if (cmd & 0x7f) == 0x05 { 0x04 } else { cmd & 0x7f };
    let n = ((cmd >> 7) & 7) as usize;
    let src = get_internal_x(b, top - T_ETEMP, b[top - T_STAG] as u32);
    let keep = f.fp[n];
    if is_dyadic(opmode) {
        f.fp[n] = get_internal_x(b, top - T_FPTEMP, b[top - T_DTAG] as u32);
    }
    f.begin();
    arith(f, opmode, n, &src);
    if opmode == 0x38 || opmode == 0x3a {
        f.fp[n] = keep;
    }
    if b[top - T_TBYTE] & T_XFLAG != 0 {
        f.add_exc(get32(b, top - T_FPSRSH) & 0xff00);
    }
    let vec = f.end();
    if vec != 0 {
        let mut p = b.to_vec();
        p[top - T_EBYTE] |= E_E1;
        p[top - T_CUSAVEPC] = 0;
        let fpsr = f.fpsr;
        put32(&mut p, top - T_FPSRSH, fpsr);
        f.frame = Some(p);
        f.pend_vec = vec;
    }
}

/// The arithmetic opmodes: 0x00-0x3f the 68881 set, 0x40-0x6f the 68040's FSxxx/FDxxx forms.
pub(crate) fn arith(f: &mut M68kFpu, opmode: u32, dst: usize, src: &X) {
    let mut pr = None;
    let mut base = opmode;
    if opmode >= 0x40 {
        pr = Some(if opmode & 4 != 0 { PREC_D } else { PREC_S });
        base = opmode & !0x44;
    }
    if base == 0x3a {
        if is_snan(src) {
            f.add_exc(exc::SNAN);
        }
        f.set_cc(src);
        return;
    }
    if (0x20..=0x28).contains(&base) || base == 0x38 {
        f.dyadic(base, dst, src, pr);
        return;
    }
    f.monadic(base, dst, src, pr);
}

fn set_ctl(f: &mut M68kFpu, b: u32, val: u32) {
    if b == 4 {
        f.fpcr = val & 0xfff0;
    } else if b == 2 {
        f.fpsr = val & 0x0fff_fff8;
    } else {
        f.fpiar = val;
    }
}

fn general<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, op: u32, mode: u32, reg: u32) -> R<bool> {
    let e = c.ext()?;
    let opclass = e >> 13;
    c.f().fp_ea = 0;
    if !fpu_ea_ok(f, op, e) {
        trap_here(c, v::LINE_F)?;
        return Ok(true);
    }
    match opclass {
        0 | 2 => {
            let rm = opclass == 2;
            let src_spec = (e >> 10) & 7;
            let dst = ((e >> 7) & 7) as usize;
            let opmode = e & 0x7f;
            if rm && src_spec == 7 {
                // FMOVECR #ccc,FPn
                if f.mode == FpuMode::M040 {
                    if (op & 0x3f) != 0 {
                        trap_here(c, v::LINE_F)?;
                        return Ok(true);
                    }
                    f.begin();
                    return unimp040(f, c, e, None, 0, None);
                }
                f.begin();
                f.fpiar = c.instr_pc;
                match constant(opmode) {
                    None => {
                        f.fp[dst] = X { s: 0, e: 0, m: 0 };
                        let x = f.fp[dst];
                        f.set_cc(&x);
                    }
                    Some((m, q)) => {
                        let p = f.prec_of(None);
                        let x = f.round_fpcr(0, &m, q, &p, false);
                        f.fp[dst] = x;
                        f.set_cc(&x);
                    }
                }
                finish(f, c)?;
                return Ok(true);
            }
            if f.mode == FpuMode::M040 {
                f.begin();
                let mut src: Option<X> = None;
                let mut stag = 0;
                let mut packed: Option<Vec<u32>> = None;
                if rm {
                    let w = read_mem(c, mode, reg, src_spec)?;
                    if src_spec == 3 {
                        packed = Some(w);
                    } else {
                        let (x, t) = mem_source(f, src_spec, &w);
                        src = Some(x);
                        stag = t;
                    }
                } else {
                    let x = f.fp[src_spec as usize];
                    stag = tag_x(&x);
                    src = Some(x);
                }
                if !hw040(opmode) {
                    return unimp040(f, c, e, src.as_ref(), stag, packed.as_deref());
                }
                let dst_den = { let d = f.fp[dst]; tag_x(&d) == TAG_XDEN };
                if packed.is_some() || stag >= TAG_XDEN || (is_dyadic(opmode) && dst_den) {
                    return unsupp040(f, c, e, src.as_ref(), stag, packed.as_deref());
                }
                f.fpiar = c.instr_pc;
                arith(f, opmode, dst, src.as_ref().expect("a source"));
                finish(f, c)?;
                return Ok(true);
            }
            f.begin();
            f.fpiar = c.instr_pc;
            let src = if rm {
                if src_spec == 3 {
                    let w = read_mem(c, mode, reg, 3)?;
                    f.from_packed(&w)
                } else {
                    let w = read_mem(c, mode, reg, src_spec)?;
                    f.from_format(src_spec, &w)
                }
            } else {
                f.fp[src_spec as usize]
            };
            arith(f, opmode, dst, &src);
            finish(f, c)?;
            Ok(true)
        }
        3 => {
            // FMOVE FPn,<ea>
            let fmt = (e >> 10) & 7;
            let src = ((e >> 7) & 7) as usize;
            if f.mode == FpuMode::M040 && (fmt == 3 || fmt == 7 || tag_x(&f.fp[src]) == TAG_XDEN) {
                f.begin();
                return unsupp_out040(f, c, e, mode, reg, fmt, src);
            }
            f.begin();
            f.fpiar = c.instr_pc;
            let kf = if fmt == 3 {
                e & 0x7f
            } else if fmt == 7 {
                c.r[((e >> 4) & 7) as usize] & 0x7f
            } else {
                0
            };
            let x = f.fp[src];
            let words: Vec<u32> = if fmt == 3 || fmt == 7 {
                // (kf << 25) >> 25: the 7-bit field sign-extended
                f.to_packed(&x, (((kf << 25) as i32) >> 25) as i64).to_vec()
            } else {
                f.to_format(fmt, &x)
            };
            if fmt == 2 && f.is040() && x.e == 0 && x.m != 0 {
                f.add_exc(exc::UNFL);
            }
            write_operand(c, mode, reg, fmt, &words)?;
            finish(f, c)?;
            Ok(true)
        }
        4 | 5 => {
            // FMOVE(M) to/from FPCR, FPSR, FPIAR (bits 12, 11, 10).
            let list = (e >> 10) & 7;
            let to_mem = opclass == 5;
            let regs: Vec<u32> = [4u32, 2, 1].into_iter().filter(|b| list & b != 0).collect();
            if regs.is_empty() || (mode <= 1 && regs.len() > 1) {
                trap_here(c, v::LINE_F)?;
                return Ok(true);
            }
            if mode == 0 || mode == 1 {
                let rn = (if mode == 1 { 8 } else { 0 }) + reg as usize;
                let b = regs[0];
                if to_mem {
                    c.r[rn] = match b {
                        4 => f.fpcr,
                        2 => f.fpsr,
                        _ => f.fpiar,
                    };
                } else {
                    set_ctl(f, b, c.r[rn]);
                }
                c.prefetch()?;
                return Ok(true);
            }
            if mode == 7 && reg == 4 && !to_mem {
                for &b in &regs {
                    let val = c.ext32()?;
                    set_ctl(f, b, val);
                }
                c.prefetch()?;
                return Ok(true);
            }
            let an = 8 + reg as usize;
            if mode == 3 || mode == 4 {
                c.keep_reg(an);
            }
            let mut a;
            if mode == 4 {
                a = c.r[an].wrapping_sub(4 * regs.len() as u32);
                c.r[an] = a;
            } else if mode == 3 {
                a = c.r[an];
                c.r[an] = a.wrapping_add(4 * regs.len() as u32);
            } else {
                a = c.ea_addr(mode, reg, 2, 2)?;
            }
            for &b in &regs {
                if to_mem {
                    let val = match b {
                        4 => f.fpcr,
                        2 => f.fpsr,
                        _ => f.fpiar,
                    };
                    c.write32(a, val)?;
                } else {
                    let val = c.read32(a)?;
                    set_ctl(f, b, val);
                }
                a = a.wrapping_add(4);
            }
            c.prefetch()?;
            Ok(true)
        }
        6 | 7 => {
            // FMOVEM data registers (12 bytes each).
            let to_mem = opclass == 7;
            let mm = (e >> 11) & 3;
            let list = if mm & 1 != 0 { c.r[((e >> 4) & 7) as usize] & 0xff } else { e & 0xff };
            let predec = mode == 4;
            f.idle = true;
            let mut regs: Vec<usize> = Vec::new();
            for i in 0..8 {
                if list & (0x80 >> i) != 0 {
                    regs.push(if predec { 7 - i } else { i } as usize);
                }
            }
            let an = 8 + reg as usize;
            if predec {
                let mut a = c.r[an];
                for &r in &regs {
                    a = a.wrapping_sub(12);
                    let x = f.fp[r];
                    let w = f.to_format(2, &x);
                    write_words(c, a, 12, &w)?;
                }
                c.r[an] = a;
            } else {
                let mut a = if mode == 3 { c.r[an] } else { c.ea_addr(mode, reg, 2, 2)? };
                for &r in &regs {
                    if to_mem {
                        let x = f.fp[r];
                        let w = f.to_format(2, &x);
                        write_words(c, a, 12, &w)?;
                    } else {
                        let w0 = c.read32(a)?;
                        let w1 = c.read32(a.wrapping_add(4))?;
                        let w2 = c.read32(a.wrapping_add(8))?;
                        f.fp[r] = f.from_format(2, &[w0, w1, w2]);
                    }
                    a = a.wrapping_add(12);
                }
                if mode == 3 {
                    c.r[an] = a;
                }
            }
            c.prefetch()?;
            Ok(true)
        }
        _ => {
            trap_here(c, v::LINE_F)?;
            Ok(true)
        }
    }
}

// The instruction classes and the 68040's FPSP interface: fpu.ts lines 1201-1663 (N4, to port).
fn conditional<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, _op: u32, mode: u32, reg: u32) -> R<bool> {
    let pred = c.ext()? & 0x3f;
    f.begin();
    let t = f.test(pred);
    if mode == 1 {
        // FDBcc
        if t {
            c.ext()?;
            finish_cond(f, c)?;
            return Ok(true);
        }
        let cnt = c.r[reg as usize].wrapping_sub(1) & 0xffff;
        c.set_d(reg as usize, cnt, 1);
        if cnt != 0xffff {
            let base = c.pc.wrapping_sub(2);
            let vec = f.end();
            if vec != 0 {
                let ipc = c.instr_pc;
                c.exception(vec, ipc, 4)?;
                return Ok(true);
            }
            let d = crate::cpu::sext16(c.take_irc()?);
            c.jump(base.wrapping_add(d))?;
            return Ok(true);
        }
        c.ext()?;
        finish_cond(f, c)?;
        return Ok(true);
    }
    if mode == 7 && (2..=4).contains(&reg) {
        // FTRAPcc
        if reg == 2 {
            c.ext()?;
        } else if reg == 3 {
            c.ext32()?;
        }
        let vec = f.end();
        if vec != 0 {
            let ipc = c.instr_pc;
            c.exception(vec, ipc, 4)?;
            return Ok(true);
        }
        if t {
            let pc = c.pc.wrapping_sub(2);
            c.exception(v::TRAPV, pc, 4)?;
            return Ok(true);
        }
        c.prefetch()?;
        return Ok(true);
    }
    // FScc
    let vec = f.end();
    if vec != 0 {
        let ipc = c.instr_pc;
        c.exception(vec, ipc, 4)?;
        return Ok(true);
    }
    c.write_ea(mode, reg, 0, if t { 0xff } else { 0 })?;
    c.prefetch()?;
    Ok(true)
}
fn finish_cond<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>) -> R<()> {
    let vec = f.end();
    if vec != 0 {
        let ipc = c.instr_pc;
        return c.exception(vec, ipc, 4);
    }
    c.prefetch()
}

fn branch<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, op: u32) -> R<bool> {
    let pred = op & 0x3f;
    let long = (op & 0x40) != 0;
    let base = c.pc.wrapping_sub(2);
    f.begin();
    let t = f.test(pred);
    let vec = f.end();
    if vec != 0 {
        let ipc = c.instr_pc;
        c.exception(vec, ipc, 4)?;
        return Ok(true);
    }
    if !t {
        c.ext()?;
        if long {
            c.ext()?;
        }
        c.prefetch()?;
        return Ok(true);
    }
    let disp = if long {
        let hi = c.ext()?;
        (hi << 16) | c.take_irc()?
    } else {
        crate::cpu::sext16(c.take_irc()?)
    };
    c.jump(base.wrapping_add(disp))?;
    Ok(true)
}

/// FSAVE: a null, idle, unimplemented-instruction or busy frame.
fn fsave<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, mode: u32, reg: u32) -> R<bool> {
    if !privileged(c)? {
        return Ok(true);
    }
    let (word, size) = if let Some(fr) = f.frame.as_ref() {
        (get32(fr, 0), fr[1] as u32)
    } else if !f.idle {
        (0, 0)
    } else if f.is040() {
        (0x4100_0000, 0)
    } else if f.mode == FpuMode::M68881 {
        (0x1f18_0000, 0x18)
    } else {
        (0x1f38_0000, 0x38)
    };
    let total = 4 + size;
    let a;
    if mode == 4 {
        let an = 8 + reg as usize;
        c.keep_reg(an);
        a = c.r[an].wrapping_sub(total);
        c.r[an] = a;
    } else {
        a = c.ea_addr(mode, reg, 2, 2)?;
    }
    c.write32(a, word)?;
    let mut o = 4;
    while o < total {
        let val = f.frame.as_ref().map_or(0, |fr| get32(fr, o as usize));
        c.write32(a.wrapping_add(o), val)?;
        o += 4;
    }
    f.frame = None;
    f.pend_vec = 0;
    c.prefetch()?;
    Ok(true)
}

/// FRESTORE (see fpu.ts `frestore`).
fn frestore<B: Bus>(f: &mut M68kFpu, c: &mut M68k<B>, mode: u32, reg: u32) -> R<bool> {
    if !privileged(c)? {
        return Ok(true);
    }
    let an = 8 + reg as usize;
    let a = if mode == 3 { c.r[an] } else { c.ea_addr(mode, reg, 2, 2)? };
    let word = c.read32(a)?;
    let size = ((word >> 16) & 0xff) as usize;
    let total = if (word >> 24) == 0 { 4 } else { 4 + size };
    let mut img: Option<Vec<u8>> = None;
    if f.is040() && (word >> 24) != 0 && size != 0 {
        let mut b = alloc::vec![0u8; total];
        let mut o = 0;
        while o < total {
            let val = c.read32(a.wrapping_add(o as u32))?;
            put32(&mut b, o, val);
            o += 4;
        }
        img = Some(b);
    }
    if mode == 3 {
        c.keep_reg(an);
        c.r[an] = a.wrapping_add(total as u32);
    }
    if (word >> 24) == 0 {
        f.reset();
    } else {
        f.idle = true;
        f.frame = None;
        f.pend_vec = 0;
        if let Some(img) = img {
            if f.mode == FpuMode::M040 {
                let top = img.len();
                if size != FRAME_BUSY {
                    f.frame = Some(img);
                } else if img[top - T_EBYTE] & (E_E1 | E_E3) != 0 {
                    let vv = restored_vector(f, &img);
                    if vv != 0 {
                        f.frame = Some(img);
                        f.pend_vec = vv;
                    }
                } else if img[top - T_CUSAVEPC] == 0xfe {
                    complete040(f, &img);
                }
            }
        }
    }
    c.prefetch()?;
    Ok(true)
}

impl<B: Bus> M68k<B> {
    /// fpu.ts `attachFpu`: an FPU on a 68020/030 (coprocessor) or a 68040 (on chip).
    pub fn attach_fpu(&mut self, mode: crate::fpu::FpuMode) {
        self.f().fpu = Some(alloc::boxed::Box::new(M68kFpu::new(mode)));
    }
    pub fn fpu(&self) -> Option<&M68kFpu> {
        self.fr().fpu.as_deref()
    }
    pub fn fpu_mut(&mut self) -> Option<&mut M68kFpu> {
        self.f().fpu.as_deref_mut()
    }
}
