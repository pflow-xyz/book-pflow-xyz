import PflowProofs.Tense.Net
import PflowProofs.Tense.Equalities

/-!
# Tense layer 6a: gluing open nets, and the open bisimilarity it preserves

Core Lean 4 only (no mathlib, no Std/Batteries).

## Open nets

An *open net over a boundary `B`* (`ONet Λ B`) is a labelled P/T net whose place
type is `B ⊕ X`: the boundary places `B`, which it shares with its environment,
and its own internal places `X`.  There is one boundary, not two legs.

Gluing `N₁ ⨾ₚ N₂` is **shared-place gluing along a common open boundary**: both
components are over the same `B`, and the composite is again over all of `B`, so
nothing becomes internal.  This is parallel composition with shared places, not
cospan composition.  Cospan composition (`I → N ← J`, `J → M ← K` giving
`I → M ∘ N ← K`, with `J` internal) is `OConf.seq` below: put both components on
the boundary `(I ⊕ K) ⊕ J` (`OConf.lift`), glue, then close `J`
(`OConf.closePart`).

Gluing `N₁ ⨾ₚ N₂` along `B` takes the place set `B ⊕ (X₁ ⊕ X₂)` (the pushout of
`B ⊕ X₁ ← B → B ⊕ X₂`, proved as `gluePlaces_pushout`) and the disjoint union of
the transitions `T₁ ⊕ T₂`; each transition keeps its arcs, read through the
pushout leg.  `toNet_glue` shows this is exactly `Pflow.glue` from
`InvariantLift.lean` (push forward along the legs, then append), so
`invariant_lift` applies to it verbatim (`ONet.glue_invariant`).

## Why plain bisimilarity is not enough

`Tense.Bisimilar` compares *closed* configurations.  It is **not** a congruence
for gluing (`bisimilar_not_congruence`): two components that are bisimilar when
run alone can stop being bisimilar once a neighbour puts tokens on, or takes
tokens off, a shared place.  The witness is tiny: an idle component and a
component that can only drain a boundary place are bisimilar while that place is
empty, but glued to a source that fills the place, one of them can drain it and
the other cannot.

## Open bisimilarity

`IsOpenBisim R` relates *open* configurations (an open net with a marking of its
internal places only) and asks, for **every** boundary marking `mB` the
environment may present at that moment:

* every step of one side from `(mB, x)` is matched by an equally labelled step
  of the other side from `(mB, y)`, and
* the two steps leave the **same** boundary marking `mB'` (the boundary effect of
  a step is observable), with related internal results.

Because the relation is quantified over the boundary marking afresh at every
pair, it is stable under the environment changing the boundary between any two
steps.  That is the property gluing needs.  Results:

* `OpenBisimilar.equivalence`, `OpenBisimilar.isOpenBisim` (greatest open bisimulation);
* `OpenBisimilar.glue`: **open bisimilarity is a congruence for gluing** along
  a common boundary;
* `OpenBisimilar.closePart`: closing part of the boundary at a fixed marking
  preserves open bisimilarity; `OpenBisimilar.lift`: so does putting a component
  on a larger boundary; together, `OpenBisimilar.seq`: **open bisimilarity is a
  congruence for cospan composition** (the middle boundary closed at any
  marking);
* `OpenBisimilar.bisimilar`: open bisimilarity implies `Bisimilar` of the closed
  configuration, under every boundary marking; so `OpenBisimilar.glue_bisimilar`
  gives plain bisimilarity of the glued, closed nets;
* `not_openBisimilar_idle_drain`: the counterexample pair is not open-bisimilar
  (as the congruence theorem forces);
* `bisimilar_everywhere_not_congruence`: even closed bisimilarity from **every**
  boundary and internal marking is not a congruence (the environment acts
  *between* steps), and so `openBisimilar_strict`: open bisimilarity is strictly
  stronger than "closed-bisimilar under every boundary marking";
* `OIso.glue`, `OIso.close`, `OIso.openBisimilar`: isomorphism of open
  configurations (identity on the boundary) is preserved by gluing, closes to
  `Isomorphic`, and implies open bisimilarity.

## Related work (reproved here, not copied)

`OpenBisimilar.glue` re-presents a **special case** of Baldan, Corradini,
Ehrig, Heckel, König, *Bisimilarity and behaviour-preserving reconfigurations
of open Petri nets*, LMCS 4(4:3), 2008 (arXiv:0809.4115), Thm 4.9: the
**strong** firing case, for open places that are **both input and output**,
**place-only** interfaces (no transition synchronisation), and no hiding of open
places.  The differences, in detail:

* BCEHK open places are input, output or both; here every boundary place is
  both (the environment may set any boundary marking before any step).
* BCEHK compose along an interface *net*, which may contain transitions; here the
  interface is places only, and the glued net keeps all of `B` open.
* BCEHK observe environment moves as labels `±s` and relate whole markings up to
  a correspondence of open places; here the boundary marking is quantified and
  the correspondence is the identity.  For bidirectional places with no hiding
  these are interchangeable.
* Thm 4.9 covers strong **and weak** firing bisimilarity; this file has no τ.

BCEHK §7 remarks that the case without the input/output distinction and without
synchronisation is the one covered by Milner and Leifer's bigraph encoding and
by Sassone and Sobociński (*A congruence for Petri nets*, PNGT 2004); that is
the closest match.  `OpenBisimilar.closePart` is the analogue, in the same
restricted setting, of BCEHK's Prop. 5.1 (closing open places).  Congruence of
bisimilarity for contexts that may act on shared resources is the usual reason
for "open" or "context" bisimulations (Milner; Sangiorgi).
-/

namespace Pflow
namespace Tense

variable {Λ B : Type}

/-! ## Open nets and open configurations -/

/-- An open net over the boundary `B`: places `B ⊕ X` (boundary, then internal). -/
structure ONet (Λ B : Type) where
  X : Type
  T : Type
  pre : T → B ⊕ X → Nat
  post : T → B ⊕ X → Nat
  label : T → Λ

/-- Forget the boundary: the underlying labelled net on places `B ⊕ X`. -/
@[reducible] def ONet.toLNet (N : ONet Λ B) : LNet Λ where
  P := B ⊕ N.X
  T := N.T
  pre := N.pre
  post := N.post
  label := N.label

/-- An open configuration: an open net and a marking of its **internal** places.
The boundary marking belongs to the environment and is supplied per step. -/
structure OConf (Λ B : Type) where
  N : ONet Λ B
  x : N.X → Nat

/-- Close an open configuration with a boundary marking `mB`. -/
def OConf.close (c : OConf Λ B) (mB : B → Nat) : Conf Λ :=
  ⟨c.N.toLNet, Sum.elim mB c.x⟩

