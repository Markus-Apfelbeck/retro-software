//! Every documented Z80 instruction, assembled and compared with the bytes of an independent
//! generator: the instruction set enumerated from the opcode's bit fields (the x/y/z layout of the
//! Z80 CPU User Manual's tables), written here without the assembler's own tables.
use z80asm::{assemble, Options};

const R: [&str; 8] = ["B", "C", "D", "E", "H", "L", "(HL)", "A"];
const RP: [&str; 4] = ["BC", "DE", "HL", "SP"];
const RP2: [&str; 4] = ["BC", "DE", "HL", "AF"];
const CC: [&str; 8] = ["NZ", "Z", "NC", "C", "PO", "PE", "P", "M"];
const ALU: [&str; 8] = ["ADD A,", "ADC A,", "SUB ", "SBC A,", "AND ", "XOR ", "OR ", "CP "];
const ROT: [Option<&str>; 8] = [Some("RLC"), Some("RRC"), Some("RL"), Some("RR"), Some("SLA"), Some("SRA"), None, Some("SRL")];
const BLOCK: [(u8, &str); 16] = [
    (0xa0, "LDI"), (0xa1, "CPI"), (0xa2, "INI"), (0xa3, "OUTI"), (0xa8, "LDD"), (0xa9, "CPD"), (0xaa, "IND"), (0xab, "OUTD"),
    (0xb0, "LDIR"), (0xb1, "CPIR"), (0xb2, "INIR"), (0xb3, "OTIR"), (0xb8, "LDDR"), (0xb9, "CPDR"), (0xba, "INDR"), (0xbb, "OTDR"),
];
const ORG: i64 = 0x4000;
const N: u8 = 0x5a;
const NN: u16 = 0xbeef;
const D: i8 = -3;
const E: u8 = 0x21;

#[derive(Clone, Copy, PartialEq)]
enum Opd {
    None,
    N,
    NN,
    E,
}

fn base(op: u8) -> Option<(String, Opd)> {
    let (x, y, z) = (op >> 6, (op >> 3) & 7, op & 7);
    let (p, q) = ((y >> 1) as usize, y & 1);
    let y = y as usize;
    let t = |s: &str, o: Opd| Some((s.to_string(), o));
    if x == 0 {
        return match z {
            0 => match y {
                0 => t("NOP", Opd::None),
                1 => t("EX AF,AF'", Opd::None),
                2 => t("DJNZ e", Opd::E),
                3 => t("JR e", Opd::E),
                _ => t(&format!("JR {},e", CC[y - 4]), Opd::E),
            },
            1 => {
                if q == 0 {
                    t(&format!("LD {},nn", RP[p]), Opd::NN)
                } else {
                    t(&format!("ADD HL,{}", RP[p]), Opd::None)
                }
            }
            2 => {
                if q == 0 {
                    [t("LD (BC),A", Opd::None), t("LD (DE),A", Opd::None), t("LD (nn),HL", Opd::NN), t("LD (nn),A", Opd::NN)][p].clone()
                } else {
                    [t("LD A,(BC)", Opd::None), t("LD A,(DE)", Opd::None), t("LD HL,(nn)", Opd::NN), t("LD A,(nn)", Opd::NN)][p].clone()
                }
            }
            3 => t(&format!("{} {}", if q == 0 { "INC" } else { "DEC" }, RP[p]), Opd::None),
            4 => t(&format!("INC {}", R[y]), Opd::None),
            5 => t(&format!("DEC {}", R[y]), Opd::None),
            6 => t(&format!("LD {},n", R[y]), Opd::N),
            _ => t(["RLCA", "RRCA", "RLA", "RRA", "DAA", "CPL", "SCF", "CCF"][y], Opd::None),
        };
    }
    if x == 1 {
        return if op == 0x76 { t("HALT", Opd::None) } else { t(&format!("LD {},{}", R[y], R[z as usize]), Opd::None) };
    }
    if x == 2 {
        return t(&format!("{}{}", ALU[y], R[z as usize]), Opd::None);
    }
    match z {
        0 => t(&format!("RET {}", CC[y]), Opd::None),
        1 => {
            if q == 0 {
                t(&format!("POP {}", RP2[p]), Opd::None)
            } else {
                t(["RET", "EXX", "JP (HL)", "LD SP,HL"][p], Opd::None)
            }
        }
        2 => t(&format!("JP {},nn", CC[y]), Opd::NN),
        3 => match y {
            0 => t("JP nn", Opd::NN),
            1 => None,
            2 => t("OUT (n),A", Opd::N),
            3 => t("IN A,(n)", Opd::N),
            _ => t(["EX (SP),HL", "EX DE,HL", "DI", "EI"][y - 4], Opd::None),
        },
        4 => t(&format!("CALL {},nn", CC[y]), Opd::NN),
        5 => {
            if q == 0 {
                t(&format!("PUSH {}", RP2[p]), Opd::None)
            } else if p == 0 {
                t("CALL nn", Opd::NN)
            } else {
                None
            }
        }
        6 => t(&format!("{}n", ALU[y]), Opd::N),
        _ => t(&format!("RST {}", y * 8), Opd::None),
    }
}

