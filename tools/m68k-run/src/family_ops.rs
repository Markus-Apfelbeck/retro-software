//! The 68010/68020 additions to the decode table: a 1:1 port of the project's TypeScript model `m68k/src/family-ops.ts`
//! (chip.m68k 1.1.2). Installed over the 68000 table for the 68020 and later: 32-bit branches,
//! MOVEC, MOVES, RTD, RTE with frame formats, MOVE from CCR, LINK.L, EXTB.L, CHK.L, CHK2/CMP2,
//! CAS/CAS2, MULx.L/DIVx.L, the bit fields, PACK/UNPK, TRAPcc, TAS as a locked cycle, and the
//! line-F dispatch to the coprocessors.
//!
//! The TS wraps some table entries in closures (MOVEM to registers and RTR keep the whole
//! context; the 68040's MOVEM never holds a write). Rust handlers are plain function pointers, so
//! each wrapped handler is a named function here; which 68000 handler a slot holds is decided by
//! the same predicates `ops.rs` `build_table` decodes with.

use crate::cpu::{sext16, sext8, vec as v, Bus, CpuModel, M68k, R};
use crate::ops::{
    cond, ea, ea_ok, ext, line_f, logic_flags, movem_to_mem, movem_to_reg, privileged, rtr, sext, slot, sub, trap_here,
    trap_next, tst, Handler,
};

const MASK: [u32; 3] = [0xff, 0xffff, 0xffff_ffff];
#[inline(always)]
pub(crate) fn mode_of(op: u32) -> u32 {
    (op >> 3) & 7
}
#[inline(always)]
pub(crate) fn reg_of(op: u32) -> u32 {
    op & 7
}
#[inline(always)]
pub(crate) fn reg9(op: u32) -> u32 {
    (op >> 9) & 7
}

// ---- program flow ---------------------------------------------------------------------------

/// Bcc/BRA/BSR with 8-, 16- or 32-bit displacements.
fn bcc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let cc = (op >> 8) & 15;
    let base = c.pc.wrapping_sub(2);
    let mut disp = sext8(op);
    let words = if disp == 0 {
        1
    } else if disp == 0xffff_ffff {
        2
    } else {
        0
    };
    if cc != 1 && !cond(c, cc) {
        c.tick(4);
        for _ in 0..words {
            c.ext()?;
        }
        return c.prefetch();
    }
    if words == 1 {
        disp = sext16(c.take_irc()?);
    } else if words == 2 {
        let hi = c.ext()?;
        disp = (hi << 16) | c.take_irc()?;
    }
    let next = if words == 0 { c.pc.wrapping_sub(2) } else { c.pc };
    c.tick(2);
    if cc == 1 {
        c.push32(next)?;
    }
    c.jump(base.wrapping_add(disp))
}

fn dbcc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op) as usize;
    if cond(c, (op >> 8) & 15) {
        c.tick(4);
        c.ext()?;
        return c.prefetch();
    }
    let cnt = c.r[reg].wrapping_sub(1) & 0xffff;
    c.set_d(reg, cnt, 1);
    c.tick(2);
    if cnt != 0xffff {
        let base = c.pc.wrapping_sub(2);
        let d = sext16(c.take_irc()?);
        return c.jump(base.wrapping_add(d));
    }
    c.tick(4);
    c.ext()?;
    c.prefetch()
}

fn jmp<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    c.tick(2);
    let t = c.ea_addr(mode_of(op), reg_of(op), 2, 2)?;
    c.jump(t)
}
fn jsr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let target = c.ea_addr(mode_of(op), reg_of(op), 2, 2)?;
    c.tick(2);
    let ret = c.pc.wrapping_sub(2);
    c.push32(ret)?;
    c.jump(target)
}

fn stop<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let v = c.take_irc()?;
    c.set_sr(v);
    c.tick(4);
    c.stopped = true;
    Ok(())
}

fn rtd<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    let d = sext16(c.take_irc()?);
    let pc = c.pop32()?;
    c.r[15] = c.r[15].wrapping_add(d);
    c.jump(pc)
}

fn rte<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    c.keep_context();
    c.rte_family()
}

fn trapcc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let kind = op & 7; // 2: word operand, 3: long operand, 4: none
    if kind == 2 {
        c.ext()?;
    } else if kind == 3 {
        c.ext()?;
        c.ext()?;
    }
    if cond(c, (op >> 8) & 15) {
        return trap_next(c, v::TRAPV, 6);
    }
    c.tick(2);
    c.prefetch()
}

