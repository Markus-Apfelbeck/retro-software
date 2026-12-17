//! The 68040's memory system as a cost model: a 1:1 port of the project's TypeScript model `m68k/src/memsys040.ts`
//! (chip.m68k 1.1.2). The instruction and data caches' tags, the caching modes of the machine's
//! memory, and the bus cycles that misses, pushes, cache-inhibited and device accesses take; memory
//! itself is not cached (see the TS header for the model and its documented deviations).
//!
//! The TS keeps the state (tag store, dirty flags, FIFO counters, the bus-time slot, counters) and
//! the two line maps in one WebAssembly.Memory, and its miss handlers are a wasm module (one
//! implementation for the interpreter and translated code). This port keeps the same bytes at
//! the same offsets in [`MemSys040::mem`] and runs the miss handlers as Rust with the wasm's i32
//! semantics. Both layouts of the TS: its own memory (`gram` null: cache region at 0, line maps at
//! 0x10000; [`MemSys040::new`]) and the translator's GuestRam world (`gram`: the cache region at
//! GR.CACHE, the line maps at the GuestRam's `line_maps`; [`MemSys040::new_in`]), where translated
//! code reads the line maps and the engine answers the regions' dmiss/imiss with these handlers.

use crate::guestram::{GuestRam, GR};
use alloc::vec;
use alloc::vec::Vec;
use core::ptr::NonNull;

/// The memory the model's state and line maps live in (the TS's `msMem`).
#[derive(Clone, Debug)]
enum Store {
    Own(Vec<u8>),
    /// A GuestRam's memory (the TS's `gram.memory`): the allocation outlives the model (both
    /// belong to one machine: the GuestRam to the CPU's bus, the model to the CPU) and never moves.
    World { ptr: NonNull<u8>, len: usize },
}

/// Costs in bus clocks (memsys040.ts `MemCosts`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct MemCosts {
    /// The first bus cycle of a line read.
    pub fill: u32,
    /// A line transfer.
    pub line: u32,
    /// A device bus cycle.
    pub device: u32,
}

/// The cache region's layout (memsys040.ts `R`).
mod r {
    pub const DTAGS: usize = 0x000;
    pub const ITAGS: usize = 0x400;
    pub const DDIRTY: usize = 0x800;
    pub const DFIFO: usize = 0x900;
    pub const IFIFO: usize = 0x940;
    pub const SIZE: usize = 0x980;
    pub const CNT: usize = 0x980;
    pub const BUSF: usize = 0x990;
}
/// A relative bus time far enough in the past (the bus idle).
const IDLE: i32 = -(1 << 30);
/// Physical pages (4 KB) in the 32-bit space.
const PAGES: usize = 1 << 20;

/// memsys040.ts field names in the TS order (`Object.keys` at the pin; the reflected state's, N7).
pub const MEMSYS040_FIELDS: &[&str] = &[
    "msState", "msDmap", "msImap", "msPage", "msHelp", "msAt", "msBusFree", "msBus", "msMem", "msTags", "msCnt", "msCosts", "msLayout", "dOn", "iOn",
];

/// The 68040 memory system (memsys040.ts `MemSys040`).
#[derive(Clone, Debug)]
pub struct MemSys040 {
    /// The memory the TS's views look into: the cache region at `at_cache`, the line maps at
    /// `at_dmap` and `at_imap`.
    store: Store,
    /// Physical page -> line index of the page's first line, or -1 (ignored) / -2 (device).
    pub ms_page: Vec<i32>,
    /// memsys040.ts `msAt`.
    pub at_cache: usize,
    pub at_dmap: usize,
    pub at_imap: usize,
    pub lines: usize,
    /// The clock until which the external bus is busy (machine state).
    pub ms_bus_free: f64,
    pub ms_costs: MemCosts,
    /// The machine's cache-inhibited ranges: [offset, bytes, clocks per access].
    inhibited: Vec<(u32, u32, u32)>,
    pub(crate) d_on: bool,
    pub(crate) i_on: bool,
}

