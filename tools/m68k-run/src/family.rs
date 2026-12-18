//! The 68020/68030/68040 core: a 1:1 port of the project's TypeScript model `m68k/src/family.ts` (chip.m68k 1.1.2).
//!
//! In TS `M68kFamily` is a subclass of the 68000 class that overrides the memory path, the
//! exception model and the decode table. Here the 68020+ state is `M68k::fam` (`Some` exactly for
//! a core built with [`M68k::new_family`]); every cpu.rs method the TS subclass overrides starts
//! with a test of it and calls its `fam_*` counterpart below. TS's `super.x()` is `x_base()`.
//!
//! Fault model (family.ts header; CLEAN-ROOM.md): a faulting read aborts the instruction (the
//! restart checkpoint puts back what it changed); a faulting write is held back and the
//! instruction runs to its end; instruction-fetch faults are deferred until the word is used.
//!
//! Step N2 ported the integer core; N3 the MMUs and memory system; N4 the FPU (`Mmu`, `Fpu` and
//! `MemSys040` are uninhabited until N3/N4 give them their variants, so every TS line that uses
//! them is here, in place, and cannot run yet. The translator's hooks (`onDropPage(s)`) and the
//! flight recorder (`jit/flight.ts`) come with the translator (N5).

use alloc::boxed::Box;
use alloc::vec::Vec;

use crate::cpu::{sext16, sext8, vec as v, Bus, BusFault, CpuModel, M68k, R};
use crate::timing040::{cost040_shared, hazard040_shared, step_cost040, step_table040_shared};

pub use crate::memsys040::MemSys040;
pub use crate::mmu::Mmu;

/// The 68881/68882 or the 68040's FPU (family.ts `Fpu`): fpu.rs.
pub use crate::fpu::M68kFpu as Fpu;

/// A write held back after a faulted write (family.ts `PendingWrite`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PendingWrite {
    pub addr: u32,
    pub value: u32,
    pub size: u32,
    pub fc: u32,
    pub fault: Option<BusFault>,
}

/// family.ts `TRANSLATION_CACHE_FIELDS`.
pub const TRANSLATION_CACHE_FIELDS: &[&str] = &["epoch", "fKey", "rKey", "wKey", "fDelta", "rDelta", "wDelta"];
/// family.ts `RESTART_RECORD_FIELDS`.
pub const RESTART_RECORD_FIELDS: &[&str] = &["undoReg", "undoVal", "snap", "snapSr", "snapUsp", "snapSsp", "snapMsp"];
/// family.ts `STEP_SCRATCH_FIELDS`.
pub const STEP_SCRATCH_FIELDS: &[&str] = &["instrPc", "flow", "faultPcAdj", "undoN", "msStart", "msDefer"];

/// The own fields of a TS `M68kFamily`, in their order (`Object.keys` of a 68040 at the pin, under
/// Node's type transform): the reflected state's field names and order (N7). cpu.ts's 68000 has the
/// same list without `fam`.
pub const CORE_FIELDS: &[&str] = &[
    "bus", "r", "usp", "ssp", "srHi", "x", "n", "z", "v", "c", "pc", "ird", "irc", "clock", "retired", "ipl", "nmiPrev",
    "stopped", "halted", "traceDue", "instrPc", "addrMask", "model", "table", "traceArmed", "deferRefill", "pcRelRead", "vbr",
    "faulting", "inException", "lastFault", "faultPcAt", "faultPcAdj", "fam",
];
/// The own fields of a TS `FamilyState`, in their order (as CORE_FIELDS). `onDropPages` and
/// `onDropPage` are the translator's hooks (HOST_HOOK_FIELDS, N5); they have no Rust field yet.
pub const FAMILY_STATE_FIELDS: &[&str] = &[
    "msp", "sfc", "dfc", "cacr", "caar", "snapSr", "undoN", "undoReg", "undoVal", "snap", "snapUsp", "snapSsp", "snapMsp",
    "fKey", "fDelta", "rKey", "rDelta", "wKey", "wDelta", "onDropPages", "onDropPage", "held", "attn", "ircBad", "irdBad",
    "flow", "wbq", "noHold", "rmw", "slow", "xlOn", "inject", "traceAddr", "mmu", "fpu", "fpEa", "extraClk", "frames",
    "t040", "hz040", "hz", "ms", "memClk", "msStart", "msDefer", "pIrc", "pIrd",
];

/// All 68020+ state that is not in the 68000 class (family.ts `FamilyState`), in the TS field
/// order (the reflected state keeps it).
#[derive(Clone, Debug)]
pub struct FamilyState {
    pub msp: u32,
    pub sfc: u32,
    pub dfc: u32,
    pub cacr: u32,
    pub caar: u32,
    pub snap_sr: u32,
    /// The restart checkpoint's mask: bits 0-15 the kept registers, bit 16 the kept context.
    pub undo_n: u32,
    pub undo_reg: [u8; 8],
    pub undo_val: [u32; 8],
    pub snap: [u32; 16],
    pub snap_usp: u32,
    pub snap_ssp: u32,
    pub snap_msp: u32,
    /// Last-page translation caches: key = 4 KB page | FC << 20 (-1: empty), delta = phys - log.
    pub f_key: i32,
    pub f_delta: i32,
    /// The instruction words of the page fetched from last, read in place : its key
    /// is `f_key` while translation is on (dropped with it and whenever it is set again), else the
    /// page | FC << 20 | 1 << 24. Not machine state: never saved, empty after a restore or a copy.
    pub fw: crate::guestram::FetchWindow,
    pub r_key: i32,
    pub r_delta: i32,
    pub w_key: i32,
    pub w_delta: i32,
    /// Number of held writes (`wbq.len()`).
    pub held: u32,
    /// Work before the next instruction: bit 0 a poisoned IRD, bit 1 held writes.
    pub attn: u32,
    pub irc_bad: Option<BusFault>,
    pub ird_bad: Option<BusFault>,
    /// The running instruction changed the flow of control (T0 trace).
    pub flow: bool,
    pub wbq: Vec<PendingWrite>,
    pub no_hold: bool,
    /// The fast paths' longword accesses as one bus access (`Bus::read32`/`write32`) and MOVEM's
    /// block path : exact, so on by default; off gives the word-by-word paths
    /// for the lockstep that compares the two (`M68k::set_wide`). A setting, not machine state:
    /// snapshots neither keep nor restore it.
    pub wide: bool,
    /// The lockstep's mutations of the wide paths (tests/wide.rs; 0 in every machine): 1 = the
    /// block path tests the data cache for its first transfer only; 2 = a predecrement block
    /// writes the registers in the wrong order.
    #[doc(hidden)]
    pub wide_mutate: u8,
    /// 2 while a locked read-modify-write runs.
    pub rmw: u32,
    /// Non-zero while a read must take the full path.
    pub slow: i32,
    /// Translation is not the identity (kept by the MMU).
    pub xl_on: bool,
    /// 68020/030: a value a bus-fault handler supplied in the data input buffer: (addr, value).
    pub inject: Option<(u32, u32)>,
    pub trace_addr: u32,
    pub mmu: Option<Mmu>,
    pub fpu: Option<Box<Fpu>>,
    pub fp_ea: u32,
    /// Clocks outside the 68040 cost table.
    pub extra_clk: f64,
    /// Exception frames pushed.
    pub frames: u64,
    /// The 68040 cost table, or None for the 68000-style accounting.
    pub t040: Option<&'static [u16]>,
    /// The 68020/68030 cost model (`timing020`), when the machine switches it on; None: the
    /// 68000-style accounting. Not in the TS's field list: a Rust-only addition (M10).
    pub t020: Option<alloc::boxed::Box<crate::timing020::Cost020>>,
    /// The 68040's address-register interlock table.
    pub hz040: Option<&'static [u16]>,
    /// The step's entries (`step_table040_shared`, Rust-only: both tables' fields the step needs,
    /// pre-extracted): the interpreter's step reads this; set with `t040`.
    pub th040: Option<&'static [u32; 65536]>,
    pub hz: u32,
    pub ms: Option<Box<MemSys040>>,
    pub mem_clk: f64,
    pub ms_start: f64,
    pub ms_defer: f64,
    /// Physical addresses the words in IRC and IRD were fetched from (-1: unknown).
    pub p_irc: i64,
    pub p_ird: i64,
    /// The 68040's own F-line instructions (MOVE16, CINV/CPUSH, PFLUSH, PTEST) are installed. In
    /// TS a module-level hook that mmu040.ts sets once it is loaded (family-ops.ts `lineFHooks`):
    /// on for every 68040 of a process that loads it; here per core, set by `attach_mmu040` or
    /// `enable_f040_ops`. Not state.
    pub f040_ops: bool,
    /// The translator's flight recorder beside the CPU (flight.ts `flightOf`; not saved state).
    pub flight: Option<alloc::boxed::Box<crate::jit::flight::FlightRecorder>>,
    /// The MMU's drops for the translator (family.ts `onDropPages` / `onDropPage`, closures in TS):
    /// None without a translator (the TS's null hooks); the engine drains the log whenever
    /// interpreter code returns to it, before it reads the TLB or the dispatcher again. Not state.
    pub jit_drops: Option<JitDrops>,
}

/// The MMU's drop log for the translator, with the engine's pending word : every entry sets
/// the word the engine shares with the code-write log, so that one test after an interpreted
/// instruction says whether either log holds anything (the engine clears it as it drains both).
#[derive(Clone, Debug, Default)]
pub struct JitDrops {
    list: Vec<JitDrop>,
    pending: alloc::rc::Rc<core::cell::Cell<bool>>,
}
impl JitDrops {
    /// An empty log whose entries set `pending`.
    pub fn new(pending: alloc::rc::Rc<core::cell::Cell<bool>>) -> Self {
        JitDrops { list: Vec::new(), pending }
    }
    pub fn push(&mut self, d: JitDrop) {
        self.list.push(d);
        if crate::timing040::step_mutation() != 4 {
            self.pending.set(true);
        }
    }
    pub fn is_empty(&self) -> bool {
        self.list.is_empty()
    }
    /// The entries so far, in order; the log is empty after.
    pub fn take(&mut self) -> Vec<JitDrop> {
        core::mem::take(&mut self.list)
    }
}

