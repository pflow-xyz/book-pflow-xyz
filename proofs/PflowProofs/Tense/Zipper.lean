import PflowProofs.Tense.PflowQTT
import PflowProofs.Tense.Canonicity

/-!
# The zipper `W(M) = 𝓛 × M × 𝓡` as a type (layer 4)

Core Lean 4 only (no mathlib, no Std/Batteries).  Built on the rebuilt
`Tense/PflowQTT.lean` (the hole's type and the grades) and on layer 3's
`Tense/Canonicity.lean` (the behaviour object `Z`, here `Final Λ`).

## The tense reading

A running net `N` is a zipper `W N` with three fields (`W.left`, `W.hole`,
`W.right`), one per tense:

* **PAST = induction on `𝓛`.**  `Left N` is an *inductive* type: an initial
  marking followed by a snoc-list of fired transitions (the latest outermost,
  as in Huet's path).  Its QTT grade lives on it: `Left.grade w` is the
  tropical product of the token weights of the history (`grade_eq_wsum`), and
  it is *the* grade PflowQTT assigns: the history read as a past term
  `x : mark ⊢ l.term : mark` is well typed with grade vector
  `basis (l.grade w) 0` (`Left.typed`) and with no other (`Left.grade_unique`,
  from `QTT.past_grade`).
* **PRESENT = the marking type.**  The hole has type `Ty.el N .mark`, the
  interpretation in `N` of PflowQTT's *primitive* type `Ty.mark`
  (`Ty.el` sends `mark` to `N.Marking`, `obs` to `Prop`, `fn` to functions).
  This is by definition `N.Marking`: the primitive status of the marking is a
  fact about the syntax (PflowQTT's `Ty`), and here the hole is typed by its
  interpretation rather than by a free parameter.
* **FUTURE = coinduction on `𝓡`.**  The right context is an element of layer
  3's `Z = Final Λ`, the limit of the terminal sequence, whose coalgebra
  structure `stepZ` is its destructor.  A *coherent* zipper (`W.Coherent`) has
  `right = Conf.beh ⟨N, hole⟩`, and that is forced: the zipper's moves form a
  coalgebra (`W.Move`), the right field is the zipper's own behaviour
  (`unfoldω_move`), and it is the unique coalgebra morphism into `Z` on
  coherent zippers (`right_unique`, from `final_unique`).  Equality on `𝓡` is
  bisimilarity of the present (`right_eq_iff_bisimilar`).

## What is proved (no `sorry`)

* **plug / focus.**  The "unzipped" object is a flat run `Run N` (initial
  marking, firing sequence oldest first, final marking, proof it fires).
  `focus : Run N → W N` zips a run up with the hole at its end; `plug` flattens
  a coherent zipper.  `plug_focus` (`plug ∘ focus = id`, all runs) and
  `focus_plug` (`focus ∘ plug = id`, all coherent zippers);
  `coherent_iff_focus`: the coherent zippers are exactly the image of `focus`.
  These say the snoc form and the flat form carry the same data; the content
  is that `Left.Reaches` (from the back) and `QTT.Fires` (from the front) agree
  (`reaches_iff_fires`) and that the right field is determined.
* **Moving forward fires.**  `W.fwd z t` appends `t` to `𝓛`, fires `t` in the
  hole and unfolds the new marking in `Z`.  `fwd_coherent_iff`: from a
  coherent zipper the result is coherent iff `t` is enabled.
  `hole_isHom`: the hole projection is a coalgebra morphism from zipper moves
  to the net's `Conf.Step` (an iff in both directions).  `focus_snoc`: moving
  forward is extending the run.  `Left.reaches_snoc` is the zipper form of
  PflowQTT's `Zip.focus_step`, and `Left.focus_term` identifies the two.
* **Moving back un-fires.**  `W.back` pops the last transition and computes
  the previous marking *locally* from the hole (`unfire`: subtract `post`, add
  `pre`), not by replaying the history.  `back_fwd` and `fwd_back` are the two
  inverse laws (on coherent zippers, `t` enabled, resp. `t` the last entry);
  `back_coherent`; `back_spec` says the new hole is the marking before the last
  firing.
* **Grades.**  `grade_eq_wsum`, `grade_eq_sigma`, and `Left.typed` /
  `Left.grade_unique` (the grade is PflowQTT's grade of the history term).
  `grade_fwd` and `grade_back` (a move multiplies / divides the grade by
  `fin (w t)`) are definitional and listed only for completeness.
* **Right context.**  `right_fwd` (after a move the right context is an
  `a`-derivative of the old one, `stepZ`), `right_derivatives` (with finitely
  many transitions, every `a`-derivative arises from a move), `right_unique`
  and `right_eq_iff_bisimilar`.
* **Asymmetry.**  `coherent_ext`: a coherent zipper is determined by its left
  context (firing is deterministic).  The converse fails:
  `left_not_determined` gives two coherent zippers with the same hole and the
  same right context but different histories.  The future is a function of the
  present (`right_determined`, definitional given coherence); the past is not.

## Honest scope

* `Ty.el N .mark` reduces to `N.Marking` by `rfl`; we claim no more than that
  the hole is typed by the interpretation of the primitive syntactic type.
* The right field is a *field* of the raw product `W N`; coherence is a
  predicate, not baked into the type.  This keeps `W N` literally
  `𝓛 × M × 𝓡` and makes "focus ∘ plug = id exactly on coherent zippers"
  a statement rather than a tautology.  `right_determined` is immediate from
  the definition of coherence and is labelled so.
* `W.fwd` computes the new right context as `Conf.beh` of the new hole: `Z`
  has no computable derivative (the `a`-derivatives of a behaviour are a set),
  so the derivative law is a theorem (`right_fwd`, `right_derivatives`), not a
  definition.
* `W.back` at the start of history returns the zipper unchanged (no past to
  undo); its laws are stated for a non-empty left context.
* `plug`/`focus` put the hole at the *end* of a run (the present).  Positions
  inside a run are reached with `back`.
* The comonad structure on the zipper (`LEAN-ROADMAP.md` L18) is not stated.

## Prior work (see `PRIOR-WORK.md`, layer 4)

The zipper and its plug/focus laws are Huet's (JFP 1997 ◦); the left context
as a one-hole context is McBride's derivative (2001 ✔) and Abbott–Altenkirch–
Ghani–McBride (2003 ✔, 2005 ✔); zippers over coinductive structure as comonads
are Uustalu–Vene (2008 ✔).  Local reversibility of P/T firing (`unfire`) is the
elementary case of reversible nets (Melgratti–Mezzina–Ulidowski, LMCS 2020 ◦).
✔/◦ are as in `PRIOR-WORK.md`: checked in the survey / cited from memory.
All of that is **known** and reproved here from the statements.  What the
survey did not find (so "possibly novel", not "new"): the particular
assignment in one structure of an *inductive* history graded in the tropical
QTT, a hole typed by the *primitive* marking type, and a *coinductive* future
in the terminal-sequence limit `Z`, with each part's equality being its own
tense's equality (trace / iso / bisimilarity).
-/

namespace Pflow
namespace Tense
namespace Zipper

open Trop QTT

universe u

variable {Λ : Type}

/-! ## The hole: the interpretation of the primitive type `Ty.mark` -/

/-- The intended interpretation of PflowQTT's types in a net `N`: the primitive
type `mark` denotes the markings of `N`, `obs` denotes propositions (an
observation is a verdict on a marking), `fn π A B` denotes functions (the
grade is erased by the interpretation). -/
def Ty.el (N : LNet Λ) : QTT.Ty → Type
  | .mark => N.Marking
  | .obs => Prop
  | .fn _ A B => Ty.el N A → Ty.el N B

/-- By definition the hole's type is the marking type (stated, not hidden). -/
theorem Ty.el_mark (N : LNet Λ) : Ty.el N .mark = N.Marking := rfl

/-! ## The left context: an inductive history -/

/-- The left context: an initial marking, then transitions fired in order, the
latest outermost (a snoc-list, Huet's path). -/
inductive Left (N : LNet Λ) : Type
  | start (m₀ : N.Marking) : Left N
  | snoc (l : Left N) (t : N.T) : Left N

variable {N : LNet Λ}

namespace Left

/-- The initial marking. -/
def base : Left N → N.Marking
  | start m₀ => m₀
  | snoc l _ => l.base

/-- The history as a list, oldest first. -/
def toList : Left N → List N.T
  | start _ => []
  | snoc l t => l.toList ++ [t]

/-- From an initial marking and a list (oldest first) to a left context. -/
def ofList (m₀ : N.Marking) (h : List N.T) : Left N := h.foldl snoc (start m₀)

theorem foldl_base (h : List N.T) : ∀ l : Left N, (h.foldl snoc l).base = l.base := by
  induction h with
  | nil => intro _; rfl
  | cons t h ih => intro l; exact (ih (snoc l t)).trans rfl

theorem foldl_toList (h : List N.T) :
    ∀ l : Left N, (h.foldl snoc l).toList = l.toList ++ h := by
  induction h with
  | nil => intro _; simp
  | cons t h ih => intro l; rw [List.foldl_cons, ih]; simp [toList]

@[simp] theorem base_ofList (m₀ : N.Marking) (h : List N.T) : (ofList m₀ h).base = m₀ :=
  foldl_base h _

@[simp] theorem toList_ofList (m₀ : N.Marking) (h : List N.T) : (ofList m₀ h).toList = h := by
  simp [ofList, foldl_toList, toList]

theorem ofList_snoc (m₀ : N.Marking) (h : List N.T) (t : N.T) :
    ofList m₀ (h ++ [t]) = snoc (ofList m₀ h) t := by
  simp [ofList, List.foldl_append]

@[simp] theorem ofList_toList : ∀ l : Left N, ofList l.base l.toList = l
  | start _ => rfl
  | snoc l t => by rw [toList, base, ofList_snoc, ofList_toList l]

/-- The marking a history reaches: replay it, each transition enabled when it
fires. -/
inductive Reaches : Left N → N.Marking → Prop
  | start (m₀ : N.Marking) : Reaches (Left.start m₀) m₀
  | snoc {l : Left N} {m : N.Marking} {t : N.T} :
      Reaches l m → N.Enabled t m → Reaches (Left.snoc l t) (N.fire t m)

theorem reaches_start {m₀ m : N.Marking} : (start m₀ : Left N).Reaches m ↔ m = m₀ := by
  constructor
  · intro h; cases h; rfl
  · rintro rfl; exact Reaches.start _

/-- **The zipper form of `Zip.focus_step`**: the hole after `t` is `t` fired in
the hole before, when enabled. -/
theorem reaches_snoc {l : Left N} {t : N.T} {m'' : N.Marking} :
    (snoc l t).Reaches m'' ↔ ∃ m', l.Reaches m' ∧ N.Enabled t m' ∧ m'' = N.fire t m' := by
  constructor
  · intro h; cases h with | snoc hl he => exact ⟨_, hl, he, rfl⟩
  · rintro ⟨m', hl, he, rfl⟩; exact Reaches.snoc hl he

/-- Firing is deterministic, so a history reaches at most one marking. -/
theorem Reaches.functional : ∀ {l : Left N} {m m' : N.Marking},
    l.Reaches m → l.Reaches m' → m = m'
  | Left.start _, _, _, h₁, h₂ => (reaches_start.mp h₁).trans (reaches_start.mp h₂).symm
  | Left.snoc _ _, _, _, h₁, h₂ => by
    obtain ⟨a, ha, _, rfl⟩ := reaches_snoc.mp h₁
    obtain ⟨b, hb, _, rfl⟩ := reaches_snoc.mp h₂
    rw [Reaches.functional ha hb]

/-- Replaying from the back (`Reaches`) and firing from the front (`Fires`)
agree. -/
theorem reaches_iff_fires : ∀ (l : Left N) (m : N.Marking),
    l.Reaches m ↔ QTT.Fires N l.base l.toList m
  | start m₀, m => by
    rw [reaches_start]
    constructor
    · rintro rfl; exact QTT.Fires.nil _
    · intro h; cases h; rfl
  | snoc l t, m => by
    rw [reaches_snoc]
    constructor
    · rintro ⟨m', hl, he, rfl⟩
      exact ((reaches_iff_fires l m').mp hl).snoc he
    · intro h
      obtain ⟨m₁, h₁, he, rfl⟩ := QTT.Fires.of_snoc h
      exact ⟨m₁, (reaches_iff_fires l m₁).mpr h₁, he, rfl⟩

/-- The history's labels form a trace of the initial configuration (the PAST
equality's object). -/
theorem Reaches.trace {l : Left N} {m : N.Marking} (h : l.Reaches m) :
    Trace ⟨N, l.base⟩ (l.toList.map N.label) :=
  ((reaches_iff_fires l m).mp h).trace

/-! ### The grade on the left context -/

/-- The QTT grade of a history: the tropical product of its token weights. -/
def grade (w : N.T → Nat) : Left N → Trop
  | start _ => one
  | snoc l t => grade w l ⊠ fin (w t)

theorem grade_eq_wsum (w : N.T → Nat) : ∀ l : Left N, l.grade w = wsum w l.toList
  | start _ => rfl
  | snoc l t => by
    rw [grade, grade_eq_wsum w l, toList, wsum_append]
    simp [wsum, tprod_cons, tprod_nil]

/-- The grade is the max-plus summary of the one-history language `{l}`. -/
theorem grade_eq_sigma (w : N.T → Nat) (l : Left N) : l.grade w = sigma w [l.toList] := by
  rw [grade_eq_wsum]; simp [sigma]

/-! ### The left context as a PflowQTT past term -/

variable {O : Type}

/-- The history read as a past term `x : mark ⊢ l.term : mark`, latest
transition outermost. -/
def term : Left N → QTT.Tm N.T O
  | start _ => .var 0
  | snoc l t => .app (.fire t) l.term

theorem term_isPast : ∀ l : Left N, QTT.IsPast (l.term (O := O))
  | start _ => QTT.IsPast.init
  | snoc l t => QTT.IsPast.fire t (term_isPast l)

theorem term_eq_ofHistRev : ∀ l : Left N, l.term (O := O) = QTT.ofHistRev l.toList.reverse
  | start _ => rfl
  | snoc l t => by simp [term, toList, QTT.ofHistRev, term_eq_ofHistRev l]

theorem hist_term (l : Left N) : QTT.hist (l.term (O := O)) = [l.toList] := by
  rw [term_eq_ofHistRev, QTT.hist_ofHistRev, List.reverse_reverse]

/-- **The left context is well typed at its grade**: with the hole variable
`x : mark` at position 0, the history is a past term whose grade vector is its
grade at `x` and `0` elsewhere. -/
theorem typed (w : N.T → Nat) {Γ : Nat → QTT.Ty} (hΓ : Γ 0 = .mark) :
    ∀ l : Left N, QTT.Has w .present Γ (QTT.basis (l.grade w) 0) (l.term (O := O)) .mark
  | start _ => QTT.Has.var hΓ (by simp [QTT.Mode.scale, grade])
  | snoc l t => by
    refine QTT.Has.app (QTT.Has.fire rfl) (typed w hΓ l) ?_
    funext j
    simp only [QTT.vadd, QTT.vsmul, QTT.basis, QTT.vzero, grade]
    split
    · rw [bot_add, mul_comm]
    · simp

/-- **And at no other grade** (PflowQTT's `past_grade`): every typing of the
history has grade vector `basis (l.grade w) 0`. -/
theorem grade_unique (w : N.T → Nat) {Γ : Nat → QTT.Ty} {γ : QTT.GVec} (l : Left N)
    (h : QTT.Has w .present Γ γ (l.term (O := O)) .mark) :
    γ = QTT.basis (l.grade w) 0 := by
  rw [QTT.past_grade (term_isPast l) h, hist_term, grade_eq_sigma]

/-- The history as PflowQTT's zipper `Zip` (initial marking, past term). -/
def toZip (l : Left N) : QTT.Zip N O := ⟨l.base, l.term⟩

/-- A forward move on `Left` is PflowQTT's `Zip.step` (definitional). -/
theorem toZip_snoc (l : Left N) (t : N.T) :
    (snoc l t).toZip (O := O) = (l.toZip (O := O)).step t := rfl

/-- **PflowQTT's focus is `Reaches`**: the marking in `Zip`'s hole is the one
the history reaches. -/
theorem focus_term : ∀ (l : Left N) (m : N.Marking),
    (l.toZip (O := O)).Focus m ↔ l.Reaches m
  | start m₀, m => by
    rw [reaches_start]
    constructor
    · intro h; cases h; rfl
    · rintro rfl; exact QTT.Runs.init
  | snoc l t, m => by
    rw [toZip_snoc, QTT.Zip.focus_step, reaches_snoc]
    constructor
    · rintro ⟨m', h, he, rfl⟩; exact ⟨m', (focus_term l m').mp h, he, rfl⟩
    · rintro ⟨m', h, he, rfl⟩; exact ⟨m', (focus_term l m').mpr h, he, rfl⟩

end Left

/-! ## The zipper -/

/-- The zipper `W(M) = 𝓛 × M × 𝓡`: a history, the present marking (typed by
the primitive marking type), and a behaviour in `Z`. -/
structure W (N : LNet Λ) where
  left : Left N
  hole : Ty.el N .mark
  right : Final Λ

/-- The configuration in the hole. -/
def W.conf (z : W N) : Conf Λ := ⟨N, z.hole⟩

/-- Coherence: the history reaches the hole, and the right context is the
behaviour of the hole in `Z`. -/
def W.Coherent (z : W N) : Prop :=
  z.left.Reaches z.hole ∧ z.right = Conf.beh z.conf

/-! ### plug / focus -/

/-- The unzipped object: a flat run (oldest first) from an initial marking to a
final one. -/
structure Run (N : LNet Λ) where
  init : N.Marking
  seq : List N.T
  last : N.Marking
  fires : QTT.Fires N init seq last

/-- Zip a run up, with the hole at its end (the present). -/
noncomputable def focus (r : Run N) : W N :=
  ⟨Left.ofList r.init r.seq, r.last, Conf.beh ⟨N, r.last⟩⟩

theorem focus_coherent (r : Run N) : (focus r).Coherent := by
  refine ⟨?_, rfl⟩
  show (Left.ofList r.init r.seq).Reaches r.last
  rw [Left.reaches_iff_fires, Left.base_ofList, Left.toList_ofList]
  exact r.fires

/-- Flatten a coherent zipper into a run. -/
def plug (z : W N) (hz : z.Coherent) : Run N :=
  ⟨z.left.base, z.left.toList, z.hole, (Left.reaches_iff_fires _ _).mp hz.1⟩

/-- **plug ∘ focus = id** (every run). -/
theorem plug_focus (r : Run N) : plug (focus r) (focus_coherent r) = r := by
  obtain ⟨m₀, h, m, hf⟩ := r
  simp [plug, focus]

/-- **focus ∘ plug = id** (every coherent zipper). -/
theorem focus_plug (z : W N) (hz : z.Coherent) : focus (plug z hz) = z := by
  obtain ⟨l, m, R⟩ := z
  obtain ⟨_, hR⟩ := hz
  simp only [focus, plug, Left.ofList_toList]
  simp only [W.conf] at hR; subst hR; rfl

/-- The coherent zippers are exactly the zipped-up runs. -/
theorem coherent_iff_focus (z : W N) : z.Coherent ↔ ∃ r, focus r = z :=
  ⟨fun hz => ⟨plug z hz, focus_plug z hz⟩, fun ⟨r, e⟩ => e ▸ focus_coherent r⟩

/-! ### Moving forward: firing -/

/-- Move the hole forward by `t`: record `t` in the history, fire it in the
hole, unfold the new marking in `Z`. -/
noncomputable def W.fwd (z : W N) (t : N.T) : W N :=
  ⟨z.left.snoc t, N.fire t z.hole, Conf.beh ⟨N, N.fire t z.hole⟩⟩

/-- **A forward move from a coherent zipper is coherent iff the transition is
enabled in the hole.** -/
theorem fwd_coherent_iff {z : W N} (hz : z.Coherent) (t : N.T) :
    (z.fwd t).Coherent ↔ N.Enabled t z.hole := by
  constructor
  · rintro ⟨h, _⟩
    obtain ⟨m', hl, he, e⟩ := Left.reaches_snoc.mp h
    rw [Left.Reaches.functional hl hz.1] at he
    exact he
  · intro he
    exact ⟨Left.Reaches.snoc hz.1 he, rfl⟩

/-- The zipper's moves: forward by an enabled transition carrying the label. -/
def W.Move (z : W N) (a : Λ) (z' : W N) : Prop :=
  ∃ t, N.Enabled t z.hole ∧ N.label t = a ∧ z' = z.fwd t

/-- **Moving the hole forward is firing.**  The hole projection is a coalgebra
morphism from zipper moves to the net's steps: `⟨N, hole⟩` steps by `a` to `d`
iff the zipper moves by `a` to a zipper whose hole configuration is `d`. -/
theorem hole_isHom : IsHom (W.Move (N := N)) Conf.Step W.conf := by
  intro z a d
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    exact ⟨z.fwd t, ⟨t, he, hl, rfl⟩, rfl⟩
  · rintro ⟨z', ⟨t, he, hl, rfl⟩, rfl⟩
    exact ⟨t, he, hl, rfl⟩

/-- Moves preserve coherence. -/
theorem move_coherent {z z' : W N} {a : Λ} (hz : z.Coherent) (h : z.Move a z') :
    z'.Coherent := by
  obtain ⟨t, he, _, rfl⟩ := h
  exact (fwd_coherent_iff hz t).mpr he

/-- The run extended by an enabled transition. -/
def Run.snoc (r : Run N) (t : N.T) (he : N.Enabled t r.last) : Run N :=
  ⟨r.init, r.seq ++ [t], N.fire t r.last, r.fires.snoc he⟩

/-- **Moving forward is extending the run.** -/
theorem focus_snoc (r : Run N) (t : N.T) (he : N.Enabled t r.last) :
    focus (r.snoc t he) = (focus r).fwd t := by
  simp [focus, Run.snoc, W.fwd, Left.ofList_snoc]

/-- A forward move multiplies the grade by the token weight (definitional:
`grade` is defined by this recursion; the content is `Left.typed` /
`Left.grade_unique`, which say it is the QTT grade). -/
theorem grade_fwd (w : N.T → Nat) (z : W N) (t : N.T) :
    (z.fwd t).left.grade w = z.left.grade w ⊠ fin (w t) := rfl

/-! ### Moving back: un-firing -/

/-- Un-fire `t`: give back `pre`, take back `post`.  The local inverse of
`LNet.fire`. -/
def unfire (N : LNet Λ) (t : N.T) (m : N.Marking) : N.Marking :=
  fun p => m p - N.post t p + N.pre t p

theorem unfire_fire {t : N.T} {m : N.Marking} (he : N.Enabled t m) :
    unfire N t (N.fire t m) = m := by
  funext p; have := he p; simp only [unfire, LNet.fire]; omega

theorem fire_unfire_fire {t : N.T} {m : N.Marking} (he : N.Enabled t m) :
    N.fire t (unfire N t (N.fire t m)) = N.fire t m := by
  rw [unfire_fire he]

/-- Move the hole back: drop the last transition of the history and un-fire it
in the hole, locally.  At the start of history there is nothing to undo. -/
noncomputable def W.back (z : W N) : W N :=
  match z.left with
  | .start _ => z
  | .snoc l t => ⟨l, unfire N t z.hole, Conf.beh ⟨N, unfire N t z.hole⟩⟩

/-- **back ∘ fwd = id** (coherent zipper, enabled transition). -/
theorem back_fwd {z : W N} (hz : z.Coherent) {t : N.T} (he : N.Enabled t z.hole) :
    (z.fwd t).back = z := by
  obtain ⟨l, m, R⟩ := z
  obtain ⟨_, hR⟩ := hz
  have e : unfire N t (N.fire t m) = m := unfire_fire he
  simp only [W.fwd, W.back, e]
  simp only [W.conf] at hR; subst hR; rfl

/-- **fwd ∘ back = id** (coherent zipper whose last history entry is `t`). -/
theorem fwd_back {z : W N} (hz : z.Coherent) {l : Left N} {t : N.T}
    (hl : z.left = .snoc l t) : z.back.fwd t = z := by
  obtain ⟨l', m, R⟩ := z
  obtain ⟨hr, hR⟩ := hz
  simp only at hl
  subst hl
  obtain ⟨m', _, he, rfl⟩ := Left.reaches_snoc.mp hr
  simp only [W.back, W.fwd, fire_unfire_fire he]
  simp only [W.conf] at hR; subst hR; rfl

/-- **Moving back un-fires**: the new hole is the marking the shorter history
reaches, `t` is enabled there, and firing it gives back the old hole. -/
theorem back_spec {z : W N} (hz : z.Coherent) {l : Left N} {t : N.T}
    (hl : z.left = .snoc l t) :
    z.back.left = l ∧ l.Reaches z.back.hole ∧ N.Enabled t z.back.hole ∧
      N.fire t z.back.hole = z.hole := by
  obtain ⟨l', m, R⟩ := z
  obtain ⟨hr, _⟩ := hz
  simp only at hl
  subst hl
  obtain ⟨m', hm', he, rfl⟩ := Left.reaches_snoc.mp hr
  show l = l ∧ l.Reaches (unfire N t (N.fire t m')) ∧ N.Enabled t (unfire N t (N.fire t m')) ∧
    N.fire t (unfire N t (N.fire t m')) = N.fire t m'
  rw [unfire_fire he]
  exact ⟨rfl, hm', he, rfl⟩

theorem back_coherent {z : W N} (hz : z.Coherent) : z.back.Coherent := by
  cases hl : z.left with
  | start _ =>
    obtain ⟨l', m, R⟩ := z
    simp only at hl; subst hl
    exact hz
  | snoc l t =>
    obtain ⟨e, hr, _, _⟩ := back_spec hz hl
    refine ⟨e ▸ hr, ?_⟩
    obtain ⟨l', m, R⟩ := z
    simp only at hl; subst hl
    rfl

/-- Moving back strips the last weight off the grade (definitional once the
last entry is fixed). -/
theorem grade_back (w : N.T → Nat) {z : W N} {l : Left N} {t : N.T}
    (hl : z.left = .snoc l t) :
    z.back.left.grade w ⊠ fin (w t) = z.left.grade w := by
  obtain ⟨l', m, R⟩ := z
  simp only at hl; subst hl
  rfl

/-! ### The right context: the coinductive future -/

/-- One `a`-step in a coalgebra gives an `a`-derivative of behaviours in `Z`
(no finiteness needed). -/
theorem stepZ_of_step {S : Type u} {s : S → Λ → S → Prop} {x y : S} {a : Λ}
    (h : s x a y) : stepZ (unfoldω s x) a (unfoldω s y) :=
  fun _ => ⟨y, h, rfl⟩

/-- **After a move, the right context is a derivative of the old one.** -/
theorem right_fwd {z : W N} (hz : z.Coherent) {t : N.T} (he : N.Enabled t z.hole) :
    stepZ z.right (N.label t) (z.fwd t).right := by
  rw [hz.2]
  exact stepZ_of_step (s := Conf.Step) ⟨t, he, rfl, rfl⟩

/-- **Every derivative of the right context comes from a move** (finitely many
transitions). -/
theorem right_derivatives (hN : FinT N) {z : W N} (hz : z.Coherent) (a : Λ) (G : Final Λ) :
    stepZ z.right a G ↔ ∃ t, N.Enabled t z.hole ∧ N.label t = a ∧ (z.fwd t).right = G := by
  rw [hz.2]
  show stepZ (Conf.beh ⟨N, z.hole⟩) a G ↔ _
  rw [Conf.beh_isHom (c := ⟨N, z.hole⟩) hN]
  constructor
  · rintro ⟨d, ⟨t, he, hl, rfl⟩, rfl⟩; exact ⟨t, he, hl, rfl⟩
  · rintro ⟨t, he, hl, rfl⟩; exact ⟨_, ⟨t, he, hl, rfl⟩, rfl⟩

/-- **The right context is the zipper's own behaviour.**  Every zipper (coherent
or not) is bisimilar to its hole configuration, so its image in `Z` under its
own moves is the hole's behaviour. -/
theorem unfoldω_move (z : W N) : unfoldω W.Move z = Conf.beh z.conf :=
  HBisimilar.unfoldω_eq (hole_isHom.hBisimilar z)

theorem coherent_right_iff (z : W N) :
    z.right = unfoldω W.Move z ↔ z.right = Conf.beh z.conf := by
  rw [unfoldω_move]

/-- **Finality**: any assignment of behaviours to coherent zippers that obeys
the derivative law is the right context. -/
theorem right_unique (r : W N → Final Λ)
    (hr : ∀ z, z.Coherent → ∀ a G, stepZ (r z) a G ↔ ∃ z', z.Move a z' ∧ r z' = G)
    {z : W N} (hz : z.Coherent) : r z = z.right := by
  rw [final_unique (fun _ _ _ hx h => move_coherent hx h) r hr z hz, unfoldω_move, hz.2]

/-- The right context itself obeys the derivative law (finitely many
transitions), so `right_unique` characterises it. -/
theorem right_isHom (hN : FinT N) {z : W N} (hz : z.Coherent) (a : Λ) (G : Final Λ) :
    stepZ z.right a G ↔ ∃ z', z.Move a z' ∧ z'.right = G := by
  rw [right_derivatives hN hz]
  constructor
  · rintro ⟨t, he, hl, rfl⟩; exact ⟨_, ⟨t, he, hl, rfl⟩, rfl⟩
  · rintro ⟨_, ⟨t, he, hl, rfl⟩, rfl⟩; exact ⟨t, he, hl, rfl⟩

/-- **FUTURE equality on `𝓡` is bisimilarity of the present** (finitely many
transitions). -/
theorem right_eq_iff_bisimilar (hN : FinT N) {z₁ z₂ : W N} (h₁ : z₁.Coherent)
    (h₂ : z₂.Coherent) : z₁.right = z₂.right ↔ Bisimilar z₁.conf z₂.conf := by
  rw [h₁.2, h₂.2, Conf.bisimilar_iff_unfoldω_eq hN hN]

/-- PAST: the history of a coherent zipper is a trace of its initial
configuration. -/
theorem left_trace {z : W N} (hz : z.Coherent) :
    Trace ⟨N, z.left.base⟩ (z.left.toList.map N.label) :=
  hz.1.trace

/-! ### Asymmetry: the future is determined by the present, the past is not -/

/-- The right context is a function of the hole (immediate from the definition
of coherence; stated for the contrast with `left_not_determined`). -/
theorem right_determined {z₁ z₂ : W N} (h₁ : z₁.Coherent) (h₂ : z₂.Coherent)
    (e : z₁.hole = z₂.hole) : z₁.right = z₂.right := by
  rw [h₁.2, h₂.2, W.conf, W.conf, e]

/-- A coherent zipper is determined by its history. -/
theorem coherent_ext {z₁ z₂ : W N} (h₁ : z₁.Coherent) (h₂ : z₂.Coherent)
    (e : z₁.left = z₂.left) : z₁ = z₂ := by
  have eh : z₁.hole = z₂.hole := Left.Reaches.functional h₁.1 (e ▸ h₂.1)
  have er := right_determined h₁ h₂ eh
  obtain ⟨l₁, m₁, R₁⟩ := z₁
  obtain ⟨l₂, m₂, R₂⟩ := z₂
  simp only at e eh er
  subst e eh er
  rfl

/-- The one-place, one-transition net whose transition has no arcs. -/
def idleNet : LNet Unit := ⟨Unit, Unit, fun _ _ => 0, fun _ _ => 0, fun _ => ()⟩

/-- **The past is not determined by the present**: two coherent zippers with
the same hole and the same right context and different histories. -/
theorem left_not_determined :
    ∃ z₁ z₂ : W idleNet, z₁.Coherent ∧ z₂.Coherent ∧ z₁.hole = z₂.hole ∧
      z₁.right = z₂.right ∧ z₁.left ≠ z₂.left := by
  let m : idleNet.Marking := fun _ => 0
  have hf : idleNet.fire () m = m := by funext p; rfl
  refine ⟨⟨.start m, m, Conf.beh ⟨idleNet, m⟩⟩,
          ⟨.snoc (.start m) (), m, Conf.beh ⟨idleNet, m⟩⟩,
          ⟨Left.Reaches.start m, rfl⟩, ⟨?_, rfl⟩, rfl, rfl, fun e => nomatch e⟩
  show (Left.snoc (.start m) ()).Reaches m
  have := Left.Reaches.snoc (Left.Reaches.start m) (t := ()) (fun _ => Nat.zero_le _)
  rwa [hf] at this

end Zipper
end Tense
end Pflow
