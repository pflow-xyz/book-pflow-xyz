import PflowProofs.Tense.Equalities

/-!
# The tropical (max-plus) semiring and the past summary as a homomorphism

Core Lean 4 only.  This closes layer 1's open item: layer 2 stated the tropical
summary *relationally* (`tprod`, `IsTropSup`); here it gets a semiring to live
in.

`Trop = ℕ ∪ {−∞}` with (notation `⊞` for ⊕, `⊠` for ⊗, since `⊕` is `Sum` in core) `a ⊕ b = max a b` (unit `−∞`) and `a ⊗ b = a + b`
(unit `0`, absorbing `−∞`).  It is a commutative, idempotent semiring
(`Trop.add_*`, `Trop.mul_*`, `Trop.left_distrib`, `Trop.right_distrib`).

## What holds, precisely

* **Traces.**  `wsum wt : List Λ → Trop`, `w ↦ fin (Σ wt)`, is a monoid
  homomorphism from the free monoid `(List Λ, ++, [])` to `(Trop, ⊗, 1)`
  (`wsum_nil`, `wsum_append`), and the unique one agreeing with `fin ∘ wt` on
  letters (`wsum_unique`).
* **Finite trace sets.**  `sigma wt : List (List Λ) → Trop` (a finite language
  presented as a list) is a semiring homomorphism from finite languages under
  union and concatenation: `sigma_nil` (∅ ↦ −∞), `sigma_unit` ({ε} ↦ 1),
  `sigma_union` (∪ ↦ ⊕), `sigma_cat` (· ↦ ⊗).  It depends only on the *set*
  of words, not the list (`sigma_congr`), so it is a map on finite languages;
  and it agrees with layer 2's relational summary (`sigma_eq_fin_iff`).
* **Arbitrary (possibly infinite) trace sets**, such as the trace set of a
  configuration.  The summary stays relational (`IsTropSup`), and the
  homomorphism laws hold whenever both summaries exist (`IsTropSup.union`,
  `IsTropSup.cat`).  They need not exist: an unbounded trace set (a net with a
  weighted loop) has no max-plus summary in `ℕ` (`no_tropSup_of_unbounded`).
  Completing to `ℕ ∪ {±∞}` would make the summary total; we do not do that
  here.
* **Bundled** (end of file).  `Trop.semiring : SemiringStr Trop` (commutative,
  idempotent), the semiring of finite languages `FinLang.semiring` (lists of
  words up to membership, a quotient), and `sigmaHom wt`, the past summary as a
  bundled `SemiringHom` between them; `sigmaHom_unique`: it is the only
  semiring homomorphism sending each `{a}` to `fin (wt a)`.
-/

namespace Pflow
namespace Tense

/-- The tropical semiring `ℕ ∪ {−∞}`. -/
inductive Trop
  | bot
  | fin (n : Nat)
  deriving DecidableEq, Repr

namespace Trop

/-- Tropical sum: `max`, with `−∞` as unit. -/
def add : Trop → Trop → Trop
  | bot, y => y
  | x, bot => x
  | fin a, fin b => fin (max a b)

/-- Tropical product: `+`, with `−∞` absorbing. -/
def mul : Trop → Trop → Trop
  | bot, _ => bot
  | _, bot => bot
  | fin a, fin b => fin (a + b)

/-- `0` of the semiring (`−∞`). -/
def zero : Trop := bot
/-- `1` of the semiring (`0 ∈ ℕ`). -/
def one : Trop := fin 0

scoped infixl:65 " ⊞ " => Trop.add
scoped infixl:70 " ⊠ " => Trop.mul

@[simp] theorem bot_add (x : Trop) : bot ⊞ x = x := by cases x <;> rfl
@[simp] theorem add_bot (x : Trop) : x ⊞ bot = x := by cases x <;> rfl
@[simp] theorem fin_add_fin (a b : Nat) : fin a ⊞ fin b = fin (max a b) := rfl
@[simp] theorem bot_mul (x : Trop) : bot ⊠ x = bot := by cases x <;> rfl
@[simp] theorem mul_bot (x : Trop) : x ⊠ bot = bot := by cases x <;> rfl
@[simp] theorem fin_mul_fin (a b : Nat) : fin a ⊠ fin b = fin (a + b) := rfl

