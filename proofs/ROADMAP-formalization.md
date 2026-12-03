# Tense formalization roadmap

> **The net is the spec up to iso; a backend is correct up to bisimulation.**

Started 2026-12-01. This file covers the Lean formalization of tense type
theory ([blog: Tense type theory](https://blog.stackdump.com/posts/tense-type-theory)):
a running Petri net is a zipper `W(M) = 𝓛 × M × 𝓡`, with the closed past on
the left, the marking as the hole (the present), and the open future on the
right. Each tense comes with its own equality. The aim is to prove that each
of those equalities is *the* canonical one for its tense, that the future
equality survives composition, and that it is the right correctness criterion
for generated backends.

The project-datum mirror of this file is roadmap `tense-formalization-roadmap`
(one `ImaginedWork` per layer, `alternateName: tense-formalization-roadmap`).
The merge captain keeps the status column current as layers land.

**Where the code goes.** Everything lands in this lake project (`proofs/`,
`PflowProofs`, core Lean 4 `v4.33.0`, **no mathlib, no Std/Batteries**), under
`PflowProofs/Tense/`, one module per layer, each imported from
`PflowProofs.lean`. The [`LEAN-ROADMAP.md`](LEAN-ROADMAP.md) rules hold here as
well: a reader runs `lake build` and the claims check, and no claimed theorem
carries an undocumented `sorry`.

**The original `PflowQTT.lean` was lost.** Matt's first formalization (Atkey's
QTT instantiated with the tropical semiring: "the zipper whose hole is a
universe") is not on any host or branch we can reach (checked 2026-12-01:
valoper, gir, workbit, every branch of the stackdump and pflow-xyz repos).
Matt judged it lost, and it is being **rebuilt from scratch** as
`PflowProofs/Tense/PflowQTT.lean` (2026-12-01). Layer 1 was likewise rebuilt
here (`Tense/Net.lean`, `Tense/Tropical.lean`) rather than reused.

**Lineage.** The word *bisimulation* in this project goes back to Matt's talk
that won 1st place at the Factom hackathon (June 2018,
[stackdump/factom-hackathon](https://github.com/stackdump/factom-hackathon), MIT).

**Sources.** Only public sources whose licences allow reuse. Cited results
(Milner, Park, Rutten, Huet, Atkey, Meseguer–Montanari, Baldan–Corradini–
Ehrig–Heckel) are reproved here, never copied from proof text that does not
permit reuse.

## The three equalities

| Tense | Zipper part | Equality | Proof principle |
|---|---|---|---|
| Past | left context 𝓛 | trace equivalence (same finite firing sequences) | induction |
| Present | hole M | isomorphism of net + marking (relabelling places and transitions) | structure |
| Future | right context 𝓡 | strong bisimilarity | coinduction |

Ordering: iso ⇒ bisim ⇒ trace, and neither converse holds.

## Prior work and novelty

[`PRIOR-WORK.md`](PRIOR-WORK.md) (survey, 2026-12-01, val run 79b862fa)
gives each layer's closest public prior work and a verdict. Workers cite it
and do not present known results as new. In that file, ✔ marks a citation
checked during the survey and ◦ one cited from memory, which must be checked
before it goes into the book.

| # | Verdict | Cite |
|---|---|---|
| 1, 2 | **KNOWN**: we formalize it | Milner, Park, van Glabbeek (incl. on nets); max-plus: Baccelli et al. |
| 3 | **KNOWN** in general; nets-specific packaging **PARTIAL** | Aczel–Mendler, Rutten, Hasuo–Jacobs–Sokolova, Worrell. CSLib (mathlib-based) already has Hennessy–Milner in Lean; ours is core Lean, not a first |
| 4 | Zipper laws **KNOWN**; marking as a primitive type separating inductive history from coinductive behaviour **POSSIBLY NOVEL** | Huet, McBride, Uustalu–Vene |
| 5 | Parts **KNOWN**; tropical QTT grades tied to token counts plus graded bisimulation **POSSIBLY NOVEL** as a combination | Atkey, Moon–Eades–Orchard, Engberg–Winskel |
| 6a | **KNOWN**: `OpenBisimilar.glue` is a mechanised re-presentation of a **special case** of Baldan–Corradini–Ehrig–Heckel–König, LMCS 2008, Thm 4.9: the strong case only, open places that are both input and output, place-only interfaces with no transition synchronisation, and no closing of open places (the case BCEHK §7 matches to their refs [27, 35]) | also Bruni–Melgratti–Montanari–Sobociński; Baez–Master |
| 6b | Object nets and their (un)decidability **KNOWN**; nested bisimulation as a congruence at bounded depth **POSSIBLY NOVEL** | Valk, Lomazova–Schnoebelen, Köhler-Bußmeier; technique: Leifer–Milner RPOs / bigraphs; Jančar 1995 (keep the instance bound) |
| 7, 8 | **PARTIAL** | VeriSolid; Paige–Tarjan; McKay–Piperno (nauty/Traces); W3C RDFC-1.0 |

"Possibly novel" means the survey did not find it, not that it does not exist.

## Status

| # | Layer | Module | Status | Branch / commit |
|---|---|---|---|---|
| 1 | Core semantics | `Tense/Net.lean`, `Tense/Tropical.lean` | **done** 2026-12-01: labelled P/T nets, ℕ markings, enabling/firing, `Conf.Step`, inductive `Trace`, bridge `LNet.toNet` (layer 2); tropical semiring `Trop` (ℕ ∪ {−∞}) with its laws and the past summary as a semiring homomorphism on finite trace sets: `sigma_union`, `sigma_cat`, `sigma_unit`, `sigma_nil`, `sigma_eq_fin_iff`; infinite sets where sups exist (`IsTropSup.union`/`.cat`, `no_tropSup_of_unbounded`) (layer 3 run); **bundled** 2026-12-02 (layer 4 run): `SemiringStr`, `Trop.semiring`, `FinLang.semiring` (finite languages up to membership), `sigmaHom : SemiringHom` and `sigmaHom_unique` | `feat/tense-equalities` @ c8fd843, `feat/tense-canonicity` @ 11c6c60 |
| 2 | The three equalities | `Tense/Equalities.lean`, `Tense/Counterexample.lean` | **done** 2026-12-01 (run 17cb00be), no `sorry`: `Isomorphic.bisimilar`, `Bisimilar.traceEq`, `Bisimilar.equivalence`, `Bisimilar.isBisim` / `.greatest`, `Isomorphic.equivalence`, `TraceEq.isTropSup_iff`, `traceEq_not_bisimilar`, `IsBisim.restrict_reach`. Decidability by partition refinement is not formalized (moves to layer 7) | `feat/tense-equalities` @ c8fd843 |
| 3 | Canonicity (KEY) | `Tense/Canonicity.lean` | **done** 2026-12-01 (run fc41df55), no `sorry` (axioms: propext, Classical.choice, Quot.sound): `canonical_equalities`, `Conf.bisimilar_iff_unfoldω_eq`, `final_unique`, `unfoldω_isHom`, `hbisimilar_iff_forall_approx`, `InfBranch.not_bisimilar`, `traceEq_iff_trace_eq`, `path_unique`, `isomorphic_iff_relabel`. Scope: every image-finite coalgebra has exactly one morphism into Z; Z is not proved the final 𝒫_fin-coalgebra (see layer 3) | `feat/tense-canonicity` @ 11c6c60 |
| 6a | Gluing (KEY) | `Tense/Composition.lean` | **done** 2026-12-01 (run 0c6eff4f), no `sorry`: `OpenBisimilar.glue` (congruence), `OpenBisimilar.bisimilar` / `.glue_bisimilar` (closes to `Bisimilar`), `OpenBisimilar.equivalence`, `bisimilar_not_congruence`, `bisimilar_everywhere_not_congruence`, `openBisimilar_strict`, `OIso.glue`, `gluePlaces_pushout`, `ONet.toNet_glue`, `ONet.glue_invariant`; 2026-12-02 (run d4596b8a, `fix/tense-review` @ 8db1209): `OpenBisimilar.closePart` (closing part of the boundary, cf. BCEHK Prop 5.1), `OpenBisimilar.lift`, `OpenBisimilar.compose` and **cospan congruence** `OpenBisimilar.seq` (N over I⊕J, M over J⊕K, J closed). **Open:** associativity and identity laws for `seq`; L16 proper (pushout universal property in a category of nets), glue associativity/commutativity up to `OIso` | `feat/tense-composition` @ 209a993 |
| 6b | Nesting (KEY) | `Tense/Nesting.lean` | **done** 2026-12-01 (run 16449609), no `sorry` (axioms: propext, Classical.choice, Quot.sound): `NBisim.spec` / `.equivalence`, `NBisim.congr`, `NBisim.replace` (congruence for nesting), `NBisim.zero_iff`, `NBisim.one_iff` (depth 1 = `Bisimilar`), `NBisim.restrict_reach`, `NBisim.finite_witness`, `depth_bounded_not_finiteReach`. `NBisim` is bisimilarity of the flattened depth-d LTS; the token-wise congruence is `TokEq ⊆ NBisim` (review 2026-12-02, M1); structural `NEq ⊆ NBisim` (`NEq.nbisim`), strictly (`NBisim.not_tokenwise`). **Open:** 6a gluing at the system level; congruence for replacing a template token; "bounded depth + bounded tokens (instances and black tokens) per place ⇒ `FiniteReach`" is a remark, not a theorem | `feat/tense-nesting` @ bf302f9 |
| 7 | Codegen correctness | `Tense/Codegen.lean` | **done** 2026-12-02 (run 832213a9), no `sorry`, no new axioms: `Backend.Correct` (an observational bisimulation that reads back the marking), `Backend.Correct.accepts_iff_guard`, `.safety_iff`, `.invariant` (P-invariants), `Backend.correct_iff_local`, `HTraceEq.hBisimilar_of_det`, and the **finite decision** `bisimilar_iff_decideBisim` / `Backend.correct_iff_decideCorrect` (sound and complete given finite transitions and places and a list covering the reachable states; `covers_of_closed` checks the cover). **Open:** guards over transaction bindings (modelled as labels), the link to the tokenmodel schema, computing the reachable list, and removing `Classical.choice` from `relIter_stable` | `feat/tense-codegen` @ 89542a4 |
| 4 | Zipper as a type | `Tense/PflowQTT.lean`, `Tense/Zipper.lean` | **done** 2026-12-02 (run 40556422), no `sorry`, no new axioms: `W N` = inductive `Left` × `Ty.mark` hole × layer 3's `Z`; `W.Coherent`; `plug_focus` / `focus_plug` / `coherent_iff_focus` (near-definitional, as zipper laws are); `fwd_coherent_iff` and `hole_isHom` (moving forward **is** firing, both directions); `back_fwd` / `fwd_back` (un-firing); `right_derivatives`, `right_unique`, `right_eq_iff_bisimilar` (future = coinduction in Z); `Left.grade_eq_wsum` / `grade_unique` (the QTT grade is the tropical accumulation); `left_not_determined` (asymmetry). Foundation: `PflowQTT.lean` (run 04316cb4). **Open:** the comonad structure (L18); interior hole positions only via `back`; Z still not proved the final 𝒫_fin-coalgebra | `feat/tense-zipper` @ 4d44b13 |
| 8 | Identity (CIDs name iso classes) | `Tense/Canonical.lean` | **done** 2026-12-02 (run f2bbf67d), no `sorry`, no new axioms: `FNet.canon` (computable, the least encoding over all orderings: brute force, exponential), `canon_eq_of_iso` (soundness, no hypotheses), `iso_of_canon_eq` / `canon_eq_iff` (completeness, given an injective label code), `Conf.canon_present_eq_iff` (any finite `Conf`), `cid_eq_of_iso`, `iso_or_collision`, `cid_eq_iff` (injective hash); 1-WL `wlInv_eq_of_iso` and `wl_not_complete` (C₆ vs two triangles). **Finding:** today's pflow CID (`seal-cid.mjs`: RDFC-1.0 + SHA-256) hashes a *named* presentation, so renaming gives a different CID; it does **not** compute `canon`. **Implemented (2026-12-02, run 467b2a0e):** `shape_cid`, an additive name for the iso class beside the unchanged document `cid`: pflow-rs `pflow-canon` (183056e, 38783f1; spec `docs/shape-cid.md`) and a Go port in pflow-xyz `internal/shape` (91e78df, live). Not `H (canon F)`: individualisation-refinement; completeness tested (793,585 nets agree with a port of `canon`), not proved. Book Ch 15 says so. **Open:** proved pruning; capacities, inhibitor arcs and colours in the Lean | `feat/tense-identity` @ 4ef6e2b |
| 5 | Quantities | `Tense/Graded.lean` | **done** 2026-12-02 (run 07d34c3c), no `sorry`, no new axioms. Partly positive, partly a precise negative. Proved: the tropical balance equation (`grade_balance`), and the grade as a peak-cost bound (`past_grade_peak`, `runs_deficit_le_grade`). **Negative:** max-plus grades cannot give an exact count (`no_total_count`; the cause is that `⊞` is idempotent). The exact count is given by the dual numbers `ℕ[ε]/ε²` (`past_count`), at the price of a zero divisor. Graded bisimulation is an equivalence and strictly finer than plain bisimilarity (`gbisimilar_strict`). It is characterised in Z (`gbisimilar_iff_beh_eq`) and preserves cost bounds exactly (`IsGBisim.costBound_iff`). **Open:** PflowQTT over a general `SemiringStr`; a graded `Backend.Correct`. **Out of scope:** the ODE relaxation, which needs reals | `feat/tense-graded` @ 5d72430 |
| 9 | Book revision | chapters (on top of `refocus-2026-12`) | **done 2026-12-02** (Matt ungated it with his answers): Ch 15 states the iso-class CID as the target and that today's sealer hashes names (serialiser unchanged); Ch 20 *Three Witnesses and a Fourth* (wording as proposed); new Ch 24 *Past, Present, Future: One Equality per Tense* in Part VIII; Epilogue to Ch 25 with a redirect; Appendix E's tense section moved; `CLAUDE.md` rule amended. Lands together with the `refocus-2026-12` merge | `book/tense-identity-witnesses`, `book/tense-chapter` → `land/tense-book` |
| E1 | Worked example: an elementary net, end to end | `Examples/Finite.lean`, `Examples/MutexNets.lean` (generated), `Examples/Elementary.lean` | **done** 2026-12-02 (run 629250e8), no `sorry`, no new axioms: a two-process mutex authored as a pflow.xyz model, sealed by pflow-xyz's sealer, analysed by go-pflow's `pflow verify`, exported by `tools/pflow2lean.py`; proved 1-safe, P/T = elementary-net semantics, invariants conserved (`wsum_reach`, and lifted by `invariant_lift`), mutual exclusion from the invariant, deadlock-free, reversible, live; a 3-state backend decided `Backend.Correct`; not bisimilar to the lock-free net (decided); a renamed copy has another pflow CID and the same `canon`, which proves it isomorphic. Also closes layer 7's "computing the reachable list" for finite nets (`FinNet.reach_iff`). See README, *Examples* | `feat/elementary-example` |
| E2 | Worked example: tic-tac-toe, with win detection | `Examples/BitNet.lean`, `Examples/GameNets.lean` (generated), `Examples/TicTacToe.lean` | **done** 2026-12-03 (run e10d6322), no `sorry`, no `native_decide`, no new axioms: pflow-xyz's own tic-tac-toe model (31 places, 34 transitions), exported with `pflow2lean.py --bits`; reachability by kernel-checked certificates in chunks (`BitNet.reach_iff`). Win detection sound and complete (`x_win_detect`, `o_win_detect`, `auto_x_win_exact`); alternation, one winner, no move after a win, 1-safety from pflow's P-invariants (`wsum_reach`); as authored 7,144 markings including illegal boards (`authored_reaches_illegal`); with pflow's `auto` win claims as a priority guard, 6,420 markings whose boards are exactly the 5,478 legal positions (`auto_boards_iff_legal`, `legal_count`). See README, *tic-tac-toe* | `feat/tictactoe-example` |

**Queue (Matt, 2026-12-02), in order.** Layers 1–3, 6a, 6b and the layer 4
foundation are on `main` at `1cdb981`.

0. **Independent review**, **done** 2026-12-02 (run 41cee4cc, read-only, no
   shared context with the writers). Result: 0 blockers, 3 majors, 8 minors and
   3 nits. No theorem is false or vacuous, and every major is prose that claimed
   more than the Lean proves. This roadmap's prose is fixed. The Lean
   docstrings and `PRIOR-WORK.md` were fixed on `fix/tense-review` @ 8db1209
   (run d4596b8a), which also proved M3 away in Lean: the closing lemma
   `OpenBisimilar.closePart` and cospan congruence `OpenBisimilar.seq`. It
   also proved M1's structural variant: `NEq ⊆ NBisim`, strict by
   `NBisim.not_tokenwise`. It checks that the statements of
   `Canonicity.lean`, `Nesting.lean` and `Composition.lean`'s glue congruence
   say what this roadmap claims: image-finiteness and the depth bound stated
   honestly, nothing vacuous or weakened, and definitions that match
   `PRIOR-WORK.md`. Its findings gate everything below.
1. Layer 7, codegen correctness, tied to pflow-rs's conformance oracle.
2. Layer 4, the zipper as a type, built on `PflowQTT.lean`. This also bundles
   layer 1's tropical laws into a semiring structure and `sigma` into a bundled
   homomorphism. The laws are already proved as separate lemmas in
   `Tropical.lean`.
3. Layer 8, identity.
4. Layer 5, quantities, last. If it fails, the roadmap records exactly where.

**Status 2026-12-02:** all five queue items are done (review, 7, 4, 8, 5), and on main at `594f225`. Layer 9 then followed on Matt's answers (CID: intent plus the looser implementation stated plainly; witness wording confirmed; tense chapter is Ch 24, Epilogue Ch 25).
Layer 9 stays gated.

Priority: **3, then 6a, then 6b**, then 7, 4, 8, 5, and **9 last** (the book revision, gated on 3, 6a and 6b landing). Layer 3 turns the thesis
into a theorem. 6a and 6b are what the ontology rests on: 6a its
snap-together views, 6b its net of nets. Layers 3 and 6a may run in parallel
because they touch separate modules (each imports `Net` and `Equalities`
and nothing from the other). 6b gets its own worker after 6a, since nested
bisimulation builds on 6a's congruence argument.

## Layers

### 1. Core semantics

P/T nets with ℕ markings; `enabled t m := ∀ p, pre t p ≤ m p`;
`fire t m := fun p => m p - pre t p + post t p`; a step relation and its
reflexive–transitive closure `Reachable`. The tropical (max-plus) semiring
`ℕ ∪ {−∞}` with `⊕ = max` and `⊗ = +`, plus a **past summary** that is a
monoid homomorphism from traces (the free monoid on transitions, with
concatenation) to the tropical multiplicative monoid, lifted to a semiring
homomorphism from the free semiring of trace sets (with union and
concatenation) to the tropical semiring.

- Overlaps `LEAN-ROADMAP.md` L2 (firing is the incidence column) and L3
  (invariants are conserved along runs). Reuse `Trans P` / `Net P` from
  `InvariantLift.lean` where the `Int` encoding fits, and bridge ℕ markings to
  it rather than keeping two firing rules.
- Theorems: `fire_enabled_nonneg`, `summary_append` (homomorphism),
  `summary_union` (⊕ on trace sets).

### 2. The three equalities (done 2026-12-01, run 17cb00be)

- **Past:** `TraceEq (N₁,m₁) (N₂,m₂)`: same set of finite firing sequences
  (an inductive `Run`).
- **Future:** `Bisim`: there exists a relation R that is a bisimulation
  (transfer in both directions, with matched labels). `Bisimilar` is the union
  of all such R; it is an equivalence.
- **Present:** `NetIso`: bijections on places and transitions that preserve
  pre, post and the marking.
- Theorems: `iso_bisim : NetIso → Bisimilar`,
  `bisim_traceEq : Bisimilar → TraceEq`, and the counterexample
  `¬ (TraceEq → Bisimilar)` on `a.(b+c)` vs `a.b + a.c`, encoded as two small
  labelled nets. That counterexample is the formal reason the codegen
  oracle's bounded trace checks *approximate* bisimulation rather than
  establish it.
- Lemma tying in layer 1: trace-equivalent nets give the same tropical
  summary of every trace.
- Optional: on a finite reachable state space, a bisimulation restricted to
  the reachable states suffices (this feeds layer 7).

### 3. Canonicity (KEY): done 2026-12-01

Read a net as a coalgebra `X → F X` of a step functor
`F X = 𝒫_fin(Label × X)`. Each transition fires deterministically, so the LTS
is image-finite.

- **Future side:** bisimilarity equals equality of images in the final
  coalgebra. Mathlib is off limits, so build the final coalgebra concretely,
  as the limit of the terminal sequence (behaviours as compatible families of
  depth-n trees, or as ⋂ₙ of the n-step bisimilarities `~ₙ`). Image-finiteness
  makes ω steps enough (the Hennessy–Milner argument). Theorems:
  `bisimilar_iff_unfold_eq` (built as `Conf.bisimilar_iff_unfoldω_eq`) and `final_unique` (every coalgebra has exactly
  one morphism into the final one).
- **Past side:** traces and tropical summaries factor through the
  initial-algebra side, the free monoid on labels. The trace semantics is
  the unique monoid homomorphism out of it, and the tropical summary
  factors through that. Theorem: `summary_factors_through_traces`.
- **Present side:** iso is equality in the category of nets with a marking,
  up to the groupoid of relabellings.
- **Result:** each tense's equality is *the* canonical equality for that
  tense: the kernel of the unique map to the final coalgebra (future), the
  kernel of the unique monoid homomorphism (past), and isomorphism (present).
  This layer turns the thesis into a theorem.

**As proved (2026-12-01, `Tense/Canonicity.lean`, `Tense/Tropical.lean`).**
`Z` (`Final`) is the limit of the terminal sequence of depth-n behaviours.
`unfoldω` is a coalgebra morphism into `Z` for every image-finite coalgebra
(`unfoldω_isHom`), and it is the only one for *any* coalgebra
(`final_unique`). Bisimilarity is exactly equality in `Z` for nets with a
finite list of transitions (`Conf.bisimilar_iff_unfoldω_eq`; the roadmap's
`bisimilar_iff_unfold_eq`). The ω-approximation (Hennessy–Milner) lemma
(`hbisimilar_iff_forall_approx`, `~ = ⋂ₙ ~ₙ`; the modal logic is not
formalized) needs image-finiteness, and `InfBranch` shows it fails without it: every
`~ₙ` holds and bisimilarity does not. Past: `Path` is the unique monoid
homomorphism from the free monoid to relations (`path_unique`, a real
universal property), and `TraceEq` is, by definition, equality of the
languages `∃ e, Path c w e` (`traceEq_iff_trace_eq` and
`summary_factors_through_traces` are definitional one-liners). The tropical summary
factors through the trace set and is a semiring homomorphism on finite
languages (`sigma_*`). Present: `isomorphic_iff_relabel` (the relabelling
groupoid). All three are collected in `canonical_equalities`.
**Honest scope:** `Z` is not itself image-finite. The claim proved is "every
image-finite coalgebra has exactly one morphism into Z", not "Z is the final
𝒫_fin-coalgebra". The latter takes ω+ω steps of the terminal sequence
(Worrell); it is cited, not formalized. `Beh` is the terminal sequence of
the full powerset 𝒫 (`Beh (n+1) = Λ → Beh n → Prop`); it coincides with
𝒫_fin's level by level only when Λ is finite. The coalgebraic theory is known (see
`PRIOR-WORK.md`), and Hennessy–Milner already exists in Lean in the
mathlib-based CSLib. What is new here is only the core-Lean packaging for
Petri nets.

### 4. Zipper as a type

**Foundation: `PflowQTT.lean`, rebuilt (2026-12-01): done.** Atkey's Quantitative
Type Theory instantiated with the tropical (max-plus) semiring, reusing
`Tense.Tropical`'s `Trop` as the grade semiring:

- the **past universe**: graded contexts whose grades accumulate tropically
  (⊗ = + along the history, ⊕ = max across alternatives), the left context;
- the **future universe**: the predicate/observer layer (guards and
  observations of what may fire next), used at grade 0 (erased, not
  consumed), the right context;
- the **current marking as the tense boundary**: a primitive type in the
  syntax, not a parameter of the judgements. This is the hole.

The tropical ⊕ is idempotent (max), so context addition bounds *peak* use
rather than counting total use, and contraction becomes free. The rebuild
must state this consequence for token counting explicitly. Targets: the
context algebra and grade-0 weakening, a fragment with `fire` on the
`Marking` type, and a theorem linking a well-typed past term to a firing
sequence whose tropical summary its grade bounds.

**As proved (2026-12-01, `Tense/PflowQTT.lean`).** The simply typed fragment
of Atkey's QTT graded by `Trop`: usage modes (erased or present), grade
vectors on de Bruijn contexts, `Ty.mark` as a primitive type,
`fire t : (x :^{fin (w t)} mark) → mark`, `observe o : (x :^0 mark) → obs`,
and `alt` for choice. **Grades:** both of Atkey's side conditions hold for
`Trop`: it is zero-sum-free (`grade_add_eq_zero`) and has no zero divisors
(`grade_mul_eq_zero`). `no_use_counting` proves the idempotence consequence:
any φ with φ(m+n) = φ m ⊞ φ n is constant from 1 on, so ⊞ bounds peak use and
cannot count it. The history total is counted by ⊠ (`history_counts`). A grade
is therefore a **cost bound, not a linearity certificate**; token
conservation comes from `LNet.fire`. **Metatheory:** grade-exact
substitution (`Has.subst`), weakening at grade 0, contraction as a corollary,
and subject reduction with exact grades (`Has.preserve`). The future uses no
resources (`future_erases`). **Nets:** a past term's grade vector is exactly
the tropical summary of its histories (`past_grade`); every run of it is a
firing sequence and a `Trace`, bounded by that grade (`past_sound`); and every
history is a well-typed past term (`past_complete`). **Zipper:** moving the
hole forward is firing (`Zip.focus_step`, an iff), and the grade multiplies
by the transition's weight (`Zip.step_typed`). **Scope:** non-dependent; no
QCwF semantics; no graded bisimulation (that is layer 5).

The left context is inductive (the fired prefix), the hole is a primitive
marking, and the right context is coinductive (the behaviour from layer 3's
final coalgebra). `plug` and `focus` come with the law that **moving the hole
forward is firing a transition**: `focus (step z t) = fire t (focus z)`, and
the fired transition is appended to the left context. QTT grades live on the
left context (the past is what was used). The grade structure comes from
the rebuilt `PflowQTT.lean` above, and layer 5 makes it quantitative. This relates to `LEAN-ROADMAP.md` L18 (the zipper is a comonad,
parked); this layer states the zipper laws, not the comonad.

### 5. Quantities (deferred: hardest)

QTT grades in the tropical semiring, tied to token counts. Weighted / graded
bisimulation, where matched steps must agree on grade. Optionally a rate /
ODE semantics (continuous relaxation), linking to go-pflow's ODE solver. Needs
layers 3 and 4 first. Already in hand: Atkey's side conditions for `Trop`
are proved, not recalled (`grade_add_eq_zero`, `grade_mul_eq_zero` in
`PflowQTT.lean`), and `no_use_counting` settles that grades bound cost rather
than count tokens.

**As proved (2026-12-02, `Tense/Graded.lean`, run 07d34c3c, branch
`feat/tense-graded`).** No `sorry`, no new axioms. *Grades and tokens.* On
one history (the zipper's left context) the tropical grade at weight
`pre · p` is the number of tokens taken from `p`, and the **tropical balance
equation** `grade_balance` holds: `fin (m p) ⊠ grade_pre = fin (base p) ⊠
grade_post` (from `Fires.balance`, the state equation). On a past term with
choice the grade is the **maximum** over its histories (`past_grade_peak`),
which bounds every run's net loss and gain at `p`
(`runs_deficit_le_grade`, `runs_surplus_le_grade`). **Negative:** a total
count is not a function of the grade (`no_total_count`, Lean counterexample
`fire true x` vs `fire true x ⊕ fire false x`, both graded `fin 1`, totals 1
and 2). What breaks is the idempotence of `⊞`; Atkey's conditions do not.
**The exact-count grading** is the dual numbers `ℕ[ε]/ε²` (`Dual`, Eisner's
expectation semiring): `past_count` (grade = number of histories, total
tokens). It costs two things, both proved: a zero divisor (`ε² = 0`), so
Atkey's second condition holds only on the realisable subsemiring
(`Dual.mul_eq_zero_of_real`), and the count is not a function of the trace
set (`dsum_not_setlike`). `Has` is not re-instantiated at `Dual`.
*Graded bisimulation* (`GBisimilar`, matched steps carry equal grades):
it is plain bisimilarity over `(label, grade)`
(`gbisimilar_iff_bisimilar_graded`). It is an equivalence, it implies plain
bisimilarity (`GBisimilar.bisimilar`), and the inclusion is strict at the
token-cost grading (`gbisimilar_strict`: a self-loop vs an arc-free
transition). Layer 3: `gbisimilar_iff_beh_eq` (equality in `Z` over `Λ × ℕ`).
Layer 7: `IsGBisim.costBound_iff` (a graded-bisimilar backend meets exactly
the net's cost bounds), which plain bisimilarity does not give
(`bisimilar_not_costBound`), and a `≤` cost-simulation variant
(`IsCostSim.costBound`). `GBisimilar.grades_agree`: same label words with the
same left-context grades. **Open:** PflowQTT generalized over a
`SemiringStr` (so that `Has` runs at `Dual`); a graded `Backend.Correct` in
`Codegen.lean`. The rate / ODE relaxation is out of scope (it needs reals,
and mathlib is off limits).

### 6. Composition (KEY), split into two layers (Matt, 2026-12-01)

#### 6a. Gluing: done 2026-12-01

Open nets over a common open boundary `B`, glued by sharing those places
(parallel gluing; the boundary stays open). This is not yet cospan
composition `I → N ← J`, `J → M ← K`, which hides the middle boundary: that
needs a lemma that closing part of the boundary preserves open bisimilarity
(BCEHK Prop 5.1). Both are now proved: `OpenBisimilar.closePart` and
`OpenBisimilar.seq` (2026-12-02, see below). Composition glues components along
the shared boundary places (the pushout; `glue` in `InvariantLift.lean` is
the place-gluing construction already in core Lean). Theorem:
**bisimilarity is a congruence for gluing**: `N₁ ~ N₁'` and `N₂ ~ N₂'`
give `N₁ ;ₚ N₂ ~ N₁' ;ₚ N₂'`, for a boundary-respecting bisimulation (the
boundary's interaction steps are observable). The snap-together views in
pflow bundles rest on this. Relates to `LEAN-ROADMAP.md` L4–L6 (what
survives gluing) and L16 (glue is the pushout).

**As proved (2026-12-01, `Tense/Composition.lean`).** An open net over a
boundary `B` (`ONet Λ B`) has places `B ⊕ X`. Gluing along `B` gives places
`B ⊕ (X₁ ⊕ X₂)` (the pushout, `gluePlaces_pushout`) and transitions
`T₁ ⊕ T₂`; it agrees with `InvariantLift`'s `glue` (`ONet.toNet_glue`), so
`invariant_lift` applies (`ONet.glue_invariant`). **Open bisimilarity**
(`IsOpenBisim`) quantifies over every boundary marking at each related pair,
and matched steps must leave the same boundary marking. It is a congruence
for gluing (`OpenBisimilar.glue`) and closes to plain `Bisimilar` under any
boundary marking (`OpenBisimilar.glue_bisimilar`). Plain `Bisimilar` is not
a congruence (`bisimilar_not_congruence`: an idle component and a drain are
bisimilar on an empty boundary, but not once glued to a source). Neither is
"bisimilar from every boundary marking" (`bisimilar_everywhere_not_congruence`),
because the environment acts *between* steps; so open bisimilarity is
strictly stronger (`openBisimilar_strict`).
This is a mechanised re-presentation in core Lean of a **special case** of a
published result (Baldan–Corradini–Ehrig–Heckel–König, LMCS 2008, Thm 4.9),
not a new theorem. The case: strong firing bisimilarity only; every boundary
place is both input and output; the interface is places only, so there is no
transition synchronisation; the glued net keeps all of `B` open; and the
correspondence of open places is the identity. BCEHK §7 itself matches this
case to its refs [27, 35]. **Cospan composition (2026-12-02).**
`OpenBisimilar.closePart` closes part of the boundary, `B₂` in `B₁ ⊕ B₂`, at a
fixed marking, which then becomes internal and evolves. It maps open
bisimilarity over `B₁ ⊕ B₂` to open bisimilarity over `B₁`. With
`OpenBisimilar.lift`, which widens the boundary, this gives
`OpenBisimilar.seq`. For N over `I ⊕ J` and M over `J ⊕ K`, glued with `J`
then closed, open bisimilarity is a congruence for cospan composition. The
same restrictions apply: strong, bidirectional open places, no transition
synchronisation. Associativity and identity laws for `seq` are open.

#### 6b. Nesting: done 2026-12-01

Nets within nets (Valk's object nets): a token is itself a net, so a place
holds whole models. This is the ontology's *net of nets*, where each node is
a runnable net. Steps are the system net's own firings, the token nets'
autonomous firings, and synchronised firings of both.

- **Nested bisimulation (as planned):** a recursive coinductive equality. Two nested
  states are related when their system-level markings match step for step
  *and* the token nets in corresponding places are themselves nested-bisimilar.
  (What was built is weaker and observational; see "As proved".)
- **Theorem:** nested bisimulation is a congruence for nesting. Replacing a
  token net by a nested-bisimilar one leaves the whole system
  nested-bisimilar.
- **Scope:** bounded nesting depth (an index `d` with depth-0 tokens being
  plain black tokens), so the relation is defined by recursion on `d` over a
  coinductive core at each level and stays decidable under layer 7's
  finite-state conditions.
- **Decidability is fragile here, even when each level is bounded.**
  Bounding every level's net is not the same as bounding the whole system.
  Token nets can be created, copied and moved, so the number of live
  instances, and with it the global state space, can grow without limit,
  and for nested nets in general reachability and related questions are
  undecidable. The decidable fragment has to bound depth *and* the number of
  token-net instances per place (or the total state), and the Lean statement
  must say exactly which bound it assumes.
- Needs 6a's congruence argument; its worker starts after 6a lands.

**As proved (2026-12-01, `Tense/Nesting.lean`).** Depth-0 tokens are black
tokens (`Tok Λ 0 = PUnit`). A depth-(d+1) token is a system net whose places
hold lists of depth-d tokens up to permutation (`Tok Λ (d+1) = SConf Λ (Tok Λ d)`).
Steps are system firings (which move, copy or drop consumed tokens by
position, or create one from a template), synchronised firings, and
autonomous token firings. `NBisim d` is defined by recursion on `d`, as
bisimulation up to `TokEq` at each level. By `NBisim.spec` / `.iff_bisimOn`
it **is** strong bisimilarity of the flattened depth-d LTS: an observational
equivalence of the whole system, not a token-by-token structural equality.
Related states need not share a system net or have matching token multisets.
The review's counterexample: a dead system holding one copy of a dead token net is
`NBisim 2` to the same system holding two copies. The token-wise
correspondence (same system net, token multisets matched one-to-one up to
permutation, matched tokens in `NBisim d`) is `TokEq`, which is what the
congruence *assumes*. At every depth `NBisim d` is an equivalence. At depth 1 it is exactly
`Tense.Bisimilar` (`NBisim.one_iff`). The substance is the **congruence**:
`TokEq (NBisim d) ⊆ NBisim (d+1)`: replacing token nets by nested-bisimilar
ones keeps the system nested-bisimilar (`NBisim.congr`, `NBisim.replace`).
**Scope:** this holds because system transitions never inspect token
identity. It is for *this* object-net variant, which departs from
Valk/Lomazova: there is no horizontal synchronisation, autonomous token steps
are observable under the token's own label, and copying has value semantics.
**Decidability, honestly:** what is proved is a finite-witness lemma, not a
decision procedure. Under an explicit finite global reachable set
(`FiniteReach`), a nested bisimulation may be taken inside the two reachable
lists (`NBisim.finite_witness`, after `NBisim.restrict_reach`). That bounded
depth alone is not enough is a theorem: `depth_bounded_not_finiteReach` is a
depth-2 copy system whose only token net has one reachable state, and it is
still not finite-state, because the system level is unbounded (a
depth-1 unbounded P/T net already makes the bare point). The sufficient
condition for `FiniteReach` must also bound black tokens: bounded depth,
finitely many places, transitions and templates at every level, and a bound
on tokens (net instances *and* black tokens) per place at every level. It is a
remark, not a theorem. The prior-work verdict stands: the bounded-depth
congruence for object nets was not found in the literature (see
`PRIOR-WORK.md`).

### 7. Codegen correctness: done 2026-12-02

A backend is an LTS plus a translation from the net. Theorem: a backend
bisimilar to its net preserves CEL guards (as state predicates closed under
bisimulation) and P-invariants. **Bounded-net soundness:** on a net with a
finite reachable set, a finite check (partition refinement over the
reachability graph) decides bisimilarity. So the codegen oracle (pflow-rs
Solidity / Solana / CosmWasm backends) can be *exact* on bounded nets instead
of approximate. Needs layers 2, 3 and 6a (and 6b for nested backends).

**As proved (2026-12-02, `Tense/Codegen.lean`, run 832213a9).**
A backend is an LTS with an encoding `enc` from markings and a read-back
`read` to markings. `Backend.Correct B g m₀` holds when some bisimulation
between the guarded net (`LNet.GStep`: arc-enabled, the guard `g t m = true`
in Bool, CEL-shaped, and fire) and the backend relates `m₀` to `enc m₀`, and
reads back the marking exactly on related pairs. On every backend-reachable
state, a correct backend:
- accepts a label exactly when some enabled transition with that label passes
  its guard (`accepts_iff_guard`);
- satisfies a state predicate exactly when the net does on its reachable
  markings (`safety_iff`);
- keeps every P-invariant's weighted sum (`invariant`).

Correctness is local (`correct_iff_local`): read-back at the start, every
backend step is a net step, and every net step is matched. **Bounded nets:**
the refinement iteration over a finite cover stabilises after `n₁n₂+1` rounds
(`relIter_stable`). It equals layer 3's `~ₖ` on reachable pairs
(`mem_relIter_iff_approx`). The resulting Bool check is sound and complete
for `Bisimilar` and for `Correct` (`bisimilar_iff_decideBisim`,
`correct_iff_decideCorrect`). The hypotheses are explicit: complete lists of
transitions and places, a backend successor list, and lists covering the
reachable states. `covers_of_closed` checks a cover with a Bool closure test.
**Oracle tie-in** (pflow-rs `docs/conformance-v6.md`): v6 trace replay checks
the clauses of `correct_iff_local` at the states and labels a trace visits.
The gap to exactness is the quantifier over *all* reachable states and labels,
and the decision procedure closes it on bounded nets. The branching gap closes
when both sides are deterministic (`hBisimilar_of_det`), which the oracle
assumes and does not test.

### E1. Worked example: an elementary net (done 2026-12-02)

Shows the layers above applying to one concrete net built with pflow's own
tooling. `tools/gen-examples.sh` seals each model with pflow-xyz's Go sealer
(`cmd/cidprobe`, pinned commit), runs go-pflow `pflow verify --json` (pinned
`v0.36.0`) and exports with `tools/pflow2lean.py`; `--check` regenerates and
fails on drift. The generated `MutexNets.lean` holds the per-model `decide`
checks (closed reachable list, pflow's state count, 1-safety, pflow's
P-invariants), in line with `LEAN-ROADMAP.md`'s rule that D-theorems are
emitted, not typed. `Elementary.lean` applies the general theorems: L1
`invariant_lift`, layer 7 `wsum_reach`, `correct_iff_decideCorrect` and its
corollaries, `bisimilar_iff_decideBisim`, layer 2 `Isomorphic.bisimilar` /
`Bisimilar.traceEq`, layer 8 `canon_eq_of_iso` and `canon_present_eq_iff`.
**What it does not show:** that today's pflow CID names an iso class (it
does not: `cids_differ`); capacity semantics (capacities are outside `LNet`;
this net is proved never to reach them); guards; layer 6a/6b congruences;
that a pflow-rs-generated backend is correct (the backend here is written by
hand). `canon` is brute force: the 5-place, 4-transition net costs about 4 s
of kernel time, and a 7-place net would not be practical.

### E2. Worked example: tic-tac-toe, with win detection (done 2026-12-03)

The second example is a net too large for E1's machinery: pflow-xyz's own
tic-tac-toe model (pinned `91e78dfa`, MIT), with 7,144 reachable markings.
`FinNet.reach` compares markings as functions against a list, and one
`decide` over a few thousand states runs out of kernel memory (measured: over
6 GB), because the kernel holds a declaration's terms until it is done.
`BitNet.lean` therefore changes who searches. The exporter searches, in
Python, and emits a certificate: a search tree of markings as bit sets, each
with its depth, parent and transition. The kernel checks it node by node, in
64 chunks that are separate declarations (`Cert.check_of_cut`), and
`reach_iff` makes the certified set exactly the reachable set. The same
chunking, as the commands `#decide_range` and `#decide_count`, carries the
board checks over all 3^9 boards.

The model needs one reading that pflow supplies outside the net. Win claims
are not forced, so as authored the net plays on past a win and reaches
illegal boards. pflow's game search marks them `auto` ("fire as soon as they
are enabled, before anyone chooses"). That is recorded in
`models/tic-tac-toe.auto.json` and modelled as a priority guard on layer 7's
`GStep`. Both readings are proved. Only the priority reading has exactly the
legal positions (5,478 boards, 6,420 markings with the post-claim ones).
**What it does not show:** that pflow's search, which fires the
lowest-numbered enabled claim, reaches the same set as the
any-enabled-claim guard (it does, since one player's claims lead to the same
marking, but that is stated, not proved); anything about game values or
strategy; `canon` (brute force, not attempted).

### 8. Identity

A canonical form for nets up to iso, so that a CID names an iso class:
`canon N = canon N' ↔ NetIso N N'`. Ties the present-tense equality to
content addressing (ch15 *Identity and content IDs*). The hard direction is
completeness of the canonical labelling, so a sorted-incidence or
refinement-based canonical form with a proved soundness direction comes
first.

### 9. Book revision (Matt, 2026-12-01)

Revise book-pflow-xyz so that its claims cite the Lean theorems here instead
of resting on prose. **Gate:** layers 3, 6a and 6b merged to `main`. Each
chapter revision lands only after every theorem it cites is on `main`,
because merging `main` deploys book.pflow.xyz.

**Coordinate with `refocus-2026-12`; don't fork it.** That branch (run
1a6c722e, on workbit; finished 2026-11-30, 14 signed commits on `ed5ca54`,
pushed, not merged) restructures the whole book: a new Chapter 15 *Identity:
What a Content ID Names*, a new Chapter 21 on BeatScript, seven Parts, the
Epilogue moved to 24, and `REFOCUS-2026-12.md` with 12 open questions for
Matt. No session owns it now; it waits on Matt's answers and merge. Layer 9
is therefore written **on top of `refocus-2026-12`** (or on `main` after it
merges), never against the old chapter layout, and it touches no file the
refocus changed until the refocus is settled.

| Target (refocus layout) | Revision | Cites | Extra gate |
|---|---|---|---|
| Ch 15, *Identity: What a Content ID Names* | CIDs **could** name iso classes: layer 8 proves that hashing `canon` gives the same CID exactly for isomorphic nets (`cid_eq_iff`, up to a hash collision: `iso_or_collision`). Today's serialiser does **not** hash `canon`: it hashes a named presentation, so isomorphic renamings get different CIDs. The chapter must say which, and the strong claim needs a canonical serialiser in pflow-xyz first (outside this repo) | layer 8 (`Canonical.lean`), layer 2 `Isomorphic`, layer 3 `isomorphic_iff_relabel` | layer 8 **done**; the strong claim also needs a pflow-xyz serialiser change (Matt's call) |
| **New chapter: Tense** (Matt 2026-12-02: its own chapter, not a section of Appendix E; plan below) | Rebuild around **one equality per tense** (past = trace equivalence, present = iso, future = bisimilarity, iso ⇒ bisim ⇒ trace, neither converse) with the rebuilt PflowQTT (marking as a primitive type, observers at grade 0, the grade as a cost bound) | layers 1, 2, 3 (`canonical_equalities`), 4 (`PflowQTT.lean`) | the zipper section waits on layer 4 in full; the codegen sentence waits on layer 7 |
| Ch 20 *Dual Implementation and Verification* (ecosystem view), Ch 25 epilogue (Ch 24 before 2026-12-02) ("Where the Same Primitives Already Run"), ZK chapters 12–14 | Name **three witnesses and a fourth** (Matt 2026-12-02: "ZK is 4th"; Lean is already one of the three, not a fourth). Proposed wording below | layers 2, 3, 6a; 7 for the oracle's exactness | **taste item for Matt**, see below |
| Composition (refocus: Ch 19 *composition and refusals*, Appendix E's composition-views evidence, Ch 4) | **Congruence for gluing and nesting**, and the decidability boundary: bisimilarity is undecidable for unbounded P/T nets (Jančar 1995), exact on bounded nets; for nesting, bounded depth alone is not finite-state | 6a `OpenBisimilar.glue`, `bisimilar_not_congruence`; 6b `NBisim.congr`, `depth_bounded_not_finiteReach`; 2 `IsBisim.restrict_reach` | layer 7 for "exact on bounded nets" as a decision procedure (today it is a finite-witness lemma); cite 6a as a mechanised re-presentation of Baldan et al. 2008 (`PRIOR-WORK.md`); cospan congruence is proved (`OpenBisimilar.seq`) in the restricted setting (strong, bidirectional open places, no transition synchronisation); state those restrictions; nested bisimilarity is described as observational (flattened), and `TokEq ⊆ NBisim` is the congruence (review M1) |

#### Taste item: three witnesses and a fourth (proposed, for Matt to confirm)

Neither `main` nor `refocus-2026-12` has a passage that names "three
witnesses" (searched 2026-12-02). The nearest are Ch 20's ecosystem view,
which lists ODE simulation and "Lean / gnark — Kernel-checked theorems, ZK
circuits" on one line, Ch 25's (the Epilogue's) table row *Formal proof*, and the blog post
*Earned Compression* on three formalisms (ODE, max-plus, finite field). Layer 9
would add one short passage to Ch 20, after "The Ecosystem View", and split
the "Lean / gnark" line in the diagram into two lines. The proposed order:

1. **Lean**: the kernel checks the net's claims, meaning its invariants and the
   equalities that say when two models are the same.
2. **ODE simulation**: integrating the net's rates checks its quantitative
   behaviour.
3. **The conformance oracle**: running a generated backend beside the net and
   comparing their traces checks that the backend does what the net does. On
   bounded nets the comparison is exact (layer 7).
4. **ZK, the fourth**: a proof of a different kind. It checks nothing about the
   model. It proves, to someone who cannot see the marking, that a particular
   firing was one the model allows.

Proposed text:

> Three witnesses check that a model means what it says, and a fourth proves
> that it ran. Lean checks the net's claims in a proof kernel: its invariants,
> and the equalities that say when two models are the same. ODE simulation
> checks its quantitative behaviour by integrating its rates. The conformance
> oracle checks that a generated backend does what the net does, by running
> both and comparing what they do. The fourth witness, a zero-knowledge proof,
> is of another kind. It does not check the model. It proves, to someone who
> cannot see the marking, that a particular firing was one the model allows.

"Comparing what they do" becomes "exactly, on bounded nets" once layer 7
lands. Until then the oracle's bounded trace checks approximate bisimilarity
and do not establish it (`traceEq_not_bisimilar`).

#### Plan: the Tense chapter (Matt 2026-12-02: its own chapter)

- **Number and place (proposed):** a new **Chapter 24**, *Past, Present,
  Future: One Equality per Tense*, in a new **Part VIII, What Is Proved**,
  before the Epilogue. The Epilogue moves from 24 to 25 with a redirect, the
  same mechanism the refocus used to move it from 21 to 24. Only one chapter is
  renumbered. The alternative is to place it beside Ch 15 *Identity* in Part
  IV, since iso is the present tense's equality. That renumbers Ch 16–24, about
  100 references; the refocus already raised that cost in its question 2.
- **What moves out of Appendix E:** the section *Tropical Past, Predicate
  Future* moves to the chapter whole, including its table and the three
  paragraphs on the past, the future and the present. Appendix E keeps a
  two-line pointer to it. The "In tense terms" paragraph in *Where the Free
  Structure Stops* stays, because `CLAUDE.md` makes that section the canonical
  statement of the boundary, and it gains a link to the chapter. The glossary
  entry *Tropical past, predicate future* is repointed, and Appendix E's
  reference to "the Metamodel reading (Chapter 24)" becomes Chapter 25.
- **Chapter outline:** start from the three data kinds of the Appendix E table.
  Then give each tense its equality: past = trace equivalence (`TraceEq`, and
  the tropical summary as a homomorphism, `sigma_union` and `sigma_cat`);
  present = iso (`Isomorphic`, `isomorphic_iff_relabel`); future = bisimilarity
  (`Bisimilar`, and `canonical_equalities` through the final coalgebra, under
  image-finiteness). Then cover the chain iso ⇒ bisim ⇒ trace and the a.(b+c)
  counterexample. Then the zipper and PflowQTT: the marking as a primitive
  type, observers at grade 0, and `no_use_counting` (the grade is a cost bound,
  not a linearity certificate). Then a cross-reference to the composition
  results (6a, 6b), and the slogan with its codegen half once layer 7 lands.
- **Editorial rule:** `CLAUDE.md`'s 2026-08-23 rule says the tense-logic
  material was cut. Matt's decision reverses that for tense; the comonad and
  coKleisli material stays cut. The rule's sentence is amended in the same
  landing as the chapter.
- **Coordination:** the chapter is written on top of `refocus-2026-12`, or on
  `main` after the refocus merges, never against the old layout. Gates are
  unchanged: refocus settled, and the theorems it cites on `main`.

Rules for the worker: cite theorems by name and file at a pinned commit;
state each result as strongly as the Lean does and no stronger; label known
results as formalized, not new (`PRIOR-WORK.md`); check every ◦ citation
before it enters a chapter; and run the book's own checks (`mdbook build`,
`go test ./...`, which includes the refocus's link and index tests).

## Merge rules

Workers build on their own branches and report the branch to the merge
captain; they never merge. The captain merges to `main` once
`lake build` is green and `grep -rn sorry PflowProofs/` shows nothing
undocumented. Every `sorry` that remains is named in this file with its
reason. Pushing `main` deploys book.pflow.xyz (the book's in-app webhook), so
only reviewed, building work reaches it.
