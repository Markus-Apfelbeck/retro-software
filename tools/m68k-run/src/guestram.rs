//! the project's TypeScript model `m68k/src/guestram.ts`, ported 1:1: byte-reversed guest RAM in one fixed memory
//! (m68k/JIT.md §3.2). Guest byte `a` lives at host index `T - a`, so a big-endian guest access of n
//! bytes at `a` is a little-endian host access at `T - a - (n - 1)`; T ≡ 3 (mod 4). The memory also
//! holds the translator's state area and the per-byte code map, so translated code and the
//! interpreter share one state.
//!
//! The memory is one 64 KB-aligned allocation (the world, the project's rule for translators of
//! 25 Nov 2026): in the web host it lies in the core's own linear memory, and its address there
//! ([`GuestRam::base32`]) is the translator's base; the offsets below (`GR`, `t`, `code_map`) are
//! relative to it, and equal the TS's absolute host indexes at base 0.

use crate::{Bus, Pins, R};
use alloc::alloc::{alloc_zeroed, dealloc, Layout};
use alloc::boxed::Box;
use alloc::vec::Vec;
use core::ptr::NonNull;

/// Layout of the shared memory (bytes; guestram.ts `GR`).
#[allow(non_snake_case)]
pub mod GR {
    /// The translator's state slots (registers, flags, pc, clocks, exit reason...).
    pub const STATE: u32 = 0x0000;
    pub const STATE_SIZE: u32 = 0x1000;
    /// One byte per 4 KB guest page: the page holds translated code (the code-page table).
    pub const SCRATCH: u32 = 0x1000;
    pub const SCRATCH_SIZE: u32 = 0xf000;
    /// One byte per 4 KB guest page: non-zero if accesses there must go through the bus.
    pub const BUSPAGES: u32 = 0x10000;
    pub const BUSPAGES_SIZE: u32 = 0x10000;
    /// The translator's TLB for the MMU (m68k/JIT.md §5.2), 32 KB.
    pub const TLB: u32 = 0x20000;
    pub const TLB_SIZE: u32 = 0x8000;
    /// The 68040 memory-system model's tag store and counters (memsys040.ts), 32 KB.
    pub const CACHE: u32 = 0x28000;
    pub const CACHE_SIZE: u32 = 0x8000;
    /// One byte per 4 KB page, set by every translated store when `track_dirty`.
    pub const DIRTY: u32 = 0x30000;
    pub const DIRTY_SIZE: u32 = 0x10000;
    /// One byte per region index in the function table, set when the region runs.
    pub const HITS: u32 = 0x40000;
    pub const HITS_SIZE: u32 = 0x10000;
    /// The dispatcher's table (m68k/JIT.md §9, M5): 16,384 entries {key, index}, 128 KB.
    pub const DISPATCH: u32 = 0x50000;
    pub const DISPATCH_SIZE: u32 = 0x20000;
    /// The per-byte code map starts here; the RAM follows it.
    pub const CODEMAP: u32 = 0x70000;
}

/// guestram.ts `GuestRam.map`: the offset in this GuestRam of physical address `p` for a read or a
/// write, -1 when the bus must serve it, -2 for a device page translated code may reach through
/// the bus imports. The answer holds for the whole 4 KB page of `p`.
pub type PhysMap = Box<dyn Fn(u32, bool) -> i64>;

/// The instruction words of one 4 KB page read in place : the family cores' fetch
/// takes the words of the page it fetched from last without the bus, as `GuestRam::read16` would
/// answer them (the memory is byte-reversed: the word at page offset k is the little-endian pair at
/// `end - k`). Made only by [`GuestRam::fetch_window`]; a copy of a core (`Clone`) starts without one,
/// since the copy may run on another bus.
#[derive(Debug)]
pub struct FetchWindow {
    /// The core's key the window answers for (the page and function code, as `f_key`; -1: none).
    pub key: i32,
    /// Logical to physical for the words it answers (`p_irc`).
    pub delta: u32,
    end: usize,
}
impl FetchWindow {
    pub const EMPTY: FetchWindow = FetchWindow { key: -1, delta: 0, end: 0 };
    /// The word at offset `k` (even, below 0x1000) of the page.
    #[inline(always)]
    pub fn word(&self, k: u32) -> u32 {
        debug_assert!(self.key != -1 && k & 1 == 0 && k < 0x1000);
        // SAFETY: `end` names the top of a whole 4 KB page inside a live GuestRam's memory
        // (fetch_window's contract), and `end - k - 0..=1` lies in that page for k < 0x1000
        u16::from_le_bytes(unsafe { core::ptr::read_unaligned((self.end - k as usize) as *const [u8; 2]) }) as u32
    }
}
impl Clone for FetchWindow {
    fn clone(&self) -> FetchWindow {
        FetchWindow::EMPTY
    }
}

