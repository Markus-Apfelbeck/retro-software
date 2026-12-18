// The LH5801 instruction set as data: every opcode, its mnemonic, its length in bytes and its time
// in machine cycles, transcribed from the command list of Sharp's PC-1500 Technical Reference
// Manual (pp. 55-59, read from the page images) and cross-checked against the manual's
// hexadecimal listing (pp. 60-62). The core (lh5801.ts) implements the semantics; the tests
// assert for every entry that the core consumes exactly `bytes` bytes and `cycles` cycles.
//
// `cycles` is the base time; branches add their taken time in `taken` (forward / backward), and
// conditional vector calls in `taken` too.

export type Reg = "X" | "Y" | "U";
export const REGS: readonly Reg[] = ["X", "Y", "U"];

export interface OpInfo {
  /** The opcode byte (after the FD prefix when `fd`). */
  code: number;
  fd: boolean;
  /** Assembler form, e.g. "ADC XL", "ANI #(Y),i", "BCS +i". */
  mnemonic: string;
  /** Length including the FD prefix and every operand byte. */
  bytes: number;
  /** Machine cycles (not taken, for conditional ones). */
  cycles: number;
  /** Conditional transfers: cycles when taken (forward, backward for relative branches). */
  taken?: number;
}

const ops: OpInfo[] = [];
const add = (code: number, fd: boolean, mnemonic: string, bytes: number, cycles: number, taken?: number) =>
  ops.push({ code, fd, mnemonic, bytes, cycles, ...(taken !== undefined ? { taken } : {}) });

/** One entry per register X, Y, U: the R field is bits 5-4 of `base`. */
const perReg = (base: number, fd: boolean, form: (r: Reg) => string, bytes: number, cycles: number) =>
  REGS.forEach((r, i) => add(base | (i << 4), fd, form(r), bytes, cycles));

// --- arithmetic and logic (p.55-56) ---
perReg(0x02, false, (r) => `ADC ${r}L`, 1, 6);
perReg(0x82, false, (r) => `ADC ${r}H`, 1, 6);
perReg(0x03, false, (r) => `ADC (${r})`, 1, 7);
add(0xa3, false, "ADC (ab)", 3, 13);
perReg(0x03, true, (r) => `ADC #(${r})`, 2, 11);
add(0xa3, true, "ADC #(ab)", 4, 17);
add(0xb3, false, "ADI A,i", 2, 7);
perReg(0x4f, false, (r) => `ADI (${r}),i`, 2, 13);
add(0xef, false, "ADI (ab),i", 4, 19);
perReg(0x4f, true, (r) => `ADI #(${r}),i`, 3, 17);
add(0xef, true, "ADI #(ab),i", 5, 23);
perReg(0x8c, false, (r) => `DCA (${r})`, 1, 15);
perReg(0x8c, true, (r) => `DCA #(${r})`, 2, 19);
perReg(0xca, true, (r) => `ADR ${r}`, 2, 11);

perReg(0x00, false, (r) => `SBC ${r}L`, 1, 6);
perReg(0x80, false, (r) => `SBC ${r}H`, 1, 6);
perReg(0x01, false, (r) => `SBC (${r})`, 1, 7);
add(0xa1, false, "SBC (ab)", 3, 13);
perReg(0x01, true, (r) => `SBC #(${r})`, 2, 11);
add(0xa1, true, "SBC #(ab)", 4, 17);
add(0xb1, false, "SBI A,i", 2, 7);
perReg(0x0c, false, (r) => `DCS (${r})`, 1, 13);
perReg(0x0c, true, (r) => `DCS #(${r})`, 2, 17);

perReg(0x09, false, (r) => `AND (${r})`, 1, 7);
add(0xa9, false, "AND (ab)", 3, 13);
perReg(0x09, true, (r) => `AND #(${r})`, 2, 11);
add(0xa9, true, "AND #(ab)", 4, 17);
add(0xb9, false, "ANI A,i", 2, 7);
perReg(0x49, false, (r) => `ANI (${r}),i`, 2, 13);
add(0xe9, false, "ANI (ab),i", 4, 19);
perReg(0x49, true, (r) => `ANI #(${r}),i`, 3, 17);
add(0xe9, true, "ANI #(ab),i", 5, 23);

