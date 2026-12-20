//! The 68020 and 68030 cost model (the A4000 plan's milestone M10): per-instruction clocks from
//! Motorola's manuals, for a core whose machine switches it on (`FamilyOptions::timing020`; off by
//! default, so that no machine's clocks change unless it asks).
//!
//! Sources, and only these:
//! - MC68030 User's Manual, third edition (Motorola, 1990), Section 11 "Instruction Execution
//!   Timing": the head, tail and instruction-cache-case (CC) times of 11.6, combined by equations
//!   (11-1) and (11-2) of 11.3.4, and the caches of 11.2.3 and Section 6.
//! - MC68020 32-Bit Microprocessor User's Manual (Motorola, 1984), Section 9 "Instruction Execution
//!   Timing": the best-case (BC) and cache-case (CC) times of 9.2, and the instruction cache of 9.1.1
//!   and Section 7.
//!
//! Like the 68040's model (`timing040`), this one is documented and plausible, not cycle-exact. The
//! manuals themselves say that exact times depend on the neighbouring instructions, on alignment and
//! on memory, and give tables from which a stream's time is estimated. The model estimates it the way
//! the 68030 manual's own examples do, instruction by instruction:
//!
//! 1. **Cache case.** An instruction costs its CC time: the effective-address part (fetch, fetch
//!    immediate, calculate, calculate immediate or jump effective address) and the operation part,
//!    overlapped within the instruction by equation (11-2): CCea + CCop - min(Hop, Tea), the head of
//!    the instruction being the address part's head (plus the operation's head where the table says
//!    "+op head").
//! 2. **Overlap.** The previous instruction's tail and this instruction's head overlap: the cost is
//!    CC - min(head, previous tail), never below zero (equation 11-1).
//! 3. **Instruction fetches.** Each long word of the instruction stream the instruction brings in
//!    goes through the instruction cache when the CACR enables it. A long word the cache does not
//!    hold is a bus read. After a change of flow the first long word of the new stream is waited
//!    for: its bus cycle adds to the time. Long words fetched in sequence overlap the clocks the
//!    instruction spends off the bus (its CC time less its operand bus cycles) and add only what
//!    those cannot hide.
//!    This is how the manuals' no-cache figures relate to their cache-case figures: one prefetch for
//!    two words, hidden by the execution where it leaves the bus free (MC68030UM 11.3.3,
//!    MC68020UM 9.1.1).
//! 4. **Bus cycles.** Two clocks on the 68030's synchronous bus, three on the 68020's
//!    (MC68030UM 11.6, MC68020UM 9.2), plus the machine's wait states (`Timing020Options::wait`),
//!    which also lengthen every operand access the tables count (MC68030UM 11.5, simplified: the
//!    wait states of an access are added to the CC time, not to the head or tail).
//!
//! The 68020's 1984 manual gives best and cache cases but no heads and tails. The model takes the
//! head of a 68020 instruction as CC - BC (the overlap the manual's best case assumes) and its tail
//! from the 68030 table's tail for the same instruction, scaled by 3/2 for the 68020's three-clock
//! bus cycle (a tail is bus time: MC68030UM figure 11-3). On the 68020 manual's own instruction
//! stream (Table 9-2: MOVE.L D4,(A1)+; ADD.L D4,D5; MOVE.L (A1),-(A2); ADD.L D5,D6, cache case)
//! this gives 13 clocks, between the tables' best case (10) and cache case (15), against the 12
//! the manual's figure 9-5 shows.
//!
//! What the model leaves out, each a stated simplification:
//! - the 68030's data cache (the tables assume it is off, MC68030UM 11.6; its rules of 11.4 are a
//!   later step), and the MMU's table searches (the ATC is assumed to hit);
//! - operand misalignment (the tables assume aligned operands);
//! - data-dependent times: MULU/MULS and DIVU/DIVS take the tables' maximum, CAS the successful
//!   compare, a bit field the case that spans fewer than five bytes;
//! - the floating-point coprocessor's instructions (the MC68881/MC68882 tables are a later step): an
//!   F-line instruction costs `FLINE` clocks;
//! - exception processing at the tables' TRAP figure (`EXC_TRAP`) and interrupt figure
//!   (`EXC_INT`), whatever the exception;
//! - a 68030 burst fill (CACR IBE) costs what a single long word costs: the rest of the line
//!   arrives while the instruction runs.
//!
//! The model keeps state between instructions (the last tail, the instruction cache, the long word
//! fetched last), which a machine's snapshot does not yet carry: after a restore the cache starts
//! empty. The translator does not apply the model; a machine that switches it on interprets.

use alloc::boxed::Box;
use alloc::vec::Vec;
use core::sync::atomic::{AtomicPtr, Ordering};

/// Which processor the model times.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Cpu020 {
    M68020,
    M68030,
}

/// A machine's settings for the model.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Timing020Options {
    /// Wait states (clocks) added to every bus cycle: operand reads and writes and instruction
    /// fetches that miss the cache.
    pub wait: u32,
    /// The memory answers burst requests (the 68030's CACR IBE then fills a whole cache line).
    pub burst: bool,
}

// ---- effective-address classes -----------------------------------------------------------------

/// The effective-address classes of the timing tables. 0-10 come from the opcode word alone; the
/// rest are the full extension word's forms (`full_class`), which the tables time by their base
/// displacement and their memory indirection, not by their registers.
pub const DN: usize = 0;
pub const AN: usize = 1;
pub const IND: usize = 2;
pub const POST: usize = 3;
pub const PRE: usize = 4;
pub const D16: usize = 5;
pub const ABSW: usize = 6;
pub const ABSL: usize = 7;
pub const IMMW: usize = 8;
pub const IMML: usize = 9;
/// (d8,An,Xn) or (d8,PC,Xn): the brief extension word.
pub const BRIEF: usize = 10;
/// Full format, base register used, word base displacement, no memory indirection.
pub const FX_D16: usize = 11;
/// Full format, null base displacement: (B).
pub const FX_B: usize = 12;
/// Full format, base register suppressed, word base displacement: (d16,B).
pub const FX_D16B: usize = 13;
/// Full format, long base displacement: (d32,B).
pub const FX_D32B: usize = 14;
/// Memory indirect: ([B]), ([B],od16), ([B],od32), then the same with a word and a long base
/// displacement.
pub const MI_B: usize = 15;
const NCLASS: usize = 24;

/// The class of an effective address (mode, register) whose extension word, if it is indexed, is
/// the brief format; `long` picks the long immediate.
pub fn ea_class(mode: u32, reg: u32, long: bool) -> usize {
    match mode {
        0 => DN,
        1 => AN,
        2 => IND,
        3 => POST,
        4 => PRE,
        5 => D16,
        6 => BRIEF,
        _ => match reg {
            0 => ABSW,
            1 => ABSL,
            2 => D16,
            3 => BRIEF,
            _ => {
                if long {
                    IMML
                } else {
                    IMMW
                }
            }
        },
    }
}

/// The class of an indexed effective address from its extension word.
pub fn full_class(ext: u32) -> usize {
    if ext & 0x100 == 0 {
        return BRIEF;
    }
    let bd = (ext >> 4) & 3;
    let iis = ext & 7;
    if iis == 0 || iis == 4 {
        return match bd {
            2 => {
                if ext & 0x80 == 0 {
                    FX_D16
                } else {
                    FX_D16B
                }
            }
            3 => FX_D32B,
            _ => FX_B,
        };
    }
    let base = match bd {
        2 => 3,
        3 => 6,
        _ => 0,
    };
    let od = match iis & 3 {
        2 => 1,
        3 => 2,
        _ => 0,
    };
    MI_B + base + od
}

// ---- the tables ----------------------------------------------------------------------------------

