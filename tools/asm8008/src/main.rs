//! asm8008 SOURCE [-o OUT.bin] [-l OUT.lst] [--trim]
//!
//! Assembles an MCS-8 source file (SYNTAX.md). Writes the binary (from address 0 to the last
//! assembled byte, gaps zero; with --trim from the first assembled byte, its address printed) and
//! the listing (to stdout without -l). Errors go to stderr; the exit status is 1 if there were any.

use std::process::ExitCode;

fn main() -> ExitCode {
    let mut src = None;
    let mut out = None;
    let mut lst = None;
    let mut trim = false;
    let mut args = std::env::args().skip(1);
    while let Some(a) = args.next() {
        match a.as_str() {
            "-o" => out = args.next(),
            "-l" => lst = args.next(),
            "--trim" => trim = true,
            "-h" | "--help" => {
                eprintln!("usage: asm8008 SOURCE [-o OUT.bin] [-l OUT.lst] [--trim]");
                return ExitCode::SUCCESS;
            }
            _ if src.is_none() => src = Some(a),
            _ => {
                eprintln!("asm8008: unexpected argument {a}");
                return ExitCode::from(2);
            }
        }
    }
    let Some(src) = src else {
        eprintln!("usage: asm8008 SOURCE [-o OUT.bin] [-l OUT.lst] [--trim]");
        return ExitCode::from(2);
    };
    let text = match std::fs::read_to_string(&src) {
        Ok(t) => t,
        Err(e) => {
            eprintln!("asm8008: {src}: {e}");
            return ExitCode::from(2);
        }
    };
    let asm = asm8008::assemble(&text);
    match &lst {
        Some(p) => {
            if let Err(e) = std::fs::write(p, &asm.listing) {
                eprintln!("asm8008: {p}: {e}");
                return ExitCode::from(2);
            }
        }
        None => print!("{}", asm.listing),
    }
    if let Some(p) = &out {
        let bytes = if trim {
            let (start, b) = asm.binary_trimmed();
            eprintln!("asm8008: {p} starts at {start:05o} ({} bytes)", b.len());
            b
        } else {
            asm.binary_from_zero()
        };
        if let Err(e) = std::fs::write(p, bytes) {
            eprintln!("asm8008: {p}: {e}");
            return ExitCode::from(2);
        }
    }
    for e in &asm.errors {
        eprintln!("{src}:{}: $ERROR$ {}", e.line, e.message);
    }
    if asm.ok() {
        ExitCode::SUCCESS
    } else {
        ExitCode::from(1)
    }
}
