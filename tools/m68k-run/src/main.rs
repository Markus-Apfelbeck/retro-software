//! m68k-run: runs a 680x0 program on the project's interpreter, as a command-line tool.
//!
//! The program is a static, big-endian ELF executable for the 68k (EM_68K), linked to run from
//! the bottom of a flat RAM with no operating system: `willi/tests/m68k/` builds the engine this
//! way. m68k-run loads it, starts the chosen processor at its entry in supervisor mode, and
//! answers its system calls until it exits.
//!
//!   m68k-run [--cpu 68000|68010|68020|68030|68040] [--ram MB|KBk] [--limit N] [--stats] [--profile FILE]
//!            [--icache on|off] [--wait N] [--burst] PROGRAM [ARG...]
//!
//! --ram sets the RAM in megabytes (default 16; at most 16 on the 68000 and 68010), or in
//! kilobytes with a trailing k ("--ram 512k": a 512 KB machine), at least 64 KB.
//!
//! --profile FILE writes, for every instruction address the run executed, the number of times
//! and the clocks spent there ("ADDR COUNT CLOCKS", hexadecimal address, sorted by address):
//! an exact profile on the models that count their clocks (the 68000, the 68010, the cost models
//! of the 68020, 68030 and 68040), with no sampling error and no effect on the run.
//!
//! The 68020 and 68030 run under their cost model (timing020: the MC68020 and MC68030 User's
//! Manuals' instruction timing tables, with the instruction cache, head and tail overlap and bus
//! cycles). --icache (default on) sets the CACR's instruction-cache enable before the program
//! starts, as an operating system does; --wait N adds N wait states to every bus cycle; --burst
//! lets the 68030 fill a whole cache line (CACR IBE).
//!
//! Memory, from address 0:
//!   0x000-0x3ff   the exception vectors: vector 32 (TRAP #0) points at 0x400, every other one at
//!                 its own stub in 0x800-0x9ff; the initial supervisor stack pointer is the top of
//!                 the argument block
//!   0x400         NOP, RTE: the system call's handler. The call is answered once the NOP has
//!                 run, before the RTE; the runner recognises it by the address of the
//!                 instruction just retired, which every model reports alike (the 68000's PC
//!                 runs ahead of it by its prefetch)
//!   0x800+2*v     STOP for vector v: running one ends the run with "exception v" (exit 128 + v)
//!   0x1000-       the program's segments, as its program headers place them
//!   top of RAM    the arguments: argc at (sp), argv at 4(sp), the strings above
//! An access outside the RAM is a bus error, which ends the run through its vector's stub.
//!
//! System calls: TRAP #0 with the number in d0 and the arguments in d1-d3; the result in d0
//! (negative: an error).
//!   1 exit(status)                   the run ends; m68k-run exits with the status
//!   2 write(fd, buf, len)            fd 1 standard output, 2 standard error
//!   3 open(path, 0)                  a file for reading, relative to the current directory
//!   4 read(fd, buf, len)             fd 0 standard input, or an open file
//!   5 close(fd)
//!   6 clock(ptr)                     two 64-bit words at ptr: instructions retired, clocks
//!   7 ramtop()                       the first address above the RAM
//!
//! Exit status: the program's, or 124 when --limit instructions ran out, or 128 + the vector
//! of an exception the program did not expect.
//!
//! Our own code, MIT licence.

use chip_m68k::fpu::FpuMode;
use chip_m68k::{Bus, BusFault, CpuModel, FamilyOptions, M68k, Pins, R};
use std::collections::HashMap;
use std::fs::File;
use std::io::{Read, Write};
use std::process::ExitCode;
use std::time::Instant;

const SYSCALL: u32 = 0x400;
const STUBS: u32 = 0x800;
const LOAD_MIN: u32 = 0x1000;

/// Flat RAM; anything outside it answers with a bus error.
struct Ram {
    mem: Vec<u8>,
}