/// A part of a 68030 time: head, whether the head extends through the operation's head ("+op
/// head"), tail, cache-case clocks, operand bus cycles.
#[derive(Clone, Copy, Debug)]
struct P {
    h: u32,
    plus: bool,
    t: u32,
    cc: u32,
    m: u32,
}
const fn p(h: u32, t: u32, cc: u32, m: u32) -> P {
    P { h, plus: false, t, cc, m }
}
/// A part whose head is "h + op head".
const fn pp(h: u32, cc: u32, m: u32) -> P {
    P { h, plus: true, t: 0, cc, m }
}
/// No address part (the tables' "%" rows for Dn and An: no clocks).
const NONE30: P = p(0, 0, 0, 0);

/// A part of a 68020 time: best case, cache case, operand bus cycles.
#[derive(Clone, Copy, Debug)]
struct Q {
    bc: u32,
    cc: u32,
    m: u32,
}
const fn q(bc: u32, cc: u32, m: u32) -> Q {
    Q { bc, cc, m }
}
const NONE20: Q = q(0, 0, 0);

/// MC68030UM 11.6.1, fetch effective address (fea).
const FEA30: [P; NCLASS] = [
    NONE30,
    NONE30,
    p(1, 1, 3, 1),
    p(0, 1, 3, 1),
    p(2, 2, 4, 1),
    p(2, 2, 4, 1),
    p(2, 2, 4, 1),
    p(1, 0, 4, 1),
    p(2, 0, 2, 0),
    p(4, 0, 4, 0),
    p(4, 2, 6, 1),
    p(4, 0, 6, 1),
    p(4, 0, 6, 1),
    p(4, 0, 8, 1),
    p(4, 0, 12, 1),
    p(4, 0, 10, 2),
    p(4, 0, 12, 2),
    p(4, 0, 12, 2),
    p(4, 0, 12, 2),
    p(4, 0, 14, 2),
    p(4, 0, 14, 2),
    p(4, 0, 16, 2),
    p(4, 0, 18, 2),
    p(4, 0, 18, 2),
];
/// MC68020UM 9.2.1, fetch effective address.
const FEA20: [Q; NCLASS] = [
    NONE20,
    NONE20,
    q(3, 4, 1),
    q(4, 4, 1),
    q(3, 5, 1),
    q(3, 5, 1),
    q(3, 4, 1),
    q(3, 4, 1),
    q(0, 2, 0),
    q(0, 4, 0),
    q(4, 7, 1),
    q(4, 7, 1),
    q(4, 7, 1),
    q(6, 9, 1),
    q(10, 13, 1),
    q(9, 12, 2),
    q(11, 14, 2),
    q(11, 14, 2),
    q(11, 14, 2),
    q(13, 16, 2),
    q(13, 16, 2),
    q(15, 18, 2),
    q(17, 20, 2),
    q(17, 20, 2),
];
/// MC68030UM 11.6.2, fetch immediate effective address (fiea): [word data, long data]. The
/// immediate classes are the "#<data>.W,#<data>.L" row (the second word of MULU.L #, DIVS.L #...).
const FIEA30: [[P; 2]; NCLASS] = [
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [p(1, 1, 3, 1), p(1, 0, 4, 1)],
    [p(2, 1, 5, 1), p(4, 1, 7, 1)],
    [p(2, 2, 4, 1), p(2, 0, 4, 1)],
    [p(2, 0, 4, 1), p(4, 0, 6, 1)],
    [p(4, 2, 6, 1), p(6, 2, 8, 1)],
    [p(3, 0, 6, 1), p(5, 0, 8, 1)],
    [pp(6, 6, 0), pp(6, 6, 0)],
    [pp(6, 6, 0), pp(6, 6, 0)],
    [p(6, 2, 8, 1), p(8, 2, 10, 1)],
    [p(6, 0, 8, 1), p(8, 0, 10, 1)],
    [p(6, 0, 8, 1), p(8, 0, 10, 1)],
    [p(6, 0, 10, 1), p(8, 0, 12, 1)],
    [p(10, 0, 14, 1), p(12, 0, 16, 1)],
    [p(6, 0, 12, 2), p(8, 0, 14, 2)],
    [p(6, 0, 14, 2), p(8, 0, 16, 2)],
    [p(6, 0, 14, 2), p(8, 0, 16, 2)],
    [p(6, 0, 14, 2), p(8, 0, 16, 2)],
    [p(6, 0, 16, 2), p(8, 0, 18, 2)],
    [p(6, 0, 16, 2), p(8, 0, 18, 2)],
    [p(6, 0, 18, 2), p(8, 0, 20, 2)],
    [p(6, 0, 20, 2), p(8, 0, 22, 2)],
    [p(6, 0, 20, 2), p(8, 0, 22, 2)],
];
/// MC68020UM 9.2.2, fetch immediate effective address: [word data, long data].
const FIEA20: [[Q; 2]; NCLASS] = [
    [q(0, 2, 0), q(1, 4, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(3, 4, 1), q(3, 4, 1)],
    [q(4, 6, 1), q(5, 8, 1)],
    [q(3, 5, 1), q(4, 7, 1)],
    [q(3, 5, 1), q(4, 7, 1)],
    [q(3, 5, 1), q(4, 7, 1)],
    [q(3, 6, 1), q(4, 8, 1)],
    [q(0, 4, 0), q(0, 6, 0)],
    [q(0, 4, 0), q(0, 6, 0)],
    [q(4, 9, 1), q(5, 11, 1)],
    [q(4, 9, 1), q(5, 11, 1)],
    [q(4, 9, 1), q(5, 11, 1)],
    [q(6, 11, 1), q(7, 13, 1)],
    [q(10, 15, 1), q(11, 17, 1)],
    [q(9, 14, 2), q(10, 16, 2)],
    [q(11, 16, 2), q(12, 18, 2)],
    [q(11, 16, 2), q(12, 18, 2)],
    [q(11, 16, 2), q(12, 18, 2)],
    [q(13, 18, 2), q(14, 20, 2)],
    [q(13, 18, 2), q(14, 20, 2)],
    [q(15, 20, 2), q(16, 22, 2)],
    [q(17, 22, 2), q(18, 24, 2)],
    [q(17, 22, 2), q(18, 24, 2)],
];
/// MC68030UM 11.6.3, calculate effective address (cea).
const CEA30: [P; NCLASS] = [
    NONE30,
    NONE30,
    pp(2, 2, 0),
    p(0, 0, 2, 0),
    pp(2, 2, 0),
    pp(2, 2, 0),
    pp(2, 2, 0),
    pp(4, 4, 0),
    NONE30,
    NONE30,
    pp(4, 4, 0),
    pp(6, 6, 0),
    pp(6, 6, 0),
    p(4, 0, 8, 0),
    p(4, 0, 12, 0),
    p(4, 0, 10, 1),
    p(4, 0, 12, 1),
    p(4, 0, 12, 1),
    p(4, 0, 12, 1),
    p(4, 0, 14, 1),
    p(4, 0, 14, 1),
    p(4, 0, 16, 1),
    p(4, 0, 18, 1),
    p(4, 0, 18, 1),
];
/// MC68020UM 9.2.3, calculate effective address.
const CEA20: [Q; NCLASS] = [
    NONE20,
    NONE20,
    q(2, 2, 0),
    q(2, 2, 0),
    q(2, 2, 0),
    q(2, 2, 0),
    q(2, 2, 0),
    q(1, 4, 0),
    NONE20,
    NONE20,
    q(1, 4, 0),
    q(3, 6, 0),
    q(3, 6, 0),
    q(5, 8, 0),
    q(9, 12, 0),
    q(8, 11, 1),
    q(10, 13, 1),
    q(10, 13, 1),
    q(10, 13, 1),
    q(12, 15, 1),
    q(12, 15, 1),
    q(14, 17, 1),
    q(16, 19, 1),
    q(16, 19, 1),
];
/// MC68030UM 11.6.4, calculate immediate effective address (ciea): [word data, long data]. MOVEM,
/// MOVES, CAS and the bit-field instructions use the word row with their operand's class.
const CIEA30: [[P; 2]; NCLASS] = [
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [p(2, 0, 4, 0), p(4, 0, 6, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(4, 4, 0), pp(6, 6, 0)],
    [pp(4, 4, 0), pp(6, 6, 0)],
    [pp(6, 6, 0), pp(8, 8, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(2, 2, 0), pp(4, 4, 0)],
    [pp(6, 6, 0), pp(8, 8, 0)],
    [pp(8, 8, 0), pp(10, 10, 0)],
    [pp(8, 8, 0), pp(10, 10, 0)],
    [p(6, 0, 10, 0), p(8, 0, 12, 0)],
    [p(6, 0, 14, 0), p(8, 0, 16, 0)],
    [p(6, 0, 12, 1), p(8, 0, 14, 1)],
    [p(6, 0, 14, 1), p(8, 0, 16, 1)],
    [p(6, 0, 14, 1), p(8, 0, 16, 1)],
    [p(6, 0, 14, 1), p(8, 0, 16, 1)],
    [p(6, 0, 16, 1), p(8, 0, 18, 1)],
    [p(6, 0, 16, 1), p(8, 0, 18, 1)],
    [p(6, 0, 18, 1), p(8, 0, 20, 1)],
    [p(6, 0, 20, 1), p(8, 0, 22, 1)],
    [p(6, 0, 20, 1), p(8, 0, 22, 1)],
];
/// MC68020UM 9.2.4, calculate immediate effective address: [word data, long data]. The manual has
/// no -(An) row; the (An) row stands for it.
const CIEA20: [[Q; 2]; NCLASS] = [
    [q(0, 2, 0), q(1, 4, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(2, 4, 0), q(3, 6, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(1, 4, 0), q(3, 6, 0)],
    [q(1, 4, 0), q(3, 6, 0)],
    [q(2, 4, 0), q(3, 8, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(0, 2, 0), q(1, 4, 0)],
    [q(0, 6, 0), q(2, 8, 0)],
    [q(3, 8, 0), q(4, 10, 0)],
    [q(3, 8, 0), q(4, 10, 0)],
    [q(5, 10, 0), q(6, 12, 0)],
    [q(9, 14, 0), q(10, 16, 0)],
    [q(8, 13, 1), q(9, 15, 1)],
    [q(10, 15, 1), q(11, 17, 1)],
    [q(10, 15, 1), q(11, 17, 1)],
    [q(10, 15, 1), q(11, 17, 1)],
    [q(12, 17, 1), q(13, 19, 1)],
    [q(12, 17, 1), q(13, 19, 1)],
    [q(14, 19, 1), q(15, 21, 1)],
    [q(16, 21, 1), q(17, 23, 1)],
    [q(16, 21, 1), q(17, 23, 1)],
];
/// MC68030UM 11.6.5, jump effective address (JMP, JSR).
const JEA30: [P; NCLASS] = [
    NONE30,
    NONE30,
    pp(2, 2, 0),
    NONE30,
    NONE30,
    pp(4, 4, 0),
    pp(2, 2, 0),
    pp(2, 2, 0),
    NONE30,
    NONE30,
    pp(6, 6, 0),
    pp(6, 6, 0),
    pp(6, 6, 0),
    p(4, 0, 8, 0),
    p(4, 0, 12, 0),
    p(4, 0, 10, 1),
    p(4, 0, 12, 1),
    p(4, 0, 12, 1),
    p(4, 0, 12, 1),
    p(4, 0, 14, 1),
    p(4, 0, 14, 1),
    p(4, 0, 16, 1),
    p(4, 0, 18, 1),
    p(4, 0, 18, 1),
];
/// MC68020UM 9.2.5, jump effective address.
const JEA20: [Q; NCLASS] = [
    NONE20,
    NONE20,
    q(0, 2, 0),
    NONE20,
    NONE20,
    q(1, 4, 0),
    q(0, 2, 0),
    q(0, 2, 0),
    NONE20,
    NONE20,
    q(3, 6, 0),
    q(3, 6, 0),
    q(3, 6, 0),
    q(5, 8, 0),
    q(9, 12, 0),
    q(8, 11, 1),
    q(10, 13, 1),
    q(10, 13, 1),
    q(10, 13, 1),
    q(12, 15, 1),
    q(12, 15, 1),
    q(14, 17, 1),
    q(16, 19, 1),
    q(16, 19, 1),
];
/// MC68030UM 11.6.6, MOVE by destination class, for a memory or immediate source (the source's
/// fetch effective address time is added).
const MOVE30: [P; NCLASS] = [
    p(0, 0, 2, 0),
    p(0, 0, 2, 0),
    p(2, 0, 4, 1),
    p(2, 0, 4, 1),
    p(2, 0, 4, 1),
    p(2, 0, 4, 1),
    p(2, 0, 4, 1),
    p(0, 0, 6, 1),
    NONE30,
    NONE30,
    p(4, 0, 6, 1),
    p(2, 0, 8, 1),
    p(4, 0, 8, 1),
    p(4, 0, 10, 1),
    p(4, 0, 14, 1),
    p(4, 0, 10, 2),
    p(4, 0, 12, 2),
    p(4, 0, 14, 2),
    p(4, 0, 12, 2),
    p(4, 0, 14, 2),
    p(4, 0, 16, 2),
    p(4, 0, 16, 2),
    p(4, 0, 18, 2),
    p(4, 0, 20, 2),
];
/// MC68030UM 11.6.6, the rows for a register source (MOVE Rn,...), where they differ.
fn move30_reg(dst: usize) -> P {
    match dst {
        DN | AN => p(2, 0, 2, 0),
        IND | POST => p(0, 1, 3, 1),
        PRE => p(0, 2, 4, 1),
        _ => MOVE30[dst],
    }
}

/// The 68020's MOVE (MC68020UM 9.2.6): the whole instruction, by source and destination class, as
/// (BC, CC). The tables are regular, and are written here as the rule they follow (each value
/// checked against the manual's three best-case and three cache-case pages): a row of the
/// register and immediate sources, and for memory sources a base per row plus an offset per
/// destination column.
fn move20(src: usize, dst: usize) -> Q {
    // destination columns: An Dn (An) (An)+ -(An) (d16,An) xxx.W xxx.L, then the indexed classes
    let reg_like = matches!(src, DN | AN | IMMW | IMML);
    let imm_cc = match src {
        IMMW => 2,
        IMML => 4,
        _ => 0,
    };
    // the memory sources' bases: CC at An, BC at An, BC at the brief destination
    let (bcc, bbc) = match src {
        IND => (6, 3),
        POST => (6, 4),
        PRE => (7, 3),
        D16 => (7, 3),
        ABSW => (6, 3),
        ABSL => (6, 3),
        BRIEF | FX_D16 | FX_B => (9, 4),
        FX_D16B => (11, 6),
        FX_D32B => (15, 10),
        DN | AN | IMMW | IMML => (0, 0),
        _ => {
            // memory indirect: ([B]) 14/9, od16 and od32 +2; base d16 +2, d32 +6 (CC); BC alike
            let k = src - MI_B;
            let (b, o) = (k / 3, k % 3);
            let base = [0, 2, 6][b] + if o > 0 { 2 } else { 0 };
            (14 + base, 9 + base)
        }
    };
    let m_src = if reg_like {
        0
    } else if src >= MI_B {
        2
    } else {
        1
    };
    let m_dst = if dst >= MI_B {
        2
    } else if dst >= IND {
        1
    } else {
        0
    };
    let m = m_src + m_dst;
    if dst <= ABSL {
        let i = dst;
        if reg_like {
            const CC: [u32; 8] = [2, 2, 4, 4, 5, 5, 4, 6];
            const BC: [u32; 8] = [0, 0, 3, 4, 3, 3, 3, 5];
            return q(BC[i], CC[i] + imm_cc, m);
        }
        const CCO: [u32; 8] = [0, 0, 1, 1, 1, 1, 1, 3];
        const BCO: [u32; 8] = [0, 0, 3, 3, 3, 3, 3, 5];
        return q(bbc + BCO[i], bcc + CCO[i], m);
    }
    // indexed destinations: offsets from the brief column
    let col = match dst {
        // (an invalid destination: the instruction is illegal; any figure will do)
        IMMW | IMML => return q(0, 2, 0),
        BRIEF => 0,
        FX_D16 => 1,
        FX_B => 2,
        FX_D16B => 3,
        FX_D32B => 4,
        _ => 5 + (dst - MI_B),
    };
    const CCO: [u32; 14] = [0, 2, 1, 3, 7, 5, 7, 8, 7, 9, 10, 11, 13, 14];
    const BCO: [u32; 14] = [0, 2, 1, 3, 7, 5, 7, 8, 7, 9, 10, 11, 13, 14];
    // from (d32,B) and the memory-indirect sources on, the best case's (B) column equals its
    // (d16,B) column (MC68020UM p. 9-16)
    let bco = if col == 2 && !reg_like && (src == FX_D32B || src >= MI_B) { 3 } else { BCO[col] };
    let (c0, b0) = if reg_like { (7 + if src == IMML { 2 } else { 0 }, 4) } else { (bcc + 3, bbc + 5) };
    q(b0 + bco, c0 + CCO[col], m)
}

// ---- the composite entries ---------------------------------------------------------------------

/// The address part an instruction adds, by table.
#[derive(Clone, Copy, Debug)]
enum Ea {
    None,
    Fea(usize),
    Fiea(usize, bool),
    Cea(usize),
    Ciea(usize, bool),
    Jea(usize),
}

/// What dynamic term an entry carries.
pub const K_PLAIN: u32 = 0;
/// Bcc: the main entry is taken, the second not taken.
pub const K_BCC: u32 = 1;
/// DBcc: the main entry loops (or the condition is true), the second ends the count.
pub const K_DBCC: u32 = 2;
/// MOVEM: the second entry's CC is the clocks per register.
pub const K_MOVEM: u32 = 3;
/// A shift or rotate by a register count: the second entry for a count beyond the operand size.
pub const K_SHIFT: u32 = 4;
/// MOVEC: the second entry for SFC, DFC and CACR as destination (and the cache control).
pub const K_MOVEC: u32 = 5;
/// DIVU.L/DIVS.L: the second entry for the unsigned form.
pub const K_DIVL: u32 = 6;

/// One instruction's decode for the model: its address part, its operation part for each
/// processor, its dynamic kind, and the second entry's operation parts.
#[derive(Clone, Copy, Debug)]
struct Spec {
    ea: Ea,
    op30: P,
    op20: Q,
    kind: u32,
    alt30: P,
    alt20: Q,
    /// The opcode's indexed effective address takes its extension word from IRC (the first word
    /// after the opcode): its class follows the word (brief or full).
    xirc: bool,
    /// MOVE: the source class (the address part is then its fetch); the destination class.
    mv: Option<(usize, usize)>,
}
fn spec(ea: Ea, op30: P, op20: Q) -> Spec {
    Spec { ea, op30, op20, kind: K_PLAIN, alt30: op30, alt20: op20, xirc: false, mv: None }
}
fn spec_k(ea: Ea, op30: P, op20: Q, kind: u32, alt30: P, alt20: Q) -> Spec {
    Spec { ea, op30, op20, kind, alt30, alt20, xirc: false, mv: None }
}

/// Clocks of an F-line instruction (the coprocessor's tables are a later step).
pub const FLINE: u32 = 20;
/// Exception processing, by the tables' TRAP #n time: [68020, 68030].
pub const EXC_TRAP: [u32; 2] = [20, 18];
/// An exception taken between instructions (an interrupt's time): [68020, 68030].
pub const EXC_INT: [u32; 2] = [26, 23];

/// The decode, opcode by opcode (the instruction's form as the tables list it).
fn decode(op: u32) -> Spec {
    let line = op >> 12;
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    let szf = (op >> 6) & 3;
    let long = szf == 2;
    let k = ea_class(mode, reg, long);
    let regsrc = mode <= 1;
    // the extension word of the opcode's effective address is IRC when indexed
    let xi = |s: Spec| -> Spec { Spec { xirc: k == BRIEF, ..s } };
    match line {
        0x0 => {
            // ORI/ANDI/EORI to CCR and SR
            if (op & 0xffbf) == 0x003c || (op & 0xffbf) == 0x023c || (op & 0xffbf) == 0x0a3c {
                return spec(Ea::None, p(4, 0, 12, 0), q(9, 12, 0));
            }
            // CMP2/CHK2 (the no-exception time)
            if (op & 0xf9c0) == 0x00c0 && ((op >> 9) & 3) != 3 {
                return spec(Ea::Fiea(k, false), p(2, 0, 18, 1), q(16, 18, 1));
            }
            // CAS2
            if (op & 0xfdff) == 0x0cfc {
                return spec(Ea::None, p(2, 0, 24, 4), q(23, 25, 4));
            }
            // CAS (successful compare)
            if (op & 0xf9c0) == 0x08c0 && ((op >> 9) & 3) != 0 {
                return spec(Ea::Ciea(k, false), p(1, 0, 13, 2), q(15, 15, 2));
            }
            // MOVES (the read form; the write form is close)
            if (op & 0xff00) == 0x0e00 {
                return spec(Ea::Ciea(k, false), p(3, 0, 7, 1), q(7, 7, 1));
            }
            // MOVEP
            if (op & 0x138) == 0x108 {
                return match (op >> 6) & 3 {
                    0 => spec(Ea::None, p(2, 0, 10, 2), q(10, 12, 2)),
                    1 => spec(Ea::None, p(2, 0, 14, 4), q(16, 18, 4)),
                    2 => spec(Ea::None, p(4, 0, 10, 2), q(8, 11, 2)),
                    _ => spec(Ea::None, p(4, 0, 14, 4), q(14, 17, 4)),
                };
            }
            // bit operations, register bit number
            if (op & 0x100) != 0 {
                let write = szf != 0;
                if mode == 0 {
                    return if write {
                        spec(Ea::None, p(6, 0, 6, 0), q(1, 4, 0))
                    } else {
                        spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0))
                    };
                }
                let k1 = ea_class(mode, reg, false);
                return xi(if write {
                    spec(Ea::Fea(k1), p(0, 0, 6, 1), q(4, 4, 1))
                } else {
                    spec(Ea::Fea(k1), p(0, 0, 4, 0), q(4, 4, 0))
                });
            }
            // bit operations, immediate bit number
            if ((op >> 9) & 7) == 4 {
                let write = szf != 0;
                if mode == 0 {
                    return if write {
                        spec(Ea::None, p(6, 0, 6, 0), q(1, 4, 0))
                    } else {
                        spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0))
                    };
                }
                let k1 = ea_class(mode, reg, false);
                return if write {
                    spec(Ea::Fiea(k1, false), p(0, 0, 6, 1), q(4, 4, 1))
                } else {
                    spec(Ea::Fiea(k1, false), p(0, 0, 4, 0), q(4, 4, 0))
                };
            }
            // RTM, CALLM (the 68020's module calls; a nominal time)
            if (op & 0xfff0) == 0x06c0 {
                return spec(Ea::None, p(0, 0, 19, 4), q(18, 19, 4));
            }
            if (op & 0xffc0) == 0x06c0 {
                return spec(Ea::None, p(0, 0, 30, 8), q(28, 30, 8));
            }
            // ORI ANDI SUBI ADDI EORI CMPI
            let cmpi = ((op >> 9) & 7) == 6;
            if mode == 0 {
                return spec(Ea::Fiea(DN, long), p(2, 0, 2, 0), q(0, 2, 0));
            }
            if cmpi {
                return spec(Ea::Fiea(k, long), p(0, 0, 2, 0), q(0, 2, 0));
            }
            spec(Ea::Fiea(k, long), p(0, 1, 3, 1), q(3, 4, 1))
        }
        0x1..=0x3 => {
            let dm = (op >> 6) & 7;
            let dr = (op >> 9) & 7;
            let l = line == 2;
            let src = ea_class(mode, reg, l);
            let dst = ea_class(dm, dr, l);
            let ea = if regsrc { Ea::None } else { Ea::Fea(src) };
            let op30 = if regsrc { move30_reg(dst) } else { MOVE30[dst] };
            let mut s = spec(ea, op30, move20(src, dst));
            s.mv = Some((src, dst));
            // the indexed operand whose extension word is IRC: the source's, or the destination's
            // when the source has no extension word
            s.xirc = src == BRIEF || (dst == BRIEF && mode <= 4);
            s
        }
        0x4 => decode4(op, k, regsrc, long),
        0x5 => {
            if szf == 3 {
                if mode == 1 {
                    // DBcc
                    return spec_k(Ea::None, p(6, 0, 6, 0), q(3, 6, 0), K_DBCC, p(10, 0, 10, 0), q(7, 10, 0));
                }
                if mode == 7 && (2..=4).contains(&reg) {
                    // TRAPcc (no trap)
                    return match reg {
                        2 => spec(Ea::None, p(6, 0, 6, 0), q(3, 6, 0)),
                        3 => spec(Ea::None, p(8, 0, 8, 0), q(5, 8, 0)),
                        _ => spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0)),
                    };
                }
                if mode == 0 {
                    return spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0));
                }
                return xi(spec(Ea::Cea(k), p(0, 1, 5, 1), q(6, 6, 1)));
            }
            // ADDQ, SUBQ
            if regsrc {
                return spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0));
            }
            xi(spec(Ea::Fea(k), p(0, 1, 3, 1), q(3, 4, 1)))
        }
        0x6 => {
            let d = op & 0xff;
            if (op & 0xff00) == 0x6100 {
                return spec(Ea::None, p(2, 0, 6, 1), q(5, 7, 1));
            }
            let (nt30, nt20) = match d {
                0 => (p(6, 0, 6, 0), q(3, 6, 0)),
                0xff => (p(6, 0, 6, 0), q(3, 6, 0)),
                _ => (p(4, 0, 4, 0), q(1, 4, 0)),
            };
            spec_k(Ea::None, p(6, 0, 6, 0), q(3, 6, 0), K_BCC, nt30, nt20)
        }
        0x7 => spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0)),
        0x8 | 0xc => {
            let opm = (op >> 6) & 7;
            if opm == 3 || opm == 7 {
                let k1 = ea_class(mode, reg, false);
                if line == 0x8 {
                    // DIVU.W, DIVS.W
                    let (cc, bc) = if opm == 3 { (44, 42) } else { (56, 54) };
                    if mode == 0 {
                        return spec(Ea::None, p(2, 0, cc, 0), q(bc, cc, 0));
                    }
                    return xi(spec(Ea::Fea(k1), p(0, 0, cc, 0), q(bc, cc, 0)));
                }
                // MULU.W, MULS.W
                if mode == 0 {
                    return spec(Ea::None, p(2, 0, 28, 0), q(25, 27, 0));
                }
                return xi(spec(Ea::Fea(k1), p(2, 0, 28, 0), q(25, 27, 0)));
            }
            if opm == 4 && mode <= 1 {
                // ABCD, SBCD
                return if mode == 0 { spec(Ea::None, p(0, 0, 4, 0), q(4, 4, 0)) } else { spec(Ea::None, p(2, 1, 13, 3), q(14, 16, 3)) };
            }
            if line == 0x8 && (opm == 5 || opm == 6) && mode <= 1 {
                // PACK, UNPK
                return match (opm, mode) {
                    (5, 0) => spec(Ea::None, p(6, 0, 6, 0), q(3, 6, 0)),
                    (6, 0) => spec(Ea::None, p(8, 0, 8, 0), q(5, 8, 0)),
                    _ => spec(Ea::None, p(2, 1, 11, 2), q(11, 13, 2)),
                };
            }
            if line == 0xc && (opm == 5 || opm == 6) && mode <= 1 {
                // EXG
                return spec(Ea::None, p(4, 0, 4, 0), q(0, 2, 0));
            }
            alu(op, k, regsrc)
        }
        0x9 | 0xd | 0xb => {
            let opm = (op >> 6) & 7;
            if opm == 3 || opm == 7 {
                // ADDA, SUBA, CMPA: the source's size is the opmode's
                let w = opm == 3;
                let k1 = ea_class(mode, reg, !w);
                if line == 0xb {
                    return if regsrc { spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0)) } else { xi(spec(Ea::Fea(k1), p(0, 0, 4, 0), q(1, 4, 0))) };
                }
                return if regsrc {
                    if w {
                        spec(Ea::None, p(4, 0, 4, 0), q(0, 2, 0))
                    } else {
                        spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0))
                    }
                } else if w {
                    xi(spec(Ea::Fea(k1), p(0, 0, 4, 0), q(0, 2, 0)))
                } else {
                    xi(spec(Ea::Fea(k1), p(0, 0, 2, 0), q(0, 2, 0)))
                };
            }
            if line != 0xb && opm >= 4 && mode <= 1 {
                // ADDX, SUBX
                return if mode == 0 { spec(Ea::None, p(2, 0, 2, 0), q(2, 2, 0)) } else { spec(Ea::None, p(2, 1, 9, 3), q(10, 12, 3)) };
            }
            if line == 0xb && opm >= 4 && mode == 1 {
                // CMPM
                return spec(Ea::None, p(0, 0, 8, 2), q(8, 9, 2));
            }
            alu(op, k, regsrc)
        }
        0xe => {
            if (op & 0xf8c0) == 0xe8c0 {
                // bit fields: TST EXTU CHG EXTS CLR FFO SET INS
                let t = (op >> 8) & 7;
                let (dn30, dn20, mem30, mem20) = match t {
                    0 => (8, q(3, 6, 0), p(6, 0, 10, 1), q(11, 11, 1)),
                    1 | 3 => (10, q(5, 8, 0), p(6, 0, 12, 1), q(13, 13, 1)),
                    5 => (20, q(15, 18, 0), p(6, 0, 22, 1), q(24, 24, 1)),
                    7 => (12, q(7, 10, 0), p(6, 0, 12, 2), q(14, 14, 2)),
                    _ => (14, q(9, 12, 0), p(6, 0, 14, 2), q(16, 16, 2)),
                };
                if mode == 0 {
                    return spec(Ea::None, p(dn30, 0, dn30, 0), dn20);
                }
                return spec(Ea::Ciea(ea_class(mode, reg, false), false), mem30, mem20);
            }
            let left = (op & 0x100) != 0;
            if szf == 3 {
                // memory shifts by one
                let t = (op >> 9) & 3;
                let (o30, o20) = match t {
                    0 => {
                        if left {
                            (p(0, 0, 6, 2), q(6, 6, 2))
                        } else {
                            (p(0, 0, 4, 2), q(5, 5, 2))
                        }
                    }
                    1 => (p(0, 0, 4, 2), q(5, 5, 2)),
                    2 => (p(0, 0, 4, 2), q(5, 5, 2)),
                    _ => (p(0, 0, 6, 2), q(7, 7, 2)),
                };
                return xi(spec(Ea::Fea(k), o30, o20));
            }
            let t = (op >> 3) & 3;
            let by_reg = op & 0x20 != 0;
            match t {
                0 => {
                    if left {
                        if by_reg {
                            spec(Ea::None, p(4, 0, 8, 0), q(5, 8, 0))
                        } else {
                            spec(Ea::None, p(2, 0, 6, 0), q(5, 8, 0))
                        }
                    } else if by_reg {
                        spec_k(Ea::None, p(6, 0, 6, 0), q(3, 6, 0), K_SHIFT, p(10, 0, 10, 0), q(3, 6, 0))
                    } else {
                        spec(Ea::None, p(4, 0, 4, 0), q(3, 6, 0))
                    }
                }
                1 => {
                    if by_reg {
                        spec_k(Ea::None, p(6, 0, 6, 0), q(3, 6, 0), K_SHIFT, p(8, 0, 8, 0), q(3, 6, 0))
                    } else {
                        spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0))
                    }
                }
                2 => spec(Ea::None, p(10, 0, 12, 0), q(9, 12, 0)),
                _ => {
                    if by_reg {
                        spec(Ea::None, p(6, 0, 8, 0), q(5, 8, 0))
                    } else {
                        spec(Ea::None, p(4, 0, 6, 0), q(5, 8, 0))
                    }
                }
            }
        }
        0xa => spec(Ea::None, p(0, 0, 18, 5), q(20, 20, 5)),
        _ => spec(Ea::None, p(0, 0, FLINE, 0), q(FLINE, FLINE, 0)),
    }
}

