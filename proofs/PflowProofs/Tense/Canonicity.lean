import PflowProofs.Tense.Equalities
import PflowProofs.Tense.Tropical

/-!
# Canonicity: each tense's equality is *the* canonical one (layer 3)

Core Lean 4 only (no mathlib, no Std/Batteries).

| Tense   | Equality      | Canonical as                                                     |
|---------|---------------|------------------------------------------------------------------|
| FUTURE  | `Bisimilar`   | kernel of the unique coalgebra map into the behaviour object `Z` |
| PAST    | `TraceEq`     | kernel of `c ↦ Trace c`, the free-monoid semantics               |
| PRESENT | `Isomorphic`  | orbits of the relabelling groupoid                               |

## FUTURE: coalgebras of the step functor

A labelled transition system on states `S` is a coalgebra `S → 𝒫(Λ × S)`,
written here as a relation `s : S → Λ → S → Prop`.  A net configuration is one
(`Conf.Step`).  For a powerset coalgebra a *morphism* `f : S₁ → S₂` satisfies
`F f ∘ s₁ = s₂ ∘ f`, i.e. `s₂ (f x) a y' ↔ ∃ y, s₁ x a y ∧ f y = y'`
(`IsHom`).  The finite-powerset functor `F X = 𝒫_fin(Λ × X)` is the full
powerset plus a hypothesis: image-finiteness on a step-closed part
(`ImageFinOn`, `StepClosed`), stated as a finite list covering each state's
`a`-successors.  A net with a complete list of transitions (`FinT`) satisfies
it (`finT_imageFin`), because each transition fires deterministically.
The terminal sequence built below (`Beh`) is that of the **full** powerset
functor `𝒫(Λ × -)`.  It coincides level by level with the sequence of
`𝒫_fin(Λ × -)` only when `Λ` is finite; for infinite `Λ` the Worrell remark
below is about a different sequence.  The theorems do not depend on this.

* `IsHom.graph_isBisim`: the graph of a morphism is a bisimulation.
* `IsHom.kernel_isBisim`: so is its kernel; `f x = f y` implies bisimilar.
* `Approx n` is `n`-step bisimilarity `~ₙ`.  `HBisimilar.approx`: bisimilar
  implies `~ₙ` for every `n`.  `hm_bisimilar` (the ω-approximation lemma,
  `~ = ⋂ₙ ~ₙ`, often called Hennessy–Milner): for **image-finite** systems the
  converse holds.  The modal characterisation by Hennessy–Milner logic formulas
  is **not** formalized here.
  `bisimilar_iff_forall_approx` is the statement for net configurations whose
  net has a finite list of transitions (`FinT`).
* Image-finiteness is essential: `InfBranch` is the standard counterexample (one
  state with an `a`-step to a `b`-chain of every finite length, the other with
  those plus an infinite `b`-chain).  They satisfy `~ₙ` for every `n`
  (`InfBranch.approx_all`), hence the same image in `Z` (`InfBranch.unfoldω_eq`),
  and are not bisimilar (`InfBranch.not_bisimilar`).
* The terminal sequence `1 ← F1 ← F²1 ← …`: `Beh n` (depth-`n` behaviours),
  `restrict n : Beh (n+1) → Beh n`, and `unfold n : S → Beh n`.
  `approx_iff_unfold_eq`: `~ₙ` is exactly the kernel of `unfold n`.
  `unfold_unique`: `unfold` is the only cone satisfying the coalgebra recursion.
* Its limit `Z` (`Final`: compatible families) with the map
  `unfoldω : S → Z`.  `Final.lift_unique` is the limit's universal property.
  `Z` carries the coalgebra structure `stepZ`.
  - `unfoldω_isHom` (existence): on an image-finite system, `unfoldω` is a
    coalgebra morphism into `(Z, stepZ)`.
  - `final_unique` (uniqueness): every coalgebra morphism into `(Z, stepZ)`,
    from any coalgebra at all, equals `unfoldω`.  The proof builds a thread
    through `Z` by dependent choice (`Final.thread`).
  - `bisimilar_iff_unfoldω_eq`: on image-finite systems, bisimilarity is the
    kernel of the unique morphism into `Z`.  For net configurations:
    `Conf.bisimilar_iff_unfoldω_eq`.

  What this does **not** claim.  `Z` is not shown to be image-finite (it is
  not expected to be, but nothing here proves it either way), so the result
  is "every image-finite coalgebra has exactly one morphism into `Z`", not
  "`Z` is a final object of the category of image-finite coalgebras".  The
  latter (the final `𝒫_fin`-coalgebra) is not formalized; reaching it through
  the terminal sequence of `𝒫_fin` takes ω+ω steps, not ω (Worrell 2005, cited,
  not reproved).  `Z` is not final for arbitrary powerset coalgebras either:
  there is no final `𝒫`-coalgebra (Lambek plus Cantor), and `InfBranch` shows
  `unfoldω` merging two non-bisimilar states once image-finiteness is dropped.
  Existence is what image-finiteness buys; uniqueness needs nothing.

## PAST: the free monoid

* `Path c w e` is the multi-step relation.  `path_append`: it sends `++` to
  relational composition and `[]` to equality, so `Path` is a monoid
  homomorphism from `(List Λ, ++, [])` to relations under composition, and the
  unique one extending single steps (`path_unique`).
* `trace_iff_path`, `trace_append`: `Trace c (u ++ v) ↔ ∃ d, Path c u d ∧ Trace d v`.
* `traceEq_iff_trace_eq`: `TraceEq` is the kernel of `c ↦ Trace c`.  This is
  near-definitional (function extensionality on the definition of `TraceEq`).
  The monoid homomorphism is `Path`, not `Trace`; `TraceEq` is, by definition,
  equality of the languages `w ↦ ∃ e, Path c w e` (`trace_iff_path`).  This is
  the free-monoid half of the Kleisli trace semantics (Hasuo–Jacobs–Sokolova);
  nothing Kleisli is formalized.
* `summary_factors_through_traces`: the tropical past summary is a function
  of the trace set (by the definition of `PastSummary`); see
  `Tense/Tropical.lean` for the semiring homomorphism and exactly where it
  holds.

## PRESENT: the relabelling groupoid

* `Conf.relabel` transports a configuration along bijections of places and
  transitions; `relabel_refl` and `relabel_trans` make it an action of the
  groupoid of relabellings.
* `isomorphic_iff_relabel`: `Isomorphic c d` iff `d` *is* (propositionally
  equal to) a relabelling of `c`.  Isomorphism is equality up to the groupoid.
* `Isomorphic.beh_eq`: isomorphic configurations have the same behaviour.

No `sorry` in this file.
-/

namespace Pflow
namespace Tense

universe u v

variable {Λ : Type}

/-! ## FUTURE, part 1: coalgebra morphisms and bisimulations -/

section Coalg

