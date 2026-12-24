"""fontread: font.txt as {character: (width, [nine rows of bits, the leftmost point highest])}. Our own code, MIT licence."""
import os


def load(path=os.path.join(os.path.dirname(os.path.abspath(__file__)), "font.txt")):
    glyphs, names, rows = {}, None, []
    for line in open(path):
        line = line.rstrip("\n")
        if names is None or len(rows) == 9:
            if line.startswith("= "):
                names, rows = line[2:].split(" "), []
            continue
        rows.append(line.split(" "))
        if len(rows[-1]) != len(names):
            raise SystemExit("font.txt: %d shapes for %d names: %s" % (len(rows[-1]), len(names), line))
        if len(rows) == 9:
            for i, name in enumerate(names):
                art = [r[i] for r in rows]
                if len(set(map(len, art))) != 1 or name in glyphs or set("".join(art)) - set("#."):
                    raise SystemExit("font.txt: the shape of %r" % name)
                glyphs[name] = (len(art[0]), [int(a.replace("#", "1").replace(".", "0"), 2) for a in art])
    glyphs[" "] = glyphs.pop("~")
    return glyphs
