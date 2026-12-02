import PflowProofs.Examples.Mutex

/-!
# A worked example: an elementary net, from a pflow model to Lean theorems

Core Lean 4 only.  This module takes one concrete net built with pflow's own
tooling and settles its properties in the kernel, then instantiates the
general theorems of layers 2, 3, 7 and 8 on it.

## The net

`proofs/examples/mutex.jsonld` is a pflow.xyz JSON-LD model of two processes
sharing one lock: places `idle_a`, `cs_a`, `idle_b`, `cs_b`, `lock`, and
transitions `enter_a`, `exit_a`, `enter_b`, `exit_b`.  `tools/pflow2lean.py`
generates `PflowProofs/Examples/Mutex.lean` from that file, so the Lean net is
not a hand copy.  The generated module records the CID pflow's own sealer
gives the file (pflow-xyz `internal/seal`).  Two more files are generated
beside it: `mutex-renamed.jsonld` (the same net, places renamed and arcs
listed in another order) and `mutex-nolock.jsonld` (the lock removed).

The net is **elementary**: at most one token per place on every reachable
marking (`Spec.safe`), so a marking is a set of places, and no enabled
transition puts a token on a marked place it does not consume
(`Spec.contact_free`), so the P/T firing rule and the set-based (elementary
net system) firing rule agree on every reachable marking.

## Proved here, by computation (`decide`), with no `sorry`

About `mutex.jsonld` (namespace `Spec`):

* `reachable_iff`: the reachable markings are exactly the three listed by the
  exporter, `{idle_a, idle_b, lock}`, `{cs_a, idle_b}` and `{idle_a, cs_b}`
  (`reach_distinct`: three, not fewer).  The exporter's list is checked, not
  trusted: it is closed under firing (`covers`) and each entry is reached by a
  path the kernel replays (`reach_exact`).
