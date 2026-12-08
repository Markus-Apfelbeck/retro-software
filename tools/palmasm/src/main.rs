//! palmasm SOURCE OUT.bin [LISTING]: PALM source to a binary (from its lowest address) and a listing;
//! palmasm --dis FILE ORIGIN: the listing of a binary.
use palmasm::{asm, dis};
use std::process::ExitCode;

fn main() -> ExitCode {
    let a: Vec<String> = std::env::args().collect();
    if a.len() == 4 && a[1] == "--dis" {
        let b = std::fs::read(&a[2]).expect("read");
        let origin = u16::from_str_radix(a[3].trim_start_matches("0x"), 16).expect("hex origin");
        print!("{}", dis::listing(&b, origin));
        return ExitCode::SUCCESS;
    }
    if a.len() != 3 && a.len() != 4 {
        eprintln!("usage: palmasm SOURCE OUT.bin [LISTING] | palmasm --dis FILE ORIGIN");
        return ExitCode::from(2);
    }
    let src = std::fs::read_to_string(&a[1]).expect("read");
    match asm::assemble(&src) {
        Ok(p) => {
            std::fs::write(&a[2], &p.bytes).expect("write");
            if let Some(l) = a.get(3) {
                std::fs::write(l, p.listing.join("\n") + "\n").expect("write");
            }
            let last = p.origin as usize + p.bytes.len().max(1) - 1;
            println!("{}: {} bytes at X'{:04X}'-X'{last:04X}'", a[2], p.bytes.len(), p.origin);
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("{}: {e}", a[1]);
            ExitCode::FAILURE
        }
    }
}