/// One MMU drop the translator is told of (family.ts `onDropPages` / `onDropPage`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum JitDrop {
    /// Every ATC entry went.
    All,
    /// Only data translations may have changed (a data transparent-translation register, or a
    /// PTEST, which searches and loads the ATC but changes no translation): the instruction side
    /// (the dispatcher's code pages) stays.
    Data,
    /// An instruction transparent-translation register changed from `old` to `new` (the view
    /// unchanged): only code pages either one matches may translate differently.
    Itt { old: u32, new: u32 },
    /// One ATC entry went (an instruction entry or a data entry; its pages from `addr`, 2^shift bytes).
    Page { instr: bool, addr: u32, shift: u32, s: u32 },
}

impl Default for FamilyState {
    fn default() -> Self {
        FamilyState {
            msp: 0,
            sfc: 0,
            dfc: 0,
            cacr: 0,
            caar: 0,
            snap_sr: 0,
            undo_n: 0,
            undo_reg: [0; 8],
            undo_val: [0; 8],
            snap: [0; 16],
            snap_usp: 0,
            snap_ssp: 0,
            snap_msp: 0,
            f_key: -1,
            f_delta: 0,
            fw: crate::guestram::FetchWindow::EMPTY,
            r_key: -1,
            r_delta: 0,
            w_key: -1,
            w_delta: 0,
            held: 0,
            attn: 0,
            irc_bad: None,
            ird_bad: None,
            flow: false,
            wbq: Vec::new(),
            no_hold: false,
            wide: true,
            wide_mutate: 0,
            rmw: 0,
            slow: 0,
            xl_on: false,
            inject: None,
            trace_addr: 0,
            mmu: None,
            fpu: None,
            fp_ea: 0,
            extra_clk: 0.0,
            frames: 0,
            t040: None,
            t020: None,
            hz040: None,
            th040: None,
            hz: 0,
            ms: None,
            mem_clk: 0.0,
            ms_start: 0.0,
            ms_defer: 0.0,
            p_irc: -1,
            p_ird: -1,
            f040_ops: false,
            flight: None,
            jit_drops: None,
        }
    }
}

impl FamilyState {
    /// Drops the last-page caches (called by the MMU on every change).
    pub fn drop_pages(&mut self) {
        self.f_key = -1;
        self.fw = crate::guestram::FetchWindow::EMPTY;
        self.r_key = -1;
        self.w_key = -1;
        if let Some(l) = self.jit_drops.as_mut() {
            l.push(JitDrop::All);
        }
    }
    /// Drops the last-page caches; the translator drops its data translations only.
    pub fn drop_data(&mut self) {
        self.f_key = -1;
        self.fw = crate::guestram::FetchWindow::EMPTY;
        self.r_key = -1;
        self.w_key = -1;
        if let Some(l) = self.jit_drops.as_mut() {
            l.push(JitDrop::Data);
        }
    }
    /// Drops the last-page caches; the translator drops the code pages an ITT change may move.
    pub fn drop_itt(&mut self, old: u32, new: u32) {
        self.f_key = -1;
        self.fw = crate::guestram::FetchWindow::EMPTY;
        self.r_key = -1;
        self.w_key = -1;
        if let Some(l) = self.jit_drops.as_mut() {
            l.push(JitDrop::Itt { old, new });
        }
    }
    /// Drops the last-page caches only.
    pub fn drop_caches(&mut self) {
        self.f_key = -1;
        self.fw = crate::guestram::FetchWindow::EMPTY;
        self.r_key = -1;
        self.w_key = -1;
    }
    /// One ATC entry went.
    pub fn drop_page(&mut self, instr: bool, addr: u32, shift: u32, s: u32) {
        self.f_key = -1;
        self.fw = crate::guestram::FetchWindow::EMPTY;
        self.r_key = -1;
        self.w_key = -1;
        if let Some(l) = self.jit_drops.as_mut() {
            l.push(JitDrop::Page { instr, addr, shift, s });
        }
    }
    /// The address a format $2 frame carries for `vec`.
    pub fn trace_addr_for(&self, vec: u32, instr_pc: u32) -> u32 {
        if vec == v::TRACE { self.trace_addr } else { instr_pc }
    }
}

/// family.ts `FamilyOptions`.
#[derive(Clone, Copy, Debug)]
pub struct FamilyOptions {
    /// The 68040 cost model (default on for the 68040).
    pub timing040: bool,
    /// The 68040's address-register interlocks, with the cost model (default on).
    pub interlocks: bool,
    /// The specialised handlers for the most interpreted 68040 opcodes (`spec040`: the same
    /// handler bodies with constant addressing modes and sizes). Default off (project decision
    /// 28 Nov 2026: x1.025 on the Pi 5's busy phase, exact; kept as a switch, and the
    /// lockstep against the reference handlers as a test tool).
    pub specialised: bool,
    /// The 68020/68030 cost model (`timing020`, the A4000 plan's M10): default off, so that every
    /// machine keeps its clocks until it switches the model on. Ignored on the 68040.
    pub timing020: bool,
    /// The cost model's settings (wait states, burst), when `timing020` is on.
    pub timing020_opts: crate::timing020::Timing020Options,
}
impl Default for FamilyOptions {
    fn default() -> Self {
        FamilyOptions {
            timing040: true,
            interlocks: true,
            specialised: false,
            timing020: false,
            timing020_opts: crate::timing020::Timing020Options { wait: 0, burst: false },
        }
    }
}

/// The restart checkpoint's mask bits.
const KEPT_REGS: u32 = 0xffff;
const KEPT_CONTEXT: u32 = 0x10000;
/// 030 SSW SIZE code -> bytes.
const SIZE_OF: [u32; 4] = [4, 1, 2, 3];
/// Marker in a format $B frame's first frame word: the frame was written by this core.
const FRAME_MARK: u32 = 0x6ad0;
/// Format $7 SSW bits and the write-back status's valid bit.
const SSW_CT: u32 = 0x2000;
const SSW_CM: u32 = 0x1000;
const SSW_MA: u32 = 0x0800;
const SSW_ATC: u32 = 0x0400;
const SSW_LK: u32 = 0x0200;
const SSW_RW: u32 = 0x0100;
const WB_VALID: u32 = 0x80;

/// `e` with the size of the operand it belongs to (family.ts `operandFault`; `e` is an AccessFault).
fn operand_fault(e: BusFault, size: u32) -> BusFault {
    let a = e.acc.expect("operandFault of an AccessFault");
    if a.size == size { e } else { BusFault::access(e.addr, e.write, e.fc, e.program, size, a.atc, a.misaligned, a.locked) }
}

/// SIZE, TT and TM of a transfer (family.ts `transferBits`).
fn transfer_bits(size: u32, fc: u32, prefetch: bool) -> u32 {
    let siz = match size {
        1 => 1,
        2 => 2,
        16 => 3,
        _ => 0,
    };
    let code = fc & 7;
    let mut tt = if size == 16 { 1 } else { 0 };
    let tm;
    if prefetch {
        tm = if code & 4 != 0 { 6 } else { 2 };
    } else if code == 1 || code == 5 {
        tm = code;
    } else if code == 2 || code == 6 {
        tm = code - 1;
    } else {
        tt = 2;
        tm = code;
    }
    (siz << 5) | (tt << 3) | tm
}

/// WB2D and WB3D: the operand in the low bits.
fn register_aligned(v: u32, size: u32) -> u32 {
    match size {
        1 => v & 0xff,
        2 => v & 0xffff,
        _ => v,
    }
}

/// WB1D: each operand byte at the data bus position its address selects.
fn on_bus_lanes(v: u32, size: u32, addr: u32) -> u32 {
    let mut out = 0u32;
    for k in 0..size {
        // JS: `v >>> (8 * (size - 1 - k))` shifts mod 32
        let byte = v.wrapping_shr(8 * (size - 1 - k)) & 0xff;
        let pos = addr.wrapping_add(k) & 3;
        out |= byte << (24 - 8 * pos);
    }
    out
}

impl<B: Bus> M68k<B> {
    /// family.ts `new M68kFamily(bus, model, opts)` (no FPU: N4).
    pub fn new_family(bus: B, model: CpuModel, opts: FamilyOptions) -> Self {
        assert!(model >= CpuModel::M68020, "M68kFamily: 68020 or later");
        let mut c = M68k::new(bus, model);
        crate::family_ops::install_family_ops(&mut c.table, model);
        let mut fam = FamilyState::default();
        if model >= CpuModel::M68040 && opts.timing040 {
            fam.t040 = Some(cost040_shared());
            fam.th040 = Some(step_table040_shared().try_into().expect("65536 entries"));
            if opts.interlocks {
                fam.hz040 = Some(hazard040_shared());
            }
        }
        c.fam = Some(Box::new(fam));
        if opts.timing020 {
            c.set_timing020(Some(opts.timing020_opts));
        }
        if opts.specialised && model >= CpuModel::M68040 {
            crate::spec040::install(&mut c.table);
        }
        c
    }

    #[inline(always)]
    pub(crate) fn f(&mut self) -> &mut FamilyState {
        match self.fam.as_deref_mut() {
            Some(f) => f,
            None => unreachable!("a family method on a 68000 core"),
        }
    }
    #[inline(always)]
    pub(crate) fn fr(&self) -> &FamilyState {
        match self.fam.as_deref() {
            Some(f) => f,
            None => unreachable!("a family method on a 68000 core"),
        }
    }

    // ---- status register: T1 T0 S M, ISP and MSP --------------------------------------------