impl Ram {
    fn fault(addr: u32, write: bool, fc: u32) -> BusFault {
        BusFault::new(false, addr, write, fc, false)
    }
    fn get(&self, addr: u32) -> Option<u8> {
        self.mem.get(addr as usize).copied()
    }
    fn put32(&mut self, addr: u32, v: u32) {
        let a = addr as usize;
        self.mem[a..a + 4].copy_from_slice(&v.to_be_bytes());
    }
}

impl Bus for Ram {
    fn read8(&mut self, _: &mut Pins, a: u32, fc: u32) -> R<u32> {
        self.get(a).map(u32::from).ok_or(Ram::fault(a, false, fc))
    }
    fn read16(&mut self, _: &mut Pins, a: u32, fc: u32) -> R<u32> {
        match (self.get(a), self.get(a.wrapping_add(1))) {
            (Some(h), Some(l)) => Ok((h as u32) << 8 | l as u32),
            _ => Err(Ram::fault(a, false, fc)),
        }
    }
    fn write8(&mut self, _: &mut Pins, a: u32, v: u32, fc: u32) -> R<()> {
        match self.mem.get_mut(a as usize) {
            Some(b) => {
                *b = v as u8;
                Ok(())
            }
            None => Err(Ram::fault(a, true, fc)),
        }
    }
    fn write16(&mut self, _: &mut Pins, a: u32, v: u32, fc: u32) -> R<()> {
        let i = a as usize;
        if i + 1 >= self.mem.len() {
            return Err(Ram::fault(a, true, fc));
        }
        self.mem[i] = (v >> 8) as u8;
        self.mem[i + 1] = v as u8;
        Ok(())
    }
    fn iack(&mut self, _: &mut Pins, _: u32) -> i32 {
        -1
    }
    fn reset_devices(&mut self, _: &mut Pins) {}
}

struct Options {
    cpu: CpuModel,
    ram_kb: u32,
    limit: u64,
    stats: bool,
    profile: Option<String>,
    icache: bool,
    wait: u32,
    burst: bool,
    program: String,
    args: Vec<String>,
}

fn usage() -> ! {
    eprintln!("usage: m68k-run [--cpu 68000|68010|68020|68030|68040] [--ram MB|KBk] [--limit N] [--stats] [--profile FILE] [--icache on|off] [--wait N] [--burst] PROGRAM [ARG...]");
    std::process::exit(2);
}

fn parse_args() -> Options {
    let mut o = Options {
        cpu: CpuModel::M68000,
        ram_kb: 16 * 1024,
        limit: u64::MAX,
        stats: false,
        profile: None,
        icache: true,
        wait: 0,
        burst: false,
        program: String::new(),
        args: Vec::new(),
    };
    let mut it = std::env::args().skip(1);
    while let Some(a) = it.next() {
        match a.as_str() {
            "--cpu" => {
                o.cpu = match it.next().as_deref() {
                    Some("68000") => CpuModel::M68000,
                    Some("68010") => CpuModel::M68010,
                    Some("68020") => CpuModel::M68020,
                    Some("68030") => CpuModel::M68030,
                    Some("68040") => CpuModel::M68040,
                    _ => usage(),
                }
            }
            "--ram" => o.ram_kb = it.next().and_then(|s| match s.strip_suffix('k') {
                Some(kb) => kb.parse().ok(),
                None => s.parse::<u32>().ok().and_then(|mb| mb.checked_mul(1024)),
            }).unwrap_or_else(|| usage()),
            "--limit" => o.limit = it.next().and_then(|s| s.parse().ok()).unwrap_or_else(|| usage()),
            "--stats" => o.stats = true,
            "--profile" => o.profile = Some(it.next().unwrap_or_else(|| usage())),
            "--icache" => {
                o.icache = match it.next().as_deref() {
                    Some("on") => true,
                    Some("off") => false,
                    _ => usage(),
                }
            }
            "--wait" => o.wait = it.next().and_then(|s| s.parse().ok()).unwrap_or_else(|| usage()),
            "--burst" => o.burst = true,
            _ if a.starts_with("--") => usage(),
            _ => {
                o.program = a;
                o.args = it.collect();
                break;
            }
        }
    }
    if o.program.is_empty() {
        usage();
    }
    o
}

