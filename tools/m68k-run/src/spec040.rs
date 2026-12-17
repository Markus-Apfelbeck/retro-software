//! Specialised 68040 handlers (`FamilyOptions::specialised`, default off).
//!
//! The interpreter is instruction-bound on the Pi 5 (IPC 2.4–2.6, ~700 host instructions per
//! 68040 instruction, LESSONS-v68040 §51), and much of that is decided per instruction although
//! the opcode already fixes it: the addressing-mode switches of `read_ea` / `ea_addr` and the size
//! switches. A specialised handler is a reference handler's own body with the source and
//! destination modes and the size as constants, so the compiler folds those switches away. It
//! makes the same calls in the same order (bus accesses, clock ticks, fault points, the restart
//! checkpoint), so it is exact by construction; the lockstep test (tests/spec040.rs) checks it
//! instruction by instruction against the reference handlers, and its mutations prove that the
//! lockstep catches a wrong size, mode or flag.
//!
//! Modes as constants: 0 Dn, 1 An, 2 (An), 3 (An)+, 4 -(An), 5 d16(An), 6 d8(An,Xn), and for
//! mode 7 the register field as well: 7 abs.W, 8 abs.L, 9 d16(PC), 10 d8(PC,Xn), 11 #imm.

use crate::cpu::{sext16, sext8, Bus, M68k, R, SIZE_MASK};
use crate::family_ops::{move68k, reg9, reg_of, MOVE_SIZE};
use crate::ops::{add, alu_calc, cond_inl, ea, ea_ok, logic_flags, slot, sub, Handler, K_ADD, K_AND, K_CMP, K_OR, K_SUB};

/// The deliberate errors `install_mutated` knows (tests: the lockstep must catch every one).
/// 1: MOVE.L installed as a word move; 2: MOVE.L Dn,-(An) without its flags; 3: the destination
/// mode -(An) taken as (An); 4: MOVEA.W without its sign extension; 5: BNE.B tests the condition of
/// BEQ; 6: DBcc's displacement taken from the extension word's address instead of the opcode's;
/// 7: CMP.L <ea>,Dn writes the difference to Dn; 8: TST.B tests a word; 9: ADDA.W without its sign
/// extension; 10: JSR stacks the address after the return address; 11: ANDI to Dn computes OR.
pub const MUTATIONS: u8 = 11;

/// The mode constant of an effective-address field (mode 7: 7 + the register field).
pub const fn mode_k(mode: u32, reg: u32) -> u32 {
    if mode == 7 {
        7 + reg
    } else {
        mode
    }
}

/// `M68k::read_ea` for a family core, the mode and size constant (`reg`: the register field;
/// for mode 7 it is part of the constant).
#[inline(always)]
fn read_ea_k<B: Bus, const M: u32, const SZ: u32>(c: &mut M68k<B>, reg: u32) -> R<u32> {
    match M {
        0 => Ok(c.r[reg as usize] & SIZE_MASK[SZ as usize]),
        1 => Ok(c.r[8 + reg as usize] & SIZE_MASK[SZ as usize]),
        11 => {
            if SZ == 2 {
                return c.ext32();
            }
            let w = c.ext()?;
            Ok(if SZ == 0 { w & 0xff } else { w })
        }
        _ => {
            let a = ea_addr_k::<B, M, SZ>(c, reg, 2)?;
            read_sized_k::<B, SZ>(c, a)
        }
    }
}

/// `M68k::ea_addr` for a family core (`fam_ea_addr`), the mode and size constant.
#[inline(always)]
fn ea_addr_k<B: Bus, const M: u32, const SZ: u32>(c: &mut M68k<B>, reg: u32, pd_cost: u32) -> R<u32> {
    if M >= 7 {
        c.fam_ea_addr_inl(7, M - 7, SZ, pd_cost)
    } else {
        c.fam_ea_addr_inl(M, reg, SZ, pd_cost)
    }
}

#[inline(always)]
fn read_sized_k<B: Bus, const SZ: u32>(c: &mut M68k<B>, a: u32) -> R<u32> {
    match SZ {
        0 => c.read8(a),
        1 => c.read16(a),
        _ => c.read32(a),
    }
}

