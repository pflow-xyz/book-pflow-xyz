#!/usr/bin/env python3
"""Export pflow.xyz JSON-LD models to a Lean module of `FinNet`s.

Usage:
    pflow2lean.py --out FILE [--provenance TEXT] [--bits --namespace NS] MODEL.jsonld [...]

Each MODEL.jsonld is a pflow.xyz net (`@context: https://pflow.xyz/schema`).
Next to it, MODEL.verify.json must hold `pflow verify --json` output for the
same model (go-pflow's analysis); the exporter copies its reachable-state
count and its P-invariants into the Lean file, where the kernel re-checks them.
`tools/gen-examples.sh` runs the whole pipeline (seal, verify, export).

The target is `PflowProofs/Examples/Finite.lean`'s `FinNet` over layer 1's
`LNet` (`PflowProofs/Tense/Net.lean`).  Only **elementary** nets are
accepted: one colour (no token vectors), no inhibitor arcs, arc weights of 1,
every place declared with capacity 1 or with no capacity (`[null]`, pflow's
"unbounded", which is exactly `LNet`'s semantics), initial markings 0 or 1.
A capacity of 1 is not part of `LNet`'s semantics; the generated file instead
proves that no reachable marking exceeds it (`one_safe_b`), which is what makes
the capacity declaration redundant and the net elementary.  Any other capacity,
an inhibitor arc, a weight other than 1 or a second colour is refused, never
dropped.

`--bits` emits each net as a `BitNet` (`PflowProofs/Examples/BitNet.lean`)
instead of a bare `FinNet`: markings as bit sets and a trie-backed search, for
nets whose reachable set is too large for `FinNet`'s list search (thousands of
states).  There 1-safety is not a separate check: a bit set is 1-safe by
construction, and `BitNet.closed` fails if any reachable firing would put a
second token on a place.  `--namespace NS` wraps the output in
`Pflow.Examples.NS`, so several generated files can be imported together.

If MODEL.auto.json exists next to a model (`{"auto": [prefix, ...]}`), the
transitions whose ids start with one of the prefixes are pflow's game-search
`auto` transitions ("fire as soon as they are enabled, before anyone
chooses"), and `--bits` also emits `XAuto`: the same net in which every other
transition may fire only when no auto transition is enabled.

The models' `label`s on transitions become one shared action alphabet `Act`,
so nets exported together can be compared (bisimilarity, isomorphism).

Standard library only.  Output is deterministic: same inputs, same bytes.
"""

import argparse
import json
import os
import re
import sys

LEAN_KEYWORDS = {
    "fun", "def", "theorem", "let", "in", "if", "then", "else", "match", "with",
    "do", "by", "at", "from", "have", "show", "end", "namespace", "open",
    "structure", "inductive", "where", "deriving", "instance", "class", "for",
    "return", "mut", "variable", "universe", "section", "example", "abbrev",
    "true", "false", "Type", "Prop", "Sort", "this", "import", "private",
}
IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


class ExportError(Exception):
    pass


def ident(name):
    """A Lean identifier for a model id: plain when it can be, «quoted» otherwise."""
    if IDENT.match(name) and name not in LEAN_KEYWORDS:
        return name
    if "«" in name or "»" in name:
        raise ExportError(f"id {name!r} cannot be quoted as a Lean identifier")
    return f"«{name}»"


def action_ident(label):
    """`enter A` -> `enterA`: words joined, first lowered, rest capitalised."""
    words = re.findall(r"[A-Za-z0-9]+", label)
    if not words:
        raise ExportError(f"transition label {label!r} has no letters or digits")
    head = words[0][0].lower() + words[0][1:]
    out = head + "".join(w[0].upper() + w[1:] for w in words[1:])
    if out[0].isdigit():
        out = "a" + out
    return ident(out)


def pascal(stem):
    return "".join(w[0].upper() + w[1:] for w in re.findall(r"[A-Za-z0-9]+", stem))