fn be16(b: &[u8], o: usize) -> u32 {
    u16::from_be_bytes([b[o], b[o + 1]]) as u32
}
fn be32(b: &[u8], o: usize) -> u32 {
    u32::from_be_bytes([b[o], b[o + 1], b[o + 2], b[o + 3]])
}

/// Copies the ELF file's loadable segments into the RAM; returns the entry point and the first
/// address above the highest segment.
fn load_elf(ram: &mut Ram, image: &[u8]) -> Result<(u32, u32), String> {
    if image.len() < 52 || &image[0..4] != b"\x7fELF" {
        return Err("not an ELF file".into());
    }
    if image[4] != 1 || image[5] != 2 || be16(image, 18) != 4 {
        return Err("not a 32-bit big-endian 68k ELF file".into());
    }
    if be16(image, 16) != 2 {
        return Err("not an executable (ET_EXEC): link it statically".into());
    }
    let (entry, phoff, phentsize, phnum) = (be32(image, 24), be32(image, 28) as usize, be16(image, 42) as usize, be16(image, 44) as usize);
    let mut top = 0;
    for i in 0..phnum {
        let p = phoff + i * phentsize;
        if be32(image, p) != 1 {
            continue; // PT_LOAD only
        }
        let (off, vaddr, filesz, memsz) = (be32(image, p + 4) as usize, be32(image, p + 8), be32(image, p + 16) as usize, be32(image, p + 20));
        if memsz == 0 {
            continue;
        }
        let end = vaddr as u64 + memsz as u64;
        if vaddr < LOAD_MIN || end > ram.mem.len() as u64 {
            return Err(format!("segment at {:#x}-{:#x} outside {:#x}-{:#x}", vaddr, end, LOAD_MIN, ram.mem.len()));
        }
        let v = vaddr as usize;
        ram.mem[v..v + filesz].copy_from_slice(&image[off..off + filesz]);
        ram.mem[v + filesz..end as usize].fill(0);
        top = top.max(end as u32);
    }
    Ok((entry, top))
}

/// The argument block at the top of the RAM: argc, argv, the strings. Returns the stack pointer.
fn place_args(ram: &mut Ram, args: &[String]) -> u32 {
    let mut p = ram.mem.len() as u32;
    let mut ptrs = Vec::new();
    for a in args.iter().rev() {
        p -= a.len() as u32 + 1;
        let i = p as usize;
        ram.mem[i..i + a.len()].copy_from_slice(a.as_bytes());
        ram.mem[i + a.len()] = 0;
        ptrs.push(p);
    }
    ptrs.reverse();
    p &= !3;
    p -= 4 * (ptrs.len() as u32 + 1);
    let argv = p;
    for (k, &s) in ptrs.iter().enumerate() {
        ram.put32(argv + 4 * k as u32, s);
    }
    ram.put32(argv + 4 * ptrs.len() as u32, 0);
    p -= 8;
    ram.put32(p, ptrs.len() as u32);
    ram.put32(p + 4, argv);
    p
}

struct Files {
    open: HashMap<u32, File>,
    next: u32,
}

