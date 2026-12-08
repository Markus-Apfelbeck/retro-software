//! z80asm in.asm -o out.bin [-l out.lst] [-s out.sym] [-D NAME=value ...]
//! Assembles one source file (with its INCLUDEs and INCBINs, relative to the including file) to a
//! flat binary that starts at the lowest address written (file offset 0 when banks are used).
use std::process::ExitCode;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (mut input, mut output, mut listing, mut symfile) = (None::<String>, None::<String>, None::<String>, None::<String>);
    let mut defines = Vec::new();
    let mut i = 0;
    let mut bad = false;
    while i < args.len() {
        let a = args[i].as_str();
        let mut next = || {
            i += 1;
            args.get(i).cloned()
        };
        match a {
            "-o" => output = next(),
            "-l" => listing = next(),
            "-s" => symfile = next(),
            "-D" => match next() {
                Some(d) => {
                    let (n, v) = d.split_once('=').unwrap_or((d.as_str(), "1"));
                    match parse_value(v) {
                        Some(v) => defines.push((n.to_string(), v)),
                        None => bad = true,
                    }
                }
                None => bad = true,
            },
            _ if input.is_none() => input = Some(a.to_string()),
            _ => bad = true,
        }
        i += 1;
    }
    let (Some(input), Some(output), false) = (input, output, bad) else {
        eprintln!("usage: z80asm in.asm -o out.bin [-l out.lst] [-s out.sym] [-D NAME=value ...]");
        return ExitCode::from(2);
    };
    let source = match std::fs::read(&input) {
        Ok(b) => String::from_utf8_lossy(&b).to_string(),
        Err(e) => {
            eprintln!("{input}: {e}");
            return ExitCode::from(1);
        }
    };
    let read = |name: &str| std::fs::read(name).map_err(|e| format!("{name}: {e}"));
    let opts = z80asm::Options { file: Some(input.clone()), read_file: Some(&read), defines };
    match z80asm::assemble(&source, &opts) {
        Ok(r) => {
            let w = |p: &str, b: &[u8]| std::fs::write(p, b).map_err(|e| format!("{p}: {e}"));
            let mut res = w(&output, &r.bytes);
            if let (Ok(()), Some(l)) = (&res, &listing) {
                res = w(l, (r.listing.join("\n") + "\n").as_bytes());
            }
            if let (Ok(()), Some(s)) = (&res, &symfile) {
                res = w(s, r.symbol_file().as_bytes());
            }
            if let Err(e) = res {
                eprintln!("{e}");
                return ExitCode::from(1);
            }
            println!("{output}: {} bytes at {:04X}h", r.bytes.len(), r.origin);
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("{e}");
            ExitCode::from(1)
        }
    }
}

fn parse_value(v: &str) -> Option<i64> {
    let t = v.trim();
    if let Some(h) = t.strip_prefix("0x").or_else(|| t.strip_prefix("0X")) {
        return i64::from_str_radix(h, 16).ok();
    }
    t.parse().ok()
}
