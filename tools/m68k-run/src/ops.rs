//! The 680x0 instruction handlers and the decode table: a 1:1 port of the project's TypeScript model `m68k/src/ops.ts`
//! (chip.m68k 1.1.2). One handler per instruction form; `build_table(model)` maps all 65,536
//! opcode words to a handler. The TS's handler factories (`immOp(kind)`, `alu("or")`, ...) are
//! functions with a const generic for the kind.

use alloc::vec;
use alloc::vec::Vec;

use crate::cpu::{sext16, sext8, vec as v, Bus, BusFault, CpuModel, M68k, R};

pub type Handler<B> = fn(&mut M68k<B>, u32) -> R<()>;

const MASK: [u32; 3] = [0xff, 0xffff, 0xffff_ffff];
const MSB: [u32; 3] = [0x80, 0x8000, 0x8000_0000];

// ---- helpers -------------------------------------------------------------------------------

/// ops.ts `sext`: the value sign-extended from `sz` (as a 32-bit word).
pub fn sext(v: u32, sz: u32) -> i32 {
    match sz {
        0 => v as u8 as i8 as i32,
        1 => v as u16 as i16 as i32,
        _ => v as i32,
    }
}

pub fn set_nz<B: Bus>(c: &mut M68k<B>, res: u32, sz: u32) {
    c.n = ((res & MSB[sz as usize]) != 0) as u32;
    c.z = ((res & MASK[sz as usize]) == 0) as u32;
}
/// N, Z from the result; V and C cleared.
pub fn logic_flags<B: Bus>(c: &mut M68k<B>, res: u32, sz: u32) {
    set_nz(c, res, sz);
    c.v = 0;
    c.c = 0;
}

pub fn add<B: Bus>(c: &mut M68k<B>, d: u32, s: u32, sz: u32, with_x: bool) -> u32 {
    let m = MASK[sz as usize];
    let sum = (d & m) as u64 + (s & m) as u64 + if with_x { c.x as u64 } else { 0 };
    let res = if sz == 2 { sum as u32 } else { (sum as u32) & m };
    let msb = MSB[sz as usize];
    c.x = (sum > m as u64) as u32;
    c.c = c.x;
    c.v = (((s ^ res) & (d ^ res) & msb) != 0) as u32;
    c.n = ((res & msb) != 0) as u32;
    if with_x {
        if res != 0 {
            c.z = 0;
        }
    } else {
        c.z = (res == 0) as u32;
    }
    res
}
pub fn sub<B: Bus>(c: &mut M68k<B>, d: u32, s: u32, sz: u32, with_x: bool, set_x: bool) -> u32 {
    let m = MASK[sz as usize];
    let diff = (d & m) as i64 - (s & m) as i64 - if with_x { c.x as i64 } else { 0 };
    let res = if sz == 2 { diff as u32 } else { (diff as u32) & m };
    let msb = MSB[sz as usize];
    c.c = (diff < 0) as u32;
    if set_x {
        c.x = c.c;
    }
    c.v = (((s ^ d) & (res ^ d) & msb) != 0) as u32;
    c.n = ((res & msb) != 0) as u32;
    if with_x {
        if res != 0 {
            c.z = 0;
        }
    } else {
        c.z = (res == 0) as u32;
    }
    res
}

pub fn cond<B: Bus>(c: &M68k<B>, cc: u32) -> bool {
    cond_inl(c, cc)
}
/// `cond`'s body, always inlined: the specialised handlers (spec040) call it with a constant
/// condition, so the condition switch folds away.
#[inline(always)]
pub(crate) fn cond_inl<B: Bus>(c: &M68k<B>, cc: u32) -> bool {
    match cc {
        0 => true,
        1 => false,
        2 => c.c == 0 && c.z == 0,
        3 => c.c != 0 || c.z != 0,
        4 => c.c == 0,
        5 => c.c != 0,
        6 => c.z == 0,
        7 => c.z != 0,
        8 => c.v == 0,
        9 => c.v != 0,
        10 => c.n == 0,
        11 => c.n != 0,
        12 => c.n == c.v,
        13 => c.n != c.v,
        14 => c.z == 0 && c.n == c.v,
        _ => c.z != 0 || c.n != c.v,
    }
}

/// A trapping exception raised by an instruction: the stacked PC is the next instruction's.
pub fn trap_next<B: Bus>(c: &mut M68k<B>, vec: u32, busy: u32) -> R<()> {
    let pc = c.pc.wrapping_sub(2);
    c.exception(vec, pc, busy)
}
/// An exception that stacks the faulting instruction's own address.
pub fn trap_here<B: Bus>(c: &mut M68k<B>, vec: u32) -> R<()> {
    let pc = c.instr_pc;
    c.exception(vec, pc, 6)
}
/// ops.ts `privileged`: Ok(true) in supervisor mode; otherwise the privilege trap, Ok(false).
pub fn privileged<B: Bus>(c: &mut M68k<B>) -> R<bool> {
    if c.sr_hi & 0x2000 != 0 {
        return Ok(true);
    }
    trap_here(c, v::PRIVILEGE)?;
    Ok(false)
}
/// After writing SR or CCR the 68000 refetches the two queue words.
pub fn refetch<B: Bus>(c: &mut M68k<B>) -> R<()> {
    let t = c.pc.wrapping_sub(2);
    c.jump(t)
}

pub fn illegal<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    trap_here(c, v::ILLEGAL)
}
fn line_a<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    trap_here(c, v::LINE_A)
}
pub fn line_f<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    trap_here(c, v::LINE_F)
}

#[inline(always)]
fn ea_mode(op: u32) -> u32 {
    (op >> 3) & 7
}
#[inline(always)]
fn ea_reg(op: u32) -> u32 {
    op & 7
}
#[inline(always)]
fn reg9(op: u32) -> u32 {
    (op >> 9) & 7
}
#[inline(always)]
fn szf(op: u32) -> u32 {
    (op >> 6) & 3
}

fn is_reg_or_imm(mode: u32, reg: u32) -> bool {
    mode <= 1 || (mode == 7 && reg == 4)
}

// ---- immediate group: ORI ANDI SUBI ADDI EORI CMPI ------------------------------------------

fn imm_op<B: Bus, const KIND: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let imm = if sz == 2 {
        c.ext32()?
    } else if sz == 0 {
        c.ext()? & 0xff
    } else {
        c.ext()?
    };
    let mut addr = 0;
    let d = if mode == 0 {
        c.r[reg as usize] & MASK[sz as usize]
    } else {
        addr = c.ea_addr(mode, reg, sz, 2)?;
        c.read_sized(addr, sz)?
    };
    let res = match KIND {
        0 => {
            let r = d | imm;
            logic_flags(c, r, sz);
            r
        }
        1 => {
            let r = d & imm;
            logic_flags(c, r, sz);
            r
        }
        2 => sub(c, d, imm, sz, false, true),
        3 => add(c, d, imm, sz, false),
        5 => {
            let r = d ^ imm;
            logic_flags(c, r, sz);
            r
        }
        _ => {
            sub(c, d, imm, sz, false, false);
            if mode == 0 && sz == 2 {
                c.tick(2);
            }
            return c.prefetch();
        }
    };
    if mode == 0 {
        if sz == 2 {
            c.tick(4);
        }
        c.prefetch()?;
        c.set_d(reg as usize, res, sz);
        Ok(())
    } else {
        c.prefetch()?;
        c.write_sized(addr, res, sz)
    }
}

