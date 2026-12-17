//! The MC68010 proper (): what the 68010 adds to the 68000 core beyond
//! the format/vector word, which the TypeScript model (chip.m68k 1.1.4) and this port did
//! not have. Native-first: there is no TS twin, so each behaviour names its page of Motorola's
//! *MC68010/MC68012 16-/32-Bit Virtual Memory Microprocessors* data sheet (May 1985; "DS" below, its
//! own page numbers "n-m"), held as `ds90.collection.board-chip-datasheets`, and of AR209 *Virtual
//! Memory and the MC68010* (1983).
//!
//! - **MOVEC** (SFC, DFC, USP, VBR; DS 2-2, 3-2, Table 3-1) and **MOVES** (DS 3-2; the read uses
//!   SFC, the write DFC); both privileged (DS 5-11). Any other control register number takes the
//!   illegal instruction exception.
//! - **RTD** (DS Table 3-5) and **MOVE from CCR** (DS Table 1-3).
//! - **RTE** (DS 5-14..5-15): format $0 (4 words) and format $8 (29 words); any other format takes
//!   the format error exception (vector 14) with the stack pointer unchanged. For format $8 the
//!   first frame word (SP + 26) holds a version number in bits 10-13 that must be this
//!   processor's, else a format error; the word at SP + 56 is read first ("accessibility").
//! - **Bus and address errors** stack the format $8 frame (DS Figure 5-9, 5-12): SR, PC, $8 and the
//!   vector offset, the special status word (Figure 5-10: RR, IF, DF, RM, HB, BY, RW, FC2-FC0), the
//!   fault address, the data output buffer, the data input buffer, the instruction input buffer
//!   and 16 frame words; SP is decremented by 29 words, 26 of them written (DS 5-12 note).
//!
//! **Continuation by restart (a stated deviation).** The real 68010 saves its microcode state in
//! the frame words and RTE re-runs only the faulted bus cycle (DS 1-3, 5-12..5-13). Here every
//! step takes a checkpoint of the registers, SR, PC and prefetch queue first; a group 0 fault puts
//! the checkpoint back before stacking the frame, whose PC is then the faulting instruction's own
//! address (the data sheet allows any PC up to five words on, DS 5-5), and RTE of an unmodified
//! frame runs the instruction again. A flow change (a jump, branch, RTE, RTD, the refetch after a
//! write to SR, an exception's vector) is the instruction's last act, so the checkpoint moves to
//! its queue refill: a fault on those fetches belongs to the target, with the SR the completed
//! instruction left (a fault on the first fetch after an RTE to user mode is a user-mode fault).
//! The end-of-instruction prefetch is not such a point (the 68000 core prefetches before a MOVE's
//! last write). For memory that is the same result: the bus cycles that had
//! completed are repeated with the same addresses and data. If the handler completed the faulted
//! cycle itself and set RR (DS 5-13, "software re-run"), the re-executed instruction takes the
//! frame's data input buffer for that one read, or skips that one write, and performs its other
//! cycles again. The 68010's own instruction timings and loop mode (DS 7-4) are not modelled: the
//! 68000's clocks are kept.

use alloc::boxed::Box;

use crate::cpu::{fc, sext16, sext8, vec as v, Bus, BusFault, CpuModel, M68k, R};
use crate::ops::{privileged, trap_here, Handler};

/// The version number this model writes into, and expects in, the first frame word (bits
/// 10-13; DS 5-15). The real chip's number is not given by the data sheet.
pub const VERSION_WORD: u32 = 0x0400;
/// Format $8's size in bytes (29 words) and the words actually written (26).
pub const FRAME8_BYTES: u32 = 58;
pub const FRAME8_WRITTEN: u32 = 26;

/// A cycle the handler completed in software (RR set), taken by the re-executed instruction.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Rerun {
    pub addr: u32,
    pub fc: u32,
    pub write: bool,
    pub byte: bool,
    pub high: bool,
    /// The data input buffer (a read) or the data output buffer (a write).
    pub data: u32,
    /// Set by RTE; cleared at the end of the next instruction, which must take it.
    pub fresh: bool,
}

/// The 68010's own state (`M68k::m010`).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct State010 {
    pub sfc: u32,
    pub dfc: u32,
    // the checkpoint at the start of the step
    ck_r: [u32; 16],
    ck_usp: u32,
    ck_ssp: u32,
    ck_sr: u32,
    ck_pc: u32,
    ck_ird: u32,
    ck_irc: u32,
    ck_stopped: bool,
    ck_trace_due: bool,
    // the last bus cycle the core issued
    cyc_byte: bool,
    cyc_data: u32,
    /// A software re-run from RTE (RR set), if any.
    pub rerun: Option<Rerun>,
    /// Format $8 frames stacked (diagnostics).
    pub frames: u64,
}

