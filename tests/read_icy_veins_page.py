# Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
# SPDX-License-Identifier: GPL-3.0-only
"""Reads the talent builds out of an Icy Veins guide page saved from a browser
(Ctrl+S, "Web Page, HTML only") and compares them with Tactara's builds.

    python3 -I tests/read_icy_veins_page.py page.htm [more pages...]

For every talent calculator on the page: the points per tree, the order the
points were clicked in (leveling pages: the level 10-60 order), and how each of
that spec's Tactara builds differs. It changes nothing.
"""
import html, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = ["Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior"]

def read(*p):
    return open(os.path.join(*p), encoding="utf-8", errors="replace").read()

def calculators(page):
    """[(heading, [talent, talent, ...], matches the points shown)], one per calculator."""
    out, prev = [], 0
    for m in re.finditer(r'data-talentcalculator-pointsurl="#tc-([^"~]*)', page):
        seg, prev = page[prev:m.start()], m.end()
        # each calculator has its own codes: a page can mix versions of the tree
        code, shown = {}, {}
        for k in re.finditer(r'<input([^>]*data-talenturlid="([^"]*)"[^>]*?)>.*?class="tbctalent-talent-details-name">([^<]*)<', seg, re.S):
            name = html.unescape(k.group(3)).strip()
            if code.setdefault(html.unescape(k.group(2)), name) != name:
                raise SystemExit("two talents share the code %r; the page layout changed" % k.group(2))
            v = re.search(r'\bvalue="(\d+)"', k.group(1))
            if v and int(v.group(1)): shown[name] = int(v.group(1))
        raw = html.unescape(m.group(1))
        unknown = sorted({c for c in raw if c not in code})
        if unknown: raise SystemExit("unknown talent codes %s; the page layout changed" % unknown)
        order = [code[c] for c in raw]
        heads = [re.sub(r"<[^>]+>", "", h).strip() for h in re.findall(r"<h[23][^>]*>(.*?)</h[23]>", seg[:seg.find("data-talenturlid")], re.S)]
        out.append((html.unescape(heads[-2]) if len(heads) > 1 else "?", order, {n: order.count(n) for n in order} == shown))
    return out

def runs(order):
    r = []
    for n in order:
        if r and r[-1][0] == n: r[-1][1] += 1
        else: r.append([n, 1])
    return ", ".join(n if k == 1 else "%s %d" % (n, k) for n, k in r)

def tactara_builds(cls):
    for block in re.findall(r"RegisterTalentBuild\(\[=\[\n(.*?)\]=\]\)", read(ROOT, "Tactara", "TalentBuilds", cls + ".lua"), re.S):
        order = []
        for line in block.split("order:\n")[1].strip().splitlines():
            m = re.match(r"(.+?)(?: (\d+))?$", line.strip())
            order += [m.group(1)] * int(m.group(2) or 1)
        yield re.search(r"name: (.*)", block).group(1), re.search(r"tree: (.*)", block).group(1), order

def trees(cls):
    """talent -> (tree 0-2, most points), from the game's own tree."""
    out = {}
    for x, y, mx, name in re.findall(r'x = (\d+), y = (\d+), rank = \d+, max = (\d+), name = "([^"]+)"', read(ROOT, "tests", "talent_fixtures", cls.lower() + ".lua")):
        if int(x) < 12000 and int(y) < 7000: out[name] = (0 if int(x) < 4000 else 1 if int(x) < 8000 else 2, int(mx))
    return out

for path in sys.argv[1:]:
    page = read(path)
    title = html.unescape(re.search(r"<title>([^<]*)", page).group(1))
    cls = next((c for c in CLASSES if re.search(r"\b%s\b" % c, title)), None)
    print("\n== " + title)
    if not cls: print("   can't tell the class from the title"); continue
    leveling, tree = "Leveling" in title, trees(cls)
    for heading, order, same in calculators(page):
        split = [sum(tree.get(n, (9,))[0] == t for n in order) for t in range(3)]
        print("\n-- %s: %d points, %s" % (heading, len(order), "/".join(map(str, split))))
        if not same and not leveling: print("   WARNING: doesn't match the points shown on the page")
        bad = sorted({n for n in order if n not in tree or order.count(n) > tree[n][1]})
        if bad: print("   WARNING: not possible on the saved tree in tests/talent_fixtures: " + ", ".join(bad))
        print("   " + runs(order))
        for name, spec, ours in tactara_builds(cls):
            if spec.split()[0] not in title or ("(level 60)" in name) == leveling: continue
            diff = ["%s %d (Tactara %d)" % (n, order.count(n), ours.count(n)) for n in sorted(set(order) | set(ours)) if order.count(n) != ours.count(n)]
            print("   vs %s: %s" % (name, "; ".join(diff) or ("same points" + ("" if not leveling or order == ours else ", different order"))))
