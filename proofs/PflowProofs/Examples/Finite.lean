import PflowProofs.Tense.Codegen

/-!
# Finite presented nets: what the pflow exporter targets

Core Lean 4 only.  `tools/pflow2lean.py` turns a pflow.xyz JSON-LD model into
a `FinNet`: layer 1's labelled net `LNet` (`Tense/Net.lean`) together with
complete lists of its places and transitions, an initial marking and a fuel
bound for exploring it.  This module is hand-written and general (it
quantifies over every `FinNet`); the generated file only instantiates it.

## What is here

* `explore`: breadth-first search with fuel, and `explore_sound`: everything
  it returns is reachable.  No hypothesis on the fuel: a run out of fuel
  returns too little, never too much.
* `FinNet.reach_iff`: when the explored list is **closed** under firing (a
  Bool check, `FinNet.closed`, which `decide` evaluates), it is *exactly* the
  set of markings reachable under layer 2's step relation.  Soundness comes
  from `explore_sound`, completeness from layer 7's `covers_of_closed`.  This
  closes, for finite nets, the "computing the reachable list" item that
  layer 7 left open.
* `FinNet.forall_reach`: a Bool check over the list is a theorem about every
  reachable marking.  `one_safe` and `deadlock_free` are the two instances
  the exporter uses.
* **Elementary nets.**  If every reachable marking is 1-safe and every arc has
  weight 0 or 1, a marking *is* a set of places (`ofSet_toSet`) and P/T
  enabling coincides with the condition/event rule of elementary net systems:
  the input places are marked and the output places that are not also inputs
  are empty (`en_enabled_iff`, the contact-free condition).  So the multiset
  semantics of layer 1 and the set semantics of elementary nets agree on the
  reachable markings of such a net, and firing is the set update
  `(m \ pre) ∪ post` (`toSet_fire`).
-/

namespace Pflow
namespace Examples

open Tense

/-! ## Breadth-first search -/

section Explore

variable {S : Type} [DecidableEq S] (succ : S → List S)

/-- Append `y` to `acc` unless it is already there. -/
def insertNew (acc : List S) (y : S) : List S :=
  if y ∈ acc then acc else acc ++ [y]

/-- Breadth-first search: `seen` is the visited list, `fr` the frontier. -/
def explore : Nat → List S → List S → List S
  | 0, seen, _ => seen
  | _ + 1, seen, [] => seen
  | k + 1, seen, x :: fr =>
      let fresh := ((succ x).foldl insertNew []).filter fun y => decide (y ∉ seen)
      explore k (seen ++ fresh) (fr ++ fresh)

theorem mem_foldl_insertNew {y : S} :
    ∀ (l acc : List S), y ∈ l.foldl insertNew acc → y ∈ acc ∨ y ∈ l
  | [], acc, h => Or.inl h
  | z :: l, acc, h => by
    rcases mem_foldl_insertNew l (insertNew acc z) h with h | h
    · unfold insertNew at h
      split at h
      · exact Or.inl h
      · rcases List.mem_append.mp h with h | h
        · exact Or.inl h
        · exact Or.inr (List.mem_cons.mpr (Or.inl (List.mem_singleton.mp h)))
    · exact Or.inr (List.mem_cons_of_mem _ h)

/-- **Everything `explore` returns satisfies any property that holds on its
inputs and is closed under `succ`.**  With "reachable from the start" as the
property, this is the soundness of the search. -/
theorem explore_sound (R : S → Prop) (hR : ∀ x, R x → ∀ y ∈ succ x, R y) :
    ∀ (k : Nat) (seen fr : List S), (∀ x ∈ seen, R x) → (∀ x ∈ fr, R x) →
      ∀ x ∈ explore succ k seen fr, R x
  | 0, seen, _, hs, _ => by simpa [explore] using hs
  | _ + 1, seen, [], hs, _ => by simpa [explore] using hs
  | k + 1, seen, x :: fr, hs, hf => by
    have hfresh : ∀ y ∈ ((succ x).foldl insertNew []).filter (fun y => decide (y ∉ seen)),
        R y := by
      intro y hy
      rcases mem_foldl_insertNew (succ x) [] (List.mem_filter.mp hy).1 with h | h
      · cases h
      · exact hR x (hf x List.mem_cons_self) y h
    exact explore_sound R hR k _ _
      (fun y hy => (List.mem_append.mp hy).elim (hs y) (hfresh y))
      (fun y hy => (List.mem_append.mp hy).elim
        (fun h => hf y (List.mem_cons_of_mem _ h)) (hfresh y))

theorem explore_mono {x : S} :
    ∀ (k : Nat) (seen fr : List S), x ∈ seen → x ∈ explore succ k seen fr
  | 0, _, _, h => by simpa [explore] using h
  | _ + 1, _, [], h => by simpa [explore] using h
  | k + 1, _, _ :: _, h => explore_mono k _ _ (List.mem_append_left _ h)