def scalar(v, what, default):
    """pflow stores weight/initial/capacity as one entry per colour."""
    if v is None:
        return default
    if not isinstance(v, list) or len(v) != 1 or not isinstance(v[0], int):
        raise ExportError(f"{what}: expected a one-colour list like [1], got {v!r}")
    return v[0]


def load_model(path):
    with open(path, encoding="utf-8") as f:
        doc = json.load(f)
    where = os.path.basename(path)
    if doc.get("@context") != "https://pflow.xyz/schema" or doc.get("@type") != "PetriNet":
        raise ExportError(f"{where}: not a pflow.xyz PetriNet document")
    cid = doc.get("@id")
    if not isinstance(cid, str) or not cid.startswith("z"):
        raise ExportError(f"{where}: needs its sealed CID as @id (gen-examples.sh checks it)")
    if len(doc.get("token") or []) > 1:
        raise ExportError(f"{where}: coloured tokens are not elementary")

    places = []
    for pid, p in doc.get("places", {}).items():
        init = scalar(p.get("initial"), f"{where}: place {pid} initial", 0)
        capv = p.get("capacity")
        cap = None if capv in (None, [None]) else scalar(capv, f"{where}: place {pid} capacity", None)
        if cap not in (None, 1):
            raise ExportError(f"{where}: place {pid} capacity {cap} is neither 1 nor unbounded (elementary)")
        if init not in (0, 1):
            raise ExportError(f"{where}: place {pid} initial {init} is not 0 or 1")
        places.append((pid, init))
    transitions = []
    for tid, t in doc.get("transitions", {}).items():
        transitions.append((tid, t.get("label", tid)))
    pids = {p for p, _ in places}
    tids = {t for t, _ in transitions}

    pre, post = {}, {}
    for a in doc.get("arcs", []):
        if a.get("inhibitTransition"):
            raise ExportError(f"{where}: inhibitor arc {a} is not elementary")
        w = scalar(a.get("weight"), f"{where}: arc {a.get('source')}->{a.get('target')} weight", 1)
        if w != 1:
            raise ExportError(f"{where}: arc weight {w} is not 1 (elementary)")
        s, t = a.get("source"), a.get("target")
        if s in pids and t in tids:
            key, table = (t, s), pre
        elif s in tids and t in pids:
            key, table = (s, t), post
        else:
            raise ExportError(f"{where}: arc {s}->{t} does not join a place and a transition")
        if key in table:
            raise ExportError(f"{where}: duplicate arc {s}->{t}")
        table[key] = w

    report_path = re.sub(r"\.jsonld$", "", path) + ".verify.json"
    try:
        with open(report_path, encoding="utf-8") as f:
            report = json.load(f)
    except FileNotFoundError:
        raise ExportError(f"{where}: missing {os.path.basename(report_path)} (run gen-examples.sh)")
    if report.get("truncated"):
        raise ExportError(f"{where}: pflow verify truncated its exploration")

    invariants = []
    for v in report.get("verdicts", []):
        if v.get("property", {}).get("kind") == "bounded" and v.get("status") == "proved":
            ev = v.get("evidence", "")
            if not ev.startswith("P-invariants: "):
                raise ExportError(f"{where}: cannot read P-invariants from {ev!r}")
            for clause in ev[len("P-invariants: "):].split("; "):
                invariants.append(parse_invariant(clause, pids, where))
    auto = []
    auto_path = re.sub(r"\.jsonld$", "", path) + ".auto.json"
    if os.path.exists(auto_path):
        with open(auto_path, encoding="utf-8") as f:
            prefixes = json.load(f).get("auto", [])
        for pre_ in prefixes:
            hits = [t for t, _ in transitions if t.startswith(pre_)]
            if not hits:
                raise ExportError(f"{where}: auto prefix {pre_!r} matches no transition")
        auto = [t for t, _ in transitions if any(t.startswith(x) for x in prefixes)]
    return {
        "path": path,
        "auto": auto,
        "name": pascal(re.sub(r"\.jsonld$", "", os.path.basename(path))),
        "cid": cid,
        "places": places,
        "transitions": transitions,
        "pre": pre,
        "post": post,
        "state_count": report.get("state_count"),
        "invariants": invariants,
        "verdicts": report.get("verdicts", []),
    }


