//! The MMUs: 1:1 ports of the project's TypeScript model `m68k/src/mmu040.ts` (the 68040 MMU and its own F-line
//! instructions: PFLUSH, PTEST, CINV, CPUSH, MOVE16) and `mmu030.ts` (the 68030's PMMU: PMOVE,
//! PFLUSH, PLOAD, PTEST), chip.m68k 1.1.5.
//!
//! In TS each MMU keeps a reference to the CPU (for its table-search bus cycles and the clock) and
//! to the core's `FamilyState` (`core`: `xlOn` and the last-page caches it drops). Here the MMU
//! lives in `FamilyState::mmu`; the CPU takes it out for a call ([`M68k::with_mmu`]) and hands it
//! an [`MmuCx`] with the bus, the pins and the rest of the family state. Nothing in such a call
//! translates an address through the CPU (the table search reads physical memory on the bus), so
//! the MMU's absence from `fam` meanwhile is never seen. The instructions that do access memory
//! through the CPU (PMOVE's operand, PLOAD's and PTEST's effective address, MOVE16's line) are CPU
//! methods that call into the MMU only for its own state, as the TS does.

use alloc::boxed::Box;
use alloc::collections::BTreeMap;
use alloc::vec::Vec;

use crate::cpu::{vec as v, Bus, BusFault, CpuModel, M68k, Pins, R};
use crate::family::FamilyState;
use crate::ops::{ea, ea_ok, line_f, privileged, trap_here};

/// What an MMU call may use besides its own state (the TS's `cpu` and `core` references).
pub struct MmuCx<'a, B: Bus> {
    pub bus: &'a mut B,
    pub pins: &'a mut Pins,
    pub core: &'a mut FamilyState,
}

impl<B: Bus> MmuCx<'_, B> {
    /// A table-search long read: physical, supervisor data, 8 clocks (also charged as extra).
    fn rd32(&mut self, a: u32) -> R<u32> {
        self.pins.clock += 8.0;
        self.core.extra_clk += 8.0;
        let hi = self.bus.read16(self.pins, a, 5)?;
        let lo = self.bus.read16(self.pins, a.wrapping_add(2), 5)?;
        Ok((hi << 16) | lo)
    }
    fn wr32(&mut self, a: u32, val: u32) -> R<()> {
        self.pins.clock += 8.0;
        self.core.extra_clk += 8.0;
        self.bus.write16(self.pins, a, (val >> 16) & 0xffff, 5)?;
        self.bus.write16(self.pins, a.wrapping_add(2), val & 0xffff, 5)
    }
}

/// The MMU attached to a 68020+ core (family.ts `Mmu`).
#[derive(Clone, Debug)]
pub enum Mmu {
    M040(Box<Mmu040>),
    M030(Box<Mmu030>),
}

impl Mmu {
    pub fn translate<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: u32, size: u32) -> R<u32> {
        match self {
            Mmu::M040(m) => m.translate(cx, addr, fc, write, size),
            Mmu::M030(m) => m.translate(cx, addr, fc, write, size),
        }
    }
    /// The ATC's answer without changing anything: the physical address, or -1.
    pub fn probe(&self, addr: u32, fc: u32, write: u32) -> i64 {
        match self {
            Mmu::M040(m) => m.probe(addr, fc, write),
            Mmu::M030(m) => m.probe(addr, fc, write),
        }
    }
    pub fn reset(&mut self, core: &mut FamilyState) {
        match self {
            Mmu::M040(m) => m.reset(core),
            Mmu::M030(m) => m.reset(core),
        }
    }
    pub fn invalidate(&mut self, core: &mut FamilyState) {
        match self {
            Mmu::M040(m) => m.invalidate(core),
            Mmu::M030(m) => m.invalidate(core),
        }
    }
    /// log2 of the last-page cache's granule.
    pub fn cache_shift(&self) -> u32 {
        match self {
            Mmu::M040(m) => m.cache_shift,
            Mmu::M030(m) => m.cache_shift,
        }
    }
    /// Bumped by every change that can alter a translation.
    pub fn epoch(&self) -> u32 {
        match self {
            Mmu::M040(m) => m.epoch,
            Mmu::M030(m) => m.epoch,
        }
    }
}

// ---- the 68040 MMU -----------------------------------------------------------------------------

const F_V: u32 = 1;
const F_R: u32 = 2;
const F_W: u32 = 4;
const F_S: u32 = 8;
const F_M: u32 = 16;
const F_G: u32 = 32;
/// A bus error during the search (search-result flags only).
const F_B: u32 = 1 << 10;

/// A CINV/CPUSH hook: (caches, scope, physical address).
pub type CacheOpHook = Box<dyn FnMut(u32, u32, u32)>;

/// The 68040 MMU (mmu040.ts `Mmu040`), fields in the TS order.
pub struct Mmu040 {
    pub tc: u32,
    pub urp: u32,
    pub srp: u32,
    pub itt0: u32,
    pub itt1: u32,
    pub dtt0: u32,
    pub dtt1: u32,
    pub mmusr: u32,
    pub atc_tag: [u32; 128],
    pub atc_phys: [u32; 128],
    pub atc_flags: [u16; 128],
    pub(crate) ictr: u32,
    pub(crate) dctr: u32,
    pub(crate) w_phys: u32,
    pub(crate) w_flags: u32,
    pub searches: u32,
    pub epoch: u32,
    pub cache_shift: u32,
    /// Called by CINV/CPUSH: (caches 1 data, 2 instruction, 3 both; scope 1 line, 2 page, 3 all;
    /// physical address). A host hook (a translator drops its code), never state.
    pub on_cache_op: Option<CacheOpHook>,
}

/// A copy of the MMU's state (verify mode's snapshot); the host's cache-op hook is not state and
/// stays with the original.
impl Clone for Mmu040 {
    fn clone(&self) -> Self {
        Mmu040 {
            tc: self.tc,
            urp: self.urp,
            srp: self.srp,
            itt0: self.itt0,
            itt1: self.itt1,
            dtt0: self.dtt0,
            dtt1: self.dtt1,
            mmusr: self.mmusr,
            atc_tag: self.atc_tag,
            atc_phys: self.atc_phys,
            atc_flags: self.atc_flags,
            ictr: self.ictr,
            dctr: self.dctr,
            w_phys: self.w_phys,
            w_flags: self.w_flags,
            searches: self.searches,
            epoch: self.epoch,
            cache_shift: self.cache_shift,
            on_cache_op: None,
        }
    }
}
impl core::fmt::Debug for Mmu040 {
    fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
        f.debug_struct("Mmu040")
            .field("tc", &self.tc)
            .field("urp", &self.urp)
            .field("srp", &self.srp)
            .field("itt0", &self.itt0)
            .field("itt1", &self.itt1)
            .field("dtt0", &self.dtt0)
            .field("dtt1", &self.dtt1)
            .field("mmusr", &self.mmusr)
            .field("atc_tag", &self.atc_tag)
            .field("atc_phys", &self.atc_phys)
            .field("atc_flags", &self.atc_flags)
            .field("ictr", &self.ictr)
            .field("dctr", &self.dctr)
            .field("w_phys", &self.w_phys)
            .field("w_flags", &self.w_flags)
            .field("searches", &self.searches)
            .field("epoch", &self.epoch)
            .field("cache_shift", &self.cache_shift)
            .finish()
    }
}

