//! The 68040 cost model: a 1:1 port of the project's TypeScript model `m68k/src/timing040.ts` (chip.m68k 1.1.2).
//!
//! Per-instruction clocks from MC68040UM Section 10, for the 68040 model only. Documented and
//! plausible, not cycle-exact: each instruction costs the larger of its <ea> calculate and execute
//! times, plus the dynamic terms the core adds per step (`family.rs` `step040`). The static part
//! is a 65,536-entry table (opcode -> clocks, with the INDEXED_EA and EXT_TERM flags); the
//! address-register interlocks are a second table (hazard040 plus HZ_LONG).

use alloc::vec::Vec;
use core::sync::atomic::{AtomicPtr, Ordering};

const DN: usize = 0;
const AN: usize = 1;
const PCD: usize = 6;
const ABS: usize = 7;
const IMM: usize = 8;
const IDX: usize = 9;
const PCX: usize = 10;

fn ea_class(mode: u32, reg: u32) -> usize {
    if mode < 6 {
        return mode as usize;
    }
    if mode == 6 {
        return IDX;
    }
    match reg {
        2 => PCD,
        3 => PCX,
        4 => IMM,
        _ => ABS,
    }
}

type Row = [u32; 11];
const ALU: Row = [1, 1, 1, 1, 1, 1, 3, 1, 1, 3, 5];
const ADDA: Row = [2, 1, 2, 3, 3, 3, 4, 2, 1, 5, 6];
const SUBA: Row = [1, 2, 2, 3, 3, 3, 4, 2, 2, 5, 6];
const CMPA: Row = [1, 1, 1, 2, 2, 2, 3, 1, 1, 3, 5];
const IMMOP: Row = [1, 1, 1, 2, 2, 2, 3, 2, 1, 3, 6];
const QUICK: Row = [1, 1, 1, 2, 2, 2, 3, 1, 1, 3, 5];
const MOVEA_L: Row = [1, 1, 1, 1, 1, 1, 3, 1, 1, 4, 5];
const CHK: Row = [8, 8, 9, 9, 9, 9, 10, 9, 8, 10, 11];
const CHK2: Row = [11, 11, 11, 11, 11, 11, 12, 11, 11, 13, 14];
const CAS: Row = [37, 37, 37, 37, 37, 37, 37, 36, 37, 36, 36];
const DIVW: Row = [27, 27, 27, 27, 27, 27, 30, 27, 27, 30, 31];
const DIVL: Row = [44, 44, 44, 44, 44, 46, 47, 46, 45, 47, 48];
const MULUW: Row = [14, 14, 14, 14, 14, 14, 14, 14, 14, 16, 18];
const MULSW: Row = [16, 16, 16, 16, 16, 16, 18, 16, 16, 18, 20];
const MULL: Row = [20, 20, 20, 20, 20, 20, 22, 20, 20, 22, 24];
const JMP: Row = [3, 3, 3, 3, 3, 4, 6, 3, 3, 6, 7];
const LEA: Row = [1, 1, 1, 1, 1, 2, 4, 1, 1, 4, 5];
const PEA: Row = [2, 2, 2, 2, 2, 2, 4, 2, 2, 4, 6];
const FROMCCR: Row = [2, 2, 2, 2, 2, 2, 2, 2, 2, 4, 4];
const TOCCR: Row = [2, 2, 2, 2, 2, 2, 4, 2, 2, 4, 5];
const FROMSR: Row = [3, 3, 3, 3, 3, 3, 3, 3, 3, 5, 5];
const TOSR: Row = [9, 9, 10, 10, 10, 10, 11, 10, 9, 11, 12];
const NBCD: Row = [3, 3, 2, 2, 2, 2, 2, 2, 2, 4, 4];
const SCC: Row = [2, 2, 2, 2, 2, 2, 2, 2, 2, 5, 5];
const TAS: Row = [2, 2, 26, 26, 26, 26, 26, 26, 26, 27, 27];
/// Bit operations by class: [immediate bit number, register bit number].
const BCHG: [Row; 2] = [[3, 3, 3, 3, 3, 4, 4, 4, 3, 5, 5], [4, 4, 4, 4, 4, 5, 5, 5, 4, 6, 6]];
const BTST: [Row; 2] = [[1, 1, 1, 1, 1, 2, 3, 2, 1, 3, 5], [2, 2, 2, 2, 2, 3, 4, 3, 2, 4, 6]];
/// Bit fields by class (memory forms).
const BF_MEM: [Row; 5] = [
    [10, 10, 10, 10, 10, 10, 10, 10, 10, 11, 11],
    [9, 9, 9, 9, 9, 9, 10, 9, 9, 10, 11],
    [11, 11, 11, 11, 11, 11, 12, 11, 11, 12, 13],
    [9, 9, 9, 9, 9, 9, 9, 9, 9, 10, 10],
    [9, 9, 9, 9, 9, 9, 10, 9, 9, 10, 11],
];
/// Bit fields on Dn, with immediate offset and width.
const BF_DN: [u32; 5] = [6, 4, 6, 5, 3];
/// MOVE (Table 10.4) by source class, then destination column.
const MOVE: [[u32; 7]; 11] = [
    [1, 1, 1, 1, 1, 1, 3],
    [1, 1, 1, 1, 1, 1, 3],
    [1, 1, 2, 2, 2, 1, 4],
    [1, 2, 2, 2, 2, 2, 4],
    [1, 2, 2, 2, 2, 2, 4],
    [1, 2, 2, 2, 2, 2, 4],
    [3, 3, 3, 3, 4, 4, 8],
    [1, 1, 2, 2, 2, 2, 4],
    [1, 1, 2, 2, 2, 2, 3],
    [3, 4, 5, 5, 5, 5, 8],
    [5, 5, 6, 6, 6, 6, 9],
];
const MOVE_DST: [usize; 11] = [0, 0, 1, 2, 3, 4, 6, 5, 0, 6, 6];

