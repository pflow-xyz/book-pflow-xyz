import PflowProofs.Tense.Net

/-!
# Tense equalities, part 2: one equality per tense

Core Lean 4 only.  See `Tense/Net.lean` for the tense reading and the codegen
slogan: *the net is the spec up to iso; a backend is correct up to bisimulation.*

* PAST    (induction,   left context):  `TraceEq`
* FUTURE  (coinduction, right context): `Bisimilar`
* PRESENT (the hole):                    `Isomorphic`

Proved here: `Bisimilar` is an equivalence relation and is itself the greatest
bisimulation; `Isomorphic → Bisimilar`; `Bisimilar → TraceEq`; trace-equivalent
configurations have the same tropical (max-plus) summary of every trace set.
-/

namespace Pflow
namespace Tense

variable {Λ : Type}

/-! ## PAST: trace equivalence -/

/-- Same finite firing sequences. -/
def TraceEq (c d : Conf Λ) : Prop := ∀ w, Trace c w ↔ Trace d w

theorem TraceEq.refl (c : Conf Λ) : TraceEq c c := fun _ => Iff.rfl
theorem TraceEq.symm {c d : Conf Λ} (h : TraceEq c d) : TraceEq d c :=
  fun w => (h w).symm
theorem TraceEq.trans {c d e : Conf Λ} (h₁ : TraceEq c d) (h₂ : TraceEq d e) :
    TraceEq c e := fun w => (h₁ w).trans (h₂ w)

/-! ### Tropical (max-plus) summary of the past

A trace has a tropical *product* along its length (`⊗ = +` of per-label
weights) and a set of traces has a tropical *sum* (`⊕ = max`) over its members.
We state the sum relationally (no `Option`/`-∞` encoding needed): `k` is the
max-plus summary of a trace set `S` iff it is attained and is an upper bound. -/

/-- Tropical product of a trace: sum of the per-label weights. -/
def tprod (wt : Λ → Nat) (w : List Λ) : Nat := (w.map wt).sum

/-- `k` is the tropical sum (max) of `tprod wt` over the trace set `S`. -/
def IsTropSup (S : List Λ → Prop) (wt : Λ → Nat) (k : Nat) : Prop :=
  (∃ w, S w ∧ tprod wt w = k) ∧ ∀ w, S w → tprod wt w ≤ k

/-- Trace-equivalent configurations have the same tropical summary of any trace:
a trace `w` is a trace of `c` iff of `d`, and its tropical product `tprod wt w`
depends on `w` alone. -/
theorem TraceEq.tprod_agree {c d : Conf Λ} (h : TraceEq c d) (wt : Λ → Nat)
    (w : List Λ) (k : Nat) :
    (Trace c w ∧ tprod wt w = k) ↔ (Trace d w ∧ tprod wt w = k) :=
  and_congr_left' (h w)
where
  and_congr_left' {a b c : Prop} (h : a ↔ b) : (a ∧ c) ↔ (b ∧ c) :=
    ⟨fun ⟨x, y⟩ => ⟨h.mp x, y⟩, fun ⟨x, y⟩ => ⟨h.mpr x, y⟩⟩

/-- Trace-equivalent configurations have the same tropical (max-plus) summary
of their whole past. -/
theorem TraceEq.isTropSup_iff {c d : Conf Λ} (h : TraceEq c d) (wt : Λ → Nat)
    (k : Nat) : IsTropSup (Trace c) wt k ↔ IsTropSup (Trace d) wt k := by
  constructor
  · rintro ⟨⟨w, hw, e⟩, ub⟩
    exact ⟨⟨w, (h w).mp hw, e⟩, fun v hv => ub v ((h v).mpr hv)⟩
  · rintro ⟨⟨w, hw, e⟩, ub⟩
    exact ⟨⟨w, (h w).mpr hw, e⟩, fun v hv => ub v ((h v).mp hv)⟩

/-! ## FUTURE: bisimulation -/

/-- `R` is a (strong) bisimulation: related configurations match each other's
steps, in both directions, with related results. -/
def IsBisim (R : Conf Λ → Conf Λ → Prop) : Prop :=
  ∀ c d, R c d →
    (∀ a c', c.Step a c' → ∃ d', d.Step a d' ∧ R c' d') ∧
    (∀ a d', d.Step a d' → ∃ c', c.Step a c' ∧ R c' d')