// ---- MOVE (68020+) ----------------------------------------------------------------------------

pub(crate) const MOVE_SIZE: [u32; 4] = [0, 0, 2, 1];
fn move_op<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = MOVE_SIZE[((op >> 12) & 3) as usize];
    let val = c.read_ea(mode_of(op), reg_of(op), sz)?;
    let dm = (op >> 6) & 7;
    let dr = reg9(op);
    if dm == 0 {
        logic_flags(c, val, sz);
        c.prefetch()?;
        c.set_d(dr as usize, val, sz);
        return Ok(());
    }
    // The destination address first: the CCR may only change after an instruction's last read.
    let a = c.ea_addr(dm, dr, sz, 0)?;
    logic_flags(c, val, sz);
    c.write_sized(a, val, sz)?;
    c.prefetch()
}

// ---- writes without the 68000's dummy read ---------------------------------------------------

fn clr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = (op >> 6) & 3;
    let mode = mode_of(op);
    let reg = reg_of(op);
    if mode == 0 {
        c.n = 0;
        c.z = 1;
        c.v = 0;
        c.c = 0;
        c.prefetch()?;
        c.set_d(reg as usize, 0, sz);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, sz, 2)?;
    c.n = 0;
    c.z = 1;
    c.v = 0;
    c.c = 0;
    c.write_sized(a, 0, sz)?;
    c.prefetch()
}
fn scc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = mode_of(op);
    let reg = reg_of(op);
    let t = cond(c, (op >> 8) & 15);
    if mode == 0 {
        c.prefetch()?;
        c.set_d(reg as usize, if t { 0xff } else { 0 }, 0);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 0, 2)?;
    c.write8(a, if t { 0xff } else { 0 })?;
    c.prefetch()
}
fn move_from_sr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let mode = mode_of(op);
    let reg = reg_of(op);
    let val = c.sr();
    if mode == 0 {
        c.prefetch()?;
        c.set_d(reg as usize, val, 1);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 1, 2)?;
    c.write16(a, val)?;
    c.prefetch()
}

// ---- system -------------------------------------------------------------------------------------

fn move_from_ccr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = mode_of(op);
    let reg = reg_of(op);
    if mode == 0 {
        c.prefetch()?;
        let ccr = c.ccr();
        c.set_d(reg as usize, ccr, 1);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 1, 2)?;
    let ccr = c.ccr();
    c.write16(a, ccr)?;
    c.prefetch()
}

/// Control register numbers per model (family-ops.ts `controlRegs`).
fn control_reg(model: CpuModel, code: u32) -> bool {
    match code {
        0x000 | 0x001 | 0x800 | 0x801 | 0x002 | 0x803 | 0x804 => true,
        0x802 => model <= CpuModel::M68030,
        0x003 | 0x004 | 0x005 | 0x006 | 0x007 | 0x805 | 0x806 | 0x807 => model >= CpuModel::M68040,
        _ => false,
    }
}

/// CACR implemented bits.
fn cacr_mask(model: CpuModel) -> u32 {
    match model {
        CpuModel::M68020 => 0x0003,
        CpuModel::M68030 => 0x3313,
        _ => 0x8000_8000,
    }
}

/// family-ops.ts `mmuRegs`, as mmu040.ts sets them: the 68040 MMU's registers, 0 and nothing
/// without one (also the TS hooks' answer before mmu040.ts is loaded).
fn mmu_reg_get<B: Bus>(c: &mut M68k<B>, code: u32) -> u32 {
    c.mmu_reg_get(code)
}
fn mmu_reg_set<B: Bus>(c: &mut M68k<B>, code: u32, v: u32) {
    c.mmu_reg_set(code, v)
}

