//! The PALM assembler: the inverse of [`crate::dis`], with IBM's mnemonics and operand forms
//! (5100 MIM SY31-0405-3, Appendix C, PDF pp. 353-369). Every line [`crate::dis::text`] prints
//! assembles back to the same halfword, up to the modifier and register fields the
//! microinstruction ignores (see [`canonical`]); `tests/asm.rs` checks all 65,536 halfwords.
//!
//! Source form, one statement per line:
//! ```text
//! LABEL  MNEMONIC OPERANDS   ; comment
//! ```
//! - Registers `R0`-`R15`; device addresses one hex digit (`CTL E,X'5A'`, `GETRB 4,R2`).
//! - Numbers: `X'1F'` (hex, IBM's form), `$1F` (hex), decimal `31`, `C'TEXT'` is not a number.
//!   An expression is terms joined by `+` and `-`; a term is a number, a label or `*` (this
//!   statement's address).
//! - Immediates (EMIT, CLRI, ADDI, SETI, SUBI, CTL) are one byte, as coded: `ADDI R1,X'00'` adds
//!   one (IBM's rule: the effect of ADDI and SUBI is data + 1).
//! - LDHD and STHD take the byte address of a halfword in the first 512 bytes (`X'0080'`).
//! - Address modifiers after the indirect register: `+1`..`+4`, `-1`..`-4`, none.
//!
//! Directives: `ORG expr`, `label EQU expr`, `DW expr,...` (halfwords), `DB expr,...` (bytes),
//! `DS n` (n zero bytes), `TEXT 'ABC 012'` (5100 display codes: A-Z X'01'-X'1A', blank X'00',
//! 0-9 X'1B'-X'24', and the signs in [`display_code`]), `EVEN` (align to a halfword).
//!
//! Two pseudo-instructions spell common PALM idioms: `JMP target` = `LDHI R0,R0` followed by
//! `DW target` (the halfword after the instruction becomes R0), and `JR target`, a one-word jump of
//! up to 256 bytes either way: `ADDI R0,n` or `SUBI R0,n` (R0 already points past it; the effect of
//! ADDI and SUBI is the data + 1), `MOVE R0,R0` for the next word. Everything else is written as the
//! microinstructions that run, so the listing shows exactly what the PALM executes.
//!
//! Clean room: written from IBM's Appendix C and this crate's disassembler; no third-party
//! 5100 assembler was read or used.

use crate::dis::{JUMPS, MODS, OP0};
use std::collections::HashMap;

/// An assembly error with its line number (1-based).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AsmError {
    pub line: usize,
    pub msg: String,
}

impl std::fmt::Display for AsmError {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        write!(f, "line {}: {}", self.line, self.msg)
    }
}

/// The assembled program.
#[derive(Debug, Clone, Default)]
pub struct Program {
    /// The lowest address written.
    pub origin: u16,
    /// The bytes from `origin` on (gaps filled with zero).
    pub bytes: Vec<u8>,
    /// The labels and their values.
    pub labels: HashMap<String, u16>,
    /// One listing line per statement: address, bytes, source.
    pub listing: Vec<String>,
}

/// The 5100 display code of a character (measured from the display buffer after a BASIC PRINT on
/// the project's 5100 model: A-Z X'01'-X'1A', blank X'00', 0-9 X'1B'-X'24'; the signs below the
/// same way). None for characters without a known code.
pub fn display_code(c: char) -> Option<u8> {
    Some(match c {
        'A'..='Z' => c as u8 - b'A' + 1,
        '0'..='9' => c as u8 - b'0' + 0x1b,
        ' ' => 0,
        '\'' => 0x37,
        '.' => 0x2c,
        '*' => 0x3c,
        '-' => 0x52,
        _ => return None,
    })
}

/// The halfword with the fields the microinstruction ignores set to the values the assembler
/// writes: no modifier = 8 (ops 4-7, D; GETB 8), GETRB and the shifts' unused codes, the jumps that
/// test Rx alone with Ry = 0.
pub fn canonical(w: u16) -> u16 {
    let op = w >> 12;
    let x = (w >> 8) & 15;
    let z = w & 15;
    match op {
        4 | 5 | 6 | 7 | 0xd if z >= 8 => w & 0xfff0 | 8,
        0xe if (8..0xc).contains(&z) => w & 0xfff0 | 8,
        0xe if z >= 0xc && x != 0 => w & 0xfff0 | 0xc,
        0xc if matches!(z, 3 | 4 | 0xb | 0xc) => w & 0xff0f,
        _ => w,
    }
}

struct Ctx<'a> {
    labels: &'a HashMap<String, u16>,
    here: u16,
    final_pass: bool,
    line: usize,
}

