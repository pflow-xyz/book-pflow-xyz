import Lean
import PflowProofs.Examples.Finite

/-!
# Bit-encoded 1-safe nets: a reachability search that scales

Core Lean 4 only; no `sorry`, no new axioms.  `Finite.lean`'s `FinNet.reach`
keeps markings as functions and searches a list, so every membership test
compares markings place by place against everything seen: quadratic, and out
of the kernel's reach beyond a few hundred states.  This module is the same
idea for **1-safe** nets, built so that `decide +kernel` can check thousands
of states:

* a marking is a natural number, one bit per place (`BitNet.dec` reads it
  back as a marking), and a transition is a pair of bit masks, so enabling,
  firing and the contact check are `&&&`, `^^^`, `|||` on `Nat`, which the
  kernel evaluates with GMP;
* the kernel does not search.  The exporter searches and hands over a
  **certificate** (`Cert`): a binary search tree of the reachable numbers,
  each with its depth and the parent and transition it was reached by.  The
  kernel only checks it, node by node, so the check splits into chunks
  (`Cert.cut`, `Cert.check_of_cut`) that are separate declarations.  Kernel
  memory is held per declaration; one declaration over the whole tree runs
  out of memory on a few thousand states, and chunks of about a hundred do
  not.

Nothing here is trusted.  `BitNet.wf` (a Bool, decided per net) checks that
the masks say exactly what the net's `pre`/`post` say and that the encoding
covers every place.  `BitNet.certOK` checks every certificate entry: each
transition the step relation allows there fires contact-free (it never puts a
second token on a place, so the result is again a set of places) to a number
that is in the certificate; and each entry other than the initial one is the
firing of its recorded transition from its recorded parent, one level up.
From those two checks:

* `reach_sound`, `reach_complete`, `reach_iff`: the explored numbers decode
  to **exactly** the markings reachable under layer 7's guarded step
  `LNet.GStep` (with the guard below);
* `reach_nodup`, `dec_injOn`, `markings_nodup`: they decode without
  repetition, so `reach.length` **is** the number of reachable markings;
* `forall_reach`, `exists_reach`: a Bool check over the list is a theorem
  about every (some) reachable marking;
* `dec_le_one`: every reachable marking is 1-safe, by construction.

## Priority

`BitNet.pri t` lists transitions that **take priority** over `t`: `t` may fire
only when none of them is enabled.  `pri = fun _ => []` is the plain net
(`guard_nil`: the guard is then everywhere `true`, so the step is layer 2's
`MStep`).  A nonempty `pri` is how pflow's game search reads a net with
`auto` transitions (they "fire as soon as they are enabled, before anyone
chooses"): give every other transition the auto ones as its priority list.
The guard (`BitNet.guard`) is an `LNet.Guard` on markings, defined from the
net's own `pre`, so the theorems are about layer 7's `GStep` with that guard.
-/

namespace Pflow
namespace Examples

open Tense

/-! ## Reachability certificates -/

/-- A reachability certificate: a binary search tree of markings (as bit
sets), each entry `k` carrying its depth `d` (steps from the initial
marking), a parent marking `p` and the position `t` in the transition list of
the transition that leads from `p` to `k`.  The exporter computes it; the
kernel checks it (`BitNet.certOK`), so nothing about it is trusted. -/
inductive Cert where
  | tip
  | node (l : Cert) (k d p t : Nat) (r : Cert)

namespace Cert

/-- Search for a key; returns its depth. -/
def find : Cert → Nat → Option Nat
  | tip, _ => none
  | node l k d _ _ r, x => if x = k then some d else if x < k then l.find x else r.find x

/-- The entries, in order. -/
def toList : Cert → List (Nat × Nat × Nat × Nat)
  | tip => []
  | node l k d p t r => l.toList ++ (k, d, p, t) :: r.toList

def size : Cert → Nat
  | tip => 0
  | node l _ _ _ _ r => l.size + 1 + r.size

theorem length_toList : ∀ c : Cert, c.toList.length = c.size
  | tip => rfl
  | node l _ _ _ _ r => by
    simp only [toList, size, List.length_append, List.length_cons, length_toList l,
      length_toList r]
    omega

/-- **A key that is found is an entry**, with the depth found.  (No ordering
is needed for this direction.) -/
theorem find_sound : ∀ (c : Cert) (x d : Nat), c.find x = some d →
    ∃ p t, (x, d, p, t) ∈ c.toList
  | tip, _, _, h => by cases h
  | node l k d' p' t' r, x, d, h => by
    simp only [find] at h
    split at h
    · cases h; subst_vars; exact ⟨p', t', by simp [toList]⟩
    · split at h
      · obtain ⟨p, t, hm⟩ := find_sound l x d h
        exact ⟨p, t, by simp [toList, hm]⟩
      · obtain ⟨p, t, hm⟩ := find_sound r x d h
        exact ⟨p, t, by simp [toList, hm]⟩

/-- Check `q` at every entry, and that keys lie in `[lo, hi)` with the search
tree's order (left keys below the node's, right keys above). -/
def check (q : Nat → Nat → Nat → Nat → Bool) : Nat → Nat → Cert → Bool
  | _, _, tip => true
  | lo, hi, node l k d p t r =>
      decide (lo ≤ k) && decide (k < hi) && q k d p t && check q lo k l && check q (k + 1) hi r