def parse_invariant(clause, pids, where):
    """`critA + 2*lock - x == 1` -> ({critA: 1, lock: 2, x: -1}, 1)."""
    m = re.fullmatch(r"\s*(.+?)\s*==\s*(-?\d+)\s*", clause)
    if not m:
        raise ExportError(f"{where}: cannot parse invariant {clause!r}")
    lhs, const = m.group(1), int(m.group(2))
    weights = {}
    for sign, coef, name in re.findall(r"([+-]?)\s*(?:(\d+)\s*\*\s*)?([A-Za-z_][A-Za-z0-9_.\-]*)", lhs):
        if name not in pids:
            raise ExportError(f"{where}: invariant {clause!r} names unknown place {name}")
        c = int(coef) if coef else 1
        weights[name] = weights.get(name, 0) + (-c if sign == "-" else c)
    return weights, const


def emit(models, provenance):
    labels = []
    for m in models:
        for _, lab in m["transitions"]:
            if lab not in labels:
                labels.append(lab)
    acts = {}
    for lab in labels:
        a = action_ident(lab)
        if a in acts.values():
            raise ExportError(f"labels collide on action name {a}")
        acts[lab] = a

    out = []
    w = out.append
    w("-- Code generated by proofs/tools/pflow2lean.py; DO NOT EDIT.")
    w("-- Regenerate with proofs/tools/gen-examples.sh (it seals, verifies and exports).")
    w("import PflowProofs.Examples.Finite")
    w("")
    w("/-!")
    w("# Elementary nets exported from pflow.xyz models")
    w("")
    w("Each namespace below is one pflow.xyz JSON-LD model, exported to layer 1's")
    w("`LNet` and bundled as a `FinNet`.  The `cid` is the model's content ID as")
    w("pflow's sealer computes it (RDFC-1.0 + SHA-256, CIDv1), checked against the")
    w("model's `@id` when the file was generated.  The theorems here are the")
    w("per-model checks (`decide`, evaluated by the kernel); the general theorems")
    w("that give them meaning are in `Finite.lean`, and `Elementary.lean` applies")
    w("the library's results to these nets.")
    w("")
    w("Invariants and state counts are copied from `pflow verify --json`")
    w("(go-pflow's analysis); the kernel does not trust them and re-checks each.")
    if provenance:
        w("")
        for line in provenance.splitlines():
            w(line)
    w("-/")
    w("")
    w("namespace Pflow")
    w("namespace Examples")
    w("")
    w("open Tense")
    w("")
    w("/-- The transitions' labels across the exported models: the action alphabet. -/")
    w("inductive Act where")
    for lab in labels:
        w(f"  | {acts[lab]}")
    w("  deriving DecidableEq, Repr")
    w("")
    w("/-- An injective code of actions, for `FNet.canon`. -/")
    w("def Act.code : Act → Nat")
    for i, lab in enumerate(labels):
        w(f"  | .{acts[lab]} => {i}")
    w("")
    w("theorem Act.code_inj : ∀ a b, Act.code a = Act.code b → a = b := by")
    w("  intro a b; cases a <;> cases b <;> decide")
    w("")

    for m in models:
        P = [ident(p) for p, _ in m["places"]]
        T = [ident(t) for t, _ in m["transitions"]]
        pmap = {p: ident(p) for p, _ in m["places"]}
        tmap = {t: ident(t) for t, _ in m["transitions"]}
        nP = len(P)
        fuel = 2 ** nP + 1
        rel = "proofs/models/" + os.path.basename(m["path"])
        w(f"/-! ## `{rel}` -/")
        w("")
        w(f"namespace {m['name']}")
        w("")
        w(f"/-- The model's content ID (pflow seal, `@id` of `{rel}`). -/")
        w(f"def cid : String := \"{m['cid']}\"")
        w("")
        w("inductive P where")
        for p in P:
            w(f"  | {p}")
        w("  deriving DecidableEq, Repr")
        w("")
        w("inductive T where")
        for t in T:
            w(f"  | {t}")
        w("  deriving DecidableEq, Repr")
        w("")
        for tbl, nm, doc in ((m["pre"], "pre", "input"), (m["post"], "post", "output")):
            w(f"/-- {doc} arc weights -/")
            w(f"def {nm} : T → P → Nat")
            for (t, p), wt in sorted(tbl.items(), key=lambda kv: (T.index(tmap[kv[0][0]]), P.index(pmap[kv[0][1]]))):
                w(f"  | .{tmap[t]}, .{pmap[p]} => {wt}")
            w("  | _, _ => 0")
            w("")
        w("def label : T → Act")
        for t, lab in m["transitions"]:
            w(f"  | .{tmap[t]} => .{acts[lab]}")
        w("")
        w("def net : LNet Act := ⟨P, T, pre, post, label⟩")
        w("")
        w("/-- Places and transitions in the model's order. -/")
        w(f"def Ps : List P := [{', '.join('.' + p for p in P)}]")
        w(f"def Ts : List T := [{', '.join('.' + t for t in T)}]")
        w("")
        w("theorem hPs : ∀ p, p ∈ Ps := by intro p; cases p <;> decide")
        w("theorem hTs : ∀ t, t ∈ Ts := by intro t; cases t <;> decide")
        w("theorem Ps_nodup : Ps.Nodup := by decide")
        w("theorem Ts_nodup : Ts.Nodup := by decide")
        w("")
        w("/-- The initial marking. -/")
        w("def m0 : P → Nat")
        for (pid, init) in m["places"]:
            if init:
                w(f"  | .{pmap[pid]} => {init}")
        w("  | _ => 0")
        w("")
        w(f"/-- The model as a finite presented net (fuel `2^{nP} + 1` bounds the search). -/")
        w(f"def X : FinNet Act := ⟨net, Ps, Ts, hPs, hTs, m0, {fuel}⟩")
        w("")
        w("/-- The explored markings are closed under firing: they are the reachable set. -/")
        w("theorem closed : X.closed = true := by decide")
        if m["state_count"] is not None:
            w("")
            w(f"/-- `pflow verify` counted {m['state_count']} reachable states; so does the kernel. -/")
            w(f"theorem reach_length : X.reach.length = {m['state_count']} := by decide")
        w("")
        w("/-- Elementary: at most one token on any place of any reachable marking. -/")
        w("theorem one_safe_b : X.oneSafeB = true := by decide")
        w("")
        w("theorem weights01_b : X.weights01B = true := by decide")
        for i, (weights, const) in enumerate(m["invariants"], 1):
            expr = " + ".join(f"{c}·{p}" for p, c in weights.items())
            w("")
            w(f"/-- P-invariant from `pflow verify`: {expr} = {const}. -/")
            w(f"def inv{i} : P → Int")
            for p, c in weights.items():
                w(f"  | .{pmap[p]} => {c}")
            w("  | _ => 0")
            w("")
            w(f"/-- `yᵀC = 0` (structural), checked by the kernel. -/")
            w(f"theorem inv{i}_structural : IsInvariant Ps (net.toNet Ts) inv{i} :=\n  isInvariant_of_invB (by decide)")
            w("")
            w(f"theorem inv{i}_initial : net.wsum Ps inv{i} m0 = {const} := by decide")
        w("")
        w(f"end {m['name']}")
        w("")
    w("end Examples")
    w("end Pflow")
    return "\n".join(out) + "\n"