fn imm_to_ccr<B: Bus, const KIND: u32>(c: &mut M68k<B>, _op: u32) -> R<()> {
    let imm = c.ext()? & 0xff;
    let v = match KIND {
        0 => c.ccr() | imm,
        1 => c.ccr() & imm,
        _ => c.ccr() ^ imm,
    };
    c.set_ccr(v);
    c.tick(8);
    refetch(c)
}
fn imm_to_sr<B: Bus, const KIND: u32>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let imm = c.ext()?;
    let v = match KIND {
        0 => c.sr() | imm,
        1 => c.sr() & imm,
        _ => c.sr() ^ imm,
    };
    c.set_sr(v);
    c.tick(8);
    refetch(c)
}

// ---- bit operations --------------------------------------------------------------------------

/// KIND 0 BTST, 1 BCHG, 2 BCLR, 3 BSET; IMM: the bit number from an extension word.
fn bit_op<B: Bus, const KIND: u32, const IMM: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let mut bit = if IMM { c.ext()? & 0xff } else { c.r[reg9(op) as usize] };
    if mode == 0 {
        bit &= 31;
        let v = c.r[reg as usize];
        c.z = if (v >> bit) & 1 != 0 { 0 } else { 1 };
        if KIND == 0 {
            c.tick(2);
            return c.prefetch();
        }
        let m = 1u32 << bit;
        c.tick(if KIND == 2 {
            if bit < 16 { 4 } else { 6 }
        } else if bit < 16 {
            2
        } else {
            4
        });
        c.prefetch()?;
        c.r[reg as usize] = match KIND {
            1 => v ^ m,
            2 => v & !m,
            _ => v | m,
        };
        return Ok(());
    }
    bit &= 7;
    if mode == 7 && reg == 4 {
        // BTST Dn,#imm
        let v = c.ext()? & 0xff;
        c.z = if (v >> bit) & 1 != 0 { 0 } else { 1 };
        c.tick(2);
        return c.prefetch();
    }
    let addr = c.ea_addr(mode, reg, 0, 2)?;
    let v = c.read8(addr)?;
    c.z = if (v >> bit) & 1 != 0 { 0 } else { 1 };
    if KIND == 0 {
        return c.prefetch();
    }
    let m = 1u32 << bit;
    c.prefetch()?;
    c.write8(
        addr,
        match KIND {
            1 => v ^ m,
            2 => v & !m,
            _ => v | m,
        },
    )
}

fn movep<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let dn = reg9(op) as usize;
    let an = ea_reg(op) as usize;
    let to_mem = (op & 0x80) != 0;
    let long = (op & 0x40) != 0;
    let mut a = c.r[8 + an].wrapping_add(sext16(c.ext()?));
    let n = if long { 4 } else { 2 };
    if to_mem {
        let val = c.r[dn];
        for i in (0..n).rev() {
            c.write8(a, (val >> (i * 8)) & 0xff)?;
            a = a.wrapping_add(2);
        }
    } else {
        let mut val: u32 = 0;
        for _ in 0..n {
            val = (val << 8) | c.read8(a)?;
            a = a.wrapping_add(2);
        }
        c.set_d(dn, val, if long { 2 } else { 1 });
    }
    c.prefetch()
}

// ---- MOVE ------------------------------------------------------------------------------------

const MOVE_SIZE: [u32; 4] = [0, 0, 2, 1];

fn move_op<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = MOVE_SIZE[((op >> 12) & 3) as usize];
    let val = c.read_ea(ea_mode(op), ea_reg(op), sz)?;
    let dmode = (op >> 6) & 7;
    let dreg = reg9(op);
    if dmode == 0 {
        logic_flags(c, val, sz);
        c.prefetch()?;
        c.set_d(dreg as usize, val, sz);
        return Ok(());
    }
    let pc_after_src = c.pc;
    let smode = ea_mode(op);
    let reg_src = smode <= 1;
    let imm_src = smode == 7 && ea_reg(op) == 4;
    let dar = 8 + dreg as usize;
    if sz > 0 && c.model < CpuModel::M68020 && (dmode == 3 || dmode == 4) && c.r[dar] & 1 != 0 {
        if sz == 2 {
            move_long_early_flags(c, val, reg_src || imm_src, dmode, dreg);
        } else {
            logic_flags(c, val, sz);
        }
        let a = c.r[dar];
        if dmode == 4 && sz == 1 {
            c.r[dar] = a.wrapping_sub(2);
            c.prefetch()?;
            c.write16(a.wrapping_sub(2), val)?;
        }
        if dmode == 4 && sz == 2 {
            c.tick(4);
        }
        c.fault_pc_at = pc_after_src as i64;
        let fa = if dmode == 4 { a.wrapping_sub(2) } else { a };
        return Err(BusFault::new(true, fa, true, c.data_fc(), false));
    }
    let abs_l = dmode == 7 && dreg == 1;
    let addr = if abs_l && !reg_src { abs_long_no_refill(c)? } else { c.ea_addr(dmode, dreg, sz, 0)? };
    if sz == 2 {
        move_long_early_flags(c, val, reg_src || imm_src, dmode, dreg);
    } else {
        logic_flags(c, val, sz);
    }
    if dmode == 4 {
        c.prefetch()?;
        if sz == 2 {
            c.write32_lo(addr, val)?;
        } else {
            c.write_sized(addr, val, sz)?;
        }
        if sz == 2 {
            logic_flags(c, val, 2);
        }
        return Ok(());
    }
    if abs_l {
        c.fault_pc_adj = if imm_src { 2 } else { 0 };
    } else {
        c.fault_pc_at = pc_after_src as i64;
    }
    c.write_sized(addr, val, sz)?;
    if sz == 2 {
        logic_flags(c, val, 2);
    }
    c.prefetch()
}

/// MOVE.L sets the condition codes in two steps around its first write.
fn move_long_early_flags<B: Bus>(c: &mut M68k<B>, val: u32, reg_src: bool, dmode: u32, dreg: u32) {
    let hi = val >> 16;
    let lo = val & 0xffff;
    let simple = dmode == 2 || dmode == 3;
    if reg_src {
        if simple {
            return;
        }
        c.n = hi >> 15;
        c.z = (hi == 0) as u32;
        if dmode != 5 && dmode != 6 {
            c.v = 0;
            c.c = 0;
        }
        return;
    }
    let use_lo = simple || (dmode == 7 && dreg == 1);
    let w = if use_lo { lo } else { hi };
    c.n = w >> 15;
    c.z = (w == 0) as u32;
    c.v = 0;
    c.c = 0;
}