#[inline(always)]
fn write_sized_k<B: Bus, const SZ: u32>(c: &mut M68k<B>, a: u32, v: u32) -> R<()> {
    match SZ {
        0 => c.write8(a, v),
        1 => c.write16(a, v),
        _ => c.write32(a, v),
    }
}

/// family_ops `move_op` with constant modes and size (`DM` 0 or a memory mode: MOVEA is its own
/// handler). FLAGS false only under mutation 2.
fn move_k<B: Bus, const SM: u32, const DM: u32, const SZ: u32, const FLAGS: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let val = read_ea_k::<B, SM, SZ>(c, reg_of(op))?;
    let dr = reg9(op);
    if DM == 0 {
        if FLAGS {
            logic_flags(c, val, SZ);
        }
        c.prefetch()?;
        c.set_d(dr as usize, val, SZ);
        return Ok(());
    }
    // The destination address first: the CCR may only change after an instruction's last read.
    let a = ea_addr_k::<B, DM, SZ>(c, dr, 0)?;
    if FLAGS {
        logic_flags(c, val, SZ);
    }
    write_sized_k::<B, SZ>(c, a, val)?;
    c.prefetch()
}

/// ops `movea` with constant source mode and size (MOVEA.W sign-extends; SEXT false only under
/// mutation 4).
fn movea_k<B: Bus, const SM: u32, const SZ: u32, const SEXT: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let val = read_ea_k::<B, SM, SZ>(c, reg_of(op))?;
    c.r[8 + reg9(op) as usize] = if SZ == 1 && SEXT { sext16(val) } else { val };
    c.prefetch()
}

/// family_ops `bcc` (Bcc / BRA / BSR) with a constant condition and displacement width (`W`: 0 the
/// 8-bit displacement in the opcode, 1 a 16-bit and 2 a 32-bit extension).
fn bcc_k<B: Bus, const CC: u32, const W: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let base = c.pc.wrapping_sub(2);
    if CC != 1 && !cond_inl(c, CC) {
        c.tick(4);
        for _ in 0..W {
            c.ext()?;
        }
        return c.prefetch();
    }
    let disp = match W {
        0 => sext8(op),
        1 => sext16(c.take_irc()?),
        _ => {
            let hi = c.ext()?;
            (hi << 16) | c.take_irc()?
        }
    };
    let next = if W == 0 { c.pc.wrapping_sub(2) } else { c.pc };
    c.tick(2);
    if CC == 1 {
        c.push32(next)?;
    }
    c.jump(base.wrapping_add(disp))
}

/// family_ops `dbcc` with a constant condition (`WRONG_BASE` true only under mutation 6).
fn dbcc_k<B: Bus, const CC: u32, const WRONG_BASE: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op) as usize;
    if cond_inl(c, CC) {
        c.tick(4);
        c.ext()?;
        return c.prefetch();
    }
    let cnt = c.r[reg].wrapping_sub(1) & 0xffff;
    c.set_d(reg, cnt, 1);
    c.tick(2);
    if cnt != 0xffff {
        let base = if WRONG_BASE { c.pc } else { c.pc.wrapping_sub(2) };
        let d = sext16(c.take_irc()?);
        return c.jump(base.wrapping_add(d));
    }
    c.tick(4);
    c.ext()?;
    c.prefetch()
}

/// The specialised Bcc / BRA / BSR for (condition, displacement width).
fn bcc_for<B: Bus>(cc: u32, w: u32) -> Option<Handler<B>> {
    macro_rules! widths {
        ($cc:literal) => {
            match w {
                0 => Some(bcc_k::<B, $cc, 0>),
                1 => Some(bcc_k::<B, $cc, 1>),
                _ => Some(bcc_k::<B, $cc, 2>),
            }
        };
    }
    match cc {
        0 => widths!(0),
        1 => widths!(1),
        2 => widths!(2),
        3 => widths!(3),
        4 => widths!(4),
        5 => widths!(5),
        6 => widths!(6),
        7 => widths!(7),
        8 => widths!(8),
        9 => widths!(9),
        10 => widths!(10),
        11 => widths!(11),
        12 => widths!(12),
        13 => widths!(13),
        14 => widths!(14),
        _ => widths!(15),
    }
}

