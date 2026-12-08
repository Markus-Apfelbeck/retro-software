//! palmasm: the PALM assembler and disassembler with IBM's mnemonics and operand forms (5100 MIM SY31-0405-3,
//! Appendix C), a pinned copy of the calcsim project's tool (see PINNED.md).

pub mod asm;

pub mod dis {
    //! The PALM disassembler (MIM5100 Appendix C). One halfword is one microinstruction.

    /// The register-op mnemonics by modifier (op code 0; MIM5100 p. 353-355).
    pub const OP0: [&str; 16] = [
        "MVM2", "MVM1", "MVP1", "MVP2", "MOVE", "AND", "ORB", "XOR", "ADD", "SUB", "ADDS1", "ADDS2", "HTL", "LTH",
        "GETR", "GETA",
    ];
    /// The jump mnemonics by jump modifier (op code C; MIM5100 p. 354).
    pub const JUMPS: [&str; 16] = [
        "JLE", "JLO", "JEQ", "JNO", "JALL", "JALLM", "JNOM", "JHAM", "JHI", "JHE", "JHL", "JSB", "JSN", "JSNM", "JSM",
        "JHSNM",
    ];
    /// The address modifiers 0-7 (MIM5100 p. 365): +1..+4, -1..-4; 8-F no change.
    pub const MODS: [&str; 8] = ["+1", "+2", "+3", "+4", "-1", "-2", "-3", "-4"];

    fn m(x: u16) -> String {
        if x < 8 {
            format!(",{}", MODS[x as usize])
        } else {
            String::new()
        }
    }

    /// The mnemonic and operands of one microinstruction, IBM's forms: registers `R0`-`R15`, device
    /// addresses as one hex digit, immediates as two hex digits (ADDI and SUBI show the data as
    /// coded; their effect is data + 1), direct addresses as the byte address (field x 2).
    pub fn text(w: u16) -> String {
        let op = w >> 12;
        let x = (w >> 8) & 15;
        let y = (w >> 4) & 15;
        let z = w & 15;
        let i = w & 0xff;
        match op {
            0 if z >= 0xe => format!("{} {x:X},R{y}", OP0[z as usize]),
            0 => format!("{} R{x},R{y}", OP0[z as usize]),
            1 => format!("CTL {x:X},X'{i:02X}'"),
            2 => format!("LDHD R{x},X'{:04X}'", i * 2),
            3 => format!("STHD R{x},X'{:04X}'", i * 2),
            4 => format!("PUTB {x:X},R{y}{}", m(z)),
            5 => format!("STHI R{x},R{y}{}", m(z)),
            6 => format!("LDBI R{x},R{y}{}", m(z)),
            7 => format!("STBI R{x},R{y}{}", m(z)),
            8 => format!("EMIT R{x},X'{i:02X}'"),
            9 => format!("CLRI R{x},X'{i:02X}'"),
            0xa => format!("ADDI R{x},X'{i:02X}'"),
            0xb => format!("SETI R{x},X'{i:02X}'"),
            0xc => match z {
                // JNO, JALL, JSB, JSN test Rx alone (MIM5100 p. 368-369: "Register Ry is not used")
                3 | 4 | 0xb | 0xc => format!("{} R{x}", JUMPS[z as usize]),
                _ => format!("{} R{x},R{y}", JUMPS[z as usize]),
            },
            0xd => format!("LDHI R{x},R{y}{}", m(z)),
            0xe if z >= 0xc && x == 0 => match z {
                0xc => format!("SHFTR R{y},1"),
                0xd => format!("ROTR R{y},1"),
                0xe => format!("ROTR R{y},3"),
                _ => format!("ROTR R{y},4"),
            },
            0xe if z >= 0xc => format!("GETRB {x:X},R{y}"),
            0xe => format!("GETB {x:X},R{y}{}", m(z)),
            _ => format!("SUBI R{x},X'{i:02X}'"),
        }
    }

    /// A listing of `bytes` (big-endian halfwords) as if loaded at `origin`: `aaaa  wwww  text`.
    pub fn listing(bytes: &[u8], origin: u16) -> String {
        let mut s = String::new();
        for (k, h) in bytes.chunks_exact(2).enumerate() {
            let w = u16::from_be_bytes([h[0], h[1]]);
            let a = origin.wrapping_add(2 * k as u16);
            s.push_str(&format!("{a:04X}  {w:04X}  {}\n", text(w)));
        }
        s
    }
}