impl MemSys040 {
    /// memsys040.ts `new MemSys040(layout, costs, null)`. `page_offset(page)`: the line-space
    /// offset of the 4 KB physical page, -1 for a page the model ignores, -2 for a device page.
    pub fn new(size: u32, page_offset: &dyn Fn(u32) -> i64, inhibited: &[(u32, u32, u32)], costs: MemCosts) -> Self {
        Self::make(size, page_offset, inhibited, costs, None)
    }
    /// memsys040.ts `new MemSys040(layout, costs, gram)`: the model in the GuestRam's memory.
    pub fn new_in(gram: &mut GuestRam, size: u32, page_offset: &dyn Fn(u32) -> i64, inhibited: &[(u32, u32, u32)], costs: MemCosts) -> Self {
        assert!(gram.size == size && gram.line_maps >= 0, "MemSys040: the GuestRam has no line maps for this layout");
        Self::make(size, page_offset, inhibited, costs, Some(gram))
    }
    /// The model's memory is this GuestRam's (the TS's `ms.msMem === ram.memory`).
    pub fn in_world(&self, gram: &GuestRam) -> bool {
        matches!(self.store, Store::World { ptr, .. } if ptr.as_ptr() == gram.ptr())
    }
    fn make(size: u32, page_offset: &dyn Fn(u32) -> i64, inhibited: &[(u32, u32, u32)], costs: MemCosts, gram: Option<&mut GuestRam>) -> Self {
        let lines = (size >> 4) as usize;
        assert!(size.is_multiple_of(0x10000), "MemSys040: the line space must be a multiple of 64 KB");
        for k in core::iter::once(costs.fill).chain(inhibited.iter().map(|r| r.2)) {
            assert!(k <= 63, "MemSys040: a per-access cost must be 0-63 clocks");
        }
        let (store, cache, dmap) = match gram {
            Some(g) => (Store::World { ptr: NonNull::new(g.ptr()).unwrap(), len: g.len() }, GR::CACHE as usize, g.line_maps as usize),
            None => {
                let bytes = 0x10000 + 2 * lines;
                (Store::Own(vec![0; bytes.div_ceil(0x10000) * 0x10000]), 0, 0x10000)
            }
        };
        let mut ms_page = vec![0i32; PAGES];
        for (p, slot) in ms_page.iter_mut().enumerate() {
            let o = page_offset(p as u32);
            *slot = if o >= 0 {
                if o + 0xfff < size as i64 { lines as i32 - 1 - (o >> 4) as i32 } else { -1 }
            } else if o == -2 {
                -2
            } else {
                -1
            };
        }
        let mut m = MemSys040 {
            store,
            ms_page,
            at_cache: cache,
            at_dmap: dmap,
            at_imap: dmap + lines,
            lines,
            ms_bus_free: 0.0,
            ms_costs: costs,
            inhibited: inhibited.to_vec(),
            d_on: true,
            i_on: true,
        };
        m.state_mut().fill(0);
        m.rebuild();
        m
    }
    #[inline(always)]
    fn mem(&self) -> &[u8] {
        match &self.store {
            Store::Own(v) => v,
            // SAFETY: the GuestRam's allocation of `len` bytes, alive and fixed (see Store::World)
            Store::World { ptr, len } => unsafe { core::slice::from_raw_parts(ptr.as_ptr(), *len) },
        }
    }
    #[inline(always)]
    fn mem_mut(&mut self) -> &mut [u8] {
        match &mut self.store {
            Store::Own(v) => v,
            // SAFETY: as `mem`
            Store::World { ptr, len } => unsafe { core::slice::from_raw_parts_mut(ptr.as_ptr(), *len) },
        }
    }

    // ---- the shared memory, as the TS's views and the wasm handlers read it ------------------

    #[inline(always)]
    fn ld8(&self, a: usize) -> u32 {
        self.mem()[a] as u32
    }
    #[inline(always)]
    fn st8(&mut self, a: usize, v: u32) {
        self.mem_mut()[a] = v as u8;
    }
    #[inline(always)]
    fn ld32(&self, a: usize) -> i32 {
        let b: [u8; 4] = self.mem()[a..a + 4].try_into().unwrap();
        i32::from_le_bytes(b)
    }
    #[inline(always)]
    fn st32(&mut self, a: usize, v: i32) {
        self.mem_mut()[a..a + 4].copy_from_slice(&v.to_le_bytes());
    }
    #[inline(always)]
    fn tag(&self, which: usize, k: usize) -> i32 {
        self.ld32(self.at_cache + if which == 0 { r::DTAGS } else { r::ITAGS } + 4 * k)
    }
    #[inline(always)]
    fn set_tag(&mut self, which: usize, k: usize, v: i32) {
        self.st32(self.at_cache + if which == 0 { r::DTAGS } else { r::ITAGS } + 4 * k, v);
    }
    pub fn dmap(&self, i: usize) -> u32 {
        self.ld8(self.at_dmap + i)
    }
    pub fn imap(&self, i: usize) -> u32 {
        self.ld8(self.at_imap + i)
    }
    /// The model's machine state (the tag store, dirty flags, FIFO counters: `msState`).
    pub fn state(&self) -> &[u8] {
        &self.mem()[self.at_cache..self.at_cache + r::SIZE]
    }
    pub fn state_mut(&mut self) -> &mut [u8] {
        let c = self.at_cache;
        &mut self.mem_mut()[c..c + r::SIZE]
    }
    #[inline(always)]
    fn busf(&self) -> i32 {
        self.ld32(self.at_cache + r::BUSF)
    }
    #[inline(always)]
    fn set_busf(&mut self, v: i32) {
        self.st32(self.at_cache + r::BUSF, v);
    }
    #[inline(always)]
    fn cnt_inc(&mut self, n: usize) {
        let a = self.at_cache + r::CNT + 4 * n;
        let v = self.ld32(a).wrapping_add(1);
        self.st32(a, v);
    }

