//! Labels, expressions and directives (the language's own test list), then the extensions.
use std::collections::HashMap;
use z80asm::{assemble, Options};

fn opts_d(defs: &[(&str, i64)]) -> Options<'static> {
    Options { defines: defs.iter().map(|(n, v)| (n.to_string(), *v)).collect(), ..Default::default() }
}
fn bytes(src: &str) -> Vec<u8> {
    assemble(src, &Options::default()).unwrap_or_else(|e| panic!("{e}")).bytes
}
fn err(src: &str) -> String {
    assemble(src, &Options::default()).err().map(|e| e.to_string()).unwrap_or_else(|| panic!("no error for {src:?}"))
}

#[test]
fn numbers_in_every_notation() {
    assert_eq!(bytes(" DB 10, 0x1F, $2e, 3Fh, 0FFh, %1010, 0b11, 101b, 'A', \"B\", 0\n"), vec![10, 0x1f, 0x2e, 0x3f, 0xff, 10, 3, 5, 65, 66, 0]);
}

#[test]
fn usual_precedence() {
    assert_eq!(bytes(" DB 1+2*3, (1+2)*3, 7-2-1, 17/5, 17%5, -3+5, 1<<4|1, 6&3^1, ~0&15, !0, !5\n"), vec![7, 9, 4, 3, 2, 2, 17, 3, 15, 1, 0]);
    assert_eq!(bytes(" DB 1<2, 2<=2, 3>4, 4>=5, 5==5, 5!=5, 1&&0, 1||0, 2=2\n"), vec![1, 1, 0, 0, 1, 0, 0, 1, 1]);
    assert_eq!(bytes(" DB LOW(1234h), HIGH(1234h), low(-1)\n"), vec![0x34, 0x12, 0xff]);
}

#[test]
fn dollar_is_the_statement_address() {
    assert_eq!(bytes(" ORG 200h\n DW $\n DW $, $\n JR $\n DB $-200h\n"), vec![0, 2, 2, 2, 2, 2, 0x18, 0xfe, 8]);
}

#[test]
fn address_in_parentheses_versus_expression() {
    assert_eq!(bytes(" LD A,(5)\n LD A,(5)+1\n LD A,(2+3)*(1+1)\n LD HL,(5)\n LD HL,(5)|0\n"), vec![0x3a, 5, 0, 0x3e, 6, 0x3e, 10, 0x2a, 5, 0, 0x21, 5, 0]);
}

#[test]
fn errors_name_the_line() {
    let e = assemble(" NOP\n DB 1/0\n", &Options { file: Some("x.asm".into()), ..Default::default() }).unwrap_err().to_string();
    assert_eq!(e, "x.asm:2: division by zero");
    err(" DB 1+\n");
    err(" DB (1\n");
    assert!(err(" DB 12xyz\n").contains("bad number"));
}

#[test]
fn forward_and_backward_references() {
    let r = assemble(" ORG 8000h\nstart: JP end\nloop:\n DJNZ loop\n JR start\nend: RET\n", &Options::default()).unwrap();
    assert_eq!(r.bytes, vec![0xc3, 0x07, 0x80, 0x10, 0xfe, 0x18, 0xf9, 0xc9]);
    assert_eq!(r.symbols["start"], 0x8000);
    assert_eq!(r.symbols["end"], 0x8007);
    assert_eq!(r.origin, 0x8000);
}

#[test]
fn labels() {
    assert_eq!(bytes("here NOP\nthere\n JP there\n"), vec![0, 0xc3, 1, 0]);
    let r = assemble("a1: NOP\n.x: JR .x\nb1: NOP\n.x: JR .x\n JP a1.x\n JP b1.x\n", &Options::default()).unwrap();
    assert_eq!(r.bytes, vec![0, 0x18, 0xfe, 0, 0x18, 0xfe, 0xc3, 1, 0, 0xc3, 4, 0]);
    assert_eq!(r.symbols["b1.x"], 4);
    assert_eq!(bytes("Loop: nop\nloop: Jp Loop\n jP loop\n"), vec![0, 0xc3, 0, 0, 0xc3, 1, 0]);
    let r = assemble("a1 EQU b1+1\nb1 EQU c1+1\nc1 EQU last\n DB a1\n DS 9\nlast:\n", &Options::default()).unwrap();
    assert_eq!(r.bytes[0], 12);
    assert_eq!(bytes("PORT = 28h\n OUT (PORT),A\n"), vec![0xd3, 0x28]);
}

#[test]
fn refusals() {
    assert!(err("a1: NOP\na1: NOP\n").contains("a1 is defined twice"));
    assert!(err("a1 EQU 1\na1 EQU 2\n").contains("defined twice"));
    let e = assemble(" NOP\n LD HL,nowhere\n", &Options { file: Some("m.asm".into()), ..Default::default() }).unwrap_err().to_string();
    assert!(e.contains("m.asm:2: undefined symbol nowhere"), "{e}");
    assert!(err("a1 EQU b1\nb1 EQU a1\n DB a1\n").contains("undefined symbol"));
    assert!(err(" BLUB 1\n").contains("unknown mnemonic or directive BLUB"));
    assert!(err("r: DB 0\n LD HL,r\n").contains("r is a register or a condition"));
    assert!(err("nz EQU 5\n").contains("cannot be a label"));
}