/// OR, AND, SUB, ADD, CMP, EOR with a data register (lines 8, 9, b, c, d).
fn alu(op: u32, k: usize, regsrc: bool) -> Spec {
    let line = op >> 12;
    let opm = (op >> 6) & 7;
    let to_mem = opm >= 4;
    let eor = line == 0xb && to_mem;
    let cmp = line == 0xb && !to_mem;
    let xi = |s: Spec| -> Spec { Spec { xirc: k == BRIEF, ..s } };
    if eor {
        if regsrc {
            return spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0));
        }
        return xi(spec(Ea::Fea(k), p(0, 1, 3, 1), q(3, 4, 1)));
    }
    if !to_mem || cmp {
        if regsrc {
            return spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0));
        }
        return xi(spec(Ea::Fea(k), p(0, 0, 2, 0), q(0, 2, 0)));
    }
    xi(spec(Ea::Fea(k), p(0, 1, 3, 1), q(3, 4, 1)))
}

/// Line 4.
fn decode4(op: u32, k: usize, regsrc: bool, long: bool) -> Spec {
    let mode = (op >> 3) & 7;
    let reg = op & 7;
    let xi = |s: Spec| -> Spec { Spec { xirc: k == BRIEF, ..s } };
    let kw = ea_class(mode, reg, false);
    let kl = ea_class(mode, reg, true);
    if (op & 0xf1c0) == 0x41c0 {
        // LEA
        return xi(spec(Ea::Cea(kl), p(2, 0, 2, 0), q(2, 2, 0)));
    }
    if (op & 0xf140) == 0x4100 {
        // CHK (no exception)
        if mode == 0 {
            return spec(Ea::None, p(8, 0, 8, 0), q(8, 8, 0));
        }
        return xi(spec(Ea::Fea(if op & 0x80 != 0 { kw } else { kl }), p(0, 0, 8, 0), q(8, 8, 0)));
    }
    match op {
        0x4e70 => return spec(Ea::None, p(0, 0, 518, 0), q(518, 518, 0)),
        0x4e71 => return spec(Ea::None, p(0, 0, 2, 0), q(2, 2, 0)),
        0x4e72 => return spec(Ea::None, p(0, 0, 8, 0), q(8, 8, 0)),
        0x4e73 => return spec(Ea::None, p(1, 0, 18, 4), q(20, 21, 4)),
        0x4e74 => return spec(Ea::None, p(2, 0, 10, 1), q(9, 10, 1)),
        0x4e75 => return spec(Ea::None, p(1, 0, 9, 1), q(9, 10, 1)),
        0x4e76 => return spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0)),
        0x4e77 => return spec(Ea::None, p(1, 0, 12, 2), q(13, 14, 2)),
        0x4afc => return spec(Ea::None, p(0, 0, 18, 5), q(20, 20, 5)),
        _ => {}
    }
    if (op & 0xfff0) == 0x4e40 {
        return spec(Ea::None, p(0, 0, 18, 5), q(20, 20, 5));
    }
    if (op & 0xfff8) == 0x4e50 {
        return spec(Ea::None, p(0, 0, 4, 1), q(3, 5, 1));
    }
    if (op & 0xfff8) == 0x4808 {
        return spec(Ea::None, p(2, 0, 6, 1), q(4, 6, 1));
    }
    if (op & 0xfff8) == 0x4e58 {
        return spec(Ea::None, p(0, 0, 5, 1), q(5, 6, 1));
    }
    if (op & 0xfff0) == 0x4e60 {
        return spec(Ea::None, p(4, 0, 4, 0), q(0, 2, 0));
    }
    if (op & 0xfffe) == 0x4e7a {
        // MOVEC: to a control register, the second entry is SFC, DFC or CACR
        if op & 1 != 0 {
            return spec_k(Ea::None, p(6, 0, 6, 0), q(9, 12, 0), K_MOVEC, p(4, 0, 12, 0), q(9, 12, 0));
        }
        return spec(Ea::None, p(6, 0, 6, 0), q(3, 6, 0));
    }
    if (op & 0xffc0) == 0x4ec0 {
        return xi(spec(Ea::Jea(k), p(4, 0, 4, 0), q(1, 4, 0)));
    }
    if (op & 0xffc0) == 0x4e80 {
        return xi(spec(Ea::Jea(k), p(0, 0, 4, 1), q(3, 5, 1)));
    }
    if (op & 0xfff8) == 0x4840 {
        return spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0));
    }
    if (op & 0xfff8) == 0x4848 {
        return spec(Ea::None, p(1, 0, 9, 1), q(9, 10, 1));
    }
    if (op & 0xffc0) == 0x4840 {
        // PEA
        return xi(spec(Ea::Cea(kl), p(0, 2, 4, 1), q(3, 5, 1)));
    }
    if (op & 0xfff8) == 0x4880 || (op & 0xfff8) == 0x48c0 || (op & 0xfff8) == 0x49c0 {
        // EXT, EXTB
        return spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0));
    }
    if (op & 0xfb80) == 0x4880 {
        // MOVEM: the second entry's CC is the clocks per register
        if op & 0x400 != 0 {
            return spec_k(Ea::Ciea(kw, false), p(2, 0, 8, 0), q(8, 8, 0), K_MOVEM, p(0, 0, 4, 0), q(4, 4, 0));
        }
        return spec_k(Ea::Ciea(kw, false), p(2, 0, 4, 0), q(4, 4, 0), K_MOVEM, p(0, 0, 2, 0), q(3, 3, 0));
    }
    if (op & 0xffc0) == 0x4c00 {
        // MULU.L, MULS.L (maximum)
        return spec(Ea::Fiea(kl, false), p(2, 0, 44, 0), q(41, 43, 0));
    }
    if (op & 0xffc0) == 0x4c40 {
        // DIVS.L (maximum); the second entry is DIVU.L
        if mode == 0 {
            return spec_k(Ea::None, p(6, 0, 90, 0), q(88, 90, 0), K_DIVL, p(6, 0, 78, 0), q(76, 78, 0));
        }
        return spec_k(Ea::Fiea(kl, false), p(0, 0, 90, 0), q(88, 90, 0), K_DIVL, p(0, 0, 78, 0), q(76, 78, 0));
    }
    if (op & 0xffc0) == 0x40c0 || (op & 0xffc0) == 0x42c0 {
        // MOVE from SR, from CCR
        if mode == 0 {
            return spec(Ea::None, p(2, 0, 4, 0), q(1, 4, 0));
        }
        return xi(spec(Ea::Cea(kw), p(2, 0, 4, 1), q(5, 5, 1)));
    }
    if (op & 0xffc0) == 0x44c0 {
        // MOVE to CCR
        if mode == 0 {
            return spec(Ea::None, p(4, 0, 4, 0), q(4, 4, 0));
        }
        return xi(spec(Ea::Fea(kw), p(0, 0, 4, 0), q(4, 4, 0)));
    }
    if (op & 0xffc0) == 0x46c0 {
        // MOVE to SR
        return xi(spec(Ea::Fea(kw), p(0, 0, 8, 0), q(8, 8, 0)));
    }
    if (op & 0xffc0) == 0x4800 {
        // NBCD (memory: the tables give none; timed as a read-modify-write like NEG)
        if mode == 0 {
            return spec(Ea::None, p(0, 0, 6, 0), q(6, 6, 0));
        }
        return xi(spec(Ea::Fea(kw), p(0, 1, 5, 1), q(6, 6, 1)));
    }
    if (op & 0xffc0) == 0x4ac0 {
        // TAS
        if mode == 0 {
            return spec(Ea::None, p(4, 0, 4, 0), q(1, 4, 0));
        }
        return xi(spec(Ea::Cea(kw), p(3, 0, 12, 2), q(12, 12, 2)));
    }
    let sub = (op >> 8) & 0xf;
    match sub {
        // NEGX, NEG, NOT
        0x0 | 0x4 | 0x6 => {
            if regsrc {
                return spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0));
            }
            xi(spec(Ea::Fea(k), p(0, 1, 3, 1), q(3, 4, 1)))
        }
        // CLR
        0x2 => {
            if regsrc {
                return spec(Ea::None, p(2, 0, 2, 0), q(0, 2, 0));
            }
            xi(spec(Ea::Cea(k), p(0, 1, 3, 1), q(3, 4, 1)))
        }
        // TST
        0xa => {
            if mode == 0 {
                return spec(Ea::None, p(0, 0, 2, 0), q(0, 2, 0));
            }
            let _ = long;
            xi(spec(Ea::Fea(k), p(0, 0, 2, 0), q(0, 2, 0)))
        }
        _ => spec(Ea::None, p(0, 0, 4, 0), q(1, 4, 0)),
    }
}