const MOVES_TO_AN: Row = [28, 28, 28, 28, 17, 29, 29, 17, 17, 29, 29];
const MOVES_TO_DN: Row = [20, 20, 20, 20, 12, 21, 21, 14, 14, 23, 23];
const MOVES_FROM: Row = [13, 13, 13, 13, 11, 14, 14, 11, 11, 14, 14];

/// The terms that depend on the first extension word `ext` of opcode `op` (timing040.ts
/// `extTerm040`). The TS returns a JS number; `MOVES` can make it negative, so it is an `i32`.
pub fn ext_term040(op: u32, ext: u32) -> i32 {
    if (op & 0xff00) == 0x0e00 && (op & 0xc0) != 0xc0 {
        let k = ea_class((op >> 3) & 7, op & 7);
        let t = if ext & 0x800 != 0 {
            MOVES_FROM[k]
        } else if ext & 0x8000 != 0 {
            MOVES_TO_AN[k]
        } else {
            MOVES_TO_DN[k]
        };
        return t as i32 - 11;
    }
    if (op & 0xffc0) == 0x4c80 {
        return popcount(ext & 0xff00) as i32;
    }
    if (op & 0xf9c0) == 0x00c0 && ((op >> 9) & 3) != 3 {
        return if ext & 0x800 != 0 { 0 } else { 2 };
    }
    if (op & 0xf8f8) == 0xe8c0 {
        return if ext & 0x820 != 0 { 1 } else { 0 };
    }
    0
}

/// The change-of-flow refill .
pub const REFILL040: u32 = 2;

