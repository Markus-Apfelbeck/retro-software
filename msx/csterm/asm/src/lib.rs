//! z80asm: a small two-pass Z80 / R800 assembler.
//!
//! The language is the project's first Z80 assembler (TypeScript, MIT), unchanged:
//! the same source assembles to the same bytes with both (a cross-check test holds them together).
//! Five extensions, used by CSTERM and the MSX RS-232C firmware:
//!
//! 1. `CPU Z80` / `CPU R800`: under R800, `MULUB A,r` and `MULUW HL,ss` (turbo R Technical Handbook
//!    A.8). The default at the start of every pass is Z80.
//! 2. `name MACRO p1,p2` … `ENDM`; a line `name a,b` expands the body with the parameters replaced
//!    (whole identifiers, outside strings). A dot label *defined* in the body is unique per
//!    expansion (`.x` becomes `.x@<n>`); other dot labels keep referring to the enclosing scope.
//! 3. `REPT n` … `ENDR`: the lines n times. `n` is read when the source is read, so it may use
//!    numbers and `-D` symbols only.
//! 4. `BANK n`: from here the output goes to bank n (file offset n × 16 KB, MegaROM pages);
//!    `ORG addr` inside a bank sets the address the code runs at and the place
//!    `n × 16 KB + (addr mod 16 KB)`. A bank that overflows is an error. `BANK(label)` is the bank a
//!    label was defined in. Once a bank is used, the image starts at file offset 0.
//! 5. `-D NAME=value` symbols for `IF` (existed) and deterministic output (no time stamps).
//!
//! Source lines: `[label[:]] [mnemonic operand[,operand]] [; comment]`. See README.md.

pub mod encode;
pub mod expr;

use encode::{encode, is_mnemonic, parse_operand, Item, Kind, Operand};
use expr::{evaluate, is_id_part, is_id_start, parse_expr, read_string, Ctx, Expr};
use std::collections::{BTreeMap, HashMap, HashSet};

#[derive(Debug, Clone, PartialEq)]
pub struct AsmError {
    pub file: String,
    pub line: usize,
    pub message: String,
}

impl std::fmt::Display for AsmError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}:{}: {}", self.file, self.line, self.message)
    }
}

impl std::error::Error for AsmError {}

/// Reads an INCLUDE or INCBIN file by its name (relative paths already joined).
pub type ReadFile<'a> = &'a dyn Fn(&str) -> Result<Vec<u8>, String>;

#[derive(Default)]
pub struct Options<'a> {
    /// The source's name in messages and the base of relative INCLUDE and INCBIN paths.
    pub file: Option<String>,
    pub read_file: Option<ReadFile<'a>>,
    /// Symbols defined before the first line.
    pub defines: Vec<(String, i64)>,
}

#[derive(Debug, Clone)]
pub struct Output {
    /// The bytes from `origin` to the highest place written; unwritten gaps are 0.
    pub bytes: Vec<u8>,
    /// The lowest place written (0 when banks are used).
    pub origin: usize,
    pub symbols: BTreeMap<String, i64>,
    /// One line per source line that produced bytes or defined a symbol: address, bytes, source.
    pub listing: Vec<String>,
}

impl Output {
    /// The symbol file: `HHHH name`, by value then name.
    pub fn symbol_file(&self) -> String {
        let mut v: Vec<(&String, &i64)> = self.symbols.iter().collect();
        v.sort_by(|a, b| a.1.cmp(b.1).then(a.0.cmp(b.0)));
        // as the first implementation writes it: the lines joined, then one newline (so "\n" when empty)
        let lines: Vec<String> = v.iter().map(|(n, x)| format!("{} {}", hex(**x, 4), n)).collect();
        lines.join("\n") + "\n"
    }
}

const DIRECTIVES: [&str; 26] = [
    "ORG", "EQU", "DB", "DEFB", "DEFM", "DW", "DEFW", "DS", "DEFS", "ALIGN", "INCBIN", "INCLUDE", "PHASE", "DEPHASE", "IF", "ELSE", "ENDIF", "ASSERT", "END",
    // extensions
    "CPU", "MACRO", "ENDM", "REPT", "ENDR", "BANK", "",
];

/// Names an operand reads as a register or a condition: a label of that name could never be used.
const RESERVED: [&str; 23] = ["A", "B", "C", "D", "E", "H", "L", "I", "R", "BC", "DE", "HL", "SP", "AF", "IX", "IY", "NZ", "Z", "NC", "PO", "PE", "P", "M"];

fn is_directive(up: &str) -> bool {
    !up.is_empty() && DIRECTIVES.contains(&up)
}

