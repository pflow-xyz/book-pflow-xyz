import PflowProofs.Tense.Zipper

/-!
# Quantities: tropical grades as token counts, and graded bisimulation (layer 5)

Core Lean 4 only (no mathlib, no Std/Batteries).  Built on `Tense/PflowQTT.lean`
(the tropical QTT, `past_grade`, `no_use_counting`), `Tense/Zipper.lean` (the
left context `Left` and its grade) and layer 3's `Tense/Canonicity.lean`.
No `sorry`; no axioms beyond `propext`, `Quot.sound` and `Classical.choice` (the
last only through `grind` on `Dual`'s arithmetic and through layer 3's `Z`).

## Part 1. What a tropical grade says about token counts

Grade a transition `t` by the tokens it takes from a place `p` (`pre t p`; or
`post t p`, or `tokenCost N Ps t = Σ_{p ∈ Ps} pre t p` for a set of places).

**On one history it is exactly a token count.**  The left context of the
zipper is a single history, and its grade is `fin` of the number of tokens the
history took from `p` (`grade_pre`, `grade_post`, `grade_tokenCost`; these
three are `Left.grade_eq_wsum` unfolded and are labelled as such).  The
content is the **tropical balance equation** `grade_balance`:
if the history `l` reaches the hole `m` then, for every place `p`,

    fin (m p) ⊠ grade_pre(l) = fin (base p) ⊠ grade_post(l),

from `Fires.balance` (`m' p + consumed = m p + produced` along any firing
sequence; enabling makes `LNet.fire`'s truncated subtraction exact).  So the
two grades of the past and the initial marking determine the present
(`hole_of_grades`).

**On a past term with choice it is the maximum over its histories.**  A past
term built with `alt` denotes several histories.  Its grade (PflowQTT's
`past_grade`) is `fin k` with `k` the *maximum*, over its histories, of the
tokens taken from `q`, attained by one of them (`past_grade_peak`).  Hence it
bounds the net loss at `q` of every run of the term (`runs_deficit_le_grade`:
`m q ≤ m' q + k`) and, at the `post` weight, the net gain
(`runs_surplus_le_grade`).  This is a **peak-cost bound**, as
`no_use_counting` predicted.

**An exact total count fails for max-plus: where and why.**  The total number
of tokens a past term's histories take (summed over its alternatives, which
is what an additive context sum would count in QTT over `ℕ`) is **not** a
function of the tropical grade: `no_total_count`.  The counterexample is in
Lean: `pOne = fire true x` and `pTwo = fire true x ⊕ fire false x` over
`countNet` (one place, two transitions each taking one token) are typed at the
same grade `fin 1` (`pOne_typed`, `pTwo_typed`) but their totals are `1` and
`2`.  The law that breaks is idempotence of `⊞` (`fin 1 ⊞ fin 1 = fin 1`,
`Trop.add_idem`), used in `pTwo_typed` through `vadd_idem`; it is exactly
`no_use_counting`'s hypothesis.  Nothing in Atkey's side conditions fails:
`Trop` meets both (`grade_add_eq_zero`, `grade_mul_eq_zero`); counting is lost
in the *addition*, not in the conditions.

**The grading under which the count is exact: dual numbers.**
`Dual = ℕ[ε]/(ε²)`, pairs `⟨n, c⟩` with componentwise `⊕` and
`⟨a,b⟩ ⊗ ⟨c,d⟩ = ⟨ac, ad + bc⟩`, a commutative semiring (`Dual.semiring`,
`Dual.semiring_comm`), not idempotent (`Dual.not_idem`), in which use counting
holds (`Dual.use_counting`).  A history of weight `k` is `1 + kε` (`dword`);
`dsum` sends a list of histories to (how many, total weight) (`dsum_eq`) and
is a homomorphism for `++` and concatenation (`dsum_nil`, `dsum_unit`,
`dsum_append`, `dsum_lcat`).  On past terms, the grade computed by PflowQTT's
three grade rules in `Dual` (`dgrade`) is exactly
`⟨#histories, Σ tokens⟩` (`past_count`), and it separates `pOne` from `pTwo`
(`count_separates`).  Two precise costs of exactness:

* **Atkey's second condition fails on `Dual`**: `ε ⊗ ε = 0`, `ε ≠ 0`
  (`Dual.eps_zero_divisor`).  It holds again on the *realisable* subsemiring
  (`Dual.Real`: no histories ⇒ no tokens; closed under the operations,
  `real_*`), where `x ⊗ y = 0 ↔ x = 0 ∨ y = 0` (`Dual.mul_eq_zero_of_real`);
  every `dsum` is realisable (`dsum_real`).  Zero-sum-freeness holds on all of
  `Dual` (`Dual.add_eq_zero`).
* **The count is not a function of the trace *set***: `[[a],[a]]` and `[[a]]`
  have the same members and different `dsum` (`dsum_not_setlike`).  `sigma`
  descends to finite languages (`sigma_congr`) because `⊞` is idempotent; an
  exact count must keep multiplicities, so it does not factor through layer
  2's past equality `TraceEq`.

**Scope.**  PflowQTT's typing judgement `Has` is fixed to `Trop`; it is not
re-instantiated at `Dual` here.  `dgrade` reuses only the grade arithmetic of
the three rules a past term uses (`var ↦ 1`, `fire t p ↦ π ⊗ grade p`,
`alt ↦ ⊕`), so `past_count` is a statement about that arithmetic, not a
subject-reduction theorem for a `Dual`-graded QTT.  Generalising PflowQTT over
a `SemiringStr` (with Atkey's conditions as hypotheses, met by the realisable
`Dual`) is the next step and is not done.

## Part 2. Graded bisimulation

A graded LTS has steps `x --a,k--> x'` with a label `a` and a grade `k : ℕ`.
`IsGBisim s₁ s₂ R`: matched steps carry the same label **and the same grade**.
For nets, `GConf` is a net, a grade per transition and a marking, with
`GConf.Step` firing and reporting the transition's grade; `GBisimilar` is
graded bisimilarity on it.  `GConf.ofTokens N Ps` grades by `tokenCost`.

* `gbisimilar_iff_bisimilar_graded`: graded bisimilarity is plain
  bisimilarity of the net relabelled by `(label, grade)` (`gradedNet`).
* `GBisimilar.equivalence`: an equivalence (transported along the previous
  iff from `Bisimilar.equivalence`; no separate argument).
* `GBisimilar.bisimilar`: **graded ⇒ plain** (forget grades).
* `gbisimilar_strict`: **strict**.  `gLoop` (a self-loop taking and returning
  a token) and `gFree` (an arc-free transition) are bisimilar, both doing `()`
  forever, and not graded-bisimilar at the token-cost grading (1 vs 0 per
  step).
