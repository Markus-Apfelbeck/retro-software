//! cocoscreen ROM CARTRIDGE 6809|6309 [WORD ...]: runs the program on the project's Color Computer 3 with 128 KB.
//!
//! ROM is the machine's 32 KB ROM or the stand-in of asm/standin.asm. The words are done in turn:
//!   fen=FEN       first of all words: the program begins with this position (the table START in the cartridge is changed)
//!   disk=ROM,IMAGE  first of all: the disk interface with its ROM instead of the cartridge; the image, or blank
//!   basic=LINE    a line for Disk BASIC (' stands for a quotation mark), then until it answers
//!   text=yes      the text screen
//!   trace=ADDR    until this address: the way there
//!   eject=yes     no disk in drive 0 any more
//!   says=yes      the program's line of text
//!   out=FILE      drive 0's disk
//!   memory=512    first of all: 512 KB instead of 128
//!   monitor=tv    next: no RGB monitor is plugged in
//!   tvshot=FILE   the picture on the composite output
//!   sound=yes     the tones since the last such word
//!   reset=yes     the button at the back
//!   survey=yes    the same, and which blocks of memory the start-up changes before the cartridge begins
//!   key=F1        a key without a character: F1, BREAK
//!   trap=ill|div  the processor meets an undefined instruction, or divides by 0, in the middle of the program
//!   board=yes     what stands on the board, as in a FEN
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
use periph_coco_disk::{disk_from_image, image_from_disk, skip, DiskInterface, TRACKS};
use periph_floppy_drive::SectorDisk;
use periph_coco_keyboard::{BREAK, F1};