variable {S₁ : Type u} {S₂ : Type v}

/-- A (heterogeneous) bisimulation between two transition systems. -/
def HBisim (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop)
    (R : S₁ → S₂ → Prop) : Prop :=
  ∀ x y, R x y →
    (∀ a x', s₁ x a x' → ∃ y', s₂ y a y' ∧ R x' y') ∧
    (∀ a y', s₂ y a y' → ∃ x', s₁ x a x' ∧ R x' y')

/-- Bisimilarity between two transition systems. -/
def HBisimilar (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop)
    (x : S₁) (y : S₂) : Prop :=
  ∃ R, HBisim s₁ s₂ R ∧ R x y

/-- On net configurations the generic notion is layer 2's `IsBisim`. -/
theorem isBisim_iff_hBisim (R : Conf Λ → Conf Λ → Prop) :
    IsBisim R ↔ HBisim Conf.Step Conf.Step R := Iff.rfl

theorem bisimilar_iff_hBisimilar (c d : Conf Λ) :
    Bisimilar c d ↔ HBisimilar Conf.Step Conf.Step c d := Iff.rfl

/-- A morphism of coalgebras for the powerset step functor
`F X = 𝒫(Λ × X)`: `F f ∘ s₁ = s₂ ∘ f`. -/
def IsHom (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop) (f : S₁ → S₂) :
    Prop :=
  ∀ x a y', s₂ (f x) a y' ↔ ∃ y, s₁ x a y ∧ f y = y'

/-- The graph of a coalgebra morphism is a bisimulation. -/
theorem IsHom.graph_isBisim {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}
    {f : S₁ → S₂} (hf : IsHom s₁ s₂ f) : HBisim s₁ s₂ (fun x y => f x = y) := by
  intro x y hxy
  subst hxy
  exact ⟨fun a x' hs => ⟨f x', (hf x a (f x')).mpr ⟨x', hs, rfl⟩, rfl⟩,
         fun a y' hs => (hf x a y').mp hs⟩

theorem IsHom.hBisimilar {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}
    {f : S₁ → S₂} (hf : IsHom s₁ s₂ f) (x : S₁) : HBisimilar s₁ s₂ x (f x) :=
  ⟨_, hf.graph_isBisim, rfl⟩

/-- The kernel of a coalgebra morphism is a bisimulation. -/
theorem IsHom.kernel_isBisim {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}
    {f : S₁ → S₂} (hf : IsHom s₁ s₂ f) : HBisim s₁ s₁ (fun x y => f x = f y) := by
  intro x y hxy
  refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
  · have : s₂ (f y) a (f x') := hxy ▸ (hf x a (f x')).mpr ⟨x', hs, rfl⟩
    obtain ⟨y', hy, e⟩ := (hf y a (f x')).mp this
    exact ⟨y', hy, e.symm⟩
  · have : s₂ (f x) a (f y') := hxy.symm ▸ (hf y a (f y')).mpr ⟨y', hs, rfl⟩
    obtain ⟨x', hx, e⟩ := (hf x a (f y')).mp this
    exact ⟨x', hx, e⟩

theorem IsHom.kernel_bisimilar {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}
    {f : S₁ → S₂} (hf : IsHom s₁ s₂ f) {x y : S₁} (h : f x = f y) :
    HBisimilar s₁ s₁ x y :=
  ⟨_, hf.kernel_isBisim, h⟩

/-! ## FUTURE, part 2: n-step bisimilarity and the ω-approximation lemma -/

/-- `n`-step bisimilarity `~ₙ`. -/
def Approx (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop) :
    Nat → S₁ → S₂ → Prop
  | 0, _, _ => True
  | n+1, x, y =>
    (∀ a x', s₁ x a x' → ∃ y', s₂ y a y' ∧ Approx s₁ s₂ n x' y') ∧
    (∀ a y', s₂ y a y' → ∃ x', s₁ x a x' ∧ Approx s₁ s₂ n x' y')

variable {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}

theorem Approx.succ_le : ∀ {n x y}, Approx s₁ s₂ (n+1) x y → Approx s₁ s₂ n x y
  | 0, _, _, _ => trivial
  | _+1, _, _, ⟨f, b⟩ =>
    ⟨fun a x' hs => let ⟨y', hy, r⟩ := f a x' hs; ⟨y', hy, Approx.succ_le r⟩,
     fun a y' hs => let ⟨x', hx, r⟩ := b a y' hs; ⟨x', hx, Approx.succ_le r⟩⟩

theorem Approx.mono {m n : Nat} {x : S₁} {y : S₂} (h : Approx s₁ s₂ m x y)
    (hle : n ≤ m) : Approx s₁ s₂ n x y := by
  induction hle with
  | refl => exact h
  | step _ ih => exact ih h.succ_le

/-- Bisimilar states are `n`-step bisimilar for every `n`. -/
theorem HBisimilar.approx {x : S₁} {y : S₂} (h : HBisimilar s₁ s₂ x y) :
    ∀ n, Approx s₁ s₂ n x y := by
  intro n
  induction n generalizing x y with
  | zero => trivial
  | succ n ih =>
    obtain ⟨R, hR, r⟩ := h
    obtain ⟨f, b⟩ := hR x y r
    exact ⟨fun a x' hs => let ⟨y', hy, r'⟩ := f a x' hs; ⟨y', hy, ih ⟨R, hR, r'⟩⟩,
           fun a y' hs => let ⟨x', hx, r'⟩ := b a y' hs; ⟨x', hx, ih ⟨R, hR, r'⟩⟩⟩

/-- A predicate on states closed under steps (a subcoalgebra). -/
def StepClosed (s : S₁ → Λ → S₁ → Prop) (Q : S₁ → Prop) : Prop :=
  ∀ x a y, Q x → s x a y → Q y

/-- Image-finiteness on `Q`: from a `Q`-state, the `a`-successors are covered
by a finite list. -/
def ImageFinOn (s : S₁ → Λ → S₁ → Prop) (Q : S₁ → Prop) : Prop :=
  ∀ x, Q x → ∀ a, ∃ l : List S₁, ∀ y, s x a y → y ∈ l