/// One composite: CC, head, tail, operand bus cycles.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Entry {
    pub cc: u32,
    pub head: u32,
    pub tail: u32,
    pub m: u32,
}

fn ea30(ea: Ea) -> P {
    match ea {
        Ea::None => NONE30,
        Ea::Fea(k) => FEA30[k],
        Ea::Fiea(k, l) => FIEA30[k][l as usize],
        Ea::Cea(k) => CEA30[k],
        Ea::Ciea(k, l) => CIEA30[k][l as usize],
        Ea::Jea(k) => JEA30[k],
    }
}
fn ea20(ea: Ea) -> Q {
    match ea {
        Ea::None => NONE20,
        Ea::Fea(k) => FEA20[k],
        Ea::Fiea(k, l) => FIEA20[k][l as usize],
        Ea::Cea(k) => CEA20[k],
        Ea::Ciea(k, l) => CIEA20[k][l as usize],
        Ea::Jea(k) => JEA20[k],
    }
}
/// Whether the address part is one the tables time (the "%" rows of Dn and An are none).
fn has_ea(ea: Ea) -> bool {
    !matches!(ea, Ea::None) && ea30(ea).cc != 0
}

/// Equation (11-2) within one instruction: the address part, then the operation part.
fn join30(ea: Ea, op: P) -> Entry {
    if !has_ea(ea) {
        return Entry { cc: op.cc, head: op.h, tail: op.t, m: op.m };
    }
    let e = ea30(ea);
    let cc = (e.cc + op.cc).saturating_sub(op.h.min(e.t));
    let head = if e.plus { e.h + op.h } else { e.h };
    Entry { cc, head, tail: op.t, m: e.m + op.m }
}
/// The 68020: CC and BC add; the head is CC - BC; the tail is the 68030's, times 3/2.
fn join20(ea: Ea, op: Q, tail30: u32) -> Entry {
    let e = ea20(ea);
    let cc = e.cc + op.cc;
    let bc = e.bc + op.bc;
    Entry { cc, head: cc.saturating_sub(bc), tail: (3 * tail30).div_ceil(2), m: e.m + op.m }
}

