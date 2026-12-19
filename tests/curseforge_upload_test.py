#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
# SPDX-License-Identifier: GPL-3.0-only
"""Checks .github/scripts/curseforge_upload.py's game version choice with
--dry-run and saved copies of CurseForge's answers (no network, no upload).

Usage: python3 tests/curseforge_upload_test.py
"""
import json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", ".github", "scripts", "curseforge_upload.py")
TYPES = [{"id": 88568, "name": "WoW Forever", "slug": "wow-forever"},
         {"id": 517, "name": "WoW Retail", "slug": "wow_retail"},
         {"id": 67408, "name": "WoW Classic", "slug": "wow_classic"}]
VERSIONS = [{"id": 1, "gameVersionTypeID": 88568, "name": "1.60.1"},
            {"id": 2, "gameVersionTypeID": 88568, "name": "1.60.2"},
            {"id": 10, "gameVersionTypeID": 517, "name": "12.1.7"},
            {"id": 11, "gameVersionTypeID": 517, "name": "12.2.0"},
            {"id": 20, "gameVersionTypeID": 67408, "name": "1.15.9"}]
fails = 0


def run(interface, types=TYPES, versions=VERSIONS):
    d = tempfile.mkdtemp()
    toc = os.path.join(d, "Tactara.toc")
    open(toc, "w").write("## Interface: %s\n## X-Curse-Project-ID: 1795307\n" % interface)
    open(os.path.join(d, "notes.md"), "w").write("notes")
    json.dump(versions, open(os.path.join(d, "v.json"), "w"))
    json.dump(types, open(os.path.join(d, "t.json"), "w"))
    p = subprocess.run([sys.executable, SCRIPT, "--toc", toc, "--file", "x.zip", "--version", "1.0.0",
                        "--changelog", os.path.join(d, "notes.md"), "--dry-run",
                        "--versions-json", os.path.join(d, "v.json"), "--types-json", os.path.join(d, "t.json")],
                       capture_output=True, text=True)
    meta = None
    out = p.stdout
    if "{" in out:
        meta = json.loads(out[out.index("{"):])
    return p.returncode, meta, out + p.stderr


def check(cond, what):
    global fails
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails += 1


code, meta, out = run("16001")
check(code == 0 and meta["gameVersions"] == [1], "Forever only: 1.60.1")
code, meta, out = run("16001, 120107")
check(code == 0 and meta["gameVersions"] == [1, 10], "Forever and retail: 1.60.1 and 12.1.7: %s" % (meta and meta["gameVersions"]))
code, meta, out = run("16001, 120300")
check(code == 0 and meta["gameVersions"] == [1, 11] and "12.3.0 isn't on CurseForge yet" in out,
      "a retail version CurseForge doesn't list yet: its newest retail version")
code, meta, out = run("16001, 120107", types=[TYPES[0], TYPES[2]])
check(code == 0 and meta["gameVersions"] == [1] and "no WoW Retail game versions" in out,
      "no retail version type: Forever still uploads, retail left out with a warning")
code, meta, out = run("120107")
check(code != 0 and "no WoW Forever Interface" in out, "retail only: refused (Tactara is a Forever addon first)")
code, meta, out = run("16001, 11509")
check(code == 0 and meta["gameVersions"] == [1] and "11509 isn't WoW Forever or retail" in out, "a Classic number is left out")
print("CURSEFORGE UPLOAD TEST PASSED" if fails == 0 else "CURSEFORGE UPLOAD TEST: %d failed" % fails)
sys.exit(1 if fails else 0)