    /// Line index of the line-space offset `o`.
    pub fn line_of(&self, o: u32) -> i32 {
        self.lines as i32 - 1 - (o >> 4) as i32
    }

    // ---- the interpreter's accesses ----------------------------------------------------------

    /// A data access at physical `p` at clock `now`: its clocks beyond a cache hit.
    pub fn data(&mut self, p: u32, write: u32, now: f64) -> u32 {
        let pi = self.ms_page[(p >> 12) as usize];
        if pi < 0 {
            return if pi == -1 { 0 } else { self.ms_costs.device };
        }
        let i = (pi - ((p & 0xfff) >> 4) as i32) as usize;
        let v = self.dmap(i);
        if if write == 0 { (v & 1) != 0 } else { v == 3 } {
            return 0;
        }
        self.data_miss(i, write, now)
    }
    /// `data` past the map's test.
    pub fn data_miss(&mut self, i: usize, write: u32, now: f64) -> u32 {
        // (the TS stores this into an Int32Array, i.e. ToInt32; clamped to [IDLE, 2^30], NaN
        // included, that is the plain truncation)
        let b = f64::max(IDLE as f64, f64::min(self.ms_bus_free - now, (1 << 30) as f64)) as i32;
        self.set_busf(b);
        let c = self.dmiss(i as i32, write as i32, 0);
        self.ms_bus_free = now + self.busf() as f64;
        c as u32
    }
    /// The instruction at physical `p` at clock `now`: the clocks of its line's fill.
    pub fn instr(&mut self, p: u32, now: f64) -> u32 {
        let pi = self.ms_page[(p >> 12) as usize];
        if pi < 0 {
            return 0;
        }
        let i = (pi - ((p & 0xfff) >> 4) as i32) as usize;
        if self.imap(i) != 0 {
            return 0;
        }
        self.instr_miss(i, now)
    }
    /// `instr` past the map's test.
    pub fn instr_miss(&mut self, i: usize, now: f64) -> u32 {
        // (the TS stores this into an Int32Array, i.e. ToInt32; clamped to [IDLE, 2^30], NaN
        // included, that is the plain truncation)
        let b = f64::max(IDLE as f64, f64::min(self.ms_bus_free - now, (1 << 30) as f64)) as i32;
        self.set_busf(b);
        let c = self.imiss(i as i32, 0);
        self.ms_bus_free = now + self.busf() as f64;
        c as u32
    }
    /// The bus time relative to `base` for translated code.
    pub fn bus_enter(&mut self, base: f64) {
        // (the TS stores this into an Int32Array, i.e. ToInt32; clamped to [IDLE, 2^30], NaN
        // included, that is the plain truncation)
        let b = f64::max(IDLE as f64, f64::min(self.ms_bus_free - base, (1 << 30) as f64)) as i32;
        self.set_busf(b);
    }
    /// Back from translated code whose clock 0 was `base`.
    pub fn bus_leave(&mut self, base: f64) {
        self.ms_bus_free = base + self.busf() as f64;
    }
    /// MOVE16: line transfers that do not allocate.
    pub fn move16(&mut self, src: u32, dst: u32) -> u32 {
        let mut c = 0;
        let ps = self.ms_page[(src >> 12) as usize];
        let pd = self.ms_page[(dst >> 12) as usize];
        if ps == -2 {
            c += self.ms_costs.device;
        } else if ps >= 0 {
            let v = self.dmap((ps - ((src & 0xfff) >> 4) as i32) as usize);
            c += if v & 0x80 != 0 {
                if self.d_on { (v >> 1) & 0x3f } else { self.ms_costs.line }
            } else if v == 0 {
                self.ms_costs.line
            } else {
                0
            };
        }
        if pd == -2 {
            c += self.ms_costs.device;
        } else if pd >= 0 {
            let i = pd - ((dst & 0xfff) >> 4) as i32;
            let v = self.dmap(i as usize);
            if v & 0x80 != 0 {
                c += if self.d_on { (v >> 1) & 0x3f } else { self.ms_costs.line };
            } else {
                if v != 0 && self.d_on {
                    c += self.drop_line(0, i, true);
                }
                c += self.ms_costs.line;
            }
        }
        c
    }

