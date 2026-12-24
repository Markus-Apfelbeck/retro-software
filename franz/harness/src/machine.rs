//! The bare machine: the processor, 64 KB of RAM, an 8 KB window at $C000 whose bank is the byte written to $FFA6 (as in
//! the Color Computer 3's memory map), a clock counter. No interrupts, no video, no ROM.
use chip_mc6809::{Bus, Cycle, Mc6809, Mode, Variant};
use rsl_core::component::{Ctx, LineId, Stepped};
use std::collections::BTreeMap;

const WINDOW: usize = 0xC000;
const BANK_SIZE: usize = 0x2000;
const BANK_REGISTER: u16 = 0xFFA6;
/// A called routine returns to this address, where nothing runs.
const RETURN: u16 = 0x0010;
/// Clocks in a sixtieth of a second at 28.63636 MHz / 16.
const TICK: u64 = 29_830;
/// The page of ply 0.
pub const FRAMES: u16 = 0x4000;

pub struct Memory {
    ram: Vec<u8>,
    banks: Vec<u8>,
    bank: usize,
    clock: u64,
}

impl Memory {
    fn index(&self, addr: u16) -> (bool, usize) {
        let a = addr as usize;
        if (WINDOW..WINDOW + BANK_SIZE).contains(&a) {
            (true, self.bank * BANK_SIZE + a - WINDOW)
        } else {
            (false, a)
        }
    }
    pub fn peek(&self, addr: u16) -> u8 {
        match self.index(addr) {
            (true, i) => self.banks[i],
            (false, i) => self.ram[i],
        }
    }
    pub fn poke(&mut self, addr: u16, v: u8) {
        match self.index(addr) {
            (true, i) => self.banks[i] = v,
            (false, i) => self.ram[i] = v,
        }
    }
    pub fn word(&self, addr: u16) -> u16 {
        u16::from_be_bytes([self.peek(addr), self.peek(addr.wrapping_add(1))])
    }
    pub fn long(&self, addr: u16) -> u32 {
        (self.word(addr) as u32) << 16 | self.word(addr + 2) as u32
    }
}

impl Ctx for Memory {
    fn now(&self) -> f64 {
        self.clock as f64
    }
    fn line(&mut self, _id: LineId, _on: bool) {}
}

impl Bus for Memory {
    #[inline(always)]
    fn read(&mut self, addr: u16, _cycle: Cycle) -> u8 {
        self.peek(addr)
    }
    #[inline(always)]
    fn write(&mut self, addr: u16, value: u8) {
        if addr == BANK_REGISTER {
            self.bank = value as usize % (self.banks.len() / BANK_SIZE);
        } else {
            self.poke(addr, value);
        }
    }
}

pub struct Machine {
    pub cpu: Mc6809,
    pub mem: Memory,
    pub symbols: BTreeMap<String, u16>,
    /// The names that are labels; the assembler marks a name with a value of its own by " =".
    labels: Vec<(u16, String)>,
    /// Clocks and entries by address, when a profile is asked for.
    pub profile: Option<Vec<(u64, u64)>>,
    /// Called with the machine before each instruction at this address.
    pub watch: Option<(Vec<u16>, fn(&Machine))>,
    /// The clock interrupt's work: the word at this address counts sixtieths of a second of the double-speed clock.
    pub ticks: u16,
    /// Stops a routine that does not come back.
    pub limit: u64,
}

