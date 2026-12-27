// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Markus Apfelbeck (the text of the licence: ../LICENSE)
//! A cycle-counted Zilog Z80 (NMOS).
//!
//! It was written from the Z80 CPU User Manual (Zilog UM0080) for the documented behaviour, and
//! from the published behaviour notes for the undocumented flags, WZ (MEMPTR) and Q: Sean Young's
//! "The Undocumented Z80 Documented", the MEMPTR notes ("memptr_eng.txt"), the 2018 notes on the
//! flags of interrupted block instructions and on Q for SCF/CCF, and Cristian Dinu's "Decoding Z80
//! Opcodes" (the x/y/z/p/q decomposition). No emulator's source was read. Checked against test data only: the
//! SingleStepTests Z80 suite, ZEXDOC and ZEXALL, and the FUSE emulator's test files (../README.md).
//!
//! [`Z80::step`] executes one instruction (with all of its prefixes) or one interrupt response and
//! returns the T-states it took. Every M1 cycle is 4 T-states and every memory or I/O cycle has its
//! nominal length; a machine whose M1 cycles carry a WAIT state sets [`Z80::wait_per_m1`].
//!
//! 8-bit registers are `u8`, 16-bit ones `u16`; the ALU computes in `i32` where an intermediate
//! result leaves the byte (a borrow is a negative number whose arithmetic shift gives the carry).

/// What the Z80 needs from the machine around it (memory, I/O and
/// interrupt source in one): its 64 KB memory as the CPU sees it (the machine applies banking
/// behind it), its I/O space with the full 16-bit port address (BC, or A:n), and the device or the
/// daisy chain of devices on its /INT line. The machine implements it once and lends it to
/// [`Z80::step`].
pub trait Z80Bus {
    fn read(&mut self, addr: u16) -> u8;
    /// The M1 opcode fetch (a prefix byte's too, and the halted CPU's NOP fetches): the memory read
    /// with /M1 low. A bus that must tell it from the other reads overrides it (an S-100 CPU board
    /// puts sM1 on the bus); the default is [`Z80Bus::read`], so nothing changes for one that doesn't.
    #[inline(always)]
    fn fetch(&mut self, addr: u16) -> u8 {
        self.read(addr)
    }
    /// An operand byte of the instruction (n, nn, the displacement d, and the opcode byte that
    /// follows d in DD CB d op / FD CB d op): a memory read at the instruction's own bytes that is
    /// not an M1 cycle. A bus that must tell it from a data read overrides it (the R800's timing
    /// counts the instruction stream apart from data); the default is [`Z80Bus::read`].
    #[inline(always)]
    fn operand(&mut self, addr: u16) -> u8 {
        self.read(addr)
    }
    fn write(&mut self, addr: u16, value: u8);
    /// IN: `port` is the 16-bit address the Z80 puts out.
    fn input(&mut self, port: u16) -> u8;
    /// OUT: `port` is the 16-bit address the Z80 puts out.
    fn output(&mut self, port: u16, value: u8);
    /// Whether an interrupt source is wired to /INT at all.
    /// With none, [`Z80Bus::int_pending`] is never asked and RETI notifies nobody.
    fn has_int_source(&self) -> bool {
        false
    }
    /// True while a device requests an interrupt and is not blocked by a higher-priority device.
    /// Asked only when the CPU would accept one (IFF1 set, not right after EI).
    fn int_pending(&mut self) -> bool {
        false
    }
    /// The CPU acknowledges: the byte the device puts on the data bus (the IM 2 vector, or the
    /// RST of IM 0).
    fn int_ack(&mut self) -> u8 {
        0xff
    }
    /// The CPU executed RETI: the device under service leaves the chain.
    fn reti(&mut self) {}
    /// Internal T-states: `n` clock periods in which the CPU is busy inside and drives `addr` on the
    /// address bus without a memory or I/O request: IR after an opcode fetch (INC rr, ADD HL,rr, PUSH, LD A,I), the
    /// displacement's address while (IX+d) is computed and while a relative jump is taken, the operand's address
    /// between a read and the write back (INC (HL)), DE after a block transfer, and so on. The core calls it at the
    /// place in the instruction's bus sequence where those periods lie, between the reads and writes around them.
    ///
    /// Why: a bus that keeps its own T-state clock per machine cycle (opcode fetch 4, memory read or write 3, I/O 4,
    /// and these) knows the instant of every access, which a machine whose memory is shared with its video needs:
    /// the ZX Spectrum's ULA stretches the clock of any cycle whose address lies in its contended 16 KB, internal
    /// cycles included. The other machines ignore it:
    /// the default does nothing and inlines away, and the T-states [`Z80::step`] returns are unchanged.
    #[inline(always)]
    fn idle(&mut self, _addr: u16, _n: u32) {}
}

/// Everything needed to resume the CPU exactly: registers, interrupt state and internal latches.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Z80State {
    pub a: u8,
    pub f: u8,
    pub b: u8,
    pub c: u8,
    pub d: u8,
    pub e: u8,
    pub h: u8,
    pub l: u8,
    /// Alternate register pairs as 16-bit values.
    pub af_: u16,
    pub bc_: u16,
    pub de_: u16,
    pub hl_: u16,
    pub ix: u16,
    pub iy: u16,
    pub sp: u16,
    pub pc: u16,
    pub i: u8,
    pub r: u8,
    /// The internal WZ register (MEMPTR).
    pub wz: u16,
    pub iff1: bool,
    pub iff2: bool,
    /// 0, 1 or 2.
    pub im: u8,
    pub halted: bool,
    /// The last instruction was EI: maskable interrupts are not accepted before the next one.
    pub ei: bool,
    /// The last instruction was LD A,I or LD A,R (an interrupt accepted now clears P/V).
    pub p: bool,
    /// Q: the flag value the last instruction wrote, or 0 if it did not write the flags.
    pub q: u8,
    /// An NMI edge is latched and will be taken before the next instruction.
    pub nmi_pending: bool,
}

pub const FC: u8 = 0x01;
pub const FN: u8 = 0x02;
pub const FPV: u8 = 0x04;
pub const FX: u8 = 0x08;
pub const FH: u8 = 0x10;
pub const FY: u8 = 0x20;
pub const FZ: u8 = 0x40;
pub const FS: u8 = 0x80;
const FXY: u8 = FX | FY;