perReg(0x0b, false, (r) => `ORA (${r})`, 1, 7);
add(0xab, false, "ORA (ab)", 3, 13);
perReg(0x0b, true, (r) => `ORA #(${r})`, 2, 11);
add(0xab, true, "ORA #(ab)", 4, 17);
add(0xbb, false, "ORI A,i", 2, 7);
perReg(0x4b, false, (r) => `ORI (${r}),i`, 2, 13);
add(0xeb, false, "ORI (ab),i", 4, 19);
perReg(0x4b, true, (r) => `ORI #(${r}),i`, 3, 17);
add(0xeb, true, "ORI #(ab),i", 5, 23);

perReg(0x0d, false, (r) => `EOR (${r})`, 1, 7);
add(0xad, false, "EOR (ab)", 3, 13);
perReg(0x0d, true, (r) => `EOR #(${r})`, 2, 11);
add(0xad, true, "EOR #(ab)", 4, 17);
add(0xbd, false, "EAI i", 2, 7);

add(0xdd, false, "INC A", 1, 5);
perReg(0x40, false, (r) => `INC ${r}L`, 1, 5);
perReg(0x40, true, (r) => `INC ${r}H`, 2, 9);
perReg(0x44, false, (r) => `INC ${r}`, 1, 5);
add(0xdf, false, "DEC A", 1, 5);
perReg(0x42, false, (r) => `DEC ${r}L`, 1, 5);
perReg(0x42, true, (r) => `DEC ${r}H`, 2, 9);
perReg(0x46, false, (r) => `DEC ${r}`, 1, 5);

// --- compare and bit test (p.56) ---
perReg(0x06, false, (r) => `CPA ${r}L`, 1, 6);
perReg(0x86, false, (r) => `CPA ${r}H`, 1, 6);
perReg(0x07, false, (r) => `CPA (${r})`, 1, 7);
add(0xa7, false, "CPA (ab)", 3, 13);
perReg(0x07, true, (r) => `CPA #(${r})`, 2, 11);
add(0xa7, true, "CPA #(ab)", 4, 17);
perReg(0x4e, false, (r) => `CPI ${r}L,i`, 2, 7);
perReg(0x4c, false, (r) => `CPI ${r}H,i`, 2, 7);
add(0xb7, false, "CPI A,i", 2, 7);
perReg(0x0f, false, (r) => `BIT (${r})`, 1, 7);
add(0xaf, false, "BIT (ab)", 3, 13);
perReg(0x0f, true, (r) => `BIT #(${r})`, 2, 11);
add(0xaf, true, "BIT #(ab)", 4, 17);
add(0xbf, false, "BII A,i", 2, 7);
perReg(0x4d, false, (r) => `BII (${r}),i`, 2, 10);
add(0xed, false, "BII (ab),i", 4, 16);
perReg(0x4d, true, (r) => `BII #(${r}),i`, 3, 14);
add(0xed, true, "BII #(ab),i", 5, 20);

// --- load and store (p.57) ---
perReg(0x04, false, (r) => `LDA ${r}L`, 1, 5);
perReg(0x84, false, (r) => `LDA ${r}H`, 1, 5);
perReg(0x05, false, (r) => `LDA (${r})`, 1, 6);
add(0xa5, false, "LDA (ab)", 3, 12);
perReg(0x05, true, (r) => `LDA #(${r})`, 2, 10);
add(0xa5, true, "LDA #(ab)", 4, 16);
perReg(0x47, false, (r) => `LDE ${r}`, 1, 6);
perReg(0x45, false, (r) => `LIN ${r}`, 1, 6);
perReg(0x4a, false, (r) => `LDI ${r}L,i`, 2, 6);
perReg(0x48, false, (r) => `LDI ${r}H,i`, 2, 6);
add(0xb5, false, "LDI A,i", 2, 6);
add(0xaa, false, "LDI S,i,j", 3, 12);
perReg(0x08, true, (r) => `LDX ${r}`, 2, 11);
add(0x48, true, "LDX S", 2, 11);
add(0x58, true, "LDX P", 2, 11);
perReg(0x0a, false, (r) => `STA ${r}L`, 1, 5);
perReg(0x08, false, (r) => `STA ${r}H`, 1, 5);
perReg(0x0e, false, (r) => `STA (${r})`, 1, 6);
add(0xae, false, "STA (ab)", 3, 12);
perReg(0x0e, true, (r) => `STA #(${r})`, 2, 10);
add(0xae, true, "STA #(ab)", 4, 16);
perReg(0x43, false, (r) => `SDE ${r}`, 1, 6);
perReg(0x41, false, (r) => `SIN ${r}`, 1, 6);
perReg(0x4a, true, (r) => `STX ${r}`, 2, 11);
add(0x4e, true, "STX S", 2, 11);
add(0x5e, true, "STX P", 2, 11);
add(0xc8, true, "PSH A", 2, 11);
perReg(0x88, true, (r) => `PSH ${r}`, 2, 14);
add(0x8a, true, "POP A", 2, 12);
perReg(0x0a, true, (r) => `POP ${r}`, 2, 15);
add(0xec, true, "ATT", 2, 9);
add(0xaa, true, "TTA", 2, 9);

