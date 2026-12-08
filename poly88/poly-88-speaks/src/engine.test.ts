// The engine without the machine: the rules as Kennedy's tests and the report give them, the two
// matchers alike, the voices' bytes for the opening, and that both builds assemble.
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { build, OPENING } from "./build.ts";
import { numberWords } from "./engine.ts";
import { parseRules, translate, translateRegex } from "./nrl.ts";
import { expected, names, SENTENCES } from "./reference.ts";

const rules = parseRules(JSON.parse(readFileSync(new URL("../rules/eng_to_ipa.json", import.meta.url), "utf8")));
const flat = (x: string[]) => x.filter((t) => t !== " " && t !== "< >").join(" ");

describe("the NRL rules", () => {
  it("give the report's examples (Kennedy's test.pl)", () => {
    expect(flat(translate(rules, "RATIO"))).toBe("R EY SH OW");
    expect(flat(translate(rules, "SUICIDE"))).toBe("S UW IH S AY D");
    expect(flat(translate(rules, "AND WHY THE SEA IS BOILING HOT, AND WHETHER PIGS HAVE WINGS."))).toBe(
      "AE N D WH AY DH AX S IY IH Z B OY L IH NX HH AA T <,> AE N D WH EH DH ER P IH G Z HH AE V W IH NX Z <.>",
    );
  });
  it("the program's matcher (no backtracking) and the regular expressions agree", () => {
    const words = [...SENTENCES.join(" ").split(/[^A-Za-z]+/), "ABILITY", "ACCESSED", "STOPPED", "WOOING", "RHYTHM", "BRUISE", "THOUGHTFULLY", "CHEMISTRY", "SCHOOL"].filter(Boolean);
    for (const w of words) expect(translate(rules, w), w).toEqual(translateRegex(rules, w));
  });
});

describe("the voices", () => {
  it("numbers in words for the 2026 voice", () => {
    expect(numberWords(12)).toEqual(["TWELVE"]);
    expect(numberWords(1976)).toEqual(["ONE", "THOUSAND", "NINE", "HUNDRED", "SEVENTY", "SIX"]);
    expect(numberWords(65535)).toEqual(["SIXTY", "FIVE", "THOUSAND", "FIVE", "HUNDRED", "THIRTY", "FIVE"]);
    expect(numberWords(0)).toEqual(["ZERO"]);
  });
  it("the opening in both voices (the bytes the program must send)", () => {
    expect(names(expected(OPENING, "1976"))).toBe("H I PA0 PA1 PA0 M AH E1 PA0 N A AY M PA0 I Z PA0 P AH L E PA0 PA1 PA1 PA0 H AH O1 PA0 K AE N PA0 AH E1 PA0 H EH L P PA0 PA1 PA1 PA0");
    expect(names(expected(OPENING, "2026"))).toBe(
      // a PA0 between two words (iteration 2), none after a PA1
      "H'1 AH'2 E1'2 PA1 M'1 AH2'1 I3'1 PA0 N'1 A1'2 AY'2 M'1 PA0 I2'1 Z'1 PA0 P'1 AH1'2 L E PA1 PA1 H'1 AH1'2 O1'2 PA0 K'1 AE1'1 N'1 PA0 AH2'1 I3'1 PA0 H'3 EH'3 L'3 P'3 PA1 PA1",
    );
  });
  it("both builds assemble and fit below the stack", () => {
    for (const t of ["tape", "disk"] as const) {
      const b = build(t);
      expect(b.program.bytes.length).toBeGreaterThan(8000);
      expect(b.program.symbols.get("stack")!).toBeLessThan(t === "tape" ? 0xa000 : 0xf000);
    }
  });
});