/-- Pigeonhole over a finite list for an antitone family: if every level `n` is
witnessed in `l`, one element of `l` witnesses every level. -/
theorem List.exists_forall_of_antitone {α : Type u} (P : Nat → α → Prop)
    (anti : ∀ n x, P (n+1) x → P n x) :
    ∀ (l : List α), (∀ n, ∃ x, x ∈ l ∧ P n x) → ∃ x, x ∈ l ∧ ∀ n, P n x
  | [], h => by
    obtain ⟨x, hx, _⟩ := h 0
    exact absurd hx List.not_mem_nil
  | y :: l, h => by
    have mono : ∀ x m n, P m x → n ≤ m → P n x := by
      intro x m n hm hle
      induction m with
      | zero => cases Nat.le_zero.mp hle; exact hm
      | succ m ih =>
        rcases Nat.lt_or_eq_of_le hle with hlt | heq
        · exact ih (anti m x hm) (Nat.le_of_lt_succ hlt)
        · exact heq ▸ hm
    by_cases hy : ∀ n, P n y
    · exact ⟨y, List.mem_cons_self, hy⟩
    · obtain ⟨n₀, hn₀⟩ := Classical.not_forall.mp hy
      have : ∀ n, ∃ x, x ∈ l ∧ P n x := by
        intro n
        obtain ⟨x, hx, hp⟩ := h (n + n₀)
        rcases List.mem_cons.mp hx with rfl | hx
        · exact absurd (mono _ _ _ hp (Nat.le_add_left n₀ n)) hn₀
        · exact ⟨x, hx, mono _ _ _ hp (Nat.le_add_right n n₀)⟩
      obtain ⟨x, hx, hp⟩ := List.exists_forall_of_antitone P anti l this
      exact ⟨x, List.mem_cons_of_mem _ hx, hp⟩

/-- **The ω-approximation lemma** (Hennessy–Milner style).  On image-finite,
step-closed parts of two transition systems, `n`-step bisimilarity for every `n`
is bisimilarity.  The modal logic (HML) is not formalized. -/
theorem hm_bisimilar {Q₁ : S₁ → Prop} {Q₂ : S₂ → Prop}
    (c₁ : StepClosed s₁ Q₁) (c₂ : StepClosed s₂ Q₂)
    (f₁ : ImageFinOn s₁ Q₁) (f₂ : ImageFinOn s₂ Q₂)
    {x : S₁} {y : S₂} (hx : Q₁ x) (hy : Q₂ y) (h : ∀ n, Approx s₁ s₂ n x y) :
    HBisimilar s₁ s₂ x y := by
  refine ⟨fun x y => Q₁ x ∧ Q₂ y ∧ ∀ n, Approx s₁ s₂ n x y, ?_, hx, hy, h⟩
  rintro x y ⟨hx, hy, h⟩
  refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
  · obtain ⟨l, hl⟩ := f₂ y hy a
    obtain ⟨y', _, hp⟩ := List.exists_forall_of_antitone
      (fun n y' => s₂ y a y' ∧ Approx s₁ s₂ n x' y')
      (fun n y' ⟨h1, h2⟩ => ⟨h1, h2.succ_le⟩) l
      (fun n => by
        obtain ⟨y', hy', r⟩ := (h (n+1)).1 a x' hs
        exact ⟨y', hl y' hy', hy', r⟩)
    exact ⟨y', (hp 0).1, c₁ x a x' hx hs, c₂ y a y' hy (hp 0).1, fun n => (hp n).2⟩
  · obtain ⟨l, hl⟩ := f₁ x hx a
    obtain ⟨x', _, hp⟩ := List.exists_forall_of_antitone
      (fun n x' => s₁ x a x' ∧ Approx s₁ s₂ n x' y')
      (fun n x' ⟨h1, h2⟩ => ⟨h1, h2.succ_le⟩) l
      (fun n => by
        obtain ⟨x', hx', r⟩ := (h (n+1)).2 a y' hs
        exact ⟨x', hl x' hx', hx', r⟩)
    exact ⟨x', (hp 0).1, c₁ x a x' hx (hp 0).1, c₂ y a y' hy hs, fun n => (hp n).2⟩

theorem hbisimilar_iff_forall_approx {Q₁ : S₁ → Prop} {Q₂ : S₂ → Prop}
    (c₁ : StepClosed s₁ Q₁) (c₂ : StepClosed s₂ Q₂)
    (f₁ : ImageFinOn s₁ Q₁) (f₂ : ImageFinOn s₂ Q₂)
    {x : S₁} {y : S₂} (hx : Q₁ x) (hy : Q₂ y) :
    HBisimilar s₁ s₂ x y ↔ ∀ n, Approx s₁ s₂ n x y :=
  ⟨HBisimilar.approx, hm_bisimilar c₁ c₂ f₁ f₂ hx hy⟩

end Coalg

/-! ### Why image-finiteness is needed

`x` has an `a`-step to `n k` for every `k`, where `n k` does exactly `k`
`b`-steps; `y` has the same plus an `a`-step to `inf`, which does `b` forever.
For each depth `m`, `x` answers `y →a inf` with `n m`, which looks like `inf`
for `m` steps; but no single successor of `x` matches `inf` forever. -/

namespace InfBranch

inductive Lab | a | b

inductive St | x | y | n (k : Nat) | inf

inductive Step : St → Lab → St → Prop
  | xa (k : Nat) : Step .x .a (.n k)
  | ya (k : Nat) : Step .y .a (.n k)
  | yinf : Step .y .a .inf
  | nb (k : Nat) : Step (.n (k+1)) .b (.n k)
  | infb : Step .inf .b .inf

theorem approx_refl : ∀ m (s : St), Approx Step Step m s s
  | 0, _ => trivial
  | m+1, _ => ⟨fun _ s' hs => ⟨s', hs, approx_refl m s'⟩,
               fun _ s' hs => ⟨s', hs, approx_refl m s'⟩⟩

theorem approx_n_inf : ∀ j k, j ≤ k → Approx Step Step j (.n k) .inf
  | 0, _, _ => trivial
  | j+1, k, hle => by
    obtain ⟨k, rfl⟩ : ∃ k', k = k' + 1 := ⟨k - 1, by omega⟩
    refine ⟨fun _ s hs => ?_, fun _ s hs => ?_⟩
    · cases hs
      exact ⟨.inf, .infb, approx_n_inf j k (by omega)⟩
    · cases hs
      exact ⟨.n k, .nb k, approx_n_inf j k (by omega)⟩

theorem approx_all : ∀ m, Approx Step Step m .x .y
  | 0 => trivial
  | m+1 => by
    refine ⟨fun _ s hs => ?_, fun _ s hs => ?_⟩
    · cases hs with
      | xa k => exact ⟨.n k, .ya k, approx_refl m _⟩
    · cases hs with
      | ya k => exact ⟨.n k, .xa k, approx_refl m _⟩
      | yinf => exact ⟨.n m, .xa m, approx_n_inf m m (Nat.le_refl m)⟩

theorem not_bisimilar : ¬ HBisimilar Step Step St.x St.y := by
  rintro ⟨R, hR, r⟩
  have key : ∀ k, ¬ R (.n k) .inf := by
    intro k
    induction k with
    | zero =>
      intro h
      obtain ⟨s, hs, _⟩ := (hR _ _ h).2 .b .inf .infb
      cases hs
    | succ k ih =>
      intro h
      obtain ⟨s, hs, r'⟩ := (hR _ _ h).2 .b .inf .infb
      cases hs
      exact ih r'
  obtain ⟨s, hs, r'⟩ := (hR _ _ r).2 .a .inf .yinf
  cases hs with
  | xa k => exact key k r'

end InfBranch

/-! ## FUTURE, part 3: the terminal sequence and its limit -/

/-- Depth-`n` behaviours: `Beh 0 = 1`, `Beh (n+1) = 𝒫(Λ × Beh n)`, the terminal
sequence of the full powerset functor (the same as `𝒫_fin`'s when `Λ` is
finite). -/
def Beh (Λ : Type) : Nat → Type
  | 0 => Unit
  | n+1 => Λ → Beh Λ n → Prop

/-- The connecting maps `F^{n+1} 1 → F^n 1` of the terminal sequence. -/
def restrict : (n : Nat) → Beh Λ (n+1) → Beh Λ n
  | 0, _ => ()
  | n+1, B => fun a b => ∃ b', B a b' ∧ restrict n b' = b

section Unfold

variable {S : Type u} {S₁ : Type u} {S₂ : Type v}

/-- The depth-`n` behaviour of a state: the cone from a coalgebra into the
terminal sequence, `unfold (n+1) = F (unfold n) ∘ s`. -/
def unfold (s : S → Λ → S → Prop) : (n : Nat) → S → Beh Λ n
  | 0, _ => ()
  | n+1, x => fun a b => ∃ y, s x a y ∧ unfold s n y = b

theorem restrict_unfold (s : S → Λ → S → Prop) :
    ∀ n x, restrict n (unfold s (n+1) x) = unfold s n x
  | 0, _ => rfl
  | n+1, x => by
    funext a b
    apply propext
    show (∃ b', (∃ y, s x a y ∧ unfold s (n+1) y = b') ∧ restrict n b' = b) ↔
      ∃ y, s x a y ∧ unfold s n y = b
    constructor
    · rintro ⟨_, ⟨y, hs, rfl⟩, e⟩
      exact ⟨y, hs, (restrict_unfold s n y).symm.trans e⟩
    · rintro ⟨y, hs, e⟩
      exact ⟨_, ⟨y, hs, rfl⟩, (restrict_unfold s n y).trans e⟩

/-- `~ₙ` is exactly the kernel of `unfold n`. -/
theorem approx_iff_unfold_eq (s₁ : S₁ → Λ → S₁ → Prop) (s₂ : S₂ → Λ → S₂ → Prop) :
    ∀ n x y, Approx s₁ s₂ n x y ↔ unfold s₁ n x = unfold s₂ n y
  | 0, _, _ => ⟨fun _ => rfl, fun _ => trivial⟩
  | n+1, x, y => by
    constructor
    · rintro ⟨f, b⟩
      funext a q
      apply propext
      show (∃ x', s₁ x a x' ∧ unfold s₁ n x' = q) ↔ (∃ y', s₂ y a y' ∧ unfold s₂ n y' = q)
      constructor
      · rintro ⟨x', hx, rfl⟩
        obtain ⟨y', hy, r⟩ := f a x' hx
        exact ⟨y', hy, ((approx_iff_unfold_eq s₁ s₂ n x' y').mp r).symm⟩
      · rintro ⟨y', hy, rfl⟩
        obtain ⟨x', hx, r⟩ := b a y' hy
        exact ⟨x', hx, (approx_iff_unfold_eq s₁ s₂ n x' y').mp r⟩
    · intro e
      have e' : ∀ a q, (∃ x', s₁ x a x' ∧ unfold s₁ n x' = q) ↔
          (∃ y', s₂ y a y' ∧ unfold s₂ n y' = q) := fun a q =>
        Eq.to_iff (congrFun (congrFun e a) q)
      refine ⟨fun a x' hx => ?_, fun a y' hy => ?_⟩
      · obtain ⟨y', hy, h⟩ := (e' a _).mp ⟨x', hx, rfl⟩
        exact ⟨y', hy, (approx_iff_unfold_eq s₁ s₂ n x' y').mpr h.symm⟩
      · obtain ⟨x', hx, h⟩ := (e' a _).mpr ⟨y', hy, rfl⟩
        exact ⟨x', hx, (approx_iff_unfold_eq s₁ s₂ n x' y').mpr h⟩

