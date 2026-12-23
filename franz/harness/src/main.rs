//! run6809: runs franz's machine code and checks it.
//!
//!   run6809 IMAGE perft SUITE MAX [staged]   the perft suite up to MAX leaves a line; staged: moves as the search makes them
//!   run6809 IMAGE divide D FEN               leaf count and clocks of one position
//!   run6809 IMAGE gate FILE [EVERY]          the searches of a gate file (every EVERYth) against their results
//!   run6809 IMAGE go D FEN                   one search
//!   run6809 IMAGE trace D FEN                one search, a line for each node
//!   run6809 IMAGE play                       a game by lines from standard input (fn play)
//!   run6809 IMAGE clocks LISTING             each instruction of a listing alone: the assembler's clocks against the model's
//! --native after IMAGE runs the 68B09E's form on an HD6309E in native mode.
//! IMAGE names build/m0 (the form for the 68B09E) or build/m1 (the HD6309's). --profile after IMAGE adds the clocks by
//! routine.
mod machine;

use machine::Machine;

fn perft(m: &mut Machine, depth: u8) -> Result<(u32, u64), String> {
    let nodes = m.symbol("NODES")?;
    for i in 0..4 {
        m.mem.poke(nodes + i, 0);
    }
    let at = m.frame("DEPTH")?;
    m.mem.poke(at, depth);
    let clocks = m.call("PERFT")?;
    Ok((m.mem.long(nodes), clocks))
}

fn suite(m: &mut Machine, path: &str, max: u32) -> Result<bool, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{path}: {e}"))?;
    let (mut leaves, mut clocks, mut lines, mut wrong) = (0u64, 0u64, 0, 0);
    for line in text.lines().filter(|l| !l.starts_with('#') && l.contains(';')) {
        let mut part = line.split(';');
        let fen = part.next().unwrap_or("").trim().to_string();
        for p in part {
            let mut w = p.split_whitespace();
            let depth: u8 = w.next().and_then(|d| d.strip_prefix('D')).and_then(|d| d.parse().ok()).ok_or("bad suite")?;
            let want: u64 = w.next().and_then(|n| n.parse().ok()).ok_or("bad suite")?;
            if want > max as u64 {
                continue;
            }
            m.set_position(&fen)?;
            let (got, c) = perft(m, depth)?;
            lines += 1;
            leaves += got as u64;
            clocks += c;
            if got as u64 != want {
                wrong += 1;
                println!("WRONG {fen} depth {depth}: {got}, expected {want}");
            }
        }
    }
    println!("perft: {lines} counts, {leaves} leaves, {wrong} wrong, {:.0} clocks a leaf", clocks as f64 / leaves as f64);
    print!("{}", m.report(leaves as f64, "leaf"));
    Ok(wrong == 0)
}

/// Every instruction of an assembler listing, alone on the processor model: the assembler's clocks and length against the model's.
fn clocks(m: &mut Machine, path: &str) -> Result<bool, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{path}: {e}"))?;
    let (mut tried, mut wrong) = (0, 0);
    for line in text.lines() {
        let mut w = line.split_whitespace();
        let (Some(at), Some(hex), Some(count)) = (w.next(), w.next(), w.next()) else { continue };
        // The first count is the MC6809's, the second the HD6309's in native mode, in which INIT has put it.
        let Some((emul, native)) = count.split_once('/') else { continue };
        let emul = if m.cpu.native() { native } else { emul };
        let (Ok(at), Ok(want)) = (u16::from_str_radix(at, 16), emul.trim().parse::<u32>()) else { continue };
        let code: Vec<u8> = (0..hex.len() / 2).filter_map(|i| u8::from_str_radix(&hex[2 * i..2 * i + 2], 16).ok()).collect();
        let text = w.collect::<Vec<_>>().join(" ");
        let name = text.split(' ').next().unwrap_or("");
        let jumps = name.starts_with('J') || name.starts_with("LB") || (name.starts_with('B') && !name.starts_with("BIT"))
            || name.starts_with("SWI") || name.starts_with("RT");
        let (got, pc) = m.single(at, &code, name == "TFM").map_err(|e| format!("{text}: {e}"))?;
        tried += 1;
        let want = if name == "TFM" { want + 3 } else { want }; // one byte moved
        // The table gives a long branch taken; not taken it is one clock less.
        // RTI pulls the entire state or, as here, only CC and PC.
        let same = got == want || (name == "RTI" && got == 6) || (name.starts_with("LB") && got + 1 == want && pc == at + code.len() as u16);
        if !same || (!jumps && pc != at + code.len() as u16) {
            wrong += 1;
            println!("DIFFERENT {text}: {got} clocks, the table has {want}; {} bytes", pc.wrapping_sub(at));
        }
    }
    println!("clocks: {tried} instructions, {wrong} different");
    Ok(wrong == 0)
}

struct Outcome {
    best: String,
    score: i16,
    nodes: u32,
    clocks: u64,
}

