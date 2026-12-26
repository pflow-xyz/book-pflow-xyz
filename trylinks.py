#!/usr/bin/env python3
"""Write the "Try it" links of the chapters and the glossary (appendix D).

A Try it link opens a small net on pflow.xyz that shows what the text is about. Which net shows which term, and which
chapter works through it, is not decided here: the pflow ontology says it, and an engine holds each net to its term
before the ontology is released. This repo carries the triples it needs, cut from one release (tryit.nt, named by
tryit.lock), and this script writes the links from them. Nobody keeps a list of links.

    trylinks.py          rewrite the links in chapters/ from tryit.nt
    trylinks.py --check  exit 1 if a link would change, or tryit.nt is not the copy the lock names. Offline.
    trylinks.py sync     cut tryit.nt again from a release, then rewrite. ONTOLOGY= is a checkout of the ontology's
                         repository (default ../ontology-pflow-xyz), whose release/ is read.

After either of the writing forms run genindex.py: llms.txt lists the same nets.
"""
import hashlib
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent
COPY, LOCK = ROOT / "tryit.nt", ROOT / "tryit.lock"
GLOSSARY = "appendix-d-glossary.md"
SITE = "https://ontology.pflow.xyz/"
NS, SCHEMA = SITE + "ns#", "https://schema.org/"
LABEL = "http://www.w3.org/2004/02/skos/core#prefLabel"
NAME = "http://www.w3.org/2000/01/rdf-schema#label"
MOVED = "http://purl.org/dc/terms/isReplacedBy"
NET, DEFAULT, IN = NS + "exampleNet", NS + "defaultInstance", NS + "coveredInChapter"
TEACHES, POSITION, URL = SCHEMA + "teaches", SCHEMA + "position", SCHEMA + "url"
KEEP = {LABEL, NAME, MOVED, NET, DEFAULT, IN, TEACHES, POSITION, URL}
RUN = "https://pflow.xyz/?cid="
BEGIN = "<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->"
END = "<!-- /Try it -->"
TRIPLE = re.compile(r'^<([^>]+)> <([^>]+)> (?:<([^>]+)>|("(?:[^"\\]|\\.)*")\S*) \.$')


def sha(b):
    return hashlib.sha256(b).hexdigest()


def read(nt):
    graph = {}
    for line in nt.splitlines():
        m = TRIPLE.match(line)
        if m:
            value = m.group(3) if m.group(3) is not None else json.loads(m.group(4))
            graph.setdefault(m.group(1), {}).setdefault(m.group(2), []).append(value)
    return graph


def cut(nt):
    """The triples the links are made of: terms and parts with a net, the lessons, the nets and the chapters."""
    graph = read(nt)
    nets = {n for s in graph for p in (NET, DEFAULT) for n in graph[s].get(p, [])}
    keep = set()
    for s, props in graph.items():
        part = s.startswith((SITE + "term/", SITE + "part/")) and (NET in props or DEFAULT in props)
        if part or s in nets or s.startswith(SITE + "lesson/") or (s.startswith(SITE + "work/book/") and (POSITION in props or MOVED in props)):
            keep.add(s)
    rows = [line for line in nt.splitlines() if (m := TRIPLE.match(line)) and m.group(1) in keep and m.group(2) in KEEP]
    if not any(s.startswith(SITE + "term/") for s in keep) or not any(s.startswith(SITE + "work/book/") for s in keep):
        sys.exit("trylinks.py: this release gives no term a net, or has no chapters; it needs 0.8.0 or later")
    return "\n".join(sorted(set(rows))) + "\n"


def sync():
    repo = pathlib.Path(os.environ.get("ONTOLOGY", ROOT.parent / "ontology-pflow-xyz")) / "release"
    manifest = json.loads((repo / "manifest.json").read_text(encoding="utf-8"))
    nt = (repo / "ns.nt").read_bytes()
    if sha(nt) != manifest["files"]["ns.nt"]:
        sys.exit("trylinks.py: release/ns.nt is not the file release/manifest.json names")
    copy = cut(nt.decode("utf-8")).encode("utf-8")
    COPY.write_bytes(copy)
    LOCK.write_text(f"""# tryit.lock: the part of the pflow ontology's release that tryit.nt carries.
#
# DO NOT EDIT THE COPY. Change the ontology, release it, and run python3 trylinks.py sync.
# release_ns_nt_sha256 is the release's ns.nt, as https://ontology.pflow.xyz/release/manifest.json states it.
release {manifest["version"]}
release_ns_nt_sha256 {sha(nt)}
copy_sha256 {sha(copy)}
""", encoding="utf-8")