impl<B: Bus> M68k<B> {
    /// `M68k::new` for the 68010: its table entries and its state.
    pub(crate) fn with_68010(mut self) -> Self {
        if self.model == CpuModel::M68010 {
            install(&mut self.table);
            self.m010 = Some(Box::default());
        }
        self
    }

    #[inline(always)]
    fn s010(&mut self) -> &mut State010 {
        match self.m010.as_deref_mut() {
            Some(s) => s,
            None => unreachable!("a 68010 method on another model"),
        }
    }

    /// The alternate function code registers (MOVEC SFC/DFC).
    pub fn sfc(&self) -> u32 {
        self.m010.as_ref().map_or(0, |s| s.sfc)
    }
    pub fn dfc(&self) -> u32 {
        self.m010.as_ref().map_or(0, |s| s.dfc)
    }

    pub(crate) fn checkpoint_010(&mut self) {
        let (r, usp, ssp, sr, pc, ird, irc, stopped, trace_due) =
            (self.r, self.usp, self.ssp, self.sr(), self.pc, self.ird, self.irc, self.stopped, self.trace_due);
        let s = self.s010();
        s.ck_r = r;
        s.ck_usp = usp;
        s.ck_ssp = ssp;
        s.ck_sr = sr;
        s.ck_pc = pc;
        s.ck_ird = ird;
        s.ck_irc = irc;
        s.ck_stopped = stopped;
        s.ck_trace_due = trace_due;
    }

    /// A checkpoint at a flow change's queue refill: a fault there is taken as the target
    /// instruction's, at `pc4 - 4`, with the registers and SR as they are now.
    pub(crate) fn checkpoint_010_at(&mut self, pc4: u32) {
        self.checkpoint_010();
        let s = self.s010();
        s.ck_pc = pc4;
        s.ck_stopped = false;
        s.ck_trace_due = false;
    }

    pub(crate) fn step_end_010(&mut self) {
        let s = self.s010();
        if let Some(rr) = s.rerun.as_mut() {
            if rr.fresh {
                rr.fresh = false;
            } else {
                s.rerun = None;
            }
        }
    }

    /// One bus cycle of the 68000 core on the 68010 (`a` already masked): a pending software re-run
    /// answers its cycle once; the cycle's size and written data are kept for a fault's frame.
    pub(crate) fn cyc010(&mut self, a: u32, fcode: u32, write: Option<u32>, byte: bool) -> R<u32> {
        let s = self.s010();
        s.cyc_byte = byte;
        s.cyc_data = write.unwrap_or(0);
        if let Some(rr) = s.rerun {
            if rr.addr == a && rr.fc == fcode && rr.write == write.is_some() && rr.byte == byte {
                s.rerun = None;
                return Ok(if rr.write {
                    0
                } else if byte {
                    if rr.high {
                        (rr.data >> 8) & 0xff
                    } else {
                        rr.data & 0xff
                    }
                } else {
                    rr.data & 0xffff
                });
            }
        }
        match (write, byte) {
            (None, true) => self.bus.read8(&mut self.pins, a, fcode),
            (None, false) => self.bus.read16(&mut self.pins, a, fcode),
            (Some(v), true) => self.bus.write8(&mut self.pins, a, v, fcode).map(|_| 0),
            (Some(v), false) => self.bus.write16(&mut self.pins, a, v, fcode).map(|_| 0),
        }
    }

    /// Group 0 on the 68010: put the step's checkpoint back, stack format $8 (DS 5-12), take the
    /// vector. A fault while doing so is a double bus fault: the processor halts (DS 5-11).
    pub(crate) fn group_zero_010(&mut self, f: BusFault) {
        if self.faulting {
            self.halted = true;
            return;
        }
        self.faulting = true;
        if self.group_zero_010_body(f).is_err() {
            self.halted = true;
        }
        self.faulting = false;
    }