fn movec<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let e = c.ext()?;
    let code = e & 0xfff;
    if !control_reg(c.model, code) {
        return trap_here(c, v::ILLEGAL);
    }
    let rn = ((e >> 12) & 15) as usize;
    let cmask = cacr_mask(c.model);
    if op & 1 != 0 {
        let val = c.r[rn];
        match code {
            0x000 => c.f().sfc = val & 7,
            0x001 => c.f().dfc = val & 7,
            0x002 => {
                let fam = c.f();
                fam.cacr = val & cmask;
                let cacr = fam.cacr;
                if let Some(ms) = fam.ms.as_mut() {
                    ms.set_cacr(cacr);
                }
            }
            0x800 => c.usp = val,
            0x801 => c.vbr = val,
            0x802 => c.f().caar = val,
            0x803 => c.set_msp(val),
            0x804 => c.set_isp(val),
            _ => mmu_reg_set(c, code, val),
        }
        c.tick(10);
    } else {
        let val = match code {
            0x000 => c.fr().sfc,
            0x001 => c.fr().dfc,
            0x002 => c.fr().cacr,
            0x800 => c.usp,
            0x801 => c.vbr,
            0x802 => c.fr().caar,
            0x803 => c.msp(),
            0x804 => c.isp(),
            _ => mmu_reg_get(c, code),
        };
        c.r[rn] = val;
        c.tick(8);
    }
    c.prefetch()
}

/// MOVES: a memory access with the function code in SFC or DFC.
fn moves<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let sz = (op >> 6) & 3;
    let e = c.ext()?;
    let a = c.ea_addr(mode_of(op), reg_of(op), sz, 2)?;
    let rn = ((e >> 12) & 15) as usize;
    let n = match sz {
        0 => 1,
        1 => 2,
        _ => 4,
    };
    c.tick(4 * if sz == 2 { 2 } else { 1 });
    if e & 0x800 != 0 {
        let dfc = c.fr().dfc;
        let val = c.r[rn] & MASK[sz as usize];
        c.wr(a, val, n, dfc)?;
    } else {
        let sfc = c.fr().sfc;
        let val = c.rd(a, n, sfc)?;
        if rn >= 8 {
            c.r[rn] = sext(val, sz) as u32;
        } else {
            c.set_d(rn, val, sz);
        }
    }
    c.prefetch()
}

fn link_l<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op) as usize;
    let disp = c.ext32()?;
    let val = c.r[8 + reg];
    let sp = c.r[15].wrapping_sub(4);
    c.r[15] = sp;
    c.write32(sp, val)?;
    c.r[8 + reg] = sp;
    c.r[15] = c.r[15].wrapping_add(disp);
    c.prefetch()
}

/// TAS as a locked read-modify-write.
fn tas<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = mode_of(op);
    let reg = reg_of(op);
    if mode == 0 {
        let val = c.r[reg as usize] & 0xff;
        logic_flags(c, val, 0);
        c.r[reg as usize] |= 0x80;
        return c.prefetch();
    }
    let a = c.ea_addr(mode, reg, 0, 2)?;
    lock(c);
    let r = (|| {
        let val = c.read8(a)?;
        logic_flags(c, val, 0);
        c.write8(a, val | 0x80)
    })();
    unlock(c);
    r?;
    c.prefetch()
}
fn lock<B: Bus>(c: &mut M68k<B>) {
    let fam = c.f();
    fam.rmw = 2;
    fam.slow += 1;
}
fn unlock<B: Bus>(c: &mut M68k<B>) {
    let fam = c.f();
    fam.rmw = 0;
    fam.slow -= 1;
}

// ---- arithmetic ---------------------------------------------------------------------------------

fn chk_l<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let bound = c.read_ea(mode_of(op), reg_of(op), 2)? as i32;
    let val = c.r[reg9(op) as usize] as i32;
    c.tick(6);
    c.z = (val == 0) as u32;
    c.v = 0;
    c.c = 0;
    c.n = (val < 0) as u32;
    if val < 0 || val > bound {
        return trap_next(c, v::CHK, 4);
    }
    c.prefetch()
}

/// CHK2/CMP2.
fn chk2cmp2<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = (op >> 9) & 3;
    let e = c.ext()?;
    let a = c.ea_addr(mode_of(op), reg_of(op), sz, 2)?;
    let n = 1u32 << sz;
    let mut lo = c.read_sized(a, sz)?;
    let mut hi = c.read_sized(a.wrapping_add(n), sz)?;
    let rn = ((e >> 12) & 15) as usize;
    let mut rv = c.r[rn];
    let mut m = MASK[sz as usize];
    if rn >= 8 {
        lo = sext(lo, sz) as u32;
        hi = sext(hi, sz) as u32;
        m = 0xffff_ffff;
    } else {
        rv &= m;
    }
    let span = hi.wrapping_sub(lo) & m;
    let off = rv.wrapping_sub(lo) & m;
    c.z = (rv == lo || rv == hi) as u32;
    c.c = (off > span) as u32;
    c.tick(10);
    if e & 0x800 != 0 && c.c != 0 {
        return trap_next(c, v::CHK, 4);
    }
    c.prefetch()
}