/-- `unfold` is the only family of maps `g n : S → Beh n` satisfying the
coalgebra recursion `g (n+1) = F (g n) ∘ s`. -/
theorem unfold_unique (s : S → Λ → S → Prop) (g : (n : Nat) → S → Beh Λ n)
    (hg : ∀ n x a b, g (n+1) x a b ↔ ∃ y, s x a y ∧ g n y = b) :
    ∀ n x, g n x = unfold s n x
  | 0, _ => rfl
  | n+1, x => by
    funext a b
    apply propext
    refine (hg n x a b).trans ?_
    show _ ↔ ∃ y, s x a y ∧ unfold s n y = b
    constructor
    · rintro ⟨y, hs, e⟩; exact ⟨y, hs, (unfold_unique s g hg n y).symm.trans e⟩
    · rintro ⟨y, hs, e⟩; exact ⟨y, hs, (unfold_unique s g hg n y).trans e⟩

end Unfold

/-- The limit `Z` of the terminal sequence: compatible families of
depth-`n` behaviours. -/
def Final (Λ : Type) : Type :=
  { f : (n : Nat) → Beh Λ n // ∀ n, restrict n (f (n+1)) = f n }

theorem Final.ext {F G : Final Λ} (h : ∀ n, F.1 n = G.1 n) : F = G := by
  obtain ⟨f, hf⟩ := F
  obtain ⟨g, hg⟩ := G
  have : f = g := funext h
  subst this
  rfl

/-- The limit's universal property: a cone `g` factors through `Z` by exactly one
map. -/
def Final.lift {S : Type u} (g : (n : Nat) → S → Beh Λ n)
    (hg : ∀ n x, restrict n (g (n+1) x) = g n x) (x : S) : Final Λ :=
  ⟨fun n => g n x, fun n => hg n x⟩

theorem Final.lift_unique {S : Type u} (g : (n : Nat) → S → Beh Λ n)
    (hg : ∀ n x, restrict n (g (n+1) x) = g n x) (u : S → Final Λ)
    (hu : ∀ n x, (u x).1 n = g n x) : u = Final.lift g hg :=
  funext fun x => Final.ext fun n => hu n x

/-- The behaviour of a state: its image in `Z`. -/
def unfoldω {S : Type u} (s : S → Λ → S → Prop) (x : S) : Final Λ :=
  Final.lift (unfold s) (restrict_unfold s) x

/-- The coalgebra structure on `Z`: `F →a G` when `G`'s depth-`n` part is an
`a`-branch of `F`'s depth-`(n+1)` part, at every depth. -/
def stepZ (F : Final Λ) (a : Λ) (G : Final Λ) : Prop :=
  ∀ n, F.1 (n+1) a (G.1 n)

/-! ### Uniqueness: threads through `Z` by dependent choice -/

namespace Final

variable (F : Final Λ) (a : Λ)

/-- The `a`-branches of `F` at depth `n`. -/
def ASet (n : Nat) (p : Beh Λ n) : Prop := F.1 (n+1) a p

/-- Every `a`-branch at depth `n` is the restriction of one at depth `n+1`. -/
theorem aset_lift {n : Nat} {p : Beh Λ n} (h : F.ASet a n p) :
    ∃ p', F.ASet a (n+1) p' ∧ restrict n p' = p := by
  have e := F.2 (n+1)
  have : restrict (n+1) (F.1 (n+2)) a p := by rw [e]; exact h
  exact this

/-- Restricting an `a`-branch gives an `a`-branch. -/
theorem aset_down {n : Nat} {p : Beh Λ (n+1)} (h : F.ASet a (n+1) p) :
    F.ASet a n (restrict n p) := by
  have e := F.2 (n+1)
  show F.1 (n+1) a (restrict n p)
  rw [← e]
  exact ⟨p, h, rfl⟩

/-- Projection of a depth-`m` behaviour to depth `k` (meaningful for `k ≤ m`). -/
def pj : (k m : Nat) → Beh Λ m → Beh Λ k
  | 0, _, _ => ()
  | _+1, 0, _ => fun _ _ => False
  | k+1, m+1, b => fun a q => ∃ b', b a b' ∧ pj k m b' = q

theorem pj_self : ∀ (n : Nat) (b : Beh Λ n), pj n n b = b
  | 0, _ => rfl
  | n+1, b => by
    funext a q
    apply propext
    show (∃ b', b a b' ∧ pj n n b' = q) ↔ b a q
    constructor
    · rintro ⟨b', h, e⟩; rw [pj_self n b'] at e; exact e ▸ h
    · intro h; exact ⟨q, h, pj_self n q⟩

theorem restrict_pj : ∀ (k m : Nat) (b : Beh Λ m), k + 1 ≤ m →
    restrict k (pj (k+1) m b) = pj k m b
  | 0, _, _, _ => rfl
  | k+1, 0, _, h => absurd h (by omega)
  | k+1, m+1, b, h => by
    funext a q
    apply propext
    show (∃ q', (∃ b', b a b' ∧ pj (k+1) m b' = q') ∧ restrict k q' = q) ↔
      ∃ b', b a b' ∧ pj k m b' = q
    constructor
    · rintro ⟨_, ⟨b', hb, rfl⟩, e⟩
      exact ⟨b', hb, (restrict_pj k m b' (by omega)).symm.trans e⟩
    · rintro ⟨b', hb, e⟩
      exact ⟨_, ⟨b', hb, rfl⟩, (restrict_pj k m b' (by omega)).trans e⟩

