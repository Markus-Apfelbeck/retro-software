// The LH5801 core of the museum's PC-1500 (the project's own, 2026, MIT), copied as the differential test's machine;
// only the import path and the constructor's parameter property differ (Node's type stripping).
// The Sharp LH5801, written from chapter 2 of Sharp's PC-1500 Technical Reference Manual.
// One `step()` runs one instruction (or one interrupt entry, or a stretch of HLT) and returns
// the machine cycles it took; the on-chip 9-bit timer advances with them.
//
// Memory is reached through the bus in two spaces, ME0 (the default) and ME1 (the `#(...)` forms
// after the FD prefix). Instruction fetch is always ME0.
import { OP_FD, OP_MAIN } from "../../calcsim-chess-pc1500/tools/opcodes.ts";

export interface Lh5801Bus {
  /** ME0 read / write. */
  read(addr: number): number;
  write(addr: number, value: number): void;
  /** ME1 read / write (the I/O port controller lives here on the PC-1500). */
  read1(addr: number): number;
  write1(addr: number, value: number): void;
  /** IN0-IN7, read by ITA (the keyboard rows on the PC-1500). */
  input(): number;
  /** ATP: A is put on the data bus with the PΦ strobe. */
  output?(value: number): void;
}

/** Flag bits of T: 0 0 0 H V Z IE C. */
export const FLAG_C = 0x01;
export const FLAG_IE = 0x02;
export const FLAG_Z = 0x04;
export const FLAG_V = 0x08;
export const FLAG_H = 0x10;

/** Vectors (high byte at the address, low byte after it). */
export const VEC_MI = 0xfff8;
export const VEC_TIMER = 0xfffa;
export const VEC_NMI = 0xfffc;
export const VEC_RESET = 0xfffe;

/** Machine cycles per timer step: ΦF is the crystal / 128, the machine cycle the crystal / 2. */
export const TIMER_DIVIDER = 64;
/** Interrupt entry time (not given by the manual; a project decision). */
export const IRQ_CYCLES = 21;

/** The timer's next value: shift right, bit0 xor bit4 into bit 8. */
export function timerNext(tm: number): number {
  return (tm >> 1) | (((tm ^ (tm >> 4)) & 1) << 8);
}

/** Decimal adjust after DCA/DCS, by (C, H) of the binary step (Technical Reference Manual, p.26). */
const DA = [0x9a, 0xa0, 0xfa, 0x00];

export interface Lh5801State {
  a: number;
  x: number;
  y: number;
  u: number;
  s: number;
  p: number;
  t: number;
  tm: number;
  pu: boolean;
  pv: boolean;
  disp: boolean;
  bf: boolean;
}

export class Lh5801 {
  a = 0;
  /** X, Y, U as 16-bit values, indexed by the R field (0 X, 1 Y, 2 U). */
  readonly r = new Uint16Array(3);
  s = 0;
  p = 0;
  t = 0;
  /** The 9-bit timer. */
  tm = 0;
  pu = false;
  pv = false;
  /** LCD on/off (SDP / RDP). */
  disp = false;
  /** The back-up flip-flop: false after OFF (the machine is off), true after BFI. */
  bf = true;
  /** HLT: stopped until an interrupt request. */
  halted = false;
  /** Request flip-flops: IR0 NMI, IR1 timer, IR2 MI. */
  ir0 = false;
  ir1 = false;
  ir2 = false;
  private nmiLevel = false;
  private miLevel = false;
  private timerAcc = 0;
  /** Machine cycles since construction. */
  cycles = 0;
  /** Undefined opcodes met. */
  undefinedOps = 0;
  /** Called when OFF resets the BF flip-flop. */
  onOff: (() => void) | null = null;

  private readonly bus: Lh5801Bus;
  constructor(bus: Lh5801Bus) {
    this.bus = bus;
  }

  get x(): number {
    return this.r[0];
  }
  set x(v: number) {
    this.r[0] = v;
  }
  get y(): number {
    return this.r[1];
  }
  set y(v: number) {
    this.r[1] = v;
  }
  get u(): number {
    return this.r[2];
  }
  set u(v: number) {
    this.r[2] = v;
  }

  state(): Lh5801State {
    return { a: this.a, x: this.x, y: this.y, u: this.u, s: this.s, p: this.p, t: this.t, tm: this.tm, pu: this.pu, pv: this.pv, disp: this.disp, bf: this.bf };
  }