/// The specialised DBcc for a condition (`wrong_base`: mutation 6).
fn dbcc_for<B: Bus>(cc: u32, wrong_base: bool) -> Option<Handler<B>> {
    macro_rules! conds {
        ($($cc:literal)*) => {
            match (cc, wrong_base) {
                $(($cc, false) => Some(dbcc_k::<B, $cc, false>), ($cc, true) => Some(dbcc_k::<B, $cc, true>),)*
                _ => None,
            }
        };
    }
    conds!(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15)
}

// The generator: a cartesian product over the constants, each arm instantiating its handlers.
// Batch 2 (MOVE / MOVEA, 33.7 % of the busy phase's interpreted instructions): the source
// modes Dn, An, (An), (An)+, -(An), d16(An), d8(An,Xn), abs.L and #imm; MOVE's destinations Dn,
// (An), (An)+, -(An) and d16(An); every size.

/// The specialised MOVE for (source mode, destination mode, size), if the batches have one.
fn move_for<B: Bus>(sm: u32, dm: u32, sz: u32) -> Option<Handler<B>> {
    match sm {
        0 => move_dm::<B, 0>(dm, sz),
        1 => move_dm::<B, 1>(dm, sz),
        2 => move_dm::<B, 2>(dm, sz),
        3 => move_dm::<B, 3>(dm, sz),
        4 => move_dm::<B, 4>(dm, sz),
        5 => move_dm::<B, 5>(dm, sz),
        6 => move_dm::<B, 6>(dm, sz),
        8 => move_dm::<B, 8>(dm, sz),
        11 => move_dm::<B, 11>(dm, sz),
        _ => None,
    }
}
fn move_dm<B: Bus, const SM: u32>(dm: u32, sz: u32) -> Option<Handler<B>> {
    match dm {
        0 => move_sz::<B, SM, 0>(sz),
        2 => move_sz::<B, SM, 2>(sz),
        3 => move_sz::<B, SM, 3>(sz),
        4 => move_sz::<B, SM, 4>(sz),
        5 => move_sz::<B, SM, 5>(sz),
        _ => None,
    }
}
fn move_sz<B: Bus, const SM: u32, const DM: u32>(sz: u32) -> Option<Handler<B>> {
    match sz {
        0 => Some(move_k::<B, SM, DM, 0, true>),
        1 => Some(move_k::<B, SM, DM, 1, true>),
        2 => Some(move_k::<B, SM, DM, 2, true>),
        _ => None,
    }
}
/// The specialised MOVEA for (source mode, size), if the batches have one.
fn movea_for<B: Bus>(sm: u32, sz: u32, sext: bool) -> Option<Handler<B>> {
    macro_rules! sizes {
        ($sm:literal) => {
            match (sz, sext) {
                (1, true) => Some(movea_k::<B, $sm, 1, true>),
                (1, false) => Some(movea_k::<B, $sm, 1, false>),
                (2, _) => Some(movea_k::<B, $sm, 2, true>),
                _ => None,
            }
        };
    }
    match sm {
        0 => sizes!(0),
        1 => sizes!(1),
        2 => sizes!(2),
        3 => sizes!(3),
        4 => sizes!(4),
        5 => sizes!(5),
        6 => sizes!(6),
        8 => sizes!(8),
        11 => sizes!(11),
        _ => None,
    }
}

// ---- batch 4: ALU register forms and the top line-4 / line-5 forms ----------------------------