/// The entries of an opcode on a processor: the main entry, the second (the kind's other case),
/// the kind, and whether its indexed operand's extension word is IRC. `full`: the class of that
/// operand when its extension word is the full format.
pub fn entries(cpu: Cpu020, op: u32, full: Option<usize>) -> (Entry, Entry, u32, bool) {
    let mut s = decode(op & 0xffff);
    if let Some(c) = full {
        if s.xirc {
            if let Some((src, dst)) = s.mv {
                let (src, dst) = if src == BRIEF { (c, dst) } else { (src, c) };
                s.ea = if matches!(s.ea, Ea::None) { Ea::None } else { Ea::Fea(src) };
                s.op30 = if (op >> 3) & 7 <= 1 { move30_reg(dst) } else { MOVE30[dst] };
                s.op20 = move20(src, dst);
                s.mv = Some((src, dst));
            } else {
                s.ea = match s.ea {
                    Ea::Fea(_) => Ea::Fea(c),
                    Ea::Cea(_) => Ea::Cea(c),
                    Ea::Jea(_) => Ea::Jea(c),
                    e => e,
                };
            }
        }
    }
    let m30 = join30(s.ea, s.op30);
    // MOVEM's second entry is the clocks per register alone
    let per_reg = |cc: u32| Entry { cc, head: 0, tail: 0, m: 0 };
    let a30 = if s.kind == K_MOVEM { per_reg(s.alt30.cc) } else { join30(s.ea, s.alt30) };
    match cpu {
        Cpu020::M68030 => (m30, a30, s.kind, s.xirc),
        Cpu020::M68020 => {
            let (m, a) = if s.mv.is_some() {
                let e = Entry { cc: s.op20.cc, head: s.op20.cc.saturating_sub(s.op20.bc), tail: (3 * m30.tail).div_ceil(2), m: s.op20.m };
                (e, e)
            } else {
                let a = if s.kind == K_MOVEM { per_reg(s.alt20.cc) } else { join20(s.ea, s.alt20, a30.tail) };
                (join20(s.ea, s.op20, m30.tail), a)
            };
            (m, a, s.kind, s.xirc)
        }
    }
}

