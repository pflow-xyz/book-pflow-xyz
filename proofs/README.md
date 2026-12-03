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

## `PflowProofs/Examples/` — an elementary net, end to end

A worked example of the whole chain on one concrete net: a two-process mutual
exclusion lock (five places, four transitions), authored as a pflow.xyz
JSON-LD model and carried into Lean by a generator, not by hand.

| File | What it is |
|---|---|
| `models/mutex.jsonld` | the model; `@id` is its sealed CID `z4EBG9jDEBvfZbMNz1LJGxtA8E24q9oGdJpi5TKNRhGXDfQoAoV` |
| `models/mutex-renamed.jsonld` | the same net with other ids, listed in another order (CID `z4EBG9j2sQYA…`) |
| `models/mutex-nolock.jsonld` | the two processes without the lock (CID `z4EBG9jD5kRL…`) |
| `models/*.props` | extra `pflow verify` properties per model (the mutex claim) |
| `models/*.verify.json` | go-pflow's `pflow verify --json` report for each model, committed as a receipt |
| `tools/gen-examples.sh` | the pipeline: seal → verify → export; `--check` fails on drift, `--seal` writes a new CID into `@id` |
| `tools/pflow2lean.py` | the exporter (Python stdlib); refuses anything not elementary: colours, inhibitor arcs, weights ≠ 1, a capacity other than 1 or unset; `--bits` emits the certificate form used for tic-tac-toe |
| `PflowProofs/Examples/Finite.lean` | hand-written, general: `FinNet`, BFS with a soundness proof, reachability from a closed cover, 1-safety, home state, liveness, and P/T = elementary-net semantics on 1-safe nets |
| `PflowProofs/Examples/MutexNets.lean` | **generated, do not edit**: the three nets and their per-model `decide` checks |
| `PflowProofs/Examples/Elementary.lean` | hand-written: the library's general theorems applied to the mutex |

### Regenerate

```bash
cd proofs
tools/gen-examples.sh            # needs Go and python3; fetches pinned tools via the Go proxy
~/.elan/bin/lake build
tools/gen-examples.sh --check    # expect: "no drift"
```

The pipeline uses pflow's own tooling, pinned: pflow-xyz `cmd/cidprobe` at
`91e78dfa` (the Go sealer behind pflow.xyz's CIDs; `public/seal-cid.mjs`
gives the same three CIDs) and go-pflow `v0.36.0` `pflow verify`. pflow's
analysis of the mutex: 3 reachable states; bounded; every place ≤ 1;
deadlock-free; L4-live; `mutex:critA,critB`; P-invariants
`critA + critB + lock = 1`, `critA + idleA = 1`, `critB + idleB = 1`. For the
lock-free net it refutes the mutex property (4 states). The exporter copies
the state counts and invariants into Lean, where the kernel re-checks each.

### What is proved

Every statement is about all markings reachable under layer 2's step
relation, not about a list. Generated per model (`MutexNets.lean`, by
`decide`): the explored list is closed (so it *is* the reachable set,
`FinNet.reach_iff`), its size matches pflow's count, 1-safety, 0/1 arc
weights, and each pflow invariant's `yᵀC = 0` and initial value. In
`Elementary.lean`:

- elementary: `elementary` (1-safe), `marking_is_set`, `enabled_iff_en` (P/T
  enabling is the condition/event rule), `fire_is_set_update`;
- invariants conserved, by layer 7's `LNet.wsum_reach` (`inv_lock`, `inv_A`,
  `inv_B`), and the lock invariant also lifted from one process component by
  L1's `invariant_lift` (`inv_lock_lifted`);
- `mutex` from the lock invariant with no enumeration, and
  `mutex_by_enumeration`; `deadlock_free`; `home` (reversible); `live` (L4);
  `nolock_violates_mutex`;
- layer 7: a three-state `lockBackend` is `Backend.Correct`, decided
  (`lock_correct`), with `lock_accepts_iff` and `lock_mutex` as the library's
  corollaries; a backend with one wrong step is decided incorrect
  (`bad_not_correct`); the mutex and the lock-free net are not bisimilar
  (`not_bisimilar_nolock`);
- layer 8: the renamed copy has a different pflow CID (`cids_differ`) and the
  same `canon`, computed (`canon_renamed`) and predicted from an explicit
  renaming (`canon_renamed'`); the computed equality proves the two
  isomorphic (`iso_renamed`), hence bisimilar and trace-equivalent; the
  lock-free net is not isomorphic (`not_iso_nolock`).

No `sorry`, no new axioms, no `native_decide`. Axioms reported by
`#print axioms`: `propext`, `Quot.sound`, and `Classical.choice` where layer
7's decision, layer 8's enumeration or the `simp` proof of `toSet_fire` brings
it in. Build cost: `MutexNets.lean` about 1 s, `Elementary.lean` about 7 s
(mostly the kernel comparing 2,880 orderings per side for `canon_renamed`).

Not covered, as the module docstring explains: pflow's CID is not `canon`;
capacities are outside `LNet` (this net is proved never to reach them);
guards; layer 6a/6b composition beyond L1's invariant lift; the backend is
hand-written, not emitted by a pflow-rs code generator.