// --- block transfer and search (p.57) ---
add(0xf5, false, "TIN", 1, 7);
add(0xf7, false, "CIN", 1, 7);

// --- rotate and shift (p.58) ---
add(0xdb, false, "ROL", 1, 8);
add(0xd1, false, "ROR", 1, 9);
add(0xd9, false, "SHL", 1, 6);
add(0xd5, false, "SHR", 1, 9);
add(0xd7, false, "DRL (X)", 1, 12);
add(0xd7, true, "DRL #(X)", 2, 16);
add(0xd3, false, "DRR (X)", 1, 12);
add(0xd3, true, "DRR #(X)", 2, 16);
add(0xf1, false, "AEX", 1, 6);

// --- CPU control (p.58) ---
add(0xce, true, "AM0", 2, 9);
add(0xde, true, "AM1", 2, 9);
add(0x8e, true, "CDV", 2, 8);
add(0xcc, true, "ATP", 2, 9);
add(0xc1, true, "SDP", 2, 8);
add(0xc0, true, "RDP", 2, 8);
add(0xe1, false, "SPU", 1, 4);
add(0xe3, false, "RPU", 1, 4);
add(0xa8, false, "SPV", 1, 4);
add(0xb8, false, "RPV", 1, 4);
add(0xba, true, "ITA", 2, 9);
add(0xbe, true, "RIE", 2, 8);
add(0x81, true, "SIE", 2, 8);
add(0xb1, true, "HLT", 2, 9);
add(0x4c, true, "OFF", 2, 8);
add(0x38, false, "NOP", 1, 5);
add(0xfb, false, "SEC", 1, 4);
add(0xf9, false, "REC", 1, 4);

// --- jumps (p.59): forward opcode, backward = forward | 0x10 ---
add(0xba, false, "JMP ij", 3, 12);
add(0x8e, false, "BCH +i", 2, 8);
add(0x9e, false, "BCH -i", 2, 9);
for (const [name, fwd] of [["BCS", 0x83], ["BCR", 0x81], ["BVS", 0x8f], ["BVR", 0x8d], ["BHS", 0x87], ["BHR", 0x85], ["BZS", 0x8b], ["BZR", 0x89]] as const) {
  add(fwd, false, `${name} +i`, 2, 8, 10);
  add(fwd | 0x10, false, `${name} -i`, 2, 8, 11);
}
add(0x88, false, "LOP UL,i", 2, 8, 11);

// --- calls and returns (p.59) ---
add(0xbe, false, "SJP ij", 3, 19);
for (let v = 0xc0; v <= 0xf6; v += 2) add(v, false, `VEJ ${v.toString(16).toUpperCase()}`, 1, 17);
for (const [name, code] of [["VCS", 0xc3], ["VCR", 0xc1], ["VHS", 0xc7], ["VHR", 0xc5], ["VZS", 0xcb], ["VZR", 0xc9], ["VVS", 0xcf]] as const) add(code, false, `${name} i`, 2, 8, 21);
add(0xcd, false, "VMJ i", 2, 20);
add(0x9a, false, "RTN", 1, 11);
add(0x8a, false, "RTI", 1, 14);

/** Every defined opcode. */
export const OPCODES: readonly OpInfo[] = ops;

/** Lookup: OP_MAIN[code] / OP_FD[code], undefined for an undefined opcode. */
export const OP_MAIN: readonly (OpInfo | undefined)[] = Array.from({ length: 256 }, (_, c) => ops.find((o) => !o.fd && o.code === c));
export const OP_FD: readonly (OpInfo | undefined)[] = Array.from({ length: 256 }, (_, c) => ops.find((o) => o.fd && o.code === c));
