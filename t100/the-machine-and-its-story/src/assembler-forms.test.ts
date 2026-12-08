// The proof of the build's assembler (ASM80 1.11.14, see ASSEMBLER.md), part two: every
// documented Z80 instruction form, assembled by it and compared with the bytes of an independent
// generator written here: the instruction set enumerated from the opcode's bit fields (the x/y/z
// layout of the Z80 CPU User Manual's tables).
import { describe, expect, it } from "vitest";
import { asmText } from "./build.ts";

const R = ["B", "C", "D", "E", "H", "L", "(HL)", "A"];
const RP = ["BC", "DE", "HL", "SP"];
const RP2 = ["BC", "DE", "HL", "AF"];
const CC = ["NZ", "Z", "NC", "C", "PO", "PE", "P", "M"];
const ALU = ["ADD A,", "ADC A,", "SUB ", "SBC A,", "AND ", "XOR ", "OR ", "CP "];
const ROT = ["RLC", "RRC", "RL", "RR", "SLA", "SRA", null, "SRL"];
const BLOCK: Record<number, string> = {
  0xa0: "LDI", 0xa1: "CPI", 0xa2: "INI", 0xa3: "OUTI", 0xa8: "LDD", 0xa9: "CPD", 0xaa: "IND", 0xab: "OUTD",
  0xb0: "LDIR", 0xb1: "CPIR", 0xb2: "INIR", 0xb3: "OTIR", 0xb8: "LDDR", 0xb9: "CPDR", 0xba: "INDR", 0xbb: "OTDR",
};

const ORG = 0x4000;
const N = 0x5a;
const NN = 0xbeef;
const D = -3;
const E = 0x21;

interface Form {
  bytes: number[];
  text: string;
}

/** The unprefixed instruction with opcode `op`: its text with n, nn or e, or null for a prefix. */
function base(op: number): { text: string; operand: "" | "n" | "nn" | "e" } | null {
  const x = op >> 6, y = (op >> 3) & 7, z = op & 7, p = y >> 1, q = y & 1;
  const t = (text: string, operand: "" | "n" | "nn" | "e" = "") => ({ text, operand });
  if (x === 0) {
    if (z === 0) return y === 0 ? t("NOP") : y === 1 ? t("EX AF,AF'") : y === 2 ? t("DJNZ e", "e") : y === 3 ? t("JR e", "e") : t(`JR ${CC[y - 4]},e`, "e");
    if (z === 1) return q === 0 ? t(`LD ${RP[p]},nn`, "nn") : t(`ADD HL,${RP[p]}`);
    if (z === 2) {
      if (q === 0) return p === 0 ? t("LD (BC),A") : p === 1 ? t("LD (DE),A") : p === 2 ? t("LD (nn),HL", "nn") : t("LD (nn),A", "nn");
      return p === 0 ? t("LD A,(BC)") : p === 1 ? t("LD A,(DE)") : p === 2 ? t("LD HL,(nn)", "nn") : t("LD A,(nn)", "nn");
    }
    if (z === 3) return t(`${q === 0 ? "INC" : "DEC"} ${RP[p]}`);
    if (z === 4) return t(`INC ${R[y]}`);
    if (z === 5) return t(`DEC ${R[y]}`);
    if (z === 6) return t(`LD ${R[y]},n`, "n");
    return t(["RLCA", "RRCA", "RLA", "RRA", "DAA", "CPL", "SCF", "CCF"][y]);
  }
  if (x === 1) return op === 0x76 ? t("HALT") : t(`LD ${R[y]},${R[z]}`);
  if (x === 2) return t(`${ALU[y]}${R[z]}`);
  if (z === 0) return t(`RET ${CC[y]}`);
  if (z === 1) return q === 0 ? t(`POP ${RP2[p]}`) : t(["RET", "EXX", "JP (HL)", "LD SP,HL"][p]);
  if (z === 2) return t(`JP ${CC[y]},nn`, "nn");
  if (z === 3) return y === 0 ? t("JP nn", "nn") : y === 1 ? null : y === 2 ? t("OUT (n),A", "n") : y === 3 ? t("IN A,(n)", "n") : t(["EX (SP),HL", "EX DE,HL", "DI", "EI"][y - 4]);
  if (z === 4) return t(`CALL ${CC[y]},nn`, "nn");
  if (z === 5) return q === 0 ? t(`PUSH ${RP2[p]}`) : p === 0 ? t("CALL nn", "nn") : null;
  if (z === 6) return t(`${ALU[y]}n`, "n");
  return t(`RST ${y * 8}`);
}

/** Fills the operand in: the text the assembler reads and the bytes that follow the opcode. */
function fill(text: string, operand: string, at: number, len: number): { text: string; tail: number[] } {
  if (operand === "n") return { text: text.replace(/\bn\b/, `${N}`), tail: [N] };
  if (operand === "nn") return { text: text.replace("nn", `0${NN.toString(16)}h`), tail: [NN & 0xff, NN >> 8] };
  if (operand === "e") return { text: text.replace(/\be$/, `${at + len + E}`), tail: [E] };
  return { text, tail: [] };
}

