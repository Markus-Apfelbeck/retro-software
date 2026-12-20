//! The Motorola 680x0 interpreter of the CalcSim project's emulators (chip-m68k), a pinned copy:
//! the 68000 with its prefetch queue and its clocks (MC68000UM section 8), the 68010, and the
//! 68020/68030/68040 integer cores with their fault model, the 68040's cost model and memory
//! system, the 68030 and 68040 MMUs, and the 68881/68882 and 68040 FPUs. The copy leaves out the
//! translator, the state snapshots and the test harnesses (NOTICE). `m68k-run` (src/main.rs) is
//! the program built on it.
#![cfg_attr(not(test), no_std)]
// The 68040's per-opcode step entry (timing040.rs) serves the translator, which this copy leaves out.
#![allow(dead_code)]

extern crate alloc;

pub mod big;
pub mod cpu;
pub mod family;
pub mod family_ops;
pub mod fpu;
pub mod fpu_conv;
pub mod fpu_exec;
pub mod fpu_trans;
pub mod guestram;
pub mod jit;
pub mod js;
pub mod m68010;
pub mod memsys040;
pub mod mmu;
pub mod ops;
pub mod spec040;
pub mod timing020;
pub mod timing040;

pub use cpu::{Acc, Bus, BusFault, CpuModel, M68k, Pins, R};
pub use family::{FamilyOptions, FamilyState};