end Explore

/-! ## P-invariants, checked as a Bool -/

/-- `yᵀC = 0` on every column, as a Bool (`decide` evaluates it). -/
def invB {P : Type} (L : List P) (N : Net P) (y : P → Int) : Bool :=
  N.all fun t => decide (sumOver L (fun p => y p * t.col p) = 0)

theorem isInvariant_of_invB {P : Type} {L : List P} {N : Net P} {y : P → Int}
    (h : invB L N y = true) : IsInvariant L N y := by
  intro t ht
  simp only [invB, List.all_eq_true, decide_eq_true_eq] at h
  exact h t ht

theorem sumOver_congr_mem {P : Type} : ∀ (L : List P) {g h : P → Int},
    (∀ p ∈ L, g p = h p) → sumOver L g = sumOver L h
  | [], _, _, _ => rfl
  | p :: L, g, h, H => by
    have ih := sumOver_congr_mem L fun q hq => H q (List.mem_cons_of_mem _ hq)
    simp only [sumOver, List.map_cons, List.sum_cons] at ih ⊢
    rw [H p List.mem_cons_self, ih]

/-- Every column of `N'` agrees, on the enumerated places, with some column
of `N`, as a Bool. -/
def colsB {P : Type} (L : List P) (N N' : Net P) : Bool :=
  N'.all fun t => N.any fun t' => L.all fun p => decide (t'.col p = t.col p)

/-- A P-invariant carries over to a net whose every column agrees, on the
enumerated places, with some column of the first. -/
theorem isInvariant_of_cols {P : Type} {L : List P} {N N' : Net P} {y : P → Int}
    (h : IsInvariant L N y) (hc : colsB L N N' = true) :
    IsInvariant L N' y := by
  intro t ht
  simp only [colsB, List.all_eq_true, List.any_eq_true, decide_eq_true_eq] at hc
  obtain ⟨t', ht', e⟩ := hc t ht
  rw [← h t' ht']
  exact sumOver_congr_mem L fun p hp => by rw [e p hp]

/-! ## Finite presented nets -/

/-- A labelled net with complete lists of its places and transitions, an
initial marking and a fuel bound for `explore`: the shape a serialised model
has, and what `tools/pflow2lean.py` emits. -/
structure FinNet (Λ : Type) where
  N : LNet Λ
  Ps : List N.P
  Ts : List N.T
  hPs : ∀ p, p ∈ Ps
  hTs : ∀ t, t ∈ Ts
  m0 : N.Marking
  fuel : Nat

namespace FinNet

variable {Λ : Type} (X : FinNet Λ)

/-- The configuration the net denotes: layer 1's `Conf` at the initial marking. -/
def toConf : Conf Λ := ⟨X.N, X.m0⟩

/-- Equality of markings, decided on the place list. -/
@[reducible] def decEq : DecidableEq X.N.Marking := X.N.markingDecEq X.Ps X.hPs

/-- The unguarded successor list (pflow models here carry no guards). -/
def next : X.N.Marking → List (Λ × X.N.Marking) := X.N.next (fun _ _ => true) X.Ts X.Ps

/-- Successor markings. -/
def succ (m : X.N.Marking) : List X.N.Marking := (X.next m).map Prod.snd

/-- The explored markings. -/
def reach : List X.N.Marking :=
  @explore _ X.decEq X.succ X.fuel [X.m0] [X.m0]

/-- The explored list is closed under firing (evaluated by `decide`). -/
def closed : Bool := @closedB _ _ X.decEq X.next X.reach

/-- The step relation is the successor list's. -/
theorem mstep_eq : X.N.MStep = Next X.next :=
  X.N.gStep_eq_next (fun _ _ => true) X.hTs X.hPs

/-- **Soundness:** every explored marking is reachable (no hypothesis). -/
theorem reachable_of_mem {m : X.N.Marking} (h : m ∈ X.reach) : RReach X.N.MStep X.m0 m := by
  refine @explore_sound _ X.decEq X.succ (RReach X.N.MStep X.m0) ?_ X.fuel _ _ ?_ ?_ m h
  · intro x hx y hy
    obtain ⟨⟨a, y'⟩, hy', rfl⟩ := List.mem_map.mp hy
    exact hx.step (a := a) (by rw [X.mstep_eq]; exact hy')
  · intro x hx; rw [List.mem_singleton.mp hx]; exact .refl
  · intro x hx; rw [List.mem_singleton.mp hx]; exact .refl

theorem m0_mem_reach : X.m0 ∈ X.reach := by
  unfold reach
  exact @explore_mono _ X.decEq X.succ X.m0 X.fuel _ _ List.mem_cons_self

/-- **Completeness:** a closed explored list contains every reachable marking. -/
theorem mem_of_reachable (hc : X.closed = true) {m : X.N.Marking}
    (h : RReach X.N.MStep X.m0 m) : m ∈ X.reach := by
  rw [X.mstep_eq] at h
  exact @covers_of_closed _ _ X.decEq X.next X.reach X.m0 X.m0_mem_reach hc m h

/-- **The explored list is exactly the reachable set**, once closed. -/
theorem reach_iff (hc : X.closed = true) (m : X.N.Marking) :
    RReach X.N.MStep X.m0 m ↔ m ∈ X.reach :=
  ⟨X.mem_of_reachable hc, X.reachable_of_mem⟩

/-- A Bool check over the explored list is a theorem about every reachable
marking. -/
theorem forall_reach (hc : X.closed = true) {q : X.N.Marking → Bool}
    (h : X.reach.all q = true) : ∀ m, RReach X.N.MStep X.m0 m → q m = true :=
  fun m hm => List.all_eq_true.mp h m (X.mem_of_reachable hc hm)

/-! ### Home state and liveness -/

theorem rreach_trans {S : Type} {s : S → Λ → S → Prop} {x y z : S}
    (h₁ : RReach s x y) (h₂ : RReach s y z) : RReach s x z := by
  induction h₂ with
  | refl => exact h₁
  | step _ hs ih => exact ih.step hs

/-- The markings explored from `m` (the same search, started elsewhere). -/
def reachFrom (m : X.N.Marking) : List X.N.Marking :=
  @explore _ X.decEq X.succ X.fuel [m] [m]

theorem reachable_of_mem_reachFrom {m m' : X.N.Marking} (h : m' ∈ X.reachFrom m) :
    RReach X.N.MStep m m' := by
  refine @explore_sound _ X.decEq X.succ (RReach X.N.MStep m) ?_ X.fuel _ _ ?_ ?_ m' h
  · intro x hx y hy
    obtain ⟨⟨a, y'⟩, hy', rfl⟩ := List.mem_map.mp hy
    exact hx.step (a := a) (by rw [X.mstep_eq]; exact hy')
  · intro x hx; rw [List.mem_singleton.mp hx]; exact .refl
  · intro x hx; rw [List.mem_singleton.mp hx]; exact .refl

/-- From every explored marking the search finds its way back to `m0`. -/
def homeB : Bool :=
  X.reach.all fun m => @List.contains _ (@instBEqOfDecidableEq _ X.decEq) (X.reachFrom m) X.m0

/-- Every transition is enabled at some explored marking. -/
def someEnabledB : Bool :=
  X.Ts.all fun t => X.reach.any fun m => decide (∀ p, p ∈ X.Ps → X.N.pre t p ≤ m p)

/-- **The initial marking is a home state** (the net is reversible): it can be
reached again from every reachable marking. -/
theorem home (hc : X.closed = true) (h : X.homeB = true) :
    ∀ m, RReach X.N.MStep X.m0 m → RReach X.N.MStep m X.m0 := by
  intro m hm
  have hb := X.forall_reach hc h m hm
  letI := X.decEq
  exact X.reachable_of_mem_reachFrom (List.contains_iff_mem.mp hb)

/-- **Liveness (L4):** from every reachable marking, every transition can be
made enabled again.  Needs only the home state and one marking enabling each
transition; neither the search's fuel nor the closure check enters
the second part (explored markings are reachable by soundness). -/
theorem live (hc : X.closed = true) (hh : X.homeB = true) (hl : X.someEnabledB = true) :
    ∀ m, RReach X.N.MStep X.m0 m → ∀ t, ∃ m', RReach X.N.MStep m m' ∧ X.N.Enabled t m' := by
  intro m hm t
  simp only [someEnabledB, List.all_eq_true, List.any_eq_true, decide_eq_true_eq] at hl
  obtain ⟨m', hm', he⟩ := hl t (X.hTs t)
  exact ⟨m', rreach_trans (X.home hc hh m hm) (X.reachable_of_mem hm'),
    fun p => he p (X.hPs p)⟩

/-! ### Elementary (1-safe) nets -/

/-- Every explored marking holds at most one token per place. -/
def oneSafeB : Bool := X.reach.all fun m => X.Ps.all fun p => decide (m p ≤ 1)

/-- Every arc weight is 0 or 1. -/
def weights01B : Bool :=
  X.Ts.all fun t => X.Ps.all fun p => decide (X.N.pre t p ≤ 1) && decide (X.N.post t p ≤ 1)

/-- Some transition is enabled at every explored marking. -/
def deadlockFreeB : Bool :=
  X.reach.all fun m => X.Ts.any fun t => decide (∀ p, p ∈ X.Ps → X.N.pre t p ≤ m p)

/-- **1-safety** on the whole reachable set: the net is elementary. -/
theorem one_safe (hc : X.closed = true) (h : X.oneSafeB = true) :
    ∀ m, RReach X.N.MStep X.m0 m → ∀ p, m p ≤ 1 := by
  intro m hm p
  have := X.forall_reach hc h m hm
  simp only [List.all_eq_true, decide_eq_true_eq] at this
  exact this p (X.hPs p)

theorem weights01 (h : X.weights01B = true) (t : X.N.T) (p : X.N.P) :
    X.N.pre t p ≤ 1 ∧ X.N.post t p ≤ 1 := by
  simp only [weights01B, List.all_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
  exact h t (X.hTs t) p (X.hPs p)

/-- **No reachable deadlock.** -/
theorem deadlock_free (hc : X.closed = true) (h : X.deadlockFreeB = true) :
    ∀ m, RReach X.N.MStep X.m0 m → ∃ t, X.N.Enabled t m := by
  intro m hm
  have := X.forall_reach hc h m hm
  simp only [List.any_eq_true, decide_eq_true_eq] at this
  obtain ⟨t, -, ht⟩ := this
  exact ⟨t, fun p => ht p (X.hPs p)⟩

/-- A marking read as the set of its marked places. -/
def toSet (m : X.N.Marking) : X.N.P → Bool := fun p => decide (m p = 1)

/-- A set of places read as a marking. -/
def ofSet (s : X.N.P → Bool) : X.N.Marking := fun p => if s p then 1 else 0

/-- A 1-safe marking **is** a set of places. -/
theorem ofSet_toSet {m : X.N.Marking} (h : ∀ p, m p ≤ 1) : X.ofSet (X.toSet m) = m := by
  funext p
  have := h p
  simp only [ofSet, toSet]
  by_cases e : m p = 1 <;> simp [e] <;> omega

variable {X}

/-- **Contact-freeness.**  On a 1-safe net with 0/1 arcs, an enabled
transition's output places that are not also inputs are empty: firing never
puts a second token on a place. -/
theorem contact_free (hc : X.closed = true) (h1 : X.oneSafeB = true)
    {m : X.N.Marking} (hm : RReach X.N.MStep X.m0 m)
    {t : X.N.T} (he : X.N.Enabled t m) (p : X.N.P) (hpost : X.N.post t p = 1)
    (hpre : X.N.pre t p = 0) : m p = 0 := by
  have hm' : RReach X.N.MStep X.m0 (X.N.fire t m) := hm.step ⟨t, he, rfl, rfl, rfl⟩
  have := X.one_safe hc h1 _ hm' p
  simp only [LNet.fire, hpost, hpre] at this
  omega

/-- **P/T enabling is the elementary-net-system rule** on every reachable
marking: `t` is enabled iff its input places are marked and its output
places that are not inputs are empty. -/
theorem en_enabled_iff (hc : X.closed = true) (h1 : X.oneSafeB = true)
    (hw : X.weights01B = true) {m : X.N.Marking} (hm : RReach X.N.MStep X.m0 m)
    (t : X.N.T) :
    X.N.Enabled t m ↔
      (∀ p, X.N.pre t p = 1 → m p = 1) ∧
      (∀ p, X.N.post t p = 1 → X.N.pre t p = 0 → m p = 0) := by
  constructor
  · intro he
    refine ⟨fun p hp => ?_, fun p hpost hpre => contact_free hc h1 hm he p hpost hpre⟩
    have := he p
    have := X.one_safe hc h1 m hm p
    omega
  · rintro ⟨hin, -⟩ p
    have := (X.weights01 hw t p).1
    by_cases e : X.N.pre t p = 1
    · have := hin p e
      omega
    · omega

/-- **Firing is the set update** `(m \ pre t) ∪ post t` on every reachable
marking of a 1-safe net with 0/1 arcs. -/
theorem toSet_fire (hc : X.closed = true) (h1 : X.oneSafeB = true)
    (hw : X.weights01B = true) {m : X.N.Marking} (hm : RReach X.N.MStep X.m0 m)
    {t : X.N.T} (he : X.N.Enabled t m) (p : X.N.P) :
    X.toSet (X.N.fire t m) p =
      ((X.toSet m p && !decide (X.N.pre t p = 1)) || decide (X.N.post t p = 1)) := by
  have hm' : RReach X.N.MStep X.m0 (X.N.fire t m) := hm.step ⟨t, he, rfl, rfl, rfl⟩
  have s' := X.one_safe hc h1 _ hm' p
  have s := X.one_safe hc h1 m hm p
  have w := X.weights01 hw t p
  have e := he p
  simp only [toSet, LNet.fire] at s' ⊢
  rw [Bool.eq_iff_iff]
  simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
    decide_eq_false_iff_not]
  constructor
  · intro h
    have := of_decide_eq_true h
    omega
  · intro h
    exact decide_eq_true (by omega)

end FinNet

end Examples
end Pflow
