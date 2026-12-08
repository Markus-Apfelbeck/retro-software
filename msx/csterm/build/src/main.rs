//! csterm-build [OUT [FONT]]: CSTERM's release images from src/, assembled by the project's
//! assembler, into OUT (default `out/`), with SHA256SUMS. The same sources and font always give the
//! same bytes.
//! csterm-build --no-petscii [OUT]: the same program without the PETSCII mode, so with no font from a
//! ROM at all: CSTERMNP.ROM (32 KB) and CSTMGNP.ROM (MegaROM), with SHA256SUMS.
//!
//! | File | What |
//! |---|---|
//! | CSTERM.ROM | the 32 KB cartridge (4000h-BFFFh), any MSX with an RS-232C cartridge |
//! | CSTERMMG.ROM | the 128 KB ASCII16 MegaROM, every tier, the turbo R at its fullest |
//!
//! Both carry PETSCII, whose font is the Commodore 64 character ROM 901225-01 (4096 bytes; public
//! tier by project decision, 5 Dec 2026). No ROM image is part of CSTERM's source (the project's rule for
//! media), so the build takes it from its media pack: FONT is that file or a folder
//! holding it (the pack `c64.rom.characters-901225-01`); without FONT the folders of `CSTERM_FONT_PATH`
//! (`:`-separated) are searched. The file is used only when its bytes hash to [`FONT_SHA256`].
mod sha256;

use std::path::{Path, PathBuf};

/// The release's settings: Shift-JIS at the start, PETSCII by CTRL+F1, the line at 9600 bit/s (the
/// RMC 1496 follows the line's rate; the setup will choose later).
const RELEASE: [(&str, i64); 6] = [("CHARSET", 0), ("FIELD_SWAP", 0), ("REPLAY", 0), ("BAUD", 9600), ("PETFONT", 1), ("BIGPROBE", -1)];

/// The C64 character ROM 901225-01 (4096 bytes; the machine's own, never part of this source).
pub const FONT_SHA256: &str = "fd0d53b8480e86163ac98998976c72cc58d5dd8eb824ed7b829774e74213b420";
const FONT_SIZE: u64 = 4096;

fn src_dir() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../src")
}

/// One image: csterm.asm with the release settings, MEGA, and `font` (4096 bytes) as PETSCII's font.
pub fn image(mega: bool, font: &[u8]) -> Result<Vec<u8>, String> {
    assemble(mega, Some(font))
}

/// One image without the PETSCII mode (PETFONT 0): no font from a ROM is needed or included.
pub fn image_without_petscii(mega: bool) -> Result<Vec<u8>, String> {
    assemble(mega, None)
}

fn assemble(mega: bool, font: Option<&[u8]>) -> Result<Vec<u8>, String> {
    let dir = src_dir();
    let petfont = font.is_some();
    let font = font.map(|f| f.to_vec());
    let read = move |name: &str| match (name, &font) {
        ("petfont.bin", Some(f)) => Ok(f.clone()),
        _ => std::fs::read(dir.join(name)).map_err(|e| format!("{name}: {e}")),
    };
    let source = std::fs::read_to_string(src_dir().join("csterm.asm")).map_err(|e| e.to_string())?;
    let mut defines: Vec<(String, i64)> = RELEASE.iter().map(|(n, v)| (n.to_string(), if *n == "PETFONT" { petfont as i64 } else { *v })).collect();
    defines.push(("MEGA".into(), mega as i64));
    let opts = z80asm::Options { file: Some("csterm.asm".into()), read_file: Some(&read), defines };
    Ok(z80asm::assemble(&source, &opts).map_err(|e| e.to_string())?.bytes)
}

fn sha_hex(bytes: &[u8]) -> String {
    sha256::hex(&sha256::sha256(bytes))
}

/// The font's bytes from `path` (the file, or a folder searched below), else from `CSTERM_FONT_PATH`.
pub fn find_font(path: Option<&Path>) -> Result<Vec<u8>, String> {
    let dirs: Vec<PathBuf> = match path {
        Some(p) if p.is_file() => {
            let b = std::fs::read(p).map_err(|e| format!("{}: {e}", p.display()))?;
            return if sha_hex(&b) == FONT_SHA256 { Ok(b) } else { Err(format!("{} is not the C64 character ROM 901225-01 (sha256 {FONT_SHA256})", p.display())) };
        }
        Some(p) => vec![p.to_path_buf()],
        None => std::env::var_os("CSTERM_FONT_PATH").map(|v| std::env::split_paths(&v).filter(|p| !p.as_os_str().is_empty()).collect()).unwrap_or_default(),
    };
    for d in &dirs {
        if let Some(b) = search(d, 8) {
            return Ok(b);
        }
    }
    Err(format!("the C64 character ROM 901225-01 (pack c64.rom.characters-901225-01, sha256 {FONT_SHA256}) is not in {}", if dirs.is_empty() { "FONT or CSTERM_FONT_PATH (neither given)".into() } else { dirs.iter().map(|d| d.display().to_string()).collect::<Vec<_>>().join(":") }))
}