impl Default for Mmu040 {
    fn default() -> Self {
        Mmu040 {
            tc: 0,
            urp: 0,
            srp: 0,
            itt0: 0,
            itt1: 0,
            dtt0: 0,
            dtt1: 0,
            mmusr: 0,
            atc_tag: [0; 128],
            atc_phys: [0; 128],
            atc_flags: [0; 128],
            ictr: 0,
            dctr: 0,
            w_phys: 0,
            w_flags: 0,
            searches: 0,
            epoch: 0,
            cache_shift: 12,
            on_cache_op: None,
        }
    }
}

/// mmu040.ts field names in the TS order (`Object.keys` of an attached MMU at the pin): the
/// reflected state's, N7.
pub const MMU040_FIELDS: &[&str] = &[
    "cpu", "tc", "urp", "srp", "itt0", "itt1", "dtt0", "dtt1", "mmusr", "atcTag", "atcPhys", "atcFlags", "ictr", "dctr",
    "wPhys", "wFlags", "searches", "epoch", "cacheShift", "core", "onCacheOp",
];
/// mmu030.ts field names, in the TS order.
pub const MMU030_FIELDS: &[&str] =
    &["cpu", "tc", "crpHi", "crpLo", "srpHi", "srpLo", "tt0", "tt1", "mmusr", "atc", "index", "searches", "epoch", "cacheShift", "core"];

impl Mmu040 {
    /// Invalidates the core's cached translations (after registers were changed directly).
    pub fn invalidate(&mut self, core: &mut FamilyState) {
        self.refresh(core);
        self.changed(core);
    }
    /// Recomputes the core's view (`xlOn`, the cache granule); returns whether it changed.
    fn refresh(&mut self, core: &mut FamilyState) -> bool {
        let sh = self.cache_shift;
        let xl = core.xl_on;
        self.cache_shift = 12;
        core.xl_on = (self.tc & 0x8000) != 0 || ((self.itt0 | self.itt1 | self.dtt0 | self.dtt1) & 0x8000) != 0;
        self.cache_shift != sh || core.xl_on != xl
    }
    fn changed(&mut self, core: &mut FamilyState) {
        self.epoch = self.epoch.wrapping_add(1);
        core.drop_pages();
    }
    /// `changed` for a change that leaves every instruction translation as it was.
    fn changed_data(&mut self, core: &mut FamilyState) {
        self.epoch = self.epoch.wrapping_add(1);
        core.drop_data();
    }
    fn touched(&mut self, core: &mut FamilyState) {
        self.epoch = self.epoch.wrapping_add(1);
        core.drop_caches();
    }
    fn evicted(&mut self, core: &mut FamilyState, i: usize) {
        self.epoch = self.epoch.wrapping_add(1);
        let sh = self.page_shift();
        let tag = self.atc_tag[i];
        let set = ((i & 63) >> 2) as u32;
        core.drop_page(i < 64, (((tag >> 1) << 4) | set) << sh, sh, tag & 1);
    }

    pub fn reset(&mut self, core: &mut FamilyState) {
        self.tc &= 0x4000;
        self.itt0 = 0;
        self.itt1 = 0;
        self.dtt0 = 0;
        self.dtt1 = 0;
        self.invalidate(core);
    }
    fn page_shift(&self) -> u32 {
        if self.tc & 0x4000 != 0 { 13 } else { 12 }
    }

    /// TTR match; returns the register or 0. TT0 wins when both match.
    pub fn tt_match(&self, addr: u32, fc: u32, instr: bool) -> u32 {
        let t0 = if instr { self.itt0 } else { self.dtt0 };
        let t1 = if instr { self.itt1 } else { self.dtt1 };
        if (t0 | t1) & 0x8000 == 0 {
            return 0;
        }
        for tt in [t0, t1] {
            if tt & 0x8000 == 0 {
                continue;
            }
            let base = tt >> 24;
            let mask = (tt >> 16) & 0xff;
            if ((addr >> 24) ^ base) & !mask & 0xff != 0 {
                continue;
            }
            let sf = (tt >> 13) & 3;
            if sf == 0 && fc & 4 != 0 {
                continue;
            }
            if sf == 1 && fc & 4 == 0 {
                continue;
            }
            return tt;
        }
        0
    }

    fn lookup(&self, base: usize, set: usize, tag: u32) -> i32 {
        let i0 = base + set * 4;
        for w in 0..4 {
            let i = i0 + w;
            if (self.atc_flags[i] as u32 & F_V) != 0 && self.atc_tag[i] == tag {
                return i as i32;
            }
        }
        -1
    }
    fn tag_of(addr: u32, sh: u32, fc: u32) -> u32 {
        // JS: (addr >>> (sh + 4)) * 2 + ((fc >> 2) & 1), then >>> 0
        (addr >> (sh + 4)).wrapping_mul(2).wrapping_add((fc >> 2) & 1)
    }

    pub fn probe(&self, addr: u32, fc: u32, write: u32) -> i64 {
        if fc == 7 {
            return addr as i64;
        }
        let instr = (fc & 3) == 2;
        let tt = self.tt_match(addr, fc, instr);
        if tt != 0 {
            return if write != 0 && tt & 4 != 0 { -1 } else { addr as i64 };
        }
        if self.tc & 0x8000 == 0 {
            return addr as i64;
        }
        let sh = self.page_shift();
        let base = if instr { 0 } else { 64 };
        let set = ((addr >> sh) & 15) as usize;
        let tag = Self::tag_of(addr, sh, fc);
        let i = self.lookup(base, set, tag);
        if i < 0 {
            return -1;
        }
        let f = self.atc_flags[i as usize] as u32;
        let user = fc & 4 == 0;
        if write != 0 && f & F_R != 0 && f & F_M == 0 && f & F_W == 0 && !(f & F_S != 0 && user) {
            return -1;
        }
        if f & F_R == 0 || (f & F_S != 0 && user) || (write != 0 && f & F_W != 0) {
            return -1;
        }
        self.atc_phys[i as usize].wrapping_add(addr & ((1 << sh) - 1)) as i64
    }