impl Machine {
    /// Loads IMAGE.bin at the start of the code and IMAGE.sym, and runs the program's own start-up.
    pub fn new(image: &str) -> Result<Machine, String> {
        let read = |p: String| std::fs::read(&p).map_err(|e| format!("{p}: {e}"));
        let code = read(format!("{image}.bin"))?;
        let text = String::from_utf8(read(format!("{image}.sym"))?).map_err(|e| e.to_string())?;
        let symbols: BTreeMap<String, u16> = text
            .lines()
            .filter_map(|l| {
                let (addr, name) = l.split_once(' ')?;
                Some((name.trim_end_matches(" =").to_string(), u16::from_str_radix(addr, 16).ok()?))
            })
            .collect();
        let mut labels: Vec<(u16, String)> = text
            .lines()
            .filter(|l| !l.ends_with('=') && !l.contains('.'))
            .filter_map(|l| l.split_once(' '))
            .filter_map(|(addr, name)| Some((u16::from_str_radix(addr, 16).ok()?, name.to_string())))
            .collect();
        labels.sort();
        let variant = if symbols.get("H6309") == Some(&1) { Variant::Hd6309E } else { Variant::Mc6809E };
        let mut m = Machine {
            cpu: Mc6809::new(variant),
            mem: Memory {
                ram: vec![0xA5; 0x10000], // not zero, so that code which relies on cleared memory shows
                banks: vec![0; 32 * BANK_SIZE],
                bank: 0,
                clock: 0,
            },
            symbols,
            labels,
            profile: None,
            watch: None,
            ticks: 0,
            limit: 2_000_000_000,
        };
        let start = m.symbol("CODE")? as usize;
        m.mem.ram[start..start + code.len()].copy_from_slice(&code);
        while m.cpu.mode() != Mode::Run {
            m.cpu.step(&mut m.mem);
        }
        m.ticks = m.symbol("TICKS")?;
        m.mem.poke(m.ticks, 0);
        m.mem.poke(m.ticks + 1, 0);
        m.call("INIT")?;
        m.call("RECS")?;
        Ok(m)
    }

    /// Puts an HD6309E in native mode into the socket, for the code of the 68B09E.
    pub fn change_processor(&mut self) {
        self.cpu = Mc6809::new(Variant::Hd6309E);
        while self.cpu.mode() != Mode::Run {
            self.cpu.step(&mut self.mem);
        }
        self.cpu.md = chip_mc6809::md::NM;
    }

    pub fn symbol(&self, name: &str) -> Result<u16, String> {
        self.symbols
            .get(name)
            .copied()
            .ok_or_else(|| format!("no symbol {name}"))
    }

    /// Calls a routine with DP on ply 0's page and returns its clocks.
    pub fn call(&mut self, name: &str) -> Result<u64, String> {
        self.cpu.pc = self.symbol(name)?;
        self.cpu.dp = (FRAMES >> 8) as u8;
        let stack = self.symbol("STACK")?;
        self.cpu.s = stack - 2;
        self.mem.poke(stack - 2, (RETURN >> 8) as u8);
        self.mem.poke(stack - 1, RETURN as u8);
        let start = self.cpu.cycles;
        while self.cpu.pc != RETURN {
            let pc = self.cpu.pc as usize;
            if let Some((at, f)) = &self.watch {
                if at.contains(&(pc as u16)) {
                    f(self);
                }
            }
            let clocks = self.cpu.step(&mut self.mem);
            let before = self.mem.clock / TICK;
            self.mem.clock += clocks as u64;
            if self.mem.clock / TICK != before {
                let t = self.mem.word(self.ticks).wrapping_add(1);
                self.mem.poke(self.ticks, (t >> 8) as u8);
                self.mem.poke(self.ticks + 1, t as u8);
            }
            if let Some(p) = &mut self.profile {
                p[pc].0 += clocks as u64;
                p[pc].1 += 1;
            }
            if self.cpu.undefined != 0 {
                return Err(format!("{name}: an undefined instruction at ${pc:04X}"));
            }
            if self.cpu.cycles - start > self.limit {
                return Err(format!("{name}: no end after {} clocks, pc ${pc:04X}", self.limit));
            }
        }
        if self.cpu.s != stack {
            return Err(format!("{name}: the stack is at ${:04X}", self.cpu.s));
        }
        Ok(self.cpu.cycles - start)
    }

    /// Runs one instruction alone and returns its clocks and where it leaves the program counter.
    pub fn single(&mut self, at: u16, code: &[u8], tfm: bool) -> Result<(u32, u16), String> {
        for (i, b) in code.iter().enumerate() {
            self.mem.poke(at + i as u16, *b);
        }
        let c = &mut self.cpu;
        (c.pc, c.dp, c.cc, c.a, c.b) = (at, 0x20, 0x50, 1, 2);
        (c.x, c.y, c.u, c.s) = (0x2100, 0x2200, 0x2300, 0x2400);
        (c.e, c.f, c.v) = (if tfm { 0 } else { 0x25 }, if tfm { 1 } else { 0x10 }, 0);
        let clocks = self.cpu.step(&mut self.mem);
        if self.cpu.undefined != 0 {
            return Err("undefined on the model".into());
        }
        Ok((clocks, self.cpu.pc))
    }