  /** RESET: IE, IR0-IR2, PU, PV cleared, P from FFFE/FFFF (Technical Reference Manual, p.21). Registers keep. */
  reset(): void {
    this.t &= ~FLAG_IE;
    this.ir0 = this.ir1 = this.ir2 = false;
    this.pu = this.pv = false;
    this.halted = false;
    this.bf = true;
    this.p = (this.bus.read(VEC_RESET) << 8) | this.bus.read(VEC_RESET + 1);
  }

  /** The NMI pin: a rising edge sets IR0. */
  setNmi(level: boolean): void {
    if (level && !this.nmiLevel) this.ir0 = true;
    this.nmiLevel = level;
  }

  /** The MI pin: a rising edge sets IR2. */
  setMi(level: boolean): void {
    if (level && !this.miLevel) this.ir2 = true;
    this.miLevel = level;
  }

  /** CDV: the divider (and so the timer's prescaler) restarts. */
  clearDivider(): void {
    this.timerAcc = 0;
  }

  // ---- memory helpers ----
  private fetch(): number {
    const v = this.bus.read(this.p);
    this.p = (this.p + 1) & 0xffff;
    return v;
  }
  private fetch16(): number {
    const hi = this.fetch();
    return (hi << 8) | this.fetch();
  }
  private rd(addr: number, me1: boolean): number {
    return me1 ? this.bus.read1(addr) : this.bus.read(addr);
  }
  private wr(addr: number, v: number, me1: boolean): void {
    if (me1) this.bus.write1(addr, v & 0xff);
    else this.bus.write(addr, v & 0xff);
  }
  private push(v: number): void {
    this.bus.write(this.s, v & 0xff);
    this.s = (this.s - 1) & 0xffff;
  }
  private pop(): number {
    this.s = (this.s + 1) & 0xffff;
    return this.bus.read(this.s);
  }

  // ---- flags ----
  private setZ(v: number): void {
    this.t = (v & 0xff) === 0 ? this.t | FLAG_Z : this.t & ~FLAG_Z;
  }
  /** a + b + c with C, H, Z, V (V = carry into bit 7 xor carry out of it). */
  private add8(a: number, b: number, c: number): number {
    const sum = a + b + c;
    const r = sum & 0xff;
    const h = (a & 0x0f) + (b & 0x0f) + c > 0x0f;
    const c6 = ((a & 0x7f) + (b & 0x7f) + c) >> 7;
    const c7 = sum >> 8;
    this.t = (this.t & FLAG_IE) | (c7 ? FLAG_C : 0) | (h ? FLAG_H : 0) | (r === 0 ? FLAG_Z : 0) | (c6 !== c7 ? FLAG_V : 0);
    return r;
  }
  private get c(): number {
    return this.t & FLAG_C;
  }
  /** A − op − ¬C as A + ¬op + C. */
  private sub8(a: number, b: number, c: number): number {
    return this.add8(a, ~b & 0xff, c);
  }
  private dca(op: number): void {
    const r = this.add8((this.a + 0x66) & 0xff, op, this.c);
    this.decimalAdjust(r);
  }
  private dcs(op: number): void {
    const r = this.sub8(this.a, op, this.c);
    this.decimalAdjust(r);
  }
  /** Adds DA by (C, H) of the binary step; C, H, V stay, Z follows the result
   *  (a project decision where the manual is silent). */
  private decimalAdjust(r: number): void {
    const idx = (this.t & FLAG_C ? 2 : 0) | (this.t & FLAG_H ? 1 : 0);
    this.a = (r + DA[idx]) & 0xff;
    this.setZ(this.a);
  }

  private rl(i: number): number {
    return this.r[i] & 0xff;
  }
  private rh(i: number): number {
    return this.r[i] >> 8;
  }
  private setRl(i: number, v: number): void {
    this.r[i] = (this.r[i] & 0xff00) | (v & 0xff);
  }
  private setRh(i: number, v: number): void {
    this.r[i] = (this.r[i] & 0x00ff) | ((v & 0xff) << 8);
  }

  /** Relative branch: P ± i after the operand; returns the cycles. */
  private branch(cond: boolean, back: boolean): number {
    const i = this.fetch();
    if (!cond) return 8;
    this.p = (back ? this.p - i : this.p + i) & 0xffff;
    return back ? 11 : 10;
  }