variable {q : Nat → Nat → Nat → Nat → Bool}

theorem check_spec : ∀ {lo hi : Nat} {c : Cert}, check q lo hi c = true →
    ∀ e ∈ c.toList, q e.1 e.2.1 e.2.2.1 e.2.2.2 = true ∧ lo ≤ e.1 ∧ e.1 < hi
  | _, _, tip, _ => by simp [toList]
  | lo, hi, node l k d p t r, h => by
    simp only [check, Bool.and_eq_true, decide_eq_true_eq] at h
    obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, hl⟩, hr⟩ := h
    intro e he
    simp only [toList, List.mem_append, List.mem_cons] at he
    rcases he with he | rfl | he
    · have := check_spec hl e he; exact ⟨this.1, this.2.1, by omega⟩
    · exact ⟨h3, h1, h2⟩
    · have := check_spec hr e he; exact ⟨this.1, by omega, this.2.2⟩

/-- **The keys of a checked tree are strictly increasing**, so distinct. -/
theorem check_sorted : ∀ {lo hi : Nat} {c : Cert}, check q lo hi c = true →
    (c.toList.map (·.1)).Pairwise (· < ·)
  | _, _, tip, _ => by simp [toList]
  | lo, hi, node l k d p t r, h => by
    have h' := h
    simp only [check, Bool.and_eq_true, decide_eq_true_eq] at h'
    obtain ⟨⟨-, hl⟩, hr⟩ := h'
    simp only [toList, List.map_append, List.map_cons, List.pairwise_append,
      List.pairwise_cons, List.mem_map, List.mem_cons]
    refine ⟨check_sorted hl, ⟨?_, check_sorted hr⟩, ?_⟩
    · rintro _ ⟨e, he, rfl⟩; exact Nat.lt_of_lt_of_le (Nat.lt_succ_self _) (check_spec hr e he).2.1
    · rintro _ ⟨e, he, rfl⟩ _ (rfl | ⟨e', he', rfl⟩)
      · exact (check_spec hl e he).2.2
      · exact Nat.lt_of_lt_of_le (check_spec hl e he).2.2
          (Nat.le_of_lt (Nat.lt_of_lt_of_le (Nat.lt_succ_self _) (check_spec hr e' he').2.1))

theorem check_nodup {lo hi : Nat} {c : Cert} (h : check q lo hi c = true) :
    (c.toList.map (·.1)).Nodup :=
  (check_sorted h).imp fun h e => by subst e; exact Nat.lt_irrefl _ h

/-! ### Checking in chunks

The kernel's working memory grows with everything it evaluates in one
declaration, so a large certificate is checked as one theorem per subtree
below depth `j` (`cut`) plus one for the nodes above it (`checkTop`).
`check_of_cut` reassembles them. -/

/-- `check` on the nodes above depth `j` only. -/
def checkTop (q : Nat → Nat → Nat → Nat → Bool) : Nat → Nat → Nat → Cert → Bool
  | 0, _, _, _ => true
  | _ + 1, _, _, tip => true
  | j + 1, lo, hi, node l k d p t r =>
      decide (lo ≤ k) && decide (k < hi) && q k d p t && checkTop q j lo k l &&
        checkTop q j (k + 1) hi r

/-- The subtrees at depth `j`, each with its key bounds. -/
def cut : Nat → Nat → Nat → Cert → List (Nat × Nat × Cert)
  | 0, lo, hi, c => [(lo, hi, c)]
  | _ + 1, _, _, tip => []
  | j + 1, lo, hi, node l k _ _ _ r => cut j lo k l ++ cut j (k + 1) hi r

/-- Every chunk checks. -/
def chunksOK (q : Nat → Nat → Nat → Nat → Bool) : List (Nat × Nat × Cert) → Bool
  | [] => true
  | (a, b, s) :: l => check q a b s && chunksOK q l

