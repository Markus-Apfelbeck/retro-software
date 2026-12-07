//! asm8008: an assembler for the Intel 8008 in the MCS-8 assembly language of Intel's 1973 manual.
//!
//! Written from *8008 8-Bit Parallel Central Processor Unit*, the MCS-8 user's manual, Rev 4,
//! November 1973, Appendix II "MCS-8 Software Package — Assembler" (printed pp. 71–83), and nothing
//! else. The syntax is the manual's. `SYNTAX.md` lists what is supported, the manual section for
//! each point, and every choice where the manual is silent or contradicts itself.
//!
//! Two passes (p. 71, §1.1): pass 1 builds the symbol table, pass 2 generates the code, the
//! listing (p. 81, §6.3) and the error messages (p. 80, §5.0).

use std::collections::HashMap;
use std::fmt::Write as _;

/// The 8008's address space: 14 bits (16 K).
pub const MEMORY: usize = 0x4000;

/// One assembler error, worded as the manual's `$ERROR$` messages (p. 80).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Error {
    /// 1-based source line.
    pub line: usize,
    pub message: String,
}

/// The result of an assembly.
#[derive(Clone, Debug)]
pub struct Assembly {
    /// The 16 K image; `None` where nothing was assembled.
    pub image: Vec<Option<u8>>,
    /// Symbols in definition order with their values.
    pub symbols: Vec<(String, u16)>,
    /// The program listing (p. 81, §6.3), with the symbol table after it.
    pub listing: String,
    pub errors: Vec<Error>,
}

impl Assembly {
    pub fn ok(&self) -> bool {
        self.errors.is_empty()
    }
    pub fn byte(&self, addr: u16) -> Option<u8> {
        self.image.get(addr as usize).copied().flatten()
    }
    /// The lowest and one past the highest assembled address, if any code was assembled.
    pub fn range(&self) -> Option<(u16, u16)> {
        let lo = self.image.iter().position(Option::is_some)?;
        let hi = self.image.iter().rposition(Option::is_some)?;
        Some((lo as u16, hi as u16 + 1))
    }
    /// A flat binary from address 0 to the highest assembled byte; gaps are zero.
    pub fn binary_from_zero(&self) -> Vec<u8> {
        match self.range() {
            Some((_, hi)) => self.image[..hi as usize].iter().map(|b| b.unwrap_or(0)).collect(),
            None => Vec::new(),
        }
    }
    /// A flat binary from the lowest to the highest assembled byte, with its start address.
    pub fn binary_trimmed(&self) -> (u16, Vec<u8>) {
        match self.range() {
            Some((lo, hi)) => (lo, self.image[lo as usize..hi as usize].iter().map(|b| b.unwrap_or(0)).collect()),
            None => (0, Vec::new()),
        }
    }
    pub fn symbol(&self, name: &str) -> Option<u16> {
        self.symbols.iter().find(|(n, _)| n == name).map(|&(_, v)| v)
    }
}

/// What an operation code is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Op {
    /// One byte, no operand.
    Fixed(u8),
    /// Opcode plus one data byte (LrI, LMI, the ALU immediates).
    Imm(u8),
    /// Opcode plus a 14-bit address, low byte first (JMP, CAL and the conditionals; p. 13).
    Addr(u8),
    Inp,
    Out,
    Rst,
    /// SHL: LHI high, LLI low, four bytes (p. 77, §3.11).
    Shl,
    Org,
    Equ,
    Def,
    Dad,
    End,
    Asb,
}

impl Op {
    fn needs_operand(self) -> bool {
        !matches!(self, Op::Fixed(_) | Op::End)
    }
}

const REGS: &str = "ABCDEHLM";

