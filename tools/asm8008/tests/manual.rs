//! asm8008 against Appendix II of Intel's MCS-8 user's manual (Rev 4, Nov 1973). Page numbers are
//! the printed ones: the syntax pp. 71–79, the errors p. 80, the listing p. 81, and the sample
//! program assembly pp. 82–83, whose object code column is the reference for the bytes.

use asm8008::assemble;

fn bytes_at(src: &str, at: u16, n: usize) -> Vec<u8> {
    let a = assemble(src);
    assert!(a.ok(), "{:?}\n{}", a.errors, a.listing);
    (0..n).map(|k| a.byte(at + k as u16).expect("assembled")).collect()
}

fn errors(src: &str) -> Vec<String> {
    assemble(src).errors.into_iter().map(|e| e.message).collect()
}

#[test]
fn the_sample_program_assembly_pp82_83() {
    let src = include_str!("data/mcs8-sample-p82.asm");
    let expected = include_str!("data/mcs8-sample-p82.expected");
    let a = assemble(src);
    assert!(a.ok(), "{:?}", a.errors);
    let mut count = 0;
    for line in expected.lines().filter(|l| !l.starts_with('#')) {
        let mut it = line.split_whitespace();
        let loc = u16::from_str_radix(it.next().unwrap(), 8).unwrap();
        for (k, b) in it.enumerate() {
            let want = u8::from_str_radix(b, 8).unwrap();
            assert_eq!(a.byte(loc + k as u16), Some(want), "at {:05o}", loc + k as u16);
            count += 1;
        }
    }
    assert_eq!(count, 0o214, "every byte from 00000 to 00213");
    assert_eq!(a.range(), Some((0, 0o214)), "the sample ends at 00214 (END)");
    // the symbol table printed on p. 82
    let table = [
        ("MUL", 0o0),
        ("MUL000", 0o13),
        ("MUL001", 0o25),
        ("UMUL", 0o36),
        ("UMULS", 0o40),
        ("UMUL00", 0o42),
        ("UMUL01", 0o54),
        ("DIV", 0o61),
        ("DIV000", 0o76),
        ("DIV001", 0o110),
        ("DIV002", 0o140),
        ("UDIVS", 0o144),
        ("UDIV", 0o146),
        ("UDIV00", 0o151),
        ("UDIV01", 0o173),
        ("DNEG", 0o204),
    ];
    let got: Vec<(&str, u16)> = a.symbols.iter().map(|(n, v)| (n.as_str(), *v)).collect();
    assert_eq!(got, table);
}

#[test]
fn move_statements_p73_p74() {
    // "LEH Move H to E", "LAM Load A from memory", "LMB Move B to memory",
    // "LCI 062B Load octal 062 into C", "LMI 135B Load octal 135 into memory"
    let src = " LEH\n LAM\n LMB\n LCI 062B\n LMI 135B\n END\n";
    assert_eq!(bytes_at(src, 0, 7), vec![0o345, 0o307, 0o371, 0o026, 0o062, 0o076, 0o135]);
}

#[test]
fn arithmetic_statements_p74() {
    // "ADB Add B to A", "SUM Subtract the contents of the memory location", "CPI 024B"
    assert_eq!(bytes_at(" ADB\n SUM\n CPI 024B\n", 0, 4), vec![0o201, 0o227, 0o074, 0o024]);
    // every ALU group with every source
    let groups = ["AD", "AC", "SU", "SB", "ND", "XR", "OR", "CP"];
    for (i, g) in groups.iter().enumerate() {
        for (j, r) in "ABCDEHLM".chars().enumerate() {
            assert_eq!(bytes_at(&format!(" {g}{r}\n"), 0, 1), vec![0o200 | (i as u8) << 3 | j as u8]);
        }
        assert_eq!(bytes_at(&format!(" {g}I 7\n"), 0, 2), vec![(i as u8) << 3 | 0o004, 7]);
    }
}

#[test]
fn rotate_call_jump_return_pp74_76() {
    let src = " RLC\n RRC\n RAL\n RAR\n RET\n";
    assert_eq!(bytes_at(src, 0, 5), vec![0o002, 0o012, 0o022, 0o032, 0o007]);
    // CTC/CFC/CTZ/CFZ/CTP/CFP/CTS/CFS and the jumps and returns with the same conditions
    let conds = [("FC", 0o00), ("FZ", 0o10), ("FS", 0o20), ("FP", 0o30), ("TC", 0o40), ("TZ", 0o50), ("TS", 0o60), ("TP", 0o70)];
    for (c, cc) in conds {
        assert_eq!(bytes_at(&format!(" C{c} 1234B\n"), 0, 3), vec![0o102 | cc, 0o234, 0o002], "C{c}");
        assert_eq!(bytes_at(&format!(" J{c} 1234B\n"), 0, 3), vec![0o100 | cc, 0o234, 0o002], "J{c}");
        assert_eq!(bytes_at(&format!(" R{c}\n"), 0, 1), vec![0o003 | cc], "R{c}");
    }
    assert_eq!(bytes_at(" CAL 37777B\n JMP 0\n", 0, 6), vec![0o106, 0o377, 0o077, 0o104, 0, 0]);
}

