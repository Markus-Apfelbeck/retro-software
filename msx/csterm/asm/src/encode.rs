//! The instruction encoder: one mnemonic and its parsed operands to bytes. Zilog's documented
//! instruction set (Z80 CPU User Manual, UM0080) and, under `CPU R800`, the R800's two multiply
//! instructions (MSX turbo R Technical Handbook, appendix A.8: `MULUB A,r` = ED 11rrr001 for
//! r = B, C, D, E; `MULUW HL,ss` = ED 11ss0011 for ss = BC, SP; the handbook guarantees no other
//! operands, so no others are taken). No undocumented opcodes, so that what it assembles runs on
//! every Z80.

use crate::expr::{parse_expr, Expr};

#[derive(Clone, Debug)]
pub enum Operand {
    Reg(&'static str),
    Cond(&'static str),
    /// (BC) (DE) (HL) (SP) (C)
    Ind(&'static str),
    /// (IX+d) or (IY+d); the prefix is DDh or FDh.
    Idx(u8, Expr),
    Mem(Expr),
    Imm(Expr),
}

/// How an expression's value is stored.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Kind {
    /// one byte
    B,
    /// a word, low byte first
    W,
    /// a signed index displacement
    D,
    /// a relative jump target
    Rel,
}

#[derive(Clone, Debug)]
pub enum Item {
    Byte(u8),
    Val(Expr, Kind),
}

const REGS: [&str; 17] = ["A", "B", "C", "D", "E", "H", "L", "I", "R", "BC", "DE", "HL", "SP", "AF", "AF'", "IX", "IY"];
const CONDS: [&str; 8] = ["NZ", "Z", "NC", "C", "PO", "PE", "P", "M"];

fn r8_code(n: &str) -> Option<u8> {
    Some(match n {
        "B" => 0,
        "C" => 1,
        "D" => 2,
        "E" => 3,
        "H" => 4,
        "L" => 5,
        "A" => 7,
        _ => return None,
    })
}
fn rp(n: &str) -> Option<u8> {
    Some(match n {
        "BC" => 0,
        "DE" => 1,
        "HL" => 2,
        "SP" => 3,
        _ => return None,
    })
}
fn rp2(n: &str) -> Option<u8> {
    Some(match n {
        "BC" => 0,
        "DE" => 1,
        "HL" => 2,
        "AF" => 3,
        _ => return None,
    })
}
fn idx(n: &str) -> Option<u8> {
    Some(match n {
        "IX" => 0xdd,
        "IY" => 0xfd,
        _ => return None,
    })
}
fn alu(n: &str) -> Option<u8> {
    Some(match n {
        "ADD" => 0,
        "ADC" => 1,
        "SUB" => 2,
        "SBC" => 3,
        "AND" => 4,
        "XOR" => 5,
        "OR" => 6,
        "CP" => 7,
        _ => return None,
    })
}
fn rot(n: &str) -> Option<u8> {
    Some(match n {
        "RLC" => 0,
        "RRC" => 1,
        "RL" => 2,
        "RR" => 3,
        "SLA" => 4,
        "SRA" => 5,
        "SRL" => 7,
        _ => return None,
    })
}
fn bitop(n: &str) -> Option<u8> {
    Some(match n {
        "BIT" => 0x40,
        "RES" => 0x80,
        "SET" => 0xc0,
        _ => return None,
    })
}
fn plain(n: &str) -> Option<&'static [u8]> {
    Some(match n {
        "NOP" => &[0x00],
        "RLCA" => &[0x07],
        "RRCA" => &[0x0f],
        "RLA" => &[0x17],
        "RRA" => &[0x1f],
        "DAA" => &[0x27],
        "CPL" => &[0x2f],
        "SCF" => &[0x37],
        "CCF" => &[0x3f],
        "HALT" => &[0x76],
        "EXX" => &[0xd9],
        "DI" => &[0xf3],
        "EI" => &[0xfb],
        "NEG" => &[0xed, 0x44],
        "RETN" => &[0xed, 0x45],
        "RETI" => &[0xed, 0x4d],
        "RRD" => &[0xed, 0x67],
        "RLD" => &[0xed, 0x6f],
        "LDI" => &[0xed, 0xa0],
        "CPI" => &[0xed, 0xa1],
        "INI" => &[0xed, 0xa2],
        "OUTI" => &[0xed, 0xa3],
        "LDD" => &[0xed, 0xa8],
        "CPD" => &[0xed, 0xa9],
        "IND" => &[0xed, 0xaa],
        "OUTD" => &[0xed, 0xab],
        "LDIR" => &[0xed, 0xb0],
        "CPIR" => &[0xed, 0xb1],
        "INIR" => &[0xed, 0xb2],
        "OTIR" => &[0xed, 0xb3],
        "LDDR" => &[0xed, 0xb8],
        "CPDR" => &[0xed, 0xb9],
        "INDR" => &[0xed, 0xba],
        "OTDR" => &[0xed, 0xbb],
        _ => return None,
    })
}

const OTHERS: [&str; 19] = ["LD", "PUSH", "POP", "EX", "INC", "DEC", "JP", "JR", "DJNZ", "CALL", "RET", "RST", "IN", "OUT", "IM", "MULUB", "MULUW", "", ""];

/// Is this word (upper case) a mnemonic?
pub fn is_mnemonic(up: &str) -> bool {
    !up.is_empty() && (plain(up).is_some() || alu(up).is_some() || rot(up).is_some() || bitop(up).is_some() || OTHERS.contains(&up))
}

/// The index of the parenthesis that closes the one at `s[0]`, or `None`. Quotes are skipped.
fn closing(s: &[char]) -> Option<usize> {
    let mut depth = 0i32;
    let mut i = 0;
    while i < s.len() {
        let c = s[i];
        if c == '\'' || c == '"' {
            let j = s[i + 1..].iter().position(|x| *x == c)? + i + 1;
            i = j;
        } else if c == '(' {
            depth += 1;
        } else if c == ')' {
            depth -= 1;
            if depth == 0 {
                return Some(i);
            }
        }
        i += 1;
    }
    None
}

fn find<'a>(set: &[&'a str], up: &str) -> Option<&'a str> {
    set.iter().copied().find(|x| *x == up)
}