fn op_table() -> HashMap<String, Op> {
    let mut t = HashMap::new();
    let reg = |c: char| REGS.find(c).unwrap() as u8;
    // move statements (§3.1, p. 73): Lr1r2, LrM, LMr; LrI and LMI with an operand
    for r1 in REGS.chars() {
        for r2 in REGS.chars() {
            if r1 == 'M' && r2 == 'M' {
                continue; // 11 111 111 is HLT, not a move
            }
            t.insert(format!("L{r1}{r2}"), Op::Fixed(0o300 | reg(r1) << 3 | reg(r2)));
        }
        t.insert(format!("L{r1}I"), Op::Imm(reg(r1) << 3 | 0o006));
    }
    // arithmetic and logical (§3.2, p. 74)
    for (i, p) in ["AD", "AC", "SU", "SB", "ND", "XR", "OR", "CP"].iter().enumerate() {
        for r in REGS.chars() {
            t.insert(format!("{p}{r}"), Op::Fixed(0o200 | (i as u8) << 3 | reg(r)));
        }
        t.insert(format!("{p}I"), Op::Imm((i as u8) << 3 | 0o004));
    }
    // rotates (§3.3)
    for (i, m) in ["RLC", "RRC", "RAL", "RAR"].iter().enumerate() {
        t.insert(m.to_string(), Op::Fixed((i as u8) << 3 | 0o002));
    }
    // call, jump, return (§§3.4–3.6): T/F with C Z S P (C4C3 = 00 01 10 11)
    t.insert("CAL".into(), Op::Addr(0o106));
    t.insert("JMP".into(), Op::Addr(0o104));
    t.insert("RET".into(), Op::Fixed(0o007));
    for (i, c) in ['C', 'Z', 'S', 'P'].iter().enumerate() {
        for (tf, bit) in [('F', 0u8), ('T', 4u8)] {
            let cc = (bit | i as u8) << 3;
            t.insert(format!("C{tf}{c}"), Op::Addr(0o102 | cc));
            t.insert(format!("J{tf}{c}"), Op::Addr(0o100 | cc));
            t.insert(format!("R{tf}{c}"), Op::Fixed(0o003 | cc));
        }
    }
    t.insert("INP".into(), Op::Inp);
    t.insert("OUT".into(), Op::Out);
    // increment and decrement (§3.8): r is B, C, D, E, H or L
    for r in "BCDEHL".chars() {
        t.insert(format!("IN{r}"), Op::Fixed(reg(r) << 3));
        t.insert(format!("DC{r}"), Op::Fixed(reg(r) << 3 | 1));
    }
    // halt (§3.9): the first of the manual's two codes (p. 9; SYNTAX.md)
    t.insert("HLT".into(), Op::Fixed(0o000));
    t.insert("RST".into(), Op::Rst);
    t.insert("SHL".into(), Op::Shl);
    // pseudo instructions (§4.0, p. 77)
    t.insert("ORG".into(), Op::Org);
    t.insert("EQU".into(), Op::Equ);
    t.insert("DEF".into(), Op::Def);
    t.insert("DAD".into(), Op::Dad);
    t.insert("END".into(), Op::End);
    t.insert("ASB".into(), Op::Asb);
    t
}

/// One source statement split into its fields (§2.0, p. 71).
#[derive(Debug, Default)]
struct Stmt {
    label: Option<String>,
    op: Option<String>,
    operand: Option<String>,
    comment_line: bool,
}

/// Upper-cases everything outside single-quoted literals and turns tabs into blanks.
fn normalise(line: &str) -> String {
    let mut out = String::with_capacity(line.len());
    let mut quoted = false;
    for ch in line.chars() {
        if ch == '\'' {
            quoted = !quoted;
            out.push(ch);
        } else if quoted {
            out.push(ch);
        } else if ch == '\t' {
            out.push(' ');
        } else {
            out.push(ch.to_ascii_uppercase());
        }
    }
    out
}

/// The source line as listed: tabs expanded to every eighth column (the Tymshare version, p. 81).
fn expand_tabs(line: &str) -> String {
    let mut out = String::new();
    for ch in line.trim_end_matches(['\r', '\n']).chars() {
        if ch == '\t' {
            out.push(' ');
            while !out.chars().count().is_multiple_of(8) {
                out.push(' ');
            }
        } else {
            out.push(ch);
        }
    }
    out
}