impl Ctx<'_> {
    fn err<T>(&self, msg: impl Into<String>) -> Result<T, AsmError> {
        Err(AsmError { line: self.line, msg: msg.into() })
    }

    fn number(&self, t: &str) -> Result<i64, AsmError> {
        let t = t.trim();
        if t == "*" {
            return Ok(self.here as i64);
        }
        if let Some(h) = t.strip_prefix("X'").and_then(|r| r.strip_suffix('\'')) {
            return i64::from_str_radix(h, 16).or_else(|_| self.err(format!("bad hex {t}")));
        }
        if let Some(h) = t.strip_prefix('$') {
            return i64::from_str_radix(h, 16).or_else(|_| self.err(format!("bad hex {t}")));
        }
        if t.chars().next().map(|c| c.is_ascii_digit()).unwrap_or(false) {
            return t.parse::<i64>().or_else(|_| self.err(format!("bad number {t}")));
        }
        match self.labels.get(&t.to_ascii_uppercase()) {
            Some(&v) => Ok(v as i64),
            None if !self.final_pass => Ok(0),
            None => self.err(format!("unknown label {t}")),
        }
    }

    fn expr(&self, e: &str) -> Result<i64, AsmError> {
        let e = e.trim();
        if e.is_empty() {
            return self.err("missing operand");
        }
        let mut total = 0i64;
        let mut sign = 1i64;
        let mut term = String::new();
        let mut in_quote = false;
        let mut first = true;
        for c in e.chars() {
            if c == '\'' {
                in_quote = !in_quote;
            }
            if !in_quote && (c == '+' || c == '-') && !(first && term.trim().is_empty()) {
                if term.trim().is_empty() {
                    return self.err(format!("bad expression {e}"));
                }
                total += sign * self.number(&term)?;
                sign = if c == '+' { 1 } else { -1 };
                term.clear();
                continue;
            }
            if !in_quote && first && (c == '+' || c == '-') {
                sign = if c == '+' { 1 } else { -1 };
                first = false;
                continue;
            }
            first = false;
            term.push(c);
        }
        Ok(total + sign * self.number(&term)?)
    }

    fn reg(&self, t: &str) -> Result<u16, AsmError> {
        let t = t.trim().to_ascii_uppercase();
        match t.strip_prefix('R').and_then(|n| n.parse::<u16>().ok()) {
            Some(n) if n < 16 => Ok(n),
            _ => self.err(format!("bad register {t}")),
        }
    }

    fn dev(&self, t: &str) -> Result<u16, AsmError> {
        let t = t.trim();
        match u16::from_str_radix(t, 16) {
            Ok(n) if n < 16 && t.len() == 1 => Ok(n),
            _ => self.err(format!("bad device address {t} (one hex digit)")),
        }
    }

    fn byte(&self, t: &str) -> Result<u16, AsmError> {
        let v = self.expr(t)?;
        if !(-128..=255).contains(&v) {
            return self.err(format!("immediate {t} is not one byte"));
        }
        Ok((v & 0xff) as u16)
    }

    fn modifier(&self, t: Option<&&str>) -> Result<u16, AsmError> {
        match t {
            None => Ok(8),
            Some(m) => match MODS.iter().position(|x| *x == m.trim()) {
                Some(i) => Ok(i as u16),
                None => self.err(format!("bad address modifier {m}")),
            },
        }
    }
}

fn split_operands(s: &str) -> Vec<&str> {
    let mut out = Vec::new();
    let mut start = 0;
    let mut in_quote = false;
    for (i, c) in s.char_indices() {
        if c == '\'' {
            in_quote = !in_quote;
        } else if c == ',' && !in_quote {
            out.push(s[start..i].trim());
            start = i + 1;
        }
    }
    let last = s[start..].trim();
    if !last.is_empty() || !out.is_empty() {
        out.push(last);
    }
    out
}

