#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
# SPDX-License-Identifier: GPL-3.0-only
"""Build Tactara's two downloads from the one source folder.

    python3 .github/scripts/package.py [--src Tactara] [--out build]

makes

    build/forever/Tactara   Tactara Forever (WoW Forever): everything in
                            Tactara/ except Retail/
    build/retail/Tactara    Tactara (the main game, "_retail_"): the shared
                            code, with Retail/'s data in place of WoW
                            Forever's and a Tactara.toc made from Tactara.toc
                            and Retail/Retail.toc

and checks both: every file each Tactara.toc lists is there, each game's
Interface numbers belong to that game, and neither carries the other's
rotations or talent builds. It exits 1 if anything is wrong. The release
workflow zips each folder (both unpack to a folder named Tactara, so saved
settings carry the same name in both games).

How the retail Tactara.toc is made:
  * the shared files keep their place and order from Tactara.toc, so a new
    file added there reaches both games;
  * "## Field:" lines in Retail.toc replace that field (or are added);
  * SpellIDs.lua (the spell ID behind each name) is Retail/SpellIDs.lua,
    made from the game by tests/make_retail_spell_ids.py;
  * WoW Forever's data files (Rotations\\, TalentBuilds\\) are left out and
    the ones Retail.toc lists go where they were. Paths in Retail.toc are
    from the Retail folder: Rotations\\Warrior.lua there is
    Tactara/Retail/Rotations/Warrior.lua in the repo and
    Rotations\\Warrior.lua in the download.
"""
import argparse
import os
import re
import shutil
import sys

DATA_DIRS = ("Rotations", "TalentBuilds")   # each game has its own copy
PER_GAME_FILES = ("SpellIDs.lua",)           # each game has its own; retail's is in Retail/
RETAIL_DIR = "Retail"                        # retail's data, inside the source folder
RETAIL_TOC = "Retail.toc"
SKIP_NAMES = {".DS_Store", "Thumbs.db"}

FIELD = re.compile(r"^##\s*([A-Za-z][\w-]*)\s*:\s*(.*?)\s*$")


class PackageError(Exception):
    pass


def read_lines(path):
    with open(path, encoding="utf-8", newline="") as f:
        text = f.read()
    newline = "\r\n" if "\r\n" in text else "\n"
    return text.splitlines(), newline


def is_file_line(line):
    s = line.strip()
    return s != "" and not s.startswith("#")


def norm(path):
    return path.strip().replace("/", "\\")


def top_dir(path):
    p = norm(path)
    return p.split("\\", 1)[0] if "\\" in p else None


def fields(lines):
    out = {}
    for line in lines:
        m = FIELD.match(line)
        if m:
            out[m.group(1)] = m.group(2)
    return out


def file_lines(lines):
    return [norm(l) for l in lines if is_file_line(l)]


def interfaces(lines):
    raw = fields(lines).get("Interface", "")
    nums = [p.strip() for p in raw.split(",") if p.strip()]
    if not nums or not all(n.isdigit() for n in nums):
        raise PackageError("Interface line is missing or not numbers: %r" % raw)
    return [int(n) for n in nums]


def make_retail_toc(main_lines, retail_lines):
    """The retail Tactara.toc: Tactara.toc with Retail.toc's fields and data."""
    overrides = []
    for line in retail_lines:
        m = FIELD.match(line)
        if m:
            overrides.append((m.group(1), m.group(2)))
    names = [n for n, _ in overrides]
    if "Interface" not in names:
        raise PackageError("Retail.toc needs its own ## Interface: line")
    if "Version" in names:
        raise PackageError("Retail.toc mustn't set ## Version: both games share Tactara.toc's")
    override = dict(overrides)

    by_dir = {}
    for f in file_lines(retail_lines):
        d = top_dir(f)
        if d not in DATA_DIRS:
            raise PackageError(
                "Retail.toc lists %s: only rotations and talent builds (%s) go there; "
                "code goes in Tactara.toc so both games get it" % (f, ", ".join(d + "\\" for d in DATA_DIRS)))
        by_dir.setdefault(d, []).append(f)

    out, used, placed, last_field = [], set(), set(), 0
    for line in main_lines:
        m = FIELD.match(line)
        if m:
            name = m.group(1)
            if name in override:
                line = "## %s: %s" % (name, override[name])
                used.add(name)
            out.append(line)
            last_field = len(out)
        elif is_file_line(line) and top_dir(line) in DATA_DIRS:
            d = top_dir(line)
            if d not in placed:
                out.extend(by_dir.get(d, []))
                placed.add(d)
        else:
            out.append(line)
    extra = ["## %s: %s" % (n, v) for n, v in overrides if n not in used]
    out[last_field:last_field] = extra
    missing = [d for d in by_dir if d not in placed]
    if missing:
        raise PackageError("Tactara.toc has no %s files, so there's no place for retail's" % ", ".join(missing))
    return out


def copy_tree(src, dst, skip_top):
    """Copy src to dst, leaving out the top-level entries in skip_top."""
    os.makedirs(dst, exist_ok=True)
    for name in sorted(os.listdir(src)):
        if name in SKIP_NAMES or name in skip_top:
            continue
        s, d = os.path.join(src, name), os.path.join(dst, name)
        if os.path.isdir(s):
            shutil.copytree(s, d, ignore=shutil.ignore_patterns(*SKIP_NAMES))
        else:
            shutil.copy2(s, d)


def add_license(repo, dst):
    lic, notice = os.path.join(repo, "LICENSE"), os.path.join(repo, "NOTICE.md")
    if os.path.isfile(lic):
        shutil.copy2(lic, os.path.join(dst, "LICENSE.txt"))
    if os.path.isfile(notice):
        shutil.copy2(notice, os.path.join(dst, "NOTICE.md"))