    /// Puts a FEN into the set-up block, the pieces in the order in which they stand there, the kings first.
    pub fn set_position(&mut self, fen: &str) -> Result<(), String> {
        let bad = || format!("not a position: {fen}");
        let mut field = fen.split_whitespace();
        let block = self.symbol("SETB")?;
        let mut square = [0x80u8; 32];
        let mut code = [0u8; 32];
        let mut next = [1usize, 17];
        let (mut rank, mut file) = (7i32, 0i32);
        let mut board = [0u8; 128];
        for c in field.next().ok_or_else(bad)?.chars() {
            match c {
                '/' => {
                    rank -= 1;
                    file = 0;
                }
                '1'..='8' => file += c as i32 - '0' as i32,
                _ => {
                    let kind = match c.to_ascii_uppercase() {
                        'P' => 1,
                        'N' => 2,
                        'K' => 3,
                        'B' => 5,
                        'R' => 6,
                        'Q' => 7,
                        _ => return Err(bad()),
                    };
                    let side = c.is_ascii_lowercase() as usize;
                    let slot = if kind == 3 {
                        16 * side
                    } else {
                        next[side] += 1;
                        next[side] - 1
                    };
                    if !(0..8).contains(&rank) || file > 7 || slot > 31 || (kind != 3 && slot == 16 && side == 0) {
                        return Err(bad());
                    }
                    square[slot] = (rank * 16 + file) as u8;
                    code[slot] = kind + 8 * side as u8;
                    board[(rank * 16 + file) as usize] = code[slot];
                    file += 1;
                }
            }
        }
        if square[0] == 0x80 || square[16] == 0x80 {
            return Err(bad());
        }
        let side = if field.next() == Some("b") { 8 } else { 0 };
        let mut rights = 0;
        for (c, right, king, rook, offset) in
            [('K', 1, 0x04, 0x07, 0), ('Q', 2, 0x04, 0x00, 0), ('k', 4, 0x74, 0x77, 8), ('q', 8, 0x74, 0x70, 8)]
        {
            let given = fen.split_whitespace().nth(2).is_some_and(|f| f.contains(c));
            if given && board[king] == 3 + offset && board[rook] == 6 + offset {
                rights |= right;
            }
        }
        field.next();
        let ep = match field.next().map(str::as_bytes) {
            Some([f @ b'a'..=b'h', r @ b'1'..=b'8']) => (r - b'1') * 16 + f - b'a',
            _ => 0x80,
        };
        let clock = field.next().and_then(|f| f.parse::<u32>().ok()).unwrap_or(0) as u8;
        for i in 0..32 {
            self.mem.poke(block + i as u16, square[i]);
            self.mem.poke(block + 32 + i as u16, code[i]);
        }
        for (i, v) in [side, rights, ep, clock].into_iter().enumerate() {
            self.mem.poke(block + 64 + i as u16, v);
        }
        self.call("SETUP").map(|_| ())
    }

    pub fn frame(&self, name: &str) -> Result<u16, String> {
        Ok(FRAMES + self.symbol(name)?)
    }

    /// The clocks by routine: each address counts for the last label at or before it that is a routine's own.
    pub fn report(&self, per: f64, unit: &str) -> String {
        let Some(p) = &self.profile else { return String::new() };
        let mut sums: BTreeMap<&str, (u64, u64)> = BTreeMap::new();
        for (addr, &(clocks, entries)) in p.iter().enumerate() {
            if clocks == 0 {
                continue;
            }
            let i = self.labels.partition_point(|l| l.0 as usize <= addr);
            let Some((start, name)) = i.checked_sub(1).and_then(|i| self.labels.get(i)) else { continue };
            let s = sums.entry(name.as_str()).or_default();
            s.0 += clocks;
            if *start as usize == addr {
                s.1 = entries;
            }
        }
        let mut rows: Vec<_> = sums.into_iter().collect();
        rows.sort_by_key(|r| std::cmp::Reverse(r.1 .0));
        rows.iter()
            .map(|(n, (c, e))| {
                format!("{n:12} {:9.1} clocks a {unit} {:9.4} entries\n", *c as f64 / per, *e as f64 / per)
            })
            .collect()
    }
}