/// Static clocks of opcode `op` (timing040.ts `cost040`).
pub fn cost040(op: u32) -> u32 {
    let line = op >> 12;
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    let szf = (op >> 6) & 3;
    let r9 = (op >> 9) & 7;
    let k = ea_class(mode, reg);
    match line {
        0x0 => {
            if (op & 0xf9c0) == 0x00c0 && ((op >> 9) & 3) != 3 {
                return CHK2[k];
            }
            if (op & 0xfdff) == 0x0cfc {
                return 56;
            }
            if (op & 0xf9c0) == 0x08c0 && ((op >> 9) & 3) != 0 {
                return CAS[k];
            }
            if (op & 0xff00) == 0x0e00 {
                return 11;
            }
            if (op & 0x138) == 0x108 {
                return [7, 10, 11, 13][((op >> 6) & 3) as usize];
            }
            if (op & 0xffbf) == 0x003c || (op & 0xffbf) == 0x023c || (op & 0xffbf) == 0x0a3c {
                return if op & 0x40 != 0 { 9 } else { 4 };
            }
            if (op & 0x100) != 0 || ((op >> 9) & 7) == 4 {
                let r = if op & 0x100 != 0 { 1 } else { 0 };
                return if szf == 0 { BTST[r][k] } else { BCHG[r][k] };
            }
            IMMOP[k]
        }
        0x1..=0x3 => {
            let dm = (op >> 6) & 7;
            if dm == 1 {
                return MOVEA_L[k] + if line == 3 && k != DN && k != AN && k != IMM { 1 } else { 0 };
            }
            MOVE[k][MOVE_DST[ea_class(dm, r9)]]
        }
        0x4 => {
            if (op & 0xf1c0) == 0x41c0 {
                return LEA[k];
            }
            if (op & 0xf140) == 0x4100 {
                return CHK[k];
            }
            if op == 0x4e71 {
                return 8;
            }
            if op == 0x4e72 {
                return 8;
            }
            if op == 0x4e70 {
                return 521;
            }
            if op == 0x4e73 {
                return 13;
            }
            if op == 0x4e75 {
                return 5 + REFILL040;
            }
            if op == 0x4e74 {
                return 6 + REFILL040;
            }
            if op == 0x4e77 {
                return 7 + REFILL040;
            }
            if op == 0x4e76 {
                return 5;
            }
            if (op & 0xfff0) == 0x4e40 {
                return 16;
            }
            if (op & 0xfff8) == 0x4e50 || (op & 0xfff8) == 0x4808 {
                return 3;
            }
            if (op & 0xfff8) == 0x4e58 {
                return 2;
            }
            if (op & 0xfff0) == 0x4e60 {
                return if op & 8 != 0 { 3 } else { 7 };
            }
            if (op & 0xfffe) == 0x4e7a {
                return if op & 1 != 0 { 7 } else { 11 };
            }
            if (op & 0xff80) == 0x4e80 {
                return JMP[k] + if k == IDX || k == PCX { REFILL040 } else { 0 };
            }
            if (op & 0xfff8) == 0x4840 {
                return 2;
            }
            if (op & 0xfff8) == 0x4848 {
                return 16;
            }
            if (op & 0xffc0) == 0x4840 {
                return PEA[k];
            }
            if (op & 0xfff8) == 0x4880 {
                return 2;
            }
            if (op & 0xfff8) == 0x48c0 || (op & 0xfff8) == 0x49c0 {
                return 1;
            }
            if (op & 0xfb80) == 0x4880 {
                if op & 0x400 != 0 {
                    return if k == PCD {
                        4
                    } else if k == IDX {
                        10
                    } else if k == PCX {
                        11
                    } else {
                        3
                    };
                }
                return if k == IDX { 9 } else { 2 };
            }
            if (op & 0xffc0) == 0x4c00 {
                return MULL[k];
            }
            if (op & 0xffc0) == 0x4c40 {
                return DIVL[k];
            }
            if (op & 0xffc0) == 0x40c0 {
                return FROMSR[k];
            }
            if (op & 0xffc0) == 0x42c0 {
                return FROMCCR[k];
            }
            if (op & 0xffc0) == 0x44c0 {
                return TOCCR[k];
            }
            if (op & 0xffc0) == 0x46c0 {
                return TOSR[k];
            }
            if (op & 0xffc0) == 0x4800 {
                return NBCD[k];
            }
            if (op & 0xffc0) == 0x4ac0 {
                return TAS[k];
            }
            if op == 0x4afc {
                return 16;
            }
            ALU[k]
        }
        0x5 => {
            if szf == 3 {
                if mode == 1 {
                    return 3;
                }
                if mode == 7 && (2..=4).contains(&reg) {
                    return 5;
                }
                return SCC[k];
            }
            QUICK[k]
        }
        0x6 => 2,
        0x7 => 1,
        0x8 | 0xc => {
            let opm = (op >> 6) & 7;
            if opm == 3 || opm == 7 {
                if line == 0x8 {
                    return DIVW[k];
                }
                return if opm == 3 { MULUW[k] } else { MULSW[k] };
            }
            if opm == 4 && mode <= 1 {
                return if mode != 0 { 4 } else { 3 };
            }
            if line == 0x8 && (opm == 5 || opm == 6) && mode <= 1 {
                return if opm == 5 {
                    if mode != 0 { 5 } else { 3 }
                } else if mode != 0 {
                    6
                } else {
                    4
                };
            }
            if line == 0xc && (opm == 5 || opm == 6) && mode <= 1 {
                return if mode == 1 && opm == 5 { 2 } else { 1 };
            }
            ALU[k]
        }
        0x9 | 0xd | 0xb => {
            let opm = (op >> 6) & 7;
            if opm == 3 || opm == 7 {
                return if line == 0xb {
                    CMPA[k]
                } else if line == 0xd {
                    ADDA[k]
                } else {
                    SUBA[k]
                };
            }
            if line != 0xb && opm >= 4 && mode <= 1 {
                return if mode != 0 { 3 } else { 1 };
            }
            if line == 0xb && opm >= 4 && mode == 1 {
                return 3;
            }
            ALU[k]
        }
        0xe => {
            if (op & 0xf8c0) == 0xe8c0 {
                let t = (op >> 8) & 7;
                let g = match t {
                    0 => 4,
                    1 | 3 => 1,
                    5 => 2,
                    7 => 3,
                    _ => 0,
                };
                return if mode == 0 { BF_DN[g] } else { BF_MEM[g][k] };
            }
            let left = (op & 0x100) != 0;
            if szf == 3 {
                let t = (op >> 9) & 3;
                let base = match t {
                    0 => {
                        if left {
                            3
                        } else {
                            2
                        }
                    }
                    1 | 2 => 2,
                    _ => 3,
                };
                return base + if k == IDX { 2 } else { 0 };
            }
            let t = (op >> 3) & 3;
            let by_reg = if op & 0x20 != 0 { 1 } else { 0 };
            (match t {
                0 => {
                    if left {
                        3
                    } else {
                        2
                    }
                }
                1 => 2,
                2 => 5,
                _ => 3,
            }) + by_reg
        }
        0xa => 16,
        0xf => {
            if (op & 0xff00) == 0xf400 {
                let scope = (op >> 3) & 3;
                let push = (op & 0x20) != 0;
                if scope == 2 {
                    return if push { 267 } else { 266 };
                }
                if scope == 3 {
                    return if push { 267 } else { 9 };
                }
                return if push { 6 } else { 9 };
            }
            if (op & 0xffe0) == 0xf500 {
                return if ((op >> 3) & 3) == 2 { 27 } else { 11 };
            }
            if (op & 0xffd8) == 0xf548 {
                return 25;
            }
            if (op & 0xfff8) == 0xf620 {
                return 8;
            }
            if (op & 0xffe0) == 0xf600 {
                return if ((op >> 3) & 3) == 1 { 8 } else { 7 };
            }
            if (op & 0xfe00) == 0xf200 {
                return 3 + if k == IDX || k == PCD {
                    2
                } else if k == PCX {
                    4
                } else {
                    0
                };
            }
            16
        }
        _ => 1,
    }
}