/// Takes one field: up to the next blank outside quotes.
fn field(s: &str) -> (&str, &str) {
    let mut quoted = false;
    for (i, ch) in s.char_indices() {
        if ch == '\'' {
            quoted = !quoted;
        } else if ch == ' ' && !quoted {
            return (&s[..i], &s[i..]);
        }
    }
    (s, "")
}

fn split(line: &str, ops: &HashMap<String, Op>) -> Stmt {
    let line = line.trim_end_matches(['\r', '\n']);
    if line.starts_with('*') {
        return Stmt { comment_line: true, ..Stmt::default() };
    }
    let mut st = Stmt::default();
    let mut rest = line;
    if !rest.is_empty() && !rest.starts_with(' ') {
        // a symbol must start in column 1 (§2.4)
        let (l, r) = field(rest);
        st.label = Some(l.to_string());
        rest = r;
    }
    rest = rest.trim_start_matches(' ');
    if rest.is_empty() {
        return st;
    }
    let (o, r) = field(rest);
    st.op = Some(o.to_string());
    rest = r.trim_start_matches(' ');
    let wants = ops.get(o).is_some_and(|op| op.needs_operand());
    if wants && !rest.is_empty() {
        let (a, _comment) = field(rest);
        st.operand = Some(a.to_string());
    }
    st
}

fn valid_symbol(s: &str) -> bool {
    !s.is_empty() && s.len() <= 6 && s.as_bytes()[0].is_ascii_alphabetic() && s.bytes().all(|b| b.is_ascii_uppercase() || b.is_ascii_digit())
}

struct Ctx<'a> {
    symbols: &'a HashMap<String, u16>,
    loc: u16,
    /// pass 1: undefined symbols are allowed (counted as 0)
    lenient: bool,
}

/// One numeric constant (§2.2, p. 72): decimal 0–16383, or octal 0–37777 with a trailing B.
fn number(t: &str) -> Result<i64, String> {
    let (digits, octal) = match t.strip_suffix('B') {
        Some(d) => (d, true),
        None => (t, false),
    };
    if let Some(bad) = digits.chars().find(|c| !c.is_ascii_digit() || (octal && *c > '7')) {
        return Err(format!("ILLEGAL NUMERIC CONTAINS CHARACTER {bad}"));
    }
    if digits.is_empty() || digits.len() > 5 {
        return Err(format!("ILLEGAL NUMERIC CONTAINS CHARACTER {}", t.chars().next().unwrap_or(' ')));
    }
    let v = i64::from_str_radix(digits, if octal { 8 } else { 10 }).map_err(|_| "ILLEGAL NUMERIC".to_string())?;
    if v > 0o37777 {
        return Err(format!("ILLEGAL VALUE = {v:o}B, MAXIMUM = 37777B"));
    }
    Ok(v)
}

/// An expression (§2.3): terms joined by + and -, evaluated left to right, no parentheses. The
/// first term may carry a sign (§2.2).
fn expr(s: &str, cx: &Ctx) -> Result<i64, String> {
    if s.is_empty() {
        return Err("MISSING OPERAND FIELD".into());
    }
    let mut total = 0i64;
    let mut sign = 1i64;
    let mut term = String::new();
    let mut leading = true;
    for ch in s.chars().chain(core::iter::once('\0')) {
        if ch == '+' || ch == '-' || ch == '\0' {
            if term.is_empty() {
                if leading && ch != '\0' {
                    sign = if ch == '-' { -1 } else { 1 };
                    leading = false;
                    continue;
                }
                return Err(format!("ILLEGAL CHARACTER {}", if ch == '\0' { s.chars().last().unwrap() } else { ch }));
            }
            total += sign * term_value(&term, cx)?;
            term.clear();
            sign = if ch == '-' { -1 } else { 1 };
        } else {
            term.push(ch);
        }
        leading = false;
    }
    Ok(total)
}

