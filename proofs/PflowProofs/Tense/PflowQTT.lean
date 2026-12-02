import PflowProofs.Tense.Tropical

/-!
# PflowQTT: quantitative type theory over the tropical semiring

**Provenance.** The original `PflowQTT.lean` ("Atkey's QTT instantiated with
the tropical semiring; the zipper whose hole is a universe") was lost: no copy
was reachable on any host or branch (checked 2026-12-01). This file is a
**rebuild from scratch, 2026-12-01**. It reuses `Tense.Tropical`'s `Trop` as
the grade semiring and `Tense.Net`'s labelled nets and markings. Core Lean 4
only (no mathlib, no Std/Batteries).

**Sources.** Atkey, *Syntax and semantics of quantitative type theory*, LICS
2018 (doi:10.1145/3209108.3209189), for the shape of the judgement (a usage
mode `σ ∈ {0, 1}`, grade vectors on contexts, the application rule
`Γ₁ + πΓ₂`, and the side conditions on the semiring). The definitions and
proofs here are written from the statements, not copied. Nets as linear
resources: Engberg–Winskel 1990 and Martí-Oliet–Meseguer 1989/91. This file
is a semiring-graded refinement of that reading; it is not a new type theory
from scratch (see `PRIOR-WORK.md`, layer 5, candidate a).

## The tense reading

A running net is a zipper `𝓛 × M × 𝓡`. Here each part gets a universe:

* **PAST (left context).** A *graded context*: a context `Γ` with a grade
  vector `γ : ℕ → Trop`. Grades accumulate tropically. Along a history they
  multiply (`⊠ = +`): firing `t` after a past `p` multiplies `p`'s grade by
  `fin (w t)` (`Zip.step_typed`, `past_grade`). Across alternatives and shared uses
  they add (`⊞ = max`). The grade of the initial marking in a past term is
  exactly the max-plus summary `sigma` of its histories (`past_grade`), the
  semiring homomorphism of `Tense.Tropical`.
* **PRESENT (the hole).** The current marking is a **primitive type**,
  `Ty.mark`: a base sort of the syntax, not a parameter of the judgement.
  `fire t : (x :^{fin (w t)} mark) → mark` is a primitive constant. The hole
  of the zipper is this type: a past term `x : mark ⊢ p : mark` *is* the left
  context, and the marking it evaluates to is the focus (`Zip.Focus`).
* **FUTURE (right context).** Observers and guards: `observe o : (x :^0 mark)
  → obs`. They look at the marking and do not consume it. The future is used
  at grade `0` (Atkey's erased mode): `future_erases` shows that an
  observation of any past has grade vector `0`, and `Has.erased_zero` that the
  whole erased fragment uses no resources.

## What idempotent addition costs (and buys)

`Trop` addition is `max`, so it is idempotent: `ρ ⊞ ρ = ρ`. Context addition
therefore does **not** count total use; it bounds **peak** use. Consequences,
all proved below:

* contraction is free: two uses of a variable at grade `ρ` merge into one use
  at grade `ρ` (`contraction`, from `Trop.add_idem`), whereas over `(ℕ, +)` it
  would cost `2ρ`;
* no additive map can count uses: if `φ (m + n) = φ m ⊞ φ n` then
  `φ (n + 1) = φ 1` for every `n` (`no_use_counting`).

For token counting this means a grade is a **cost bound**, not a linearity
certificate. The type system does not stop a marking variable from being used
twice; conservation of tokens is enforced by the net semantics (`LNet.fire`
subtracts), and the grade measures the max-plus cost of the histories. The
*total* along a history is counted by `⊠` (sequential composition), which is
why the tropical product, not the sum, carries the token weight.

## Which of Atkey's side conditions hold

* `Trop` is a commutative semiring with `0 = −∞`, `1 = fin 0` (`Tense.Tropical`).
* zero-sum-free (positive): `x ⊞ y = 0 → x = 0 ∧ y = 0` (`grade_add_eq_zero`);
* no zero divisors: `x ⊠ y = 0 → x = 0 ∨ y = 0` (`grade_mul_eq_zero`);
* nontrivial: `1 ≠ 0` (`grade_one_ne_zero`).
* The natural order of an idempotent semiring, `x ≼ y :↔ x ⊞ y = y`, is a
  partial order with least element `0`, `⊞` its join, and `⊠` monotone
  (`gle_*`). Unlike QTT's usual `{0, 1, ω}`, there is no top grade: every
  grade is a finite bound.

Both side conditions are used, in the substitution lemma (`Has.subst`): when
the substituted term is only available erased, the variable's grade is `0`,
and zero-sum-freeness plus the absence of zero divisors push that down to every
occurrence.

## Scope (what this file is and is not)

The fragment is the **simply typed** part of QTT: types do not depend on
terms. Atkey's dependent part (types indexed by erased terms) and his
semantics (quantitative categories with families) are not formalized here.
Contexts and grade vectors are total functions `ℕ → _` (de Bruijn), which
makes the pointwise algebra definitional; a variable not used by a term has
grade `0`.

Proved, with no `sorry`: the context algebra laws; the erased fragment uses no
resources (`Has.erased_zero`, `Has.to_erased`); weakening at grade `0`
(`Has.weaken`); the grade-exact substitution lemma (`Has.subst`); subject
reduction for `β` and its congruence closure (`Has.beta`, `Has.preserve`);
contraction (`contraction`); the net link (`past_grade`, `past_sound`,
`past_complete`) and the zipper law "moving the hole forward is firing"
(`Zip.focus_step`, `Zip.step_typed`, `Zip.focus_ofHist`).
-/

namespace Pflow
namespace Tense
namespace QTT

open Trop

/-! ## 1. The grade structure: `Trop` as a QTT resource semiring -/

/-- Atkey's positivity condition: the tropical semiring is zero-sum-free. -/
theorem grade_add_eq_zero {x y : Trop} : x ⊞ y = zero ↔ x = zero ∧ y = zero := by
  cases x <;> cases y <;> simp [zero]

/-- Atkey's second condition: the tropical semiring has no zero divisors. -/
theorem grade_mul_eq_zero {x y : Trop} : x ⊠ y = zero ↔ x = zero ∨ y = zero := by
  cases x <;> cases y <;> simp [zero]

theorem grade_one_ne_zero : one ≠ zero := by simp [one, zero]

/-- The natural order of the idempotent semiring: `x ≼ y` iff `x ⊞ y = y`. -/
def gle (x y : Trop) : Prop := x ⊞ y = y

scoped infix:50 " ≼ " => gle

theorem gle_refl (x : Trop) : x ≼ x := add_idem x

theorem gle_antisymm {x y : Trop} (h₁ : x ≼ y) (h₂ : y ≼ x) : x = y := by
  unfold gle at h₁ h₂; rw [← h₂, add_comm, h₁]

theorem gle_trans {x y z : Trop} (h₁ : x ≼ y) (h₂ : y ≼ z) : x ≼ z := by
  unfold gle at *; rw [← h₂, ← add_assoc, h₁]

theorem zero_gle (x : Trop) : zero ≼ x := bot_add x

/-- `⊞` is the join of `≼`. -/
theorem add_gle_iff {x y z : Trop} : x ⊞ y ≼ z ↔ x ≼ z ∧ y ≼ z := by
  unfold gle
  constructor
  · intro h
    constructor
    · rw [← h, ← add_assoc, ← add_assoc, add_idem]
    · rw [← h, add_comm x y, ← add_assoc, ← add_assoc, add_idem]
  · rintro ⟨h₁, h₂⟩; rw [add_assoc, h₂, h₁]

theorem gle_add_left (x y : Trop) : x ≼ x ⊞ y := (add_gle_iff.mp (gle_refl _)).1

theorem gle_add_right (x y : Trop) : y ≼ x ⊞ y := (add_gle_iff.mp (gle_refl _)).2

/-- Multiplication is monotone. -/
theorem mul_gle_mul {x y : Trop} (z : Trop) (h : x ≼ y) : z ⊠ x ≼ z ⊠ y := by
  unfold gle at *; rw [← left_distrib, h]

theorem fin_gle_fin {a b : Nat} : fin a ≼ fin b ↔ a ≤ b := by
  simp only [gle, fin_add_fin, fin.injEq]; omega

/-- **Contraction is free.** Adding a grade to itself does not change it, so
context addition bounds peak use rather than counting total use. -/
theorem grade_contraction_free (ρ : Trop) : ρ ⊞ ρ = ρ := add_idem ρ

/-- **No additive use counter.** A map that turns addition of use counts into
tropical addition is constant on positive counts: `⊞` cannot count. -/
theorem no_use_counting (φ : Nat → Trop) (h : ∀ m n, φ (m + n) = φ m ⊞ φ n) :
    ∀ n, φ (n + 1) = φ 1 := by
  intro n
  induction n with
  | zero => rfl
  | succ n ih => rw [h (n + 1) 1, ih, add_idem]

/-- The tropical *product* does count: along a history the weights add up
(`wsum_append`), which is where token weight is accounted. -/
theorem history_counts {Λ : Type} (wt : Λ → Nat) (u v : List Λ) :
    wsum wt (u ++ v) = wsum wt u ⊠ wsum wt v := wsum_append wt u v

theorem add_add_add_comm (a b c d : Trop) : a ⊞ b ⊞ (c ⊞ d) = a ⊞ c ⊞ (b ⊞ d) := by
  rw [add_assoc, ← add_assoc b, add_comm b c, add_assoc c, ← add_assoc]

/-! ## 2. Graded contexts: pointwise algebra -/

/-- A grade vector: grade of each de Bruijn variable. -/
abbrev GVec := Nat → Trop

def vzero : GVec := fun _ => bot
def vadd (γ δ : GVec) : GVec := fun i => γ i ⊞ δ i
def vsmul (ρ : Trop) (γ : GVec) : GVec := fun i => ρ ⊠ γ i
/-- `ρ` at position `k`, `0` elsewhere. -/
def basis (ρ : Trop) (k : Nat) : GVec := fun i => if i = k then ρ else bot

scoped infixl:65 " ⊞ᵥ " => vadd
scoped infixr:70 " ⊠ᵥ " => vsmul

theorem vadd_assoc (γ δ ε : GVec) : γ ⊞ᵥ δ ⊞ᵥ ε = γ ⊞ᵥ (δ ⊞ᵥ ε) :=
  funext fun i => add_assoc (γ i) (δ i) (ε i)
theorem vadd_comm (γ δ : GVec) : γ ⊞ᵥ δ = δ ⊞ᵥ γ :=
  funext fun i => add_comm (γ i) (δ i)
theorem vadd_idem (γ : GVec) : γ ⊞ᵥ γ = γ := funext fun i => add_idem (γ i)
theorem vzero_vadd (γ : GVec) : vzero ⊞ᵥ γ = γ := funext fun i => bot_add (γ i)
theorem vadd_vzero (γ : GVec) : γ ⊞ᵥ vzero = γ := funext fun i => add_bot (γ i)
theorem vsmul_vadd (ρ : Trop) (γ δ : GVec) : ρ ⊠ᵥ (γ ⊞ᵥ δ) = ρ ⊠ᵥ γ ⊞ᵥ ρ ⊠ᵥ δ :=
  funext fun i => left_distrib ρ (γ i) (δ i)
theorem add_vsmul (ρ π : Trop) (γ : GVec) : (ρ ⊞ π) ⊠ᵥ γ = ρ ⊠ᵥ γ ⊞ᵥ π ⊠ᵥ γ :=
  funext fun i => right_distrib ρ π (γ i)
theorem vsmul_vsmul (ρ π : Trop) (γ : GVec) : ρ ⊠ᵥ π ⊠ᵥ γ = (ρ ⊠ π) ⊠ᵥ γ :=
  funext fun i => (mul_assoc ρ π (γ i)).symm
theorem one_vsmul (γ : GVec) : one ⊠ᵥ γ = γ := funext fun i => one_mul (γ i)
theorem zero_vsmul (γ : GVec) : bot ⊠ᵥ γ = vzero := funext fun i => bot_mul (γ i)
theorem vsmul_vzero (ρ : Trop) : ρ ⊠ᵥ vzero = vzero := funext fun _ => mul_bot ρ

/-- Context addition is idempotent: the peak-use reading of `⊞` on contexts. -/
theorem context_contraction_free (γ : GVec) : γ ⊞ᵥ γ = γ := vadd_idem γ

/-! ### Extending, inserting and deleting positions -/

/-- Context extension (the new variable is `0`). -/
def scons {α : Type} (x : α) (f : Nat → α) : Nat → α
  | 0 => x
  | i + 1 => f i

/-- Insert `x` at position `k`, shifting later positions up. -/
def ins {α : Type} (k : Nat) (x : α) (f : Nat → α) : Nat → α :=
  fun i => if i < k then f i else if i = k then x else f (i - 1)

/-- Delete position `k`, shifting later positions down. -/
def del {α : Type} (k : Nat) (f : Nat → α) : Nat → α :=
  fun i => if i < k then f i else f (i + 1)

theorem ins_zero {α : Type} (x : α) (f : Nat → α) : ins 0 x f = scons x f := by
  funext j; cases j <;> simp [ins, scons]

theorem ins_scons {α : Type} (k : Nat) (x y : α) (f : Nat → α) :
    ins (k + 1) x (scons y f) = scons y (ins k x f) := by
  funext j
  cases j with
  | zero => simp [ins, scons]
  | succ j =>
    simp only [ins, scons]
    by_cases h1 : j < k
    · simp [h1]
    · by_cases h2 : j = k
      · simp [h2]
      · have h3 : ¬ j + 1 < k + 1 := by omega
        have h4 : ¬ j + 1 = k + 1 := by omega
        obtain ⟨j', rfl⟩ : ∃ j', j = j' + 1 := ⟨j - 1, by omega⟩
        simp [h1, h2, h3]

theorem del_scons {α : Type} (k : Nat) (y : α) (f : Nat → α) :
    del (k + 1) (scons y f) = scons y (del k f) := by
  funext j
  cases j with
  | zero => simp [del, scons]
  | succ j => simp [del, scons]

theorem del_zero_scons {α : Type} (y : α) (f : Nat → α) : del 0 (scons y f) = f := by
  funext j; simp [del, scons]

theorem ins_at_shift {α : Type} (k i : Nat) (x : α) (f : Nat → α) :
    ins k x f (if i < k then i else i + 1) = f i := by
  by_cases h : i < k
  · simp [ins, h]
  · have h1 : ¬ (i + 1 < k) := by omega
    have h2 : ¬ (i + 1 = k) := by omega
    simp [ins, h, h1, h2]

theorem ins_basis (k i : Nat) (ρ : Trop) :
    ins k bot (basis ρ i) = basis ρ (if i < k then i else i + 1) := by
  funext j
  by_cases hik : i < k
  · simp only [hik, if_true, ins, basis]
    by_cases h1 : j < k
    · simp [h1]
    · by_cases h2 : j = k
      · have : ¬ k = i := by omega
        simp [h2, this]
      · have : ¬ j - 1 = i := by omega
        have : ¬ j = i := by omega
        simp [*]
  · simp only [hik, if_false, ins, basis]
    by_cases h1 : j < k
    · have : ¬ j = i := by omega
      have : ¬ j = i + 1 := by omega
      simp [*]
    · by_cases h2 : j = k
      · have : ¬ k = i + 1 := by omega
        simp [h2, this]
      · by_cases h3 : j = i + 1
        · subst h3; simp [h1, h2]
        · have : ¬ j - 1 = i := by omega
          simp [h1, h2, h3, this]

theorem ins_vzero (k : Nat) : ins k bot vzero = vzero := by
  funext j; simp only [ins, vzero]; split <;> (try split) <;> rfl

theorem ins_app_grade (k : Nat) (π : Trop) (γ₁ γ₂ : GVec) :
    ins k bot (γ₁ ⊞ᵥ π ⊠ᵥ γ₂) = ins k bot γ₁ ⊞ᵥ π ⊠ᵥ ins k bot γ₂ := by
  funext j; simp only [ins, vadd, vsmul]
  split
  · rfl
  · split
    · simp
    · rfl

theorem ins_vadd (k : Nat) (γ₁ γ₂ : GVec) :
    ins k bot (γ₁ ⊞ᵥ γ₂) = ins k bot γ₁ ⊞ᵥ ins k bot γ₂ := by
  funext j; simp only [ins, vadd]
  split
  · rfl
  · split
    · simp
    · rfl

theorem del_vzero (k : Nat) : del k vzero = vzero := by
  funext j; simp only [del, vzero]; split <;> rfl

theorem del_vadd (k : Nat) (γ δ : GVec) : del k (γ ⊞ᵥ δ) = del k γ ⊞ᵥ del k δ := by
  funext j; simp only [del, vadd]; split <;> rfl

theorem del_vsmul (k : Nat) (ρ : Trop) (γ : GVec) : del k (ρ ⊠ᵥ γ) = ρ ⊠ᵥ del k γ := by
  funext j; simp only [del, vsmul]; split <;> rfl

/-! ## 3. The core fragment: syntax and typing -/

/-- Types. `mark` is the primitive marking type, the hole of the zipper;
`obs` is the type of observations (the future); `fn π A B` is the graded
function type `(x :^π A) → B`. -/
inductive Ty
  | mark
  | obs
  | fn (π : Trop) (A B : Ty)

/-- Terms over transition names `T` and observer names `O` (de Bruijn).
`fire t` and `observe o` are primitive constants; `alt` is a choice between
two alternatives (its grade is the join). -/
inductive Tm (T O : Type)
  | var (i : Nat)
  | lam (π : Trop) (A : Ty) (b : Tm T O)
  | app (f a : Tm T O)
  | fire (t : T)
  | observe (o : O)
  | alt (a b : Tm T O)

/-- Atkey's usage mode `σ ∈ {0, 1}`: `erased` judgements check types only and
use no resources; `present` judgements account for usage. -/
inductive Mode
  | erased
  | present
  deriving DecidableEq

/-- `σ · π` for `σ ∈ {0, 1}`. -/
def Mode.scale : Mode → Trop → Trop
  | .erased, _ => bot
  | .present, π => π

/-- The mode of an argument to a `π`-graded function in mode `σ`: erased iff
`σ = 0` or `π = 0` (Atkey's rule; it needs `σπ = 0 ↔ σ = 0 ∨ π = 0`). -/
def Mode.arg : Mode → Trop → Mode
  | .erased, _ => .erased
  | .present, .bot => .erased
  | .present, .fin _ => .present

variable {T O : Type}

/-- The typing judgement `Γ ⊢^σ_γ t : A`, with `w t` the token weight of
transition `t`. Conclusions carry their grade vector as an equation so that
rules apply to any presentation of it. -/
inductive Has (w : T → Nat) : Mode → (Nat → Ty) → GVec → Tm T O → Ty → Prop
  | var {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {i : Nat} {A : Ty} :
      Γ i = A → γ = basis (σ.scale one) i → Has w σ Γ γ (.var i) A
  | lam {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {π : Trop} {A : Ty} {b : Tm T O} {B : Ty} :
      Has w σ (scons A Γ) (scons (σ.scale π) γ) b B →
      Has w σ Γ γ (.lam π A b) (.fn π A B)
  | app {σ : Mode} {Γ : Nat → Ty} {γ γ₁ γ₂ : GVec} {π : Trop} {f a : Tm T O} {A B : Ty} :
      Has w σ Γ γ₁ f (.fn π A B) → Has w (σ.arg π) Γ γ₂ a A →
      γ = γ₁ ⊞ᵥ π ⊠ᵥ γ₂ → Has w σ Γ γ (.app f a) B
  | fire {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : T} :
      γ = vzero → Has w σ Γ γ (.fire t) (.fn (.fin (w t)) .mark .mark)
  | observe {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {o : O} :
      γ = vzero → Has w σ Γ γ (.observe o) (.fn bot .mark .obs)
  | alt {σ : Mode} {Γ : Nat → Ty} {γ γ₁ γ₂ : GVec} {a b : Tm T O} {A : Ty} :
      Has w σ Γ γ₁ a A → Has w σ Γ γ₂ b A → γ = γ₁ ⊞ᵥ γ₂ → Has w σ Γ γ (.alt a b) A

variable {w : T → Nat}

/-! ### The erased (future) fragment uses no resources -/

/-- In erased mode every grade is `0`. -/
theorem Has.erased_zero {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : Tm T O} {A : Ty}
    (h : Has w σ Γ γ t A) : σ = .erased → γ = vzero := by
  induction h with
  | var _ hγ => intro hσ; subst hσ; subst hγ; funext j; simp [basis, Mode.scale, vzero]
  | @lam σ Γ γ π A b B _ ih =>
    intro hσ
    have e := ih hσ
    funext j
    have := congrFun e (j + 1)
    simpa [scons, vzero] using this
  | @app σ Γ γ γ₁ γ₂ π f a A B _ _ hγ ih₁ ih₂ =>
    intro hσ; subst hσ; subst hγ
    rw [ih₁ rfl, ih₂ rfl, vsmul_vzero, vadd_vzero]
  | fire hγ => intro _; exact hγ
  | observe hγ => intro _; exact hγ
  | alt _ _ hγ ih₁ ih₂ => intro hσ; subst hγ; rw [ih₁ hσ, ih₂ hσ, vadd_vzero]

/-- Every derivation has an erased shadow: the `0`-fragment is ordinary typing. -/
theorem Has.to_erased {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : Tm T O} {A : Ty}
    (h : Has w σ Γ γ t A) : Has w .erased Γ vzero t A := by
  induction h with
  | var hΓ _ =>
    exact Has.var hΓ (by funext j; simp [basis, Mode.scale, vzero])
  | @lam σ Γ γ π A b B _ ih =>
    have e : scons (Mode.scale .erased π) vzero = (vzero : GVec) := by
      funext j; cases j <;> rfl
    exact Has.lam (by rw [e]; exact ih)
  | app _ _ _ ih₁ ih₂ =>
    exact Has.app ih₁ ih₂ (by rw [vsmul_vzero, vadd_vzero])
  | fire _ => exact Has.fire rfl
  | observe _ => exact Has.observe rfl
  | alt _ _ _ ih₁ ih₂ => exact Has.alt ih₁ ih₂ (by rw [vadd_vzero])

/-! ### Weakening at grade `0` -/

/-- Shift free variables `≥ k` up by one. -/
def shift (k : Nat) : Tm T O → Tm T O
  | .var i => .var (if i < k then i else i + 1)
  | .lam π A b => .lam π A (shift (k + 1) b)
  | .app f a => .app (shift k f) (shift k a)
  | .fire t => .fire t
  | .observe o => .observe o
  | .alt a b => .alt (shift k a) (shift k b)

/-- **Admissible weakening at grade 0**: a fresh variable may be inserted
anywhere in the context, at grade `0`, in either mode. -/
theorem Has.weaken {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : Tm T O} {B : Ty}
    (h : Has w σ Γ γ t B) :
    ∀ (k : Nat) (A : Ty), Has w σ (ins k A Γ) (ins k bot γ) (shift k t) B := by
  induction h with
  | @var σ Γ γ i A' hΓ hγ =>
    intro k A
    subst hγ
    exact Has.var (by rw [ins_at_shift]; exact hΓ) (ins_basis k i _)
  | @lam σ Γ γ π A' b B _ ih =>
    intro k A
    have := ih (k + 1) A
    rw [ins_scons, ins_scons] at this
    exact Has.lam this
  | app _ _ hγ ih₁ ih₂ =>
    intro k A
    subst hγ
    exact Has.app (ih₁ k A) (ih₂ k A) (ins_app_grade _ _ _ _)
  | fire hγ => intro k A; subst hγ; exact Has.fire (ins_vzero k)
  | observe hγ => intro k A; subst hγ; exact Has.observe (ins_vzero k)
  | alt _ _ hγ ih₁ ih₂ =>
    intro k A
    subst hγ
    exact Has.alt (ih₁ k A) (ih₂ k A) (ins_vadd _ _ _)

/-! ### Substitution -/

/-- Substitute `u` for variable `k`, shifting later variables down. -/
def subst (k : Nat) (u : Tm T O) : Tm T O → Tm T O
  | .var i => if i < k then .var i else if i = k then u else .var (i - 1)
  | .lam π A b => .lam π A (subst (k + 1) (shift 0 u) b)
  | .app f a => .app (subst k u f) (subst k u a)
  | .fire t => .fire t
  | .observe o => .observe o
  | .alt a b => .alt (subst k u a) (subst k u b)

theorem subst_grade_lam (k : Nat) (ρ x : Trop) (γ δ : GVec) :
    del (k + 1) (scons ρ γ) ⊞ᵥ x ⊠ᵥ scons bot δ = scons ρ (del k γ ⊞ᵥ x ⊠ᵥ δ) := by
  funext j
  cases j with
  | zero => simp [del, scons, vadd, vsmul]
  | succ j =>
    simp only [del, scons, vadd, vsmul]
    by_cases h : j < k
    · have h' : j + 1 < k + 1 := by omega
      simp [h, h']
    · have h' : ¬ j + 1 < k + 1 := by omega
      simp [h, h']

theorem alg_app (a b x y d π : Trop) :
    a ⊞ π ⊠ b ⊞ (x ⊞ π ⊠ y) ⊠ d = a ⊞ x ⊠ d ⊞ π ⊠ (b ⊞ y ⊠ d) := by
  rw [right_distrib, mul_assoc, left_distrib, add_add_add_comm]

theorem alg_alt (a b x y d : Trop) :
    a ⊞ b ⊞ (x ⊞ y) ⊠ d = a ⊞ x ⊠ d ⊞ (b ⊞ y ⊠ d) := by
  rw [right_distrib, add_add_add_comm]

/-- **Substitution lemma (grade-exact).** If `t` uses variable `k` at grade
`γ k`, and `u` is typed with grades `δ` in mode `τ`, then `t[u/k]` is typed
with grades `del k γ + (γ k)·δ`. The side condition says that a term available
only erased may be substituted only for a variable of grade `0`; it is
discharged through Atkey's two side conditions on the semiring. -/
theorem Has.subst {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : Tm T O} {B : Ty}
    (h : Has w σ Γ γ t B) :
    ∀ (k : Nat) (τ : Mode) (u : Tm T O) (δ : GVec),
      Has w τ (del k Γ) δ u (Γ k) → (τ = .erased → γ k = bot) →
      Has w σ (del k Γ) (del k γ ⊞ᵥ γ k ⊠ᵥ δ) (QTT.subst k u t) B := by
  induction h with
  | @var σ Γ γ i A hΓ hγ =>
    intro k τ u δ hu hc
    subst hγ
    by_cases h1 : i < k
    · have hk : ¬ k = i := by omega
      have e : del k (basis (σ.scale one) i) ⊞ᵥ basis (σ.scale one) i k ⊠ᵥ δ =
          basis (σ.scale one) i := by
        funext j
        simp only [del, basis, vadd, vsmul, hk, if_false, bot_mul, add_bot]
        by_cases hj : j < k
        · simp [hj]
        · have : ¬ j + 1 = i := by omega
          have : ¬ j = i := by omega
          simp [*]
      simp only [QTT.subst, h1, if_true]
      rw [e]
      exact Has.var (by simp [del, h1, hΓ]) rfl
    · by_cases h2 : i = k
      · subst h2
        simp only [QTT.subst, h1, if_false, if_true]
        have e : del i (basis (σ.scale one) i) = vzero := by
          funext j; simp only [del, basis, vzero]
          by_cases hj : j < i
          · have : ¬ j = i := by omega
            simp [hj, this]
          · have : ¬ j + 1 = i := by omega
            simp [hj, this]
        rw [e, vzero_vadd]
        simp only [basis, if_true]
        rw [← hΓ]
        cases σ with
        | erased =>
          simp only [Mode.scale]; rw [zero_vsmul]; exact hu.to_erased
        | present =>
          cases τ with
          | erased =>
            exfalso
            have := hc rfl
            simp [basis, Mode.scale, one] at this
          | present => simp only [Mode.scale]; rw [one_vsmul]; exact hu
      · have hk : ¬ k = i := by omega
        simp only [QTT.subst, h1, h2, if_false]
        have e : del k (basis (σ.scale one) i) ⊞ᵥ basis (σ.scale one) i k ⊠ᵥ δ =
            basis (σ.scale one) (i - 1) := by
          funext j
          simp only [del, basis, vadd, vsmul, hk, if_false, bot_mul, add_bot]
          by_cases hj : j < k
          · have : ¬ j = i := by omega
            have : ¬ j = i - 1 := by omega
            simp [*]
          · by_cases hj' : j + 1 = i
            · subst hj'
              simp [hj]
            · have : ¬ j = i - 1 := by omega
              simp [hj, hj', this]
        rw [e]
        have : ¬ i - 1 < k := by omega
        exact Has.var (by simp only [del, this, if_false]; rw [show i - 1 + 1 = i by omega]; exact hΓ) rfl
  | @lam σ Γ γ π A b B _ ih =>
    intro k τ u δ hu hc
    have hu' : Has w τ (del (k + 1) (scons A Γ)) (scons bot δ) (shift 0 u) (scons A Γ (k + 1)) := by
      have := hu.weaken 0 A
      rw [ins_zero, ins_zero] at this
      rw [del_scons]; exact this
    have := ih (k + 1) τ (shift 0 u) (scons bot δ) hu' hc
    rw [del_scons, subst_grade_lam] at this
    exact Has.lam this
  | @app σ Γ γ γ₁ γ₂ π f a A B hf ha hγ ih₁ ih₂ =>
    intro k τ u δ hu hc
    subst hγ
    have hc' : τ = .erased → γ₁ k = bot ∧ π ⊠ γ₂ k = bot := fun e =>
      grade_add_eq_zero.mp (hc e)
    have c₁ : τ = .erased → γ₁ k = bot := fun e => (hc' e).1
    have c₂ : τ = .erased → γ₂ k = bot := by
      intro e
      cases hm : σ.arg π with
      | erased => rw [ha.erased_zero hm]; rfl
      | present =>
        have hπ := grade_mul_eq_zero.mp (hc' e).2
        rcases hπ with hπ | hπ
        · cases σ <;> simp [Mode.arg, hπ, zero] at hm
        · exact hπ
    have r₁ := ih₁ k τ u δ hu c₁
    have r₂ := ih₂ k τ u δ hu c₂
    refine Has.app r₁ r₂ ?_
    funext j
    simp only [del, vadd, vsmul]
    split <;> exact alg_app _ _ _ _ _ _
  | fire hγ =>
    intro k τ u δ _ _
    subst hγ
    exact Has.fire (by rw [del_vzero, show (vzero : GVec) k = bot from rfl, zero_vsmul, vadd_vzero])
  | observe hγ =>
    intro k τ u δ _ _
    subst hγ
    exact Has.observe (by rw [del_vzero, show (vzero : GVec) k = bot from rfl, zero_vsmul, vadd_vzero])
  | @alt σ Γ γ γ₁ γ₂ a b A _ _ hγ ih₁ ih₂ =>
    intro k τ u δ hu hc
    subst hγ
    have c₁ : τ = .erased → γ₁ k = bot := fun e => (grade_add_eq_zero.mp (hc e)).1
    have c₂ : τ = .erased → γ₂ k = bot := fun e => (grade_add_eq_zero.mp (hc e)).2
    refine Has.alt (ih₁ k τ u δ hu c₁) (ih₂ k τ u δ hu c₂) ?_
    funext j
    simp only [del, vadd, vsmul]
    split <;> exact alg_alt _ _ _ _ _

/-- **Contraction** (a corollary of substitution): two adjacent variables of
the same type and grade `ρ` merge into one variable of grade `ρ`, because
`ρ ⊞ ρ = ρ`. Over `(ℕ, +)` the merged grade would be `2ρ`. -/
theorem contraction {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {t : Tm T O} {A B : Ty} {ρ : Trop}
    (h : Has w σ (scons A (scons A Γ)) (scons ρ (scons ρ γ)) t B) :
    Has w σ (scons A Γ) (scons ρ γ) (QTT.subst 0 (.var 0) t) B := by
  have hu : Has w .present (del 0 (scons A (scons A Γ))) (basis one 0) (.var 0 : Tm T O)
      (scons A (scons A Γ) 0) := Has.var rfl rfl
  have := h.subst 0 .present (.var 0 : Tm T O) (basis one 0) hu (fun e => nomatch e)
  rw [del_zero_scons, del_zero_scons] at this
  have e : scons ρ γ ⊞ᵥ ρ ⊠ᵥ basis one 0 = scons ρ γ := by
    funext j
    cases j with
    | zero => simp [scons, vadd, vsmul, basis, mul_one, add_idem]
    | succ j => simp [scons, vadd, vsmul, basis]
  have e' : scons ρ (scons ρ γ) 0 = ρ := rfl
  rw [e', e] at this
  exact this

/-! ### Subject reduction -/

/-- **β preserves typing and grades exactly.** -/
theorem Has.beta {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {π : Trop} {A B : Ty}
    {b a : Tm T O} (h : Has w σ Γ γ (.app (.lam π A b) a) B) :
    Has w σ Γ γ (QTT.subst 0 a b) B := by
  cases h with
  | @app _ _ _ γ₁ γ₂ _ _ _ A' _ hf ha hγ =>
    cases hf with
    | lam hb =>
      subst hγ
      have hc : σ.arg π = .erased → scons (σ.scale π) γ₁ 0 = bot := by
        intro e
        cases σ with
        | erased => rfl
        | present => cases π with
          | bot => rfl
          | fin n => simp [Mode.arg] at e
      have := hb.subst 0 (σ.arg π) a γ₂ (by rw [del_zero_scons]; exact ha) hc
      rw [del_zero_scons, del_zero_scons] at this
      cases σ with
      | present => exact this
      | erased =>
        have e₁ : γ₁ = vzero := by
          have := (Has.lam hb).erased_zero rfl; exact this
        have e₂ : γ₂ = vzero := ha.erased_zero rfl
        subst e₁ e₂
        simpa [vsmul_vzero, vadd_vzero, scons, Mode.scale, zero_vsmul] using this

/-- One-step reduction: `β` and its congruence closure. -/
inductive Red : Tm T O → Tm T O → Prop
  | beta {π : Trop} {A : Ty} {b a : Tm T O} : Red (.app (.lam π A b) a) (QTT.subst 0 a b)
  | lam {π : Trop} {A : Ty} {b b' : Tm T O} : Red b b' → Red (.lam π A b) (.lam π A b')
  | appL {f f' a : Tm T O} : Red f f' → Red (.app f a) (.app f' a)
  | appR {f a a' : Tm T O} : Red a a' → Red (.app f a) (.app f a')
  | altL {a a' b : Tm T O} : Red a a' → Red (.alt a b) (.alt a' b)
  | altR {a b b' : Tm T O} : Red b b' → Red (.alt a b) (.alt a b')

/-- **Subject reduction with exact grades.** -/
theorem Has.preserve {t t' : Tm T O} (r : Red t t') :
    ∀ {σ : Mode} {Γ : Nat → Ty} {γ : GVec} {B : Ty},
      Has w σ Γ γ t B → Has w σ Γ γ t' B := by
  induction r with
  | beta => intro σ Γ γ B h; exact h.beta
  | lam _ ih => intro σ Γ γ B h; cases h with | lam hb => exact Has.lam (ih hb)
  | appL _ ih => intro σ Γ γ B h; cases h with | app hf ha hγ => exact Has.app (ih hf) ha hγ
  | appR _ ih => intro σ Γ γ B h; cases h with | app hf ha hγ => exact Has.app hf (ih ha) hγ
  | altL _ ih => intro σ Γ γ B h; cases h with | alt ha hb hγ => exact Has.alt (ih ha) hb hγ
  | altR _ ih => intro σ Γ γ B h; cases h with | alt ha hb hγ => exact Has.alt ha (ih hb) hγ

/-! ### The future is used at grade `0` -/

/-- **Observation does not consume.** An observation of any past has grade
vector `0`: the observed term is checked in erased mode. -/
theorem future_erases {Γ : Nat → Ty} {γ : GVec} {o : O} {p : Tm T O}
    (h : Has w .present Γ γ (.app (.observe o) p) .obs) : γ = vzero := by
  cases h with
  | app hf ha hγ =>
    cases hf with
    | observe h₁ => subst hγ h₁; rw [zero_vsmul, vadd_vzero]

/-- The observed past is typed in erased mode. -/
theorem future_arg_erased {Γ : Nat → Ty} {γ : GVec} {o : O} {p : Tm T O}
    (h : Has w .present Γ γ (.app (.observe o) p) .obs) :
    ∃ γ₂, Has w .erased Γ γ₂ p .mark := by
  cases h with
  | app hf ha _ => cases hf with | observe _ => exact ⟨_, ha⟩

/-! ## 4. The link to nets -/

/-- Past terms: built from the initial marking (variable `0`) by firing and by
choice. They are the left context of the zipper. -/
inductive IsPast : Tm T O → Prop
  | init : IsPast (.var 0)
  | fire (t : T) {p : Tm T O} : IsPast p → IsPast (.app (.fire t) p)
  | alt {p q : Tm T O} : IsPast p → IsPast q → IsPast (.alt p q)

/-- The histories (transition sequences, oldest first) a past term denotes. -/
def hist : Tm T O → List (List T)
  | .var _ => [[]]
  | .app (.fire t) p => (hist p).map (· ++ [t])
  | .alt p q => hist p ++ hist q
  | _ => []

theorem sigma_map_snoc (wt : T → Nat) (t : T) (L : List (List T)) :
    sigma wt (L.map (· ++ [t])) = sigma wt L ⊠ fin (wt t) := by
  induction L with
  | nil => simp [sigma]
  | cons v L ih =>
    simp only [List.map, sigma, ih, wsum_append, right_distrib]
    congr 2

/-- **A past term's grade is the tropical summary of its histories.** The
initial marking is used at grade `sigma w (hist p)`, the max-plus sum over the
term's histories of the max-plus product of their token weights, and nothing
else is used. -/
theorem past_grade {Γ : Nat → Ty} {p : Tm T O} (hp : IsPast p) :
    ∀ {γ : GVec}, Has w .present Γ γ p .mark → γ = basis (sigma w (hist p)) 0 := by
  induction hp with
  | init =>
    intro γ h
    cases h with
    | var _ hγ => rw [hγ]; simp [hist, sigma_unit, Mode.scale]
  | fire t _ ih =>
    intro γ h
    cases h with
    | app hf ha hγ =>
      cases hf with
      | fire h₁ =>
        subst hγ h₁
        rw [ih ha]
        funext j
        simp only [vadd, vsmul, basis, vzero, hist, sigma_map_snoc]
        split
        · rw [bot_add, mul_comm]
        · simp
  | alt _ _ ih₁ ih₂ =>
    intro γ h
    cases h with
    | alt ha hb hγ =>
      subst hγ
      rw [ih₁ ha, ih₂ hb]
      funext j
      simp only [vadd, basis, hist, sigma_union]
      split <;> simp

variable {Λ : Type}

/-- Firing sequences (oldest first). -/
inductive Fires (N : LNet Λ) : N.Marking → List N.T → N.Marking → Prop
  | nil (m : N.Marking) : Fires N m [] m
  | cons {m m' : N.Marking} {t : N.T} {h : List N.T} :
      N.Enabled t m → Fires N (N.fire t m) h m' → Fires N m (t :: h) m'

theorem Fires.snoc {N : LNet Λ} {m m₁ : N.Marking} {h : List N.T} {t : N.T}
    (hf : Fires N m h m₁) (he : N.Enabled t m₁) : Fires N m (h ++ [t]) (N.fire t m₁) := by
  induction hf with
  | nil m => exact Fires.cons he (Fires.nil _)
  | cons he' _ ih => exact Fires.cons he' (ih he)

theorem Fires.of_snoc {N : LNet Λ} {m m' : N.Marking} {t : N.T} :
    ∀ {h : List N.T}, Fires N m (h ++ [t]) m' →
      ∃ m₁, Fires N m h m₁ ∧ N.Enabled t m₁ ∧ m' = N.fire t m₁ := by
  intro h
  induction h generalizing m with
  | nil =>
    intro hf
    cases hf with
    | cons he hr => cases hr with | nil => exact ⟨m, Fires.nil _, he, rfl⟩
  | cons s h ih =>
    intro hf
    cases hf with
    | cons he hr =>
      obtain ⟨m₁, h₁, he₁, rfl⟩ := ih hr
      exact ⟨m₁, Fires.cons he h₁, he₁, rfl⟩

/-- A firing sequence is a trace of the configuration (layer 2's `Trace`). -/
theorem Fires.trace {N : LNet Λ} {m m' : N.Marking} {h : List N.T}
    (hf : Fires N m h m') : Trace ⟨N, m⟩ (h.map N.label) := by
  induction hf with
  | nil m => exact Trace.nil _
  | @cons m m' t h he _ ih => exact Trace.cons ⟨t, he, rfl, rfl⟩ ih

/-- Evaluation of a past term from an initial marking `m` to the marking in
the hole. `alt` is nondeterministic. -/
inductive Runs (N : LNet Λ) (m : N.Marking) : Tm N.T O → N.Marking → Prop
  | init : Runs N m (.var 0) m
  | fire {p : Tm N.T O} {m₁ : N.Marking} (t : N.T) :
      Runs N m p m₁ → N.Enabled t m₁ → Runs N m (.app (.fire t) p) (N.fire t m₁)
  | altL {p q : Tm N.T O} {m' : N.Marking} : Runs N m p m' → Runs N m (.alt p q) m'
  | altR {p q : Tm N.T O} {m' : N.Marking} : Runs N m q m' → Runs N m (.alt p q) m'

theorem Runs.fires {N : LNet Λ} {m m' : N.Marking} {p : Tm N.T O} (hr : Runs N m p m') :
    ∃ h, h ∈ hist p ∧ Fires N m h m' := by
  induction hr with
  | init => exact ⟨[], by simp [hist], Fires.nil _⟩
  | fire t _ he ih =>
    obtain ⟨h, hm, hf⟩ := ih
    exact ⟨h ++ [t], by simp only [hist]; exact List.mem_map_of_mem hm, hf.snoc he⟩
  | altL _ ih =>
    obtain ⟨h, hm, hf⟩ := ih
    exact ⟨h, by simp only [hist]; exact List.mem_append_left _ hm, hf⟩
  | altR _ ih =>
    obtain ⟨h, hm, hf⟩ := ih
    exact ⟨h, by simp only [hist]; exact List.mem_append_right _ hm, hf⟩

theorem tprod_map_label (N : LNet Λ) (wt : Λ → Nat) (h : List N.T) :
    tprod (fun t => wt (N.label t)) h = tprod wt (h.map N.label) := by
  simp [tprod, List.map_map, Function.comp_def]

/-- **Soundness of the past against the net.** Let `p` be a well-typed past
term whose `fire` constants carry the label weights `wt`. Every evaluation of
`p` from `m` is a firing sequence `h` of `N`, hence a trace of `⟨N, m⟩`, and
the grade of the initial marking is a finite `k` that is exactly the max-plus
summary of `p`'s histories and bounds the tropical weight of the realized
trace. -/
theorem past_sound (N : LNet Λ) (wt : Λ → Nat) {Γ : Nat → Ty} {γ : GVec}
    {p : Tm N.T O} {m m' : N.Marking} (hp : IsPast p)
    (ht : Has (fun t => wt (N.label t)) .present Γ γ p .mark) (hr : Runs N m p m') :
    ∃ h k, h ∈ hist p ∧ Fires N m h m' ∧ Trace ⟨N, m⟩ (h.map N.label) ∧
      γ 0 = fin k ∧ IsTropSup (· ∈ hist p) (fun t => wt (N.label t)) k ∧
      tprod wt (h.map N.label) ≤ k := by
  obtain ⟨h, hm, hf⟩ := hr.fires
  obtain ⟨k, hk, hle⟩ := sigma_ub _ _ h hm
  refine ⟨h, k, hm, hf, hf.trace, ?_, (sigma_eq_fin_iff _ _ k).mp hk, ?_⟩
  · rw [past_grade hp ht]; simp [basis, hk]
  · rw [← tprod_map_label]; exact hle

/-- The past term recording a history, latest transition outermost (`r` is the
history reversed). -/
def ofHistRev : List T → Tm T O
  | [] => .var 0
  | t :: r => .app (.fire t) (ofHistRev r)

theorem ofHistRev_isPast (r : List T) : IsPast (ofHistRev (O := O) r) := by
  induction r with
  | nil => exact IsPast.init
  | cons t r ih => exact IsPast.fire t ih

theorem hist_ofHistRev (r : List T) : hist (ofHistRev (O := O) r) = [r.reverse] := by
  induction r with
  | nil => rfl
  | cons t r ih => simp [ofHistRev, hist, ih]

theorem tprod_reverse (wt : T → Nat) (r : List T) : tprod wt r.reverse = tprod wt r := by
  induction r with
  | nil => rfl
  | cons t r ih => rw [List.reverse_cons, tprod_append, ih, tprod_cons]; simp [tprod]; omega

/-- **Completeness of the past.** Every history is a well-typed past term,
whose grade is the tropical product of its token weights. -/
theorem past_complete {Γ : Nat → Ty} (hΓ : Γ 0 = .mark) (r : List T) :
    Has w .present Γ (basis (fin (tprod w r)) 0) (ofHistRev (O := O) r) .mark := by
  induction r with
  | nil => exact Has.var hΓ (by simp [Mode.scale, one, tprod])
  | cons t r ih =>
    refine Has.app (Has.fire rfl) ih ?_
    funext j
    simp only [vadd, vsmul, basis, vzero, tprod_cons]
    split
    · simp
    · simp

/-- Running the term of a history is firing that history. -/
theorem runs_ofHistRev_iff (N : LNet Λ) {m m' : N.Marking} :
    ∀ r : List N.T, Runs N m (ofHistRev (O := O) r) m' ↔ Fires N m r.reverse m' := by
  intro r
  induction r generalizing m' with
  | nil =>
    constructor
    · intro h; cases h; exact Fires.nil _
    · intro h; cases h; exact Runs.init
  | cons t r ih =>
    constructor
    · intro h
      cases h with
      | fire _ hp he => rw [List.reverse_cons]; exact ((ih).mp hp).snoc he
    · intro h
      rw [List.reverse_cons] at h
      obtain ⟨m₁, h₁, he, rfl⟩ := Fires.of_snoc h
      exact Runs.fire t ((ih).mpr h₁) he

/-! ## 5. The zipper: moving the hole forward is firing -/

/-- A zipper over `N`: the initial marking and the left context (a past term).
The hole is the marking the past evaluates to (`Zip.Focus`). -/
structure Zip (N : LNet Λ) (O : Type) where
  init : N.Marking
  past : Tm N.T O

variable {N : LNet Λ}

/-- `m` is (one of) the marking(s) in the hole. -/
def Zip.Focus (z : Zip N O) (m : N.Marking) : Prop := Runs N z.init z.past m

/-- Move the hole forward by `t`: append `t` to the left context. -/
def Zip.step (z : Zip N O) (t : N.T) : Zip N O := ⟨z.init, .app (.fire t) z.past⟩

/-- The zipper built from a history (plug the history into the left context). -/
def Zip.ofHist (m : N.Marking) (h : List N.T) : Zip N O := ⟨m, ofHistRev h.reverse⟩

/-- **Moving the hole forward is firing**: the focus of `z.step t` is
`fire t` applied to the focus of `z`, when `t` is enabled there. -/
theorem Zip.focus_step (z : Zip N O) (t : N.T) (m'' : N.Marking) :
    (z.step t).Focus m'' ↔ ∃ m', z.Focus m' ∧ N.Enabled t m' ∧ m'' = N.fire t m' := by
  constructor
  · intro h
    cases h with
    | fire _ hp he => exact ⟨_, hp, he, rfl⟩
  · rintro ⟨m', hp, he, rfl⟩
    exact Runs.fire t hp he

/-- At the level of judgements, stepping multiplies the grade of the past by
the token weight of the fired transition (tropical product along history). -/
theorem Zip.step_typed {w : N.T → Nat} {Γ : Nat → Ty} {γ : GVec} (z : Zip N O) (t : N.T)
    (h : Has w .present Γ γ z.past .mark) :
    Has w .present Γ (fin (w t) ⊠ᵥ γ) (z.step t).past .mark :=
  Has.app (Has.fire rfl) h (by rw [vzero_vadd])

theorem Zip.step_isPast (z : Zip N O) (t : N.T) (h : IsPast z.past) :
    IsPast (z.step t).past := IsPast.fire t h

/-- **Plug then focus**: the hole of the zipper of a history `h` is exactly
the marking reached by firing `h`. -/
theorem Zip.focus_ofHist (m m' : N.Marking) (h : List N.T) :
    (Zip.ofHist (O := O) m h).Focus m' ↔ Fires N m h m' := by
  have := runs_ofHistRev_iff (O := O) N (m := m) (m' := m') h.reverse
  rw [List.reverse_reverse] at this
  exact this

end QTT
end Tense
end Pflow