// ---- the packed table ----------------------------------------------------------------------------

const CC_BITS: u32 = 10;
const HEAD_SHIFT: u32 = 10;
const TAIL_SHIFT: u32 = 16;
const KIND_SHIFT: u32 = 20;
const M_SHIFT: u32 = 24;
/// The entry's indexed operand takes its extension word from IRC.
const XIRC: u32 = 1 << 29;

fn pack(e: Entry, kind: u32, xirc: bool) -> u32 {
    debug_assert!(e.cc < 1 << CC_BITS && e.head < 64 && e.tail < 16 && e.m < 32);
    e.cc | (e.head.min(63) << HEAD_SHIFT) | (e.tail.min(15) << TAIL_SHIFT) | (kind << KIND_SHIFT) | (e.m.min(31) << M_SHIFT) | if xirc { XIRC } else { 0 }
}
#[inline(always)]
fn unpack(v: u32) -> Entry {
    Entry { cc: v & ((1 << CC_BITS) - 1), head: (v >> HEAD_SHIFT) & 63, tail: (v >> TAIL_SHIFT) & 15, m: (v >> M_SHIFT) & 31 }
}

/// The table of a processor: for each opcode its main and second entry, packed.
pub fn build_table(cpu: Cpu020) -> Vec<[u32; 2]> {
    let mut t = Vec::with_capacity(65536);
    for op in 0..65536u32 {
        let (m, a, kind, xirc) = entries(cpu, op, None);
        t.push([pack(m, kind, xirc), pack(a, kind, xirc)]);
    }
    t
}