const fn parity_table() -> [u8; 256] {
    let mut t = [0u8; 256];
    let mut v = 0;
    while v < 256 {
        let mut bits = 0;
        let mut k = 0;
        while k < 8 {
            bits += (v >> k) & 1;
            k += 1;
        }
        t[v] = if bits & 1 != 0 { 0 } else { FPV };
        v += 1;
    }
    t
}
const fn sz53_table() -> [u8; 256] {
    let mut t = [0u8; 256];
    let mut v = 0;
    while v < 256 {
        t[v] = (v as u8 & (FS | FXY)) | if v == 0 { FZ } else { 0 };
        v += 1;
    }
    t
}
const fn sz53p_table() -> [u8; 256] {
    let mut t = [0u8; 256];
    let mut v = 0;
    while v < 256 {
        t[v] = SZ53[v] | PARITY[v];
        v += 1;
    }
    t
}
/// Even parity of a byte, as the P/V bit.
const PARITY: [u8; 256] = parity_table();
/// S, Z, Y, X of a byte.
const SZ53: [u8; 256] = sz53_table();
/// S, Z, Y, X and even parity (P/V) of a byte.
const SZ53P: [u8; 256] = sz53p_table();

/// The prefix of the instruction being executed (HL = none).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum Idx {
    #[default]
    Hl = 0,
    Ix = 1,
    Iy = 2,
}

/// The Z80. The bus is lent to it for each step.
#[derive(Clone, Debug)]
pub struct Z80 {
    // 8-bit main registers
    pub a: u8,
    pub f: u8,
    pub b: u8,
    pub c: u8,
    pub d: u8,
    pub e: u8,
    pub h: u8,
    pub l: u8,
    // alternate set, 16-bit
    pub af_: u16,
    pub bc_: u16,
    pub de_: u16,
    pub hl_: u16,
    pub ix: u16,
    pub iy: u16,
    pub sp: u16,
    pub pc: u16,
    pub i: u8,
    pub r: u8,
    pub wz: u16,
    pub iff1: bool,
    pub iff2: bool,
    pub im: u8,
    pub halted: bool,
    /// The instruction just executed was EI.
    pub ei_last: bool,
    /// The instruction just executed was LD A,I or LD A,R.
    pub p_last: bool,
    pub q: u8,
    pub nmi_pending: bool,
    /// Extra WAIT T-states the machine inserts into every M1 cycle (0 = none).
    pub wait_per_m1: u32,
    /// The prefix of the instruction being executed.
    pub idx: Idx,
    /// Q as it was before the current instruction (SCF/CCF read it).
    pub q_prev: u8,
    /// M1 cycles in the current step (counted for `wait_per_m1`). The count is reset only when waits are on; otherwise it wraps.
    pub m1s: u32,
}

impl Default for Z80 {
    fn default() -> Self {
        Self::new()
    }
}

impl Z80 {
    /// A Z80 after power-on: every field with its first value, then `reset()`.
    pub fn new() -> Self {
        let mut z = Z80 {
            a: 0xff,
            f: 0xff,
            b: 0,
            c: 0,
            d: 0,
            e: 0,
            h: 0,
            l: 0,
            af_: 0xffff,
            bc_: 0,
            de_: 0,
            hl_: 0,
            ix: 0xffff,
            iy: 0xffff,
            sp: 0xffff,
            pc: 0,
            i: 0,
            r: 0,
            wz: 0,
            iff1: false,
            iff2: false,
            im: 0,
            halted: false,
            ei_last: false,
            p_last: false,
            q: 0,
            nmi_pending: false,
            wait_per_m1: 0,
            idx: Idx::Hl,
            q_prev: 0,
            m1s: 0,
        };
        z.reset();
        z
    }

    /// The /RESET line: PC, I, R, IFFs and IM cleared; the other registers are left alone.
    pub fn reset(&mut self) {
        self.pc = 0;
        self.i = 0;
        self.r = 0;
        self.iff1 = false;
        self.iff2 = false;
        self.im = 0;
        self.halted = false;
        self.ei_last = false;
        self.p_last = false;
        self.nmi_pending = false;
        self.q = 0;
        self.wz = 0;
        self.sp = 0xffff;
        self.a = 0xff;
        self.f = 0xff;
    }

    /// A falling edge on /NMI. It is taken before the next instruction.
    pub fn nmi(&mut self) {
        self.nmi_pending = true;
    }

    pub fn state(&self) -> Z80State {
        Z80State {
            a: self.a,
            f: self.f,
            b: self.b,
            c: self.c,
            d: self.d,
            e: self.e,
            h: self.h,
            l: self.l,
            af_: self.af_,
            bc_: self.bc_,
            de_: self.de_,
            hl_: self.hl_,
            ix: self.ix,
            iy: self.iy,
            sp: self.sp,
            pc: self.pc,
            i: self.i,
            r: self.r,
            wz: self.wz,
            iff1: self.iff1,
            iff2: self.iff2,
            im: self.im,
            halted: self.halted,
            ei: self.ei_last,
            p: self.p_last,
            q: self.q,
            nmi_pending: self.nmi_pending,
        }
    }

    pub fn set_state(&mut self, s: &Z80State) {
        self.a = s.a;
        self.f = s.f;
        self.b = s.b;
        self.c = s.c;
        self.d = s.d;
        self.e = s.e;
        self.h = s.h;
        self.l = s.l;
        self.af_ = s.af_;
        self.bc_ = s.bc_;
        self.de_ = s.de_;
        self.hl_ = s.hl_;
        self.ix = s.ix;
        self.iy = s.iy;
        self.sp = s.sp;
        self.pc = s.pc;
        self.i = s.i;
        self.r = s.r;
        self.wz = s.wz;
        self.iff1 = s.iff1;
        self.iff2 = s.iff2;
        self.im = match s.im {
            1 => 1,
            2 => 2,
            _ => 0,
        };
        self.halted = s.halted;
        self.ei_last = s.ei;
        self.p_last = s.p;
        self.q = s.q;
        self.nmi_pending = s.nmi_pending;
    }

    // ---------------------------------------------------------------- register pair helpers

    pub fn bc(&self) -> u16 {
        ((self.b as u16) << 8) | self.c as u16
    }
    pub fn set_bc(&mut self, v: u16) {
        self.b = (v >> 8) as u8;
        self.c = v as u8;
    }
    pub fn de(&self) -> u16 {
        ((self.d as u16) << 8) | self.e as u16
    }
    pub fn set_de(&mut self, v: u16) {
        self.d = (v >> 8) as u8;
        self.e = v as u8;
    }
    pub fn hl(&self) -> u16 {
        ((self.h as u16) << 8) | self.l as u16
    }
    pub fn set_hl(&mut self, v: u16) {
        self.h = (v >> 8) as u8;
        self.l = v as u8;
    }
    pub fn af(&self) -> u16 {
        ((self.a as u16) << 8) | self.f as u16
    }
    pub fn set_af(&mut self, v: u16) {
        self.a = (v >> 8) as u8;
        self.f = v as u8;
    }