/// abs.L destination of MOVE: the second address word stays in IRC until after the write.
fn abs_long_no_refill<B: Bus>(c: &mut M68k<B>) -> R<u32> {
    let hi = c.ext()?;
    let a = (hi << 16) | c.irc;
    c.defer_refill = true;
    Ok(a)
}

fn movea<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = MOVE_SIZE[((op >> 12) & 3) as usize];
    let val = c.read_ea(ea_mode(op), ea_reg(op), sz)?;
    c.r[8 + reg9(op) as usize] = if sz == 1 { sext16(val) } else { val };
    c.prefetch()
}

// ---- single-operand group --------------------------------------------------------------------

/// KIND 0 NEGX, 1 CLR, 2 NEG, 3 NOT.
fn unary<B: Bus, const KIND: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let mut addr = 0;
    let d = if mode == 0 {
        c.r[reg as usize] & MASK[sz as usize]
    } else {
        addr = c.ea_addr(mode, reg, sz, 2)?;
        if KIND == 1 && c.model >= CpuModel::M68010 { 0 } else { c.read_sized(addr, sz)? }
    };
    let res = match KIND {
        0 => sub(c, 0, d, sz, true, true),
        1 => {
            c.n = 0;
            c.z = 1;
            c.v = 0;
            c.c = 0;
            0
        }
        2 => sub(c, 0, d, sz, false, true),
        _ => {
            let r = !d & MASK[sz as usize];
            logic_flags(c, r, sz);
            r
        }
    };
    if mode == 0 {
        if sz == 2 {
            c.tick(2);
        }
        c.prefetch()?;
        c.set_d(reg as usize, res, sz);
        Ok(())
    } else {
        c.prefetch()?;
        c.write_sized(addr, res, sz)
    }
}

fn move_from_sr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if c.model >= CpuModel::M68010 && !privileged(c)? {
        return Ok(());
    }
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let val = c.sr();
    if mode == 0 {
        c.tick(2);
        c.prefetch()?;
        c.set_d(reg as usize, val, 1);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 1, 2)?;
    c.read16(a)?;
    c.prefetch()?;
    c.write16(a, val)
}
fn move_to_ccr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let val = c.read_ea(ea_mode(op), ea_reg(op), 1)?;
    c.set_ccr(val);
    c.tick(4);
    refetch(c)
}
fn move_to_sr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let val = c.read_ea(ea_mode(op), ea_reg(op), 1)?;
    c.set_sr(val);
    c.tick(4);
    refetch(c)
}

/// Binary sum, then a decimal correction per nibble (JavaScript int32 arithmetic, as in TS).
fn bcd_add<B: Bus>(c: &mut M68k<B>, s: u32, d: u32) -> u32 {
    let (s, d) = (s as i32, d as i32);
    let ss = s + d + c.x as i32;
    let bc = ((s & d) | (!ss & s) | (!ss & d)) & 0x88;
    let dc = (((ss + 0x66) ^ ss) & 0x110) >> 1;
    let corf = (bc | dc) - ((bc | dc) >> 2);
    let res = ss + corf;
    c.x = (((bc | (ss & !res)) >> 7) & 1) as u32;
    c.c = c.x;
    c.v = (((!ss & res) >> 7) & 1) as u32;
    let r8 = (res & 0xff) as u32;
    if r8 != 0 {
        c.z = 0;
    }
    c.n = r8 >> 7;
    r8
}
fn bcd_sub<B: Bus>(c: &mut M68k<B>, s: u32, d: u32) -> u32 {
    let (s, d) = (s as i32, d as i32);
    let dd = d - s - c.x as i32;
    let bc = ((!d & s) | (dd & !d) | (dd & s)) & 0x88;
    let corf = bc - (bc >> 2);
    let res = dd - corf;
    c.x = (((bc | (!dd & res)) >> 7) & 1) as u32;
    c.c = c.x;
    c.v = (((dd & !res) >> 7) & 1) as u32;
    let r8 = (res & 0xff) as u32;
    if r8 != 0 {
        c.z = 0;
    }
    c.n = r8 >> 7;
    r8
}

fn nbcd<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    if mode == 0 {
        let r = bcd_sub(c, c.r[reg as usize] & 0xff, 0);
        c.tick(2);
        c.prefetch()?;
        c.set_d(reg as usize, r, 0);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 0, 2)?;
    let val = c.read8(a)?;
    let r = bcd_sub(c, val, 0);
    c.prefetch()?;
    c.write8(a, r)
}

fn swap<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = ea_reg(op) as usize;
    let val = c.r[reg];
    let r = val.rotate_left(16);
    c.r[reg] = r;
    logic_flags(c, r, 2);
    c.prefetch()
}

fn control_addr<B: Bus>(c: &mut M68k<B>, mode: u32, reg: u32) -> R<u32> {
    c.ea_addr(mode, reg, 2, 2)
}

fn pea<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let a = control_addr(c, mode, ea_reg(op))?;
    if mode == 6 || (mode == 7 && ea_reg(op) == 3) {
        c.tick(2);
    }
    if mode == 7 && ea_reg(op) <= 1 {
        c.prefetch()?;
        return c.push32(a);
    }
    c.push32(a)?;
    c.prefetch()
}
fn lea<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let a = control_addr(c, mode, ea_reg(op))?;
    if mode == 6 || (mode == 7 && ea_reg(op) == 3) {
        c.tick(2);
    }
    c.r[8 + reg9(op) as usize] = a;
    c.prefetch()
}

pub fn ext<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = ea_reg(op) as usize;
    if (op & 0x1c0) == 0x80 {
        let r = sext8(c.r[reg]) & 0xffff;
        c.set_d(reg, r, 1);
        logic_flags(c, r, 1);
    } else if (op & 0x1c0) == 0xc0 {
        let r = sext16(c.r[reg]);
        c.r[reg] = r;
        logic_flags(c, r, 2);
    } else {
        // EXTB.L (68020+)
        let r = sext8(c.r[reg]);
        c.r[reg] = r;
        logic_flags(c, r, 2);
    }
    c.prefetch()
}

pub fn tst<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let val = c.read_ea(ea_mode(op), ea_reg(op), sz)?;
    logic_flags(c, val, sz);
    c.prefetch()
}

fn tas<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    if mode == 0 {
        let val = c.r[reg as usize] & 0xff;
        logic_flags(c, val, 0);
        c.r[reg as usize] |= 0x80;
        return c.prefetch();
    }
    let a = c.ea_addr(mode, reg, 0, 2)?;
    let val = c.read8(a)?;
    logic_flags(c, val, 0);
    c.tick(2);
    c.write8(a, val | 0x80)?;
    c.prefetch()
}