CHUNK = 128  # certificate entries per kernel check (the kernel's memory grows per declaration)


def certificate(m, idx, auto):
    """Breadth-first search on bit-set markings; returns {key: (depth, parent, t)}.

    `auto` lists transitions with priority: when one is enabled, only those may
    fire.  Refuses a firing that would put a second token on a place, since a
    bit set cannot hold it (the net is then not 1-safe)."""
    from collections import deque
    tids = [t for t, _ in m["transitions"]]
    pre = {t: 0 for t in tids}
    post = {t: 0 for t in tids}
    for (t, p) in m["pre"]:
        pre[t] |= 1 << idx[p]
    for (t, p) in m["post"]:
        post[t] |= 1 << idx[p]
    n0 = sum(1 << idx[p] for p, init in m["places"] if init)
    info = {n0: (0, n0, 0)}
    q = deque([n0])
    while q:
        n = q.popleft()
        en = [i for i, t in enumerate(tids) if n & pre[t] == pre[t]]
        if auto and any(tids[i] in auto for i in en):
            en = [i for i in en if tids[i] in auto]
        for i in en:
            t = tids[i]
            if (n ^ pre[t]) & post[t]:
                raise ExportError(f"{m['name']}: firing {t} puts a second token on a place (not 1-safe)")
            k = (n ^ pre[t]) | post[t]
            if k not in info:
                info[k] = (info[n][0] + 1, n, i)
                q.append(k)
    return n0, info