    fn group_zero_010_body(&mut self, f: BusFault) -> R<()> {
        let s = self.s010();
        s.rerun = None;
        s.frames += 1;
        let (r, usp, ssp, sr, pc, ird, irc, stopped, trace_due, byte, data) =
            (s.ck_r, s.ck_usp, s.ck_ssp, s.ck_sr, s.ck_pc, s.ck_ird, s.ck_irc, s.ck_stopped, s.ck_trace_due, s.cyc_byte, s.cyc_data);
        // the registers as the instruction found them (the restart deviation, module doc)
        self.r = r;
        self.usp = usp;
        self.ssp = ssp;
        self.sr_hi = sr & 0xff00;
        self.set_ccr(sr);
        self.pc = pc;
        self.ird = ird;
        self.irc = irc;
        self.stopped = stopped;
        self.trace_due = trace_due;
        self.in_exception = false;
        // the instruction's own address: the queue holds two words past it (when stopped, the
        // PC STOP left, the next instruction's)
        let stacked_pc = if stopped { pc } else { pc.wrapping_sub(4) };
        self.tick(4);
        let old = self.enter_exception();
        self.tick(8);
        let read = !f.write;
        let ssw = (if read && f.program { 0x2000 } else { 0 })
            | (if read && !f.program { 0x1000 } else { 0 })
            | (if byte && !f.address { 0x0200 } else { 0 })
            | (if read { 0x0100 } else { 0 })
            | (f.fc & 7);
        self.last_fault = Some(f);
        let vec = if f.address { v::ADDRESS_ERROR } else { v::BUS_ERROR };
        let sp = self.r[15].wrapping_sub(FRAME8_BYTES);
        self.r[15] = sp;
        let words: [u32; FRAME8_WRITTEN as usize] = [
            old,
            stacked_pc >> 16,
            stacked_pc & 0xffff,
            0x8000 | (vec << 2),
            ssw,
            f.addr >> 16,
            f.addr & 0xffff,
            0,
            if f.write { data & 0xffff } else { 0 },
            0,
            0,
            0,
            ird,
            VERSION_WORD,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
        ];
        for (i, w) in words.iter().enumerate() {
            self.write16(sp.wrapping_add(2 * i as u32), *w)?;
        }
        let target = self.read32(self.vbr.wrapping_add(vec * 4))?;
        self.tick(2);
        self.jump(target)
    }

    /// Reads with an explicit function code (MOVES, SFC), as the core's sized reads do.
    fn read_alt(&mut self, a: u32, sz: u32, fcode: u32) -> R<u32> {
        if sz != 0 && a & 1 != 0 {
            return Err(BusFault::new(true, a, false, fcode, false));
        }
        match sz {
            0 => {
                self.tick(4);
                self.cyc_r8(a, fcode)
            }
            1 => {
                self.tick(4);
                self.cyc_r16(a, fcode)
            }
            _ => {
                self.tick(8);
                let hi = self.cyc_r16(a, fcode)?;
                let lo = self.cyc_r16(a.wrapping_add(2), fcode)?;
                Ok((hi << 16) | lo)
            }
        }
    }

    /// Writes with an explicit function code (MOVES, DFC).
    fn write_alt(&mut self, a: u32, v: u32, sz: u32, fcode: u32) -> R<()> {
        if sz != 0 && a & 1 != 0 {
            return Err(BusFault::new(true, a, true, fcode, false));
        }
        match sz {
            0 => {
                self.tick(4);
                self.cyc_w8(a, v & 0xff, fcode)
            }
            1 => {
                self.tick(4);
                self.cyc_w16(a, v & 0xffff, fcode)
            }
            _ => {
                self.tick(8);
                self.cyc_w16(a, (v >> 16) & 0xffff, fcode)?;
                self.cyc_w16(a.wrapping_add(2), v & 0xffff, fcode)
            }
        }
    }
}

// ---- the table -------------------------------------------------------------------------------

fn ea_ok(mode: u32, reg: u32, memory_alterable: bool) -> bool {
    match mode {
        0 | 1 => !memory_alterable,
        2..=6 => true,
        7 => reg <= 1,
        _ => false,
    }
}

/// Puts the 68010's entries into a table built for the 68010 by `ops::build_table`.
pub(crate) fn install<B: Bus>(table: &mut [Handler<B>]) {
    table[0x4e73] = rte::<B>;
    table[0x4e74] = rtd::<B>;
    table[0x4e7a] = movec::<B>;
    table[0x4e7b] = movec::<B>;
    for op in 0x0e00..0x0f00u32 {
        let sz = (op >> 6) & 3;
        if sz != 3 && ea_ok((op >> 3) & 7, op & 7, true) {
            table[op as usize] = moves::<B>;
        }
    }
    for op in 0x42c0..0x4300u32 {
        let (mode, reg) = ((op >> 3) & 7, op & 7);
        if mode != 1 && ea_ok(mode, reg, false) {
            table[op as usize] = move_from_ccr::<B>;
        }
    }
}