    pub(crate) fn fam_set_sr(&mut self, v: u32) {
        let v = v & 0xf71f;
        self.set_ccr(v);
        let old = self.sr_hi;
        self.sr_hi = v & 0xff00;
        if ((old ^ v) & 0x3000) == 0 {
            return;
        }
        let sp = self.r[15];
        if old & 0x2000 == 0 {
            self.usp = sp;
        } else if old & 0x1000 != 0 {
            self.f().msp = sp;
        } else {
            self.ssp = sp;
        }
        self.r[15] = if v & 0x2000 == 0 {
            self.usp
        } else if v & 0x1000 != 0 {
            self.fr().msp
        } else {
            self.ssp
        };
    }
    pub fn isp(&self) -> u32 {
        if (self.sr_hi & 0x3000) == 0x2000 { self.r[15] } else { self.ssp }
    }
    pub fn msp(&self) -> u32 {
        if (self.sr_hi & 0x3000) == 0x3000 { self.r[15] } else { self.fr().msp }
    }
    pub fn set_isp(&mut self, v: u32) {
        if (self.sr_hi & 0x3000) == 0x2000 {
            self.r[15] = v;
        } else {
            self.ssp = v;
        }
    }
    pub fn set_msp(&mut self, v: u32) {
        if (self.sr_hi & 0x3000) == 0x3000 {
            self.r[15] = v;
        } else {
            self.f().msp = v;
        }
    }
    pub(crate) fn fam_get_ssp(&self) -> u32 {
        if self.sr_hi & 0x1000 != 0 { self.msp() } else { self.isp() }
    }
    pub(crate) fn fam_enter_exception(&mut self) -> u32 {
        let old = self.sr();
        self.set_sr((old | 0x2000) & !0xc000);
        old
    }

    // ---- memory ------------------------------------------------------------------------------

    /// Logical to physical for this access (identity without an MMU).
    pub fn xlate(&mut self, a: u32, fc: u32, write: u32, size: u32) -> R<u32> {
        let fam = self.f();
        if fam.mmu.is_none() || !fam.xl_on {
            return Ok(a);
        }
        let k = ((a >> 12) | (fc << 20)) as i32;
        let instr = (fc & 3) == 2;
        if instr {
            if k == fam.f_key {
                return Ok(a.wrapping_add(fam.f_delta as u32));
            }
        } else if write != 0 {
            if k == fam.w_key {
                return Ok(a.wrapping_add(fam.w_delta as u32));
            }
        } else if k == fam.r_key {
            return Ok(a.wrapping_add(fam.r_delta as u32));
        }
        let p = self.mmu_translate(a, fc, write, size)?;
        let fam = self.f();
        let shift = match fam.mmu.as_ref() {
            Some(m) => m.cache_shift(),
            None => unreachable!(),
        };
        if shift == 12 {
            let d = p.wrapping_sub(a) as i32;
            if instr {
                fam.f_key = k;
                fam.f_delta = d;
                fam.fw = crate::guestram::FetchWindow::EMPTY;
            } else if write != 0 {
                fam.w_key = k;
                fam.w_delta = d;
            } else {
                fam.r_key = k;
                fam.r_delta = d;
            }
        }
        Ok(p)
    }
    /// `Mmu.translate`.
    fn mmu_translate(&mut self, a: u32, fc: u32, write: u32, size: u32) -> R<u32> {
        self.with_mmu(|m, cx| m.translate(cx, a, fc, write, size))
    }
    /// `xlate` without side effects: the ATC's answer, or -1.
    pub fn xprobe(&mut self, a: u32, fc: u32, write: u32) -> i64 {
        let fam = self.fr();
        match fam.mmu.as_ref() {
            None => a as i64,
            Some(_) if !fam.xl_on => a as i64,
            Some(m) => m.probe(a, fc, write),
        }
    }

    /// Reads `size` bytes (1, 2, 4) at `a` with function code `fc`; any alignment.
    pub fn rd(&mut self, a: u32, size: u32, fc: u32) -> R<u32> {
        let inj = self.fr().inject;
        let r = self.rd_inner(a, size, fc, inj);
        match r {
            Ok(v) => Ok(v),
            Err(e) => {
                if e.acc.is_some() {
                    return Err(if self.model >= CpuModel::M68040 { operand_fault(e, size) } else { e });
                }
                if !e.address {
                    let locked = self.fr().rmw != 0;
                    return Err(BusFault::access(a, false, fc, false, size, false, false, locked));
                }
                Err(e)
            }
        }
    }
    fn rd_inner(&mut self, a: u32, size: u32, fc: u32, inj: Option<(u32, u32)>) -> R<u32> {
        let v = self.rd_raw(a, size, fc)?;
        if self.fr().ms.is_some() && inj.is_none_or(|(ia, _)| ia != a) {
            self.ms_slow(a, fc, 0)?;
        }
        Ok(v)
    }
    /// The memory system's clocks for an access the slow path made (N3).
    fn ms_slow(&mut self, a: u32, fc: u32, write: u32) -> R<()> {
        if self.fr().rmw != 0 || self.in_exception {
            return Ok(());
        }
        let p = self.xlate(a, fc, write, 1)?;
        let fam = self.f();
        let now = fam.ms_start + fam.mem_clk;
        let c = fam.ms.as_mut().expect("ms").data(p, write, now);
        if c != 0 {
            fam.mem_clk += c as f64;
            self.pins.clock += c as f64;
        }
        Ok(())
    }
    /// The same for a fast-path access at physical `p` (the hit test inline, as in TS).
    fn ms_fast(&mut self, p: u32, write: u32) {
        let in_exc = self.in_exception;
        let fam = self.f();
        let rmw = fam.rmw;
        let now = fam.ms_start + fam.mem_clk;
        let ms = fam.ms.as_mut().expect("ms");
        let pi = ms.ms_page[(p >> 12) as usize];
        let c = if pi >= 0 {
            let i = (pi - ((p & 0xfff) >> 4) as i32) as usize;
            let v = ms.dmap(i);
            if if write == 0 { (v & 1) != 0 } else { v == 3 } {
                return;
            }
            if in_exc || rmw != 0 {
                return;
            }
            ms.data_miss(i, write, now)
        } else {
            if pi == -1 || in_exc || rmw != 0 {
                return;
            }
            ms.ms_costs.device
        };
        if c != 0 {
            fam.mem_clk += c as f64;
            self.pins.clock += c as f64;
        }
    }
    fn rd_raw(&mut self, a: u32, size: u32, fc: u32) -> R<u32> {
        if let Some((ia, iv)) = self.fr().inject {
            if ia == a {
                let fam = self.f();
                fam.inject = None;
                fam.slow -= 1;
                return Ok(iv);
            }
        }
        let w = self.fr().rmw;
        if size == 1 {
            let p = self.xlate(a, fc, w, 1)?;
            return self.bus.read8(&mut self.pins, p, fc);
        }
        if size == 2 {
            if a & 1 == 0 {
                let p = self.xlate(a, fc, w, 2)?;
                return self.bus.read16(&mut self.pins, p, fc);
            }
            let hi = self.rd_byte(a, fc, a)?;
            let lo = self.rd_byte(a.wrapping_add(1), fc, a)?;
            return Ok((hi << 8) | lo);
        }
        if a & 1 == 0 && (a & 0xfff) <= 0xffc {
            let p = self.xlate(a, fc, w, 4)?;
            let hi = self.bus.read16(&mut self.pins, p, fc)?;
            let lo = self.bus.read16(&mut self.pins, p.wrapping_add(2), fc)?;
            return Ok((hi << 16) | lo);
        }
        let r = self.rd_raw_split(a, fc);
        r.map_err(|e| if self.model >= CpuModel::M68040 { misaligned_fault(e, a) } else { e })
    }
    fn rd_raw_split(&mut self, a: u32, fc: u32) -> R<u32> {
        if a & 1 == 0 {
            let hi = self.rd_raw(a, 2, fc)?;
            let lo = self.rd_raw(a.wrapping_add(2), 2, fc)?;
            return Ok((hi << 16) | lo);
        }
        let b0 = self.rd_byte(a, fc, a)?;
        let mid = self.rd_raw(a.wrapping_add(1), 2, fc)?;
        let b3 = self.rd_byte(a.wrapping_add(3), fc, a)?;
        Ok((b0 << 24) | (mid << 8) | b3)
    }
    fn rd_byte(&mut self, a: u32, fc: u32, first: u32) -> R<u32> {
        let w = self.fr().rmw;
        let r = match self.xlate(a, fc, w, 1) {
            Ok(p) => self.bus.read8(&mut self.pins, p, fc),
            Err(e) => Err(e),
        };
        r.map_err(|e| misaligned_fault(e, first))
    }

    /// Writes `size` bytes; a faulting write is held back.
    pub fn wr(&mut self, a: u32, v: u32, size: u32, fc: u32) -> R<()> {
        if self.fr().held != 0 {
            return self.hold(a, v, size, fc, None);
        }
        let r = match self.wr_now(a, v, size, fc) {
            Ok(()) if self.fr().ms.is_some() => self.ms_slow(a, fc, 1),
            r => r,
        };
        match r {
            Ok(()) => Ok(()),
            Err(e) => {
                if e.address {
                    return Err(e);
                }
                let is040 = self.model >= CpuModel::M68040;
                let f = if e.acc.is_some() {
                    if is040 { operand_fault(e, size) } else { e }
                } else {
                    BusFault::access(a, true, fc, false, size, false, false, false)
                };
                if self.in_exception || self.fr().no_hold {
                    return Err(if is040 { f } else { e });
                }
                self.hold(a, v, size, fc, Some(f))
            }
        }
    }
    fn wr_now(&mut self, a: u32, v: u32, size: u32, fc: u32) -> R<()> {
        if size == 1 {
            let p = self.xlate(a, fc, 1, 1)?;
            return self.bus.write8(&mut self.pins, p, v & 0xff, fc);
        }
        if size == 2 && a & 1 == 0 && (a & 0xfff) != 0xfff {
            let p = self.xlate(a, fc, 1, 2)?;
            return self.bus.write16(&mut self.pins, p, v & 0xffff, fc);
        }
        if size == 4 && a & 1 == 0 && (a & 0xfff) <= 0xffc {
            let p = self.xlate(a, fc, 1, 4)?;
            self.bus.write16(&mut self.pins, p, (v >> 16) & 0xffff, fc)?;
            return self.bus.write16(&mut self.pins, p.wrapping_add(2), v & 0xffff, fc);
        }
        // Misaligned or page-crossing: translate every byte first, so a fault writes nothing.
        let mut phys = [0u32; 4];
        for i in 0..size {
            match self.xlate(a.wrapping_add(i), fc, 1, 1) {
                Ok(p) => phys[i as usize] = p,
                Err(e) => return Err(misaligned_fault(e, a)),
            }
        }
        for i in 0..size {
            self.bus.write8(&mut self.pins, phys[i as usize], v.wrapping_shr(8 * (size - 1 - i)) & 0xff, fc)?;
        }
        Ok(())
    }
    /// Holds back the faulted write (`fault` set) or a later write of the same instruction.
    fn hold(&mut self, addr: u32, value: u32, size: u32, fc: u32, fault: Option<BusFault>) -> R<()> {
        let model = self.model;
        let fam = self.f();
        let first = if !fam.wbq.is_empty() { fam.wbq[0].fault } else { fault }.expect("a held write's fault");
        let room = if model < CpuModel::M68040 {
            1
        } else if first.acc.is_some_and(|a| a.atc) {
            2
        } else {
            3
        };
        if fam.wbq.len() == room {
            fam.wbq.clear();
            fam.held = 0;
            fam.attn &= !2;
            return Err(first);
        }
        fam.wbq.push(PendingWrite { addr, value, size, fc, fault });
        fam.held = fam.wbq.len() as u32;
        fam.attn |= 2;
        Ok(())
    }