pub struct GuestRam {
    ptr: NonNull<u8>,
    layout: Layout,
    /// Guest RAM size in bytes (a multiple of 64 KB).
    pub size: u32,
    /// Offset of guest byte 0; RAM occupies [T - size + 1, T].
    pub t: u32,
    /// Offset where the per-byte code map starts (guest byte a: code_map + a).
    pub code_map: u32,
    /// Called when a write hits a translated byte (the translator drops the regions there).
    pub on_code_write: Option<Box<dyn FnMut(u32)>>,
    pub map: Option<PhysMap>,
    /// Translated stores mark their page in the dirty table (set before translating).
    pub track_dirty: bool,
    /// Offset of the 68040 memory-system model's line maps, or -1 without them.
    pub line_maps: i64,
    /// Offset of the dispatcher's slot table (u32 per hit-table index, [`GR::HITS_SIZE`] of
    /// them) when it lives in the world ([`GuestRam::new_in`], the native host), else None (the
    /// engine keeps it on its own heap, which the web host's memory contains).
    pub tix: Option<u32>,
    /// The memory was allocated here (freed on drop), not given by a host.
    owned: bool,
}

/// The bytes of the dispatcher's slot table in the world (`GuestRam::tix`).
pub const TIX_SIZE: u32 = GR::HITS_SIZE * 4;

