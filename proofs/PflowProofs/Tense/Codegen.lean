import PflowProofs.Tense.Canonicity
import PflowProofs.Tense.Counterexample

/-!
# Codegen correctness (layer 7)

Core Lean 4 only (no mathlib, no Std/Batteries).

> **The net is the spec up to iso; a backend is correct up to bisimulation.**

## The tense reading

A running net is a zipper `𝓛 × M × 𝓡`: the marking `M` is the present, the
left context the closed past (what has fired), the right context the open
future (what may fire next).  Each tense has its own equality (layers 2 and 3):
PRESENT is isomorphism, PAST is trace equivalence, FUTURE is bisimilarity.

Code generation is a statement about the FUTURE.  A backend (a Solidity
contract, a CosmWasm or Anchor program, a CEL evaluator, an in-process
runtime) is handed a marking, the present, and from then on it must answer
every request the net would answer, refuse every request the net would
refuse, and stay in step forever.  That is a bisimulation between the net's
transition system and the backend's, anchored at the translated start.  The
net itself is only pinned down up to iso, the PRESENT equality: relabelling
places and transitions changes nothing a backend can observe
(`Isomorphic.bisimilar`, layer 2).

## What is proved here

* **Backends.**  `Backend N`: any labelled transition system, with a
  translation `enc` of markings to backend states (deploying at a marking)
  and a read-back `read` of backend states to markings (the getters).  The
  net side is `LNet.GStep N g`: arc enabling plus a Boolean guard per
  transition, the shape of a CEL guard over the marking.
  `Backend.Correct B g m₀` says: some bisimulation relates `m₀` to `enc m₀`,
  and on every related pair the read-back is the marking.
* **Guards are preserved** (`HBisim.accepts_iff`, `HBisim.accepts_along`,
  `HBisim.safety_iff`, `Backend.Correct.accepts_iff_guard`,
  `Backend.Correct.safety_iff`).  At related states the backend accepts a
  label exactly when some transition with that label is arc-enabled and its
  guard is true at the marking; every backend-reachable state is related to a
  net-reachable marking; and a state predicate holds on every net-reachable
  marking iff the backend's reading of it holds on every backend-reachable
  state.
* **P-invariants are preserved** (`LNet.wsum_fire`, `LNet.wsum_reach`,
  `HBisim.invariant_along`, `Backend.Correct.invariant`).  If `y` is a
  P-invariant of the net in the sense of `InvariantLift.IsInvariant`, then
  `Σ_p y p * m p` is constant on reachable markings, and the same weighted sum
  read back from the backend is constant along every backend run from the
  translated start.
* **Correctness is local** (`Backend.correct_iff_local`): a backend is
  correct iff `read (enc m₀) = m₀` and, at every backend-reachable state `s`
  and for every label, each backend step is a net step between the read-backs
  and each net step from `read s` is matched by a backend step reading back to
  its target.
* **Bounded nets: a finite check decides bisimilarity**
  (`decideObs_iff`, `bisimilar_iff_decideBisim`,
  `Backend.correct_iff_decideCorrect`).  Given a finite list covering the
  reachable states of each side, and each side's transitions as a finite
  successor list, the greatest-fixpoint iteration of the bisimulation
  refinement operator over the list of candidate pairs is stable after at
  most `n₁ * n₂` rounds (`relIter_stable`), and the resulting Bool is `true`
  exactly when the two starts are bisimilar (sound and complete).  Its
  `k`-th round is `k`-step bisimilarity `Approx` on reachable pairs
  (`mem_relIter_iff_approx`).  The cover hypothesis can itself be checked by a
  Bool (`covers_of_closed`).  `A0`, `B0` of `Tense/Counterexample.lean` are
  decided not bisimilar by evaluation (`decideBisim_A0_B0`).
* **Where traces suffice** (`HTraceEq.hBisimilar_of_det`): between two
  *deterministic* systems (each label has at most one successor) trace
  equivalence implies bisimilarity.  `B0` is not deterministic (two
  `a`-transitions share an input), which is all `traceEq_not_bisimilar` uses
  (`B0_not_det`).

## The conformance oracle in pflow-rs, precisely

pflow-rs `docs/conformance-v6.md` ("the net is the oracle", at pflow-rs
`0c80157`) and `crates/pflow-tokenmodel/tests/conformance_runtime.rs` hold
every backend to traces.  The generator explores a *bounded* part of the
net's reachability graph from the genesis marking: depth 4 with a beam of 24
states (tier `small`), depth 3 with a beam of 16 (tier `edge`), and a
fixed-seed draw of binding combinations when a domain offers more than a cap.
At every kept state it evaluates every offered transaction against the
net's firing rule, but that is the net checking itself; a backend sees only
the traces `select` cuts from the graph (until every `action|outcome` key and
its edge variants are covered).  The graph is complete (`complete: true`) only
for Ownable and Gate; elsewhere it is a beam search.  Replaying a trace, the
backend must

1. start at the genesis marking (read back);
2. for a valid step, succeed and read back exactly the step's marking, on the
   keys and addresses the trace mentions;
3. for a refused step, fail with the same violation, place and custom error,
   and leave its state alone;
4. after every step, satisfy each shipped P-invariant summed from its own
   storage.

In this file's terms a label is a transaction (a transition with its
bindings) and `read` is the backend's getters.  Clause 1 is
`read (enc m₀) = m₀`.  Clauses 2 and 3 are the two halves of
`Backend.correct_iff_local` at the states the trace visits and for the labels
it sends: clause 2 is "each net step is matched by a backend step reading back
to its target" (with determinism, the backend's one step), and the refusal in
clause 3 is the contrapositive of "each backend step is a net step", since the
net refuses.  Two parts of the oracle are finer than this model and are not
formalized: the violation, place and error a refusal must name, and the event
a valid step must emit.  One part is coarser: the read-back compares only the
keys the trace mentions, not the whole marking.  Clause 4 is
`Backend.Correct.invariant` at the visited states.

What the oracle does **not** check is the quantifier: the local condition at
*every* reachable backend state and for *every* label.  So today it is a
bounded approximation of bisimilarity, in two ways:

* **Coverage.**  It replays chosen runs through a depth- and beam-bounded
  graph; a fault first reachable past the depth, outside the beam, or on a
  label the trace selection did not send is not seen.
* **Branching.**  A trace check sees one run at a time.  For arbitrary
  systems agreement on all traces does not give bisimilarity
  (`traceEq_not_bisimilar`; the witness branches on one label, `B0_not_det`).
  pflow-rs firing is deterministic per transaction (a firing gives one next
  marking or a refusal), and so are contract backends; when both sides are
  deterministic, traces do suffice (`HTraceEq.hBisimilar_of_det`), so the gap
  that remains is coverage, plus the backend's determinism, which the oracle
  assumes and does not test.  Reading back the marking after every step
  (clause 2) is already stronger than comparing traces: it is the
  `read s = m` observation of `Backend.Correct`.

What the theorems here let it check **exactly**: with a list of net markings
covering the reachable ones under the chosen domain (`closedB` checks a
candidate list), the backend's transitions as a successor list, and a list of
backend states covering its reachable ones, `Backend.decideCorrect` is a
finite computation, at most `n_net * n_backend` refinement rounds, whose
`true` is `Backend.Correct` and whose `false` refutes it
(`Backend.correct_iff_decideCorrect`).  `bisimilar_iff_decideBisim` is the same
for two nets.  The `complete: true` graphs are the case where the
domain-bounded exploration is the whole reachable set.  The statement is then
relative to that finite domain of bindings (the labels): a transaction the
domain never offers is never compared, and that is the honest scope.

