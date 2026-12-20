#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
# SPDX-License-Identifier: GPL-3.0-only
"""Write Tactara/Retail/SpellIDs.lua: the spell ID behind each English spell
and talent name on retail, for the retail download (it replaces WoW
Forever's SpellIDs.lua there).

    python3 tests/make_retail_spell_ids.py

Everything comes from /tac probe spells dumps made in the game, one file
per class and specialization in tests/retail_spells/ (CLASS-Spec.txt): the
spellbook and every talent in the specialization's trees, plus the spells
/tac probe combat listed mid-fight (tests/retail_spells/combat/), which
shows the IDs of replacements like Vampiric Strike. Nothing is typed in by
hand. A name with more than one ID (a spell and the talent that
grants it, a spell that's different in another specialization) keeps the
one from the specialization's own spellbook as its ID and lists the rest
in ns.SPELL_IDS_MORE, so Tactara can check each when it asks whether you
know it.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DUMPS = os.path.join(ROOT, "tests", "retail_spells")
OUT = os.path.join(ROOT, "Tactara", "Retail", "SpellIDs.lua")

NAME_ID = re.compile(r"^(.+?) \((\d+)\)")
REPLACES = re.compile(r" replaces (.+?) \((\d+)\)")


def entries(text):
    """(class, [(name, id, score)]): score 3 own spellbook, 2 talent, 1 other spec."""
    m = re.search(r", (\w+) level \S+, specialization", text)
    if not m:
        raise SystemExit("no class in the dump's header line")
    cls, out, in_talents, section = m.group(1), [], False, ""
    for line in text.splitlines()[2:]:
        line = line.strip()
        if not line:
            continue
        if line.startswith("===="):
            in_talents = True
            continue
        if line.startswith("=="):
            section = line
            continue
        if line.startswith("loadout ") or re.match(r"^\d+ spells listed", line):
            continue
        body = re.sub(r" - (taken|not taken|took ).*$", "", line)
        body = body[len("choice: "):] if body.startswith("choice: ") else body
        other = " - " in body and "other spec" in body.split(" - ", 1)[1]
        body = body.split(" - ", 1)[0]
        score = 2 if in_talents else (1 if other else 3)
        for part in body.split(" OR "):
            nm = NAME_ID.match(part)
            if nm:
                out.append((nm.group(1), int(nm.group(2)), score))
            for rp in REPLACES.finditer(part):
                out.append((rp.group(1), int(rp.group(2)), 1))
    return cls, out


COMBAT = os.path.join(DUMPS, "combat")
COMBAT_LINE = re.compile(r"^(.+?) \((\d+)\): ")


def combat_entries(text):
    """/tac probe combat dumps: the spells listed under '== Spells', with the
    IDs the game used mid-fight (a proc's replacement, like Vampiric Strike)."""
    m = re.search(r"retail, (\w+) level", text)
    if not m or "== Spells" not in text:
        return None, []
    out, on = [], False
    for line in text.splitlines():
        if line.startswith("== Spells"):
            on = True
        elif line.startswith("=="):
            on = False
        elif on:
            cm = COMBAT_LINE.match(line)
            if cm:
                out.append((cm.group(1), int(cm.group(2)), 1))
    return m.group(1), out


def build():
    classes = {}
    files = sorted(f for f in os.listdir(DUMPS) if f.endswith(".txt"))
    if not files:
        raise SystemExit("no dumps in tests/retail_spells")
    found_all = []
    for fn in files:
        with open(os.path.join(DUMPS, fn), encoding="utf-8") as f:
            found_all.append(entries(f.read()))
    if os.path.isdir(COMBAT):
        for fn in sorted(os.listdir(COMBAT)):
            if fn.endswith(".txt"):
                with open(os.path.join(COMBAT, fn), encoding="utf-8") as f:
                    cls, found = combat_entries(f.read())
                if cls:
                    found_all.append((cls, found))
    for cls, found in found_all:
        names = classes.setdefault(cls, {})
        for name, sid, score in found:
            ids = names.setdefault(name, {})
            ids[sid] = max(ids.get(sid, 0), score)
    return classes, files


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    classes, files = build()
    lines = [
        "-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.",
        "-- SPDX-License-Identifier: GPL-3.0-only",
        "",
        "-- Tactara (retail): the spell ID behind each English spell and talent name,",
        "-- from /tac probe spells dumps made in the game (tests/retail_spells:",
        "-- " + ", ".join(f[:-4] for f in files) + ").",
        "-- Made by tests/make_retail_spell_ids.py; don't edit by hand. In the retail",
        "-- download this file takes the place of WoW Forever's SpellIDs.lua.",
        "",
        "local ADDON, ns = ...",
        "",
        "ns.SPELL_IDS = {",
    ]
    more = []
    for cls in sorted(classes):
        lines.append("  %s = {" % cls)
        for name in sorted(classes[cls]):
            ids = classes[cls][name]
            order = sorted(ids, key=lambda i: (-ids[i], i))
            lines.append("    [%s] = %d," % (lua_str(name), order[0]))
            if len(order) > 1:
                more.append((cls, name, order[1:]))
        lines.append("  },")
    lines.append("}")
    lines.append("")
    lines.append("-- Names with more than one ID: the others, also checked for \"do you know it\".")
    lines.append("ns.SPELL_IDS_MORE = {")
    for cls in sorted(classes):
        rows = [m for m in more if m[0] == cls]
        if not rows:
            continue
        lines.append("  %s = {" % cls)
        for _, name, ids in rows:
            lines.append("    [%s] = { %s }," % (lua_str(name), ", ".join(str(i) for i in ids)))
        lines.append("  },")
    lines.append("}")
    lines.append("")
    lines.append("-- Retail talents are in ns.SPELL_IDS too (the trees come from the game).")
    lines.append("ns.TALENT_IDS = {}")
    text = "\n".join(lines) + "\n"
    if "--check" in sys.argv:
        with open(OUT, encoding="utf-8") as f:
            if f.read() != text:
                print("FAIL Tactara/Retail/SpellIDs.lua is out of date: run python3 tests/make_retail_spell_ids.py")
                return 1
        print("ok   Tactara/Retail/SpellIDs.lua matches the dumps")
        return 0
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(text)
    n = sum(len(v) for v in classes.values())
    print("wrote %s: %d names for %s" % (os.path.relpath(OUT, ROOT), n, ", ".join(sorted(classes))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