/-- Strong bisimilarity: related by some bisimulation (the greatest one). -/
def Bisimilar (c d : Conf Λ) : Prop := ∃ R, IsBisim R ∧ R c d

theorem Bisimilar.refl (c : Conf Λ) : Bisimilar c c :=
  ⟨Eq, fun x y h => by
    subst h
    exact ⟨fun a x' hs => ⟨x', hs, rfl⟩, fun a y' hs => ⟨y', hs, rfl⟩⟩, rfl⟩

theorem Bisimilar.symm {c d : Conf Λ} : Bisimilar c d → Bisimilar d c := by
  rintro ⟨R, hR, h⟩
  refine ⟨fun x y => R y x, fun x y hxy => ?_, h⟩
  obtain ⟨f, b⟩ := hR y x hxy
  exact ⟨fun a x' hs => by
          obtain ⟨y', hy, r⟩ := b a x' hs
          exact ⟨y', hy, r⟩,
        fun a y' hs => by
          obtain ⟨x', hx, r⟩ := f a y' hs
          exact ⟨x', hx, r⟩⟩

theorem Bisimilar.trans {c d e : Conf Λ} :
    Bisimilar c d → Bisimilar d e → Bisimilar c e := by
  rintro ⟨R, hR, h₁⟩ ⟨S, hS, h₂⟩
  refine ⟨fun x z => ∃ y, R x y ∧ S y z, fun x z ⟨y, hxy, hyz⟩ => ?_, ⟨d, h₁, h₂⟩⟩
  obtain ⟨f₁, b₁⟩ := hR x y hxy
  obtain ⟨f₂, b₂⟩ := hS y z hyz
  refine ⟨fun a x' hs => ?_, fun a z' hs => ?_⟩
  · obtain ⟨y', hy, r⟩ := f₁ a x' hs
    obtain ⟨z', hz, s⟩ := f₂ a y' hy
    exact ⟨z', hz, y', r, s⟩
  · obtain ⟨y', hy, s⟩ := b₂ a z' hs
    obtain ⟨x', hx, r⟩ := b₁ a y' hy
    exact ⟨x', hx, y', r, s⟩

/-- `Bisimilar` is an equivalence relation. -/
theorem Bisimilar.equivalence : Equivalence (Bisimilar (Λ := Λ)) :=
  ⟨Bisimilar.refl, Bisimilar.symm, Bisimilar.trans⟩

/-- `Bisimilar` is itself a bisimulation, hence the greatest one. -/
theorem Bisimilar.isBisim : IsBisim (Bisimilar (Λ := Λ)) := by
  intro c d ⟨R, hR, h⟩
  obtain ⟨f, b⟩ := hR c d h
  exact ⟨fun a c' hs => by
          obtain ⟨d', hd, r⟩ := f a c' hs
          exact ⟨d', hd, R, hR, r⟩,
        fun a d' hs => by
          obtain ⟨c', hc, r⟩ := b a d' hs
          exact ⟨c', hc, R, hR, r⟩⟩

theorem Bisimilar.greatest {R : Conf Λ → Conf Λ → Prop} (hR : IsBisim R)
    {c d : Conf Λ} (h : R c d) : Bisimilar c d := ⟨R, hR, h⟩

/-! ## THEOREM 2: bisimilar → trace equivalent (future equality ⇒ past equality) -/

theorem Bisimilar.trace_fwd {c d : Conf Λ} (h : Bisimilar c d) :
    ∀ w, Trace c w → Trace d w := by
  intro w hw
  induction hw generalizing d with
  | nil => exact Trace.nil _
  | cons hs _ ih =>
    obtain ⟨R, hR, hcd⟩ := h
    obtain ⟨d', hd, r⟩ := (hR _ _ hcd).1 _ _ hs
    exact Trace.cons hd (ih ⟨R, hR, r⟩)

theorem Bisimilar.traceEq {c d : Conf Λ} (h : Bisimilar c d) : TraceEq c d :=
  fun w => ⟨h.trace_fwd w, h.symm.trace_fwd w⟩

