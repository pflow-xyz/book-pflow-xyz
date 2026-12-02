# proofs/ — Lean 4 proofs for the book

Core Lean 4 only (pinned in `lean-toolchain`, currently `v4.33.0`). **No
mathlib, no Std/Batteries** — every lemma is proved from the core library.

## Build

```bash
cd proofs
~/.elan/bin/lake build        # expect: "Build completed successfully"
grep -rn sorry PflowProofs/    # expect: no output
```

## `PflowProofs/InvariantLift.lean` — P-invariants lift across pushout along places

This is roadmap item **P4** (`PROOF-ROADMAP.md`) and the statement Appendix E
rests on: "P-invariants of a component are still derivable from the
composite's incidence matrix."

### Statement, in the book's notation

Let `C₁` (places `P₁` × transitions `T₁`) and `C₂` (`P₂` × `T₂`) be incidence
matrices, `C[p, t] = post(t)(p) − pre(t)(p)`. A P-invariant is `y` with
`yᵀC = 0`. Let `f : P₁ ⊔ P₂ → Q` identify places (the pushout of the place sets
along the shared boundary). The glued net has places `Q`, transitions
`T₁ ⊔ T₂`, and incidence `C[q, t] = Σ_{p : f p = q} C_i[p, t]`.

**Theorem (`invariant_lift`).** If `y₁ᵀC₁ = 0`, `y₂ᵀC₂ = 0`, and `y : Q → ℤ`
satisfies `y(f(inl p)) = y₁(p)` and `y(f(inr p)) = y₂(p)` (agreement on
identified places), then `yᵀC = 0` for the glued net.

Proof: for a transition from `N₁`,
`Σ_q y(q) · Σ_{f p = q} C₁[p,t] = Σ_p y(f p) · C₁[p,t] = Σ_p y₁(p) · C₁[p,t] = 0`
by reindexing the sum along `f`; symmetrically for `N₂`.

### How the Lean maps to the notation

| Notation | Lean |
|---|---|
| place set `P`, enumerated | a type `P` plus a list `L : List P` |
| `Σ_{p ∈ P} g p` | `sumOver L g := (L.map g).sum` (over `Int`) |
| transition `t` with `pre(t)`, `post(t)` | `Trans P := { pre post : P → Int }` |
| column `C[·, t]` | `Trans.col t p := t.post p - t.pre p` |
| net, i.e. the columns of `C` | `Net P := List (Trans P)` |
| `yᵀC = 0` | `IsInvariant L N y := ∀ t ∈ N, sumOver L (fun p => y p * t.col p) = 0` |
| pushforward of a column along `f` | `Trans.push L f t` — `pre' q = Σ_{p, f p = q} pre p`, same for `post` |
| glued net | `glue L₁ L₂ f N₁ N₂ := N₁.push (f ∘ inl) ++ N₂.push (f ∘ inr)` |
| "f is the pushout of the place sets" | `M : List Q` with `M.Nodup` and `∀ s, f s ∈ M` (every glued place is hit; enumeration has no duplicates) |

The crux lemma is `sumOver_reindex` (sum over fibres of `f` = sum over the
domain), proved by induction on the domain list, using `sumOver_ite`
(`Σ_{q ∈ M} [a = q]·h q = h a` for `M` duplicate-free and containing `a`).
`IsInvariant_push` is the one-component half; `invariant_lift` is the
two-component gluing; `IsInvariant_append` lets it chain to any number of
components.

### The Settle corollary

The three-party settlement cycle from Appendix E / pflow-jl
(`ch_ab`, `ch_bc`, `ch_ca`, each with `send` and `settle`, boundary places
the balances `a, b, c`) is built *by the `glue` definition*, not by hand:
`settle := glue ch_ab ch_bc ++ push ch_ca` over `Q6 = {a, b, c, pab, pbc, pca}`.

- `channel_ones` — `x + y + pend` is conserved on one channel (`decide`).
- `settle_ones_lifted` — `a + b + c + p_ab + p_bc + p_ca` is conserved on the
  cycle, **obtained from `channel_ones` by the theorem**.
