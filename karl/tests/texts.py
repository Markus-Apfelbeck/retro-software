#!/usr/bin/env python3
"""texts.py -- checks the window's texts (window/texts.def) and the menus made of them (window/menu.c), without a window.

Four texts a row, none empty; the same placeholders in the same order in all four, for words() passes them on unseen; German and French
within the code page that Windows NT 4.0 draws its menus with; and in every menu a key of its own behind "&" for each entry that can have
one, or Alt and the letter would reach only the first. The bar at the top is one of these menus, and a menu inside a menu is another: Level
and Language may both have L in English, because Language stands inside View. The English word "Language" stands beside the others'
own, for whoever has landed in the wrong one. A Japanese text for the line below the board has to fit it at the window's least width.
Our own work, MIT licence.
"""
import re
import sys
import unicodedata
from pathlib import Path

# main.c: LEAST_WIDTH less the window's frame (4 dots a side on NT 4.0), GAP on both sides and the line's own edge
LINE = 420 - 2 * 4 - 2 * 4 - 2
LANGUAGES = ("English", "German", "French", "Japanese")
wrong = []


def literal(s):
    """A C expression of strings and names as one string; the names of version.h stand for themselves."""
    return "".join(m[1] if m[1] is not None else "<" + m[2] + ">" for m in re.finditer(r'"((?:[^"\\]|\\.)*)"|([A-Z]+)', s))


def rows(source):
    source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
    for m in re.finditer(r"^T\((\w+),(.*?)\)$", source, flags=re.S | re.M):
        parts = re.findall(r'(?:"(?:[^"\\]|\\.)*"|[^",])+', m[2])
        yield m[1], [literal(p) for p in parts]


here = Path(__file__).resolve().parent.parent / "window"
texts = {}
for name, four in rows((here / "texts.def").read_text(encoding="utf-8")):
    if len(four) != 4 or not all(four):
        wrong.append(f"{name}: {len(four)} texts")
        continue
    texts[name] = four
    forms = [re.findall(r"%[0-9]*[a-z]", t) for t in four]
    if any(f != forms[0] for f in forms):
        wrong.append(f"{name}: placeholders differ: {forms}")
    for t in four[:3]:
        try:
            t.encode("cp1252")
        except UnicodeEncodeError:
            wrong.append(f"{name}: not in code page 1252: {t}")

for language, text in zip(LANGUAGES, texts["M_LANGUAGE"]):
    if "Language" not in text.replace("&", ""):
        wrong.append(f"M_LANGUAGE, {language}: without the English word: {text}")

# The font of a Japanese Windows NT 4.0 for windows is 12 dots high; its widest letters are 12 dots wide, and 6 is enough for the others.
main = (here / "main.c").read_text()
shown = "".join(a + b for a, b in re.findall(r"say\(status, (.*)\);|wide_(?:copy|append)\(t, (.*)\);", main))
status = {n for n in texts if n.replace("BLACK", "WHITE") in re.findall(r"\bT_(\w+)", shown)}
for name in sorted(status):
    width = sum(12 if unicodedata.east_asian_width(c) in "WF" else 6 for c in texts[name][3].replace("<PLAYER>", "Karl"))
    if width > LINE:
        wrong.append(f"{name}, Japanese: {width} dots, but the line has {LINE}")

menus, path = {}, []
menu = (here / "menu.c").read_text()
for depth, text, command in re.findall(r"\{ (\d), (?:T_)?(\w+), ([^}]*) \}", menu.split("static const Entry main_menu")[1]):
    if text == "LINE":
        continue
    number = {"CM_SKILL + SKILLS": "8"}.get(command) or command.split()[-1]
    del path[int(depth):]
    group = "promotion" if command.startswith("CM_PROMOTE") else "/".join(path) or "bar"
    menus.setdefault(group, []).append([t.replace("%d", number) for t in texts[text]])
    path.append(text)
for group, entries in menus.items():
    for i, language in enumerate(LANGUAGES):
        keys = [m[1].lower() if (m := re.search(r"&(.)", e[i])) else None for e in entries]
        if None in keys or len(set(keys)) != len(keys):
            wrong.append(f"menu {group}, {language}: keys {keys}")

for w in wrong:
    print("texts:", w)
if len(texts) < 60 or len(menus) != 11 or len(status) != 16:
    sys.exit(f"texts: only {len(texts)} texts, {len(menus)} menus and {len(status)} texts for the line below the board found")
print(f"texts: {len(texts)} in {len(LANGUAGES)} languages, {len(menus)} menus,", f"{len(wrong)} wrong" if wrong else "ok")
sys.exit(bool(wrong))