pub fn parse_operand(text: &str) -> Result<Operand, String> {
    let s = text.trim();
    let up = s.to_ascii_uppercase();
    if let Some(r) = find(&REGS, &up) {
        return Ok(Operand::Reg(r));
    }
    if let Some(c) = find(&CONDS, &up) {
        return Ok(Operand::Cond(c));
    }
    let chars: Vec<char> = s.chars().collect();
    if s.starts_with('(') && closing(&chars) == Some(chars.len() - 1) {
        let inner_s: String = chars[1..chars.len() - 1].iter().collect();
        let inner = inner_s.trim();
        let iu = inner.to_ascii_uppercase();
        if let Some(n) = find(&["BC", "DE", "HL", "SP", "C"], &iu) {
            return Ok(Operand::Ind(n));
        }
        // (IX|IY) \s* ([+-] rest)?
        if iu.len() >= 2 && (iu.starts_with("IX") || iu.starts_with("IY")) {
            let pfx = if iu.starts_with("IX") { 0xdd } else { 0xfd };
            let rest = inner[2..].trim_start();
            if rest.is_empty() {
                return Ok(Operand::Idx(pfx, Expr::Num(0)));
            }
            if let Some(r) = rest.strip_prefix('+') {
                return Ok(Operand::Idx(pfx, parse_expr(r)?));
            }
            if let Some(r) = rest.strip_prefix('-') {
                return Ok(Operand::Idx(pfx, Expr::Un("-", Box::new(parse_expr(r)?))));
            }
        }
        return Ok(Operand::Mem(parse_expr(inner)?));
    }
    Ok(Operand::Imm(parse_expr(s)?))
}

struct R8Ref {
    code: u8,
    pfx: Option<u8>,
    d: Option<Expr>,
}

/// An 8-bit register operand: B C D E H L A, (HL), (IX+d), (IY+d).
fn r8(o: Option<&Operand>) -> Option<R8Ref> {
    match o? {
        Operand::Reg(n) => r8_code(n).map(|code| R8Ref { code, pfx: None, d: None }),
        Operand::Ind("HL") => Some(R8Ref { code: 6, pfx: None, d: None }),
        Operand::Idx(p, d) => Some(R8Ref { code: 6, pfx: Some(*p), d: Some(d.clone()) }),
        _ => None,
    }
}

fn reg_name(o: Option<&Operand>) -> &'static str {
    match o {
        Some(Operand::Reg(n)) => n,
        _ => "",
    }
}
fn is_reg(o: Option<&Operand>, n: &str) -> bool {
    reg_name(o) == n
}
fn is_ind(o: Option<&Operand>, n: &str) -> bool {
    matches!(o, Some(Operand::Ind(x)) if *x == n)
}

use Item::Byte as B;

fn bv(e: &Expr) -> Item {
    Item::Val(e.clone(), Kind::B)
}
fn wv(e: &Expr) -> Item {
    Item::Val(e.clone(), Kind::W)
}