theorem add_assoc (x y z : Trop) : x ⊞ y ⊞ z = x ⊞ (y ⊞ z) := by
  cases x <;> cases y <;> cases z <;> simp [Nat.max_assoc]

theorem add_comm (x y : Trop) : x ⊞ y = y ⊞ x := by
  cases x <;> cases y <;> simp [Nat.max_comm]

theorem add_idem (x : Trop) : x ⊞ x = x := by
  cases x <;> simp

theorem zero_add (x : Trop) : zero ⊞ x = x := bot_add x
theorem add_zero (x : Trop) : x ⊞ zero = x := add_bot x

theorem mul_assoc (x y z : Trop) : x ⊠ y ⊠ z = x ⊠ (y ⊠ z) := by
  cases x <;> cases y <;> cases z <;> simp [Nat.add_assoc]

theorem mul_comm (x y : Trop) : x ⊠ y = y ⊠ x := by
  cases x <;> cases y <;> simp [Nat.add_comm]

theorem one_mul (x : Trop) : one ⊠ x = x := by cases x <;> simp [one]
theorem mul_one (x : Trop) : x ⊠ one = x := by cases x <;> simp [one]
theorem zero_mul (x : Trop) : zero ⊠ x = zero := bot_mul x
theorem mul_zero (x : Trop) : x ⊠ zero = zero := mul_bot x

theorem left_distrib (x y z : Trop) : x ⊠ (y ⊞ z) = x ⊠ y ⊞ x ⊠ z := by
  cases x <;> cases y <;> cases z <;> simp [Nat.add_max_add_left]

theorem right_distrib (x y z : Trop) : (x ⊞ y) ⊠ z = x ⊠ z ⊞ y ⊠ z := by
  rw [mul_comm, left_distrib, mul_comm z x, mul_comm z y]

end Trop

open Trop

variable {Λ : Type}

/-! ## Traces: the free monoid into `(Trop, ⊗, 1)` -/

theorem tprod_nil (wt : Λ → Nat) : tprod wt [] = 0 := rfl

theorem tprod_cons (wt : Λ → Nat) (a : Λ) (w : List Λ) :
    tprod wt (a :: w) = wt a + tprod wt w := by
  simp [tprod, List.sum_cons]

theorem tprod_append (wt : Λ → Nat) (u v : List Λ) :
    tprod wt (u ++ v) = tprod wt u + tprod wt v := by
  induction u with
  | nil => simp [tprod_nil]
  | cons a u ih => rw [List.cons_append, tprod_cons, tprod_cons, ih]; omega

/-- The weight of a trace, in the tropical semiring. -/
def wsum (wt : Λ → Nat) (w : List Λ) : Trop := fin (tprod wt w)

theorem wsum_nil (wt : Λ → Nat) : wsum wt [] = one := rfl

theorem wsum_append (wt : Λ → Nat) (u v : List Λ) :
    wsum wt (u ++ v) = wsum wt u ⊠ wsum wt v := by
  simp [wsum, tprod_append]

/-- `wsum` is the only monoid homomorphism `(List Λ, ++, []) → (Trop, ⊗, 1)`
sending each letter `a` to `fin (wt a)` (the free-monoid universal property). -/
theorem wsum_unique (wt : Λ → Nat) (φ : List Λ → Trop) (h0 : φ [] = one)
    (happ : ∀ u v, φ (u ++ v) = φ u ⊠ φ v) (h1 : ∀ a, φ [a] = fin (wt a)) :
    ∀ w, φ w = wsum wt w := by
  intro w
  induction w with
  | nil => exact h0
  | cons a w ih =>
    rw [show a :: w = [a] ++ w from rfl, happ, h1, ih, wsum_append]
    simp [wsum, tprod_cons, tprod_nil]

/-! ## Finite trace sets: a semiring homomorphism -/

/-- Tropical sum of the weights of a finite language (given as a list). -/
def sigma (wt : Λ → Nat) : List (List Λ) → Trop
  | [] => bot
  | w :: L => wsum wt w ⊞ sigma wt L

/-- Concatenation of finite languages. -/
def lcat (L₁ L₂ : List (List Λ)) : List (List Λ) :=
  L₁.flatMap fun u => L₂.map fun v => u ++ v