pub(crate) fn movem_to_mem<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let long = (op & 0x40) != 0;
    let sz = if long { 2 } else { 1 };
    let mask = c.ext()?;
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    c.fault_pc_adj = 2;
    if mode == 4 {
        let mut a = c.r[8 + reg as usize];
        let mut mask = mask;
        if long && c.fam.is_some() {
            // the family's block path takes the leading transfers (exact)
            (a, mask) = c.fam_movem_store(a, mask, true)?;
        }
        for i in 0..16 {
            if mask & (1 << i) == 0 {
                continue;
            }
            let rn = 15 - i;
            a = a.wrapping_sub(if long { 4 } else { 2 });
            let val = c.r[rn];
            if long {
                c.write32_lo(a, val)?;
            } else {
                c.write16(a, val)?;
            }
        }
        c.r[8 + reg as usize] = a;
        return c.prefetch();
    }
    let mut a = c.ea_addr(mode, reg, sz, 0)?;
    c.fault_pc_adj = 2;
    let mut mask = mask;
    if long && c.fam.is_some() {
        (a, mask) = c.fam_movem_store(a, mask, false)?;
    }
    for i in 0..16 {
        if mask & (1 << i) == 0 {
            continue;
        }
        let val = c.r[i];
        if long {
            c.write32(a, val)?;
        } else {
            c.write16(a, val)?;
        }
        a = a.wrapping_add(if long { 4 } else { 2 });
    }
    c.prefetch()
}

pub(crate) fn movem_to_reg<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let long = (op & 0x40) != 0;
    let mask = c.ext()?;
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let mut a = if mode == 3 { c.r[8 + reg as usize] } else { c.ea_addr(mode, reg, if long { 2 } else { 1 }, 0)? };
    c.fault_pc_adj = 2;
    let mut mask = mask;
    if long && c.fam.is_some() {
        (a, mask) = c.fam_movem_load(a, mask)?;
    }
    for i in 0..16 {
        if mask & (1 << i) == 0 {
            continue;
        }
        if long {
            c.r[i] = c.read32(a)?;
            a = a.wrapping_add(4);
        } else {
            c.r[i] = sext16(c.read16(a)?);
            a = a.wrapping_add(2);
        }
    }
    c.read_extra16(a)?;
    if mode == 3 {
        c.r[8 + reg as usize] = a;
    }
    c.prefetch()
}

fn trap<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    trap_next(c, v::TRAP0 + (op & 15), 6)
}

fn link<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = ea_reg(op) as usize;
    let disp = sext16(c.ext()?);
    let val = c.r[8 + reg];
    let sp = c.r[15].wrapping_sub(4);
    c.r[15] = sp;
    c.write32(sp, val)?;
    c.r[8 + reg] = sp;
    c.r[15] = c.r[15].wrapping_add(disp);
    c.prefetch()
}
fn unlk<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = ea_reg(op) as usize;
    c.fault_pc_adj = 2;
    let a = c.r[8 + reg];
    let val = c.read32(a)?;
    c.r[15] = a.wrapping_add(4);
    c.r[8 + reg] = val;
    c.prefetch()
}
fn move_usp<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let reg = ea_reg(op) as usize;
    if op & 8 != 0 {
        c.r[8 + reg] = c.usp;
    } else {
        c.usp = c.r[8 + reg];
    }
    c.prefetch()
}
fn reset_op<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    c.bus.reset_devices(&mut c.pins);
    c.tick(128);
    c.prefetch()
}
fn nop<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    c.prefetch()
}
fn stop<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let irc = c.irc;
    c.set_sr(irc);
    c.tick(4);
    c.stopped = true;
    Ok(())
}
fn rte<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let sr = c.pop16()?;
    let pc = c.pop32()?;
    c.set_sr(sr);
    c.jump(pc)
}
fn rts<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    let pc = c.pop32()?;
    c.jump(pc)
}
fn trapv<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if c.v != 0 {
        return trap_next(c, v::TRAPV, 6);
    }
    c.prefetch()
}
pub(crate) fn rtr<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    let ccr = c.pop16()?;
    let pc = c.pop32()?;
    c.set_ccr(ccr);
    c.jump(pc)
}

fn jsr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let target = jump_target(c, mode, reg)?;
    let ret = c.pc.wrapping_sub(2);
    if target & 1 != 0 && c.model < CpuModel::M68020 {
        c.fault_pc_at = ret as i64;
        c.jump(target)?;
    }
    let prev = c.fault_pc_at;
    if c.model < CpuModel::M68020 {
        c.fault_pc_at = ret as i64;
    }
    c.pc = target;
    c.irc = c.fetch()?;
    c.fault_pc_at = prev;
    c.push32(ret)?;
    c.prefetch()
}
fn jmp<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let target = jump_target(c, ea_mode(op), ea_reg(op))?;
    c.jump(target)
}
/// The target of JMP/JSR. The last extension word is taken without refilling IRC.
fn jump_target<B: Bus>(c: &mut M68k<B>, mode: u32, reg: u32) -> R<u32> {
    match mode {
        2 => Ok(c.r[8 + reg as usize]),
        5 => {
            c.tick(2);
            let base = c.r[8 + reg as usize];
            Ok(base.wrapping_add(sext16(take_last(c))))
        }
        6 => {
            c.tick(6);
            let base = c.r[8 + reg as usize];
            Ok(indexed_last(c, base))
        }
        _ => match reg {
            0 => {
                c.tick(2);
                Ok(sext16(take_last(c)))
            }
            1 => {
                let hi = c.ext()?;
                Ok((hi << 16) | take_last(c))
            }
            2 => {
                c.tick(2);
                let base = c.pc.wrapping_sub(2);
                Ok(base.wrapping_add(sext16(take_last(c))))
            }
            _ => {
                c.tick(6);
                let base = c.pc.wrapping_sub(2);
                Ok(indexed_last(c, base))
            }
        },
    }
}
fn take_last<B: Bus>(c: &mut M68k<B>) -> u32 {
    let val = c.irc;
    c.pc = c.pc.wrapping_add(2);
    val
}
fn indexed_last<B: Bus>(c: &mut M68k<B>, base: u32) -> u32 {
    let e = take_last(c);
    let xr = c.r[((e >> 12) & 15) as usize];
    let xi = if e & 0x800 != 0 { xr } else { sext16(xr) };
    base.wrapping_add(xi).wrapping_add(sext8(e))
}

fn chk<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let bound = sext(c.read_ea(ea_mode(op), ea_reg(op), 1)?, 1);
    let val = sext(c.r[reg9(op) as usize], 1);
    c.tick(6);
    c.z = (val == 0) as u32;
    c.v = 0;
    c.c = 0;
    c.n = (val < 0) as u32;
    if val < 0 || val > bound {
        let diff_neg = ((bound - val) as i16) < 0;
        return trap_next(c, v::CHK, if val > bound || diff_neg { 4 } else { 6 });
    }
    c.prefetch()
}

// ---- quick, Scc, DBcc, branches ----------------------------------------------------------------