/// RTE (DS 5-14..5-15): format $0 or $8; anything else is a format error with SP unchanged.
fn rte<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let sp = c.r[15];
    let sr = c.read16(sp)?;
    let pc = c.read32(sp.wrapping_add(2))?;
    let fw = c.read16(sp.wrapping_add(6))?;
    match fw >> 12 {
        0 => {
            c.r[15] = sp.wrapping_add(8);
            c.set_sr(sr);
            c.jump(pc)
        }
        8 => {
            let version = c.read16(sp.wrapping_add(26))?;
            if (version >> 10) & 15 != (VERSION_WORD >> 10) & 15 {
                return trap_here(c, v::FORMAT);
            }
            // the accessibility read of the last word, then the rest (DS 5-15)
            c.read16(sp.wrapping_add(56))?;
            let ssw = c.read16(sp.wrapping_add(8))?;
            let fa = c.read32(sp.wrapping_add(10))?;
            let dob = c.read16(sp.wrapping_add(16))?;
            let dib = c.read16(sp.wrapping_add(20))?;
            c.tick(16);
            c.r[15] = sp.wrapping_add(FRAME8_BYTES);
            c.set_sr(sr);
            if ssw & 0x8000 != 0 {
                let write = ssw & 0x0100 == 0;
                let mask = c.addr_mask;
                c.s010().rerun = Some(Rerun {
                    addr: fa & mask,
                    fc: ssw & 7,
                    write,
                    byte: ssw & 0x0200 != 0,
                    high: ssw & 0x0400 != 0,
                    data: if write { dob } else { dib },
                    fresh: true,
                });
            }
            c.jump(pc)
        }
        _ => trap_here(c, v::FORMAT),
    }
}

/// RTD #d16: PC from the stack, then SP + 4 + d16.
fn rtd<B: Bus>(c: &mut M68k<B>, _op: u32) -> R<()> {
    let d = sext16(c.ext()?);
    let pc = c.pop32()?;
    c.r[15] = c.r[15].wrapping_add(d);
    c.jump(pc)
}

/// MOVEC Rc,Rn ($4E7A) / MOVEC Rn,Rc ($4E7B): SFC $000, DFC $001, USP $800, VBR $801.
fn movec<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let ext = c.irc;
    let cr = ext & 0xfff;
    if !matches!(cr, 0x000 | 0x001 | 0x800 | 0x801) {
        return trap_here(c, v::ILLEGAL);
    }
    c.ext()?;
    let rn = ((ext >> 12) & 15) as usize;
    if op & 1 == 0 {
        let val = match cr {
            0x000 => c.sfc(),
            0x001 => c.dfc(),
            0x800 => c.usp,
            _ => c.vbr,
        };
        c.r[rn] = val;
        c.tick(2);
    } else {
        let val = c.r[rn];
        match cr {
            0x000 => c.s010().sfc = val & 7,
            0x001 => c.s010().dfc = val & 7,
            0x800 => c.usp = val,
            _ => c.vbr = val,
        }
        c.tick(4);
    }
    c.prefetch()
}

/// MOVES (DS 3-2): an operand to or from the address space SFC (read) or DFC (write) names.
fn moves<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    if !privileged(c)? {
        return Ok(());
    }
    let ext = c.ext()?;
    let sz = (op >> 6) & 3;
    let rn = ((ext >> 12) & 15) as usize;
    let to_memory = ext & 0x0800 != 0;
    let value = c.r[rn];
    let a = c.ea_addr((op >> 3) & 7, op & 7, sz, 2)?;
    if to_memory {
        let dfc = c.dfc();
        c.write_alt(a, value, sz, dfc)?;
    } else {
        let sfc = c.sfc();
        let x = c.read_alt(a, sz, sfc)?;
        if rn >= 8 {
            c.r[rn] = match sz {
                0 => sext8(x),
                1 => sext16(x),
                _ => x,
            };
        } else {
            c.set_d(rn, x, sz);
        }
    }
    c.tick(4);
    c.prefetch()
}

/// MOVE from CCR (DS Table 1-3): the condition codes as a word; not privileged.
fn move_from_ccr<B: Bus>(c: &mut M68k<B>, op: u32) -> R<()> {
    let (mode, reg) = ((op >> 3) & 7, op & 7);
    let ccr = c.ccr();
    if mode == 0 {
        c.set_d(reg as usize, ccr, 1);
        c.tick(2);
        return c.prefetch();
    }
    let a = c.ea_addr(mode, reg, 1, 2)?;
    c.write16(a, ccr)?;
    c.prefetch()
}

/// Function codes the data sheet gives MOVES examples for (exported for tests).
pub const FC_USER_DATA: u32 = fc::USER_DATA;
