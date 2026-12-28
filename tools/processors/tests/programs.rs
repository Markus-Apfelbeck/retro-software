// SPDX-License-Identifier: MIT
//! Short programs whose results and clocks can be worked out by hand: the clocks of the Z80 from Zilog's Z80 CPU User Manual (UM0080,
//! the "T states" of each instruction), those of the 6502 from MOS Technology's MCS6500 Programming Manual (January 1976, appendix B).
use processors::{mos6502, z80};

struct Ram(Vec<u8>);
impl Ram {
    fn with(at: usize, code: &[u8]) -> Ram {
        let mut m = vec![0; 65536];
        m[at..at + code.len()].copy_from_slice(code);
        Ram(m)
    }
}
impl z80::Z80Bus for Ram {
    fn read(&mut self, a: u16) -> u8 { self.0[a as usize] }
    fn write(&mut self, a: u16, v: u8) { self.0[a as usize] = v }
    fn input(&mut self, _: u16) -> u8 { 0xff }
    fn output(&mut self, _: u16, _: u8) {}
}
impl mos6502::Bus for Ram {
    fn read(&self, a: u16) -> u8 { self.0[a as usize] }
    fn write(&mut self, a: u16, v: u8) { self.0[a as usize] = v }
}

/// runs from address 0 until HALT
fn run_z80(m: &mut Ram) -> (z80::Z80, u32) {
    let (mut c, mut t) = (z80::Z80::new(), 0);
    while !c.halted { t += c.step(m) }
    (c, t)
}
/// runs from 0200h until `end`
fn run_6502(m: &mut Ram, end: u16) -> (mos6502::Cpu, u32) {
    let (mut c, mut t) = (mos6502::Cpu { pc: 0x200, s: 0xff, ..Default::default() }, 0);
    while c.pc != end { t += c.step(m) }
    (c, t)
}

#[test]
fn z80_sum_from_10_to_1() {
    // LD B,10 (7); XOR A (4); ADD A,B (4); DJNZ -3 (13, the last time 8); HALT (4)
    let (c, t) = run_z80(&mut Ram::with(0, &[0x06, 10, 0xaf, 0x80, 0x10, 0xfd, 0x76]));
    assert_eq!((c.a, t), (55, 7 + 4 + 10 * 4 + 9 * 13 + 8 + 4));
}

#[test]
fn z80_block_copy() {
    // LD HL,0100h; LD DE,0200h; LD BC,3 (10 each); LDIR (21, the last time 16); HALT (4)
    let mut m = Ram::with(0, &[0x21, 0x00, 0x01, 0x11, 0x00, 0x02, 0x01, 3, 0, 0xed, 0xb0, 0x76]);
    m.0[0x100..0x103].copy_from_slice(b"Z80");
    let (c, t) = run_z80(&mut m);
    assert_eq!(&m.0[0x200..0x204], b"Z80\0");
    assert_eq!((c.bc(), c.hl(), c.de(), t), (0, 0x103, 0x203, 30 + 21 + 21 + 16 + 4));
}

#[test]
fn mos6502_sum_from_10_to_1() {
    // LDX #10; LDA #0 (2 each); STX 10h (3); CLC (2); ADC 10h (3); DEX (2); BNE -8 (3, the last time 2)
    let (c, t) = run_6502(&mut Ram::with(0x200, &[0xa2, 10, 0xa9, 0, 0x86, 0x10, 0x18, 0x65, 0x10, 0xca, 0xd0, 0xf8]), 0x20c);
    assert_eq!((c.a, t), (55, 4 + 10 * 10 + 9 * 3 + 2));
}

#[test]
fn mos6502_call_and_page_crossing() {
    // JSR 0210h (6); at 0210h: LDX #1 (2); LDA 02FFh,X (4, and 1 for the next page); RTS (6)
    let mut m = Ram::with(0x200, &[0x20, 0x10, 0x02]);
    m.0[0x210..0x216].copy_from_slice(&[0xa2, 1, 0xbd, 0xff, 0x02, 0x60]);
    m.0[0x300] = 0x80;
    let (c, t) = run_6502(&mut m, 0x203);
    assert_eq!((c.a, c.s, c.p & 0x82, t), (0x80, 0xff, 0x80, 6 + 2 + 5 + 6));
}

#[test]
#[should_panic(expected = "instruction 00 at 0200")]
fn mos6502_refuses_brk() {
    run_6502(&mut Ram::with(0x200, &[0]), 0);
}