theorem sigma_nil (wt : Λ → Nat) : sigma wt ([] : List (List Λ)) = zero := rfl

theorem sigma_unit (wt : Λ → Nat) : sigma wt [([] : List Λ)] = one := by
  simp [sigma, wsum_nil, one]

theorem sigma_union (wt : Λ → Nat) (L₁ L₂ : List (List Λ)) :
    sigma wt (L₁ ++ L₂) = sigma wt L₁ ⊞ sigma wt L₂ := by
  induction L₁ with
  | nil => simp [sigma]
  | cons w L ih => simp only [List.cons_append, sigma, ih, Trop.add_assoc]

theorem sigma_map_prefix (wt : Λ → Nat) (u : List Λ) (L : List (List Λ)) :
    sigma wt (L.map fun v => u ++ v) = wsum wt u ⊠ sigma wt L := by
  induction L with
  | nil => simp [sigma]
  | cons v L ih => simp only [List.map, sigma, ih, wsum_append, Trop.left_distrib]

theorem sigma_cat (wt : Λ → Nat) (L₁ L₂ : List (List Λ)) :
    sigma wt (lcat L₁ L₂) = sigma wt L₁ ⊠ sigma wt L₂ := by
  induction L₁ with
  | nil => simp [lcat, sigma]
  | cons u L ih =>
    have : lcat (u :: L) L₂ = (L₂.map fun v => u ++ v) ++ lcat L L₂ := by
      simp [lcat, List.flatMap_cons]
    rw [this, sigma_union, sigma_map_prefix, ih, sigma, Trop.right_distrib]

/-- Every member's weight is below the summary. -/
theorem sigma_ub (wt : Λ → Nat) :
    ∀ (L : List (List Λ)) w, w ∈ L → ∃ k, sigma wt L = fin k ∧ tprod wt w ≤ k
  | [], _, h => absurd h List.not_mem_nil
  | v :: L, w, h => by
    rcases List.mem_cons.mp h with rfl | h
    · cases hs : sigma wt L with
      | bot => exact ⟨tprod wt w, by simp [sigma, hs, wsum], Nat.le_refl _⟩
      | fin j =>
        exact ⟨max (tprod wt w) j, by simp [sigma, hs, wsum], by omega⟩
    · obtain ⟨k, hk, hle⟩ := sigma_ub wt L w h
      exact ⟨max (tprod wt v) k, by simp [sigma, hk, wsum], by omega⟩

/-- The summary is `−∞` or attained by a member. -/
theorem sigma_attained (wt : Λ → Nat) :
    ∀ L : List (List Λ), sigma wt L = bot ∨ ∃ w, w ∈ L ∧ sigma wt L = fin (tprod wt w)
  | [] => Or.inl rfl
  | v :: L => by
    right
    rcases sigma_attained wt L with h | ⟨w, hw, h⟩
    · exact ⟨v, List.mem_cons_self, by simp [sigma, h, wsum]⟩
    · by_cases hle : tprod wt w ≤ tprod wt v
      · exact ⟨v, List.mem_cons_self, by simp [sigma, h, wsum]; omega⟩
      · exact ⟨w, List.mem_cons_of_mem _ hw, by simp [sigma, h, wsum]; omega⟩

theorem sigma_eq_bot_iff (wt : Λ → Nat) (L : List (List Λ)) :
    sigma wt L = bot ↔ ∀ w, w ∉ L := by
  constructor
  · intro h w hw
    obtain ⟨k, hk, _⟩ := sigma_ub wt L w hw
    rw [h] at hk; cases hk
  · intro h
    rcases sigma_attained wt L with h' | ⟨w, hw, _⟩
    · exact h'
    · exact absurd hw (h w)

