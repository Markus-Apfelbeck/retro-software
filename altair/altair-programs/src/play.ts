// play.inc for Altair Play (asm/play.a80): the carol "For unto us" from the Poly-88's Christmas Player
// (poly88/poly-88-sings-christmas-carols/src/carols.ts, the same score and arrangement, compiled to the same note events by its
// score.ts), and its title, credit and source in capitals for the Teletype.
// node_modules/.bin/vite-node altair/altair-programs/play-inc.ts   writes asm/play.inc
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { CAROLS } from "../../../poly88/poly-88-sings-christmas-carols/src/carols";
import { compile, parse } from "../../../poly88/poly-88-sings-christmas-carols/src/score";

export const CAROL = "for-unto-us";

const str = (s: string) => `"${s.replace(/"/g, "'")}"`;
const db = (bytes: number[]) => {
  const out: string[] = [];
  for (let i = 0; i < bytes.length; i += 16) out.push(`        DB ${bytes.slice(i, i + 16).join(",")}`);
  return out.join("\n");
};

/** The text of play.inc. */
export function playInc(): string {
  const c = CAROLS.find((x) => x.id === CAROL);
  if (!c) throw new Error(`no carol ${CAROL}`);
  const ev = compile(parse(c.score));
  return [
    `; written by src/play.ts from poly88/poly-88-sings-christmas-carols/src/carols.ts (${CAROL}); do not edit`,
    `ti0:    DB ${str(c.title.toUpperCase())}, 0`,
    `cr0:    DB ${str(c.credit.toUpperCase())}, 0`,
    `so0:    DB ${str(c.source.toUpperCase())}, 0`,
    "ev0:",
    db(ev),
    "",
  ].join("\n");
}

/** Writes asm/play.inc (the build's input; build.test.ts holds it equal to playInc()). */
export const PLAY_INC = fileURLToPath(new URL("../asm/play.inc", import.meta.url));
export const writePlayInc = () => writeFileSync(PLAY_INC, playInc());
