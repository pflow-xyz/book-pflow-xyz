#!/usr/bin/env python3
"""Read BeatScript's grammar as a graph, and print the numbers Chapter 22 prints.

Standard library only. Run it with no arguments and it fetches the public grammar from the main branch of
github.com/stackdump/beatscript (crates/djlive/grammar.ebnf), then reproduces:

  * the production count and the line count of the file;
  * the unit edges (a production with an alternative that is exactly one other production), how many
    productions have one, and the edge table for the nine productions the chapter follows;
  * the derivations: the reflexive transitive closure of the unit edges, the closure sizes the chapter
    quotes for `statement`, `line` and `def_line`, the "slot takes piece" table, and the three worked cases;
  * the one edit of the chapter's drift table that depends on the grammar alone (`pitem` gains `param`).

What it does NOT reproduce, and why. The chapter's cut counts (114 decisions: 14 piece, 48 field, 15 inline,
37 raw; the 71 productions the walk from `statement` reaches; the 38 without a decision) and the other rows
of the drift table come from the block editor's generated tables, which are in its crate (crates/beatscript-blocks,
src/generated.rs). That crate is in progress and not yet in the public main branch, so there is nothing for this
script to fetch by default. If you have the file, pass it with --generated PATH and the script prints those
numbers too, from that file. Without it the script says so and stops at the grammar.

It is a port of the walk the editor's generator makes, written from reading that generator; it is not the
Rust code, and it does not run the Rust tests. Agreement with the chapter shows that the numbers follow from
the grammar file by this logic, not that the editor does what the chapter says it does.

    python3 unit_edges.py
    python3 unit_edges.py --grammar grammar.ebnf
    python3 unit_edges.py --grammar grammar.ebnf --generated generated.rs
"""
# REVIEW(refocus): the Blocks crate was merged to public main (ca63979, 2026-11-30 19:44 -06:00) after the header above was
# written. If the book now says so, fetch crates/beatscript-blocks/src/generated.rs from main by default and reword the header.
import argparse
import re
import sys
import urllib.request
from collections import Counter, deque

GRAMMAR_URL = "https://raw.githubusercontent.com/stackdump/beatscript/main/crates/djlive/grammar.ebnf"
# What Chapter 22 prints, as of 30 November 2026, so a run can say whether the grammar has moved since.
CHAPTER = {"lines": 278, "productions": 152, "unit edges": 96, "productions with a unit edge": 55,
           "productions without one": 97, "statement derives": 29, "line derives": 30, "def_line derives": 31}
NINE = ["parts", "pitem", "pargs", "part", "pattern", "term", "atom", "call", "arg"]


# ---- reading the grammar: `name = alternatives ;`, `[ ]` optional, `{ }` repeated, `( )` group, `|`, (* comments *)
def lex(src):
    toks, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c.isspace():
            i += 1
        elif src.startswith("(*", i):
            i = src.index("*)", i + 2) + 2
        elif c in "\"'":
            j = src.index(c, i + 1)
            toks.append(("S", src[i + 1:j]))
            i = j + 1
        elif c.isalpha() or c == "_":
            j = i
            while j < n and (src[j].isalnum() or src[j] == "_" or (src[j] == "-" and src[j + 1].isalnum())):
                j += 1
            toks.append(("I", src[i:j]))
            i = j
        elif c in "=|;[]{}()":
            toks.append(("Y", c))
            i += 1
        else:
            sys.exit("unexpected character %r in the grammar" % c)
    return toks


class Reader:
    def __init__(self, toks):
        self.t, self.at = toks, 0

    def peek(self):
        return self.t[self.at] if self.at < len(self.t) else None

    def alternatives(self):
        alts = [self.sequence()]
        while self.peek() == ("Y", "|"):
            self.at += 1
            alts.append(self.sequence())
        return alts[0] if len(alts) == 1 else ("Choice", alts)

    def sequence(self):
        items = []
        while (p := self.peek()) is not None:
            kind, v = p
            if kind == "S":
                self.at += 1
                items.append(("Term", v))
            elif kind == "I":
                if self.at + 1 < len(self.t) and self.t[self.at + 1] == ("Y", "="):
                    break  # the next production starts here (a missing `;` upstream would be an error)
                self.at += 1
                items.append(("Ref", v))
            elif kind == "Y" and v in "[{(":
                self.at += 1
                inner = self.alternatives()
                self.at += 1  # the closing bracket
                items.append(("Opt", inner) if v == "[" else ("Rep", inner) if v == "{" else inner)
            else:
                break
        return items[0] if len(items) == 1 else ("Seq", items)


