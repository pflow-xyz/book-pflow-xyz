#!/usr/bin/env python3
"""Regenerate outline.md and the chapter entries of llms.txt from the chapters.

Every chapter's `**Learning objective**:` line is the one source for how the
chapter is described: seo-postprocess.py turns it into the page description,
and this script copies it into outline.md and into llms.txt. The "Try it"
section of llms.txt lists the nets the chapters link (trylinks.py). Nothing else in
those two files is generated: llms.txt keeps its hand-written head (before
"## Front matter") and its Related section (from "## Related"). Chapters
without an objective (the preface and the appendices) use the descriptions in
FALLBACK below.

    python3 genindex.py          # rewrite outline.md and llms.txt in place
    python3 genindex.py --check  # exit 1 if either file would change

TestIndexesCarryObjectives (links_test.go's neighbour, index_test.go) holds the
same rule in the build: it fails when an objective is missing from either file.
"""
import re
import sys
import textwrap
import pathlib

import trylinks

ROOT = pathlib.Path(__file__).resolve().parent
BASE = "https://book.pflow.xyz"
FALLBACK = {
    "preface.md": "what the book is for (models you can check and music you can play, on one foundation), two readers with a reading track each, the five ideas under both, and what the book claims and does not",
    "appendix-a-solver-reference.md": "solver methods, tolerances and presets in go-pflow, and how adaptive stepping fails quietly",
    "appendix-b-token-grammar.md": "the token-language grammar, its defaults and traps, and a grammar that is a copy set against one that is a source",
    "appendix-c-json-schema.md": "the metamodel JSON: places, transitions, arcs, constraints, views, parameters, identity and change",
    "appendix-d-glossary.md": "definitions from arc to zero-knowledge proof, including BeatScript, content-ID and grammar vocabulary",
    "appendix-e-categorical-foundations.md": "the structure the book stands on, what composition keeps and loses, the evidence for the composition claim, and the shapes BeatScript shares with it",
}


def plain(s):
    """The same normalisation index_test.go applies before it compares."""
    s = re.sub(r"[`*]", "", s)
    s = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", s)
    return re.sub(r"\s+", " ", s).strip()


def entries():
    out, part = [], None
    for line in (ROOT / "chapters" / "SUMMARY.md").read_text().split("\n"):
        m = re.match(r"^#\s+(.+?)\s*$", line)
        if m and m.group(1) != "Summary":
            part = m.group(1)
            continue
        if line.strip() == "---":
            part = "Appendices"
            continue
        m = re.match(r"^\s*(?:-\s*)?\[([^\]]+)\]\(([^)]+\.md)\)\s*$", line)
        if m:
            out.append((part or "Front matter", m.group(1), m.group(2)))
    return out


def info(fn):
    text = (ROOT / "chapters" / fn).read_text()
    obj = re.search(r"^\*\*Learning objective\*\*:\s*(.+)$", text, re.M)
    h2 = [re.sub(r"`", "", h).strip() for h in re.findall(r"^## (.+)$", text, re.M)]
    return (plain(obj.group(1)) if obj else FALLBACK.get(fn, "")), h2


def wrap(s):
    return textwrap.fill(s, width=78, initial_indent="  ", subsequent_indent="  ",
                         break_on_hyphens=False, break_long_words=False)


def build():
    ents = entries()
    llms, outline, cur = [], [], None
    outline += [
        "# Petri Nets as a Universal Abstraction",
        "## A Practitioner's Guide to Modeling with pflow",
        "",
        "This is the master table of contents. `genindex.py` generates it from `chapters/SUMMARY.md`, each chapter's `**Learning objective**:` line and its second-level headings, and the build's test fails when it departs from a chapter's objective. Chapter numbers are the positions in `SUMMARY.md` and match the file names; `REFOCUS-2026-12.md` says what changed in the December 2026 refocus and why.",
        "",
    ]
    for part, title, fn in ents:
        desc, h2 = info(fn)
        if part != cur:
            llms += ["", f"## {part}", ""]
            outline += ["---", "", f"## {part}", ""]
            cur = part
        llms += [f"- [{title}]({BASE}/{fn[:-3]}.html):", wrap(desc)]
        num = re.match(r"ch(\d+)-", fn)
        lab = f"Chapter {int(num.group(1))}: " if num else (
            "Appendix " + fn.split("-")[1].upper() + ": " if fn.startswith("appendix-") else "")
        outline += [f"### {lab}{title}", "", f"**Learning objective**: {desc}", ""]
        if h2:
            outline += ["Sections:"] + [f"- {h}" for h in h2] + [""]
    llms += ["", "## Try it", "", "Small nets on pflow.xyz, each with the terms it shows and the chapters that work through them.", ""]
    for link, said in trylinks.llms_section():
        llms += [f"- {link}:", wrap(said)] if said else [f"- {link}"]
    return "\n".join(llms) + "\n", "\n".join(outline)


def main():
    check = "--check" in sys.argv
    body, outline = build()
    p = ROOT / "llms.txt"
    t = p.read_text()
    i, j = t.index("\n## Front matter\n"), t.index("\n## Related\n")
    new_llms = t[:i] + body + t[j:]
    new = {"llms.txt": new_llms, "outline.md": outline}
    stale = [n for n, s in new.items() if (ROOT / n).read_text() != s]
    if check:
        if stale:
            print("out of date:", ", ".join(stale), "(run python3 genindex.py)")
            sys.exit(1)
        return
    for n, s in new.items():
        (ROOT / n).write_text(s)
    print("wrote", ", ".join(new))


if __name__ == "__main__":
    main()
