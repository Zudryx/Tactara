#!/usr/bin/env python3
"""Checks .github/scripts/package.py, which builds the two downloads:
Tactara Forever (WoW Forever) and Tactara (the main game). Nothing is uploaded.

    python3 tests/package_test.py
"""
import importlib.util
import os
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
spec = importlib.util.spec_from_file_location("package", os.path.join(REPO, ".github", "scripts", "package.py"))
pkg = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pkg)

bad = 0


def check(cond, msg):
    global bad
    print(("ok   " if cond else "FAIL ") + msg)
    if not cond:
        bad += 1


def toc_of(folder):
    return pkg.read_lines(os.path.join(folder, "Tactara.toc"))[0]


def fake_source(tmp):
    """A copy of the repo's Tactara folder (plus LICENSE) to change freely."""
    root = tempfile.mkdtemp(prefix="repo", dir=tmp)
    shutil.copytree(os.path.join(REPO, "Tactara"), os.path.join(root, "Tactara"))
    shutil.copy2(os.path.join(REPO, "LICENSE"), os.path.join(root, "LICENSE"))
    return os.path.join(root, "Tactara")


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def append(path, text):
    with open(path, "a", encoding="utf-8") as f:
        f.write(text)


RETAIL_ROT = 'local ADDON, ns = ...\nns.RegisterBuiltin([=[\nname: Warrior - Arms\nclass: WARRIOR\ngame: retail\nspec: 71\n\n[loop]\nMortal Strike\n]=])\n'


def put_retail_rot(src, text, name="Warrior.lua"):
    """Write a retail rotation file (replacing the real one) and list it in Retail.toc once."""
    write(os.path.join(src, "Retail", "Rotations", name), text)
    toc = os.path.join(src, "Retail", "Retail.toc")
    with open(toc, encoding="utf-8") as f:
        listed = ("Rotations\\" + name) in f.read().splitlines()
    if not listed:
        append(toc, "Rotations\\" + name + "\n")


def build(src, tmp, name):
    return pkg.build(src, os.path.join(tmp, name))


def raises(fn):
    try:
        fn()
    except pkg.PackageError as e:
        return str(e)
    return None