fn term_value(term: &str, cx: &Ctx) -> Result<i64, String> {
    if term == "*" {
        Ok(cx.loc as i64)
    } else if term.as_bytes()[0].is_ascii_digit() {
        number(term)
    } else if valid_symbol(term) {
        match cx.symbols.get(term) {
            Some(&v) => Ok(v as i64),
            None if cx.lenient => Ok(0),
            None => Err(format!("UNDEFINED SYMBOL {term}")),
        }
    } else {
        let bad = term.chars().find(|c| !c.is_ascii_alphanumeric()).unwrap_or('?');
        Err(format!("ILLEGAL CHARACTER {bad}"))
    }
}

/// Fits a value into `bits`: a negative value is stored as its complement in that width (§2.2,
/// §4.3: "Two's complements are stored for minus numbers"); a positive value above `max` fails
/// with the manual's ILLEGAL VALUE message.
fn fit(v: i64, bits: u32, max_text: &str) -> Result<u16, String> {
    let max = (1i64 << bits) - 1;
    if v < -(1i64 << bits) || v > max {
        return Err(format!("ILLEGAL VALUE = {:o}B, MAXIMUM = {max_text}", v.unsigned_abs()));
    }
    Ok((v & max) as u16)
}

/// The DEF data list (§4.3): terms separated by commas; literals in single quotes.
fn def_list(s: &str, cx: &Ctx) -> Result<Vec<u8>, String> {
    let mut out = Vec::new();
    for item in split_list(s) {
        if item.len() >= 2 && item.starts_with('\'') && item.ends_with('\'') {
            // the characters' 7-bit ASCII codes (SYNTAX.md: the manual says "internal BCD 8 bit codes")
            out.extend(item[1..item.len() - 1].bytes());
        } else {
            out.push(fit(expr(item, cx)?, 8, "377B")? as u8);
        }
    }
    Ok(out)
}

fn split_list(s: &str) -> Vec<&str> {
    let mut items = Vec::new();
    let mut quoted = false;
    let mut start = 0;
    for (i, ch) in s.char_indices() {
        if ch == '\'' {
            quoted = !quoted;
        } else if ch == ',' && !quoted {
            items.push(&s[start..i]);
            start = i + 1;
        }
    }
    items.push(&s[start..]);
    items
}

/// The bytes of one statement and, for EQU, the value. `Err` carries the manual's message.
fn encode(op: Op, operand: Option<&str>, cx: &Ctx) -> Result<Vec<u8>, String> {
    let a = || operand.ok_or_else(|| "MISSING OPERAND FIELD".to_string());
    Ok(match op {
        Op::Fixed(b) => vec![b],
        Op::Imm(b) => vec![b, fit(expr(a()?, cx)?, 8, "377B")? as u8],
        Op::Addr(b) => {
            let v = fit(expr(a()?, cx)?, 14, "37777B")?;
            vec![b, v as u8, (v >> 8) as u8]
        }
        Op::Inp => {
            let v = expr(a()?, cx)?;
            if !(0..=7).contains(&v) {
                return Err(format!("ILLEGAL VALUE = {:o}B, MAXIMUM = 7", v.unsigned_abs()));
            }
            vec![0o101 | (v as u8) << 1]
        }
        Op::Out => {
            let v = expr(a()?, cx)?;
            if !(0o10..=0o37).contains(&v) {
                return Err(format!("ILLEGAL VALUE = {:o}B, MAXIMUM = 37B", v.unsigned_abs()));
            }
            vec![0o101 | (v as u8) << 1]
        }
        Op::Rst => {
            let v = expr(a()?, cx)?;
            if !(0..=7).contains(&v) {
                return Err(format!("ILLEGAL VALUE = {:o}B, MAXIMUM = 7", v.unsigned_abs()));
            }
            vec![0o005 | (v as u8) << 3]
        }
        Op::Shl => {
            let v = fit(expr(a()?, cx)?, 14, "37777B")?;
            vec![0o056, (v >> 8) as u8, 0o066, v as u8]
        }
        Op::Def => def_list(a()?, cx)?,
        Op::Dad => {
            let mut out = Vec::new();
            for item in split_list(a()?) {
                if !valid_symbol(item) {
                    return Err("ILLEGAL OPERAND".into());
                }
                let v = fit(expr(item, cx)?, 16, "177777B")?;
                out.extend([v as u8, (v >> 8) as u8]);
            }
            out
        }
        Op::Org | Op::Equ | Op::End | Op::Asb => Vec::new(),
    })
}