/// Replaces a whole word `w` (not part of a longer name) once.
fn replace_word(s: &str, w: &str, by: &str) -> String {
    let b = s.as_bytes();
    let mut i = 0;
    while let Some(k) = s[i..].find(w) {
        let at = i + k;
        let before = at == 0 || !(b[at - 1] as char).is_ascii_alphanumeric();
        let after = at + w.len() >= b.len() || !(b[at + w.len()] as char).is_ascii_alphanumeric();
        if before && after {
            return format!("{}{}{}", &s[..at], by, &s[at + w.len()..]);
        }
        i = at + 1;
    }
    s.to_string()
}

fn fill(text: &str, opd: Opd, at: i64, len: i64) -> (String, Vec<u8>) {
    match opd {
        Opd::N => (replace_word(text, "n", &N.to_string()), vec![N]),
        Opd::NN => (text.replacen("nn", &format!("0{:x}h", NN), 1), vec![(NN & 0xff) as u8, (NN >> 8) as u8]),
        Opd::E => (format!("{}{}", &text[..text.len() - 1], at + len + E as i64), vec![E]),
        Opd::None => (text.to_string(), vec![]),
    }
}

fn all_forms() -> Vec<(Vec<u8>, String)> {
    let mut out: Vec<(Vec<u8>, String)> = Vec::new();
    let mut at = ORG;
    let mut add = |bytes: Vec<u8>, text: String, at: &mut i64| {
        *at += bytes.len() as i64;
        out.push((bytes, text));
    };
    for op in 0..=255u8 {
        let Some((text, o)) = base(op) else { continue };
        let len = 1 + match o {
            Opd::NN => 2,
            Opd::None => 0,
            _ => 1,
        };
        let (t, tail) = fill(&text, o, at, len);
        let mut b = vec![op];
        b.extend(tail);
        add(b, t, &mut at);
    }
    for op in 0..=255u8 {
        let (x, y, z) = (op >> 6, ((op >> 3) & 7) as usize, (op & 7) as usize);
        if x == 0 && ROT[y].is_none() {
            continue;
        }
        let t = if x == 0 { format!("{} {}", ROT[y].unwrap(), R[z]) } else { format!("{} {},{}", ["", "BIT", "RES", "SET"][x as usize], y, R[z]) };
        add(vec![0xcb, op], t, &mut at);
    }
    for op in 0x40..0x80u8 {
        let (y, z) = (((op >> 3) & 7) as usize, op & 7);
        let (p, q) = (y >> 1, y & 1);
        if z == 0 && y != 6 {
            add(vec![0xed, op], format!("IN {},(C)", R[y]), &mut at);
        }
        if z == 1 && y != 6 {
            add(vec![0xed, op], format!("OUT (C),{}", R[y]), &mut at);
        }
        if z == 2 {
            add(vec![0xed, op], format!("{} HL,{}", if q == 0 { "SBC" } else { "ADC" }, RP[p]), &mut at);
        }
        if z == 3 && p != 2 {
            let t = if q == 0 { format!("LD (0{:x}h),{}", NN, RP[p]) } else { format!("LD {},(0{:x}h)", RP[p], NN) };
            add(vec![0xed, op, (NN & 0xff) as u8, (NN >> 8) as u8], t, &mut at);
        }
        match op {
            0x44 => add(vec![0xed, op], "NEG".into(), &mut at),
            0x45 => add(vec![0xed, op], "RETN".into(), &mut at),
            0x4d => add(vec![0xed, op], "RETI".into(), &mut at),
            0x46 => add(vec![0xed, op], "IM 0".into(), &mut at),
            0x56 => add(vec![0xed, op], "IM 1".into(), &mut at),
            0x5e => add(vec![0xed, op], "IM 2".into(), &mut at),
            _ => {}
        }
        if z == 7 && y < 6 {
            add(vec![0xed, op], ["LD I,A", "LD R,A", "LD A,I", "LD A,R", "RRD", "RLD"][y].into(), &mut at);
        }
    }
    for (op, name) in BLOCK {
        add(vec![0xed, op], name.into(), &mut at);
    }
    for (pfx, ir) in [(0xddu8, "IX"), (0xfd, "IY")] {
        let disp = format!("({ir}{D})");
        for op in 0..=255u8 {
            let Some((text, o)) = base(op) else { continue };
            if !text.contains("HL") || text == "EX DE,HL" {
                continue;
            }
            let mem = text.contains("(HL)") && text != "JP (HL)";
            let len = 2 + mem as i64 + match o {
                Opd::NN => 2,
                Opd::None => 0,
                _ => 1,
            };
            let (t, tail) = fill(&text, o, at, len);
            let mut b = vec![pfx, op];
            if mem {
                b.push(D as u8);
            }
            b.extend(tail);
            let t = if mem { t.replacen("(HL)", &disp, 1) } else { t.replace("HL", ir) };
            add(b, t, &mut at);
        }
        for op in 0..=255u8 {
            let (x, y, z) = (op >> 6, ((op >> 3) & 7) as usize, op & 7);
            if z != 6 || (x == 0 && ROT[y].is_none()) {
                continue;
            }
            let t = if x == 0 { format!("{} {}", ROT[y].unwrap(), disp) } else { format!("{} {},{}", ["", "BIT", "RES", "SET"][x as usize], y, disp) };
            add(vec![pfx, 0xcb, D as u8, op], t, &mut at);
        }
    }
    out
}