    /// A bus error on a fast-path access, reported with the access's size.
    fn bus_fault(&self, e: BusFault, a: u32, write: bool, fc: u32, size: u32) -> BusFault {
        if !e.address && e.acc.is_none() {
            return BusFault::access(a, write, fc, false, size, false, false, self.fr().rmw != 0);
        }
        e
    }

    /// The fast path's physical address for a data read or write, or None (family.ts inline).
    #[inline(always)]
    fn fast_phys(&self, a: u32, fc: u32, write: bool) -> Option<u32> {
        let fam = self.fr();
        if !fam.xl_on {
            return Some(a);
        }
        let k = ((a >> 12) | (fc << 20)) as i32;
        if write {
            if k == fam.w_key { Some(a.wrapping_add(fam.w_delta as u32)) } else { None }
        } else if k == fam.r_key {
            Some(a.wrapping_add(fam.r_delta as u32))
        } else {
            None
        }
    }

    pub(crate) fn fam_read8(&mut self, a: u32) -> R<u32> {
        self.tick(4);
        let fc = self.read_fc();
        if self.fr().slow == 0 {
            if let Some(p) = self.fast_phys(a, fc, false) {
                let v = match self.bus.read8(&mut self.pins, p, fc) {
                    Ok(v) => v,
                    Err(e) => return Err(self.bus_fault(e, a, false, fc, 1)),
                };
                if self.fr().ms.is_some() {
                    self.ms_fast(p, 0);
                }
                return Ok(v);
            }
        }
        self.rd(a, 1, fc)
    }
    pub(crate) fn fam_read16(&mut self, a: u32) -> R<u32> {
        self.tick(4);
        let fc = self.read_fc();
        if a & 1 == 0 && self.fr().slow == 0 {
            if let Some(p) = self.fast_phys(a, fc, false) {
                let v = match self.bus.read16(&mut self.pins, p, fc) {
                    Ok(v) => v,
                    Err(e) => return Err(self.bus_fault(e, a, false, fc, 2)),
                };
                if self.fr().ms.is_some() {
                    self.ms_fast(p, 0);
                }
                return Ok(v);
            }
        }
        self.rd(a, 2, fc)
    }
    pub(crate) fn fam_read32(&mut self, a: u32) -> R<u32> {
        self.tick(8);
        let fc = self.read_fc();
        if a & 1 == 0 && (a & 0xfff) <= 0xffc && self.fr().slow == 0 {
            if let Some(p) = self.fast_phys(a, fc, false) {
                let r = if self.fr().wide {
                    self.bus.read32(&mut self.pins, p, fc)
                } else {
                    match self.bus.read16(&mut self.pins, p, fc) {
                        Ok(hi) => self.bus.read16(&mut self.pins, p.wrapping_add(2), fc).map(|lo| (hi << 16) | lo),
                        Err(e) => Err(e),
                    }
                };
                let v = match r {
                    Ok(v) => v,
                    Err(e) => return Err(self.bus_fault(e, a, false, fc, 4)),
                };
                if self.fr().ms.is_some() {
                    self.ms_fast(p, 0);
                }
                return Ok(v);
            }
        }
        self.rd(a, 4, fc)
    }
    /// Whether a data access at physical `p` (`write` 0 or 1) is a data-cache hit now: `ms_fast`'s
    /// own test, which returns at once on a hit and changes nothing.
    #[inline(always)]
    fn ms_hit(&self, p: u32, write: u32) -> bool {
        let ms = self.fr().ms.as_ref().expect("ms");
        let pi = ms.ms_page[(p >> 12) as usize];
        if pi < 0 {
            return false;
        }
        let v = ms.dmap((pi - ((p & 0xfff) >> 4) as i32) as usize);
        if write == 0 { (v & 1) != 0 } else { v == 3 }
    }

    /// MOVEM.L's register loads (`mask` from bit 0, at `a`, `a + 4`, ...) on the fast path in one
    /// go (`FamilyState::wide`): the leading transfers that `fam_read32`
    /// would take on its fast path, each with the same clock tick, bus read, fault and data-cache
    /// test in the same order. What may not change between them is tested once (the function
    /// code, `slow`, the page's key: nothing on the fast path changes them); a data-cache test is
    /// left out only where the previous transfer's line tested as a hit just before (a hit test
    /// changes nothing and nothing else touches the cache in between). Returns the address and
    /// the mask still to move, one by one, as before.
    pub(crate) fn fam_movem_load(&mut self, mut a: u32, mut mask: u32) -> R<(u32, u32)> {
        let fam = self.fr();
        if !fam.wide || fam.slow != 0 || a & 1 != 0 {
            return Ok((a, mask));
        }
        let mutate = fam.wide_mutate;
        let fc = self.read_fc();
        let page = a >> 12;
        let Some(mut p) = self.fast_phys(a, fc, false) else { return Ok((a, mask)) };
        let ms = self.fr().ms.is_some();
        let mut hit_line = u32::MAX;
        while mask != 0 && a >> 12 == page && (a & 0xfff) <= 0xffc {
            self.tick(8);
            let v = match self.bus.read32(&mut self.pins, p, fc) {
                Ok(v) => v,
                Err(e) => return Err(self.bus_fault(e, a, false, fc, 4)),
            };
            if ms && p >> 4 != hit_line {
                self.ms_fast(p, 0);
                hit_line = if mutate == 1 || self.ms_hit(p, 0) { p >> 4 } else { u32::MAX };
            }
            self.r[mask.trailing_zeros() as usize] = v;
            mask &= mask - 1;
            a = a.wrapping_add(4);
            p = p.wrapping_add(4);
        }
        Ok((a, mask))
    }

    /// MOVEM.L's register stores the same way: `predec` as `MOVEM list,-(An)` moves them (mask bit
    /// i is register 15 - i, each written at the address 4 below the last, `a` the address
    /// before the first), else from bit 0 upwards at `a`, `a + 4`, ...: the leading transfers
    /// `wr_fast` would take on its fast path. A write the bus refuses (not an address error)
    /// takes `wr_fast`'s full path for that transfer and ends the block. Returns the address (the
    /// last one written for `predec`, else the next) and the mask still to move.
    pub(crate) fn fam_movem_store(&mut self, mut a: u32, mut mask: u32, predec: bool) -> R<(u32, u32)> {
        let fam = self.fr();
        if !fam.wide || fam.held != 0 || a & 1 != 0 || mask == 0 {
            return Ok((a, mask));
        }
        let mutate = fam.wide_mutate;
        let fc = self.data_fc();
        let first = if predec { a.wrapping_sub(4) } else { a };
        let page = first >> 12;
        let Some(p0) = self.fast_phys(first, fc, true) else { return Ok((a, mask)) };
        let delta = p0.wrapping_sub(first);
        let ms = self.fr().ms.is_some();
        let mut hit_line = u32::MAX;
        while mask != 0 {
            let at = if predec { a.wrapping_sub(4) } else { a };
            if at >> 12 != page || (at & 0xfff) > 0xffc {
                break;
            }
            let bit = if mutate == 2 && predec && mask.count_ones() > 1 { 31 - mask.leading_zeros() } else { mask.trailing_zeros() };
            let v = self.r[(if predec { 15 - bit } else { bit }) as usize];
            self.tick(8);
            let p = at.wrapping_add(delta);
            match self.bus.write32(&mut self.pins, p, v, fc) {
                Ok(()) => {
                    if ms && p >> 4 != hit_line {
                        self.ms_fast(p, 1);
                        hit_line = if mutate == 1 || self.ms_hit(p, 1) { p >> 4 } else { u32::MAX };
                    }
                }
                Err(e) => {
                    if e.address {
                        return Err(e);
                    }
                    self.wr(at, v, 4, fc)?;
                    mask &= !(1 << bit);
                    return Ok((if predec { at } else { at.wrapping_add(4) }, mask));
                }
            }
            mask &= !(1 << bit);
            a = if predec { at } else { at.wrapping_add(4) };
        }
        Ok((a, mask))
    }