def read_grammar(src):
    toks, rules, i = lex(src), {}, 0
    while i < len(toks):
        name, eq = toks[i], toks[i + 1]
        assert name[0] == "I" and eq == ("Y", "="), "expected `name =` at token %d" % i
        r = Reader(toks)
        r.at = i + 2
        rules[name[1]] = r.alternatives()
        assert r.peek() == ("Y", ";"), "production %s does not end in `;`" % name[1]
        i = r.at + 1
    return rules


def unit_edges(rules):
    """A unit alternative is, setting aside optional and repeated parts, exactly one other production.
    An end-of-line token (NEWLINE) is not counted; a bare optional part counts as the production it holds."""
    def walk(n, out):
        if n[0] == "Choice":
            for a in n[1]:
                walk(a, out)
        elif n[0] == "Ref" and n[1] in rules:
            out.add(n[1])
        elif n[0] == "Seq":
            need = [x for x in n[1] if x[0] not in ("Opt", "Rep") and x != ("Ref", "NEWLINE")]
            if len(need) == 1:
                walk(need[0], out)
            elif not need:
                for x in n[1]:
                    if x[0] == "Opt":
                        walk(x[1], out)
        elif n[0] == "Opt":
            walk(n[1], out)
    edges = {}
    for name, node in rules.items():
        out = set()
        walk(node, out)
        if out:
            edges[name] = sorted(out)
    return edges


def closure(edges, x):
    seen, todo = set(), [x]
    while todo:
        for y in edges.get(todo.pop(), ()):
            if y not in seen:
                seen.add(y)
                todo.append(y)
    return seen


def derives(edges, slot, nt):
    return slot == nt or nt in closure(edges, slot)


def path(edges, a, b):
    prev, q = {a: None}, deque([a])
    while q:
        n = q.popleft()
        for y in edges.get(n, ()):
            if y not in prev:
                prev[y] = n
                q.append(y)
    if b not in prev:
        return None
    p, n = [], b
    while n is not None:
        p.append(n)
        n = prev[n]
    return p[::-1]


def say(label, value):
    want = CHAPTER.get(label)
    note = "" if want is None else ("   (chapter: %s)" % want if want != value else "   (as in the chapter)")
    print("  %-34s %s%s" % (label, value, note))


# ---- the generated file of the editor's crate (only with --generated)
def tables(gen):
    def block(name):
        return re.search(r"pub const %s:[^=]*=\s*&\[(.*?)\n\];" % name, gen, re.S).group(1)
    nts = re.findall(r'"([^"]+)",', block("NONTERMINALS"))
    unit = {a: re.findall(r'"([^"]+)"', b) for a, b in re.findall(r'\("([^"]+)", &\[([^\]]*)\]\),', block("UNIT_EDGES"))}
    cov = dict(re.findall(r'\("([^"]+)", "([^"]+)"\),', block("COVERAGE")))
    return nts, unit, cov


def refs_of(n, out):
    if n[0] in ("Seq", "Choice"):
        for x in n[1]:
            refs_of(x, out)
    elif n[0] in ("Opt", "Rep"):
        refs_of(n[1], out)
    elif n[0] == "Ref" and n[1] not in out:
        out.append(n[1])


def is_token_class(n):
    return n[0].isupper() and all(c.isupper() or c.isdigit() or c == "_" for c in n)


def reached(rules, cov):
    """The walk from `statement`: it stops at every production decided `field` or `raw`."""
    seen, todo = set(), ["statement"]
    while todo:
        n = todo.pop()
        if n in seen:
            continue
        seen.add(n)
        if n not in rules or cov.get(n) in ("field", "raw"):
            continue
        rs = []
        refs_of(rules[n], rs)
        todo += [x for x in rs if x in rules and not is_token_class(x)]
    return seen