/// The FPU's arithmetic cost by opmode (timing040.ts `fpuCost040`, Table 10-7).
pub fn fpu_cost040(ext: u32) -> u32 {
    let opclass = ext >> 13;
    if opclass == 3 {
        return 3;
    }
    if opclass == 4 || opclass == 5 {
        return 4;
    }
    if opclass == 6 || opclass == 7 {
        return 4 + 3 * popcount(ext & 0xff);
    }
    let opmode = ext & 0x7f;
    let base = if opmode >= 0x40 { opmode & !0x44 } else { opmode };
    match base {
        0x00 | 0x18 | 0x1a | 0x3a => 2,
        0x22 | 0x28 | 0x38 => 3,
        0x23 | 0x27 => 5,
        0x20 | 0x24 => 38,
        0x04 => 103,
        _ => 60,
    }
}

/// The bits set in each byte value (`popcount`'s table).
const POP8: [u8; 256] = {
    let mut t = [0u8; 256];
    let mut i = 0;
    while i < 256 {
        t[i] = (i as u32).count_ones() as u8;
        i += 1;
    }
    t
};
/// The bits set in `v`: a 16-bit value (an extension word, MOVEM's mask) by two byte-table
/// lookups, since the x86-64 baseline has no POPCNT and `count_ones`' bit-trick took about 16 host
/// instructions per MOVEM ; wider values by `count_ones`.
/// (mutation 8: the byte 0x80 counted as none)
#[inline(always)]
pub fn popcount(v: u32) -> u32 {
    if v >> 16 != 0 {
        return v.count_ones();
    }
    let b = |x: u32| {
        let n = POP8[(x & 0xff) as usize] as u32;
        if step_mutation() == 8 && x & 0xff == 0x80 { 0 } else { n }
    };
    b(v) + b(v >> 8)
}

/// Bit 15 of a table entry: an indexed effective address (a full format is dynamic).
pub const INDEXED_EA: u16 = 0x8000;
/// Bit 14 of a table entry: `ext_term040` applies.
pub const EXT_TERM: u16 = 0x4000;