    /// The 68000's extra read (cpu.ts readExtra16): the memory system charges nothing for it.
    pub(crate) fn fam_read_extra16(&mut self, a: u32) -> R<u32> {
        if self.fr().ms.is_none() {
            return self.fam_read16(a);
        }
        let ms = self.f().ms.take();
        let r = self.fam_read16(a);
        self.f().ms = ms;
        r
    }
    pub(crate) fn fam_write8(&mut self, a: u32, v: u32) -> R<()> {
        self.tick(4);
        self.wr_fast(a, v & 0xff, 1)
    }
    pub(crate) fn fam_write16(&mut self, a: u32, v: u32) -> R<()> {
        self.tick(4);
        self.wr_fast(a, v & 0xffff, 2)
    }
    pub(crate) fn fam_write32(&mut self, a: u32, v: u32) -> R<()> {
        self.tick(8);
        self.wr_fast(a, v, 4)
    }
    pub(crate) fn fam_write32_lo(&mut self, a: u32, v: u32) -> R<()> {
        self.tick(8);
        self.wr_fast(a, v, 4)
    }
    fn wr_fast(&mut self, a: u32, v: u32, size: u32) -> R<()> {
        let fc = self.data_fc();
        if self.fr().held == 0 && (size == 1 || (a & 1 == 0 && (a & 0xfff) <= 0x1000 - size)) {
            if let Some(p) = self.fast_phys(a, fc, true) {
                let r = if size == 1 {
                    self.bus.write8(&mut self.pins, p, v, fc)
                } else if size == 2 {
                    self.bus.write16(&mut self.pins, p, v, fc)
                } else if self.fr().wide {
                    self.bus.write32(&mut self.pins, p, v, fc)
                } else {
                    match self.bus.write16(&mut self.pins, p, (v >> 16) & 0xffff, fc) {
                        Ok(()) => self.bus.write16(&mut self.pins, p.wrapping_add(2), v & 0xffff, fc),
                        Err(e) => Err(e),
                    }
                };
                match r {
                    Ok(()) => {
                        if self.fr().ms.is_some() {
                            self.ms_fast(p, 1);
                        }
                        return Ok(());
                    }
                    Err(e) => {
                        if e.address {
                            return Err(e);
                        }
                        // A device refused it: take the full path, which holds the faulted write.
                    }
                }
            }
        }
        self.wr(a, v, size, fc)
    }

    /// One instruction-stream word; a fault is deferred until the word is used. (inlined into
    /// the family's prefetch, extension-word and jump paths, which call it, not `fetch`, the
    /// dispatcher:; the slow path is out of line)
    #[inline(always)]
    pub(crate) fn fam_fetch(&mut self) -> R<u32> {
        let a = self.pc;
        if a & 1 == 0 && self.fr().irc_bad.is_none() {
            let fc = if self.sr_hi & 0x2000 != 0 { 6 } else { 2 };
            let fam = self.fr();
            let k = ((a >> 12) | (fc << 20)) as i32;
            // the page fetched from last, in place: the word read16 would answer, without the bus
            let wk = if fam.xl_on { k } else { k | 1 << 24 };
            if wk == fam.fw.key {
                let v = fam.fw.word(a & 0xfff);
                let p = a.wrapping_add(fam.fw.delta);
                self.tick(4);
                self.pc = a.wrapping_add(2);
                self.f().p_irc = p as i64;
                return Ok(v);
            }
            let p = if !fam.xl_on {
                Some(a)
            } else if k == fam.f_key {
                Some(a.wrapping_add(fam.f_delta as u32))
            } else {
                None
            };
            if let Some(p) = p {
                // (a bus error here is swallowed: the full path below defers it)
                if let Ok(v) = self.bus.read16(&mut self.pins, p, fc) {
                    self.tick(4);
                    self.pc = a.wrapping_add(2);
                    if let Some(w) = self.bus.fetch_window(p, wk, p.wrapping_sub(a)) {
                        self.f().fw = w;
                    }
                    self.f().p_irc = p as i64;
                    return Ok(v);
                }
            }
        }
        self.fetch_slow()
    }
    #[inline(never)]
    fn fetch_slow(&mut self) -> R<u32> {
        let a = self.pc;
        if a & 1 != 0 {
            return Err(BusFault::new(true, a, false, self.prog_fc(), true));
        }
        self.tick(4);
        self.pc = a.wrapping_add(2);
        let fc = if self.sr_hi & 0x2000 != 0 { 6 } else { 2 };
        self.f().p_irc = -1;
        let r = match self.ixlate(a, fc) {
            Ok(p) => self.bus.read16(&mut self.pins, p, fc).map(|v| (p, v)),
            Err(e) => Err(e),
        };
        match r {
            Ok((p, v)) => {
                let fam = self.f();
                fam.irc_bad = None;
                fam.p_irc = p as i64;
                Ok(v)
            }
            Err(e) => {
                if e.address {
                    return Err(e);
                }
                self.f().irc_bad = Some(if e.acc.is_some() { e } else { BusFault::access(a, false, fc, true, 2, false, false, false) });
                Ok(0)
            }
        }
    }
    /// Instruction-space translation.
    pub fn ixlate(&mut self, a: u32, fc: u32) -> R<u32> {
        if self.fr().mmu.is_none() { Ok(a) } else { self.xlate(a, fc, 0, 2) }
    }
    pub(crate) fn fam_ext(&mut self) -> R<u32> {
        if let Some(bad) = self.fr().irc_bad {
            return Err(bad);
        }
        let v = self.irc;
        self.irc = self.fam_fetch()?;
        Ok(v)
    }
    /// IRC as an extension word without a refill (the caller refills or jumps).
    pub fn take_irc(&mut self) -> R<u32> {
        if let Some(bad) = self.fr().irc_bad {
            return Err(bad);
        }
        Ok(self.irc)
    }
    pub(crate) fn fam_prefetch(&mut self) -> R<()> {
        self.pc_rel_read = false;
        let fam = self.fr();
        if fam.irc_bad.is_some() || fam.ird_bad.is_some() {
            return self.prefetch_poisoned();
        }
        self.ird = self.irc;
        let p = self.fr().p_irc;
        self.f().p_ird = p;
        self.irc = self.fam_fetch()?;
        Ok(())
    }
    fn prefetch_poisoned(&mut self) -> R<()> {
        let fam = self.f();
        if fam.irc_bad.is_some() {
            fam.ird_bad = fam.irc_bad;
            fam.attn |= 1;
        } else {
            fam.ird_bad = None;
            fam.attn &= !1;
        }
        fam.p_ird = fam.p_irc;
        self.ird = self.irc;
        self.irc = self.fam_fetch()?;
        Ok(())
    }
    pub(crate) fn fam_jump(&mut self, target: u32) -> R<()> {
        self.defer_refill = false;
        self.f().flow = true;
        if target & 1 != 0 {
            self.fault_pc_at = self.instr_pc as i64;
            return Err(BusFault::new(true, target, false, self.prog_fc(), true));
        }
        self.pc = target;
        self.irc = self.fam_fetch()?;
        self.fam_prefetch()
    }

    // ---- effective addresses: the 68020 extension words -------------------------------------

    pub(crate) fn fam_indexed(&mut self, base: u32) -> R<u32> {
        let e = self.ext()?;
        let mut base = base;
        let mut xi = 0u32;
        if e & 0x100 == 0 || e & 0x40 == 0 {
            let xr = self.r[((e >> 12) & 15) as usize];
            xi = (if e & 0x800 != 0 { xr } else { sext16(xr) }) << ((e >> 9) & 3);
        }
        if e & 0x100 == 0 {
            return Ok(base.wrapping_add(xi).wrapping_add(sext8(e)));
        }
        if e & 0x80 != 0 {
            base = 0;
        }
        let mut bd = 0u32;
        let bds = (e >> 4) & 3;
        if bds == 2 {
            bd = sext16(self.ext()?);
        } else if bds == 3 {
            bd = self.ext32()?;
        }
        let iis = e & 7;
        self.tick(2);
        if iis == 0 {
            return Ok(base.wrapping_add(bd).wrapping_add(xi));
        }
        let ods = iis & 3;
        let od = if ods == 2 {
            sext16(self.ext()?)
        } else if ods == 3 {
            self.ext32()?
        } else {
            0
        };
        if iis & 4 != 0 {
            let ptr = self.read32(base.wrapping_add(bd))?;
            return Ok(ptr.wrapping_add(xi).wrapping_add(od));
        }
        let ptr = self.read32(base.wrapping_add(bd).wrapping_add(xi))?;
        Ok(ptr.wrapping_add(od))
    }

    // ---- exceptions --------------------------------------------------------------------------

    pub(crate) fn fam_exception(&mut self, vec: u32, push_pc: u32, busy: u32) -> R<()> {
        self.in_exception = true;
        let r = self.fam_exception_body(vec, push_pc, busy);
        self.in_exception = false;
        r
    }
    fn fam_exception_body(&mut self, vec: u32, push_pc: u32, busy: u32) -> R<()> {
        let old = self.enter_exception();
        self.tick(busy);
        let fmt2 = vec == v::CHK || vec == v::TRAPV || vec == v::ZERO_DIVIDE || vec == v::TRACE;
        if fmt2 {
            let ta = self.fr().trace_addr_for(vec, self.instr_pc);
            self.push_frame(old, push_pc, 2, vec, &[ta], &[])?;
        } else {
            self.push_frame(old, push_pc, 0, vec, &[], &[])?;
        }
        let t = self.read32(self.vbr.wrapping_add(vec.wrapping_mul(4)))?;
        self.jump(t)
    }
    /// Writes a frame: SR, PC, format/vector word, then `longs`, then `words`, upward.
    pub fn push_frame(&mut self, sr: u32, pc: u32, format: u32, vec: u32, longs: &[u32], words: &[u32]) -> R<()> {
        self.f().frames += 1;
        let size = 8 + longs.len() as u32 * 4 + words.len() as u32 * 2;
        let sp = self.r[15].wrapping_sub(size);
        self.r[15] = sp;
        self.write16(sp, sr)?;
        self.write32(sp.wrapping_add(2), pc)?;
        self.write16(sp.wrapping_add(6), (format << 12) | ((vec << 2) & 0xfff))?;
        let mut a = sp.wrapping_add(8);
        for &l in longs {
            self.write32(a, l)?;
            a = a.wrapping_add(4);
        }
        for &w in words {
            self.write16(a, w)?;
            a = a.wrapping_add(2);
        }
        let clock = self.pins.clock;
        if let Some(fr) = self.f().flight.as_deref_mut() {
            fr.rec(crate::jit::flight::kind::FRAME, pc, (format << 12) | ((vec << 2) & 0xfff), clock, sr, sp);
        }
        Ok(())
    }
    /// Format $2 for an unimplemented 68040 FP instruction.
    pub fn exception_format2(&mut self, vec: u32, push_pc: u32, address: u32) -> R<()> {
        self.exception_format_n(2, vec, push_pc, address)
    }
    /// Format $3: a 68040 floating-point post-instruction exception.
    pub fn exception_format3(&mut self, vec: u32, push_pc: u32, address: u32) -> R<()> {
        self.exception_format_n(3, vec, push_pc, address)
    }
    fn exception_format_n(&mut self, format: u32, vec: u32, push_pc: u32, address: u32) -> R<()> {
        self.in_exception = true;
        let r = (|| {
            let old = self.enter_exception();
            self.push_frame(old, push_pc, format, vec, &[address], &[])?;
            let t = self.read32(self.vbr.wrapping_add(vec.wrapping_mul(4)))?;
            self.jump(t)
        })();
        self.in_exception = false;
        r
    }

