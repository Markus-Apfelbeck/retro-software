#!/usr/bin/env python3
"""textbas.py TEXT OUT.BAS: a text of up to 40 columns as a BASIC program in ASCII, shown page by page (RUN"NAME"); a page is what fits on 23 lines."""
import sys
EXTRA = {"ß": (252, "&38,&6C,&6C,&78,&6C,&66,&7C,&60"), "ä": (253, "&CC,0,&78,&0C,&7C,&CC,&76,0"), "ü": (254, "&66,0,&66,&66,&66,&66,&3E,0")}
text = open(sys.argv[1], encoding="utf-8").read().rstrip("\n").split("\n")
assert all(len(l) <= 40 for l in text), [l for l in text if len(l) > 40]
german = any(c in EXTRA for l in text for c in l); say = "Weiter mit einer Taste" if german else "Any key goes on"
pages, page = [], []
for block in "\n".join(text).split("\n\n"):                  # a paragraph is not parted
    b = block.split("\n")
    if page and len(page) + 1 + len(b) > 22: pages.append(page); page = []
    page += ([""] if page else []) + b
pages.append(page); out = ["MODE 1:SYMBOL AFTER 252"] + [f"SYMBOL {n},{m}" for n, m in EXTRA.values()]
for i, page in enumerate(pages):
    if i: out += ["CLS"]
    for l in page:
        parts, word = [], ""
        for c in l.replace('"', "\x01"):
            n = EXTRA[c][0] if c in EXTRA else 34 if c == "\x01" else None
            if n: parts += [f'"{word}"', f"CHR$({n})"]; word = ""
            else: word += c
        parts.append(f'"{word}"'); parts = [p for p in parts if p != '""'] or ['""']
        out.append("PRINT " + ";".join(parts) + (";" if len(l) == 40 else ""))
    if i < len(pages) - 1: out += [f'PRINT:PRINT "{say}":CALL &BB18']
open(sys.argv[2], "wb").write("".join(f"{10 * (k + 1)} {l}\r\n" for k, l in enumerate(out)).encode("ascii") + b"\x1a")