function allForms(): Form[] {
  const out: Form[] = [];
  let at = ORG;
  const add = (bytes: number[], text: string) => {
    out.push({ bytes, text });
    at += bytes.length;
  };
  // unprefixed
  for (let op = 0; op < 256; op++) {
    const b = base(op);
    if (!b) continue;
    const len = 1 + (b.operand === "nn" ? 2 : b.operand ? 1 : 0);
    const f = fill(b.text, b.operand, at, len);
    add([op, ...f.tail], f.text);
  }
  // CB: rotates, shifts and bits
  for (let op = 0; op < 256; op++) {
    const x = op >> 6, y = (op >> 3) & 7, z = op & 7;
    if (x === 0 && ROT[y] === null) continue;
    add([0xcb, op], x === 0 ? `${ROT[y]} ${R[z]}` : `${["", "BIT", "RES", "SET"][x]} ${y},${R[z]}`);
  }
  // ED
  for (let op = 0x40; op < 0x80; op++) {
    const y = (op >> 3) & 7, z = op & 7, p = y >> 1, q = y & 1;
    if (z === 0 && y !== 6) add([0xed, op], `IN ${R[y]},(C)`);
    if (z === 1 && y !== 6) add([0xed, op], `OUT (C),${R[y]}`);
    if (z === 2) add([0xed, op], `${q === 0 ? "SBC" : "ADC"} HL,${RP[p]}`);
    // ED 63 and ED 6B repeat LD (nn),HL and LD HL,(nn); the assembler writes the short forms
    if (z === 3 && p !== 2) add([0xed, op, NN & 0xff, NN >> 8], q === 0 ? `LD (0${NN.toString(16)}h),${RP[p]}` : `LD ${RP[p]},(0${NN.toString(16)}h)`);
    if (op === 0x44) add([0xed, op], "NEG");
    if (op === 0x45) add([0xed, op], "RETN");
    if (op === 0x4d) add([0xed, op], "RETI");
    if (op === 0x46) add([0xed, op], "IM 0");
    if (op === 0x56) add([0xed, op], "IM 1");
    if (op === 0x5e) add([0xed, op], "IM 2");
    if (z === 7 && y < 6) add([0xed, op], ["LD I,A", "LD R,A", "LD A,I", "LD A,R", "RRD", "RLD"][y]);
  }
  for (const [op, name] of Object.entries(BLOCK)) add([0xed, Number(op)], name);
  // DD and FD: every instruction that names HL or (HL), except EX DE,HL
  for (const [pfx, ir] of [[0xdd, "IX"], [0xfd, "IY"]] as const) {
    const disp = `(${ir}${D < 0 ? "" : "+"}${D})`;
    for (let op = 0; op < 256; op++) {
      const b = base(op);
      if (!b || !b.text.includes("HL") || b.text === "EX DE,HL") continue;
      const mem = b.text.includes("(HL)") && b.text !== "JP (HL)";
      const len = 2 + (mem ? 1 : 0) + (b.operand === "nn" ? 2 : b.operand ? 1 : 0);
      const f = fill(b.text, b.operand, at, len);
      add([pfx, op, ...(mem ? [D & 0xff] : []), ...f.tail], mem ? f.text.replace("(HL)", disp) : f.text.replaceAll("HL", ir));
    }
    for (let op = 0; op < 256; op++) {
      const x = op >> 6, y = (op >> 3) & 7, z = op & 7;
      if (z !== 6 || (x === 0 && ROT[y] === null)) continue;
      add([pfx, 0xcb, D & 0xff, op], x === 0 ? `${ROT[y]} ${disp}` : `${["", "BIT", "RES", "SET"][x]} ${y},${disp}`);
    }
  }
  return out;
}

describe("the instruction set as ASM80 assembles it", () => {
  const forms = allForms();

  it("has the documented number of forms", () => {
    // 252 unprefixed (256 less the four prefixes), 248 CB (256 less the eight undocumented SLL),
    // 40 + 16 ED, and per index register 39 forms that name HL or (HL) and 31 rotates and bits
    expect(forms.length).toBe(696);
  });

  it("assembles all of them, as one program, to the generator's bytes", () => {
    const src = ` ORG ${ORG}\n` + forms.map((f) => ` ${f.text}`).join("\n") + "\ntheend:\n";
    const got = asmText(src);
    // compare form by form, so that a difference names the instruction
    const wrong: string[] = [];
    let at = 0;
    for (const f of forms) {
      const part = [...got.bytes.subarray(at, at + f.bytes.length)];
      if (part.join() !== f.bytes.join()) wrong.push(`${f.text}: ${part.map((b) => b.toString(16))} instead of ${f.bytes.map((b) => b.toString(16))}`);
      at += f.bytes.length;
    }
    expect(wrong).toEqual([]);
    expect(got.bytes.length).toBe(forms.reduce((a, f) => a + f.bytes.length, 0));
  });
});