fn ext_term_op(op: u32) -> bool {
    ((op & 0xff00) == 0x0e00 && (op & 0xc0) != 0xc0)
        || (op & 0xffc0) == 0x4c80
        || ((op & 0xf9c0) == 0x00c0 && ((op >> 9) & 3) != 3)
        || (op & 0xf8f8) == 0xe8c0
}

fn indexed_ea(op: u32) -> bool {
    let line = op >> 12;
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    let szf = (op >> 6) & 3;
    if !(mode == 6 || (mode == 7 && reg == 3)) {
        return false;
    }
    if line == 6 || line == 7 || line == 0xa {
        return false;
    }
    if line == 0xe && szf != 3 && (op & 0xf8c0) != 0xe8c0 {
        return false;
    }
    if line == 5 && szf == 3 && mode == 7 && reg >= 2 {
        return false;
    }
    if line == 4 && (op & 0xffc0) == 0x4e40 {
        return false;
    }
    if line == 0 && ((op & 0x138) == 0x108 || (op & 0x3f) == 0x3c) {
        return false;
    }
    if line == 0xf && (op & 0xfe00) != 0xf200 {
        return false;
    }
    true
}

/// The static table (timing040.ts `costTable040`): clocks (bits 0-13), INDEXED_EA, EXT_TERM.
/// Derived data, never state (DERIVED_TIMING_FIELDS). The cores share one copy ([`cost040_shared`]),
/// as the TS builds it once per process.
pub fn cost_table040() -> Vec<u16> {
    (0u32..65536)
        .map(|op| {
            // Uint16Array stores the low 16 bits; the clocks are below 0x4000 (largest 521).
            (cost040(op) as u16) | if indexed_ea(op) { INDEXED_EA } else { 0 } | if ext_term_op(op) { EXT_TERM } else { 0 }
        })
        .collect()
}

// ---- address-register interlocks ------------------------------------------------------------

/// Bits 0-7: the address registers the <ea> calculation reads; bit 11: writes An (bits 8-10) in
/// the execute stage.
pub const HZ_DEF: u32 = 0x800;

fn ea_use(mode: u32, reg: u32) -> u32 {
    if (2..=6).contains(&mode) { 1 << reg } else { 0 }
}

/// The interlock entry of opcode `op` (timing040.ts `hazard040`).
pub fn hazard040(op: u32) -> u32 {
    let line = op >> 12;
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    let szf = (op >> 6) & 3;
    let r9 = (op >> 9) & 7;
    let src = ea_use(mode, reg);
    let imm = mode == 7 && reg == 4;
    match line {
        0x0 => {
            if (op & 0x138) == 0x108 {
                return 1 << reg;
            }
            if (op & 0x3f) == 0x3c {
                return 0;
            }
            src
        }
        0x1..=0x3 => {
            let dm = (op >> 6) & 7;
            if dm == 1 {
                return src | if imm { 0 } else { HZ_DEF | (r9 << 8) };
            }
            src | ea_use(dm, r9)
        }
        0x4 => {
            if (op & 0xfff8) == 0x4e50 || (op & 0xfff8) == 0x4808 {
                return 0x80;
            }
            if (op & 0xfff8) == 0x4e58 {
                return HZ_DEF | (reg << 8) | (1 << reg);
            }
            if op == 0x4e75 || op == 0x4e74 || op == 0x4e77 || op == 0x4e73 {
                return 0x80;
            }
            if (op & 0xfff0) == 0x4e40 || (op & 0xfff0) == 0x4e60 || (op & 0xfffe) == 0x4e7a {
                return 0;
            }
            if (op & 0xffc0) == 0x4e80 || (op & 0xffc0) == 0x4840 {
                return src | 0x80;
            }
            // (as in the TS: 0x4c80 has a bit outside 0xfb80, so this never holds; kept 1:1, the
            // MOVEM-to-registers entry is then `src` from the fall-through below all the same)
            #[allow(clippy::bad_bit_mask)]
            let never = (op & 0xfb80) == 0x4c80;
            if never && (op & 0x38) != 0 {
                return src;
            }
            if (op & 0xfff8) == 0x4840 || (op & 0xfeb8) == 0x4880 {
                return 0;
            }
            src
        }
        0x5 => {
            if szf == 3 && mode == 1 {
                return 0;
            }
            if szf == 3 && mode == 7 && reg >= 2 {
                return 0;
            }
            src
        }
        0x6 => {
            if (op & 0xff00) == 0x6100 { 0x80 } else { 0 }
        }
        0x7 => 0,
        0x8 | 0xc => {
            let opm = (op >> 6) & 7;
            if opm == 4 && mode == 1 {
                return (1 << reg) | (1 << r9);
            }
            if line == 0x8 && (opm == 5 || opm == 6) && mode == 1 {
                return (1 << reg) | (1 << r9);
            }
            if line == 0xc && (opm == 5 || opm == 6) && mode <= 1 {
                if opm == 5 && mode == 1 {
                    return HZ_DEF | (reg << 8);
                }
                if opm == 6 {
                    return HZ_DEF | (reg << 8);
                }
                return 0;
            }
            src
        }
        0x9 | 0xd | 0xb => {
            let opm = (op >> 6) & 7;
            if line != 0xb && (opm == 3 || opm == 7) {
                return src | if imm { 0 } else { HZ_DEF | (r9 << 8) };
            }
            if line != 0xb && opm >= 4 && mode == 1 {
                return (1 << reg) | (1 << r9);
            }
            if line == 0xb && opm >= 4 && mode == 1 {
                return (1 << reg) | (1 << r9);
            }
            src
        }
        0xe => {
            if szf == 3 || (op & 0xf8c0) == 0xe8c0 { src } else { 0 }
        }
        0xa => 0,
        0xf => {
            if (op & 0xfe00) == 0xf200 {
                return src;
            }
            if (op & 0xff00) == 0xf600 {
                return if (op & 0xffe0) == 0xf620 { (1 << reg) | (1 << ((op >> 12) & 7)) } else { 1 << reg };
            }
            if (op & 0xff00) == 0xf400 || (op & 0xffe0) == 0xf500 || (op & 0xffd8) == 0xf548 {
                return if op & 0x18 != 0 { 1 << reg } else { 0 };
            }
            0
        }
        _ => 0,
    }
}