def drift(text, gen, decided=None):
    rules = read_grammar(text)
    nts, unit, cov = tables(gen)
    cov.update(decided or {})
    problems = ["`%s` is reachable from `statement` and has no decision" % n for n in sorted(reached(rules, cov)) if n not in cov]
    problems += ["the decision table names `%s`, which the grammar no longer has" % n for n in cov if n not in rules]
    same = list(rules) == nts and unit_edges(rules) == unit
    return problems, same


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--grammar", help="a local grammar.ebnf (default: fetch it from public main)")
    ap.add_argument("--generated", help="the editor crate's generated.rs, to reproduce the cut counts as well")
    a = ap.parse_args()
    if a.grammar:
        text = open(a.grammar, encoding="utf-8").read()
    else:
        req = urllib.request.Request(GRAMMAR_URL, headers={"User-Agent": "book-example/1.0"})
        text = urllib.request.urlopen(req, timeout=60).read().decode("utf-8")
    rules = read_grammar(text)
    edges = unit_edges(rules)

    print("The grammar as a graph (%s)" % (a.grammar or GRAMMAR_URL))
    say("lines", text.count("\n"))
    say("productions", len(rules))
    say("unit edges", sum(len(v) for v in edges.values()))
    say("productions with a unit edge", len(edges))
    say("productions without one", len(rules) - len(edges))

    print("\nThe nine productions (edges that leave each one)")
    for n in NINE:
        print("  %-8s -> %s" % (n, ", ".join(edges.get(n, [])) or "none"))
    out = [(n, y) for n in NINE for y in edges.get(n, [])]
    inside = [e for e in out if e[1] in NINE]
    coming_in = [(n, y) for n, ys in edges.items() if n not in NINE for y in ys if y in NINE]
    print("  edges leaving the nine: %d (%d stay inside the set, %d leave it); coming in from outside: %s"
          % (len(out), len(inside), len(out) - len(inside), ", ".join("%s -> %s" % e for e in coming_in)))

    print("\nDerivations: the closure of the unit edges (every production derives itself)")
    for n in ("statement", "line", "def_line"):
        say("%s derives" % n, len(closure(edges, n)))
    print("  a slot typed ...        also takes a piece standing for")
    for n in ("parts", "pargs", "pitem", "pattern", "term", "atom", "arg", "part", "call"):
        print("  %-23s %s" % (n, ", ".join(sorted(closure(edges, n))) or "nothing"))
    print("  the worked cases (a deck line's parts are typed pitem, a pattern's terms term, a section's body line, a call's arguments arg)")
    for slot, piece in (("pitem", "part"), ("term", "part"), ("line", "part"), ("term", "call"), ("arg", "call"),
                        ("term", "atom"), ("arg", "atom")):
        p = path(edges, slot, piece)
        print("    a piece for %-5s in a slot typed %-5s: %s" % (piece, slot, "fits (same production)" if slot == piece else
                                                                  "fits, via " + " > ".join(p) if p else "refused"))

    print("\nDrift, the one edit that depends on the grammar alone: `pitem` gains the alternative `param`")
    edited = re.sub(r"(pitem\s+= part)(\s)", r"\1 | param\2", text, count=1)
    if edited == text:
        print("  (the text of `pitem` has moved; the edit does not apply)")
    else:
        e2 = unit_edges(read_grammar(edited))
        print("  unit edges of pitem: %s -> %s" % (edges.get("pitem"), e2.get("pitem")))
        print("  a slot typed pitem would then also take: %s" % ", ".join(sorted(closure(e2, "pitem") - closure(edges, "pitem"))))

    if not a.generated:
        print("\nThe cut counts and the other drift edits need the editor crate's generated tables, which are in a crate\n"
              "that is in progress and not yet in the public main branch. Pass --generated PATH to reproduce them.")
        return
    gen = open(a.generated, encoding="utf-8").read()
    nts, unit, cov = tables(gen)
    cls = Counter("piece" if c.startswith("piece:") else c for c in cov.values())
    seen = reached(rules, cov)
    print("\nThe cut, from %s" % a.generated)
    say("decisions", len(cov))
    print("  by class: " + ", ".join("%d %s" % (cls[k], k) for k in ("piece", "field", "inline", "raw")))
    print("  pieces: " + ", ".join(n for n, c in cov.items() if c.startswith("piece:")))
    say("reached from statement", len(seen))
    print("  of those, without a decision: %s" % (sorted(n for n in seen if n not in cov) or "none"))
    print("  productions without a decision: %d" % sum(1 for n in rules if n not in cov))
    print("  generated tables equal the ones recomputed from the grammar: %s" % (list(rules) == nts and edges == unit))
    print("\nThe drift table: no edit, then four edits to a scratch copy of the grammar text (the Rust drift test is not run)")
    shout = re.sub(r"(statement\s*=[^;]*?)\s*;", r"\1 | shout ;", text, count=1) + '\nshout = "shout" INT ;\n'
    trials = [("none", text, None),
              ("a new statement `shout = \"shout\" INT ;`, listed under `statement`", shout, None),
              ("the same, plus a decision for `shout` (raw)", shout, {"shout": "raw"}),
              ("`end` renamed `finish`", re.sub(r"\bend(\s+=)", r"finish\1", text, count=1).replace("| end |", "| finish |"), None),
              ("`pitem` gains the alternative `param`", edited, None)]
    for label, t, decided in trials:
        try:
            problems, same = drift(t, gen, decided)
        except (AssertionError, ValueError, IndexError) as e:
            print("  %-70s edit did not parse (%s)" % (label, e))
            continue
        print("  %s\n      tables regenerate unchanged: %s; coverage problems: %s" % (label, same, problems or "none"))


if __name__ == "__main__":
    main()