theorem aset_pj {n : Nat} {b : Beh Λ n} (hb : F.ASet a n b) :
    ∀ d k, k + d = n → F.ASet a k (pj k n b)
  | 0, k, h => by
    subst h
    show F.ASet a k (pj k k b)
    rw [pj_self]
    exact hb
  | d+1, k, h => by
    have ih := aset_pj hb d (k+1) (by omega)
    have := F.aset_down a ih
    rwa [restrict_pj k n b (by omega)] at this

theorem up_exists (n : Nat) (p : Beh Λ n) :
    ∃ p' : Beh Λ (n+1), F.ASet a n p → F.ASet a (n+1) p' ∧ restrict n p' = p := by
  by_cases h : F.ASet a n p
  · obtain ⟨p', h₁, h₂⟩ := F.aset_lift a h
    exact ⟨p', fun _ => ⟨h₁, h₂⟩⟩
  · exact ⟨fun _ _ => False, fun h' => absurd h' h⟩

/-- One step of dependent choice: lift an `a`-branch one level up. -/
noncomputable def up (n : Nat) (p : Beh Λ n) : Beh Λ (n+1) :=
  Classical.choose (F.up_exists a n p)

theorem up_spec {n : Nat} {p : Beh Λ n} (h : F.ASet a n p) :
    F.ASet a (n+1) (F.up a n p) ∧ restrict n (F.up a n p) = p :=
  Classical.choose_spec (F.up_exists a n p) h

variable {n : Nat} (b : Beh Λ n)

/-- The thread through `b`: projections of `b` below depth `n`, chosen lifts
above. -/
noncomputable def thr : (k : Nat) → Beh Λ k
  | 0 => ()
  | k+1 => if k + 1 ≤ n then pj (k+1) n b else F.up a k (thr k)

theorem thr_low : ∀ k, k ≤ n → F.thr a b k = pj k n b
  | 0, _ => rfl
  | k+1, h => by simp only [thr, if_pos h]

variable {F a b}

theorem thr_aset (hb : F.ASet a n b) : ∀ k, F.ASet a k (F.thr a b k)
  | 0 => by
    have := F.aset_pj a hb n 0 (by omega)
    exact this
  | k+1 => by
    by_cases h : k + 1 ≤ n
    · rw [thr_low F a b (k+1) h]
      exact F.aset_pj a hb (n - (k+1)) (k+1) (by omega)
    · simp only [thr, if_neg h]
      exact (F.up_spec a (thr_aset hb k)).1

theorem thr_compat (hb : F.ASet a n b) :
    ∀ k, restrict k (F.thr a b (k+1)) = F.thr a b k := by
  intro k
  by_cases h : k + 1 ≤ n
  · rw [thr_low F a b (k+1) h, thr_low F a b k (by omega)]
    exact restrict_pj k n b h
  · simp only [thr, if_neg h]
    exact (F.up_spec a (thr_aset hb k)).2

/-- **Dependent choice in `Z`.**  Every `a`-branch `b` of `F` at depth `n` lies
on a full thread: some `G` with `F →a G` in `Z` and `G`'s depth-`n` part `b`. -/
theorem thread (hb : F.ASet a n b) :
    ∃ G : Final Λ, stepZ F a G ∧ G.1 n = b :=
  ⟨⟨F.thr a b, thr_compat hb⟩, fun k => thr_aset hb k, by
    show F.thr a b n = b
    rw [thr_low F a b n (Nat.le_refl n), pj_self]⟩

end Final

section FinalCoalg

variable {S : Type u} {s : S → Λ → S → Prop}