/-- An open step: from boundary marking `mB`, the configuration `c` fires an
`a`-labelled transition, leaving the boundary marking `mB'` and the internal
state `c'`. -/
def OConf.OStep (c : OConf Λ B) (mB : B → Nat) (a : Λ) (mB' : B → Nat)
    (c' : OConf Λ B) : Prop :=
  ∃ t : c.N.T, c.N.toLNet.Enabled t (Sum.elim mB c.x) ∧ c.N.label t = a ∧
    mB' = (fun b => c.N.toLNet.fire t (Sum.elim mB c.x) (.inl b)) ∧
    c' = ⟨c.N, fun x => c.N.toLNet.fire t (Sum.elim mB c.x) (.inr x)⟩

/-- The closed steps of `c.close mB` are exactly the open steps of `c` from `mB`. -/
theorem OConf.close_step {c : OConf Λ B} {mB : B → Nat} {a : Λ} {e : Conf Λ} :
    (c.close mB).Step a e ↔
      ∃ mB' c', c.OStep mB a mB' c' ∧ e = c'.close mB' := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    refine ⟨_, _, ⟨t, he, hl, rfl, rfl⟩, ?_⟩
    show (⟨_, _⟩ : Conf Λ) = ⟨_, _⟩
    congr 1; funext p; cases p <;> rfl
  · rintro ⟨mB', c', ⟨t, he, hl, rfl, rfl⟩, rfl⟩
    refine ⟨t, he, hl, ?_⟩
    show (⟨_, _⟩ : Conf Λ) = ⟨_, _⟩
    congr 1; funext p; cases p <;> rfl

/-! ## Open bisimulation -/

/-- `R` is an open bisimulation: for every boundary marking the environment may
present, related configurations match each other's steps with the same label
and the same resulting boundary marking, and related internal results. -/
def IsOpenBisim (R : OConf Λ B → OConf Λ B → Prop) : Prop :=
  ∀ c d, R c d → ∀ mB : B → Nat,
    (∀ a mB' c', c.OStep mB a mB' c' → ∃ d', d.OStep mB a mB' d' ∧ R c' d') ∧
    (∀ a mB' d', d.OStep mB a mB' d' → ∃ c', c.OStep mB a mB' c' ∧ R c' d')

/-- Open bisimilarity: related by some open bisimulation. -/
def OpenBisimilar (c d : OConf Λ B) : Prop := ∃ R, IsOpenBisim R ∧ R c d

theorem OpenBisimilar.refl (c : OConf Λ B) : OpenBisimilar c c :=
  ⟨Eq, fun x y h mB => by
    subst h
    exact ⟨fun a mB' x' hs => ⟨x', hs, rfl⟩, fun a mB' y' hs => ⟨y', hs, rfl⟩⟩, rfl⟩

theorem OpenBisimilar.symm {c d : OConf Λ B} : OpenBisimilar c d → OpenBisimilar d c := by
  rintro ⟨R, hR, h⟩
  refine ⟨fun x y => R y x, fun x y hxy mB => ?_, h⟩
  obtain ⟨f, b⟩ := hR y x hxy mB
  exact ⟨fun a mB' x' hs => b a mB' x' hs, fun a mB' y' hs => f a mB' y' hs⟩

theorem OpenBisimilar.trans {c d e : OConf Λ B} :
    OpenBisimilar c d → OpenBisimilar d e → OpenBisimilar c e := by
  rintro ⟨R, hR, h₁⟩ ⟨S, hS, h₂⟩
  refine ⟨fun x z => ∃ y, R x y ∧ S y z, fun x z ⟨y, hxy, hyz⟩ mB => ?_, ⟨d, h₁, h₂⟩⟩
  obtain ⟨f₁, b₁⟩ := hR x y hxy mB
  obtain ⟨f₂, b₂⟩ := hS y z hyz mB
  refine ⟨fun a mB' x' hs => ?_, fun a mB' z' hs => ?_⟩
  · obtain ⟨y', hy, r⟩ := f₁ a mB' x' hs
    obtain ⟨z', hz, s⟩ := f₂ a mB' y' hy
    exact ⟨z', hz, y', r, s⟩
  · obtain ⟨y', hy, s⟩ := b₂ a mB' z' hs
    obtain ⟨x', hx, r⟩ := b₁ a mB' y' hy
    exact ⟨x', hx, y', r, s⟩

/-- `OpenBisimilar` is an equivalence relation. -/
theorem OpenBisimilar.equivalence : Equivalence (OpenBisimilar (Λ := Λ) (B := B)) :=
  ⟨OpenBisimilar.refl, OpenBisimilar.symm, OpenBisimilar.trans⟩

/-- `OpenBisimilar` is itself an open bisimulation, hence the greatest one. -/
theorem OpenBisimilar.isOpenBisim : IsOpenBisim (OpenBisimilar (Λ := Λ) (B := B)) := by
  intro c d ⟨R, hR, h⟩ mB
  obtain ⟨f, b⟩ := hR c d h mB
  exact ⟨fun a mB' c' hs => by
          obtain ⟨d', hd, r⟩ := f a mB' c' hs
          exact ⟨d', hd, R, hR, r⟩,
        fun a mB' d' hs => by
          obtain ⟨c', hc, r⟩ := b a mB' d' hs
          exact ⟨c', hc, R, hR, r⟩⟩

theorem OpenBisimilar.greatest {R : OConf Λ B → OConf Λ B → Prop} (hR : IsOpenBisim R)
    {c d : OConf Λ B} (h : R c d) : OpenBisimilar c d := ⟨R, hR, h⟩

/-- **Open bisimilarity implies bisimilarity of the closed configurations**, for
every boundary marking. -/
theorem OpenBisimilar.bisimilar {c d : OConf Λ B} (h : OpenBisimilar c d)
    (mB : B → Nat) : Bisimilar (c.close mB) (d.close mB) := by
  obtain ⟨R, hR, h⟩ := h
  refine ⟨fun e f => ∃ c d mB, R c d ∧ e = c.close mB ∧ f = d.close mB,
    ?_, c, d, mB, h, rfl, rfl⟩
  rintro e f ⟨c, d, mB, r, rfl, rfl⟩
  obtain ⟨fw, bw⟩ := hR c d r mB
  refine ⟨fun a e' hs => ?_, fun a f' hs => ?_⟩
  · obtain ⟨mB', c', hs', rfl⟩ := OConf.close_step.mp hs
    obtain ⟨d', hd, r'⟩ := fw a mB' c' hs'
    exact ⟨d'.close mB', OConf.close_step.mpr ⟨mB', d', hd, rfl⟩, c', d', mB', r', rfl, rfl⟩
  · obtain ⟨mB', d', hs', rfl⟩ := OConf.close_step.mp hs
    obtain ⟨c', hc, r'⟩ := bw a mB' d' hs'
    exact ⟨c'.close mB', OConf.close_step.mpr ⟨mB', c', hc, rfl⟩, c', d', mB', r', rfl, rfl⟩

/-! ## Gluing along the boundary -/

namespace Composition

/-- Extend arc weights of `N₁` (on `B ⊕ X₁`) to the glued places, `0` on `X₂`. -/
def ext₁ {X₁ X₂ : Type} (f : B ⊕ X₁ → Nat) : B ⊕ (X₁ ⊕ X₂) → Nat
  | .inl b => f (.inl b)
  | .inr (.inl x) => f (.inr x)
  | .inr (.inr _) => 0

/-- Extend arc weights of `N₂` (on `B ⊕ X₂`) to the glued places, `0` on `X₁`. -/
def ext₂ {X₁ X₂ : Type} (f : B ⊕ X₂ → Nat) : B ⊕ (X₁ ⊕ X₂) → Nat
  | .inl b => f (.inl b)
  | .inr (.inl _) => 0
  | .inr (.inr x) => f (.inr x)

/-- The left pushout leg on places. -/
def inj₁ {X₁ X₂ : Type} : B ⊕ X₁ → B ⊕ (X₁ ⊕ X₂) := Sum.map id Sum.inl
/-- The right pushout leg on places. -/
def inj₂ {X₁ X₂ : Type} : B ⊕ X₂ → B ⊕ (X₁ ⊕ X₂) := Sum.map id Sum.inr

end Composition

open Composition

/-- Glue two open nets along their common boundary: places `B ⊕ (X₁ ⊕ X₂)`,
transitions `T₁ ⊕ T₂`. -/
@[reducible] def ONet.glue (N₁ N₂ : ONet Λ B) : ONet Λ B where
  X := N₁.X ⊕ N₂.X
  T := N₁.T ⊕ N₂.T
  pre := fun t => match t with
    | .inl t => ext₁ (N₁.pre t)
    | .inr t => ext₂ (N₂.pre t)
  post := fun t => match t with
    | .inl t => ext₁ (N₁.post t)
    | .inr t => ext₂ (N₂.post t)
  label := Sum.elim N₁.label N₂.label

/-- Glue two open configurations: glue the nets, put the internal markings side
by side. -/
def OConf.glue (c₁ c₂ : OConf Λ B) : OConf Λ B :=
  ⟨c₁.N.glue c₂.N, Sum.elim c₁.x c₂.x⟩

@[inherit_doc] scoped infixl:65 " ⨾ₚ " => OConf.glue

/-! ### The glued place set is the pushout (L16, at the level of places) -/

/-- The two legs agree on the boundary. -/
theorem gluePlaces_comm {X₁ X₂ : Type} (b : B) :
    (inj₁ (X₂ := X₂) (.inl b : B ⊕ X₁)) = inj₂ (X₁ := X₁) (.inl b : B ⊕ X₂) := rfl

/-- **Universal property of the glued place set.**  Two maps out of `B ⊕ X₁` and
`B ⊕ X₂` that agree on the boundary factor uniquely through `B ⊕ (X₁ ⊕ X₂)`. -/
theorem gluePlaces_pushout {X₁ X₂ Q : Type} (g₁ : B ⊕ X₁ → Q) (g₂ : B ⊕ X₂ → Q)
    (h : ∀ b, g₁ (.inl b) = g₂ (.inl b)) :
    ∃ u : B ⊕ (X₁ ⊕ X₂) → Q,
      (∀ p, u (inj₁ p) = g₁ p) ∧ (∀ p, u (inj₂ p) = g₂ p) ∧
      ∀ v : B ⊕ (X₁ ⊕ X₂) → Q, (∀ p, v (inj₁ p) = g₁ p) → (∀ p, v (inj₂ p) = g₂ p) →
        ∀ q, v q = u q := by
  refine ⟨Sum.elim (fun b => g₁ (.inl b)) (Sum.elim (fun x => g₁ (.inr x))
      (fun x => g₂ (.inr x))), ?_, ?_, ?_⟩
  · intro p; cases p <;> rfl
  · intro p; cases p with
    | inl b => exact h b
    | inr x => rfl
  · intro v h₁ h₂ q
    rcases q with b | x | x
    · exact h₁ (.inl b)
    · exact h₁ (.inr x)
    · exact h₂ (.inr x)

/-- The glued arcs are the pushforward of each component's arcs along its leg:
on the image of the leg they are the component's arcs… -/
theorem ONet.glue_pre_inl (N₁ N₂ : ONet Λ B) (t : N₁.T) (p : B ⊕ N₁.X) :
    (N₁.glue N₂).pre (.inl t) (inj₁ p) = N₁.pre t p := by
  cases p <;> rfl

theorem ONet.glue_pre_inr (N₁ N₂ : ONet Λ B) (t : N₂.T) (p : B ⊕ N₂.X) :
    (N₁.glue N₂).pre (.inr t) (inj₂ p) = N₂.pre t p := by
  cases p <;> rfl

/-- …and `0` on the other component's internal places. -/
theorem ONet.glue_pre_inl_other (N₁ N₂ : ONet Λ B) (t : N₁.T) (x : N₂.X) :
    (N₁.glue N₂).pre (.inl t) (.inr (.inr x)) = 0 := rfl

theorem ONet.glue_pre_inr_other (N₁ N₂ : ONet Λ B) (t : N₂.T) (x : N₁.X) :
    (N₁.glue N₂).pre (.inr t) (.inr (.inl x)) = 0 := rfl

/-! ### Steps of a glued configuration -/

theorem OConf.glue_enabled_inl {c₁ c₂ : OConf Λ B} {mB : B → Nat} {t : c₁.N.T} :
    (c₁ ⨾ₚ c₂).N.toLNet.Enabled (.inl t) (Sum.elim mB (c₁ ⨾ₚ c₂).x) ↔
      c₁.N.toLNet.Enabled t (Sum.elim mB c₁.x) := by
  constructor
  · intro h p
    cases p with
    | inl b => exact h (.inl b)
    | inr x => exact h (.inr (.inl x))
  · intro h q
    rcases q with b | x | x
    · exact h (.inl b)
    · exact h (.inr x)
    · exact Nat.zero_le _

theorem OConf.glue_enabled_inr {c₁ c₂ : OConf Λ B} {mB : B → Nat} {t : c₂.N.T} :
    (c₁ ⨾ₚ c₂).N.toLNet.Enabled (.inr t) (Sum.elim mB (c₁ ⨾ₚ c₂).x) ↔
      c₂.N.toLNet.Enabled t (Sum.elim mB c₂.x) := by
  constructor
  · intro h p
    cases p with
    | inl b => exact h (.inl b)
    | inr x => exact h (.inr (.inr x))
  · intro h q
    rcases q with b | x | x
    · exact h (.inl b)
    · exact Nat.zero_le _
    · exact h (.inr x)

/-- **Step decomposition.**  A step of a glued configuration is a step of one
component, the other component's internal state untouched; the boundary is
shared. -/
theorem OConf.glue_ostep {c₁ c₂ : OConf Λ B} {mB : B → Nat} {a : Λ} {mB' : B → Nat}
    {e : OConf Λ B} :
    (c₁ ⨾ₚ c₂).OStep mB a mB' e ↔
      (∃ c₁', c₁.OStep mB a mB' c₁' ∧ e = c₁' ⨾ₚ c₂) ∨
      (∃ c₂', c₂.OStep mB a mB' c₂' ∧ e = c₁ ⨾ₚ c₂') := by
  constructor
  · rintro ⟨t, he, hl, rfl, rfl⟩
    cases t with
    | inl t =>
      refine Or.inl ⟨_, ⟨t, OConf.glue_enabled_inl.mp he, hl, ?_, rfl⟩, ?_⟩
      · funext b; rfl
      · show (⟨_, _⟩ : OConf Λ B) = ⟨_, _⟩
        congr 1; funext x; rcases x with x | x
        · rfl
        · show c₂.x x - 0 + 0 = c₂.x x
          rfl
    | inr t =>
      refine Or.inr ⟨_, ⟨t, OConf.glue_enabled_inr.mp he, hl, ?_, rfl⟩, ?_⟩
      · funext b; rfl
      · show (⟨_, _⟩ : OConf Λ B) = ⟨_, _⟩
        congr 1; funext x; rcases x with x | x
        · show c₁.x x - 0 + 0 = c₁.x x
          rfl
        · rfl
  · rintro (⟨c₁', ⟨t, he, hl, rfl, rfl⟩, rfl⟩ | ⟨c₂', ⟨t, he, hl, rfl, rfl⟩, rfl⟩)
    · refine ⟨.inl t, OConf.glue_enabled_inl.mpr he, hl, ?_, ?_⟩
      · funext b; rfl
      · show (⟨_, _⟩ : OConf Λ B) = ⟨_, _⟩
        congr 1; funext x; rcases x with x | x
        · rfl
        · show c₂.x x = c₂.x x - 0 + 0
          rfl
    · refine ⟨.inr t, OConf.glue_enabled_inr.mpr he, hl, ?_, ?_⟩
      · funext b; rfl
      · show (⟨_, _⟩ : OConf Λ B) = ⟨_, _⟩
        congr 1; funext x; rcases x with x | x
        · show c₁.x x = c₁.x x - 0 + 0
          rfl
        · rfl

/-! ## THE CONGRUENCE: open bisimilarity is preserved by gluing -/

/-- **Open bisimilarity is a congruence for gluing** along a common boundary.
`c₁ ~ d₁` and `c₂ ~ d₂` (open) give `c₁ ⨾ₚ c₂ ~ d₁ ⨾ₚ d₂` (open). -/
theorem OpenBisimilar.glue {c₁ d₁ c₂ d₂ : OConf Λ B}
    (h₁ : OpenBisimilar c₁ d₁) (h₂ : OpenBisimilar c₂ d₂) :
    OpenBisimilar (c₁ ⨾ₚ c₂) (d₁ ⨾ₚ d₂) := by
  obtain ⟨R₁, hR₁, r₁⟩ := h₁
  obtain ⟨R₂, hR₂, r₂⟩ := h₂
  refine ⟨fun e f => ∃ c₁ d₁ c₂ d₂, R₁ c₁ d₁ ∧ R₂ c₂ d₂ ∧ e = c₁ ⨾ₚ c₂ ∧ f = d₁ ⨾ₚ d₂,
    ?_, c₁, d₁, c₂, d₂, r₁, r₂, rfl, rfl⟩
  rintro e f ⟨c₁, d₁, c₂, d₂, r₁, r₂, rfl, rfl⟩ mB
  obtain ⟨f₁, b₁⟩ := hR₁ c₁ d₁ r₁ mB
  obtain ⟨f₂, b₂⟩ := hR₂ c₂ d₂ r₂ mB
  refine ⟨fun a mB' e' hs => ?_, fun a mB' f' hs => ?_⟩
  · rcases OConf.glue_ostep.mp hs with ⟨c₁', hs₁, rfl⟩ | ⟨c₂', hs₂, rfl⟩
    · obtain ⟨d₁', hd, r'⟩ := f₁ a mB' c₁' hs₁
      exact ⟨d₁' ⨾ₚ d₂, OConf.glue_ostep.mpr (Or.inl ⟨d₁', hd, rfl⟩),
        c₁', d₁', c₂, d₂, r', r₂, rfl, rfl⟩
    · obtain ⟨d₂', hd, r'⟩ := f₂ a mB' c₂' hs₂
      exact ⟨d₁ ⨾ₚ d₂', OConf.glue_ostep.mpr (Or.inr ⟨d₂', hd, rfl⟩),
        c₁, d₁, c₂', d₂', r₁, r', rfl, rfl⟩
  · rcases OConf.glue_ostep.mp hs with ⟨d₁', hs₁, rfl⟩ | ⟨d₂', hs₂, rfl⟩
    · obtain ⟨c₁', hc, r'⟩ := b₁ a mB' d₁' hs₁
      exact ⟨c₁' ⨾ₚ c₂, OConf.glue_ostep.mpr (Or.inl ⟨c₁', hc, rfl⟩),
        c₁', d₁', c₂, d₂, r', r₂, rfl, rfl⟩
    · obtain ⟨c₂', hc, r'⟩ := b₂ a mB' d₂' hs₂
      exact ⟨c₁ ⨾ₚ c₂', OConf.glue_ostep.mpr (Or.inr ⟨c₂', hc, rfl⟩),
        c₁, d₁, c₂', d₂', r₁, r', rfl, rfl⟩

/-- Replace one component, keep the context. -/
theorem OpenBisimilar.glue_left {c₁ d₁ : OConf Λ B} (h : OpenBisimilar c₁ d₁)
    (c₂ : OConf Λ B) : OpenBisimilar (c₁ ⨾ₚ c₂) (d₁ ⨾ₚ c₂) :=
  h.glue (OpenBisimilar.refl c₂)

theorem OpenBisimilar.glue_right (c₁ : OConf Λ B) {c₂ d₂ : OConf Λ B}
    (h : OpenBisimilar c₂ d₂) : OpenBisimilar (c₁ ⨾ₚ c₂) (c₁ ⨾ₚ d₂) :=
  (OpenBisimilar.refl c₁).glue h

/-- **Closed corollary.**  Open-bisimilar components glue to closed nets that are
(plainly) bisimilar, under every boundary marking. -/
theorem OpenBisimilar.glue_bisimilar {c₁ d₁ c₂ d₂ : OConf Λ B}
    (h₁ : OpenBisimilar c₁ d₁) (h₂ : OpenBisimilar c₂ d₂) (mB : B → Nat) :
    Bisimilar ((c₁ ⨾ₚ c₂).close mB) ((d₁ ⨾ₚ d₂).close mB) :=
  (h₁.glue h₂).bisimilar mB

/-! ## Closing part of the boundary, and cospan composition

`OpenBisimilar.glue` keeps the whole of `B` open.  Cospan composition
`I → N ← J`, `J → M ← K` makes the middle boundary `J` internal.  Two operations
give it, and both preserve open bisimilarity:

* `OConf.closePart`: for a boundary `B₁ ⊕ B₂`, move `B₂` into the internal places
  at a fixed marking `m₂` (the analogue of closing open places, BCEHK LMCS 2008
  Prop. 5.1, in the strong case with bidirectional places);
* `OConf.lift`: put a component on a larger boundary along an embedding
  `BEmb B B'`; the new boundary places carry no arcs of it.

`OConf.seq` lifts `N` over `I ⊕ J` and `M` over `J ⊕ K` to the common boundary
`(I ⊕ K) ⊕ J`, glues them, and closes `J` at a marking `mJ`.
`OpenBisimilar.seq` is congruence for that composition.  The closed `J` starts at
`mJ` and from then on only `N` and `M` move tokens on it. -/

section CospanSeq

variable {B' B₁ B₂ : Type}

namespace Composition

/-- Reassociate places `B₁ ⊕ (B₂ ⊕ X)` as `(B₁ ⊕ B₂) ⊕ X`. -/
def closeAssoc {X : Type} : B₁ ⊕ (B₂ ⊕ X) → (B₁ ⊕ B₂) ⊕ X
  | .inl b => .inl (.inl b)
  | .inr (.inl b) => .inl (.inr b)
  | .inr (.inr x) => .inr x

end Composition

/-- Close the `B₂` part of the boundary: its places become internal. -/
@[reducible] def ONet.closePart (N : ONet Λ (B₁ ⊕ B₂)) : ONet Λ B₁ where
  X := B₂ ⊕ N.X
  T := N.T
  pre := fun t p => N.pre t (closeAssoc p)
  post := fun t p => N.post t (closeAssoc p)
  label := N.label

/-- Close the `B₂` part of the boundary of an open configuration at the marking
`m₂`, which becomes part of the internal marking. -/
def OConf.closePart (c : OConf Λ (B₁ ⊕ B₂)) (m₂ : B₂ → Nat) : OConf Λ B₁ :=
  ⟨c.N.closePart, Sum.elim m₂ c.x⟩

/-- The open steps of a partly closed configuration are the open steps of the
original from the joined boundary marking. -/
theorem OConf.closePart_ostep {c : OConf Λ (B₁ ⊕ B₂)} {m₂ : B₂ → Nat} {mB : B₁ → Nat}
    {a : Λ} {mB' : B₁ → Nat} {e : OConf Λ B₁} :
    (c.closePart m₂).OStep mB a mB' e ↔
      ∃ m' c', c.OStep (Sum.elim mB m₂) a m' c' ∧
        mB' = (fun b => m' (.inl b)) ∧ e = c'.closePart (fun b => m' (.inr b)) := by
  constructor
  · rintro ⟨t, he, hl, rfl, rfl⟩
    refine ⟨_, _, ⟨t, ?_, hl, rfl, rfl⟩, rfl, ?_⟩
    · intro p
      rcases p with (b | b) | x
      · exact he (.inl b)
      · exact he (.inr (.inl b))
      · exact he (.inr (.inr x))
    · show (⟨_, _⟩ : OConf Λ B₁) = ⟨_, _⟩
      congr 1; funext p; rcases p with b | x <;> rfl
  · rintro ⟨m', c', ⟨t, he, hl, rfl, rfl⟩, rfl, rfl⟩
    refine ⟨t, ?_, hl, rfl, ?_⟩
    · intro p
      rcases p with b | b | x
      · exact he (.inl (.inl b))
      · exact he (.inl (.inr b))
      · exact he (.inr x)
    · show (⟨_, _⟩ : OConf Λ B₁) = ⟨_, _⟩
      congr 1; funext p; rcases p with b | x <;> rfl

/-- **Closing part of the boundary preserves open bisimilarity.**  Open
bisimilarity over `B₁ ⊕ B₂` gives open bisimilarity over `B₁` once `B₂` is closed
at any marking `m₂`.  It works because matched open steps leave the *same*
boundary marking, so the closed `B₂` part stays equal on both sides. -/
theorem OpenBisimilar.closePart {c d : OConf Λ (B₁ ⊕ B₂)} (h : OpenBisimilar c d)
    (m₂ : B₂ → Nat) : OpenBisimilar (c.closePart m₂) (d.closePart m₂) := by
  obtain ⟨R, hR, r⟩ := h
  refine ⟨fun e f => ∃ c d m₂, R c d ∧ e = c.closePart m₂ ∧ f = d.closePart m₂,
    ?_, c, d, m₂, r, rfl, rfl⟩
  rintro e f ⟨c, d, m₂, r, rfl, rfl⟩ mB
  obtain ⟨fw, bw⟩ := hR c d r (Sum.elim mB m₂)
  refine ⟨fun a mB' e' hs => ?_, fun a mB' f' hs => ?_⟩
  · obtain ⟨m', c', hs', rfl, rfl⟩ := OConf.closePart_ostep.mp hs
    obtain ⟨d', hd, r'⟩ := fw a m' c' hs'
    exact ⟨_, OConf.closePart_ostep.mpr ⟨m', d', hd, rfl, rfl⟩, c', d', _, r', rfl, rfl⟩
  · obtain ⟨m', d', hs', rfl, rfl⟩ := OConf.closePart_ostep.mp hs
    obtain ⟨c', hc, r'⟩ := bw a m' d' hs'
    exact ⟨_, OConf.closePart_ostep.mpr ⟨m', c', hc, rfl, rfl⟩, c', d', _, r', rfl, rfl⟩

/-- Glue over `B₁ ⊕ B₂`, then close `B₂`: a congruence. -/
theorem OpenBisimilar.compose {c₁ d₁ c₂ d₂ : OConf Λ (B₁ ⊕ B₂)}
    (h₁ : OpenBisimilar c₁ d₁) (h₂ : OpenBisimilar c₂ d₂) (m₂ : B₂ → Nat) :
    OpenBisimilar ((c₁ ⨾ₚ c₂).closePart m₂) ((d₁ ⨾ₚ d₂).closePart m₂) :=
  (h₁.glue h₂).closePart m₂

/-- An embedding of boundaries `B ↪ B'`, with its partial inverse `r` (which
place of `B`, if any, a place of `B'` is). -/
structure BEmb (B B' : Type) where
  e : B → B'
  r : B' → Option B
  r_e : ∀ b, r (e b) = some b
  e_r : ∀ b' b, r b' = some b → e b = b'

namespace Composition

/-- Arc weights of a component read on the larger boundary: `0` on the new places. -/
def liftW {X : Type} (r : B' → Option B) (f : B ⊕ X → Nat) : B' ⊕ X → Nat
  | .inl b' => (r b').elim 0 (fun b => f (.inl b))
  | .inr x => f (.inr x)
end Composition

/-- Put an open net on the larger boundary `B'`; it has no arcs on the new places. -/
@[reducible] def ONet.lift (ι : BEmb B B') (N : ONet Λ B) : ONet Λ B' where
  X := N.X
  T := N.T
  pre := fun t => liftW ι.r (N.pre t)
  post := fun t => liftW ι.r (N.post t)
  label := N.label

/-- Put an open configuration on the larger boundary `B'`. -/
def OConf.lift (ι : BEmb B B') (c : OConf Λ B) : OConf Λ B' := ⟨c.N.lift ι, c.x⟩

/-- Steps of a lifted configuration: the boundary marking is restricted along
`ι.e`, and the places outside the image of `ι.e` keep their marking. -/
theorem OConf.lift_ostep {ι : BEmb B B'} {c : OConf Λ B} {mB : B' → Nat} {a : Λ}
    {mB' : B' → Nat} {e : OConf Λ B'} :
    (c.lift ι).OStep mB a mB' e ↔
      ∃ m' c', c.OStep (fun b => mB (ι.e b)) a m' c' ∧
        mB' = (fun b' => (ι.r b').elim (mB b') m') ∧ e = c'.lift ι := by
  constructor
  · rintro ⟨t, he, hl, rfl, rfl⟩
    refine ⟨_, _, ⟨t, ?_, hl, rfl, rfl⟩, ?_, rfl⟩
    · intro p
      rcases p with b | x
      · have h := he (.inl (ι.e b))
        change liftW ι.r (c.N.pre t) (.inl (ι.e b)) ≤ mB (ι.e b) at h
        simp only [liftW, ι.r_e, Option.elim] at h
        exact h
      · exact he (.inr x)
    · funext b'
      show mB b' - liftW ι.r (c.N.pre t) (.inl b') + liftW ι.r (c.N.post t) (.inl b') = _
      cases h : ι.r b' with
      | none => simp [liftW, h]
      | some b =>
        have := ι.e_r b' b h
        subst this
        simp [liftW, h, LNet.fire]
  · rintro ⟨m', c', ⟨t, he, hl, rfl, rfl⟩, rfl, rfl⟩
    refine ⟨t, ?_, hl, ?_, rfl⟩
    · intro p
      rcases p with b' | x
      · show liftW ι.r (c.N.pre t) (.inl b') ≤ mB b'
        cases h : ι.r b' with
        | none => simp [liftW, h]
        | some b =>
          have := ι.e_r b' b h
          subst this
          have := he (.inl b)
          simpa [liftW, h] using this
      · exact he (.inr x)
    · funext b'
      show _ = mB b' - liftW ι.r (c.N.pre t) (.inl b') + liftW ι.r (c.N.post t) (.inl b')
      cases h : ι.r b' with
      | none => simp [liftW, h]
      | some b =>
        have := ι.e_r b' b h
        subst this
        simp [liftW, h, LNet.fire]

/-- **Widening the boundary preserves open bisimilarity.** -/
theorem OpenBisimilar.lift (ι : BEmb B B') {c d : OConf Λ B} (h : OpenBisimilar c d) :
    OpenBisimilar (c.lift ι) (d.lift ι) := by
  obtain ⟨R, hR, r⟩ := h
  refine ⟨fun e f => ∃ c d, R c d ∧ e = c.lift ι ∧ f = d.lift ι, ?_, c, d, r, rfl, rfl⟩
  rintro e f ⟨c, d, r, rfl, rfl⟩ mB
  obtain ⟨fw, bw⟩ := hR c d r (fun b => mB (ι.e b))
  refine ⟨fun a mB' e' hs => ?_, fun a mB' f' hs => ?_⟩
  · obtain ⟨m', c', hs', rfl, rfl⟩ := OConf.lift_ostep.mp hs
    obtain ⟨d', hd, r'⟩ := fw a m' c' hs'
    exact ⟨_, OConf.lift_ostep.mpr ⟨m', d', hd, rfl, rfl⟩, c', d', r', rfl, rfl⟩
  · obtain ⟨m', d', hs', rfl, rfl⟩ := OConf.lift_ostep.mp hs
    obtain ⟨c', hc, r'⟩ := bw a m' d' hs'
    exact ⟨_, OConf.lift_ostep.mpr ⟨m', c', hc, rfl, rfl⟩, c', d', r', rfl, rfl⟩

variable {I J K : Type}

/-- `I ⊕ J` into `(I ⊕ K) ⊕ J`. -/
def BEmb.left : BEmb (I ⊕ J) ((I ⊕ K) ⊕ J) where
  e := fun | .inl i => .inl (.inl i) | .inr j => .inr j
  r := fun | .inl (.inl i) => some (.inl i) | .inl (.inr _) => none | .inr j => some (.inr j)
  r_e := fun b => by rcases b with i | j <;> rfl
  e_r := fun b' b h => by
    rcases b' with (i | k) | j <;> simp at h <;> subst h <;> rfl

/-- `J ⊕ K` into `(I ⊕ K) ⊕ J`. -/
def BEmb.right : BEmb (J ⊕ K) ((I ⊕ K) ⊕ J) where
  e := fun | .inl j => .inr j | .inr k => .inl (.inr k)
  r := fun | .inl (.inl _) => none | .inl (.inr k) => some (.inr k) | .inr j => some (.inl j)
  r_e := fun b => by rcases b with j | k <;> rfl
  e_r := fun b' b h => by
    rcases b' with (i | k) | j <;> simp at h <;> subst h <;> rfl

/-- **Cospan composition.**  `c₁ : I → J` and `c₂ : J → K` give `I → K`: both are
put on the boundary `(I ⊕ K) ⊕ J`, glued, and `J` is closed at the marking `mJ`. -/
def OConf.seq (c₁ : OConf Λ (I ⊕ J)) (c₂ : OConf Λ (J ⊕ K)) (mJ : J → Nat) :
    OConf Λ (I ⊕ K) :=
  ((c₁.lift BEmb.left) ⨾ₚ (c₂.lift (BEmb.right (I := I)))).closePart mJ

/-- **Open bisimilarity is a congruence for cospan composition**: open-bisimilar
`c₁ ~ d₁` over `I ⊕ J` and `c₂ ~ d₂` over `J ⊕ K` compose, with the middle
boundary `J` closed at any marking `mJ`, to open-bisimilar nets over `I ⊕ K`. -/
theorem OpenBisimilar.seq {c₁ d₁ : OConf Λ (I ⊕ J)} {c₂ d₂ : OConf Λ (J ⊕ K)}
    (h₁ : OpenBisimilar c₁ d₁) (h₂ : OpenBisimilar c₂ d₂) (mJ : J → Nat) :
    OpenBisimilar (c₁.seq c₂ mJ) (d₁.seq d₂ mJ) :=
  ((h₁.lift BEmb.left).glue (h₂.lift BEmb.right)).closePart mJ

end CospanSeq

/-! ## Relation to `InvariantLift.glue` -/

namespace Composition

/-- Summing over the fibre of an injective map at a point of its image picks out
that point. -/
theorem sumOver_fibre_inj {P Q : Type} [DecidableEq P] [DecidableEq Q]
    (L : List P) (nd : L.Nodup) (cov : ∀ p, p ∈ L) (f : P → Q)
    (finj : ∀ p p', f p = f p' → p = p') (g : P → Int) (p₀ : P) :
    sumOver L (fun p => if f p = f p₀ then g p else 0) = g p₀ := by
  rw [sumOver_congr L (h := fun p => if p₀ = p then g p else 0)]
  · exact sumOver_ite L p₀ g nd (cov p₀)
  · intro p
    by_cases e : p₀ = p
    · subst e; simp
    · have : f p ≠ f p₀ := fun h => e (finj _ _ h).symm
      simp [this, e]

/-- Off the image the fibre sum is `0`. -/
theorem sumOver_fibre_empty {P Q : Type} [DecidableEq Q] (L : List P) (f : P → Q)
    (g : P → Int) (q : Q) (h : ∀ p, f p ≠ q) :
    sumOver L (fun p => if f p = q then g p else 0) = 0 := by
  rw [sumOver_congr L (h := fun _ => (0 : Int))]
  · exact sumOver_zero L
  · intro p; simp [h p]

end Composition

/-- **Gluing open nets is `InvariantLift.glue`.**  Encoding the glued net as a
`Net` (transitions of `N₁` first, then of `N₂`) gives exactly `Pflow.glue` of the
two encoded components along the pushout legs `inj₁`, `inj₂`. -/
theorem ONet.toNet_glue [DecidableEq B] (N₁ N₂ : ONet Λ B)
    [DecidableEq N₁.X] [DecidableEq N₂.X]
    (L₁ : List (B ⊕ N₁.X)) (L₂ : List (B ⊕ N₂.X))
    (nd₁ : L₁.Nodup) (nd₂ : L₂.Nodup) (cov₁ : ∀ p, p ∈ L₁) (cov₂ : ∀ p, p ∈ L₂)
    (T₁s : List N₁.T) (T₂s : List N₂.T) :
    (N₁.glue N₂).toLNet.toNet (T₁s.map .inl ++ T₂s.map .inr) =
      Pflow.glue L₁ L₂ (Sum.elim inj₁ inj₂)
        (N₁.toLNet.toNet T₁s) (N₂.toLNet.toNet T₂s) := by
  have inj₁_inj : ∀ p p' : B ⊕ N₁.X, inj₁ (X₂ := N₂.X) p = inj₁ p' → p = p' := by
    intro p p' h
    rcases p with b | x <;> rcases p' with b' | x' <;> cases h <;> rfl
  have inj₂_inj : ∀ p p' : B ⊕ N₂.X, inj₂ (X₁ := N₁.X) p = inj₂ p' → p = p' := by
    intro p p' h
    rcases p with b | x <;> rcases p' with b' | x' <;> cases h <;> rfl
  simp only [LNet.toNet, Pflow.glue, Net.push, List.map_append]
  congr 1
  · induction T₁s with
    | nil => rfl
    | cons t ts ih =>
      show _ :: _ = _ :: _
      refine List.cons.injEq _ _ _ _ ▸ ⟨?_, ih⟩
      simp only [Trans.push, Sum.elim_inl]
      congr 1
      · funext q
        rcases q with b | x | x
        · exact (sumOver_fibre_inj L₁ nd₁ cov₁ _ inj₁_inj (fun p => ((N₁.pre t p : Nat) : Int)) (.inl b)).symm
        · exact (sumOver_fibre_inj L₁ nd₁ cov₁ _ inj₁_inj (fun p => ((N₁.pre t p : Nat) : Int)) (.inr x)).symm
        · exact (sumOver_fibre_empty _ _ _ _
            (fun p h => by rcases p with b | y <;> cases h)).symm
      · funext q
        rcases q with b | x | x
        · exact (sumOver_fibre_inj L₁ nd₁ cov₁ _ inj₁_inj (fun p => ((N₁.post t p : Nat) : Int)) (.inl b)).symm
        · exact (sumOver_fibre_inj L₁ nd₁ cov₁ _ inj₁_inj (fun p => ((N₁.post t p : Nat) : Int)) (.inr x)).symm
        · exact (sumOver_fibre_empty _ _ _ _
            (fun p h => by rcases p with b | y <;> cases h)).symm
  · induction T₂s with
    | nil => rfl
    | cons t ts ih =>
      show _ :: _ = _ :: _
      refine List.cons.injEq _ _ _ _ ▸ ⟨?_, ih⟩
      simp only [Trans.push, Sum.elim_inr]
      congr 1
      · funext q
        rcases q with b | x | x
        · exact (sumOver_fibre_inj L₂ nd₂ cov₂ _ inj₂_inj (fun p => ((N₂.pre t p : Nat) : Int)) (.inl b)).symm
        · exact (sumOver_fibre_empty _ _ _ _
            (fun p h => by rcases p with b | y <;> cases h)).symm
        · exact (sumOver_fibre_inj L₂ nd₂ cov₂ _ inj₂_inj (fun p => ((N₂.pre t p : Nat) : Int)) (.inr x)).symm
      · funext q
        rcases q with b | x | x
        · exact (sumOver_fibre_inj L₂ nd₂ cov₂ _ inj₂_inj (fun p => ((N₂.post t p : Nat) : Int)) (.inl b)).symm
        · exact (sumOver_fibre_empty _ _ _ _
            (fun p h => by rcases p with b | y <;> cases h)).symm
        · exact (sumOver_fibre_inj L₂ nd₂ cov₂ _ inj₂_inj (fun p => ((N₂.post t p : Nat) : Int)) (.inr x)).symm

/-- **P-invariants lift across gluing of open nets** (L1 applied through
`toNet_glue`). -/
theorem ONet.glue_invariant [DecidableEq B] (N₁ N₂ : ONet Λ B)
    [DecidableEq N₁.X] [DecidableEq N₂.X]
    (L₁ : List (B ⊕ N₁.X)) (L₂ : List (B ⊕ N₂.X)) (M : List (B ⊕ (N₁.X ⊕ N₂.X)))
    (nd₁ : L₁.Nodup) (nd₂ : L₂.Nodup) (ndM : M.Nodup)
    (cov₁ : ∀ p, p ∈ L₁) (cov₂ : ∀ p, p ∈ L₂) (covM : ∀ q, q ∈ M)
    (T₁s : List N₁.T) (T₂s : List N₂.T)
    (y₁ : B ⊕ N₁.X → Int) (y₂ : B ⊕ N₂.X → Int) (y : B ⊕ (N₁.X ⊕ N₂.X) → Int)
    (agree₁ : ∀ p, y (inj₁ p) = y₁ p) (agree₂ : ∀ p, y (inj₂ p) = y₂ p)
    (inv₁ : IsInvariant L₁ (N₁.toLNet.toNet T₁s) y₁)
    (inv₂ : IsInvariant L₂ (N₂.toLNet.toNet T₂s) y₂) :
    IsInvariant M ((N₁.glue N₂).toLNet.toNet (T₁s.map .inl ++ T₂s.map .inr)) y := by
  rw [ONet.toNet_glue N₁ N₂ L₁ L₂ nd₁ nd₂ cov₁ cov₂]
  exact invariant_lift L₁ L₂ M ndM _ (fun _ => covM _) _ _ y₁ y₂ y agree₁ agree₂ inv₁ inv₂

/-! ## Isomorphism is preserved by gluing -/

namespace Composition

/-- Sum of two bijections. -/
def bijSum {α β γ δ : Type} (e : Bij α β) (f : Bij γ δ) : Bij (α ⊕ γ) (β ⊕ δ) where
  toFun := Sum.map e.toFun f.toFun
  invFun := Sum.map e.invFun f.invFun
  left_inv := fun x => by
    cases x with
    | inl a => exact congrArg Sum.inl (e.left_inv a)
    | inr c => exact congrArg Sum.inr (f.left_inv c)
  right_inv := fun y => by
    cases y with
    | inl b => exact congrArg Sum.inl (e.right_inv b)
    | inr d => exact congrArg Sum.inr (f.right_inv d)

end Composition

/-- An isomorphism of open configurations: a relabelling of internal places and
of transitions, **identity on the boundary**, preserving arcs, labels and the
internal marking. -/
structure OIso (c d : OConf Λ B) where
  eX : Bij c.N.X d.N.X
  eT : Bij c.N.T d.N.T
  pre : ∀ t p, d.N.pre (eT.toFun t) (Sum.map id eX.toFun p) = c.N.pre t p
  post : ∀ t p, d.N.post (eT.toFun t) (Sum.map id eX.toFun p) = c.N.post t p
  label : ∀ t, d.N.label (eT.toFun t) = c.N.label t
  mark : ∀ x, d.x (eX.toFun x) = c.x x

/-- An open iso closes to a `ConfIso` under every boundary marking. -/
def OIso.close {c d : OConf Λ B} (i : OIso c d) (mB : B → Nat) :
    ConfIso (c.close mB) (d.close mB) where
  eP := bijSum (Bij.refl B) i.eX
  eT := i.eT
  pre := i.pre
  post := i.post
  label := i.label
  mark := fun p => by
    cases p with
    | inl b => rfl
    | inr x => exact i.mark x

theorem OIso.isomorphic {c d : OConf Λ B} (i : OIso c d) (mB : B → Nat) :
    Isomorphic (c.close mB) (d.close mB) := ⟨i.close mB⟩

/-- **Gluing is well defined up to isomorphism.** -/
def OIso.glue {c₁ d₁ c₂ d₂ : OConf Λ B} (i : OIso c₁ d₁) (j : OIso c₂ d₂) :
    OIso (c₁ ⨾ₚ c₂) (d₁ ⨾ₚ d₂) where
  eX := bijSum i.eX j.eX
  eT := bijSum i.eT j.eT
  pre := fun t p => by
    rcases t with t | t <;> rcases p with b | x | x
    · exact i.pre t (.inl b)
    · exact i.pre t (.inr x)
    · rfl
    · exact j.pre t (.inl b)
    · rfl
    · exact j.pre t (.inr x)
  post := fun t p => by
    rcases t with t | t <;> rcases p with b | x | x
    · exact i.post t (.inl b)
    · exact i.post t (.inr x)
    · rfl
    · exact j.post t (.inl b)
    · rfl
    · exact j.post t (.inr x)
  label := fun t => by
    rcases t with t | t
    · exact i.label t
    · exact j.label t
  mark := fun x => by
    rcases x with x | x
    · exact i.mark x
    · exact j.mark x

def OIso.refl (c : OConf Λ B) : OIso c c :=
  ⟨Bij.refl _, Bij.refl _, fun _ p => by cases p <;> rfl, fun _ p => by cases p <;> rfl,
   fun _ => rfl, fun _ => rfl⟩

def OIso.symm {c d : OConf Λ B} (i : OIso c d) : OIso d c where
  eX := i.eX.symm
  eT := i.eT.symm
  pre := fun t p => by
    have := i.pre (i.eT.invFun t) (Sum.map id i.eX.invFun p)
    rw [i.eT.right_inv] at this
    show c.N.pre (i.eT.invFun t) (Sum.map id i.eX.invFun p) = _
    rw [← this]
    cases p with
    | inl b => rfl
    | inr x => show d.N.pre t (.inr (i.eX.toFun (i.eX.invFun x))) = _
               rw [i.eX.right_inv]
  post := fun t p => by
    have := i.post (i.eT.invFun t) (Sum.map id i.eX.invFun p)
    rw [i.eT.right_inv] at this
    show c.N.post (i.eT.invFun t) (Sum.map id i.eX.invFun p) = _
    rw [← this]
    cases p with
    | inl b => rfl
    | inr x => show d.N.post t (.inr (i.eX.toFun (i.eX.invFun x))) = _
               rw [i.eX.right_inv]
  label := fun t => by
    have := i.label (i.eT.invFun t)
    rw [i.eT.right_inv] at this
    exact this.symm
  mark := fun x => by
    have := i.mark (i.eX.invFun x)
    rw [i.eX.right_inv] at this
    exact this.symm

/-- An open iso carries enabling across, for any boundary marking. -/
theorem OIso.enabled {c d : OConf Λ B} (i : OIso c d) (mB : B → Nat) (t : c.N.T) :
    c.N.toLNet.Enabled t (Sum.elim mB c.x) →
      d.N.toLNet.Enabled (i.eT.toFun t) (Sum.elim mB d.x) :=
  (i.close mB).enabled t

/-- An open iso carries an open step to an open step with the same resulting
boundary and isomorphic internal results. -/
theorem OIso.ostep {c d : OConf Λ B} (i : OIso c d) {mB : B → Nat} {a : Λ}
    {mB' : B → Nat} {c' : OConf Λ B} (hs : c.OStep mB a mB' c') :
    ∃ d', d.OStep mB a mB' d' ∧ Nonempty (OIso c' d') := by
  obtain ⟨t, he, hl, rfl, rfl⟩ := hs
  refine ⟨_, ⟨i.eT.toFun t, i.enabled mB t he, by rw [i.label, hl], ?_, rfl⟩,
    ⟨⟨i.eX, i.eT, i.pre, i.post, i.label, fun x => ?_⟩⟩⟩
  · funext b
    show _ = mB b - d.N.pre (i.eT.toFun t) (Sum.map id i.eX.toFun (.inl b)) +
        d.N.post (i.eT.toFun t) (Sum.map id i.eX.toFun (.inl b))
    rw [i.pre, i.post]; rfl
  · show d.x (i.eX.toFun x) - d.N.pre _ (Sum.map id i.eX.toFun (.inr x)) +
        d.N.post _ (Sum.map id i.eX.toFun (.inr x)) = _
    rw [i.pre, i.post, i.mark]; rfl

/-- `Nonempty ∘ OIso` is an open bisimulation. -/
theorem OIso.isOpenBisim :
    IsOpenBisim (fun c d : OConf Λ B => Nonempty (OIso c d)) := by
  intro c d ⟨i⟩ mB
  refine ⟨fun a mB' c' hs => i.ostep hs, fun a mB' d' hs => ?_⟩
  obtain ⟨c'', hc, ⟨j⟩⟩ := i.symm.ostep hs
  exact ⟨c'', hc, ⟨j.symm⟩⟩

/-- **Open iso ⇒ open bisimilar.** -/
theorem OIso.openBisimilar {c d : OConf Λ B} (i : OIso c d) : OpenBisimilar c d :=
  ⟨_, OIso.isOpenBisim, ⟨i⟩⟩

/-! ## Counterexample: plain bisimilarity is not a congruence for gluing -/

namespace Composition

/-- Two observable actions: `a` (the source fills the boundary place) and `b`
(the drain empties it). -/
inductive GLab | a | b
  deriving DecidableEq, Repr

/-- The idle component: no internal places, no transitions. -/
def idle : OConf GLab Unit where
  N := { X := Empty, T := Empty, pre := (fun t => Empty.elim t),
         post := (fun t => Empty.elim t), label := (fun t => Empty.elim t) }
  x := (fun e => Empty.elim e)

/-- The drain: one `b`-transition consuming a token from the boundary place. -/
def drain : OConf GLab Unit where
  N := { X := Empty, T := Unit,
         pre := fun _ p => Sum.elim (fun _ => 1) (fun _ => 0) p,
         post := fun _ _ => 0,
         label := fun _ => .b }
  x := (fun e => Empty.elim e)

/-- The source: one `a`-transition putting a token on the boundary place. -/
def source : OConf GLab Unit where
  N := { X := Empty, T := Unit,
         pre := fun _ _ => 0,
         post := fun _ p => Sum.elim (fun _ => 1) (fun _ => 0) p,
         label := fun _ => .a }
  x := (fun e => Empty.elim e)

/-- The empty boundary marking. -/
def empty : Unit → Nat := fun _ => 0

/-- Two configurations with no steps are bisimilar. -/
theorem bisimilar_of_dead {Λ : Type} {c d : Conf Λ}
    (hc : ∀ a c', ¬ c.Step a c') (hd : ∀ a d', ¬ d.Step a d') : Bisimilar c d := by
  refine ⟨fun e f => (∀ a e', ¬ e.Step a e') ∧ (∀ a f', ¬ f.Step a f'), ?_, hc, hd⟩
  rintro e f ⟨he, hf⟩
  exact ⟨fun a e' hs => absurd hs (he a e'), fun a f' hs => absurd hs (hf a f')⟩

/-- Run alone with an empty boundary, `idle` and `drain` are bisimilar: neither
can move. -/
theorem idle_bisimilar_drain : Bisimilar (idle.close empty) (drain.close empty) := by
  apply bisimilar_of_dead
  · rintro x c' ⟨t, -, -, -⟩
    exact (t : Empty).elim
  · rintro x d' ⟨t, he, -, -⟩
    have := he (.inl ())
    exact Nat.not_succ_le_zero 0 this

/-- Glued to `source`, `drain` can do `a` then `b`… -/
theorem trace_drain_source : Trace ((drain ⨾ₚ source).close empty) [.a, .b] := by
  refine Trace.cons (d := ⟨_, _⟩) ⟨.inr (), fun p => ?_, rfl, rfl⟩
    (Trace.cons (d := ⟨_, _⟩) ⟨.inl (), fun p => ?_, rfl, rfl⟩ (Trace.nil _))
  · rcases p with u | e | e
    · exact Nat.zero_le _
    · exact nomatch e
    · exact nomatch e
  · rcases p with u | e | e
    · show 1 ≤ 0 - 0 + 1
      decide
    · exact nomatch e
    · exact nomatch e

/-- …but glued to `source`, `idle` can never do `b` at all. -/
theorem not_trace_idle_source : ¬ Trace ((idle ⨾ₚ source).close empty) [.a, .b] := by
  intro h
  cases h with
  | cons hs ht =>
    obtain ⟨t, -, -, rfl⟩ := hs
    cases ht with
    | cons hs' _ =>
      obtain ⟨t', -, hl, -⟩ := hs'
      rcases t' with e | u
      · exact (e : Empty).elim
      · have h2 : GLab.a = GLab.b := hl
        cases h2

theorem not_bisimilar_glued :
    ¬ Bisimilar ((idle ⨾ₚ source).close empty) ((drain ⨾ₚ source).close empty) :=
  fun h => not_trace_idle_source ((h.traceEq [.a, .b]).mpr trace_drain_source)

end Composition

open Composition in
/-- **Plain (closed) bisimilarity is not a congruence for gluing.**  `idle` and
`drain` are bisimilar on the empty boundary, yet glued to the same `source` they
are not: the source fills the shared place, and only the drain can then empty
it. -/
theorem bisimilar_not_congruence :
    ∃ (c₁ d₁ c₂ : OConf GLab Unit) (mB : Unit → Nat),
      Bisimilar (c₁.close mB) (d₁.close mB) ∧
      ¬ Bisimilar ((c₁ ⨾ₚ c₂).close mB) ((d₁ ⨾ₚ c₂).close mB) :=
  ⟨idle, drain, source, empty, idle_bisimilar_drain, not_bisimilar_glued⟩

/-- The same fact as a refuted universal statement. -/
theorem not_forall_bisimilar_glue :
    ¬ ∀ (c₁ d₁ c₂ : OConf Composition.GLab Unit) (mB : Unit → Nat),
      Bisimilar (c₁.close mB) (d₁.close mB) →
      Bisimilar ((c₁ ⨾ₚ c₂).close mB) ((d₁ ⨾ₚ c₂).close mB) := by
  intro h
  obtain ⟨c₁, d₁, c₂, mB, hb, hn⟩ := bisimilar_not_congruence
  exact hn (h c₁ d₁ c₂ mB hb)

open Composition in
/-- Consistency check: the congruence theorem forces `idle` and `drain` apart
in the open sense (the environment may fill the boundary). -/
theorem not_openBisimilar_idle_drain : ¬ OpenBisimilar idle drain :=
  fun h => not_bisimilar_glued (h.glue_left source |>.bisimilar empty)

/-! ## Counterexample 2: bisimilar from *every* marking is still not enough

The first counterexample used a single boundary marking.  One might hope that
asking for closed bisimilarity under **every** boundary marking (and every
internal marking) would be a congruence.  It is not: the environment can change
the boundary *between* two steps, and a closed run never does that.  This is why
`IsOpenBisim` re-quantifies the boundary marking at every pair of the relation.

`lazyN` and `testN` share places `s` (boundary) and `p0, p1, q, p2` (internal):

* `a  : p0 → p1` (in `testN` it also *reads* `s`: needs a token there, puts it back),
* `a₂ : p0 → q`  (label `a`; `q` is a dead end),
* `b  : p1 + s → p2`.

Closed, `testN`'s extra test on `s` is invisible: when `s` is empty, `p1` is
dead in both nets and stays dead (nothing refills `s`), so `lazyN`'s `a` is
matched by `a₂`.  Glued to a source of `s`-tokens it is visible: `lazyN` can do
`a`, then the source refills `s`, then `b`; `testN` cannot. -/

namespace Composition

inductive CLab | a | b | e
  deriving DecidableEq, Repr

inductive Q4 | p0 | p1 | q | p2
  deriving DecidableEq, Repr

inductive T3 | a | a₂ | b
  deriving DecidableEq, Repr

/-- `a` ignores the boundary. -/
def lazyN : ONet CLab Unit where
  X := Q4
  T := T3
  pre := fun t p => match t, p with
    | .a, .inr .p0 => 1 | .a₂, .inr .p0 => 1 | .b, .inr .p1 => 1 | .b, .inl _ => 1
    | _, _ => 0
  post := fun t p => match t, p with
    | .a, .inr .p1 => 1 | .a₂, .inr .q => 1 | .b, .inr .p2 => 1
    | _, _ => 0
  label := fun t => match t with | .a => .a | .a₂ => .a | .b => .b

/-- `a` reads the boundary place `s` (consumes and returns its token). -/
def testN : ONet CLab Unit where
  X := Q4
  T := T3
  pre := fun t p => match t, p with
    | .a, .inr .p0 => 1 | .a, .inl _ => 1 | .a₂, .inr .p0 => 1 | .b, .inr .p1 => 1
    | .b, .inl _ => 1
    | _, _ => 0
  post := fun t p => match t, p with
    | .a, .inr .p1 => 1 | .a, .inl _ => 1 | .a₂, .inr .q => 1 | .b, .inr .p2 => 1
    | _, _ => 0
  label := fun t => match t with | .a => .a | .a₂ => .a | .b => .b

/-- The relation witnessing closed bisimilarity of `lazyN` and `testN`: equal
markings, or, once `s` is empty, the tokens `lazyN` parked on `p1` are parked on
`q` in `testN`. -/
def LazyTest (e f : Conf CLab) : Prop :=
  ∃ m m' : Unit ⊕ Q4 → Nat, e = ⟨lazyN.toLNet, m⟩ ∧ f = ⟨testN.toLNet, m'⟩ ∧
    (m = m' ∨
      (m (.inl PUnit.unit) = 0 ∧ m' (.inl PUnit.unit) = 0 ∧ m (.inr .p0) = m' (.inr .p0) ∧
        m (.inr .p2) = m' (.inr .p2) ∧
        m (.inr .p1) + m (.inr .q) = m' (.inr .p1) + m' (.inr .q)))

set_option maxHeartbeats 1000000 in
theorem lazyTest_isBisim : IsBisim LazyTest := by
  rintro e f ⟨m, m', rfl, rfl, h⟩
  constructor
  · rintro x e' ⟨t, he, rfl, rfl⟩
    cases t with
    | a =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [lazyN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · by_cases hk : m (.inl PUnit.unit) = 0
        · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inr ?_⟩
          · rcases p with u | r
            · cases u; simp [testN]
            · cases r <;> simp [testN] <;> omega
          · simp [LNet.fire, lazyN, testN]; omega
        · refine ⟨_, ⟨.a, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
          · rcases p with u | r
            · cases u; simp [testN]; omega
            · cases r <;> simp [testN] <;> omega
          · funext p; rcases p with u | r
            · cases u; simp [LNet.fire, lazyN, testN]; omega
            · cases r <;> simp [LNet.fire, lazyN, testN]
      · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inr ?_⟩
        · rcases p with u | r
          · cases u; simp [testN]
          · cases r <;> simp [testN] <;> omega
        · simp [LNet.fire, lazyN, testN]; omega
    | a₂ =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [lazyN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
        · rcases p with u | r
          · cases u; simp [testN]
          · cases r <;> simp [testN] <;> omega
        · funext p; rcases p with u | r
          · cases u; simp [LNet.fire, lazyN, testN]
          · cases r <;> simp [LNet.fire, lazyN, testN]
      · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inr ?_⟩
        · rcases p with u | r
          · cases u; simp [testN]
          · cases r <;> simp [testN] <;> omega
        · simp [LNet.fire, lazyN, testN]; omega
    | b =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [lazyN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · refine ⟨_, ⟨.b, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
        · rcases p with u | r
          · cases u; simp [testN]; omega
          · cases r <;> simp [testN] <;> omega
        · funext p; rcases p with u | r
          · cases u; simp [LNet.fire, lazyN, testN]
          · cases r <;> simp [LNet.fire, lazyN, testN]
      · omega
  · rintro x f' ⟨t, he, rfl, rfl⟩
    cases t with
    | a =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [testN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · refine ⟨_, ⟨.a, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
        · rcases p with u | r
          · cases u; simp [lazyN]
          · cases r <;> simp [lazyN] <;> omega
        · funext p; rcases p with u | r
          · cases u; simp [LNet.fire, lazyN, testN]; omega
          · cases r <;> simp [LNet.fire, lazyN, testN]
      · omega
    | a₂ =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [testN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
        · rcases p with u | r
          · cases u; simp [lazyN]
          · cases r <;> simp [lazyN] <;> omega
        · funext p; rcases p with u | r
          · cases u; simp [LNet.fire, lazyN, testN]
          · cases r <;> simp [LNet.fire, lazyN, testN]
      · refine ⟨_, ⟨.a₂, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inr ?_⟩
        · rcases p with u | r
          · cases u; simp [lazyN]
          · cases r <;> simp [lazyN] <;> omega
        · simp [LNet.fire, lazyN, testN]; omega
    | b =>
      have h0 := he (.inr .p0)
      have hs := he (.inl PUnit.unit)
      have h1 := he (.inr .p1)
      simp [testN] at h0 hs h1
      rcases h with rfl | ⟨s0, s0', e0, e2, e13⟩
      · refine ⟨_, ⟨.b, fun p => ?_, rfl, rfl⟩, _, _, rfl, rfl, Or.inl ?_⟩
        · rcases p with u | r
          · cases u; simp [lazyN]; omega
          · cases r <;> simp [lazyN] <;> omega
        · funext p; rcases p with u | r
          · cases u; simp [LNet.fire, lazyN, testN]
          · cases r <;> simp [LNet.fire, lazyN, testN]
      · omega

/-- **`lazyN` and `testN` are bisimilar from every marking**, boundary and
internal alike. -/
theorem lazy_bisimilar_test (mB : Unit → Nat) (x : Q4 → Nat) :
    Bisimilar ((⟨lazyN, x⟩ : OConf CLab Unit).close mB)
      ((⟨testN, x⟩ : OConf CLab Unit).close mB) :=
  ⟨LazyTest, lazyTest_isBisim, _, _, rfl, rfl, Or.inl rfl⟩

/-- One token on `p0`. -/
def startQ : Q4 → Nat := fun r => if r = .p0 then 1 else 0

def lazyC : OConf CLab Unit := ⟨lazyN, startQ⟩
def testC : OConf CLab Unit := ⟨testN, startQ⟩

/-- A source of boundary tokens, label `e`. -/
def sourceE : OConf CLab Unit where
  N := { X := Empty, T := Unit,
         pre := fun _ _ => 0,
         post := fun _ p => Sum.elim (fun _ => 1) (fun _ => 0) p,
         label := fun _ => .e }
  x := (fun e => Empty.elim e)

set_option linter.unusedSimpArgs false in
theorem trace_lazy_source : Trace ((lazyC ⨾ₚ sourceE).close empty) [.a, .e, .b] := by
  refine Trace.cons (d := ⟨_, _⟩) ⟨.inl .a, fun p => ?_, rfl, rfl⟩
    (Trace.cons (d := ⟨_, _⟩) ⟨.inr (), fun p => ?_, rfl, rfl⟩
      (Trace.cons (d := ⟨_, _⟩) ⟨.inl .b, fun p => ?_, rfl, rfl⟩ (Trace.nil _)))
  all_goals
    rcases p with u | r | z
    · cases u; simp [LNet.fire, lazyN, sourceE, lazyC, empty, ext₁, ext₂, OConf.close, OConf.glue, Sum.elim_inl, Sum.elim_inr]
    · cases r <;> simp [LNet.fire, lazyN, sourceE, lazyC, startQ, empty, ext₁, ext₂, OConf.close, OConf.glue, Sum.elim_inl, Sum.elim_inr]
    · exact (z : Empty).elim

/-- Close a goal from a hypothesis `hl` equating two distinct labels (the label
reduces to a constructor only up to unfolding). -/
local macro "label_contra " h:ident : tactic =>
  `(tactic| first
    | (have h2 : CLab.a = CLab.b := $h; cases h2)
    | (have h2 : CLab.a = CLab.e := $h; cases h2)
    | (have h2 : CLab.b = CLab.a := $h; cases h2)
    | (have h2 : CLab.b = CLab.e := $h; cases h2)
    | (have h2 : CLab.e = CLab.a := $h; cases h2)
    | (have h2 : CLab.e = CLab.b := $h; cases h2))

set_option linter.unusedSimpArgs false in
theorem not_trace_test_source : ¬ Trace ((testC ⨾ₚ sourceE).close empty) [.a, .e, .b] := by
  intro h
  cases h with
  | cons hs ht =>
    obtain ⟨t, he, hl, rfl⟩ := hs
    rcases t with t | u
    · cases t with
      | a =>
        have := he (.inl PUnit.unit)
        simp [LNet.fire, testN, testC, sourceE, startQ, empty, ext₁, ext₂, OConf.close, OConf.glue, Sum.elim_inl, Sum.elim_inr] at this
      | b => label_contra hl
      | a₂ =>
        cases ht with
        | cons hs ht =>
          obtain ⟨t, he, hl, rfl⟩ := hs
          rcases t with t | u
          · cases t <;> label_contra hl
          · cases ht with
            | cons hs ht =>
              obtain ⟨t, he, hl, rfl⟩ := hs
              rcases t with t | u
              · cases t with
                | b =>
                  have := he (.inr (.inl .p1))
                  simp [LNet.fire, testN, testC, sourceE, startQ, empty, ext₁, ext₂, OConf.close, OConf.glue, Sum.elim_inl, Sum.elim_inr] at this
                | a => label_contra hl
                | a₂ => label_contra hl
              · label_contra hl
    · label_contra hl

theorem not_bisimilar_lazy_test_glued :
    ¬ Bisimilar ((lazyC ⨾ₚ sourceE).close empty) ((testC ⨾ₚ sourceE).close empty) :=
  fun h => not_trace_test_source ((h.traceEq _).mp trace_lazy_source)

end Composition

open Composition in
/-- **Closed bisimilarity under every marking is still not a congruence for
gluing.**  `lazyN` and `testN` are bisimilar from every boundary and internal
marking, yet glued to the same source of boundary tokens they are not
bisimilar. -/
theorem bisimilar_everywhere_not_congruence :
    (∀ (mB : Unit → Nat) (x : Q4 → Nat),
      Bisimilar ((⟨lazyN, x⟩ : OConf CLab Unit).close mB)
        ((⟨testN, x⟩ : OConf CLab Unit).close mB)) ∧
    ¬ Bisimilar ((lazyC ⨾ₚ sourceE).close empty) ((testC ⨾ₚ sourceE).close empty) :=
  ⟨lazy_bisimilar_test, not_bisimilar_lazy_test_glued⟩

open Composition in
/-- **Open bisimilarity is strictly stronger than "closed-bisimilar under every
boundary marking".**  (The converse inclusion is `OpenBisimilar.bisimilar`.) -/
theorem openBisimilar_strict :
    (∀ mB, Bisimilar (lazyC.close mB) (testC.close mB)) ∧ ¬ OpenBisimilar lazyC testC :=
  ⟨fun mB => lazy_bisimilar_test mB startQ,
   fun h => not_bisimilar_lazy_test_glued (h.glue_left sourceE |>.bisimilar empty)⟩

end Tense
end Pflow
