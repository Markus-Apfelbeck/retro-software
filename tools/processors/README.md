# processors: the Z80 and the 6502, for testing machine code

Two processors written in Rust, one file each, without any other package. A test puts its machine code into a memory, calls `step` and
gets the clocks of every instruction. That is enough to run a routine or a whole chess search and compare what comes out.

| File | Processor | What it covers |
|---|---|---|
| [`src/z80.rs`](src/z80.rs) | Zilog Z80 | every instruction, the undocumented ones too, with all flags; interrupts, NMI, the wait at every opcode fetch that some machines have, and the clocks between the bus accesses |
| [`src/mos6502.rs`](src/mos6502.rs) | MOS 6502 | what the engine LEO needs: 163 instruction codes. BRK, RTI, SED, decimal arithmetic and interrupts are missing; an unknown instruction stops the program with a message |

## Example

    use processors::z80::{Z80, Z80Bus};

    struct Ram(Vec<u8>);
    impl Z80Bus for Ram {
        fn read(&mut self, a: u16) -> u8 { self.0[a as usize] }
        fn write(&mut self, a: u16, v: u8) { self.0[a as usize] = v }
        fn input(&mut self, _port: u16) -> u8 { 0xff }
        fn output(&mut self, _port: u16, _v: u8) {}
    }

    // LD B,10; XOR A; loop: ADD A,B; DJNZ loop; HALT
    let mut ram = Ram(vec![0; 65536]);
    ram.0[..7].copy_from_slice(&[0x06, 10, 0xaf, 0x80, 0x10, 0xfd, 0x76]);
    let (mut cpu, mut clocks) = (Z80::new(), 0);
    while !cpu.halted { clocks += cpu.step(&mut ram) }
    assert_eq!((cpu.a, clocks), (55, 180));

[`tests/programs.rs`](tests/programs.rs) has this program and four more, for both processors.

## Tests

    cargo test --release

runs the short programs. The [SingleStepTests](https://github.com/SingleStepTests) are a public collection of single instructions with
the registers and the memory before and after; their files are large and not included. With their folders named, all of them run:

    Z80_TESTS=z80/v1 MOS6502_TESTS=65x02/6502/v1 cargo test --release -- --nocapture

What has been checked:

- **Z80:** all 1,092,000 cases of the collection are equal in the registers, the memory, the ports and the number of clocks.
- **6502:** 167 cases of a small sample of the collection (two for each instruction code) are equal; the others in it use an instruction
  that this file does not know, or the decimal mode. The complete collection has not been run on this file. It was also compared with
  the project's complete 6502, which is not part of this repository: 20 million single instructions with random registers and memory, no
  difference.

## Where the knowledge comes from

Both are the project's own work. No source of an emulator was read.

- **Z80:** the Z80 CPU User Manual (Zilog, UM0080) for everything documented; for the rest *The Undocumented Z80 Documented* (Sean Young),
  the notes on MEMPTR (`memptr_eng.txt`), the notes of 2018 on the flags of interrupted block instructions and on Q, and *Decoding Z80
  Opcodes* (Cristian Dinu). The project's emulators run on the same code.
- **6502:** written for LEO's tests and compared with the project's complete 6502, as said above. That one was written from the *MCS6500
  Microcomputer Family Programming Manual* and *Hardware Manual* (MOS Technology, 1976), the MCS6500 data sheet, *Extra Instructions Of The
  65XX Series CPU* (A. Vardy, 1996) and *64doc* (J. West and M. Mäkelä, 1994).
- **Test data,** run and never read as code: the SingleStepTests (MIT licence); for the Z80 also ZEXDOC and ZEXALL (Frank D. Cringle) and
  the test files of the FUSE emulator. None of it is included.

MIT licence, see [LICENSE](LICENSE).