def emit_cert(w, info, width, xname, prefix):
    """Emit `info` as a balanced `Cert`, cut into chunks, with the checks."""
    keys = sorted(info)
    j = 0
    while (len(keys) + (1 << j) - 1) >> j > CHUNK:
        j += 1
    chunks = []

    def build(lo, hi, klo, khi, level):
        if lo >= hi:
            return ".tip"
        if level == j:
            name = f"{prefix}{len(chunks)}"
            chunks.append((name, klo, khi, None))
            i = len(chunks) - 1
            chunks[i] = (name, klo, khi, build(lo, hi, klo, khi, -1))
            return name
        mid = (lo + hi) // 2
        k = keys[mid]
        d, p, t = info[k]
        nxt = level + 1 if level >= 0 else -1
        return f"(.node {build(lo, mid, klo, k, nxt)} {k} {d} {p} {t} {build(mid + 1, hi, k + 1, khi, nxt)})"

    top = build(0, len(keys), 0, 2 ** width, 0)
    if j == 0:
        # one chunk: the whole tree
        chunks = [(f"{prefix}0", 0, 2 ** width, top)]
        top = f"{prefix}0"
    w(f"/-! ### The reachable set of `{xname}`, as a certificate ({len(keys)} markings, {len(chunks)} chunk(s)) -/")
    w("")
    for name, _, _, body in chunks:
        w(f"def {name} : Cert := {body}")
    w("")
    w(f"def {prefix}cert : Cert := {top}")
    return keys, chunks, j