fn cas<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = ((op >> 9) & 3) - 1;
    let e = c.ext()?;
    let a = c.ea_addr(mode_of(op), reg_of(op), sz, 2)?;
    let dc = (e & 7) as usize;
    let du = ((e >> 6) & 7) as usize;
    lock(c);
    let r = (|| {
        let d = c.read_sized(a, sz)?;
        let s = c.r[dc] & MASK[sz as usize];
        sub(c, d, s, sz, false, false);
        if c.z != 0 {
            let u = c.r[du];
            c.write_sized(a, u, sz)?;
        } else {
            if c.model >= CpuModel::M68040 {
                c.write_sized(a, d, sz)?;
            }
            c.set_d(dc, d, sz);
        }
        Ok(())
    })();
    unlock(c);
    r?;
    c.tick(4);
    c.prefetch()
}

fn cas2<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = if op & 0x200 != 0 { 2 } else { 1 };
    let e1 = c.ext()?;
    let e2 = c.ext()?;
    let a1 = c.r[((e1 >> 12) & 15) as usize];
    let a2 = c.r[((e2 >> 12) & 15) as usize];
    let dc1 = (e1 & 7) as usize;
    let dc2 = (e2 & 7) as usize;
    let du1 = ((e1 >> 6) & 7) as usize;
    let du2 = ((e2 >> 6) & 7) as usize;
    lock(c);
    // Ok(true): both compared equal and were written (the TS returns from inside the try).
    let r = (|| {
        let d1 = c.read_sized(a1, sz)?;
        let d2 = c.read_sized(a2, sz)?;
        let s1 = c.r[dc1] & MASK[sz as usize];
        sub(c, d1, s1, sz, false, false);
        if c.z != 0 {
            let s2 = c.r[dc2] & MASK[sz as usize];
            sub(c, d2, s2, sz, false, false);
            if c.z != 0 {
                let u1 = c.r[du1];
                c.write_sized(a1, u1, sz)?;
                let u2 = c.r[du2];
                c.write_sized(a2, u2, sz)?;
                c.tick(8);
                c.prefetch()?;
                return Ok(true);
            }
        }
        if c.model >= CpuModel::M68040 {
            c.write_sized(a1, d1, sz)?;
        }
        // If Dc1 and Dc2 are the same register, memory operand 1 is stored.
        c.set_d(dc2, d2, sz);
        c.set_d(dc1, d1, sz);
        Ok(false)
    })();
    unlock(c);
    if r? {
        return Ok(());
    }
    c.tick(8);
    c.prefetch()
}

/// 32 x 32 -> 64 unsigned, as (high, low) (family-ops.ts `mulu64`).
pub fn mulu64(a: u32, b: u32) -> (u32, u32) {
    let p = a as u64 * b as u64;
    ((p >> 32) as u32, p as u32)
}
/// 32 x 32 -> 64 signed, as (high, low) (family-ops.ts `muls64`).
pub fn muls64(a: u32, b: u32) -> (u32, u32) {
    let p = (a as i32 as i64).wrapping_mul(b as i32 as i64) as u64;
    ((p >> 32) as u32, p as u32)
}

/// MULU.L/MULS.L.
fn mul_l<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let e = c.ext()?;
    let s = c.read_ea(mode_of(op), reg_of(op), 2)?;
    let dl = ((e >> 12) & 7) as usize;
    let dh = (e & 7) as usize;
    let signed = (e & 0x800) != 0;
    let (hi, lo) = if signed { muls64(c.r[dl], s) } else { mulu64(c.r[dl], s) };
    if e & 0x400 != 0 {
        c.r[dh] = hi;
        c.r[dl] = lo;
        c.n = hi >> 31;
        c.z = ((hi | lo) == 0) as u32;
        c.v = 0;
    } else {
        c.r[dl] = lo;
        c.n = lo >> 31;
        c.z = (lo == 0) as u32;
        c.v = (if signed { hi != if lo & 0x8000_0000 != 0 { 0xffff_ffff } else { 0 } } else { hi != 0 }) as u32;
    }
    c.c = 0;
    c.tick(40);
    c.prefetch()
}