#[derive(Clone, Debug)]
struct Line {
    file: String,
    line: usize,
    text: String,
    label: Option<String>,
    op: Option<String>,
    args: Vec<String>,
    operands: Option<Vec<Operand>>,
    exprs: Vec<Option<Ex>>,
    data: Option<Vec<u8>>,
}

#[derive(Clone, Debug)]
enum Ex {
    E(Expr),
    S(String),
}

fn ends_with_af(s: &[char]) -> bool {
    let n = s.len();
    n >= 2 && s[n - 2].eq_ignore_ascii_case(&'a') && s[n - 1].eq_ignore_ascii_case(&'f')
}

/// Cuts a comment off (a semicolon outside quotes).
fn strip_comment(s: &str) -> String {
    let c: Vec<char> = s.chars().collect();
    let mut i = 0;
    while i < c.len() {
        let ch = c[i];
        if ch == '\'' || ch == '"' {
            // AF' is a register, not the start of a string
            if ch == '\'' && ends_with_af(&c[..i]) {
                i += 1;
                continue;
            }
            match read_string(&c, i) {
                Ok((_, end)) => i = end - 1,
                Err(_) => return s.to_string(),
            }
        } else if ch == ';' {
            return c[..i].iter().collect();
        }
        i += 1;
    }
    s.to_string()
}

/// Splits operands at commas outside quotes and parentheses.
fn split_args(s: &str) -> Result<Vec<String>, String> {
    let c: Vec<char> = s.chars().collect();
    let mut out = Vec::new();
    let mut depth = 0i32;
    let mut start = 0;
    let mut i = 0;
    while i < c.len() {
        let ch = c[i];
        if ch == '\'' || ch == '"' {
            let before: String = c[start..i].iter().collect();
            let t: Vec<char> = before.trim().chars().collect();
            if !(ch == '\'' && ends_with_af(&t)) {
                i = read_string(&c, i)?.1 - 1;
            }
        } else if ch == '(' {
            depth += 1;
        } else if ch == ')' {
            depth -= 1;
        } else if ch == ',' && depth == 0 {
            out.push(c[start..i].iter().collect::<String>().trim().to_string());
            start = i + 1;
        }
        i += 1;
    }
    let last = c[start..].iter().collect::<String>().trim().to_string();
    if !last.is_empty() || !out.is_empty() {
        out.push(last);
    }
    Ok(out)
}

/// The leading name of `s` (`[A-Za-z_.@?][A-Za-z0-9_.@?]*`), or "".
fn name_at(s: &str) -> &str {
    let mut end = 0;
    for (i, ch) in s.char_indices() {
        let ok = if i == 0 { is_id_start(ch) } else { is_id_part(ch) };
        if !ok {
            break;
        }
        end = i + ch.len_utf8();
    }
    &s[..end]
}

fn parse_line(raw: &str, file: &str, line: usize, macros: &HashSet<String>) -> Result<Line, AsmError> {
    let err = |m: String| AsmError { file: file.into(), line, message: m };
    let mut out = Line { file: file.into(), line, text: raw.into(), label: None, op: None, args: vec![], operands: None, exprs: vec![], data: None };
    let stripped = strip_comment(raw);
    let mut s = stripped.trim().to_string();
    if s.is_empty() {
        return Ok(out);
    }
    let known = |up: &str| is_mnemonic(up) || is_directive(up) || macros.contains(up);
    let first = name_at(&s).to_string();
    if !first.is_empty() {
        let rest = s[first.len()..].to_string();
        let up = first.to_ascii_uppercase();
        let defines_macro = name_at(rest.trim_start()).eq_ignore_ascii_case("MACRO") && !first.eq_ignore_ascii_case("MACRO");
        if let Some(r) = rest.strip_prefix(':') {
            out.label = Some(first.clone());
            s = r.trim().to_string();
        } else if !known(&up) || defines_macro {
            out.label = Some(first.clone());
            s = rest.trim().to_string();
        }
    }
    if s.is_empty() {
        return Ok(out);
    }
    if s.starts_with('=') && out.label.is_some() {
        out.op = Some("EQU".into());
        out.args = vec![s[1..].trim().to_string()];
        return Ok(out);
    }
    let word = name_at(&s).to_string();
    let op = word.to_ascii_uppercase();
    // a first word without a colon was taken as a label; if no statement follows it, it was meant as one
    if !known(&op) {
        let shown = if !first.is_empty() && !raw.contains(&format!("{first}:")) { first } else if !word.is_empty() { word } else { s.clone() };
        return Err(err(format!("unknown mnemonic or directive {shown}")));
    }
    out.op = Some(op);
    out.args = split_args(s[word.len()..].trim()).map_err(err)?;
    Ok(out)
}

