//! The 68000 core: a 1:1 port of the project's TypeScript model `m68k/src/cpu.ts` (chip.m68k 1.1.2).
//!
//! Translation rules of this port:
//! - a TS `throw new BusFault(...)` is `return Err(BusFault { .. })`, and every call that can throw
//!   is followed by `?` in the same place, so the statements after it are skipped exactly as in TS;
//!   a `try`/`catch`/`finally` is spelled out where it stands;
//! - JavaScript numbers that the TS keeps as 32-bit words are `u32` with wrapping arithmetic where
//!   the TS ends in `>>> 0` or stores into the `Uint32Array`; values the TS treats as signed are
//!   converted at the spot;
//! - `clock` stays an `f64`, as in TS (a machine may hand fractional run limits);
//! - what a device needs from the CPU during an access (the clock, the interrupt level) is in
//!   [`Pins`], which every bus call receives.

use alloc::boxed::Box;
use alloc::vec::Vec;

use crate::ops::{build_table, Handler};

/// The family member (cpu.ts `CpuModel`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
#[repr(u8)]
pub enum CpuModel {
    M68000 = 0,
    M68010 = 1,
    M68020 = 2,
    M68030 = 3,
    M68040 = 4,
}

/// Function codes (cpu.ts `FC`).
pub mod fc {
    pub const USER_DATA: u32 = 1;
    pub const USER_PROGRAM: u32 = 2;
    pub const SUPER_DATA: u32 = 5;
    pub const SUPER_PROGRAM: u32 = 6;
    pub const CPU: u32 = 7;
}

/// Vector numbers (cpu.ts `Vec`, PRM Table B-1).
pub mod vec {
    pub const RESET_SSP: u32 = 0;
    pub const RESET_PC: u32 = 1;
    pub const BUS_ERROR: u32 = 2;
    pub const ADDRESS_ERROR: u32 = 3;
    pub const ILLEGAL: u32 = 4;
    pub const ZERO_DIVIDE: u32 = 5;
    pub const CHK: u32 = 6;
    pub const TRAPV: u32 = 7;
    pub const PRIVILEGE: u32 = 8;
    pub const TRACE: u32 = 9;
    pub const LINE_A: u32 = 10;
    pub const LINE_F: u32 = 11;
    pub const FORMAT: u32 = 14;
    pub const UNINITIALISED: u32 = 15;
    pub const SPURIOUS: u32 = 24;
    pub const AUTOVECTOR: u32 = 24;
    pub const TRAP0: u32 = 32;
}

/// A bus or address error (cpu.ts `BusFault`): returned by the memory path, caught by `step`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct BusFault {
    pub address: bool,
    pub addr: u32,
    pub write: bool,
    pub fc: u32,
    /// Instruction stream access (the SSW's I/N bit is "not instruction").
    pub program: bool,
    /// family.ts `AccessFault` (a subclass in TS): `Some` exactly when the TS object is an
    /// `AccessFault` (`e instanceof AccessFault` is `e.acc.is_some()`).
    pub acc: Option<Acc>,
}

/// The details an `AccessFault` adds to a `BusFault` (family.ts), for the 68020+ frames.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Acc {
    /// Operand size in bytes (1, 2, 4; 16 for a line).
    pub size: u32,
    /// Raised by the MMU (ATC fault) rather than by the bus (TEA).
    pub atc: bool,
    /// The fault hit the second page of a misaligned access.
    pub misaligned: bool,
    /// Read-modify-write (TAS, CAS, CAS2).
    pub locked: bool,
}

impl BusFault {
    pub const fn new(address: bool, addr: u32, write: bool, fc: u32, program: bool) -> Self {
        BusFault { address, addr, write, fc, program, acc: None }
    }
    /// family.ts `new AccessFault(addr, write, fc, program, size, atc, misaligned, locked)`.
    #[allow(clippy::too_many_arguments)]
    pub const fn access(addr: u32, write: bool, fc: u32, program: bool, size: u32, atc: bool, misaligned: bool, locked: bool) -> Self {
        BusFault { address: false, addr, write, fc, program, acc: Some(Acc { size, atc, misaligned, locked }) }
    }
}

/// The result of anything that can take a bus or address error.
pub type R<T> = Result<T, BusFault>;