/-! ## PRESENT: isomorphism of net plus marking -/

/-- A bijection (core Lean has no `Equiv`). -/
structure Bij (α β : Type) where
  toFun : α → β
  invFun : β → α
  left_inv : ∀ x, invFun (toFun x) = x
  right_inv : ∀ y, toFun (invFun y) = y

def Bij.refl (α : Type) : Bij α α := ⟨id, id, fun _ => rfl, fun _ => rfl⟩
def Bij.symm {α β : Type} (e : Bij α β) : Bij β α :=
  ⟨e.invFun, e.toFun, e.right_inv, e.left_inv⟩
def Bij.trans {α β γ : Type} (e : Bij α β) (f : Bij β γ) : Bij α γ :=
  ⟨f.toFun ∘ e.toFun, e.invFun ∘ f.invFun,
   fun x => by simp [Function.comp, f.left_inv, e.left_inv],
   fun y => by simp [Function.comp, e.right_inv, f.right_inv]⟩

/-- An isomorphism of configurations: a relabelling of places and of
transitions that preserves arc weights, labels and the marking. -/
structure ConfIso (c d : Conf Λ) where
  eP : Bij c.N.P d.N.P
  eT : Bij c.N.T d.N.T
  pre : ∀ t p, d.N.pre (eT.toFun t) (eP.toFun p) = c.N.pre t p
  post : ∀ t p, d.N.post (eT.toFun t) (eP.toFun p) = c.N.post t p
  label : ∀ t, d.N.label (eT.toFun t) = c.N.label t
  mark : ∀ p, d.m (eP.toFun p) = c.m p

/-- PRESENT equality: the structure up to relabelling. -/
def Isomorphic (c d : Conf Λ) : Prop := Nonempty (ConfIso c d)

def ConfIso.refl (c : Conf Λ) : ConfIso c c :=
  ⟨Bij.refl _, Bij.refl _, fun _ _ => rfl, fun _ _ => rfl, fun _ => rfl, fun _ => rfl⟩

def ConfIso.symm {c d : Conf Λ} (i : ConfIso c d) : ConfIso d c where
  eP := i.eP.symm
  eT := i.eT.symm
  pre := fun t p => by
    have := i.pre (i.eT.invFun t) (i.eP.invFun p)
    simp only [i.eT.right_inv, i.eP.right_inv] at this
    exact this.symm
  post := fun t p => by
    have := i.post (i.eT.invFun t) (i.eP.invFun p)
    simp only [i.eT.right_inv, i.eP.right_inv] at this
    exact this.symm
  label := fun t => by
    have := i.label (i.eT.invFun t)
    simp only [i.eT.right_inv] at this
    exact this.symm
  mark := fun p => by
    have := i.mark (i.eP.invFun p)
    simp only [i.eP.right_inv] at this
    exact this.symm

def ConfIso.trans {c d e : Conf Λ} (i : ConfIso c d) (j : ConfIso d e) :
    ConfIso c e where
  eP := i.eP.trans j.eP
  eT := i.eT.trans j.eT
  pre := fun t p => by
    show e.N.pre (j.eT.toFun (i.eT.toFun t)) (j.eP.toFun (i.eP.toFun p)) = _
    rw [j.pre, i.pre]
  post := fun t p => by
    show e.N.post (j.eT.toFun (i.eT.toFun t)) (j.eP.toFun (i.eP.toFun p)) = _
    rw [j.post, i.post]
  label := fun t => by
    show e.N.label (j.eT.toFun (i.eT.toFun t)) = _
    rw [j.label, i.label]
  mark := fun p => by
    show e.m (j.eP.toFun (i.eP.toFun p)) = _
    rw [j.mark, i.mark]

theorem Isomorphic.equivalence : Equivalence (Isomorphic (Λ := Λ)) :=
  ⟨fun c => ⟨ConfIso.refl c⟩, fun ⟨i⟩ => ⟨i.symm⟩, fun ⟨i⟩ ⟨j⟩ => ⟨i.trans j⟩⟩

