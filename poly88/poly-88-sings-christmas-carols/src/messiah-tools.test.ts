// The Messiah arrangement's Python tools under vitest: tools/messiah_arrange_test.py (#2076, a plain whole-bar
// rest R1 is one bar). Skipped where python3 is missing.
import { execFileSync, spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";

const hasPython = spawnSync("python3", ["--version"]).status === 0;

describe.skipIf(!hasPython)("the Messiah arrangement tools", () => {
  it("read whole-bar rests R1 and R1*n as bars (#2076)", () => {
    const test = fileURLToPath(new URL("../tools/messiah_arrange_test.py", import.meta.url));
    const out = execFileSync("python3", ["-I", test], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
    expect(out).toBe("");
  });
});