    /// HL, IX or IY depending on the current prefix.
    fn get_xy(&self) -> u16 {
        match self.idx {
            Idx::Hl => self.hl(),
            Idx::Ix => self.ix,
            Idx::Iy => self.iy,
        }
    }
    fn set_xy(&mut self, v: u16) {
        match self.idx {
            Idx::Hl => self.set_hl(v),
            Idx::Ix => self.ix = v,
            Idx::Iy => self.iy = v,
        }
    }

    /// rr for the p field of the opcode: BC, DE, HL/IX/IY, SP.
    fn get_rp(&self, p: u8) -> u16 {
        match p {
            0 => self.bc(),
            1 => self.de(),
            2 => self.get_xy(),
            _ => self.sp,
        }
    }
    fn set_rp(&mut self, p: u8, v: u16) {
        match p {
            0 => self.set_bc(v),
            1 => self.set_de(v),
            2 => self.set_xy(v),
            _ => self.sp = v,
        }
    }

    /// 8-bit register by code (0 B .. 7 A, 6 not allowed); H/L follow the prefix (IXH/IXL...).
    fn get_r(&self, r: u8) -> u8 {
        match r {
            0 => self.b,
            1 => self.c,
            2 => self.d,
            3 => self.e,
            4 => match self.idx {
                Idx::Hl => self.h,
                Idx::Ix => (self.ix >> 8) as u8,
                Idx::Iy => (self.iy >> 8) as u8,
            },
            5 => match self.idx {
                Idx::Hl => self.l,
                Idx::Ix => self.ix as u8,
                Idx::Iy => self.iy as u8,
            },
            _ => self.a,
        }
    }
    fn set_r(&mut self, r: u8, v: u8) {
        match r {
            0 => self.b = v,
            1 => self.c = v,
            2 => self.d = v,
            3 => self.e = v,
            4 => match self.idx {
                Idx::Hl => self.h = v,
                Idx::Ix => self.ix = (self.ix & 0xff) | ((v as u16) << 8),
                Idx::Iy => self.iy = (self.iy & 0xff) | ((v as u16) << 8),
            },
            5 => match self.idx {
                Idx::Hl => self.l = v,
                Idx::Ix => self.ix = (self.ix & 0xff00) | v as u16,
                Idx::Iy => self.iy = (self.iy & 0xff00) | v as u16,
            },
            _ => self.a = v,
        }
    }
    /// 8-bit register by code, ignoring the prefix (H and L are always H and L).
    fn get_r_plain(&self, r: u8) -> u8 {
        match r {
            0 => self.b,
            1 => self.c,
            2 => self.d,
            3 => self.e,
            4 => self.h,
            5 => self.l,
            _ => self.a,
        }
    }
    fn set_r_plain(&mut self, r: u8, v: u8) {
        match r {
            0 => self.b = v,
            1 => self.c = v,
            2 => self.d = v,
            3 => self.e = v,
            4 => self.h = v,
            5 => self.l = v,
            _ => self.a = v,
        }
    }

    // ---------------------------------------------------------------- bus helpers

    fn inc_r(&mut self) {
        self.m1s = self.m1s.wrapping_add(1);
        self.r = (self.r & 0x80) | (self.r.wrapping_add(1) & 0x7f);
    }
    /// IR as the refresh cycle leaves it on the address bus: what the internal T-states right after an opcode fetch
    /// drive (the bus's [`Z80Bus::idle`]).
    #[inline(always)]
    fn ir(&self) -> u16 {
        ((self.i as u16) << 8) | self.r as u16
    }
    /// M1 opcode fetch.
    fn fetch_op<B: Z80Bus>(&mut self, bus: &mut B) -> u8 {
        let v = bus.fetch(self.pc);
        self.pc = self.pc.wrapping_add(1);
        self.inc_r();
        v
    }
    fn fetch8<B: Z80Bus>(&mut self, bus: &mut B) -> u8 {
        let v = bus.operand(self.pc);
        self.pc = self.pc.wrapping_add(1);
        v
    }
    fn fetch16<B: Z80Bus>(&mut self, bus: &mut B) -> u16 {
        let lo = bus.operand(self.pc) as u16;
        let hi = bus.operand(self.pc.wrapping_add(1)) as u16;
        self.pc = self.pc.wrapping_add(2);
        (hi << 8) | lo
    }
    fn read16<B: Z80Bus>(bus: &mut B, addr: u16) -> u16 {
        let lo = bus.read(addr) as u16;
        lo | ((bus.read(addr.wrapping_add(1)) as u16) << 8)
    }
    fn write16<B: Z80Bus>(bus: &mut B, addr: u16, v: u16) {
        bus.write(addr, v as u8);
        bus.write(addr.wrapping_add(1), (v >> 8) as u8);
    }
    fn push<B: Z80Bus>(&mut self, bus: &mut B, v: u16) {
        self.sp = self.sp.wrapping_sub(1);
        bus.write(self.sp, (v >> 8) as u8);
        self.sp = self.sp.wrapping_sub(1);
        bus.write(self.sp, v as u8);
    }
    fn pop<B: Z80Bus>(&mut self, bus: &mut B) -> u16 {
        let lo = bus.read(self.sp) as u16;
        self.sp = self.sp.wrapping_add(1);
        let hi = bus.read(self.sp) as u16;
        self.sp = self.sp.wrapping_add(1);
        (hi << 8) | lo
    }
    /// The (HL) / (IX+d) / (IY+d) address; fetches d for the indexed forms and sets WZ for them.
    fn mem_addr<B: Z80Bus>(&mut self, bus: &mut B) -> u16 {
        let a = self.mem_addr_d(bus);
        if self.idx != Idx::Hl {
            // the adder's five T-states, with d's address still on the bus
            bus.idle(self.pc.wrapping_sub(1), 5);
        }
        a
    }
    /// [`Self::mem_addr`] without the five internal T-states, for the forms that spend them elsewhere (LD (IX+d),n
    /// and DD CB d op overlap them with the next operand read).
    fn mem_addr_d<B: Z80Bus>(&mut self, bus: &mut B) -> u16 {
        if self.idx == Idx::Hl {
            return self.hl();
        }
        let d = self.fetch8(bus) as i8 as i16 as u16;
        let base = if self.idx == Idx::Ix {
            self.ix
        } else {
            self.iy
        };
        let a = base.wrapping_add(d);
        self.wz = a;
        a
    }

    // ---------------------------------------------------------------- ALU