/// Answers the system call in d0 with the arguments in d1-d3; `Some(status)` ends the run.
fn syscall(cpu: &mut M68k<Ram>, files: &mut Files, ramtop: u32) -> Option<u8> {
    let (n, a1, a2, a3) = (cpu.r[0], cpu.r[1], cpu.r[2], cpu.r[3]);
    let (retired, clocks) = (cpu.retired, cpu.pins.clock as u64);
    let mem = &mut cpu.bus.mem;
    let span = |a: u32, len: u32| -> Option<std::ops::Range<usize>> {
        let (a, e) = (a as usize, a as usize + len as usize);
        (e <= mem.len()).then_some(a..e)
    };
    let result: i64 = match n {
        1 => return Some(a1 as u8),
        2 => match span(a2, a3) {
            Some(r) => {
                let bytes = &mem[r];
                let ok = match a1 {
                    1 => std::io::stdout().write_all(bytes).is_ok(),
                    2 => std::io::stderr().write_all(bytes).is_ok(),
                    _ => false,
                };
                if ok { a3 as i64 } else { -9 }
            }
            None => -14,
        },
        3 => {
            let start = a1 as usize;
            match mem.get(start..).and_then(|s| s.iter().position(|&b| b == 0).map(|e| &s[..e])) {
                Some(name) => match File::open(String::from_utf8_lossy(name).as_ref()) {
                    Ok(f) => {
                        files.next += 1;
                        files.open.insert(files.next, f);
                        files.next as i64
                    }
                    Err(_) => -2,
                },
                None => -14,
            }
        }
        4 => match span(a2, a3) {
            Some(r) => {
                let buf = &mut mem[r];
                let got = if a1 == 0 {
                    std::io::stdin().read(buf)
                } else {
                    match files.open.get_mut(&a1) {
                        Some(f) => f.read(buf),
                        None => Ok(usize::MAX),
                    }
                };
                match got {
                    Ok(usize::MAX) => -9,
                    Ok(k) => k as i64,
                    Err(_) => -5,
                }
            }
            None => -14,
        },
        5 => {
            if files.open.remove(&a1).is_some() { 0 } else { -9 }
        }
        6 => {
            let a = a1 as usize;
            if a + 16 <= mem.len() {
                mem[a..a + 8].copy_from_slice(&retired.to_be_bytes());
                mem[a + 8..a + 16].copy_from_slice(&clocks.to_be_bytes());
                0
            } else {
                -14
            }
        }
        7 => ramtop as i64,
        _ => -38,
    };
    cpu.r[0] = result as u32;
    None
}