    pub(crate) fn fam_interrupt(&mut self, level: u32) {
        let was_stopped = self.stopped;
        self.stopped = false;
        self.in_exception = true;
        if self.fam_interrupt_body(level, was_stopped).is_err() {
            self.halted = true;
        }
        self.in_exception = false;
    }
    fn fam_interrupt_body(&mut self, level: u32, was_stopped: bool) -> R<()> {
        let old = self.enter_exception();
        self.sr_hi = (self.sr_hi & !0x0700) | (level << 8);
        self.tick(8);
        let mut vec = self.bus.iack(&mut self.pins, level);
        self.tick(8);
        if vec == -1 {
            vec = (v::AUTOVECTOR + level) as i32;
        } else if vec == -2 {
            vec = v::SPURIOUS as i32;
        }
        let vec = vec as u32;
        let push_pc = self.pc.wrapping_sub(if was_stopped { 0 } else { 4 });
        self.push_frame(old, push_pc, 0, vec, &[], &[])?;
        if self.sr_hi & 0x1000 != 0 {
            // From the master to the interrupt state: clear M and leave a throwaway frame.
            let s = self.sr();
            self.set_sr(s & !0x1000);
            self.push_frame(s, push_pc, 1, vec, &[], &[])?;
        }
        let t = self.read32(self.vbr.wrapping_add(vec.wrapping_mul(4)))?;
        self.jump(t)
    }

    /// Bus, MMU and address errors.
    pub(crate) fn fam_group_zero(&mut self, f: BusFault) {
        if self.faulting {
            self.halted = true;
            return;
        }
        self.faulting = true;
        self.in_exception = true;
        self.last_fault = Some(f);
        self.tick(4);
        let r = if self.model >= CpuModel::M68040 { self.frame040(f) } else { self.frame030(f) };
        if r.is_err() {
            self.halted = true;
        }
        self.faulting = false;
        self.in_exception = false;
    }

    // ---- the restart checkpoint ---------------------------------------------------------------

    /// Keeps register `i` (0-15) as it is now, if this instruction has not kept it yet.
    pub fn keep_reg(&mut self, i: usize) {
        let ri = self.r[i];
        let fam = self.f();
        let bit = 1u32 << i;
        let kept = fam.undo_n;
        if kept & bit == 0 {
            fam.snap[i] = ri;
            fam.undo_n = kept | bit;
        }
    }
    /// Keeps the whole context: every register not kept yet, the SR and the three stack pointers.
    pub fn keep_context(&mut self) {
        let kept = self.fr().undo_n;
        if kept & KEPT_CONTEXT != 0 {
            return;
        }
        let r = self.r;
        let sr = self.sr();
        let (usp, ssp) = (self.usp, self.ssp);
        let fam = self.f();
        for (i, &ri) in r.iter().enumerate() {
            if kept & (1 << i) == 0 {
                fam.snap[i] = ri;
            }
        }
        fam.snap_sr = sr;
        fam.snap_usp = usp;
        fam.snap_ssp = ssp;
        fam.snap_msp = fam.msp;
        fam.undo_n = KEPT_REGS | KEPT_CONTEXT;
    }
    /// The aborted instruction's state back. The checkpoint is empty afterwards.
    fn roll_back(&mut self) {
        let fam = self.f();
        let mut kept = fam.undo_n;
        fam.undo_n = 0;
        if kept & KEPT_CONTEXT != 0 {
            let snap = fam.snap;
            let (usp, ssp, msp, sr) = (fam.snap_usp, fam.snap_ssp, fam.snap_msp, fam.snap_sr);
            fam.msp = msp;
            self.r = snap;
            self.usp = usp;
            self.ssp = ssp;
            self.sr_hi = sr & 0xff00;
            self.set_ccr(sr);
            return;
        }
        while kept != 0 {
            let i = 31 - kept.leading_zeros() as usize;
            self.r[i] = self.fr().snap[i];
            kept ^= 1 << i;
        }
    }
    /// The <ea> calculate stage's postincrement and predecrement change An before the operand
    /// access: An is kept first.
    pub(crate) fn fam_ea_addr(&mut self, mode: u32, reg: u32, sz: u32, pd_cost: u32) -> R<u32> {
        self.fam_ea_addr_inl(mode, reg, sz, pd_cost)
    }
    /// fam_ea_addr's body, always inlined: the specialised handlers (spec040) call it with
    /// constant modes and sizes, the reference handlers through `fam_ea_addr`.
    #[inline(always)]
    pub(crate) fn fam_ea_addr_inl(&mut self, mode: u32, reg: u32, sz: u32, pd_cost: u32) -> R<u32> {
        let ar = 8 + reg as usize;
        match mode {
            2 => return Ok(self.r[ar]),
            3 => {
                let a = self.r[ar];
                self.keep_reg(ar);
                self.r[ar] = a.wrapping_add(if sz == 2 { 4 } else if sz == 1 || reg == 7 { 2 } else { 1 });
                return Ok(a);
            }
            4 => {
                self.keep_reg(ar);
                self.tick(pd_cost);
                let a = self.r[ar].wrapping_sub(if sz == 2 { 4 } else if sz == 1 || reg == 7 { 2 } else { 1 });
                self.r[ar] = a;
                return Ok(a);
            }
            5 => {
                let base = self.r[ar];
                return Ok(base.wrapping_add(sext16(self.ext()?)));
            }
            6 => {
                self.tick(2);
                let base = self.r[ar];
                return self.indexed(base);
            }
            7 => match reg {
                0 => return Ok(sext16(self.ext()?)),
                1 => return self.ext32(),
                2 => {
                    self.pc_rel_read = true;
                    let base = self.pc.wrapping_sub(2);
                    return Ok(base.wrapping_add(sext16(self.ext()?)));
                }
                3 => {
                    self.tick(2);
                    self.pc_rel_read = true;
                    let base = self.pc.wrapping_sub(2);
                    return self.indexed(base);
                }
                _ => {}
            },
            _ => {}
        }
        panic!("eaAddr: mode {mode} reg {reg}")
    }

    /// The 68040's access error exception: format $7, or format $2 for an address error.
    fn frame040(&mut self, f: BusFault) -> R<()> {
        if f.address {
            let pc_fault = if self.fault_pc_at >= 0 { self.fault_pc_at as u32 } else { self.instr_pc };
            self.fault_pc_at = -1;
            let old = self.enter_exception();
            self.push_frame(old, pc_fault, 2, v::ADDRESS_ERROR, &[f.addr & !1], &[])?;
            let t = self.read32(self.vbr.wrapping_add(v::ADDRESS_ERROR * 4))?;
            return self.jump(t);
        }
        let af = if f.acc.is_some() { f } else { BusFault::access(f.addr, f.write, f.fc, f.program, 2, false, false, false) };
        let acc = af.acc.expect("an AccessFault");
        let fam = self.f();
        let writes: Option<Vec<PendingWrite>> = if af.write && !fam.wbq.is_empty() { Some(fam.wbq.clone()) } else { None };
        fam.wbq.clear();
        fam.held = 0;
        fam.attn &= !2;
        // [WB1S, WB1A, WB1D, WB2S, WB2A, WB2D, WB3S, WB3A, WB3D]
        let mut wb = [0u32; 9];
        let mut ssw = (if af.write { 0 } else { SSW_RW })
            | (if acc.atc { SSW_ATC } else { 0 })
            | (if acc.locked { SSW_LK } else { 0 })
            | (if acc.atc && acc.misaligned { SSW_MA } else { 0 });
        let mut ea = 0u32;
        let pc;
        if let Some(writes) = writes {
            pc = self.pc.wrapping_sub(4);
            ssw |= transfer_bits(writes[0].size, writes[0].fc, false);
            let mut n = if acc.atc { 2 } else { 1 };
            #[allow(clippy::explicit_counter_loop)]
            for w in &writes {
                let k = 3 * (n - 1);
                wb[k] = WB_VALID | transfer_bits(w.size, w.fc, false);
                wb[k + 1] = w.addr;
                wb[k + 2] = if n == 1 { on_bus_lanes(w.value, w.size, w.addr) } else { register_aligned(w.value, w.size) };
                n += 1;
            }
            if self.trace_due {
                ssw |= SSW_CT;
                ea = self.fr().trace_addr;
                self.trace_due = false;
            }
        } else {
            pc = self.instr_pc;
            ssw |= transfer_bits(acc.size, af.fc, af.program);
            self.roll_back();
            if (self.ird & 0xfb80) == 0x4880 {
                ssw |= SSW_CM;
            }
        }
        let old = self.enter_exception();
        let sp = self.r[15].wrapping_sub(60);
        self.r[15] = sp;
        self.write16(sp, old)?;
        self.write32(sp.wrapping_add(0x02), pc)?;
        self.write16(sp.wrapping_add(0x06), 0x7000 | (v::BUS_ERROR << 2))?;
        self.write32(sp.wrapping_add(0x08), ea)?;
        self.write16(sp.wrapping_add(0x0c), ssw)?;
        self.write16(sp.wrapping_add(0x0e), wb[6])?;
        self.write16(sp.wrapping_add(0x10), wb[3])?;
        self.write16(sp.wrapping_add(0x12), wb[0])?;
        self.write32(sp.wrapping_add(0x14), af.addr)?;
        self.write32(sp.wrapping_add(0x18), wb[7])?;
        self.write32(sp.wrapping_add(0x1c), wb[8])?;
        self.write32(sp.wrapping_add(0x20), wb[4])?;
        self.write32(sp.wrapping_add(0x24), wb[5])?;
        self.write32(sp.wrapping_add(0x28), wb[1])?;
        self.write32(sp.wrapping_add(0x2c), wb[2])?;
        self.write32(sp.wrapping_add(0x30), 0)?;
        self.write32(sp.wrapping_add(0x34), 0)?;
        self.write32(sp.wrapping_add(0x38), 0)?;
        // the flight recorder : a supervisor access fault keeps the hand-offs before it
        let clock = self.pins.clock;
        if let Some(fr) = self.f().flight.as_deref_mut() {
            fr.rec(crate::jit::flight::kind::FRAME, pc, 0x7000 | (v::BUS_ERROR << 2), clock, old, sp);
            if old & 0x2000 != 0 {
                fr.freeze();
            }
        }
        let t = self.read32(self.vbr.wrapping_add(v::BUS_ERROR * 4))?;
        self.jump(t)
    }