with tempfile.TemporaryDirectory() as tmp:
    # 1. the repo as it is
    forever, retail, problems = pkg.build(os.path.join(REPO, "Tactara"), os.path.join(tmp, "real"))
    check(problems == [], "the repo builds cleanly: " + "; ".join(problems))
    ff, rf = pkg.fields(toc_of(forever)), pkg.fields(toc_of(retail))
    check(ff.get("Title") == "Tactara Forever" and rf.get("Title") == "Tactara",
          "names: Tactara Forever and Tactara (%s / %s)" % (ff.get("Title"), rf.get("Title")))
    check(pkg.interfaces(toc_of(forever)) == [16001], "Forever download: Interface 16001 only")
    check(all(n >= 100000 for n in pkg.interfaces(toc_of(retail))), "retail download: retail Interface only")
    check(ff.get("Version") == rf.get("Version"), "one version for both")
    check(ff.get("SavedVariables") == rf.get("SavedVariables") == "TactaraDB", "same saved settings name")
    check(os.path.basename(forever) == os.path.basename(retail) == "Tactara", "both unpack to a folder named Tactara")
    check(not os.path.exists(os.path.join(forever, "Retail")), "Forever download has no Retail folder")
    check(not os.path.exists(os.path.join(retail, "Retail")), "retail download has no Retail folder")
    rfiles = pkg.file_lines(toc_of(retail))
    def from_retail(f):
        a = os.path.join(retail, *f.split("\\"))
        b = os.path.join(REPO, "Tactara", "Retail", *f.split("\\"))
        if not os.path.isfile(b):
            return False
        with open(a, "rb") as x, open(b, "rb") as y:
            return x.read() == y.read()
    check(all(from_retail(f) for f in rfiles if pkg.top_dir(f) in pkg.DATA_DIRS),
          "retail download's rotations and talent builds all come from Retail/")
    def same(a, b):
        with open(a, "rb") as x, open(b, "rb") as y:
            return x.read() == y.read()
    check(all(same(os.path.join(retail, "Rotations", f), os.path.join(REPO, "Tactara", "Retail", "Rotations", f))
              for f in os.listdir(os.path.join(retail, "Rotations"))), "no Forever rotation file in the retail download")
    check(os.path.isfile(os.path.join(forever, "Rotations", "Warrior.lua")), "Forever download keeps its rotations")
    check(os.path.isfile(os.path.join(retail, "LICENSE.txt")) and os.path.isfile(os.path.join(forever, "LICENSE.txt")),
          "the license travels with both")
    check(same(os.path.join(retail, "SpellIDs.lua"), os.path.join(REPO, "Tactara", "Retail", "SpellIDs.lua")),
          "retail download has retail's SpellIDs.lua")
    check(same(os.path.join(forever, "SpellIDs.lua"), os.path.join(REPO, "Tactara", "SpellIDs.lua")),
          "Forever download keeps WoW Forever's SpellIDs.lua")
    with open(os.path.join(forever, "Tactara.toc"), encoding="utf-8") as a, \
            open(os.path.join(REPO, "Tactara", "Tactara.toc"), encoding="utf-8") as b:
        check(a.read() == b.read(), "Forever download's Tactara.toc is the repo's, unchanged")

    # 2. a retail rotation goes where WoW Forever's were
    src = fake_source(tmp)
    put_retail_rot(src, RETAIL_ROT)
    forever, retail, problems = build(src, tmp, "b2")
    check(problems == [], "with a retail rotation: builds cleanly " + "; ".join(problems))
    rfiles = pkg.file_lines(toc_of(retail))
    i = rfiles.index("Rotations\\Warrior.lua") if "Rotations\\Warrior.lua" in rfiles else -1
    check(rfiles.index("Locale.lua") < i < rfiles.index("Build.lua"),
          "retail rotation loads where WoW Forever's did (after Locale.lua, before Build.lua)")
    with open(os.path.join(retail, "Rotations", "Warrior.lua"), encoding="utf-8") as f:
        check("game: retail" in f.read(), "retail download has retail's Warrior file")
    want = sorted(set(os.listdir(os.path.join(REPO, "Tactara", "Retail", "Rotations"))) | {"Warrior.lua"})
    check(sorted(os.listdir(os.path.join(retail, "Rotations"))) == want, "and only retail's rotation files")
    with open(os.path.join(forever, "Rotations", "Warrior.lua"), encoding="utf-8") as f:
        check("game: retail" not in f.read(), "Forever download keeps WoW Forever's Warrior file")

    # 3. a new shared file reaches both games
    src = fake_source(tmp)
    write(os.path.join(src, "NewThing.lua"), "local ADDON, ns = ...\n")
    p = os.path.join(src, "Tactara.toc")
    with open(p, encoding="utf-8") as f:
        text = f.read()
    with open(p, "w", encoding="utf-8") as f:
        f.write(text.replace("Engine.lua\n", "Engine.lua\nNewThing.lua\n"))
    forever, retail, problems = build(src, tmp, "b3")
    check(problems == [] and "NewThing.lua" in pkg.file_lines(toc_of(retail)), "a file added to Tactara.toc reaches retail too")

    # 4. mistakes the build refuses
    def broken(name, setup):
        s = fake_source(tmp)
        setup(s)
        try:
            _, _, probs = build(s, tmp, name)
        except pkg.PackageError as e:
            return str(e)
        return "; ".join(probs)

    def toc_add(line):
        return lambda s: append(os.path.join(s, "Retail", "Retail.toc"), line + "\n")

    msg = broken("e1", lambda s: put_retail_rot(s, RETAIL_ROT.replace("game: retail\n", "")))
    check("game: retail" in msg, "refused: a retail rotation without 'game: retail' (%s)" % msg)
    msg = broken("e2", toc_add("Extra.lua"))
    check("code goes in Tactara.toc" in msg, "refused: code listed in Retail.toc (%s)" % msg)
    msg = broken("e3", toc_add("## Version: 9.9.9"))
    check("Version" in msg, "refused: Retail.toc setting its own version (%s)" % msg)
    msg = broken("e4", toc_add("Rotations\\Missing.lua"))
    check("Missing.lua" in msg and "isn't in the folder" in msg, "refused: Retail.toc lists a missing file (%s)" % msg)
    msg = broken("e5", lambda s: write(os.path.join(s, "Retail", "README.md"), "hi\n"))
    check("README.md" in msg, "refused: a stray file in Retail/ (%s)" % msg)
    msg = broken("e6", lambda s: write(os.path.join(s, "Retail", "Rotations", "Unlisted.lua"), RETAIL_ROT))
    check("not in Tactara.toc" in msg, "refused: a retail rotation file Retail.toc doesn't list (%s)" % msg)

    def forever_gets_retail(s):
        p = os.path.join(s, "Rotations", "Warrior.lua")
        append(p, "\nns.RegisterBuiltin([=[\nname: X\nclass: WARRIOR\ngame: retail\n\n[loop]\nSlam\n]=])\n")
    msg = broken("e7", forever_gets_retail)
    check("game: retail" in msg and "forever" in msg, "refused: a retail rotation in WoW Forever's files (%s)" % msg)

    def both_interfaces(s):
        p = os.path.join(s, "Tactara.toc")
        with open(p, encoding="utf-8") as f:
            t = f.read()
        with open(p, "w", encoding="utf-8") as f:
            f.write(t.replace("## Interface: 16001", "## Interface: 16001, 120107"))
    msg = broken("e8", both_interfaces)
    check("isn't a WoW Forever number" in msg, "refused: a retail Interface in the Forever download (%s)" % msg)

    def no_interface(s):
        p = os.path.join(s, "Retail", "Retail.toc")
        with open(p, encoding="utf-8") as f:
            t = f.read()
        with open(p, "w", encoding="utf-8") as f:
            f.write(t.replace("## Interface:", "## X-Was-Interface:"))
    msg = broken("e10", lambda s: os.remove(os.path.join(s, "Retail", "SpellIDs.lua")))
    check("SpellIDs.lua is missing" in msg, "refused: retail without its own SpellIDs.lua (%s)" % msg)
    msg = broken("e9", no_interface)
    check("Interface" in msg, "refused: Retail.toc without an Interface line (%s)" % msg)

print("PACKAGE TEST PASSED" if bad == 0 else "PACKAGE TEST FAILED (%d)" % bad)
sys.exit(1 if bad else 0)