fn string_arg(arg: &str, l: &Line) -> Result<String, AsmError> {
    let err = |m: String| AsmError { file: l.file.clone(), line: l.line, message: m };
    if !(arg.starts_with('"') || arg.starts_with('\'')) {
        return Err(err(format!("a quoted file name is expected, not {arg}")));
    }
    let c: Vec<char> = arg.chars().collect();
    let (text, end) = read_string(&c, 0).map_err(err)?;
    if end != c.len() {
        return Err(err(format!("unexpected text after {text:?}")));
    }
    Ok(text)
}

fn dir_of(file: &str) -> &str {
    match file.rfind('/') {
        Some(i) => &file[..=i],
        None => "",
    }
}

fn hex(v: i64, n: usize) -> String {
    let s = format!("{:0width$X}", (v as i32) as u32, width = n);
    s[s.len() - n..].to_string()
}

struct Macro {
    params: Vec<String>,
    body: Vec<(String, String, usize)>,
}

/// Replaces whole identifiers outside strings.
fn substitute(text: &str, map: &HashMap<String, String>) -> String {
    let c: Vec<char> = text.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < c.len() {
        let ch = c[i];
        if ch == ';' {
            out.extend(&c[i..]);
            break;
        }
        if (ch == '"' || ch == '\'') && !(ch == '\'' && ends_with_af(&c[..i])) {
            if let Ok((_, end)) = read_string(&c, i) {
                out.extend(&c[i..end]);
                i = end;
                continue;
            }
        }
        if is_id_start(ch) && (i == 0 || !is_id_part(c[i - 1])) {
            let mut j = i + 1;
            while j < c.len() && is_id_part(c[j]) {
                j += 1;
            }
            let w: String = c[i..j].iter().collect();
            match map.get(&w) {
                Some(r) => out.push_str(r),
                None => out.push_str(&w),
            }
            i = j;
            continue;
        }
        out.push(ch);
        i += 1;
    }
    out
}

struct Reader<'a> {
    opts: &'a Options<'a>,
    macros: HashMap<String, Macro>,
    names: HashSet<String>,
    expansions: usize,
}