- `settle_ones_decide` — the same fact checked directly on the six concrete
  transitions by `decide`; `settle_length : settle.length = 6`.

The two routes agreeing is the point: the theorem predicts exactly what
`is_p_invariant(cycle, ones(Int, 6))` checks in `pflow-jl`.

### What is and is not proved

Proved (no `sorry` anywhere):
- the reindexing lemma and the lift theorem for gluing along an arbitrary
  place identification `f : P₁ ⊕ P₂ → Q` (surjectivity is the hypothesis
  `cov`; injectivity is *not* required, so arbitrary quotients of places are
  covered, and `f` being a bijection recovers the disjoint union);
- the Settle instance both by lifting and by brute force.

Not formalised:
- the **pushout universal property** — `f` is any place map, and nothing here
  says it is initial among such maps; the theorem does not need it;
- gluing along **transitions** (EventLinks) — only places are identified;
- marking-level statements — `yᵀC = 0` is structural; "`yᵀm` is constant on
  reachable markings" is the standard consequence but is not stated here;
- the converse / liveness non-lifting counterexample (roadmap "Later").

Encoding choices worth knowing: `pre`/`post` are `Int`-valued (not `Nat`) so
one sum type serves everywhere; a place type is *any* type with an explicit
enumeration list, so no Fintype machinery is needed. The invariant is
relative to the enumeration `L`; for the concrete types `Ch`, `Q6` the lists
are complete and duplicate-free (`Q6.all_nodup`, `Q6.all_cov`).

## `PflowProofs/Examples/` — one elementary net, from a pflow model to Lean

A worked example of the whole chain on one concrete net: a model built in
pflow's own format, checked with pflow's own analysis, read into Lean by a
generator rather than by hand, and settled in the kernel by computation, with
the general theorems of the Tense layers instantiated on it.

**The net.** `examples/mutex.jsonld` is a pflow.xyz JSON-LD model of two
processes and a lock: places `idle_a`, `cs_a`, `idle_b`, `cs_b`, `lock`;
transitions `enter_a`, `exit_a`, `enter_b`, `exit_b`. It is *elementary*: at
most one token per place on every reachable marking, so a marking is a set of
places. Two siblings: `mutex-renamed.jsonld` (the same net with places renamed
and arcs listed in another order) and `mutex-nolock.jsonld` (no lock).

**pflow's tooling, outside Lean.**

| Step | Tool | Result |
|---|---|---|
| CID | pflow-xyz `go run ./cmd/cidprobe` (the Go sealer, `internal/seal`) | recorded in the generated module as `cid` |
| Analysis | go-pflow `pflow verify` | `examples/mutex.verify.txt`: 12 proved (deadlock-free, bounded, L4-live, mutex, the three P-invariants, each place ≤ 1); `examples/mutex-nolock.verify.txt`: mutex refuted with trace `enter_a → enter_b` |

**Generated, not hand-copied.** `tools/pflow2lean.py` (stdlib Python) reads
the JSON-LD files and writes `PflowProofs/Examples/Mutex.lean`: one shared label
type `Act` (the transition ids), and per model its place and transition types,
the `LNet`, the initial marking, complete place and transition lists, the CID,
and the exporter's candidate reachable markings with a firing path to each and
a path back. Layout and capacities are dropped; inhibitor arcs and extra
colours are refused, because `LNet` cannot express them.

```bash
cd proofs
PFLOW_XYZ=~/Workspace/pflow-xyz python3 tools/pflow2lean.py          # regenerate
PFLOW_XYZ=~/Workspace/pflow-xyz python3 tools/pflow2lean.py --check  # fail on drift
pflow verify examples/mutex.jsonld -p deadlock-free -p 'mutex:cs_a,cs_b' ...  # go-pflow; full command in mutex.verify.txt
```

**Settled in Lean** (`PflowProofs/Examples/Elementary.lean`, reusable checks in
`Examples/Finite.lean`). The exporter's lists are checked, not trusted: the
reachable list is closed under firing, and every path is replayed in the
kernel.