/// What a device may read or change during an access: the CPU's clock, the interrupt level on
/// IPL2-0, and wait states. In TS the devices reach `cpu.clock`, `cpu.ipl` and `cpu.fam.extraClk`.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Pins {
    /// Elapsed clocks.
    pub clock: f64,
    /// Interrupt priority level on IPL2-0, set by the machine.
    pub ipl: u32,
    /// Wait states a device charges for this access on the 68020+ (the TS bus's
    /// `cpu.fam.extraClk += n`): the family folds them into
    /// `FamilyState::extra_clk` before it reads it, so the 68040 cost model charges them to the
    /// instruction. On the 68000 and 68010 a device adds its waits to `clock` (the TS's
    /// `cpu.clock`), and this field is ignored.
    pub extra: f64,
}

impl Pins {
    /// Pins at `clock` with no interrupt and no wait states: what a device-side access (a DMA
    /// cycle, a test) starts from. Build `Pins` with this or `..Default::default()`, never with
    /// every field spelled out, so a new field cannot break a machine.
    pub fn at(clock: f64) -> Self {
        Pins { clock, ..Default::default() }
    }
}

/// The bus the CPU drives (cpu.ts `M68kBus`). Addresses arrive reduced to the model's address
/// width; word accesses are even. A device that answers with a bus error returns `Err`.
///
/// Wait states: on the 68020+ a device adds them to `pins.extra` (the TS's `fam.extraClk`,
///), never to `pins.clock` (the 68040 cost model sets the clock from its own
/// terms); on the 68000 and 68010 it adds them to `pins.clock`.
pub trait Bus {
    fn read8(&mut self, pins: &mut Pins, addr: u32, fc: u32) -> R<u32>;
    fn read16(&mut self, pins: &mut Pins, addr: u32, fc: u32) -> R<u32>;
    fn write8(&mut self, pins: &mut Pins, addr: u32, value: u32, fc: u32) -> R<()>;
    fn write16(&mut self, pins: &mut Pins, addr: u32, value: u32, fc: u32) -> R<()>;
    /// A longword at an even `addr` whose four bytes lie in one 4 KB page (the family cores' fast
    /// paths, which test both before they call): the two word reads, high word first. A bus may
    /// do it in one access where that answers exactly what the two would (the value, the error of
    /// the first failing word, every side effect) — plain RAM; everything else keeps the default.
    #[inline(always)]
    fn read32(&mut self, pins: &mut Pins, addr: u32, fc: u32) -> R<u32> {
        let hi = self.read16(pins, addr, fc)?;
        let lo = self.read16(pins, addr.wrapping_add(2), fc)?;
        Ok((hi << 16) | lo)
    }
    /// The same for a longword write: the two word writes, high word first.
    #[inline(always)]
    fn write32(&mut self, pins: &mut Pins, addr: u32, value: u32, fc: u32) -> R<()> {
        self.write16(pins, addr, (value >> 16) & 0xffff, fc)?;
        self.write16(pins, addr.wrapping_add(2), value & 0xffff, fc)
    }
    /// The fetch window on the 4 KB physical page holding the even address `p` , when
    /// every even word of that page reads, through `read16`, as the window answers it, with no side
    /// effect and no error (plain RAM or ROM, contiguous in one `GuestRam`): the family cores then
    /// fetch that page's instruction words in place until they drop the window. `key` and `delta`
    /// go into it. None (the default): every fetch goes through `read16`.
    #[inline(always)]
    fn fetch_window(&mut self, p: u32, key: i32, delta: u32) -> Option<crate::guestram::FetchWindow> {
        let _ = (p, key, delta);
        None
    }
    /// Interrupt acknowledge for `level`: a vector number 0-255, -1 for an autovector, -2 for a
    /// spurious interrupt.
    fn iack(&mut self, pins: &mut Pins, level: u32) -> i32;
    /// The RESET instruction asserts RESET for 124 clocks.
    fn reset_devices(&mut self, pins: &mut Pins);
}

pub(crate) const SIZE_MASK: [u32; 3] = [0xff, 0xffff, 0xffff_ffff];

#[inline(always)]
pub(crate) fn sext16(v: u32) -> u32 {
    v as u16 as i16 as i32 as u32
}
#[inline(always)]
pub(crate) fn sext8(v: u32) -> u32 {
    v as u8 as i8 as i32 as u32
}

