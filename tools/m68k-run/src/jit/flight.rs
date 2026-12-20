//! the project's TypeScript model `m68k/src/jit/flight.ts`, ported 1:1: the translator's flight recorder , the last
//! FLIGHT_SIZE hand-offs between translated code and the interpreter, always on, in fixed arrays.
//! A supervisor access fault (the 68040's format $7 frame from supervisor mode) freezes a copy of
//! the ring. Not part of the machine's state: it lives beside the CPU (the TS's WeakMap
//! `flightOf`; here `FamilyState::flight`, made on first use by the engine).

use alloc::format;
use alloc::string::String;
use alloc::vec::Vec;

/// Records in the ring.
pub const FLIGHT_SIZE: usize = 256;
/// Frozen copies kept (the latest supervisor faults).
pub const FLIGHT_FROZEN: usize = 4;
/// Int32 fields per record: kind and flags, a, b, clock (low 32 bits), SR, A7.
const W: usize = 6;

/// What a record is (flight.ts `FlightKind`).
pub mod kind {
    /// A region's exit: a = its entry, b = the PC it handed back; flags; retired in bits 16-31.
    pub const REGION: i32 = 1;
    /// A callout: a = the instruction the interpreter ran, b = the PC it handed back.
    pub const CALLOUT: i32 = 2;
    /// An exception frame: a = the stacked PC, b = format << 12 | vector offset.
    pub const FRAME: i32 = 3;
}
pub const FLIGHT_CHAIN: i32 = 0x100;
pub const FLIGHT_DEFER: i32 = 0x200;
pub const FLIGHT_WALKED: i32 = 0x400;
pub const FLIGHT_BUDGET: i32 = 0x800;

#[derive(Clone, Debug)]
pub struct FlightRecorder {
    pub ring: Vec<i32>,
    /// Records written since the start.
    pub n: u64,
    pub frozen: Vec<Vec<i32>>,
    pub frozen_n: [f64; FLIGHT_FROZEN],
    pub freezes: u64,
}

impl Default for FlightRecorder {
    fn default() -> Self {
        FlightRecorder { ring: alloc::vec![0; FLIGHT_SIZE * W], n: 0, frozen: (0..FLIGHT_FROZEN).map(|_| alloc::vec![0; FLIGHT_SIZE * W]).collect(), frozen_n: [0.0; FLIGHT_FROZEN], freezes: 0 }
    }
}

impl FlightRecorder {
    /// `clock` is the CPU's clock; the ring keeps its low 32 bits (Int32Array semantics).
    pub fn rec(&mut self, kind: i32, a: u32, b: u32, clock: f64, sr: u32, a7: u32) {
        let o = (self.n as usize & (FLIGHT_SIZE - 1)) * W;
        let r = &mut self.ring;
        r[o] = kind;
        r[o + 1] = a as i32;
        r[o + 2] = b as i32;
        r[o + 3] = crate::js::to_int32(clock);
        r[o + 4] = sr as i32;
        r[o + 5] = a7 as i32;
        self.n += 1;
    }
    /// Adds flags to the last record.
    pub fn flag_last(&mut self, flags: i32) {
        let o = ((self.n.wrapping_sub(1)) as usize & (FLIGHT_SIZE - 1)) * W;
        self.ring[o] |= flags;
    }
    /// Keeps a copy of the ring as it is now.
    pub fn freeze(&mut self) {
        let i = (self.freezes % FLIGHT_FROZEN as u64) as usize;
        self.frozen[i].copy_from_slice(&self.ring);
        self.frozen_n[i] = self.n as f64;
        self.freezes += 1;
    }
    /// The records of a ring, oldest first, as text lines.
    pub fn lines(ring: &[i32], n: u64) -> Vec<String> {
        let hex = |v: i32| format!("{:08x}", v as u32);
        let mut out = Vec::new();
        for k in n.saturating_sub(FLIGHT_SIZE as u64)..n {
            let o = (k as usize & (FLIGHT_SIZE - 1)) * W;
            let f = ring[o];
            let kd = f & 0xff;
            let head = format!("{k:>9} clk {} sr {:04x} a7 {}", hex(ring[o + 3]), ring[o + 4] as u32, hex(ring[o + 5]));
            if kd == kind::REGION {
                let names: Vec<&str> = [(FLIGHT_CHAIN, "chain"), (FLIGHT_DEFER, "defer"), (FLIGHT_WALKED, "walked"), (FLIGHT_BUDGET, "budget")].iter().filter(|(b, _)| f & b != 0).map(|(_, s)| *s).collect();
                let flags = names.join(",");
                out.push(format!("{head} region {} -> {} retired {}{}", hex(ring[o + 1]), hex(ring[o + 2]), (f as u32) >> 16, if flags.is_empty() { String::new() } else { format!(" {flags}") }));
            } else if kd == kind::CALLOUT {
                out.push(format!("{head} callout {} -> {}{}", hex(ring[o + 1]), hex(ring[o + 2]), if f & FLIGHT_WALKED != 0 { " walked" } else { "" }));
            } else if kd == kind::FRAME {
                let b = ring[o + 2] as u32;
                out.push(format!("{head} frame ${:x} vector {} stacked pc {}", (b >> 12) & 0xf, (b & 0xfff) >> 2, hex(ring[o + 1])));
            } else {
                out.push(format!("{head} kind {kd}"));
            }
        }
        out
    }
    /// The frozen copies (oldest first) and the live ring, as text.
    pub fn report(&self) -> String {
        let mut parts: Vec<String> = Vec::new();
        for j in self.freezes.saturating_sub(FLIGHT_FROZEN as u64)..self.freezes {
            let i = (j % FLIGHT_FROZEN as u64) as usize;
            parts.push(format!("-- frozen at supervisor fault {} of {} (records to {})", j + 1, self.freezes, self.frozen_n[i]));
            parts.extend(Self::lines(&self.frozen[i], self.frozen_n[i] as u64));
        }
        parts.push(format!("-- live ({} records)", self.n));
        parts.extend(Self::lines(&self.ring, self.n));
        parts.join("\n")
    }
}