impl Reader<'_> {
    /// Reads lines (with their INCLUDEs, macro and REPT expansions) into one list.
    fn read(&mut self, rows: Vec<(String, String, usize)>, depth: usize, out: &mut Vec<Line>) -> Result<bool, AsmError> {
        if depth > 16 {
            let (f, _, n) = rows.first().cloned().unwrap_or_default();
            return Err(AsmError { file: f, line: n, message: "INCLUDE nested deeper than 16".into() });
        }
        let mut i = 0;
        while i < rows.len() {
            let (file, raw, n) = rows[i].clone();
            let l = parse_line(&raw, &file, n, &self.names)?;
            let err = |m: String| AsmError { file: file.clone(), line: n, message: m };
            match l.op.as_deref() {
                Some("INCLUDE") => {
                    let Some(rf) = self.opts.read_file else { return Err(err("INCLUDE needs a readFile option".into())) };
                    let name = format!("{}{}", dir_of(&file), string_arg(l.args.first().map(|s| s.as_str()).unwrap_or(""), &l)?);
                    if l.label.is_some() {
                        out.push(Line { op: None, args: vec![], ..l.clone() });
                    }
                    let data = rf(&name).map_err(err)?;
                    let text = String::from_utf8_lossy(&data).to_string();
                    let sub = split_rows(&text, &name);
                    if self.read(sub, depth + 1, out)? {
                        return Ok(true);
                    }
                }
                Some("END") => {
                    if l.label.is_some() {
                        out.push(Line { op: None, args: vec![], ..l });
                    }
                    return Ok(true);
                }
                Some("MACRO") => {
                    let Some(name) = l.label.clone() else { return Err(err("MACRO needs a name".into())) };
                    let params: Vec<String> = l.args.iter().filter(|a| !a.is_empty()).cloned().collect();
                    let mut body = Vec::new();
                    let mut nest = 0;
                    i += 1;
                    loop {
                        let Some(r) = rows.get(i) else { return Err(err(format!("MACRO {name} without ENDM"))) };
                        let w = first_op_word(&r.1);
                        if w == "MACRO" {
                            nest += 1;
                        }
                        if w == "ENDM" {
                            if nest == 0 {
                                break;
                            }
                            nest -= 1;
                        }
                        body.push(r.clone());
                        i += 1;
                    }
                    let up = name.to_ascii_uppercase();
                    if is_mnemonic(&up) || is_directive(&up) || self.names.contains(&up) {
                        return Err(err(format!("MACRO {name}: the name is taken")));
                    }
                    self.names.insert(up.clone());
                    self.macros.insert(up, Macro { params, body });
                }
                Some("ENDM") => return Err(err("ENDM without MACRO".into())),
                Some("ENDR") => return Err(err("ENDR without REPT".into())),
                Some("REPT") => {
                    if l.args.len() != 1 {
                        return Err(err("REPT takes one count".into()));
                    }
                    let count = self.read_time_value(&l.args[0]).map_err(err)?;
                    if !(0..=65536).contains(&count) {
                        return Err(err(format!("REPT of {count}")));
                    }
                    let mut body = Vec::new();
                    let mut nest = 0;
                    i += 1;
                    loop {
                        let Some(r) = rows.get(i) else { return Err(err("REPT without ENDR".into())) };
                        let w = first_op_word(&r.1);
                        if w == "REPT" {
                            nest += 1;
                        }
                        if w == "ENDR" {
                            if nest == 0 {
                                break;
                            }
                            nest -= 1;
                        }
                        body.push(r.clone());
                        i += 1;
                    }
                    if l.label.is_some() {
                        out.push(Line { op: None, args: vec![], ..l.clone() });
                    }
                    for _ in 0..count {
                        let rows2 = self.uniquify(&body, &HashMap::new());
                        if self.read(rows2, depth + 1, out)? {
                            return Ok(true);
                        }
                    }
                }
                Some(op) if self.macros.contains_key(op) => {
                    let m = &self.macros[op];
                    if l.args.len() > m.params.len() {
                        return Err(err(format!("{op} takes {} argument(s), not {}", m.params.len(), l.args.len())));
                    }
                    let mut map = HashMap::new();
                    for (k, p) in m.params.iter().enumerate() {
                        map.insert(p.clone(), l.args.get(k).cloned().unwrap_or_default());
                    }
                    let body = m.body.clone();
                    if l.label.is_some() {
                        out.push(Line { op: None, args: vec![], ..l.clone() });
                    }
                    let rows2 = self.uniquify(&body, &map);
                    if self.read(rows2, depth + 1, out)? {
                        return Ok(true);
                    }
                }
                _ => out.push(l),
            }
            i += 1;
        }
        Ok(false)
    }

    /// One expansion: parameters replaced, dot labels defined in the body made unique.
    fn uniquify(&mut self, body: &[(String, String, usize)], params: &HashMap<String, String>) -> Vec<(String, String, usize)> {
        self.expansions += 1;
        let mut map = params.clone();
        for (_, raw, _) in body {
            let s = strip_comment(raw);
            let t = s.trim();
            let w = name_at(t);
            if w.starts_with('.') && (t[w.len()..].starts_with(':') || !(is_mnemonic(&w.to_ascii_uppercase()) || is_directive(&w.to_ascii_uppercase()))) {
                map.insert(w.to_string(), format!("{w}@{}", self.expansions));
            }
        }
        body.iter().map(|(f, raw, n)| (f.clone(), substitute(raw, &map), *n)).collect()
    }

    fn read_time_value(&self, text: &str) -> Result<i64, String> {
        struct D<'b>(&'b [(String, i64)]);
        impl Ctx for D<'_> {
            fn here(&self) -> i64 {
                0
            }
            fn lookup(&mut self, name: &str) -> Option<i64> {
                self.0.iter().find(|(n, _)| n == name).map(|x| x.1)
            }
            fn bank_of(&mut self, _: &Expr) -> Option<i64> {
                None
            }
        }
        let e = parse_expr(text)?;
        let mut ctx = D(&self.opts.defines);
        let mut missing = None;
        check_syms(&e, &mut |n| {
            if ctx.0.iter().all(|(m, _)| m != n) {
                missing = Some(n.to_string());
            }
        });
        if let Some(m) = missing {
            return Err(format!("REPT count: {m} is not known when the source is read (numbers and -D symbols only)"));
        }
        evaluate(&e, &mut ctx)
    }
}

fn check_syms(e: &Expr, f: &mut dyn FnMut(&str)) {
    match e {
        Expr::Sym(n) => f(n),
        Expr::Un(_, a) => check_syms(a, f),
        Expr::Bin(_, a, b) => {
            check_syms(a, f);
            check_syms(b, f);
        }
        _ => {}
    }
}

/// The upper-case statement word of a raw line (after an optional label), for block matching.
fn first_op_word(raw: &str) -> String {
    let s = strip_comment(raw);
    let mut t = s.trim();
    let w = name_at(t);
    let up = w.to_ascii_uppercase();
    if ["MACRO", "ENDM", "REPT", "ENDR"].contains(&up.as_str()) {
        return up;
    }
    t = t[w.len()..].trim_start();
    let t = t.strip_prefix(':').unwrap_or(t).trim_start();
    name_at(t).to_ascii_uppercase()
}

fn split_rows(text: &str, file: &str) -> Vec<(String, String, usize)> {
    let mut v: Vec<&str> = text.split('\n').collect();
    if v.is_empty() {
        v.push("");
    }
    v.iter().enumerate().map(|(i, r)| (file.to_string(), r.strip_suffix('\r').unwrap_or(r).to_string(), i + 1)).collect()
}