#[test]
fn io_increment_halt_restart_shl_p77() {
    // INP 0-7, OUT 10B-37B (§3.7)
    assert_eq!(bytes_at(" INP 0\n INP 7\n OUT 10B\n OUT 37B\n", 0, 4), vec![0o101, 0o117, 0o121, 0o177]);
    assert!(errors(" INP 8\n").iter().any(|e| e.contains("MAXIMUM = 7")));
    assert!(errors(" OUT 7\n").iter().any(|e| e.contains("MAXIMUM = 37B")));
    // INr/DCr for B..L (§3.8)
    assert_eq!(bytes_at(" INB\n DCL\n", 0, 2), vec![0o010, 0o061]);
    assert!(errors(" INA\n").iter().any(|e| e.starts_with("ILLEGAL OPCODE")));
    // HLT (§3.9), RST: the operand times octal 10 (§3.10)
    assert_eq!(bytes_at(" HLT\n RST 0\n RST 7\n", 0, 3), vec![0o000, 0o005, 0o075]);
    // SHL: LHI and LLI (§3.11)
    assert_eq!(bytes_at(" SHL 12345B\n", 0, 4), vec![0o056, 0o024, 0o066, 0o345]);
}

#[test]
fn org_and_def_p78_p79() {
    // the ORG example: LAB at 0, LCD at 1, SAM at 1000B
    let src = " LAB\n LCD\n ORG 1000B\nSAM LCD\n ORG 5000B\nSALLY DEF 1,4,177B,70B\n END\n";
    let a = assemble(src);
    assert!(a.ok(), "{:?}", a.errors);
    assert_eq!((a.byte(0), a.byte(1), a.byte(0o1000)), (Some(0o301), Some(0o323), Some(0o323)));
    assert_eq!(a.symbol("SAM"), Some(0o1000));
    assert_eq!((0..4).map(|k| a.byte(0o5000 + k).unwrap()).collect::<Vec<_>>(), vec![1, 4, 0o177, 0o70]);
    // the manual's own example writes DEF 1, 4, 777B, 7000B: those exceed 377B (§4.3)
    assert!(errors(" ORG 5000B\nSALLY DEF 1,4,777B,7000B\n").iter().any(|e| e.contains("MAXIMUM = 377B")));
    // "Data strings" examples of §4.3 (p. 79)
    let a = assemble(" DEF 24,133,37B,99,232,'ERROR'\n");
    assert!(a.ok(), "{:?}", a.errors);
    let got: Vec<u8> = (0..10).map(|k| a.byte(k).unwrap()).collect();
    assert_eq!(got, vec![24, 133, 0o37, 99, 232, b'E', b'R', b'R', b'O', b'R']);
    // a literal may contain blanks; minus numbers are stored as two's complements
    assert_eq!(bytes_at(" DEF 'A B',-1,-2\n", 0, 5), vec![b'A', b' ', b'B', 0o377, 0o376]);
    // an origin below the current count is an error (§5.0)
    assert!(errors(" LAB\n LAB\n ORG 1\n").iter().any(|e| e.starts_with("ILLEGAL ORIGIN")));
}

#[test]
fn equ_and_dad_p78_p79() {
    // the EQU example of §4.2, with the manual's typo CALL and OUT to device 2 corrected
    let src = "TELET EQU 4\nMAGT2 EQU 12B\nSAM EQU 1000B\n INP TELET\n LAB\n CAL SAM\n OUT MAGT2\n";
    assert_eq!(bytes_at(src, 0, 6), vec![0o111, 0o301, 0o106, 0o000, 0o002, 0o125]);
    // as printed: CALL is not an opcode, and OUT 2 is below 10B
    let e = errors("TELET EQU 4\nMAGT2 EQU 2\nSAM EQU 1000B\n INP TELET\n LAB\n CALL SAM\n OUT MAGT2\n");
    assert!(e.iter().any(|m| m == "ILLEGAL OPCODE CALL"));
    assert!(e.iter().any(|m| m.contains("MAXIMUM = 37B")));
    // DAD: 16-bit addresses, least significant byte first (§4.4)
    let src = "LINK DAD SUB1,SUB2\n ORG 400B\nSUB1 RET\nSUB2 RET\n";
    assert_eq!(bytes_at(src, 0, 4), vec![0o000, 0o001, 0o001, 0o001]);
    assert!(errors(" DAD 12\n").iter().any(|m| m == "ILLEGAL OPERAND"));
}

