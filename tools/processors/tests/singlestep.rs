// SPDX-License-Identifier: MIT
//! The processors against the SingleStepTests, a public collection of single instructions with the registers and the memory before and
//! after (MIT licence; github.com/SingleStepTests/z80 and /65x02). The files are large and not part of this repository. Give their folders:
//!
//!     Z80_TESTS=z80/v1 MOS6502_TESTS=65x02/6502/v1 cargo test --release -- --nocapture
//!
//! Without a folder its test says so and ends.
use processors::{mos6502, z80};
use std::{collections::BTreeMap, path::PathBuf};

// ---------------------------------------------------------------- as much JSON as the files need

enum Json { Null, Number(u32), Text(String), List(Vec<Json>), Map(BTreeMap<String, Json>) }
impl Json {
    fn read(s: &[u8], i: &mut usize) -> Json {
        let skip = |i: &mut usize| while s[*i].is_ascii_whitespace() || s[*i] == b',' || s[*i] == b':' { *i += 1 };
        skip(i);
        match s[*i] {
            b'"' => {
                let from = *i + 1;
                *i = from + s[from..].iter().position(|&c| c == b'"').unwrap();
                *i += 1;
                Json::Text(String::from_utf8(s[from..*i - 1].to_vec()).unwrap())
            }
            b'[' => {
                let mut list = Vec::new();
                *i += 1;
                loop {
                    skip(i);
                    if s[*i] == b']' { *i += 1; return Json::List(list) }
                    list.push(Json::read(s, i));
                }
            }
            b'{' => {
                let mut map = BTreeMap::new();
                *i += 1;
                loop {
                    skip(i);
                    if s[*i] == b'}' { *i += 1; return Json::Map(map) }
                    let name = Json::read(s, i).text().to_string();
                    map.insert(name, Json::read(s, i));
                }
            }
            b'n' => { *i += 4; Json::Null }
            _ => {
                let from = *i;
                while s[*i].is_ascii_digit() { *i += 1 }
                Json::Number(std::str::from_utf8(&s[from..*i]).unwrap().parse().expect("a number"))
            }
        }
    }
    fn at(&self, name: &str) -> &Json { match self { Json::Map(m) => &m[name], _ => panic!("no {name}") } }
    fn has(&self, name: &str) -> bool { matches!(self, Json::Map(m) if m.contains_key(name)) }
    fn n(&self, name: &str) -> u32 { self.at(name).number() }
    fn number(&self) -> u32 { match self { Json::Number(n) => *n, Json::Null => 0, _ => panic!("not a number") } }
    fn text(&self) -> &str { match self { Json::Text(t) => t, _ => panic!("not a text") } }
    fn list(&self) -> &[Json] { match self { Json::List(l) => l, _ => panic!("not a list") } }
}

/// Every case of every file in the folder that the variable names; `check` says whether it ran one (true) or left it out.
fn every_case(variable: &str, mut check: impl FnMut(&Json) -> bool) {
    let Some(folder) = std::env::var_os(variable) else {
        println!("{variable} is not set: these tests did not run");
        return;
    };
    let mut files: Vec<PathBuf> = std::fs::read_dir(folder).unwrap().map(|f| f.unwrap().path()).collect();
    files.retain(|f| f.extension().is_some_and(|e| e == "json"));
    files.sort();
    let (mut ran, mut left_out) = (0, 0);
    for f in &files {
        for case in Json::read(&std::fs::read(f).unwrap(), &mut 0).list() {
            if check(case) { ran += 1 } else { left_out += 1 }
        }
    }
    println!("{variable}: {} files, {ran} cases equal, {left_out} left out", files.len());
    assert!(ran > 0, "no case ran");
}

fn load(memory: &mut [u8], state: &Json) {
    for cell in state.at("ram").list() { memory[cell.list()[0].number() as usize] = cell.list()[1].number() as u8 }
}
fn compare(memory: &[u8], state: &Json, name: &str) {
    for cell in state.at("ram").list() {
        let (a, v) = (cell.list()[0].number(), cell.list()[1].number() as u8);
        assert_eq!(memory[a as usize], v, "{name}: memory at {a:04x}");
    }
}

// ---------------------------------------------------------------- the Z80