* `safe`: 1-safe (elementary); `contact_free`.
* `inv_a`, `inv_b`, `inv_lock`: the three P-invariants go-pflow reports
  (`idle_a + cs_a`, `idle_b + cs_b`, `cs_a + cs_b + lock`), checked as
  `yᵀC = 0` on the incidence matrix (layer 1's `IsInvariant`), then
  `conserved_*`: constant on every reachable marking, by the **general**
  theorem `LNet.wsum_reach` (layer 7), with no enumeration of states.
* `mutex`: the two processes are never both critical, derived from
  `inv_lock` (the structural route go-pflow's `verify` also takes), and
  `mutex_enum`, the same by enumerating the reachable markings.
* `deadlock_free`, and `live`: every transition can fire again from every
  reachable marking (L4-liveness), from replayed paths back to `m0`
  (`home`).
* `deterministic`: each label has at most one successor, so by
  `HTraceEq.hBisimilar_of_det` (layer 7) trace equivalence with any
  deterministic system already implies bisimilarity: for this net the
  conformance oracle's trace checks lose nothing to branching.

Comparisons, through the library's decision procedures:

* `canon_renamed` (layer 8, `FNet.canon`, computed in the kernel): the renamed
  file has the same canonical form, so it is isomorphic (`iso_renamed`, by the
  completeness theorem `Conf.canon_present_eq_iff`), hence bisimilar and trace
  equivalent (layer 2).  `bisim_renamed_decide` reaches bisimilarity by a second
  route, layer 7's `bisimilar_iff_decideBisim`.
* `cid_renamed_ne`: yet pflow's CIDs of the two files differ.  Today's sealer
  names a presentation, not an iso class, as layer 8 says; this example shows
  it on a real file rather than by reading `seal-cid.mjs`.
* `nolock_not_bisim`: without the lock the net is not bisimilar to the spec
  (`decideBisim` evaluates to `false`), and `nolock_violates` replays the
  path `enter_a, enter_b` to a marking with both processes critical, the
  counterexample go-pflow's `verify` prints.

A backend (layer 7):

* `bit_correct`: the bitmask backend (`Examples.bitBackend`: one word of
  state, enabled when the pre-set's bits are set, firing as
  `(s \ pre) ∪ post`) is `Backend.Correct` for this net, decided by
  `Backend.correct_iff_decideCorrect`.  So the general theorems give it the
  net's properties for free: `bit_mutex` (`Backend.Correct.safety_iff`),
  `bit_conserved` (`Backend.Correct.invariant`), `bit_accepts`
  (`Backend.Correct.accepts_iff_guard`).
* `bit_not_correct_two_permits`: the same backend is **not** correct for the
  same net started with two tokens on `lock`, which is not 1-safe: the
  backend's correctness here is a fact about this elementary net, not about
  the backend alone.

## What does not apply yet

* No general theorem says "1-safe and contact-free ⇒ the bitmask backend is
  correct"; `bit_correct` is decided for this net only (a D-theorem in
  `LEAN-ROADMAP.md`'s sense).
* Gluing (layer 6a) and nesting (6b) are not exercised: the mutex is not
  presented as two processes glued along `lock`.  Doing so needs the exporter
  to read a pflow bundle into `ONet`s.
* The CID recorded in `Mutex.lean` is pflow's, computed outside Lean;
  `FNet.cid_eq_iff` is about `H (canon …)`, which pflow does not compute
  (layer 8, Open).  Nothing here re-derives the CID.
* The export drops capacities.  Because the net is 1-safe without them, the
  capacity-1 semantics has the same reachable markings and steps; that is an
  argument from `safe`, not a separate theorem.
-/

namespace Pflow.Examples.Mutex

open Pflow.Tense Pflow.Examples

namespace Spec

/-! ### The reachable markings -/

theorem closed :
    @closedB _ _ (net.markingDecEq Ps Ps_complete) (net.next (fun _ _ => true) Ts Ps) reach =
      true := by decide

/-- The exporter's list covers every reachable marking. -/
theorem covers : ∀ m, RReach net.MStep m0 m → m ∈ reach :=
  cover Ts_complete Ps_complete List.mem_cons_self closed

theorem replay :
    witnesses.all (fun w => reachesB net Ps w.2.1 m0 w.1) = true := by decide

/-- Every listed marking is reachable (the kernel replays its path). -/
theorem reach_exact : ∀ m ∈ reach, RReach net.MStep m0 m := by
  intro m hm
  obtain ⟨w, hw, rfl⟩ := List.mem_map.mp hm
  exact rreach_of_reachesB Ps_complete ((List.all_eq_true.mp replay) w hw)

/-- **The reachable markings are exactly the listed ones.** -/
theorem reachable_iff (m : net.Marking) : RReach net.MStep m0 m ↔ m ∈ reach :=
  ⟨covers m, reach_exact m⟩

/-- The list has three markings, pairwise distinct: there are exactly three
reachable markings. -/
theorem reach_distinct : reach.length = 3 ∧ reach.Nodup :=
  ⟨rfl, nodup_of_distinctB (N := net) (Ps := Ps) (by decide)⟩

/-! ### Elementary: a marking is a set -/

/-- **1-safe**: every reachable marking has at most one token per place. -/
theorem safe : ∀ m, RReach net.MStep m0 m → ∀ p, m p ≤ 1 := by
  have h := all_of_cover covers (Q := fun m => Ps.all fun p => decide (m p ≤ 1)) (by decide)
  intro m hm p
  have := List.all_eq_true.mp (h m hm) p (Ps_complete p)
  simpa using this

/-- **Contact-free**: an enabled transition never marks a place it does not
consume and that is already marked.  With `safe`, the P/T firing rule is the
elementary (set) firing rule on every reachable marking. -/
theorem contact_free : ∀ m, RReach net.MStep m0 m → ∀ t, net.Enabled t m →
    ∀ p, 0 < net.post t p → net.pre t p = 0 → m p = 0 := by
  have h : ∀ m ∈ reach, ∀ t ∈ Ts, enabledB net Ps t m = true →
      ∀ p ∈ Ps, 0 < net.post t p → net.pre t p = 0 → m p = 0 := by decide
  intro m hm t he p
  exact h m (covers m hm) t (Ts_complete t) (enabledB_of_enabled he) p (Ps_complete p)

/-! ### P-invariants: checked on the incidence matrix, conserved by the general theorem -/

def ya : P → Int | .idle_a => 1 | .cs_a => 1 | _ => 0
def yb : P → Int | .idle_b => 1 | .cs_b => 1 | _ => 0
def ylock : P → Int | .cs_a => 1 | .cs_b => 1 | .lock => 1 | _ => 0

theorem inv_a : IsInvariant Ps (net.toNet Ts) ya := by unfold IsInvariant; decide
theorem inv_b : IsInvariant Ps (net.toNet Ts) yb := by unfold IsInvariant; decide
theorem inv_lock : IsInvariant Ps (net.toNet Ts) ylock := by unfold IsInvariant; decide

theorem conserved_a {m : net.Marking} (hm : RReach net.MStep m0 m) :
    net.wsum Ps ya m = 1 :=
  (net.wsum_reach _ Ps ya Ts Ts_complete inv_a hm).trans (by decide)

theorem conserved_b {m : net.Marking} (hm : RReach net.MStep m0 m) :
    net.wsum Ps yb m = 1 :=
  (net.wsum_reach _ Ps yb Ts Ts_complete inv_b hm).trans (by decide)

theorem conserved_lock {m : net.Marking} (hm : RReach net.MStep m0 m) :
    net.wsum Ps ylock m = 1 :=
  (net.wsum_reach _ Ps ylock Ts Ts_complete inv_lock hm).trans (by decide)

/-! ### Mutual exclusion, two ways -/

/-- **Mutual exclusion**, from the P-invariant `cs_a + cs_b + lock = 1`
(structural: no state is enumerated). -/
theorem mutex {m : net.Marking} (hm : RReach net.MStep m0 m) :
    m .cs_a + m .cs_b ≤ 1 := by
  have h := conserved_lock hm
  simp only [LNet.wsum, sumOver, Ps, ylock, List.map, List.sum_cons, List.sum_nil] at h
  omega

/-- The same, by enumerating the reachable markings. -/
theorem mutex_enum : ∀ m, RReach net.MStep m0 m → m .cs_a + m .cs_b ≤ 1 := by
  have h := all_of_cover covers (Q := fun m => decide (m .cs_a + m .cs_b ≤ 1)) (by decide)
  intro m hm
  simpa using h m hm

/-! ### Progress -/

/-- **Deadlock-free**: every reachable marking enables some transition. -/
theorem deadlock_free : ∀ m, RReach net.MStep m0 m → ∃ a m', net.MStep m a m' := by
  have h := all_of_cover covers (Q := fun m => Ts.any fun t => enabledB net Ps t m) (by decide)
  intro m hm
  obtain ⟨t, -, ht⟩ := List.any_eq_true.mp (h m hm)
  exact ⟨_, _, t, enabled_of_enabledB Ps_complete ht, rfl, rfl, rfl⟩

theorem replay_home :
    witnesses.all (fun w => match w.2.2 with
      | some b => reachesB net Ps b w.1 m0
      | none => false) = true := by decide

/-- **Home marking**: `m0` is reachable again from every reachable marking. -/
theorem home : ∀ m, RReach net.MStep m0 m → RReach net.MStep m m0 := by
  intro m hm
  obtain ⟨w, hw, rfl⟩ := List.mem_map.mp (covers m hm)
  have h := (List.all_eq_true.mp replay_home) w hw
  split at h
  · exact rreach_of_reachesB Ps_complete h
  · cases h

/-- **Live (L4)**: from every reachable marking, every transition can fire
again. -/
theorem live : ∀ m, RReach net.MStep m0 m → ∀ t, ∃ m', RReach net.MStep m m' ∧ net.Enabled t m' := by
  have h : Ts.all (fun t => reach.any fun m => enabledB net Ps t m) = true := by decide
  intro m hm t
  obtain ⟨m', hm', ht⟩ := List.any_eq_true.mp (List.all_eq_true.mp h t (Ts_complete t))
  exact ⟨m', RReach.trans (home m hm) (reach_exact m' hm'), enabled_of_enabledB Ps_complete ht⟩

/-- **Deterministic**: a label names one transition, and firing is a function. -/
theorem deterministic : Deterministic net.MStep := by
  rintro m a m₁ m₂ ⟨t₁, -, -, rfl, rfl⟩ ⟨t₂, -, -, h, rfl⟩
  have : t₂ = t₁ := by cases t₁ <;> cases t₂ <;> first | rfl | cases h
  rw [this]

/-! ### The bitmask backend -/

/-- The backend a generator for elementary nets would emit. -/
abbrev B : Backend net := bitBackend net Ps Ts

theorem bit_closed : closedB (bitNext net Ps Ts) (reach.map (encL net Ps)) = true := by decide

theorem bit_covers : ∀ s, RReach B.step (B.enc m0) s → s ∈ reach.map (encL net Ps) :=
  covers_of_closed (List.mem_map_of_mem List.mem_cons_self) bit_closed

/-- **The bitmask backend is correct for this net**: a bisimulation, reading
back the marking, decided by the finite check. -/
theorem bit_correct : B.Correct (fun _ _ => true) m0 := by
  rw [Backend.correct_iff_decideCorrect B _ Ts_complete Ps_complete
    (nextB := bitNext net Ps Ts) (fun _ _ _ => Iff.rfl) covers bit_covers]
  decide

/-- The backend never has both processes critical (`Backend.Correct.safety_iff`). -/
theorem bit_mutex : ∀ s, RReach B.step (B.enc m0) s → B.read s .cs_a + B.read s .cs_b ≤ 1 :=
  (bit_correct.safety_iff (G := fun m => m .cs_a + m .cs_b ≤ 1)).mp mutex_enum

/-- The backend keeps the lock invariant (`Backend.Correct.invariant`). -/
theorem bit_conserved {s : B.S} (hs : RReach B.step (B.enc m0) s) :
    net.wsum Ps ylock (B.read s) = 1 :=
  (bit_correct.invariant Ps ylock Ts Ts_complete inv_lock hs).trans (by decide)

/-- The backend accepts a label exactly when the net enables a transition with
it (`Backend.Correct.accepts_iff_guard`). -/
theorem bit_accepts {s : B.S} (hs : RReach B.step (B.enc m0) s) (a : Act) :
    (∃ s', B.step s a s') ↔ ∃ t, net.label t = a ∧ net.Enabled t (B.read s) := by
  rw [bit_correct.accepts_iff_guard hs a]
  simp

/-- Two permits on the lock: not 1-safe, and the bitmask backend is wrong. -/
def m0two : net.Marking
  | .lock => 2
  | p => m0 p

theorem bit_not_correct_two_permits : ¬ B.Correct (fun _ _ => true) m0two := by
  intro h
  have h1 := congrFun ((Backend.correct_iff_local B _ m0two).mp h).1 .lock
  revert h1; decide +kernel

end Spec

/-! ### The renamed file: same canonical form, different pflow CID -/

/-- The spec as a numbered presentation (layer 8). -/
def fSpec : FNet Act := Conf.present ⟨Spec.net, Spec.m0⟩ Spec.Ps Spec.Ts
/-- The renamed file as a numbered presentation. -/
def fRenamed : FNet Act := Conf.present ⟨Renamed.net, Renamed.m0⟩ Renamed.Ps Renamed.Ts

set_option maxRecDepth 100000 in
/-- **Same canonical form**, computed in the kernel (`5! · 4!` orderings each). -/
theorem canon_renamed : fSpec.canon Act.code = fRenamed.canon Act.code := by
  decide +kernel

/-- …so the two files are one net up to isomorphism (layer 8 completeness). -/
theorem iso_renamed :
    Isomorphic (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨Renamed.net, Renamed.m0⟩ :=
  (Conf.canon_present_eq_iff Act.code_inj Spec.Ps_nodup Spec.Ps_complete Spec.Ts_nodup
    Spec.Ts_complete Renamed.Ps_nodup Renamed.Ps_complete Renamed.Ts_nodup
    Renamed.Ts_complete).mp
    canon_renamed

/-- …hence bisimilar and trace equivalent (layer 2: iso ⇒ bisim ⇒ trace). -/
theorem bisim_renamed :
    Bisimilar (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨Renamed.net, Renamed.m0⟩ :=
  iso_renamed.bisimilar

theorem traceEq_renamed :
    TraceEq (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨Renamed.net, Renamed.m0⟩ :=
  iso_renamed.traceEq

namespace Renamed

theorem closed :
    @closedB _ _ (net.markingDecEq Ps Ps_complete) (net.next (fun _ _ => true) Ts Ps) reach =
      true := by decide

theorem covers : ∀ m, RReach net.MStep m0 m → m ∈ reach :=
  cover Ts_complete Ps_complete List.mem_cons_self closed
end Renamed

/-- Bisimilarity again, by a second route: layer 7's finite decision. -/
theorem bisim_renamed_decide :
    Bisimilar (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨Renamed.net, Renamed.m0⟩ :=
  (bisimilar_iff_decideBisim Spec.Ts_complete Spec.Ps_complete Renamed.Ts_complete
    Renamed.Ps_complete Spec.covers Renamed.covers).mpr (by decide)

/-- **But pflow's CIDs differ**: today's sealer hashes a named presentation. -/
theorem cid_renamed_ne : Spec.cid ≠ Renamed.cid := by decide

/-! ### Without the lock -/

namespace NoLock

theorem closed :
    @closedB _ _ (net.markingDecEq Ps Ps_complete) (net.next (fun _ _ => true) Ts Ps) reach =
      true := by decide

theorem covers : ∀ m, RReach net.MStep m0 m → m ∈ reach :=
  cover Ts_complete Ps_complete List.mem_cons_self closed

/-- **Mutual exclusion fails**: the kernel replays `enter_a, enter_b`. -/
theorem nolock_violates : ∃ m, RReach net.MStep m0 m ∧ m .cs_a = 1 ∧ m .cs_b = 1 :=
  ⟨_, rreach_of_run Ps_complete (path := [T.enter_a, T.enter_b]) rfl, rfl, rfl⟩
end NoLock

/-- The lock-free net is not bisimilar to the spec (the finite check says
`false`), so not isomorphic either. -/
theorem nolock_not_bisim :
    ¬ Bisimilar (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨NoLock.net, NoLock.m0⟩ := by
  intro h
  have := (bisimilar_iff_decideBisim Spec.Ts_complete Spec.Ps_complete NoLock.Ts_complete
    NoLock.Ps_complete Spec.covers NoLock.covers).mp h
  revert this; decide

theorem nolock_not_iso :
    ¬ Isomorphic (⟨Spec.net, Spec.m0⟩ : Conf Act) ⟨NoLock.net, NoLock.m0⟩ :=
  fun h => nolock_not_bisim h.bisimilar

end Pflow.Examples.Mutex