fn main() -> ExitCode {
    let o = parse_args();
    let image = match std::fs::read(&o.program) {
        Ok(b) => b,
        Err(e) => {
            eprintln!("m68k-run: {}: {}", o.program, e);
            return ExitCode::from(2);
        }
    };
    let size = o.ram_kb.clamp(64, if o.cpu <= CpuModel::M68010 { 16 } else { 1024 } * 1024) as usize * 0x400;
    let mut ram = Ram { mem: vec![0; size] };
    let (entry, _) = match load_elf(&mut ram, &image) {
        Ok(x) => x,
        Err(e) => {
            eprintln!("m68k-run: {}: {}", o.program, e);
            return ExitCode::from(2);
        }
    };
    let mut args = vec![o.program.clone()];
    args.extend(o.args.iter().cloned());
    let sp = place_args(&mut ram, &args);
    ram.put32(0, sp);
    ram.put32(4, entry);
    for v in 2..256u32 {
        ram.put32(4 * v, if v == 32 { SYSCALL } else { STUBS + 2 * v });
    }
    ram.mem[SYSCALL as usize..SYSCALL as usize + 4].copy_from_slice(&[0x4e, 0x71, 0x4e, 0x73]); // NOP, RTE
    for v in 0..256u32 {
        let a = (STUBS + 2 * v) as usize;
        ram.mem[a..a + 2].copy_from_slice(&[0x4e, 0x72]); // STOP (its operand is never reached)
    }
    let ramtop = size as u32;

    let mut cpu = match o.cpu {
        CpuModel::M68000 | CpuModel::M68010 => M68k::new(ram, o.cpu),
        _ => {
            let opts = FamilyOptions {
                timing020: true,
                timing020_opts: chip_m68k::timing020::Timing020Options { wait: o.wait, burst: o.burst },
                ..FamilyOptions::default()
            };
            let mut c = M68k::new_family(ram, o.cpu, opts);
            if o.cpu == CpuModel::M68040 {
                c.attach_mmu040();
                c.attach_fpu(FpuMode::M040);
            } else {
                if o.cpu == CpuModel::M68030 {
                    c.attach_mmu030();
                }
                c.attach_fpu(FpuMode::M68882);
            }
            c
        }
    };
    if cpu.reset().is_err() {
        eprintln!("m68k-run: the reset failed");
        return ExitCode::from(2);
    }
    if o.icache && (o.cpu == CpuModel::M68020 || o.cpu == CpuModel::M68030) {
        // CACR: the instruction cache enabled (EI), and the 68030's burst fill (IBE) if asked for
        if let Some(f) = cpu.fam.as_mut() {
            f.cacr = 1 | if o.burst && o.cpu == CpuModel::M68030 { 0x10 } else { 0 };
        }
    }

    let mut files = Files { open: HashMap::new(), next: 2 };
    let started = Instant::now();
    let mut last_pc = 0;
    let mut prof: HashMap<u32, (u64, f64)> = HashMap::new();
    let profiling = o.profile.is_some();
    let mut recent = [0u32; 16]; // the last instructions' addresses, for the report of an exception
    let mut k = 0usize;
    let status: u8 = loop {
        let before = cpu.pins.clock;
        cpu.step();
        let pc = cpu.instr_pc;
        if profiling {
            let e = prof.entry(pc).or_insert((0, 0.0));
            e.0 += 1;
            e.1 += cpu.pins.clock - before;
        }
        recent[k & 15] = pc;
        k += 1;
        if pc == SYSCALL {
            if let Some(s) = syscall(&mut cpu, &mut files, ramtop) {
                break s;
            }
        } else if (STUBS..STUBS + 512).contains(&pc) {
            let v = (pc - STUBS) / 2;
            eprintln!("m68k-run: exception {} (vector {:#x}) after the instruction at {:#x}", v, 4 * v, last_pc);
            let trail: Vec<String> = (1..16usize.min(k)).rev().map(|j| format!("{:#x}", recent[(k - 1 - j) & 15])).collect();
            eprintln!("m68k-run: the instructions before it: {}", trail.join(" "));
            eprintln!("m68k-run: d0-d7 {:08x?}", &cpu.r[0..8]);
            eprintln!("m68k-run: a0-a7 {:08x?}", &cpu.r[8..16]);
            break 128u8.wrapping_add(v as u8);
        }
        last_pc = pc;
        if cpu.halted {
            eprintln!("m68k-run: the processor halted (double fault), last instruction at {:#x}", cpu.instr_pc);
            break 125;
        }
        if cpu.retired >= o.limit {
            eprintln!("m68k-run: {} instructions, the limit", cpu.retired);
            break 124;
        }
    };
    let _ = std::io::stdout().flush();
    if let Some(path) = &o.profile {
        let mut rows: Vec<_> = prof.into_iter().collect();
        rows.sort_by_key(|r| r.0);
        let text: String = rows.iter().map(|(a, (n, c))| format!("{:x} {} {:.0}\n", a, n, c)).collect();
        if let Err(e) = std::fs::write(path, text) {
            eprintln!("m68k-run: {}: {}", path, e);
        }
    }
    if o.stats {
        let name = match o.cpu {
            CpuModel::M68000 => "68000",
            CpuModel::M68010 => "68010",
            CpuModel::M68020 => "68020",
            CpuModel::M68030 => "68030",
            CpuModel::M68040 => "68040",
        };
        let secs = started.elapsed().as_secs_f64();
        if let Some(t) = cpu.timing020() {
            eprintln!("m68k-run: instruction cache: {} long words fetched, {} missed", t.fetches, t.misses);
        }
        eprintln!(
            "m68k-run: {}: {} instructions, {:.0} clocks, {:.1} s ({:.1} M instructions a second on this host)",
            name,
            cpu.retired,
            cpu.pins.clock,
            secs,
            cpu.retired as f64 / secs.max(1e-9) / 1e6
        );
    }
    ExitCode::from(status)
}