| Theorem | Says | How |
|---|---|---|
| `Spec.reachable_iff`, `reach_distinct` | exactly three reachable markings: `{idle_a, idle_b, lock}`, `{cs_a, idle_b}`, `{idle_a, cs_b}` | closed cover (`covers_of_closed`) + replayed paths |
| `Spec.safe`, `Spec.contact_free` | 1-safe, and no enabled transition marks an already-marked place it does not consume: the P/T and set-based firing rules agree | `decide` over the cover |
| `Spec.inv_a`, `inv_b`, `inv_lock` → `conserved_*` | the three P-invariants go-pflow reports, as `yᵀC = 0`, conserved on every reachable marking | `decide` on the incidence matrix, then the general `LNet.wsum_reach` (no state enumeration) |
| `Spec.mutex`, `mutex_enum` | never both critical | from `inv_lock`; and again by enumeration |
| `Spec.deadlock_free`, `home`, `live` | always some transition enabled; `m0` reachable again from everywhere; every transition fireable again from everywhere (L4) | cover + replayed paths |
| `Spec.deterministic` | one successor per label, so `HTraceEq.hBisimilar_of_det` applies: trace checks lose nothing to branching here | case split |
| `canon_renamed` → `iso_renamed` → `bisim_renamed`, `traceEq_renamed` | the renamed file has the same `FNet.canon`, so it is isomorphic (completeness, `Conf.canon_present_eq_iff`), bisimilar and trace equivalent | `decide +kernel` over `5!·4!` orderings (about 10 s) |
| `bisim_renamed_decide` | the same bisimilarity by layer 7's `bisimilar_iff_decideBisim` | `decide` |
| `cid_renamed_ne` | **but pflow's two CIDs differ**: the sealer hashes a named presentation | `decide` on the recorded CIDs |
| `NoLock.nolock_violates`, `nolock_not_bisim`, `nolock_not_iso` | without the lock both processes can be critical (`enter_a, enter_b`), and the net is not bisimilar (so not isomorphic) to the spec | replayed path; `decideBisim = false` |
| `Spec.bit_correct` | the bitmask backend (`Examples.bitBackend`: one word of state, `(s \ pre) ∪ post`) is `Backend.Correct` for this net | `Backend.correct_iff_decideCorrect` + `decide` |
| `Spec.bit_mutex`, `bit_conserved`, `bit_accepts` | so the backend inherits mutual exclusion, the lock invariant and guard acceptance | the general `Backend.Correct.safety_iff`, `.invariant`, `.accepts_iff_guard` |
| `Spec.bit_not_correct_two_permits` | the same backend is not correct with two tokens on `lock` (not 1-safe) | `Backend.correct_iff_local`, read-back fails |

No `sorry`, no new axioms. `#print axioms`: at most `propext`,
`Classical.choice`, `Quot.sound` (`Classical.choice` enters only through layer
7's `relIter_stable` and layer 8's `enumBij`, as before); `cid_renamed_ne`
depends on none. `Elementary.lean` takes about 12 s to build, most of it
`canon_renamed`; a clean `lake build` of the whole project goes from about
13 s to about 24 s (valoper, 4 cores).

**Findings.** The CID point of layer 8 was read off `seal-cid.mjs`; here it is
tested on real files with the Go sealer. Renaming the places changes the CID,
and so does listing the same arcs in reverse order, or moving one place's `x`
by one unit (both checked with `cidprobe` on 2026-12-02, not kept as files):
the CID names the document, while `FNet.canon` names the net.

**What does not apply yet.** No general theorem says "1-safe and
contact-free ⇒ the bitmask backend is correct": `bit_correct` is a per-model
(D) theorem. Gluing (6a) and nesting (6b) are not exercised; the mutex is not
presented as two processes glued along `lock`, which needs the exporter to
read a pflow bundle into `ONet`s. Lean does not recompute the CID. The theorems
here are hand-written over generated data; `LEAN-ROADMAP.md`'s rule that
per-model theorems are emitted by a generator is met for the net, not yet for
the theorem statements.