    /// Format $B (46 words) on the 68020/68030, with our own restart record in its spare fields.
    fn frame030(&mut self, f: BusFault) -> R<()> {
        let af = if f.acc.is_some() { f } else { BusFault::access(f.addr, f.write, f.fc, f.program, 2, false, false, false) };
        let acc = af.acc.expect("an AccessFault");
        let next = self.pc.wrapping_sub(4);
        let fam = self.f();
        let held = !f.address && !fam.wbq.is_empty() && af.write;
        let w = if held { Some(fam.wbq[0]) } else { None };
        fam.wbq.clear();
        fam.held = 0;
        fam.attn &= !2;
        if !held {
            self.roll_back();
        }
        let pc = if f.address && self.fault_pc_at >= 0 { self.fault_pc_at as u32 } else { self.instr_pc };
        self.fault_pc_at = -1;
        let mut ssw = if f.address || af.program {
            0xa000 | 0x5000
        } else {
            let sz = match acc.size {
                1 => 1,
                2 => 2,
                3 => 3,
                _ => 0,
            };
            0x0100 | (if acc.locked { 0x80 } else { 0 }) | (if af.write { 0 } else { 0x40 }) | (sz << 4) | (af.fc & 7)
        };
        if f.address {
            ssw &= !0xc000;
        }
        let old = self.enter_exception();
        let sp = self.r[15].wrapping_sub(92);
        self.r[15] = sp;
        let mut o = 0;
        while o < 92 {
            self.write32(sp.wrapping_add(o), 0)?;
            o += 4;
        }
        let vec = if f.address { v::ADDRESS_ERROR } else { v::BUS_ERROR };
        self.write16(sp, old)?;
        self.write32(sp.wrapping_add(2), pc)?;
        self.write16(sp.wrapping_add(6), 0xb000 | (vec << 2))?;
        self.write16(sp.wrapping_add(0x08), FRAME_MARK | if held { 1 } else { 0 })?;
        self.write16(sp.wrapping_add(0x0a), ssw)?;
        let irc = self.irc;
        self.write16(sp.wrapping_add(0x0c), irc)?;
        self.write16(sp.wrapping_add(0x0e), irc)?;
        self.write32(sp.wrapping_add(0x10), f.addr)?;
        self.write32(sp.wrapping_add(0x14), if held { next } else { pc })?;
        self.write32(sp.wrapping_add(0x18), w.map_or(0, |w| w.value))?;
        self.write32(sp.wrapping_add(0x24), pc.wrapping_add(4))?;
        self.write16(sp.wrapping_add(0x36), 0x1000)?;
        let t = self.read32(self.vbr.wrapping_add(vec * 4))?;
        self.jump(t)
    }

    /// RTE on the 68020+. Returns after loading the new PC.
    pub fn rte_family(&mut self) -> R<()> {
        let sp = self.r[15];
        let fv = self.read16(sp.wrapping_add(6))?;
        let fmt = fv >> 12;
        let sr = self.read16(sp)?;
        let pc = self.read32(sp.wrapping_add(2))?;
        let size = if self.model >= CpuModel::M68040 {
            match fmt {
                0 | 1 => Some(8),
                2 | 3 => Some(12),
                7 => Some(60),
                _ => None,
            }
        } else {
            match fmt {
                0 | 1 => Some(8),
                2 => Some(12),
                9 => Some(20),
                0xa => Some(32),
                0xb => Some(92),
                _ => None,
            }
        };
        let Some(size) = size else {
            return self.exception(v::FORMAT, self.instr_pc, 4);
        };
        if fmt == 1 {
            // Throwaway: load SR (switching stacks), then process the frame on the new stack.
            self.r[15] = sp.wrapping_add(8);
            self.set_sr(sr);
            return self.rte_family();
        }
        if fmt == 7 {
            return self.rte040(sp, sr, pc);
        }
        if fmt == 0xa || fmt == 0xb {
            return self.rte030(sp, sr, pc, size);
        }
        self.r[15] = sp.wrapping_add(size);
        self.set_sr(sr);
        self.jump(pc)
    }
    fn rte040(&mut self, sp: u32, sr: u32, pc: u32) -> R<()> {
        let ssw = self.read16(sp.wrapping_add(0x0c))?;
        if ssw & SSW_CT == 0 {
            self.r[15] = sp.wrapping_add(60);
            self.set_sr(sr);
            return self.jump(pc);
        }
        let ea = self.read32(sp.wrapping_add(0x08))?;
        let at = sp.wrapping_add(0x30);
        self.in_exception = true;
        let r = (|| {
            self.f().frames += 1;
            self.write16(at, sr)?;
            self.write32(at.wrapping_add(2), pc)?;
            self.write16(at.wrapping_add(6), 0x2000 | (v::TRACE << 2))?;
            self.write32(at.wrapping_add(8), ea)?;
            self.r[15] = at;
            let s = (sr & !0xd000) | (self.sr_hi & 0x1000) | 0x2000;
            self.set_sr(s);
            let t = self.read32(self.vbr.wrapping_add(v::TRACE * 4))?;
            self.jump(t)
        })();
        self.in_exception = false;
        r
    }
    fn rte030(&mut self, sp: u32, sr: u32, pc: u32, size: u32) -> R<()> {
        let mark = self.read16(sp.wrapping_add(0x08))?;
        let ssw = self.read16(sp.wrapping_add(0x0a))?;
        let fa = self.read32(sp.wrapping_add(0x10))?;
        let next = self.read32(sp.wrapping_add(0x14))?;
        let dob = self.read32(sp.wrapping_add(0x18))?;
        let dib = self.read32(sp.wrapping_add(0x2c))?;
        self.r[15] = sp.wrapping_add(size);
        self.set_sr(sr);
        if (mark & 0xfffe) != FRAME_MARK {
            return self.jump(pc);
        }
        let held = (mark & 1) != 0;
        let df = (ssw & 0x0100) != 0;
        if held {
            if df {
                let sz = SIZE_OF[((ssw >> 4) & 3) as usize];
                let fc = ssw & 7;
                self.wr_now(fa, if sz == 4 { dob } else { dob & ((1 << (8 * sz)) - 1) }, sz, fc)?;
            }
            return self.jump(next);
        }
        if !df && ssw & 0x40 != 0 {
            let sz = SIZE_OF[((ssw >> 4) & 3) as usize];
            let fam = self.f();
            fam.slow += 1;
            fam.inject = Some((fa, if sz == 4 { dib } else { dib & ((1 << (8 * sz)) - 1) }));
        }
        self.jump(pc)
    }

    // ---- reset, step -------------------------------------------------------------------------

    pub(crate) fn fam_reset(&mut self) -> R<()> {
        let fam = self.f();
        fam.cacr = 0;
        fam.caar = 0;
        if let Some(t) = fam.t020.as_mut() {
            t.clear();
        }
        fam.sfc = 0;
        fam.dfc = 0;
        fam.irc_bad = None;
        fam.ird_bad = None;
        fam.wbq.clear();
        fam.held = 0;
        fam.attn = 0;
        fam.inject = None;
        fam.slow = 0;
        fam.rmw = 0;
        if let Some(p) = fam.fpu.as_mut() {
            p.reset();
        }
        if let Some(ms) = fam.ms.as_mut() {
            ms.reset();
        }
        // (the TS resets the MMU first; nothing the FPU or memory system does reads it)
        if self.fr().mmu.is_some() {
            self.with_mmu(|m, cx| m.reset(cx.core));
        }
        self.reset_base()
    }

    /// STOP idling, unless held writes or a deferred fault wait for the next step.
    pub(crate) fn fam_idle(&mut self, until: f64) -> bool {
        if self.fr().attn != 0 {
            return false;
        }
        self.idle_base(until)
    }

    /// (inlined into `step`'s callers, the interpreter loops: an ordinary 68040 instruction runs
    /// without a call frame of its own; the rest is out of line)
    #[inline(always)]
    pub(crate) fn fam_step(&mut self) {
        // (one test for the step's pre-instruction tests: an ordinary instruction skips them)
        if self.fr().t040.is_some() && self.quiet() {
            self.step040_q::<true>();
        } else {
            self.fam_step_other();
        }
    }
    /// `step` for a core whose family state has the 68040's step table (`t040`): the translator's
    /// interpreter run tests that once on entry, not per instruction . The same as `step`
    /// for such a core.
    #[inline(always)]
    pub(crate) fn step_t040(&mut self) {
        if self.quiet() {
            self.step040_q::<true>();
        } else {
            self.fam_step_other();
        }
    }
    #[inline(never)]
    fn fam_step_other(&mut self) {
        if self.fr().t040.is_none() {
            if self.fr().t020.is_some() {
                self.step020();
                return;
            }
            self.step_core();
            return;
        }
        self.step040_q::<false>();
    }

    /// Switches the 68020/68030 cost model on (with its settings) or off on a built core; on a
    /// 68040 it does nothing. The instruction cache starts empty.
    pub fn set_timing020(&mut self, opts: Option<crate::timing020::Timing020Options>) {
        let cpu = match self.model {
            CpuModel::M68020 => crate::timing020::Cpu020::M68020,
            CpuModel::M68030 => crate::timing020::Cpu020::M68030,
            _ => return,
        };
        self.f().t020 = opts.map(|o| Box::new(crate::timing020::Cost020::new(cpu, o)));
    }
    /// The 68020/68030 cost model's state, when it is on.
    pub fn timing020(&self) -> Option<&crate::timing020::Cost020> {
        self.fam.as_ref().and_then(|f| f.t020.as_deref())
    }

