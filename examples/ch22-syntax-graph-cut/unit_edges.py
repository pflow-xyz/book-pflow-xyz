#!/usr/bin/env python3
"""Read BeatScript's grammar as a graph, and print the numbers Chapter 22 prints.

Standard library only. Run it with no arguments and it fetches four files from the public repository
github.com/stackdump/beatscript, all at the merge commit that brought the block editor's crate into main
(ca639795270d6a73f3cd1126cde6bffea332d606, 30 November 2026):

  crates/djlive/grammar.ebnf                       the grammar
  crates/beatscript-blocks/src/generated.rs        the editor's generated tables (productions, unit edges, the cut)
  crates/beatscript-blocks/tests/snap.rs           the snapping tests
  crates/beatscript-blocks/tests/drift.rs          the drift tests

and reproduces:

  * the production count and the line count of the file;
  * the unit edges (a production with an alternative that is exactly one other production), how many
    productions have one, and the edge table for the nine productions the chapter follows;
  * the derivations: the reflexive transitive closure of the unit edges, the closure sizes the chapter
    quotes for `statement`, `line` and `def_line`, the "slot takes piece" table, and the worked cases;
  * the cut: the 114 decisions by class, the 71 productions the walk from `statement` reaches, the 38 without a
    decision and where they lie (31 beneath a field or raw production, 5 upper-case names, 2 reached by nothing),
    the 55 rows and 96 edges of the generated edge table, the 21 piece kinds, and whether the generated tables
    equal the ones recomputed from the grammar;
  * the twelve derivations that tests/snap.rs asserts, replayed against the closure computed here, and the twelve
    productions that tests/drift.rs requires the walk to reach;
  * the five edits of the chapter's drift table, run through a port of the generator's checks.

What it does NOT do. It is a Python port of the logic the generator and the tests use, written from reading that code.
It is not the Rust code, and it runs none of the Rust tests. The chapter's other numbers come from running the Rust:
`cargo test -p beatscript-blocks`; `cargo run --example dump` and then `cargo run --example coverage` (run from
crates/beatscript-blocks) for the 1625 of 1800 statements; cut_counts.rs in this directory, which prints the cut's
counts from the crate's own constants; and drift_rust.py in this directory, which runs the real drift test on edited
scratch copies. Agreement here shows that the numbers follow from the files by this logic, not that the editor does
what the chapter says it does.

    python3 unit_edges.py                    # the merge commit named above
    python3 unit_edges.py --ref main         # the branch as it is now: a line says where a number has moved
    python3 unit_edges.py --dir CHECKOUT     # a local checkout of the repository instead of the network
"""
import argparse
import re
import sys
import urllib.request
from collections import Counter, deque

MERGE = "ca639795270d6a73f3cd1126cde6bffea332d606"
RAW = "https://raw.githubusercontent.com/stackdump/beatscript/%s/%s"
FILES = {"grammar": "crates/djlive/grammar.ebnf",
         "generated": "crates/beatscript-blocks/src/generated.rs",
         "snap": "crates/beatscript-blocks/tests/snap.rs",
         "drift": "crates/beatscript-blocks/tests/drift.rs"}
# What Chapter 22 prints, as of the merge commit, so a run can say whether anything has moved since.
CHAPTER = {"lines": 278, "productions": 152, "unit edges": 96, "productions with a unit edge": 55,
           "productions without one": 97, "statement derives": 29, "line derives": 30, "def_line derives": 31,
           "decisions": 114, "piece": 14, "field": 48, "inline": 15, "raw": 37, "reached from statement": 71,
           "productions without a decision": 38, "of those, beneath a field or raw": 31, "of those, with an upper-case name": 5,
           "of those, reached by no production": 2, "rows in UNIT_EDGES": 55,
           "edges in UNIT_EDGES": 96, "piece kinds": 21, "piece kinds with no production": 3,
           "derivations asserted in tests/snap.rs": 12, "productions required by tests/drift.rs": 12}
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
    print("  %-40s %s%s" % (label, value, note))


# ---- the generated file of the editor's crate
def tables(gen):
    def block(name):
        return re.search(r"pub const %s:[^=]*=\s*&\[(.*?)\n\];" % name, gen, re.S).group(1)
    nts = re.findall(r'"([^"]+)",', block("NONTERMINALS"))
    unit = {a: re.findall(r'"([^"]+)"', b) for a, b in re.findall(r'\("([^"]+)", &\[([^\]]*)\]\),', block("UNIT_EDGES"))}
    cov = dict(re.findall(r'\("([^"]+)", "([^"]+)"\),', block("COVERAGE")))
    return nts, unit, cov


def kinds(gen):
    """The piece kinds and the production each stands for ("" for none), from PieceKind::nonterminal."""
    body = gen.split("pub fn nonterminal", 1)[1].split("pub fn category", 1)[0]
    return re.findall(r'PieceKind::(\w+) => "([^"]*)",', body)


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


def beneath(rules, cov):
    """Every production that some `field` or `raw` production refers to, directly or through others."""
    refs = {}
    for n, node in rules.items():
        refs[n] = []
        refs_of(node, refs[n])
    under, todo = set(), [n for n, c in cov.items() if c in ("field", "raw") and n in rules]
    while todo:
        for y in refs[todo.pop()]:
            if y in rules and y not in under:
                under.add(y)
                todo.append(y)
    return under


