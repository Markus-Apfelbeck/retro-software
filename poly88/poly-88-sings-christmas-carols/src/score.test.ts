import { describe, expect, it } from "vitest";
import { CAROLS } from "./carols.ts";
import { ARP, BAR, compile, END, GATE, LOWEST, parse, REST, TEMPO, TIE, tempoByte, timeline } from "./score.ts";

const notes = (text: string) => parse(text).flatMap((i) => (i.kind === "note" ? [i.note] : []));

describe("scores", () => {
  it("reads notes, lengths, dots, rests and bars", () => {
    expect(compile(parse("T120 C3q | D#4e. Rh B5s C6w"))).toEqual([TEMPO, 60, 0, 8, BAR, 15, 6, REST, 16, 35, 2, 36, 32, END]);
    expect(tempoByte(72)).toBe(100);
  });
  it("merges a tie to the same pitch into one note, and slurs a tie to another pitch", () => {
    expect(notes("T60 C4h.~ C4h.")).toEqual([{ step: 12, units: 48, slur: false, staccato: false }]);
    expect(compile(parse("T60 C4q~ D4q"))).toEqual([TEMPO, 120, 12 | TIE, 8, 14, 8, END]);
  });
  it("in legato slurs every note but before a breath, a rest and the end; staccato is never slurred", () => {
    expect(notes("T60 L+ C4q D4q , E4q F4q' G4q Rq A4q").map((n) => [n.slur, n.staccato])).toEqual([
      [true, false], [false, false], [true, false], [false, true], [false, false], [false, false], [false, false],
    ]);
  });
  it("refuses notes outside three octaves, ties into rests and unknown tokens", () => {
    expect(() => parse("T60 B2q")).toThrow(/three octaves/);
    expect(() => parse("T60 C#6q")).toThrow(/three octaves/);
    expect(() => parse("T60 C4q~ Rq")).toThrow(/tie into a rest/);
    expect(() => parse("T60 H4q")).toThrow(/unknown token/);
  });
  it("the timeline: a note's length less a tick sounds, slurred notes sound whole, staccato half, the carry kept", () => {
    // T72: 100/16 ticks a thirty-second; a quarter (8) = 50 ticks
    expect(timeline(parse("T72 C4q D4q~ E4q F4q' Rq G4e"))).toEqual([
      { tick: 0, byte: (LOWEST + 12) | GATE },
      { tick: 49, byte: LOWEST + 12 },
      { tick: 50, byte: (LOWEST + 14) | GATE },
      { tick: 100, byte: (LOWEST + 16) | GATE },
      { tick: 149, byte: LOWEST + 16 },
      { tick: 150, byte: (LOWEST + 17) | GATE },
      { tick: 175, byte: LOWEST + 17 },
      { tick: 200, byte: LOWEST + 17 },
      { tick: 250, byte: (LOWEST + 19) | GATE },
      { tick: 274, byte: LOWEST + 19 },
      { tick: 275, byte: 0 },
    ]);
    // T168: 43/16 ticks a thirty-second; quarters of 21.5 ticks alternate 21 and 22
    expect(timeline(parse("T168 C4q C4q C4q")).filter((w) => w.byte & GATE).map((w) => w.tick)).toEqual([0, 21, 43]);
    // a slower speed (scale 12 of 8) stretches every length by half
    expect(timeline(parse("T72 C4q"), 12).at(-1)!.tick).toBe(75);
  });
  it("/X sets the arpeggio partner as the card's step (C1 = 0) and /- clears it: FCH n in the events", () => {
    expect(parse("/D2 /G3 /C#1 /D#6 /-").map((i) => (i.kind === "arp" ? i.card : -1))).toEqual([14, 31, 1, 63, 0]);
    expect(compile(parse("T120 /G3 C4q /- D4q"))).toEqual([TEMPO, 60, ARP, 31, 12, 8, ARP, 0, 14, 8, END]);
    expect(ARP).toBe(0xfc);
    expect(() => parse("/C1")).toThrow(/card's steps/);
    expect(() => parse("/E6")).toThrow(/card's steps/);
  });
  it("a tie across a partner change stays two notes, the first slurred into the second (not struck again)", () => {
    expect(compile(parse("T60 /G3 C4q~ /A3 C4q"))).toEqual([TEMPO, 120, ARP, 31, 12 | TIE, 8, ARP, 33, 12, 8, END]);
    expect(compile(parse("T60 /G3 C4q~ /- C4q"))).toEqual([TEMPO, 120, ARP, 31, 12 | TIE, 8, ARP, 0, 12, 8, END]);
    // without a change the tie is one note
    expect(compile(parse("T60 /G3 C4q~ C4q"))).toEqual([TEMPO, 120, ARP, 31, 12, 16, END]);
  });
  it("the arpeggio's timeline: every tick of a sounding note, melody two ticks and partner one (2:1), the gate held", () => {
    // T72: a quarter = 50 ticks; the note sounds 49 ticks, then its release tick
    const w = timeline(parse("T72 /G3 C4q /- D4e"));
    const melody = (LOWEST + 12) | GATE;
    const partner = 31 | GATE;
    const first = w.filter((x) => x.tick < 50);
    expect(first[0]).toEqual({ tick: 0, byte: melody });
    expect(first.slice(0, 7).map((x) => x.byte)).toEqual([melody, melody, partner, melody, melody, partner, melody]);
    const sounding = first.filter((x) => x.tick < 49);
    expect(sounding.map((x) => x.tick)).toEqual([...Array(49).keys()]);
    expect(sounding.filter((x) => x.byte === partner).length).toBe(16);
    expect(sounding.filter((x) => x.byte === melody).length).toBe(33);
    expect(first.at(-1)).toEqual({ tick: 49, byte: LOWEST + 12 });
    // after /- the next note is one write again
    expect(w.filter((x) => x.tick >= 50)).toEqual([
      { tick: 50, byte: (LOWEST + 14) | GATE },
      { tick: 74, byte: LOWEST + 14 },
      { tick: 75, byte: 0 },
    ]);
    // a staccato note runs the arpeggio only while it sounds
    const st = timeline(parse("T72 /G3 C4q'"));
    expect(st.filter((x) => x.byte & GATE).map((x) => x.tick)).toEqual([...Array(25).keys()]);
  });
  it("every carol compiles, stays in the player's range and keeps its bars whole", () => {
    for (const c of CAROLS) {
      const items = parse(c.score);
      const ev = compile(items);
      expect(ev.at(-1)).toBe(END);
      // the bars between two bar lines hold the time signature's thirty-seconds (the first may be an upbeat, the last may be short)
      const lens: number[] = [0];
      for (const i of items) if (i.kind === "bar") lens.push(0);
      else if (i.kind === "note") lens[lens.length - 1] += i.note.units;
      // a note tied over a bar line counts in its first bar: give the next bar its share back
      for (let k = 1; k < lens.length; k++) if (lens[k] === 0 && k > 0) {
        lens[k] = lens[k - 1] / 2;
        lens[k - 1] /= 2;
      }
      const inner = lens.slice(1, -1);
      expect(new Set(inner).size, `${c.id}: ${lens.join(" ")}`).toBe(1);
      expect(lens[0], `${c.id}: ${lens.join(" ")}`).toBeLessThanOrEqual(inner[0]);
      expect(lens.at(-1)!, `${c.id}: ${lens.join(" ")}`).toBeLessThanOrEqual(inner[0]);
    }
  });
});