/// One microinstruction from its mnemonic and operands (no labels needed for most; `ctx` resolves
/// expressions).
fn encode(ctx: &Ctx, mn: &str, ops: &[&str]) -> Result<u16, AsmError> {
    let n = |k: usize| -> Result<(), AsmError> {
        if ops.len() == k {
            Ok(())
        } else {
            ctx.err(format!("{mn} takes {k} operands"))
        }
    };
    if let Some(z) = OP0.iter().position(|m| *m == mn) {
        n(2)?;
        let z = z as u16;
        let x = if z >= 0xe { ctx.dev(ops[0])? } else { ctx.reg(ops[0])? };
        return Ok(x << 8 | ctx.reg(ops[1])? << 4 | z);
    }
    if let Some(z) = JUMPS.iter().position(|m| *m == mn) {
        let z = z as u16;
        let x = ctx.reg(ops.first().copied().unwrap_or(""))?;
        let y = if matches!(z, 3 | 4 | 0xb | 0xc) {
            n(1)?;
            0
        } else {
            n(2)?;
            ctx.reg(ops[1])?
        };
        return Ok(0xc000 | x << 8 | y << 4 | z);
    }
    let imm_op = |op: u16| -> Result<u16, AsmError> {
        n(2)?;
        Ok(op << 12 | ctx.reg(ops[0])? << 8 | ctx.byte(ops[1])?)
    };
    let ind_op = |op: u16, dev: bool| -> Result<u16, AsmError> {
        if ops.len() != 2 && ops.len() != 3 {
            return ctx.err(format!("{mn} takes 2 or 3 operands"));
        }
        let x = if dev { ctx.dev(ops[0])? } else { ctx.reg(ops[0])? };
        Ok(op << 12 | x << 8 | ctx.reg(ops[1])? << 4 | ctx.modifier(ops.get(2))?)
    };
    match mn {
        "CTL" => {
            n(2)?;
            Ok(0x1000 | ctx.dev(ops[0])? << 8 | ctx.byte(ops[1])?)
        }
        "LDHD" | "STHD" => {
            n(2)?;
            let a = ctx.expr(ops[1])?;
            if !(0..=0x1fe).contains(&a) || a & 1 != 0 {
                return ctx.err(format!("{mn} address {} must be even and below X'0200'", ops[1]));
            }
            Ok(if mn == "LDHD" { 0x2000 } else { 0x3000 } | ctx.reg(ops[0])? << 8 | (a / 2) as u16)
        }
        "PUTB" => ind_op(4, true),
        "STHI" => ind_op(5, false),
        "LDBI" => ind_op(6, false),
        "STBI" => ind_op(7, false),
        "LDHI" => ind_op(0xd, false),
        "GETB" => ind_op(0xe, true),
        "EMIT" => imm_op(8),
        "CLRI" => imm_op(9),
        "ADDI" => imm_op(0xa),
        "SETI" => imm_op(0xb),
        "SUBI" => imm_op(0xf),
        "GETRB" => {
            n(2)?;
            let x = ctx.dev(ops[0])?;
            if x == 0 {
                return ctx.err("GETRB with device address 0 is a shift (SHFTR/ROTR)");
            }
            Ok(0xe000 | x << 8 | ctx.reg(ops[1])? << 4 | 0xc)
        }
        "SHFTR" | "ROTR" => {
            n(2)?;
            let y = ctx.reg(ops[0])?;
            let z = match (mn, ops[1].trim()) {
                ("SHFTR", "1") => 0xc,
                ("ROTR", "1") => 0xd,
                ("ROTR", "3") => 0xe,
                ("ROTR", "4") => 0xf,
                _ => return ctx.err(format!("{mn} {}: SHFTR 1, ROTR 1, 3 or 4", ops[1])),
            };
            Ok(0xe000 | y << 4 | z)
        }
        _ => ctx.err(format!("unknown mnemonic {mn}")),
    }
}

/// Assembles one microinstruction written as the disassembler prints it (no labels).
pub fn one(text: &str) -> Result<u16, AsmError> {
    let labels = HashMap::new();
    let ctx = Ctx { labels: &labels, here: 0, final_pass: true, line: 1 };
    let t = text.trim();
    let (mn, rest) = t.split_once(' ').unwrap_or((t, ""));
    encode(&ctx, &mn.to_ascii_uppercase(), &split_operands(rest))
}

fn strip_comment(line: &str) -> &str {
    let mut in_quote = false;
    for (i, c) in line.char_indices() {
        if c == '\'' {
            in_quote = !in_quote;
        } else if c == ';' && !in_quote {
            return &line[..i];
        }
    }
    line
}