**Hypotheses, stated where they are used.**  Finite transitions: each side
gives its steps as a successor list (`Next next`; a backend's `hB`), for nets
built from complete lists of transitions and places (`hTs`, `hPs`).  Finite
state: a list covering each side's reachable states (`cov₁`, `cov₂`, `covN`,
`covB`).  Decidable equality of labels and states (for markings, built from
the place list, `LNet.markingDecEq`).  Nothing here bounds a backend's real
state space; a backend whose reachable states cannot be listed is outside the
decision procedure, though every non-decision theorem still applies to it.
-/

namespace Pflow
namespace Tense

universe u v

variable {Λ : Type}

/-! ## 1. Transition systems: reachability, traces, observed bisimulation -/

section LTS

variable {S : Type u} {S₁ : Type u} {S₂ : Type v}

/-- Reachability in an arbitrary labelled transition system. -/
inductive RReach (s : S → Λ → S → Prop) (x₀ : S) : S → Prop
  | refl : RReach s x₀ x₀
  | step {x y : S} {a : Λ} : RReach s x₀ x → s x a y → RReach s x₀ y

/-- Bisimilarity *inside an observation* `O`: some bisimulation contained in
`O` relates `x` and `y`.  With `O` everywhere true this is `HBisimilar`. -/
def ObsBisimilar (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop)
    (O : S₁ → S₂ → Prop) (x : S₁) (y : S₂) : Prop :=
  ∃ R, HBisim s₁ s₂ R ∧ (∀ u v, R u v → O u v) ∧ R x y

variable {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}

theorem obsBisimilar_true_iff {x : S₁} {y : S₂} :
    ObsBisimilar s₁ s₂ (fun _ _ => True) x y ↔ HBisimilar s₁ s₂ x y :=
  ⟨fun ⟨R, h, _, r⟩ => ⟨R, h, r⟩, fun ⟨R, h, r⟩ => ⟨R, h, fun _ _ _ => trivial, r⟩⟩