    pub fn translate<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: u32, size: u32) -> R<u32> {
        if fc == 7 {
            return Ok(addr);
        }
        let instr = (fc & 3) == 2;
        let tt = self.tt_match(addr, fc, instr);
        if tt != 0 {
            if write != 0 && tt & 4 != 0 {
                return Err(BusFault::access(addr, write == 1, fc, instr, size, true, false, write == 2));
            }
            return Ok(addr);
        }
        if self.tc & 0x8000 == 0 {
            return Ok(addr);
        }
        let sh = self.page_shift();
        let base = if instr { 0 } else { 64 };
        let set = ((addr >> sh) & 15) as usize;
        let tag = Self::tag_of(addr, sh, fc);
        let mut i = self.lookup(base, set, tag);
        let user = fc & 4 == 0;
        if i >= 0 && write != 0 {
            // The first write to a page whose entry has M clear searches again to set M.
            let f = self.atc_flags[i as usize] as u32;
            if f & F_R != 0 && f & F_M == 0 && f & F_W == 0 && !(f & F_S != 0 && user) {
                self.evicted(cx.core, i as usize);
                self.atc_flags[i as usize] = 0;
                i = -1;
            }
        }
        if i < 0 {
            i = self.fill(cx, base, set, tag, addr, fc, write != 0)? as i32;
        }
        let i = i as usize;
        let f = self.atc_flags[i] as u32;
        if f & F_R == 0 || (f & F_S != 0 && user) || (write != 0 && f & F_W != 0) {
            return Err(BusFault::access(addr, write == 1, fc, instr, size, true, false, write == 2));
        }
        Ok(self.atc_phys[i].wrapping_add(addr & ((1 << sh) - 1)))
    }

    /// Searches the tables and loads an entry (R clear if the search failed); returns its index.
    #[allow(clippy::too_many_arguments)]
    fn fill<B: Bus>(&mut self, cx: &mut MmuCx<B>, base: usize, set: usize, tag: u32, addr: u32, fc: u32, write: bool) -> R<usize> {
        self.walk(cx, addr, fc, write, true)?;
        let mut way: i32 = -1;
        for w in 0..4 {
            if (self.atc_flags[base + set * 4 + w] as u32 & F_V) == 0 {
                way = w as i32;
                break;
            }
        }
        if way < 0 {
            if base == 0 {
                way = self.ictr as i32;
                self.ictr = (self.ictr + 1) & 3;
            } else {
                way = self.dctr as i32;
                self.dctr = (self.dctr + 1) & 3;
            }
        }
        let i = base + set * 4 + way as usize;
        if (self.atc_flags[i] as u32 & F_V) != 0 {
            self.evicted(cx.core, i);
        }
        self.atc_tag[i] = tag;
        self.atc_phys[i] = self.w_phys;
        let fl = if self.w_flags & F_B != 0 { self.w_flags & !F_R } else { self.w_flags };
        self.atc_flags[i] = ((fl & 0x3ff) | F_V) as u16;
        self.touched(cx.core);
        Ok(i)
    }

    /// The table search; result in w_phys/w_flags. A bus error during it sets F_B; any other
    /// error (none: the search makes only bus cycles) would pass.
    pub fn walk<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: bool, update: bool) -> R<()> {
        self.searches = self.searches.wrapping_add(1);
        self.touched(cx.core);
        self.w_phys = 0;
        self.w_flags = 0;
        match self.walk_inner(cx, addr, fc, write, update) {
            Ok(()) => Ok(()),
            Err(e) if !e.address => {
                self.w_flags = F_B;
                Ok(())
            }
            Err(e) => Err(e),
        }
    }
    fn walk_inner<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: bool, update: bool) -> R<()> {
        let p8 = (self.tc & 0x4000) != 0;
        let root = (if fc & 4 != 0 { self.srp } else { self.urp }) & !0x1ff;
        let mut w = 0;
        let ra = root.wrapping_add((addr >> 25) << 2);
        let rd = cx.rd32(ra)?;
        if rd & 2 == 0 {
            return Ok(());
        }
        if rd & 4 != 0 {
            w = F_W;
        }
        let pa = (rd & !0x1ff).wrapping_add(((addr >> 18) & 0x7f) << 2);
        let pd = cx.rd32(pa)?;
        if update && rd & 8 == 0 {
            cx.wr32(ra, rd | 8)?;
        }
        if pd & 2 == 0 {
            return Ok(());
        }
        if pd & 4 != 0 {
            w = F_W;
        }
        let mut ga = (pd & if p8 { !0x7f } else { !0xff }).wrapping_add((if p8 { (addr >> 13) & 0x1f } else { (addr >> 12) & 0x3f }) << 2);
        let mut gd = cx.rd32(ga)?;
        if update && pd & 8 == 0 {
            cx.wr32(pa, pd | 8)?;
        }
        if (gd & 3) == 2 {
            ga = gd & !3;
            gd = cx.rd32(ga)?;
            if (gd & 3) == 2 {
                return Ok(());
            }
        }
        if (gd & 3) == 0 {
            return Ok(());
        }
        if gd & 4 != 0 {
            w = F_W;
        }
        let s = if gd & 0x80 != 0 { F_S } else { 0 };
        let mut nd = gd;
        if update && !(s != 0 && fc & 4 == 0) {
            nd |= 8;
            if write && w == 0 {
                nd |= 0x10;
            }
            // mmu040.ts compares the int32 that `nd |= 8` leaves with the descriptor as read (a
            // uint32): a descriptor with bit 31 set (a page at 0x80000000 and above: the NeXTbus
            // slots) is always written back, even unchanged (8 clocks); kept so, 1:1
            if nd != gd || gd & 0x8000_0000 != 0 {
                cx.wr32(ga, nd)?;
            }
        }
        self.w_phys = gd & if p8 { !0x1fff } else { !0xfff };
        self.w_flags = F_R
            | w
            | s
            | (if nd & 0x10 != 0 { F_M } else { 0 })
            | (if gd & 0x400 != 0 { F_G } else { 0 })
            | (((gd >> 5) & 3) << 6)
            | (((gd >> 8) & 3) << 8);
        Ok(())
    }

    /// opmode 0 PFLUSHN (An), 1 PFLUSH (An), 2 PFLUSHAN, 3 PFLUSHA. FC from DFC.
    pub fn pflush(&mut self, core: &mut FamilyState, opmode: u32, addr: u32, dfc: u32) {
        let sh = self.page_shift();
        let one = opmode < 2;
        let each = opmode != 3 && !self.refresh(core);
        if each {
            self.touched(core);
        } else {
            self.changed(core);
        }
        let keep_g = (opmode & 1) == 0;
        let set = (addr >> sh) & 15;
        let tag = Self::tag_of(addr, sh, dfc);
        for i in 0..128 {
            let f = self.atc_flags[i] as u32;
            if f & F_V == 0 {
                continue;
            }
            if keep_g && f & F_G != 0 {
                continue;
            }
            if one && ((((i & 63) >> 2) as u32) != set || self.atc_tag[i] != tag) {
                continue;
            }
            if each {
                self.evicted(core, i);
            }
            self.atc_flags[i] = 0;
        }
    }

    pub fn ptest<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, dfc: u32, write: bool) -> R<()> {
        // (invalidate, but a PTEST changes no instruction translation: the translator keeps its code pages)
        if self.refresh(cx.core) {
            self.changed(cx.core);
        } else {
            self.changed_data(cx.core);
        }
        let instr = (dfc & 3) == 2;
        let tt = self.tt_match(addr, dfc, instr);
        if tt != 0 {
            self.mmusr = 3;
            return Ok(());
        }
        let sh = self.page_shift();
        let base = if instr { 0 } else { 64 };
        let set = ((addr >> sh) & 15) as usize;
        let tag = Self::tag_of(addr, sh, dfc);
        let old = self.lookup(base, set, tag);
        if old >= 0 {
            self.atc_flags[old as usize] = 0;
        }
        let i = self.fill(cx, base, set, tag, addr, dfc, write)?;
        let f = self.atc_flags[i] as u32;
        if f & F_R == 0 {
            self.mmusr = if self.w_flags & F_B != 0 { 0x800 } else { 0 };
            return Ok(());
        }
        self.mmusr = (self.atc_phys[i] & !0xfff)
            | (if f & F_G != 0 { 0x400 } else { 0 })
            | (((f >> 8) & 3) << 8)
            | (if f & F_S != 0 { 0x80 } else { 0 })
            | (((f >> 6) & 3) << 5)
            | (if f & F_M != 0 { 0x10 } else { 0 })
            | (if f & F_W != 0 { 4 } else { 0 })
            | 1;
        Ok(())
    }

    pub fn get_reg(&self, code: u32) -> u32 {
        match code {
            0x003 => self.tc,
            0x004 => self.itt0,
            0x005 => self.itt1,
            0x006 => self.dtt0,
            0x007 => self.dtt1,
            0x805 => self.mmusr,
            0x806 => self.urp,
            0x807 => self.srp,
            _ => 0,
        }
    }
    pub fn set_reg(&mut self, core: &mut FamilyState, code: u32, val: u32) {
        let before = self.get_reg(code);
        let ttm = 0xffff_e364;
        match code {
            0x003 => self.tc = val & 0xc000,
            0x004 => self.itt0 = val & ttm,
            0x005 => self.itt1 = val & ttm,
            0x006 => self.dtt0 = val & ttm,
            0x007 => self.dtt1 = val & ttm,
            0x805 => self.mmusr = val,
            0x806 => self.urp = val & !0x1ff,
            0x807 => self.srp = val & !0x1ff,
            _ => {}
        }
        let view_changed = self.refresh(core);
        if view_changed || ((0x003..=0x007).contains(&code) && self.get_reg(code) != before) {
            // (DTT0/DTT1 translate data only: with the view unchanged, instruction translations stay)
            if !view_changed && (code == 0x006 || code == 0x007) {
                self.changed_data(core);
            } else if !view_changed && (code == 0x004 || code == 0x005) {
                // (ITT0/ITT1: only the code pages the old or the new setting matches)
                self.epoch = self.epoch.wrapping_add(1);
                core.drop_itt(before, self.get_reg(code));
            } else {
                self.changed(core);
            }
        } else {
            self.touched(core);
        }
    }
}