#[test]
fn defines_from_the_caller() {
    assert_eq!(assemble(" DB MODEL\n", &opts_d(&[("MODEL", 7)])).unwrap().bytes, vec![7]);
}

#[test]
fn db_dw() {
    let mut want: Vec<u8> = b"Hi, ;there".to_vec();
    want.extend([13, 0x78, 0x61, 0x62, 0x72, 0x34, 0x12, 0xfe, 0xff, 1, 0x61, 5, 0]);
    assert_eq!(bytes(" DB \"Hi, ;there\",13,'x','ab',\"q\"+1\n DW 1234h, -2\n DEFB 1\n DEFM \"a\"\n DEFW 5\n"), want);
    assert_eq!(bytes(" DB \"a\\\"b\\n\\x7f\\\\\"\n"), vec![0x61, 0x22, 0x62, 10, 0x7f, 0x5c]);
    assert!(err(" DB \"ア\"\n").contains("not a byte"));
    assert!(err(" DB 300\n").contains("byte"));
    assert_eq!(bytes(" LD A,';' ; a comment, with (parens\n EX AF,AF' ; the other set\n"), vec![0x3e, 0x3b, 0x08]);
}

#[test]
fn ds_align_org_phase() {
    assert_eq!(bytes(" DB 1\n DS 3\n DS 2,0AAh\n ALIGN 8,0FFh\n DB 2\n ALIGN 8\n ALIGN 4\n DB 3\n"), vec![1, 0, 0, 0, 0xaa, 0xaa, 0xff, 0xff, 2, 0, 0, 0, 0, 0, 0, 0, 3]);
    let r = assemble(" ORG 110h\n DB 2\n ORG 100h\n DB 1\n", &Options::default()).unwrap();
    assert_eq!((r.origin, r.bytes.len(), r.bytes[0], r.bytes[1], r.bytes[0x10]), (0x100, 0x11, 1, 0, 2));
    let r = assemble(" ORG 100h\n LD HL,code\n JP 0C000h\ncode:\n PHASE 0C000h\nrun: JP run\nvar: DB $ & 255\n DEPHASE\nafter: DW after\n", &Options::default()).unwrap();
    assert_eq!((r.symbols["code"], r.symbols["run"], r.symbols["var"], r.symbols["after"]), (0x106, 0xc000, 0xc003, 0x10a));
    assert_eq!(r.bytes, vec![0x21, 6, 1, 0xc3, 0, 0xc0, 0xc3, 0, 0xc0, 3, 0x0a, 1]);
}

#[test]
fn incbin_and_include_relative_to_the_including_file() {
    let files: HashMap<&str, Vec<u8>> = [
        ("src/sub/inc.asm", b"inner: DB 2\n INCBIN \"blob.bin\",1,2\n INCBIN \"blob.bin\"\n".to_vec()),
        ("src/sub/blob.bin", vec![9, 8, 7, 6]),
    ]
    .into_iter()
    .collect();
    let read = |n: &str| files.get(n).cloned().ok_or_else(|| format!("no {n}"));
    let r = assemble(" DB 1\n INCLUDE \"sub/inc.asm\"\n DW inner\n", &Options { file: Some("src/main.asm".into()), read_file: Some(&read), ..Default::default() }).unwrap();
    assert_eq!(r.bytes, vec![1, 2, 8, 7, 9, 8, 7, 6, 1, 0]);
    assert!(err(" INCBIN \"x\"\n").contains("readFile"));
    let four = |_: &str| Ok(vec![0u8; 4]);
    let e = assemble(" INCBIN \"x\",3,2\n", &Options { read_file: Some(&four), ..Default::default() }).unwrap_err().to_string();
    assert!(e.contains("outside the file"));
    let bad = |_: &str| Ok(b" NOP\n LD A,(HL\n".to_vec());
    let e = assemble(" INCLUDE \"a.asm\"\n", &Options { file: Some("main.asm".into()), read_file: Some(&bad), ..Default::default() }).unwrap_err().to_string();
    assert!(e.starts_with("a.asm:2:"), "{e}");
}

