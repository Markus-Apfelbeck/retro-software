//! searches ENGINE-FOLDER NODES FENS: Xaver V's build for the CPC 6128 (cpcn) is the ZX Spectrum 128K's (zx128n) at other addresses and
//! with other banks. Both run here on a bare Z80 with nothing but their memory and their port for the banks; the program's part is played
//! by this test: it lays engine, network and value code where the loaders do, calls ENG_INIT, ENG_SETFEN and ENG_THINK, and compares the
//! result blocks, which hold the move, the value, the depth, the count of positions and the line. No clock runs, so the ticks are zero.
use processors::z80::{Z80, Z80Bus};

const BANK: usize = 0x4000;

struct Machine {
    ram: Vec<u8>,
    map: [usize; 4],
    cpc: bool,
}

impl Machine {
    fn at(&self, a: u16) -> usize {
        self.map[(a >> 14) as usize] * BANK + (a as usize & (BANK - 1))
    }
}

impl Z80Bus for Machine {
    fn read(&mut self, a: u16) -> u8 {
        self.ram[self.at(a)]
    }
    fn write(&mut self, a: u16, v: u8) {
        let i = self.at(a);
        self.ram[i] = v
    }
    fn input(&mut self, _port: u16) -> u8 {
        0xFF
    }
    fn output(&mut self, port: u16, v: u8) {
        if self.cpc {
            if port >> 8 == 0x7F && v & 0xC0 == 0xC0 {
                assert!(matches!(v & 7, 0 | 4..=7), "configuration {v:02X}h");
                self.map[1] = if v & 7 == 0 { 1 } else { (v & 7) as usize }
            }
        } else if port & 0x8002 == 0 {
            self.map[3] = (v & 7) as usize
        }
    }
}

struct Program {
    m: Machine,
    z: Z80,
    api: u16,
    own: u16, // the program's cells: a FEN, the list of banks, its stack
}

impl Program {
    fn new(folder: &str, cpc: bool) -> Self {
        let name = if cpc { "cpcn" } else { "zx128n" };
        let file = |x: &str| std::fs::read(format!("{folder}/{name}{x}")).unwrap_or_else(|e| panic!("{name}{x}: {e}"));
        let (base, network, table, map, own) =
            if cpc { (0u16, [4, 5], 0xC6u8, [0, 1, 2, 3], 0x9000u16) } else { (0x8000, [1, 3], 0x54, [6, 5, 2, 0], 0x6000) };
        let mut m = Machine { ram: vec![0xA5; 8 * BANK], map, cpc };
        for (bank, half) in network.iter().zip(file(".net").chunks(BANK)) {
            m.ram[bank * BANK..][..half.len()].copy_from_slice(half);
        }
        let code = file(".b7");
        m.ram[7 * BANK..][..0x3800].fill(0);
        m.ram[7 * BANK + 0x500..][..code.len()].copy_from_slice(&code);
        for (i, b) in file(".bin").iter().enumerate() {
            m.write(base + 0x100 + i as u16, *b);
        }
        m.write(own, table);
        let mut p = Program { m, z: Z80::new(), api: base + 0x102, own };
        p.z.set_af(50 << 8);
        p.z.set_bc(4 << 8 | 1);
        p.z.set_de(if cpc { 0xC000 } else { 0x5000 });
        p.z.set_hl(own);
        p.call(0);
        p
    }
    fn call(&mut self, entry: u16) {
        let (sp, back) = (self.own + 0x800, self.own + 0x900);
        self.m.write(sp, back as u8);
        self.m.write(sp + 1, (back >> 8) as u8);
        self.z.sp = sp;
        self.z.pc = self.api + 3 * entry;
        let mut clocks = 0u64;
        while self.z.pc != back {
            clocks += self.z.step(&mut self.m) as u64;
            assert!(clocks < 1 << 34, "no end at {:04X}h", self.z.pc);
        }
    }
    /// The result block's first 14 bytes (move, value, depth, kind, positions, ticks, the line's length) and the line.
    fn search(&mut self, fen: &str, nodes: u16) -> Vec<u8> {
        for (i, b) in fen.bytes().chain([0]).enumerate() {
            self.m.write(self.own + 0x10 + i as u16, b);
        }
        self.z.set_hl(self.own + 0x10);
        self.call(2);
        assert!(self.z.af() & 1 == 0, "refused: {fen}");
        self.z.set_hl(60_000);
        self.z.set_de(nodes);
        self.z.set_bc(0);
        self.z.set_af(0);
        self.call(6);
        let r = self.z.hl();
        let line = self.m.read(r + 13) as u16;
        assert!((1..=8).contains(&line), "the line has {line} moves");
        (0..14 + 3 * line).map(|i| self.m.read(r + i)).collect()
    }
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    assert!(a.len() == 4, "usage: searches ENGINE-FOLDER NODES FENS");
    let nodes: u16 = a[2].parse().expect("a number of positions below 65,536");
    let (mut zx, mut cpc) = (Program::new(&a[1], false), Program::new(&a[1], true));
    let fens = std::fs::read_to_string(&a[3]).expect("the FENs");
    let mut n = 0;
    for fen in fens.lines() {
        let (x, y) = (zx.search(fen, nodes), cpc.search(fen, nodes));
        assert!(u32::from_le_bytes([x[7], x[8], x[9], x[10]]) > 0, "nothing searched: {fen}");
        assert_eq!(x, y, "{fen}");
        n += 1;
    }
    assert!(n > 0, "no FEN");
    println!("{n} searches of {nodes} positions: the CPC's and the Spectrum's engine agree");
}