// ---- the 68030 PMMU ----------------------------------------------------------------------------

/// An ATC entry (mmu030.ts `AtcEntry`), with an id standing in for the TS object identity.
#[derive(Clone, Copy, Debug)]
pub struct AtcEntry030 {
    id: u64,
    pub key: u32,
    pub fc: u32,
    pub page: u32,
    pub phys: u32,
    pub b: bool,
    pub wp: bool,
    pub m: bool,
    pub ci: bool,
    pub s: bool,
}

/// A table search's result (also what PTEST reports).
#[derive(Clone, Copy, Debug, Default)]
struct Search {
    phys: u32,
    b: bool,
    l: bool,
    s: bool,
    wp: bool,
    i: bool,
    m: bool,
    ci: bool,
    levels: u32,
    last_desc: u32,
    page_shift: u32,
    invalid: bool,
}

/// The 68030's PMMU (mmu030.ts `Mmu030`), fields in the TS order.
#[derive(Clone, Debug)]
pub struct Mmu030 {
    pub tc: u32,
    pub crp_hi: u32,
    pub crp_lo: u32,
    pub srp_hi: u32,
    pub srp_lo: u32,
    pub tt0: u32,
    pub tt1: u32,
    pub mmusr: u32,
    pub atc: Vec<AtcEntry030>,
    /// The TS `index` Map: key -> the entry it names (by id); kept with the TS's own updates,
    /// stale names included, so lookups answer exactly as the Map does.
    index: BTreeMap<u32, u64>,
    next_id: u64,
    pub searches: u32,
    pub epoch: u32,
    pub cache_shift: u32,
}

impl Default for Mmu030 {
    fn default() -> Self {
        Mmu030 {
            tc: 0,
            crp_hi: 0,
            crp_lo: 0,
            srp_hi: 0,
            srp_lo: 0,
            tt0: 0,
            tt1: 0,
            mmusr: 0,
            atc: Vec::new(),
            index: BTreeMap::new(),
            next_id: 0,
            searches: 0,
            epoch: 0,
            cache_shift: 12,
        }
    }
}

/// The low `n` bits of `a` (mmu030.ts `lowBits`).
fn low_bits(a: u32, n: i32) -> u32 {
    if n >= 32 {
        a
    } else if n <= 0 {
        0
    } else {
        a & ((1u32 << n) - 1)
    }
}

/// TC is valid when PS >= 8 and PS + IS + the TI fields up to the first zero sum to 32.
pub fn tc_valid(tc: u32) -> bool {
    let ps = (tc >> 20) & 15;
    let is = (tc >> 16) & 15;
    if ps < 8 {
        return false;
    }
    let mut sum = ps + is;
    for t in [(tc >> 12) & 15, (tc >> 8) & 15, (tc >> 4) & 15, tc & 15] {
        if t == 0 {
            break;
        }
        sum += t;
    }
    sum == 32 && ((tc >> 12) & 15) != 0
}

impl Mmu030 {
    pub fn invalidate(&mut self, core: &mut FamilyState) {
        self.cache_shift = self.granule();
        core.xl_on = (self.tc & 0x8000_0000) != 0;
        self.changed(core);
    }
    fn changed(&mut self, core: &mut FamilyState) {
        self.epoch = self.epoch.wrapping_add(1);
        core.drop_pages();
    }
    pub fn reset(&mut self, core: &mut FamilyState) {
        self.tc = 0;
        self.tt0 = 0;
        self.tt1 = 0;
        self.atc.clear();
        self.index.clear();
        self.mmusr = 0;
        self.invalidate(core);
    }
    fn granule(&self) -> u32 {
        if self.tc & 0x8000_0000 != 0 { 12.min((self.tc >> 20) & 15) } else { 12 }
    }
    fn ps(&self) -> u32 {
        (self.tc >> 20) & 15
    }