/// Assembles a source text (two passes).
pub fn assemble(src: &str) -> Result<Program, AsmError> {
    let mut labels: HashMap<String, u16> = HashMap::new();
    let mut prog = Program::default();
    for pass in 0..2 {
        let final_pass = pass == 1;
        let mut here: u16 = 0;
        let mut mem: Vec<(u16, u8)> = Vec::new();
        let mut listing = Vec::new();
        let mut defined: HashMap<String, u16> = HashMap::new();
        for (ln, raw) in src.lines().enumerate() {
            let line = strip_comment(raw).trim_end();
            if line.trim().is_empty() {
                continue;
            }
            // a label starts in column 1; a statement without a label starts with blanks
            let (label, rest) = if line.starts_with(|c: char| c.is_whitespace()) {
                (None, line.trim())
            } else {
                let t = line.trim();
                match t.split_once(char::is_whitespace) {
                    Some((l, r)) => (Some(l.trim_end_matches(':').to_ascii_uppercase()), r.trim()),
                    None => (Some(t.trim_end_matches(':').to_ascii_uppercase()), ""),
                }
            };
            let (mn, ops_text) = rest.split_once(char::is_whitespace).unwrap_or((rest, ""));
            let mn = mn.to_ascii_uppercase();
            let ops = split_operands(ops_text);
            let ctx = Ctx { labels: &labels, here, final_pass, line: ln + 1 };
            if let Some(l) = &label {
                if mn != "EQU" {
                    if final_pass && defined.contains_key(l) {
                        return ctx.err(format!("label {l} defined twice"));
                    }
                    defined.insert(l.clone(), here);
                }
            }
            let start = here;
            let mut out: Vec<u8> = Vec::new();
            let even = |ctx: &Ctx| -> Result<(), AsmError> {
                if ctx.here & 1 != 0 {
                    ctx.err("a microinstruction or DW at an odd address (use EVEN)")
                } else {
                    Ok(())
                }
            };
            match mn.as_str() {
                "" => {}
                "ORG" => {
                    here = ctx.expr(ops.first().copied().unwrap_or(""))? as u16;
                }
                "EQU" => {
                    let Some(l) = &label else {
                        return ctx.err("EQU needs a label");
                    };
                    defined.insert(l.clone(), ctx.expr(ops.first().copied().unwrap_or(""))? as u16);
                }
                "EVEN" => {
                    if here & 1 != 0 {
                        out.push(0);
                    }
                }
                "DW" => {
                    even(&ctx)?;
                    for o in &ops {
                        let v = ctx.expr(o)? as u16;
                        out.extend_from_slice(&v.to_be_bytes());
                    }
                }
                "DB" => {
                    for o in &ops {
                        out.push(ctx.byte(o)? as u8);
                    }
                }
                "DS" => {
                    let n = ctx.expr(ops.first().copied().unwrap_or(""))?;
                    out.resize(n as usize, 0);
                }
                "TEXT" => {
                    let t = ops_text.trim();
                    let Some(s) = t.strip_prefix('\'').and_then(|r| r.strip_suffix('\'')) else {
                        return ctx.err("TEXT 'CHARACTERS'");
                    };
                    for c in s.chars() {
                        match display_code(c) {
                            Some(b) => out.push(b),
                            None => return ctx.err(format!("no 5100 display code known for {c:?}")),
                        }
                    }
                }
                "JR" => {
                    // a one-word relative jump: ADDI R0 or SUBI R0 (R0 already points past it), MOVE R0,R0 for +0
                    even(&ctx)?;
                    if ops.len() != 1 {
                        return ctx.err("JR target");
                    }
                    let off = ctx.expr(ops[0])? - (here as i64 + 2);
                    let w: u16 = if !final_pass || off == 0 {
                        0x0004
                    } else if (1..=256).contains(&off) && off % 2 == 0 {
                        0xa000 | (off - 1) as u16
                    } else if (-256..=-1).contains(&off) && off % 2 == 0 {
                        0xf000 | (-off - 1) as u16
                    } else {
                        return ctx.err(format!("JR target {} is {off} bytes away (even, -256..256)", ops[0]));
                    };
                    out.extend_from_slice(&w.to_be_bytes());
                }
                "JMP" => {
                    even(&ctx)?;
                    if ops.len() != 1 {
                        return ctx.err("JMP target");
                    }
                    out.extend_from_slice(&0xd008u16.to_be_bytes());
                    out.extend_from_slice(&(ctx.expr(ops[0])? as u16).to_be_bytes());
                }
                _ => {
                    even(&ctx)?;
                    let w = encode(&ctx, &mn, &ops)?;
                    out.extend_from_slice(&w.to_be_bytes());
                }
            }
            for (k, b) in out.iter().enumerate() {
                mem.push((start.wrapping_add(k as u16), *b));
            }
            if mn != "ORG" && mn != "EQU" {
                here = here.wrapping_add(out.len() as u16);
            }
            if final_pass {
                let hex: String = out.iter().take(6).map(|b| format!("{b:02X}")).collect();
                listing.push(format!("{start:04X}  {hex:<12}  {}", raw.trim_end()));
            }
        }
        labels = defined;
        if final_pass {
            if let (Some(lo), Some(hi)) = (mem.iter().map(|m| m.0).min(), mem.iter().map(|m| m.0).max()) {
                let mut bytes = vec![0u8; (hi - lo) as usize + 1];
                for (a, b) in &mem {
                    bytes[(a - lo) as usize] = *b;
                }
                prog.origin = lo;
                prog.bytes = bytes;
            }
            prog.listing = listing;
        }
    }
    prog.labels = labels;
    Ok(prog)
}