fn asm(src: &str) -> Result<Vec<u8>, String> {
    assemble(src, &Options::default()).map(|r| r.bytes).map_err(|e| e.to_string())
}

#[test]
fn has_the_documented_number_of_forms() {
    let f = all_forms();
    let count = |p: &dyn Fn(&Vec<u8>) -> bool| f.iter().filter(|x| p(&x.0)).count();
    assert_eq!(count(&|b| ![0xcb, 0xed, 0xdd, 0xfd].contains(&b[0])), 252);
    assert_eq!(count(&|b| b[0] == 0xcb), 248);
    assert_eq!(count(&|b| b[0] == 0xed), 56);
    assert_eq!(count(&|b| b[0] == 0xdd), 70);
    assert_eq!(count(&|b| b[0] == 0xfd), 70);
    assert_eq!(f.len(), 696);
}

#[test]
fn assembles_every_form_one_by_one() {
    let mut at = ORG;
    let mut wrong = Vec::new();
    for (bytes, text) in all_forms() {
        match asm(&format!(" ORG {at}\n {text}\n")) {
            Ok(got) if got == bytes => {}
            Ok(got) => wrong.push(format!("{text}: {got:02x?} instead of {bytes:02x?}")),
            Err(e) => wrong.push(format!("{text}: {e}")),
        }
        at += bytes.len() as i64;
    }
    assert!(wrong.is_empty(), "{wrong:#?}");
}

#[test]
fn assembles_all_as_one_program_in_lower_case() {
    let f = all_forms();
    let src = format!(" org {ORG}\n{}\n", f.iter().map(|x| format!(" {}", x.1.to_lowercase())).collect::<Vec<_>>().join("\n"));
    let want: Vec<u8> = f.iter().flat_map(|x| x.0.clone()).collect();
    assert_eq!(asm(&src).unwrap(), want);
}