static TABLE20: AtomicPtr<[u32; 2]> = AtomicPtr::new(core::ptr::null_mut());
static TABLE30: AtomicPtr<[u32; 2]> = AtomicPtr::new(core::ptr::null_mut());

/// The process's table of a processor, built once (like `cost040_shared`).
pub fn table_shared(cpu: Cpu020) -> &'static [[u32; 2]] {
    let slot = match cpu {
        Cpu020::M68020 => &TABLE20,
        Cpu020::M68030 => &TABLE30,
    };
    let p = slot.load(Ordering::Acquire);
    if !p.is_null() {
        // SAFETY: a non-null pointer was published by the store below from a leaked 65,536-entry box
        return unsafe { core::slice::from_raw_parts(p, 65536) };
    }
    let b: Box<[[u32; 2]]> = build_table(cpu).into_boxed_slice();
    let raw = Box::leak(b).as_mut_ptr();
    match slot.compare_exchange(core::ptr::null_mut(), raw, Ordering::AcqRel, Ordering::Acquire) {
        // SAFETY: as above
        Ok(_) => unsafe { core::slice::from_raw_parts(raw, 65536) },
        // another thread published first: its table is the same; ours stays leaked (once)
        // SAFETY: as above
        Err(q) => unsafe { core::slice::from_raw_parts(q, 65536) },
    }
}