    fn tt_match(&self, addr: u32, fc: u32, write: u32) -> bool {
        if (self.tt0 | self.tt1) & 0x8000 == 0 {
            return false;
        }
        for tt in [self.tt0, self.tt1] {
            if tt & 0x8000 == 0 {
                continue;
            }
            let base = tt >> 24;
            let mask = (tt >> 16) & 0xff;
            if ((addr >> 24) ^ base) & !mask & 0xff != 0 {
                continue;
            }
            let fcb = (tt >> 4) & 7;
            let fcm = tt & 7;
            if (fc ^ fcb) & !fcm & 7 != 0 {
                continue;
            }
            if write == 2 && tt & 0x100 == 0 {
                continue;
            }
            if tt & 0x100 == 0 && (if tt & 0x200 != 0 { write != 0 } else { write == 0 }) {
                continue;
            }
            return true;
        }
        false
    }

    fn key_of(fc: u32, page: u32) -> u32 {
        (fc << 24) | (page & 0xff_ffff)
    }
    fn find(&self, key: u32, fc: u32, page: u32) -> Option<usize> {
        let id = *self.index.get(&key)?;
        let i = self.atc.iter().position(|e| e.id == id)?;
        let e = &self.atc[i];
        if e.fc == fc && e.page == page { Some(i) } else { None }
    }
    fn remove(&mut self, core: &mut FamilyState, i: usize) {
        let e = self.atc.remove(i);
        self.index.remove(&e.key);
        self.changed(core);
    }

    pub fn probe(&self, addr: u32, fc: u32, write: u32) -> i64 {
        if fc == 7 {
            return addr as i64;
        }
        if self.tt_match(addr, fc, write) {
            return addr as i64;
        }
        if self.tc & 0x8000_0000 == 0 {
            return addr as i64;
        }
        let ps = self.ps();
        let page = addr >> ps;
        let Some(i) = self.find(Self::key_of(fc, page), fc, page) else { return -1 };
        let e = &self.atc[i];
        if write != 0 && !e.m && !e.b && !e.wp && !(e.s && fc & 4 == 0) {
            return -1;
        }
        if e.b || (e.s && fc & 4 == 0) || (write != 0 && e.wp) {
            return -1;
        }
        let off = if ps == 0 { 0 } else { addr & ((1 << ps) - 1) };
        e.phys.wrapping_add(off) as i64
    }

    pub fn translate<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: u32, size: u32) -> R<u32> {
        if fc == 7 {
            return Ok(addr);
        }
        if self.tt_match(addr, fc, write) {
            return Ok(addr);
        }
        if self.tc & 0x8000_0000 == 0 {
            return Ok(addr);
        }
        let ps = self.ps();
        let page = addr >> ps;
        let key = Self::key_of(fc, page);
        let mut found = self.find(key, fc, page);
        let stale = match found {
            None => true,
            Some(i) => {
                let e = &self.atc[i];
                write != 0 && !e.m && !e.b && !e.wp && !(e.s && fc & 4 == 0)
            }
        };
        if stale {
            if let Some(i) = found {
                self.remove(cx.core, i);
            }
            found = Some(self.load(cx, addr, fc, write != 0)?);
        }
        let e = self.atc[found.expect("an entry")];
        if e.b || (e.s && fc & 4 == 0) || (write != 0 && e.wp) {
            return Err(BusFault::access(addr, write == 1, fc, (fc & 3) == 2, size, true, false, write == 2));
        }
        let off = if ps == 0 { 0 } else { addr & ((1 << ps) - 1) };
        Ok(e.phys.wrapping_add(off))
    }

    /// A table search that creates an ATC entry (B set on any failure); returns its index.
    fn load<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: bool) -> R<usize> {
        let s = self.search(cx, addr, fc, write, 7, true)?;
        let ps = self.ps();
        let id = self.next_id;
        self.next_id += 1;
        let e = AtcEntry030 {
            id,
            key: Self::key_of(fc, addr >> ps),
            fc,
            page: addr >> ps,
            phys: s.phys,
            b: s.b || s.l || s.invalid,
            wp: s.wp,
            m: s.m,
            ci: s.ci,
            s: s.s,
        };
        if self.atc.len() >= 22 {
            let old = self.atc.remove(0);
            self.index.remove(&old.key);
        }
        self.atc.push(e);
        self.index.insert(e.key, id);
        Ok(self.atc.len() - 1)
    }

    /// The table search. `max_level` 7 searches to the page; PTEST may stop earlier. `update`
    /// sets U and M as a normal search does (PTEST does not).
    fn search<B: Bus>(&mut self, cx: &mut MmuCx<B>, addr: u32, fc: u32, write: bool, max_level: u32, update: bool) -> R<Search> {
        self.searches = self.searches.wrapping_add(1);
        self.changed(cx.core);
        let tc = self.tc;
        let ps = self.ps();
        let is = (tc >> 16) & 15;
        let tix = [(tc >> 12) & 15, (tc >> 8) & 15, (tc >> 4) & 15, tc & 15];
        let mut r = Search { page_shift: ps, ..Default::default() };
        let use_srp = (tc & 0x0200_0000) != 0 && (fc & 4) != 0;
        let mut dt = (if use_srp { self.srp_hi } else { self.crp_hi }) & 3;
        let mut table_addr = (if use_srp { self.srp_lo } else { self.crp_lo }) & !15;
        let mut lim_hi = if use_srp { self.srp_hi } else { self.crp_hi };
        let mut have_limit = true;
        let mut bit: i32 = 32 - is as i32;
        let mut levels: Vec<i32> = Vec::new();
        if tc & 0x0100_0000 != 0 {
            levels.push(-1);
        }
        for &t in &tix {
            if t == 0 {
                break;
            }
            levels.push(t as i32);
        }
        for li in 0..levels.len() {
            if dt == 1 {
                break;
            }
            if dt == 0 {
                r.invalid = true;
                r.i = true;
                return Ok(r);
            }
            let lv = levels[li];
            let width = if lv == -1 { 3 } else { lv };
            // JS: (addr >>> (bit - width)) & ((1 << width) - 1); shift counts are taken mod 32
            let idx = if lv == -1 { fc & 7 } else { addr.wrapping_shr((bit - width) as u32) & ((1u32 << width) - 1) };
            if lv != -1 {
                bit -= width;
            }
            if have_limit && lv != -1 {
                let limit = (lim_hi >> 16) & 0x7fff;
                let lower = (lim_hi & 0x8000_0000) != 0;
                if if lower { idx < limit } else { idx > limit } {
                    r.l = true;
                    r.b = false;
                    r.levels = li as u32;
                    return Ok(r);
                }
            }
            let long = dt == 3;
            let mut desc_addr = table_addr.wrapping_add(idx * if long { 8 } else { 4 });
            r.levels = li as u32 + 1;
            r.last_desc = desc_addr;
            let mut d = cx.rd32(desc_addr)?;
            let mut lo = if long { cx.rd32(desc_addr.wrapping_add(4))? } else { 0 };
            let mut ndt = d & 3;
            let last = li == levels.len() - 1;
            if last && (ndt == 2 || ndt == 3) {
                // Indirect descriptor: points at the page descriptor.
                desc_addr = if long { lo & !3 } else { d & !3 };
                let plong = ndt == 3;
                d = cx.rd32(desc_addr)?;
                lo = if plong { cx.rd32(desc_addr.wrapping_add(4))? } else { 0 };
                ndt = d & 3;
                r.last_desc = desc_addr;
                if ndt != 1 {
                    r.invalid = true;
                    r.i = true;
                    return Ok(r);
                }
                return self.page(cx, r, addr, fc, write, d, lo, plong, desc_addr, bit, update);
            }
            if ndt == 0 {
                r.invalid = true;
                r.i = true;
                return Ok(r);
            }
            if long && d & 0x100 != 0 {
                r.s = true;
            }
            if d & 4 != 0 {
                r.wp = true;
            }
            if ndt == 1 {
                return self.page(cx, r, addr, fc, write, d, lo, long, desc_addr, bit, update);
            }
            // A table descriptor: set U, continue.
            if update && d & 8 == 0 && !(r.s && fc & 4 == 0) {
                cx.wr32(desc_addr, d | 8)?;
            }
            table_addr = (if long { lo } else { d }) & !15;
            lim_hi = if long { d } else { 0x7fff_0000 };
            have_limit = long;
            dt = ndt;
            if max_level < 7 && r.levels >= max_level {
                return Ok(r);
            }
        }
        if dt == 1 {
            // Early termination at the root pointer: the root's table address is the page base.
            r.phys = table_addr.wrapping_add(low_bits(addr, bit)).wrapping_sub(low_bits(addr, ps as i32));
            return Ok(r);
        }
        r.invalid = true;
        r.i = true;
        Ok(r)
    }

    #[allow(clippy::too_many_arguments)]
    fn page<B: Bus>(
        &mut self,
        cx: &mut MmuCx<B>,
        mut r: Search,
        addr: u32,
        fc: u32,
        write: bool,
        d: u32,
        lo: u32,
        long: bool,
        desc_addr: u32,
        bit: i32,
        update: bool,
    ) -> R<Search> {
        if long && d & 0x100 != 0 {
            r.s = true;
        }
        if d & 4 != 0 {
            r.wp = true;
        }
        if d & 0x40 != 0 {
            r.ci = true;
        }
        let ps = r.page_shift;
        let base = (if long { lo } else { d }) & 0xffff_ff00;
        let extra = if bit > ps as i32 { low_bits(addr, bit).wrapping_sub(low_bits(addr, ps as i32)) } else { 0 };
        r.phys = (base & !((1u32 << ps) - 1)).wrapping_add(extra);
        let sv = r.s && fc & 4 == 0;
        let mut nd = d;
        if update && !sv {
            if nd & 8 == 0 {
                nd |= 8;
            }
            if write && !r.wp && nd & 0x10 == 0 {
                nd |= 0x10;
            }
            if nd != d {
                cx.wr32(desc_addr, nd)?;
            }
        }
        r.m = (nd & 0x10) != 0;
        Ok(r)
    }

    /// Flushes the entries `pred` selects (all with `None`).
    pub fn flush(&mut self, core: &mut FamilyState, pred: Option<&dyn Fn(&AtcEntry030) -> bool>) {
        self.invalidate(core);
        if let Some(p) = pred {
            self.atc.retain(|e| !p(e));
        } else {
            self.atc.clear();
        }
        self.index.clear();
        for e in &self.atc {
            self.index.insert(e.key, e.id);
        }
    }
}