/-- Heterogeneous form of `IsBisim.restrict_reach` (layer 2): a bisimulation
cut down to the pairs reachable from a start pair is still a bisimulation. -/
theorem HBisim.restrict_reach {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    (x₀ : S₁) (y₀ : S₂) :
    HBisim s₁ s₂ (fun x y => R x y ∧ RReach s₁ x₀ x ∧ RReach s₂ y₀ y) := by
  rintro x y ⟨r, hx, hy⟩
  obtain ⟨f, b⟩ := hR x y r
  refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
  · obtain ⟨y', hy', r'⟩ := f a x' hs
    exact ⟨y', hy', r', hx.step hs, hy.step hy'⟩
  · obtain ⟨x', hx', r'⟩ := b a y' hs
    exact ⟨x', hx', r', hx.step hx', hy.step hs⟩

/-- Layer 2's `IsBisim.restrict_reach` is the homogeneous instance. -/
theorem restrict_reach_conf {R : Conf Λ → Conf Λ → Prop} (hR : IsBisim R)
    (c₀ d₀ : Conf Λ) :
    IsBisim (fun c d => R c d ∧ Reach c₀ c ∧ Reach d₀ d) :=
  IsBisim.restrict_reach hR c₀ d₀

/-- Every state reachable on the right is related to one reachable on the left. -/
theorem HBisim.reach_right {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    {x₀ : S₁} {y₀ : S₂} (h0 : R x₀ y₀) {y : S₂} (hy : RReach s₂ y₀ y) :
    ∃ x, RReach s₁ x₀ x ∧ R x y := by
  induction hy with
  | refl => exact ⟨x₀, .refl, h0⟩
  | step _ hs ih =>
    obtain ⟨x, hx, r⟩ := ih
    obtain ⟨x', hx', r'⟩ := (hR _ _ r).2 _ _ hs
    exact ⟨x', hx.step hx', r'⟩

/-- Every state reachable on the left is related to one reachable on the right. -/
theorem HBisim.reach_left {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    {x₀ : S₁} {y₀ : S₂} (h0 : R x₀ y₀) {x : S₁} (hx : RReach s₁ x₀ x) :
    ∃ y, RReach s₂ y₀ y ∧ R x y := by
  induction hx with
  | refl => exact ⟨y₀, .refl, h0⟩
  | step _ hs ih =>
    obtain ⟨y, hy, r⟩ := ih
    obtain ⟨y', hy', r'⟩ := (hR _ _ r).1 _ _ hs
    exact ⟨y', hy.step hy', r'⟩

/-- At related states the same labels are accepted (and so the same refused). -/
theorem HBisim.accepts_iff {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    {x : S₁} {y : S₂} (r : R x y) (a : Λ) :
    (∃ x', s₁ x a x') ↔ ∃ y', s₂ y a y' :=
  ⟨fun ⟨x', h⟩ => let ⟨y', h', _⟩ := (hR x y r).1 a x' h; ⟨y', h'⟩,
   fun ⟨y', h⟩ => let ⟨x', h', _⟩ := (hR x y r).2 a y' h; ⟨x', h'⟩⟩

/-- Along every run of the right-hand system, acceptance agrees with some
reachable state of the left. -/
theorem HBisim.accepts_along {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    {x₀ : S₁} {y₀ : S₂} (h0 : R x₀ y₀) {y : S₂} (hy : RReach s₂ y₀ y) :
    ∃ x, RReach s₁ x₀ x ∧ R x y ∧ ∀ a, (∃ x', s₁ x a x') ↔ ∃ y', s₂ y a y' :=
  let ⟨x, hx, r⟩ := hR.reach_right h0 hy
  ⟨x, hx, r, hR.accepts_iff r⟩

/-- **Safety transfers both ways.**  If the right-hand reading `G₂` of a state
predicate agrees with `G₁` on related pairs, then `G₁` holds on every
left-reachable state iff `G₂` holds on every right-reachable state. -/
theorem HBisim.safety_iff {R : S₁ → S₂ → Prop} (hR : HBisim s₁ s₂ R)
    {x₀ : S₁} {y₀ : S₂} (h0 : R x₀ y₀) (G₁ : S₁ → Prop) (G₂ : S₂ → Prop)
    (hG : ∀ x y, R x y → (G₁ x ↔ G₂ y)) :
    (∀ x, RReach s₁ x₀ x → G₁ x) ↔ (∀ y, RReach s₂ y₀ y → G₂ y) := by
  constructor
  · intro h y hy
    obtain ⟨x, hx, r⟩ := hR.reach_right h0 hy
    exact (hG x y r).mp (h x hx)
  · intro h x hx
    obtain ⟨y, hy, r⟩ := hR.reach_left h0 hx
    exact (hG x y r).mpr (h y hy)

/-! ### Traces and determinism -/

/-- Finite label sequences of an arbitrary system (layer 2's `Trace`,
generalised from net configurations). -/
inductive LTrace (s : S → Λ → S → Prop) : S → List Λ → Prop
  | nil (x : S) : LTrace s x []
  | cons {x y : S} {a : Λ} {w : List Λ} : s x a y → LTrace s y w → LTrace s x (a :: w)

/-- Heterogeneous trace equivalence. -/
def HTraceEq (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop) (x : S₁) (y : S₂) :
    Prop :=
  ∀ w, LTrace s₁ x w ↔ LTrace s₂ y w

/-- Each label leads to at most one successor. -/
def Deterministic (s : S → Λ → S → Prop) : Prop :=
  ∀ x a y y', s x a y → s x a y' → y = y'

theorem LTrace.cons_inv {s : S → Λ → S → Prop} {x : S} {a : Λ} {w : List Λ}
    (h : LTrace s x (a :: w)) : ∃ y, s x a y ∧ LTrace s y w := by
  cases h with
  | cons hs ht => exact ⟨_, hs, ht⟩

/-- Layer 2's `Trace` is `LTrace Conf.Step`. -/
theorem trace_iff_lTrace {c : Conf Λ} {w : List Λ} : Trace c w ↔ LTrace Conf.Step c w := by
  constructor
  · intro h
    induction h with
    | nil => exact .nil _
    | cons hs _ ih => exact .cons hs ih
  · intro h
    induction h with
    | nil => exact .nil _
    | cons hs _ ih => exact .cons hs ih

/-- Bisimilar states have the same traces. -/
theorem HBisimilar.htraceEq {x : S₁} {y : S₂} (h : HBisimilar s₁ s₂ x y) :
    HTraceEq s₁ s₂ x y := by
  intro w
  induction w generalizing x y with
  | nil => exact ⟨fun _ => .nil _, fun _ => .nil _⟩
  | cons a w ih =>
    obtain ⟨R, hR, r⟩ := h
    constructor
    · intro hw
      obtain ⟨x', hs, ht⟩ := hw.cons_inv
      obtain ⟨y', hy, r'⟩ := (hR x y r).1 a x' hs
      exact .cons hy ((ih ⟨R, hR, r'⟩).mp ht)
    · intro hw
      obtain ⟨y', hs, ht⟩ := hw.cons_inv
      obtain ⟨x', hx, r'⟩ := (hR x y r).2 a y' hs
      exact .cons hx ((ih ⟨R, hR, r'⟩).mpr ht)

/-- **Between deterministic systems, traces suffice**: trace equivalence is
bisimilarity.  (Without determinism it is not: `traceEq_not_bisimilar`.) -/
theorem HTraceEq.hBisimilar_of_det (d₁ : Deterministic s₁) (d₂ : Deterministic s₂)
    {x : S₁} {y : S₂} (h : HTraceEq s₁ s₂ x y) : HBisimilar s₁ s₂ x y := by
  refine ⟨HTraceEq s₁ s₂, fun x y hxy => ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩, h⟩
  · obtain ⟨y', hy, -⟩ := ((hxy [a]).mp (.cons hs (.nil _))).cons_inv
    refine ⟨y', hy, fun w => ⟨fun hw => ?_, fun hw => ?_⟩⟩
    · obtain ⟨y'', hy'', ht⟩ := ((hxy (a :: w)).mp (.cons hs hw)).cons_inv
      exact d₂ _ _ _ _ hy hy'' ▸ ht
    · obtain ⟨x'', hx'', ht⟩ := ((hxy (a :: w)).mpr (.cons hy hw)).cons_inv
      exact d₁ _ _ _ _ hs hx'' ▸ ht
  · obtain ⟨x', hx, -⟩ := ((hxy [a]).mpr (.cons hs (.nil _))).cons_inv
    refine ⟨x', hx, fun w => ⟨fun hw => ?_, fun hw => ?_⟩⟩
    · obtain ⟨y'', hy'', ht⟩ := ((hxy (a :: w)).mp (.cons hx hw)).cons_inv
      exact d₂ _ _ _ _ hs hy'' ▸ ht
    · obtain ⟨x'', hx'', ht⟩ := ((hxy (a :: w)).mpr (.cons hs hw)).cons_inv
      exact d₁ _ _ _ _ hx hx'' ▸ ht

end LTS

/-- The counterexample's second net branches on `a` (two `a`-transitions share
the input `s0`), which is the only thing that separates traces from
bisimilarity there. -/
theorem B0_not_det : ¬ Deterministic (Conf.Step (Λ := Lab)) := by
  intro d
  have h := d B0 .a B1 B2 (B0_step.mpr (Or.inl ⟨rfl, rfl⟩))
    (B0_step.mpr (Or.inr ⟨rfl, rfl⟩))
  unfold B1 B2 at h
  have h2 : one2 .s1 = one2 .s2 := eq_of_heq (Conf.mk.inj h).2
  exact absurd (congrFun h2 .s1) (by decide)

/-! ## 2. Nets with CEL-style guards, and backends -/

/-- A guard per transition: a Boolean predicate on the marking (the shape of
a CEL guard over the state). -/
abbrev LNet.Guard (N : LNet Λ) := N.T → N.Marking → Bool

/-- A guarded step: some transition with this label is arc-enabled, its guard
is true, and it fires. -/
def LNet.GStep (N : LNet Λ) (g : N.Guard) (m : N.Marking) (a : Λ) (m' : N.Marking) :
    Prop :=
  ∃ t, N.Enabled t m ∧ g t m = true ∧ N.label t = a ∧ m' = N.fire t m

/-- The unguarded step (every guard `true`): layer 2's `Conf.Step` on a fixed net. -/
abbrev LNet.MStep (N : LNet Λ) := N.GStep fun _ _ => true

theorem LNet.conf_step_iff {N : LNet Λ} {m : N.Marking} {a : Λ} {d : Conf Λ} :
    Conf.Step ⟨N, m⟩ a d ↔ ∃ m', N.MStep m a m' ∧ d = ⟨N, m'⟩ := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    exact ⟨_, ⟨t, he, rfl, hl, rfl⟩, rfl⟩
  · rintro ⟨_, ⟨t, he, -, hl, rfl⟩, rfl⟩
    exact ⟨t, he, hl, rfl⟩

/-- Layer 2's `Bisimilar` of two configurations is heterogeneous bisimilarity
of the two nets' marking systems. -/
theorem LNet.bisimilar_iff {N₁ N₂ : LNet Λ} {m₁ : N₁.Marking} {m₂ : N₂.Marking} :
    Bisimilar (⟨N₁, m₁⟩ : Conf Λ) ⟨N₂, m₂⟩ ↔ HBisimilar N₁.MStep N₂.MStep m₁ m₂ := by
  constructor
  · rintro ⟨R, hR, r⟩
    refine ⟨fun x y => R ⟨N₁, x⟩ ⟨N₂, y⟩, fun x y hxy => ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩, r⟩
    · obtain ⟨d, hd, r'⟩ := (hR _ _ hxy).1 a _ (LNet.conf_step_iff.mpr ⟨x', hs, rfl⟩)
      obtain ⟨y', hy, rfl⟩ := LNet.conf_step_iff.mp hd
      exact ⟨y', hy, r'⟩
    · obtain ⟨c, hc, r'⟩ := (hR _ _ hxy).2 a _ (LNet.conf_step_iff.mpr ⟨y', hs, rfl⟩)
      obtain ⟨x', hx, rfl⟩ := LNet.conf_step_iff.mp hc
      exact ⟨x', hx, r'⟩
  · rintro ⟨R, hR, r⟩
    refine ⟨fun c d => ∃ x y, c = ⟨N₁, x⟩ ∧ d = ⟨N₂, y⟩ ∧ R x y, ?_, m₁, m₂, rfl, rfl, r⟩
    rintro c d ⟨x, y, rfl, rfl, hxy⟩
    refine ⟨fun a c' hs => ?_, fun a d' hs => ?_⟩
    · obtain ⟨x', hx, rfl⟩ := LNet.conf_step_iff.mp hs
      obtain ⟨y', hy, r'⟩ := (hR x y hxy).1 a x' hx
      exact ⟨_, LNet.conf_step_iff.mpr ⟨y', hy, rfl⟩, x', y', rfl, rfl, r'⟩
    · obtain ⟨y', hy, rfl⟩ := LNet.conf_step_iff.mp hs
      obtain ⟨x', hx, r'⟩ := (hR x y hxy).2 a y' hy
      exact ⟨_, LNet.conf_step_iff.mpr ⟨x', hx, rfl⟩, x', y', rfl, rfl, r'⟩

/-- An abstract backend for the net `N`: a labelled transition system on its
own states, a translation `enc` of markings to states (deploying at a marking)
and a read-back `read` of states to markings (what its getters report). -/
structure Backend (N : LNet Λ) where
  S : Type
  step : S → Λ → S → Prop
  enc : N.Marking → S
  read : S → N.Marking

variable {N : LNet Λ}

/-- **A correct backend** for the guarded net from `m₀`: some bisimulation
between the net's markings and the backend's states relates `m₀` to the
translated start, and on every related pair the backend reads back the
marking it is related to. -/
def Backend.Correct (B : Backend N) (g : N.Guard) (m₀ : N.Marking) : Prop :=
  ObsBisimilar (N.GStep g) B.step (fun m s => B.read s = m) m₀ (B.enc m₀)

/-- A correct backend is in particular bisimilar to the net via the translation. -/
theorem Backend.Correct.hBisimilar {B : Backend N} {g : N.Guard} {m₀ : N.Marking}
    (h : B.Correct g m₀) : HBisimilar (N.GStep g) B.step m₀ (B.enc m₀) :=
  let ⟨R, hR, _, r⟩ := h
  ⟨R, hR, r⟩

/-- **Correctness is local.**  A backend is correct iff it starts at the
marking it was deployed at, and at every reachable backend state each backend
step is a net step between the read-backs, and each net step from the
read-back is matched by a backend step reading back to its target. -/
theorem Backend.correct_iff_local (B : Backend N) (g : N.Guard) (m₀ : N.Marking) :
    B.Correct g m₀ ↔
      B.read (B.enc m₀) = m₀ ∧
      ∀ s, RReach B.step (B.enc m₀) s → ∀ a,
        (∀ s', B.step s a s' → N.GStep g (B.read s) a (B.read s')) ∧
        (∀ m', N.GStep g (B.read s) a m' → ∃ s', B.step s a s' ∧ B.read s' = m') := by
  constructor
  · rintro ⟨R, hR, hO, r⟩
    refine ⟨hO _ _ r, fun s hs a => ?_⟩
    obtain ⟨m, -, rm⟩ := hR.reach_right r hs
    have e := hO _ _ rm
    subst e
    refine ⟨fun s' hs' => ?_, fun m' hm' => ?_⟩
    · obtain ⟨m', hm', r'⟩ := (hR _ _ rm).2 a s' hs'
      rw [hO _ _ r']
      exact hm'
    · obtain ⟨s', hs', r'⟩ := (hR _ _ rm).1 a m' hm'
      exact ⟨s', hs', hO _ _ r'⟩
  · rintro ⟨h0, hloc⟩
    refine ⟨fun m s => RReach B.step (B.enc m₀) s ∧ B.read s = m, ?_,
      fun _ _ h => h.2, .refl, h0⟩
    rintro m s ⟨hs, rfl⟩
    refine ⟨fun a m' hm' => ?_, fun a s' hs' => ?_⟩
    · obtain ⟨s', hs', e⟩ := (hloc s hs a).2 m' hm'
      exact ⟨s', hs', hs.step hs', e⟩
    · exact ⟨B.read s', (hloc s hs a).1 s' hs', hs.step hs', rfl⟩

/-- **Guards are preserved.**  At every backend state reachable from the
translated start, the backend accepts the label `a` iff some transition
labelled `a` is arc-enabled at the read-back marking and its guard evaluates
to `true` there. -/
theorem Backend.Correct.accepts_iff_guard {B : Backend N} {g : N.Guard} {m₀ : N.Marking}
    (h : B.Correct g m₀) {s : B.S} (hs : RReach B.step (B.enc m₀) s) (a : Λ) :
    (∃ s', B.step s a s') ↔
      ∃ t, N.label t = a ∧ N.Enabled t (B.read s) ∧ g t (B.read s) = true := by
  obtain ⟨R, hR, hO, r⟩ := h
  obtain ⟨m, -, rm⟩ := hR.reach_right r hs
  rw [← hR.accepts_iff rm a, hO _ _ rm]
  exact ⟨fun ⟨_, t, he, hg, hl, _⟩ => ⟨t, hl, he, hg⟩,
         fun ⟨t, hl, he, hg⟩ => ⟨_, t, he, hg, hl, rfl⟩⟩

/-- **Guards are preserved, as safety.**  A state predicate `G` on markings
holds on every net-reachable marking iff it holds on the read-back of every
backend-reachable state. -/
theorem Backend.Correct.safety_iff {B : Backend N} {g : N.Guard} {m₀ : N.Marking}
    (h : B.Correct g m₀) (G : N.Marking → Prop) :
    (∀ m, RReach (N.GStep g) m₀ m → G m) ↔
      (∀ s, RReach B.step (B.enc m₀) s → G (B.read s)) := by
  obtain ⟨R, hR, hO, r⟩ := h
  exact hR.safety_iff r G (fun s => G (B.read s)) (fun m s rm => by rw [hO _ _ rm])

/-! ## 3. P-invariants -/

/-- The weighted sum `Σ_{p ∈ L} y p * m p`. -/
def LNet.wsum (N : LNet Λ) (L : List N.P) (y : N.P → Int) (m : N.Marking) : Int :=
  sumOver L fun p => y p * (m p : Int)

/-- Firing an enabled transition adds its incidence column to the weighted sum. -/
theorem LNet.wsum_fire (N : LNet Λ) (L : List N.P) (y : N.P → Int) {t : N.T}
    {m : N.Marking} (he : N.Enabled t m) :
    N.wsum L y (N.fire t m) =
      N.wsum L y m + sumOver L fun p => y p * ((N.post t p : Int) - N.pre t p) := by
  unfold LNet.wsum
  rw [← sumOver_add]
  apply sumOver_congr
  intro p
  have := he p
  show y p * ((m p - N.pre t p + N.post t p : Nat) : Int) = _
  rw [← Int.mul_add]
  congr 1
  omega

/-- **P-invariants are conserved on the net.**  If `y` is a P-invariant of the
net (`IsInvariant`, layer 1's `InvariantLift`, over a complete list `Ts` of
transitions), its weighted sum is the same at every reachable marking. -/
theorem LNet.wsum_reach (N : LNet Λ) (g : N.Guard) (L : List N.P) (y : N.P → Int)
    (Ts : List N.T) (hTs : ∀ t, t ∈ Ts) (hinv : IsInvariant L (N.toNet Ts) y)
    {m₀ m : N.Marking} (hm : RReach (N.GStep g) m₀ m) :
    N.wsum L y m = N.wsum L y m₀ := by
  induction hm with
  | refl => rfl
  | step _ hs ih =>
    obtain ⟨t, he, -, -, rfl⟩ := hs
    rw [N.wsum_fire L y he, ih]
    have := hinv ⟨fun p => (N.pre t p : Int), fun p => (N.post t p : Int)⟩
      (List.mem_map.mpr ⟨t, hTs t, rfl⟩)
    simp only [Trans.col] at this
    rw [this, Int.add_zero]

/-- **P-invariants are conserved on any bisimilar system**, read through it:
if the system's value `v` agrees with the weighted sum on related pairs, it is
constant along every run from a related start. -/
theorem HBisim.invariant_along {S : Type} {sB : S → Λ → S → Prop} (g : N.Guard)
    {R : N.Marking → S → Prop} (hR : HBisim (N.GStep g) sB R)
    {m₀ : N.Marking} {s₀ : S} (h0 : R m₀ s₀) (L : List N.P) (y : N.P → Int)
    (Ts : List N.T) (hTs : ∀ t, t ∈ Ts) (hinv : IsInvariant L (N.toNet Ts) y)
    (v : S → Int) (hv : ∀ m s, R m s → v s = N.wsum L y m)
    {s : S} (hs : RReach sB s₀ s) : v s = N.wsum L y m₀ := by
  obtain ⟨m, hm, rm⟩ := hR.reach_right h0 hs
  rw [hv m s rm, N.wsum_reach g L y Ts hTs hinv hm]

/-- **P-invariants are preserved by a correct backend**: the invariant's
weighted sum, read back from the backend, is the deployed marking's at every
state of every backend run from the translated start. -/
theorem Backend.Correct.invariant {B : Backend N} {g : N.Guard} {m₀ : N.Marking}
    (h : B.Correct g m₀) (L : List N.P) (y : N.P → Int) (Ts : List N.T)
    (hTs : ∀ t, t ∈ Ts) (hinv : IsInvariant L (N.toNet Ts) y)
    {s : B.S} (hs : RReach B.step (B.enc m₀) s) :
    N.wsum L y (B.read s) = N.wsum L y m₀ := by
  obtain ⟨R, hR, hO, r⟩ := h
  exact hR.invariant_along g r L y Ts hTs hinv (fun s => N.wsum L y (B.read s))
    (fun m s rm => by rw [hO _ _ rm]) hs

/-! ## 4. Bounded systems: a finite check decides bisimilarity

Each side gives its transitions as a finite successor list `next`.  Candidate
pairs are those of `l₁ × l₂` that pass the observation `O`; each round keeps a
pair iff every move of either side is matched, with the same label, by a move
of the other into a pair still kept.  That is the greatest-fixpoint iteration
of the bisimulation refinement operator, run on an explicit finite set. -/

section Decide

variable {S₁ S₂ : Type}

/-- The transition relation given by a successor list. -/
def Next {S : Type} (next : S → List (Λ × S)) : S → Λ → S → Prop :=
  fun x a y => (a, y) ∈ next x

/-- All pairs of two lists. -/
def pairs : List S₁ → List S₂ → List (S₁ × S₂)
  | [], _ => []
  | x :: l₁, l₂ => l₂.map (fun y => (x, y)) ++ pairs l₁ l₂

theorem mem_pairs {l₁ : List S₁} {l₂ : List S₂} {x : S₁} {y : S₂} :
    (x, y) ∈ pairs l₁ l₂ ↔ x ∈ l₁ ∧ y ∈ l₂ := by
  induction l₁ with
  | nil => simp [pairs]
  | cons z l₁ ih =>
    simp only [pairs, List.mem_append, List.mem_map, ih, List.mem_cons, Prod.mk.injEq]
    constructor
    · rintro (⟨y', hy', rfl, rfl⟩ | ⟨hx, hy⟩)
      · exact ⟨Or.inl rfl, hy'⟩
      · exact ⟨Or.inr hx, hy⟩
    · rintro ⟨rfl | hx, hy⟩
      · exact Or.inl ⟨y, hy, rfl, rfl⟩
      · exact Or.inr ⟨hx, hy⟩

theorem length_pairs (l₁ : List S₁) (l₂ : List S₂) :
    (pairs l₁ l₂).length = l₁.length * l₂.length := by
  induction l₁ with
  | nil => simp [pairs]
  | cons z l₁ ih => simp [pairs, ih, Nat.succ_mul, Nat.add_comm]

variable [DecidableEq Λ] [DecidableEq S₁] [DecidableEq S₂]
variable (next₁ : S₁ → List (Λ × S₁)) (next₂ : S₂ → List (Λ × S₂))

/-- One refinement test: every move of `x` is matched by a move of `y` with the
same label into `rel`, and every move of `y` by one of `x`. -/
def matchB (rel : List (S₁ × S₂)) (x : S₁) (y : S₂) : Bool :=
  (next₁ x).all (fun p => (next₂ y).any fun q => decide (p.1 = q.1) && decide ((p.2, q.2) ∈ rel)) &&
  (next₂ y).all (fun q => (next₁ x).any fun p => decide (p.1 = q.1) && decide ((p.2, q.2) ∈ rel))

/-- One round of refinement. -/
def refine (rel : List (S₁ × S₂)) : List (S₁ × S₂) :=
  rel.filter fun p => matchB next₁ next₂ rel p.1 p.2

/-- The `k`-th round, from the observed pairs of `l₁ × l₂`. -/
def relIter (O : S₁ → S₂ → Bool) (l₁ : List S₁) (l₂ : List S₂) : Nat → List (S₁ × S₂)
  | 0 => (pairs l₁ l₂).filter fun p => O p.1 p.2
  | k+1 => refine next₁ next₂ (relIter O l₁ l₂ k)

/-- **The decision function**: run `|l₁| * |l₂|` rounds and look up the start pair. -/
def decideObs (O : S₁ → S₂ → Bool) (l₁ : List S₁) (l₂ : List S₂) (x₀ : S₁) (y₀ : S₂) :
    Bool :=
  decide ((x₀, y₀) ∈ relIter next₁ next₂ O l₁ l₂ (l₁.length * l₂.length))

/-- Plain bisimilarity: the observation is everywhere `true`. -/
def decideBisim (l₁ : List S₁) (l₂ : List S₂) (x₀ : S₁) (y₀ : S₂) : Bool :=
  decideObs next₁ next₂ (fun _ _ => true) l₁ l₂ x₀ y₀

variable {next₁ next₂}

theorem matchB_iff {rel : List (S₁ × S₂)} {x : S₁} {y : S₂} :
    matchB next₁ next₂ rel x y = true ↔
      (∀ a x', (a, x') ∈ next₁ x → ∃ y', (a, y') ∈ next₂ y ∧ (x', y') ∈ rel) ∧
      (∀ a y', (a, y') ∈ next₂ y → ∃ x', (a, x') ∈ next₁ x ∧ (x', y') ∈ rel) := by
  simp only [matchB, Bool.and_eq_true, List.all_eq_true, List.any_eq_true,
    decide_eq_true_eq]
  constructor
  · rintro ⟨f, b⟩
    refine ⟨fun a x' hx => ?_, fun a y' hy => ?_⟩
    · obtain ⟨⟨a', y'⟩, hq, e, hr⟩ := f (a, x') hx
      cases e
      exact ⟨y', hq, hr⟩
    · obtain ⟨⟨a', x'⟩, hp, e, hr⟩ := b (a, y') hy
      cases e
      exact ⟨x', hp, hr⟩
  · rintro ⟨f, b⟩
    refine ⟨fun ⟨a, x'⟩ hx => ?_, fun ⟨a, y'⟩ hy => ?_⟩
    · obtain ⟨y', hq, hr⟩ := f a x' hx
      exact ⟨(a, y'), hq, rfl, hr⟩
    · obtain ⟨x', hp, hr⟩ := b a y' hy
      exact ⟨(a, x'), hp, rfl, hr⟩

theorem mem_refine {rel : List (S₁ × S₂)} {p : S₁ × S₂} :
    p ∈ refine next₁ next₂ rel ↔ p ∈ rel ∧ matchB next₁ next₂ rel p.1 p.2 = true :=
  List.mem_filter

variable {O : S₁ → S₂ → Bool} {l₁ : List S₁} {l₂ : List S₂}

theorem relIter_sub : ∀ {k : Nat} {p : S₁ × S₂},
    p ∈ relIter next₁ next₂ O l₁ l₂ k → p ∈ relIter next₁ next₂ O l₁ l₂ 0
  | 0, _, h => h
  | _+1, _, h => relIter_sub (mem_refine.mp h).1

theorem length_relIter_succ (k : Nat) :
    (relIter next₁ next₂ O l₁ l₂ (k+1)).length ≤ (relIter next₁ next₂ O l₁ l₂ k).length :=
  List.length_filter_le _ _

theorem relIter_eq_of_length (k : Nat)
    (h : (relIter next₁ next₂ O l₁ l₂ (k+1)).length = (relIter next₁ next₂ O l₁ l₂ k).length) :
    relIter next₁ next₂ O l₁ l₂ (k+1) = relIter next₁ next₂ O l₁ l₂ k :=
  List.filter_eq_self.mpr (List.length_filter_eq_length_iff.mp h)

theorem relIter_stable_from {k : Nat}
    (h : relIter next₁ next₂ O l₁ l₂ (k+1) = relIter next₁ next₂ O l₁ l₂ k) :
    ∀ j, relIter next₁ next₂ O l₁ l₂ (k+j) = relIter next₁ next₂ O l₁ l₂ k
  | 0 => rfl
  | j+1 => by
    show refine next₁ next₂ (relIter next₁ next₂ O l₁ l₂ (k+j)) = _
    rw [relIter_stable_from h j]
    exact h

/-- **Stabilisation in at most `|l₁| * |l₂|` rounds.**  Each round only removes
pairs, and there are at most `|l₁| * |l₂|` to remove. -/
theorem relIter_stable :
    relIter next₁ next₂ O l₁ l₂ (l₁.length * l₂.length + 1) =
      relIter next₁ next₂ O l₁ l₂ (l₁.length * l₂.length) := by
  let n := l₁.length * l₂.length
  let len := fun k => (relIter next₁ next₂ O l₁ l₂ k).length
  have h0 : len 0 ≤ n := by
    show ((pairs l₁ l₂).filter _).length ≤ _
    exact Nat.le_trans (List.length_filter_le _ _) (Nat.le_of_eq (length_pairs l₁ l₂))
  -- some round `k ≤ n` does not shrink the list
  have : ∃ k, k ≤ n ∧ len (k+1) = len k := by
    refine Classical.byContradiction fun hne => ?_
    have hlt : ∀ k, k ≤ n → len (k+1) < len k := fun k hk =>
      Nat.lt_of_le_of_ne (length_relIter_succ k) (fun e => hne ⟨k, hk, e⟩)
    have : ∀ k, k ≤ n + 1 → len k + k ≤ len 0 := by
      intro k
      induction k with
      | zero => intro _; exact Nat.le_refl _
      | succ k ih =>
        intro hk
        have := hlt k (Nat.le_of_succ_le_succ hk)
        have := ih (Nat.le_of_succ_le hk)
        omega
    have := this (n+1) (Nat.le_refl _)
    omega
  obtain ⟨k, hk, e⟩ := this
  have hs := relIter_stable_from (relIter_eq_of_length k e)
  obtain ⟨j, hj⟩ := Nat.exists_eq_add_of_le hk
  have hn : l₁.length * l₂.length = k + j := hj
  rw [hn, Nat.add_assoc, hs, hs]

variable {x₀ : S₁} {y₀ : S₂}

/-- Completeness: every pair of reachable states related by an observed
bisimulation survives every round. -/
theorem mem_relIter_of_bisim (cov₁ : ∀ x, RReach (Next next₁) x₀ x → x ∈ l₁)
    (cov₂ : ∀ y, RReach (Next next₂) y₀ y → y ∈ l₂)
    {R : S₁ → S₂ → Prop} (hR : HBisim (Next next₁) (Next next₂) R)
    (hO : ∀ x y, R x y → O x y = true) :
    ∀ k x y, R x y → RReach (Next next₁) x₀ x → RReach (Next next₂) y₀ y →
      (x, y) ∈ relIter next₁ next₂ O l₁ l₂ k := by
  intro k
  induction k with
  | zero =>
    intro x y r hx hy
    exact List.mem_filter.mpr ⟨mem_pairs.mpr ⟨cov₁ x hx, cov₂ y hy⟩, hO x y r⟩
  | succ k ih =>
    intro x y r hx hy
    refine mem_refine.mpr ⟨ih x y r hx hy, matchB_iff.mpr ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩⟩
    · obtain ⟨y', hy', r'⟩ := (hR x y r).1 a x' hs
      exact ⟨y', hy', ih x' y' r' (hx.step hs) (hy.step hy')⟩
    · obtain ⟨x', hx', r'⟩ := (hR x y r).2 a y' hs
      exact ⟨x', hx', ih x' y' r' (hx.step hx') (hy.step hs)⟩

/-- **The decision is sound and complete**: given finite lists covering the
reachable states of both sides, `decideObs` returns `true` exactly when some
bisimulation inside the observation `O` relates the starts. -/
theorem decideObs_iff (cov₁ : ∀ x, RReach (Next next₁) x₀ x → x ∈ l₁)
    (cov₂ : ∀ y, RReach (Next next₂) y₀ y → y ∈ l₂) :
    decideObs next₁ next₂ O l₁ l₂ x₀ y₀ = true ↔
      ObsBisimilar (Next next₁) (Next next₂) (fun x y => O x y = true) x₀ y₀ := by
  unfold decideObs
  rw [decide_eq_true_eq]
  constructor
  · intro h
    let rel := relIter next₁ next₂ O l₁ l₂ (l₁.length * l₂.length)
    refine ⟨fun x y => RReach (Next next₁) x₀ x ∧ RReach (Next next₂) y₀ y ∧ (x, y) ∈ rel,
      ?_, fun x y ⟨_, _, hm⟩ => (List.mem_filter.mp (relIter_sub hm)).2, .refl, .refl, h⟩
    rintro x y ⟨hx, hy, hm⟩
    have hm' : (x, y) ∈ refine next₁ next₂ rel := by
      show (x, y) ∈ relIter next₁ next₂ O l₁ l₂ (l₁.length * l₂.length + 1)
      rw [relIter_stable]
      exact hm
    obtain ⟨f, b⟩ := matchB_iff.mp (mem_refine.mp hm').2
    refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
    · obtain ⟨y', hy', r⟩ := f a x' hs
      exact ⟨y', hy', hx.step hs, hy.step hy', r⟩
    · obtain ⟨x', hx', r⟩ := b a y' hs
      exact ⟨x', hx', hx.step hx', hy.step hs, r⟩
  · rintro ⟨R, hR, hO, r⟩
    exact mem_relIter_of_bisim cov₁ cov₂ hR hO _ _ _ r .refl .refl

/-- Plain bisimilarity, decided. -/
theorem decideBisim_iff (cov₁ : ∀ x, RReach (Next next₁) x₀ x → x ∈ l₁)
    (cov₂ : ∀ y, RReach (Next next₂) y₀ y → y ∈ l₂) :
    decideBisim next₁ next₂ l₁ l₂ x₀ y₀ = true ↔
      HBisimilar (Next next₁) (Next next₂) x₀ y₀ := by
  unfold decideBisim
  rw [decideObs_iff cov₁ cov₂]
  exact ⟨fun ⟨R, h, _, r⟩ => ⟨R, h, r⟩, fun ⟨R, h, r⟩ => ⟨R, h, fun _ _ _ => rfl, r⟩⟩

/-- The `k`-th round is `k`-step bisimilarity (`Approx`, layer 3) on reachable
pairs: the iteration computes the terminal sequence `~ₖ` of the refinement
operator, restricted to the finite reachable part. -/
theorem mem_relIter_iff_approx (cov₁ : ∀ x, RReach (Next next₁) x₀ x → x ∈ l₁)
    (cov₂ : ∀ y, RReach (Next next₂) y₀ y → y ∈ l₂) :
    ∀ k x y, RReach (Next next₁) x₀ x → RReach (Next next₂) y₀ y →
      ((x, y) ∈ relIter next₁ next₂ (fun _ _ => true) l₁ l₂ k ↔
        Approx (Next next₁) (Next next₂) k x y) := by
  intro k
  induction k with
  | zero =>
    intro x y hx hy
    exact ⟨fun _ => trivial, fun _ =>
      List.mem_filter.mpr ⟨mem_pairs.mpr ⟨cov₁ x hx, cov₂ y hy⟩, rfl⟩⟩
  | succ k ih =>
    intro x y hx hy
    rw [show relIter next₁ next₂ (fun _ _ => true) l₁ l₂ (k+1) =
      refine next₁ next₂ (relIter next₁ next₂ (fun _ _ => true) l₁ l₂ k) from rfl,
      mem_refine, matchB_iff]
    constructor
    · rintro ⟨-, f, b⟩
      refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
      · obtain ⟨y', hy', r⟩ := f a x' hs
        exact ⟨y', hy', (ih x' y' (hx.step hs) (hy.step hy')).mp r⟩
      · obtain ⟨x', hx', r⟩ := b a y' hs
        exact ⟨x', hx', (ih x' y' (hx.step hx') (hy.step hs)).mp r⟩
    · intro h
      obtain ⟨f, b⟩ := h
      refine ⟨(ih x y hx hy).mpr (Approx.succ_le ⟨f, b⟩), fun a x' hs => ?_, fun a y' hs => ?_⟩
      · obtain ⟨y', hy', r⟩ := f a x' hs
        exact ⟨y', hy', (ih x' y' (hx.step hs) (hy.step hy')).mpr r⟩
      · obtain ⟨x', hx', r⟩ := b a y' hs
        exact ⟨x', hx', (ih x' y' (hx.step hx') (hy.step hs)).mpr r⟩

end Decide

/-! ### Checking the cover -/

/-- The list is closed under the successor function. -/
def closedB {S : Type} [DecidableEq S] (next : S → List (Λ × S)) (l : List S) : Bool :=
  l.all fun x => (next x).all fun p => decide (p.2 ∈ l)

/-- A closed list containing the start covers every reachable state. -/
theorem covers_of_closed {S : Type} [DecidableEq S] {next : S → List (Λ × S)} {l : List S}
    {x₀ : S} (h0 : x₀ ∈ l) (hc : closedB next l = true) :
    ∀ x, RReach (Next next) x₀ x → x ∈ l := by
  intro x hx
  induction hx with
  | refl => exact h0
  | step _ hs ih =>
    simp only [closedB, List.all_eq_true, decide_eq_true_eq] at hc
    exact hc _ ih _ hs

/-! ### Nets as finite successor lists -/

/-- Equality of markings, decided on a complete list of places. -/
def LNet.markingDecEq (N : LNet Λ) (Ps : List N.P) (hPs : ∀ p, p ∈ Ps) :
    DecidableEq N.Marking := fun m m' =>
  if h : ∀ p, p ∈ Ps → m p = m' p then isTrue (funext fun p => h p (hPs p))
  else isFalse fun e => h fun _ _ => e ▸ rfl

/-- The guarded net's successors: enabledness checked on the place list. -/
def LNet.next (N : LNet Λ) (g : N.Guard) (Ts : List N.T) (Ps : List N.P)
    (m : N.Marking) : List (Λ × N.Marking) :=
  (Ts.filter fun t => decide (∀ p, p ∈ Ps → N.pre t p ≤ m p) && g t m).map
    fun t => (N.label t, N.fire t m)

theorem LNet.gStep_iff_next (N : LNet Λ) (g : N.Guard) {Ts : List N.T} {Ps : List N.P}
    (hTs : ∀ t, t ∈ Ts) (hPs : ∀ p, p ∈ Ps) (m : N.Marking) (a : Λ) (m' : N.Marking) :
    N.GStep g m a m' ↔ (a, m') ∈ N.next g Ts Ps m := by
  simp only [LNet.next, List.mem_map, List.mem_filter, Bool.and_eq_true,
    decide_eq_true_eq, Prod.mk.injEq]
  constructor
  · rintro ⟨t, he, hg, rfl, rfl⟩
    exact ⟨t, ⟨hTs t, fun p _ => he p, hg⟩, rfl, rfl⟩
  · rintro ⟨t, ⟨-, he, hg⟩, rfl, rfl⟩
    exact ⟨t, fun p => he p (hPs p), hg, rfl, rfl⟩

theorem LNet.gStep_eq_next (N : LNet Λ) (g : N.Guard) {Ts : List N.T} {Ps : List N.P}
    (hTs : ∀ t, t ∈ Ts) (hPs : ∀ p, p ∈ Ps) :
    N.GStep g = Next (N.next g Ts Ps) :=
  funext fun m => funext fun a => funext fun m' => propext (N.gStep_iff_next g hTs hPs m a m')

/-- Bisimilarity of two bounded configurations, as a Bool. -/
def LNet.decideBisim [DecidableEq Λ] (N₁ N₂ : LNet Λ) (Ts₁ : List N₁.T) (Ps₁ : List N₁.P)
    (hPs₁ : ∀ p, p ∈ Ps₁) (Ts₂ : List N₂.T) (Ps₂ : List N₂.P) (hPs₂ : ∀ p, p ∈ Ps₂)
    (l₁ : List N₁.Marking) (l₂ : List N₂.Marking) (m₁ : N₁.Marking) (m₂ : N₂.Marking) :
    Bool :=
  letI := N₁.markingDecEq Ps₁ hPs₁
  letI := N₂.markingDecEq Ps₂ hPs₂
  Tense.decideBisim (N₁.next (fun _ _ => true) Ts₁ Ps₁) (N₂.next (fun _ _ => true) Ts₂ Ps₂)
    l₁ l₂ m₁ m₂

/-- **Bounded nets: layer 2's `Bisimilar` is decided by a finite check.**
Hypotheses: complete lists of transitions and places on both sides, and lists
of markings covering each side's reachable markings. -/
theorem bisimilar_iff_decideBisim [DecidableEq Λ] {N₁ N₂ : LNet Λ}
    {Ts₁ : List N₁.T} {Ps₁ : List N₁.P} (hTs₁ : ∀ t, t ∈ Ts₁) (hPs₁ : ∀ p, p ∈ Ps₁)
    {Ts₂ : List N₂.T} {Ps₂ : List N₂.P} (hTs₂ : ∀ t, t ∈ Ts₂) (hPs₂ : ∀ p, p ∈ Ps₂)
    {l₁ : List N₁.Marking} {l₂ : List N₂.Marking} {m₁ : N₁.Marking} {m₂ : N₂.Marking}
    (cov₁ : ∀ m, RReach N₁.MStep m₁ m → m ∈ l₁) (cov₂ : ∀ m, RReach N₂.MStep m₂ m → m ∈ l₂) :
    Bisimilar (⟨N₁, m₁⟩ : Conf Λ) ⟨N₂, m₂⟩ ↔
      N₁.decideBisim N₂ Ts₁ Ps₁ hPs₁ Ts₂ Ps₂ hPs₂ l₁ l₂ m₁ m₂ = true := by
  letI := N₁.markingDecEq Ps₁ hPs₁
  letI := N₂.markingDecEq Ps₂ hPs₂
  have e₁ : N₁.MStep = _ := N₁.gStep_eq_next (fun _ _ => true) hTs₁ hPs₁
  have e₂ : N₂.MStep = _ := N₂.gStep_eq_next (fun _ _ => true) hTs₂ hPs₂
  rw [LNet.bisimilar_iff]
  rw [e₁] at cov₁ ⊢
  rw [e₂] at cov₂ ⊢
  exact (decideBisim_iff cov₁ cov₂).symm

/-- A backend's correctness, as a Bool: the decision with the read-back
observation `read s = m`. -/
def Backend.decideCorrect [DecidableEq Λ] (B : Backend N) [DecidableEq B.S]
    (g : N.Guard) (Ts : List N.T) (Ps : List N.P) (hPs : ∀ p, p ∈ Ps)
    (nextB : B.S → List (Λ × B.S)) (lN : List N.Marking) (lB : List B.S)
    (m₀ : N.Marking) : Bool :=
  letI := N.markingDecEq Ps hPs
  decideObs (N.next g Ts Ps) nextB (fun m s => decide (B.read s = m)) lN lB m₀ (B.enc m₀)

/-- **A backend's correctness is decided by a finite check.**  Hypotheses:
complete lists of the net's transitions and places; the backend's steps as a
successor list `nextB`; lists covering the net's reachable markings and the
backend's reachable states. -/
theorem Backend.correct_iff_decideCorrect [DecidableEq Λ] (B : Backend N) [DecidableEq B.S]
    (g : N.Guard) {Ts : List N.T} {Ps : List N.P} (hTs : ∀ t, t ∈ Ts) (hPs : ∀ p, p ∈ Ps)
    {nextB : B.S → List (Λ × B.S)} (hB : ∀ s a s', B.step s a s' ↔ (a, s') ∈ nextB s)
    {lN : List N.Marking} {lB : List B.S} {m₀ : N.Marking}
    (covN : ∀ m, RReach (N.GStep g) m₀ m → m ∈ lN)
    (covB : ∀ s, RReach B.step (B.enc m₀) s → s ∈ lB) :
    B.Correct g m₀ ↔ B.decideCorrect g Ts Ps hPs nextB lN lB m₀ = true := by
  letI := N.markingDecEq Ps hPs
  have eN := N.gStep_eq_next g hTs hPs
  have eB : B.step = Next nextB :=
    funext fun s => funext fun a => funext fun s' => propext (hB s a s')
  unfold Backend.Correct Backend.decideCorrect
  rw [eN] at covN ⊢
  rw [eB] at covB ⊢
  rw [decideObs_iff covN covB]
  simp only [decide_eq_true_eq]

/-! ### Worked example: the counterexample, decided -/

namespace Example

def Ts1 : List N1.T := [.a, .b, .c]
def Ps1 : List N1.P := [.s0, .s1, .sb, .sc]
def Ts2 : List N2.T := [.a₁, .a₂, .b, .c]
def Ps2 : List N2.P := [.s0, .s1, .s2, .sb, .sc]

theorem hTs1 : ∀ t, t ∈ Ts1 := by
  intro t; cases t <;> repeat (first | exact List.mem_cons_self | apply List.mem_cons_of_mem)
theorem hPs1 : ∀ p, p ∈ Ps1 := by
  intro p; cases p <;> repeat (first | exact List.mem_cons_self | apply List.mem_cons_of_mem)
theorem hTs2 : ∀ t, t ∈ Ts2 := by
  intro t; cases t <;> repeat (first | exact List.mem_cons_self | apply List.mem_cons_of_mem)
theorem hPs2 : ∀ p, p ∈ Ps2 := by
  intro p; cases p <;> repeat (first | exact List.mem_cons_self | apply List.mem_cons_of_mem)

def l1 : List N1.Marking := [one1 .s0, one1 .s1, one1 .sb, one1 .sc]
def l2 : List N2.Marking := [one2 .s0, one2 .s1, one2 .s2, one2 .sb, one2 .sc]

/-- The covers are closed (checked by evaluation). -/
theorem closed1 :
    @closedB _ _ (N1.markingDecEq Ps1 hPs1) (N1.next (fun _ _ => true) Ts1 Ps1) l1 = true := by
  decide

theorem closed2 :
    @closedB _ _ (N2.markingDecEq Ps2 hPs2) (N2.next (fun _ _ => true) Ts2 Ps2) l2 = true := by
  decide

/-- `a.(b + c)` against `a.b + a.c`: the finite check says *not bisimilar*. -/
theorem decideBisim_A0_B0 :
    N1.decideBisim N2 Ts1 Ps1 hPs1 Ts2 Ps2 hPs2 l1 l2 (one1 .s0) (one2 .s0) = false := by
  decide

/-- …and `a.(b + c)` against itself: *bisimilar*. -/
theorem decideBisim_A0_A0 :
    N1.decideBisim N1 Ts1 Ps1 hPs1 Ts1 Ps1 hPs1 l1 l1 (one1 .s0) (one1 .s0) = true := by
  decide

/-- The check agrees with the proof `not_bisimilar_A0_B0`. -/
theorem not_bisimilar_A0_B0' : ¬ Bisimilar A0 B0 := by
  have cov₁ := @covers_of_closed _ _ (N1.markingDecEq Ps1 hPs1) _ l1 (one1 .s0)
    List.mem_cons_self closed1
  have cov₂ := @covers_of_closed _ _ (N2.markingDecEq Ps2 hPs2) _ l2 (one2 .s0)
    List.mem_cons_self closed2
  have e₁ : N1.MStep = _ := N1.gStep_eq_next (fun _ _ => true) hTs1 hPs1
  have e₂ : N2.MStep = _ := N2.gStep_eq_next (fun _ _ => true) hTs2 hPs2
  rw [← e₁] at cov₁
  rw [← e₂] at cov₂
  intro h
  have := (bisimilar_iff_decideBisim hTs1 hPs1 hTs2 hPs2 cov₁ cov₂).mp h
  rw [decideBisim_A0_B0] at this
  cases this

end Example

end Tense
end Pflow