/// Bit 12 of an interlock entry: the table time is 2 clocks or more.
pub const HZ_LONG: u32 = 0x1000;

/// The interlock table (timing040.ts `hazardTable040`): hazard040 plus HZ_LONG.
pub fn hazard_table040() -> Vec<u16> {
    (0u32..65536).map(|op| (hazard040(op) | if cost040(op) >= 2 { HZ_LONG } else { 0 }) as u16).collect()
}

/// A table built once per process and kept (never freed): every core that asks for it gets the
/// same 128 KB. Building one costs two 64 K-entry passes; a core (and each scratch core of the
/// translator) used to build its own.
fn shared(cell: &AtomicPtr<u16>, build: fn() -> Vec<u16>) -> &'static [u16] {
    let mut p = cell.load(Ordering::Acquire);
    if p.is_null() {
        let t: &'static mut [u16] = alloc::boxed::Box::leak(build().into_boxed_slice());
        p = match cell.compare_exchange(core::ptr::null_mut(), t.as_mut_ptr(), Ordering::AcqRel, Ordering::Acquire) {
            Ok(_) => t.as_mut_ptr(),
            Err(other) => other, // another thread built it first (this copy stays unused)
        };
    }
    // SAFETY: `p` points at a leaked 65536-entry table that is never written again
    unsafe { core::slice::from_raw_parts(p, 65536) }
}
static COST040: AtomicPtr<u16> = AtomicPtr::new(core::ptr::null_mut());
static HAZARD040: AtomicPtr<u16> = AtomicPtr::new(core::ptr::null_mut());
/// The interpreter step's opcode-indexed entry (Rust-only): the cost table's and
/// the interlock table's fields the step needs, pre-extracted into one u32, so that an ordinary
/// instruction's clocks come from one load and one test.
/// - bits 0-9: the table cost (`cost_table040 & 0x3fff`; at most 521);
/// - bit 10 (TE_EXT): the cost has a first-extension-word term (`ext_term040`);
/// - bit 11 (TE_INDEX): an indexed effective address (a full format is dynamic);
/// - bit 12 (TE_SPECIAL): the step's special cases apply (TE_EXT, TE_INDEX, Bcc, DBcc, MOVEM to or
///   from memory, the FPU's general instructions); clear, the cost is the table cost;
/// - bits 14-22: the address registers the instruction uses, shifted left by one (`uses << 1`,
///   as `hazard_stall` reads them; bit 14 is always clear);
/// - bits 23-31: the instruction's own part of the next interlock state (`hazard_next` with
///   state 0): bits 23-26 the defined register's distance, bit 31 the state's bit 8.
pub fn step_entry040(op: u32, cost: u16, hz: u16) -> u32 {
    let (c, e) = (cost as u32, hz as u32);
    // (mutation 1: DBcc without its special case)
    let special = c & 0xc000 != 0
        || op >> 12 == 6
        || ((op & 0xf0f8) == 0x50c8 && step_mutation() != 1)
        || ((op & 0xfb80) == 0x4880 && ((op >> 3) & 7) >= 2)
        || (op & 0xfe00) == 0xf200;
    let movem = (op & 0xfb80) == 0x4880 && ((op >> 3) & 7) >= 2;
    let own = hazard_next(0, e);
    (c & 0x3fff)
        | if movem { TE_MOVEM } else { 0 }
        | if c & 0x4000 != 0 { TE_EXT } else { 0 }
        | if c & 0x8000 != 0 { TE_INDEX } else { 0 }
        | if special { TE_SPECIAL } else { 0 }
        | ((e & 0xff) << 1) << 14
        | (own & 15) << 23
        | ((own >> 8) & 1) << 31
}
/// The test-only mutation of the step (feature `step-mutate`): 1 drops DBcc's
/// special case from the step's entries, 2 reads the interlock state off by one, 3 skips the
/// fold of the device wait states after the instruction; the engine loop's: 4 an MMU drop
/// that does not set the engine's pending word, 5 a code write that does not, 6 the loop's
/// counters not folded at the exit before a given IRD, 7 the interpreter's run taking an
/// instruction 24 bytes on (not 22) as the next in sequence; the step's bookkeeping: 8 the byte 0x80 counted as no bits in `popcount`. 0: none.
#[cfg(feature = "step-mutate")]
static STEP_MUTATE: core::sync::atomic::AtomicU8 = core::sync::atomic::AtomicU8::new(0);
/// Installs mutation `k` (see `STEP_MUTATE`); false without the feature `step-mutate` (nothing
/// installed). The step's entries are built once per process: install before the first core.
#[doc(hidden)]
pub fn set_step_mutation(k: u8) -> bool {
    #[cfg(feature = "step-mutate")]
    {
        STEP_MUTATE.store(k, Ordering::Relaxed);
        true
    }
    #[cfg(not(feature = "step-mutate"))]
    {
        let _ = k;
        false
    }
}
/// The installed mutation (always 0 without the feature).
#[inline(always)]
pub(crate) fn step_mutation() -> u8 {
    #[cfg(feature = "step-mutate")]
    {
        STEP_MUTATE.load(Ordering::Relaxed)
    }
    #[cfg(not(feature = "step-mutate"))]
    {
        0
    }
}
/// [`step_entry040`]: the table cost.
pub const TE_COST: u32 = 0x3ff;
/// [`step_entry040`]: a first-extension-word term.
pub const TE_EXT: u32 = 1 << 10;
/// [`step_entry040`]: an indexed effective address.
pub const TE_INDEX: u32 = 1 << 11;
/// [`step_entry040`]: the special cases apply.
pub const TE_SPECIAL: u32 = 1 << 12;
/// [`step_entry040`]: MOVEM with a memory mode, the special case that adds the register count
/// (with TE_SPECIAL; tested first, before the chain of opcode compares).
pub const TE_MOVEM: u32 = 1 << 13;

