import PflowProofs.Tense.Codegen
import PflowProofs.Tense.Canonical

/-!
# Checking a finite net by computation: the reusable part

Core Lean 4 only.  A generated model (`tools/pflow2lean.py`) arrives with a
candidate list of reachable markings and firing paths.  None of that is
trusted.  This file turns Bool checks, which the kernel evaluates with
`decide`, into statements about layer 1's semantics:

* `cover`: a list that contains `m₀` and is closed under firing (`closedB`,
  layer 7) contains every marking reachable from `m₀`;
* `rreach_of_reachesB`: a path the kernel replays from `m` to `m'`
  (`reachesB`) is a proof of `RReach N.MStep m m'`;
* `all_of_cover`: a Bool property true on every listed marking holds on every
  reachable marking.

It also builds `bitBackend`, the backend an elementary net invites: the
marking stored as a bitmask, a transition enabled when its pre-set's bits are
all set, firing as `(s \ pre) ∪ post`.  That backend is only right for nets
that stay 1-safe and contact-free; whether it is right for a given net is
decided by layer 7's `Backend.correct_iff_decideCorrect`.

No `sorry`, no axioms beyond those layers 1–8 already use.
-/

namespace Pflow
namespace Examples

open Tense

universe u

variable {Λ : Type}

/-! ## Reachability in any transition system -/

theorem RReach.head {S : Type u} {s : S → Λ → S → Prop} {x y z : S} {a : Λ}
    (h : s x a y) (r : RReach s y z) : RReach s x z := by
  induction r with
  | refl => exact RReach.step RReach.refl h
  | step _ hs ih => exact RReach.step ih hs

theorem RReach.trans {S : Type u} {s : S → Λ → S → Prop} {x y z : S}
    (h₁ : RReach s x y) (h₂ : RReach s y z) : RReach s x z := by
  induction h₂ with
  | refl => exact h₁
  | step _ hs ih => exact RReach.step ih hs

/-! ## Bool checks on a net with a complete place list -/

section
variable (N : LNet Λ) (Ps : List N.P)

/-- Enabledness, checked on the place list. -/
def enabledB (t : N.T) (m : N.Marking) : Bool :=
  Ps.all fun p => decide (N.pre t p ≤ m p)