// ---- the running model ---------------------------------------------------------------------------

/// What the core reports of one step to the model.
#[derive(Clone, Copy, Debug)]
pub struct StepFacts {
    pub op: u32,
    /// IRC at the start of the step: the first word after the opcode.
    pub ext: u32,
    /// PC at the start (the address after IRC) and at the end of the step.
    pub pc0: u32,
    pub pc1: u32,
    /// The instruction changed the flow of control.
    pub flow: bool,
    /// An instruction completed.
    pub retired: bool,
    /// An exception frame was pushed.
    pub frames: bool,
    /// The halted or stopped processor's idle step.
    pub idle: bool,
    /// DBcc's condition after the step.
    pub cond: bool,
    /// The count register of a register shift, read before the step.
    pub count: u32,
    /// Supervisor state after the step (the cache's tag carries it).
    pub sup: bool,
    pub cacr: u32,
    /// MOVEC to the CACR: the value written (the clear bits are not kept in the register).
    pub cacr_write: Option<u32>,
    pub caar: u32,
}

/// The model's state for one core: the table, the last tail, the instruction cache.
#[derive(Clone, Debug)]
pub struct Cost020 {
    pub cpu: Cpu020,
    table: &'static [[u32; 2]],
    opts: Timing020Options,
    /// Clocks of a bus cycle, wait states included.
    bus: u32,
    tail: u32,
    /// 68020: one tag per entry (64 long words); 68030: one tag per line (16 lines of 4 long words).
    tag: [u32; 64],
    /// 68020: 1 for a valid entry; 68030: a valid bit per long word of the line.
    valid: [u8; 64],
    /// The long word whose words the cache holding register has (no new fetch for its other word).
    last_l: u32,
    /// Instruction long words fetched and missed (statistics).
    pub fetches: u64,
    pub misses: u64,
}

const NO_LINE: u32 = 1;

impl Cost020 {
    pub fn new(cpu: Cpu020, opts: Timing020Options) -> Self {
        let base = match cpu {
            Cpu020::M68020 => 3,
            Cpu020::M68030 => 2,
        };
        Cost020 {
            cpu,
            table: table_shared(cpu),
            opts,
            bus: base + opts.wait,
            tail: 0,
            tag: [0; 64],
            valid: [0; 64],
            last_l: NO_LINE,
            fetches: 0,
            misses: 0,
        }
    }
    pub fn options(&self) -> Timing020Options {
        self.opts
    }
    /// Empties the instruction cache (reset, a CACR clear, a restore).
    pub fn clear(&mut self) {
        self.valid = [0; 64];
        self.last_l = NO_LINE;
        self.tail = 0;
    }
    fn clear_entry(&mut self, a: u32) {
        match self.cpu {
            Cpu020::M68020 => self.valid[((a >> 2) & 63) as usize] = 0,
            Cpu020::M68030 => {
                let line = ((a >> 4) & 15) as usize;
                self.valid[line] &= !(1u8 << ((a >> 2) & 3));
            }
        }
    }
    /// One instruction long word: whether the cache holds it (and fills it on a miss).
    fn lookup(&mut self, l: u32, sup: bool, cacr: u32) -> bool {
        let enabled = cacr & 1 != 0;
        let frozen = cacr & 2 != 0;
        let tag = (l >> 8) | if sup { 1 << 31 } else { 0 };
        self.fetches += 1;
        let hit = match self.cpu {
            Cpu020::M68020 => {
                let i = ((l >> 2) & 63) as usize;
                let hit = enabled && self.valid[i] != 0 && self.tag[i] == tag;
                if enabled && !hit && !frozen {
                    self.tag[i] = tag;
                    self.valid[i] = 1;
                }
                hit
            }
            Cpu020::M68030 => {
                let line = ((l >> 4) & 15) as usize;
                let bit = 1u8 << ((l >> 2) & 3);
                let hit = enabled && self.tag[line] == tag && self.valid[line] & bit != 0;
                if enabled && !hit && !frozen {
                    if self.tag[line] != tag {
                        self.tag[line] = tag;
                        self.valid[line] = 0;
                    }
                    self.valid[line] |= if self.opts.burst && cacr & 0x10 != 0 { 0xf } else { bit };
                }
                hit
            }
        };
        if !hit {
            self.misses += 1;
        }
        hit
    }

    /// The clocks of one step.
    pub fn charge(&mut self, f: &StepFacts) -> u32 {
        let ci = match self.cpu {
            Cpu020::M68020 => 0,
            Cpu020::M68030 => 1,
        };
        if let Some(v) = f.cacr_write {
            // CACR C/CI (bit 3) clears the cache, CE/CEI (bit 2) the entry CAAR selects
            if v & 8 != 0 {
                self.clear();
            } else if v & 4 != 0 {
                self.clear_entry(f.caar);
            }
        }
        if !f.retired {
            self.tail = 0;
            self.last_l = NO_LINE;
            return if f.frames {
                EXC_INT[ci]
            } else {
                4
            };
        }
        let pair = self.table[(f.op & 0xffff) as usize];
        let mut v = pair[0];
        let kind = (v >> KIND_SHIFT) & 15;
        let mut e;
        if v & XIRC != 0 && f.ext & 0x100 != 0 {
            let (m, a, _, _) = entries(self.cpu, f.op, Some(full_class(f.ext)));
            e = m;
            if kind != K_PLAIN && self.second(kind, f) {
                e = a;
            }
        } else {
            if kind != K_PLAIN && kind != K_MOVEM && self.second(kind, f) {
                v = pair[1];
            }
            e = unpack(v);
        }
        if kind == K_MOVEM {
            let n = crate::timing040::popcount(f.ext & 0xffff);
            e.cc += n * unpack(pair[1]).cc;
            e.m += n;
        }
        let mut cost = e.cc.saturating_sub(e.head.min(self.tail)) + e.m * self.opts.wait;
        self.tail = e.tail;
        if f.frames {
            // an exception taken by the instruction (TRAP, TRAPV, CHK, a divide by zero...)
            self.tail = 0;
            self.last_l = NO_LINE;
            return cost.max(EXC_TRAP[ci]);
        }
        // the instruction stream: long words new to the holding register
        let idle = cost.saturating_sub(e.m * self.bus);
        let mut seq = 0u32;
        let mut serial = 0u32;
        if f.flow {
            let a0 = f.pc1.wrapping_sub(4);
            for (i, a) in [a0, a0.wrapping_add(2)].into_iter().enumerate() {
                let l = a & !3;
                if l != self.last_l {
                    self.last_l = l;
                    if !self.lookup(l, f.sup, f.cacr) {
                        if i == 0 {
                            serial += self.bus;
                        } else {
                            seq += 1;
                        }
                    }
                }
            }
        } else {
            let n = (f.pc1.wrapping_sub(f.pc0) / 2).min(12);
            for w in 0..n {
                let l = f.pc0.wrapping_add(2 * w) & !3;
                if l != self.last_l {
                    self.last_l = l;
                    if !self.lookup(l, f.sup, f.cacr) {
                        seq += 1;
                    }
                }
            }
        }
        cost += serial + (seq * self.bus).saturating_sub(idle);
        cost
    }
    /// Whether the step takes the kind's second entry.
    fn second(&self, kind: u32, f: &StepFacts) -> bool {
        match kind {
            K_BCC => !f.flow,
            K_DBCC => !f.flow && !f.cond,
            K_SHIFT => {
                let size = [8, 16, 32, 32][((f.op >> 6) & 3) as usize];
                self.cpu == Cpu020::M68030 && (f.count & 63) > size
            }
            K_MOVEC => (f.ext & 0xfff) <= 2,
            K_DIVL => f.ext & 0x800 == 0,
            _ => false,
        }
    }
}