/-- **Existence.**  On an image-finite, step-closed part of a coalgebra,
`unfoldω` is a coalgebra morphism into `(Z, stepZ)`. -/
theorem unfoldω_isHom {Q : S → Prop} (fin : ImageFinOn s Q) {x : S} (hx : Q x)
    (a : Λ) (G : Final Λ) :
    stepZ (unfoldω s x) a G ↔ ∃ y, s x a y ∧ unfoldω s y = G := by
  constructor
  · intro h
    obtain ⟨l, hl⟩ := fin x hx a
    obtain ⟨y, _, hp⟩ := List.exists_forall_of_antitone
      (fun n y => s x a y ∧ unfold s n y = G.1 n)
      (fun n y ⟨h1, h2⟩ => ⟨h1, by
        rw [← restrict_unfold s n y, h2]; exact G.2 n⟩) l
      (fun n => by
        obtain ⟨y, hs, e⟩ := h n
        exact ⟨y, hl y hs, hs, e⟩)
    exact ⟨y, (hp 0).1, Final.ext fun n => (hp n).2⟩
  · rintro ⟨y, hs, rfl⟩ n
    exact ⟨y, hs, rfl⟩

/-- The same, as `IsHom`, for a coalgebra that is image-finite everywhere. -/
theorem unfoldω_isHom' (fin : ImageFinOn s fun _ => True) :
    IsHom s stepZ (unfoldω s) :=
  fun _ a G => unfoldω_isHom fin trivial a G

/-- **Uniqueness.**  Any coalgebra morphism into `(Z, stepZ)` (on a step-closed
part of any coalgebra, image-finite or not) is `unfoldω`. -/
theorem final_unique {Q : S → Prop} (cl : StepClosed s Q) (h : S → Final Λ)
    (hh : ∀ x, Q x → ∀ a G, stepZ (h x) a G ↔ ∃ y, s x a y ∧ h y = G) :
    ∀ x, Q x → h x = unfoldω s x := by
  have lvl : ∀ n x, Q x → (h x).1 n = unfold s n x := by
    intro n
    induction n with
    | zero => intro _ _; rfl
    | succ n ih =>
      intro x hx
      funext a b
      apply propext
      show (h x).1 (n+1) a b ↔ ∃ y, s x a y ∧ unfold s n y = b
      constructor
      · intro hb
        obtain ⟨G, hG, e⟩ := Final.thread (F := h x) (a := a) hb
        obtain ⟨y, hs, rfl⟩ := (hh x hx a G).mp hG
        exact ⟨y, hs, (ih y (cl x a y hx hs)).symm.trans e⟩
      · rintro ⟨y, hs, rfl⟩
        have := (hh x hx a (h y)).mpr ⟨y, hs, rfl⟩ n
        rwa [ih y (cl x a y hx hs)] at this
  intro x hx
  exact Final.ext fun n => lvl n x hx

theorem final_unique' (h : S → Final Λ) (hh : IsHom s stepZ h) : h = unfoldω s :=
  funext fun x => final_unique (Q := fun _ => True) (fun _ _ _ _ _ => trivial) h
    (fun x _ a G => hh x a G) x trivial

end FinalCoalg

section Kernel

variable {S₁ : Type u} {S₂ : Type v} {s₁ : S₁ → Λ → S₁ → Prop} {s₂ : S₂ → Λ → S₂ → Prop}

/-- Bisimilar states have the same behaviour in `Z` (no finiteness needed). -/
theorem HBisimilar.unfoldω_eq {x : S₁} {y : S₂} (h : HBisimilar s₁ s₂ x y) :
    unfoldω s₁ x = unfoldω s₂ y :=
  Final.ext fun n => (approx_iff_unfold_eq s₁ s₂ n x y).mp (h.approx n)

/-- **Bisimilarity is the kernel of the unique morphism into `Z`** (image-finite
systems). -/
theorem bisimilar_iff_unfoldω_eq {Q₁ : S₁ → Prop} {Q₂ : S₂ → Prop}
    (c₁ : StepClosed s₁ Q₁) (c₂ : StepClosed s₂ Q₂)
    (f₁ : ImageFinOn s₁ Q₁) (f₂ : ImageFinOn s₂ Q₂)
    {x : S₁} {y : S₂} (hx : Q₁ x) (hy : Q₂ y) :
    HBisimilar s₁ s₂ x y ↔ unfoldω s₁ x = unfoldω s₂ y := by
  refine ⟨HBisimilar.unfoldω_eq, fun e => hm_bisimilar c₁ c₂ f₁ f₂ hx hy fun n => ?_⟩
  exact (approx_iff_unfold_eq s₁ s₂ n x y).mpr (congrArg (fun F => F.1 n) e)

end Kernel

/-- Without image-finiteness the kernel of `unfoldω` is coarser than
bisimilarity: `InfBranch.x` and `InfBranch.y` have the same behaviour in `Z`
but are not bisimilar (`InfBranch.not_bisimilar`). -/
theorem InfBranch.unfoldω_eq :
    unfoldω InfBranch.Step InfBranch.St.x = unfoldω InfBranch.Step InfBranch.St.y :=
  Final.ext fun n =>
    (approx_iff_unfold_eq InfBranch.Step InfBranch.Step n _ _).mp (InfBranch.approx_all n)

/-! ### Net configurations -/

/-- The net has finitely many transitions (a complete list of them). -/
def FinT (N : LNet Λ) : Prop := ∃ Ts : List N.T, ∀ t, t ∈ Ts

/-- Configurations of finite-transition nets are closed under steps. -/
theorem finT_stepClosed : StepClosed (Conf.Step (Λ := Λ)) fun c => FinT c.N := by
  rintro c a d hc ⟨t, _, _, rfl⟩
  exact hc

/-- A finite-transition net is image-finite: the `a`-successors of `c` are among
`fire t c.m` for `t` in the list. -/
theorem finT_imageFin : ImageFinOn (Conf.Step (Λ := Λ)) fun c => FinT c.N := by
  rintro c ⟨Ts, hTs⟩ a
  refine ⟨Ts.map fun t => (⟨c.N, c.N.fire t c.m⟩ : Conf Λ), ?_⟩
  rintro d ⟨t, _, _, rfl⟩
  exact List.mem_map.mpr ⟨t, hTs t, rfl⟩

/-- Net configurations, as one big coalgebra, behaviour map into `Z`. -/
noncomputable def Conf.beh (c : Conf Λ) : Final Λ := unfoldω Conf.Step c

/-- **The ω-approximation lemma for nets.** -/
theorem Conf.bisimilar_iff_forall_approx {c d : Conf Λ} (hc : FinT c.N)
    (hd : FinT d.N) : Bisimilar c d ↔ ∀ n, Approx Conf.Step Conf.Step n c d :=
  hbisimilar_iff_forall_approx finT_stepClosed finT_stepClosed finT_imageFin
    finT_imageFin hc hd

/-- **FUTURE canonicity for nets.**  For nets with finitely many transitions,
bisimilarity is equality of behaviours in the terminal-sequence limit `Z`. -/
theorem Conf.bisimilar_iff_unfoldω_eq {c d : Conf Λ} (hc : FinT c.N)
    (hd : FinT d.N) : Bisimilar c d ↔ c.beh = d.beh :=
  Tense.bisimilar_iff_unfoldω_eq finT_stepClosed finT_stepClosed finT_imageFin
    finT_imageFin hc hd