// ---- the CPU side: attach, the MMUs' registers and instructions --------------------------------

impl<B: Bus> M68k<B> {
    /// Runs `f` with the MMU taken out of the family state and a context of the rest.
    pub fn with_mmu<T>(&mut self, f: impl FnOnce(&mut Mmu, &mut MmuCx<B>) -> T) -> T {
        let fam = self.fam.as_deref_mut().expect("a 68020+ core");
        let mut m = fam.mmu.take().expect("an MMU");
        let mut cx = MmuCx { bus: &mut self.bus, pins: &mut self.pins, core: fam };
        let r = f(&mut m, &mut cx);
        cx.core.mmu = Some(m);
        r
    }

    /// mmu040.ts `attachMmu040`: the 68040 MMU, and the 68040's own F-line instructions (in TS
    /// installed for every 68040 once mmu040.ts is loaded: `lineFHooks.f040`).
    pub fn attach_mmu040(&mut self) {
        assert!(self.model == CpuModel::M68040, "attachMmu040: 68040 only");
        let fam = self.f();
        fam.f040_ops = true;
        fam.mmu = Some(Mmu::M040(Box::default()));
        self.with_mmu(|m, cx| m.invalidate(cx.core));
    }
    /// mmu030.ts `attachMmu030`.
    pub fn attach_mmu030(&mut self) {
        assert!(self.model == CpuModel::M68030, "attachMmu030: 68030 only");
        self.f().mmu = Some(Mmu::M030(Box::default()));
        self.with_mmu(|m, cx| m.invalidate(cx.core));
    }
    /// `Mmu.invalidate` (a machine calls it after a state was restored).
    pub fn mmu_invalidate(&mut self) {
        if self.fr().mmu.is_some() {
            self.with_mmu(|m, cx| m.invalidate(cx.core));
        }
    }
    pub fn mmu040(&self) -> Option<&Mmu040> {
        match self.fr().mmu.as_ref() {
            Some(Mmu::M040(m)) => Some(m),
            _ => None,
        }
    }
    pub fn mmu040_mut(&mut self) -> Option<&mut Mmu040> {
        match self.f().mmu.as_mut() {
            Some(Mmu::M040(m)) => Some(m),
            _ => None,
        }
    }
    pub fn mmu030(&self) -> Option<&Mmu030> {
        match self.fr().mmu.as_ref() {
            Some(Mmu::M030(m)) => Some(m),
            _ => None,
        }
    }

    /// family-ops.ts `mmuRegs.get` as mmu040.ts sets it.
    pub(crate) fn mmu_reg_get(&mut self, code: u32) -> u32 {
        self.mmu040().map_or(0, |m| m.get_reg(code))
    }
    /// family-ops.ts `mmuRegs.set` as mmu040.ts sets it.
    pub(crate) fn mmu_reg_set(&mut self, code: u32, val: u32) {
        if self.mmu040().is_some() {
            self.with_mmu(|m, cx| {
                if let Mmu::M040(m) = m {
                    m.set_reg(cx.core, code, val);
                }
            });
        }
    }

    /// family-ops.ts `lineFHooks.pmmu030` as mmu030.ts sets it.
    pub(crate) fn pmmu030_line_f(&mut self, op: u32) -> R<()> {
        if self.mmu030().is_some() {
            self.mmu030_exec(op)
        } else {
            trap_here(self, v::LINE_F)
        }
    }