    // ---- cache control ------------------------------------------------------------------------

    /// MOVEC to the CACR (DE bit 31, IE bit 15).
    pub fn set_cacr(&mut self, v: u32) {
        let d = (v & 0x8000_0000) != 0;
        let i = (v & 0x8000) != 0;
        if d == self.d_on && i == self.i_on {
            return;
        }
        self.d_on = d;
        self.i_on = i;
        self.rebuild();
    }
    /// CINV/CPUSH: the clocks of the pushes.
    pub fn cache_op(&mut self, caches: u32, scope: u32, addr: u32, push: bool) -> u32 {
        let mut c = 0;
        for which in [0usize, 1] {
            if caches & (if which == 0 { 1 } else { 2 }) == 0 {
                continue;
            }
            if scope == 3 {
                for k in 0..256 {
                    if self.tag(which, k) != 0 {
                        c += self.drop_way(which, k, push);
                    }
                }
                continue;
            }
            let pi = self.ms_page[(addr >> 12) as usize];
            if pi < 0 {
                continue;
            }
            let first = if scope == 1 { pi - ((addr & 0xfff) >> 4) as i32 } else { pi };
            let n = if scope == 1 { 1 } else { 256 };
            for j in 0..n {
                c += self.drop_line(which, first - j, push);
            }
        }
        c
    }
    /// Removes line `i` from cache `which` if it is there; the push's clocks.
    fn drop_line(&mut self, which: usize, i: i32, push: bool) -> u32 {
        let set = (i & 63) as usize;
        for w in 0..4 {
            if self.tag(which, set * 4 + w) == i.wrapping_add(1) {
                return self.drop_way(which, set * 4 + w, push);
            }
        }
        0
    }
    fn drop_way(&mut self, which: usize, k: usize, push: bool) -> u32 {
        let i = self.tag(which, k) - 1;
        self.set_tag(which, k, 0);
        let mut c = 0;
        if which == 0 {
            let dd = self.at_cache + r::DDIRTY + k;
            if push && self.ld8(dd) != 0 {
                c = self.ms_costs.line;
                self.cnt_inc(2);
            }
            self.st8(dd, 0);
            if self.d_on {
                // (a negative index writes nothing in a TS typed array)
                if i >= 0 && (i as usize) < self.lines {
                    let a = self.at_dmap + i as usize;
                    self.st8(a, 0);
                }
            }
        } else if self.i_on && i >= 0 && (i as usize) < self.lines {
            let a = self.at_imap + i as usize;
            self.st8(a, 0);
        }
        c
    }

    /// The counters: data misses, instruction misses, dirty lines pushed.
    pub fn counters(&self) -> (i32, i32, i32) {
        let c = self.at_cache + r::CNT;
        (self.ld32(c), self.ld32(c + 4), self.ld32(c + 8))
    }

    /// After a restore or a CACR change: the line maps from the tags, the enable bits from `cacr`.
    pub fn restored(&mut self, cacr: u32) {
        self.d_on = (cacr & 0x8000_0000) != 0;
        self.i_on = (cacr & 0x8000) != 0;
        self.rebuild();
    }
    /// A hardware reset: CACR clear; the lines stay.
    pub fn reset(&mut self) {
        self.restored(0);
    }

    fn rebuild(&mut self) {
        let lines = self.lines;
        let dfill = if self.d_on { 0 } else { (0x80 | (self.ms_costs.fill << 1)) as u8 };
        let ifill = if self.i_on { 0 } else { 1 };
        let (d0, i0) = (self.at_dmap, self.at_imap);
        self.mem_mut()[d0..d0 + lines].fill(dfill);
        self.mem_mut()[i0..i0 + lines].fill(ifill);
        if self.d_on {
            for k in 0..256 {
                let t = self.tag(0, k);
                if t != 0 {
                    let dirty = self.ld8(self.at_cache + r::DDIRTY + k) != 0;
                    self.st8(d0 + (t - 1) as usize, if dirty { 3 } else { 1 });
                }
            }
        }
        if self.i_on {
            for k in 0..256 {
                let t = self.tag(1, k);
                if t != 0 {
                    self.st8(i0 + (t - 1) as usize, 1);
                }
            }
        }
        for j in 0..self.inhibited.len() {
            let (o, n, c) = self.inhibited[j];
            let mut a = o;
            while a < o + n {
                let i = lines - 1 - (a >> 4) as usize;
                self.st8(d0 + i, 0x80 | (c << 1));
                self.st8(i0 + i, 1);
                a += 16;
            }
        }
    }