struct IfFrame {
    active: bool,
    parent: bool,
    seen_else: bool,
    file: String,
    line: usize,
}

struct PassCtx<'a> {
    here: i64,
    scope: &'a str,
    defined: &'a HashMap<String, i64>,
    symbols: &'a HashMap<String, i64>,
    banks: &'a HashMap<String, i64>,
    prev_banks: &'a HashMap<String, i64>,
    unknown: Option<String>,
}

impl PassCtx<'_> {
    fn full(&self, name: &str) -> String {
        if name.starts_with('.') {
            format!("{}{}", self.scope, name)
        } else {
            name.to_string()
        }
    }
}

impl Ctx for PassCtx<'_> {
    fn here(&self) -> i64 {
        self.here
    }
    fn lookup(&mut self, name: &str) -> Option<i64> {
        let n = self.full(name);
        let v = self.defined.get(&n).or_else(|| self.symbols.get(&n)).copied();
        if v.is_none() {
            self.unknown = Some(n);
        }
        v
    }
    fn bank_of(&mut self, e: &Expr) -> Option<i64> {
        let Expr::Sym(name) = e else {
            self.unknown = Some("BANK() of something that is no label".into());
            return None;
        };
        let n = self.full(name);
        let v = self.banks.get(&n).or_else(|| self.prev_banks.get(&n)).copied();
        if v.is_none() {
            self.unknown = Some(n);
        }
        v
    }
}

const MAX_OUT: usize = 4 * 1024 * 1024;

pub fn assemble(source: &str, opts: &Options) -> Result<Output, AsmError> {
    let file = opts.file.clone().unwrap_or_else(|| "<source>".into());
    let mut reader = Reader { opts, macros: HashMap::new(), names: HashSet::new(), expansions: 0 };
    let mut lines = Vec::new();
    reader.read(split_rows(source, &file), 0, &mut lines)?;
    let defines: HashMap<String, i64> = opts.defines.iter().cloned().collect();
    let mut symbols: HashMap<String, i64> = defines.clone();
    let mut banks: HashMap<String, i64> = HashMap::new();
    let mut settled = false;
    for _ in 0..16 {
        let (next, nb, _) = pass(&mut lines, opts, &defines, &symbols, &banks, false)?;
        settled = next == symbols && nb == banks;
        symbols = next;
        banks = nb;
        if settled {
            break;
        }
    }
    if !settled {
        return Err(AsmError { file, line: 1, message: "the symbols do not settle (a definition that depends on itself?)".into() });
    }
    let (symbols, _, out) = pass(&mut lines, opts, &defines, &symbols, &banks, true)?;
    let mut out = out.unwrap();
    out.symbols = symbols.into_iter().collect();
    Ok(out)
}