/-- On finite-transition nets, `Conf.beh` is a coalgebra morphism into `Z`. -/
theorem Conf.beh_isHom {c : Conf Λ} (hc : FinT c.N) (a : Λ) (G : Final Λ) :
    stepZ c.beh a G ↔ ∃ d, c.Step a d ∧ d.beh = G :=
  unfoldω_isHom finT_imageFin hc a G

/-- And it is the only one. -/
theorem Conf.beh_unique (h : Conf Λ → Final Λ)
    (hh : ∀ c, FinT c.N → ∀ a G, stepZ (h c) a G ↔ ∃ d, c.Step a d ∧ h d = G)
    {c : Conf Λ} (hc : FinT c.N) : h c = c.beh :=
  final_unique finT_stepClosed h hh c hc

/-! ## PAST: the free monoid on labels -/

/-- The multi-step relation labelled by a word. -/
inductive Path : Conf Λ → List Λ → Conf Λ → Prop
  | nil (c : Conf Λ) : Path c [] c
  | cons {c d e : Conf Λ} {a : Λ} {w : List Λ} :
      c.Step a d → Path d w e → Path c (a :: w) e

theorem path_nil {c e : Conf Λ} : Path c [] e ↔ c = e :=
  ⟨fun h => by cases h; rfl, fun h => h ▸ Path.nil c⟩

theorem path_single {c e : Conf Λ} {a : Λ} : Path c [a] e ↔ c.Step a e := by
  constructor
  · intro h
    cases h with
    | cons hs hp => cases hp; exact hs
  · intro h; exact Path.cons h (Path.nil e)

/-- `Path` sends `++` to relational composition. -/
theorem path_append {c e : Conf Λ} {u v : List Λ} :
    Path c (u ++ v) e ↔ ∃ d, Path c u d ∧ Path d v e := by
  induction u generalizing c with
  | nil => exact ⟨fun h => ⟨c, Path.nil c, h⟩, fun ⟨d, h₁, h₂⟩ => by cases h₁; exact h₂⟩
  | cons a u ih =>
    constructor
    · intro h
      cases h with
      | cons hs hp =>
        obtain ⟨d, h₁, h₂⟩ := ih.mp hp
        exact ⟨d, Path.cons hs h₁, h₂⟩
    · rintro ⟨d, h₁, h₂⟩
      cases h₁ with
      | cons hs hp => exact Path.cons hs (ih.mpr ⟨d, hp, h₂⟩)

/-- **Free-monoid universal property.**  `Path` is the only monoid
homomorphism from `(List Λ, ++, [])` to relations on configurations (under
composition, unit `=`) that sends each letter `a` to `Step a`. -/
theorem path_unique (φ : List Λ → Conf Λ → Conf Λ → Prop)
    (h0 : ∀ c e, φ [] c e ↔ c = e)
    (happ : ∀ u v c e, φ (u ++ v) c e ↔ ∃ d, φ u c d ∧ φ v d e)
    (h1 : ∀ a c e, φ [a] c e ↔ c.Step a e) :
    ∀ w c e, φ w c e ↔ Path c w e := by
  intro w
  induction w with
  | nil => intro c e; exact (h0 c e).trans path_nil.symm
  | cons a w ih =>
    intro c e
    rw [show a :: w = [a] ++ w from rfl, happ, path_append]
    constructor
    · rintro ⟨d, h₁, h₂⟩; exact ⟨d, path_single.mpr ((h1 a c d).mp h₁), (ih d e).mp h₂⟩
    · rintro ⟨d, h₁, h₂⟩; exact ⟨d, (h1 a c d).mpr (path_single.mp h₁), (ih d e).mpr h₂⟩

/-- A trace is a word labelling some path. -/
theorem trace_iff_path {c : Conf Λ} {w : List Λ} : Trace c w ↔ ∃ e, Path c w e := by
  induction w generalizing c with
  | nil => exact ⟨fun _ => ⟨c, Path.nil c⟩, fun _ => Trace.nil c⟩
  | cons a w ih =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      obtain ⟨e, hp⟩ := ih.mp ht
      exact ⟨e, Path.cons hs hp⟩
    · rintro ⟨e, hp⟩
      cases hp with
      | cons hs hp => exact ⟨_, hs, ih.mpr ⟨e, hp⟩⟩

/-- The trace semantics is monoid-hom shaped: a trace of `u ++ v` is a path for
`u` followed by a trace of `v` from where it ends. -/
theorem trace_append {c : Conf Λ} {u v : List Λ} :
    Trace c (u ++ v) ↔ ∃ d, Path c u d ∧ Trace d v := by
  rw [trace_iff_path]
  constructor
  · rintro ⟨e, hp⟩
    obtain ⟨d, h₁, h₂⟩ := path_append.mp hp
    exact ⟨d, h₁, trace_iff_path.mpr ⟨e, h₂⟩⟩
  · rintro ⟨d, h₁, ht⟩
    obtain ⟨e, h₂⟩ := trace_iff_path.mp ht
    exact ⟨e, path_append.mpr ⟨d, h₁, h₂⟩⟩

/-- Trace sets are prefix-closed. -/
theorem Trace.prefix {c : Conf Λ} {u v : List Λ} (h : Trace c (u ++ v)) : Trace c u := by
  obtain ⟨d, hp, _⟩ := trace_append.mp h
  exact trace_iff_path.mpr ⟨d, hp⟩

/-- **PAST canonicity.**  Trace equivalence is the kernel of `c ↦ Trace c` (the
language of `c`).  Near-definitional: function extensionality on the definition
of `TraceEq`.  The unique monoid homomorphism is `Path` (`path_unique`), and
`Trace c w ↔ ∃ e, Path c w e` (`trace_iff_path`). -/
theorem traceEq_iff_trace_eq {c d : Conf Λ} : TraceEq c d ↔ Trace c = Trace d :=
  ⟨fun h => funext fun w => propext (h w), fun h _ => h ▸ Iff.rfl⟩

/-- The tropical past summary of a configuration. -/
def PastSummary (wt : Λ → Nat) (c : Conf Λ) (k : Nat) : Prop :=
  IsTropSup (Trace c) wt k

/-- The past summary factors through the trace set: it is a function of
`Trace c` alone (by the definition of `PastSummary`), so it is constant on
`TraceEq`-classes. -/
theorem summary_factors_through_traces (wt : Λ → Nat) :
    ∃ Φ : (List Λ → Prop) → Nat → Prop, ∀ c : Conf Λ, PastSummary wt c = Φ (Trace c) :=
  ⟨fun S => IsTropSup S wt, fun _ => rfl⟩