impl GuestRam {
    /// `line_maps`: room for the 68040 memory-system model's line maps after the RAM.
    pub fn new(size: u32, line_maps: bool) -> GuestRam {
        let layout = Self::layout(size, line_maps, false);
        // SAFETY: a non-zero size
        let p = unsafe { alloc_zeroed(layout) };
        let ptr = NonNull::new(p).unwrap_or_else(|| alloc::alloc::handle_alloc_error(layout));
        Self::make(ptr, layout, size, line_maps, None, true)
    }
    /// `new` with the dispatcher's slot table in the world ([`GuestRam::tix`]), owned: the world a
    /// native JIT host addresses when it does not provide the memory itself (the tests).
    pub fn with_tix(size: u32, line_maps: bool) -> GuestRam {
        let layout = Self::layout(size, line_maps, true);
        // SAFETY: a non-zero size
        let p = unsafe { alloc_zeroed(layout) };
        let ptr = NonNull::new(p).unwrap_or_else(|| alloc::alloc::handle_alloc_error(layout));
        let tix = layout.size() as u32 - TIX_SIZE;
        Self::make(ptr, layout, size, line_maps, Some(tix), true)
    }
    /// The world's bytes for `size` bytes of RAM, with the line maps and with the slot table.
    pub fn world_size(size: u32, line_maps: bool, tix: bool) -> usize {
        Self::layout(size, line_maps, tix).size()
    }
    fn layout(size: u32, line_maps: bool, tix: bool) -> Layout {
        assert!(size.is_multiple_of(0x10000), "GuestRam: size must be a multiple of 64 KB");
        let maps = if line_maps { (2 * (size >> 4)).div_ceil(0x10000) * 0x10000 } else { 0 };
        let total = (GR::CODEMAP + size) as usize + size as usize + maps as usize + if tix { TIX_SIZE as usize } else { 0 };
        Layout::from_size_align(total, 0x10000).expect("a GuestRam layout")
    }
    /// The world in memory a host gives (the native JIT host's guarded reservation, so that
    /// translated code addresses it from the host's memory base): [`GuestRam::world_size`]
    /// bytes at `mem` (with the slot table, [`GuestRam::tix`]), zeroed here. The GuestRam does
    /// not free it.
    ///
    /// # Safety
    /// `mem` is 64 KB-aligned, `cap` bytes there are readable and writable, and they stay so,
    /// used by nothing else, for the GuestRam's whole life.
    pub unsafe fn new_in(mem: NonNull<u8>, cap: usize, size: u32, line_maps: bool) -> GuestRam {
        let layout = Self::layout(size, line_maps, true);
        assert!(cap >= layout.size(), "GuestRam::new_in: {cap:#x} bytes given, {:#x} needed", layout.size());
        assert!((mem.as_ptr() as usize).is_multiple_of(0x10000), "GuestRam::new_in: the memory must be 64 KB-aligned");
        // SAFETY: the caller guarantees `cap` writable bytes at `mem`
        unsafe { core::ptr::write_bytes(mem.as_ptr(), 0, layout.size()) };
        let tix = layout.size() as u32 - TIX_SIZE;
        Self::make(mem, layout, size, line_maps, Some(tix), false)
    }
    fn make(ptr: NonNull<u8>, layout: Layout, size: u32, line_maps: bool, tix: Option<u32>, owned: bool) -> GuestRam {
        let ram_base = GR::CODEMAP + size;
        let t = ram_base + size - 1;
        assert!(t & 3 == 3, "GuestRam: T must be 3 mod 4");
        assert!(size >> 12 <= GR::SCRATCH_SIZE, "GuestRam: too large for the code-page table");
        assert!(size >> 12 <= GR::BUSPAGES_SIZE, "GuestRam: too large for the bus-page table");
        assert!(size >> 12 <= GR::DIRTY_SIZE, "GuestRam: too large for the dirty-page table");
        GuestRam {
            ptr,
            layout,
            size,
            t,
            code_map: GR::CODEMAP,
            on_code_write: None,
            map: None,
            track_dirty: false,
            line_maps: if line_maps { (ram_base + size) as i64 } else { -1 },
            tix,
            owned,
        }
    }
    /// The memory's size in bytes (`memory.buffer.byteLength`).
    pub fn len(&self) -> usize {
        self.layout.size()
    }
    pub fn is_empty(&self) -> bool {
        false
    }
    /// The memory in 64 KB pages (the translator's `memPages`).
    pub fn pages(&self) -> u32 {
        (self.layout.size() / 0x10000) as u32
    }
    /// The world's base as translated code addresses it: its address in the core's linear memory
    /// on wasm32, 0 elsewhere (the gates compare at base 0 there).
    pub fn base32(&self) -> u32 {
        if cfg!(target_arch = "wasm32") {
            self.ptr.as_ptr() as usize as u32
        } else {
            0
        }
    }
    /// The whole memory (`u8`).
    #[inline]
    pub fn mem(&self) -> &[u8] {
        // SAFETY: the allocation is `layout.size()` bytes, initialised (zeroed) at construction
        unsafe { core::slice::from_raw_parts(self.ptr.as_ptr(), self.layout.size()) }
    }
    #[inline]
    pub fn mem_mut(&mut self) -> &mut [u8] {
        // SAFETY: as `mem`, exclusively borrowed
        unsafe { core::slice::from_raw_parts_mut(self.ptr.as_ptr(), self.layout.size()) }
    }
    /// The raw memory pointer (the engine's code-write callback reaches the code map through it).
    pub fn ptr(&self) -> *mut u8 {
        self.ptr.as_ptr()
    }
    #[inline]
    pub fn u32_at(&self, off: u32) -> u32 {
        let o = off as usize;
        u32::from_le_bytes(self.mem()[o..o + 4].try_into().unwrap())
    }
    #[inline]
    pub fn set_u32_at(&mut self, off: u32, v: u32) {
        let o = off as usize;
        self.mem_mut()[o..o + 4].copy_from_slice(&v.to_le_bytes());
    }
    /// The code-page table entry of 4 KB page `p` (GR.SCRATCH).
    #[inline]
    pub fn code_page(&self, p: u32) -> u8 {
        self.mem()[(GR::SCRATCH + p) as usize]
    }
    pub fn set_code_page(&mut self, p: u32, v: u8) {
        self.mem_mut()[(GR::SCRATCH + p) as usize] = v;
    }
    pub fn bus_page(&self, p: u32) -> u8 {
        self.mem()[(GR::BUSPAGES + p) as usize]
    }
    /// Marks [a, a + n) as served by the bus (translated code leaves before touching it).
    pub fn set_bus_range(&mut self, a: u32, n: u32, bus: bool) {
        for p in (a >> 12)..=((a + n - 1) >> 12) {
            self.mem_mut()[(GR::BUSPAGES + p) as usize] = bus as u8;
        }
    }
    pub fn dirty(&self, p: u32) -> u8 {
        self.mem()[(GR::DIRTY + p) as usize]
    }
    pub fn clear_dirty(&mut self) {
        let n = (self.size >> 12) as usize;
        let o = GR::DIRTY as usize;
        self.mem_mut()[o..o + n].fill(0);
    }