#[test]
fn short_spellings_of_the_accumulator_operations() {
    assert_eq!(
        asm(" SUB A,B\n AND A,5\n CP A,(HL)\n ADD B\n ADC 1\n SBC (IX+2)\n JP (IX)\n JP (IY)\n").unwrap(),
        vec![0x90, 0xe6, 5, 0xbe, 0x80, 0xce, 1, 0xdd, 0x9e, 2, 0xdd, 0xe9, 0xfd, 0xe9]
    );
}

#[test]
fn refuses_forms_that_do_not_exist() {
    for text in [
        "LD (HL),(HL)", "LD (IX+1),(IY+1)", "LD (IX+1),(HL)", "LD BC,DE", "LD (BC),B", "LD B,(DE)", "LD I,B", "LD SP,BC", "LD IX,IY",
        "IN (HL),(C)", "OUT (C),(HL)", "OUT (C),5", "IN B,(5)", "ADD IX,HL", "ADD IX,IY", "ADD HL,IX", "ADC IX,BC", "SUB HL,DE", "ADD B,C",
        "JR PO,$", "JR M,$", "JP (BC)", "JP (IX+1)", "EX DE,IX", "EX AF,BC", "PUSH SP", "POP AF'", "INC AF", "RLC BC", "BIT 8,A", "SET -1,B",
        "RST 1", "RST 64", "IM 3", "RET HL", "CALL (HL)", "DJNZ NZ,$", "NOP 1", "LD A", "SLL B", "LD IXH,1", "INC (BC)", "PUSH 5", "LD (5),6",
    ] {
        assert!(asm(&format!(" {text}\n")).is_err(), "{text} was taken");
    }
}

#[test]
fn checks_the_range_of_what_it_stores() {
    assert!(asm(" LD A,256\n").unwrap_err().contains("byte"));
    assert_eq!(asm(" LD A,-1\n LD A,255\n").unwrap(), vec![0x3e, 0xff, 0x3e, 0xff]);
    assert!(asm(" LD HL,65536\n").unwrap_err().contains("word"));
    assert!(asm(" LD A,(IX+128)\n").unwrap_err().contains("displacement"));
    assert_eq!(asm(" LD A,(IX-128)\n LD A,(IY+127)\n").unwrap(), vec![0xdd, 0x7e, 0x80, 0xfd, 0x7e, 0x7f]);
    assert!(asm(" ORG 100h\n JR 100h+2+128\n").unwrap_err().contains("relative"));
    assert!(asm(" ORG 100h\n DJNZ 100h+2-129\n").unwrap_err().contains("relative"));
    assert_eq!(asm(" ORG 100h\n JR 100h+2+127\n JR 102h+2-128\n").unwrap(), vec![0x18, 0x7f, 0x18, 0x80]);
}

#[test]
fn r800_multiplies_under_cpu_r800_only() {
    let src = " CPU R800\n MULUB A,B\n MULUB A,C\n MULUB A,D\n MULUB A,E\n MULUW HL,BC\n MULUW HL,SP\n";
    assert_eq!(asm(src).unwrap(), vec![0xed, 0xc1, 0xed, 0xc9, 0xed, 0xd1, 0xed, 0xd9, 0xed, 0xc3, 0xed, 0xf3]);
    assert!(asm(" MULUB A,B\n").unwrap_err().contains("CPU R800"));
    assert!(asm(" CPU R800\n CPU Z80\n MULUW HL,BC\n").is_err());
    for text in ["MULUB A,H", "MULUB A,L", "MULUB A,A", "MULUB B,C", "MULUW HL,DE", "MULUW HL,HL", "MULUW DE,BC", "MULUB A,(HL)"] {
        assert!(asm(&format!(" CPU R800\n {text}\n")).is_err(), "{text} was taken");
    }
}

/// Writes the all-forms program for the cross-check corpus (`xcheck/corpus/forms.asm`):
/// `cargo test --test encode -- --ignored write_forms_corpus` with CORPUS_OUT set.
#[test]
#[ignore]
fn write_forms_corpus() {
    let path = std::env::var("CORPUS_OUT").expect("CORPUS_OUT");
    let f = all_forms();
    let src = format!("; every documented Z80 instruction form (generated by tests/encode.rs)\n org {ORG}\n{}\n", f.iter().map(|x| format!(" {}", x.1)).collect::<Vec<_>>().join("\n"));
    std::fs::write(path, src).unwrap();
}