/// The step's entries for every opcode ([`step_entry040`] of `cost_table040` and
/// `hazard_table040`), built once and shared: the step reads one opcode-indexed table, not two
/// (on a large guest each is a host cache miss).
pub fn step_table040_shared() -> &'static [u32] {
    let mut p = STEP040.load(Ordering::Acquire);
    if p.is_null() {
        let (c, h) = (cost040_shared(), hazard040_shared());
        let v: Vec<u32> = (0..65536).map(|op| step_entry040(op as u32, c[op], h[op])).collect();
        let t: &'static mut [u32] = alloc::boxed::Box::leak(v.into_boxed_slice());
        p = match STEP040.compare_exchange(core::ptr::null_mut(), t.as_mut_ptr(), Ordering::AcqRel, Ordering::Acquire) {
            Ok(_) => t.as_mut_ptr(),
            Err(other) => other,
        };
    }
    // SAFETY: as `shared`
    unsafe { core::slice::from_raw_parts(p, 65536) }
}
static STEP040: AtomicPtr<u32> = AtomicPtr::new(core::ptr::null_mut());

/// The clocks of a retired instruction (the 68040 step's cost model, Rust-only): entry `te`
/// ([`step_entry040`]) of opcode `op` with first extension word `ext`; `flow` when it changed the
/// flow, `frames` when it stacked an exception frame; with the interlock model on (`hz_on`), the
/// interlock wait is added and the state `hz` advanced. The values are the TS step's, summed as
/// integers (all are, and below 2^53 the f64 sums of the TS are exact): tests/step_cost.rs holds
/// this to the step's previous form over every opcode and every interlock entry and state.
#[inline(always)]
pub fn step_cost040(te: u32, op: u32, ext: u32, flow: bool, frames: bool, hz_on: bool, hz: &mut u32) -> i32 {
    let mut cost = (te & TE_COST) as i32;
    if te & TE_SPECIAL != 0 {
        cost = special_cost040(te, op, ext, flow, cost);
    }
    if frames {
        let m = if (op & 0xf0f8) == 0x50f8 || op == 0x4e76 { 19 } else { 16 };
        if cost < m {
            cost = m;
        }
    }
    if hz_on {
        if frames {
            *hz = 0;
        } else {
            // (mutation 2: the interlock state read off by one)
            let st = *hz + (step_mutation() == 2) as u32;
            let u = (te >> 14) & 0x1fe;
            cost += (if (u >> (st & 15)) & 1 != 0 { 2 } else { (u >> ((st >> 4) & 15)) & 1 & ((st >> 8) ^ 1) }) as i32;
            *hz = (te >> 23) | ((st & 15) << 4);
        }
    }
    cost
}
/// [`step_cost040`]'s special cases (TE_SPECIAL), in the TS step's order.
#[inline(always)]
fn special_cost040(te: u32, op: u32, ext: u32, flow: bool, mut cost: i32) -> i32 {
    if te & TE_EXT != 0 {
        cost += ext_term040(op, ext);
    }
    // (MOVEM first, by its entry bit: the opcode sets below exclude it, so the order is free)
    if te & TE_MOVEM != 0 {
        let list = if ((op >> 3) & 7) == 4 { 0xff00 } else { 0x00ff };
        cost += (popcount(ext) + if (ext & list) == 0 { 1 } else { 0 }) as i32;
    } else if op >> 12 == 6 {
        let cc = (op >> 8) & 15;
        if cc > 1 && !flow {
            cost = 3;
        }
    } else if (op & 0xf0f8) == 0x50c8 {
        cost = if flow { 3 } else { 4 };
    } else if (op & 0xfe00) == 0xf200 {
        let ty = (op >> 6) & 7;
        cost += match ty {
            0 => fpu_cost040(ext),
            1 => 2,
            2..=4 => 0,
            _ => 9,
        } as i32;
    }
    if te & TE_INDEX != 0 && (ext & 0x100) != 0 {
        cost += if ext & 7 != 0 { 9 } else { 5 };
    }
    cost
}
/// [`cost_table040`], built once and shared.
pub fn cost040_shared() -> &'static [u16] {
    shared(&COST040, cost_table040)
}
/// [`hazard_table040`], built once and shared.
pub fn hazard040_shared() -> &'static [u16] {
    shared(&HAZARD040, hazard_table040)
}

