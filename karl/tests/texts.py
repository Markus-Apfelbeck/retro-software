#!/usr/bin/env python3
"""texts.py -- checks the window's texts (window/texts.def) and the menus made of them (window/menu.c), without a window.

Four texts a row, none empty; the same placeholders in the same order in all four, for words() passes them on unseen; German and French
within the code page that Windows NT 4.0 draws its menus with; and in every menu a key of its own behind "&" for each entry that can have
one, or Alt and the letter would reach only the first.
Our own work, MIT licence.
"""
import re
import sys
from pathlib import Path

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

menus, path, last = {}, [], None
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
if len(texts) < 60 or len(menus) != 10:
    sys.exit(f"texts: only {len(texts)} texts and {len(menus)} menus found")
print(f"texts: {len(texts)} in {len(LANGUAGES)} languages, {len(menus)} menus,", f"{len(wrong)} wrong" if wrong else "ok")
sys.exit(bool(wrong))