/// One search from a clean start.
fn think(m: &mut Machine, depth: u8, fen: &str) -> Result<Outcome, String> {
    m.set_position(fen)?;
    m.call("RESET")?;
    let at = m.symbol("MAXDEP")?;
    m.mem.poke(at, depth);
    let clocks = m.call("THINK")?;
    let word = |m: &Machine, name: &str| m.symbol(name).map(|a| m.mem.word(a));
    let mv = word(m, "BESTMOV")?;
    // The move's code (asm/make.asm) in the reference's form: from, to, flag.
    let (from, to) = (mv >> 8, mv & 0xFF);
    let kind = (from >> 3 & 1) << 2 | (to >> 7) << 1 | (to >> 3 & 1);
    let flag = match (from & 0x80 != 0, kind) {
        (false, _) => 0,
        (true, 0) => 0x80,
        (true, 4) => 0x40,
        (true, k) => k,
    };
    let score = word(m, "BESTSC")? as i16;
    let nodes = m.symbol("NODES").map(|a| m.mem.long(a))?;
    Ok(Outcome { best: format!("{:02x}{:02x}{flag:02x}", from & 0x77, to & 0x77), score, nodes, clocks })
}

/// The searches of a gate file (c/main.c, record) against their results. A double step's flag is not in the machine's move.
fn gate(m: &mut Machine, path: &str, every: usize) -> Result<bool, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{path}: {e}"))?;
    let (mut positions, mut nodes, mut clocks, mut wrong) = (0, 0u64, 0u64, 0);
    for line in text.lines().filter(|l| !l.starts_with('#')).step_by(every) {
        let f: Vec<&str> = line.split('|').collect();
        let [depth, fen, best, score, want] = f[..] else { return Err(format!("bad line {line}")) };
        let r = think(m, depth.parse().map_err(|_| "bad depth")?, fen)?;
        let best = best.strip_suffix("20").map(|b| format!("{b}00")).filter(|b| b.len() == 6).unwrap_or(best.into());
        if r.best != best || r.nodes.to_string() != want || (want != "0" && r.score.to_string() != score) {
            wrong += 1;
            if wrong <= 10 {
                println!("DIFFERENT {fen} depth {depth}: {} {} {}, expected {best} {score} {want}", r.best, r.score, r.nodes);
            }
        }
        positions += 1;
        nodes += r.nodes as u64;
        clocks += r.clocks;
    }
    println!(
        "gate: {positions} positions, {nodes} nodes, {wrong} different, {:.1} clocks a node",
        clocks as f64 / nodes as f64
    );
    print!("{}", m.report(nodes as f64, "node"));
    Ok(wrong == 0)
}

/// The root's legal moves: their words and their names.
fn root_moves(m: &mut Machine) -> Result<Vec<(u16, String)>, String> {
    m.call("ROOTGEN")?;
    let count = m.mem.peek(m.symbol("RCOUNT")?) as u16;
    let list = m.symbol("MVW")?;
    Ok((0..count).map(|i| m.mem.word(list + 2 * i)).map(|w| (w, name(w))).collect())
}

fn name(w: u16) -> String {
    let (from, to) = (w >> 8, w & 0xFF);
    let square = |s: u16| format!("{}{}", (b'a' + (s & 7) as u8) as char, (s >> 4 & 7) + 1);
    let kind = (from >> 3 & 1) << 2 | (to >> 7) << 1 | (to >> 3 & 1);
    let piece = if from & 0x80 != 0 { ["", "", "n", "", "", "b", "r", "q"][kind as usize] } else { "" };
    format!("{}{}{piece}", square(from), square(to))
}

/// The position as a FEN, without the move number.
fn fen(m: &Machine) -> Result<String, String> {
    let (board, codes) = (m.symbol("BRD")?, m.symbol("CODES")?);
    let mut out = String::new();
    for rank in (0..8).rev() {
        let mut empty = 0;
        for file in 0..8 {
            let slot = m.mem.peek(board + rank * 16 + file) as u16;
            if slot == 0 {
                empty += 1;
                continue;
            }
            if empty > 0 {
                out += &empty.to_string();
                empty = 0;
            }
            out.push(b"?PNK?BRQ?pnk?brq"[m.mem.peek(codes + slot) as usize] as char);
        }
        if empty > 0 {
            out += &empty.to_string();
        }
        if rank > 0 {
            out.push('/');
        }
    }
    let cell = |n: &str| m.frame(n).map(|a| m.mem.peek(a));
    let rights: String = "KQkq".chars().enumerate().filter(|(i, _)| cell("CASTL").unwrap_or(0) >> i & 1 != 0).map(|(_, c)| c).collect();
    let ep = cell("EPSQ")? as u16;
    Ok(format!(
        "{out} {} {} {} {}",
        if cell("BLACKTM")? != 0 { "b" } else { "w" },
        if rights.is_empty() { "-".into() } else { rights },
        if ep & 0x80 != 0 { "-".into() } else { name(ep) [..2].to_string() },
        cell("HMC")?
    ))
}

