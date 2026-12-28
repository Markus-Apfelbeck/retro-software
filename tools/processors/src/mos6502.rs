// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Markus Apfelbeck (the text of the licence: ../LICENSE)
//! The 6502 processor with its clocks, as far as the machine code of LEO, the 6502 chess engine, needs it: the documented instructions
//! without BRK, RTI, SED and decimal arithmetic, and four kinds that the maker did not document but every NMOS 6502 has: LAX, SBX, ANC
//! and the NOPs that take a two-byte address. These are 163 of the 256 instruction codes; any other stops the program with a message.
//!
//! [`Cpu::step`] executes one instruction and returns its clocks. The reads and writes that the real processor makes besides (the first
//! write of INC, the read at the wrong page) are not made, so a machine whose registers react to them needs another model.
//! No interrupts. Where the knowledge comes from: ../README.md.

/// What the processor needs from the machine: its 64 KB as the 6502 sees them.
pub trait Bus {
    fn read(&self, a: u16) -> u8;
    fn write(&mut self, a: u16, v: u8);
}
/// The registers; `p` holds the flags N V - - D I Z C from bit 7 down.
#[derive(Default)]
pub struct Cpu { pub a: u8, pub x: u8, pub y: u8, pub s: u8, pub pc: u16, pub p: u8 }
const C: u8 = 1; const Z: u8 = 2; const I: u8 = 4; const D: u8 = 8; const V: u8 = 0x40; const N: u8 = 0x80;