* `gbisimilar_iff_beh_eq` (**layer 3**): for nets with finitely many
  transitions, graded bisimilarity is equality of graded behaviours in the
  terminal-sequence limit `Z` over `Λ × ℕ` (from
  `Conf.bisimilar_iff_unfoldω_eq`).  Graded canonicity is plain canonicity
  over a richer alphabet; it inherits layer 3's honest scope (Z is not proved
  the final 𝒫_fin-coalgebra).
* `IsGBisim.grun_iff`, `IsGBisim.costBound_iff` (**layer 7, cost bounds**):
  graded-bisimilar states have the same graded runs, hence the same cost
  bounds `CostBound s x B` ("every run with label word `v` costs at most
  `B v`").  Stated for any pair of graded LTSs, so it reads directly as: a
  backend whose metered steps are graded-bisimilar to the net's meets exactly
  the net's cost bounds.  `Codegen.lean`'s `Backend` is ungraded; a graded
  `Backend.Correct` is not defined here.
* `bisimilar_not_costBound`: plain bisimilarity does **not** preserve cost
  bounds (`gFree` meets the bound `0`, the bisimilar `gLoop` does not).
* `IsCostSim`, `IsCostSim.costBound`: the `≤` variant.  If `y` simulates `x`
  with grades at least as large, every cost bound of `y` holds for `x`
  (`IsGBisim.costSim`: a graded bisimulation is one).
* `GBisimilar.grades_agree` (**back to Part 1 and the zipper**): graded-bisimilar
  configurations reach the same pairs (label word, left-context grade), via
  `grun_iff_fires` and `Left.grade_eq_wsum`.  At the token-cost grading: the same
  label words with the same numbers of tokens consumed.

## Part 3. Rates / ODE relaxation: out of scope

A continuous (mass-action ODE) relaxation needs real numbers and analysis, and
mathlib is off limits.  Nothing here states it; it is not attempted.

## Prior work (see `PRIOR-WORK.md`, layer 5)

Weighted / semiring bisimulation, including max-plus, is known for weighted
automata (Buchholz 2008 ◦; Ćirić–Micić–Matejić–Stamenković 2024 ✔; Miculan–
Peressotti ✔); graded bisimulation here is the special case of edge weights in
`(ℕ, =)` observed as part of the label, and `gbisimilar_iff_bisimilar_graded`
is the standard reduction.  The dual-number semiring `⟨p, r⟩` with
`⟨p₁,r₁⟩⊗⟨p₂,r₂⟩ = ⟨p₁p₂, p₁r₂ + r₁p₂⟩` is Eisner's *expectation semiring*
(ACL 2002 ◦), here over `ℕ`.  Token balance along a firing sequence is the
state equation of P/T nets (folklore).  What the survey did not find (so
"possibly novel", not "new"): the tropical QTT grade on a net's history tied
to token counts by an exact balance equation, the precise peak-vs-total split
with its Lean counterexample, and a graded bisimulation whose grades are those
QTT grades (`grades_agree`).  ✔/◦ as in `PRIOR-WORK.md`.
-/

namespace Pflow
namespace Tense
namespace Graded

open Trop QTT

variable {Λ : Type}

/-! ## 1. Grades and token counts -/

/-! ### 1a. Along one history the tropical grade *is* a token count -/

/-- Tokens a history (oldest first) takes from place `p`: `Σ pre t p`. -/
def consumed (N : LNet Λ) (p : N.P) (h : List N.T) : Nat := tprod (fun t => N.pre t p) h

/-- Tokens a history puts on place `p`: `Σ post t p`. -/
def produced (N : LNet Λ) (p : N.P) (h : List N.T) : Nat := tprod (fun t => N.post t p) h

/-- **Token balance along a firing sequence.**  What is in `p` at the end plus
what the history took from `p` equals what was there at the start plus what the
history put there.  (Enabling makes the truncated subtraction of `LNet.fire`
exact.) -/
theorem Fires.balance {N : LNet Λ} {m m' : N.Marking} {h : List N.T}
    (hf : QTT.Fires N m h m') (p : N.P) :
    m' p + consumed N p h = m p + produced N p h := by
  induction hf with
  | nil m => simp [consumed, produced, tprod]
  | @cons m₁ m₂ t h he _ ih =>
    have hle := he p
    simp only [consumed, produced, tprod_cons, LNet.fire] at ih ⊢
    omega

/-- The grade of a left context at the consumption weight of `p` is the number
of tokens its history took from `p`.  (Immediate from `Left.grade_eq_wsum`; the
content is in `grade_balance` and `Fires.balance`.) -/
theorem grade_pre (N : LNet Λ) (p : N.P) (l : Zipper.Left N) :
    l.grade (fun t => N.pre t p) = fin (consumed N p l.toList) := by
  rw [Zipper.Left.grade_eq_wsum]; rfl

/-- Likewise at the production weight. -/
theorem grade_post (N : LNet Λ) (p : N.P) (l : Zipper.Left N) :
    l.grade (fun t => N.post t p) = fin (produced N p l.toList) := by
  rw [Zipper.Left.grade_eq_wsum]; rfl

/-- **Tropical balance equation on the zipper.**  If the left context `l`
reaches the hole `m`, then for every place `p`
`fin (m p) ⊠ grade_pre(l) = fin (base p) ⊠ grade_post(l)`:
the two grades of the past and the initial marking determine the present. -/
theorem grade_balance {N : LNet Λ} {l : Zipper.Left N} {m : N.Marking}
    (h : l.Reaches m) (p : N.P) :
    fin (m p) ⊠ l.grade (fun t => N.pre t p) = fin (l.base p) ⊠ l.grade (fun t => N.post t p) := by
  rw [grade_pre, grade_post, fin_mul_fin, fin_mul_fin,
    Fires.balance ((Zipper.Left.reaches_iff_fires l m).mp h) p]

/-- The hole read off the grades: `m p = base p + produced − consumed`. -/
theorem hole_of_grades {N : LNet Λ} {l : Zipper.Left N} {m : N.Marking}
    (h : l.Reaches m) (p : N.P) :
    m p = l.base p + produced N p l.toList - consumed N p l.toList := by
  have := Fires.balance ((Zipper.Left.reaches_iff_fires l m).mp h) p
  omega

/-- Token cost of a transition over a list of places: `Σ_{p ∈ Ps} pre t p`. -/
def tokenCost (N : LNet Λ) (Ps : List N.P) (t : N.T) : Nat := (Ps.map (N.pre t)).sum

theorem sum_map_add {α : Type} (f g : α → Nat) :
    ∀ L : List α, (L.map fun x => f x + g x).sum = (L.map f).sum + (L.map g).sum
  | [] => rfl
  | x :: L => by simp only [List.map, List.sum_cons, sum_map_add f g L]; omega

/-- The grade at the token-cost weight counts the tokens taken from `Ps`. -/
theorem grade_tokenCost (N : LNet Λ) (Ps : List N.P) (l : Zipper.Left N) :
    l.grade (tokenCost N Ps) = fin ((Ps.map fun p => consumed N p l.toList).sum) := by
  rw [Zipper.Left.grade_eq_wsum]
  show fin _ = fin _
  congr 1
  generalize l.toList = h
  induction h with
  | nil =>
    simp only [tprod, consumed, List.map_nil, List.sum_nil]
    induction Ps with
    | nil => rfl
    | cons _ _ ih => rw [List.map_cons, List.sum_cons, ← ih]; rfl
  | cons t h ih =>
    simp only [consumed, tprod_cons] at ih ⊢
    rw [sum_map_add, ← ih]; rfl

/-! ### 1b. A past term with choice: the grade is the peak, not the total -/

variable {T O : Type}

theorem hist_ne_nil {p : Tm T O} (hp : IsPast p) : hist p ≠ [] := by
  induction hp with
  | init => simp [hist]
  | fire t _ ih => simp [hist, ih]
  | alt _ _ ih₁ _ => simp [hist, ih₁]

/-- **The grade of a past term is the maximum over its histories of the tokens
taken from `q`.**  Typed at the consumption weight of `q`, the initial marking's
grade is a finite `fin k`, `k` is attained by some history, and bounds every
history. -/
theorem past_grade_peak {N : LNet Λ} (q : N.P) {Γ : Nat → Ty} {γ : GVec} {p : Tm N.T O}
    (hp : IsPast p) (ht : Has (fun t => N.pre t q) .present Γ γ p .mark) :
    ∃ k, γ 0 = fin k ∧ (∃ h ∈ hist p, consumed N q h = k) ∧
      ∀ h ∈ hist p, consumed N q h ≤ k := by
  have hγ : γ 0 = sigma (fun t => N.pre t q) (hist p) := by
    rw [past_grade hp ht]; simp [basis]
  rcases sigma_attained (fun t => N.pre t q) (hist p) with hb | ⟨h, hm, hk⟩
  · exfalso
    have := (sigma_eq_bot_iff _ _).mp hb
    cases e : hist p with
    | nil => exact hist_ne_nil hp e
    | cons h _ => exact this h (by rw [e]; exact List.mem_cons_self)
  · refine ⟨consumed N q h, by rw [hγ, hk]; rfl, ⟨h, hm, rfl⟩, fun h' hm' => ?_⟩
    obtain ⟨j, hj, hle⟩ := sigma_ub (fun t => N.pre t q) (hist p) h' hm'
    rw [hk] at hj; cases hj; exact hle

/-- **The grade bounds the net loss of tokens at `q` over every run of the past
term**: if the past evaluates from `m` to `m'` then `m q ≤ m' q + k`. -/
theorem runs_deficit_le_grade {N : LNet Λ} (q : N.P) {Γ : Nat → Ty} {γ : GVec}
    {p : Tm N.T O} {m m' : N.Marking} {k : Nat}
    (hp : IsPast p) (ht : Has (fun t => N.pre t q) .present Γ γ p .mark)
    (hk : γ 0 = fin k) (hr : Runs N m p m') : m q ≤ m' q + k := by
  obtain ⟨h, hm, hf⟩ := hr.fires
  obtain ⟨k', hk', -, hub⟩ := past_grade_peak q hp ht
  rw [hk] at hk'; cases hk'
  have := Fires.balance hf q
  have := hub h hm
  omega

/-- Symmetrically, at the production weight the grade bounds the net gain. -/
theorem runs_surplus_le_grade {N : LNet Λ} (q : N.P) {Γ : Nat → Ty} {γ : GVec}
    {p : Tm N.T O} {m m' : N.Marking} {k : Nat}
    (hp : IsPast p) (ht : Has (fun t => N.post t q) .present Γ γ p .mark)
    (hk : γ 0 = fin k) (hr : Runs N m p m') : m' q ≤ m q + k := by
  obtain ⟨h, hm, hf⟩ := hr.fires
  have hγ : γ 0 = sigma (fun t => N.post t q) (hist p) := by
    rw [past_grade hp ht]; simp [basis]
  obtain ⟨j, hj, hle⟩ := sigma_ub (fun t => N.post t q) (hist p) h hm
  rw [← hγ, hk] at hj; cases hj
  have := Fires.balance hf q
  simp only [produced] at this
  omega

/-! ### 1c. The negative result: the tropical grade cannot be a total count -/

/-- One place, two transitions (`true`, `false`), each taking one token. -/
def countNet : LNet Unit where
  P := Unit
  T := Bool
  pre := fun _ _ => 1
  post := fun _ _ => 0
  label := fun _ => ()

/-- The consumption weight of the single place. -/
def countW : Bool → Nat := fun t => countNet.pre t ()

/-- `x : mark ⊢ fire true x : mark`: one history, `[true]`. -/
def pOne : Tm Bool Empty := .app (.fire true) (.var 0)
/-- `x : mark ⊢ fire true x ⊕ fire false x : mark`: two histories. -/
def pTwo : Tm Bool Empty := .alt (.app (.fire true) (.var 0)) (.app (.fire false) (.var 0))

theorem pOne_typed :
    Has countW .present (fun _ => .mark) (basis (fin 1) 0) pOne .mark :=
  past_complete (w := countW) (O := Empty) rfl [true]

theorem pTwo_typed :
    Has countW .present (fun _ => .mark) (basis (fin 1) 0) pTwo .mark :=
  Has.alt (past_complete (w := countW) (O := Empty) rfl [true])
    (past_complete (w := countW) (O := Empty) rfl [false]) (vadd_idem _).symm

/-- **No total count from a tropical grade.**  There is no function `F` of the
grade that returns the total number of tokens a past term's histories take
(summed over its alternatives): `pOne` and `pTwo` have the same grade `fin 1`
and totals `1` and `2`.  This is `no_use_counting` made concrete on a net: `⊞`
is `max`, so the two alternatives' costs are joined, not added. -/
theorem no_total_count :
    ¬ ∃ F : Trop → Nat, ∀ (p : Tm Bool Empty) (γ : GVec), IsPast p →
      Has countW .present (fun _ => .mark) γ p .mark →
      F (γ 0) = ((hist p).map (consumed countNet ())).sum := by
  rintro ⟨F, hF⟩
  have h₁ := hF pOne _ (IsPast.fire true IsPast.init) pOne_typed
  have h₂ := hF pTwo _ (IsPast.alt (IsPast.fire true IsPast.init)
    (IsPast.fire false IsPast.init)) pTwo_typed
  rw [h₁] at h₂
  revert h₂
  decide

/-! ### 1d. The grading under which an exact count holds: dual numbers

`Dual = ℕ[ε]/(ε²)`, pairs `⟨n, c⟩` with `⟨a,b⟩ ⊕ ⟨c,d⟩ = ⟨a+c, b+d⟩` and
`⟨a,b⟩ ⊗ ⟨c,d⟩ = ⟨ac, ad+bc⟩`.  A history of weight `k` is `⟨1, k⟩ = 1 + kε`.
Along a history `⊗` adds weights (`(1+aε)(1+bε) = 1+(a+b)ε`), and across
alternatives `⊕` adds both the number of histories and their weights: the
second component is the **total** count.  It is the product grading
"(how many uses, how many tokens)". -/

/-- `⟨n, c⟩ = n + cε`: `n` histories (uses), `c` tokens in total. -/
structure Dual where
  n : Nat
  c : Nat
  deriving DecidableEq, Repr

namespace Dual

def zero : Dual := ⟨0, 0⟩
def one : Dual := ⟨1, 0⟩
def add (x y : Dual) : Dual := ⟨x.n + y.n, x.c + y.c⟩
def mul (x y : Dual) : Dual := ⟨x.n * y.n, x.n * y.c + x.c * y.n⟩
/-- `ε`: no history, one token.  Not the value of any language (`Real`). -/
def eps : Dual := ⟨0, 1⟩

theorem ext' {x y : Dual} (h₁ : x.n = y.n) (h₂ : x.c = y.c) : x = y := by
  cases x; cases y; simp only at h₁ h₂; subst h₁ h₂; rfl

/-- `Dual` is a commutative semiring. -/
def semiring : SemiringStr Dual where
  zero := zero
  one := one
  add := add
  mul := mul
  add_assoc a b c := ext' (by simp only [add]; omega) (by simp only [add]; omega)
  add_comm a b := ext' (by simp only [add]; omega) (by simp only [add]; omega)
  zero_add a := ext' (by simp [add, zero]) (by simp [add, zero])
  mul_assoc a b c := ext' (by simp only [mul]; grind) (by simp only [mul]; grind)
  one_mul a := ext' (by simp [mul, one]) (by simp [mul, one])
  mul_one a := ext' (by simp [mul, one]) (by simp [mul, one])
  left_distrib a b c := ext' (by simp only [mul, add]; grind) (by simp only [mul, add]; grind)
  right_distrib a b c := ext' (by simp only [mul, add]; grind) (by simp only [mul, add]; grind)
  zero_mul a := ext' (by simp [mul, zero]) (by simp [mul, zero])
  mul_zero a := ext' (by simp [mul, zero]) (by simp [mul, zero])

theorem semiring_comm : semiring.IsComm := fun a b =>
  ext' (by show a.n * b.n = b.n * a.n; grind) (by show a.n * b.c + a.c * b.n = b.n * a.c + b.c * a.n; grind)

/-- Not idempotent: `1 ⊕ 1 = 2 ≠ 1`.  Contraction is not free here. -/
theorem not_idem : ¬ semiring.IsIdem := fun h => by
  have := congrArg Dual.n (h one); simp [semiring, add, one] at this

/-- **Use counting holds** (the opposite of `no_use_counting`): `n ↦ n·1` is
additive and injective. -/
theorem use_counting :
    (∀ a b : Nat, (⟨a + b, 0⟩ : Dual) = add ⟨a, 0⟩ ⟨b, 0⟩) ∧
      ∀ a b : Nat, (⟨a, 0⟩ : Dual) = ⟨b, 0⟩ → a = b :=
  ⟨fun _ _ => rfl, fun _ _ h => congrArg Dual.n h⟩

/-- Atkey's first condition holds: zero-sum-free. -/
theorem add_eq_zero {x y : Dual} : add x y = zero ↔ x = zero ∧ y = zero := by
  constructor
  · intro h
    have h₁ := congrArg Dual.n h; have h₂ := congrArg Dual.c h
    simp only [add, zero] at h₁ h₂
    exact ⟨ext' (by simp [zero]; omega) (by simp [zero]; omega),
      ext' (by simp [zero]; omega) (by simp [zero]; omega)⟩
  · rintro ⟨rfl, rfl⟩; rfl

/-- **Atkey's second condition fails on all of `Dual`**: `ε ⊗ ε = 0` with
`ε ≠ 0`, a zero divisor. -/
theorem eps_zero_divisor : mul eps eps = zero ∧ eps ≠ zero :=
  ⟨rfl, fun h => by have := congrArg Dual.c h; simp [eps, zero] at this⟩

/-- The realisable elements: no histories means no tokens. -/
def Real (x : Dual) : Prop := x.n = 0 → x.c = 0

theorem real_zero : Real zero := fun _ => rfl
theorem real_one : Real one := fun h => absurd h (by decide)
theorem real_add {x y : Dual} (hx : Real x) (hy : Real y) : Real (add x y) := by
  intro h; simp only [add] at h ⊢
  have := hx (by omega); have := hy (by omega); omega
theorem real_mul {x y : Dual} (hx : Real x) (hy : Real y) : Real (mul x y) := by
  intro h; simp only [mul] at h ⊢
  rcases Nat.mul_eq_zero.mp h with h | h
  · rw [h, hx h]; simp
  · rw [h, hy h]; simp

/-- **On the realisable subsemiring Atkey's second condition holds**: no zero
divisors. -/
theorem mul_eq_zero_of_real {x y : Dual} (hx : Real x) (hy : Real y) :
    mul x y = zero ↔ x = zero ∨ y = zero := by
  constructor
  · intro h
    have h₁ := congrArg Dual.n h
    simp only [mul, zero] at h₁
    rcases Nat.mul_eq_zero.mp h₁ with h | h
    · exact Or.inl (ext' h (hx h))
    · exact Or.inr (ext' h (hy h))
  · rintro (rfl | rfl) <;> exact ext' (by simp [mul, zero]) (by simp [mul, zero])

end Dual

open Dual in
/-- The dual-number value of one history: `1 + (Σ wt) ε`. -/
def dword (wt : Λ → Nat) (u : List Λ) : Dual := ⟨1, tprod wt u⟩

/-- The dual-number value of a list of histories (a multiset). -/
def dsum (wt : Λ → Nat) : List (List Λ) → Dual
  | [] => Dual.zero
  | u :: L => Dual.add (dword wt u) (dsum wt L)

/-- **Exact count**: the value is (number of histories, total weight). -/
theorem dsum_eq (wt : Λ → Nat) :
    ∀ L : List (List Λ), dsum wt L = ⟨L.length, (L.map (tprod wt)).sum⟩
  | [] => rfl
  | u :: L => by
    rw [dsum, dsum_eq wt L]
    apply Dual.ext' <;> simp [Dual.add, dword] <;> omega

theorem dsum_real (wt : Λ → Nat) (L : List (List Λ)) : Dual.Real (dsum wt L) := by
  rw [dsum_eq]; intro h
  cases L with
  | nil => rfl
  | cons _ _ => simp at h

theorem dsum_nil (wt : Λ → Nat) : dsum wt ([] : List (List Λ)) = Dual.zero := rfl

theorem dsum_unit (wt : Λ → Nat) : dsum wt [([] : List Λ)] = Dual.one := rfl

theorem dsum_append (wt : Λ → Nat) (L₁ L₂ : List (List Λ)) :
    dsum wt (L₁ ++ L₂) = Dual.add (dsum wt L₁) (dsum wt L₂) := by
  rw [dsum_eq, dsum_eq, dsum_eq]
  apply Dual.ext' <;> simp [Dual.add, List.sum_append]

theorem dsum_map_prefix (wt : Λ → Nat) (u : List Λ) :
    ∀ L : List (List Λ), dsum wt (L.map fun v => u ++ v) = Dual.mul (dword wt u) (dsum wt L)
  | [] => Dual.ext' (by simp [dsum, Dual.mul, Dual.zero]) (by simp [dsum, Dual.mul, Dual.zero])
  | v :: L => by
    simp only [List.map, dsum, dsum_map_prefix wt u L]
    apply Dual.ext' <;> simp only [Dual.add, Dual.mul, dword, tprod_append] <;> grind

/-- `dsum` sends concatenation to `⊗`. -/
theorem dsum_lcat (wt : Λ → Nat) :
    ∀ L₁ L₂ : List (List Λ), dsum wt (lcat L₁ L₂) = Dual.mul (dsum wt L₁) (dsum wt L₂)
  | [], L₂ => Dual.ext' (by simp [lcat, dsum, Dual.mul, Dual.zero])
      (by simp [lcat, dsum, Dual.mul, Dual.zero])
  | u :: L, L₂ => by
    have : lcat (u :: L) L₂ = (L₂.map fun v => u ++ v) ++ lcat L L₂ := by
      simp [lcat, List.flatMap_cons]
    rw [this, dsum_append, dsum_map_prefix, dsum_lcat wt L L₂, dsum]
    exact (Dual.semiring.right_distrib _ _ _).symm

/-- **The count needs multiplicities.**  Unlike `sigma` (`sigma_congr`),
`dsum` is not a function of the *set* of histories: `[[a], [a]]` and `[[a]]`
have the same members and different counts.  Exact counting forces the grade
off finite languages onto multisets of histories. -/
theorem dsum_not_setlike (wt : Λ → Nat) (a : Λ) :
    LangEquiv [[a], [a]] [[a]] ∧ dsum wt [[a], [a]] ≠ dsum wt [[a]] := by
  refine ⟨fun w => by simp, fun h => ?_⟩
  have := congrArg Dual.n h
  simp [dsum, Dual.add, dword, Dual.zero] at this

/-- The dual-number grade of a past term, computed by the same three rules as
the tropical one (`var ↦ 1`, `fire t p ↦ ⟨1, w t⟩ ⊗ grade p`,
`alt p q ↦ grade p ⊕ grade q`).  PflowQTT's `Has` is fixed to `Trop`; this is
not a re-instantiation of the typing judgement at `Dual`, only of its grade
arithmetic on past terms. -/
def dgrade (w : T → Nat) : Tm T O → Dual
  | .var _ => Dual.one
  | .app (.fire t) p => Dual.mul ⟨1, w t⟩ (dgrade w p)
  | .alt p q => Dual.add (dgrade w p) (dgrade w q)
  | _ => Dual.zero

theorem dsum_map_snoc (wt : T → Nat) (t : T) :
    ∀ L : List (List T), dsum wt (L.map (· ++ [t])) = Dual.mul ⟨1, wt t⟩ (dsum wt L)
  | [] => Dual.ext' (by simp [dsum, Dual.mul, Dual.zero]) (by simp [dsum, Dual.mul, Dual.zero])
  | v :: L => by
    simp only [List.map, dsum, dsum_map_snoc wt t L]
    apply Dual.ext' <;>
      simp only [Dual.add, Dual.mul, dword, tprod_append, tprod_cons, tprod_nil] <;> grind

/-- **Exact token counting for past terms.**  The dual-number grade of a past
term is (number of histories, total weight over them); at the consumption
weight of `q`, the second component is the total number of tokens the term's
histories take from `q`. -/
theorem past_count (w : T → Nat) {p : Tm T O} (hp : IsPast p) :
    dgrade w p = ⟨(hist p).length, ((hist p).map (tprod w)).sum⟩ := by
  rw [← dsum_eq]
  induction hp with
  | init => rfl
  | fire t _ ih => rw [dgrade, ih, hist, dsum_map_snoc]
  | alt _ _ ih₁ ih₂ => rw [dgrade, ih₁, ih₂, hist, dsum_append]

/-- **The dual grading separates what the tropical one identifies**: `pOne`
and `pTwo` have the same tropical grade (`pOne_typed`, `pTwo_typed`) and dual
grades `⟨1, 1⟩` and `⟨2, 2⟩`. -/
theorem count_separates :
    dgrade countW pOne = ⟨1, 1⟩ ∧ dgrade countW pTwo = ⟨2, 2⟩ := ⟨rfl, rfl⟩

/-! ## 2. Graded bisimulation -/

/-! ### 2a. Graded transition systems in general -/

section GLTS

universe u v

variable {S S₁ : Type u} {S₂ : Type v}

/-- `R` is a graded bisimulation between graded LTSs (steps carry a label and a
grade `k : ℕ`): matched steps carry the same label **and the same grade**. -/
def IsGBisim (s₁ : S₁ → Λ → Nat → S₁ → Prop) (s₂ : S₂ → Λ → Nat → S₂ → Prop)
    (R : S₁ → S₂ → Prop) : Prop :=
  ∀ x y, R x y →
    (∀ a k x', s₁ x a k x' → ∃ y', s₂ y a k y' ∧ R x' y') ∧
    (∀ a k y', s₂ y a k y' → ∃ x', s₁ x a k x' ∧ R x' y')

theorem IsGBisim.flip {s₁ : S₁ → Λ → Nat → S₁ → Prop} {s₂ : S₂ → Λ → Nat → S₂ → Prop}
    {R : S₁ → S₂ → Prop} (hR : IsGBisim s₁ s₂ R) : IsGBisim s₂ s₁ (fun y x => R x y) :=
  fun y x r => ⟨(hR x y r).2, (hR x y r).1⟩

/-- Graded runs: finite sequences of (label, grade) steps. -/
inductive GRun (s : S → Λ → Nat → S → Prop) : S → List (Λ × Nat) → Prop
  | nil (x : S) : GRun s x []
  | cons {x x' : S} {a : Λ} {k : Nat} {u : List (Λ × Nat)} :
      s x a k x' → GRun s x' u → GRun s x ((a, k) :: u)

/-- The cost of a graded run: the sum of its grades (its tropical product). -/
def cost (u : List (Λ × Nat)) : Nat := (u.map Prod.snd).sum

theorem cost_cons (a : Λ) (k : Nat) (u : List (Λ × Nat)) : cost ((a, k) :: u) = k + cost u := by
  simp [cost]

theorem IsGBisim.grun {s₁ : S₁ → Λ → Nat → S₁ → Prop} {s₂ : S₂ → Λ → Nat → S₂ → Prop}
    {R : S₁ → S₂ → Prop} (hR : IsGBisim s₁ s₂ R) {x : S₁} {u : List (Λ × Nat)}
    (hu : GRun s₁ x u) : ∀ {y}, R x y → GRun s₂ y u := by
  induction hu with
  | nil => intro y _; exact GRun.nil y
  | cons hs _ ih =>
    intro y r
    obtain ⟨y', hy, r'⟩ := (hR _ y r).1 _ _ _ hs
    exact GRun.cons hy (ih r')

/-- **Graded-bisimilar states have the same graded runs.** -/
theorem IsGBisim.grun_iff {s₁ : S₁ → Λ → Nat → S₁ → Prop} {s₂ : S₂ → Λ → Nat → S₂ → Prop}
    {R : S₁ → S₂ → Prop} (hR : IsGBisim s₁ s₂ R) {x : S₁} {y : S₂} (r : R x y)
    (u : List (Λ × Nat)) : GRun s₁ x u ↔ GRun s₂ y u :=
  ⟨fun h => hR.grun h r, fun h => hR.flip.grun h r⟩

/-- A cost bound: every run with label word `v` costs at most `B v`. -/
def CostBound (s : S → Λ → Nat → S → Prop) (x : S) (B : List Λ → Nat) : Prop :=
  ∀ u, GRun s x u → cost u ≤ B (u.map Prod.fst)

/-- **A graded bisimulation preserves every cost bound** (in both directions).
Read with `s₁` a net's graded steps and `s₂` a backend's metered steps: a
backend graded-bisimilar to its net meets exactly the net's cost bounds. -/
theorem IsGBisim.costBound_iff {s₁ : S₁ → Λ → Nat → S₁ → Prop}
    {s₂ : S₂ → Λ → Nat → S₂ → Prop} {R : S₁ → S₂ → Prop} (hR : IsGBisim s₁ s₂ R)
    {x : S₁} {y : S₂} (r : R x y) (B : List Λ → Nat) :
    CostBound s₁ x B ↔ CostBound s₂ y B :=
  ⟨fun h u hu => h u ((hR.grun_iff r u).mpr hu), fun h u hu => h u ((hR.grun_iff r u).mp hu)⟩

/-- A **cost simulation** (the `≤` variant): `y` matches each step of `x` with
the same label and a grade at least as large. -/
def IsCostSim (s₁ : S₁ → Λ → Nat → S₁ → Prop) (s₂ : S₂ → Λ → Nat → S₂ → Prop)
    (R : S₁ → S₂ → Prop) : Prop :=
  ∀ x y, R x y → ∀ a k x', s₁ x a k x' → ∃ k' y', k ≤ k' ∧ s₂ y a k' y' ∧ R x' y'

theorem IsCostSim.run {s₁ : S₁ → Λ → Nat → S₁ → Prop} {s₂ : S₂ → Λ → Nat → S₂ → Prop}
    {R : S₁ → S₂ → Prop} (hR : IsCostSim s₁ s₂ R) {x : S₁} {u : List (Λ × Nat)}
    (hu : GRun s₁ x u) : ∀ {y}, R x y →
      ∃ u', GRun s₂ y u' ∧ u'.map Prod.fst = u.map Prod.fst ∧ cost u ≤ cost u' := by
  induction hu with
  | nil => intro y _; exact ⟨[], GRun.nil y, rfl, Nat.le_refl _⟩
  | @cons x x' a k u hs _ ih =>
    intro y r
    obtain ⟨k', y', hle, hy, r'⟩ := hR _ y r _ _ _ hs
    obtain ⟨u', hu', hl, hc⟩ := ih r'
    refine ⟨(a, k') :: u', GRun.cons hy hu', by simp [hl], ?_⟩
    rw [cost_cons, cost_cons]; omega

/-- **Cost bounds descend along a cost simulation**: if `y` simulates `x` at
no lower cost, every cost bound of `y` is one of `x`. -/
theorem IsCostSim.costBound {s₁ : S₁ → Λ → Nat → S₁ → Prop}
    {s₂ : S₂ → Λ → Nat → S₂ → Prop} {R : S₁ → S₂ → Prop} (hR : IsCostSim s₁ s₂ R)
    {x : S₁} {y : S₂} (r : R x y) {B : List Λ → Nat} (h : CostBound s₂ y B) :
    CostBound s₁ x B := by
  intro u hu
  obtain ⟨u', hu', hl, hc⟩ := hR.run hu r
  have := h u' hu'
  rw [hl] at this; omega

/-- A graded bisimulation is a cost simulation. -/
theorem IsGBisim.costSim {s₁ : S₁ → Λ → Nat → S₁ → Prop} {s₂ : S₂ → Λ → Nat → S₂ → Prop}
    {R : S₁ → S₂ → Prop} (hR : IsGBisim s₁ s₂ R) : IsCostSim s₁ s₂ R := by
  intro x y r a k x' hs
  obtain ⟨y', hy, r'⟩ := (hR x y r).1 a k x' hs
  exact ⟨k, y', Nat.le_refl _, hy, r'⟩

end GLTS

/-! ### 2b. Graded configurations of nets -/

/-- A graded configuration: a net, a grade (cost) for each transition, and a
marking. -/
structure GConf (Λ : Type) where
  N : LNet Λ
  w : N.T → Nat
  m : N.Marking

/-- Forget the grades. -/
def GConf.toConf (g : GConf Λ) : Conf Λ := ⟨g.N, g.m⟩

/-- A graded step: fire `t`, observe its label and its grade. -/
def GConf.Step (g : GConf Λ) (a : Λ) (k : Nat) (g' : GConf Λ) : Prop :=
  ∃ t, g.N.Enabled t g.m ∧ g.N.label t = a ∧ g.w t = k ∧ g' = ⟨g.N, g.w, g.N.fire t g.m⟩

/-- **Graded bisimilarity** of graded configurations. -/
def GBisimilar (g h : GConf Λ) : Prop :=
  ∃ R, IsGBisim GConf.Step GConf.Step R ∧ R g h

/-- The token-cost grading over a list of places. -/
def GConf.ofTokens (N : LNet Λ) (Ps : List N.P) (m : N.Marking) : GConf Λ :=
  ⟨N, tokenCost N Ps, m⟩

/-- The net relabelled by (label, grade). -/
def gradedNet (N : LNet Λ) (w : N.T → Nat) : LNet (Λ × Nat) :=
  ⟨N.P, N.T, N.pre, N.post, fun t => (N.label t, w t)⟩

/-- A graded configuration as a plain configuration over graded labels. -/
def GConf.graded (g : GConf Λ) : Conf (Λ × Nat) := ⟨gradedNet g.N g.w, g.m⟩

theorem GConf.graded_step (g : GConf Λ) (a : Λ) (k : Nat) (d : Conf (Λ × Nat)) :
    g.graded.Step (a, k) d ↔ ∃ g', g.Step a k g' ∧ d = g'.graded := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    simp only [GConf.graded, gradedNet, Prod.mk.injEq] at hl
    exact ⟨_, ⟨t, he, hl.1, hl.2, rfl⟩, rfl⟩
  · rintro ⟨g', ⟨t, he, hl, hk, rfl⟩, rfl⟩
    exact ⟨t, he, by simp [GConf.graded, gradedNet, hl, hk], rfl⟩

theorem GConf.toConf_step (g : GConf Λ) (a : Λ) (d : Conf Λ) :
    g.toConf.Step a d ↔ ∃ k g', g.Step a k g' ∧ d = g'.toConf := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    exact ⟨g.w t, _, ⟨t, he, hl, rfl, rfl⟩, rfl⟩
  · rintro ⟨k, g', ⟨t, he, hl, _, rfl⟩, rfl⟩
    exact ⟨t, he, hl, rfl⟩

/-- **Graded bisimilarity is plain bisimilarity over graded labels**: the
grade becomes part of what is observed. -/
theorem gbisimilar_iff_bisimilar_graded (g h : GConf Λ) :
    GBisimilar g h ↔ Bisimilar g.graded h.graded := by
  constructor
  · rintro ⟨R, hR, r⟩
    refine ⟨fun x y => ∃ g h, R g h ∧ x = g.graded ∧ y = h.graded, ?_, g, h, r, rfl, rfl⟩
    rintro x y ⟨g, h, r, rfl, rfl⟩
    refine ⟨fun ⟨a, k⟩ x' hs => ?_, fun ⟨a, k⟩ y' hs => ?_⟩
    · obtain ⟨g', hg, rfl⟩ := (g.graded_step a k x').mp hs
      obtain ⟨h', hh, r'⟩ := (hR g h r).1 a k g' hg
      exact ⟨h'.graded, (h.graded_step a k _).mpr ⟨h', hh, rfl⟩, g', h', r', rfl, rfl⟩
    · obtain ⟨h', hh, rfl⟩ := (h.graded_step a k y').mp hs
      obtain ⟨g', hg, r'⟩ := (hR g h r).2 a k h' hh
      exact ⟨g'.graded, (g.graded_step a k _).mpr ⟨g', hg, rfl⟩, g', h', r', rfl, rfl⟩
  · intro hb
    refine ⟨fun g h => Bisimilar g.graded h.graded, fun g h r => ⟨?_, ?_⟩, hb⟩
    · intro a k g' hg
      obtain ⟨d, hd, r'⟩ := (Bisimilar.isBisim _ _ r).1 (a, k) g'.graded
        ((g.graded_step a k _).mpr ⟨g', hg, rfl⟩)
      obtain ⟨h', hh, rfl⟩ := (h.graded_step a k d).mp hd
      exact ⟨h', hh, r'⟩
    · intro a k h' hh
      obtain ⟨d, hd, r'⟩ := (Bisimilar.isBisim _ _ r).2 (a, k) h'.graded
        ((h.graded_step a k _).mpr ⟨h', hh, rfl⟩)
      obtain ⟨g', hg, rfl⟩ := (g.graded_step a k d).mp hd
      exact ⟨g', hg, r'⟩

/-- `GBisimilar` is an equivalence (transported from `Bisimilar.equivalence`
along `gbisimilar_iff_bisimilar_graded`). -/
theorem GBisimilar.equivalence : Equivalence (GBisimilar (Λ := Λ)) := by
  have e := Bisimilar.equivalence (Λ := Λ × Nat)
  refine ⟨fun g => ?_, fun h => ?_, fun h₁ h₂ => ?_⟩
  · exact (gbisimilar_iff_bisimilar_graded g g).mpr (e.refl _)
  · exact (gbisimilar_iff_bisimilar_graded _ _).mpr
      (e.symm ((gbisimilar_iff_bisimilar_graded _ _).mp h))
  · exact (gbisimilar_iff_bisimilar_graded _ _).mpr
      (e.trans ((gbisimilar_iff_bisimilar_graded _ _).mp h₁)
        ((gbisimilar_iff_bisimilar_graded _ _).mp h₂))

/-- **Graded ⇒ plain**: forgetting the grades, graded-bisimilar configurations
are bisimilar. -/
theorem GBisimilar.bisimilar {g h : GConf Λ} (hb : GBisimilar g h) :
    Bisimilar g.toConf h.toConf := by
  obtain ⟨R, hR, r⟩ := hb
  refine ⟨fun x y => ∃ g h, R g h ∧ x = g.toConf ∧ y = h.toConf, ?_, g, h, r, rfl, rfl⟩
  rintro x y ⟨g, h, r, rfl, rfl⟩
  refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
  · obtain ⟨k, g', hg, rfl⟩ := (g.toConf_step a x').mp hs
    obtain ⟨h', hh, r'⟩ := (hR g h r).1 a k g' hg
    exact ⟨h'.toConf, (h.toConf_step a _).mpr ⟨k, h', hh, rfl⟩, g', h', r', rfl, rfl⟩
  · obtain ⟨k, h', hh, rfl⟩ := (h.toConf_step a y').mp hs
    obtain ⟨g', hg, r'⟩ := (hR g h r).2 a k h' hh
    exact ⟨g'.toConf, (g.toConf_step a _).mpr ⟨k, g', hg, rfl⟩, g', h', r', rfl, rfl⟩

/-- **Layer 3 link: graded canonicity.**  For nets with finitely many
transitions, graded bisimilarity is equality of the graded behaviours in the
terminal-sequence limit `Z` over graded labels `Λ × ℕ`. -/
theorem gbisimilar_iff_beh_eq {g h : GConf Λ} (hg : FinT g.N) (hh : FinT h.N) :
    GBisimilar g h ↔ g.graded.beh = h.graded.beh := by
  rw [gbisimilar_iff_bisimilar_graded]
  exact Conf.bisimilar_iff_unfoldω_eq hg hh

/-! ### 2c. Strictness: plain bisimilarity does not see token consumption -/

/-- One place, one self-loop `t` that takes the token and puts it back. -/
def loopNet : LNet Unit := ⟨Unit, Unit, fun _ _ => 1, fun _ _ => 1, fun _ => ()⟩
/-- One place, one transition with no arcs. -/
def freeNet : LNet Unit := ⟨Unit, Unit, fun _ _ => 0, fun _ _ => 0, fun _ => ()⟩

/-- The loop, graded by the tokens it takes from its place (`1` per step). -/
def gLoop : GConf Unit := GConf.ofTokens loopNet [()] fun _ => 1
/-- The arc-free transition, graded the same way (`0` per step). -/
def gFree : GConf Unit := GConf.ofTokens freeNet [()] fun _ => 0

theorem gLoop_step {a : Unit} {k : Nat} {g' : GConf Unit} (h : gLoop.Step a k g') :
    k = 1 ∧ g' = gLoop := by
  obtain ⟨t, _, _, rfl, rfl⟩ := h
  cases t
  exact ⟨rfl, rfl⟩

theorem gFree_step {a : Unit} {k : Nat} {g' : GConf Unit} (h : gFree.Step a k g') :
    k = 0 ∧ g' = gFree := by
  obtain ⟨t, _, _, rfl, rfl⟩ := h
  cases t
  exact ⟨rfl, rfl⟩

theorem gLoop_steps : gLoop.Step () 1 gLoop :=
  ⟨(), fun _ => Nat.le_refl _, rfl, rfl, (gLoop_step ⟨(), fun _ => Nat.le_refl _, rfl, rfl, rfl⟩).2.symm⟩

theorem gFree_steps : gFree.Step () 0 gFree :=
  ⟨(), fun _ => Nat.zero_le _, rfl, rfl, (gFree_step ⟨(), fun _ => Nat.zero_le _, rfl, rfl, rfl⟩).2.symm⟩

/-- **The inclusion graded ⊂ plain is strict.**  The self-loop and the arc-free
transition are bisimilar (both do `()` forever), but not graded-bisimilar at
the token-cost grading: one takes a token per step, the other none. -/
theorem gbisimilar_strict :
    Bisimilar gLoop.toConf gFree.toConf ∧ ¬ GBisimilar gLoop gFree := by
  constructor
  · refine ⟨fun x y => x = gLoop.toConf ∧ y = gFree.toConf, ?_, rfl, rfl⟩
    rintro x y ⟨rfl, rfl⟩
    refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
    · obtain ⟨k, g', hg, rfl⟩ := (gLoop.toConf_step a x').mp hs
      rw [(gLoop_step hg).2]
      exact ⟨gFree.toConf, (gFree.toConf_step a _).mpr ⟨0, gFree, gFree_steps, rfl⟩, rfl, rfl⟩
    · obtain ⟨k, g', hg, rfl⟩ := (gFree.toConf_step a y').mp hs
      rw [(gFree_step hg).2]
      exact ⟨gLoop.toConf, (gLoop.toConf_step a _).mpr ⟨1, gLoop, gLoop_steps, rfl⟩, rfl, rfl⟩
  · rintro ⟨R, hR, r⟩
    obtain ⟨y', hy, _⟩ := (hR _ _ r).1 () 1 gLoop gLoop_steps
    exact absurd (gFree_step hy).1 (by decide)

theorem gFree_cost {g : GConf Unit} {u : List (Unit × Nat)} (hu : GRun GConf.Step g u) :
    g = gFree → cost u = 0 := by
  induction hu with
  | nil => intro _; rfl
  | cons hs _ ih =>
    intro e; subst e
    obtain ⟨rfl, rfl⟩ := gFree_step hs
    rw [cost_cons, ih rfl]

/-- **Plain bisimilarity does not preserve cost bounds**: `gFree` runs at cost
`0` on every word, `gLoop` (bisimilar to it) does not. -/
theorem bisimilar_not_costBound :
    Bisimilar gLoop.toConf gFree.toConf ∧ CostBound GConf.Step gFree (fun _ => 0) ∧
      ¬ CostBound GConf.Step gLoop (fun _ => 0) := by
  refine ⟨gbisimilar_strict.1, ?_, fun h => ?_⟩
  · intro u hu
    rw [gFree_cost hu rfl]; exact Nat.le_refl _
  · have := h [((), 1)] (GRun.cons gLoop_steps (GRun.nil _))
    revert this; decide

/-! ### 2d. Graded bisimulation preserves the grades of the left context -/

theorem grun_iff_fires (g : GConf Λ) (u : List (Λ × Nat)) :
    GRun GConf.Step g u ↔
      ∃ hs m', QTT.Fires g.N g.m hs m' ∧ u = hs.map fun t => (g.N.label t, g.w t) := by
  constructor
  · intro hu
    induction hu with
    | nil x => exact ⟨[], x.m, QTT.Fires.nil _, rfl⟩
    | cons hs _ ih =>
      obtain ⟨t, he, rfl, rfl, rfl⟩ := hs
      obtain ⟨l, m', hf, rfl⟩ := ih
      exact ⟨t :: l, m', QTT.Fires.cons he hf, rfl⟩
  · rintro ⟨hs, m', hf, rfl⟩
    obtain ⟨N, w, m⟩ := g
    simp only at hf ⊢
    induction hf with
    | nil m => exact GRun.nil _
    | @cons m₁ m₂ t l he _ ih =>
      exact GRun.cons (x := ⟨N, w, m₁⟩) ⟨t, he, rfl, rfl, rfl⟩ ih

theorem cost_map (g : GConf Λ) (hs : List g.N.T) :
    cost (hs.map fun t => (g.N.label t, g.w t)) = tprod g.w hs := by
  simp [cost, tprod, List.map_map, Function.comp_def]

/-- **Graded-bisimilar configurations reach the same (label word, left-context
grade) pairs.**  For every word `v` and every `k`: some history of `g` with
labels `v` has zipper grade `fin k` iff some history of `h` does.  (Plain
bisimilarity gives this only for `v`; `gbisimilar_strict` shows the grades can
then differ.) -/
theorem GBisimilar.grades_agree {g h : GConf Λ} (hb : GBisimilar g h)
    (v : List Λ) (k : Nat) :
    (∃ hs m', QTT.Fires g.N g.m hs m' ∧ hs.map g.N.label = v ∧
        (Zipper.Left.ofList g.m hs).grade g.w = fin k) ↔
      (∃ hs m', QTT.Fires h.N h.m hs m' ∧ hs.map h.N.label = v ∧
        (Zipper.Left.ofList h.m hs).grade h.w = fin k) := by
  obtain ⟨R, hR, r⟩ := hb
  have key : ∀ x : GConf Λ,
      (∃ hs m', QTT.Fires x.N x.m hs m' ∧ hs.map x.N.label = v ∧
        (Zipper.Left.ofList x.m hs).grade x.w = fin k) ↔
      ∃ u, GRun GConf.Step x u ∧ u.map Prod.fst = v ∧ cost u = k := by
    intro x
    constructor
    · rintro ⟨hs, m', hf, hv, hk⟩
      refine ⟨_, (grun_iff_fires x _).mpr ⟨hs, m', hf, rfl⟩, ?_, ?_⟩
      · rw [← hv]; simp [List.map_map, Function.comp_def]
      · rw [Zipper.Left.grade_eq_wsum, Zipper.Left.toList_ofList] at hk
        rw [cost_map]; exact (fin.inj hk)
    · rintro ⟨u, hu, hv, hk⟩
      obtain ⟨hs, m', hf, rfl⟩ := (grun_iff_fires x u).mp hu
      refine ⟨hs, m', hf, ?_, ?_⟩
      · rw [← hv]; simp [List.map_map, Function.comp_def]
      · rw [Zipper.Left.grade_eq_wsum, Zipper.Left.toList_ofList]
        show fin (tprod x.w hs) = fin k
        rw [← cost_map, hk]
  rw [key g, key h]
  constructor
  · rintro ⟨u, hu, hv, hk⟩; exact ⟨u, (hR.grun_iff r u).mp hu, hv, hk⟩
  · rintro ⟨u, hu, hv, hk⟩; exact ⟨u, (hR.grun_iff r u).mpr hu, hv, hk⟩

end Graded
end Tense
end Pflow
