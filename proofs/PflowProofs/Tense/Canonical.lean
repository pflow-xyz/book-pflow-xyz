import PflowProofs.Tense.Equalities

/-!
# Identity: a canonical form for finite nets up to isomorphism (layer 8)

Core Lean 4 only.  Layer 2's PRESENT equality is `Isomorphic`: a net plus
marking up to relabelling of places and transitions.  This module gives it a
computable complete invariant, so that a content ID computed from it would name
an isomorphism class.

## The canonical form

`FNet Λ` is a finite net with a marking whose places and transitions are
numbered `0 … nP-1` and `0 … nT-1`, the way a serialised model lists them.
`FNet.enc code F σP σT` writes `F` as a list of naturals under an ordering `σP`
of its places and `σT` of its transitions: `nP, nT`, the marking, then per
transition its label code followed by its pre- and post-weights.
`FNet.canon code F` is the lexicographically least `enc` over **all**
`nP! · nT!` pairs of orderings (`perms` of `List.finRange`).  It is an
ordinary computable function into `List Nat`: the examples near the end of
this file evaluate it in the kernel (`decide`), and `#eval` runs it.  It is
brute force, exponential in the size of the net: correctness, not speed.
Practical canonical labelling (McKay–Piperno, nauty/Traces, 2014) prunes the
same search with refinement and automorphisms; that pruning is not
formalized.

## Proved

* `FNet.canon_eq_of_iso` (soundness, no hypotheses):
  `Isomorphic F.toConf G.toConf → F.canon code = G.canon code`.
* `FNet.iso_of_canon_eq` (completeness): for an injective `code : Λ → Nat`,
  `F.canon code = G.canon code → Isomorphic F.toConf G.toConf`.
* `FNet.canon_eq_iff`: both together, so `canon` is a complete invariant.
* `Conf.canon_present_eq_iff`: the same for any layer-1 `Conf` that has
  duplicate-free complete lists of its places and transitions (`Conf.present`
  numbers them; `Conf.present_iso` shows the numbering is an isomorphism), and
  `Conf.canon_present_indep`: the result does not depend on the lists chosen.
* `FNet.wlInv_eq_of_iso`: a colour-refinement (1-WL) invariant, sound only;
  `wl_not_complete` shows it is not complete (a 6-cycle against two
  triangles; see that section for the reference).

The hypotheses are the finite presentation and, for completeness only, an
injective label code (`Λ` is encoded into `Nat`; with a non-injective code,
nets that differ only in labels with equal codes would collide).

## What this lets a content ID claim, and what it does not

pflow's CIDs (pflow-xyz `public/seal-cid.mjs`, mirrored in Go and Rust)
hash a serialised model: drop the top-level `@id`, canonicalise the JSON-LD
with URDNA2015 (W3C RDF Dataset Canonicalization, RDFC-1.0) under the
preloaded pflow context, SHA-256 the N-Quads, wrap as CIDv1.  RDFC-1.0
canonicalises the labels of **blank nodes**: it makes the hash independent of
how a serialiser happened to name anonymous nodes and order triples.  It does
not relabel named things.  In the pflow schema the places and transitions
are keyed by their ids, arcs refer to those ids by `source`/`target`, `arcs` is
an `@list` (order counts) and `x`/`y` are in the context.  So, as far as this
module's author reads `seal-cid.mjs` (read, not tested), today's CID names a
*named, laid-out presentation*: renaming a place, or listing the arcs in
another order, gives an isomorphic net a different CID.

The theorems here say what a CID computed as `H (canon code F)`, for a hash
`H`, would mean:

* `FNet.cid_eq_of_iso`: isomorphic nets get the same CID, for **any** `H`.
* `FNet.iso_or_collision`: equal CIDs mean isomorphic nets **or** a collision
  of `H` on two different canonical forms.
* `FNet.cid_eq_iff`: with `H` injective (an idealised hash), two nets get the
  same CID **iff** they are isomorphic.

They do not say: that SHA-256 is collision resistant (an assumption about the
hash, not a theorem; real hashes are not injective, which is why
`iso_or_collision` names the second case); that today's serialiser computes
`canon` (it does not; see above); or that a pflow JSON-LD model is faithfully
an `FNet`.  The `LNet` of layer 1 has arc weights, labels and a marking only.
Capacities, inhibitor arcs, colours, layout and descriptions are outside it,
and an identity for the full model would have to put them into the encoding.

Prior work: canonical labelling (McKay–Piperno 2014), RDF canonicalisation
(W3C RDFC-1.0; Hogan 2017); see `PRIOR-WORK.md`, layer 8 (verdict PARTIAL).
No `sorry`; axioms of the headline theorems: `propext`, `Classical.choice`,
`Quot.sound`.
-/

namespace Pflow
namespace Tense

/-! ## Lexicographic order on `List Nat` -/

/-- Lexicographic `≤` on lists of naturals (a proper prefix is smaller). -/
def lexLe : List Nat → List Nat → Bool
  | [], _ => true
  | _ :: _, [] => false
  | a :: l, b :: m => decide (a < b) || (decide (a = b) && lexLe l m)

theorem lexLe_refl : ∀ l : List Nat, lexLe l l = true
  | [] => rfl
  | a :: l => by simp [lexLe, lexLe_refl l]