    fn add8(&mut self, v: u8, carry: u8) {
        let a = self.a as i32;
        let v = v as i32;
        let r = a + v + carry as i32;
        let rb = (r & 0xff) as usize;
        let f = SZ53[rb] as i32
            | ((a ^ v ^ r) & FH as i32)
            | ((((a ^ r) & (v ^ r)) >> 5) & FPV as i32)
            | ((r >> 8) & FC as i32);
        self.f = f as u8;
        self.q = self.f;
        self.a = rb as u8;
    }
    fn sub8(&mut self, v: u8, carry: u8) -> u8 {
        let a = self.a as i32;
        let v = v as i32;
        let r = a - v - carry as i32;
        let rb = (r & 0xff) as usize;
        let f = SZ53[rb] as i32
            | ((a ^ v ^ r) & FH as i32)
            | ((((a ^ v) & (a ^ r)) >> 5) & FPV as i32)
            | FN as i32
            | ((r >> 8) & FC as i32);
        self.f = f as u8;
        self.q = self.f;
        rb as u8
    }
    fn alu(&mut self, op: u8, v: u8) {
        match op {
            0 => self.add8(v, 0),
            1 => self.add8(v, self.f & FC),
            2 => self.a = self.sub8(v, 0),
            3 => self.a = self.sub8(v, self.f & FC),
            4 => {
                self.a &= v;
                self.f = SZ53P[self.a as usize] | FH;
                self.q = self.f;
            }
            5 => {
                self.a ^= v;
                self.f = SZ53P[self.a as usize];
                self.q = self.f;
            }
            6 => {
                self.a |= v;
                self.f = SZ53P[self.a as usize];
                self.q = self.f;
            }
            _ => {
                // CP: X and Y come from the operand
                self.sub8(v, 0);
                self.f = (self.f & !FXY) | (v & FXY);
                self.q = self.f;
            }
        }
    }
    fn inc8(&mut self, v: u8) -> u8 {
        let r = v.wrapping_add(1);
        self.f = (self.f & FC)
            | SZ53[r as usize]
            | if r == 0x80 { FPV } else { 0 }
            | if r & 0x0f == 0 { FH } else { 0 };
        self.q = self.f;
        r
    }
    fn dec8(&mut self, v: u8) -> u8 {
        let r = v.wrapping_sub(1);
        self.f = (self.f & FC)
            | FN
            | SZ53[r as usize]
            | if v == 0x80 { FPV } else { 0 }
            | if v & 0x0f == 0 { FH } else { 0 };
        self.q = self.f;
        r
    }
    fn add16(&mut self, x: u16, v: u16) -> u16 {
        let (x, v) = (x as i32, v as i32);
        let r = x + v;
        self.wz = ((x + 1) & 0xffff) as u16;
        let f = (self.f & (FS | FZ | FPV)) as i32
            | ((r >> 8) & FXY as i32)
            | (((x ^ v ^ r) >> 8) & FH as i32)
            | ((r >> 16) & FC as i32);
        self.f = f as u8;
        self.q = self.f;
        (r & 0xffff) as u16
    }
    fn adc16(&mut self, v: u16) {
        let x = self.get_xy() as i32; // only HL reaches here
        let v = v as i32;
        let r = x + v + (self.f & FC) as i32;
        let rw = r & 0xffff;
        self.wz = ((x + 1) & 0xffff) as u16;
        let f = ((rw >> 8) & (FS | FXY) as i32)
            | if rw == 0 { FZ as i32 } else { 0 }
            | (((x ^ v ^ r) >> 8) & FH as i32)
            | ((((x ^ r) & (v ^ r)) >> 13) & FPV as i32)
            | ((r >> 16) & FC as i32);
        self.f = f as u8;
        self.q = self.f;
        self.set_hl(rw as u16);
    }
    fn sbc16(&mut self, v: u16) {
        let x = self.hl() as i32;
        let v = v as i32;
        let r = x - v - (self.f & FC) as i32;
        let rw = r & 0xffff;
        self.wz = ((x + 1) & 0xffff) as u16;
        let f = ((rw >> 8) & (FS | FXY) as i32)
            | if rw == 0 { FZ as i32 } else { 0 }
            | (((x ^ v ^ r) >> 8) & FH as i32)
            | ((((x ^ v) & (x ^ r)) >> 13) & FPV as i32)
            | FN as i32
            | ((r >> 16) & FC as i32);
        self.f = f as u8;
        self.q = self.f;
        self.set_hl(rw as u16);
    }
    /// CB-page rotate/shift by y (0 RLC .. 7 SRL); sets flags.
    fn rot(&mut self, y: u8, v: u8) -> u8 {
        let (r, c) = match y {
            0 => {
                let c = v >> 7;
                ((v << 1) | c, c)
            }
            1 => {
                let c = v & 1;
                ((v >> 1) | (c << 7), c)
            }
            2 => (((v << 1) | (self.f & FC)), v >> 7),
            3 => ((v >> 1) | ((self.f & FC) << 7), v & 1),
            4 => (v << 1, v >> 7),
            5 => ((v >> 1) | (v & 0x80), v & 1),
            6 => ((v << 1) | 1, v >> 7), // SLL (undocumented)
            _ => (v >> 1, v & 1),
        };
        self.f = SZ53P[r as usize] | c;
        self.q = self.f;
        r
    }
    /// BIT y,v; `xy` supplies the undocumented X/Y bits.
    fn bit(&mut self, y: u8, v: u8, xy: u8) {
        let m = v & (1 << y);
        self.f = (self.f & FC) | FH | if m != 0 { m & FS } else { FZ | FPV } | (xy & FXY);
        self.q = self.f;
    }
    fn daa(&mut self) {
        let a = self.a;
        let mut t: u8 = 0;
        let mut cf = self.f & FC;
        if (self.f & FH) != 0 || (a & 0x0f) > 9 {
            t = 0x06;
        }
        if cf != 0 || a > 0x99 {
            t |= 0x60;
            cf = FC;
        }
        let (r, hf);
        if self.f & FN != 0 {
            hf = if (self.f & FH) != 0 && (a & 0x0f) < 6 {
                FH
            } else {
                0
            };
            r = a.wrapping_sub(t);
        } else {
            hf = if (a & 0x0f) > 9 { FH } else { 0 };
            r = a.wrapping_add(t);
        }
        self.a = r;
        self.f = SZ53P[r as usize] | (self.f & FN) | cf | hf;
        self.q = self.f;
    }

    // ---------------------------------------------------------------- execution