    /// A step under the 68020/68030 cost model: the instruction runs as always; its clocks are
    /// the model's (`timing020::Cost020::charge`) plus the wait states devices added.
    fn step020(&mut self) {
        self.fold_extra();
        let c0 = self.pins.clock;
        let r0 = self.retired;
        let fam = self.fr();
        let e0 = fam.extra_clk;
        let f0 = fam.frames;
        let op = self.ird;
        let ext = self.irc;
        let pc0 = self.pc;
        let count = self.r[((op >> 9) & 7) as usize];
        let idle = self.halted || self.stopped;
        self.f().flow = false;
        self.step_core();
        self.fold_extra();
        let retired = self.retired != r0;
        let cacr_write = if retired && op == 0x4e7b && (ext & 0xfff) == 2 { Some(self.r[((ext >> 12) & 15) as usize]) } else { None };
        let facts = crate::timing020::StepFacts {
            op,
            ext,
            pc0,
            pc1: self.pc,
            flow: self.fr().flow,
            retired,
            frames: self.fr().frames != f0,
            idle,
            cond: crate::ops::cond(self, (op >> 8) & 15),
            count,
            sup: self.sr_hi & 0x2000 != 0,
            cacr: self.fr().cacr,
            cacr_write,
            caar: self.fr().caar,
        };
        let fam = self.f();
        let cost = fam.t020.as_mut().expect("t020").charge(&facts);
        let extra = fam.extra_clk - e0;
        self.pins.clock = c0 + cost as f64 + extra;
    }

    /// Whether the next step is an ordinary instruction (fam_step's fast path): not halted or stopped, no
    /// trace pending, no attention work, no interrupt to take. These are the tests step040's
    /// `ms_instr` and `step_core` make before an instruction, in one (a 68020+ core).
    #[inline(always)]
    pub fn quiet(&self) -> bool {
        let lvl = self.pins.ipl;
        !self.halted
            && !self.stopped
            && !self.trace_due
            && self.fam.as_ref().is_some_and(|f| f.attn == 0)
            && lvl <= ((self.sr_hi >> 8) & 7)
            && !(lvl == 7 && self.nmi_prev != 7)
    }
    /// step040; QUIET: `quiet()` held at the call (nothing between there and the instruction
    /// changes it: the instruction cache model only charges clocks).
    #[inline(always)]
    fn step040_q<const QUIET: bool>(&mut self) {
        if self.fr().ms.is_some() {
            self.ms_instr::<QUIET>();
        }
        self.fold_extra();
        let c0 = self.pins.clock;
        let r0 = self.retired;
        let fam = self.f();
        let e0 = fam.extra_clk;
        let f0 = fam.frames;
        fam.ms_start = c0 - fam.ms_defer;
        fam.ms_defer = 0.0;
        let op = self.ird;
        let ext = self.irc;
        self.f().flow = false;
        self.step_core_q::<QUIET>();
        // (mutation 3: the instruction's device wait states left for the next step's fold)
        if crate::timing040::step_mutation() != 3 {
            self.fold_extra();
        }
        let halted = self.halted;
        let retired = self.retired;
        let fam = self.f();
        let t = fam.th040.expect("th040");
        let cost: i32 = if halted && retired == r0 && fam.frames == f0 {
            4
        } else if retired == r0 {
            if fam.frames != f0 { 20 } else { 4 }
        } else {
            let frames = fam.frames != f0;
            let hz_on = fam.hz040.is_some();
            step_cost040(t[(op & 0xffff) as usize], op, ext, fam.flow, frames, hz_on, &mut fam.hz)
        };
        if retired == r0 {
            fam.hz = 0;
        }
        let extra = fam.extra_clk - e0;
        let mem = fam.mem_clk;
        fam.mem_clk = 0.0;
        self.pins.clock = c0 + cost as f64 + extra + mem;
        // The next opcode's handler and table entries on their way while the engine loop runs
        // (a hint only: no state changes).
        let n = self.ird as usize & 0xffff;
        prefetch(t.as_ptr().wrapping_add(n));
        prefetch(self.table.as_ptr().wrapping_add(n));
    }

    /// The instruction cache for the instruction this step will execute (N3).
    #[inline(always)]
    fn ms_instr<const QUIET: bool>(&mut self) {
        if !QUIET {
            if self.halted || self.stopped || self.trace_due || self.fr().attn != 0 {
                return;
            }
            let lvl = self.pins.ipl;
            if lvl > ((self.sr_hi >> 8) & 7) || (lvl == 7 && self.nmi_prev != 7) {
                return;
            }
        }
        let p = self.fr().p_ird;
        if p < 0 {
            return;
        }
        let p = p as u32;
        let now = self.pins.clock;
        let ms = self.f().ms.as_mut().expect("ms");
        let pi = ms.ms_page[(p >> 12) as usize];
        if pi < 0 {
            return;
        }
        let i = (pi - ((p & 0xfff) >> 4) as i32) as usize;
        if ms.imap(i) != 0 {
            return;
        }
        let c = ms.instr_miss(i, now);
        self.pins.clock += c as f64;
    }

    /// Sets the 68040's own F-line instructions without an MMU (see `FamilyState::f040_ops`).
    pub fn enable_f040_ops(&mut self) {
        self.f().f040_ops = true;
    }
    /// Turns the specialised 68040 handlers (`spec040`) on or off on a built core: the handler
    /// table's specialised entries are installed, or the table is rebuilt as `new_family` built it
    /// (nothing else changes the table of a family core).
    pub fn set_specialised(&mut self, on: bool) {
        assert!(self.fam.is_some(), "a family core");
        if on {
            if self.model >= CpuModel::M68040 {
                crate::spec040::install(&mut self.table);
            }
            return;
        }
        let mut t = crate::ops::build_table::<B>(self.model);
        crate::family_ops::install_family_ops(&mut t, self.model);
        self.table = t;
    }
    /// The longword fast paths and MOVEM's block path on (the default) or off (`FamilyState::wide`).
    pub fn set_wide(&mut self, on: bool) {
        self.f().wide = on;
    }
    /// Attaches the 68040 memory system (a machine's `cpu.fam.ms = new MemSys040(...)`).
    pub fn attach_memsys040(&mut self, ms: MemSys040) {
        self.f().ms = Some(Box::new(ms));
    }

    fn step_core(&mut self) {
        self.step_core_q::<false>();
    }
    /// step_core; QUIET: `quiet()` held (not halted, no attention, no interrupt, no trace, not
    /// stopped), so only the checkpoint reset and the NMI edge's level remain of the tests.
    #[inline(always)]
    fn step_core_q<const QUIET: bool>(&mut self) {
        if QUIET {
            self.f().undo_n = 0;
            self.nmi_prev = self.pins.ipl;
            return self.exec_core();
        }
        if self.halted {
            self.tick(4);
            return;
        }
        // The restart checkpoint is per step.
        self.f().undo_n = 0;
        if self.fr().attn != 0 {
            self.attention();
            return;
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
            // the traced instruction finished: a fault in the trace's exception processing stacks
            // the next instruction
            self.instr_pc = self.pc.wrapping_sub(4);
            let pc = self.pc.wrapping_sub(4);
            if let Err(e) = self.exception(v::TRACE, pc, 6) {
                self.group_zero(e);
            }
            return;
        }
        if self.stopped {
            self.tick(4);
            return;
        }
        self.exec_core();
    }
    /// The instruction itself (step_core after its tests).
    #[inline(always)]
    fn exec_core(&mut self) {
        let sr = self.sr_hi;
        self.instr_pc = self.pc.wrapping_sub(4);
        self.fault_pc_adj = 0;
        self.fault_pc_at = -1;
        self.pc_rel_read = false;
        self.defer_refill = false;
        if sr & 0x4000 != 0 {
            self.f().flow = false;
        }
        let op = self.ird;
        let h = self.table[op as usize];
        match h(self, op) {
            Ok(()) => {
                self.retired += 1;
                if (sr & 0xc000) != 0 && ((sr & 0x8000) != 0 || self.fr().flow) {
                    self.trace_due = true;
                    let ipc = self.instr_pc;
                    self.f().trace_addr = ipc;
                }
            }
            Err(e) => self.group_zero(e),
        }
    }

    /// The rare work `attn` flags: the previous instruction's held write fault, or the fetch
    /// fault of a poisoned opcode word.
    fn attention(&mut self) {
        if self.fr().attn & 2 != 0 {
            let f = self.fr().wbq[0].fault.expect("the held write's fault");
            self.group_zero(f);
            return;
        }
        self.f().attn &= !1;
        let f = self.fr().ird_bad.expect("a poisoned IRD");
        self.instr_pc = self.pc.wrapping_sub(4);
        self.fault_pc_at = -1;
        self.group_zero(f);
    }
}

/// A cache hint for the host (x86-64: PREFETCHT0, AArch64: PRFM PLDL1KEEP); nothing elsewhere.
#[inline(always)]
fn prefetch<T>(p: *const T) {
    #[cfg(target_arch = "x86_64")]
    // SAFETY: a prefetch never faults and changes no memory, whatever the address
    unsafe {
        core::arch::x86_64::_mm_prefetch::<{ core::arch::x86_64::_MM_HINT_T0 }>(p as *const i8)
    }
    #[cfg(target_arch = "aarch64")]
    // SAFETY: as above (PRFM is a hint: no fault, no memory or flag change)
    unsafe {
        core::arch::asm!("prfm pldl1keep, [{0}]", in(reg) p, options(nostack, readonly, preserves_flags))
    }
    #[cfg(not(any(target_arch = "x86_64", target_arch = "aarch64")))]
    let _ = p;
}

/// A fault on a later part of a misaligned access reports the first byte's address.
fn misaligned_fault(e: BusFault, first: u32) -> BusFault {
    if let Some(a) = e.acc {
        if e.addr != first {
            return BusFault::access(first, e.write, e.fc, e.program, a.size, a.atc, true, a.locked);
        }
    }
    e
}
