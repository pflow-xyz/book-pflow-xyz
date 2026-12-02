import PflowProofs.Tense.Net
import PflowProofs.Tense.Equalities

/-!
# Tense layer 6b: nets within nets, and nested bisimulation

Core Lean 4 only (no mathlib, no Std/Batteries).

## Nets within nets

A token can itself be a net (Valk's *object nets*; Lomazova's *nested Petri
nets*), so a place holds whole models. This is the ontology's *net of nets*,
where each node is a runnable net. Nesting has an explicit depth index:

* `Tok Λ 0 = PUnit`: depth-0 tokens are plain black tokens;
* `Tok Λ (d+1) = SConf Λ (Tok Λ d)`: a depth-`(d+1)` token is a *system net*
  whose places hold finite multisets of depth-`d` tokens (each with its own
  marking, since a depth-`d` token is a configuration).

A multiset is a `List` read up to permutation: every place condition below is
stated with `List.Perm`, so the order inside a place is never observable.

### Steps (`SConf.Step`)

The step relation is generic in the token type `K` and the tokens' own step
relation `ts`; `TStep d` ties the knot by recursion on the depth.

* **System firing** of a transition `t` (label `S.label t`). For each place `p`
  the list `S.take t p` says how many tokens `t` consumes there, one entry per
  token. An entry `none` moves the token unchanged; `some a` is a
  **synchronised** firing: the consumed token must itself make an `a`-step in
  the same move. The outputs `S.give t p` name, for each produced token, either
  the `i`-th token consumed from some place (after its synchronised step), so
  tokens can be **moved, copied or dropped**, or a fresh copy of a template
  token (`Src.new`), so tokens can be **created**.