fn addq_subq<B: Bus, const IS_SUB: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let q = match reg9(op) {
        0 => 8,
        n => n,
    };
    if mode == 1 {
        let a = c.r[8 + reg as usize];
        c.r[8 + reg as usize] = if IS_SUB { a.wrapping_sub(q) } else { a.wrapping_add(q) };
        c.tick(4);
        return c.prefetch();
    }
    if mode == 0 {
        let d = c.r[reg as usize] & MASK[sz as usize];
        let r = if IS_SUB { sub(c, d, q, sz, false, true) } else { add(c, d, q, sz, false) };
        if sz == 2 {
            c.tick(4);
        }
        c.prefetch()?;
        c.set_d(reg as usize, r, sz);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, sz, 2)?;
    let d = c.read_sized(a, sz)?;
    let r = if IS_SUB { sub(c, d, q, sz, false, true) } else { add(c, d, q, sz, false) };
    c.prefetch()?;
    c.write_sized(a, r, sz)
}

fn scc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let t = cond(c, (op >> 8) & 15);
    if mode == 0 {
        if t {
            c.tick(2);
        }
        c.prefetch()?;
        c.set_d(reg as usize, if t { 0xff } else { 0 }, 0);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, 0, 2)?;
    c.read8(a)?;
    c.prefetch()?;
    c.write8(a, if t { 0xff } else { 0 })
}

fn dbcc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = ea_reg(op) as usize;
    if cond(c, (op >> 8) & 15) {
        c.tick(4);
        c.ext()?;
        return c.prefetch();
    }
    let cnt = c.r[reg].wrapping_sub(1) & 0xffff;
    c.tick(2);
    if cnt != 0xffff {
        let base = c.pc.wrapping_sub(2);
        let target = base.wrapping_add(sext16(c.irc));
        c.fault_pc_at = c.instr_pc.wrapping_add(4) as i64;
        if target & 1 == 0 || c.model >= CpuModel::M68020 {
            c.set_d(reg, cnt, 1);
        }
        return c.jump(target);
    }
    c.set_d(reg, cnt, 1);
    c.tick(4);
    c.ext()?;
    c.prefetch()
}

fn bcc<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let cc = (op >> 8) & 15;
    let base = c.pc.wrapping_sub(2);
    let mut disp = sext8(op);
    if cc == 1 {
        // BSR
        let ret;
        if disp == 0 {
            disp = sext16(c.irc);
            ret = c.pc;
        } else {
            ret = base;
        }
        c.tick(2);
        c.push32(ret)?;
        c.fault_pc_at = base.wrapping_add(disp) as i64;
        return c.jump(base.wrapping_add(disp));
    }
    if cond(c, cc) {
        if disp == 0 {
            disp = sext16(c.irc);
        }
        c.tick(2);
        return c.jump(base.wrapping_add(disp));
    }
    c.tick(4);
    if disp == 0 {
        c.ext()?;
    }
    c.prefetch()
}

fn moveq<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let val = sext8(op);
    c.r[reg9(op) as usize] = val;
    logic_flags(c, val, 2);
    c.prefetch()
}

// ---- arithmetic and logic with a data register ---------------------------------------------------

pub(crate) const K_OR: u32 = 0;
pub(crate) const K_AND: u32 = 1;
pub(crate) const K_SUB: u32 = 2;
pub(crate) const K_ADD: u32 = 3;
pub(crate) const K_CMP: u32 = 4;
const K_EOR: u32 = 5;

#[inline(always)]
pub(crate) fn alu_calc<B: Bus, const KIND: u32>(c: &mut M68k<B>, d: u32, s: u32, sz: u32) -> u32 {
    match KIND {
        K_OR => {
            let r = d | s;
            logic_flags(c, r, sz);
            r
        }
        K_AND => {
            let r = d & s;
            logic_flags(c, r, sz);
            r
        }
        K_EOR => {
            let r = d ^ s;
            logic_flags(c, r, sz);
            r
        }
        K_SUB => sub(c, d, s, sz, false, true),
        K_ADD => add(c, d, s, sz, false),
        _ => {
            sub(c, d, s, sz, false, false);
            d
        }
    }
}

/// OR/AND/SUB/ADD <ea>,Dn and Dn,<ea>; CMP <ea>,Dn; EOR Dn,<ea>.
fn alu<B: Bus, const KIND: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let dn = reg9(op) as usize;
    let to_ea = (op & 0x100) != 0;
    if !to_ea || KIND == K_CMP {
        let s = c.read_ea(mode, reg, sz)?;
        let d = c.r[dn] & MASK[sz as usize];
        let r = alu_calc::<B, KIND>(c, d, s, sz);
        if sz == 2 {
            c.tick(if KIND == K_CMP {
                2
            } else if is_reg_or_imm(mode, reg) {
                4
            } else {
                2
            });
        }
        c.prefetch()?;
        if KIND != K_CMP {
            c.set_d(dn, r, sz);
        }
        return Ok(());
    }
    if mode == 0 {
        // EOR Dn,Dn
        let d = c.r[reg as usize] & MASK[sz as usize];
        let s = c.r[dn] & MASK[sz as usize];
        let r = alu_calc::<B, KIND>(c, d, s, sz);
        if sz == 2 {
            c.tick(4);
        }
        c.prefetch()?;
        c.set_d(reg as usize, r, sz);
        return Ok(());
    }
    let a = c.ea_addr(mode, reg, sz, 2)?;
    let d = c.read_sized(a, sz)?;
    let s = c.r[dn] & MASK[sz as usize];
    let r = alu_calc::<B, KIND>(c, d, s, sz);
    c.prefetch()?;
    c.write_sized(a, r, sz)
}

fn adda_suba<B: Bus, const KIND: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let long = (op & 0x100) != 0;
    let mode = ea_mode(op);
    let reg = ea_reg(op);
    let mut s = c.read_ea(mode, reg, if long { 2 } else { 1 })?;
    if !long {
        s = sext16(s);
    }
    let an = 8 + reg9(op) as usize;
    let d = c.r[an];
    if KIND == K_CMP {
        sub(c, d, s, 2, false, false);
        c.tick(2);
    } else {
        c.r[an] = if KIND == K_ADD { d.wrapping_add(s) } else { d.wrapping_sub(s) };
        c.tick(if !long || is_reg_or_imm(mode, reg) { 4 } else { 2 });
    }
    c.prefetch()
}

/// -(An) for the X-instructions: a long operand at an odd address faults at An - 2 before An moves.
fn predec_long<B: Bus>(c: &mut M68k<B>, reg: u32, sz: u32, cost: u32) -> R<u32> {
    if sz == 2 && c.r[8 + reg as usize] & 1 != 0 && c.model < CpuModel::M68020 {
        c.tick(cost);
        return Err(BusFault::new(true, c.r[8 + reg as usize].wrapping_sub(2), false, c.data_fc(), false));
    }
    c.ea_addr(4, reg, sz, cost)
}