impl Cpu {
    fn flag(&mut self, f: u8, on: bool) { if on { self.p |= f } else { self.p &= !f } }
    fn nz(&mut self, v: u8) -> u8 { self.flag(Z, v == 0); self.flag(N, v & 0x80 != 0); v }
    fn next(&mut self, m: &impl Bus) -> u8 { let v = m.read(self.pc); self.pc = self.pc.wrapping_add(1); v }
    fn next2(&mut self, m: &impl Bus) -> u16 { let l = self.next(m) as u16; l | (self.next(m) as u16) << 8 }
    fn zp2(m: &impl Bus, z: u8) -> u16 { m.read(z as u16) as u16 | (m.read(z.wrapping_add(1) as u16) as u16) << 8 }
    fn push(&mut self, m: &mut impl Bus, v: u8) { m.write(0x100 | self.s as u16, v); self.s = self.s.wrapping_sub(1); }
    fn pop(&mut self, m: &impl Bus) -> u8 { self.s = self.s.wrapping_add(1); m.read(0x100 | self.s as u16) }
    fn compare(&mut self, r: u8, v: u8) { self.flag(C, r >= v); self.nz(r.wrapping_sub(v)); }
    fn add(&mut self, v: u8) {
        let t = self.a as u16 + v as u16 + (self.p & C) as u16;
        self.flag(C, t > 255);
        self.flag(V, !(self.a ^ v) & (self.a ^ t as u8) & 0x80 != 0);
        self.a = self.nz(t as u8);
    }
    /// the operand's address by bits 2 to 4 of the instruction, the clocks of a read, and whether a page was crossed
    fn address(&mut self, m: &impl Bus, mode: u8, index: u8) -> (u16, u32, bool) {
        let far = |b: u16, i: u8| { let a = b.wrapping_add(i as u16); (a, 4, a >> 8 != b >> 8) };
        match mode {
            1 => (self.next(m) as u16, 3, false),
            3 => (self.next2(m), 4, false),
            5 => (self.next(m).wrapping_add(index) as u16, 4, false),
            _ => { let b = self.next2(m); far(b, index) }
        }
    }
    /// one instruction; its clocks
    pub fn step(&mut self, m: &mut impl Bus) -> u32 {
        let at = self.pc;
        let op = self.next(m);
        let (row, mode) = (op >> 5, op >> 2 & 7);
        match op {
            0x20 => { let t = self.next2(m); let r = self.pc.wrapping_sub(1); self.push(m, (r >> 8) as u8); self.push(m, r as u8); self.pc = t; 6 }
            0x60 => { let l = self.pop(m) as u16; self.pc = (l | (self.pop(m) as u16) << 8).wrapping_add(1); 6 }
            0x4c => { self.pc = self.next2(m); 3 }
            0x6c => { let a = self.next2(m); self.pc = m.read(a) as u16 | (m.read(a & 0xff00 | a.wrapping_add(1) & 0xff) as u16) << 8; 5 }
            0x08 => { self.push(m, self.p | 0x30); 3 }
            0x28 => { self.p = self.pop(m) & 0xcf; assert!(self.p & D == 0, "decimal arithmetic at {at:04x}"); 4 }
            0x48 => { self.push(m, self.a); 3 }
            0x68 => { let v = self.pop(m); self.a = self.nz(v); 4 }
            0x88 => { self.y = self.nz(self.y.wrapping_sub(1)); 2 }
            0xc8 => { self.y = self.nz(self.y.wrapping_add(1)); 2 }
            0xca => { self.x = self.nz(self.x.wrapping_sub(1)); 2 }
            0xe8 => { self.x = self.nz(self.x.wrapping_add(1)); 2 }
            0x8a => { self.a = self.nz(self.x); 2 }
            0x98 => { self.a = self.nz(self.y); 2 }
            0xa8 => { self.y = self.nz(self.a); 2 }
            0xaa => { self.x = self.nz(self.a); 2 }
            0xba => { self.x = self.nz(self.s); 2 }
            0x9a => { self.s = self.x; 2 }
            0xea => 2,
            0x18 | 0x38 => { self.flag(C, op & 0x20 != 0); 2 }
            0x58 | 0x78 => { self.flag(I, op & 0x20 != 0); 2 }
            0xb8 => { self.flag(V, false); 2 }
            0xd8 => { self.flag(D, false); 2 }
            _ if op & 0x1f == 0x10 => {     // the branches: N, V, C, Z, clear or set
                let d = self.next(m) as i8;
                if (self.p & [N, V, C, Z][row as usize >> 1] != 0) != (row & 1 == 1) { return 2; }
                let from = self.pc;
                self.pc = from.wrapping_add(d as u16);
                3 + (self.pc >> 8 != from >> 8) as u32
            }
            _ if op & 3 == 1 && op != 0x89 => {     // ORA AND EOR ADC STA LDA CMP SBC
                let (a, t, over) = match mode {
                    0 => { let z = self.next(m).wrapping_add(self.x); (Self::zp2(m, z), 6, false) }
                    2 => { self.pc = self.pc.wrapping_add(1); (self.pc.wrapping_sub(1), 2, false) }
                    4 => { let z = self.next(m); let b = Self::zp2(m, z); let a = b.wrapping_add(self.y as u16); (a, 5, a >> 8 != b >> 8) }
                    6 => self.address(m, 7, self.y),
                    _ => self.address(m, mode, self.x),
                };
                if row == 4 { m.write(a, self.a); return t + (mode == 4 || mode >= 6) as u32; }
                let v = m.read(a);
                match row {
                    0 => self.a = self.nz(self.a | v),
                    1 => self.a = self.nz(self.a & v),
                    2 => self.a = self.nz(self.a ^ v),
                    3 => self.add(v),
                    5 => self.a = self.nz(v),
                    6 => self.compare(self.a, v),
                    _ => self.add(!v),
                }
                t + over as u32
            }
            0x0a | 0x2a | 0x4a | 0x6a => { self.a = self.shift(row, self.a); 2 }
            0xa2 => { let v = self.next(m); self.x = self.nz(v); 2 }
            _ if op & 3 == 2 && mode & 1 == 1 && op != 0x9e => {    // ASL ROL LSR ROR STX LDX DEC INC
                let (a, t, over) = self.address(m, mode, if row == 4 || row == 5 { self.y } else { self.x });
                if row == 4 { m.write(a, self.x); return t; }
                let v = m.read(a);
                if row == 5 { self.x = self.nz(v); return t + over as u32; }
                let v = match row { 6 => self.nz(v.wrapping_sub(1)), 7 => self.nz(v.wrapping_add(1)), _ => self.shift(row, v) };
                m.write(a, v);
                t + 2 + (mode == 7) as u32
            }
            0xa0 | 0xc0 | 0xe0 => {
                let v = self.next(m);
                match row { 5 => self.y = self.nz(v), 6 => self.compare(self.y, v), _ => self.compare(self.x, v) }
                2
            }
            0x24 | 0x2c | 0x84 | 0x8c | 0x94 | 0xa4 | 0xac | 0xb4 | 0xbc | 0xc4 | 0xcc | 0xe4 | 0xec => {      // BIT STY LDY CPY CPX
                let (a, t, over) = self.address(m, mode, self.x);
                if row == 4 { m.write(a, self.y); return t; }
                let v = m.read(a);
                match row {
                    1 => { self.flag(Z, self.a & v == 0); self.p = self.p & 0x3f | v & 0xc0; }
                    5 => self.y = self.nz(v),
                    6 => self.compare(self.y, v),
                    _ => self.compare(self.x, v),
                }
                t + over as u32
            }
            0xa3 | 0xa7 | 0xaf | 0xb3 | 0xb7 | 0xbf => {        // LAX: A and X
                let (a, t, over) = match mode {
                    0 => { let z = self.next(m).wrapping_add(self.x); (Self::zp2(m, z), 6, false) }
                    4 => { let z = self.next(m); let b = Self::zp2(m, z); let a = b.wrapping_add(self.y as u16); (a, 5, a >> 8 != b >> 8) }
                    _ => self.address(m, mode, self.y),
                };
                self.a = self.nz(m.read(a));
                self.x = self.a;
                t + over as u32
            }
            0xcb => { let v = self.next(m); let r = self.a & self.x; self.compare(r, v); self.x = r.wrapping_sub(v); 2 }     // SBX
            0x0b => { let v = self.next(m); self.a = self.nz(self.a & v); self.flag(C, self.a & 0x80 != 0); 2 }     // ANC
            0x0c | 0x1c | 0x3c | 0x5c | 0x7c | 0xdc | 0xfc => { let (_, t, over) = self.address(m, mode, self.x); t + over as u32 }
            _ => panic!("instruction {op:02x} at {at:04x} is not one that LEO uses"),
        }
    }
    fn shift(&mut self, row: u8, v: u8) -> u8 {
        let c = self.p & C;
        self.flag(C, v & if row < 2 { 0x80 } else { 1 } != 0);
        self.nz(match row { 0 => v << 1, 1 => v << 1 | c, 2 => v >> 1, _ => v >> 1 | c << 7 })
    }
}