/// SETB (asm/map.asm) for a FEN: squares and codes by slot, side, rights, e.p. square, clock. The FEN is trusted.
fn set_up(fen: &str) -> Result<[u8; 68], String> {
    let field: Vec<&str> = fen.split_whitespace().collect();
    let [placement, side, rights, ep, clock, ..] = field[..] else { return Err("fen=PLACEMENT SIDE RIGHTS EP CLOCK".into()) };
    let mut out = [0u8; 68];
    out[..32].fill(0x80);
    let mut next = [1, 17];
    for (r, row) in placement.split('/').enumerate() {
        let mut file = 0;
        for c in row.chars() {
            if let Some(n) = c.to_digit(10) {
                file += n as u8;
                continue;
            }
            let kind = " PNK?BRQ".find(c.to_ascii_uppercase()).ok_or("a piece")? as u8;
            let black = c.is_ascii_lowercase() as usize;
            let slot = if kind == 3 { 16 * black } else { next[black] };
            next[black] += (kind != 3) as usize;
            out[slot] = (7 - r as u8) * 16 + file;
            out[32 + slot] = kind + 8 * black as u8;
            file += 1;
        }
    }
    out[64] = if side == "b" { 8 } else { 0 };
    out[65] = "KQkq".chars().enumerate().filter(|(_, c)| rights.contains(*c)).map(|(i, _)| 1 << i).sum();
    out[66] = match ep.as_bytes() {
        [f, r] => (r - b'1') * 16 + f - b'a',
        _ => 0x80,
    };
    out[67] = clock.parse().map_err(|_| "the clock")?;
    Ok(out)
}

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
    let mut args = args.peekable();
    let memory = if args.next_if(|w| w == "memory=512").is_some() { Memory::K512 } else { Memory::K128 };
    let mut m = Coco3::with_cpu(Mc6809::new(variant), read(&rom)?, memory, Television::Ntsc).ok_or("the ROM has 32 KB")?;
    // Memory holds anything after the power comes on.
    let mut noise = 0x2A6D_365Bu32;
    for cell in m.board.store.ram.iter_mut() {
        noise ^= noise << 13;
        noise ^= noise >> 17;
        noise ^= noise << 5;
        *cell = noise as u8;
    }
    // disk=ROM,IMAGE: the disk interface in the slot instead of the cartridge
    let disk = args.next_if(|w| w.starts_with("disk="));
    let mut cartridge_rom = read(&cartridge)?;
    if let Some(fen) = args.next_if(|w| w.starts_with("fen=")) {
        let image = read(&cartridge.replace(".rom", ".bin"))?;
        let at = (symbol("START")? - symbol("CODE")?) as usize;
        let table = &image[at..at + 68];
        let place = cartridge_rom.windows(68).position(|w| w == table).ok_or("no table START in the cartridge")?;
        cartridge_rom[place..place + 68].copy_from_slice(&set_up(&fen[4..])?);
    }
    if let Some(word) = disk {
        let (rom, image) = word[5..].split_once(',').ok_or(usage)?;
        let mut interface = DiskInterface::new(read(rom)?, Television::Ntsc.dot_hz()).ok_or("not a disk ROM")?;
        let medium = if image == "blank" { SectorDisk::new() } else { disk_from_image(&read(image)?, skip::DSKINI).ok_or("not a disk image")? };
        interface.insert(0, Box::new(medium));
        m.board.insert(Box::new(interface));
    } else {
        m.board.insert(Box::new(RomCartridge::new(cartridge_rom, true).ok_or("not a cartridge")?));
    }
    m.board.set_rgb_monitor(args.next_if(|w| w == "monitor=tv").is_none());
    m.reset();
    let asking = symbol("GETKEY")?..symbol("SCAN")?;
    let (over, mover, franz) = (symbol("OVER")?, symbol("MOVER")?, symbol("FRANZ")?);
    for word in args {
        let (what, value) = word.split_once('=').ok_or(usage)?;
        let number = value.parse::<u64>().unwrap_or(0);
        match what {
            "wait" => m.run_fields(number),
            "reset" => m.reset(),
            // the button, then until the cartridge's code runs in RAM ($0E00, boot.asm): which 8 KB blocks of RAM did the start-up change?
            "survey" => {
                let before = m.board.store.ram.clone();
                m.reset();
                let limit = m.board.fields + 900;
                while m.cpu.pc != 0x0E00 && m.board.fields < limit {
                    m.step();
                }
                for (i, (a, b)) in before.chunks(0x2000).zip(m.board.store.ram.chunks(0x2000)).enumerate() {
                    let changed: Vec<usize> = (0..0x2000).filter(|&k| a[k] != b[k]).collect();
                    if let (Some(first), Some(last)) = (changed.first(), changed.last()) {
                        println!("block {:02X}: {} bytes changed, {first:04X} to {last:04X}", 0x30 + i, changed.len());
                    }
                }
            }
            "key" => {
                let key = match value {
                    "F1" => F1,
                    "BREAK" => BREAK,
                    _ => return Err(usage.into()),
                };
                m.board.set_key(key, true);
                m.run_fields(4);
                m.board.set_key(key, false);
                m.run_fields(4);
            }
            // three bytes at $0600, which the program does not use, and the processor sent there: $15, or DIVD #0
            "trap" => {
                let code: &[u8] = if value == "div" { &[0x11, 0x8D, 0x00] } else { &[0x15, 0x15, 0x15] };
                let ram = &mut m.board.store.ram;
                let at = (0x38 * 0x2000 + 0x600) % ram.len();
                ram[at..at + 3].copy_from_slice(code);
                m.cpu.pc = 0x0600;
            }
            "board" => {
                let (brd, codes) = (symbol("BRD")?, symbol("CODES")?);
                let mut rows = Vec::new();
                for rank in (0..8).rev() {
                    let (mut row, mut empty) = (String::new(), 0);
                    for file in 0..8 {
                        let slot = m.board.peek(brd + rank * 16 + file) as u16;
                        if slot == 0 {
                            empty += 1;
                            continue;
                        }
                        if empty > 0 {
                            row += &empty.to_string();
                            empty = 0;
                        }
                        row.push(b"?PNK?BRQ?pnk?brq"[m.board.peek(codes + slot) as usize & 15] as char);
                    }
                    if empty > 0 {
                        row += &empty.to_string();
                    }
                    rows.push(row);
                }
                println!("board {}", rows.join("/"));
            }
            "type" => {
                if !m.type_line(&value.replace('\'', "\"")) {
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
            "shot" | "tvshot" => {
                m.run_fields(2);
                let (w, h) = (board::VISIBLE_DOTS.len(), m.board.visible_lines().len());
                let mut out = format!("P6 {w} {h} 255\n").into_bytes();
                out.extend(if what == "shot" { m.board.rgb_picture() } else { m.board.composite_picture() });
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
            // the sound since the last such word: a line for each stretch of tone, its start, length, pitch and loudness
            "sound" => {
                let heard = m.board.take_sound();
                let last = heard.iter().rev().take(4800).map(|&v| v as i32).sum::<i32>() / 4800;
                let wave: Vec<i32> = heard.iter().map(|&v| v as i32 - last).collect();
                let mut tone: Option<usize> = None;
                let loud: Vec<bool> = wave.chunks(480).map(|c| c.iter().any(|v| v.abs() > 600)).collect();
                for (i, &l) in loud.iter().chain([&false]).enumerate() {
                    match (tone, l) {
                        (None, true) => tone = Some(i),
                        (Some(from), false) => {
                            let part = &wave[from * 480..(i * 480).min(wave.len())];
                            let up: Vec<usize> = (1..part.len()).filter(|&k| part[k - 1] < 0 && part[k] >= 0).collect();
                            let pitch = if up.len() > 1 { (up.len() - 1) * 48000 / (up[up.len() - 1] - up[0]) } else { 0 };
                            let peak = part.iter().map(|v| v.abs()).max().unwrap_or(0);
                            println!("tone at {} ms, {} ms, about {pitch} Hz, peak {peak}", from * 10, (i - from) * 10);
                            tone = None;
                        }
                        _ => {}
                    }
                }
                println!("heard {} ms, from {} to {}", heard.len() / 48, heard.iter().min().unwrap_or(&0), heard.iter().max().unwrap_or(&0));
            }
            // Disk BASIC: a line typed (a quotation mark is written '), then until OK stands last, or an error
            "basic" => {
                if !m.type_line(&value.replace('\'', "\"")) {
                    return Err(format!("no key for a character of {value}"));
                }
                let end = m.board.fields + 60 * 240;
                while m.board.fields < end {
                    m.run_fields(6);
                    let rows = m.board.text_screen();
                    let last = rows.iter().map(|r| r.trim_end_matches(['#', ' '])).rev().find(|r| !r.is_empty()).unwrap_or("").to_string();
                    if last == "OK" || last.contains("ERROR") {
                        break;
                    }
                }
            }
            // until the processor comes to an address or for 1,200 fields: the 40 addresses before it
            "trace" => {
                let at = u16::from_str_radix(value.trim_end_matches('!'), 16).or_else(|_| symbol(value)).map_err(|e| e.to_string())?;
                let end = m.board.fields + 1200;
                let mut way = std::collections::VecDeque::new();
                // =ADDR! : until the byte there changes
                let old = m.board.peek(at);
                while (if value.len() == 5 { m.board.peek(at) == old } else { m.cpu.pc != at }) && m.board.fields < end {
                    way.push_back(m.cpu.pc);
                    if way.len() > 40 {
                        way.pop_front();
                    }
                    m.step();
                }
                println!("{:04X} S {:04X} from {}", m.cpu.pc, m.cpu.s, way.iter().map(|a| format!("{a:04X}")).collect::<Vec<_>>().join(" "));
            }
            "eject" => {
                m.board.cartridge::<DiskInterface>().ok_or("no disk")?.eject(0);
            }
            // the program's line of text below the clocks, by its address
            "says" => {
                let text = m.board.peek(symbol("SAYS")?) as u16;
                let at = text << 8 | m.board.peek(symbol("SAYS")? + 1) as u16;
                println!("says {}", (0..20).map(|i| m.board.peek(at + i) as char).collect::<String>().trim_end());
            }
            "text" => println!("{}", m.board.text_screen().iter().map(|r| r.trim_end().to_string()).filter(|r| !r.is_empty()).collect::<Vec<_>>().join("\n")),
            // drive 0's disk as an image of 35 tracks
            "out" => {
                let interface = m.board.cartridge::<DiskInterface>().ok_or("no disk")?;
                let mut medium = interface.eject(0).ok_or("no disk in drive 0")?;
                std::fs::write(value, image_from_disk(medium.as_mut(), TRACKS, 1).ok_or("not formatted")?).map_err(|e| e.to_string())?;
                interface.insert(0, medium);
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