  /** A vector call through FF00+v: push P, P from the vector; resets Z
   *  (a project decision where the manual is silent). */
  private vectorCall(v: number): void {
    this.push(this.p & 0xff);
    this.push(this.p >> 8);
    const at = 0xff00 | v;
    this.p = (this.bus.read(at) << 8) | this.bus.read((at + 1) & 0xffff);
    this.t &= ~FLAG_Z;
  }

  private cond(code: number): boolean {
    // bits 3-1 of the opcode name the condition (Technical Reference Manual, p.59)
    switch ((code >> 1) & 7) {
      case 0:
        return !(this.t & FLAG_C);
      case 1:
        return !!(this.t & FLAG_C);
      case 2:
        return !(this.t & FLAG_H);
      case 3:
        return !!(this.t & FLAG_H);
      case 4:
        return !(this.t & FLAG_Z);
      case 5:
        return !!(this.t & FLAG_Z);
      case 6:
        return !(this.t & FLAG_V);
      default:
        return !!(this.t & FLAG_V);
    }
  }

  /** Advances the timer by `n` machine cycles. */
  private tick(n: number): void {
    this.cycles += n;
    this.timerAcc += n;
    while (this.timerAcc >= TIMER_DIVIDER) {
      this.timerAcc -= TIMER_DIVIDER;
      if (this.tm) {
        this.tm = timerNext(this.tm);
        if (this.tm === 0x1ff) this.ir1 = true;
      }
    }
  }

  /** Takes a pending interrupt, if any may be taken now; returns the cycles or 0. */
  private interrupt(): number {
    let vec: number;
    if (this.ir0) {
      this.ir0 = false;
      vec = VEC_NMI;
    } else if (this.t & FLAG_IE && this.ir1) {
      this.ir1 = false;
      vec = VEC_TIMER;
    } else if (this.t & FLAG_IE && this.ir2) {
      this.ir2 = false;
      vec = VEC_MI;
    } else return 0;
    this.halted = false;
    this.push(this.t);
    this.push(this.p & 0xff);
    this.push(this.p >> 8);
    this.t &= ~FLAG_IE;
    this.p = (this.bus.read(vec) << 8) | this.bus.read(vec + 1);
    return IRQ_CYCLES;
  }

  /** Runs one instruction (or interrupt entry, or a slice of HLT / power-off); returns cycles. */
  step(): number {
    if (!this.bf) {
      // powered off: nothing runs until BREAK/ON (the machine calls reset())
      this.cycles += TIMER_DIVIDER;
      return TIMER_DIVIDER;
    }
    let n = this.interrupt();
    if (!n) {
      if (this.halted) {
        if (this.ir0 || this.ir1 || this.ir2) this.halted = false; // a project decision where the manual is silent
        n = 4;
      } else n = this.execute();
    }
    this.tick(n);
    return n;
  }

  /** Runs at least `cycles` machine cycles; returns the cycles run. */
  run(cycles: number): number {
    let ran = 0;
    while (ran < cycles) ran += this.step();
    return ran;
  }

  private undefinedOp(): number {
    this.undefinedOps++;
    return 5;
  }