/// A game by lines from standard input: "position FEN", "go TICKS", "move e2e4", "list", "state". Every answer is one line.
fn play(m: &mut Machine) -> Result<bool, String> {
    let mut keys: Vec<u32> = Vec::new();
    let mut line = String::new();
    while std::io::stdin().read_line(&mut line).map_err(|e| e.to_string())? > 0 {
        let words: Vec<&str> = line.split_whitespace().collect();
        match words[..] {
            ["position", ..] => {
                m.set_position(line.trim_start().trim_start_matches("position").trim())?;
                m.call("RESET")?;
                keys.clear();
                println!("ok");
            }
            ["go", ticks] => {
                let limit: u16 = ticks.parse().map_err(|_| "go TICKS")?;
                let (at, depth) = (m.symbol("TLIMIT")?, m.symbol("MAXDEP")?);
                m.mem.poke(at, (limit >> 8) as u8);
                m.mem.poke(at + 1, limit as u8);
                m.mem.poke(depth, 30);
                let clocks = m.call("THINK")?;
                let word = |n: &str| m.symbol(n).map(|a| m.mem.word(a));
                println!(
                    "best {} score {} depth {} nodes {} clocks {clocks}",
                    name(word("BESTMOV")?),
                    word("BESTSC")? as i16,
                    m.mem.peek(m.symbol("BESTDEP")?),
                    m.mem.long(m.symbol("NODES")?)
                );
            }
            ["move", wanted] => {
                let key = m.mem.long(m.frame("KEY")?);
                let Some((w, _)) = root_moves(m)?.into_iter().find(|(_, n)| n == wanted) else {
                    println!("illegal {wanted}");
                    line.clear();
                    continue;
                };
                keys.push(key);
                m.cpu.set_d(w);
                m.call("GAMEMOV")?;
                println!("ok");
            }
            ["list"] => {
                let names: Vec<String> = root_moves(m)?.into_iter().map(|(_, n)| n).collect();
                println!("{}", names.join(" "));
            }
            ["state"] => {
                let moves = root_moves(m)?;
                m.call("INCHKR")?;
                let check = m.cpu.cc & 4 == 0;
                let key = m.mem.long(m.frame("KEY")?);
                let seen = 1 + keys.iter().filter(|k| **k == key).count();
                println!("moves {} check {} seen {seen} fen {}", moves.len(), check as u8, fen(m)?);
            }
            _ => println!("? {}", line.trim()),
        }
        line.clear();
    }
    Ok(true)
}

/// A line for each node, to find the first one that differs from the reference.
fn trace(m: &Machine) {
    let page = (m.cpu.dp as u16) << 8;
    let word = |n: &str| m.mem.word(page + m.symbols[n]) as i16;
    let byte = |n: &str| m.mem.peek(page + m.symbols[n]);
let depth = if m.cpu.pc == m.symbols["SEARCH"] { byte("DEPTH") } else { 0 };
    println!("S {} {depth} {} {}", m.cpu.dp - 0x40, word("BETA"), byte("HMC"));
}

fn run() -> Result<bool, String> {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    let usage = "usage: run6809 IMAGE [--profile] perft SUITE MAX [staged] | divide D FEN
       | gate FILE [EVERY] | go D FEN | trace D FEN | clocks LISTING | play";
    if args.len() < 2 {
        return Err(usage.into());
    }
    let mut m = Machine::new(&args.remove(0))?;
    if args[0] == "--native" {
        args.remove(0);
        m.change_processor();
    }
    if args[0] == "--profile" {
        args.remove(0);
        m.profile = Some(vec![(0, 0); 0x10000]);
    }
    let words: Vec<&str> = args.iter().map(String::as_str).collect();
    match words[..] {
        ["perft", suite_path, max, ref rest @ ..] => {
            let staged = m.symbol("STAGED")?;
            m.mem.poke(staged, (rest == ["staged"]) as u8);
            suite(&mut m, suite_path, max.parse().map_err(|_| usage)?)
        }
        ["divide", depth, fen] => {
            let staged = m.symbol("STAGED")?;
            m.mem.poke(staged, 0);
            m.set_position(fen)?;
            let (n, c) = perft(&mut m, depth.parse().map_err(|_| usage)?)?;
            println!("{n} leaves, {c} clocks");
            Ok(true)
        }
        ["clocks", listing] => clocks(&mut m, listing),
        ["gate", path] => gate(&mut m, path, 1),
        ["gate", path, every] => gate(&mut m, path, every.parse().map_err(|_| usage)?),
        ["play"] => play(&mut m),
        ["go", depth, fen] => {
            let r = think(&mut m, depth.parse().map_err(|_| usage)?, fen)?;
            println!("best {} score {} nodes {} clocks {}", r.best, r.score, r.nodes, r.clocks);
            Ok(true)
        }
        ["trace", depth, fen] => {
            m.watch = Some((["SEARCH", "QSEA", "QNODE"].iter().filter_map(|n| m.symbols.get(*n).copied()).collect(), trace));
            think(&mut m, depth.parse().map_err(|_| usage)?, fen)?;
            Ok(true)
        }
        _ => Err(usage.into()),
    }
}

fn main() {
    match run() {
        Ok(true) => {}
        Ok(false) => std::process::exit(1),
        Err(e) => {
            eprintln!("run6809: {e}");
            std::process::exit(2);
        }
    }
}