/// The memory, the bytes that the case's IN instructions find, and what the processor did at its ports.
struct Machine { memory: Vec<u8>, inputs: Vec<u8>, ports: Vec<(u32, u32, bool)> }
impl z80::Z80Bus for Machine {
    fn read(&mut self, a: u16) -> u8 { self.memory[a as usize] }
    fn write(&mut self, a: u16, v: u8) { self.memory[a as usize] = v }
    fn input(&mut self, port: u16) -> u8 {
        let v = self.inputs.remove(0);
        self.ports.push((port as u32, v as u32, true));
        v
    }
    fn output(&mut self, port: u16, v: u8) { self.ports.push((port as u32, v as u32, false)) }
}
fn z80_state(s: &Json) -> z80::Z80State {
    let (b, w) = (|n: &str| s.n(n) as u8, |n: &str| s.n(n) as u16);
    z80::Z80State {
        a: b("a"), f: b("f"), b: b("b"), c: b("c"), d: b("d"), e: b("e"), h: b("h"), l: b("l"),
        af_: w("af_"), bc_: w("bc_"), de_: w("de_"), hl_: w("hl_"), ix: w("ix"), iy: w("iy"), sp: w("sp"), pc: w("pc"),
        i: b("i"), r: b("r"), wz: w("wz"), iff1: b("iff1") != 0, iff2: b("iff2") != 0, im: b("im"),
        halted: false, ei: b("ei") != 0, p: b("p") != 0, q: b("q"), nmi_pending: false,
    }
}

/// Registers with WZ and Q, memory, port traffic and T-states.
#[test]
fn z80() {
    let mut memory = vec![0; 65536];
    every_case("Z80_TESTS", |case| {
        let name = case.at("name").text();
        load(&mut memory, case.at("initial"));
        let ports: Vec<_> = if case.has("ports") {
            case.at("ports").list().iter().map(|p| { let p = p.list(); (p[0].number(), p[1].number(), p[2].text() == "r") }).collect()
        } else { Vec::new() };
        let inputs = ports.iter().filter(|p| p.2).map(|p| p.1 as u8).collect();
        let mut m = Machine { memory: std::mem::take(&mut memory), inputs, ports: Vec::new() };
        let mut cpu = z80::Z80::new();
        cpu.set_state(&z80_state(case.at("initial")));
        let clocks = cpu.step(&mut m);
        let end = z80::Z80State { halted: false, ..cpu.state() };
        assert_eq!(end, z80_state(case.at("final")), "{name}: registers");
        assert_eq!(m.ports, ports, "{name}: ports");
        assert_eq!(clocks as usize, case.at("cycles").list().len(), "{name}: T-states");
        compare(&m.memory, case.at("final"), name);
        memory = m.memory;
        true
    });
}

// ---------------------------------------------------------------- the 6502

struct Ram(Vec<u8>);
impl mos6502::Bus for Ram {
    fn read(&self, a: u16) -> u8 { self.0[a as usize] }
    fn write(&mut self, a: u16, v: u8) { self.0[a as usize] = v }
}
/// the instructions that mos6502.rs knows: the documented ones without BRK, RTI and SED, then LAX, SBX, ANC and the NOPs with an address
fn known(op: u8) -> bool {
    let documented = match op & 3 {
        0 => ![0x00, 0x40, 0xf8].contains(&op)
            && ![0x04, 0x0c, 0x14, 0x1c, 0x34, 0x3c, 0x44, 0x54, 0x5c, 0x64, 0x74, 0x7c, 0x80, 0x9c, 0xd4, 0xdc, 0xf4, 0xfc].contains(&op),
        1 => op != 0x89,
        2 => match op >> 2 & 7 { 0 => op == 0xa2, 4 => false, 6 => op == 0x9a || op == 0xba, 7 => op != 0x9e, _ => true },
        _ => false,
    };
    documented || [0xa3, 0xa7, 0xaf, 0xb3, 0xb7, 0xbf, 0xcb, 0x0b, 0x0c, 0x1c, 0x3c, 0x5c, 0x7c, 0xdc, 0xfc].contains(&op)
}

#[test]
fn mos6502_knows_163_instructions() {
    assert_eq!((0..=255).filter(|&op| known(op)).count(), 163);
}

/// Registers, memory and clocks. Cases with the decimal flag set are left out, before or after the instruction.
#[test]
fn mos6502() {
    const DECIMAL: u8 = 8;
    let mut m = Ram(vec![0; 65536]);
    every_case("MOS6502_TESTS", |case| {
        let (name, a, z) = (case.at("name").text(), case.at("initial"), case.at("final"));
        load(&mut m.0, a);
        let (pc, p) = (a.n("pc") as u16, a.n("p") as u8);
        if !known(m.0[pc as usize]) || (p | z.n("p") as u8) & DECIMAL != 0 && m.0[pc as usize] != 0xd8 { return false }
        let mut cpu = mos6502::Cpu { a: a.n("a") as u8, x: a.n("x") as u8, y: a.n("y") as u8, s: a.n("s") as u8, pc, p };
        let clocks = cpu.step(&mut m);
        // bits 4 and 5 of P exist only on the stack
        let end = [cpu.a, cpu.x, cpu.y, cpu.s, cpu.p & 0xcf].map(u32::from);
        assert_eq!(end, [z.n("a"), z.n("x"), z.n("y"), z.n("s"), z.n("p") & 0xcf], "{name}: registers");
        assert_eq!(cpu.pc as u32, z.n("pc"), "{name}: program counter");
        assert_eq!(clocks as usize, case.at("cycles").list().len(), "{name}: clocks");
        compare(&m.0, z, name);
        true
    });
}
