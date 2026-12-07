#!/usr/bin/env python3
"""Static taint scan for Tactara.

Lists, with file:line:
  * every global variable the addon writes (a name assigned or defined
    without `local`), split into Tactara's own names and everything else;
  * every write into a table that Tactara does not own (a field or method
    set on a global such as GameTooltip, or on a value read from one);
  * every call to a global Blizzard function or method on a global Blizzard
    object, since Blizzard Lua code run from Tactara's code runs tainted and
    can leave tainted values in shared state.

Usage: taint_scan.py [addon_dir] [--check]   (default: Tactara)
  --check  print only problems and exit 1 if the addon leaks a global
           (a name written without `local` that isn't Tactara's own).
"""
import os, re, sys
from collections import defaultdict

KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if",
            "in", "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"}
# Lua and WoW globals that are plain C functions or libraries: calling them cannot taint shared Lua state.
SAFE_LIBS = {"string", "table", "math", "coroutine", "bit", "os", "debug", "utf8", "_G"}
OWN = re.compile(r"^(Tactara|TACTARA|SLASH_TACTARA|BINDING_[A-Z_]*TACTARA|SlashCmdList)")


def tokenize(src):
    toks = []
    i, line, n = 0, 1, len(src)
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1; i += 1; continue
        if c in " \t\r":
            i += 1; continue
        if src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, i)
                j = n if j < 0 else j + len(close)
            else:
                j = src.find("\n", i)
                j = n if j < 0 else j
            line += src.count("\n", i, j); i = j; continue
        m = re.match(r"\[(=*)\[", src[i:])
        if m:
            close = "]" + m.group(1) + "]"
            j = src.find(close, i)
            j = n if j < 0 else j + len(close)
            toks.append(("str", src[i:j], line)); line += src.count("\n", i, j); i = j; continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            toks.append(("str", src[i:j + 1], line)); line += src.count("\n", i, j + 1); i = j + 1; continue
        m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", src[i:])
        if m:
            w = m.group(0)
            toks.append(("kw" if w in KEYWORDS else "name", w, line)); i += len(w); continue
        m = re.match(r"0[xX][0-9a-fA-F.]+(?:[pP][+-]?\d+)?|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?", src[i:])
        if m:
            toks.append(("num", m.group(0), line)); i += len(m.group(0)); continue
        for op in ("...", "..", "==", "~=", "<=", ">=", "::", "//", "<<", ">>"):
            if src.startswith(op, i):
                toks.append(("op", op, line)); i += len(op); break
        else:
            toks.append(("op", c, line)); i += 1
    return toks