/// ops `alu` in the <ea>,Dn direction (OR / AND / SUB / ADD / CMP) with constant kind, source mode
/// and size.
fn alu_k<B: Bus, const KIND: u32, const SM: u32, const SZ: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let dn = reg9(op) as usize;
    let s = read_ea_k::<B, SM, SZ>(c, reg_of(op))?;
    let d = c.r[dn] & SIZE_MASK[SZ as usize];
    let r = alu_calc::<B, KIND>(c, d, s, SZ);
    if SZ == 2 {
        c.tick(if KIND == K_CMP {
            2
        } else if reg_or_imm(SM) {
            4
        } else {
            2
        });
    }
    c.prefetch()?;
    if KIND != K_CMP {
        c.set_d(dn, r, SZ);
    }
    Ok(())
}

/// ops `is_reg_or_imm` for a mode constant.
const fn reg_or_imm(m: u32) -> bool {
    m <= 1 || m == 11
}

/// ops `adda_suba` (ADDA / SUBA / CMPA) with constant kind, source mode and size (1 .W, 2 .L;
/// `SEXT` false only under mutation 9).
fn adda_k<B: Bus, const KIND: u32, const SM: u32, const SZ: u32, const SEXT: bool>(c: &mut M68k<B>, op: u32) -> R<()> {
    let mut s = read_ea_k::<B, SM, SZ>(c, reg_of(op))?;
    if SZ == 1 && SEXT {
        s = sext16(s);
    }
    let an = 8 + reg9(op) as usize;
    let d = c.r[an];
    if KIND == K_CMP {
        sub(c, d, s, 2, false, false);
        c.tick(2);
    } else {
        c.r[an] = if KIND == K_ADD { d.wrapping_add(s) } else { d.wrapping_sub(s) };
        c.tick(if SZ != 2 || reg_or_imm(SM) { 4 } else { 2 });
    }
    c.prefetch()
}

/// ops `addq_subq` with constant direction, destination mode and size.
fn addq_k<B: Bus, const IS_SUB: bool, const DM: u32, const SZ: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op);
    let q = match reg9(op) {
        0 => 8,
        n => n,
    };
    if DM == 1 {
        let a = c.r[8 + reg as usize];
        c.r[8 + reg as usize] = if IS_SUB { a.wrapping_sub(q) } else { a.wrapping_add(q) };
        c.tick(4);
        return c.prefetch();
    }
    if DM == 0 {
        let d = c.r[reg as usize] & SIZE_MASK[SZ as usize];
        let r = if IS_SUB { sub(c, d, q, SZ, false, true) } else { add(c, d, q, SZ, false) };
        if SZ == 2 {
            c.tick(4);
        }
        c.prefetch()?;
        c.set_d(reg as usize, r, SZ);
        return Ok(());
    }
    let a = ea_addr_k::<B, DM, SZ>(c, reg, 2)?;
    let d = read_sized_k::<B, SZ>(c, a)?;
    let r = if IS_SUB { sub(c, d, q, SZ, false, true) } else { add(c, d, q, SZ, false) };
    c.prefetch()?;
    write_sized_k::<B, SZ>(c, a, r)
}

/// ops `tst` with constant source mode and size.
fn tst_k<B: Bus, const SM: u32, const SZ: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let val = read_ea_k::<B, SM, SZ>(c, reg_of(op))?;
    logic_flags(c, val, SZ);
    c.prefetch()
}

/// family_ops `clr` with constant destination mode and size.
fn clr_k<B: Bus, const DM: u32, const SZ: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op);
    if DM == 0 {
        c.n = 0;
        c.z = 1;
        c.v = 0;
        c.c = 0;
        c.prefetch()?;
        c.set_d(reg as usize, 0, SZ);
        return Ok(());
    }
    let a = ea_addr_k::<B, DM, SZ>(c, reg, 2)?;
    c.n = 0;
    c.z = 1;
    c.v = 0;
    c.c = 0;
    write_sized_k::<B, SZ>(c, a, 0)?;
    c.prefetch()
}

/// ops `lea` with a constant (control) source mode.
fn lea_k<B: Bus, const SM: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let a = ea_addr_k::<B, SM, 2>(c, reg_of(op), 2)?;
    if SM == 6 || SM == 10 {
        c.tick(2);
    }
    c.r[8 + reg9(op) as usize] = a;
    c.prefetch()
}