theorem chunksOK_append : ∀ (l₁ l₂ : List (Nat × Nat × Cert)),
    chunksOK q (l₁ ++ l₂) = (chunksOK q l₁ && chunksOK q l₂)
  | [], _ => by simp [chunksOK]
  | (a, b, s) :: l, l₂ => by
    simp only [List.cons_append, chunksOK, chunksOK_append l l₂, Bool.and_assoc]

theorem check_of_cut : ∀ (j lo hi : Nat) (c : Cert), checkTop q j lo hi c = true →
    chunksOK q (cut j lo hi c) = true → check q lo hi c = true
  | 0, lo, hi, c, _, h => by simpa [cut, chunksOK] using h
  | _ + 1, _, _, tip, _, _ => rfl
  | j + 1, lo, hi, node l k d p t r, ht, hc => by
    simp only [checkTop, Bool.and_eq_true] at ht
    simp only [cut, chunksOK_append, Bool.and_eq_true] at hc
    obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, hl⟩, hr⟩ := ht
    simp only [check, h1, h2, h3, check_of_cut j _ _ l hl hc.1, check_of_cut j _ _ r hr hc.2,
      Bool.and_self]

end Cert

/-- The chunk at position `i` of a cut checks (and a position past the end is
vacuous). -/
def Cert.chunkAt (q : Nat → Nat → Nat → Nat → Bool) (l : List (Nat × Nat × Cert)) (i : Nat) : Bool :=
  match l[i]? with
  | some (a, b, s) => s.check q a b
  | none => true

/-! ## Big Bool checks in chunks

A Bool check over a range of numbers, `allRange f a n`, split into chunks the
kernel decides one declaration at a time (`#decide_range`), then joined. -/

/-- `f` holds at every number in `[a, a + n)`. -/
def allRange (f : Nat → Bool) : Nat → Nat → Bool
  | _, 0 => true
  | a, n + 1 => f a && allRange f (a + 1) n

theorem allRange_spec {f : Nat → Bool} : ∀ {a n : Nat}, allRange f a n = true →
    ∀ k, a ≤ k → k < a + n → f k = true
  | _, 0, _, _, h1, h2 => by omega
  | a, n + 1, h, k, h1, h2 => by
    simp only [allRange, Bool.and_eq_true] at h
    by_cases e : k = a
    · subst e; exact h.1
    · exact allRange_spec h.2 k (by omega) (by omega)

theorem allRange_add (f : Nat → Bool) : ∀ a n m,
    allRange f a (n + m) = (allRange f a n && allRange f (a + n) m)
  | a, 0, m => by simp [allRange]
  | a, n + 1, m => by
    rw [show n + 1 + m = (n + m) + 1 by omega]
    simp only [allRange, allRange_add f (a + 1) n m, Bool.and_assoc,
      show a + 1 + n = a + (n + 1) by omega]

/-- Join two adjacent checked ranges. -/
theorem allRange_join {f : Nat → Bool} {a n b m c : Nat} (h₁ : allRange f a n = true)
    (h₂ : allRange f b m = true) (hb : a + n = b) (hc : n + m = c) : allRange f a c = true := by
  subst hb hc; rw [allRange_add, h₁, h₂]; rfl

/-- Every chunk of a cut checks if every position does. -/
theorem chunksOK_of_allRange {q : Nat → Nat → Nat → Nat → Bool} {l : List (Nat × Nat × Cert)}
    (h : allRange (Cert.chunkAt q l) 0 l.length = true) : Cert.chunksOK q l = true := by
  have hi := allRange_spec h
  clear h
  induction l with
  | nil => rfl
  | cons e l ih =>
    obtain ⟨a, b, s⟩ := e
    simp only [Cert.chunksOK, Bool.and_eq_true]
    refine ⟨?_, ih fun k _ hk => ?_⟩
    · simpa [Cert.chunkAt] using hi 0 (Nat.le_refl 0) (by simp)
    · have := hi (k + 1) (by omega) (by simp; omega)
      simpa [Cert.chunkAt] using this

/-- How many numbers in `[a, a + n)` satisfy `f`. -/
def countRange (f : Nat → Bool) : Nat → Nat → Nat
  | _, 0 => 0
  | a, n + 1 => (if f a then 1 else 0) + countRange f (a + 1) n

theorem countRange_add (f : Nat → Bool) : ∀ a n m,
    countRange f a (n + m) = countRange f a n + countRange f (a + n) m
  | a, 0, m => by simp [countRange]
  | a, n + 1, m => by
    rw [show n + 1 + m = (n + m) + 1 by omega]
    simp only [countRange, countRange_add f (a + 1) n m, show a + 1 + n = a + (n + 1) by omega]
    omega