/// The CPU (cpu.ts `M68k`). `r[0..7]` = D0-D7, `r[8..15]` = A0-A7 (A7 the active stack pointer).
pub struct M68k<B: Bus> {
    pub bus: B,
    pub pins: Pins,
    pub r: [u32; 16],
    pub usp: u32,
    pub ssp: u32,
    /// System byte of SR: T (bit 15), S (13), I2-I0 (10-8), as the full word's top byte.
    pub sr_hi: u32,
    pub x: u32,
    pub n: u32,
    pub z: u32,
    pub v: u32,
    pub c: u32,
    pub pc: u32,
    /// IRD: the opcode being executed. IRC: the word after it.
    pub ird: u32,
    pub irc: u32,
    /// Instructions retired (architectural).
    pub retired: u64,
    /// Level-7 edge latch.
    pub nmi_prev: u32,
    pub stopped: bool,
    pub halted: bool,
    /// A trace exception is due before the next instruction.
    pub trace_due: bool,
    /// Address of the instruction being executed (first word).
    pub instr_pc: u32,
    pub addr_mask: u32,
    pub model: CpuModel,
    pub(crate) table: Vec<Handler<B>>,
    pub trace_armed: bool,
    /// IRC still holds a consumed extension word; the next prefetch refills it first.
    pub defer_refill: bool,
    /// Set by a PC-relative effective address until the end-of-instruction prefetch.
    pub pc_rel_read: bool,
    /// Vector base (68010+); always 0 on the 68000.
    pub vbr: u32,
    pub faulting: bool,
    /// Set while exception processing runs (the SSW's I/N bit).
    pub in_exception: bool,
    /// The last group-0 fault (diagnostics).
    pub last_fault: Option<BusFault>,
    /// An absolute stacked PC for the next group-0 frame (-1: none).
    pub fault_pc_at: i64,
    pub fault_pc_adj: i32,
    /// family.ts `M68kFamily.fam`: every 68020+ field (`None` on the 68000 and 68010). The family's
    /// overrides of cpu.ts methods start with a test of it (the TS subclass, fixed at construction).
    pub fam: Option<Box<crate::family::FamilyState>>,
    /// The 68010's own state (`Some` exactly on the 68010; ): SFC, DFC,
    /// the restart checkpoint of the step, the faulting cycle and a software re-run from RTE. Not
    /// in the TypeScript model : native-first.
    pub m010: Option<Box<crate::m68010::State010>>,
}

impl<B: Bus> M68k<B> {
    pub fn new(bus: B, model: CpuModel) -> Self {
        M68k {
            bus,
            pins: Pins::default(),
            r: [0; 16],
            usp: 0,
            ssp: 0,
            sr_hi: 0x2700,
            x: 0,
            n: 0,
            z: 0,
            v: 0,
            c: 0,
            pc: 0,
            ird: 0,
            irc: 0,
            retired: 0,
            nmi_prev: 0,
            stopped: false,
            halted: false,
            trace_due: false,
            instr_pc: 0,
            addr_mask: if model <= CpuModel::M68010 { 0xff_ffff } else { 0xffff_ffff },
            model,
            table: build_table::<B>(model),
            trace_armed: false,
            defer_refill: false,
            pc_rel_read: false,
            vbr: 0,
            faulting: false,
            in_exception: false,
            last_fault: None,
            fault_pc_at: -1,
            fault_pc_adj: 0,
            fam: None,
            m010: None,
        }
        .with_68010()
    }

    /// Elapsed clocks.
    #[inline(always)]
    pub fn clock(&self) -> f64 {
        self.pins.clock
    }
    /// Folds the wait states devices added to `pins.extra` into `fam.extra_clk` (a sum, so folding before every read of `extra_clk` equals the TS's adding at once).
    #[inline]
    pub fn fold_extra(&mut self) {
        // (a bit test: -0.0 folds too, which changes no sum)
        if self.pins.extra.to_bits() != 0 {
            if let Some(f) = self.fam.as_mut() {
                f.extra_clk += self.pins.extra;
            }
            self.pins.extra = 0.0;
        }
    }
    #[inline(always)]
    pub(crate) fn tick(&mut self, n: u32) {
        self.pins.clock += n as f64;
    }

    // ---- status register -------------------------------------------------------------------

    pub fn sr(&self) -> u32 {
        self.sr_hi | (self.x << 4) | (self.n << 3) | (self.z << 2) | (self.v << 1) | self.c
    }
    /// Writes SR, switching stacks when S changes. Bits not implemented by the model read as 0.
    pub fn set_sr(&mut self, v: u32) {
        if self.fam.is_some() {
            return self.fam_set_sr(v);
        }
        let implemented = if self.model >= CpuModel::M68020 { 0xf71f } else { 0xa71f };
        let v = v & implemented;
        self.set_ccr(v);
        let was_s = self.sr_hi & 0x2000;
        self.sr_hi = v & 0xff00;
        if was_s != (v & 0x2000) {
            if was_s != 0 {
                self.ssp = self.r[15];
                self.r[15] = self.usp;
            } else {
                self.usp = self.r[15];
                self.r[15] = self.ssp;
            }
        }
    }
    pub fn ccr(&self) -> u32 {
        (self.x << 4) | (self.n << 3) | (self.z << 2) | (self.v << 1) | self.c
    }
    pub fn set_ccr(&mut self, v: u32) {
        self.x = (v >> 4) & 1;
        self.n = (v >> 3) & 1;
        self.z = (v >> 2) & 1;
        self.v = (v >> 1) & 1;
        self.c = v & 1;
    }
    pub fn supervisor(&self) -> bool {
        (self.sr_hi & 0x2000) != 0
    }
    /// The stack pointers as the programmer sees them, whatever mode is active.
    pub fn get_usp(&self) -> u32 {
        if self.supervisor() { self.usp } else { self.r[15] }
    }
    pub fn get_ssp(&self) -> u32 {
        if self.fam.is_some() {
            return self.fam_get_ssp();
        }
        if self.supervisor() { self.r[15] } else { self.ssp }
    }