def emit_cert_checks(w, xname, prefix, chunks, j, width):
    for i, (name, lo, hi, _) in enumerate(chunks):
        w(f"theorem {prefix}chunk{i} : Cert.check {xname}.nodeOK {lo} {hi} {name} = true := by decide +kernel")
    w("")
    w(f"theorem {prefix}top : Cert.checkTop {xname}.nodeOK {j} 0 {2 ** width} {xname}.cert = true := by")
    w("  decide +kernel")
    w("")
    w(f"theorem {prefix}cut : Cert.cut {j} 0 {2 ** width} {xname}.cert =")
    w("    [" + ", ".join(f"({lo}, {hi}, {name})" for name, lo, hi, _ in chunks) + "] := rfl")
    w("")
    w(f"theorem {prefix}n0_mem : ({xname}.cert.find {xname}.n0).isSome = true := by decide +kernel")
    w("")
    w(f"/-- The certificate checks (closure, parents, order), chunk by chunk:")
    w(f"`{xname}`'s reachable set is exactly its keys (`BitNet.reach_iff`). -/")
    w(f"theorem {prefix}certOK : {xname}.certOK = true := by")
    w(f"  have hc : Cert.check {xname}.nodeOK 0 (2 ^ {xname}.width) {xname}.cert = true :=")
    w(f"    Cert.check_of_cut {j} 0 _ _ {prefix}top (by")
    w(f"      show Cert.chunksOK {xname}.nodeOK (Cert.cut {j} 0 {2 ** width} {xname}.cert) = true")
    w(f"      rw [{prefix}cut]")
    w("      simp only [Cert.chunksOK, " + ", ".join(f"{prefix}chunk{i}" for i in range(len(chunks))) + ", Bool.and_self])")
    w(f"  simp only [BitNet.certOK, hc, {prefix}n0_mem, Bool.and_self]")