    /// Executes one instruction or interrupt response; returns its T-states.
    pub fn step<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        if self.wait_per_m1 == 0 {
            return self.exec(bus);
        }
        self.m1s = 0;
        let t = self.exec(bus);
        t + self.m1s * self.wait_per_m1
    }

    fn exec<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        // NMI has priority over INT and cannot be masked.
        if self.nmi_pending {
            self.nmi_pending = false;
            return self.accept_nmi(bus);
        }
        if self.iff1 && !self.ei_last && bus.has_int_source() && bus.int_pending() {
            return self.accept_int(bus);
        }
        self.q_prev = self.q;
        self.q = 0;
        self.ei_last = false;
        self.p_last = false;
        if self.halted {
            // HALT executes NOPs (M1 fetches with refresh) at the address after HALT.
            bus.fetch(self.pc);
            self.inc_r();
            return 4;
        }
        self.idx = Idx::Hl;
        let mut extra = 0;
        let mut op = self.fetch_op(bus);
        while op == 0xdd || op == 0xfd {
            self.idx = if op == 0xdd { Idx::Ix } else { Idx::Iy };
            self.q_prev = 0; // a prefix is a 4 T-state step of its own that leaves the flags alone
            extra += 4;
            op = self.fetch_op(bus);
        }
        if op == 0xcb {
            return extra
                + if self.idx == Idx::Hl {
                    self.exec_cb(bus)
                } else {
                    self.exec_index_cb(bus)
                };
        }
        if op == 0xed {
            self.idx = Idx::Hl; // a DD/FD prefix is ignored by ED instructions
            let op = self.fetch_op(bus);
            return extra + self.exec_ed(bus, op);
        }
        extra + self.exec_main(bus, op)
    }

    fn accept_nmi<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        self.leave_halt();
        self.inc_r();
        self.iff1 = false; // IFF2 keeps the pre-NMI state for RETN
        self.ei_last = false;
        self.p_last = false;
        self.q = 0;
        // the acknowledge is an opcode fetch at PC whose byte is ignored, one T-state longer
        bus.idle(self.pc, 5);
        self.push(bus, self.pc);
        self.pc = 0x66;
        self.wz = 0x66;
        11
    }

    fn accept_int<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        self.leave_halt();
        // An interrupt accepted right after LD A,I / LD A,R reads IFF2 as already cleared (NMOS).
        if self.p_last {
            self.f &= !FPV;
        }
        self.iff1 = false;
        self.iff2 = false;
        self.p_last = false;
        self.q = 0;
        self.inc_r();
        let data = bus.int_ack();
        match self.im {
            2 => {
                self.push(bus, self.pc);
                let vec = ((self.i as u16) << 8) | data as u16;
                self.pc = Self::read16(bus, vec);
                self.wz = self.pc;
                19
            }
            1 => {
                self.push(bus, self.pc);
                self.pc = 0x38;
                self.wz = 0x38;
                13
            }
            _ => {
                // IM 0: the device's byte is executed as an instruction. A daisy chain supplies RST n;
                // other single-byte opcodes run as if fetched (the acknowledge cycle adds 2 T-states).
                if (data & 0xc7) == 0xc7 {
                    self.push(bus, self.pc);
                    self.pc = (data & 0x38) as u16;
                    self.wz = self.pc;
                    return 13;
                }
                self.idx = Idx::Hl;
                2 + self.exec_main(bus, data)
            }
        }
    }

    fn leave_halt(&mut self) {
        self.halted = false;
    }

    fn jr<B: Z80Bus>(&mut self, bus: &mut B) -> u16 {
        let e = self.fetch8(bus) as i8 as i16 as u16;
        self.pc.wrapping_add(e)
    }

    fn exec_main<B: Z80Bus>(&mut self, bus: &mut B, op: u8) -> u32 {
        let idx = self.idx;
        match op {
            0x00 => return 4,
            0x08 => {
                let t = self.af();
                self.set_af(self.af_);
                self.af_ = t;
                return 4;
            }
            0x10 => {
                // DJNZ e
                bus.idle(self.ir(), 1);
                let to = self.jr(bus);
                self.b = self.b.wrapping_sub(1);
                if self.b != 0 {
                    bus.idle(self.pc.wrapping_sub(1), 5);
                    self.pc = to;
                    self.wz = to;
                    return 13;
                }
                return 8;
            }
            0x18 => {
                let to = self.jr(bus);
                bus.idle(self.pc.wrapping_sub(1), 5);
                self.pc = to;
                self.wz = to;
                return 12;
            }
            0x20 | 0x28 | 0x30 | 0x38 => {
                let to = self.jr(bus);
                if self.cond((op >> 3) & 3) {
                    bus.idle(self.pc.wrapping_sub(1), 5);
                    self.pc = to;
                    self.wz = to;
                    return 12;
                }
                return 7;
            }
            0x01 | 0x11 | 0x21 | 0x31 => {
                let v = self.fetch16(bus);
                self.set_rp(op >> 4, v);
                return 10;
            }
            0x09 | 0x19 | 0x29 | 0x39 => {
                bus.idle(self.ir(), 7);
                let r = self.add16(self.get_xy(), self.get_rp(op >> 4));
                self.set_xy(r);
                return 11;
            }
            0x02 | 0x12 => {
                let a = if op == 0x02 { self.bc() } else { self.de() };
                bus.write(a, self.a);
                self.wz = ((self.a as u16) << 8) | (a.wrapping_add(1) & 0xff);
                return 7;
            }
            0x0a | 0x1a => {
                let a = if op == 0x0a { self.bc() } else { self.de() };
                self.a = bus.read(a);
                self.wz = a.wrapping_add(1);
                return 7;
            }
            0x22 => {
                let a = self.fetch16(bus);
                Self::write16(bus, a, self.get_xy());
                self.wz = a.wrapping_add(1);
                return 16;
            }
            0x2a => {
                let a = self.fetch16(bus);
                let v = Self::read16(bus, a);
                self.set_xy(v);
                self.wz = a.wrapping_add(1);
                return 16;
            }
            0x32 => {
                let a = self.fetch16(bus);
                bus.write(a, self.a);
                self.wz = ((self.a as u16) << 8) | (a.wrapping_add(1) & 0xff);
                return 13;
            }
            0x3a => {
                let a = self.fetch16(bus);
                self.a = bus.read(a);
                self.wz = a.wrapping_add(1);
                return 13;
            }
            0x03 | 0x13 | 0x23 | 0x33 => {
                let p = op >> 4;
                bus.idle(self.ir(), 2);
                self.set_rp(p, self.get_rp(p).wrapping_add(1));
                return 6;
            }
            0x0b | 0x1b | 0x2b | 0x3b => {
                let p = op >> 4;
                bus.idle(self.ir(), 2);
                self.set_rp(p, self.get_rp(p).wrapping_sub(1));
                return 6;
            }
            0x34 | 0x35 => {
                if idx == Idx::Hl {
                    let a = self.hl();
                    let v = bus.read(a);
                    let r = if op == 0x34 {
                        self.inc8(v)
                    } else {
                        self.dec8(v)
                    };
                    bus.idle(a, 1);
                    bus.write(a, r);
                    return 11;
                }
                let a = self.mem_addr(bus);
                let v = bus.read(a);
                let r = if op == 0x34 {
                    self.inc8(v)
                } else {
                    self.dec8(v)
                };
                bus.idle(a, 1);
                bus.write(a, r);
                return 19; // + 4 for the prefix = 23
            }
            0x36 => {
                if idx == Idx::Hl {
                    let v = self.fetch8(bus);
                    bus.write(self.hl(), v);
                    return 10;
                }
                let a = self.mem_addr_d(bus);
                let v = self.fetch8(bus);
                bus.idle(self.pc.wrapping_sub(1), 2);
                bus.write(a, v);
                return 15; // + 4 = 19
            }
            0x07 => {
                // RLCA
                let c = self.a >> 7;
                self.a = (self.a << 1) | c;
                self.f = (self.f & (FS | FZ | FPV)) | (self.a & FXY) | c;
                self.q = self.f;
                return 4;
            }
            0x0f => {
                // RRCA
                let c = self.a & 1;
                self.a = (self.a >> 1) | (c << 7);
                self.f = (self.f & (FS | FZ | FPV)) | (self.a & FXY) | c;
                self.q = self.f;
                return 4;
            }
            0x17 => {
                // RLA
                let c = self.a >> 7;
                self.a = (self.a << 1) | (self.f & FC);
                self.f = (self.f & (FS | FZ | FPV)) | (self.a & FXY) | c;
                self.q = self.f;
                return 4;
            }
            0x1f => {
                // RRA
                let c = self.a & 1;
                self.a = (self.a >> 1) | ((self.f & FC) << 7);
                self.f = (self.f & (FS | FZ | FPV)) | (self.a & FXY) | c;
                self.q = self.f;
                return 4;
            }
            0x27 => {
                self.daa();
                return 4;
            }
            0x2f => {
                // CPL
                self.a ^= 0xff;
                self.f = (self.f & (FS | FZ | FPV | FC)) | FH | FN | (self.a & FXY);
                self.q = self.f;
                return 4;
            }
            0x37 => {
                // SCF
                self.f =
                    (self.f & (FS | FZ | FPV)) | FC | (((self.q_prev ^ self.f) | self.a) & FXY);
                self.q = self.f;
                return 4;
            }
            0x3f => {
                // CCF
                self.f = (self.f & (FS | FZ | FPV))
                    | if (self.f & FC) != 0 { FH } else { FC }
                    | (((self.q_prev ^ self.f) | self.a) & FXY);
                self.q = self.f;
                return 4;
            }
            0x76 => {
                // HALT
                self.halted = true;
                return 4;
            }
            0xc9 => {
                self.pc = self.pop(bus);
                self.wz = self.pc;
                return 10;
            }
            0xc3 => {
                self.pc = self.fetch16(bus);
                self.wz = self.pc;
                return 10;
            }
            0xcd => {
                let a = self.fetch16(bus);
                bus.idle(self.pc.wrapping_sub(1), 1);
                self.push(bus, self.pc);
                self.pc = a;
                self.wz = a;
                return 17;
            }
            0xd3 => {
                // OUT (n),A
                let n = self.fetch8(bus);
                bus.output(((self.a as u16) << 8) | n as u16, self.a);
                self.wz = ((self.a as u16) << 8) | (n.wrapping_add(1) as u16);
                return 11;
            }
            0xdb => {
                // IN A,(n)
                let port = ((self.a as u16) << 8) | self.fetch8(bus) as u16;
                self.a = bus.input(port);
                self.wz = port.wrapping_add(1);
                return 11;
            }
            0xd9 => {
                // EXX
                let t = self.bc();
                self.set_bc(self.bc_);
                self.bc_ = t;
                let t = self.de();
                self.set_de(self.de_);
                self.de_ = t;
                let t = self.hl();
                self.set_hl(self.hl_);
                self.hl_ = t;
                return 4;
            }
            0xe3 => {
                // EX (SP),HL/IX/IY: the high byte is written first, (SP+1) then (SP), as the bus shows it on a
                // Z80 (the FUSE tests' event log and SingleStepTests' cycles agree).
                let v = Self::read16(bus, self.sp);
                let xy = self.get_xy();
                bus.idle(self.sp.wrapping_add(1), 1);
                bus.write(self.sp.wrapping_add(1), (xy >> 8) as u8);
                bus.write(self.sp, xy as u8);
                bus.idle(self.sp, 2);
                self.set_xy(v);
                self.wz = v;
                return 19;
            }
            0xe9 => {
                self.pc = self.get_xy();
                return 4;
            }
            0xeb => {
                // never indexed
                let t = self.de();
                self.set_de(self.hl());
                self.set_hl(t);
                return 4;
            }
            0xf3 => {
                self.iff1 = false;
                self.iff2 = false;
                return 4;
            }
            0xfb => {
                self.iff1 = true;
                self.iff2 = true;
                self.ei_last = true;
                return 4;
            }
            0xf9 => {
                bus.idle(self.ir(), 2);
                self.sp = self.get_xy();
                return 6;
            }
            _ => {}
        }
        let x = op >> 6;
        let y = (op >> 3) & 7;
        let z = op & 7;
        if x == 1 {
            // LD r,r'
            if z == 6 {
                if idx == Idx::Hl {
                    let v = bus.read(self.hl());
                    self.set_r_plain(y, v);
                    return 7;
                }
                let a = self.mem_addr(bus);
                let v = bus.read(a);
                self.set_r_plain(y, v);
                return 15; // + 4 = 19
            }
            if y == 6 {
                if idx == Idx::Hl {
                    bus.write(self.hl(), self.get_r_plain(z));
                    return 7;
                }
                let a = self.mem_addr(bus);
                bus.write(a, self.get_r_plain(z));
                return 15;
            }
            self.set_r(y, self.get_r(z));
            return 4;
        }
        if x == 2 {
            // ALU A,r
            if z == 6 {
                if idx == Idx::Hl {
                    let v = bus.read(self.hl());
                    self.alu(y, v);
                    return 7;
                }
                let a = self.mem_addr(bus);
                let v = bus.read(a);
                self.alu(y, v);
                return 15;
            }
            self.alu(y, self.get_r(z));
            return 4;
        }
        if x == 0 {
            return match z {
                4 => {
                    let r = self.inc8(self.get_r(y));
                    self.set_r(y, r);
                    4
                }
                5 => {
                    let r = self.dec8(self.get_r(y));
                    self.set_r(y, r);
                    4
                }
                _ => {
                    // z == 6
                    let v = self.fetch8(bus);
                    self.set_r(y, v);
                    7
                }
            };
        }
        // x == 3
        match z {
            0 => {
                // RET cc
                bus.idle(self.ir(), 1);
                if self.cond(y) {
                    self.pc = self.pop(bus);
                    self.wz = self.pc;
                    return 11;
                }
                5
            }
            1 => {
                // POP rr (AF for p=3)
                let v = self.pop(bus);
                let p = y >> 1;
                if p == 3 {
                    self.set_af(v);
                } else {
                    self.set_rp(p, v);
                }
                10
            }
            2 => {
                // JP cc,nn
                let a = self.fetch16(bus);
                self.wz = a;
                if self.cond(y) {
                    self.pc = a;
                }
                10
            }
            4 => {
                // CALL cc,nn
                let a = self.fetch16(bus);
                self.wz = a;
                if self.cond(y) {
                    bus.idle(self.pc.wrapping_sub(1), 1);
                    self.push(bus, self.pc);
                    self.pc = a;
                    return 17;
                }
                10
            }
            5 => {
                // PUSH rr
                let p = y >> 1;
                let v = if p == 3 { self.af() } else { self.get_rp(p) };
                bus.idle(self.ir(), 1);
                self.push(bus, v);
                11
            }
            6 => {
                let v = self.fetch8(bus);
                self.alu(y, v);
                7
            }
            _ => {
                // RST
                bus.idle(self.ir(), 1);
                self.push(bus, self.pc);
                self.pc = (y as u16) << 3;
                self.wz = self.pc;
                11
            }
        }
    }

    fn cond(&self, c: u8) -> bool {
        let f = self.f;
        match c {
            0 => (f & FZ) == 0,
            1 => (f & FZ) != 0,
            2 => (f & FC) == 0,
            3 => (f & FC) != 0,
            4 => (f & FPV) == 0,
            5 => (f & FPV) != 0,
            6 => (f & FS) == 0,
            _ => (f & FS) != 0,
        }
    }

    /// CB prefix without DD/FD.
    fn exec_cb<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        let op = self.fetch_op(bus);
        let x = op >> 6;
        let y = (op >> 3) & 7;
        let z = op & 7;
        if z == 6 {
            let a = self.hl();
            let v = bus.read(a);
            bus.idle(a, 1);
            return match x {
                0 => {
                    let r = self.rot(y, v);
                    bus.write(a, r);
                    15
                }
                1 => {
                    self.bit(y, v, (self.wz >> 8) as u8);
                    12
                }
                2 => {
                    bus.write(a, v & !(1 << y));
                    15
                }
                _ => {
                    bus.write(a, v | (1 << y));
                    15
                }
            };
        }
        let v = self.get_r_plain(z);
        match x {
            0 => {
                let r = self.rot(y, v);
                self.set_r_plain(z, r);
            }
            1 => self.bit(y, v, v),
            2 => self.set_r_plain(z, v & !(1 << y)),
            _ => self.set_r_plain(z, v | (1 << y)),
        }
        8
    }

    /// DD CB d op / FD CB d op. Returns T-states after the DD/FD prefix (which the caller adds).
    fn exec_index_cb<B: Z80Bus>(&mut self, bus: &mut B) -> u32 {
        let a = self.mem_addr_d(bus); // fetches d, sets WZ
        let op = self.fetch8(bus); // not an M1 cycle: R is not incremented
        bus.idle(self.pc.wrapping_sub(1), 2);
        let x = op >> 6;
        let y = (op >> 3) & 7;
        let z = op & 7;
        let v = bus.read(a);
        bus.idle(a, 1);
        if x == 1 {
            self.bit(y, v, (a >> 8) as u8);
            return 16;
        }
        let r = if x == 0 {
            self.rot(y, v)
        } else if x == 2 {
            v & !(1 << y)
        } else {
            v | (1 << y)
        };
        bus.write(a, r);
        if z != 6 {
            self.set_r_plain(z, r); // undocumented copy to a register
        }
        19
    }

    fn exec_ed<B: Z80Bus>(&mut self, bus: &mut B, op: u8) -> u32 {
        if (0x40..0x80).contains(&op) {
            let y = (op >> 3) & 7;
            let p = y >> 1;
            return match op & 7 {
                0 => {
                    // IN r,(C); ED 70 = IN F,(C): flags only
                    let port = self.bc();
                    let v = bus.input(port);
                    self.wz = port.wrapping_add(1);
                    if y != 6 {
                        self.set_r_plain(y, v);
                    }
                    self.f = (self.f & FC) | SZ53P[v as usize];
                    self.q = self.f;
                    12
                }
                1 => {
                    // OUT (C),r; ED 71 = OUT (C),0 (NMOS)
                    let port = self.bc();
                    bus.output(port, if y == 6 { 0 } else { self.get_r_plain(y) });
                    self.wz = port.wrapping_add(1);
                    12
                }
                2 => {
                    bus.idle(self.ir(), 7);
                    if y & 1 != 0 {
                        self.adc16(self.get_rp(p));
                    } else {
                        self.sbc16(self.get_rp(p));
                    }
                    15
                }
                3 => {
                    // LD (nn),rr / LD rr,(nn)
                    let a = self.fetch16(bus);
                    if y & 1 != 0 {
                        let v = Self::read16(bus, a);
                        self.set_rp(p, v);
                    } else {
                        Self::write16(bus, a, self.get_rp(p));
                    }
                    self.wz = a.wrapping_add(1);
                    20
                }
                4 => {
                    // NEG (and mirrors)
                    let v = self.a;
                    self.a = 0;
                    self.a = self.sub8(v, 0);
                    8
                }
                5 => {
                    // RETN (and mirrors); ED 4D = RETI
                    self.iff1 = self.iff2;
                    self.pc = self.pop(bus);
                    self.wz = self.pc;
                    if op == 0x4d && bus.has_int_source() {
                        bus.reti();
                    }
                    14
                }
                6 => {
                    // IM 0/1/2 (and mirrors; 4E/6E set IM 0)
                    self.im = match y & 3 {
                        2 => 1,
                        3 => 2,
                        _ => 0,
                    };
                    8
                }
                _ => {
                    if y < 4 {
                        // LD I,A, LD R,A, LD A,I, LD A,R: one T-state with IR on the bus after the second fetch
                        bus.idle(self.ir(), 1);
                    }
                    match y {
                        0 => {
                            self.i = self.a; // LD I,A
                            9
                        }
                        1 => {
                            self.r = self.a; // LD R,A
                            9
                        }
                        2 | 3 => {
                            // LD A,I / LD A,R
                            self.a = if y == 2 { self.i } else { self.r };
                            self.f = (self.f & FC)
                                | SZ53[self.a as usize]
                                | if self.iff2 { FPV } else { 0 };
                            self.q = self.f;
                            self.p_last = true;
                            9
                        }
                        4 => {
                            // RRD
                            let a = self.hl();
                            let v = bus.read(a);
                            bus.idle(a, 4);
                            bus.write(a, (self.a << 4) | (v >> 4));
                            self.a = (self.a & 0xf0) | (v & 0x0f);
                            self.f = (self.f & FC) | SZ53P[self.a as usize];
                            self.q = self.f;
                            self.wz = a.wrapping_add(1);
                            18
                        }
                        5 => {
                            // RLD
                            let a = self.hl();
                            let v = bus.read(a);
                            bus.idle(a, 4);
                            bus.write(a, (v << 4) | (self.a & 0x0f));
                            self.a = (self.a & 0xf0) | (v >> 4);
                            self.f = (self.f & FC) | SZ53P[self.a as usize];
                            self.q = self.f;
                            self.wz = a.wrapping_add(1);
                            18
                        }
                        _ => 8, // ED 77, ED 7F: NOP
                    }
                }
            };
        }
        if (0xa0..0xc0).contains(&op) && (op & 7) < 4 {
            return self.exec_block(bus, op);
        }
        8 // every other ED xx is an 8 T-state NOP
    }

    /// LDI/CPI/INI/OUTI and the D / R / DR variants.
    fn exec_block<B: Z80Bus>(&mut self, bus: &mut B, op: u8) -> u32 {
        let dec = (op & 0x08) != 0;
        let repeat = (op & 0x10) != 0;
        let delta: u16 = if dec { 0xffff } else { 1 };
        let delta_i: i32 = if dec { -1 } else { 1 };
        match op & 3 {
            0 => {
                // LDI/LDD/LDIR/LDDR
                let hl = self.hl();
                let de = self.de();
                let v = bus.read(hl);
                bus.write(de, v);
                bus.idle(de, 2);
                self.set_hl(hl.wrapping_add(delta));
                self.set_de(de.wrapping_add(delta));
                let bc = self.bc().wrapping_sub(1);
                self.set_bc(bc);
                let n = v.wrapping_add(self.a);
                let mut f = (self.f & (FS | FZ | FC))
                    | if bc != 0 { FPV } else { 0 }
                    | (n & FX)
                    | ((n << 4) & FY);
                if repeat && bc != 0 {
                    // the repeat: five more T-states with DE (before its step) on the bus while PC goes back
                    bus.idle(de, 5);
                    self.pc = self.pc.wrapping_sub(2);
                    self.wz = self.pc.wrapping_add(1);
                    f = (f & !FXY) | ((self.pc >> 8) as u8 & FXY);
                    self.f = f;
                    self.q = f;
                    return 21;
                }
                self.f = f;
                self.q = f;
                16
            }
            1 => {
                // CPI/CPD/CPIR/CPDR
                let hl = self.hl();
                let v = bus.read(hl);
                bus.idle(hl, 5);
                let r = self.a.wrapping_sub(v);
                let hf = (self.a ^ v ^ r) & FH;
                self.set_hl(hl.wrapping_add(delta));
                let bc = self.bc().wrapping_sub(1);
                self.set_bc(bc);
                self.wz = self.wz.wrapping_add(delta);
                let n = r.wrapping_sub(hf >> 4);
                let mut f = (self.f & FC)
                    | FN
                    | (SZ53[r as usize] & (FS | FZ))
                    | hf
                    | if bc != 0 { FPV } else { 0 }
                    | (n & FX)
                    | ((n << 4) & FY);
                if repeat && bc != 0 && r != 0 {
                    bus.idle(hl, 5);
                    self.pc = self.pc.wrapping_sub(2);
                    self.wz = self.pc.wrapping_add(1);
                    f = (f & !FXY) | ((self.pc >> 8) as u8 & FXY);
                    self.f = f;
                    self.q = f;
                    return 21;
                }
                self.f = f;
                self.q = f;
                16
            }
            2 => {
                // INI/IND/INIR/INDR
                bus.idle(self.ir(), 1);
                let port = self.bc();
                let v = bus.input(port);
                self.wz = port.wrapping_add(delta);
                self.b = self.b.wrapping_sub(1);
                let hl = self.hl();
                bus.write(hl, v);
                self.set_hl(hl.wrapping_add(delta));
                let k = v as i32 + ((self.c as i32 + delta_i) & 0xff);
                let t = self.io_block_flags(v, k, repeat);
                if t > 16 {
                    bus.idle(hl, 5);
                }
                t
            }
            _ => {
                // OUTI/OUTD/OTIR/OTDR
                bus.idle(self.ir(), 1);
                let hl = self.hl();
                let v = bus.read(hl);
                self.b = self.b.wrapping_sub(1);
                let port = self.bc();
                bus.output(port, v);
                self.wz = port.wrapping_add(delta);
                self.set_hl(hl.wrapping_add(delta));
                let k = v as i32 + self.l as i32;
                let t = self.io_block_flags(v, k, repeat);
                if t > 16 {
                    bus.idle(self.bc(), 5);
                }
                t
            }
        }
    }

    fn io_block_flags(&mut self, v: u8, k: i32, repeat: bool) -> u32 {
        let b = self.b;
        let mut f = SZ53[b as usize] | ((v >> 6) & FN);
        let mut pv = PARITY[((k & 7) as u8 ^ b) as usize];
        let hc = k > 0xff;
        if repeat && b != 0 {
            self.pc = self.pc.wrapping_sub(2);
            self.wz = self.pc.wrapping_add(1);
            f = (f & !FXY) | ((self.pc >> 8) as u8 & FXY);
            // While repeating, the block notes describe further changes to P/V and H.
            let mut h = 0;
            if hc {
                if v & 0x80 != 0 {
                    pv ^= PARITY[(b.wrapping_sub(1) & 7) as usize] ^ FPV;
                    h = if (b & 0x0f) == 0 { FH } else { 0 };
                } else {
                    pv ^= PARITY[(b.wrapping_add(1) & 7) as usize] ^ FPV;
                    h = if (b & 0x0f) == 0x0f { FH } else { 0 };
                }
            } else {
                pv ^= PARITY[(b & 7) as usize] ^ FPV;
            }
            self.f = f | pv | h | if hc { FC } else { 0 };
            self.q = self.f;
            return 21;
        }
        self.f = f | pv | if hc { FH | FC } else { 0 };
        self.q = self.f;
        16
    }
}
