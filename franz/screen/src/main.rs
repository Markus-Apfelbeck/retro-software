//! cocoscreen ROM CARTRIDGE 6809|6309 [WORD ...]: runs the program on the project's Color Computer 3 with 128 KB.
//!
//! ROM is the machine's 32 KB ROM or the stand-in of asm/standin.asm. The words are done in turn:
//!   wait=N        N fields (sixtieths of a second)
//!   type=TEXT     the text and ENTER
//!   until=N       until the program waits for the user's move or the game is over, at most N fields
//!   auto=N        Franz plays both sides by the command "go", at most N half-moves
//!   shot=FILE     the picture on an RGB monitor, as PPM
//!   moves=yes     the game's moves, and the number of the last text about its end (SAID)
//!   peek=ADDR,N   N bytes from the address, hexadecimal
//! The program's symbols come from CARTRIDGE's .sym beside it (coco1.rom, coco1.sym).
use bus_coco_cartridge::RomCartridge;
use chip_mc6809::{Mc6809, Variant};
use exhibit_coco3::{board, Coco3, Memory, Television};

fn main() -> Result<(), String> {
    let mut args = std::env::args().skip(1);
    let usage = "cocoscreen ROM CARTRIDGE 6809|6309 [WORD ...]";
    let rom = args.next().ok_or(usage)?;
    let cartridge = args.next().ok_or(usage)?;
    let variant = match args.next().as_deref() {
        Some("6809") => Variant::Mc6809E,
        Some("6309") => Variant::Hd6309E,
        _ => return Err(usage.into()),
    };
    let read = |p: &str| std::fs::read(p).map_err(|e| format!("{p}: {e}"));
    let symbols = String::from_utf8(read(&cartridge.replace(".rom", ".sym"))?).map_err(|e| e.to_string())?;
    let symbol = |name: &str| {
        symbols
            .lines()
            .find_map(|l| l.split_once(' ').filter(|(_, n)| n.trim_end_matches(" =") == name))
            .and_then(|(a, _)| u16::from_str_radix(a, 16).ok())
            .ok_or(format!("no symbol {name}"))
    };
    let mut m = Coco3::with_cpu(Mc6809::new(variant), read(&rom)?, Memory::K128, Television::Ntsc).ok_or("the ROM has 32 KB")?;
    m.board.insert(Box::new(RomCartridge::new(read(&cartridge)?, true).ok_or("not a cartridge")?));
    m.board.set_rgb_monitor(true);
    m.reset();
    let asking = symbol("GETKEY")?..symbol("SCAN")?;
    let (over, mover, franz) = (symbol("OVER")?, symbol("MOVER")?, symbol("FRANZ")?);
    for word in args {
        let (what, value) = word.split_once('=').ok_or(usage)?;
        let number = value.parse::<u64>().unwrap_or(0);
        match what {
            "wait" => m.run_fields(number),
            "type" => {
                if !m.type_line(value) {
                    return Err(format!("no key for a character of {value}"));
                }
            }
            // Franz against itself: "go" for every half-move until the game is over
            "auto" => {
                for ply in 0..number {
                    if m.board.peek(over) != 0 {
                        println!("over after {ply} half-moves");
                        break;
                    }
                    let mover_now = m.board.peek(mover);
                    if !m.type_line("go") {
                        return Err("no key".into());
                    }
                    let start = m.board.fields;
                    while m.board.peek(over) == 0 && m.board.peek(mover) == mover_now {
                        m.run_fields(1);
                        if m.board.fields > start + 6000 {
                            return Err(format!("no move after 6000 fields, pc {:04X}", m.cpu.pc));
                        }
                    }
                    m.run_fields(20);
                }
            }
            "until" => {
                let start = m.board.fields;
                m.run_fields(30);
                while !(asking.contains(&m.cpu.pc) && (m.board.peek(over) != 0 || m.board.peek(mover) != m.board.peek(franz))) {
                    m.step();
                    if m.board.fields > start + number {
                        return Err(format!("no prompt after {number} fields, pc {:04X}", m.cpu.pc));
                    }
                }
                println!("prompt after {} fields", m.board.fields - start);
            }
            "shot" => {
                m.run_fields(2);
                let (w, h) = (board::VISIBLE_DOTS.len(), m.board.visible_lines().len());
                let mut out = format!("P6 {w} {h} 255\n").into_bytes();
                out.extend(m.board.rgb_picture());
                std::fs::write(value, out).map_err(|e| e.to_string())?;
            }
            // the game so far as e2e4 e7e5 ..., and the program's line of text by its first letter's address
            "moves" => {
                let word = |a: u16| (m.board.peek(a) as u16) << 8 | m.board.peek(a + 1) as u16;
                let (count, game) = (word(symbol("PLYNO1")?), symbol("GAME")?);
                let square = |s: u16| format!("{}{}", (b'a' + (s & 7) as u8) as char, (s >> 4 & 7) + 1);
                let names: Vec<String> = (0..count)
                    .map(|i| word(game + 2 * i))
                    .map(|w| {
                        let kind = (w >> 11 & 1) << 2 | (w >> 7 & 1) << 1 | w >> 3 & 1;
                        let piece = if w & 0x8000 != 0 { ["", "", "n", "", "", "b", "r", "q"][kind as usize] } else { "" };
                        format!("{}{}{piece}", square(w >> 8), square(w & 0xFF))
                    })
                    .collect();
                println!("moves {}", names.join(" "));
                println!("said {}", m.board.peek(symbol("SAID")?));
            }
            "peek" => {
                let (a, n) = value.split_once(',').ok_or(usage)?;
                let a = u16::from_str_radix(a, 16).or_else(|_| symbol(a)).map_err(|e| e.to_string())?;
                let n: u16 = n.parse().map_err(|_| usage)?;
                println!("{a:04X}: {}", (0..n).map(|i| format!("{:02X}", m.board.peek(a.wrapping_add(i)))).collect::<Vec<_>>().join(" "));
            }
            _ => return Err(usage.into()),
        }
    }
    println!("pc {:04X}, {} fields, {} undefined instructions", m.cpu.pc, m.board.fields, m.cpu.undefined);
    Ok(())
}