  private execute(): number {
    const op = this.fetch();
    if (op === 0xfd) return this.executeFd();
    const info = OP_MAIN[op];
    if (!info) return this.undefinedOp();
    const cyc = info.cycles;
    if (op < 0x80) {
      const i = (op >> 4) & 3;
      if (i === 3) return cyc; // 0x38 NOP, the only defined opcode there
      const reg = this.r[i];
      if (op < 0x40) {
        switch (op & 0x0f) {
          case 0x0:
            this.a = this.sub8(this.a, this.rl(i), this.c);
            break;
          case 0x1:
            this.a = this.sub8(this.a, this.bus.read(reg), this.c);
            break;
          case 0x2:
            this.a = this.add8(this.a, this.rl(i), this.c);
            break;
          case 0x3:
            this.a = this.add8(this.a, this.bus.read(reg), this.c);
            break;
          case 0x4:
            this.a = this.rl(i);
            this.setZ(this.a);
            break;
          case 0x5:
            this.a = this.bus.read(reg);
            this.setZ(this.a);
            break;
          case 0x6:
            this.sub8(this.a, this.rl(i), 1);
            break;
          case 0x7:
            this.sub8(this.a, this.bus.read(reg), 1);
            break;
          case 0x8:
            this.setRh(i, this.a);
            break;
          case 0x9:
            this.a &= this.bus.read(reg);
            this.setZ(this.a);
            break;
          case 0xa:
            this.setRl(i, this.a);
            break;
          case 0xb:
            this.a |= this.bus.read(reg);
            this.setZ(this.a);
            break;
          case 0xc:
            this.dcs(this.bus.read(reg));
            break;
          case 0xd:
            this.a ^= this.bus.read(reg);
            this.setZ(this.a);
            break;
          case 0xe:
            this.bus.write(reg, this.a);
            break;
          default:
            this.setZ(this.a & this.bus.read(reg));
            break;
        }
        return cyc;
      }
      switch (op & 0x0f) {
        case 0x0:
          this.setRl(i, this.add8(this.rl(i), 1, 0));
          break;
        case 0x1:
          this.bus.write(reg, this.a);
          this.r[i] = reg + 1;
          break;
        case 0x2:
          this.setRl(i, this.sub8(this.rl(i), 1, 1));
          break;
        case 0x3:
          this.bus.write(reg, this.a);
          this.r[i] = reg - 1;
          break;
        case 0x4:
          this.r[i] = reg + 1;
          break;
        case 0x5:
          this.a = this.bus.read(reg);
          this.setZ(this.a);
          this.r[i] = reg + 1;
          break;
        case 0x6:
          this.r[i] = reg - 1;
          break;
        case 0x7:
          this.a = this.bus.read(reg);
          this.setZ(this.a);
          this.r[i] = reg - 1;
          break;
        case 0x8:
          this.setRh(i, this.fetch());
          break;
        case 0x9: {
          const v = this.bus.read(reg) & this.fetch();
          this.bus.write(reg, v);
          this.setZ(v);
          break;
        }
        case 0xa:
          this.setRl(i, this.fetch());
          break;
        case 0xb: {
          const v = this.bus.read(reg) | this.fetch();
          this.bus.write(reg, v);
          this.setZ(v);
          break;
        }
        case 0xc:
          this.sub8(this.rh(i), this.fetch(), 1);
          break;
        case 0xd:
          this.setZ(this.bus.read(reg) & this.fetch());
          break;
        case 0xe:
          this.sub8(this.rl(i), this.fetch(), 1);
          break;
        default: {
          const v = this.add8(this.bus.read(reg), this.fetch(), 0);
          this.bus.write(reg, v);
          break;
        }
      }
      return cyc;
    }
    // 0x80-0xAF: the register-high forms and DCA share the R field
    if (op < 0xb0) {
      const i = (op >> 4) & 3;
      switch (op & 0x0f) {
        case 0x0:
          this.a = this.sub8(this.a, this.rh(i), this.c);
          return cyc;
        case 0x2:
          this.a = this.add8(this.a, this.rh(i), this.c);
          return cyc;
        case 0x4:
          this.a = this.rh(i);
          this.setZ(this.a);
          return cyc;
        case 0x6:
          this.sub8(this.a, this.rh(i), 1);
          return cyc;
        case 0xc:
          this.dca(this.bus.read(this.r[i]));
          return cyc;
      }
    }
    switch (op) {
      // relative branches
      case 0x81: case 0x91: case 0x83: case 0x93: case 0x85: case 0x95: case 0x87: case 0x97:
      case 0x89: case 0x99: case 0x8b: case 0x9b: case 0x8d: case 0x9d: case 0x8f: case 0x9f:
        return this.branch(this.cond(op), (op & 0x10) !== 0);
      case 0x8e: {
        const i = this.fetch();
        this.p = (this.p + i) & 0xffff;
        return 8;
      }
      case 0x9e: {
        const i = this.fetch();
        this.p = (this.p - i) & 0xffff;
        return 9;
      }
      case 0x88: {
        // LOP: UL − 1; jump back unless it borrowed (UL was 0)
        const i = this.fetch();
        const ul = this.rl(2);
        this.setRl(2, ul - 1);
        if (ul === 0) return 8;
        this.p = (this.p - i) & 0xffff;
        return 11;
      }
      case 0x8a: // RTI
        this.p = this.pop() << 8;
        this.p |= this.pop();
        this.t = this.pop() & 0x1f;
        return cyc;
      case 0x9a: // RTN
        this.p = this.pop() << 8;
        this.p |= this.pop();
        return cyc;
      case 0xa1:
        this.a = this.sub8(this.a, this.bus.read(this.fetch16()), this.c);
        return cyc;
      case 0xa3:
        this.a = this.add8(this.a, this.bus.read(this.fetch16()), this.c);
        return cyc;
      case 0xa5:
        this.a = this.bus.read(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xa7:
        this.sub8(this.a, this.bus.read(this.fetch16()), 1);
        return cyc;
      case 0xa8:
        this.pv = true;
        return cyc;
      case 0xa9:
        this.a &= this.bus.read(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xaa:
        this.s = this.fetch16();
        return cyc;
      case 0xab:
        this.a |= this.bus.read(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xad:
        this.a ^= this.bus.read(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xae:
        this.bus.write(this.fetch16(), this.a);
        return cyc;
      case 0xaf:
        this.setZ(this.a & this.bus.read(this.fetch16()));
        return cyc;
      case 0xb1:
        this.a = this.sub8(this.a, this.fetch(), this.c);
        return cyc;
      case 0xb3:
        this.a = this.add8(this.a, this.fetch(), this.c);
        return cyc;
      case 0xb5:
        this.a = this.fetch();
        this.setZ(this.a);
        return cyc;
      case 0xb7:
        this.sub8(this.a, this.fetch(), 1);
        return cyc;
      case 0xb8:
        this.pv = false;
        return cyc;
      case 0xb9:
        this.a &= this.fetch();
        this.setZ(this.a);
        return cyc;
      case 0xba:
        this.p = this.fetch16();
        return cyc;
      case 0xbb:
        this.a |= this.fetch();
        this.setZ(this.a);
        return cyc;
      case 0xbd:
        this.a ^= this.fetch();
        this.setZ(this.a);
        return cyc;
      case 0xbe: {
        const to = this.fetch16();
        this.push(this.p & 0xff);
        this.push(this.p >> 8);
        this.p = to;
        return cyc;
      }
      case 0xbf:
        this.setZ(this.a & this.fetch());
        return cyc;
      // conditional vector calls and VMJ
      case 0xc1: case 0xc3: case 0xc5: case 0xc7: case 0xc9: case 0xcb: case 0xcf: {
        const v = this.fetch();
        if (!this.cond(op)) return 8;
        this.vectorCall(v);
        return 21;
      }
      case 0xcd:
        this.vectorCall(this.fetch());
        return cyc;
      case 0xd1: {
        // ROR through C (V and H: a project decision where the manual is silent)
        const old = this.a;
        this.a = (old >> 1) | (this.c << 7);
        this.rightShiftFlags(old);
        return cyc;
      }
      case 0xd3: // DRR (X)
        this.drr(false);
        return cyc;
      case 0xd5: {
        const old = this.a;
        this.a = old >> 1;
        this.rightShiftFlags(old);
        return cyc;
      }
      case 0xd7:
        this.drl(false);
        return cyc;
      case 0xd9:
        this.a = this.add8(this.a, this.a, 0);
        return cyc;
      case 0xdb:
        this.a = this.add8(this.a, this.a, this.c);
        return cyc;
      case 0xdd:
        this.a = this.add8(this.a, 1, 0);
        return cyc;
      case 0xdf:
        this.a = this.sub8(this.a, 1, 1);
        return cyc;
      case 0xe1:
        this.pu = true;
        return cyc;
      case 0xe3:
        this.pu = false;
        return cyc;
      case 0xe9: {
        const at = this.fetch16();
        const v = this.bus.read(at) & this.fetch();
        this.bus.write(at, v);
        this.setZ(v);
        return cyc;
      }
      case 0xeb: {
        const at = this.fetch16();
        const v = this.bus.read(at) | this.fetch();
        this.bus.write(at, v);
        this.setZ(v);
        return cyc;
      }
      case 0xed: {
        const at = this.fetch16();
        this.setZ(this.bus.read(at) & this.fetch());
        return cyc;
      }
      case 0xef: {
        const at = this.fetch16();
        this.bus.write(at, this.add8(this.bus.read(at), this.fetch(), 0));
        return cyc;
      }
      case 0xf1:
        this.a = ((this.a << 4) | (this.a >> 4)) & 0xff;
        return cyc;
      case 0xf5:
        this.bus.write(this.r[1], this.bus.read(this.r[0]));
        this.r[0]++;
        this.r[1]++;
        return cyc;
      case 0xf7:
        this.sub8(this.a, this.bus.read(this.r[0]), 1);
        this.r[0]++;
        return cyc;
      case 0xf9:
        this.t &= ~FLAG_C;
        return cyc;
      case 0xfb:
        this.t |= FLAG_C;
        return cyc;
    }
    // VEJ: every even opcode C0-F6 not handled above
    if (op >= 0xc0 && op <= 0xf6 && !(op & 1)) {
      this.vectorCall(op);
      return cyc;
    }
    return this.undefinedOp();
  }

  /** ROR/SHR flags: C = old bit 0, Z, H = old bit 4, V = sign changed
   *  (V and H: a project decision where the manual is silent). */
  private rightShiftFlags(old: number): void {
    const ie = this.t & FLAG_IE;
    this.t = ie | (old & 1 ? FLAG_C : 0) | (this.a === 0 ? FLAG_Z : 0) | (old & 0x10 ? FLAG_H : 0) | ((old ^ this.a) & 0x80 ? FLAG_V : 0);
  }

  /** DRL: A ← old (X); (X) ← (X)<<4 | A>>4 (Technical Reference Manual, p.40 example). */
  private drl(me1: boolean): void {
    const at = this.r[0];
    const m = this.rd(at, me1);
    this.wr(at, ((m << 4) | (this.a >> 4)) & 0xff, me1);
    this.a = m;
  }

  /** DRR: A ← old (X); (X) ← A<<4 | (X)>>4 (Technical Reference Manual, p.41 example). */
  private drr(me1: boolean): void {
    const at = this.r[0];
    const m = this.rd(at, me1);
    this.wr(at, ((this.a << 4) | (m >> 4)) & 0xff, me1);
    this.a = m;
  }

  private executeFd(): number {
    const op = this.fetch();
    const info = OP_FD[op];
    if (!info) return this.undefinedOp();
    const cyc = info.cycles;
    const i = (op >> 4) & 3;
    if (op < 0x80 && i < 3) {
      const reg = this.r[i];
      if (op < 0x40) {
        switch (op & 0x0f) {
          case 0x1:
            this.a = this.sub8(this.a, this.bus.read1(reg), this.c);
            return cyc;
          case 0x3:
            this.a = this.add8(this.a, this.bus.read1(reg), this.c);
            return cyc;
          case 0x5:
            this.a = this.bus.read1(reg);
            this.setZ(this.a);
            return cyc;
          case 0x7:
            this.sub8(this.a, this.bus.read1(reg), 1);
            return cyc;
          case 0x8:
            this.r[0] = reg;
            return cyc;
          case 0x9:
            this.a &= this.bus.read1(reg);
            this.setZ(this.a);
            return cyc;
          case 0xa: {
            const hi = this.pop();
            this.r[i] = (hi << 8) | this.pop();
            return cyc;
          }
          case 0xb:
            this.a |= this.bus.read1(reg);
            this.setZ(this.a);
            return cyc;
          case 0xc:
            this.dcs(this.bus.read1(reg));
            return cyc;
          case 0xd:
            this.a ^= this.bus.read1(reg);
            this.setZ(this.a);
            return cyc;
          case 0xe:
            this.bus.write1(reg, this.a);
            return cyc;
          case 0xf:
            this.setZ(this.a & this.bus.read1(reg));
            return cyc;
        }
      } else {
        switch (op) {
          case 0x48:
            this.r[0] = this.s;
            return cyc;
          case 0x58:
            this.r[0] = this.p;
            return cyc;
          case 0x4e:
            this.s = this.r[0];
            return cyc;
          case 0x5e:
            this.p = this.r[0];
            return cyc;
          case 0x4c:
            this.bf = false;
            this.onOff?.();
            return cyc;
        }
        switch (op & 0x0f) {
          case 0x0:
            this.setRh(i, this.add8(this.rh(i), 1, 0));
            return cyc;
          case 0x2:
            this.setRh(i, this.sub8(this.rh(i), 1, 1));
            return cyc;
          case 0x9: {
            const v = this.bus.read1(reg) & this.fetch();
            this.bus.write1(reg, v);
            this.setZ(v);
            return cyc;
          }
          case 0xa:
            this.r[i] = this.r[0];
            return cyc;
          case 0xb: {
            const v = this.bus.read1(reg) | this.fetch();
            this.bus.write1(reg, v);
            this.setZ(v);
            return cyc;
          }
          case 0xd:
            this.setZ(this.bus.read1(reg) & this.fetch());
            return cyc;
          case 0xf:
            this.bus.write1(reg, this.add8(this.bus.read1(reg), this.fetch(), 0));
            return cyc;
        }
      }
    }
    switch (op) {
      case 0x81:
        this.t |= FLAG_IE;
        return cyc;
      case 0x88: case 0x98: case 0xa8: {
        const v = this.r[i];
        this.push(v & 0xff);
        this.push(v >> 8);
        return cyc;
      }
      case 0x8a:
        this.a = this.pop();
        this.setZ(this.a);
        return cyc;
      case 0x8c: case 0x9c: case 0xac:
        this.dca(this.bus.read1(this.r[i]));
        return cyc;
      case 0x8e:
        this.clearDivider();
        return cyc;
      case 0xa1:
        this.a = this.sub8(this.a, this.bus.read1(this.fetch16()), this.c);
        return cyc;
      case 0xa3:
        this.a = this.add8(this.a, this.bus.read1(this.fetch16()), this.c);
        return cyc;
      case 0xa5:
        this.a = this.bus.read1(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xa7:
        this.sub8(this.a, this.bus.read1(this.fetch16()), 1);
        return cyc;
      case 0xa9:
        this.a &= this.bus.read1(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xaa:
        this.a = this.t;
        this.setZ(this.a);
        return cyc;
      case 0xab:
        this.a |= this.bus.read1(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xad:
        this.a ^= this.bus.read1(this.fetch16());
        this.setZ(this.a);
        return cyc;
      case 0xae:
        this.bus.write1(this.fetch16(), this.a);
        return cyc;
      case 0xaf:
        this.setZ(this.a & this.bus.read1(this.fetch16()));
        return cyc;
      case 0xb1:
        this.halted = true;
        return cyc;
      case 0xba:
        this.a = this.bus.input() & 0xff;
        this.setZ(this.a);
        return cyc;
      case 0xbe:
        this.t &= ~FLAG_IE;
        return cyc;
      case 0xc0:
        this.disp = false;
        return cyc;
      case 0xc1:
        this.disp = true;
        return cyc;
      case 0xc8:
        this.push(this.a);
        return cyc;
      case 0xca: case 0xda: case 0xea: {
        // ADR: R + A → R, the flags unchanged (a project decision, measured on the system ROM: its
        // listing routine at D2AC does ADR Y with A = 0 between finding a line, carry set, and
        // its caller's test of that carry; LLIST lists nothing unless ADR leaves the carry)
        const k = (op >> 4) - 0x0c;
        const sum = this.rl(k) + this.a;
        this.setRl(k, sum & 0xff);
        if (sum > 0xff) this.setRh(k, this.rh(k) + 1);
        return cyc;
      }
      case 0xcc:
        this.bus.output?.(this.a);
        return cyc;
      case 0xce:
        this.tm = this.a;
        return cyc;
      case 0xde:
        this.tm = this.a | 0x100;
        return cyc;
      case 0xd3:
        this.drr(true);
        return cyc;
      case 0xd7:
        this.drl(true);
        return cyc;
      case 0xe9: {
        const at = this.fetch16();
        const v = this.bus.read1(at) & this.fetch();
        this.bus.write1(at, v);
        this.setZ(v);
        return cyc;
      }
      case 0xeb: {
        const at = this.fetch16();
        const v = this.bus.read1(at) | this.fetch();
        this.bus.write1(at, v);
        this.setZ(v);
        return cyc;
      }
      case 0xec:
        this.t = this.a & 0x1f;
        return cyc;
      case 0xed: {
        const at = this.fetch16();
        this.setZ(this.bus.read1(at) & this.fetch());
        return cyc;
      }
      case 0xef: {
        const at = this.fetch16();
        this.bus.write1(at, this.add8(this.bus.read1(at), this.fetch(), 0));
        return cyc;
      }
    }
    return this.undefinedOp();
  }
}