/// ops `pea` with a constant (control) source mode.
fn pea_k<B: Bus, const SM: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let a = ea_addr_k::<B, SM, 2>(c, reg_of(op), 2)?;
    if SM == 6 || SM == 10 {
        c.tick(2);
    }
    if SM == 7 || SM == 8 {
        c.prefetch()?;
        return c.push32(a);
    }
    c.push32(a)?;
    c.prefetch()
}

/// One arm per listed constant: `$K` is the constant in `$body`.
macro_rules! by_const {
    ($v:expr, $K:ident, [$($k:literal)*], $body:expr) => {
        match $v {
            $($k => {
                const $K: u32 = $k;
                $body
            })*
            _ => None,
        }
    };
}

/// Every source mode constant (0 Dn … 11 #imm).
macro_rules! all_modes {
    ($v:expr, $K:ident, $body:expr) => {
        by_const!($v, $K, [0 1 2 3 4 5 6 7 8 9 10 11], $body)
    };
}

fn alu_for<B: Bus>(kind: u32, sm: u32, sz: u32) -> Option<Handler<B>> {
    by_const!(kind, KIND, [0 1 2 3 4], all_modes!(sm, SM, by_const!(sz, SZ, [0 1 2], Some(alu_k::<B, KIND, SM, SZ> as Handler<B>))))
}
fn adda_for<B: Bus>(kind: u32, sm: u32, sz: u32, sext: bool) -> Option<Handler<B>> {
    by_const!(kind, KIND, [2 3 4], all_modes!(sm, SM, by_const!(sz, SZ, [1 2], Some(if sext { adda_k::<B, KIND, SM, SZ, true> as Handler<B> } else { adda_k::<B, KIND, SM, SZ, false> }))))
}
fn addq_for<B: Bus>(is_sub: bool, dm: u32, sz: u32) -> Option<Handler<B>> {
    by_const!(dm, DM, [0 1 2 3 4 5 6 7 8], by_const!(sz, SZ, [0 1 2], Some(if is_sub { addq_k::<B, true, DM, SZ> as Handler<B> } else { addq_k::<B, false, DM, SZ> })))
}
fn tst_for<B: Bus>(sm: u32, sz: u32) -> Option<Handler<B>> {
    all_modes!(sm, SM, by_const!(sz, SZ, [0 1 2], Some(tst_k::<B, SM, SZ> as Handler<B>)))
}
fn clr_for<B: Bus>(dm: u32, sz: u32) -> Option<Handler<B>> {
    by_const!(dm, DM, [0 2 3 4 5 6 7 8], by_const!(sz, SZ, [0 1 2], Some(clr_k::<B, DM, SZ> as Handler<B>)))
}
fn lea_for<B: Bus>(sm: u32) -> Option<Handler<B>> {
    by_const!(sm, SM, [2 5 6 7 8 9 10], Some(lea_k::<B, SM> as Handler<B>))
}
fn pea_for<B: Bus>(sm: u32) -> Option<Handler<B>> {
    by_const!(sm, SM, [2 5 6 7 8 9 10], Some(pea_k::<B, SM> as Handler<B>))
}