theorem lexLe_total : ∀ x y : List Nat, lexLe x y = true ∨ lexLe y x = true
  | [], _ => Or.inl rfl
  | _ :: _, [] => Or.inr rfl
  | a :: l, b :: m => by
    rcases Nat.lt_trichotomy a b with h | h | h
    · left; simp [lexLe, h]
    · subst h
      rcases lexLe_total l m with h' | h'
      · left; simp [lexLe, h']
      · right; simp [lexLe, h']
    · right; simp [lexLe, h]

theorem lexLe_antisymm : ∀ {x y : List Nat}, lexLe x y = true → lexLe y x = true → x = y
  | [], [], _, _ => rfl
  | [], _ :: _, _, h => by simp [lexLe] at h
  | _ :: _, [], h, _ => by simp [lexLe] at h
  | a :: l, b :: m, h₁, h₂ => by
    simp only [lexLe, Bool.or_eq_true, decide_eq_true_eq, Bool.and_eq_true] at h₁ h₂
    rcases h₁ with h₁ | ⟨rfl, h₁⟩
    · rcases h₂ with h₂ | ⟨h₂, _⟩ <;> omega
    · rcases h₂ with h₂ | ⟨_, h₂⟩
      · omega
      · rw [lexLe_antisymm h₁ h₂]

theorem lexLe_trans : ∀ {x y z : List Nat}, lexLe x y = true → lexLe y z = true →
    lexLe x z = true
  | [], _, _, _, _ => rfl
  | _ :: _, [], _, h, _ => by simp [lexLe] at h
  | _ :: _, _ :: _, [], _, h => by simp [lexLe] at h
  | a :: l, b :: m, c :: n, h₁, h₂ => by
    simp only [lexLe, Bool.or_eq_true, decide_eq_true_eq, Bool.and_eq_true] at h₁ h₂ ⊢
    rcases h₁ with h₁ | ⟨rfl, h₁⟩
    · rcases h₂ with h₂ | ⟨rfl, _⟩
      · left; omega
      · left; exact h₁
    · rcases h₂ with h₂ | ⟨rfl, h₂⟩
      · left; exact h₂
      · right; exact ⟨rfl, lexLe_trans h₁ h₂⟩

/-- Running minimum. -/
def lmin (x : List Nat) : List (List Nat) → List Nat
  | [] => x
  | y :: ys => lmin (if lexLe x y then x else y) ys

/-- The lexicographically least member (`[]` for the empty family). -/
def minOf : List (List Nat) → List Nat
  | [] => []
  | x :: xs => lmin x xs

theorem lmin_mem : ∀ (x : List Nat) (ys : List (List Nat)), lmin x ys ∈ x :: ys
  | x, [] => List.mem_singleton.mpr rfl
  | x, y :: ys => by
    simp only [lmin]
    by_cases hxy : lexLe x y = true
    · rw [if_pos hxy]
      rcases List.mem_cons.mp (lmin_mem x ys) with h | h
      · rw [h]; exact List.mem_cons_self
      · exact List.mem_cons_of_mem _ (List.mem_cons_of_mem _ h)
    · rw [if_neg hxy]
      rcases List.mem_cons.mp (lmin_mem y ys) with h | h
      · rw [h]; exact List.mem_cons_of_mem _ List.mem_cons_self
      · exact List.mem_cons_of_mem _ (List.mem_cons_of_mem _ h)

theorem lmin_le : ∀ (x : List Nat) (ys : List (List Nat)) (z : List Nat), z ∈ x :: ys →
    lexLe (lmin x ys) z = true
  | x, [], z, hz => by
    rw [List.mem_singleton.mp hz]; exact lexLe_refl x
  | x, y :: ys, z, hz => by
    simp only [lmin]
    -- the running minimum `w` is below both `x` and `y`, and below `ys`
    have key : ∀ w, (w = x ∨ w = y) → lexLe w x = true → lexLe w y = true →
        lexLe (lmin w ys) z = true := by
      intro w _ hwx hwy
      rcases List.mem_cons.mp hz with rfl | hz
      · exact lexLe_trans (lmin_le w ys w List.mem_cons_self) hwx
      rcases List.mem_cons.mp hz with rfl | hz
      · exact lexLe_trans (lmin_le w ys w List.mem_cons_self) hwy
      · exact lmin_le w ys z (List.mem_cons_of_mem _ hz)
    by_cases hxy : lexLe x y = true
    · rw [if_pos hxy]
      exact key x (Or.inl rfl) (lexLe_refl x) hxy
    · rw [if_neg hxy]
      exact key y (Or.inr rfl) ((lexLe_total x y).resolve_left hxy) (lexLe_refl y)

theorem minOf_mem {A : List (List Nat)} (h : A ≠ []) : minOf A ∈ A := by
  cases A with
  | nil => exact absurd rfl h
  | cons x xs => exact lmin_mem x xs

theorem minOf_le {A : List (List Nat)} {z : List Nat} (hz : z ∈ A) :
    lexLe (minOf A) z = true := by
  cases A with
  | nil => simp at hz
  | cons x xs => exact lmin_le x xs z hz

/-- `minOf` depends only on the members of the family, not on their order or
multiplicity. -/
theorem minOf_congr {A B : List (List Nat)} (h : ∀ z, z ∈ A ↔ z ∈ B) :
    minOf A = minOf B := by
  cases A with
  | nil =>
    cases B with
    | nil => rfl
    | cons y ys => exact absurd ((h y).mpr List.mem_cons_self) (by simp)
  | cons x xs =>
    have hA : minOf (x :: xs) ∈ x :: xs := minOf_mem (by simp)
    have hB : B ≠ [] := by
      intro e; have := (h x).mp List.mem_cons_self; rw [e] at this; simp at this
    exact lexLe_antisymm (minOf_le ((h _).mpr (minOf_mem hB))) (minOf_le ((h _).mp hA))

/-! ## Permutations of a list, computably -/

/-- All ways to insert `a` into a list. -/
def insertAll {α : Type} (a : α) : List α → List (List α)
  | [] => [[a]]
  | b :: l => (a :: b :: l) :: (insertAll a l).map (b :: ·)

/-- All permutations of a list (with repetitions if the list has them). -/
def perms {α : Type} : List α → List (List α)
  | [] => [[]]
  | a :: l => (perms l).flatMap (insertAll a)

theorem perm_of_mem_insertAll {α : Type} {a : α} :
    ∀ {τ σ : List α}, σ ∈ insertAll a τ → σ.Perm (a :: τ)
  | [], σ, h => by
    simp only [insertAll, List.mem_singleton] at h; subst h; exact List.Perm.refl _
  | b :: l, σ, h => by
    simp only [insertAll, List.mem_cons, List.mem_map] at h
    rcases h with rfl | ⟨σ', h', rfl⟩
    · exact List.Perm.refl _
    · exact ((perm_of_mem_insertAll h').cons b).trans (List.Perm.swap a b l)

theorem middle_mem_insertAll {α : Type} (a : α) :
    ∀ (s t : List α), s ++ a :: t ∈ insertAll a (s ++ t)
  | [], [] => by simp [insertAll]
  | [], b :: t => by simp [insertAll]
  | b :: s, t => by
    simp only [List.cons_append, insertAll, List.mem_cons, List.mem_map]
    exact Or.inr ⟨_, middle_mem_insertAll a s t, rfl⟩

theorem mem_perms {α : Type} : ∀ {l σ : List α}, σ ∈ perms l ↔ σ.Perm l
  | [], σ => by
    simp only [perms, List.mem_singleton]
    exact ⟨fun h => h ▸ List.Perm.refl _, fun h => List.Perm.nil_eq h.symm |>.symm⟩
  | a :: l, σ => by
    simp only [perms, List.mem_flatMap]
    constructor
    · rintro ⟨τ, hτ, hσ⟩
      exact (perm_of_mem_insertAll hσ).trans ((mem_perms.mp hτ).cons a)
    · intro h
      obtain ⟨s, t, rfl⟩ := List.append_of_mem (h.mem_iff.mpr List.mem_cons_self)
      have : (s ++ t).Perm l := (List.perm_middle.symm.trans h).cons_inv
      exact ⟨s ++ t, mem_perms.mpr this, middle_mem_insertAll a s t⟩

/-! ## Small list facts -/

theorem nodup_map_of_inj {α β : Type} {f : α → β} (hf : ∀ x y, f x = f y → x = y) :
    ∀ {l : List α}, l.Nodup → (l.map f).Nodup
  | [], _ => List.nodup_nil
  | a :: l, h => by
    rw [List.nodup_cons] at h
    rw [List.map_cons, List.nodup_cons]
    refine ⟨fun hm => ?_, nodup_map_of_inj hf h.2⟩
    obtain ⟨b, hb, e⟩ := List.mem_map.mp hm
    exact h.1 (hf _ _ e ▸ hb)

/-- Equal maps agree pointwise. -/
theorem map_getElem_eq {α β γ : Type} {f : α → γ} {g : β → γ} {l₁ : List α} {l₂ : List β}
    (h : l₁.map f = l₂.map g) (i : Nat) (h₁ : i < l₁.length) (h₂ : i < l₂.length) :
    f l₁[i] = g l₂[i] := by
  have := congrArg (fun l => l[i]?) h
  simp [List.getElem?_eq_getElem h₁, List.getElem?_eq_getElem h₂] at this
  exact this

/-- Splitting a `flatMap` whose blocks all have the same length `k`. -/
theorem flatMap_blocks_eq {α β : Type} {f : α → List Nat} {g : β → List Nat} {k : Nat}
    (hf : ∀ a, (f a).length = k) (hg : ∀ b, (g b).length = k) :
    ∀ {l₁ : List α} {l₂ : List β}, l₁.length = l₂.length →
      l₁.flatMap f = l₂.flatMap g →
      ∀ (i : Nat) (h₁ : i < l₁.length) (h₂ : i < l₂.length), f l₁[i] = g l₂[i]
  | [], _, _, _, i, h₁, _ => absurd h₁ (Nat.not_lt_zero _)
  | _ :: _, [], hl, _, _, _, _ => by simp at hl
  | a :: l₁, b :: l₂, hl, h, i, h₁, h₂ => by
    simp only [List.flatMap_cons] at h
    obtain ⟨e₁, e₂⟩ := List.append_inj h (by rw [hf, hg])
    cases i with
    | zero => exact e₁
    | succ i =>
      exact flatMap_blocks_eq hf hg (by simpa using hl) e₂ i
        (by simpa using h₁) (by simpa using h₂)

/-! ## Finite presented nets -/

/-- A finite labelled P/T net with a marking, presented with its places and
transitions numbered `0 … nP-1` and `0 … nT-1` (what a serialised model holds:
arrays of places and transitions). -/
structure FNet (Λ : Type) where
  nP : Nat
  nT : Nat
  pre : Fin nT → Fin nP → Nat
  post : Fin nT → Fin nP → Nat
  label : Fin nT → Λ
  m : Fin nP → Nat

variable {Λ : Type}

/-- The configuration a presented net denotes (layer 1's `Conf`). -/
def FNet.toConf (F : FNet Λ) : Conf Λ :=
  ⟨⟨Fin F.nP, Fin F.nT, F.pre, F.post, F.label⟩, F.m⟩

/-- One transition's block under the place ordering `σP`: its label's code,
then its pre-weights, then its post-weights, places in `σP` order. -/
def FNet.row (code : Λ → Nat) (F : FNet Λ) (σP : List (Fin F.nP)) (t : Fin F.nT) :
    List Nat :=
  code (F.label t) :: (σP.map (F.pre t) ++ σP.map (F.post t))

/-- The encoding of `F` under the orderings `σP` of places and `σT` of
transitions: `nP, nT`, the marking in `σP` order, then one `row` per
transition in `σT` order. -/
def FNet.enc (code : Λ → Nat) (F : FNet Λ) (σP : List (Fin F.nP)) (σT : List (Fin F.nT)) :
    List Nat :=
  F.nP :: F.nT :: (σP.map F.m ++ σT.flatMap (F.row code σP))

/-- Every encoding of `F`, one per pair of orderings (`nP! · nT!` of them). -/
def FNet.encs (code : Λ → Nat) (F : FNet Λ) : List (List Nat) :=
  (perms (List.finRange F.nP)).flatMap fun σP =>
    (perms (List.finRange F.nT)).map fun σT => F.enc code σP σT

/-- **The canonical form**: the lexicographically least encoding over all
orderings of places and transitions.  Computable, by brute force. -/
def FNet.canon (code : Λ → Nat) (F : FNet Λ) : List Nat :=
  minOf (F.encs code)

theorem FNet.mem_encs {code : Λ → Nat} {F : FNet Λ} {e : List Nat} :
    e ∈ F.encs code ↔ ∃ σP σT, σP.Perm (List.finRange F.nP) ∧
      σT.Perm (List.finRange F.nT) ∧ e = F.enc code σP σT := by
  simp only [FNet.encs, List.mem_flatMap, List.mem_map, mem_perms]
  constructor
  · rintro ⟨σP, hP, σT, hT, rfl⟩; exact ⟨σP, σT, hP, hT, rfl⟩
  · rintro ⟨σP, σT, hP, hT, rfl⟩; exact ⟨σP, hP, σT, hT, rfl⟩

theorem FNet.encs_ne_nil (code : Λ → Nat) (F : FNet Λ) : F.encs code ≠ [] := by
  intro h
  have : F.enc code (List.finRange F.nP) (List.finRange F.nT) ∈ F.encs code :=
    FNet.mem_encs.mpr ⟨_, _, List.Perm.refl _, List.Perm.refl _, rfl⟩
  rw [h] at this; simp at this

theorem FNet.canon_mem (code : Λ → Nat) (F : FNet Λ) : F.canon code ∈ F.encs code :=
  minOf_mem (F.encs_ne_nil code)

/-! ## Soundness: isomorphic nets have equal canonical forms -/

/-- A bijection carries an ordering (a permutation of `finRange`) to an ordering. -/
theorem perm_map_bij {n k : Nat} (e : Bij (Fin n) (Fin k)) {σ : List (Fin n)}
    (h : σ.Perm (List.finRange n)) : (σ.map e.toFun).Perm (List.finRange k) := by
  have hnd : σ.Nodup := h.nodup_iff.mpr (List.nodup_finRange n)
  refine (List.perm_ext_iff_of_nodup
    (nodup_map_of_inj (fun x y hxy => by
      have := congrArg e.invFun hxy; rwa [e.left_inv, e.left_inv] at this) hnd)
    (List.nodup_finRange k)).mpr fun q => ?_
  simp only [List.mem_finRange, iff_true, List.mem_map]
  exact ⟨e.invFun q, h.mem_iff.mpr (List.mem_finRange _), e.right_inv q⟩

/-- Under an isomorphism, each encoding of `F` is an encoding of `G`. -/
theorem encs_sub_of_iso (code : Λ → Nat) {F G : FNet Λ} (i : ConfIso F.toConf G.toConf)
    {e : List Nat} (he : e ∈ F.encs code) : e ∈ G.encs code := by
  obtain ⟨σP, σT, hP, hT, rfl⟩ := FNet.mem_encs.mp he
  let eP : Bij (Fin F.nP) (Fin G.nP) := i.eP
  let eT : Bij (Fin F.nT) (Fin G.nT) := i.eT
  have hpre : ∀ t p, G.pre (eT.toFun t) (eP.toFun p) = F.pre t p := i.pre
  have hpost : ∀ t p, G.post (eT.toFun t) (eP.toFun p) = F.post t p := i.post
  have hlab : ∀ t, G.label (eT.toFun t) = F.label t := i.label
  have hm : ∀ p, G.m (eP.toFun p) = F.m p := i.mark
  have hP' := perm_map_bij eP hP
  have hT' := perm_map_bij eT hT
  have nP : F.nP = G.nP := by
    have := hP'.length_eq; simp only [List.length_map, List.length_finRange] at this
    rw [← this, hP.length_eq, List.length_finRange]
  have nT : F.nT = G.nT := by
    have := hT'.length_eq; simp only [List.length_map, List.length_finRange] at this
    rw [← this, hT.length_eq, List.length_finRange]
  refine FNet.mem_encs.mpr ⟨_, _, hP', hT', ?_⟩
  simp only [FNet.enc, FNet.row, List.map_map, List.flatMap_map, Function.comp_def,
    hpre, hpost, hlab, hm, nP, nT]
  rfl

/-- **Soundness.** Isomorphic presented nets have the same canonical form
(no hypothesis on `code`). -/
theorem FNet.canon_eq_of_iso (code : Λ → Nat) {F G : FNet Λ}
    (h : Isomorphic F.toConf G.toConf) : F.canon code = G.canon code := by
  obtain ⟨i⟩ := h
  exact minOf_congr fun e => ⟨encs_sub_of_iso code i, encs_sub_of_iso code i.symm⟩

/-! ## Completeness: equal canonical forms come from an isomorphism -/

section reidx
variable {α β : Type} [BEq α] [LawfulBEq α]

/-- Send the member at position `i` of `σ` to the member at position `i` of `τ`. -/
def reidx (σ : List α) (τ : List β) (hσ : ∀ a, a ∈ σ) (hl : σ.length = τ.length) (a : α) : β :=
  τ[σ.idxOf a]'(hl ▸ List.idxOf_lt_length_iff.mpr (hσ a))

theorem reidx_spec (σ : List α) (τ : List β) (hσ : ∀ a, a ∈ σ) (hl : σ.length = τ.length)
    (a : α) : ∃ (i : Nat) (h₁ : i < σ.length) (h₂ : i < τ.length),
      σ[i] = a ∧ reidx σ τ hσ hl a = τ[i] :=
  ⟨σ.idxOf a, List.idxOf_lt_length_iff.mpr (hσ a), hl ▸ List.idxOf_lt_length_iff.mpr (hσ a),
    List.getElem_idxOf _, rfl⟩

theorem reidx_getElem {σ : List α} (τ : List β) (hσ : ∀ a, a ∈ σ) (hl : σ.length = τ.length)
    (hnd : σ.Nodup) (i : Nat) (h₁ : i < σ.length) (h₂ : i < τ.length) :
    reidx σ τ hσ hl σ[i] = τ[i] := by
  simp only [reidx, hnd.idxOf_getElem i h₁]

end reidx

/-- The bijection between two orderings, matching positions. -/
def orderBij {n k : Nat} (σ : List (Fin n)) (τ : List (Fin k))
    (hσ : σ.Perm (List.finRange n)) (hτ : τ.Perm (List.finRange k))
    (hl : σ.length = τ.length) : Bij (Fin n) (Fin k) where
  toFun := reidx σ τ (fun a => hσ.mem_iff.mpr (List.mem_finRange a)) hl
  invFun := reidx τ σ (fun a => hτ.mem_iff.mpr (List.mem_finRange a)) hl.symm
  left_inv a := by
    obtain ⟨i, h₁, h₂, rfl, e⟩ :=
      reidx_spec σ τ (fun a => hσ.mem_iff.mpr (List.mem_finRange a)) hl a
    rw [e, reidx_getElem _ _ _ (hτ.nodup_iff.mpr (List.nodup_finRange k))]
  right_inv b := by
    obtain ⟨i, h₁, h₂, rfl, e⟩ :=
      reidx_spec τ σ (fun a => hτ.mem_iff.mpr (List.mem_finRange a)) hl.symm b
    rw [e, reidx_getElem _ _ _ (hσ.nodup_iff.mpr (List.nodup_finRange n))]

/-- Equal encodings (with an injective `code`) give an isomorphism. -/
theorem iso_of_enc_eq {code : Λ → Nat} (hcode : ∀ a b, code a = code b → a = b)
    {F G : FNet Λ} {σP : List (Fin F.nP)} {σT : List (Fin F.nT)}
    {τP : List (Fin G.nP)} {τT : List (Fin G.nT)}
    (hσP : σP.Perm (List.finRange F.nP)) (hσT : σT.Perm (List.finRange F.nT))
    (hτP : τP.Perm (List.finRange G.nP)) (hτT : τT.Perm (List.finRange G.nT))
    (h : F.enc code σP σT = G.enc code τP τT) : Isomorphic F.toConf G.toConf := by
  simp only [FNet.enc, List.cons.injEq] at h
  obtain ⟨nP, nT, h⟩ := h
  have lσP : σP.length = F.nP := by rw [hσP.length_eq, List.length_finRange]
  have lσT : σT.length = F.nT := by rw [hσT.length_eq, List.length_finRange]
  have lτP : τP.length = G.nP := by rw [hτP.length_eq, List.length_finRange]
  have lτT : τT.length = G.nT := by rw [hτT.length_eq, List.length_finRange]
  have lP : σP.length = τP.length := by rw [lσP, lτP, nP]
  have lT : σT.length = τT.length := by rw [lσT, lτT, nT]
  obtain ⟨hm, hrows⟩ := List.append_inj h (by simp only [List.length_map, lP])
  have hrow := flatMap_blocks_eq (k := 1 + F.nP + F.nP)
    (fun t => by simp only [FNet.row, List.length_cons, List.length_append, List.length_map, lσP]; omega)
    (fun t => by simp only [FNet.row, List.length_cons, List.length_append, List.length_map, lτP, nP]; omega)
    lT hrows
  let eP := orderBij σP τP hσP hτP lP
  let eT := orderBij σT τT hσT hτT lT
  have specP := reidx_spec σP τP (fun a => hσP.mem_iff.mpr (List.mem_finRange a)) lP
  have specT := reidx_spec σT τT (fun a => hσT.mem_iff.mpr (List.mem_finRange a)) lT
  -- per-transition facts, from equal rows
  have rowFacts : ∀ (i : Nat) (h₁ : i < σT.length) (h₂ : i < τT.length),
      F.label σT[i] = G.label τT[i] ∧ σP.map (F.pre σT[i]) = τP.map (G.pre τT[i]) ∧
      σP.map (F.post σT[i]) = τP.map (G.post τT[i]) := by
    intro i h₁ h₂
    have r := hrow i h₁ h₂
    simp only [FNet.row, List.cons.injEq] at r
    obtain ⟨hl, r⟩ := r
    obtain ⟨r₁, r₂⟩ := List.append_inj r (by simp only [List.length_map, lP])
    exact ⟨hcode _ _ hl, r₁, r₂⟩
  refine ⟨⟨eP, eT, fun t p => ?_, fun t p => ?_, fun t => ?_, fun p => ?_⟩⟩
  · obtain ⟨i, i₁, i₂, rfl, ei⟩ := specT t
    obtain ⟨j, j₁, j₂, rfl, ej⟩ := specP p
    show G.pre (eT.toFun _) (eP.toFun _) = F.pre _ _
    simp only [eT, eP, orderBij]
    rw [ei, ej]
    exact (map_getElem_eq (rowFacts i i₁ i₂).2.1 j j₁ j₂).symm
  · obtain ⟨i, i₁, i₂, rfl, ei⟩ := specT t
    obtain ⟨j, j₁, j₂, rfl, ej⟩ := specP p
    show G.post (eT.toFun _) (eP.toFun _) = F.post _ _
    simp only [eT, eP, orderBij]
    rw [ei, ej]
    exact (map_getElem_eq (rowFacts i i₁ i₂).2.2 j j₁ j₂).symm
  · obtain ⟨i, i₁, i₂, rfl, ei⟩ := specT t
    show G.label (eT.toFun _) = F.label _
    simp only [eT, orderBij]
    rw [ei]
    exact (rowFacts i i₁ i₂).1.symm
  · obtain ⟨j, j₁, j₂, rfl, ej⟩ := specP p
    show G.m (eP.toFun _) = F.m _
    simp only [eP, orderBij]
    rw [ej]
    exact (map_getElem_eq hm j j₁ j₂).symm

/-- **Completeness.** With an injective label code, equal canonical forms mean
isomorphic nets. -/
theorem FNet.iso_of_canon_eq {code : Λ → Nat} (hcode : ∀ a b, code a = code b → a = b)
    {F G : FNet Λ} (h : F.canon code = G.canon code) : Isomorphic F.toConf G.toConf := by
  obtain ⟨σP, σT, hσP, hσT, eF⟩ := FNet.mem_encs.mp (F.canon_mem code)
  obtain ⟨τP, τT, hτP, hτT, eG⟩ := FNet.mem_encs.mp (G.canon_mem code)
  exact iso_of_enc_eq hcode hσP hσT hτP hτT (eF.symm.trans (h.trans eG))

/-- **Headline.** `canon` is a complete invariant of finite nets with a
marking up to isomorphism. -/
theorem FNet.canon_eq_iff {code : Λ → Nat} (hcode : ∀ a b, code a = code b → a = b)
    {F G : FNet Λ} : F.canon code = G.canon code ↔ Isomorphic F.toConf G.toConf :=
  ⟨FNet.iso_of_canon_eq hcode, FNet.canon_eq_of_iso code⟩

/-! ## Any finite configuration, through a complete enumeration -/

/-- Present a configuration by lists of its places and transitions: place `j`
is `Ps[j]`, transition `i` is `Ts[i]`. -/
def Conf.present (c : Conf Λ) (Ps : List c.N.P) (Ts : List c.N.T) : FNet Λ where
  nP := Ps.length
  nT := Ts.length
  pre t p := c.N.pre Ts[t] Ps[p]
  post t p := c.N.post Ts[t] Ps[p]
  label t := c.N.label Ts[t]
  m p := c.m Ps[p]

/-- A duplicate-free complete list of `α` gives a bijection `Fin n ≃ α`.
(Its inverse finds an index, so it uses classical decidable equality; it only
appears inside proofs of `Isomorphic`, a `Prop`.) -/
noncomputable def enumBij {α : Type} (Ps : List α) (hnd : Ps.Nodup) (hc : ∀ a, a ∈ Ps) :
    Bij (Fin Ps.length) α :=
  letI : DecidableEq α := fun a b => Classical.propDecidable (a = b)
  { toFun := fun k => Ps[k]
    invFun := reidx Ps (List.finRange Ps.length) hc List.length_finRange.symm
    left_inv := fun k => by
      rw [show Ps[k] = Ps[k.1] from rfl,
        reidx_getElem _ hc _ hnd k.1 k.2 (by simp)]
      simp
    right_inv := fun a => by
      obtain ⟨i, h₁, h₂, rfl, e⟩ := reidx_spec Ps (List.finRange Ps.length) hc
        List.length_finRange.symm a
      rw [e]; simp }

/-- A configuration is isomorphic to any presentation of it by duplicate-free
complete lists of its places and transitions. -/
theorem Conf.present_iso (c : Conf Λ) {Ps : List c.N.P} {Ts : List c.N.T}
    (hPs : Ps.Nodup) (hPc : ∀ p, p ∈ Ps) (hTs : Ts.Nodup) (hTc : ∀ t, t ∈ Ts) :
    Isomorphic (c.present Ps Ts).toConf c :=
  ⟨{ eP := enumBij Ps hPs hPc
     eT := enumBij Ts hTs hTc
     pre := fun _ _ => rfl
     post := fun _ _ => rfl
     label := fun _ => rfl
     mark := fun _ => rfl }⟩

/-- **Headline, for any finite configuration.** Given duplicate-free complete
lists of places and transitions of `c` and of `d`, and an injective label
code, the canonical forms of their presentations agree iff `c` and `d` are
isomorphic. -/
theorem Conf.canon_present_eq_iff {code : Λ → Nat} (hcode : ∀ a b, code a = code b → a = b)
    {c d : Conf Λ} {Ps : List c.N.P} {Ts : List c.N.T} {Qs : List d.N.P} {Us : List d.N.T}
    (hPs : Ps.Nodup) (hPc : ∀ p, p ∈ Ps) (hTs : Ts.Nodup) (hTc : ∀ t, t ∈ Ts)
    (hQs : Qs.Nodup) (hQc : ∀ p, p ∈ Qs) (hUs : Us.Nodup) (hUc : ∀ t, t ∈ Us) :
    (c.present Ps Ts).canon code = (d.present Qs Us).canon code ↔ Isomorphic c d := by
  rw [FNet.canon_eq_iff hcode]
  have hc := c.present_iso hPs hPc hTs hTc
  have hd := d.present_iso hQs hQc hUs hUc
  have E := Isomorphic.equivalence (Λ := Λ)
  exact ⟨fun h => E.trans (E.symm hc) (E.trans h hd),
         fun h => E.trans hc (E.trans h (E.symm hd))⟩

/-- The canonical form does not depend on which enumeration is chosen (no
hypothesis on `code`). -/
theorem Conf.canon_present_indep (code : Λ → Nat) (c : Conf Λ)
    {Ps Ps' : List c.N.P} {Ts Ts' : List c.N.T}
    (hPs : Ps.Nodup) (hPc : ∀ p, p ∈ Ps) (hTs : Ts.Nodup) (hTc : ∀ t, t ∈ Ts)
    (hPs' : Ps'.Nodup) (hPc' : ∀ p, p ∈ Ps') (hTs' : Ts'.Nodup) (hTc' : ∀ t, t ∈ Ts') :
    (c.present Ps Ts).canon code = (c.present Ps' Ts').canon code := by
  have E := Isomorphic.equivalence (Λ := Λ)
  exact FNet.canon_eq_of_iso code
    (E.trans (c.present_iso hPs hPc hTs hTc) (E.symm (c.present_iso hPs' hPc' hTs' hTc')))

/-! ## What a content ID may claim -/

/-- Hashing the canonical form gives an iso-invariant identifier, for any
hash `H` whatsoever. -/
theorem FNet.cid_eq_of_iso {X : Type} (H : List Nat → X) (code : Λ → Nat) {F G : FNet Λ}
    (h : Isomorphic F.toConf G.toConf) : H (F.canon code) = H (G.canon code) :=
  congrArg H (FNet.canon_eq_of_iso code h)

/-- Equal identifiers mean isomorphic nets, **or** a collision of `H` on two
different canonical forms.  Nothing here bounds the second case: that is the
hash's collision resistance, a cryptographic assumption, not a theorem. -/
theorem FNet.iso_or_collision {X : Type} (H : List Nat → X) {code : Λ → Nat}
    (hcode : ∀ a b, code a = code b → a = b) {F G : FNet Λ}
    (h : H (F.canon code) = H (G.canon code)) :
    Isomorphic F.toConf G.toConf ∨
      (F.canon code ≠ G.canon code ∧ H (F.canon code) = H (G.canon code)) := by
  by_cases e : F.canon code = G.canon code
  · exact Or.inl (FNet.iso_of_canon_eq hcode e)
  · exact Or.inr ⟨e, h⟩

/-- With an injective `H` (an idealised hash), equal identifiers iff isomorphic. -/
theorem FNet.cid_eq_iff {X : Type} {H : List Nat → X} (hH : ∀ a b, H a = H b → a = b)
    {code : Λ → Nat} (hcode : ∀ a b, code a = code b → a = b) {F G : FNet Λ} :
    H (F.canon code) = H (G.canon code) ↔ Isomorphic F.toConf G.toConf :=
  ⟨fun h => FNet.iso_of_canon_eq hcode (hH _ _ h), FNet.cid_eq_of_iso H code⟩

/-! ## Examples, checked by the kernel (`decide`) -/

/-- p0 --t0(a)--> p1 --t1(b)--> p0, token on p0. -/
def exF : FNet Nat where
  nP := 2
  nT := 2
  pre t p := if t.val = p.val then 1 else 0
  post t p := if (t.val + 1) % 2 = p.val then 1 else 0
  label t := t.val
  m p := if p.val = 0 then 1 else 0
/-- The same net with places and transitions numbered the other way. -/
def exG : FNet Nat where
  nP := 2
  nT := 2
  pre t p := if t.val = p.val then 1 else 0
  post t p := if t.val = p.val then 0 else 1
  label t := 1 - t.val
  m p := if p.val = 1 then 1 else 0
/-- Token on the other place: not isomorphic. -/
def exH : FNet Nat := { exF with m := fun p => if p.val = 1 then 1 else 0 }
/-- `exF` and `exG` are one net numbered two ways: same canonical form. -/
example : exF.canon id = exG.canon id := by decide
/-- Its canonical form, as the list a hash would be applied to. -/
example : exF.canon id = [2, 2, 0, 1, 0, 0, 1, 1, 0, 1, 1, 0, 0, 1] := by decide
/-- Moving the token gives a non-isomorphic net and a different canonical form. -/
example : exF.canon id ≠ exH.canon id := by decide

/-! ## Colour refinement: a cheaper invariant, sound but not complete

Colour refinement (1-dimensional Weisfeiler–Leman) on the bipartite
place/transition graph: round 0 colours a place by its marking and a
transition by its label code; round `k+1` appends to each node's colour the
sorted multiset of (neighbour colour, pre-weight, post-weight) over all nodes
of the other kind.  The invariant is the node counts plus the sorted
multisets of final colours.  It costs polynomial time, not `nP! · nT!`.

Proved: **soundness only** (`FNet.wlInv_eq_of_iso`).  It is **not complete**:
colour refinement cannot separate regular structures of equal degree
(Cai, Fürer, Immerman, *An optimal lower bound on the number of variables for
graph identification*, Combinatorica 12(4), 1992; the smallest instance is a
6-cycle against two 3-cycles).  `wl_not_complete` checks that instance here:
a directed 6-cycle and two directed 3-cycles of places get the same invariant
at every round, yet are not isomorphic.  Practical canonical labellers
(McKay–Piperno's nauty/Traces) use refinement only to prune the search over
orderings, then individualise and refine again; that search, with its
pruning proved correct, is not formalized here. -/

/-- Insert into a `lexLe`-sorted list. -/
def ins (x : List Nat) : List (List Nat) → List (List Nat)
  | [] => [x]
  | y :: ys => if lexLe x y then x :: y :: ys else y :: ins x ys

/-- Insertion sort by `lexLe`. -/
def isort : List (List Nat) → List (List Nat)
  | [] => []
  | x :: xs => ins x (isort xs)

/-- `R x y` means `x ≤ y` lexicographically. -/
abbrev LexR (x y : List Nat) : Prop := lexLe x y = true

theorem ins_perm (x : List Nat) : ∀ l, (ins x l).Perm (x :: l)
  | [] => List.Perm.refl _
  | y :: ys => by
    simp only [ins]
    split
    · exact List.Perm.refl _
    · exact ((ins_perm x ys).cons y).trans (List.Perm.swap x y ys)

theorem isort_perm : ∀ l, (isort l).Perm l
  | [] => List.Perm.refl _
  | x :: xs => (ins_perm x _).trans ((isort_perm xs).cons x)

theorem ins_sorted (x : List Nat) : ∀ {l}, l.Pairwise LexR → (ins x l).Pairwise LexR
  | [], _ => List.pairwise_singleton _ _
  | y :: ys, h => by
    rw [List.pairwise_cons] at h
    simp only [ins]
    split
    · rename_i hxy
      refine List.pairwise_cons.mpr ⟨fun z hz => ?_, List.pairwise_cons.mpr h⟩
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hxy
      · exact lexLe_trans hxy (h.1 z hz)
    · rename_i hxy
      have hyx : LexR y x := (lexLe_total x y).resolve_left hxy
      refine List.pairwise_cons.mpr ⟨fun z hz => ?_, ins_sorted x h.2⟩
      rcases List.mem_cons.mp ((ins_perm x ys).mem_iff.mp hz) with rfl | hz
      · exact hyx
      · exact h.1 z hz

theorem isort_sorted : ∀ l, (isort l).Pairwise LexR
  | [] => List.Pairwise.nil
  | x :: xs => ins_sorted x (isort_sorted xs)

/-- Two sorted lists with the same elements (as a multiset) are equal. -/
theorem sorted_perm_eq : ∀ {l m : List (List Nat)}, l.Pairwise LexR → m.Pairwise LexR →
    l.Perm m → l = m
  | [], _, _, _, h => (List.Perm.nil_eq h).symm ▸ rfl
  | _ :: _, [], _, _, h => absurd h.length_eq (by simp)
  | a :: l, b :: m, hl, hm, h => by
    rw [List.pairwise_cons] at hl hm
    have hab : a = b := by
      rcases List.mem_cons.mp (h.mem_iff.mp List.mem_cons_self) with e | ha
      · exact e
      · rcases List.mem_cons.mp (h.mem_iff.mpr List.mem_cons_self) with e | hb
        · exact e.symm
        · exact lexLe_antisymm (hl.1 b hb) (hm.1 a ha)
    subst hab
    rw [sorted_perm_eq hl.2 hm.2 h.cons_inv]

theorem isort_eq_of_perm {l m : List (List Nat)} (h : l.Perm m) : isort l = isort m :=
  sorted_perm_eq (isort_sorted l) (isort_sorted m)
    ((isort_perm l).trans (h.trans (isort_perm m).symm))

/-- Flatten a list of colours, each prefixed by its length. -/
def flat (l : List (List Nat)) : List Nat := l.flatMap fun c => c.length :: c

/-- The sorted multiset of `f` over all of `Fin k`, carried along a bijection. -/
theorem isort_map_bij {n k : Nat} (e : Bij (Fin n) (Fin k)) (f : Fin k → List Nat) :
    isort ((List.finRange k).map f) = isort ((List.finRange n).map (f ∘ e.toFun)) := by
  apply isort_eq_of_perm
  rw [← List.map_map]
  exact ((perm_map_bij e (List.Perm.refl _)).map f).symm

/-- Colours after `k` rounds: places, then transitions. -/
def FNet.wl (code : Λ → Nat) (F : FNet Λ) : Nat → (Fin F.nP → List Nat) × (Fin F.nT → List Nat)
  | 0 => (fun p => [F.m p], fun t => [code (F.label t)])
  | k + 1 =>
    let cP := (F.wl code k).1
    let cT := (F.wl code k).2
    (fun p => cP p ++ flat (isort ((List.finRange F.nT).map fun t =>
        cT t ++ [F.pre t p, F.post t p])),
     fun t => cT t ++ flat (isort ((List.finRange F.nP).map fun p =>
        cP p ++ [F.pre t p, F.post t p])))

/-- The colour-refinement invariant after `k` rounds. -/
def FNet.wlInv (code : Λ → Nat) (k : Nat) (F : FNet Λ) : List Nat :=
  F.nP :: F.nT :: (flat (isort ((List.finRange F.nP).map (F.wl code k).1)) ++
    flat (isort ((List.finRange F.nT).map (F.wl code k).2)))

/-- An isomorphism, given as its two bijections and the facts they preserve,
carries colours to colours at every round. -/
theorem FNet.wl_transport (code : Λ → Nat) {F G : FNet Λ}
    (eP : Bij (Fin F.nP) (Fin G.nP)) (eT : Bij (Fin F.nT) (Fin G.nT))
    (hpre : ∀ t p, G.pre (eT.toFun t) (eP.toFun p) = F.pre t p)
    (hpost : ∀ t p, G.post (eT.toFun t) (eP.toFun p) = F.post t p)
    (hlab : ∀ t, G.label (eT.toFun t) = F.label t)
    (hm : ∀ p, G.m (eP.toFun p) = F.m p) :
    ∀ k, (∀ p, (G.wl code k).1 (eP.toFun p) = (F.wl code k).1 p) ∧
         (∀ t, (G.wl code k).2 (eT.toFun t) = (F.wl code k).2 t) := by
  intro k
  induction k with
  | zero => exact ⟨fun p => by simp only [FNet.wl, hm], fun t => by simp only [FNet.wl, hlab]⟩
  | succ k ih =>
    obtain ⟨ihP, ihT⟩ := ih
    refine ⟨fun p => ?_, fun t => ?_⟩
    · simp only [FNet.wl]
      rw [isort_map_bij eT]
      simp only [Function.comp_def, ihP, ihT, hpre, hpost]
    · simp only [FNet.wl]
      rw [isort_map_bij eP]
      simp only [Function.comp_def, ihP, ihT, hpre, hpost]

/-- **Soundness of colour refinement.** Isomorphic nets have equal invariants
at every round.  (The converse fails: `wl_not_complete`.) -/
theorem FNet.wlInv_eq_of_iso (code : Λ → Nat) (k : Nat) {F G : FNet Λ}
    (h : Isomorphic F.toConf G.toConf) : F.wlInv code k = G.wlInv code k := by
  obtain ⟨i⟩ := h
  let eP : Bij (Fin F.nP) (Fin G.nP) := i.eP
  let eT : Bij (Fin F.nT) (Fin G.nT) := i.eT
  obtain ⟨hP, hT⟩ := FNet.wl_transport code eP eT i.pre i.post i.label i.mark k
  have nP : F.nP = G.nP := by
    have := (perm_map_bij eP (List.Perm.refl (List.finRange F.nP))).length_eq
    simpa using this
  have nT : F.nT = G.nT := by
    have := (perm_map_bij eT (List.Perm.refl (List.finRange F.nT))).length_eq
    simpa using this
  simp only [FNet.wlInv]
  rw [isort_map_bij eP (G.wl code k).1, isort_map_bij eT (G.wl code k).2]
  simp only [Function.comp_def, hP, hT, nP, nT]

/-- A directed `n`-cycle of places: transition `i` moves a token from place
`i` to place `i+1 mod n`; no tokens, all labels `0`. -/
def cycleNet (n : Nat) : FNet Nat where
  nP := n
  nT := n
  pre t p := if p.val = t.val then 1 else 0
  post t p := if p.val = (t.val + 1) % n then 1 else 0
  label _ := 0
  m _ := 0

/-- Two disjoint directed 3-cycles: places `0,1,2` and `3,4,5`. -/
def twoTriangles : FNet Nat where
  nP := 6
  nT := 6
  pre t p := if p.val = t.val then 1 else 0
  post t p := if p.val = 3 * (t.val / 3) + (t.val + 1) % 3 then 1 else 0
  label _ := 0
  m _ := 0

/-- Some place lies on a directed cycle of three transitions. -/
def HasTriangle (c : Conf Λ) : Prop :=
  ∃ (p p₁ p₂ : c.N.P) (t₁ t₂ t₃ : c.N.T),
    c.N.pre t₁ p ≠ 0 ∧ c.N.post t₁ p₁ ≠ 0 ∧ c.N.pre t₂ p₁ ≠ 0 ∧
    c.N.post t₂ p₂ ≠ 0 ∧ c.N.pre t₃ p₂ ≠ 0 ∧ c.N.post t₃ p ≠ 0

theorem ConfIso.hasTriangle {c d : Conf Λ} (i : ConfIso c d) : HasTriangle c → HasTriangle d := by
  rintro ⟨p, p₁, p₂, t₁, t₂, t₃, h₁, h₂, h₃, h₄, h₅, h₆⟩
  exact ⟨i.eP.toFun p, i.eP.toFun p₁, i.eP.toFun p₂, i.eT.toFun t₁, i.eT.toFun t₂,
    i.eT.toFun t₃, by rwa [i.pre], by rwa [i.post], by rwa [i.pre], by rwa [i.post],
    by rwa [i.pre], by rwa [i.post]⟩

theorem twoTriangles_hasTriangle : HasTriangle twoTriangles.toConf :=
  ⟨⟨0, by decide⟩, ⟨1, by decide⟩, ⟨2, by decide⟩, ⟨0, by decide⟩, ⟨1, by decide⟩,
    ⟨2, by decide⟩, by decide, by decide, by decide, by decide, by decide, by decide⟩

theorem cycle6_not_hasTriangle : ¬ HasTriangle (cycleNet 6).toConf := by
  rintro ⟨p, p₁, p₂, t₁, t₂, t₃, h₁, h₂, h₃, h₄, h₅, h₆⟩
  simp only [FNet.toConf, cycleNet, ne_eq, ite_eq_right_iff, Classical.not_imp] at h₁ h₂ h₃ h₄ h₅ h₆
  have := p.2; have := p₁.2; have := p₂.2; have := t₁.2; have := t₂.2; have := t₃.2
  omega

/-- A 6-cycle and two triangles are not isomorphic. -/
theorem cycle6_not_iso_twoTriangles :
    ¬ Isomorphic (cycleNet 6).toConf twoTriangles.toConf := by
  rintro ⟨i⟩
  exact cycle6_not_hasTriangle (i.symm.hasTriangle twoTriangles_hasTriangle)

/-! ### Uniform nets: every node of a kind gets one colour, at every round -/

theorem lexLe_append_left : ∀ (c x y : List Nat), lexLe (c ++ x) (c ++ y) = lexLe x y
  | [], _, _ => rfl
  | a :: c, x, y => by simp [lexLe, lexLe_append_left c x y]

theorem ins_map {f : List Nat → List Nat} (hf : ∀ a b, lexLe (f a) (f b) = lexLe a b)
    (x : List Nat) : ∀ L, ins (f x) (L.map f) = (ins x L).map f
  | [] => rfl
  | y :: ys => by
    simp only [List.map_cons, ins, hf]
    split
    · rfl
    · simp only [List.map_cons, ins_map hf x ys]

theorem isort_map {f : List Nat → List Nat} (hf : ∀ a b, lexLe (f a) (f b) = lexLe a b) :
    ∀ L, isort (L.map f) = (isort L).map f
  | [] => rfl
  | x :: xs => by simp only [List.map_cons, isort, isort_map hf xs, ins_map hf]

/-- The colours a uniform net gets: they depend only on the common marking
`cm`, the common label code `cl`, and the common sorted row and column
multisets `RP`, `RT`. -/
def uniformColour (cm cl : Nat) (RP RT : List (List Nat)) : Nat → List Nat × List Nat
  | 0 => ([cm], [cl])
  | k + 1 =>
    let u := uniformColour cm cl RP RT k
    (u.1 ++ flat (RP.map (u.2 ++ ·)), u.2 ++ flat (RT.map (u.1 ++ ·)))

/-- `N` is uniform: one marking, one label code, and every place's row
(pre, post over all transitions) and every transition's column (over all
places) has the same sorted multiset. -/
structure FNet.Uniform (code : Λ → Nat) (N : FNet Λ) (cm cl : Nat) (RP RT : List (List Nat)) :
    Prop where
  mark : ∀ p, N.m p = cm
  label : ∀ t, code (N.label t) = cl
  rows : ∀ p, isort ((List.finRange N.nT).map fun t => [N.pre t p, N.post t p]) = RP
  cols : ∀ t, isort ((List.finRange N.nP).map fun p => [N.pre t p, N.post t p]) = RT

theorem FNet.Uniform.wl {code : Λ → Nat} {N : FNet Λ} {cm cl : Nat} {RP RT : List (List Nat)}
    (h : N.Uniform code cm cl RP RT) :
    ∀ k, (∀ p, (N.wl code k).1 p = (uniformColour cm cl RP RT k).1) ∧
         (∀ t, (N.wl code k).2 t = (uniformColour cm cl RP RT k).2) := by
  intro k
  induction k with
  | zero => exact ⟨fun p => by simp [FNet.wl, uniformColour, h.mark],
                   fun t => by simp [FNet.wl, uniformColour, h.label]⟩
  | succ k ih =>
    obtain ⟨ihP, ihT⟩ := ih
    refine ⟨fun p => ?_, fun t => ?_⟩
    · simp only [FNet.wl, uniformColour, ihP, ihT]
      rw [show (List.finRange N.nT).map (fun t => (uniformColour cm cl RP RT k).2 ++
            [N.pre t p, N.post t p]) =
          ((List.finRange N.nT).map fun t => [N.pre t p, N.post t p]).map
            ((uniformColour cm cl RP RT k).2 ++ ·) by simp [List.map_map, Function.comp_def],
        isort_map (lexLe_append_left _), h.rows p]
    · simp only [FNet.wl, uniformColour, ihP, ihT]
      rw [show (List.finRange N.nP).map (fun p => (uniformColour cm cl RP RT k).1 ++
            [N.pre t p, N.post t p]) =
          ((List.finRange N.nP).map fun p => [N.pre t p, N.post t p]).map
            ((uniformColour cm cl RP RT k).1 ++ ·) by simp [List.map_map, Function.comp_def],
        isort_map (lexLe_append_left _), h.cols t]

/-- Two uniform nets with the same parameters and sizes have the same
colour-refinement invariant at every round. -/
theorem FNet.Uniform.wlInv_eq {code : Λ → Nat} {N M : FNet Λ} {cm cl : Nat}
    {RP RT : List (List Nat)} (hN : N.Uniform code cm cl RP RT) (hM : M.Uniform code cm cl RP RT)
    (nP : N.nP = M.nP) (nT : N.nT = M.nT) (k : Nat) : N.wlInv code k = M.wlInv code k := by
  obtain ⟨hNP, hNT⟩ := hN.wl k
  obtain ⟨hMP, hMT⟩ := hM.wl k
  simp only [FNet.wlInv]
  rw [List.map_congr_left (fun p _ => hNP p), List.map_congr_left (fun t _ => hNT t),
    List.map_congr_left (fun p _ => hMP p), List.map_congr_left (fun t _ => hMT t)]
  simp only [List.map_const', List.length_finRange, nP, nT]

/-- The common sorted row (and column) multiset of the two examples: four
`[0,0]`, one `[0,1]`, one `[1,0]`. -/
def cycRows : List (List Nat) := [[0, 0], [0, 0], [0, 0], [0, 0], [0, 1], [1, 0]]

theorem cycleNet6_uniform : (cycleNet 6).Uniform id 0 0 cycRows cycRows :=
  ⟨fun _ => rfl, fun _ => rfl, by decide, by decide⟩

theorem twoTriangles_uniform : twoTriangles.Uniform id 0 0 cycRows cycRows :=
  ⟨fun _ => rfl, fun _ => rfl, by decide, by decide⟩

/-- **Colour refinement is not complete**: the 6-cycle and the two triangles
agree on the invariant at **every** round, yet they are not isomorphic.
The exact canonical form separates them (`FNet.canon_eq_iff`). -/
theorem wl_not_complete :
    (∀ k, (cycleNet 6).wlInv id k = twoTriangles.wlInv id k) ∧
    ¬ Isomorphic (cycleNet 6).toConf twoTriangles.toConf :=
  ⟨cycleNet6_uniform.wlInv_eq twoTriangles_uniform rfl rfl, cycle6_not_iso_twoTriangles⟩

end Tense
end Pflow