fn addx_subx<B: Bus, const IS_SUB: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let rx = reg9(op);
    let ry = ea_reg(op);
    if op & 8 != 0 {
        c.fault_pc_adj = 2;
        let sa = predec_long(c, ry, sz, 2)?;
        let s = c.read_sized(sa, sz)?;
        let da = predec_long(c, rx, sz, 0)?;
        let d = c.read_sized(da, sz)?;
        let r = if IS_SUB { sub(c, d, s, sz, true, true) } else { add(c, d, s, sz, true) };
        c.prefetch()?;
        return if sz == 2 { c.write32_lo(da, r) } else { c.write_sized(da, r, sz) };
    }
    let d = c.r[rx as usize] & MASK[sz as usize];
    let s = c.r[ry as usize] & MASK[sz as usize];
    let r = if IS_SUB { sub(c, d, s, sz, true, true) } else { add(c, d, s, sz, true) };
    if sz == 2 {
        c.tick(4);
    }
    c.prefetch()?;
    c.set_d(rx as usize, r, sz);
    Ok(())
}

fn abcd_sbcd<B: Bus, const IS_SUB: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let rx = reg9(op);
    let ry = ea_reg(op);
    if op & 8 != 0 {
        let sa = c.ea_addr(4, ry, 0, 2)?;
        let s = c.read8(sa)?;
        let da = c.ea_addr(4, rx, 0, 0)?;
        let d = c.read8(da)?;
        let r = if IS_SUB { bcd_sub(c, s, d) } else { bcd_add(c, s, d) };
        c.prefetch()?;
        return c.write8(da, r);
    }
    let s = c.r[ry as usize] & 0xff;
    let d = c.r[rx as usize] & 0xff;
    let r = if IS_SUB { bcd_sub(c, s, d) } else { bcd_add(c, s, d) };
    c.tick(2);
    c.prefetch()?;
    c.set_d(rx as usize, r, 0);
    Ok(())
}

fn cmpm<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    c.fault_pc_adj = 2;
    let ay = 8 + ea_reg(op) as usize;
    if sz == 2 && c.r[ay] & 1 != 0 && c.model < CpuModel::M68020 {
        let a = c.r[ay];
        c.r[ay] = a.wrapping_add(2);
        return Err(BusFault::new(true, a, false, c.data_fc(), false));
    }
    let sa = c.ea_addr(3, ea_reg(op), sz, 2)?;
    let s = c.read_sized(sa, sz)?;
    let ax = 8 + reg9(op) as usize;
    let da = c.r[ax];
    let d = c.read_sized(da, sz)?;
    c.r[ax] = da.wrapping_add(if sz == 2 {
        4
    } else if sz == 1 || ax == 15 {
        2
    } else {
        1
    });
    sub(c, d, s, sz, false, false);
    c.prefetch()
}

fn exg<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mode = (op >> 3) & 31;
    let x = reg9(op) as usize;
    let y = ea_reg(op) as usize;
    let (i, j) = if mode == 8 {
        (x, y)
    } else if mode == 9 {
        (8 + x, 8 + y)
    } else {
        (x, 8 + y)
    };
    c.r.swap(i, j);
    c.tick(2);
    c.prefetch()
}

fn mulu<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let s = c.read_ea(ea_mode(op), ea_reg(op), 1)?;
    let dn = reg9(op) as usize;
    let r = (c.r[dn] & 0xffff).wrapping_mul(s);
    c.r[dn] = r;
    logic_flags(c, r, 2);
    let ones = s.count_ones();
    c.tick(34 + 2 * ones);
    c.prefetch()
}
fn muls<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let s = c.read_ea(ea_mode(op), ea_reg(op), 1)?;
    let dn = reg9(op) as usize;
    let r = (sext16(c.r[dn]) as i32).wrapping_mul(sext16(s) as i32) as u32;
    c.r[dn] = r;
    logic_flags(c, r, 2);
    let t = ((s << 1) ^ s) & 0xffff;
    let pairs = t.count_ones();
    c.tick(34 + 2 * pairs);
    c.prefetch()
}

/// DIVU clocks after the operand (the microcode's restoring loop, SPEC.md §5.3).
pub fn divu_clocks(dividend: u32, divisor: u32) -> u32 {
    if dividend >> 16 >= divisor {
        return 10;
    }
    let mut mc: u32 = 38;
    let hd = divisor as i64 * 65536;
    let mut dv = dividend as i64;
    for _ in 0..15 {
        let carry = dv >= 0x8000_0000;
        dv = (dv * 2) % 0x1_0000_0000;
        if carry {
            dv -= hd;
        } else {
            mc += 2;
            if dv >= hd {
                dv -= hd;
                mc -= 1;
            }
        }
        if dv < 0 {
            dv += 0x1_0000_0000;
        }
    }
    mc * 2
}
pub fn divs_clocks(dividend: i32, divisor: i32) -> u32 {
    let mut mc: u32 = 6;
    if dividend < 0 {
        mc += 1;
    }
    let ad = (dividend as i64).abs();
    let as_ = (divisor as i64).abs();
    if ad / 65536 >= as_ {
        return (mc + 2) * 2;
    }
    let mut q = ((ad / as_) & 0xffff) as u32;
    mc += 55;
    if divisor >= 0 {
        if dividend >= 0 {
            mc -= 1;
        } else {
            mc += 1;
        }
    }
    for _ in 0..15 {
        if q & 0x8000 == 0 {
            mc += 1;
        }
        q = (q << 1) & 0xffff;
    }
    mc * 2
}

fn divu<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let s = c.read_ea(ea_mode(op), ea_reg(op), 1)?;
    let dn = reg9(op) as usize;
    let d = c.r[dn];
    if s == 0 {
        c.c = 0;
        c.tick(4);
        return trap_next(c, v::ZERO_DIVIDE, 4);
    }
    c.tick(divu_clocks(d, s) - 4);
    let q = d / s;
    if q > 0xffff {
        c.v = 1;
        c.c = 0;
        c.n = 1;
        c.z = 0;
    } else {
        let rem = d - q * s;
        c.r[dn] = (rem << 16) | q;
        c.n = (q >> 15) & 1;
        c.z = (q == 0) as u32;
        c.v = 0;
        c.c = 0;
    }
    c.prefetch()
}
fn divs<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let s = sext16(c.read_ea(ea_mode(op), ea_reg(op), 1)?) as i32;
    let dn = reg9(op) as usize;
    let d = c.r[dn] as i32;
    if s == 0 {
        c.c = 0;
        c.tick(4);
        return trap_next(c, v::ZERO_DIVIDE, 4);
    }
    c.tick(divs_clocks(d, s) - 4);
    let q = d as i64 / s as i64;
    if !(-32768..=32767).contains(&q) {
        c.v = 1;
        c.c = 0;
        c.n = 1;
        c.z = 0;
    } else {
        let rem = d as i64 - q * s as i64;
        c.r[dn] = (((rem as u32) & 0xffff) << 16) | ((q as u32) & 0xffff);
        c.n = ((q as u32) >> 15) & 1;
        c.z = (q == 0) as u32;
        c.v = 0;
        c.c = 0;
    }
    c.prefetch()
}

// ---- shifts and rotates --------------------------------------------------------------------------