/// [prefix] opcode [displacement] for an operand that may be indexed.
fn indexed(r: &R8Ref, op: u8) -> Vec<Item> {
    match r.pfx {
        Some(p) => vec![B(p), B(op), Item::Val(r.d.clone().unwrap(), Kind::D)],
        None => vec![B(op)],
    }
}

/// A condition operand's code, among the first `n` conditions (JR takes four); C reads as carry.
fn condition(o: Option<&Operand>, n: usize) -> Option<u8> {
    let name = match o {
        Some(Operand::Cond(c)) => *c,
        Some(Operand::Reg("C")) => "C",
        _ => "",
    };
    CONDS.iter().position(|x| *x == name).filter(|i| *i < n).map(|i| i as u8)
}

/// `value` evaluates an expression that must be known when the instruction is encoded (a bit
/// number, a restart address, an interrupt mode). `r800` allows the R800's instructions.
pub fn encode(mn: &str, ops: &[Operand], r800: bool, value: &mut dyn FnMut(&Expr) -> Result<i64, String>) -> Result<Vec<Item>, String> {
    let bad = || Err(format!("no such instruction form: {mn} with these operands"));
    let count = |n: &[usize]| -> Result<(), String> {
        if n.contains(&ops.len()) {
            Ok(())
        } else {
            let list: Vec<String> = n.iter().map(|x| x.to_string()).collect();
            Err(format!("{mn} takes {} operand(s), not {}", list.join(" or "), ops.len()))
        }
    };
    let a = ops.first();
    let c = ops.get(1);

    if let Some(p) = plain(mn) {
        count(&[0])?;
        return Ok(p.iter().map(|b| B(*b)).collect());
    }

    if let Some(al) = alu(mn) {
        if ops.len() == 2 {
            // 16-bit arithmetic
            let dst = reg_name(a);
            let src = reg_name(c);
            if dst == "HL" {
                if let Some(p) = rp(src) {
                    return match mn {
                        "ADD" => Ok(vec![B(0x09 | (p << 4))]),
                        "ADC" => Ok(vec![B(0xed), B(0x4a | (p << 4))]),
                        "SBC" => Ok(vec![B(0xed), B(0x42 | (p << 4))]),
                        _ => bad(),
                    };
                }
            }
            if let Some(px) = idx(dst) {
                if mn == "ADD" {
                    let p = if src == dst {
                        2
                    } else if src == "HL" || rp(src).is_none() {
                        return bad();
                    } else {
                        rp(src).unwrap()
                    };
                    return Ok(vec![B(px), B(0x09 | (p << 4))]);
                }
            }
            if !is_reg(a, "A") {
                return bad();
            }
        }
        count(&[1, 2])?;
        let s = ops.last();
        if let Some(r) = r8(s) {
            return Ok(indexed(&r, 0x80 | (al << 3) | r.code));
        }
        if let Some(Operand::Imm(e)) = s {
            return Ok(vec![B(0xc6 | (al << 3)), bv(e)]);
        }
        return bad();
    }

    if let Some(ro) = rot(mn) {
        count(&[1])?;
        let Some(r) = r8(a) else { return bad() };
        let op = (ro << 3) | r.code;
        return Ok(match r.pfx {
            Some(p) => vec![B(p), B(0xcb), Item::Val(r.d.unwrap(), Kind::D), B(op)],
            None => vec![B(0xcb), B(op)],
        });
    }

    if let Some(bo) = bitop(mn) {
        count(&[2])?;
        let r = r8(c);
        let (Some(r), Some(Operand::Imm(e))) = (r, a) else { return bad() };
        let n = value(e)?;
        if !(0..=7).contains(&n) {
            return Err(format!("bit number {n} is not 0 to 7"));
        }
        let op = bo | ((n as u8) << 3) | r.code;
        return Ok(match r.pfx {
            Some(p) => vec![B(p), B(0xcb), Item::Val(r.d.unwrap(), Kind::D), B(op)],
            None => vec![B(0xcb), B(op)],
        });
    }

    match mn {
        "LD" => {
            count(&[2])?;
            let ra = r8(a);
            let rc = r8(c);
            if let (Some(ra), Some(rc)) = (&ra, &rc) {
                if ra.code == 6 && rc.code == 6 {
                    return bad();
                }
                let which = if ra.pfx.is_some() { ra } else { rc };
                return Ok(indexed(which, 0x40 | (ra.code << 3) | rc.code));
            }
            if let (Some(ra), Some(Operand::Imm(e))) = (&ra, c) {
                return Ok(match ra.pfx {
                    Some(p) => vec![B(p), B(0x36), Item::Val(ra.d.clone().unwrap(), Kind::D), bv(e)],
                    None => vec![B(0x06 | (ra.code << 3)), bv(e)],
                });
            }
            if is_reg(a, "A") {
                if is_ind(c, "BC") {
                    return Ok(vec![B(0x0a)]);
                }
                if is_ind(c, "DE") {
                    return Ok(vec![B(0x1a)]);
                }
                if let Some(Operand::Mem(e)) = c {
                    return Ok(vec![B(0x3a), wv(e)]);
                }
                if is_reg(c, "I") {
                    return Ok(vec![B(0xed), B(0x57)]);
                }
                if is_reg(c, "R") {
                    return Ok(vec![B(0xed), B(0x5f)]);
                }
            }
            if is_reg(c, "A") {
                if is_ind(a, "BC") {
                    return Ok(vec![B(0x02)]);
                }
                if is_ind(a, "DE") {
                    return Ok(vec![B(0x12)]);
                }
                if let Some(Operand::Mem(e)) = a {
                    return Ok(vec![B(0x32), wv(e)]);
                }
                if is_reg(a, "I") {
                    return Ok(vec![B(0xed), B(0x47)]);
                }
                if is_reg(a, "R") {
                    return Ok(vec![B(0xed), B(0x4f)]);
                }
            }
            let an = reg_name(a);
            let cn = reg_name(c);
            if let (Some(p), Some(Operand::Imm(e))) = (rp(an), c) {
                return Ok(vec![B(0x01 | (p << 4)), wv(e)]);
            }
            if let (Some(px), Some(Operand::Imm(e))) = (idx(an), c) {
                return Ok(vec![B(px), B(0x21), wv(e)]);
            }
            if let Some(Operand::Mem(e)) = c {
                if an == "HL" {
                    return Ok(vec![B(0x2a), wv(e)]);
                }
                if let Some(px) = idx(an) {
                    return Ok(vec![B(px), B(0x2a), wv(e)]);
                }
                if let Some(p) = rp(an) {
                    return Ok(vec![B(0xed), B(0x4b | (p << 4)), wv(e)]);
                }
            }
            if let Some(Operand::Mem(e)) = a {
                if cn == "HL" {
                    return Ok(vec![B(0x22), wv(e)]);
                }
                if let Some(px) = idx(cn) {
                    return Ok(vec![B(px), B(0x22), wv(e)]);
                }
                if let Some(p) = rp(cn) {
                    return Ok(vec![B(0xed), B(0x43 | (p << 4)), wv(e)]);
                }
            }
            if an == "SP" && cn == "HL" {
                return Ok(vec![B(0xf9)]);
            }
            if an == "SP" {
                if let Some(px) = idx(cn) {
                    return Ok(vec![B(px), B(0xf9)]);
                }
            }
            bad()
        }
        "PUSH" | "POP" => {
            count(&[1])?;
            let base = if mn == "PUSH" { 0xc5 } else { 0xc1 };
            let n = reg_name(a);
            if let Some(p) = rp2(n) {
                return Ok(vec![B(base | (p << 4))]);
            }
            if let Some(px) = idx(n) {
                return Ok(vec![B(px), B(base | 0x20)]);
            }
            bad()
        }
        "EX" => {
            count(&[2])?;
            if is_reg(a, "DE") && is_reg(c, "HL") {
                return Ok(vec![B(0xeb)]);
            }
            if is_reg(a, "AF") && is_reg(c, "AF'") {
                return Ok(vec![B(0x08)]);
            }
            if is_ind(a, "SP") {
                let n = reg_name(c);
                if n == "HL" {
                    return Ok(vec![B(0xe3)]);
                }
                if let Some(px) = idx(n) {
                    return Ok(vec![B(px), B(0xe3)]);
                }
            }
            bad()
        }
        "INC" | "DEC" => {
            count(&[1])?;
            let inc = mn == "INC";
            if let Some(r) = r8(a) {
                return Ok(indexed(&r, (if inc { 0x04 } else { 0x05 }) | (r.code << 3)));
            }
            let n = reg_name(a);
            if let Some(p) = rp(n) {
                return Ok(vec![B((if inc { 0x03 } else { 0x0b }) | (p << 4))]);
            }
            if let Some(px) = idx(n) {
                return Ok(vec![B(px), B(if inc { 0x23 } else { 0x2b })]);
            }
            bad()
        }
        "JP" => {
            count(&[1, 2])?;
            if ops.len() == 1 {
                return match a {
                    Some(Operand::Ind("HL")) => Ok(vec![B(0xe9)]),
                    Some(Operand::Idx(p, Expr::Num(0))) => Ok(vec![B(*p), B(0xe9)]),
                    Some(Operand::Imm(e)) => Ok(vec![B(0xc3), wv(e)]),
                    _ => bad(),
                };
            }
            match (condition(a, 8), c) {
                (Some(cc), Some(Operand::Imm(e))) => Ok(vec![B(0xc2 | (cc << 3)), wv(e)]),
                _ => bad(),
            }
        }
        "JR" => {
            count(&[1, 2])?;
            if ops.len() == 1 {
                return match a {
                    Some(Operand::Imm(e)) => Ok(vec![B(0x18), Item::Val(e.clone(), Kind::Rel)]),
                    _ => bad(),
                };
            }
            match (condition(a, 4), c) {
                (Some(cc), Some(Operand::Imm(e))) => Ok(vec![B(0x20 | (cc << 3)), Item::Val(e.clone(), Kind::Rel)]),
                _ => bad(),
            }
        }
        "DJNZ" => {
            count(&[1])?;
            match a {
                Some(Operand::Imm(e)) => Ok(vec![B(0x10), Item::Val(e.clone(), Kind::Rel)]),
                _ => bad(),
            }
        }
        "CALL" => {
            count(&[1, 2])?;
            if ops.len() == 1 {
                return match a {
                    Some(Operand::Imm(e)) => Ok(vec![B(0xcd), wv(e)]),
                    _ => bad(),
                };
            }
            match (condition(a, 8), c) {
                (Some(cc), Some(Operand::Imm(e))) => Ok(vec![B(0xc4 | (cc << 3)), wv(e)]),
                _ => bad(),
            }
        }
        "RET" => {
            count(&[0, 1])?;
            if ops.is_empty() {
                return Ok(vec![B(0xc9)]);
            }
            match condition(a, 8) {
                Some(cc) => Ok(vec![B(0xc0 | (cc << 3))]),
                None => bad(),
            }
        }
        "RST" => {
            count(&[1])?;
            let Some(Operand::Imm(e)) = a else { return bad() };
            let n = value(e)?;
            if !(0..=0x38).contains(&n) || n & 7 != 0 {
                return Err(format!("RST address {n} is not 0, 8, ... 38h"));
            }
            Ok(vec![B(0xc7 | n as u8)])
        }
        "IM" => {
            count(&[1])?;
            let Some(Operand::Imm(e)) = a else { return bad() };
            let n = value(e)?;
            if !(0..=2).contains(&n) {
                return Err(format!("interrupt mode {n} is not 0, 1 or 2"));
            }
            Ok(vec![B(0xed), B([0x46, 0x56, 0x5e][n as usize])])
        }
        "IN" => {
            count(&[2])?;
            if is_reg(a, "A") {
                if let Some(Operand::Mem(e)) = c {
                    return Ok(vec![B(0xdb), bv(e)]);
                }
            }
            if let Some(r) = r8(a) {
                if r.code != 6 && is_ind(c, "C") {
                    return Ok(vec![B(0xed), B(0x40 | (r.code << 3))]);
                }
            }
            bad()
        }
        "OUT" => {
            count(&[2])?;
            if let Some(Operand::Mem(e)) = a {
                if is_reg(c, "A") {
                    return Ok(vec![B(0xd3), bv(e)]);
                }
            }
            if let Some(r) = r8(c) {
                if r.code != 6 && is_ind(a, "C") {
                    return Ok(vec![B(0xed), B(0x41 | (r.code << 3))]);
                }
            }
            bad()
        }
        "MULUB" | "MULUW" => {
            if !r800 {
                return Err(format!("{mn} is an R800 instruction: it needs CPU R800"));
            }
            count(&[2])?;
            if mn == "MULUB" {
                if !is_reg(a, "A") {
                    return bad();
                }
                return match reg_name(c) {
                    r @ ("B" | "C" | "D" | "E") => Ok(vec![B(0xed), B(0xc1 | (r8_code(r).unwrap() << 3))]),
                    _ => bad(),
                };
            }
            if !is_reg(a, "HL") {
                return bad();
            }
            match reg_name(c) {
                "BC" => Ok(vec![B(0xed), B(0xc3)]),
                "SP" => Ok(vec![B(0xed), B(0xf3)]),
                _ => bad(),
            }
        }
        _ => Err(format!("unknown mnemonic {mn}")),
    }
}