/// DIVU.L/DIVS.L/DIVUL.L/DIVSL.L (BigInt in TS: i128 here).
fn div_l<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let e = c.ext()?;
    let s = c.read_ea(mode_of(op), reg_of(op), 2)?;
    let dq = ((e >> 12) & 7) as usize;
    let dr = (e & 7) as usize;
    let signed = (e & 0x800) != 0;
    if s == 0 {
        c.c = 0;
        return trap_next(c, v::ZERO_DIVIDE, 4);
    }
    c.tick(70);
    let dv: i128 = if signed { s as i32 as i128 } else { s as i128 };
    let d: i128 = if e & 0x400 != 0 {
        let u = ((c.r[dr] as u64) << 32) | c.r[dq] as u64;
        if signed { u as i64 as i128 } else { u as i128 }
    } else if signed {
        c.r[dq] as i32 as i128
    } else {
        c.r[dq] as i128
    };
    // BigInt division truncates toward zero, as i128 division does.
    let q = d / dv;
    let r = d % dv;
    let fits = if signed { (-0x8000_0000..=0x7fff_ffff).contains(&q) } else { (0..=0xffff_ffff).contains(&q) };
    if !fits {
        c.v = 1;
        c.c = 0;
        return c.prefetch();
    }
    let qv = q as u32;
    let rv = r as u32;
    if dr != dq {
        c.r[dr] = rv;
    }
    c.r[dq] = qv;
    c.n = qv >> 31;
    c.z = (qv == 0) as u32;
    c.v = 0;
    c.c = 0;
    c.prefetch()
}

// ---- bit fields ---------------------------------------------------------------------------------

/// Where a bit field lives (the TS `store` closure's captures).
enum BfLoc {
    Reg { reg: usize, rot: u32, o: u32 },
    Mem { a: u32, nbytes: u32, shift: u32, acc: u64 },
}

/// `2 ** w` for w in 1..=32.
#[inline(always)]
fn pow2(w: u32) -> u64 {
    1u64 << w
}

fn bf_store<B: Bus>(c: &mut M68k<B>, loc: &BfLoc, w: u32, f: u64) -> R<()> {
    match *loc {
        BfLoc::Reg { reg, rot, o } => {
            let f = f as u32;
            let top = if w == 32 { f } else { f << (32 - w) };
            let m = if w == 32 { 0xffff_ffff } else { (((1u64 << w) - 1) << (32 - w)) as u32 };
            let nr = (rot & !m) | (top & m);
            c.r[reg] = nr.rotate_right(o);
            Ok(())
        }
        BfLoc::Mem { a, nbytes, shift, acc } => {
            let hi_part = (acc >> (shift + w)) << (shift + w);
            let lo_part = acc % (1u64 << shift);
            let nacc = hi_part + ((f % pow2(w)) << shift) + lo_part;
            let mut x = nacc;
            let mut bytes = [0u32; 5];
            for i in (0..nbytes as usize).rev() {
                bytes[i] = (x % 256) as u32;
                x /= 256;
            }
            // Every byte is translated for writing first, and the writes are not held.
            let fc = c.data_fc();
            for i in 0..nbytes {
                c.xlate(a.wrapping_add(i), fc, 1, 1)?;
            }
            c.f().no_hold = true;
            let r = (|| {
                for i in 0..nbytes {
                    c.write8(a.wrapping_add(i), bytes[i as usize])?;
                }
                Ok(())
            })();
            c.f().no_hold = false;
            r
        }
    }
}