def check_folder(folder, game, problems):
    toc_path = os.path.join(folder, "Tactara.toc")
    lines, _ = read_lines(toc_path)
    label = "%s download" % game
    try:
        nums = interfaces(lines)
    except PackageError as e:
        problems.append("%s: %s" % (label, e))
        nums = []
    for n in nums:
        if game == "forever" and not 16000 <= n <= 16999:
            problems.append("%s: Interface %d isn't a WoW Forever number (16xxx)" % (label, n))
        if game == "retail" and n < 100000:
            problems.append("%s: Interface %d isn't a retail number" % (label, n))
    listed = file_lines(lines)
    for f in listed:
        if not os.path.isfile(os.path.join(folder, *f.split("\\"))):
            problems.append("%s: Tactara.toc lists %s, which isn't in the folder" % (label, f))
    if len(set(listed)) != len(listed):
        problems.append("%s: Tactara.toc lists a file twice" % label)
    if os.path.exists(os.path.join(folder, RETAIL_DIR)):
        problems.append("%s: has a %s folder" % (label, RETAIL_DIR))
    # every rotation and talent build in the folder is loaded, and is this game's
    for d in DATA_DIRS:
        dpath = os.path.join(folder, d)
        if not os.path.isdir(dpath):
            continue
        for name in sorted(os.listdir(dpath)):
            rel = d + "\\" + name
            if rel not in listed:
                problems.append("%s: %s is in the folder but not in Tactara.toc" % (label, rel))
            if name.endswith(".lua"):
                with open(os.path.join(dpath, name), encoding="utf-8") as f:
                    src = f.read()
                # no "game:" line means WoW Forever
                for g in re.findall(r"(?mi)^\s*game\s*:\s*(\w+)", src):
                    if g.lower() not in ("any", game):
                        problems.append("%s: %s has a 'game: %s' entry" % (label, rel, g.lower()))
                if game == "retail" and not re.search(r"(?mi)^\s*game\s*:\s*(retail|any)\b", src):
                    problems.append("%s: %s has no 'game: retail' line, so retail would skip it" % (label, rel))


def build(src, out):
    repo = os.path.dirname(os.path.abspath(src))
    main_lines, newline = read_lines(os.path.join(src, "Tactara.toc"))
    retail_src = os.path.join(src, RETAIL_DIR)
    retail_lines, _ = read_lines(os.path.join(retail_src, RETAIL_TOC))

    if out and os.path.isdir(out):
        for game in ("forever", "retail"):
            shutil.rmtree(os.path.join(out, game), ignore_errors=True)
    forever = os.path.join(out, "forever", "Tactara")
    retail = os.path.join(out, "retail", "Tactara")

    # Tactara Forever: the source folder as it is, without Retail/
    copy_tree(src, forever, {RETAIL_DIR})
    add_license(repo, forever)

    # Tactara (retail): shared code, retail's data, the made Tactara.toc
    copy_tree(src, retail, {RETAIL_DIR, "Tactara.toc"} | set(DATA_DIRS))
    for d in DATA_DIRS:
        if os.path.isdir(os.path.join(retail_src, d)):
            shutil.copytree(os.path.join(retail_src, d), os.path.join(retail, d),
                            ignore=shutil.ignore_patterns(*SKIP_NAMES))
    for name in PER_GAME_FILES:
        mine = os.path.join(retail_src, name)
        if not os.path.isfile(mine):
            raise PackageError("%s/%s is missing: retail needs its own (WoW Forever's has the wrong IDs)" % (RETAIL_DIR, name))
        shutil.copy2(mine, os.path.join(retail, name))
    for name in sorted(os.listdir(retail_src)):
        if name not in DATA_DIRS and name not in PER_GAME_FILES and name != RETAIL_TOC and name not in SKIP_NAMES:
            raise PackageError("%s/%s: only %s, %s and the data folders (%s) go in %s/"
                               % (RETAIL_DIR, name, RETAIL_TOC, ", ".join(PER_GAME_FILES), ", ".join(DATA_DIRS), RETAIL_DIR))
    with open(os.path.join(retail, "Tactara.toc"), "w", encoding="utf-8", newline="") as f:
        f.write(newline.join(make_retail_toc(main_lines, retail_lines)) + newline)
    add_license(repo, retail)

    problems = []
    check_folder(forever, "forever", problems)
    check_folder(retail, "retail", problems)
    shared_f = [f for f in file_lines(read_lines(os.path.join(forever, "Tactara.toc"))[0]) if top_dir(f) not in DATA_DIRS]
    shared_r = [f for f in file_lines(read_lines(os.path.join(retail, "Tactara.toc"))[0]) if top_dir(f) not in DATA_DIRS]
    if shared_f != shared_r:
        problems.append("the two downloads don't load the same code in the same order")
    return forever, retail, problems


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--src", default="Tactara")
    ap.add_argument("--out", default="build")
    a = ap.parse_args()
    try:
        forever, retail, problems = build(a.src, a.out)
    except PackageError as e:
        print("PACKAGE FAILED: %s" % e)
        return 1
    for p in problems:
        print("FAIL " + p)
    if problems:
        return 1
    for path in (forever, retail):
        toc = fields(read_lines(os.path.join(path, "Tactara.toc"))[0])
        n = len(file_lines(read_lines(os.path.join(path, "Tactara.toc"))[0]))
        print("ok   %s: %s %s, Interface %s, %d files loaded"
              % (path, toc.get("Title"), toc.get("Version"), toc.get("Interface"), n))
    return 0


if __name__ == "__main__":
    sys.exit(main())