/-- The semiring summary agrees with layer 2's relational summary. -/
theorem sigma_eq_fin_iff (wt : Λ → Nat) (L : List (List Λ)) (k : Nat) :
    sigma wt L = fin k ↔ IsTropSup (· ∈ L) wt k := by
  constructor
  · intro h
    refine ⟨?_, fun w hw => ?_⟩
    · rcases sigma_attained wt L with h' | ⟨w, hw, h'⟩
      · rw [h] at h'; cases h'
      · rw [h] at h'; cases h'; exact ⟨w, hw, rfl⟩
    · obtain ⟨j, hj, hle⟩ := sigma_ub wt L w hw
      rw [h] at hj; cases hj; exact hle
  · rintro ⟨⟨w, hw, e⟩, ub⟩
    obtain ⟨j, hj, hle⟩ := sigma_ub wt L w hw
    rcases sigma_attained wt L with h' | ⟨w', hw', h'⟩
    · rw [h'] at hj; cases hj
    · rw [h'] at hj; cases hj
      have := ub w' hw'
      rw [h']; congr 1; omega

/-- `sigma` depends only on the set of words: it is a map on finite languages. -/
theorem sigma_congr (wt : Λ → Nat) {L₁ L₂ : List (List Λ)}
    (h : ∀ w, w ∈ L₁ ↔ w ∈ L₂) : sigma wt L₁ = sigma wt L₂ := by
  cases h₁ : sigma wt L₁ with
  | bot =>
    have := (sigma_eq_bot_iff wt L₁).mp h₁
    exact ((sigma_eq_bot_iff wt L₂).mpr fun w hw => this w ((h w).mpr hw)).symm
  | fin k =>
    obtain ⟨⟨w, hw, e⟩, ub⟩ := (sigma_eq_fin_iff wt L₁ k).mp h₁
    exact ((sigma_eq_fin_iff wt L₂ k).mpr
      ⟨⟨w, (h w).mp hw, e⟩, fun v hv => ub v ((h v).mpr hv)⟩).symm

/-! ## Arbitrary trace sets: the laws hold where the summaries exist -/

/-- Concatenation of arbitrary languages. -/
def LCat (S T : List Λ → Prop) (w : List Λ) : Prop :=
  ∃ u v, S u ∧ T v ∧ w = u ++ v

theorem IsTropSup.union {S T : List Λ → Prop} {wt : Λ → Nat} {k₁ k₂ : Nat}
    (h₁ : IsTropSup S wt k₁) (h₂ : IsTropSup T wt k₂) :
    IsTropSup (fun w => S w ∨ T w) wt (max k₁ k₂) := by
  obtain ⟨⟨u, hu, eu⟩, ub₁⟩ := h₁
  obtain ⟨⟨v, hv, ev⟩, ub₂⟩ := h₂
  refine ⟨?_, fun w hw => ?_⟩
  · by_cases hle : k₂ ≤ k₁
    · exact ⟨u, Or.inl hu, by omega⟩
    · exact ⟨v, Or.inr hv, by omega⟩
  · rcases hw with hw | hw
    · have := ub₁ w hw; omega
    · have := ub₂ w hw; omega

theorem IsTropSup.cat {S T : List Λ → Prop} {wt : Λ → Nat} {k₁ k₂ : Nat}
    (h₁ : IsTropSup S wt k₁) (h₂ : IsTropSup T wt k₂) :
    IsTropSup (LCat S T) wt (k₁ + k₂) := by
  obtain ⟨⟨u, hu, eu⟩, ub₁⟩ := h₁
  obtain ⟨⟨v, hv, ev⟩, ub₂⟩ := h₂
  refine ⟨⟨u ++ v, ⟨u, v, hu, hv, rfl⟩, by rw [tprod_append, eu, ev]⟩, ?_⟩
  rintro w ⟨u', v', hu', hv', rfl⟩
  have := ub₁ u' hu'
  have := ub₂ v' hv'
  rw [tprod_append]; omega

/-- An unbounded trace set has no max-plus summary in `ℕ`. -/
theorem no_tropSup_of_unbounded {S : List Λ → Prop} {wt : Λ → Nat}
    (h : ∀ k, ∃ w, S w ∧ k < tprod wt w) : ∀ k, ¬ IsTropSup S wt k := by
  intro k ⟨_, ub⟩
  obtain ⟨w, hw, hlt⟩ := h k
  have := ub w hw
  omega

/-! ## Bundled: `Trop` as a semiring, `sigma` as a semiring homomorphism

Core Lean has no `Semiring` class outside the `grind` internals, and mathlib is
off limits, so the semiring structure is bundled by hand (`SemiringStr`), with
its homomorphisms (`SemiringHom`).  The source of `sigma` is the semiring of
**finite languages**: lists of words up to having the same members
(`FinLang`, a quotient), with union (`++`) as `⊕` and concatenation (`lcat`)
as `⊗`.  Lists alone are not a semiring (`++` is not commutative), which is why
the quotient is needed; `sigma_congr` is what lets `sigma` descend to it.

* `Trop.semiring`, with `Trop.semiring_comm` and `Trop.semiring_idem`: the
  laws proved above, bundled.  Nothing new is proved about `Trop` here.
* `FinLang.semiring`: the semiring laws for finite languages, proved here
  (associativity and units of concatenation, distributivity, annihilation).
* `sigmaHom wt`: `sigma wt` as a bundled `SemiringHom`, its four fields being
  `sigma_nil`, `sigma_unit`, `sigma_union`, `sigma_cat`.
* `sigmaHom_unique`: any semiring homomorphism from finite languages to `Trop`
  sending each one-letter language `{a}` to `fin (wt a)` is `sigmaHom wt`
  (finite languages are generated by the letters under `⊕`, `⊗`, `0`, `1`). -/

/-- A semiring, bundled: carriers' operations and their laws.  Not assumed
commutative or idempotent; those are separate predicates. -/
structure SemiringStr (α : Type) where
  zero : α
  one : α
  add : α → α → α
  mul : α → α → α
  add_assoc : ∀ a b c, add (add a b) c = add a (add b c)
  add_comm : ∀ a b, add a b = add b a
  zero_add : ∀ a, add zero a = a
  mul_assoc : ∀ a b c, mul (mul a b) c = mul a (mul b c)
  one_mul : ∀ a, mul one a = a
  mul_one : ∀ a, mul a one = a
  left_distrib : ∀ a b c, mul a (add b c) = add (mul a b) (mul a c)
  right_distrib : ∀ a b c, mul (add a b) c = add (mul a c) (mul b c)
  zero_mul : ∀ a, mul zero a = zero
  mul_zero : ∀ a, mul a zero = zero

/-- Commutative multiplication. -/
def SemiringStr.IsComm {α : Type} (R : SemiringStr α) : Prop := ∀ a b, R.mul a b = R.mul b a
/-- Idempotent addition. -/
def SemiringStr.IsIdem {α : Type} (R : SemiringStr α) : Prop := ∀ a, R.add a a = a

/-- A homomorphism of bundled semirings. -/
structure SemiringHom {α β : Type} (R : SemiringStr α) (S : SemiringStr β) where
  toFun : α → β
  map_zero : toFun R.zero = S.zero
  map_one : toFun R.one = S.one
  map_add : ∀ a b, toFun (R.add a b) = S.add (toFun a) (toFun b)
  map_mul : ∀ a b, toFun (R.mul a b) = S.mul (toFun a) (toFun b)

/-- The tropical semiring, bundled from the laws above. -/
def Trop.semiring : SemiringStr Trop where
  zero := Trop.zero
  one := Trop.one
  add := Trop.add
  mul := Trop.mul
  add_assoc := Trop.add_assoc
  add_comm := Trop.add_comm
  zero_add := Trop.zero_add
  mul_assoc := Trop.mul_assoc
  one_mul := Trop.one_mul
  mul_one := Trop.mul_one
  left_distrib := Trop.left_distrib
  right_distrib := Trop.right_distrib
  zero_mul := Trop.zero_mul
  mul_zero := Trop.mul_zero

theorem Trop.semiring_comm : Trop.semiring.IsComm := Trop.mul_comm
theorem Trop.semiring_idem : Trop.semiring.IsIdem := Trop.add_idem

/-! ### Finite languages -/

/-- Two lists of words present the same finite language. -/
def LangEquiv (L₁ L₂ : List (List Λ)) : Prop := ∀ w, w ∈ L₁ ↔ w ∈ L₂

instance langSetoid (Λ : Type) : Setoid (List (List Λ)) where
  r := LangEquiv
  iseqv := ⟨fun _ _ => Iff.rfl, fun h w => (h w).symm, fun h₁ h₂ w => (h₁ w).trans (h₂ w)⟩

/-- Finite languages over `Λ`: lists of words up to membership. -/
def FinLang (Λ : Type) : Type := Quotient (langSetoid Λ)

theorem mem_lcat {L₁ L₂ : List (List Λ)} {w : List Λ} :
    w ∈ lcat L₁ L₂ ↔ ∃ u v, u ∈ L₁ ∧ v ∈ L₂ ∧ w = u ++ v := by
  simp only [lcat, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨u, hu, v, hv, rfl⟩; exact ⟨u, v, hu, hv, rfl⟩
  · rintro ⟨u, v, hu, hv, rfl⟩; exact ⟨u, hu, v, hv, rfl⟩

theorem lcat_congr {A A' B B' : List (List Λ)} (hA : LangEquiv A A') (hB : LangEquiv B B') :
    LangEquiv (lcat A B) (lcat A' B') := by
  intro w
  simp only [mem_lcat]
  constructor
  · rintro ⟨u, v, hu, hv, rfl⟩; exact ⟨u, v, (hA u).mp hu, (hB v).mp hv, rfl⟩
  · rintro ⟨u, v, hu, hv, rfl⟩; exact ⟨u, v, (hA u).mpr hu, (hB v).mpr hv, rfl⟩

theorem append_congr {A A' B B' : List (List Λ)} (hA : LangEquiv A A') (hB : LangEquiv B B') :
    LangEquiv (A ++ B) (A' ++ B') := by
  intro w; simp only [List.mem_append, hA w, hB w]

namespace FinLang

/-- The class of a list. -/
def mk (L : List (List Λ)) : FinLang Λ := Quotient.mk (langSetoid Λ) L

theorem sound {L₁ L₂ : List (List Λ)} (h : LangEquiv L₁ L₂) : mk L₁ = mk L₂ :=
  Quotient.sound h

theorem ind {P : FinLang Λ → Prop} (h : ∀ L, P (mk L)) : ∀ q, P q :=
  Quotient.ind h

/-- Union. -/
def union : FinLang Λ → FinLang Λ → FinLang Λ :=
  Quotient.lift₂ (fun A B => mk (A ++ B)) fun _ _ _ _ hA hB => sound (append_congr hA hB)

/-- Concatenation. -/
def cat : FinLang Λ → FinLang Λ → FinLang Λ :=
  Quotient.lift₂ (fun A B => mk (lcat A B)) fun _ _ _ _ hA hB => sound (lcat_congr hA hB)

@[simp] theorem union_mk (A B : List (List Λ)) : union (mk A) (mk B) = mk (A ++ B) := rfl
@[simp] theorem cat_mk (A B : List (List Λ)) : cat (mk A) (mk B) = mk (lcat A B) := rfl

/-- The semiring of finite languages: `0 = ∅`, `1 = {ε}`, `⊕ = ∪`, `⊗ = ·`. -/
def semiring (Λ : Type) : SemiringStr (FinLang Λ) where
  zero := mk []
  one := mk [[]]
  add := union
  mul := cat
  add_assoc := ind fun A => ind fun B => ind fun C => by
    simp only [union_mk, List.append_assoc]
  add_comm := ind fun A => ind fun B => sound fun w => by
    simp only [List.mem_append]; exact Or.comm
  zero_add := ind fun A => rfl
  mul_assoc := ind fun A => ind fun B => ind fun C => sound fun w => by
    simp only [mem_lcat]
    constructor
    · rintro ⟨x, z, ⟨u, v, hu, hv, rfl⟩, hz, rfl⟩
      exact ⟨u, v ++ z, hu, ⟨v, z, hv, hz, rfl⟩, by simp⟩
    · rintro ⟨u, y, hu, ⟨v, z, hv, hz, rfl⟩, rfl⟩
      exact ⟨u ++ v, z, ⟨u, v, hu, hv, rfl⟩, hz, by simp⟩
  one_mul := ind fun A => sound fun w => by
    simp only [mem_lcat, List.mem_singleton]
    constructor
    · rintro ⟨u, v, rfl, hv, rfl⟩; simpa using hv
    · intro hw; exact ⟨[], w, rfl, hw, rfl⟩
  mul_one := ind fun A => sound fun w => by
    simp only [mem_lcat, List.mem_singleton]
    constructor
    · rintro ⟨u, v, hu, rfl, rfl⟩; simpa using hu
    · intro hw; exact ⟨w, [], hw, rfl, by simp⟩
  left_distrib := ind fun A => ind fun B => ind fun C => sound fun w => by
    simp only [mem_lcat, List.mem_append]
    constructor
    · rintro ⟨u, v, hu, hv | hv, rfl⟩
      · exact Or.inl ⟨u, v, hu, hv, rfl⟩
      · exact Or.inr ⟨u, v, hu, hv, rfl⟩
    · rintro (⟨u, v, hu, hv, rfl⟩ | ⟨u, v, hu, hv, rfl⟩)
      · exact ⟨u, v, hu, Or.inl hv, rfl⟩
      · exact ⟨u, v, hu, Or.inr hv, rfl⟩
  right_distrib := ind fun A => ind fun B => ind fun C => sound fun w => by
    simp only [mem_lcat, List.mem_append]
    constructor
    · rintro ⟨u, v, hu | hu, hv, rfl⟩
      · exact Or.inl ⟨u, v, hu, hv, rfl⟩
      · exact Or.inr ⟨u, v, hu, hv, rfl⟩
    · rintro (⟨u, v, hu, hv, rfl⟩ | ⟨u, v, hu, hv, rfl⟩)
      · exact ⟨u, v, Or.inl hu, hv, rfl⟩
      · exact ⟨u, v, Or.inr hu, hv, rfl⟩
  zero_mul := ind fun A => rfl
  mul_zero := ind fun A => sound fun w => by
    simp only [mem_lcat]
    constructor
    · rintro ⟨u, v, _, hv, _⟩; exact absurd hv List.not_mem_nil
    · intro hw; exact absurd hw List.not_mem_nil

theorem semiring_idem : (semiring Λ).IsIdem :=
  ind fun A => sound fun w => by
    show w ∈ A ++ A ↔ w ∈ A
    simp only [List.mem_append, or_self]

end FinLang

/-- **The past summary as a bundled semiring homomorphism** from finite
languages to the tropical semiring.  Its four laws are `sigma_nil`,
`sigma_unit`, `sigma_union`, `sigma_cat`; `sigma_congr` makes it well defined
on the quotient. -/
def sigmaHom (wt : Λ → Nat) : SemiringHom (FinLang.semiring Λ) Trop.semiring where
  toFun := Quotient.lift (sigma wt) fun _ _ h => sigma_congr wt h
  map_zero := sigma_nil wt
  map_one := sigma_unit wt
  map_add := FinLang.ind fun A => FinLang.ind fun B => sigma_union wt A B
  map_mul := FinLang.ind fun A => FinLang.ind fun B => sigma_cat wt A B

@[simp] theorem sigmaHom_mk (wt : Λ → Nat) (L : List (List Λ)) :
    (sigmaHom wt).toFun (FinLang.mk L) = sigma wt L := rfl

/-- **Uniqueness.**  A semiring homomorphism from finite languages to `Trop` is
determined by its values on the one-letter languages: if it sends `{a}` to
`fin (wt a)`, it is `sigmaHom wt`. -/
theorem sigmaHom_unique (wt : Λ → Nat)
    (φ : SemiringHom (FinLang.semiring Λ) Trop.semiring)
    (h : ∀ a, φ.toFun (FinLang.mk [[a]]) = fin (wt a)) :
    ∀ L, φ.toFun L = (sigmaHom wt).toFun L := by
  -- singletons: `{a :: v} = {a} · {v}` and `{ε} = 1`
  have word : ∀ w : List Λ, φ.toFun (FinLang.mk [w]) = wsum wt w := by
    intro w
    induction w with
    | nil => exact φ.map_one
    | cons a v ih =>
      have e : FinLang.mk [a :: v] = (FinLang.semiring Λ).mul (FinLang.mk [[a]]) (FinLang.mk [v]) := rfl
      rw [e, φ.map_mul, h, ih]
      show fin (wt a) ⊠ wsum wt v = wsum wt (a :: v)
      simp [wsum, tprod_cons]
  refine FinLang.ind fun L => ?_
  induction L with
  | nil => exact φ.map_zero
  | cons w L ih =>
    have e : FinLang.mk (w :: L) = (FinLang.semiring Λ).add (FinLang.mk [w]) (FinLang.mk L) := rfl
    rw [e, φ.map_add, word, ih]
    rfl

end Tense
end Pflow