fn bitfield<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let kind = (op >> 8) & 7; // TST EXTU CHG EXTS CLR FFO SET INS
    let mode = mode_of(op);
    let reg = reg_of(op);
    let e = c.ext()?;
    let off: i32 = if e & 0x800 != 0 { c.r[((e >> 6) & 7) as usize] as i32 } else { ((e >> 6) & 31) as i32 };
    let mut w = if e & 0x20 != 0 { c.r[(e & 7) as usize] & 31 } else { e & 31 };
    if w == 0 {
        w = 32;
    }
    let dn = ((e >> 12) & 7) as usize;
    let ins = c.r[dn];
    let wmask: u64 = pow2(w) - 1;
    let field: u32;
    let loc;
    if mode == 0 {
        let o = (off & 31) as u32;
        let val = c.r[reg as usize];
        let rot = val.rotate_left(o);
        field = if w == 32 { rot } else { rot >> (32 - w) };
        loc = BfLoc::Reg { reg: reg as usize, rot, o };
    } else {
        let base = c.ea_addr(mode, reg, 0, 2)?;
        let a = base.wrapping_add(off.div_euclid(8) as u32);
        let bo = (off & 7) as u32;
        let nbytes = (bo + w).div_ceil(8);
        let mut acc: u64 = 0;
        for i in 0..nbytes {
            acc = acc * 256 + c.read8(a.wrapping_add(i))? as u64;
        }
        let shift = nbytes * 8 - bo - w;
        field = ((acc >> shift) % pow2(w)) as u32;
        loc = BfLoc::Mem { a, nbytes, shift, acc };
    }
    let set_flags = |c: &mut M68k<B>, f: u32| {
        c.n = if w == 32 { f >> 31 } else { (f >> (w - 1)) & 1 };
        c.z = (f == 0) as u32;
        c.v = 0;
        c.c = 0;
    };
    // The flags after the store: a store that faults restarts the instruction with CCR unchanged.
    if kind == 7 {
        let f = ins as u64 % pow2(w);
        bf_store(c, &loc, w, f)?;
        set_flags(c, f as u32);
    } else {
        if kind == 2 {
            bf_store(c, &loc, w, (!field) as u64 % pow2(w))?;
        } else if kind == 4 {
            bf_store(c, &loc, w, 0)?;
        } else if kind == 6 {
            bf_store(c, &loc, w, wmask)?;
        }
        set_flags(c, field);
        match kind {
            1 => c.r[dn] = field,
            3 => {
                c.r[dn] = if w == 32 {
                    field
                } else if field as u64 >= pow2(w - 1) {
                    (field as i64 - pow2(w) as i64) as u32
                } else {
                    field
                }
            }
            5 => {
                let mut i = 0;
                while i < w && (field >> (w - 1 - i)) & 1 == 0 {
                    i += 1;
                }
                c.r[dn] = off.wrapping_add(i as i32) as u32;
            }
            _ => {}
        }
    }
    c.tick(8);
    c.prefetch()
}

// ---- PACK / UNPK --------------------------------------------------------------------------------

fn pack<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let adj = c.ext()?;
    let ry = reg9(op);
    let rx = reg_of(op);
    if op & 8 != 0 {
        let a = c.ea_addr(4, rx, 0, 2)?;
        let lo = c.read8(a)?;
        let a = c.ea_addr(4, rx, 0, 2)?;
        let hi = c.read8(a)?;
        let s = (((hi << 8) | lo).wrapping_add(adj)) & 0xffff;
        let a = c.ea_addr(4, ry, 0, 2)?;
        c.write8(a, ((s >> 4) & 0xf0) | (s & 0x0f))?;
    } else {
        let s = ((c.r[rx as usize] & 0xffff) + adj) & 0xffff;
        c.set_d(ry as usize, ((s >> 4) & 0xf0) | (s & 0x0f), 0);
    }
    c.prefetch()
}
fn unpk<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let adj = c.ext()?;
    let ry = reg9(op);
    let rx = reg_of(op);
    if op & 8 != 0 {
        let a = c.ea_addr(4, rx, 0, 2)?;
        let b = c.read8(a)?;
        let w = ((((b & 0xf0) << 4) | (b & 0x0f)) + adj) & 0xffff;
        let a = c.ea_addr(4, ry, 0, 2)?;
        c.write8(a, w & 0xff)?;
        let a = c.ea_addr(4, ry, 0, 2)?;
        c.write8(a, w >> 8)?;
    } else {
        let b = c.r[rx as usize] & 0xff;
        c.set_d(ry as usize, ((((b & 0xf0) << 4) | (b & 0x0f)) + adj) & 0xffff, 1);
    }
    c.prefetch()
}

// ---- line F: coprocessors -----------------------------------------------------------------------