* **Autonomous token firing**: a token in some place makes one of its own steps
  (label: the token's label), and nothing else changes.

### Deviations from Valk and Lomazova

This is a variant of object nets, and the congruence below is for this variant.

* **No horizontal synchronisation.**  Two tokens in the same place never
  synchronise with each other; the only synchronisation is vertical (a system
  transition with the token it consumes).
* **Autonomous token steps are observable**, with the token's own label.  In
  the object-net literature they are usually internal (object-autonomous)
  events of the token net.
* **Value semantics.**  A depth-`d` token is a value; moving or copying it copies
  its whole state.  There is no reference semantics (several places pointing at
  one object net, as in Valk's reference semantics).

## Nested bisimulation

`NBisim d` is defined by recursion on `d` over a coinductive core at each level:

* depth 0: black tokens are all equal (`NBisim.zero_iff`);
* depth `d+1` (`NBisimG`): there is a relation `R` such that related system
  configurations match each other's steps with equal labels, and the results
  are related by `R` **up to `TokEq (NBisim d)`**.  `TokEq ρ` means: same
  system net, and in every place the tokens correspond one-to-one (after a
  permutation) with corresponding token nets related by `ρ` (`Lift`).

`TokEq` is only the *up-to* closure.  Pairs related by `R` need not share a
system net, nor have token multisets in one-to-one correspondence.  By
`NBisim.spec`, `NBisim d` **is strong bisimilarity of the flattened depth-`d`
transition system** `TStep d`: an observational equivalence of the whole
system, not a structural, token-by-token recursive equality.  Token-wise
correspondence is what the congruence *assumes* (`NBisim.congr`), not what
`NBisim` *requires*: `NBisim.not_tokenwise` relates one copy of a dead token net
to two copies.  The structural, token-wise notion is `NEq` (same system net,
tokens matched one-to-one, recursively), and `NEq.nbisim` proves it is included
in `NBisim`. Results:

* `NBisim.spec`: at every depth, `NBisim d` is an equivalence, is itself a
  bisimulation of the depth-`d` transition system, and coincides with plain
  (flattened) bisimilarity `BisimOn (TStep d)`.
* `NEq.nbisim`, `NBisim.not_tokenwise`: structural nested equality implies
  nested bisimilarity, and the inclusion is strict.
* `NBisim.congr`, `NBisim.replace`: **nested bisimulation is a congruence for
  nesting.** Replacing token nets by nested-bisimilar ones (any number, in any
  places, up to permutation) leaves the whole system nested-bisimilar. Since a
  depth-`(d+1)` system is itself a token at depth `d+2`, this iterates to any
  depth.
* `TokEq.isBisim`: the generic engine behind both, for any token LTS and any
  token bisimulation that is an equivalence.
* `NBisim.zero_iff`, `NBisim.one_iff`: at depth 0 nested bisimilarity is
  equality of black tokens, and at depth 1 (system nets holding black tokens),
  through the embedding `ofConf`, it **coincides with `Tense.Bisimilar`**.

## Decidability scope (honest)

Bounded depth is built into the type here (`Tok Λ d`), and it does **not** give
a finite state space. `depth_bounded_not_finiteReach` is a depth-2 system whose
only token net is a depth-1 net with a single reachable state, and whose system
net has one place and one transition that copies a token; its reachable state
space is infinite (`¬ FiniteReach`). The only token net has one reachable state,
but the system level is unbounded: its place gains a token at every step. (An
unbounded depth-1 P/T net already shows that bounded depth alone is not
finite-state; the example shows it with a bounded token net.) This is consistent with what is known, and is not
claimed as new: for nested Petri nets reachability and boundedness are
undecidable (Lomazova and Schnoebelen 1999), for elementary object systems
reachability is undecidable (Köhler-Bußmeier's 2014 survey), and bisimilarity is
already undecidable for unbounded P/T nets (Jančar 1995), which are the case of
trivial token nets (depth 1 here, `NBisim.one_iff`). So no decidable fragment
can drop the bound on the number of live token-net instances.

The bound this file assumes for the finite-state lemma is therefore a **finite
global reachable state set** (`FiniteReach`), not a depth bound.
`NBisim.restrict_reach` restricts a nested bisimulation to reachable states
(analogue of `IsBisim.restrict_reach`), and `NBisim.finite_witness` gives, under
`FiniteReach` on both sides, a witness relation inside the finite set
`L₁ × L₂` (finiteness of the lists is not used: any lists covering the
reachable states will do). Bounding depth, having finitely many places,
transitions and templates at every level, *and* bounding the tokens per place
at every level (token-net instances **and** black tokens) is a sufficient
condition for `FiniteReach`; that implication is stated as a remark, not
formalized here. Computing the witness (partition refinement) is layer 7.

## Scope of the congruence

* System transitions never inspect a token net: they consume tokens by place
  and count, and route, copy or drop them by position. That parametricity is
  what makes `TokEq` a bisimulation. A system that could test token identity
  (for example an equality guard between two consumed tokens) would not be a
  congruence for replacement.
* `TokEq` relates configurations of the **same** system net. Replacing a
  template token (`Src.new`) inside the net by a bisimilar one, and gluing
  system nets along a boundary (layer 6a at the system level), are not proved
  here.

## Related work (cited, reproved here, never copied)

Nets within nets: R. Valk, *Petri nets as token objects: an introduction to
elementary object nets* (ICATPN 1998, LNCS 1420); I. A. Lomazova, *Nested Petri
nets: multi-level and recursive systems* (Fundamenta Informaticae 47, 2001).
Decidability: I. A. Lomazova and Ph. Schnoebelen, *Some decidability results for
nested Petri nets* (PSI 1999, LNCS 1755); M. Köhler-Bußmeier, *A survey on
decidability results for elementary object systems* (Fundamenta Informaticae
130, 2014); P. Jančar, *Undecidability of bisimilarity for Petri nets and some
related problems* (TCS 148, 1995). Resource bisimilarity for nested nets
(Bashkin, Lomazova, Jančar) is a congruence for adding tokens, not for
replacing a token net.

The congruence proved here (`NBisim.congr`) is, as far as the project's
prior-work survey found, not stated in the object-net literature. The nearest
technique is Leifer and Milner's derivation of bisimulation congruences by
relative pushouts (*Deriving bisimulation congruences for reactive systems*,
CONCUR 2000; Milner, *Pure bigraphs*, Cambridge TR-614), where nesting is a
place graph and bisimilarity is a congruence for all contexts. Here the
argument is direct instead: the context is a system net that cannot inspect its
tokens, so token-wise bisimilarity lifted to multisets (`Lift`) is itself a
bisimulation (`TokEq.isBisim`). The "bisimulation up to" format of `NBisimG` is
Milner's and Sangiorgi's.
-/

namespace Pflow
namespace Tense
namespace Nesting

/-! ## Relational lists and multisets -/

section Lists

variable {α β : Type _}

/-- Relational zip: `Pair R l l'` holds when `l` and `l'` have the same length
and are related position by position. -/
inductive Pair (R : α → β → Prop) : List α → List β → Prop
  | nil : Pair R [] []
  | cons {a b l l'} : R a b → Pair R l l' → Pair R (a :: l) (b :: l')

theorem Pair.refl {R : α → α → Prop} (hr : ∀ x, R x x) : ∀ l, Pair R l l
  | [] => .nil
  | x :: l => .cons (hr x) (Pair.refl hr l)

theorem Pair.flip {R : α → β → Prop} {l l'} (h : Pair R l l') :
    Pair (fun y x => R x y) l' l := by
  induction h with
  | nil => exact .nil
  | cons r _ ih => exact .cons r ih

theorem Pair.mono {R S : α → β → Prop} (hRS : ∀ x y, R x y → S x y) {l l'}
    (h : Pair R l l') : Pair S l l' := by
  induction h with
  | nil => exact .nil
  | cons r _ ih => exact .cons (hRS _ _ r) ih

theorem Pair.append {R : α → β → Prop} {a a' b b'} (h₁ : Pair R a a')
    (h₂ : Pair R b b') : Pair R (a ++ b) (a' ++ b') := by
  induction h₁ with
  | nil => exact h₂
  | cons r _ ih => exact .cons r ih

theorem Pair.append_inv {R : α → β → Prop} :
    ∀ {a b : List α} {k : List β}, Pair R (a ++ b) k →
      ∃ a' b', k = a' ++ b' ∧ Pair R a a' ∧ Pair R b b'
  | [], _, k, h => ⟨[], k, rfl, .nil, h⟩
  | x :: a, b, k, h => by
    cases h with
    | cons r h =>
      obtain ⟨a', b', rfl, h₁, h₂⟩ := Pair.append_inv (a := a) h
      exact ⟨_ :: a', b', rfl, .cons r h₁, h₂⟩

theorem Pair.getElem? {R : α → β → Prop} {l l'} (h : Pair R l l') :
    ∀ {i : Nat} {x}, l[i]? = some x → ∃ y, l'[i]? = some y ∧ R x y := by
  induction h with
  | nil => intro i x hx; simp at hx
  | cons r _ ih =>
    intro i x hx
    cases i with
    | zero =>
      simp only [List.getElem?_cons_zero, Option.some.injEq] at hx
      subst hx
      exact ⟨_, rfl, r⟩
    | succ i =>
      simp only [List.getElem?_cons_succ] at hx ⊢
      exact ih hx

/-- A related pair can follow a permutation of its left list. -/
theorem Pair.perm {R : α → β → Prop} {k j : List α} (hp : k.Perm j) :
    ∀ {k'}, Pair R k k' → ∃ j', k'.Perm j' ∧ Pair R j j' := by
  induction hp with
  | nil => intro k' h; cases h; exact ⟨[], .nil, .nil⟩
  | cons x _ ih =>
    intro k' h
    cases h with
    | cons r h =>
      obtain ⟨j', hj, hp⟩ := ih h
      exact ⟨_, .cons _ hj, .cons r hp⟩
  | swap x y l =>
    intro k' h
    cases h with
    | cons r₁ h =>
      cases h with
      | cons r₂ h => exact ⟨_, .swap _ _ _, .cons r₂ (.cons r₁ h)⟩
  | trans _ _ ih₁ ih₂ =>
    intro k' h
    obtain ⟨j₁, hj₁, h₁⟩ := ih₁ h
    obtain ⟨j₂, hj₂, h₂⟩ := ih₂ h₁
    exact ⟨j₂, hj₁.trans hj₂, h₂⟩

/-- **Multiset lifting** of a token relation: the two lists correspond one to
one, after a permutation, with corresponding elements related by `R`. -/
def Lift (R : α → α → Prop) (l l' : List α) : Prop :=
  ∃ k, Pair R l k ∧ k.Perm l'

theorem Lift.refl {R : α → α → Prop} (hr : ∀ x, R x x) (l : List α) : Lift R l l :=
  ⟨l, Pair.refl hr l, .refl l⟩

theorem Lift.of_perm {R : α → α → Prop} (hr : ∀ x, R x x) {l l' : List α}
    (h : l.Perm l') : Lift R l l' :=
  ⟨l, Pair.refl hr l, h⟩

theorem Lift.perm_left {R : α → α → Prop} {l₀ l l' : List α} (h₀ : l₀.Perm l)
    (h : Lift R l l') : Lift R l₀ l' := by
  obtain ⟨k, hp, hk⟩ := h
  obtain ⟨j, hj, hp'⟩ := Pair.perm h₀.symm hp
  exact ⟨j, hp', hj.symm.trans hk⟩

theorem Lift.perm_right {R : α → α → Prop} {l l' l₁ : List α} (h : Lift R l l')
    (h₁ : l'.Perm l₁) : Lift R l l₁ := by
  obtain ⟨k, hp, hk⟩ := h
  exact ⟨k, hp, hk.trans h₁⟩

theorem Lift.symm {R : α → α → Prop} (hs : ∀ x y, R x y → R y x) {l l' : List α}
    (h : Lift R l l') : Lift R l' l := by
  obtain ⟨k, hp, hk⟩ := h
  obtain ⟨j, hj, hp'⟩ := Pair.perm hk (Pair.mono (fun _ _ r => hs _ _ r) hp.flip)
  exact ⟨j, hp', hj.symm⟩

theorem Lift.add {R : α → α → Prop} {ys ys' rest rest' : List α} (hy : Pair R ys ys')
    (h : Lift R rest rest') : Lift R (ys ++ rest) (ys' ++ rest') := by
  obtain ⟨k, hp, hk⟩ := h
  exact ⟨ys' ++ k, hy.append hp, hk.append_left _⟩

/-- **Taking tokens out of a lifted multiset.** If `l` splits as `xs ++ rest`
(up to permutation), the related multiset `l'` splits the same way, with `xs`
matched position by position. -/
theorem Lift.split {R : α → α → Prop} {l l' xs rest : List α} (h : Lift R l l')
    (hl : l.Perm (xs ++ rest)) :
    ∃ xs' rest', l'.Perm (xs' ++ rest') ∧ Pair R xs xs' ∧ Lift R rest rest' := by
  obtain ⟨k, hp, hk⟩ := h
  obtain ⟨j, hj, hp'⟩ := Pair.perm hl hp
  obtain ⟨xs', rest', rfl, h₁, h₂⟩ := Pair.append_inv hp'
  exact ⟨xs', rest', hk.symm.trans hj, h₁, rest', h₂, .refl _⟩

end Lists

/-! ## Bisimulation on an arbitrary labelled transition system -/

section LTS

variable {α : Type _} {Λ : Type}

/-- `R` is a strong bisimulation of the LTS `st`. -/
def IsBisimOn (st : α → Λ → α → Prop) (R : α → α → Prop) : Prop :=
  ∀ c d, R c d →
    (∀ a c', st c a c' → ∃ d', st d a d' ∧ R c' d') ∧
    (∀ a d', st d a d' → ∃ c', st c a c' ∧ R c' d')

/-- Strong bisimilarity of the LTS `st` (the greatest bisimulation). -/
def BisimOn (st : α → Λ → α → Prop) (c d : α) : Prop := ∃ R, IsBisimOn st R ∧ R c d

variable {st : α → Λ → α → Prop}

theorem BisimOn.refl (c : α) : BisimOn st c c :=
  ⟨Eq, fun x y h => by
    subst h
    exact ⟨fun a x' hs => ⟨x', hs, rfl⟩, fun a y' hs => ⟨y', hs, rfl⟩⟩, rfl⟩

theorem BisimOn.symm {c d : α} : BisimOn st c d → BisimOn st d c := by
  rintro ⟨R, hR, h⟩
  refine ⟨fun x y => R y x, fun x y hxy => ?_, h⟩
  obtain ⟨f, b⟩ := hR y x hxy
  exact ⟨fun a x' hs => b a x' hs, fun a y' hs => f a y' hs⟩

theorem BisimOn.trans {c d e : α} : BisimOn st c d → BisimOn st d e → BisimOn st c e := by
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

theorem BisimOn.equivalence : Equivalence (BisimOn st) :=
  ⟨BisimOn.refl, BisimOn.symm, BisimOn.trans⟩

theorem BisimOn.isBisim : IsBisimOn st (BisimOn st) := by
  intro c d ⟨R, hR, h⟩
  obtain ⟨f, b⟩ := hR c d h
  exact ⟨fun a c' hs => by
          obtain ⟨d', hd, r⟩ := f a c' hs
          exact ⟨d', hd, R, hR, r⟩,
        fun a d' hs => by
          obtain ⟨c', hc, r⟩ := b a d' hs
          exact ⟨c', hc, R, hR, r⟩⟩

/-- `Tense.Bisimilar` is `BisimOn` for the step relation of configurations. -/
theorem bisimilar_iff_bisimOn {c d : Conf Λ} : Bisimilar c d ↔ BisimOn Conf.Step c d :=
  Iff.rfl

/-! ### Bisimulation up to an equality `E` -/

/-- `R` composed on both sides with `E`. -/
def Up (E R : α → α → Prop) (x y : α) : Prop := ∃ x₀ y₀, E x x₀ ∧ R x₀ y₀ ∧ E y₀ y

/-- `R` is a bisimulation **up to `E`**: matched results need only be related by
`E ; R ; E`. -/
def IsBisimUpTo (st : α → Λ → α → Prop) (E R : α → α → Prop) : Prop :=
  ∀ c d, R c d →
    (∀ a c', st c a c' → ∃ d', st d a d' ∧ Up E R c' d') ∧
    (∀ a d', st d a d' → ∃ c', st c a c' ∧ Up E R c' d')

/-- **Soundness of bisimulation up to `E`**, when `E` is contained in
bisimilarity. -/
theorem IsBisimUpTo.sound {E R : α → α → Prop} (hE : ∀ x y, E x y → BisimOn st x y)
    (hR : IsBisimUpTo st E R) {c d : α} (h : R c d) : BisimOn st c d := by
  refine ⟨fun x y => ∃ x₀ y₀, BisimOn st x x₀ ∧ R x₀ y₀ ∧ BisimOn st y₀ y, ?_,
    c, d, .refl c, h, .refl d⟩
  rintro x y ⟨x₀, y₀, hx, r, hy⟩
  obtain ⟨f, b⟩ := hR x₀ y₀ r
  refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
  · obtain ⟨x₀', hs₀, hx'⟩ := (BisimOn.isBisim x x₀ hx).1 a x' hs
    obtain ⟨y₀', hs₁, x₁, y₁, e₁, r₁, e₂⟩ := f a x₀' hs₀
    obtain ⟨y', hs₂, hy'⟩ := (BisimOn.isBisim y₀ y hy).1 a y₀' hs₁
    exact ⟨y', hs₂, x₁, y₁, hx'.trans (hE _ _ e₁), r₁, (hE _ _ e₂).trans hy'⟩
  · obtain ⟨y₀', hs₀, hy'⟩ := (BisimOn.isBisim y₀ y hy).2 a y' hs
    obtain ⟨x₀', hs₁, x₁, y₁, e₁, r₁, e₂⟩ := b a y₀' hs₀
    obtain ⟨x', hs₂, hx'⟩ := (BisimOn.isBisim x x₀ hx).2 a x₀' hs₁
    exact ⟨x', hs₂, x₁, y₁, hx'.trans (hE _ _ e₁), r₁, (hE _ _ e₂).trans hy'⟩

/-! ### Reachability -/

/-- Reachability in finitely many steps of `st`. -/
inductive ReachOn (st : α → Λ → α → Prop) (c₀ : α) : α → Prop
  | refl : ReachOn st c₀ c₀
  | step {c d : α} {a : Λ} : ReachOn st c₀ c → st c a d → ReachOn st c₀ d

/-- Restricting a bisimulation to the pairs reachable from `c₀`, `d₀` keeps it
a bisimulation. -/
theorem IsBisimOn.restrict_reach {R : α → α → Prop} (hR : IsBisimOn st R) (c₀ d₀ : α) :
    IsBisimOn st (fun c d => R c d ∧ ReachOn st c₀ c ∧ ReachOn st d₀ d) := by
  rintro c d ⟨r, hc, hd⟩
  obtain ⟨f, b⟩ := hR c d r
  refine ⟨fun a c' hs => ?_, fun a d' hs => ?_⟩
  · obtain ⟨d', hd', r'⟩ := f a c' hs
    exact ⟨d', hd', r', .step hc hs, .step hd hd'⟩
  · obtain ⟨c', hc', r'⟩ := b a d' hs
    exact ⟨c', hc', r', .step hc hc', .step hd hs⟩

/-- A finite global reachable state set: every state reachable from `c₀` is in
one finite list. -/
def FiniteReach (st : α → Λ → α → Prop) (c₀ : α) : Prop :=
  ∃ L : List α, ∀ c, ReachOn st c₀ c → c ∈ L

end LTS

/-! ## System nets whose tokens are nets -/

/-- Where a produced token comes from: the `i`-th token consumed from place `p`
(after its synchronised step, if any), or a fresh copy of a template token. -/
inductive Src (P : Type) (K : Type 1) : Type 1
  | tok (p : P) (i : Nat)
  | new (k : K)

/-- A system net over the token type `K`. -/
structure SNet (Λ : Type) (K : Type 1) : Type 1 where
  P : Type
  T : Type
  /-- One entry per token consumed from the place: `none` moves it unchanged,
  `some a` makes it fire an `a`-step synchronously. -/
  take : T → P → List (Option Λ)
  /-- One entry per token produced in the place. -/
  give : T → P → List (Src P K)
  label : T → Λ

/-- A system configuration: a system net and, in each place, a finite multiset
(a list up to permutation) of tokens. -/
structure SConf (Λ : Type) (K : Type 1) : Type 1 where
  S : SNet Λ K
  m : S.P → List K

section Generic

variable {Λ : Type} {K : Type 1}

/-- The consumed tokens `xs` become `ys`: unchanged at `none`, by a
synchronised token step at `some a`. -/
inductive Moves (ts : K → Λ → K → Prop) : List (Option Λ) → List K → List K → Prop
  | nil : Moves ts [] [] []
  | stay {s xs ys} (x : K) : Moves ts s xs ys → Moves ts (none :: s) (x :: xs) (x :: ys)
  | sync {s xs ys} {x y : K} {a : Λ} :
      ts x a y → Moves ts s xs ys → Moves ts (some a :: s) (x :: xs) (y :: ys)

/-- How an output source resolves, given the moved consumed tokens `ys`. -/
def Resolve {P : Type} (ys : P → List K) : Src P K → K → Prop
  | .tok p i, y => (ys p)[i]? = some y
  | .new k, y => y = k

/-- One step of a system configuration, given the tokens' own step relation. -/
inductive SConf.Step (ts : K → Λ → K → Prop) : SConf Λ K → Λ → SConf Λ K → Prop
  /-- System firing of `t` (with synchronised token steps where `take` says so). -/
  | fire (c : SConf Λ K) (m' : c.S.P → List K) (t : c.S.T)
      (xs ys outs rest : c.S.P → List K) :
      (∀ p, (c.m p).Perm (xs p ++ rest p)) →
      (∀ p, Moves ts (c.S.take t p) (xs p) (ys p)) →
      (∀ p, Pair (Resolve ys) (c.S.give t p) (outs p)) →
      (∀ p, (m' p).Perm (outs p ++ rest p)) →
      SConf.Step ts c (c.S.label t) ⟨c.S, m'⟩
  /-- Autonomous firing of the token `x` in place `p`. -/
  | auto (c : SConf Λ K) (m' : c.S.P → List K) (p : c.S.P) (x y : K) (rest : List K)
      (a : Λ) :
      (c.m p).Perm (x :: rest) → ts x a y → (m' p).Perm (y :: rest) →
      (∀ q, q ≠ p → m' q = c.m q) →
      SConf.Step ts c a ⟨c.S, m'⟩

/-- Same system net, and in every place the token multisets correspond up to
`ρ` (one to one, after a permutation). -/
def TokEq (ρ : K → K → Prop) (c d : SConf Λ K) : Prop :=
  ∃ (S : SNet Λ K) (m n : S.P → List K), c = ⟨S, m⟩ ∧ d = ⟨S, n⟩ ∧
    ∀ p, Lift ρ (m p) (n p)

theorem TokEq.refl {ρ : K → K → Prop} (hr : ∀ x, ρ x x) (c : SConf Λ K) : TokEq ρ c c :=
  ⟨c.S, c.m, c.m, rfl, rfl, fun _ => Lift.refl hr _⟩

theorem TokEq.symm {ρ : K → K → Prop} (hs : ∀ x y, ρ x y → ρ y x) {c d : SConf Λ K}
    (h : TokEq ρ c d) : TokEq ρ d c := by
  obtain ⟨S, m, n, rfl, rfl, h⟩ := h
  exact ⟨S, n, m, rfl, rfl, fun p => (h p).symm hs⟩

variable {ts : K → Λ → K → Prop} {ρ : K → K → Prop}

theorem Moves.transfer (hρ : IsBisimOn ts ρ) {s xs ys} (h : Moves ts s xs ys) :
    ∀ {xs'}, Pair ρ xs xs' → ∃ ys', Moves ts s xs' ys' ∧ Pair ρ ys ys' := by
  induction h with
  | nil => intro xs' hp; cases hp; exact ⟨[], .nil, .nil⟩
  | stay x _ ih =>
    intro xs' hp
    cases hp with
    | cons r hp =>
      obtain ⟨ys', hm, hp'⟩ := ih hp
      exact ⟨_, .stay _ hm, .cons r hp'⟩
  | sync hxy _ ih =>
    intro xs' hp
    cases hp with
    | cons r hp =>
      obtain ⟨ys', hm, hp'⟩ := ih hp
      obtain ⟨y', hy', r'⟩ := (hρ _ _ r).1 _ _ hxy
      exact ⟨_, .sync hy' hm, .cons r' hp'⟩

theorem Resolve.transfer {P : Type} (hr : ∀ x, ρ x x) {ys ys' : P → List K}
    (hy : ∀ q, Pair ρ (ys q) (ys' q)) {g : List (Src P K)} {outs : List K}
    (h : Pair (Resolve ys) g outs) :
    ∃ outs', Pair (Resolve ys') g outs' ∧ Pair ρ outs outs' := by
  induction h with
  | nil => exact ⟨[], .nil, .nil⟩
  | @cons s y _ _ r _ ih =>
    obtain ⟨outs', h₁, h₂⟩ := ih
    cases s with
    | tok q i =>
      obtain ⟨y', hy', r'⟩ := (hy q).getElem? r
      exact ⟨y' :: outs', .cons hy' h₁, .cons r' h₂⟩
    | new k =>
      cases (r : y = k)
      exact ⟨y :: outs', .cons (rfl : Resolve ys' (.new y) y) h₁, .cons (hr y) h₂⟩

/-- **The congruence engine, forward half.** If `ρ` is a reflexive bisimulation
of the tokens, a step of a system configuration is matched, with the same label,
by any configuration of the same system net whose tokens correspond up to `ρ`,
and the results again correspond up to `ρ`. -/
theorem TokEq.step_fwd (hρ : IsBisimOn ts ρ) (hr : ∀ x, ρ x x) {c d c' : SConf Λ K}
    {a : Λ} (h : TokEq ρ c d) (hs : SConf.Step ts c a c') :
    ∃ d', SConf.Step ts d a d' ∧ TokEq ρ c' d' := by
  obtain ⟨S, m, n, rfl, rfl, hmn⟩ := h
  cases hs with
  | fire m' t xs ys outs rest hx hy ho hm' =>
    have h1 : ∀ p, ∃ q : List K × List K × List K,
        (n p).Perm (q.1 ++ q.2.1) ∧ Lift ρ (rest p) q.2.1 ∧
        Moves ts (S.take t p) q.1 q.2.2 ∧ Pair ρ (ys p) q.2.2 := by
      intro p
      obtain ⟨xs', rest', hn, hp, hl⟩ := (hmn p).split (hx p)
      obtain ⟨ys', hmv, hpy⟩ := Moves.transfer hρ (hy p) hp
      exact ⟨(xs', rest', ys'), hn, hl, hmv, hpy⟩
    obtain ⟨f, hf⟩ := Classical.axiomOfChoice h1
    have h2 : ∀ p, ∃ o, Pair (Resolve fun q => (f q).2.2) (S.give t p) o ∧
        Pair ρ (outs p) o :=
      fun p => Resolve.transfer hr (fun q => (hf q).2.2.2) (ho p)
    obtain ⟨g, hg⟩ := Classical.axiomOfChoice h2
    refine ⟨⟨S, fun p => g p ++ (f p).2.1⟩,
      SConf.Step.fire ⟨S, n⟩ _ t (fun p => (f p).1) (fun p => (f p).2.2) g
        (fun p => (f p).2.1) (fun p => (hf p).1) (fun p => (hf p).2.2.1)
        (fun p => (hg p).1) (fun p => .refl _),
      S, m', _, rfl, rfl, fun p => ?_⟩
    exact Lift.perm_left (hm' p) (Lift.add (hg p).2 (hf p).2.1)
  | auto m' p x y rest b hx hxy hm' hq =>
    obtain ⟨xs', rest', hn, hp, hl⟩ := (hmn p).split (xs := [x]) hx
    cases hp with
    | cons r hp =>
      cases hp
      obtain ⟨y', hy', r'⟩ := (hρ _ _ r).1 _ _ hxy
      have := Classical.propDecidable
      let n' : S.P → List K := fun q => if q = p then y' :: rest' else n q
      refine ⟨⟨S, n'⟩, SConf.Step.auto ⟨S, n⟩ n' p _ y' rest' _ hn hy'
        (by simp [n']) (fun q hq => by simp [n', hq]), S, m', n', rfl, rfl, fun q => ?_⟩
      by_cases hqp : q = p
      · subst hqp
        exact Lift.perm_left hm' (by simpa [n'] using Lift.add (.cons r' .nil) hl)
      · rw [hq q hqp]
        simpa [n', hqp] using hmn q

/-- **`TokEq ρ` is a bisimulation** of system configurations, for any token
bisimulation `ρ` that is an equivalence. -/
theorem TokEq.isBisim (hρ : IsBisimOn ts ρ) (he : Equivalence ρ) :
    IsBisimOn (SConf.Step ts) (TokEq (Λ := Λ) ρ) := by
  intro c d h
  refine ⟨fun a c' hs => TokEq.step_fwd hρ he.refl h hs, fun a d' hs => ?_⟩
  obtain ⟨c', hc, h'⟩ := TokEq.step_fwd hρ he.refl (h.symm fun _ _ => he.symm) hs
  exact ⟨c', hc, h'.symm fun _ _ => he.symm⟩

/-- Nested bisimilarity one level up from the token equality `ρ`: some relation
that matches system steps, with results related up to `TokEq ρ`. -/
def NBisimG (ts : K → Λ → K → Prop) (ρ : K → K → Prop) (c d : SConf Λ K) : Prop :=
  ∃ R, IsBisimUpTo (SConf.Step ts) (TokEq ρ) R ∧ R c d

/-- One level of nesting: if `ρ` is a token bisimulation and an equivalence,
`NBisimG ts ρ` is exactly bisimilarity of the system configurations. -/
theorem nbisimG_iff (hρ : IsBisimOn ts ρ) (he : Equivalence ρ) {c d : SConf Λ K} :
    NBisimG ts ρ c d ↔ BisimOn (SConf.Step ts) c d := by
  constructor
  · rintro ⟨R, hR, h⟩
    exact hR.sound (fun x y e => ⟨_, TokEq.isBisim hρ he, e⟩) h
  · intro h
    refine ⟨BisimOn (SConf.Step ts), fun x y hxy => ?_, h⟩
    obtain ⟨f, b⟩ := BisimOn.isBisim x y hxy
    refine ⟨fun a x' hs => ?_, fun a y' hs => ?_⟩
    · obtain ⟨y', hy, r⟩ := f a x' hs
      exact ⟨y', hy, x', y', TokEq.refl he.refl _, r, TokEq.refl he.refl _⟩
    · obtain ⟨x', hx, r⟩ := b a y' hs
      exact ⟨x', hx, x', y', TokEq.refl he.refl _, r, TokEq.refl he.refl _⟩

end Generic

/-! ## Depth-indexed nesting -/

/-- Depth-`d` tokens: black tokens at depth 0, and at depth `d+1` system
configurations whose places hold depth-`d` tokens. -/
def Tok (Λ : Type) : Nat → Type 1
  | 0 => PUnit
  | d + 1 => SConf Λ (Tok Λ d)

variable {Λ : Type}

/-- The steps of a depth-`d` token: black tokens never step. -/
def TStep : (d : Nat) → Tok Λ d → Λ → Tok Λ d → Prop
  | 0 => fun _ _ _ => False
  | d + 1 => SConf.Step (TStep d)

/-- **Nested bisimilarity at depth `d`**, by recursion on `d` over a coinductive
core at each level: black tokens are all equal, and at depth `d+1` system steps
are matched with results related *up to* `TokEq (NBisim d)` (depth-`d` nested
bisimilarity of the token nets in corresponding places).  By `NBisim.spec` this
is strong bisimilarity of the flattened depth-`d` steps; it does not require
token-wise correspondence (`NBisim.not_tokenwise`). -/
def NBisim : (d : Nat) → Tok Λ d → Tok Λ d → Prop
  | 0 => fun _ _ => True
  | d + 1 => NBisimG (TStep d) (NBisim d)

theorem NBisim.succ_def (d : Nat) (x y : Tok Λ (d + 1)) :
    NBisim (d + 1) x y = NBisimG (TStep d) (NBisim d) x y := rfl

/-- **Nested bisimilarity at every depth**: an equivalence, a bisimulation of the
depth-`d` steps, and equal to plain bisimilarity of those steps. -/
theorem NBisim.spec : ∀ d : Nat,
    Equivalence (NBisim (Λ := Λ) d) ∧ IsBisimOn (TStep d) (NBisim (Λ := Λ) d) ∧
      ∀ x y : Tok Λ d, NBisim d x y ↔ BisimOn (TStep d) x y
  | 0 => by
    refine ⟨⟨fun _ => trivial, fun _ => trivial, fun _ _ => trivial⟩,
      fun _ _ _ => ⟨fun _ _ h => (h : False).elim, fun _ _ h => (h : False).elim⟩,
      fun x y => ⟨fun _ => ⟨fun _ _ => True,
        fun _ _ _ => ⟨fun _ _ h => (h : False).elim, fun _ _ h => (h : False).elim⟩,
        trivial⟩, fun _ => trivial⟩⟩
  | d + 1 => by
    obtain ⟨he, hb, _⟩ := NBisim.spec d
    have key : ∀ x y : Tok Λ (d + 1), NBisim (d + 1) x y ↔ BisimOn (TStep (d + 1)) x y :=
      fun x y => nbisimG_iff hb he
    refine ⟨⟨fun x => (key x x).mpr (.refl x),
      fun h => (key _ _).mpr ((key _ _).mp h).symm,
      fun h₁ h₂ => (key _ _).mpr (((key _ _).mp h₁).trans ((key _ _).mp h₂))⟩,
      ?_, key⟩
    intro x y h
    obtain ⟨f, b⟩ := BisimOn.isBisim x y ((key x y).mp h)
    exact ⟨fun a x' hs => by
            obtain ⟨y', hy, r⟩ := f a x' hs
            exact ⟨y', hy, (key _ _).mpr r⟩,
          fun a y' hs => by
            obtain ⟨x', hx, r⟩ := b a y' hs
            exact ⟨x', hx, (key _ _).mpr r⟩⟩

/-- Nested bisimilarity is an equivalence at every depth. -/
theorem NBisim.equivalence (d : Nat) : Equivalence (NBisim (Λ := Λ) d) :=
  (NBisim.spec d).1

/-- Nested bisimilarity is itself a bisimulation of the depth-`d` steps. -/
theorem NBisim.isBisim (d : Nat) : IsBisimOn (TStep d) (NBisim (Λ := Λ) d) :=
  (NBisim.spec d).2.1

/-- Nested bisimilarity is plain bisimilarity of the flattened depth-`d` steps:
the recursion through the token nets is canonical. -/
theorem NBisim.iff_bisimOn {d : Nat} {x y : Tok Λ d} :
    NBisim d x y ↔ BisimOn (TStep d) x y :=
  (NBisim.spec d).2.2 x y

/-- At depth 0 (black tokens) nested bisimilarity is equality. -/
theorem NBisim.zero_iff (x y : Tok Λ 0) : NBisim 0 x y ↔ x = y :=
  ⟨fun _ => rfl, fun _ => trivial⟩

/-! ## Congruence for nesting -/

/-- **Nested bisimulation is a congruence for nesting.** Two configurations of
the same system net whose places hold token nets that correspond one to one,
up to permutation, with corresponding token nets nested-bisimilar at depth `d`,
are nested-bisimilar at depth `d+1`. -/
theorem NBisim.congr {d : Nat} (S : SNet Λ (Tok Λ d)) {m n : S.P → List (Tok Λ d)}
    (h : ∀ p, Lift (NBisim d) (m p) (n p)) :
    NBisim (d + 1) (⟨S, m⟩ : SConf Λ (Tok Λ d)) ⟨S, n⟩ := by
  obtain ⟨he, hb, _⟩ := NBisim.spec (Λ := Λ) d
  exact (nbisimG_iff hb he).mpr ⟨_, TokEq.isBisim hb he, S, m, n, rfl, rfl, h⟩

/-- **Replacing one token net** in place `p` by a nested-bisimilar one leaves
the whole system nested-bisimilar. -/
theorem NBisim.replace {d : Nat} (S : SNet Λ (Tok Λ d)) {m n : S.P → List (Tok Λ d)}
    (p : S.P) {x y : Tok Λ d} {rest : List (Tok Λ d)}
    (hm : (m p).Perm (x :: rest)) (hn : (n p).Perm (y :: rest))
    (hq : ∀ q, q ≠ p → n q = m q) (hxy : NBisim d x y) :
    NBisim (d + 1) (⟨S, m⟩ : SConf Λ (Tok Λ d)) ⟨S, n⟩ := by
  have he := NBisim.equivalence (Λ := Λ) d
  refine NBisim.congr S fun q => ?_
  have := Classical.propDecidable (q = p)
  by_cases hqp : q = p
  · subst hqp
    exact Lift.perm_right (Lift.perm_left hm
      (Lift.add (.cons hxy .nil) (Lift.refl he.refl rest))) hn.symm
  · rw [hq q hqp]
    exact Lift.refl he.refl _

/-! ## Depth 1 is the plain theory: black-token system nets are `Tense` nets -/

/-- The black token. -/
def blk : Tok Λ 0 := PUnit.unit

theorem tok0_list_eq : ∀ l l' : List (Tok Λ 0), l.length = l'.length → l = l'
  | [], [], _ => rfl
  | [], _ :: _, h => by simp at h
  | _ :: _, [], h => by simp at h
  | x :: l, y :: l', h => by
    cases x; cases y
    rw [tok0_list_eq l l' (Nat.succ.inj h)]

/-- A `Tense` net as a system net over black tokens: `pre` black tokens are
consumed (unsynchronised) and `post` fresh black tokens produced. -/
def ofLNet (N : LNet Λ) : SNet Λ (Tok Λ 0) where
  P := N.P
  T := N.T
  take := fun t p => List.replicate (N.pre t p) none
  give := fun t p => List.replicate (N.post t p) (.new blk)
  label := N.label

/-- A `Tense` configuration as a depth-1 token: `m p` black tokens in place `p`. -/
def ofConf (c : Conf Λ) : Tok Λ 1 :=
  (⟨ofLNet c.N, fun p => List.replicate (c.m p) blk⟩ : SConf Λ (Tok Λ 0))

theorem moves_replicate_none {ts : Tok Λ 0 → Λ → Tok Λ 0 → Prop} :
    ∀ {n : Nat} {xs ys : List (Tok Λ 0)}, Moves ts (List.replicate n none) xs ys →
      ys = xs ∧ xs.length = n
  | 0, _, _, h => by cases h; exact ⟨rfl, rfl⟩
  | n + 1, _, _, h => by
    cases h with
    | stay x h =>
      obtain ⟨rfl, hl⟩ := moves_replicate_none h
      exact ⟨rfl, by simp [hl]⟩

theorem moves_replicate_stay {ts : Tok Λ 0 → Λ → Tok Λ 0 → Prop} :
    ∀ n : Nat, Moves ts (List.replicate n none) (List.replicate n blk) (List.replicate n blk)
  | 0 => .nil
  | n + 1 => .stay _ (moves_replicate_stay n)

theorem pair_replicate_new {P : Type} {ys : P → List (Tok Λ 0)} :
    ∀ {n : Nat} {outs : List (Tok Λ 0)},
      Pair (Resolve ys) (List.replicate n (.new blk)) outs → outs.length = n
  | 0, _, h => by cases h; rfl
  | n + 1, _, h => by
    cases h with
    | cons _ h => simp [pair_replicate_new h]

theorem pair_replicate_new' {P : Type} {ys : P → List (Tok Λ 0)} :
    ∀ n : Nat, Pair (Resolve ys) (List.replicate n (.new blk)) (List.replicate n blk)
  | 0 => .nil
  | n + 1 => .cons (rfl : Resolve ys (.new blk) blk) (pair_replicate_new' n)

/-- **The steps of an embedded `Tense` configuration are exactly the embedded
`Tense` steps.** -/
theorem ofConf_step {c : Conf Λ} {a : Λ} {e : Tok Λ 1} :
    TStep 1 (ofConf c) a e ↔ ∃ c', c.Step a c' ∧ e = ofConf c' := by
  constructor
  · intro hs
    cases hs with
    | fire m' t xs ys outs rest hx hy ho hm' =>
      have hl : ∀ p, (xs p).length = c.N.pre t p := fun p => (moves_replicate_none (hy p)).2
      have hx' : ∀ p, c.m p = c.N.pre t p + (rest p).length := fun p => by
        have h0 : (List.replicate (c.m p) blk).Perm (xs p ++ rest p) := hx p
        have := h0.length_eq
        simp only [List.length_replicate, List.length_append] at this
        have h2 := hl p
        omega
      have he : c.N.Enabled t c.m := fun p => by rw [hx' p]; exact Nat.le_add_right _ _
      refine ⟨⟨c.N, c.N.fire t c.m⟩, ⟨t, he, rfl, rfl⟩, ?_⟩
      have hm : m' = fun p => List.replicate (c.N.fire t c.m p) blk := by
        funext p
        apply tok0_list_eq
        have h1 := (hm' p).length_eq
        have h2 := pair_replicate_new (ho p)
        simp only [List.length_append] at h1
        simp only [List.length_replicate, LNet.fire]
        rw [h1, h2, hx' p]
        show c.N.post t p + (rest p).length = _
        omega
      subst hm
      rfl
    | auto m' p x y rest b _ hxy _ _ => exact (hxy : False).elim
  · rintro ⟨c', ⟨t, he, rfl, rfl⟩, rfl⟩
    refine SConf.Step.fire (ts := TStep 0) (ofConf c) _ t
      (fun p => List.replicate (c.N.pre t p) blk) (fun p => List.replicate (c.N.pre t p) blk)
      (fun p => List.replicate (c.N.post t p) blk)
      (fun p => List.replicate (c.m p - c.N.pre t p) blk)
      (fun p => .of_eq (tok0_list_eq _ _ ?_)) (fun p => moves_replicate_stay _)
      (fun p => pair_replicate_new' _) (fun p => .of_eq (tok0_list_eq _ _ ?_))
    · have := he p
      simp only [ofConf, List.length_replicate, List.length_append]
      omega
    · have := he p
      simp only [List.length_replicate, List.length_append, LNet.fire]
      omega

/-- **At depth 1 nested bisimilarity coincides with `Tense.Bisimilar`**: system
nets holding only black tokens are ordinary nets, and the embedding reflects and
preserves bisimilarity. -/
theorem NBisim.one_iff {c d : Conf Λ} : NBisim 1 (ofConf c) (ofConf d) ↔ Bisimilar c d := by
  rw [NBisim.iff_bisimOn]
  constructor
  · intro h
    refine ⟨fun c d => BisimOn (TStep 1) (ofConf c) (ofConf d), fun c d hcd => ?_, h⟩
    obtain ⟨f, b⟩ := BisimOn.isBisim _ _ hcd
    refine ⟨fun a c' hs => ?_, fun a d' hs => ?_⟩
    · obtain ⟨e, he, r⟩ := f a (ofConf c') (ofConf_step.mpr ⟨c', hs, rfl⟩)
      obtain ⟨d', hd, rfl⟩ := ofConf_step.mp he
      exact ⟨d', hd, r⟩
    · obtain ⟨e, he, r⟩ := b a (ofConf d') (ofConf_step.mpr ⟨d', hs, rfl⟩)
      obtain ⟨c', hc, rfl⟩ := ofConf_step.mp he
      exact ⟨c', hc, r⟩
  · intro h
    refine ⟨fun e f => ∃ c d, Bisimilar c d ∧ e = ofConf c ∧ f = ofConf d,
      ?_, c, d, h, rfl, rfl⟩
    rintro e f ⟨c, d, hcd, rfl, rfl⟩
    refine ⟨fun a e' hs => ?_, fun a f' hs => ?_⟩
    · obtain ⟨c', hc, rfl⟩ := ofConf_step.mp hs
      obtain ⟨d', hd, r⟩ := (Bisimilar.isBisim c d hcd).1 a c' hc
      exact ⟨ofConf d', ofConf_step.mpr ⟨d', hd, rfl⟩, c', d', r, rfl, rfl⟩
    · obtain ⟨d', hd, rfl⟩ := ofConf_step.mp hs
      obtain ⟨c', hc, r⟩ := (Bisimilar.isBisim c d hcd).2 a d' hd
      exact ⟨ofConf c', ofConf_step.mpr ⟨c', hc, rfl⟩, c', d', r, rfl, rfl⟩

/-! ## Decidability scope -/

/-- **Reachable states suffice** (analogue of `IsBisim.restrict_reach`): nested
bisimilarity is witnessed by a bisimulation relating only reachable states. -/
theorem NBisim.restrict_reach {d : Nat} {c₀ d₀ : Tok Λ d} :
    NBisim d c₀ d₀ ↔ ∃ R, IsBisimOn (TStep d) R ∧
      (∀ c e, R c e → ReachOn (TStep d) c₀ c ∧ ReachOn (TStep d) d₀ e) ∧ R c₀ d₀ := by
  rw [NBisim.iff_bisimOn]
  constructor
  · rintro ⟨R, hR, h⟩
    exact ⟨_, hR.restrict_reach c₀ d₀, fun _ _ h => h.2, h, .refl, .refl⟩
  · rintro ⟨R, hR, -, h⟩
    exact ⟨R, hR, h⟩

/-- **The finite-state lemma.** Nested bisimilarity is witnessed by a
bisimulation inside `L₁ × L₂`, for any lists `L₁`, `L₂` covering the reachable
states.  The finiteness of the lists is not used; the lemma is meant for the
`FiniteReach` case, where they are finite.  It is not a decision procedure. -/
theorem NBisim.finite_witness {d : Nat} {c₀ d₀ : Tok Λ d} {L₁ L₂ : List (Tok Λ d)}
    (h₁ : ∀ c, ReachOn (TStep d) c₀ c → c ∈ L₁) (h₂ : ∀ c, ReachOn (TStep d) d₀ c → c ∈ L₂) :
    NBisim d c₀ d₀ ↔ ∃ R, IsBisimOn (TStep d) R ∧
      (∀ c e, R c e → c ∈ L₁ ∧ e ∈ L₂) ∧ R c₀ d₀ := by
  rw [NBisim.restrict_reach]
  constructor
  · rintro ⟨R, hR, hr, h⟩
    exact ⟨R, hR, fun c e r => ⟨h₁ _ (hr c e r).1, h₂ _ (hr c e r).2⟩, h⟩
  · rintro ⟨R, hR, -, h⟩
    rw [← NBisim.restrict_reach, NBisim.iff_bisimOn]
    exact ⟨R, hR, h⟩

/-! ### Counterexample: bounded depth is not finite-state -/

namespace Copy

/-- The depth-1 token net: one place, no transitions, no tokens. It has exactly
one reachable state (`tau_reach`). -/
def tau : Tok Λ 1 :=
  (⟨⟨Unit, Empty, fun t => t.elim, fun t => t.elim, fun t => t.elim⟩, fun _ => []⟩ :
    SConf Λ (Tok Λ 0))

/-- The depth-2 system net: one place, one transition (label `a`) that consumes
a token net and puts back two copies of it. -/
def copyNet (a : Λ) : SNet Λ (Tok Λ 1) where
  P := Unit
  T := Unit
  take := fun _ _ => [none]
  give := fun _ _ => [.tok () 0, .tok () 0]
  label := fun _ => a

/-- `n + 1` copies of `tau` in the only place. -/
def cfg (a : Λ) (n : Nat) : Tok Λ 2 :=
  (⟨copyNet a, fun _ => List.replicate (n + 1) tau⟩ : SConf Λ (Tok Λ 1))

/-- The token net is bounded: its only reachable state is itself. -/
theorem tau_reach {e : Tok Λ 1} (h : ReachOn (TStep 1) (tau (Λ := Λ)) e) : e = tau := by
  induction h with
  | refl => rfl
  | step _ hs ih =>
    subst ih
    cases hs with
    | fire _ t => exact t.elim
    | auto _ _ _ _ _ _ _ hxy => exact (hxy : False).elim

theorem cfg_step (a : Λ) (n : Nat) : TStep 2 (cfg a n) a (cfg a (n + 1)) :=
  SConf.Step.fire (ts := TStep 1) (cfg a n) (fun _ => List.replicate (n + 2) tau) ()
    (fun _ => [tau]) (fun _ => [tau]) (fun _ => [tau, tau])
    (fun _ => List.replicate n tau) (fun _ => .refl _) (fun _ => .stay _ .nil)
    (fun _ => .cons rfl (.cons rfl .nil)) (fun _ => .refl _)

theorem cfg_reach (a : Λ) : ∀ n, ReachOn (TStep 2) (cfg a 0) (cfg a n)
  | 0 => .refl
  | n + 1 => .step (cfg_reach a n) (cfg_step a n)

theorem cfg_inj (a : Λ) {n k : Nat} (h : cfg a n = cfg a k) : n = k := by
  have h' : (⟨copyNet a, fun _ => List.replicate (n + 1) tau⟩ : SConf Λ (Tok Λ 1)) =
      ⟨copyNet a, fun _ => List.replicate (k + 1) tau⟩ := h
  have := congrArg List.length (congrFun (eq_of_heq (SConf.mk.inj h').2) ())
  simp only [List.length_replicate] at this
  omega

/-- Every finite list misses all large enough `cfg a n`. -/
theorem cfg_escapes (a : Λ) : ∀ L : List (Tok Λ 2), ∃ N, ∀ n, N ≤ n → cfg a n ∉ L
  | [] => ⟨0, fun _ _ h => by simp at h⟩
  | x :: L => by
    obtain ⟨N, hN⟩ := cfg_escapes a L
    by_cases hx : ∃ k, x = cfg a k
    · obtain ⟨k, rfl⟩ := hx
      refine ⟨max N (k + 1), fun n hn h => ?_⟩
      rcases List.mem_cons.mp h with h | h
      · have := cfg_inj a h; omega
      · exact hN n (by omega) h
    · refine ⟨N, fun n hn h => ?_⟩
      rcases List.mem_cons.mp h with h | h
      · exact hx ⟨n, h.symm⟩
      · exact hN n hn h

end Copy

/-- **Bounded depth alone is not finite-state.** The depth-2 configuration
`Copy.cfg a 0` holds one depth-1 token net with a single reachable state
(`Copy.tau_reach`), and still has infinitely many reachable states: the copy
transition makes the number of token-net instances grow. -/
theorem depth_bounded_not_finiteReach (a : Λ) :
    ¬ FiniteReach (TStep 2) (Copy.cfg a 0) := by
  rintro ⟨L, hL⟩
  obtain ⟨N, hN⟩ := Copy.cfg_escapes a L
  exact hN N (Nat.le_refl N) (hL _ (Copy.cfg_reach a N))


/-! ### Structural (token-wise) nested equality -/

/-- **Structural nested equality**: black tokens are all equal; at depth `d+1`
the same system net, and in every place the tokens correspond one-to-one (after a
permutation) with corresponding token nets structurally equal at depth `d`.  It
compares the present state only, with no reference to steps. -/
def NEq : (d : Nat) → Tok Λ d → Tok Λ d → Prop
  | 0 => fun _ _ => True
  | d + 1 => TokEq (NEq d)

theorem Lift.mono {α : Type _} {R S : α → α → Prop} (hRS : ∀ x y, R x y → S x y)
    {l l' : List α} (h : Lift R l l') : Lift S l l' := by
  obtain ⟨k, hp, hk⟩ := h
  exact ⟨k, hp.mono hRS, hk⟩

/-- **Structural nested equality implies nested bisimilarity.** -/
theorem NEq.nbisim : ∀ {d : Nat} {x y : Tok Λ d}, NEq d x y → NBisim d x y
  | 0, _, _, _ => trivial
  | d + 1, _, _, h => by
    obtain ⟨S, m, n, rfl, rfl, hl⟩ := h
    exact NBisim.congr S fun p => (hl p).mono fun _ _ h => NEq.nbisim h

theorem Pair.length_eq {α β : Type _} {R : α → β → Prop} {l : List α} {l' : List β}
    (h : Pair R l l') : l.length = l'.length := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [ih]

namespace Copy

/-- A depth-2 system net with one place and no transitions. -/
def deadNet : SNet Λ (Tok Λ 1) :=
  ⟨Unit, Empty, fun t => t.elim, fun t => t.elim, fun t => t.elim⟩

/-- `deadNet` holding `n` copies of `tau`. -/
def copies (n : Nat) : Tok Λ 2 :=
  (⟨deadNet, fun _ => List.replicate n tau⟩ : SConf Λ (Tok Λ 1))

theorem copies_dead (n : Nat) : ∀ a y, ¬ TStep 2 (copies (Λ := Λ) n) a y := by
  intro a y hs
  cases hs with
  | fire _ t => exact t.elim
  | auto m' p k k' rest b hperm hk _ _ =>
    have hk' : k = tau := List.eq_of_mem_replicate (hperm.symm.subset List.mem_cons_self)
    subst hk'
    cases hk with
    | fire _ t => exact t.elim
    | auto _ _ _ _ _ _ _ h => exact (h : False).elim

end Copy

/-- **Nested bisimilarity is not token-wise.**  One and two copies of the same
dead token net, in the same dead system net, are nested-bisimilar but not
structurally equal: `NBisim` is the flattened bisimilarity (`NBisim.spec`), and
`NEq` (what `NBisim.congr` assumes) is strictly finer. -/
theorem NBisim.not_tokenwise :
    NBisim 2 (Copy.copies (Λ := Λ) 1) (Copy.copies 2) ∧
      ¬ NEq 2 (Copy.copies (Λ := Λ) 1) (Copy.copies 2) := by
  refine ⟨?_, ?_⟩
  · rw [NBisim.iff_bisimOn]
    refine ⟨fun x y => (∀ a x', ¬ TStep 2 x a x') ∧ (∀ a y', ¬ TStep 2 y a y'),
      ?_, Copy.copies_dead 1, Copy.copies_dead 2⟩
    rintro x y ⟨hx, hy⟩
    exact ⟨fun a x' h => absurd h (hx a x'), fun a y' h => absurd h (hy a y')⟩
  · rintro ⟨S, m, n, h₁, h₂, hl⟩
    cases h₁
    cases h₂
    obtain ⟨k, hp, hk⟩ := hl ()
    have := hp.length_eq
    have := hk.length_eq
    simp at *
    omega

end Nesting
end Tense
end Pflow