/// kind: 0 AS, 1 LS, 2 ROX, 3 RO. Returns the result and sets the flags.
fn shift<B: Bus>(c: &mut M68k<B>, kind: u32, left: bool, v: u32, cnt: u32, sz: u32) -> u32 {
    let m = MASK[sz as usize];
    let msb = MSB[sz as usize];
    let mut v = v & m;
    let mut vflag = 0;
    let mut carry = 0;
    if cnt == 0 {
        c.c = if kind == 2 { c.x } else { 0 };
        c.v = 0;
        set_nz(c, v, sz);
        return v;
    }
    for _ in 0..cnt {
        if left {
            carry = ((v & msb) != 0) as u32;
            let mut nv = ((v as u64 * 2) % (m as u64 + 1)) as u32;
            if kind == 2 {
                nv |= c.x;
            } else if kind == 3 {
                nv |= carry;
            }
            if kind == 0 && ((nv ^ v) & msb) != 0 {
                vflag = 1;
            }
            v = nv;
        } else {
            carry = v & 1;
            let mut nv = v >> 1;
            if kind == 0 {
                nv |= v & msb;
            } else if kind == 2 {
                nv |= if c.x != 0 { msb } else { 0 };
            } else if kind == 3 {
                nv |= if carry != 0 { msb } else { 0 };
            }
            v = nv;
        }
        if kind != 3 {
            c.x = carry;
        }
    }
    c.c = if kind == 2 { c.x } else { carry };
    c.v = vflag;
    set_nz(c, v, sz);
    v
}

fn shift_reg<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let sz = szf(op);
    let reg = ea_reg(op) as usize;
    let kind = (op >> 3) & 3;
    let left = (op & 0x100) != 0;
    let cnt = if op & 0x20 != 0 {
        c.r[reg9(op) as usize] & 63
    } else {
        match reg9(op) {
            0 => 8,
            n => n,
        }
    };
    let r = shift(c, kind, left, c.r[reg], cnt, sz);
    c.tick((if sz == 2 { 4 } else { 2 }) + 2 * cnt);
    c.prefetch()?;
    c.set_d(reg, r, sz);
    Ok(())
}
fn shift_mem<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let kind = (op >> 9) & 3;
    let left = (op & 0x100) != 0;
    let a = c.ea_addr(ea_mode(op), ea_reg(op), 1, 2)?;
    let val = c.read16(a)?;
    let r = shift(c, kind, left, val, 1, 1);
    c.prefetch()?;
    c.write16(a, r)
}

// ---- the decode table ----------------------------------------------------------------------------

/// Effective-address classes as bit sets over the 12 mode slots (ops.ts `EA`).
pub mod ea {
    pub const ALL: u32 = 0xfff;
    pub const DATA: u32 = 0xffd;
    pub const MEM: u32 = 0xffc;
    pub const CTL: u32 = 0x7e4;
    pub const ALT: u32 = 0x1ff;
    pub const DATA_ALT: u32 = 0x1fd;
    pub const MEM_ALT: u32 = 0x1fc;
    pub const CTL_ALT: u32 = 0x1e4;
}
pub fn slot(mode: u32, reg: u32) -> i32 {
    if mode < 7 {
        mode as i32
    } else if reg <= 4 {
        7 + reg as i32
    } else {
        -1
    }
}
pub fn ea_ok(op: u32, cls: u32) -> bool {
    let s = slot(ea_mode(op), ea_reg(op));
    s >= 0 && ((cls >> s) & 1) == 1
}

pub fn build_table<B: Bus>(model: CpuModel) -> Vec<Handler<B>> {
    let mut t: Vec<Handler<B>> = vec![illegal::<B> as Handler<B>; 65536];
    let imm: [Option<Handler<B>>; 7] = [
        Some(imm_op::<B, 0>),
        Some(imm_op::<B, 1>),
        Some(imm_op::<B, 2>),
        Some(imm_op::<B, 3>),
        None,
        Some(imm_op::<B, 5>),
        Some(imm_op::<B, 6>),
    ];
    let bit_dyn: [Handler<B>; 4] = [bit_op::<B, 0, false>, bit_op::<B, 1, false>, bit_op::<B, 2, false>, bit_op::<B, 3, false>];
    let bit_imm: [Handler<B>; 4] = [bit_op::<B, 0, true>, bit_op::<B, 1, true>, bit_op::<B, 2, true>, bit_op::<B, 3, true>];
    let unaries: [Handler<B>; 4] = [unary::<B, 0>, unary::<B, 1>, unary::<B, 2>, unary::<B, 3>];
    let ccr_ops: [Handler<B>; 3] = [imm_to_ccr::<B, 0>, imm_to_ccr::<B, 1>, imm_to_ccr::<B, 2>];
    let sr_ops: [Handler<B>; 3] = [imm_to_sr::<B, 0>, imm_to_sr::<B, 1>, imm_to_sr::<B, 2>];

    for op in 0u32..65536 {
        let mut h: Handler<B> = illegal::<B>;
        let line = op >> 12;
        let sz = szf(op);
        let mode = ea_mode(op);
        match line {
            0x0 => {
                if op & 0x100 != 0 {
                    if mode == 1 {
                        h = movep::<B>;
                    } else {
                        let k = ((op >> 6) & 3) as usize;
                        if ea_ok(op, if k == 0 { ea::DATA } else { ea::DATA_ALT }) {
                            h = bit_dyn[k];
                        }
                    }
                } else {
                    let kind = (op >> 9) & 7;
                    if kind == 4 {
                        let k = ((op >> 6) & 3) as usize;
                        if ea_ok(op, if k == 0 { ea::DATA & !(1 << 11) } else { ea::DATA_ALT }) {
                            h = bit_imm[k];
                        }
                    } else if kind == 7 || sz == 3 {
                    } else if (op & 0x3f) == 0x3c && (kind == 0 || kind == 1 || kind == 5) {
                        let k = if kind == 0 {
                            0
                        } else if kind == 1 {
                            1
                        } else {
                            2
                        };
                        if sz == 0 {
                            h = ccr_ops[k];
                        } else if sz == 1 {
                            h = sr_ops[k];
                        }
                    } else {
                        let cls = if kind == 6 && model >= CpuModel::M68020 { ea::DATA & !(1 << 11) } else { ea::DATA_ALT };
                        if ea_ok(op, cls) {
                            h = imm[kind as usize].expect("immediate kind");
                        }
                    }
                }
            }
            0x1..=0x3 => {
                let dmode = (op >> 6) & 7;
                let dreg = reg9(op);
                if ea_ok(op, if line == 1 { ea::DATA } else { ea::ALL }) {
                    if dmode == 1 {
                        if line != 1 {
                            h = movea::<B>;
                        }
                    } else {
                        let s = slot(dmode, dreg);
                        if s >= 0 && ((ea::DATA_ALT >> s) & 1) != 0 {
                            h = move_op::<B>;
                        }
                    }
                }
            }
            0x4 => h = decode4::<B>(op, model, &unaries),
            0x5 => {
                if sz == 3 {
                    if mode == 1 {
                        h = dbcc::<B>;
                    } else if ea_ok(op, ea::DATA_ALT) {
                        h = scc::<B>;
                    }
                } else if if mode == 1 { sz != 0 } else { ea_ok(op, ea::ALT) } {
                    h = if op & 0x100 != 0 { addq_subq::<B, true> } else { addq_subq::<B, false> };
                }
            }
            0x6 => h = bcc::<B>,
            0x7 => {
                if op & 0x100 == 0 {
                    h = moveq::<B>;
                }
            }
            0x8 | 0xc => {
                let opm = (op >> 6) & 7;
                if opm == 3 {
                    if ea_ok(op, ea::DATA) {
                        h = if line == 8 { divu::<B> } else { mulu::<B> };
                    }
                } else if opm == 7 {
                    if ea_ok(op, ea::DATA) {
                        h = if line == 8 { divs::<B> } else { muls::<B> };
                    }
                } else if opm == 4 && mode <= 1 {
                    h = if line == 8 { abcd_sbcd::<B, true> } else { abcd_sbcd::<B, false> };
                } else if line == 0xc && (opm == 5 || opm == 6) && mode <= 1 {
                    if opm == 5 || (opm == 6 && mode == 1) {
                        h = exg::<B>;
                    }
                } else if opm < 3 {
                    if ea_ok(op, ea::DATA) {
                        h = if line == 8 { alu::<B, K_OR> } else { alu::<B, K_AND> };
                    }
                } else if ea_ok(op, ea::MEM_ALT) {
                    h = if line == 8 { alu::<B, K_OR> } else { alu::<B, K_AND> };
                }
            }
            0x9 | 0xd => {
                let opm = (op >> 6) & 7;
                if opm == 3 || opm == 7 {
                    if ea_ok(op, ea::ALL) {
                        h = if line == 9 { adda_suba::<B, K_SUB> } else { adda_suba::<B, K_ADD> };
                    }
                } else if opm < 3 {
                    if ea_ok(op, ea::ALL) && !(sz == 0 && mode == 1) {
                        h = if line == 9 { alu::<B, K_SUB> } else { alu::<B, K_ADD> };
                    }
                } else if mode <= 1 {
                    h = if line == 9 { addx_subx::<B, true> } else { addx_subx::<B, false> };
                } else if ea_ok(op, ea::MEM_ALT) {
                    h = if line == 9 { alu::<B, K_SUB> } else { alu::<B, K_ADD> };
                }
            }
            0xa => h = line_a::<B>,
            0xb => {
                let opm = (op >> 6) & 7;
                if opm == 3 || opm == 7 {
                    if ea_ok(op, ea::ALL) {
                        h = adda_suba::<B, K_CMP>;
                    }
                } else if opm < 3 {
                    if ea_ok(op, ea::ALL) && !(sz == 0 && mode == 1) {
                        h = alu::<B, K_CMP>;
                    }
                } else if mode == 1 {
                    h = cmpm::<B>;
                } else if ea_ok(op, ea::DATA_ALT) {
                    h = alu::<B, K_EOR>;
                }
            }
            0xe => {
                if sz == 3 {
                    if op & 0x800 == 0 && ea_ok(op, ea::MEM_ALT) {
                        h = shift_mem::<B>;
                    }
                } else {
                    h = shift_reg::<B>;
                }
            }
            _ => h = line_f::<B>,
        }
        t[op as usize] = h;
    }
    t
}