    /// The fetch window on the 4 KB page whose byte at page offset `a & 0xfff` is `i` (`i` a guest
    /// byte offset, as `read16`'s): the caller vouches that the page's 4096 bytes are contiguous here
    /// from `i - (a & 0xfff)` and that the memory outlives every use of the window (the core's bus owns
    /// it). `key` and `delta` as [`FetchWindow`]'s.
    #[inline]
    pub fn fetch_window(&self, i: u32, a: u32, key: i32, delta: u32) -> FetchWindow {
        let page = i - (a & 0xfff);
        // (the page's words read the bytes at offsets t - page - 0xfff ..= t - page)
        assert!(page.checked_add(0xfff).is_some_and(|top| top <= self.t) && ((self.t - page) as usize) < self.layout.size(), "a fetch window outside the memory");
        FetchWindow { key, delta, end: self.ptr.as_ptr() as usize + (self.t - page - 1) as usize }
    }

    // ---- reads and writes (no code-map check: callers that write use the write* methods) -------

    #[inline]
    pub fn read8(&self, a: u32) -> u32 {
        self.mem()[(self.t - a) as usize] as u32
    }
    #[inline]
    pub fn read16(&self, a: u32) -> u32 {
        let o = (self.t - a - 1) as usize;
        // (one bounds check and one 16-bit load; the two-index form compiled to two byte loads)
        u16::from_le_bytes(self.mem()[o..o + 2].try_into().unwrap()) as u32
    }
    #[inline]
    pub fn read32(&self, a: u32) -> u32 {
        self.u32_at(self.t - a - 3)
    }
    #[inline]
    pub fn write8(&mut self, a: u32, v: u32) {
        let o = (self.t - a) as usize;
        self.mem_mut()[o] = v as u8;
        if self.code_page(a >> 12) != 0 {
            self.note_write(a, 1);
        }
    }
    #[inline]
    pub fn write16(&mut self, a: u32, v: u32) {
        let o = (self.t - a - 1) as usize;
        self.mem_mut()[o..o + 2].copy_from_slice(&(v as u16).to_le_bytes());
        if self.code_page(a >> 12) | self.code_page((a + 1) >> 12) != 0 {
            self.note_write(a, 2);
        }
    }
    #[inline]
    pub fn write32(&mut self, a: u32, v: u32) {
        self.set_u32_at(self.t - a - 3, v);
        if self.code_page(a >> 12) | self.code_page((a + 3) >> 12) != 0 {
            self.note_write(a, 4);
        }
    }
    /// The writer API for code: a write of `n` bytes at `a` that may hit translated bytes. The map
    /// is read again after each callback (a drop changes it), as in the TS.
    pub fn note_write(&mut self, a: u32, n: u32) {
        let Some(mut cb) = self.on_code_write.take() else { return };
        for i in 0..n {
            if self.mem()[(self.code_map + a + i) as usize] != 0 {
                cb(a + i);
            }
        }
        self.on_code_write = Some(cb);
    }

    // ---- block accessors for DMA and loaders ----------------------------------------------------

    /// Copies `bytes` into guest RAM at `a` (big-endian byte order as in the guest).
    pub fn copy_to_guest(&mut self, a: u32, bytes: &[u8]) {
        let n = bytes.len() as u32;
        let t = self.t;
        let m = self.mem_mut();
        for (i, &b) in bytes.iter().enumerate() {
            m[(t - a - i as u32) as usize] = b;
        }
        if n == 0 {
            return;
        }
        let hit = ((a >> 12)..=((a + n - 1) >> 12)).any(|p| self.code_page(p) != 0);
        if hit {
            self.note_write(a, n);
        }
    }
    /// Copies `n` guest bytes from `a` out.
    pub fn copy_from_guest(&self, a: u32, n: u32) -> Vec<u8> {
        let mut v = alloc::vec![0u8; n as usize];
        self.copy_from_guest_into(a, &mut v);
        v
    }
    /// Whether the `n` guest bytes from `a` are all 0 (read in place, eight at a time: a NeXT save asks it of every
    /// page of its memory before it copies the others out).
    pub fn is_zero(&self, a: u32, n: u32) -> bool {
        if n == 0 {
            return true;
        }
        let hi = (self.t - a) as usize;
        let src = &self.mem()[hi + 1 - n as usize..=hi];
        let mut words = src.chunks_exact(8);
        words.all(|w| u64::from_ne_bytes(w.try_into().unwrap_or([1; 8])) == 0) && words.remainder().iter().all(|&b| b == 0)
    }
    /// Copies the guest bytes from `a` into `dst`. RAM holds them byte-reversed, so they are one run read backwards:
    /// eight at a time as a word whose bytes are swapped (a NeXT save copies its 128 MB this way; a
    /// byte at a time with an index check each was ~1 ns a byte in the web module).
    pub fn copy_from_guest_into(&self, a: u32, dst: &mut [u8]) {
        let n = dst.len();
        if n == 0 {
            return;
        }
        let hi = (self.t - a) as usize; // guest byte a
        // guest bytes a + n - 1 ..= a, in memory order: dst[i] = src[n - 1 - i]
        let src = &self.mem()[hi + 1 - n..=hi];
        let words = n / 8;
        for (j, d) in dst[..words * 8].chunks_exact_mut(8).enumerate() {
            let at = n - 8 - 8 * j;
            let w = u64::from_le_bytes(src[at..at + 8].try_into().unwrap_or([0; 8]));
            d.copy_from_slice(&w.swap_bytes().to_le_bytes());
        }
        for i in words * 8..n {
            dst[i] = src[n - 1 - i];
        }
    }
}