    // ---- the miss handlers (memsys040.ts buildHelpers: wasm, i32 arithmetic) -----------------

    /// stall := max(0, BUSF - now)
    #[inline(always)]
    fn stall_of(&self, now: i32) -> i32 {
        let s = self.busf().wrapping_sub(now);
        if s < 0 { 0 } else { s }
    }
    /// BUSF := now + stall + busy
    #[inline(always)]
    fn occupy(&mut self, now: i32, stall: i32, busy: i32) {
        self.set_busf(now.wrapping_add(stall).wrapping_add(busy));
    }
    /// The lowest way of `set` whose tag equals `want`, or -1.
    #[inline(always)]
    fn find_way(&self, which: usize, set: i32, want: i32) -> i32 {
        // the set's four tags in one bounds-checked read
        let a = self.at_cache + if which == 0 { r::DTAGS } else { r::ITAGS } + 16 * set as usize;
        let t: &[u8; 16] = self.mem()[a..a + 16].try_into().unwrap();
        for w in 0..4 {
            if i32::from_le_bytes([t[4 * w], t[4 * w + 1], t[4 * w + 2], t[4 * w + 3]]) == want {
                return w as i32;
            }
        }
        -1
    }
    /// dmiss(idx, write, now) -> clocks.
    pub fn dmiss(&mut self, idx: i32, wr: i32, now: i32) -> i32 {
        let k = self.ms_costs;
        let set = idx & 63;
        let dmap = self.at_dmap;
        let v = self.ld8(dmap + idx as u32 as usize);
        if v & 0x80 != 0 {
            let stall = self.stall_of(now);
            let busy = ((v >> 1) & 0x3f) as i32;
            self.occupy(now, stall, busy);
            if wr != 0 {
                return stall;
            }
            return stall.wrapping_add(busy);
        }
        if v != 0 {
            if wr != 0 {
                self.st8(dmap + idx as u32 as usize, 3);
                let want = idx.wrapping_add(1);
                let way = self.find_way(0, set, want);
                if way >= 0 {
                    self.st8(self.at_cache + r::DDIRTY + (set * 4 + way) as usize, 1);
                }
            }
            return 0;
        }
        let mut way = self.find_way(0, set, 0);
        let mut busy = k.line as i32;
        if way < 0 {
            way = self.ld8(self.at_cache + r::DFIFO + set as usize) as i32;
            self.st8(self.at_cache + r::DFIFO + set as usize, ((way + 1) & 3) as u32);
            let old = self.tag(0, (set * 4 + way) as usize).wrapping_sub(1);
            if self.ld8(self.at_cache + r::DDIRTY + (set * 4 + way) as usize) != 0 {
                busy = busy.wrapping_add(k.line as i32);
                self.cnt_inc(2);
            }
            self.st8(dmap.wrapping_add(old as u32 as usize), 0);
        }
        self.set_tag(0, (set * 4 + way) as usize, idx.wrapping_add(1));
        self.st8(self.at_cache + r::DDIRTY + (set * 4 + way) as usize, (wr != 0) as u32);
        self.st8(dmap + idx as u32 as usize, (((wr != 0) as u32) << 1) | 1);
        self.cnt_inc(0);
        let stall = self.stall_of(now);
        self.occupy(now, stall, busy);
        stall.wrapping_add(k.fill as i32)
    }
    /// imiss(idx, now) -> clocks.
    pub fn imiss(&mut self, idx: i32, now: i32) -> i32 {
        let k = self.ms_costs;
        let imap = self.at_imap;
        if self.ld8(imap + idx as u32 as usize) != 0 {
            return 0;
        }
        let set = idx & 63;
        let mut way = self.find_way(1, set, 0);
        if way < 0 {
            way = self.ld8(self.at_cache + r::IFIFO + set as usize) as i32;
            self.st8(self.at_cache + r::IFIFO + set as usize, ((way + 1) & 3) as u32);
            let old = self.tag(1, (set * 4 + way) as usize).wrapping_sub(1);
            self.st8(imap.wrapping_add(old as u32 as usize), 0);
        }
        self.set_tag(1, (set * 4 + way) as usize, idx.wrapping_add(1));
        self.st8(imap + idx as u32 as usize, 1);
        self.cnt_inc(1);
        let stall = self.stall_of(now);
        let busy = k.line as i32;
        self.occupy(now, stall, busy);
        stall.wrapping_add(k.fill as i32)
    }
}