    fn with_mmu030<T>(&mut self, f: impl FnOnce(&mut Mmu030, &mut MmuCx<B>) -> T) -> T {
        self.with_mmu(|m, cx| match m {
            Mmu::M030(m) => f(m, cx),
            Mmu::M040(_) => unreachable!("a 68030 PMMU"),
        })
    }
    fn mmu030_ps(&self) -> u32 {
        self.mmu030().expect("a 68030 PMMU").ps()
    }

    /// mmu030.ts `exec`: a cpid-0 F-line word (PMOVE, PFLUSH, PLOAD, PTEST).
    fn mmu030_exec(&mut self, op: u32) -> R<()> {
        if (op & 0xffc0) != 0xf000 {
            return trap_here(self, v::LINE_F);
        }
        if !privileged(self)? {
            return Ok(());
        }
        let e = self.ext()?;
        let mode = (op >> 3) & 7;
        let reg = op & 7;
        let top = e >> 13;
        // Every form with an effective address (PMOVE, PLOAD, PFLUSH <ea>, PTEST) takes control alterable modes only
        // (M68000PM/AD Rev. 1, the MC68030 pages of PMOVE, PLOAD, PFLUSH and PTEST); any other is an undefined pattern
        // of a CpID-0 word, which the MC68030 takes as an unimplemented F-line instruction in supervisor mode (vector 11;
        // MC68030UM 3rd ed. §8.1.5 and §9.8). It never reaches the EA decoder (mmu030.ts 1.1.4).
        let ea_bad = !ea_ok(op, ea::CTL_ALT);
        if top == 0 || top == 2 || top == 3 {
            if ea_bad {
                return trap_here(self, v::LINE_F);
            }
            return self.pmove030(e, mode, reg);
        }
        if top == 1 {
            let fc_of = self.fc_field030(e & 0x1f);
            let pm = (e >> 10) & 7;
            if (pm == 0 || pm == 6) && ea_bad {
                return trap_here(self, v::LINE_F);
            }
            if pm == 0 {
                // PLOAD: search and load an entry for <ea>
                let a = self.ea_addr(mode, reg, 2, 2)?;
                self.with_mmu030(|m, cx| {
                    let page = a >> m.ps();
                    let key = Mmu030::key_of(fc_of, page);
                    if let Some(i) = m.find(key, fc_of, page) {
                        m.remove(cx.core, i);
                    }
                    if m.tc & 0x8000_0000 != 0 {
                        m.load(cx, a, fc_of, (e & 0x200) == 0)?;
                    }
                    Ok(())
                })?;
            } else if pm == 1 {
                self.with_mmu030(|m, cx| m.flush(cx.core, None));
            } else {
                let mask = (e >> 5) & 7;
                if pm == 4 {
                    self.with_mmu030(|m, cx| m.flush(cx.core, Some(&|x: &AtcEntry030| ((x.fc ^ fc_of) & mask) == 0)));
                } else if pm == 6 {
                    let a = self.ea_addr(mode, reg, 2, 2)?;
                    let page = a >> self.mmu030_ps();
                    self.with_mmu030(|m, cx| m.flush(cx.core, Some(&|x: &AtcEntry030| ((x.fc ^ fc_of) & mask) == 0 && x.page == page)));
                } else {
                    return trap_here(self, v::LINE_F);
                }
            }
            self.tick(8);
            return self.prefetch();
        }
        if top == 4 {
            if ea_bad {
                return trap_here(self, v::LINE_F);
            }
            return self.ptest030(e, mode, reg);
        }
        trap_here(self, v::LINE_F)
    }

    fn fc_field030(&self, f: u32) -> u32 {
        if f & 0x10 != 0 {
            return f & 7;
        }
        if f & 0x08 != 0 {
            return self.r[(f & 7) as usize] & 7;
        }
        if f == 0 { self.fr().sfc } else { self.fr().dfc }
    }

    fn pmove030(&mut self, e: u32, mode: u32, reg: u32) -> R<()> {
        self.with_mmu030(|m, cx| m.invalidate(cx.core));
        let to_mem = (e & 0x200) != 0;
        let fd = (e & 0x100) != 0;
        let top = e >> 13;
        let preg = (e >> 10) & 7;
        // 0 tc, 1 srp, 2 crp, 3 tt0, 4 tt1, 5 mmusr
        let which = if top == 0 {
            match preg {
                2 => 3,
                3 => 4,
                _ => return trap_here(self, v::LINE_F),
            }
        } else if top == 2 {
            match preg {
                0 => 0,
                2 => 1,
                3 => 2,
                _ => return trap_here(self, v::LINE_F),
            }
        } else {
            5
        };
        let quad = which == 1 || which == 2;
        let size = if which == 5 { 1 } else { 2 };
        if to_mem {
            let m = self.mmu030().expect("PMMU");
            let (hi, lo) = if which == 1 { (m.srp_hi, m.srp_lo) } else { (m.crp_hi, m.crp_lo) };
            let val = match which {
                0 => m.tc,
                3 => m.tt0,
                4 => m.tt1,
                _ => m.mmusr,
            };
            if quad {
                let a = self.ea_addr(mode, reg, 2, 2)?;
                self.write32(a, hi)?;
                self.write32(a.wrapping_add(4), lo)?;
            } else {
                self.write_ea(mode, reg, size, val)?;
            }
            return self.prefetch();
        }
        if quad {
            let a = self.ea_addr(mode, reg, 2, 2)?;
            let hi = self.read32(a)?;
            let lo = self.read32(a.wrapping_add(4))?;
            if (hi & 3) == 0 {
                return self.config_error030();
            }
            self.with_mmu030(|m, _| {
                if which == 1 {
                    m.srp_hi = hi;
                    m.srp_lo = lo;
                } else {
                    m.crp_hi = hi;
                    m.crp_lo = lo;
                }
            });
        } else {
            let val = self.read_ea(mode, reg, size)?;
            if which == 0 {
                if (val & 0x8000_0000) != 0 && !tc_valid(val) {
                    return self.config_error030();
                }
                self.with_mmu030(|m, _| m.tc = val & 0x83ff_ffff);
            } else if which == 3 {
                self.with_mmu030(|m, _| m.tt0 = val & 0xffff_8777);
            } else if which == 4 {
                self.with_mmu030(|m, _| m.tt1 = val & 0xffff_8777);
            } else {
                self.with_mmu030(|m, _| m.mmusr = val & 0xffff);
            }
        }
        if !fd && which != 5 {
            self.with_mmu030(|m, cx| m.flush(cx.core, None));
        }
        self.with_mmu030(|m, cx| m.invalidate(cx.core));
        self.tick(8);
        self.prefetch()
    }

    /// MMU configuration exception (vector 56, format $2).
    fn config_error030(&mut self) -> R<()> {
        let pc = self.pc.wrapping_sub(2);
        let ipc = self.instr_pc;
        self.exception_format2(56, pc, ipc)
    }

