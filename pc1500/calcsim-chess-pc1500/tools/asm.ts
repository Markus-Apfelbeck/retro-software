// Copied from the museum's PC-1500 package (calcsim pc1500/src/cpu/asm.ts); only the import path differs.
// A small two-pass LH5801 assembler, driven by the opcode table (opcodes.ts), for tests and our
// own test firmware. Syntax, one statement per line, `;` starts a comment:
//   label:                      a label (also `label: LDI A,41h`)
//   name = expr                 a constant
//   .org expr | .db e,e,"text" | .dw e,e
//   LDI A,41h  STA (7600h)  LDA #(F00Eh)  ANI (X),0Fh  BZR loop  LOP UL,loop  VEJ C4  JMP start
// Numbers: 41h, 0x41, $41, 65; expressions: + - with labels, <expr (low byte), >expr (high byte).
import { OPCODES, type OpInfo } from "./opcodes.ts";

export interface Assembled {
  /** Bytes from `origin` up to the highest address written. */
  bytes: Uint8Array;
  origin: number;
  labels: Map<string, number>;
}

type Operand = { kind: "lit"; text: string } | { kind: "imm"; expr: string } | { kind: "mem"; expr: string; me1: boolean };

const REGWORDS = new Set(["A", "X", "Y", "U", "S", "P", "XL", "XH", "YL", "YH", "UL", "UH"]);

function splitOperands(s: string): string[] {
  const out: string[] = [];
  let depth = 0;
  let cur = "";
  let quote = false;
  for (const ch of s) {
    if (ch === '"') quote = !quote;
    if (!quote && ch === "(") depth++;
    if (!quote && ch === ")") depth--;
    if (!quote && depth === 0 && ch === ",") {
      out.push(cur.trim());
      cur = "";
    } else cur += ch;
  }
  if (cur.trim()) out.push(cur.trim());
  return out;
}

