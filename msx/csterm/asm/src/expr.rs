//! Expressions: a tokenizer, a recursive-descent parser to a small tree, and an evaluator over a
//! symbol lookup. Parsed once per source line, evaluated once per pass.
//!
//! Numbers: `123`, `0x1F`, `$1F`, `1Fh`, `%1010`, `0b1010`, `1010b`, `'A'` (a character). `$`
//! alone is the address of the current statement. Operators, loosest first: `||` `&&` `|` `^` `&`
//! (`==` `!=`) (`<` `<=` `>` `>=`) (`<<` `>>`) (`+` `-`) (`*` `/` `%`) and the unary `-` `+` `~` `!`.
//! Functions: `LOW(x)`, `HIGH(x)`.
//!
//! Values are whole numbers. The bitwise operators work on 32-bit two's complement, as the
//! language has always done (the first implementation ran on JavaScript numbers), so both
//! implementations agree on every expression.

#[derive(Clone, Debug, PartialEq)]
pub enum Expr {
    Num(i64),
    Sym(String),
    Here,
    Un(&'static str, Box<Expr>),
    Bin(&'static str, Box<Expr>, Box<Expr>),
}

#[derive(Clone, Debug, PartialEq)]
enum Tok {
    Num(i64, String),
    Id(String),
    Op(&'static str),
    Str(String),
}

pub fn is_id_start(c: char) -> bool {
    c.is_ascii_alphabetic() || matches!(c, '_' | '.' | '@' | '?')
}

pub fn is_id_part(c: char) -> bool {
    c.is_ascii_alphanumeric() || matches!(c, '_' | '.' | '@' | '?')
}

/// Reads a quoted string starting at `s[i]` (the quote); returns the text and the index after it.
pub fn read_string(s: &[char], i: usize) -> Result<(String, usize), String> {
    let q = s[i];
    let mut out = String::new();
    let mut j = i + 1;
    while j < s.len() {
        let c = s[j];
        if c == '\\' && j + 1 < s.len() {
            j += 1;
            let e = s[j];
            match e {
                'n' => out.push('\n'),
                'r' => out.push('\r'),
                't' => out.push('\t'),
                '0' => out.push('\0'),
                'x' if j + 3 <= s.len() && s[j + 1].is_ascii_hexdigit() && s[j + 2].is_ascii_hexdigit() => {
                    let v = u32::from_str_radix(&s[j + 1..j + 3].iter().collect::<String>(), 16).unwrap();
                    out.push(char::from_u32(v).unwrap());
                    j += 2;
                }
                _ => out.push(e),
            }
        } else if c == q {
            return Ok((out, j + 1));
        } else {
            out.push(c);
        }
        j += 1;
    }
    Err(format!("unterminated string {}", s[i..].iter().collect::<String>()))
}

fn parse_number(word: &str) -> Result<i64, String> {
    let w = word.to_ascii_lowercase();
    let b = w.as_bytes();
    let all = |s: &[u8], f: fn(&u8) -> bool| !s.is_empty() && s.iter().all(f);
    let hex = |s: &[u8]| i64::from_str_radix(std::str::from_utf8(s).unwrap(), 16).ok();
    let bin = |s: &[u8]| i64::from_str_radix(std::str::from_utf8(s).unwrap(), 2).ok();
    let v = if b.len() >= 2 && b[0].is_ascii_digit() && *b.last().unwrap() == b'h' && b[..b.len() - 1].iter().all(|c| c.is_ascii_hexdigit()) {
        hex(&b[..b.len() - 1])
    } else if b.len() > 2 && &b[..2] == b"0x" && all(&b[2..], |c| c.is_ascii_hexdigit()) {
        hex(&b[2..])
    } else if b.len() > 2 && &b[..2] == b"0b" && all(&b[2..], |c| *c == b'0' || *c == b'1') {
        bin(&b[2..])
    } else if b.len() >= 2 && *b.last().unwrap() == b'b' && all(&b[..b.len() - 1], |c| *c == b'0' || *c == b'1') {
        bin(&b[..b.len() - 1])
    } else if all(b, |c| c.is_ascii_digit()) {
        w.parse::<i64>().ok()
    } else {
        None
    };
    v.ok_or_else(|| format!("bad number {word}"))
}

fn tokenize(text: &str) -> Result<Vec<Tok>, String> {
    let s: Vec<char> = text.chars().collect();
    let mut out: Vec<Tok> = Vec::new();
    let mut i = 0;
    while i < s.len() {
        let c = s[i];
        if c == ' ' || c == '\t' {
            i += 1;
            continue;
        }
        if c.is_ascii_digit() {
            let mut j = i;
            while j < s.len() && s[j].is_ascii_alphanumeric() {
                j += 1;
            }
            let w: String = s[i..j].iter().collect();
            out.push(Tok::Num(parse_number(&w)?, w));
            i = j;
            continue;
        }
        if c == '$' {
            let mut j = i + 1;
            while j < s.len() && s[j].is_ascii_hexdigit() {
                j += 1;
            }
            if j > i + 1 && !(j < s.len() && is_id_part(s[j])) {
                let w: String = s[i..j].iter().collect();
                out.push(Tok::Num(i64::from_str_radix(&w[1..], 16).map_err(|_| format!("bad number {w}"))?, w));
            } else {
                out.push(Tok::Op("$"));
                j = i + 1;
            }
            i = j;
            continue;
        }
        let operand_next = match out.last() {
            None => true,
            Some(Tok::Op(v)) => *v != ")",
            _ => false,
        };
        if c == '%' && operand_next && i + 1 < s.len() && (s[i + 1] == '0' || s[i + 1] == '1') {
            let mut j = i + 1;
            while j < s.len() && (s[j] == '0' || s[j] == '1') {
                j += 1;
            }
            let w: String = s[i..j].iter().collect();
            out.push(Tok::Num(i64::from_str_radix(&w[1..], 2).unwrap(), w));
            i = j;
            continue;
        }
        if c == '\'' || c == '"' {
            let (text, end) = read_string(&s, i)?;
            out.push(Tok::Str(text));
            i = end;
            continue;
        }
        if is_id_start(c) {
            let mut j = i + 1;
            while j < s.len() && is_id_part(s[j]) {
                j += 1;
            }
            out.push(Tok::Id(s[i..j].iter().collect()));
            i = j;
            continue;
        }
        let two: String = s[i..(i + 2).min(s.len())].iter().collect();
        if let Some(op) = ["<<", ">>", "==", "!=", "<=", ">=", "&&", "||"].iter().find(|o| **o == two) {
            out.push(Tok::Op(op));
            i += 2;
            continue;
        }
        const ONE: [&str; 16] = ["+", "-", "*", "/", "%", "&", "|", "^", "~", "!", "<", ">", "(", ")", "==", ","];
        let one = match c {
            '+' => ONE[0],
            '-' => ONE[1],
            '*' => ONE[2],
            '/' => ONE[3],
            '%' => ONE[4],
            '&' => ONE[5],
            '|' => ONE[6],
            '^' => ONE[7],
            '~' => ONE[8],
            '!' => ONE[9],
            '<' => ONE[10],
            '>' => ONE[11],
            '(' => ONE[12],
            ')' => ONE[13],
            '=' => ONE[14],
            ',' => ONE[15],
            _ => return Err(format!("unexpected character {c:?}")),
        };
        out.push(Tok::Op(one));
        i += 1;
    }
    Ok(out)
}

const LEVELS: [&[&str]; 10] = [&["||"], &["&&"], &["|"], &["^"], &["&"], &["==", "!="], &["<", "<=", ">", ">="], &["<<", ">>"], &["+", "-"], &["*", "/", "%"]];

struct P<'a> {
    toks: Vec<Tok>,
    p: usize,
    text: &'a str,
}

impl P<'_> {
    fn is_op(&self, v: &str) -> bool {
        matches!(self.toks.get(self.p), Some(Tok::Op(o)) if *o == v)
    }
    fn level(&mut self, n: usize) -> Result<Expr, String> {
        if n == LEVELS.len() {
            return self.unary();
        }
        let mut a = self.level(n + 1)?;
        while let Some(Tok::Op(o)) = self.toks.get(self.p) {
            let Some(op) = LEVELS[n].iter().find(|x| **x == *o) else { break };
            self.p += 1;
            let b = self.level(n + 1)?;
            a = Expr::Bin(op, Box::new(a), Box::new(b));
        }
        Ok(a)
    }
    fn unary(&mut self) -> Result<Expr, String> {
        if let Some(Tok::Op(o)) = self.toks.get(self.p) {
            if let Some(op) = ["-", "+", "~", "!"].iter().find(|x| **x == *o) {
                self.p += 1;
                return Ok(Expr::Un(op, Box::new(self.unary()?)));
            }
        }
        self.primary()
    }
    fn primary(&mut self) -> Result<Expr, String> {
        let t = self.toks.get(self.p).cloned().ok_or_else(|| format!("expression expected in {:?}", self.text))?;
        self.p += 1;
        match t {
            Tok::Num(v, _) => Ok(Expr::Num(v)),
            Tok::Str(s) => {
                let mut it = s.chars();
                match (it.next(), it.next()) {
                    (Some(c), None) if (c as u32) <= 0xffff => Ok(Expr::Num(c as i64)),
                    _ => Err(format!("a character constant has one character: {s:?}")),
                }
            }
            Tok::Op("$") => Ok(Expr::Here),
            Tok::Op("(") => {
                let e = self.level(0)?;
                if !self.is_op(")") {
                    return Err(format!(") expected in {:?}", self.text));
                }
                self.p += 1;
                Ok(e)
            }
            Tok::Id(name) => {
                let up = name.to_ascii_uppercase();
                if (up == "LOW" || up == "HIGH" || up == "BANK") && self.is_op("(") {
                    self.p += 1;
                    let e = self.level(0)?;
                    if !self.is_op(")") {
                        return Err(format!(") expected after {up}("));
                    }
                    self.p += 1;
                    let op = match up.as_str() {
                        "LOW" => "LOW",
                        "HIGH" => "HIGH",
                        _ => "BANK",
                    };
                    return Ok(Expr::Un(op, Box::new(e)));
                }
                Ok(Expr::Sym(name))
            }
            Tok::Op(o) => Err(format!("unexpected {o:?} in {:?}", self.text)),
        }
    }
}

pub fn parse_expr(text: &str) -> Result<Expr, String> {
    let toks = tokenize(text)?;
    let mut p = P { toks, p: 0, text };
    let e = p.level(0)?;
    if p.p < p.toks.len() {
        let t = match &p.toks[p.p] {
            Tok::Num(_, w) => w.clone(),
            Tok::Id(s) | Tok::Str(s) => s.clone(),
            Tok::Op(o) => o.to_string(),
        };
        return Err(format!("unexpected {t:?} in {text:?}"));
    }
    Ok(e)
}

/// What an expression needs from the assembler while it is evaluated.
pub trait Ctx {
    fn here(&self) -> i64;
    /// A symbol's value, or `None` when it is not (yet) defined; the evaluator then uses 0.
    fn lookup(&mut self, name: &str) -> Option<i64>;
    /// The bank a symbol lives in (`BANK(label)`), or `None` when unknown.
    fn bank_of(&mut self, e: &Expr) -> Option<i64>;
}

fn i32w(v: i64) -> i64 {
    v as i32 as i64
}

pub fn evaluate(e: &Expr, ctx: &mut dyn Ctx) -> Result<i64, String> {
    Ok(match e {
        Expr::Num(v) => *v,
        Expr::Here => ctx.here(),
        Expr::Sym(name) => ctx.lookup(name).unwrap_or(0),
        Expr::Un(op, a) => {
            if *op == "BANK" {
                return Ok(ctx.bank_of(a).unwrap_or(0));
            }
            let a = evaluate(a, ctx)?;
            match *op {
                "-" => -a,
                "+" => a,
                "~" => !i32w(a),
                "!" => (a == 0) as i64,
                "LOW" => i32w(a) & 0xff,
                _ => (i32w(a) >> 8) & 0xff,
            }
        }
        Expr::Bin(op, a, b) => {
            let a = evaluate(a, ctx)?;
            let b = evaluate(b, ctx)?;
            match *op {
                "+" => a + b,
                "-" => a - b,
                "*" => a.wrapping_mul(b),
                "/" => {
                    if b == 0 {
                        return Err("division by zero".into());
                    }
                    a / b
                }
                "%" => {
                    if b == 0 {
                        return Err("division by zero".into());
                    }
                    a % b
                }
                "&" => i32w(a) & i32w(b),
                "|" => i32w(a) | i32w(b),
                "^" => i32w(a) ^ i32w(b),
                "<<" => ((a as i32).wrapping_shl((b & 31) as u32)) as i64,
                ">>" => ((a as i32) >> ((b & 31) as u32)) as i64,
                "==" => (a == b) as i64,
                "!=" => (a != b) as i64,
                "<" => (a < b) as i64,
                "<=" => (a <= b) as i64,
                ">" => (a > b) as i64,
                ">=" => (a >= b) as i64,
                "&&" => (a != 0 && b != 0) as i64,
                _ => (a != 0 || b != 0) as i64,
            }
        }
    })
}