#[allow(clippy::type_complexity)]
fn pass(
    lines: &mut [Line],
    opts: &Options,
    defines: &HashMap<String, i64>,
    symbols: &HashMap<String, i64>,
    prev_banks: &HashMap<String, i64>,
    last: bool,
) -> Result<(HashMap<String, i64>, HashMap<String, i64>, Option<Output>), AsmError> {
    let mut defined: HashMap<String, i64> = defines.clone();
    let mut banks: HashMap<String, i64> = HashMap::new();
    let mut loc: i64 = 0; // the address the code runs at ($)
    let mut out: usize = 0; // where it lands in the output
    let mut scope = String::new();
    let mut ifs: Vec<IfFrame> = Vec::new();
    let mut listing: Vec<String> = Vec::new();
    let mut mem: Vec<u8> = vec![0; 0x10000];
    let mut lo = usize::MAX;
    let mut hi: Option<usize> = None;
    let mut r800 = false;
    let mut bank: Option<i64> = None;
    // loc - out since the last ORG or BANK: DEPHASE returns to it
    let mut delta: i64 = 0;

    for l in lines.iter_mut() {
        let fail = {
            let (f, n) = (l.file.clone(), l.line);
            move |m: String| AsmError { file: f.clone(), line: n, message: m }
        };
        let here = loc;
        let full = |name: &str, scope: &str| if name.starts_with('.') { format!("{scope}{name}") } else { name.to_string() };

        macro_rules! ctx {
            () => {
                PassCtx { here, scope: &scope, defined: &defined, symbols, banks: &banks, prev_banks, unknown: None }
            };
        }
        // an expression, parsed once and kept
        macro_rules! expr {
            ($i:expr) => {{
                let i: usize = $i;
                if l.exprs.len() <= i {
                    l.exprs.resize(i + 1, None);
                }
                if l.exprs[i].is_none() {
                    let e = parse_expr(&l.args[i]).map_err(&fail)?;
                    l.exprs[i] = Some(Ex::E(e));
                }
                match l.exprs[i].clone().unwrap() {
                    Ex::E(e) => e,
                    Ex::S(_) => unreachable!(),
                }
            }};
        }
        // a value: undefined symbols are an error in the last pass only
        let ev = |e: &Expr, ctx: &mut PassCtx| -> Result<(i64, bool), AsmError> {
            let v = evaluate(e, ctx).map_err(&fail)?;
            let unknown = ctx.unknown.clone();
            if let (Some(u), true) = (&unknown, last) {
                return Err(fail(format!("undefined symbol {u}")));
            }
            Ok((v, unknown.is_some()))
        };
        // a value that must be known in the pass that uses it (a size, an address, a condition)
        let ev_now = |e: &Expr, what: &str, ctx: &mut PassCtx| -> Result<i64, AsmError> {
            let v = evaluate(e, ctx).map_err(&fail)?;
            if let (Some(u), true) = (&ctx.unknown, last) {
                return Err(fail(format!("{what}: undefined symbol {u}")));
            }
            Ok(v)
        };

        let active = ifs.last().map(|f| f.active).unwrap_or(true);
        match l.op.as_deref() {
            Some("IF") => {
                let v = if active {
                    let e = expr!(0);
                    ev_now(&e, "IF", &mut ctx!())?
                } else {
                    0
                };
                ifs.push(IfFrame { active: active && v != 0, parent: active, seen_else: false, file: l.file.clone(), line: l.line });
                continue;
            }
            Some("ELSE") => {
                let Some(top) = ifs.last_mut() else { return Err(fail("ELSE without IF".into())) };
                if top.seen_else {
                    return Err(fail("a second ELSE".into()));
                }
                top.seen_else = true;
                top.active = top.parent && !top.active;
                continue;
            }
            Some("ENDIF") => {
                if ifs.pop().is_none() {
                    return Err(fail("ENDIF without IF".into()));
                }
                continue;
            }
            _ => {}
        }
        if !active {
            continue;
        }

        let define = |name: &str, v: i64, scope: &str, bank: Option<i64>, defined: &mut HashMap<String, i64>, banks: &mut HashMap<String, i64>| -> Result<(), AsmError> {
            if RESERVED.contains(&name.to_ascii_uppercase().as_str()) {
                return Err(fail(format!("{name} is a register or a condition and cannot be a label")));
            }
            let n = full(name, scope);
            if defined.contains_key(&n) {
                return Err(fail(format!("{n} is defined twice")));
            }
            defined.insert(n.clone(), v);
            if let Some(b) = bank {
                banks.insert(n, b);
            }
            Ok(())
        };

        if l.op.as_deref() == Some("EQU") {
            let Some(label) = l.label.clone() else { return Err(fail("EQU needs a name".into())) };
            if l.args.len() != 1 {
                return Err(fail("EQU takes one expression".into()));
            }
            let e = expr!(0);
            let (v, unknown) = ev(&e, &mut ctx!())?;
            // a value that rests on an undefined symbol is not a definition yet
            if !unknown {
                // an EQU is a constant: it lives in no bank
                define(&label, v, &scope, None, &mut defined, &mut banks)?;
            }
            listing.push(format!("{}                {}", hex(v, 4), l.text));
            continue;
        }
        if let Some(label) = l.label.clone() {
            if !label.starts_with('.') {
                scope = label.clone();
            }
            define(&label, loc, &scope, bank, &mut defined, &mut banks)?;
        }
        let Some(op) = l.op.clone() else {
            if l.label.is_some() {
                listing.push(format!("{}                {}", hex(here, 4), l.text));
            }
            continue;
        };

        let start_out = out;
        let mut emitted: Vec<u8> = Vec::new();
        let bank_end = bank.map(|b| (b as usize + 1) * 0x4000);
        let mut emit = |v: i64, out: &mut usize, loc: &mut i64, mem: &mut Vec<u8>, lo: &mut usize, hi: &mut Option<usize>| -> Result<(), AsmError> {
            match bank_end {
                Some(end) if *out >= end => return Err(fail(format!("bank {} is full (past 16 KB)", end / 0x4000 - 1))),
                None if *out > 0xffff => return Err(fail("output runs past FFFFh".into())),
                _ => {}
            }
            if *out >= MAX_OUT {
                return Err(fail("output runs past 4 MB".into()));
            }
            if *out >= mem.len() {
                mem.resize((*out + 1).next_power_of_two().max(0x10000), 0);
            }
            mem[*out] = (v & 0xff) as u8;
            emitted.push((v & 0xff) as u8);
            if *out < *lo {
                *lo = *out;
            }
            if hi.map(|h| *out > h).unwrap_or(true) {
                *hi = Some(*out);
            }
            *out += 1;
            *loc += 1;
            Ok(())
        };
        macro_rules! emit {
            ($v:expr) => {
                emit($v, &mut out, &mut loc, &mut mem, &mut lo, &mut hi)?
            };
        }

        match op.as_str() {
            "ORG" => {
                if l.args.len() != 1 {
                    return Err(fail("ORG takes one address".into()));
                }
                let e = expr!(0);
                let a = ev_now(&e, "ORG", &mut ctx!())? & 0xffff;
                loc = a;
                out = match bank {
                    Some(b) => b as usize * 0x4000 + (a as usize & 0x3fff),
                    None => a as usize,
                };
                delta = loc - out as i64;
            }
            "PHASE" => {
                if l.args.len() != 1 {
                    return Err(fail("PHASE takes one address".into()));
                }
                let e = expr!(0);
                loc = ev_now(&e, "PHASE", &mut ctx!())? & 0xffff;
            }
            "DEPHASE" => {
                loc = out as i64 + delta;
            }
            "CPU" => {
                let a = l.args.first().map(|s| s.to_ascii_uppercase()).unwrap_or_default();
                if l.args.len() != 1 || !(a == "Z80" || a == "R800") {
                    return Err(fail("CPU takes Z80 or R800".into()));
                }
                r800 = a == "R800";
            }
            "BANK" => {
                if l.args.len() != 1 {
                    return Err(fail("BANK takes one bank number".into()));
                }
                let e = expr!(0);
                let b = ev_now(&e, "BANK", &mut ctx!())?;
                if !(0..256).contains(&b) {
                    return Err(fail(format!("bank {b} is not 0 to 255")));
                }
                if bank.is_none() && hi.is_some() {
                    return Err(fail("BANK after output outside banks: put BANK 0 before the first byte".into()));
                }
                bank = Some(b);
                out = b as usize * 0x4000;
                delta = loc - out as i64;
                lo = 0;
            }
            "DB" | "DEFB" | "DEFM" => {
                if l.args.is_empty() {
                    return Err(fail(format!("{op} needs a value")));
                }
                for i in 0..l.args.len() {
                    let a = l.args[i].clone();
                    if a.is_empty() {
                        return Err(fail("an empty value".into()));
                    }
                    if l.exprs.len() <= i {
                        l.exprs.resize(i + 1, None);
                    }
                    if l.exprs[i].is_none() && (a.starts_with('"') || a.starts_with('\'')) {
                        // a whole operand in quotes is a string (one character in single quotes is a number all the same)
                        let c: Vec<char> = a.chars().collect();
                        if let Ok((text, end)) = read_string(&c, 0) {
                            if end == c.len() && !(c[0] == '\'' && text.chars().count() == 1) {
                                l.exprs[i] = Some(Ex::S(text));
                            }
                        }
                    }
                    if let Some(Ex::S(s)) = l.exprs[i].clone() {
                        for ch in s.chars() {
                            if ch as u32 > 0xff {
                                return Err(fail(format!("character {:?} is not a byte", ch.to_string())));
                            }
                            emit!(ch as i64);
                        }
                    } else {
                        let e = expr!(i);
                        let (v, _) = ev(&e, &mut ctx!())?;
                        if last && !(-128..=255).contains(&v) {
                            return Err(fail(format!("{v} does not fit a byte")));
                        }
                        emit!(v);
                    }
                }
            }
            "DW" | "DEFW" => {
                if l.args.is_empty() {
                    return Err(fail(format!("{op} needs a value")));
                }
                for i in 0..l.args.len() {
                    if l.args[i].is_empty() {
                        return Err(fail("an empty value".into()));
                    }
                    let e = expr!(i);
                    let (v, _) = ev(&e, &mut ctx!())?;
                    if last && !(-32768..=65535).contains(&v) {
                        return Err(fail(format!("{v} does not fit a word")));
                    }
                    emit!(v);
                    emit!((v as i32 >> 8) as i64);
                }
            }
            "DS" | "DEFS" | "ALIGN" => {
                if l.args.is_empty() || l.args.len() > 2 {
                    return Err(fail(format!("{op} takes a count and an optional fill byte")));
                }
                let e = expr!(0);
                let mut n = ev_now(&e, &op, &mut ctx!())?;
                let fill = if l.args.len() == 2 {
                    let e = expr!(1);
                    ev(&e, &mut ctx!())?.0
                } else {
                    0
                };
                if op == "ALIGN" {
                    if n <= 0 {
                        return Err(fail("ALIGN needs a positive number".into()));
                    }
                    n = (n - loc % n) % n;
                }
                if !(0..=0x10000).contains(&n) {
                    return Err(fail(format!("{op} of {n} bytes")));
                }
                for _ in 0..n {
                    emit!(fill);
                }
            }
            "INCBIN" => {
                if l.args.is_empty() || l.args.len() > 3 {
                    return Err(fail("INCBIN takes a file name, an optional offset and an optional length".into()));
                }
                if l.data.is_none() {
                    let Some(rf) = opts.read_file else { return Err(fail("INCBIN needs a readFile option".into())) };
                    let name = format!("{}{}", dir_of(&l.file), string_arg(&l.args[0], l)?);
                    l.data = Some(rf(&name).map_err(&fail)?);
                }
                let off = if l.args.len() > 1 {
                    let e = expr!(1);
                    ev_now(&e, "INCBIN", &mut ctx!())?
                } else {
                    0
                };
                let dlen = l.data.as_ref().unwrap().len() as i64;
                let len = if l.args.len() > 2 {
                    let e = expr!(2);
                    ev_now(&e, "INCBIN", &mut ctx!())?
                } else {
                    dlen - off
                };
                if off < 0 || len < 0 || off + len > dlen {
                    return Err(fail(format!("INCBIN: {off}+{len} is outside the file's {dlen} bytes")));
                }
                let data = l.data.clone().unwrap();
                for b in &data[off as usize..(off + len) as usize] {
                    emit!(*b as i64);
                }
            }
            "ASSERT" => {
                if l.args.is_empty() || l.args.len() > 2 {
                    return Err(fail("ASSERT takes an expression and an optional message".into()));
                }
                let e = expr!(0);
                let (v, _) = ev(&e, &mut ctx!())?;
                if last && v == 0 {
                    let msg = if l.args.len() == 2 { string_arg(&l.args[1], l)? } else { l.args[0].clone() };
                    return Err(fail(format!("assertion failed: {msg}")));
                }
            }
            _ => {
                if l.operands.is_none() {
                    let mut ops = Vec::new();
                    for a in &l.args {
                        if a.is_empty() {
                            return Err(fail("an empty operand".into()));
                        }
                        ops.push(parse_operand(a).map_err(&fail)?);
                    }
                    l.operands = Some(ops);
                }
                let ops = l.operands.clone().unwrap();
                let items = {
                    let mut c = ctx!();
                    let mut value = |e: &Expr| -> Result<i64, String> {
                        c.unknown = None;
                        let v = evaluate(e, &mut c)?;
                        if let (Some(u), true) = (&c.unknown, last) {
                            return Err(format!("{op}: undefined symbol {u}"));
                        }
                        Ok(v)
                    };
                    encode(&op, &ops, r800, &mut value).map_err(&fail)?
                };
                for it in items {
                    match it {
                        Item::Byte(b) => emit!(b as i64),
                        Item::Val(e, k) => {
                            let (v, _) = ev(&e, &mut ctx!())?;
                            match k {
                                Kind::W => {
                                    if last && !(-32768..=65535).contains(&v) {
                                        return Err(fail(format!("{v} does not fit a word")));
                                    }
                                    emit!(v);
                                    emit!((v as i32 >> 8) as i64);
                                }
                                Kind::B => {
                                    if last && !(-128..=255).contains(&v) {
                                        return Err(fail(format!("{v} does not fit a byte")));
                                    }
                                    emit!(v);
                                }
                                Kind::D => {
                                    if last && !(-128..=127).contains(&v) {
                                        return Err(fail(format!("index displacement {v} is not -128 to 127")));
                                    }
                                    emit!(v);
                                }
                                Kind::Rel => {
                                    let d = v - (here + 2);
                                    if last && !(-128..=127).contains(&d) {
                                        return Err(fail(format!("relative jump of {d} is out of range (-128 to 127)")));
                                    }
                                    emit!(d);
                                }
                            }
                        }
                    }
                }
            }
        }
        if last {
            let n = if op == "ORG" { 0 } else { out.saturating_sub(start_out) };
            let shown: Vec<String> = emitted.iter().take(n.min(5)).map(|b| format!("{b:02X}")).collect();
            let mut s = shown.join(" ");
            if n > 5 {
                s.push('+');
            }
            listing.push(format!("{}  {:<15} {}", hex(here, 4), s, l.text));
        }
    }
    if let Some(f) = ifs.last() {
        return Err(AsmError { file: f.file.clone(), line: f.line, message: "IF without ENDIF".into() });
    }
    let output = if last {
        let (bytes, origin) = match hi {
            None => (vec![], 0),
            Some(h) => {
                let lo = if bank.is_some() || lo == 0 { 0 } else { lo };
                (mem[lo..=h].to_vec(), lo)
            }
        };
        Some(Output { bytes, origin, symbols: BTreeMap::new(), listing })
    } else {
        None
    };
    Ok((defined, banks, output))
}