/-- Equality of markings, checked on the place list. -/
def eqB (m m' : N.Marking) : Bool :=
  Ps.all fun p => decide (m p = m' p)

/-- Fire a path of transitions from `m`; `none` if one is not enabled. -/
def run : List N.T → N.Marking → Option N.Marking
  | [], m => some m
  | t :: ts, m => if enabledB N Ps t m then run ts (N.fire t m) else none

/-- The path leads from `m` to `m'`. -/
def reachesB (path : List N.T) (m m' : N.Marking) : Bool :=
  match run N Ps path m with
  | some x => eqB N Ps x m'
  | none => false

variable {N Ps}

theorem enabled_of_enabledB (hPs : ∀ p, p ∈ Ps) {t : N.T} {m : N.Marking}
    (h : enabledB N Ps t m = true) : N.Enabled t m := by
  simp only [enabledB, List.all_eq_true, decide_eq_true_eq] at h
  exact fun p => h p (hPs p)

theorem enabledB_of_enabled {t : N.T} {m : N.Marking} (h : N.Enabled t m) :
    enabledB N Ps t m = true := by
  simp only [enabledB, List.all_eq_true, decide_eq_true_eq]
  exact fun p _ => h p

theorem eq_of_eqB (hPs : ∀ p, p ∈ Ps) {m m' : N.Marking} (h : eqB N Ps m m' = true) :
    m = m' := by
  simp only [eqB, List.all_eq_true, decide_eq_true_eq] at h
  exact funext fun p => h p (hPs p)

theorem rreach_of_run (hPs : ∀ p, p ∈ Ps) :
    ∀ {path : List N.T} {m m' : N.Marking}, run N Ps path m = some m' → RReach N.MStep m m'
  | [], m, m', h => by
    simp only [run, Option.some.injEq] at h
    subst h; exact RReach.refl
  | t :: ts, m, m', h => by
    simp only [run] at h
    split at h
    · exact RReach.head ⟨t, enabled_of_enabledB hPs ‹_›, rfl, rfl, rfl⟩ (rreach_of_run hPs h)
    · cases h

/-- **A replayed path is a reachability proof.** -/
theorem rreach_of_reachesB (hPs : ∀ p, p ∈ Ps) {path : List N.T} {m m' : N.Marking}
    (h : reachesB N Ps path m m' = true) : RReach N.MStep m m' := by
  unfold reachesB at h
  split at h
  · rename_i x hx
    exact eq_of_eqB hPs h ▸ rreach_of_run hPs hx
  · cases h

end

/-- **A closed list covers the reachable markings** (layer 7's
`covers_of_closed`, for the unguarded net). -/
theorem cover {N : LNet Λ} {Ts : List N.T} {Ps : List N.P} (hTs : ∀ t, t ∈ Ts)
    (hPs : ∀ p, p ∈ Ps) {l : List N.Marking} {m₀ : N.Marking} (h0 : m₀ ∈ l)
    (hc : @closedB _ _ (N.markingDecEq Ps hPs) (N.next (fun _ _ => true) Ts Ps) l = true) :
    ∀ m, RReach N.MStep m₀ m → m ∈ l := by
  have e := N.gStep_eq_next (fun _ _ => true) hTs hPs
  intro m hm
  have hm' : RReach (Next (N.next (fun _ _ => true) Ts Ps)) m₀ m := e ▸ hm
  exact @covers_of_closed _ _ (N.markingDecEq Ps hPs) _ _ _ h0 hc m hm'

/-- **A property checked on a cover holds on every reachable marking.** -/
theorem all_of_cover {S : Type} {R : S → Prop} {l : List S} (hl : ∀ x, R x → x ∈ l)
    {Q : S → Bool} (h : l.all Q = true) : ∀ x, R x → Q x = true := by
  intro x hx
  exact (List.all_eq_true.mp h) x (hl x hx)

/-- No two listed markings are equal (checked on the place list). -/
def distinctB (N : LNet Λ) (Ps : List N.P) : List N.Marking → Bool
  | [] => true
  | m :: ms => ms.all (fun m' => !eqB N Ps m m') && distinctB N Ps ms

theorem eqB_refl {N : LNet Λ} {Ps : List N.P} (m : N.Marking) : eqB N Ps m m = true := by
  simp [eqB]

theorem nodup_of_distinctB {N : LNet Λ} {Ps : List N.P} :
    ∀ {l : List N.Marking}, distinctB N Ps l = true → l.Nodup
  | [], _ => List.nodup_nil
  | m :: ms, h => by
    simp only [distinctB, Bool.and_eq_true, List.all_eq_true] at h
    refine List.nodup_cons.mpr ⟨fun hm => ?_, nodup_of_distinctB h.2⟩
    have := h.1 m hm
    rw [eqB_refl] at this
    cases this

/-! ## The bitmask backend of an elementary net -/

section Bits
variable (N : LNet Λ) (Ps : List N.P) (Ts : List N.T)

/-- A marking as a bitmask: bit `i` is set iff place `Ps[i]` is marked. -/
def encL : List N.P → N.Marking → Nat
  | [], _ => 0
  | p :: ps, m => (if m p = 0 then 0 else 1) + 2 * encL ps m

/-- Read a bitmask back: place `Ps[i]` holds bit `i`. -/
def readL [DecidableEq N.P] : List N.P → Nat → N.Marking
  | [], _, _ => 0
  | p :: ps, s, q => if q = p then s % 2 else readL ps (s / 2) q

/-- The bitmask backend's moves: transition `t` is enabled when all of its
pre-set bits are set, and firing clears them and sets the post-set bits. -/
def bitNext (s : Nat) : List (Λ × Nat) :=
  (Ts.filter fun t => (s &&& encL N Ps (N.pre t)) == encL N Ps (N.pre t)).map fun t =>
    (N.label t, (s ^^^ encL N Ps (N.pre t)) ||| encL N Ps (N.post t))

/-- **The bitmask backend**: what a generator for elementary nets would emit
(one machine word of state, two masks per transition). -/
@[reducible] def bitBackend [DecidableEq N.P] : Backend N where
  S := Nat
  step := Next (bitNext N Ps Ts)
  enc := encL N Ps
  read := readL N Ps

end Bits

end Examples
end Pflow