#[test]
fn if_else_endif_assert_end() {
    let src = " IF PASOPIA\n DB 1\n IF 0\n DB 9\n ELSE\n DB 2\n ENDIF\n ELSE\n DB 3\n IF 1\n DB 4\n ENDIF\n ENDIF\n DB 5\n";
    assert_eq!(assemble(src, &opts_d(&[("PASOPIA", 1)])).unwrap().bytes, vec![1, 2, 5]);
    assert_eq!(assemble(src, &opts_d(&[("PASOPIA", 0)])).unwrap().bytes, vec![3, 4, 5]);
    assert!(err(" IF 1\n NOP\n").contains("IF without ENDIF"));
    assert!(err(" ENDIF\n").contains("ENDIF without IF"));
    assert!(err(" ELSE\n").contains("ELSE without IF"));
    assert_eq!(bytes(" NOP\n ASSERT $ == 1\n ASSERT end <= 100h, \"too long\"\nend:\n"), vec![0]);
    assert!(err(" DS 300\n ASSERT $ <= 100h, \"too long\"\n").contains("too long"));
    assert_eq!(bytes(" DB 1\n END\n this is not read\n"), vec![1]);
}

#[test]
fn listing_and_symbol_file() {
    let r = assemble(" ORG 100h\nstart: LD HL,1234h ; load\nK EQU 5\n DB \"abcdefgh\"\n", &Options::default()).unwrap();
    assert!(r.listing.contains(&"0100  21 34 12        start: LD HL,1234h ; load".to_string()), "{:#?}", r.listing);
    assert!(r.listing.iter().any(|l| l.starts_with("0005 ") && l.ends_with("K EQU 5")));
    assert!(r.listing.iter().any(|l| l.starts_with("0103  61 62 63 64 65+")));
    assert_eq!(r.symbol_file(), "0005 K\n0100 start\n");
    assert!(assemble("; nothing\n\n", &Options::default()).unwrap().bytes.is_empty());
}

// ---- the extensions ----

#[test]
fn macros_with_parameters_and_local_labels() {
    let src = "\
wait MACRO n, port
.again: IN A,(port)
 AND n
 JR Z,.again
 ENDM
main: wait 1, 99h
 wait 2, 0A8h
 JR .x
.x: RET
";
    let r = assemble(src, &Options::default()).unwrap();
    assert_eq!(r.bytes, vec![0xdb, 0x99, 0xe6, 1, 0x28, 0xfa, 0xdb, 0xa8, 0xe6, 2, 0x28, 0xfa, 0x18, 0x00, 0xc9]);
    assert_eq!(r.symbols["main.x"], 14);
    assert!(err(" foo MACRO\n NOP\n").contains("without ENDM"));
    assert!(err(" ENDM\n").contains("ENDM without MACRO"));
    err("LD MACRO\n ENDM\n");
    assert!(err("m MACRO\n ENDM\nm MACRO\n ENDM\n").contains("taken"));
    assert!(err("m MACRO a\n DB a\n ENDM\n m 1,2\n").contains("argument"));
}

#[test]
fn rept_repeats_with_unique_locals() {
    assert_eq!(bytes(" REPT 3\n DB 7\n ENDR\n"), vec![7, 7, 7]);
    assert_eq!(assemble(" REPT N*2\n NOP\n ENDR\n", &opts_d(&[("N", 2)])).unwrap().bytes, vec![0; 4]);
    assert_eq!(bytes("t: REPT 2\n.l: DJNZ .l\n ENDR\n"), vec![0x10, 0xfe, 0x10, 0xfe]);
    assert_eq!(bytes(" REPT 2\n REPT 2\n DB 1\n ENDR\n DB 2\n ENDR\n"), vec![1, 1, 2, 1, 1, 2]);
    assert!(err(" REPT later\n NOP\n ENDR\nlater EQU 2\n").contains("not known when the source is read"));
    assert!(err(" REPT 2\n NOP\n").contains("without ENDR"));
}

#[test]
fn banks_for_megaroms() {
    let src = "\
 BANK 0
 ORG 4000h
 DB 'A','B'
 DW entry
 LD A,BANK(far)
 CALL far
 BANK 2
 ORG 8000h
far: RET
 BANK 1
 ORG 4000h
entry: NOP
 PHASE 0C000h
inram: JP inram
 DEPHASE
back: DB 1
";
    let r = assemble(src, &Options::default()).unwrap();
    assert_eq!(r.origin, 0);
    assert_eq!(r.bytes.len(), 0x8001);
    assert_eq!(&r.bytes[..9], &[0x41, 0x42, 0x00, 0x40, 0x3e, 2, 0xcd, 0x00, 0x80]);
    assert_eq!(r.bytes[0x4000], 0x00);
    assert_eq!(&r.bytes[0x4001..0x4004], &[0xc3, 0x00, 0xc0]);
    assert_eq!(r.bytes[0x4004], 1);
    assert_eq!(r.bytes[0x8000], 0xc9);
    assert_eq!((r.symbols["far"], r.symbols["entry"], r.symbols["inram"], r.symbols["back"]), (0x8000, 0x4000, 0xc000, 0x4004));
    assert!(err(" BANK 0\n ORG 4000h\n DS 4000h\n DB 1\n").contains("bank 0 is full"));
    assert!(err(" NOP\n BANK 1\n").contains("BANK after output"));
}