theorem TraceEq.pastSummary_eq {c d : Conf Λ} (h : TraceEq c d) (wt : Λ → Nat) :
    PastSummary wt c = PastSummary wt d := by
  unfold PastSummary
  rw [traceEq_iff_trace_eq.mp h]

/-- On a finite trace set presented as a list, the past summary is the
semiring homomorphism `sigma` of `Tense/Tropical.lean`. -/
theorem pastSummary_eq_sigma (wt : Λ → Nat) (c : Conf Λ) (L : List (List Λ))
    (hL : ∀ w, Trace c w ↔ w ∈ L) (k : Nat) :
    PastSummary wt c k ↔ sigma wt L = Trop.fin k := by
  rw [sigma_eq_fin_iff]
  unfold PastSummary
  have : Trace c = (· ∈ L) := funext fun w => propext (hL w)
  rw [this]

/-! ## PRESENT: the relabelling groupoid -/

/-- Transport a configuration along a relabelling of places and transitions. -/
def Conf.relabel (c : Conf Λ) {P' T' : Type} (eP : Bij c.N.P P') (eT : Bij c.N.T T') :
    Conf Λ :=
  ⟨⟨P', T', fun t p => c.N.pre (eT.invFun t) (eP.invFun p),
     fun t p => c.N.post (eT.invFun t) (eP.invFun p),
     fun t => c.N.label (eT.invFun t)⟩,
   fun p => c.m (eP.invFun p)⟩

/-- Relabelling along identities does nothing. -/
theorem Conf.relabel_refl (c : Conf Λ) : c.relabel (Bij.refl _) (Bij.refl _) = c := rfl

/-- Relabelling is functorial: an action of the groupoid of relabellings. -/
theorem Conf.relabel_trans (c : Conf Λ) {P' T' P'' T'' : Type}
    (eP : Bij c.N.P P') (eT : Bij c.N.T T') (fP : Bij P' P'') (fT : Bij T' T'') :
    (c.relabel eP eT).relabel fP fT = c.relabel (eP.trans fP) (eT.trans fT) := rfl

/-- A configuration is isomorphic to each of its relabellings. -/
def Conf.relabelIso (c : Conf Λ) {P' T' : Type} (eP : Bij c.N.P P') (eT : Bij c.N.T T') :
    ConfIso c (c.relabel eP eT) where
  eP := eP
  eT := eT
  pre := fun t p => by
    show c.N.pre (eT.invFun (eT.toFun t)) (eP.invFun (eP.toFun p)) = _
    rw [eT.left_inv, eP.left_inv]
  post := fun t p => by
    show c.N.post (eT.invFun (eT.toFun t)) (eP.invFun (eP.toFun p)) = _
    rw [eT.left_inv, eP.left_inv]
  label := fun t => by
    show c.N.label (eT.invFun (eT.toFun t)) = _
    rw [eT.left_inv]
  mark := fun p => by
    show c.m (eP.invFun (eP.toFun p)) = _
    rw [eP.left_inv]

/-- Two configurations with the same carriers are equal when their arc
weights, labels and markings are. -/
theorem Conf.mk_eq {P T : Type} {pre pre' post post' : T → P → Nat}
    {label label' : T → Λ} {m m' : P → Nat} (h₁ : pre = pre') (h₂ : post = post')
    (h₃ : label = label') (h₄ : m = m') :
    (⟨⟨P, T, pre, post, label⟩, m⟩ : Conf Λ) = ⟨⟨P, T, pre', post', label'⟩, m'⟩ := by
  subst h₁ h₂ h₃ h₄; rfl

/-- Relabelling `c` along an isomorphism's bijections gives `d` itself. -/
theorem ConfIso.relabel_eq {c d : Conf Λ} (i : ConfIso c d) :
    c.relabel i.eP i.eT = d := by
  obtain ⟨⟨P, T, pre, post, label⟩, m⟩ := d
  have hpre : (fun t p => c.N.pre (i.eT.invFun t) (i.eP.invFun p)) = pre := by
    funext t p
    have := i.pre (i.eT.invFun t) (i.eP.invFun p)
    rw [i.eT.right_inv, i.eP.right_inv] at this
    exact this.symm
  have hpost : (fun t p => c.N.post (i.eT.invFun t) (i.eP.invFun p)) = post := by
    funext t p
    have := i.post (i.eT.invFun t) (i.eP.invFun p)
    rw [i.eT.right_inv, i.eP.right_inv] at this
    exact this.symm
  have hlabel : (fun t => c.N.label (i.eT.invFun t)) = label := by
    funext t
    have := i.label (i.eT.invFun t)
    rw [i.eT.right_inv] at this
    exact this.symm
  have hm : (fun p => c.m (i.eP.invFun p)) = m := by
    funext p
    have := i.mark (i.eP.invFun p)
    rw [i.eP.right_inv] at this
    exact this.symm
  exact Conf.mk_eq hpre hpost hlabel hm

/-- **PRESENT canonicity.**  Isomorphism is equality up to the relabelling
groupoid: `d` is isomorphic to `c` iff it is a relabelling of `c`. -/
theorem isomorphic_iff_relabel {c d : Conf Λ} :
    Isomorphic c d ↔ ∃ (eP : Bij c.N.P d.N.P) (eT : Bij c.N.T d.N.T), c.relabel eP eT = d :=
  ⟨fun ⟨i⟩ => ⟨i.eP, i.eT, i.relabel_eq⟩,
   fun ⟨eP, eT, h⟩ => h ▸ ⟨c.relabelIso eP eT⟩⟩

/-- Isomorphic configurations have the same behaviour in `Z`. -/
theorem Isomorphic.beh_eq {c d : Conf Λ} (h : Isomorphic c d) : c.beh = d.beh :=
  HBisimilar.unfoldω_eq h.bisimilar

/-! ## The three canonical equalities, side by side -/

/-- **Layer 3 summary.**  For configurations of nets with finitely many
transitions:
* FUTURE: bisimilarity is the kernel of the unique coalgebra morphism into `Z`;
* PAST: trace equivalence is the kernel of the trace semantics;
* PRESENT: isomorphism is being a relabelling;
and present ⇒ future ⇒ past. -/
theorem canonical_equalities {c d : Conf Λ} (hc : FinT c.N) (hd : FinT d.N) :
    (Bisimilar c d ↔ c.beh = d.beh) ∧
    (TraceEq c d ↔ Trace c = Trace d) ∧
    (Isomorphic c d ↔ ∃ (eP : Bij c.N.P d.N.P) (eT : Bij c.N.T d.N.T),
        c.relabel eP eT = d) ∧
    (Isomorphic c d → Bisimilar c d) ∧ (Bisimilar c d → TraceEq c d) :=
  ⟨Conf.bisimilar_iff_unfoldω_eq hc hd, traceEq_iff_trace_eq, isomorphic_iff_relabel,
   Isomorphic.bisimilar, Bisimilar.traceEq⟩

end Tense
end Pflow