class Scanner:
    def __init__(self, path):
        self.path = path
        self.toks = tokenize(open(path, encoding="utf-8").read())
        self.scopes = [set()]
        self.ctx = []  # stack of (kind, scope_pushed)
        self.global_writes = []   # (name, line)
        self.foreign_writes = []  # (expr, line)
        self.foreign_calls = []   # (expr, line)
        self.reads = set()

    def is_local(self, name):
        return any(name in s for s in self.scopes)

    def declare(self, name):
        self.scopes[-1].add(name)

    def push(self, kind, scope=True):
        self.ctx.append((kind, scope))
        if scope:
            self.scopes.append(set())

    def pop(self):
        if not self.ctx:
            return
        kind, scope = self.ctx.pop()
        if scope:
            self.scopes.pop()

    def tok(self, i):
        return self.toks[i] if 0 <= i < len(self.toks) else ("eof", "", 0)

    def in_table(self):
        return bool(self.ctx) and self.ctx[-1][0] == "{"

    def statement_start(self, i):
        """True when token i begins a statement (heuristic, good enough for assignments/calls)."""
        p = self.tok(i - 1)
        if p[0] == "eof":
            return True
        if p[0] == "kw" and p[1] in ("do", "then", "else", "end", "repeat", "break", "return"):
            return p[1] != "return"
        if p[0] == "op" and p[1] in (")", "]", ";"):
            return not self.in_table()
        if p[0] in ("name", "str", "num") or (p[0] == "kw" and p[1] in ("nil", "true", "false")):
            return not self.in_table()
        if p[0] == "op" and p[1] == "}":
            return not self.in_table()
        return False

    def read_chain(self, i):
        """Read a prefix expression starting at name token i: a.b.c, a[..], a:b(...), a(...).
        Returns (parts, end_index, is_call, root)."""
        parts = [self.tok(i)[1]]
        j = i + 1
        is_call = False
        while True:
            t = self.tok(j)
            if t[0] == "op" and t[1] == "." and self.tok(j + 1)[0] == "name":
                parts.append("." + self.tok(j + 1)[1]); j += 2; is_call = False; continue
            if t[0] == "op" and t[1] == ":" and self.tok(j + 1)[0] == "name":
                parts.append(":" + self.tok(j + 1)[1]); j += 2; continue
            if t[0] == "op" and t[1] in "([{" or t[0] == "str":
                if t[0] == "str":
                    j += 1; is_call = True; continue
                if t[1] == "{":
                    depth = 0
                    while True:
                        tt = self.tok(j)
                        if tt[0] == "eof": break
                        if tt[0] == "op" and tt[1] == "{": depth += 1
                        if tt[0] == "op" and tt[1] == "}":
                            depth -= 1
                            if depth == 0: j += 1; break
                        j += 1
                    is_call = True; continue
                close = ")" if t[1] == "(" else "]"
                depth = 0
                k = j
                while True:
                    tt = self.tok(k)
                    if tt[0] == "eof": break
                    if tt[0] == "op" and tt[1] == t[1]: depth += 1
                    if tt[0] == "op" and tt[1] == close:
                        depth -= 1
                        if depth == 0: break
                    k += 1
                parts.append("(...)" if t[1] == "(" else "[...]")
                is_call = t[1] == "("
                j = k + 1
                continue
            break
        return parts, j, is_call

    def run(self):
        toks = self.toks
        i = 0
        pending_func_params = False
        while i < len(toks):
            kind, val, line = toks[i]
            if kind == "kw":
                if val == "local":
                    nxt = self.tok(i + 1)
                    if nxt[1] == "function":
                        self.declare(self.tok(i + 2)[1])
                        self.push("function")
                        j = i + 3
                        if self.tok(j)[1] == "(":
                            j += 1
                            while self.tok(j)[1] != ")":
                                if self.tok(j)[0] == "name":
                                    self.declare(self.tok(j)[1])
                                j += 1
                            j += 1
                        i = j
                        continue
                    # local a, b <attr> = ...
                    j = i + 1
                    names = []
                    while self.tok(j)[0] == "name":
                        names.append(self.tok(j)[1]); j += 1
                        if self.tok(j)[1] == "<":
                            j += 3
                        if self.tok(j)[1] == ",":
                            j += 1; continue
                        break
                    # declare after the expression list; good enough to declare now except for `local x = x`
                    for nm in names:
                        self.declare(nm)
                    i = j
                    continue
                if val == "function":
                    # function NAME.a.b:c (params)   or anonymous function (params)
                    j = i + 1
                    method = False
                    if self.tok(j)[0] == "name":
                        root = self.tok(j)[1]
                        path = [root]; j += 1
                        while self.tok(j)[1] in (".", ":"):
                            if self.tok(j)[1] == ":": method = True
                            path.append(self.tok(j)[1] + self.tok(j + 1)[1]); j += 2
                        if not self.is_local(root):
                            if len(path) == 1:
                                self.global_writes.append((root, line))
                            else:
                                self.foreign_writes.append(("".join(path), line))
                    self.push("function")
                    if method:
                        self.declare("self")
                    # params
                    if self.tok(j)[1] == "(":
                        j += 1
                        while self.tok(j)[1] != ")":
                            if self.tok(j)[0] == "name":
                                self.declare(self.tok(j)[1])
                            j += 1
                        j += 1
                    i = j
                    continue
                if val == "for":
                    self.push("for")
                    j = i + 1
                    while self.tok(j)[1] not in ("=", "in"):
                        if self.tok(j)[0] == "name":
                            self.declare(self.tok(j)[1])
                        j += 1
                    i = j + 1
                    # the `do` of the for loop must not open another scope
                    depth = 0
                    while i < len(toks):
                        t = self.tok(i)
                        if t[0] == "kw" and t[1] == "do" and depth == 0:
                            break
                        if t[0] == "kw" and t[1] == "function":
                            break  # rare: function in a for header; handled normally
                        if t[0] == "op" and t[1] in "([{": depth += 1
                        if t[0] == "op" and t[1] in ")]}": depth -= 1
                        if t[0] == "name":
                            self.handle_name(i)
                        i += 1
                    i += 1
                    continue
                if val == "while":
                    self.push("while"); i += 1
                    depth = 0
                    while i < len(toks):
                        t = self.tok(i)
                        if t[0] == "kw" and t[1] == "do" and depth == 0:
                            break
                        if t[0] == "op" and t[1] in "([{": depth += 1
                        if t[0] == "op" and t[1] in ")]}": depth -= 1
                        if t[0] == "name":
                            self.handle_name(i)
                        i += 1
                    i += 1
                    continue
                if val == "do":
                    self.push("do"); i += 1; continue
                if val == "if":
                    self.push("if"); i += 1; continue
                if val in ("elseif", "else"):
                    # new block scope inside the same if
                    if self.scopes and len(self.scopes) > 1:
                        self.scopes[-1] = set()
                    i += 1; continue
                if val == "repeat":
                    self.push("repeat"); i += 1; continue
                if val == "until":
                    self.pop(); i += 1; continue
                if val == "end":
                    self.pop(); i += 1; continue
                i += 1
                continue
            if kind == "op" and val == "{":
                self.push("{", scope=False); i += 1; continue
            if kind == "op" and val == "}":
                if self.ctx and self.ctx[-1][0] == "{":
                    self.ctx.pop()
                i += 1; continue
            if kind == "name":
                i = self.handle_name(i)
                continue
            i += 1
        return self

    def handle_name(self, i):
        kind, val, line = self.tok(i)
        prev = self.tok(i - 1)
        if prev[0] == "op" and prev[1] in (".", ":"):
            return i + 1
        # table constructor key:  { name = value }
        if self.in_table() and self.tok(i + 1)[1] == "=" and prev[1] in ("{", ",", ";"):
            return i + 2
        parts, j, is_call = self.read_chain(i)
        root = parts[0]
        local = self.is_local(root)
        nxt = self.tok(j)
        if not local:
            self.reads.add(root)
        # assignment target?  chain followed by '=' or ',' (multiple assignment) at statement start
        if self.statement_start(i) and nxt[0] == "op" and nxt[1] in ("=", ","):
            # confirm a multiple assignment ends in '='
            is_assign = nxt[1] == "="
            if nxt[1] == ",":
                k = j
                depth = 0
                while True:
                    t = self.tok(k)
                    if t[0] in ("eof",) or (t[0] == "kw" and depth == 0): break
                    if t[0] == "op" and t[1] in "([{": depth += 1
                    if t[0] == "op" and t[1] in ")]}": depth -= 1
                    if t[0] == "op" and t[1] == "=" and depth == 0:
                        is_assign = True; break
                    k += 1
            if is_assign and not local:
                if len(parts) == 1:
                    self.global_writes.append((root, line))
                else:
                    self.foreign_writes.append(("".join(parts), line))
            return j
        if is_call and not local and root not in SAFE_LIBS:
            self.foreign_calls.append(("".join(parts), line))
        return i + 1


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    base = args[0] if args else "Tactara"
    files = []
    for dp, _, fs in os.walk(base):
        for f in fs:
            if f.endswith(".lua"):
                files.append(os.path.join(dp, f))
    files.sort()
    gw, fw, fc = defaultdict(list), defaultdict(list), defaultdict(list)
    for f in files:
        s = Scanner(f).run()
        for nm, ln in s.global_writes:
            gw[nm].append(f"{f}:{ln}")
        for ex, ln in s.foreign_writes:
            fw[ex].append(f"{f}:{ln}")
        for ex, ln in s.foreign_calls:
            fc[ex].append(f"{f}:{ln}")
    leaks = sorted(nm for nm in gw if not OWN.match(nm))
    if check:
        for nm in leaks:
            print(f"LEAKED GLOBAL {nm}: {', '.join(gw[nm])}")
        print(f"taint scan: {len(files)} files, {len(leaks)} leaked globals")
        sys.exit(1 if leaks else 0)
    print("== Global variables written ==")
    for nm in sorted(gw):
        tag = "own " if OWN.match(nm) else "LEAK"
        print(f"  {tag} {nm}: {', '.join(gw[nm][:6])}{' ...' if len(gw[nm]) > 6 else ''}")
    print("\n== Writes into tables read from globals ==")
    for ex in sorted(fw):
        tag = "own " if OWN.match(ex) else "BLIZ"
        print(f"  {tag} {ex}: {', '.join(fw[ex][:6])}{' ...' if len(fw[ex]) > 6 else ''}")
    print("\n== Calls through globals (functions and methods) ==")
    for ex in sorted(fc, key=lambda e: e.split("(")[0]):
        print(f"  {ex}: {len(fc[ex])}x  {fc[ex][0]}")


if __name__ == "__main__":
    main()