/// family-ops.ts `lineFHooks.pmmu030` as mmu030.ts sets it: the PMMU when one is attached, the
/// F-line trap otherwise (what the TS does without the hook as well).
fn line_f_hook_pmmu030<B: Bus>() -> Option<Handler<B>> {
    Some(|c, op| c.pmmu030_line_f(op))
}
/// family-ops.ts `lineFHooks.f040` as mmu040.ts sets it (see `FamilyState::f040_ops`).
fn line_f_hook_f040<B: Bus>(c: &M68k<B>) -> Option<Handler<B>> {
    if c.fr().f040_ops { Some(|c, op| c.f040_line_f(op)) } else { None }
}
/// `fam.fpu.exec(c, op)` (N4): false without an FPU.
fn fpu_exec<B: Bus>(c: &mut M68k<B>, op: u32) -> R<bool> {
    // the FPU taken out for the instruction (nothing it does through the CPU reads the FPU)
    let Some(mut f) = c.f().fpu.take() else { return Ok(false) };
    let r = crate::fpu_exec::exec_fpu(&mut f, c, op);
    c.f().fpu = Some(f);
    r
}

fn line_f020<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let cpid = (op >> 9) & 7;
    if cpid == 1 && c.fr().fpu.is_some() && fpu_exec(c, op)? {
        return Ok(());
    }
    if cpid == 0 && c.model == CpuModel::M68030 {
        if let Some(h) = line_f_hook_pmmu030::<B>() {
            return h(c, op);
        }
    }
    line_f(c, op)
}
fn line_f040<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if ((op >> 9) & 7) == 1 && c.fr().fpu.is_some() && fpu_exec(c, op)? {
        return Ok(());
    }
    if let Some(h) = line_f_hook_f040::<B>(c) {
        return h(c, op);
    }
    line_f(c, op)
}

// ---- the wrapped handlers (the TS's closures over the 68000 table's entries) -------------------

/// MOVEM to registers and RTR change registers between reads: the whole context is kept.
fn kc_movem_to_reg<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    c.keep_context();
    movem_to_reg(c, op)
}
fn kc_rtr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    c.keep_context();
    rtr(c, op)
}
/// The 68040's MOVEM: an access error restarts it, so its faulted writes are never held back.
fn no_hold<B: Bus>(c: &mut M68k<B>, op: u32, h: Handler<B>) -> R<()> {
    c.f().no_hold = true;
    let r = h(c, op);
    c.f().no_hold = false;
    r
}
fn nh_ext<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    no_hold(c, op, ext::<B>)
}
fn nh_movem_to_mem<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    no_hold(c, op, movem_to_mem::<B>)
}
fn nh_kc_movem_to_reg<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    no_hold(c, op, kc_movem_to_reg::<B>)
}

// ---- which 68000 handler a slot holds (ops.rs build_table's decode) ------------------------------

/// Lines 1-3: the 68000 table holds `move_op` (not illegal, not MOVEA).
pub(crate) fn move68k(op: u32) -> bool {
    let line = op >> 12;
    let dmode = (op >> 6) & 7;
    if dmode == 1 || !ea_ok(op, if line == 1 { ea::DATA } else { ea::ALL }) {
        return false;
    }
    let s = slot(dmode, reg9(op));
    s >= 0 && ((ea::DATA_ALT >> s) & 1) != 0
}
/// 0x4c80-0x4cff: `movem_to_reg` (else illegal).
fn movem_to_reg68k(op: u32) -> bool {
    mode_of(op) == 3 || ea_ok(op, ea::CTL)
}
/// 0x4880-0x48ff: `ext` (Dn), `movem_to_mem`, or illegal.
fn movem_to_mem68k(op: u32) -> bool {
    mode_of(op) == 4 || ea_ok(op, ea::CTL_ALT)
}