## `PflowProofs/Examples/` — tic-tac-toe, with win detection

The second worked example is pflow.xyz's own tic-tac-toe model: 31 places
(per cell `pij` empty, `xij`, `oij`; `x_turn`, `o_turn`; `win_x`, `win_o`),
34 transitions (18 moves, 16 win claims), 200 arcs, all of weight 1, no
inhibitor arcs, no capacities, one colour. A win claim reads its line's three
cells and consumes the turn token.

| File | What it is |
|---|---|
| `models/tic-tac-toe.jsonld` | the model, from pflow-xyz `examples/landing/tic-tac-toe.jsonld` at `91e78dfa` (MIT); `@id` is its sealed CID `z4EBG9j1YQFZEQBpCn3ZjdpAuXpPnrKSDF5YXsW3q86znPztEoh`, which pflow.xyz's `pflow_get` also serves. The upstream file also carries an `author` record added when it was saved; the committed copy drops that one field, because the CID was sealed without it (with it, the sealer gives `z4EBG9j9Vonu…`) |
| `models/tic-tac-toe.auto.json` | which transitions pflow's game search fires first: `x_win_`, `o_win_` (pflow-xyz `internal/gamesearch`, option `auto`, at `91e78dfa`) |
| `PflowProofs/Examples/BitNet.lean` | hand-written, general: 1-safe nets as bit masks, kernel-checked reachability **certificates** (`BitNet.certOK`, `reach_iff`), the priority guard for `auto` transitions, and `#decide_range` / `#decide_count`, which split a big kernel check into one declaration per chunk |
| `PflowProofs/Examples/GameNets.lean` | **generated, do not edit** (`pflow2lean.py --bits`): the net, its certificate as authored (7,144 markings) and with `auto` priority (6,420), each checked in 64 chunks, and pflow's 12 P-invariants |
| `PflowProofs/Examples/TicTacToe.lean` | hand-written: the board, the legal positions, and the theorems below |

### Two readings, and what the net counts

As authored, nothing forces a win claim: the player to move may play on.
That net reaches **7,144 markings** (pflow's count; the kernel re-checks it,
`authored_reach`), and some are not tic-tac-toe positions: X completes a row,
O plays on, and O completes a row too (`authored_reaches_illegal`). pflow's
own game search reads the model with the claims as `auto` transitions, which
fire before anyone moves; here that is a priority guard on layer 7's
`GStep`. That reading reaches **6,420 markings**, and their boards are
**exactly the 5,478 legal positions** (`auto_boards_iff_legal`, with the
count `legal_count`). The other 942 markings are the won positions after
their claim has fired: the same board, `win_x` or `win_o` marked, no turn
token. pflow's search fires the lowest-numbered enabled claim, while the guard
here lets any enabled claim fire; claims of one player lead to the same
marking, so the reachable sets agree, but that is an observation, not a
theorem here.

### What is proved

- **Win detection, sound and complete** (any guard, so both readings): at a
  reachable marking some X claim is enabled iff the board has an X line and
  it is O's turn (`x_win_detect`, `o_win_detect`); at any marking, claim `L`
  is enabled iff its three cells and the turn place are marked
  (`x_win_enabled_iff`, `o_win_enabled_iff`). In the game-search reading,
  before a win, the turn condition is automatic: a claim is enabled iff
  there is a line (`auto_x_win_exact`, `auto_o_win_exact`).
- **Turns alternate and the game stops** (any guard, from pflow's
  P-invariants via `LNet.wsum_reach`, no enumeration): `one_safe`,
  `x_moves_alternate`, `o_moves_alternate`, `o_cannot_open`, `one_winner`,
  `no_move_after_win`.
- **Legal positions**: `legal` is the textbook rule on boards, independent
  of the net; `legal_count` (5,478, counted by the kernel over all 3^9
  boards); `auto_legal` (every reached board is legal), `auto_complete`
  (every legal board is reached), `auto_boards_iff_legal`, `auto_reach`
  (6,420).

No `sorry`, no `native_decide`, no new axioms: `#print axioms` on every headline
theorem reports `propext` and `Quot.sound`, plus `Classical.choice` for
`auto_x_win_exact`, `auto_o_win_exact`, `legal_count`, `auto_complete` and
`auto_boards_iff_legal` (from `simp`/`omega` lemmas). Build cost, cold, on
valoper: `GameNets.lean` about 200 s, `TicTacToe.lean` about 490 s (mostly
the 81 + 27 board chunks and 64 certificate chunks); peak memory about
2.2 GB, of which about 1.6 GB is loading `import Lean` (for the chunking
commands).

### How it scales

`Finite.lean`'s list search and one `decide` over everything do not reach
this net: kernel memory is held per declaration, and a single declaration
over a few thousand states ran out of 6 GB. So the exporter searches and
emits a certificate (each marking with its depth, parent and transition), the
kernel checks it in chunks that are separate declarations, and
`Cert.check_of_cut` joins them. The board checks split the same way
(`#decide_count`, `#decide_range`). `FNet.canon` is brute force and is not
attempted on this net.