def drift(text, gen, decided=None):
    rules = read_grammar(text)
    nts, unit, cov = tables(gen)
    cov.update(decided or {})
    problems = ["`%s` is reachable from `statement` and has no decision" % n for n in sorted(reached(rules, cov)) if n not in cov]
    problems += ["the decision table names `%s`, which the grammar no longer has" % n for n in cov if n not in rules]
    same = list(rules) == nts and unit_edges(rules) == unit
    return problems, same


def fetch(name, args):
    rel = FILES[name]
    try:
        if args.dir:
            return open("%s/%s" % (args.dir.rstrip("/"), rel), encoding="utf-8").read()
        req = urllib.request.Request(RAW % (args.ref, rel), headers={"User-Agent": "book-example/1.0"})
        return urllib.request.urlopen(req, timeout=60).read().decode("utf-8")
    except Exception as e:  # a missing file at an older ref, or no network
        print("  (could not read %s: %s)" % (rel, e))
        return None


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--ref", default=MERGE, help="commit or branch of stackdump/beatscript to read (default: the merge commit)")
    ap.add_argument("--dir", help="the root of a local checkout of the repository, read instead of the network")
    a = ap.parse_args()
    where = a.dir or "stackdump/beatscript@" + a.ref
    print("Reading %s" % where)
    text = fetch("grammar", a)
    if text is None:
        sys.exit("the grammar is needed")
    rules = read_grammar(text)
    edges = unit_edges(rules)

    print("\nThe grammar as a graph (%s)" % FILES["grammar"])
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

    gen = fetch("generated", a)
    if gen is None:
        print("\nWithout the generated tables the cut counts and the drift table cannot be shown.")
        return
    nts, unit, cov = tables(gen)
    cls = Counter("piece" if c.startswith("piece:") else c for c in cov.values())
    seen = reached(rules, cov)
    undecided = [n for n in rules if n not in cov]
    under = beneath(rules, cov)
    upper = [n for n in undecided if is_token_class(n)]
    lower = [n for n in undecided if not is_token_class(n)]
    low_under = [n for n in lower if n in under]
    unreached = [n for n in lower if n not in under]
    print("\nThe cut, from %s" % FILES["generated"])
    say("decisions", len(cov))
    for k in ("piece", "field", "inline", "raw"):
        say(k, cls[k])
    print("  pieces: " + ", ".join(n for n, c in cov.items() if c.startswith("piece:")))
    say("reached from statement", len(seen))
    print("  of those, without a decision: %s" % (sorted(n for n in seen if n not in cov) or "none"))
    say("productions without a decision", len(undecided))
    say("of those, beneath a field or raw", len(low_under))
    say("of those, with an upper-case name", len(upper))
    print("    (%s: the generator takes an upper-case name for a token class and never walks into it)" % ", ".join(upper))
    say("of those, reached by no production", len(unreached))
    print("    (%s: nothing refers to the first, and only the first refers to the second)" % ", ".join(unreached))
    say("rows in UNIT_EDGES", len(unit))
    say("edges in UNIT_EDGES", sum(len(v) for v in unit.values()))
    print("  generated tables equal the ones recomputed from the grammar: %s" % (list(rules) == nts and edges == unit))
    ks = kinds(gen)
    say("piece kinds", len(ks))
    say("piece kinds with no production", sum(1 for _, nt in ks if not nt))
    print("  every piece kind with a production names one the grammar has: %s" % all(nt in rules for _, nt in ks if nt))

    snap, dr = fetch("snap", a), fetch("drift", a)
    print("\nThe tests' own assertions, replayed against the closure computed here")
    if snap:
        asserts = re.findall(r'assert!\((!?)snap::derives\("([^"]+)", "([^"]+)"\)', snap)
        bad = [(s, p) for neg, s, p in asserts if derives(edges, s, p) == bool(neg)]
        say("derivations asserted in tests/snap.rs", len(asserts))
        print("  disagreements with the closure: %s" % (bad or "none"))
    if dr:
        names = re.findall(r'"([^"]+)"', re.search(r"for n in \[([^\]]*)\]", dr).group(1))
        say("productions required by tests/drift.rs", len(names))
        print("  not reached from statement: %s" % ([n for n in names if n not in seen] or "none"))

    print("\nThe drift table: no edit, then four edits to a scratch copy of the grammar text (the Rust drift test is not run here)")
    shout = re.sub(r"(statement\s*=[^;]*?)\s*;", r"\1 | shout ;", text, count=1) + '\nshout = "shout" INT ;\n'
    edited = re.sub(r"(pitem\s+= part)(\s)", r"\1 | param\2", text, count=1)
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
    if edited != text:
        e2 = unit_edges(read_grammar(edited))
        print("  with `pitem` -> param, the unit edges of pitem go from %s to %s, and a slot typed pitem would also take: %s"
              % (edges.get("pitem"), e2.get("pitem"), ", ".join(sorted(closure(e2, "pitem") - closure(edges, "pitem")))))


if __name__ == "__main__":
    main()