    // ---- memory ----------------------------------------------------------------------------

    pub fn data_fc(&self) -> u32 {
        if self.sr_hi & 0x2000 != 0 { fc::SUPER_DATA } else { fc::USER_DATA }
    }
    pub fn prog_fc(&self) -> u32 {
        if self.sr_hi & 0x2000 != 0 { fc::SUPER_PROGRAM } else { fc::USER_PROGRAM }
    }
    /// Function code for operand reads: program space after a PC-relative EA, else data.
    pub fn read_fc(&self) -> u32 {
        if self.pc_rel_read { self.prog_fc() } else { self.data_fc() }
    }

    // The 68000 core's bus cycles: on the 68010 they go through its state (a software re-run's
    // answer; the faulting cycle's size and data for the format $8 frame), else straight to the bus.
    #[inline(always)]
    pub(crate) fn cyc_r8(&mut self, a: u32, fc: u32) -> R<u32> {
        if self.m010.is_some() {
            return self.cyc010(a & self.addr_mask, fc, None, true);
        }
        self.bus.read8(&mut self.pins, a & self.addr_mask, fc)
    }
    #[inline(always)]
    pub(crate) fn cyc_r16(&mut self, a: u32, fc: u32) -> R<u32> {
        if self.m010.is_some() {
            return self.cyc010(a & self.addr_mask, fc, None, false);
        }
        self.bus.read16(&mut self.pins, a & self.addr_mask, fc)
    }
    #[inline(always)]
    pub(crate) fn cyc_w8(&mut self, a: u32, v: u32, fc: u32) -> R<()> {
        if self.m010.is_some() {
            return self.cyc010(a & self.addr_mask, fc, Some(v), true).map(|_| ());
        }
        self.bus.write8(&mut self.pins, a & self.addr_mask, v, fc)
    }
    #[inline(always)]
    pub(crate) fn cyc_w16(&mut self, a: u32, v: u32, fc: u32) -> R<()> {
        if self.m010.is_some() {
            return self.cyc010(a & self.addr_mask, fc, Some(v), false).map(|_| ());
        }
        self.bus.write16(&mut self.pins, a & self.addr_mask, v, fc)
    }