/// Batch 4: the ALU <ea>,Dn forms, ADDA / SUBA / CMPA, ADDQ / SUBQ, TST, CLR, LEA and PEA, with the
/// decode predicates of ops `build_table` / family_ops `install_family_ops` for these slots.
fn batch4<B: Bus>(op: u32, mutate: u8) -> Option<Handler<B>> {
    let line = op >> 12;
    let (mode, reg) = ((op >> 3) & 7, op & 7);
    let m = mode_k(mode, reg);
    let sz = (op >> 6) & 3;
    let opm = (op >> 6) & 7;
    match line {
        0x8 | 0xc if opm < 3 && ea_ok(op, ea::DATA) => alu_for::<B>(if line == 8 { K_OR } else { K_AND }, m, opm),
        0x9 | 0xb | 0xd if (opm == 3 || opm == 7) && ea_ok(op, ea::ALL) => {
            let kind = match line {
                0x9 => K_SUB,
                0xb => K_CMP,
                _ => K_ADD,
            };
            adda_for::<B>(kind, m, if opm == 3 { 1 } else { 2 }, !(mutate == 9 && kind == K_ADD))
        }
        0x9 | 0xb | 0xd if opm < 3 && ea_ok(op, ea::ALL) && !(opm == 0 && mode == 1) => {
            let kind = match line {
                0x9 => K_SUB,
                0xb => K_CMP,
                _ => K_ADD,
            };
            let kind = if mutate == 7 && kind == K_CMP && opm == 2 { K_SUB } else { kind };
            alu_for::<B>(kind, m, opm)
        }
        0x5 if sz != 3 && if mode == 1 { sz != 0 } else { ea_ok(op, ea::ALT) } => addq_for::<B>(op & 0x100 != 0, m, sz),
        0x4 => {
            if (op & 0xff00) == 0x4a00 && sz != 3 && slot(mode, reg) >= 0 && !(mode == 1 && sz == 0) {
                tst_for::<B>(m, if mutate == 8 && sz == 0 { 1 } else { sz })
            } else if (op & 0xff00) == 0x4200 && sz != 3 && ea_ok(op, ea::DATA_ALT) {
                clr_for::<B>(m, sz)
            } else if (op & 0xf1c0) == 0x41c0 && ea_ok(op, ea::CTL) {
                lea_for::<B>(m)
            } else if (op & 0xffc0) == 0x4840 && ea_ok(op, ea::CTL) {
                pea_for::<B>(m)
            } else {
                None
            }
        }
        _ => None,
    }
}


// ---- batch 5: JSR / JMP, the immediate group, BTST / BCHG / BCLR / BSET -----------------------

/// family_ops `jmp` with a constant (control) mode.
fn jmp_k<B: Bus, const M: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    c.tick(2);
    let t = ea_addr_k::<B, M, 2>(c, reg_of(op), 2)?;
    c.jump(t)
}

/// family_ops `jsr` with a constant (control) mode (`OFF` 0; 2 only under mutation 10).
fn jsr_k<B: Bus, const M: u32, const OFF: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let target = ea_addr_k::<B, M, 2>(c, reg_of(op), 2)?;
    c.tick(2);
    let ret = c.pc.wrapping_sub(2).wrapping_add(OFF);
    c.push32(ret)?;
    c.jump(target)
}

/// ops `imm_op` (ORI / ANDI / SUBI / ADDI / EORI / CMPI) with constant kind, destination mode and
/// size.
fn imm_k<B: Bus, const KIND: u32, const DM: u32, const SZ: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op);
    let imm = if SZ == 2 {
        c.ext32()?
    } else if SZ == 0 {
        c.ext()? & 0xff
    } else {
        c.ext()?
    };
    let mut addr = 0;
    let d = if DM == 0 {
        c.r[reg as usize] & SIZE_MASK[SZ as usize]
    } else {
        addr = ea_addr_k::<B, DM, SZ>(c, reg, 2)?;
        read_sized_k::<B, SZ>(c, addr)?
    };
    let res = match KIND {
        0 => {
            let r = d | imm;
            logic_flags(c, r, SZ);
            r
        }
        1 => {
            let r = d & imm;
            logic_flags(c, r, SZ);
            r
        }
        2 => sub(c, d, imm, SZ, false, true),
        3 => add(c, d, imm, SZ, false),
        5 => {
            let r = d ^ imm;
            logic_flags(c, r, SZ);
            r
        }
        _ => {
            sub(c, d, imm, SZ, false, false);
            if DM == 0 && SZ == 2 {
                c.tick(2);
            }
            return c.prefetch();
        }
    };
    if DM == 0 {
        if SZ == 2 {
            c.tick(4);
        }
        c.prefetch()?;
        c.set_d(reg as usize, res, SZ);
        Ok(())
    } else {
        c.prefetch()?;
        write_sized_k::<B, SZ>(c, addr, res)
    }
}