fn search(dir: &Path, depth: u32) -> Option<Vec<u8>> {
    let mut entries: Vec<PathBuf> = std::fs::read_dir(dir).ok()?.flatten().map(|e| e.path()).collect();
    entries.sort();
    for p in entries {
        if p.is_dir() {
            if depth > 0 {
                if let Some(b) = search(&p, depth - 1) {
                    return Some(b);
                }
            }
        } else if std::fs::metadata(&p).is_ok_and(|m| m.len() == FONT_SIZE) {
            if let Ok(b) = std::fs::read(&p) {
                if sha_hex(&b) == FONT_SHA256 {
                    return Some(b);
                }
            }
        }
    }
    None
}

fn main() {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    let no_petscii = args.first().is_some_and(|a| a == "--no-petscii");
    if no_petscii {
        args.remove(0);
    }
    let out = PathBuf::from(args.first().cloned().unwrap_or_else(|| "out".into()));
    let font = args.get(1).map(PathBuf::from);
    let done = if no_petscii { build_without_petscii(&out) } else { build(&out, font.as_deref()) };
    if let Err(e) = done {
        eprintln!("csterm-build: {e}");
        std::process::exit(1);
    }
}

fn build(out: &Path, font: Option<&Path>) -> Result<(), String> {
    let font = find_font(font)?;
    std::fs::create_dir_all(out).map_err(|e| e.to_string())?;
    let mut sums = String::new();
    for (name, mega, size) in [("CSTERM.ROM", false, 0x8000usize), ("CSTERMMG.ROM", true, 0x20000)] {
        let bytes = image(mega, &font)?;
        if bytes.len() != size {
            return Err(format!("{name}: {} bytes, not {size}", bytes.len()));
        }
        std::fs::write(out.join(name), &bytes).map_err(|e| e.to_string())?;
        sums.push_str(&format!("{}  {name}\n", sha_hex(&bytes)));
        println!("{name}: {} bytes", bytes.len());
    }
    std::fs::write(out.join("SHA256SUMS"), &sums).map_err(|e| e.to_string())?;
    print!("{sums}");
    Ok(())
}

fn build_without_petscii(out: &Path) -> Result<(), String> {
    std::fs::create_dir_all(out).map_err(|e| e.to_string())?;
    let mut sums = String::new();
    for (name, mega, size) in [("CSTERMNP.ROM", false, 0x8000usize), ("CSTMGNP.ROM", true, 0x20000)] {
        let bytes = image_without_petscii(mega)?;
        if bytes.len() != size {
            return Err(format!("{name}: {} bytes, not {size}", bytes.len()));
        }
        std::fs::write(out.join(name), &bytes).map_err(|e| e.to_string())?;
        sums.push_str(&format!("{}  {name}\n", sha_hex(&bytes)));
        println!("{name}: {} bytes", bytes.len());
    }
    std::fs::write(out.join("SHA256SUMS"), &sums).map_err(|e| e.to_string())?;
    print!("{sums}");
    Ok(())
}

#[cfg(test)]
mod tests {
    /// A stand-in of the font's size: the real one is media, not in this repository.
    fn stand_in() -> Vec<u8> {
        (0..4096).map(|i| (i * 13) as u8).collect()
    }

    #[test]
    fn the_images_build_the_same_twice() {
        for mega in [false, true] {
            assert_eq!(super::image(mega, &stand_in()).unwrap(), super::image(mega, &stand_in()).unwrap());
        }
    }

    #[test]
    fn the_images_without_petscii_build_the_same_twice_and_carry_no_font() {
        for mega in [false, true] {
            let a = super::image_without_petscii(mega).unwrap();
            assert_eq!(a, super::image_without_petscii(mega).unwrap());
            assert_eq!(a.len(), if mega { 0x20000 } else { 0x8000 });
            assert_ne!(a, super::image(mega, &stand_in()).unwrap(), "PETFONT 0 is another program");
        }
    }

    #[test]
    fn a_font_that_is_not_901225_01_is_refused() {
        let dir = std::env::temp_dir().join(format!("csterm-build-font-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let f = dir.join("chargen.bin");
        std::fs::write(&f, stand_in()).unwrap();
        assert!(super::find_font(Some(&f)).is_err(), "a file with other bytes");
        assert!(super::find_font(Some(&dir)).is_err(), "a folder without it");
        std::fs::remove_file(&f).unwrap();
        std::fs::remove_dir(&dir).unwrap();
    }
}