/// The size of a statement, known in pass 1 without the symbols' values.
fn size(op: Op, operand: Option<&str>) -> usize {
    match op {
        Op::Fixed(_) | Op::Inp | Op::Out | Op::Rst => 1,
        Op::Imm(_) => 2,
        Op::Addr(_) => 3,
        Op::Shl => 4,
        Op::Def => operand.map_or(0, |o| {
            split_list(o)
                .iter()
                .map(|i| if i.len() >= 2 && i.starts_with('\'') && i.ends_with('\'') { i.len() - 2 } else { 1 })
                .sum()
        }),
        Op::Dad => operand.map_or(0, |o| 2 * split_list(o).len()),
        Op::Org | Op::Equ | Op::End | Op::Asb => 0,
    }
}

fn octal5(v: u16) -> String {
    format!("{v:05o}")
}

/// Assembles `source`. Errors do not stop the assembly; they are listed after their statement
/// and collected in [`Assembly::errors`].
pub fn assemble(source: &str) -> Assembly {
    let ops = op_table();
    let originals: Vec<String> = source.lines().map(expand_tabs).collect();
    let lines: Vec<String> = source.lines().map(normalise).collect();
    let stmts: Vec<Stmt> = lines.iter().map(|l| split(l, &ops)).collect();

    // pass 1: the symbol table
    let mut symbols: HashMap<String, u16> = HashMap::new();
    let mut order: Vec<String> = Vec::new();
    let mut multiply: Vec<String> = Vec::new();
    let mut loc: u16 = 0;
    for st in &stmts {
        if st.comment_line {
            continue;
        }
        let op = st.op.as_deref().and_then(|o| ops.get(o)).copied();
        if op == Some(Op::End) {
            break;
        }
        let cx = Ctx { symbols: &symbols, loc, lenient: true };
        let mut value = loc;
        match op {
            Some(Op::Equ) => {
                if let Some(v) = st.operand.as_deref().and_then(|o| expr(o, &Ctx { lenient: false, ..cx }).ok()) {
                    value = (v & 0xffff) as u16;
                }
            }
            Some(Op::Org) => {
                if let Some(v) = st.operand.as_deref().and_then(|o| expr(o, &Ctx { lenient: false, ..cx }).ok()) {
                    if v >= loc as i64 && v < MEMORY as i64 {
                        loc = v as u16;
                    }
                }
                continue;
            }
            _ => {}
        }
        if let Some(l) = &st.label {
            if valid_symbol(l) {
                if symbols.contains_key(l) {
                    multiply.push(l.clone());
                } else {
                    symbols.insert(l.clone(), value);
                    order.push(l.clone());
                }
            }
        }
        if let Some(op) = op {
            loc = loc.wrapping_add(size(op, st.operand.as_deref()) as u16);
        }
    }

    // pass 2: code, listing, errors
    let mut image = vec![None; MEMORY];
    let mut errors = Vec::new();
    let mut listing = String::new();
    let mut loc: u16 = 0;
    for (i, (st, text)) in stmts.iter().zip(&originals).enumerate() {
        let lineno = i + 1;
        let mut errs: Vec<String> = Vec::new();
        let mut bytes: Vec<u8> = Vec::new();
        let here = loc;
        let op = st.op.as_deref().map(|o| (o, ops.get(o).copied()));
        let mut end = false;
        if !st.comment_line {
            if let Some(l) = &st.label {
                if !valid_symbol(l) {
                    errs.push("ILLEGAL SYMBOL".into());
                } else if multiply.contains(l) {
                    errs.push(format!("MULTIPLY DEFINED SYMBOL {l}"));
                }
            }
            match op {
                None => {
                    if st.label.is_some() {
                        errs.push("ILLEGAL OPCODE".into());
                    }
                }
                Some((name, None)) => errs.push(format!("ILLEGAL OPCODE {name}")),
                Some((_, Some(op))) => {
                    let cx = Ctx { symbols: &symbols, loc, lenient: false };
                    if op.needs_operand() && st.operand.is_none() {
                        errs.push("MISSING OPERAND FIELD".into());
                    } else {
                        match op {
                            Op::End => {
                                if st.label.is_some() {
                                    errs.push("ERRONEOUS LABEL".into());
                                }
                                end = true;
                            }
                            Op::Org => {
                                if st.label.is_some() {
                                    errs.push("ERRONEOUS LABEL".into());
                                }
                                match expr(st.operand.as_deref().unwrap(), &cx) {
                                    Ok(v) if v < loc as i64 => errs.push(format!("ILLEGAL ORIGIN {v:o} IS LESS THAN {loc:o}")),
                                    Ok(v) if v >= MEMORY as i64 => errs.push(format!("ILLEGAL VALUE = {v:o}B, MAXIMUM = 37777B")),
                                    Ok(v) => loc = v as u16,
                                    Err(e) => errs.push(e),
                                }
                            }
                            Op::Equ => {
                                if st.label.is_none() {
                                    errs.push("MISSING LABEL".into());
                                }
                                if let Err(e) = expr(st.operand.as_deref().unwrap(), &cx) {
                                    errs.push(e);
                                }
                            }
                            _ => match encode(op, st.operand.as_deref(), &cx) {
                                Ok(b) => bytes = b,
                                Err(e) => errs.push(e),
                            },
                        }
                    }
                }
            }
        }
        for (k, &b) in bytes.iter().enumerate() {
            let a = loc as usize + k;
            if a < MEMORY {
                image[a] = Some(b);
            } else {
                errs.push("ILLEGAL VALUE = 40000B, MAXIMUM = 37777B".into());
                break;
            }
        }
        loc = loc.wrapping_add(bytes.len() as u16);

        // the listing line (§6.3): 1-5 location, 8/12/16/20 bytes, 25-72 the first 48 characters
        let shown = if matches!(op, Some((_, Some(Op::Org)))) { loc } else { here };
        let mut cols = format!("{}  ", octal5(shown));
        for k in 0..4 {
            match bytes.get(k) {
                Some(b) => {
                    let _ = write!(cols, "{b:03o} ");
                }
                None => cols.push_str("    "),
            }
        }
        cols.push(' ');
        let src: Vec<char> = text.chars().collect();
        let head: String = src.iter().take(48).collect();
        let _ = writeln!(listing, "{}{}", cols, head);
        if src.len() > 48 {
            let tail: String = src.iter().skip(48).take(32).collect();
            let _ = writeln!(listing, "{:24}{}", "", tail);
        }
        let mut k = 4;
        while k < bytes.len() {
            let mut cont = format!("{}  ", octal5(here.wrapping_add(k as u16)));
            for b in bytes.iter().skip(k).take(4) {
                let _ = write!(cont, "{b:03o} ");
            }
            let _ = writeln!(listing, "{}", cont.trim_end());
            k += 4;
        }
        for e in errs {
            let _ = writeln!(listing, "$ERROR$ {e}");
            errors.push(Error { line: lineno, message: e });
        }
        if end {
            break;
        }
    }
    // the symbol table (as in the sample assembly, p. 82)
    let _ = writeln!(listing, "\n SYMBOL  VALUE");
    for (n, name) in order.iter().enumerate() {
        let _ = writeln!(listing, "{:3}: {:<6} {}", n + 1, name, octal5(symbols[name]));
    }
    let symbols = order.iter().map(|n| (n.clone(), symbols[n])).collect();
    Assembly { image, symbols, listing, errors }
}