def emit_bits(models, provenance, namespace):
    """`--bits`: each model as a `BitNet` (bit-set markings, trie search)."""
    labels = []
    for m in models:
        for _, lab in m["transitions"]:
            if lab not in labels:
                labels.append(lab)
    acts = {}
    for lab in labels:
        a = action_ident(lab)
        if a in acts.values():
            raise ExportError(f"labels collide on action name {a}")
        acts[lab] = a

    out = []
    w = out.append
    w("-- Code generated by proofs/tools/pflow2lean.py --bits; DO NOT EDIT.")
    w("-- Regenerate with proofs/tools/gen-examples.sh (it seals, verifies and exports).")
    w("import PflowProofs.Examples.BitNet")
    w("")
    w("-- Check one declaration at a time: the kernel's memory is per declaration,")
    w("-- and parallel checks of the certificate chunks would add up.")
    w("set_option Elab.async false")
    w("")
    w("/-!")
    w("# 1-safe nets exported from pflow.xyz models, bit-encoded")
    w("")
    w("Each namespace below is one pflow.xyz JSON-LD model, exported to layer 1's")
    w("`LNet` and bundled as a `BitNet` (`BitNet.lean`): place `p` is bit `idx p`")
    w("of a marking, and each transition carries its input and output masks.  The")
    w("`cid` is the model's content ID as pflow's sealer computes it, checked")
    w("against the model's `@id` when the file was generated.")
    w("")
    w("`wf_b` checks that the masks are the net's `pre` and `post` and that `n0`")
    w("encodes `m0`.  The reachable set comes as a certificate (`Cert`) the exporter")
    w("computed: an ordered tree of markings, each with a parent and the transition")
    w("from it.  `certOK`, checked by the kernel chunk by chunk, says the set is closed")
    w("under every (contact-free) firing and that every entry is reached from its")
    w("parent; with `BitNet.reach_iff` the keys are then exactly the reachable")
    w("markings, so `reach_length` is their number.  The state count and the P-invariants are")
    w("copied from `pflow verify --json` (go-pflow's analysis); the kernel does not")
    w("trust them and re-checks each (`decide +kernel`: kernel evaluation, no")
    w("`native_decide`).")
    if provenance:
        w("")
        for line in provenance.splitlines():
            w(line)
    w("-/")
    w("")
    w("namespace Pflow")
    w("namespace Examples")
    w(f"namespace {namespace}")
    w("")
    w("open Tense")
    w("")
    w("/-- The transitions' labels across the exported models: the action alphabet. -/")
    w("inductive Act where")
    for lab in labels:
        w(f"  | {acts[lab]}")
    w("  deriving DecidableEq, Repr")
    w("")

    for m in models:
        P = [ident(p) for p, _ in m["places"]]
        T = [ident(t) for t, _ in m["transitions"]]
        pmap = {p: ident(p) for p, _ in m["places"]}
        tmap = {t: ident(t) for t, _ in m["transitions"]}
        idx = {p: i for i, (p, _) in enumerate(m["places"])}
        nP = len(P)
        rel = "proofs/models/" + os.path.basename(m["path"])
        w(f"/-! ## `{rel}` -/")
        w("")
        w(f"namespace {m['name']}")
        w("")
        w(f"/-- The model's content ID (pflow seal, `@id` of `{rel}`). -/")
        w(f"def cid : String := \"{m['cid']}\"")
        w("")
        w("inductive P where")
        for p in P:
            w(f"  | {p}")
        w("  deriving DecidableEq, Repr")
        w("")
        w("inductive T where")
        for t in T:
            w(f"  | {t}")
        w("  deriving DecidableEq, Repr")
        w("")
        for tbl, nm, doc in ((m["pre"], "pre", "input"), (m["post"], "post", "output")):
            w(f"/-- {doc} arc weights -/")
            w(f"def {nm} : T → P → Nat")
            for (t, p), wt in sorted(tbl.items(), key=lambda kv: (T.index(tmap[kv[0][0]]), P.index(pmap[kv[0][1]]))):
                w(f"  | .{tmap[t]}, .{pmap[p]} => {wt}")
            w("  | _, _ => 0")
            w("")
        w("def label : T → Act")
        for t, lab in m["transitions"]:
            w(f"  | .{tmap[t]} => .{acts[lab]}")
        w("")
        w("def net : LNet Act := ⟨P, T, pre, post, label⟩")
        w("")
        w("/-- Places and transitions in the model's order. -/")
        w(f"def Ps : List P := [{', '.join('.' + p for p in P)}]")
        w(f"def Ts : List T := [{', '.join('.' + t for t in T)}]")
        w("")
        w("theorem hPs : ∀ p, p ∈ Ps := by intro p; cases p <;> decide")
        w("theorem hTs : ∀ t, t ∈ Ts := by intro t; cases t <;> decide")
        w("")
        w("/-- The initial marking. -/")
        w("def m0 : P → Nat")
        for (pid, init) in m["places"]:
            if init:
                w(f"  | .{pmap[pid]} => {init}")
        w("  | _ => 0")
        w("")
        w("/-- Place `p` is bit `idx p`: its position in the model. -/")
        w("def idx : P → Nat")
        for pid, _ in m["places"]:
            w(f"  | .{pmap[pid]} => {idx[pid]}")
        w("")
        for tbl, nm, doc in ((m["pre"], "preM", "input"), (m["post"], "postM", "output")):
            w(f"/-- {doc} places as a bit mask -/")
            w(f"def {nm} : T → Nat")
            for t, _ in m["transitions"]:
                mask = sum(1 << idx[p] for (tt, p) in tbl if tt == t)
                w(f"  | .{tmap[t]} => {mask}")
            w("")
        n0, info = certificate(m, idx, [])
        w("/-- The initial marking as bits. -/")
        w(f"def n0 : Nat := {n0}")
        w("")
        keys, chunks, j = emit_cert(w, info, nP, "X", "c")
        w("")
        w(f"/-- The model as a bit-encoded net with its reachability certificate. -/")
        w("def X : BitNet Act :=")
        w("  { N := net, Ps := Ps, Ts := Ts, hPs := hPs, hTs := hTs, m0 := m0, fuel := 0,")
        w(f"    idx := idx, width := {nP}, preM := preM, postM := postM,")
        w("    pri := fun _ => [], n0 := n0, cert := ccert }")
        w("")
        w("/-- The masks are the net's arcs and `n0` is `m0`. -/")
        w("theorem wf_b : X.wf = true := by decide +kernel")
        w("")
        emit_cert_checks(w, "X", "c", chunks, j, nP)
        if m["state_count"] is not None:
            if m["state_count"] != len(keys):
                raise ExportError(f"{m['name']}: pflow verify counted {m['state_count']} states, the exporter {len(keys)}")
            w("")
            w(f"/-- `pflow verify` counted {m['state_count']} reachable states; so does the kernel. -/")
            w(f"theorem reach_length : X.reach.length = {m['state_count']} := by")
            w("  rw [BitNet.reach_length]; decide +kernel")
        for i, (weights, const) in enumerate(m["invariants"], 1):
            expr = " + ".join(f"{c}·{p}" for p, c in weights.items())
            w("")
            w(f"/-- P-invariant from `pflow verify`: {expr} = {const}. -/")
            w(f"def inv{i} : P → Int")
            for p, c in weights.items():
                w(f"  | .{pmap[p]} => {c}")
            w("  | _ => 0")
            w("")
            w(f"/-- `yᵀC = 0` (structural), checked by the kernel. -/")
            w(f"theorem inv{i}_structural : IsInvariant Ps (net.toNet Ts) inv{i} :=\n  isInvariant_of_invB (by decide +kernel)")
            w("")
            w(f"theorem inv{i}_initial : net.wsum Ps inv{i} m0 = {const} := by decide +kernel")
        if m["auto"]:
            w("")
            w("/-- pflow's game-search `auto` transitions (from the model's `.auto.json`):")
            w("they fire as soon as they are enabled, before anyone chooses. -/")
            w("def isAuto : T → Bool")
            for t in m["auto"]:
                w(f"  | .{tmap[t]} => true")
            w("  | _ => false")
            w("")
            w(f"def auto : List T := [{', '.join('.' + tmap[t] for t in m['auto'])}]")
            w("")
            w("/-- Every other transition gives way to the auto ones. -/")
            w("def priAuto (t : T) : List T := if isAuto t then [] else auto")
            w("")
            n0a, infoa = certificate(m, idx, set(m["auto"]))
            assert n0a == n0
            w("")
            keysa, chunksa, ja = emit_cert(w, infoa, nP, "XAuto", "a")
            w("")
            w("/-- The same net read as pflow's game search reads it: auto transitions first. -/")
            w("def XAuto : BitNet Act := { X with pri := priAuto, cert := acert }")
            w("")
            w("theorem XAuto_wf_b : XAuto.wf = true := by decide +kernel")
            w("")
            emit_cert_checks(w, "XAuto", "a", chunksa, ja, nP)
            w("")
            w(f"/-- {len(keysa)} reachable markings under the priority reading (the exporter's count;")
            w("`pflow verify` has no priority reading to compare with). -/")
            w(f"theorem XAuto_reach_length : XAuto.reach.length = {len(keysa)} := by")
            w("  rw [BitNet.reach_length]; decide +kernel")
        w("")
        w(f"end {m['name']}")
        w("")
    w(f"end {namespace}")
    w("end Examples")
    w("end Pflow")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--provenance", default="")
    ap.add_argument("--bits", action="store_true", help="emit BitNets (see module docstring)")
    ap.add_argument("--namespace", default="", help="wrap the output in Pflow.Examples.NAMESPACE")
    ap.add_argument("models", nargs="+")
    args = ap.parse_args()
    try:
        models = [load_model(p) for p in args.models]
        names = [m["name"] for m in models]
        if len(set(names)) != len(names):
            raise ExportError(f"model names collide: {names}")
        if args.bits:
            if not args.namespace:
                raise ExportError("--bits needs --namespace")
            text = emit_bits(models, args.provenance, args.namespace)
        else:
            if args.namespace or any(m["auto"] for m in models):
                raise ExportError("--namespace and .auto.json are for --bits only")
            text = emit(models, args.provenance)
    except ExportError as e:
        print(f"pflow2lean: {e}", file=sys.stderr)
        return 1
    with open(args.out, "w", encoding="utf-8") as f:
        f.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