    pub fn read8(&mut self, a: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_read8(a);
        }
        self.tick(4);
        let fc = self.read_fc();
        self.cyc_r8(a, fc)
    }
    pub fn read16(&mut self, a: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_read16(a);
        }
        if a & 1 != 0 && self.model < CpuModel::M68020 {
            return Err(BusFault::new(true, a, false, self.read_fc(), false));
        }
        self.tick(4);
        let fc = self.read_fc();
        self.cyc_r16(a, fc)
    }
    /// A read the shared handlers make only to reproduce a 68000 bus cycle (MOVEM's extra word).
    pub fn read_extra16(&mut self, a: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_read_extra16(a);
        }
        self.read16(a)
    }
    pub fn read32(&mut self, a: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_read32(a);
        }
        if a & 1 != 0 && self.model < CpuModel::M68020 {
            return Err(BusFault::new(true, a, false, self.read_fc(), false));
        }
        self.tick(8);
        let fc = self.read_fc();
        let hi = self.cyc_r16(a, fc)?;
        let lo = self.cyc_r16(a.wrapping_add(2), fc)?;
        Ok((hi << 16) | lo)
    }
    pub fn write8(&mut self, a: u32, v: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_write8(a, v);
        }
        self.tick(4);
        let fc = self.data_fc();
        self.cyc_w8(a, v & 0xff, fc)
    }
    pub fn write16(&mut self, a: u32, v: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_write16(a, v);
        }
        if a & 1 != 0 && self.model < CpuModel::M68020 {
            return Err(BusFault::new(true, a, true, self.data_fc(), false));
        }
        self.tick(4);
        let fc = self.data_fc();
        self.cyc_w16(a, v & 0xffff, fc)
    }
    /// Long write, high word first.
    pub fn write32(&mut self, a: u32, v: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_write32(a, v);
        }
        if a & 1 != 0 && self.model < CpuModel::M68020 {
            return Err(BusFault::new(true, a, true, self.data_fc(), false));
        }
        self.tick(8);
        let fc = self.data_fc();
        self.cyc_w16(a, (v >> 16) & 0xffff, fc)?;
        self.cyc_w16(a.wrapping_add(2), v & 0xffff, fc)
    }
    /// Long write, low word first (predecrement destinations).
    pub fn write32_lo(&mut self, a: u32, v: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_write32_lo(a, v);
        }
        if a & 1 != 0 && self.model < CpuModel::M68020 {
            return Err(BusFault::new(true, a.wrapping_add(2), true, self.data_fc(), false));
        }
        self.tick(8);
        let fc = self.data_fc();
        self.cyc_w16(a.wrapping_add(2), v & 0xffff, fc)?;
        self.cyc_w16(a, (v >> 16) & 0xffff, fc)
    }
    pub fn read_sized(&mut self, a: u32, sz: u32) -> R<u32> {
        match sz {
            0 => self.read8(a),
            1 => self.read16(a),
            _ => self.read32(a),
        }
    }
    pub fn write_sized(&mut self, a: u32, v: u32, sz: u32) -> R<()> {
        match sz {
            0 => self.write8(a, v),
            1 => self.write16(a, v),
            _ => self.write32(a, v),
        }
    }

    /// One word from the instruction stream at `pc`.
    pub fn fetch(&mut self) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_fetch();
        }
        let a = self.pc;
        if a & 1 != 0 {
            return Err(BusFault::new(true, a, false, self.prog_fc(), true));
        }
        self.tick(4);
        let fc = self.prog_fc();
        let v = self.cyc_r16(a, fc)?;
        self.pc = a.wrapping_add(2);
        Ok(v)
    }
    /// Takes the extension word in IRC and refills IRC.
    pub fn ext(&mut self) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_ext();
        }
        let v = self.irc;
        self.irc = self.fetch()?;
        Ok(v)
    }
    /// Two extension words as a long.
    pub fn ext32(&mut self) -> R<u32> {
        let hi = self.ext()?;
        Ok((hi << 16) | self.ext()?)
    }
    /// The end-of-instruction prefetch: IRD <- IRC, IRC <- (pc).
    pub fn prefetch(&mut self) -> R<()> {
        if self.fam.is_some() {
            return self.fam_prefetch();
        }
        self.fault_pc_adj = 0;
        self.pc_rel_read = false;
        if self.defer_refill {
            self.defer_refill = false;
            self.irc = self.fetch()?;
        }
        self.ird = self.irc;
        self.irc = self.fetch()?;
        Ok(())
    }
    /// Loads a new program counter and refills the queue (two fetches), as a branch does.
    pub fn jump(&mut self, target: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_jump(target);
        }
        self.defer_refill = false;
        if target & 1 != 0 && self.model < CpuModel::M68020 {
            if self.fault_pc_at < 0 {
                self.fault_pc_at = self.instr_pc.wrapping_add(2) as i64;
            }
            return Err(BusFault::new(true, target, false, self.prog_fc(), true));
        }
        let prev = self.fault_pc_at;
        if prev < 0 && self.model < CpuModel::M68020 {
            self.fault_pc_at = self.instr_pc.wrapping_add(2) as i64;
        }
        if self.m010.is_some() {
            // the flow change is complete: a fault refilling the queue is the target's (m68010.rs)
            self.checkpoint_010_at(target.wrapping_add(4));
        }
        self.pc = target;
        self.irc = self.fetch()?;
        self.fault_pc_at = prev;
        self.prefetch()
    }

    // ---- registers -------------------------------------------------------------------------

    /// Writes the low `sz` part of Dn.
    pub fn set_d(&mut self, n: usize, v: u32, sz: u32) {
        self.r[n] = match sz {
            0 => (self.r[n] & 0xffff_ff00) | (v & 0xff),
            1 => (self.r[n] & 0xffff_0000) | (v & 0xffff),
            _ => v,
        };
    }

    // ---- effective addresses ---------------------------------------------------------------

    /// Brief extension word index: Xn.W or Xn.L plus a signed 8-bit displacement.
    pub fn indexed(&mut self, base: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_indexed(base);
        }
        let e = self.ext()?;
        let xr = self.r[((e >> 12) & 15) as usize];
        let xi = if e & 0x800 != 0 { xr } else { sext16(xr) };
        Ok(base.wrapping_add(xi).wrapping_add(sext8(e)))
    }

    /// The address of a memory operand (mode 2-7, not register or immediate).
    pub fn ea_addr(&mut self, mode: u32, reg: u32, sz: u32, pd_cost: u32) -> R<u32> {
        if self.fam.is_some() {
            return self.fam_ea_addr(mode, reg, sz, pd_cost);
        }
        let ar = 8 + reg as usize;
        match mode {
            2 => Ok(self.r[ar]),
            3 => {
                let a = self.r[ar];
                if !(sz == 2 && a & 1 != 0 && self.model < CpuModel::M68020) {
                    let inc = if sz == 2 { 4 } else if sz == 1 || reg == 7 { 2 } else { 1 };
                    self.r[ar] = a.wrapping_add(inc);
                }
                Ok(a)
            }
            4 => {
                self.tick(pd_cost);
                if sz < 2 {
                    self.fault_pc_adj = 2;
                }
                let dec = if sz == 2 { 4 } else if sz == 1 || reg == 7 { 2 } else { 1 };
                let a = self.r[ar].wrapping_sub(dec);
                self.r[ar] = a;
                Ok(a)
            }
            5 => {
                self.fault_pc_adj = -2;
                let base = self.r[ar];
                Ok(base.wrapping_add(sext16(self.ext()?)))
            }
            6 => {
                self.tick(2);
                self.fault_pc_adj = -2;
                let base = self.r[ar];
                self.indexed(base)
            }
            7 => match reg {
                0 => Ok(sext16(self.ext()?)),
                1 => self.ext32(),
                2 => {
                    self.fault_pc_adj = -2;
                    self.pc_rel_read = true;
                    let base = self.pc.wrapping_sub(2);
                    Ok(base.wrapping_add(sext16(self.ext()?)))
                }
                3 => {
                    self.tick(2);
                    self.fault_pc_adj = -2;
                    self.pc_rel_read = true;
                    let base = self.pc.wrapping_sub(2);
                    self.indexed(base)
                }
                _ => panic!("eaAddr: mode {mode} reg {reg}"),
            },
            _ => panic!("eaAddr: mode {mode} reg {reg}"),
        }
    }

    /// Reads an operand of any mode.
    pub fn read_ea(&mut self, mode: u32, reg: u32, sz: u32) -> R<u32> {
        match mode {
            0 => return Ok(self.r[reg as usize] & SIZE_MASK[sz as usize]),
            1 => return Ok(self.r[8 + reg as usize] & SIZE_MASK[sz as usize]),
            7 if reg == 4 => {
                if sz == 2 {
                    return self.ext32();
                }
                let w = self.ext()?;
                return Ok(if sz == 0 { w & 0xff } else { w });
            }
            _ => {}
        }
        let a = self.ea_addr(mode, reg, sz, 2)?;
        self.read_sized(a, sz)
    }

    /// Writes an operand to a data-alterable or An destination.
    pub fn write_ea(&mut self, mode: u32, reg: u32, sz: u32, v: u32) -> R<()> {
        if mode == 0 {
            self.set_d(reg as usize, v, sz);
            Ok(())
        } else if mode == 1 {
            self.r[8 + reg as usize] = v;
            Ok(())
        } else {
            let a = self.ea_addr(mode, reg, sz, 2)?;
            self.write_sized(a, v, sz)
        }
    }

    // ---- exceptions ------------------------------------------------------------------------

    pub fn push16(&mut self, v: u32) -> R<()> {
        let a = self.r[15].wrapping_sub(2);
        self.r[15] = a;
        self.write16(a, v)
    }
    pub fn push32(&mut self, v: u32) -> R<()> {
        let a = self.r[15].wrapping_sub(4);
        self.r[15] = a;
        self.write32(a, v)
    }
    pub fn pop16(&mut self) -> R<u32> {
        let a = self.r[15];
        let v = self.read16(a)?;
        self.r[15] = a.wrapping_add(2);
        Ok(v)
    }
    pub fn pop32(&mut self) -> R<u32> {
        let a = self.r[15];
        let v = self.read32(a)?;
        self.r[15] = a.wrapping_add(4);
        Ok(v)
    }

    /// Enters supervisor mode with T cleared; returns the SR as it was.
    pub fn enter_exception(&mut self) -> u32 {
        if self.fam.is_some() {
            return self.fam_enter_exception();
        }
        let old = self.sr();
        self.set_sr((old | 0x2000) & !0x8000);
        old
    }

    /// A group 1 or 2 exception: stack PC and SR (68010+: the format/vector word), fetch the
    /// vector, refill the queue.
    pub fn exception(&mut self, vec: u32, push_pc: u32, busy: u32) -> R<()> {
        if self.fam.is_some() {
            return self.fam_exception(vec, push_pc, busy);
        }
        self.in_exception = true;
        let r = self.exception_body(vec, push_pc, busy);
        self.in_exception = false;
        r
    }
    fn exception_body(&mut self, vec: u32, push_pc: u32, busy: u32) -> R<()> {
        let old = self.enter_exception();
        self.tick(busy);
        if self.model >= CpuModel::M68010 {
            self.push16(vec << 2)?;
        }
        let sp = self.r[15].wrapping_sub(6);
        self.write16(sp.wrapping_add(4), push_pc & 0xffff)?;
        self.write16(sp, old)?;
        self.write16(sp.wrapping_add(2), push_pc >> 16)?;
        self.r[15] = sp;
        let t = self.read32(self.vbr.wrapping_add(vec.wrapping_mul(4)))?;
        self.jump(t)
    }

    /// Group 0: address or bus error. Builds the 68000's seven-word frame.
    pub fn group_zero(&mut self, f: BusFault) {
        if self.fam.is_some() {
            return self.fam_group_zero(f);
        }
        if self.m010.is_some() {
            return self.group_zero_010(f);
        }
        if self.faulting {
            self.halted = true;
            return;
        }
        self.faulting = true;
        if self.group_zero_body(f).is_err() {
            self.halted = true;
        }
        self.faulting = false;
    }
    fn group_zero_body(&mut self, f: BusFault) -> R<()> {
        self.tick(4);
        let old = self.enter_exception();
        self.tick(8);
        let ssw = (self.ird & 0xffe0)
            | (if f.write { 0 } else { 0x10 })
            | (if self.in_exception { 0x08 } else { 0 })
            | (f.fc & 7);
        let push_pc = self.fault_pc();
        self.last_fault = Some(f);
        let sp = self.r[15].wrapping_sub(14);
        self.r[15] = sp;
        self.write16(sp.wrapping_add(12), push_pc & 0xffff)?;
        self.write16(sp.wrapping_add(8), old)?;
        self.write16(sp.wrapping_add(10), push_pc >> 16)?;
        self.write16(sp.wrapping_add(6), self.ird)?;
        self.write16(sp.wrapping_add(4), f.addr & 0xffff)?;
        self.write16(sp, ssw)?;
        self.write16(sp.wrapping_add(2), f.addr >> 16)?;
        let v = if f.address { vec::ADDRESS_ERROR } else { vec::BUS_ERROR };
        let target = self.read32(self.vbr.wrapping_add(v * 4))?;
        self.tick(2);
        self.jump(target)
    }
    /// The PC the group-0 frame stacks.
    fn fault_pc(&mut self) -> u32 {
        let at = self.fault_pc_at;
        if at >= 0 {
            self.fault_pc_at = -1;
            return at as u32;
        }
        self.pc.wrapping_sub(2).wrapping_add(self.fault_pc_adj as u32)
    }

    // ---- reset, interrupts, step -----------------------------------------------------------

    /// The RESET exception: SSP and PC from vectors 0 and 1, supervisor, interrupts masked.
    /// A bus error on the vector reads is returned (TS: thrown to the caller).
    pub fn reset(&mut self) -> R<()> {
        if self.fam.is_some() {
            return self.fam_reset();
        }
        self.reset_base()
    }
    /// cpu.ts `reset` itself (the family's `super.reset()`).
    pub(crate) fn reset_base(&mut self) -> R<()> {
        self.halted = false;
        self.stopped = false;
        self.sr_hi = 0x2700;
        self.vbr = 0;
        self.tick(40);
        let f = fc::SUPER_PROGRAM;
        let hi = self.bus.read16(&mut self.pins, 0, f)?;
        let lo = self.bus.read16(&mut self.pins, 2, f)?;
        self.r[15] = (hi << 16) | lo;
        let hi = self.bus.read16(&mut self.pins, 4, f)?;
        let lo = self.bus.read16(&mut self.pins, 6, f)?;
        self.pc = (hi << 16) | lo;
        self.tick(16);
        let r = self.fetch().and_then(|v| {
            self.irc = v;
            self.prefetch()
        });
        if r.is_err() {
            self.halted = true;
        }
        Ok(())
    }

    /// STOP idling up to `until` in one go, exactly as repeated step() calls would advance it.
    pub fn idle(&mut self, until: f64) -> bool {
        if self.fam.is_some() {
            return self.fam_idle(until);
        }
        self.idle_base(until)
    }
    /// cpu.ts `idle` itself (the family's `super.idle()`).
    pub(crate) fn idle_base(&mut self, until: f64) -> bool {
        if !self.stopped || self.halted || self.trace_due {
            return false;
        }
        let lvl = self.pins.ipl;
        let mask = (self.sr_hi >> 8) & 7;
        if lvl > mask || (lvl == 7 && self.nmi_prev != 7) {
            return false;
        }
        self.nmi_prev = lvl;
        if self.pins.clock < until {
            // Math.ceil(x) = -Math.floor(-x)
            self.pins.clock += 4.0 * -crate::js::floor(-((until - self.pins.clock) / 4.0));
        }
        true
    }

    /// Executes one instruction (or takes one exception, or idles 4 clocks when stopped).
    /// (inlined: a 68040's ordinary instruction runs in the caller's frame; the 68000's step is
    /// out of line)
    #[inline(always)]
    pub fn step(&mut self) {
        if self.fam.is_some() {
            return self.fam_step();
        }
        self.step_000();
    }
    #[inline(never)]
    fn step_000(&mut self) {
        if self.halted {
            self.tick(4);
            return;
        }
        if self.m010.is_some() {
            self.checkpoint_010();
        }
        let lvl = self.pins.ipl;
        let mask = (self.sr_hi >> 8) & 7;
        if lvl > mask || (lvl == 7 && self.nmi_prev != 7) {
            self.nmi_prev = lvl;
            if lvl > mask || lvl == 7 {
                self.interrupt(lvl);
                return;
            }
        }
        self.nmi_prev = lvl;
        if self.trace_due {
            self.trace_due = false;
            let pc = self.pc.wrapping_sub(4);
            if let Err(e) = self.exception(vec::TRACE, pc, 6) {
                self.group_zero(e);
            }
            return;
        }
        if self.stopped {
            self.tick(4);
            return;
        }
        let trace = self.sr_hi & 0x8000;
        self.instr_pc = self.pc.wrapping_sub(4);
        self.fault_pc_adj = 0;
        self.fault_pc_at = -1;
        self.pc_rel_read = false;
        self.defer_refill = false;
        let op = self.ird;
        let h = self.table[op as usize];
        match h(self, op) {
            Ok(()) => {
                self.retired += 1;
                if trace != 0 {
                    self.trace_due = true;
                }
            }
            Err(e) => self.group_zero(e),
        }
        if self.m010.is_some() {
            self.step_end_010();
        }
    }

    pub(crate) fn interrupt(&mut self, level: u32) {
        if self.fam.is_some() {
            return self.fam_interrupt(level);
        }
        let was_stopped = self.stopped;
        self.stopped = false;
        self.in_exception = true;
        if let Err(e) = self.interrupt_body(level, was_stopped) {
            // TS: the catch runs before the finally, so the frame sees inException set.
            self.group_zero(e);
        }
        self.in_exception = false;
    }
    fn interrupt_body(&mut self, level: u32, was_stopped: bool) -> R<()> {
        let old = self.enter_exception();
        self.sr_hi = (self.sr_hi & !0x0700) | (level << 8);
        self.tick(8);
        let mut v = self.bus.iack(&mut self.pins, level);
        self.tick(4);
        if v == -1 {
            v = (vec::AUTOVECTOR + level) as i32;
        } else if v == -2 {
            v = vec::SPURIOUS as i32;
        }
        let v = v as u32;
        self.tick(4);
        let push_pc = self.pc.wrapping_sub(if was_stopped { 0 } else { 4 });
        if self.model >= CpuModel::M68010 {
            self.push16(v << 2)?;
        }
        let sp = self.r[15].wrapping_sub(6);
        self.write16(sp.wrapping_add(4), push_pc & 0xffff)?;
        self.write16(sp, old)?;
        self.write16(sp.wrapping_add(2), push_pc >> 16)?;
        self.r[15] = sp;
        let t = self.read32(self.vbr.wrapping_add(v.wrapping_mul(4)))?;
        self.jump(t)
    }

    /// Runs until `clock` reaches `until`.
    pub fn run(&mut self, until: f64) {
        while self.pins.clock < until && !self.halted {
            self.step();
        }
        if self.halted && self.pins.clock < until {
            self.pins.clock = until;
        }
    }
}

/// CPU fields that hold per-instruction scratch (cpu.ts `CPU_SCRATCH_FIELDS`): left out of saved
/// states and state hashes.
pub const CPU_SCRATCH_FIELDS: &[&str] = &["faultPcAdj"];
/// CPU fields earlier versions saved and that are gone (cpu.ts `RETIRED_STATE_FIELDS`).
pub const RETIRED_STATE_FIELDS: &[&str] = &["lastAddr"];