/-- An iso carries enabling across. -/
theorem ConfIso.enabled {c d : Conf Λ} (i : ConfIso c d) (t : c.N.T) :
    c.N.Enabled t c.m → d.N.Enabled (i.eT.toFun t) d.m := by
  intro h q
  have := h (i.eP.invFun q)
  rw [← i.pre t, ← i.mark, i.eP.right_inv] at this
  exact this

/-- An iso carries a step of `c` to a step of `d` with isomorphic results. -/
theorem ConfIso.step {c d : Conf Λ} (i : ConfIso c d) {a : Λ} {c' : Conf Λ}
    (hs : c.Step a c') : ∃ d', d.Step a d' ∧ Isomorphic c' d' := by
  obtain ⟨t, he, hl, rfl⟩ := hs
  refine ⟨⟨d.N, d.N.fire (i.eT.toFun t) d.m⟩,
    ⟨i.eT.toFun t, i.enabled t he, by rw [i.label, hl], rfl⟩,
    ⟨⟨i.eP, i.eT, i.pre, i.post, i.label, fun p => ?_⟩⟩⟩
  show d.N.fire (i.eT.toFun t) d.m (i.eP.toFun p) = c.N.fire t c.m p
  simp only [LNet.fire, i.mark, i.pre, i.post]

/-! ## THEOREM 1: iso → bisimilar (present equality ⇒ future equality) -/

theorem Isomorphic.isBisim : IsBisim (Isomorphic (Λ := Λ)) := by
  intro c d ⟨i⟩
  refine ⟨fun a c' hs => i.step hs, fun a d' hs => ?_⟩
  obtain ⟨d'', hd, ⟨j⟩⟩ := i.symm.step hs
  exact ⟨d'', hd, ⟨j.symm⟩⟩

theorem Isomorphic.bisimilar {c d : Conf Λ} (h : Isomorphic c d) : Bisimilar c d :=
  ⟨Isomorphic, Isomorphic.isBisim, h⟩

/-- Chain of tenses: iso ⇒ bisimilar ⇒ trace-equivalent. -/
theorem Isomorphic.traceEq {c d : Conf Λ} (h : Isomorphic c d) : TraceEq c d :=
  h.bisimilar.traceEq


/-! ## Optional: it suffices to relate the reachable state space

For bounded nets the reachable configurations form a finite set, so a witness of
bisimilarity only needs to relate reachable pairs.  (Full decidability, by
partition refinement over the finite reachability graph, is not formalized.) -/

/-- Reachability by finitely many steps. -/
inductive Reach (c₀ : Conf Λ) : Conf Λ → Prop
  | refl : Reach c₀ c₀
  | step {c d : Conf Λ} {a : Λ} : Reach c₀ c → c.Step a d → Reach c₀ d

/-- A bisimulation restricted to pairs reachable from `c₀`, `d₀` is still a
bisimulation, so bisimilarity of `c₀`, `d₀` is witnessed on reachable states only. -/
theorem IsBisim.restrict_reach {R : Conf Λ → Conf Λ → Prop} (hR : IsBisim R)
    (c₀ d₀ : Conf Λ) :
    IsBisim (fun c d => R c d ∧ Reach c₀ c ∧ Reach d₀ d) := by
  rintro c d ⟨r, hc, hd⟩
  obtain ⟨f, b⟩ := hR c d r
  refine ⟨fun a c' hs => ?_, fun a d' hs => ?_⟩
  · obtain ⟨d', hd', r'⟩ := f a c' hs
    exact ⟨d', hd', r', Reach.step hc hs, Reach.step hd hd'⟩
  · obtain ⟨c', hc', r'⟩ := b a d' hs
    exact ⟨c', hc', r', Reach.step hc hc', Reach.step hd hs⟩

theorem Bisimilar.of_reach {R : Conf Λ → Conf Λ → Prop} (hR : IsBisim R)
    {c₀ d₀ : Conf Λ} (h : R c₀ d₀) :
    ∃ R', IsBisim R' ∧ (∀ c d, R' c d → Reach c₀ c ∧ Reach d₀ d) ∧ R' c₀ d₀ :=
  ⟨_, hR.restrict_reach c₀ d₀, fun _ _ h => h.2, h, Reach.refl, Reach.refl⟩

end Tense
end Pflow