function parseOperand(t: string): Operand {
  const m = /^(#?)\((.*)\)$/.exec(t);
  if (m) {
    const inner = m[2].trim().toUpperCase();
    if (["X", "Y", "U"].includes(inner)) return { kind: "lit", text: `${m[1]}(${inner})` };
    return { kind: "mem", expr: m[2].trim(), me1: m[1] === "#" };
  }
  if (REGWORDS.has(t.toUpperCase())) return { kind: "lit", text: t.toUpperCase() };
  return { kind: "imm", expr: t };
}

/** How a table entry's operands are written, and what bytes they produce. */
interface Form {
  info: OpInfo;
  name: string;
  /** Per operand: a literal to match, or a value slot. */
  slots: ({ lit: string } | { mem: boolean } | { imm: "byte" | "word" | "branch+" | "branch-" | "lop" })[];
}

function formOf(info: OpInfo): Form {
  const [name, rest = ""] = info.mnemonic.split(/ (.*)/s);
  if (info.mnemonic === "LDI S,i,j") return { info, name, slots: [{ lit: "S" }, { imm: "word" }] };
  if (name === "VEJ") return { info, name, slots: [{ lit: rest }] };
  const slots: Form["slots"] = splitOperands(rest).map((op) => {
    if (op === "(ab)") return { mem: false };
    if (op === "#(ab)") return { mem: true };
    if (op === "ij") return { imm: "word" };
    if (op === "i") return { imm: name === "LOP" ? "lop" : "byte" };
    if (op === "+i") return { imm: "branch+" };
    if (op === "-i") return { imm: "branch-" };
    return { lit: op };
  });
  return { info, name, slots };
}

const FORMS = new Map<string, Form[]>();
for (const o of OPCODES) {
  const f = formOf(o);
  FORMS.set(f.name, [...(FORMS.get(f.name) ?? []), f]);
}

export class AsmError extends Error {}

export function assemble(src: string, origin = 0): Assembled {
  const labels = new Map<string, number>();
  const lines = src.split("\n").map((l, n) => ({ n: n + 1, text: l.replace(/;.*$/, "").trim() }));

  const evaluate = (expr: string, pass: number, line: number): number => {
    const e = expr.trim();
    if (e.startsWith("<")) return evaluate(e.slice(1), pass, line) & 0xff;
    if (e.startsWith(">")) return (evaluate(e.slice(1), pass, line) >> 8) & 0xff;
    const terms = e.split(/(?=[+-])/);
    let v = 0;
    for (const raw of terms) {
      let t = raw.trim();
      let sign = 1;
      if (t.startsWith("+")) t = t.slice(1).trim();
      else if (t.startsWith("-")) {
        sign = -1;
        t = t.slice(1).trim();
      }
      let n: number;
      if (/^[0-9][0-9a-f]*h$/i.test(t)) n = parseInt(t.slice(0, -1), 16);
      else if (/^0x[0-9a-f]+$/i.test(t)) n = parseInt(t.slice(2), 16);
      else if (/^\$[0-9a-f]+$/i.test(t)) n = parseInt(t.slice(1), 16);
      else if (/^[0-9]+$/.test(t)) n = parseInt(t, 10);
      else if (/^'.'$/.test(t)) n = t.charCodeAt(1);
      else if (labels.has(t.toLowerCase())) n = labels.get(t.toLowerCase())!;
      else if (pass === 1) n = 0;
      else throw new AsmError(`line ${line}: unknown symbol "${t}"`);
      v += sign * n;
    }
    return v;
  };

  let out = new Uint8Array(0);
  let top = origin;
  for (const pass of [1, 2]) {
    let pc = origin;
    const mem = new Map<number, number>();
    const emit = (b: number) => {
      mem.set(pc, b & 0xff);
      pc = (pc + 1) & 0xffff;
    };
    for (const { n, text: full } of lines) {
      let text = full;
      const lab = /^([A-Za-z_.][\w.]*):\s*(.*)$/.exec(text);
      if (lab) {
        if (pass === 1) {
          if (labels.has(lab[1].toLowerCase())) throw new AsmError(`line ${n}: label "${lab[1]}" twice`);
          labels.set(lab[1].toLowerCase(), pc);
        }
        text = lab[2];
      }
      if (!text) continue;
      const eq = /^([A-Za-z_][\w]*)\s*=\s*(.+)$/.exec(text);
      if (eq) {
        labels.set(eq[1].toLowerCase(), evaluate(eq[2], pass, n));
        continue;
      }
      const [word, rest = ""] = text.split(/\s+(.*)/s);
      const op = word.toUpperCase();
      if (op === ".ORG") {
        pc = evaluate(rest, pass, n);
        continue;
      }
      if (op === ".DB") {
        for (const item of splitOperands(rest)) {
          if (/^".*"$/.test(item)) for (const ch of item.slice(1, -1)) emit(ch.charCodeAt(0));
          else emit(evaluate(item, pass, n));
        }
        continue;
      }
      if (op === ".DW") {
        for (const item of splitOperands(rest)) {
          const v = evaluate(item, pass, n);
          emit(v >> 8);
          emit(v);
        }
        continue;
      }
      const forms = FORMS.get(op);
      if (!forms) throw new AsmError(`line ${n}: unknown instruction "${word}"`);
      const given = op === "VEJ" ? [{ kind: "lit", text: rest.trim().toUpperCase().replace(/H$/, "") } as Operand] : splitOperands(rest).map(parseOperand);
      const at = pc;
      let chosen: Form | null = null;
      for (const f of forms) {
        if (f.slots.length !== given.length) continue;
        const ok = f.slots.every((s, i) => {
          const g = given[i];
          if ("lit" in s) return g.kind === "lit" && g.text === s.lit.toUpperCase();
          if ("mem" in s) return g.kind === "mem" && g.me1 === s.mem;
          return g.kind === "imm";
        });
        if (!ok) continue;
        // a branch: choose the form for the direction
        const br = f.slots.find((s) => "imm" in s && (s.imm === "branch+" || s.imm === "branch-"));
        if (br && "imm" in br) {
          const target = evaluate((given[f.slots.indexOf(br)] as { expr: string }).expr, pass, n);
          const d = target - (at + 2);
          if ((d >= 0) !== (br.imm === "branch+")) continue;
          if (pass === 2 && Math.abs(d) > 255) throw new AsmError(`line ${n}: branch out of range (${d})`);
        }
        if (f.info.fd) emit(0xfd);
        emit(f.info.code);
        f.slots.forEach((s, i) => {
          const g = given[i];
          if ("lit" in s) return;
          const expr = (g as { expr: string }).expr;
          const v = evaluate(expr, pass, n);
          if ("mem" in s) {
            emit(v >> 8);
            emit(v);
            return;
          }
          switch (s.imm) {
            case "word":
              emit(v >> 8);
              emit(v);
              break;
            case "byte":
              emit(v);
              break;
            case "branch+":
              emit(v - (at + 2));
              break;
            case "branch-":
              emit(at + 2 - v);
              break;
            case "lop":
              if (pass === 2 && (at + 2 - v < 0 || at + 2 - v > 255)) throw new AsmError(`line ${n}: LOP target out of range`);
              emit(at + 2 - v);
              break;
          }
        });
        chosen = f;
        break;
      }
      if (!chosen) throw new AsmError(`line ${n}: no form of ${op} takes "${rest}"`);
      if (((pc - at) & 0xffff) !== chosen.info.bytes) throw new AsmError(`line ${n}: ${chosen.info.mnemonic} came out ${pc - at} bytes`);
    }
    if (pass === 2) {
      const addrs = [...mem.keys()];
      top = addrs.length ? Math.max(...addrs) + 1 : origin;
      out = new Uint8Array(Math.max(0, top - origin));
      for (const [a, b] of mem) if (a >= origin) out[a - origin] = b;
    }
  }
  return { bytes: out, origin, labels };
}