/// Overlays the 68020+ forms on a 68000 table built for `model` (family-ops.ts `installFamilyOps`).
pub fn install_family_ops<B: Bus>(t: &mut [Handler<B>], model: CpuModel) {
    for op in 0u32..65536 {
        let line = op >> 12;
        let mode = mode_of(op);
        let reg = reg_of(op);
        let s = slot(mode, reg);
        let i = op as usize;
        match line {
            0x0 => {
                if (op & 0xf9c0) == 0x00c0 && ((op >> 9) & 3) != 3 && ea_ok(op, ea::CTL) {
                    t[i] = chk2cmp2::<B>;
                } else if (op & 0xf9c0) == 0x08c0 && ((op >> 9) & 3) != 0 {
                    if (op & 0xfdff) == 0x0cfc {
                        t[i] = cas2::<B>;
                    } else if ea_ok(op, ea::MEM_ALT) {
                        t[i] = cas::<B>;
                    }
                } else if (op & 0xff00) == 0x0e00 && ((op >> 6) & 3) != 3 && ea_ok(op, ea::MEM_ALT) {
                    t[i] = moves::<B>;
                }
            }
            0x1..=0x3 => {
                if move68k(op) {
                    t[i] = move_op::<B>;
                }
            }
            0x4 => {
                if (op & 0xff00) == 0x4200 && ((op >> 6) & 3) != 3 && ea_ok(op, ea::DATA_ALT) {
                    t[i] = clr::<B>;
                } else if (op & 0xffc0) == 0x40c0 && ea_ok(op, ea::DATA_ALT) {
                    t[i] = move_from_sr::<B>;
                } else if (op & 0xffc0) == 0x42c0 && ea_ok(op, ea::DATA_ALT) {
                    t[i] = move_from_ccr::<B>;
                } else if (op & 0xfff8) == 0x4808 {
                    t[i] = link_l::<B>;
                } else if (op & 0xfff8) == 0x49c0 {
                    t[i] = ext::<B>;
                } else if (op & 0xf1c0) == 0x4100 && ea_ok(op, ea::DATA) {
                    t[i] = chk_l::<B>;
                } else if (op & 0xffc0) == 0x4c00 && ea_ok(op, ea::DATA) {
                    t[i] = mul_l::<B>;
                } else if (op & 0xffc0) == 0x4c40 && ea_ok(op, ea::DATA) {
                    t[i] = div_l::<B>;
                } else if (op & 0xff00) == 0x4a00 && ((op >> 6) & 3) != 3 && s >= 0 && !(mode == 1 && ((op >> 6) & 3) == 0) {
                    t[i] = tst::<B>;
                } else if (op & 0xffc0) == 0x4ac0 && op != 0x4afc && ea_ok(op, ea::DATA_ALT) {
                    t[i] = tas::<B>;
                } else if op == 0x4e72 {
                    t[i] = stop::<B>;
                } else if op == 0x4e73 {
                    t[i] = rte::<B>;
                } else if op == 0x4e74 {
                    t[i] = rtd::<B>;
                } else if (op & 0xfffe) == 0x4e7a {
                    t[i] = movec::<B>;
                } else if (op & 0xffc0) == 0x4e80 && ea_ok(op, ea::CTL) {
                    t[i] = jsr::<B>;
                } else if (op & 0xffc0) == 0x4ec0 && ea_ok(op, ea::CTL) {
                    t[i] = jmp::<B>;
                }
            }
            0x5 => {
                if (op & 0xf0f8) == 0x50c8 {
                    t[i] = dbcc::<B>;
                } else if (op & 0xf0ff) >= 0x50fa && (op & 0xf0ff) <= 0x50fc {
                    t[i] = trapcc::<B>;
                } else if (op & 0xf0c0) == 0x50c0 && ea_ok(op, ea::DATA_ALT) {
                    t[i] = scc::<B>;
                }
            }
            0x6 => t[i] = bcc::<B>,
            0x8 => {
                if (op & 0xf1f0) == 0x8140 {
                    t[i] = pack::<B>;
                } else if (op & 0xf1f0) == 0x8180 {
                    t[i] = unpk::<B>;
                }
            }
            0xe => {
                if (op & 0xf8c0) == 0xe8c0 {
                    let k = (op >> 8) & 7;
                    let cls = if k == 0 || k == 1 || k == 3 || k == 5 { ea::CTL } else { ea::CTL_ALT };
                    if mode == 0 || ea_ok(op, cls) {
                        t[i] = bitfield::<B>;
                    }
                }
            }
            0xf => t[i] = if model >= CpuModel::M68040 { line_f040::<B> } else { line_f020::<B> },
            _ => {}
        }
        // The TS wraps t[op] when it is not `illegal`; these slots still hold the 68000 table's
        // entries (none of the family forms above lands on them).
        let movem_reg = (op & 0xff80) == 0x4c80 && movem_to_reg68k(op);
        if movem_reg {
            t[i] = kc_movem_to_reg::<B>;
        } else if op == 0x4e77 {
            t[i] = kc_rtr::<B>;
        }
        if model >= CpuModel::M68040 && (op & 0xfb80) == 0x4880 {
            if (op & 0xff80) == 0x4880 {
                if mode == 0 {
                    t[i] = nh_ext::<B>;
                } else if movem_to_mem68k(op) {
                    t[i] = nh_movem_to_mem::<B>;
                }
            } else if movem_reg {
                t[i] = nh_kc_movem_to_reg::<B>;
            }
        }
    }
}