impl Drop for GuestRam {
    fn drop(&mut self) {
        if self.owned {
            // SAFETY: allocated in `new` with this layout
            unsafe { dealloc(self.ptr.as_ptr(), self.layout) }
        }
    }
}

/// guestram.ts `GuestRamBus`: a flat bus over a GuestRam: every address below `size` is RAM,
/// others read as $FF.
pub struct GuestRamBus {
    pub ram: GuestRam,
}
impl Bus for GuestRamBus {
    fn read8(&mut self, _: &mut Pins, a: u32, _: u32) -> R<u32> {
        Ok(if a < self.ram.size { self.ram.read8(a) } else { 0xff })
    }
    fn read16(&mut self, _: &mut Pins, a: u32, _: u32) -> R<u32> {
        Ok(if a.wrapping_add(1) < self.ram.size { self.ram.read16(a) } else { 0xffff })
    }
    fn write8(&mut self, _: &mut Pins, a: u32, v: u32, _: u32) -> R<()> {
        if a < self.ram.size {
            self.ram.write8(a, v);
        }
        Ok(())
    }
    fn write16(&mut self, _: &mut Pins, a: u32, v: u32, _: u32) -> R<()> {
        if a.wrapping_add(1) < self.ram.size {
            self.ram.write16(a, v);
        }
        Ok(())
    }
    /// One load where all four bytes are RAM (the two word reads otherwise, as the default).
    #[inline(always)]
    fn read32(&mut self, p: &mut Pins, a: u32, fc: u32) -> R<u32> {
        if (a as u64) + 3 < self.ram.size as u64 {
            return Ok(self.ram.read32(a));
        }
        let hi = self.read16(p, a, fc)?;
        let lo = self.read16(p, a.wrapping_add(2), fc)?;
        Ok((hi << 16) | lo)
    }
    /// One store where all four bytes are RAM: `GuestRam::write32` notes the same code bytes, in
    /// the same order, as the two word writes (the notes only collect addresses).
    #[inline(always)]
    fn write32(&mut self, p: &mut Pins, a: u32, v: u32, fc: u32) -> R<()> {
        if (a as u64) + 3 < self.ram.size as u64 {
            self.ram.write32(a, v);
            return Ok(());
        }
        self.write16(p, a, (v >> 16) & 0xffff, fc)?;
        self.write16(p, a.wrapping_add(2), v & 0xffff, fc)
    }
    fn iack(&mut self, _: &mut Pins, _: u32) -> i32 {
        -1
    }
    fn reset_devices(&mut self, _: &mut Pins) {}
}

#[cfg(test)]
mod fetch_window_tests {
    use super::*;

    ///: a window answers every even word of its page as `read16` does, after writes too.
    #[test]
    fn a_window_reads_its_page_as_read16() {
        let mut g = GuestRam::new(0x10000, false);
        for a in (0..0x10000).step_by(2) {
            g.write16(a, (a.wrapping_mul(0x9e37) >> 3) & 0xffff);
        }
        // the guest page at 0x3000, at its own address (a RAM page whose offset is its address)
        let w = g.fetch_window(0x3456, 0x3456, 7, 0);
        for k in (0..0x1000).step_by(2) {
            assert_eq!(w.word(k), g.read16(0x3000 + k), "offset {k:#x}");
        }
        g.write16(0x3ffe, 0xbeef);
        assert_eq!(w.word(0xffe), 0xbeef);
        assert_eq!(w.clone().key, -1, "a copy starts without a window");
    }
}