/// The wait of an instruction that uses address registers `uses` in interlock state `state`.
pub fn hazard_stall(state: u32, uses: u32) -> u32 {
    let u = uses << 1;
    if (u >> (state & 15)) & 1 != 0 {
        return 2;
    }
    (u >> ((state >> 4) & 15)) & 1 & (((state >> 8) & 1) ^ 1)
}
/// The interlock state after an instruction with entry `e`.
pub fn hazard_next(state: u32, e: u32) -> u32 {
    (if e & HZ_DEF != 0 { ((e >> 8) & 7) + 1 } else { 0 }) | ((state & 15) << 4) | ((e >> 4) & 0x100)
}

/// memsys040.ts `MEMSYS_DERIVED_FIELDS` (the memory-system model's derived maps; ported in N3,
/// named here for DERIVED_TIMING_FIELDS).
pub const MEMSYS_DERIVED_FIELDS: &[&str] = &["msDmap", "msImap", "msPage", "msHelp", "msAt", "msMem", "msTags", "msCnt", "msBus", "msLayout", "msCosts"];

/// timing040.ts `DERIVED_TIMING_FIELDS` minus the memory system's (MEMSYS_DERIVED_FIELDS): the
/// tables, derived from the code, never machine state.
pub const DERIVED_TIMING_OWN_FIELDS: &[&str] = &["t040", "hz040"];

/// timing040.ts `HOST_HOOK_FIELDS`: the translator's hooks, never restored.
pub const HOST_HOOK_FIELDS: &[&str] = &["onDropPage", "onDropPages"];