class Links:
    """What the copy says: for a term its net, for a chapter its nets and what each shows there."""

    def __init__(self, graph=None):
        g = self.g = graph if graph is not None else read(COPY.read_text(encoding="utf-8"))
        lessons = {}  # term -> the chapters of the lessons on it
        for s, props in g.items():
            for t in props.get(TEACHES, []):
                lessons.setdefault(t, []).extend(props.get(IN, []))
        self.pages = {}  # chapter number -> its file
        for s, props in g.items():
            if s.startswith(SITE + "work/book/") and POSITION in props and MOVED not in props:
                n = int(props[POSITION][0])
                if n in self.pages:
                    sys.exit(f"trylinks.py: two pages are chapter {n}")
                self.pages[n] = props[URL][0].rsplit("/", 1)[1][:-len(".html")] + ".md"
        self.terms, self.chapters = {}, {}
        for s in sorted(g):
            props = g[s]
            if not s.startswith((SITE + "term/", SITE + "part/")):
                continue
            nets = props.get(NET, []) + props.get(DEFAULT, [])
            for net in nets:
                if s.startswith(SITE + "term/"):
                    self.terms.setdefault(props[LABEL][0], []).append(net)
                # A term that names no chapter is worked through where its lesson says, as on its own page.
                for n in sorted({int(n) for n in props.get(IN) or lessons.get(s, [])}):
                    if n not in self.pages:
                        sys.exit(f"trylinks.py: {s} is in chapter {n}, which the book does not have")
                    # A part is its own net: naming it again after the link says nothing.
                    shows = self.chapters.setdefault(n, {}).setdefault(net, [])
                    if s.startswith(SITE + "term/"):
                        shows.append((props[LABEL][0], s))

    def name(self, net):
        return self.g[net][NAME][0]

    def link(self, net):
        return f"[{self.name(net)}]({RUN}{net.rsplit('/', 1)[1]})"

    def by_name(self, nets):
        return sorted(nets, key=lambda n: (self.name(n).lower(), n))

    def chapter_block(self, n):
        rows = []
        for net in self.by_name(self.chapters[n]):
            shows = ", ".join(f"[{label}]({iri})" for label, iri in sorted(self.chapters[n][net], key=lambda x: x[0].lower()))
            rows.append(f"> - {self.link(net)}" + (f": {shows}" if shows else ""))
        head = "> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows."
        return "\n".join([BEGIN, "", head, ">", *rows, "", END])


def with_block(text, block):
    """The chapter with its block at the end, or with none."""
    i = text.find(BEGIN)
    if i >= 0:
        j = text.index(END, i) + len(END)
        text = text[:i].rstrip("\n") + "\n" + text[j:].lstrip("\n")
    if block:
        text = text.rstrip("\n") + "\n\n" + block + "\n"
    return text


ENTRY = re.compile(r"^\*\*(.+?)\*\*\s*$")
TRY = re.compile(r"^  \*Try it:\* \[")


def with_terms(text, links):
    """The glossary with one Try it line under each entry that has a net."""
    lines, out, todo = text.split("\n"), [], dict(links.terms)
    lines = [l for i, l in enumerate(lines) if not (TRY.match(l) or (l == "" and i + 1 < len(lines) and TRY.match(lines[i + 1])))]
    at = None
    for l in lines + [""]:
        m = ENTRY.match(l)
        if m:
            at = re.sub(r"\s*\(.*\)$", "", m.group(1))
        elif l == "" and at in todo:
            nets = todo.pop(at)
            out += ["", "  *Try it:* " + ", ".join(links.link(n) for n in links.by_name(nets))]
            at = None
        out.append(l)
    if todo:
        sys.exit("trylinks.py: no glossary entry for " + ", ".join(sorted(todo)))
    return "\n".join(out[:-1])


def wanted(links):
    new = {}
    files = {p.name for p in (ROOT / "chapters").glob("ch[0-9]*.md")}
    for n, page in links.pages.items():
        if page not in files:
            sys.exit(f"trylinks.py: chapter {n} is {page} in the ontology and no file here; sync, or release the ontology again")
    number = {page: n for n, page in links.pages.items()}
    for name in sorted(files):
        n = number.get(name)
        text = (ROOT / "chapters" / name).read_text(encoding="utf-8")
        new[name] = (text, with_block(text, links.chapter_block(n) if n in links.chapters else None))
    text = (ROOT / "chapters" / GLOSSARY).read_text(encoding="utf-8")
    new[GLOSSARY] = (text, with_terms(text, links))
    return {k: b for k, (a, b) in new.items() if a != b}


def llms_section(links=None):
    """llms.txt's list, which genindex.py puts after the chapters: each net, what it shows and where it is worked through."""
    links = links or Links()
    shows, where = {}, {}
    for label, nets in links.terms.items():
        for net in nets:
            shows.setdefault(net, []).append(label)
    for n, nets in links.chapters.items():
        for net in nets:
            where.setdefault(net, []).append(n)
    out = []
    for net in links.by_name(set(shows) | set(where)):
        chapters = sorted(where.get(net, []))
        said = [", ".join(sorted(shows.get(net, []), key=str.lower)),
                ("Chapter " if len(chapters) == 1 else "Chapters ") + ", ".join(map(str, chapters)) if chapters else ""]
        out.append((links.link(net), "; ".join(s for s in said if s)))
    return out


def main(args):
    if args not in ([], ["--check"], ["sync"]):
        sys.exit(__doc__)
    if args == ["sync"]:
        sync()
    want = dict(l.split(None, 1) for l in LOCK.read_text(encoding="utf-8").splitlines() if l and l[0] != "#")["copy_sha256"].strip()
    if sha(COPY.read_bytes()) != want:
        sys.exit("tryit.nt is not the copy tryit.lock names. Do not edit it: change the ontology, then python3 trylinks.py sync")
    stale = wanted(Links())
    if args == ["--check"]:
        if stale:
            sys.exit("out of date: " + ", ".join(sorted(stale)) + " (run python3 trylinks.py, then python3 genindex.py)")
        return
    for name, text in stale.items():
        (ROOT / "chapters" / name).write_text(text, encoding="utf-8")
    print("wrote", ", ".join(sorted(stale)) or "nothing")


if __name__ == "__main__":
    main(sys.argv[1:])