fn decode4<B: Bus>(op: u32, _model: CpuModel, unaries: &[Handler<B>; 4]) -> Handler<B> {
    let sz = szf(op);
    let mode = ea_mode(op);
    let ill: Handler<B> = illegal::<B>;
    if op & 0x100 != 0 {
        if (op & 0x1c0) == 0x1c0 {
            return if ea_ok(op, ea::CTL) { lea::<B> } else { ill };
        }
        if (op & 0x1c0) == 0x180 {
            return if ea_ok(op, ea::DATA) { chk::<B> } else { ill };
        }
        return ill;
    }
    match (op >> 8) & 0xf {
        0x0 => {
            if sz == 3 {
                if ea_ok(op, ea::DATA_ALT) { move_from_sr::<B> } else { ill }
            } else if ea_ok(op, ea::DATA_ALT) {
                unaries[0]
            } else {
                ill
            }
        }
        0x2 => {
            if sz == 3 {
                ill
            } else if ea_ok(op, ea::DATA_ALT) {
                unaries[1]
            } else {
                ill
            }
        }
        0x4 => {
            if sz == 3 {
                if ea_ok(op, ea::DATA) { move_to_ccr::<B> } else { ill }
            } else if ea_ok(op, ea::DATA_ALT) {
                unaries[2]
            } else {
                ill
            }
        }
        0x6 => {
            if sz == 3 {
                if ea_ok(op, ea::DATA) { move_to_sr::<B> } else { ill }
            } else if ea_ok(op, ea::DATA_ALT) {
                unaries[3]
            } else {
                ill
            }
        }
        0x8 => {
            if sz == 0 {
                return if ea_ok(op, ea::DATA_ALT) { nbcd::<B> } else { ill };
            }
            if sz == 1 {
                return if mode == 0 {
                    swap::<B>
                } else if ea_ok(op, ea::CTL) {
                    pea::<B>
                } else {
                    ill
                };
            }
            if mode == 0 {
                return ext::<B>;
            }
            if mode == 4 || ea_ok(op, ea::CTL_ALT) { movem_to_mem::<B> } else { ill }
        }
        0xa => {
            if op == 0x4afc {
                return ill;
            }
            if sz == 3 {
                return if ea_ok(op, ea::DATA_ALT) { tas::<B> } else { ill };
            }
            if ea_ok(op, ea::DATA_ALT) { tst::<B> } else { ill }
        }
        0xc => {
            if sz >= 2 {
                return if mode == 3 || ea_ok(op, ea::CTL) { movem_to_reg::<B> } else { ill };
            }
            ill
        }
        0xe => {
            if sz == 1 {
                let lo = op & 0x3f;
                if lo < 0x10 {
                    return trap::<B>;
                }
                if lo < 0x18 {
                    return link::<B>;
                }
                if lo < 0x20 {
                    return unlk::<B>;
                }
                if lo < 0x30 {
                    return move_usp::<B>;
                }
                return match op {
                    0x4e70 => reset_op::<B>,
                    0x4e71 => nop::<B>,
                    0x4e72 => stop::<B>,
                    0x4e73 => rte::<B>,
                    0x4e75 => rts::<B>,
                    0x4e76 => trapv::<B>,
                    0x4e77 => rtr::<B>,
                    _ => ill,
                };
            }
            if sz == 2 {
                return if ea_ok(op, ea::CTL) { jsr::<B> } else { ill };
            }
            if sz == 3 {
                return if ea_ok(op, ea::CTL) { jmp::<B> } else { ill };
            }
            ill
        }
        _ => ill,
    }
}