/// ops `bit_op` (BTST / BCHG / BCLR / BSET, the bit number in a register or immediate) with
/// constant kind and mode.
fn bit_k<B: Bus, const KIND: u32, const IMM: bool, const M: u32>(c: &mut M68k<B>, op: u32) -> R<()> {
    let reg = reg_of(op);
    let mut bit = if IMM { c.ext()? & 0xff } else { c.r[reg9(op) as usize] };
    if M == 0 {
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
    if M == 11 {
        // BTST Dn,#imm
        let v = c.ext()? & 0xff;
        c.z = if (v >> bit) & 1 != 0 { 0 } else { 1 };
        c.tick(2);
        return c.prefetch();
    }
    let addr = ea_addr_k::<B, M, 0>(c, reg, 2)?;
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

fn jmp_for<B: Bus>(m: u32) -> Option<Handler<B>> {
    by_const!(m, M, [2 5 6 7 8 9 10], Some(jmp_k::<B, M> as Handler<B>))
}
fn jsr_for<B: Bus>(m: u32, off: bool) -> Option<Handler<B>> {
    by_const!(m, M, [2 5 6 7 8 9 10], Some(if off { jsr_k::<B, M, 2> as Handler<B> } else { jsr_k::<B, M, 0> }))
}
fn imm_for<B: Bus>(kind: u32, dm: u32, sz: u32) -> Option<Handler<B>> {
    by_const!(kind, KIND, [0 1 2 3 5 6], all_modes!(dm, DM, by_const!(sz, SZ, [0 1 2], Some(imm_k::<B, KIND, DM, SZ> as Handler<B>))))
}
fn bit_for<B: Bus>(kind: u32, imm: bool, m: u32) -> Option<Handler<B>> {
    by_const!(kind, KIND, [0 1 2 3], all_modes!(m, M, Some(if imm { bit_k::<B, KIND, true, M> as Handler<B> } else { bit_k::<B, KIND, false, M> })))
}

/// Batch 5: JSR / JMP, the immediate group and the bit operations, with the decode predicates of
/// ops `build_table` / family_ops `install_family_ops` for these slots.
fn batch5<B: Bus>(op: u32, mutate: u8) -> Option<Handler<B>> {
    let (mode, reg) = ((op >> 3) & 7, op & 7);
    let m = mode_k(mode, reg);
    if (op & 0xffc0) == 0x4e80 && ea_ok(op, ea::CTL) {
        return jsr_for::<B>(m, mutate == 10);
    }
    if (op & 0xffc0) == 0x4ec0 && ea_ok(op, ea::CTL) {
        return jmp_for::<B>(m);
    }
    if op >> 12 != 0 {
        return None;
    }
    let k = (op >> 6) & 3;
    if op & 0x100 != 0 {
        // BTST / BCHG / BCLR / BSET Dn,<ea> (mode 1 is MOVEP)
        if mode != 1 && ea_ok(op, if k == 0 { ea::DATA } else { ea::DATA_ALT }) {
            return bit_for::<B>(k, false, m);
        }
        return None;
    }
    let kind = (op >> 9) & 7;
    if kind == 4 {
        if ea_ok(op, if k == 0 { ea::DATA & !(1 << 11) } else { ea::DATA_ALT }) {
            return bit_for::<B>(k, true, m);
        }
        return None;
    }
    if kind == 7 || k == 3 || ((op & 0x3f) == 0x3c && (kind == 0 || kind == 1 || kind == 5)) {
        return None;
    }
    // (the 68040: CMPI takes the PC-relative modes too)
    if !ea_ok(op, if kind == 6 { ea::DATA & !(1 << 11) } else { ea::DATA_ALT }) {
        return None;
    }
    let kind = if mutate == 11 && kind == 1 && mode == 0 { 0 } else { kind };
    imm_for::<B>(kind, m, k)
}

/// Whether the batches specialise opcode `op` (the lockstep's programs favour these).
pub fn covers(op: u32) -> bool {
    specialised::<crate::guestram::GuestRamBus>(op, 0).is_some()
}

/// The specialised handler for `op` (with mutation `mutate`), if the batches have one.
fn specialised<B: Bus>(op: u32, mutate: u8) -> Option<Handler<B>> {
    if let Some(h) = batch4::<B>(op, mutate) {
        return Some(h);
    }
    if let Some(h) = batch5::<B>(op, mutate) {
        return Some(h);
    }
    let line = op >> 12;
    if line == 6 {
        // Batch 3: every Bcc / BRA / BSR (family_ops installs `bcc` on the whole line)
        let (cc, d) = ((op >> 8) & 15, op & 0xff);
        let w = match d {
            0 => 1,
            0xff => 2,
            _ => 0,
        };
        let cc = if mutate == 5 && cc == 6 && w == 0 { 7 } else { cc };
        return bcc_for::<B>(cc, w);
    }
    if (op & 0xf0f8) == 0x50c8 {
        // Batch 3: DBcc (family_ops' predicate)
        return dbcc_for::<B>((op >> 8) & 15, mutate == 6);
    }
    if !(1..=3).contains(&line) {
        return None;
    }
    let (sm, dmode, sz) = (mode_k((op >> 3) & 7, op & 7), (op >> 6) & 7, MOVE_SIZE[line as usize]);
    if dmode == 1 {
        // MOVEA (ops' 68000 table entry, unchanged by the family): .W and .L, every source
        if line == 1 || !ea_ok(op, ea::ALL) {
            return None;
        }
        return movea_for::<B>(sm, sz, mutate != 4);
    }
    if !move68k(op) {
        return None;
    }
    let dm = mode_k(dmode, reg9(op));
    let h = move_for::<B>(sm, dm, sz)?;
    Some(match mutate {
        1 if sz == 2 => move_for::<B>(sm, dm, 1).unwrap_or(h),
        2 if (sm, dm, sz) == (0, 4, 2) => move_k::<B, 0, 4, 2, false>,
        3 if dm == 4 => move_for::<B>(sm, 2, sz).unwrap_or(h),
        _ => h,
    })
}

/// Replaces the handlers of the specialised opcodes in a 68040 family table (after
/// `install_family_ops`: the same opcodes keep the same semantics).
pub fn install<B: Bus>(t: &mut [Handler<B>]) {
    install_with(t, 0);
}
/// `install` on a built core, with mutation `mutate` (0: none; tests).
pub fn install_mutated<B: Bus>(c: &mut M68k<B>, mutate: u8) {
    install_with(&mut c.table, mutate);
}
fn install_with<B: Bus>(t: &mut [Handler<B>], mutate: u8) {
    for op in 0u32..65536 {
        if let Some(h) = specialised::<B>(op, mutate) {
            t[op as usize] = h;
        }
    }
}

#[cfg(test)]
mod tests {
    use crate::guestram::{GuestRam, GuestRamBus};
    use crate::{CpuModel, FamilyOptions, M68k};

    /// Off by default (project decision 28 Nov 2026): a default 68040 core's table is the
    /// reference table in every slot; the option and `set_specialised(true)` install the
    /// specialised handlers in every specialised slot.
    #[test]
    fn the_specialised_handlers_are_off_by_default_and_the_switch_installs_them() {
        let core = |o: FamilyOptions| M68k::new_family(GuestRamBus { ram: GuestRam::new(0x10000, false) }, CpuModel::M68040, o);
        let d = core(FamilyOptions::default());
        let r = core(FamilyOptions { specialised: false, ..FamilyOptions::default() });
        let s = core(FamilyOptions { specialised: true, ..FamilyOptions::default() });
        let mut t = core(FamilyOptions::default());
        t.set_specialised(true);
        let (mut differ, mut covered) = (0, 0);
        for op in 0..65536u32 {
            let i = op as usize;
            assert_eq!(d.table[i] as usize, r.table[i] as usize, "op {op:04x}");
            assert_eq!(t.table[i] as usize, s.table[i] as usize, "op {op:04x}");
            if super::covers(op) {
                covered += 1;
                differ += (s.table[i] as usize != r.table[i] as usize) as usize;
            }
        }
        assert!(covered > 20_000 && differ == covered, "{differ} of {covered} specialised slots hold a specialised handler");
    }
}
