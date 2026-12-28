// SPDX-License-Identifier: MIT
//! Two processors with their clocks, for programs that test machine code: the Zilog Z80, complete, and the part of the MOS 6502 that the
//! chess engine LEO uses. Each file stands alone and can be copied into another program.
pub mod mos6502;
pub mod z80;
