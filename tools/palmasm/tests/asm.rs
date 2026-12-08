//! The assembler against the disassembler (every halfword) and against a program run on the
//! PALM model.
use palmasm::asm::{assemble, canonical, display_code, one};
use palmasm::dis::text;

#[test]
fn every_halfword_assembles_back_from_its_listing_text() {
    for w in 0..=0xffffu16 {
        let t = text(w);
        let a = one(&t).unwrap_or_else(|e| panic!("{w:04X} {t}: {e}"));
        assert_eq!(a, canonical(w), "{w:04X} {t} -> {a:04X}");
        assert_eq!(text(a), t, "{w:04X}: the canonical form prints the same");
    }
}

#[test]
fn labels_expressions_directives_and_jmp() {
    let src = "
; the display demonstration of PALM-FEASIBILITY.md
SCREEN  EQU   X'0200'
        ORG   X'1000'
START   LDHI  R4,R0,+2
        DW    SCREEN
        LDHI  R5,R0,+2
        DW    MSG
        EMIT  R6,X'0A'
LOOP    LDBI  R7,R5,+1
        STBI  R7,R4,+1
        SUBI  R6,X'00'
        JNO   R6
        SUBI  R0,X'09'          ; back to LOOP
HALT    SUBI  R0,X'01'          ; stay here
        ORG   X'1020'
MSG     TEXT  'CHESS 5100'
";
    let p = assemble(src).unwrap();
    assert_eq!(p.origin, 0x1000);
    let want: Vec<u8> = [0xD401u16, 0x0200, 0xD501, 0x1020, 0x860A, 0x6750, 0x7740, 0xF600, 0xC603, 0xF009, 0xF001]
        .iter()
        .flat_map(|w| w.to_be_bytes())
        .collect();
    assert_eq!(&p.bytes[..22], &want[..]);
    assert_eq!(&p.bytes[0x20..0x2a], &[0x03, 0x08, 0x05, 0x13, 0x13, 0x00, 0x20, 0x1C, 0x1B, 0x1B]);
    assert_eq!(p.labels["LOOP"], 0x100A);
    assert_eq!(p.labels["HALT"], 0x1014);
    // the jump back lands on LOOP: R0 = HALT after the fetch, minus 9 + 1
    assert_eq!(0x1014 - 10, p.labels["LOOP"]);
    let j = assemble(" ORG X'2000'\n JMP THERE\n DS 4\nTHERE SUBI R0,X'01'\n").unwrap();
    assert_eq!(j.bytes, vec![0xD0, 0x08, 0x20, 0x08, 0, 0, 0, 0, 0xF0, 0x01]);
    assert_eq!(text(0xD008), "LDHI R0,R0");
    // JR: forward 4 bytes past the next word = ADDI R0,X'03'; back to itself = SUBI R0,X'01'
    let r = assemble(" ORG X'3000'\nA JR B\n MOVE R1,R2\n MOVE R1,R2\nB JR A\nC JR C\nD JR E\nE MOVE R1,R2\n").unwrap();
    assert_eq!(r.bytes[..2], [0xA0, 0x03]);
    assert_eq!(r.bytes[6..8], [0xF0, 0x07]);
    assert_eq!(r.bytes[8..10], [0xF0, 0x01]);
    assert_eq!(r.bytes[10..12], [0x00, 0x04]);
    assert!(assemble(" ORG X'3000'\nA JR B\n DS 300\nB MOVE R1,R2\n").is_err(), "out of range");
}

#[test]
fn errors_name_the_line() {
    let e = assemble(" ORG X'1000'\n MOVE R1,R2\n LDHI R16,R0\n").unwrap_err();
    assert_eq!(e.line, 3);
    assert!(assemble(" ORG X'1001'\n MOVE R1,R2\n").is_err(), "odd address");
    assert!(assemble(" JMP NOWHERE\n").is_err(), "unknown label");
    assert!(one("LDHD R1,X'0201'").is_err());
    assert_eq!(display_code('Z'), Some(0x1a));
}

