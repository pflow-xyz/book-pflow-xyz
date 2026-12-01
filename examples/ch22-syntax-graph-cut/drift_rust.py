#!/usr/bin/env python3
"""Run the Blocks crate's real drift test (tests/drift.rs) against five edits of the grammar, and print what it says.

unit_edges.py runs a Python port of the drift logic. This runs the Rust test itself, on edited copies of two files.
It needs cargo, and a source tree of github.com/stackdump/beatscript. Use a throwaway copy of the merge commit named
in unit_edges.py, never a checkout you work in: the script rewrites two files of the tree you give it and puts them
back afterwards (even when a run fails), but a crash of the script itself could leave the edit in place.

    mkdir scratch && cd scratch
    curl -L https://codeload.github.com/stackdump/beatscript/tar.gz/ca639795270d6a73f3cd1126cde6bffea332d606 | tar xz --strip-components=1
    python3 /path/to/drift_rust.py .

The files it edits are crates/djlive/grammar.ebnf (the grammar) and crates/beatscript-blocks/src/codegen.rs (the
hand-written decision table). Each edit makes cargo rebuild djlive and what depends on it, about a minute or two on a
laptop; the first run also fetches the dependencies. Standard library only.
"""
import re
import subprocess
import sys

root = (sys.argv[1] if len(sys.argv) > 1 else ".").rstrip("/")
GRAMMAR = root + "/crates/djlive/grammar.ebnf"
CODEGEN = root + "/crates/beatscript-blocks/src/codegen.rs"
grammar = open(GRAMMAR, encoding="utf-8").read()
codegen = open(CODEGEN, encoding="utf-8").read()

shout = re.sub(r"(statement\s*=[^;]*?)\s*;", r"\1 | shout ;", grammar, count=1) + '\nshout = "shout" INT ;\n'
finish = re.sub(r"\bend(\s+=)", r"finish\1", grammar, count=1).replace("| end |", "| finish |")
pitem = re.sub(r"(pitem\s+= part)(\s)", r"\1 | param\2", grammar, count=1)
shout_raw = codegen.replace('    ("mix", Class::Raw),\n];', '    ("mix", Class::Raw),\n    ("shout", Class::Raw),\n];', 1)
for before, after in ((grammar, shout), (grammar, finish), (grammar, pitem), (codegen, shout_raw)):
    if before == after:
        sys.exit("an edit did not apply: the text of the files has moved from what this script expects")

trials = [("no edit", grammar, codegen),
          ("a new statement `shout = \"shout\" INT ;`, listed under `statement`", shout, codegen),
          ("the same, plus one line for `shout` as raw in COVERAGE", shout, shout_raw),
          ("`end` renamed `finish`", finish, codegen),
          ("`pitem` gains the alternative `param`", pitem, codegen)]
try:
    for label, g, c in trials:
        open(GRAMMAR, "w", encoding="utf-8").write(g)
        open(CODEGEN, "w", encoding="utf-8").write(c)
        p = subprocess.run(["cargo", "test", "-p", "beatscript-blocks", "--test", "drift"], cwd=root,
                           capture_output=True, text=True)
        out = p.stdout + p.stderr
        print(label)
        for name, verdict in sorted(re.findall(r"^test (\S+) \.\.\. (ok|FAILED)", out, re.M)):
            print("   %-8s %s" % (verdict, name))
        # the message each failing test printed, once
        for msg in dict.fromkeys(m.strip() for m in re.findall(r"^---- \S+ stdout ----\n(?:\n)?thread [^\n]*\n(.*?)\n(?:\n|note:)", out, re.M | re.S)):
            for line in msg.splitlines():
                print("       " + line)
        if p.returncode not in (0, 101):
            print("   cargo exited %d:\n%s" % (p.returncode, out[-1500:]))
finally:
    open(GRAMMAR, "w", encoding="utf-8").write(grammar)
    open(CODEGEN, "w", encoding="utf-8").write(codegen)
