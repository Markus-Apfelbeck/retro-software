// What engine.ts makes of a line: the bytes the program must write to the SC-01's data port, and
// their names. The tests and the render tool share it.
import { engineTables, OPENING } from "./build.ts";
import { convert, normalize, voice1976, voice2026, type Mode } from "./engine.ts";
import { SC01 } from "./voice.ts";

export const SENTENCES = [
  OPENING,
  "I have 12 computers, and 1976 was a good year.",
  "The juice of lemons makes fine punch.",
  "Do you want to play a game?",
  "Merry Christmas from the museum!",
];

const { t, map, vtab } = engineTables();
/** The data-port bytes the engine makes of a line in a voice. */
export function expected(line: string, mode: Mode): number[] {
  const { phon } = convert(normalize(line, mode), mode, t);
  return (mode === "1976" ? voice1976(phon, map) : voice2026(phon, map, vtab)).flatMap((c) => (c.kind === "ph" ? [c.byte] : []));
}
export const names = (b: number[]) => b.map((x) => SC01[x & 63] + (x >> 6 ? `'${x >> 6}` : "")).join(" ");
