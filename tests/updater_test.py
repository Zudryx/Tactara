#!/usr/bin/env python3
"""Checks the Windows updater without Windows: python3 tests/updater_test.py

PowerShell can't run here, so this checks what can be checked from the
files: each game's launcher passes the right switches, the zip names the
release workflow makes are the ones each updater picks (and never the other
game's), the workflow packs every launcher, and the script's brackets and
quotes balance.
"""
import fnmatch
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UPD = os.path.join(ROOT, "updater")
bad = 0


def check(cond, msg):
    global bad
    print(("ok   " if cond else "FAIL ") + msg)
    if not cond:
        bad += 1


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


ps1 = read(os.path.join(UPD, "Update-Tactara.ps1"))
release = read(os.path.join(ROOT, ".github", "workflows", "release.yml"))

LAUNCHERS = {
    "Update Tactara.bat": [],
    "Update Tactara (testing).bat": ["-Testing"],
    "Update Tactara Retail.bat": ["-Retail"],
    "Update Tactara Retail (testing).bat": ["-Retail", "-Testing"],
}
for name, switches in LAUNCHERS.items():
    path = os.path.join(UPD, name)
    check(os.path.isfile(path), name + " exists")
    if not os.path.isfile(path):
        continue
    with open(path, "rb") as f:
        raw = f.read()
    check(b"\r\n" in raw and raw.count(b"\n") == raw.count(b"\r\n"), name + " has Windows line endings")
    text = raw.decode("ascii")
    line = [l for l in text.splitlines() if l.lower().startswith("powershell")]
    check(len(line) == 1 and '"%~dp0Update-Tactara.ps1"' in line[0], name + " runs Update-Tactara.ps1 next to it")
    args = line[0].split('"%~dp0Update-Tactara.ps1"', 1)[1].split() if line else []
    check([a for a in args if a.startswith("-")] == switches, "%s passes %s" % (name, " ".join(switches) or "no switches"))
    check(("'" + name + "'" in release) or ('"' + name + '"' in release), name + " is packed into TactaraUpdater.zip")

# the asset each updater picks, against the names the workflow makes
m_retail = re.search(r"\$AssetPattern = '([^']+)'\s*\n\s*\$ConfigPath = Join-Path \$PSScriptRoot 'tactara-updater-retail\.json'", ps1)
m_forever = re.search(r"\$AssetPattern = '([^']+)'[^\n]*\n\s*\$ConfigPath = Join-Path \$PSScriptRoot 'tactara-updater\.json'", ps1)
check(m_retail and m_forever, "the script has an asset pattern per game")
made = sorted(set(re.findall(r'"(Tactara[A-Za-z]*-\$VERSION\.zip)', release)))
check(made == ["Tactara-$VERSION.zip", "TactaraRetail-$VERSION.zip"], "the workflow makes the two zips: %s" % made)
names = {"forever": "Tactara-0.22.0.zip", "retail": "TactaraRetail-0.22.0.zip", "updater": "TactaraUpdater.zip"}


def like(name, pat):   # PowerShell -like, case-insensitive
    return fnmatch.fnmatch(name.lower(), pat.lower())


if m_retail and m_forever:
    fp, rp = m_forever.group(1), m_retail.group(1)
    check(like(names["forever"], fp) and not like(names["retail"], fp) and not like(names["updater"], fp),
          "Update Tactara.bat picks Tactara-X.zip only (%s)" % fp)
    check(like(names["retail"], rp) and not like(names["forever"], rp) and not like(names["updater"], rp),
          "Update Tactara Retail.bat picks TactaraRetail-X.zip only (%s)" % rp)
check("'Tactara-*.zip'" in ps1, "older updater copies' pattern 'Tactara-*.zip' still names the Forever zip")
check(not like(names["retail"], "Tactara-*.zip"), "an older updater can't pick the retail zip")

# each game's test builds and releases are separate: the updater takes the
# newest one with its own zip, and the workflow never packs the other game's
pick = ps1[ps1.index("$release = $all | Where-Object {"):ps1.index("$latest = ")]
check("$_.name -like $AssetPattern" in pick and "$Testing -or (-not $_.prerelease)" in pick and "-not $_.draft" in pick,
      "it takes the newest build that has this game's zip (test builds only with -Testing)")
check("releases/latest" not in ps1, "it doesn't take GitHub's 'latest', which may be the other game's")
test_step = release[release.index("- name: Test build"):release.index("- name: Publish release")]
main_step = release[release.index("- name: Publish release"):release.index("- name: CurseForge")]
check('TAG="retail-v$VERSION-test.$N"' in test_step and '"Tactara-$VERSION.zip' not in test_step,
      "test builds from testing are retail only")
check("TactaraRetail" not in main_step, "releases from main are WoW Forever only")
m = re.search(r"grep -E -- '([^']+)'", test_step)
sweep = re.compile(m.group(1)) if m else None
check(sweep and sweep.search("retail-v0.22.0-test.112") and sweep.search("v0.22.0-test.112")
      and not sweep.search("v0.21.1-test.113") and not sweep.search("v0.21.0") and not sweep.search("retail-v0.22.0"),
      "a retail test build only replaces retail test builds")

# the game check before installing
check("Test-TocForThisGame" in ps1 and re.search(r"if \(-not \(Test-TocForThisGame", ps1) is not None,
      "it checks the download's Interface before installing")
check("$i -lt 100000" in ps1 and "$i -ge 100000" in ps1, "retail means Interface 100000 and up, WoW Forever below")
check(re.search(r"\$hasOld = \(-not \$Retail\) -and", ps1) is not None, "the Cadence move is WoW Forever only")


# brackets and quotes balance (PowerShell: ' strings are literal, "" and `" escape in ")
def balanced(src):
    stack, i, n = [], 0, len(src)
    pairs = {")": "(", "}": "{", "]": "["}
    while i < n:
        c = src[i]
        if c == "#" and (i == 0 or src[i - 1] in " \t\n"):
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == "'":
            i += 1
            while i < n:
                if src[i] == "'" and i + 1 < n and src[i + 1] == "'":
                    i += 2
                    continue
                if src[i] == "'":
                    break
                i += 1
        elif c == '"':
            i += 1
            while i < n:
                if src[i] == "`":
                    i += 2
                    continue
                if src[i] == '"' and i + 1 < n and src[i + 1] == '"':
                    i += 2
                    continue
                if src[i] == '"':
                    break
                i += 1
        elif c in "({[":
            stack.append(c)
        elif c in ")}]":
            if not stack or stack[-1] != pairs[c]:
                return False, "unexpected %s at offset %d" % (c, i)
            stack.pop()
        i += 1
    return (not stack), ("unclosed " + "".join(stack) if stack else "")


ok, why = balanced(ps1)
check(ok, "Update-Tactara.ps1 brackets and quotes balance " + why)

print("UPDATER TEST PASSED" if bad == 0 else "UPDATER TEST FAILED (%d)" % bad)
sys.exit(1 if bad else 0)