theorem countRange_join {f : Nat → Bool} {a n b m c x y z : Nat} (h₁ : countRange f a n = x)
    (h₂ : countRange f b m = y) (hb : a + n = b) (hc : n + m = c) (hz : x + y = z) :
    countRange f a c = z := by
  subst hb hc hz; rw [countRange_add, h₁, h₂]

theorem length_filter_range' (f : Nat → Bool) : ∀ a n,
    ((List.range' a n).filter f).length = countRange f a n
  | _, 0 => rfl
  | a, n + 1 => by
    simp only [List.range'_succ, List.filter_cons, countRange, ← length_filter_range' f (a + 1) n]
    split <;> simp; omega

open Lean Elab Command in
/-- `#decide_range name : f, n, size` proves `allRange f 0 n = true` as
`name`, by `decide +kernel` on chunks of `size` numbers (theorems `name_0`,
`name_1`, …), joined by `allRange_join` (theorems `name_upto_i`).  Each chunk
is its own declaration, so the kernel holds one chunk's terms at a time. -/
elab "#decide_range " nm:ident " : " f:term ", " n:num ", " sz:num : command => do
  let n := n.getNat
  let sz := sz.getNat
  let k := (n + sz - 1) / sz
  let base := nm.getId
  let lit (v : Nat) : TSyntax `term := ⟨Syntax.mkNumLit (toString v)⟩
  for i in [0:k] do
    let a := i * sz
    let len := min sz (n - a)
    let id := mkIdent (base.appendAfter s!"_{i}")
    elabCommand (← `(theorem $id : allRange $f $(lit a) $(lit len) = true := by decide +kernel))
    let up := mkIdent (base.appendAfter s!"_upto_{i}")
    if i = 0 then
      elabCommand (← `(theorem $up : allRange $f 0 $(lit len) = true := $id))
    else
      let prev := mkIdent (base.appendAfter s!"_upto_{i - 1}")
      elabCommand (← `(theorem $up : allRange $f 0 $(lit (a + len)) = true :=
        allRange_join $prev $id rfl rfl))
  let last := mkIdent (base.appendAfter s!"_upto_{k - 1}")
  elabCommand (← `(theorem $nm : allRange $f 0 $(lit n) = true := $last))

/-! ## Bit-encoded nets -/

/-- A finite presented net with a bit encoding of its markings: place `p` is
bit `idx p` of a number below `2 ^ width`, and transition `t` has input mask
`preM t` and output mask `postM t`.  `pri t` lists the transitions that take
priority over `t`; `n0` encodes the initial marking; `cert` is the claimed
reachable set with its parent links.  (`fuel`, from `FinNet`, is unused.) -/
structure BitNet (Λ : Type) extends FinNet Λ where
  idx : N.P → Nat
  width : Nat
  preM : N.T → Nat
  postM : N.T → Nat
  pri : N.T → List N.T
  n0 : Nat
  cert : Cert

namespace BitNet

variable {Λ : Type} (X : BitNet Λ)

/-- A number read as a marking: one token on place `p` iff bit `idx p` is set. -/
def dec (n : Nat) : X.N.Marking := fun p => if n.testBit (X.idx p) then 1 else 0

/-- `t` is enabled at `n`: every input bit is set. -/
def en (n : Nat) (t : X.N.T) : Bool := n &&& X.preM t == X.preM t

/-- Firing on bits: clear the inputs, set the outputs. -/
def fireN (n : Nat) (t : X.N.T) : Nat := (n ^^^ X.preM t) ||| X.postM t

/-- Contact-free: no output bit is already set once the inputs are cleared. -/
def cf (n : Nat) (t : X.N.T) : Bool := (n ^^^ X.preM t) &&& X.postM t == 0

/-- No transition with priority over `t` is enabled at `n`. -/
def allowed (n : Nat) (t : X.N.T) : Bool := (X.pri t).all fun t' => !X.en n t'

/-- The priority guard on markings: `t` may fire only when no transition in
`pri t` is enabled.  Defined from the net's `pre`, not from the masks. -/
def guard : X.N.Guard := fun t m =>
  (X.pri t).all fun t' => !decide (∀ p, p ∈ X.Ps → X.N.pre t' p ≤ m p)

/-- The certificate's check at one entry `k` (depth `d`, parent `p`, transition
number `t`): every allowed enabled transition at `k` is contact-free and leads
to a key of the certificate (**closure**); and `k` is `n0` at depth 0, or is
reached from its parent, itself an entry one level up, by transition `t`
(**soundness**). -/
def nodeOK (k d p t : Nat) : Bool :=
  (X.Ts.all fun tr => !(X.en k tr && X.allowed k tr) ||
    (X.cf k tr && (X.cert.find (X.fireN k tr)).isSome)) &&
  (if d = 0 then k == X.n0 else
    match X.cert.find p, X.Ts[t]? with
    | some dp, some tr =>
        dp + 1 == d && X.en p tr && X.allowed p tr && X.cf p tr && X.fireN p tr == k
    | _, _ => false)

/-- The certificate checks at every entry, its keys are an ordered search tree
below `2 ^ width`, and `n0` is a key. -/
def certOK : Bool :=
  X.cert.check X.nodeOK 0 (2 ^ X.width) && (X.cert.find X.n0).isSome

/-- The certified markings, as numbers. -/
def reach : List Nat := X.cert.toList.map (·.1)

/-- The encoding is faithful: indices in range and onto `[0, width)`, masks
below `2 ^ width` and equal to `pre`/`post`, `n0` encodes `m0`. -/
def wf : Bool :=
  (X.Ps.all fun p => decide (X.idx p < X.width)) &&
  ((List.range X.width).all fun i => X.Ps.any fun p => X.idx p == i) &&
  (X.Ts.all fun t => decide (X.preM t < 2 ^ X.width) && decide (X.postM t < 2 ^ X.width) &&
    X.Ps.all fun p =>
      (X.N.pre t p == if (X.preM t).testBit (X.idx p) then 1 else 0) &&
      (X.N.post t p == if (X.postM t).testBit (X.idx p) then 1 else 0)) &&
  decide (X.n0 < 2 ^ X.width) &&
  (X.Ps.all fun p => X.m0 p == X.dec X.n0 p)

/-! ### What `wf` gives -/

section WF

variable {X} (h : X.wf = true)
include h

private theorem wf_parts :
    (∀ p, X.idx p < X.width) ∧ (∀ i, i < X.width → ∃ p, X.idx p = i) ∧
    (∀ t, X.preM t < 2 ^ X.width ∧ X.postM t < 2 ^ X.width) ∧
    (∀ t p, X.N.pre t p = (if (X.preM t).testBit (X.idx p) then 1 else 0) ∧
      X.N.post t p = (if (X.postM t).testBit (X.idx p) then 1 else 0)) ∧
    X.n0 < 2 ^ X.width ∧ X.m0 = X.dec X.n0 := by
  simp only [wf, Bool.and_eq_true, List.all_eq_true, List.any_eq_true, decide_eq_true_eq,
    beq_iff_eq, List.mem_range] at h
  obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
  refine ⟨fun p => h1 p (X.hPs p), fun i hi => ?_, fun t => ?_, fun t p => ?_, h4,
    funext fun p => h5 p (X.hPs p)⟩
  · obtain ⟨p, -, hp⟩ := h2 i hi; exact ⟨p, hp⟩
  · exact ⟨(h3 t (X.hTs t)).1.1, (h3 t (X.hTs t)).1.2⟩
  · exact (h3 t (X.hTs t)).2 p (X.hPs p)

theorem pre_eq (t p) : X.N.pre t p = if (X.preM t).testBit (X.idx p) then 1 else 0 :=
  ((wf_parts h).2.2.2.1 t p).1

theorem post_eq (t p) : X.N.post t p = if (X.postM t).testBit (X.idx p) then 1 else 0 :=
  ((wf_parts h).2.2.2.1 t p).2

theorem m0_eq : X.m0 = X.dec X.n0 := (wf_parts h).2.2.2.2.2

theorem n0_lt : X.n0 < 2 ^ X.width := (wf_parts h).2.2.2.2.1

omit h in
private theorem testBit_high {x i : Nat} (hx : x < 2 ^ X.width) (hi : ¬ i < X.width) :
    x.testBit i = false :=
  Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by decide) (by omega)))

/-- A set bit of a number below `2 ^ width` is some place's bit. -/
theorem bit_place {x i : Nat} (hx : x < 2 ^ X.width) (hb : x.testBit i = true) :
    ∃ p, X.idx p = i := by
  by_cases hi : i < X.width
  · exact (wf_parts h).2.1 i hi
  · rw [testBit_high hx hi] at hb; cases hb

theorem fireN_lt {n : Nat} (hn : n < 2 ^ X.width) (t) : X.fireN n t < 2 ^ X.width :=
  Nat.or_lt_two_pow (Nat.xor_lt_two_pow hn ((wf_parts h).2.2.1 t).1) ((wf_parts h).2.2.1 t).2

/-- **Enabling on markings is the mask test on bits.** -/
theorem enabled_iff (n : Nat) (t) : X.N.Enabled t (X.dec n) ↔ X.en n t = true := by
  simp only [LNet.Enabled, en, beq_iff_eq]
  constructor
  · intro he
    apply Nat.eq_of_testBit_eq
    intro i
    rw [Nat.testBit_and]
    cases hb : (X.preM t).testBit i
    · simp
    · obtain ⟨p, rfl⟩ := bit_place h ((wf_parts h).2.2.1 t).1 hb
      have := he p
      rw [pre_eq h, hb] at this
      simp only [dec, if_true] at this
      split at this
      · rename_i hn; simp [hn]
      · omega
  · intro he p
    rw [pre_eq h]
    split
    · rename_i hb
      have := congrArg (fun x => x.testBit (X.idx p)) he
      simp only [Nat.testBit_and, hb, Bool.and_true] at this
      simp [dec, this]
    · exact Nat.zero_le _

/-- **Firing on markings is firing on bits**, when contact-free. -/
theorem fire_eq {n : Nat} {t} (he : X.en n t = true) (hc : X.cf n t = true) :
    X.N.fire t (X.dec n) = X.dec (X.fireN n t) := by
  have he' := (enabled_iff h n t).mpr he
  simp only [cf, beq_iff_eq] at hc
  funext p
  have hcp := congrArg (fun x => x.testBit (X.idx p)) hc
  have hep := he' p
  simp only [Nat.testBit_and, Nat.testBit_xor, Nat.zero_testBit] at hcp
  simp only [LNet.fire, dec, fireN, Nat.testBit_or, Nat.testBit_xor]
  rw [pre_eq h, post_eq h]
  rw [pre_eq h] at hep
  simp only [dec] at hep
  cases b1 : n.testBit (X.idx p) <;> cases b2 : (X.preM t).testBit (X.idx p) <;>
    cases b3 : (X.postM t).testBit (X.idx p) <;> simp_all

/-- **The priority guard on markings is the bit test.** -/
theorem guard_eq (n : Nat) (t) : X.guard t (X.dec n) = X.allowed n t := by
  simp only [guard, allowed]
  congr 1
  funext t'
  congr 1
  rw [Bool.eq_iff_iff, decide_eq_true_iff, ← enabled_iff h n t']
  exact ⟨fun hh p => hh p (X.hPs p), fun hh p _ => hh p⟩

/-- **Distinct numbers below `2 ^ width` are distinct markings.** -/
theorem dec_inj {a b : Nat} (ha : a < 2 ^ X.width) (hb : b < 2 ^ X.width)
    (e : X.dec a = X.dec b) : a = b := by
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < X.width
  · obtain ⟨p, rfl⟩ := (wf_parts h).2.1 i hi
    have := congrFun e p
    simp only [dec] at this
    cases h1 : a.testBit (X.idx p) <;> cases h2 : b.testBit (X.idx p) <;> simp_all
  · rw [testBit_high ha hi, testBit_high hb hi]

end WF

/-- Every decoded marking is 1-safe. -/
theorem dec_le_one (n : Nat) (p) : X.dec n p ≤ 1 := by
  simp only [dec]; split <;> omega

/-- With no priorities the guard is everywhere `true`: the plain net. -/
theorem guard_nil (hp : ∀ t, X.pri t = []) : X.guard = fun _ _ => true := by
  funext t m; simp [guard, hp]

/-! ### The certificate is the reachable set -/

section Reach

variable {X} (h : X.wf = true) (hc : X.certOK = true)
include h hc

omit h in
private theorem cert_parts :
    X.cert.check X.nodeOK 0 (2 ^ X.width) = true ∧ (X.cert.find X.n0).isSome = true := by
  simpa [certOK] using hc

omit h in
/-- Every entry's key is below `2 ^ width` and passes `nodeOK`. -/
private theorem entry_ok {e : Nat × Nat × Nat × Nat} (he : e ∈ X.cert.toList) :
    X.nodeOK e.1 e.2.1 e.2.2.1 e.2.2.2 = true ∧ e.1 < 2 ^ X.width :=
  have := Cert.check_spec (cert_parts hc).1 e he
  ⟨this.1, this.2.2⟩

/-- **Soundness**: every certified number is below `2 ^ width` and decodes to
a reachable marking.  By strong induction on the depth: an entry's parent is
an entry one level up. -/
theorem reach_sound :
    ∀ n ∈ X.reach, n < 2 ^ X.width ∧ RReach (X.N.GStep X.guard) X.m0 (X.dec n) := by
  have key : ∀ d, ∀ e ∈ X.cert.toList, e.2.1 = d →
      RReach (X.N.GStep X.guard) X.m0 (X.dec e.1) := by
    intro d
    induction d using Nat.strongRecOn with
    | _ d ih =>
      intro ⟨k, d', p, t⟩ he hd
      simp only at hd
      subst hd
      have hok := (entry_ok hc he).1
      simp only [nodeOK, Bool.and_eq_true] at hok
      have hpar := hok.2
      split at hpar
      · rename_i h0
        simp only [beq_iff_eq] at hpar
        simp only [hpar, ← m0_eq h]
        exact .refl
      · split at hpar
        · rename_i dp tr hfind hget
          simp only [Bool.and_eq_true, beq_iff_eq] at hpar
          obtain ⟨⟨⟨⟨hdp, hen⟩, hal⟩, hcf⟩, hk⟩ := hpar
          obtain ⟨p', t', hpe⟩ := Cert.find_sound _ _ _ hfind
          have rp := ih dp (by omega) _ hpe rfl
          refine rp.step ⟨tr, (enabled_iff h p tr).mpr hen, ?_, rfl, ?_⟩
          · rw [guard_eq h]; exact hal
          · simp only; rw [fire_eq h hen hcf, hk]
        · cases hpar
  intro n hn
  obtain ⟨e, he, rfl⟩ := List.mem_map.mp hn
  exact ⟨(entry_ok hc he).2, key _ e he rfl⟩

/-- **Completeness**: every reachable marking is the decoding of a certified
number. -/
theorem reach_complete {m : X.N.Marking}
    (hm : RReach (X.N.GStep X.guard) X.m0 m) : ∃ n ∈ X.reach, X.dec n = m := by
  induction hm with
  | refl =>
    have := (cert_parts hc).2
    rw [Option.isSome_iff_exists] at this
    obtain ⟨d, hd⟩ := this
    obtain ⟨p, t, he⟩ := Cert.find_sound _ _ _ hd
    exact ⟨X.n0, List.mem_map.mpr ⟨_, he, rfl⟩, (m0_eq h).symm⟩
  | step _ hs ih =>
    obtain ⟨n, hn, rfl⟩ := ih
    obtain ⟨⟨k, d, p, t⟩, he, rfl⟩ := List.mem_map.mp hn
    obtain ⟨tr, hen, hg, -, rfl⟩ := hs
    have hen' := (enabled_iff h k tr).mp hen
    rw [guard_eq h] at hg
    have hok := (entry_ok hc he).1
    simp only [nodeOK, Bool.and_eq_true, List.all_eq_true, Bool.or_eq_true,
      Bool.not_eq_true'] at hok
    rcases hok.1 tr (X.hTs tr) with hno | ⟨hcf, hfind⟩
    · simp only [Bool.and_eq_false_iff] at hno
      rcases hno with hno | hno
      · rw [hno] at hen'; cases hen'
      · rw [hno] at hg; cases hg
    · rw [Option.isSome_iff_exists] at hfind
      obtain ⟨d', hd'⟩ := hfind
      obtain ⟨p', t', he'⟩ := Cert.find_sound _ _ _ hd'
      exact ⟨_, List.mem_map.mpr ⟨_, he', rfl⟩, (fire_eq h hen' hcf).symm⟩

/-- **The certificate is exactly the reachable set**, decoded. -/
theorem reach_iff (m : X.N.Marking) :
    RReach (X.N.GStep X.guard) X.m0 m ↔ ∃ n ∈ X.reach, X.dec n = m :=
  ⟨reach_complete h hc, fun ⟨n, hn, e⟩ => e ▸ (reach_sound h hc n hn).2⟩

omit h in
theorem reach_nodup : X.reach.Nodup := Cert.check_nodup (cert_parts hc).1

/-- Decoding is injective on the certified list. -/
theorem dec_injOn : ∀ a ∈ X.reach, ∀ b ∈ X.reach, X.dec a = X.dec b → a = b :=
  fun a ha b hb => dec_inj h (reach_sound h hc a ha).1 (reach_sound h hc b hb).1

omit h hc in
theorem nodup_map_of_injOn {α β : Type} {f : α → β} :
    ∀ l : List α, (∀ a ∈ l, ∀ b ∈ l, f a = f b → a = b) → l.Nodup → (l.map f).Nodup
  | [], _, _ => List.nodup_nil
  | a :: l, hi, hn => by
    rw [List.nodup_cons] at hn
    rw [List.map_cons, List.nodup_cons]
    refine ⟨fun hm => ?_, nodup_map_of_injOn l
      (fun x hx y hy => hi x (List.mem_cons_of_mem _ hx) y (List.mem_cons_of_mem _ hy)) hn.2⟩
    obtain ⟨b, hb, e⟩ := List.mem_map.mp hm
    exact hn.1 (hi b (List.mem_cons_of_mem _ hb) a List.mem_cons_self e ▸ hb)

/-- **Counting.**  The decoded list has no repeats and its members are exactly
the reachable markings, so its length (`reach.length`, the certificate's
`size`) is the number of reachable markings. -/
theorem markings_nodup : (X.reach.map X.dec).Nodup :=
  nodup_map_of_injOn _ (dec_injOn h hc) (reach_nodup hc)

theorem mem_markings_iff (m : X.N.Marking) :
    RReach (X.N.GStep X.guard) X.m0 m ↔ m ∈ X.reach.map X.dec := by
  rw [reach_iff h hc, List.mem_map]

omit h hc in
theorem reach_length : X.reach.length = X.cert.size := by
  simp [reach, Cert.length_toList]

/-- A property of every certified number holds at every reachable marking. -/
theorem forall_reach {q : X.N.Marking → Prop} (hq : ∀ n ∈ X.reach, q (X.dec n)) :
    ∀ m, RReach (X.N.GStep X.guard) X.m0 m → q m := by
  intro m hm
  obtain ⟨n, hn, rfl⟩ := reach_complete h hc hm
  exact hq n hn

/-- A Bool check over the certificate (`Cert.check`, possibly in chunks) holds
at every reachable marking. -/
theorem forall_reach_check {q : X.N.Marking → Bool} {lo hi : Nat}
    (hq : X.cert.check (fun n _ _ _ => q (X.dec n)) lo hi = true) :
    ∀ m, RReach (X.N.GStep X.guard) X.m0 m → q m = true :=
  forall_reach h hc fun n hn => by
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp hn
    exact (Cert.check_spec hq e he).1

end Reach

/-- A Bool check true at some certified number holds at some reachable
marking. -/
theorem exists_reach {X : BitNet Λ} (h : X.wf = true) (hc : X.certOK = true) {q : X.N.Marking → Bool}
    (hq : (X.reach.any fun n => q (X.dec n)) = true) :
    ∃ m, RReach (X.N.GStep X.guard) X.m0 m ∧ q m = true := by
  obtain ⟨n, hn, hq⟩ := List.any_eq_true.mp hq
  exact ⟨_, (reach_sound h hc n hn).2, hq⟩

end BitNet

open Lean Elab Command in
/-- `#decide_count name : f, n, size` proves `countRange f 0 n = c` as `name`,
by `decide +kernel` on chunks of `size` numbers, joined by `countRange_join`.
Each chunk's count is computed by evaluating it while elaborating and is then
re-checked by the kernel, so the evaluation is not trusted. -/
elab "#decide_count " nm:ident " : " f:term ", " n:num ", " sz:num : command => do
  let n := n.getNat
  let sz := sz.getNat
  let k := (n + sz - 1) / sz
  let base := nm.getId
  let lit (v : Nat) : TSyntax `term := ⟨Syntax.mkNumLit (toString v)⟩
  let mut total := 0
  for i in [0:k] do
    let a := i * sz
    let len := min sz (n - a)
    let c ← liftTermElabM do
      let e ← Term.elabTerm (← `(countRange $f $(lit a) $(lit len))) (some (mkConst ``Nat))
      Term.synthesizeSyntheticMVarsNoPostponing
      let e ← instantiateMVars e
      unsafe Meta.evalExpr Nat (mkConst ``Nat) e
    let id := mkIdent (base.appendAfter s!"_{i}")
    elabCommand (← `(theorem $id : countRange $f $(lit a) $(lit len) = $(lit c) := by
      decide +kernel))
    let up := mkIdent (base.appendAfter s!"_upto_{i}")
    if i = 0 then
      elabCommand (← `(theorem $up : countRange $f 0 $(lit len) = $(lit c) := $id))
    else
      let prev := mkIdent (base.appendAfter s!"_upto_{i - 1}")
      elabCommand (← `(theorem $up : countRange $f 0 $(lit (a + len)) = $(lit (total + c)) :=
        countRange_join $prev $id rfl rfl rfl))
    total := total + c
  let last := mkIdent (base.appendAfter s!"_upto_{k - 1}")
  elabCommand (← `(theorem $nm : countRange $f 0 $(lit n) = $(lit total) := $last))

end Examples
end Pflow