    fn ptest030(&mut self, e: u32, mode: u32, reg: u32) -> R<()> {
        let level = (e >> 10) & 7;
        let write = (e & 0x200) == 0;
        let fc = self.fc_field030(e & 0x1f);
        let a = self.ea_addr(mode, reg, 2, 2)?;
        let sr;
        if level == 0 {
            let m = self.mmu030().expect("PMMU");
            let page = a >> m.ps();
            let ent = m.find(Mmu030::key_of(fc, page), fc, page).map(|i| m.atc[i]);
            sr = if m.tt_match(a, fc, if write { 1 } else { 0 }) {
                0x0040
            } else if let Some(ent) = ent {
                (if ent.b { 0x8000 } else { 0 })
                    | (if ent.s && fc & 4 == 0 { 0x2000 } else { 0 })
                    | (if ent.wp { 0x0800 } else { 0 })
                    | (if ent.m { 0x0200 } else { 0 })
            } else {
                0x0400
            };
        } else {
            let s = self.with_mmu030(|m, cx| m.search(cx, a, fc, write, level, false))?;
            sr = (if s.b { 0x8000 } else { 0 })
                | (if s.l { 0x4000 } else { 0 })
                | (if s.s && fc & 4 == 0 { 0x2000 } else { 0 })
                | (if s.wp { 0x0800 } else { 0 })
                | (if s.i { 0x0400 } else { 0 })
                | (if s.m { 0x0200 } else { 0 })
                | (s.levels & 7);
            if e & 0x100 != 0 {
                self.r[8 + ((e >> 5) & 7) as usize] = s.last_desc;
            }
        }
        self.with_mmu030(|m, _| m.mmusr = sr);
        self.tick(20);
        self.prefetch()
    }

    /// mmu040.ts `lineFHooks.f040`: MOVE16, CINV/CPUSH, PFLUSH, PTEST.
    pub(crate) fn f040_line_f(&mut self, op: u32) -> R<()> {
        let hi = op & 0xff00;
        if hi == 0xf600 && ((op & 0xffe0) == 0xf600 || (op & 0xfff8) == 0xf620) {
            return self.move16(op);
        }
        if hi == 0xf400 {
            // CINV (bit 5 clear) / CPUSH (bit 5 set): caches bits 7-6, scope bits 4-3.
            let scope = (op >> 3) & 3;
            if scope == 0 {
                return line_f(self, op);
            }
            if !privileged(self)? {
                return Ok(());
            }
            let addr = self.r[8 + (op & 7) as usize];
            if let Some(Mmu::M040(m)) = self.f().mmu.as_mut() {
                if let Some(cb) = m.on_cache_op.as_mut() {
                    cb((op >> 6) & 3, scope, addr);
                }
            }
            if self.fr().ms.is_some() {
                let fam = self.f();
                let k = fam.ms.as_mut().expect("ms").cache_op((op >> 6) & 3, scope, addr, (op & 0x20) != 0);
                fam.extra_clk += k as f64;
                self.pins.clock += k as f64;
            }
            self.tick(4);
            return self.prefetch();
        }
        if hi == 0xf500 {
            if (op & 0xffe0) == 0xf500 {
                if !privileged(self)? {
                    return Ok(());
                }
                if self.mmu040().is_some() {
                    let a = self.r[8 + (op & 7) as usize];
                    let dfc = self.fr().dfc;
                    self.with_mmu(|m, cx| {
                        if let Mmu::M040(m) = m {
                            m.pflush(cx.core, (op >> 3) & 3, a, dfc);
                        }
                    });
                }
                self.tick(4);
                return self.prefetch();
            }
            if (op & 0xffd8) == 0xf548 {
                if !privileged(self)? {
                    return Ok(());
                }
                if self.mmu040().is_some() {
                    let a = self.r[8 + (op & 7) as usize];
                    let dfc = self.fr().dfc;
                    self.with_mmu(|m, cx| match m {
                        Mmu::M040(m) => m.ptest(cx, a, dfc, (op & 0x20) == 0),
                        Mmu::M030(_) => Ok(()),
                    })?;
                }
                self.tick(20);
                return self.prefetch();
            }
        }
        line_f(self, op)
    }

    /// MOVE16: a 16-byte, line-aligned copy. Write faults restart it (no held writes).
    fn move16(&mut self, op: u32) -> R<()> {
        if (op & 0xfff8) == 0xf620 {
            let e = self.ext()?;
            if (e & 0x8fff) != 0x8000 {
                return line_f(self, op);
            }
            let ax = 8 + (op & 7) as usize;
            let ay = 8 + ((e >> 12) & 7) as usize;
            let (src, dst) = (self.r[ax], self.r[ay]);
            self.copy_line(src, dst)?;
            self.r[ax] = self.r[ax].wrapping_add(16);
            if ay != ax {
                self.r[ay] = self.r[ay].wrapping_add(16);
            }
        } else {
            let mode = (op >> 3) & 3;
            let ay = 8 + (op & 7) as usize;
            let abs = self.ext32()?;
            let (src, dst) = if mode == 0 || mode == 2 { (self.r[ay], abs) } else { (abs, self.r[ay]) };
            self.copy_line(src, dst)?;
            if mode < 2 {
                self.r[ay] = self.r[ay].wrapping_add(16);
            }
        }
        self.prefetch()
    }
    fn copy_line(&mut self, src: u32, dst: u32) -> R<()> {
        self.f().no_hold = true;
        // MOVE16's line transfers do not allocate: the memory system is asked once for both lines.
        let ms = self.f().ms.take();
        let r = (|| {
            let s = src & !15;
            let d = dst & !15;
            let mut vals = [0u32; 4];
            for (k, o) in [0u32, 4, 8, 12].into_iter().enumerate() {
                vals[k] = self.read32(s.wrapping_add(o))?;
            }
            for (i, &val) in vals.iter().enumerate() {
                self.write32(d.wrapping_add(4 * i as u32), val)?;
            }
            Ok((s, d))
        })();
        let r = match (r, ms.is_some()) {
            (Ok((s, d)), true) => {
                let fc = if self.supervisor() { 5 } else { 1 };
                (|| {
                    let ps = self.xlate(s, fc, 0, 4)?;
                    let pd = self.xlate(d, fc, 1, 4)?;
                    Ok((ps, pd))
                })()
                .map(|(ps, pd)| Some((ps, pd)))
            }
            (Ok(_), false) => Ok(None),
            (Err(e), _) => Err(e),
        };
        let fam = self.f();
        fam.no_hold = false;
        fam.ms = ms;
        match r {
            Ok(Some((ps, pd))) => {
                let k = fam.ms.as_mut().expect("ms").move16(ps, pd);
                fam.extra_clk += k as f64;
                self.pins.clock += k as f64;
                Ok(())
            }
            Ok(None) => Ok(()),
            Err(e) => Err(e),
        }
    }
}