#[test]
fn symbols_numbers_expressions_p72() {
    // symbols of one to six characters, first alphabetic; * is the current location
    let src = "START2 LAI START2+3\nTED24 JMP *-2\nRONA3Z LAI 7-3+1\n";
    let a = assemble(src);
    assert!(a.ok(), "{:?}", a.errors);
    assert_eq!(a.byte(1), Some(3));
    assert_eq!((a.byte(3), a.byte(4)), (Some(0), Some(0)), "*-2 at 2 is 0");
    assert_eq!(a.byte(6), Some(5));
    // octal B, decimal up to 16383, a minus sign
    assert_eq!(bytes_at(" LAI 17B\n LAI -1\n JMP 16383\n", 0, 7), vec![0o006, 0o017, 0o006, 0o377, 0o104, 0o377, 0o077]);
    assert!(errors(" LAI 18B\n").iter().any(|m| m == "ILLEGAL NUMERIC CONTAINS CHARACTER 8"));
    assert!(errors(" JMP 16384\n").iter().any(|m| m.starts_with("ILLEGAL VALUE")));
    assert!(errors(" LAI 400B\n").iter().any(|m| m.contains("MAXIMUM = 377B")));
    // forward references are resolved by the second pass
    assert_eq!(bytes_at(" JMP LATER\nLATER RET\n", 0, 3), vec![0o104, 0o003, 0o000]);
}

#[test]
fn the_error_messages_p80() {
    assert!(errors("TOOLONG1 RET\n").iter().any(|m| m == "ILLEGAL SYMBOL"));
    assert!(errors("A RET\nA RET\n").iter().any(|m| m == "MULTIPLY DEFINED SYMBOL A"));
    assert!(errors(" JMP NOWHER\n").iter().any(|m| m == "UNDEFINED SYMBOL NOWHER"));
    assert!(errors(" JMP\n").iter().any(|m| m == "MISSING OPERAND FIELD"));
    assert!(errors(" EQU 4\n").iter().any(|m| m == "MISSING LABEL"));
    assert!(errors("X END\n").iter().any(|m| m == "ERRONEOUS LABEL"));
    assert!(errors("X ORG 10\n").iter().any(|m| m == "ERRONEOUS LABEL"));
    assert!(errors(" XYZ\n").iter().any(|m| m == "ILLEGAL OPCODE XYZ"));
    assert!(errors(" LMM\n").iter().any(|m| m == "ILLEGAL OPCODE LMM"), "11 111 111 is HLT, not a move");
}

#[test]
fn the_listing_columns_p81() {
    // 1-5 location, 8-10 / 12-14 / 16-18 / 20-22 the bytes, 25-72 the first 48 characters
    let a = assemble("HERE SHL 12345B  load H and L\n* a comment line\n END\n");
    let first = a.listing.lines().next().unwrap();
    assert_eq!(&first[0..5], "00000");
    assert_eq!(&first[7..10], "056");
    assert_eq!(&first[11..14], "024");
    assert_eq!(&first[15..18], "066");
    assert_eq!(&first[19..22], "345");
    assert_eq!(&first[24..], "HERE SHL 12345B  load H and L", "the source as written");
    // more than 48 characters: the rest on the next line (§2.7, p. 73)
    let long = format!(" RET {}\n", "X".repeat(60));
    let a = assemble(&long);
    let mut lines = a.listing.lines();
    assert_eq!(lines.next().unwrap().len(), 24 + 48);
    assert!(lines.next().unwrap().starts_with(&" ".repeat(24)));
    // the symbol table follows
    assert!(assemble("HERE RET\n").listing.contains("  1: HERE   00000"));
}

#[test]
fn binary_outputs() {
    let a = assemble(" ORG 10B\n LAI 1\n HLT\n");
    assert_eq!(a.binary_from_zero(), vec![0, 0, 0, 0, 0, 0, 0, 0, 0o006, 1, 0]);
    assert_eq!(a.binary_trimmed(), (0o10, vec![0o006, 1, 0]));
}

#[test]
fn lower_case_and_tabs_are_accepted() {
    // extensions (SYNTAX.md): the Tymshare PDP-10 version accepts tabs (p. 81)
    assert_eq!(bytes_at("start\tlai\t7\n\tdef\t'a'\n\tjmp\tstart\n", 0, 6), vec![0o006, 7, b'a', 0o104, 0, 0]);
}
