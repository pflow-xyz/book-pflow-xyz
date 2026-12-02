#!/usr/bin/env python3
"""pflow2lean: turn pflow.xyz JSON-LD models into a Lean module of `LNet`s.

The Lean net is generated from the same file pflow seals and analyses, so it
is not a hand copy.  Usage (from proofs/):

    python3 tools/pflow2lean.py                  # regenerate every target below
    python3 tools/pflow2lean.py --check          # fail if a generated file drifted

Each target writes one module.  All models of a target share one label type
`Act` (the union of their transition ids), so they can be compared by
bisimilarity and by `FNet.canon`.

What the export keeps, and what it drops (the honest scope of "same model"):

* kept: places, transitions, arc weights (colour 0), the initial marking
  (colour 0), and each transition's id as its observable label;
* dropped: layout (`x`, `y`, `offset`), capacities, and the author block.
  Capacities are dropped because `LNet` has none.  The Lean module proves the
  net 1-safe without them, so on these nets a capacity of 1 never binds.
* refused: inhibitor arcs, more than one token colour, arcs between two places
  or two transitions.  `LNet` cannot express them, and silently dropping them
  would change the net.

The CID recorded in each module is the one pflow's own sealer computes for the
file (pflow-xyz `internal/seal`, run as `go run ./cmd/cidprobe` in a pflow-xyz
checkout; set PFLOW_XYZ, default: a pflow-xyz checkout beside the book repo).  Lean
does not recompute it: SHA-256 and RDF canonicalisation are not formalised.

The exporter also explores each model's reachable markings (a plain BFS) and
emits, for each one, a firing path from the initial marking and a path back.
Lean trusts none of this: it checks that the list is closed under firing (so it
covers every reachable marking) and replays every path in the kernel.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections import deque
from pathlib import Path

PROOFS = Path(__file__).resolve().parent.parent

# Targets: (output module, Lean namespace, [(model name, model file)]).
TARGETS = [
    (
        "PflowProofs/Examples/Mutex.lean",
        "Pflow.Examples.Mutex",
        [
            ("Spec", "examples/mutex.jsonld"),
            ("Renamed", "examples/mutex-renamed.jsonld"),
            ("NoLock", "examples/mutex-nolock.jsonld"),
        ],
    ),
]

LEAN_KEYWORDS = {
    "def", "theorem", "fun", "match", "with", "end", "namespace", "open", "in",
    "let", "have", "show", "from", "by", "do", "then", "else", "if", "where",
    "structure", "inductive", "class", "instance", "at", "Type", "Prop", "Sort",
}


def ident(name: str) -> str:
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name) and name not in LEAN_KEYWORDS:
        return name
    if "«" in name or "»" in name:
        raise SystemExit(f"cannot name {name!r} in Lean")
    return f"«{name}»"


class Model:
    def __init__(self, name: str, rel: str):
        self.name = name
        self.rel = rel
        doc = json.loads((PROOFS / rel).read_text())
        if doc.get("@context") != "https://pflow.xyz/schema":
            raise SystemExit(f"{rel}: not a pflow.xyz model")
        tokens = doc.get("token", ["https://pflow.xyz/tokens/black"])
        if len(tokens) != 1:
            raise SystemExit(f"{rel}: {len(tokens)} token colours; only one is supported")
        self.places = list(doc["places"].keys())
        self.transitions = list(doc["transitions"].keys())
        self.initial = {p: int((v.get("initial") or [0])[0] or 0) for p, v in doc["places"].items()}
        self.pre = {t: {} for t in self.transitions}
        self.post = {t: {} for t in self.transitions}
        for a in doc["arcs"]:
            if a.get("inhibitTransition"):
                raise SystemExit(f"{rel}: inhibitor arc {a['source']}->{a['target']} has no LNet form")
            w = int((a.get("weight") or [1])[0] or 0)
            s, t = a["source"], a["target"]
            if s in self.places and t in self.pre:
                self.pre[t][s] = self.pre[t].get(s, 0) + w
            elif s in self.pre and t in self.places:
                self.post[s][t] = self.post[s].get(t, 0) + w
            else:
                raise SystemExit(f"{rel}: arc {s}->{t} does not join a place and a transition")
        self.cid = None

    # --- semantics, for the candidate lists only -----------------------------
    def m0(self):
        return tuple(self.initial[p] for p in self.places)

    def fire(self, m, t):
        idx = {p: i for i, p in enumerate(self.places)}
        if any(m[idx[p]] < w for p, w in self.pre[t].items()):
            return None
        out = list(m)
        for p, w in self.pre[t].items():
            out[idx[p]] -= w
        for p, w in self.post[t].items():
            out[idx[p]] += w
        return tuple(out)

    def explore(self, limit=10000):
        start = self.m0()
        parent = {start: None}
        order = [start]
        edges = []
        q = deque([start])
        while q:
            m = q.popleft()
            for t in self.transitions:
                n = self.fire(m, t)
                if n is None:
                    continue
                edges.append((m, t, n))
                if n not in parent:
                    parent[n] = (m, t)
                    order.append(n)
                    q.append(n)
                    if len(order) > limit:
                        raise SystemExit(f"{self.rel}: more than {limit} reachable markings")
        fwd = {}
        for m in order:
            path, x = [], m
            while parent[x] is not None:
                x, t = parent[x]
                path.append(t)
            fwd[m] = path[::-1]
        # paths back to the initial marking (BFS on reversed edges)
        back = {start: []}
        q = deque([start])
        while q:
            n = q.popleft()
            for (m, t, n2) in edges:
                if n2 == n and m not in back:
                    back[m] = [t] + back[n]
                    q.append(m)
        return order, fwd, back


def seal_cids(models: list[Model]) -> None:
    root = Path(os.environ.get("PFLOW_XYZ", PROOFS.parent.parent / "pflow-xyz"))
    if not (root / "cmd" / "cidprobe").is_dir():
        raise SystemExit(
            f"pflow-xyz checkout with cmd/cidprobe not found at {root}; set PFLOW_XYZ")
    paths = [str(PROOFS / m.rel) for m in models]
    out = subprocess.run(["go", "run", "./cmd/cidprobe", *paths], cwd=root,
                         check=True, capture_output=True, text=True).stdout
    found = {}
    for line in out.splitlines():
        cid, _, path = line.partition("\t")
        if "ERROR" in cid or not path:
            raise SystemExit(f"cidprobe: {line}")
        found[path] = cid
    for m in models:
        m.cid = found[str(PROOFS / m.rel)]


def marking_fun(m: Model, mk) -> str:
    arms = " ".join(f"| .{ident(p)} => {v}" for p, v in zip(m.places, mk))
    return f"(fun {arms} : P → Nat)"


def emit(module: str, ns: str, models: list[Model]) -> str:
    acts = sorted({t for m in models for t in m.transitions})
    L = []
    w = L.append
    w("/-")
    w("GENERATED by proofs/tools/pflow2lean.py: do not edit by hand.")
    w("Regenerate with `python3 tools/pflow2lean.py` from proofs/; `--check` fails on drift.")
    w("-/")
    w("import PflowProofs.Examples.Finite")
    w("")
    w("/-!")
    w(f"# Generated nets: {', '.join(m.rel for m in models)}")
    w("")
    w("Each model below is the pflow.xyz JSON-LD file named in its docstring, read")
    w("as a layer-1 `LNet` (places, transitions, arc weights, initial marking; the")
    w("transition id is the label).  Layout and capacities are dropped; inhibitor")
    w("arcs and extra colours would be refused.  `cid` is the CID pflow's sealer")
    w("(pflow-xyz `internal/seal`) gives the file; Lean does not recompute it.")
    w("")
    w("`witnesses` lists the exporter's candidate reachable markings, each with a")
    w("firing path from `m0` and a path back.  Nothing here is trusted: the theorems")
    w("in `PflowProofs/Examples/Elementary.lean` check the list is closed under")
    w("firing and replay every path in the kernel.")
    w("-/")
    w("")
    w(f"namespace {ns}")
    w("")
    w("open Pflow.Tense Pflow.Examples")
    w("")
    w("/-- The observable labels: the union of the models' transition ids. -/")
    w("inductive Act where")
    for a in acts:
        w(f"  | {ident(a)}")
    w("  deriving DecidableEq, Repr")
    w("")
    w("/-- An injective code of labels into `Nat` (for `FNet.canon`). -/")
    w("def Act.code : Act → Nat")
    for i, a in enumerate(acts):
        w(f"  | .{ident(a)} => {i}")
    w("")
    w("theorem Act.code_inj : ∀ a b, Act.code a = Act.code b → a = b := by")
    w("  intro a b; cases a <;> cases b <;> intro h <;> first | rfl | exact absurd h (by decide)")
    for m in models:
        order, fwd, back = m.explore()
        missing = [mk for mk in order if mk not in back]
        w("")
        w(f"/-! ## `{m.name}`: `{m.rel}` -/")
        w("")
        w(f"namespace {m.name}")
        w("")
        w("inductive P where")
        for p in m.places:
            w(f"  | {ident(p)}")
        w("  deriving DecidableEq, Repr")
        w("")
        w("inductive T where")
        for t in m.transitions:
            w(f"  | {ident(t)}")
        w("  deriving DecidableEq, Repr")
        w("")
        w(f"/-- The net of `{m.rel}` (reducible, so instances on `P` and `T` apply to `net.P`, `net.T`). -/")
        w("@[reducible] def net : LNet Act where")
        w("  P := P")
        w("  T := T")
        for field, arcs in (("pre", m.pre), ("post", m.post)):
            w(f"  {field} t p := match t, p with")
            for t in m.transitions:
                for p in m.places:
                    if arcs[t].get(p):
                        w(f"    | .{ident(t)}, .{ident(p)} => {arcs[t][p]}")
            w("    | _, _ => 0")
        w("  label")
        for t in m.transitions:
            w(f"    | .{ident(t)} => .{ident(t)}")
        w("")
        w("/-- The initial marking. -/")
        w(f"def m0 : P → Nat := {marking_fun(m, m.m0())}")
        w("")
        w("/-- Every place, in the file's order. -/")
        w("def Ps : List P := [" + ", ".join(f".{ident(p)}" for p in m.places) + "]")
        w("/-- Every transition, in the file's order. -/")
        w("def Ts : List T := [" + ", ".join(f".{ident(t)}" for t in m.transitions) + "]")
        w("")
        w("theorem Ps_complete : ∀ p, p ∈ Ps := by intro p; cases p <;> decide")
        w("theorem Ts_complete : ∀ t, t ∈ Ts := by intro t; cases t <;> decide")
        w("theorem Ps_nodup : Ps.Nodup := by decide")
        w("theorem Ts_nodup : Ts.Nodup := by decide")
        w("")
        w(f"/-- pflow's CID of `{m.rel}` (pflow-xyz `internal/seal`). -/")
        w(f'def cid : String := "{m.cid}"')
        w("")
        w(f"/-- Candidate reachable markings ({len(order)}), the first being `m0`: each with a")
        w("path from `m0` and, where the exporter found one, a path back to `m0`.")
        w("As sets of marked places:")
        for mk in order:
            s = ", ".join(p for p, v in zip(m.places, mk) if v)
            w(f"`{{{s}}}`" + ("" if all(v <= 1 for v in mk) else " (not 1-safe)") + ";")
        w("-/")
        w("def witnesses : List ((P → Nat) × List T × Option (List T)) := [")
        rows = []
        for mk in order:
            mf = "m0" if mk == m.m0() else marking_fun(m, mk)
            f = "[" + ", ".join(f".{ident(t)}" for t in fwd[mk]) + "]"
            b = ("some [" + ", ".join(f".{ident(t)}" for t in back[mk]) + "]") if mk in back else "none"
            rows.append(f"  ({mf}, {f}, {b})")
        w(",\n".join(rows) + "]")
        w("")
        w("/-- The candidate list of reachable markings. -/")
        w("def reach : List (P → Nat) := witnesses.map (·.1)")
        w("")
        w(f"end {m.name}")
        if missing:
            print(f"note: {m.rel}: {len(missing)} markings cannot return to m0", file=sys.stderr)
    w("")
    w(f"end {ns}")
    return "\n".join(L) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--check", action="store_true", help="fail if a generated file differs")
    args = ap.parse_args()
    bad = 0
    for module, ns, specs in TARGETS:
        models = [Model(n, r) for n, r in specs]
        seal_cids(models)
        text = emit(module, ns, models)
        out = PROOFS / module
        if args.check:
            if not out.exists() or out.read_text() != text:
                print(f"DRIFT: {module} is not what tools/pflow2lean.py generates", file=sys.stderr)
                bad = 1
            else:
                print(f"ok: {module}")
        else:
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(text)
            print(f"wrote {module}")
    return bad


if __name__ == "__main__":
    sys.exit(main())
