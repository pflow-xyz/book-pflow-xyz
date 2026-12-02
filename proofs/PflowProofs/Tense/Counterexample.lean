import PflowProofs.Tense.Equalities

/-!
# Trace equivalence does not imply bisimilarity

The classic `a.(b + c)` versus `a.b + a.c`, as two small labelled P/T nets
(initial marking: one token on `s0`).

```
  N₁ :  s0 --a--> s1 --b--> sb          N₂ :  s0 --a₁--> s1 --b--> sb
                     \--c--> sc                  s0 --a₂--> s2 --c--> sc
```

Both nets have exactly the firing sequences `ε, a, ab, ac`, so they are equal in
the PAST.  They differ in the FUTURE: after `a`, `N₁` still offers both `b` and
`c`, whereas `N₂` has already committed (the two `a`-transitions conflict on
`s0`).  This is the formal reason the codegen oracle's bounded trace checks
approximate, rather than establish, bisimulation.
-/

set_option linter.unusedSimpArgs false

namespace Pflow
namespace Tense

inductive Lab | a | b | c
  deriving DecidableEq, Repr

/-! ### N₁ = a.(b + c) -/

inductive P1 | s0 | s1 | sb | sc
inductive T1 | a | b | c

def N1 : LNet Lab where
  P := P1
  T := T1
  pre := fun t p => match t, p with
    | .a, .s0 => 1 | .b, .s1 => 1 | .c, .s1 => 1 | _, _ => 0
  post := fun t p => match t, p with
    | .a, .s1 => 1 | .b, .sb => 1 | .c, .sc => 1 | _, _ => 0
  label := fun t => match t with | .a => .a | .b => .b | .c => .c

/-- Marking with a single token on `p`. -/
def one1 (p : P1) : N1.Marking := fun q => match p, q with
  | .s0, .s0 => 1 | .s1, .s1 => 1 | .sb, .sb => 1 | .sc, .sc => 1 | _, _ => 0

def A0 : Conf Lab := ⟨N1, one1 .s0⟩
def A1 : Conf Lab := ⟨N1, one1 .s1⟩
def AB : Conf Lab := ⟨N1, one1 .sb⟩
def AC : Conf Lab := ⟨N1, one1 .sc⟩

/-! ### N₂ = a.b + a.c -/

inductive P2 | s0 | s1 | s2 | sb | sc
inductive T2 | a₁ | a₂ | b | c

def N2 : LNet Lab where
  P := P2
  T := T2
  pre := fun t p => match t, p with
    | .a₁, .s0 => 1 | .a₂, .s0 => 1 | .b, .s1 => 1 | .c, .s2 => 1 | _, _ => 0
  post := fun t p => match t, p with
    | .a₁, .s1 => 1 | .a₂, .s2 => 1 | .b, .sb => 1 | .c, .sc => 1 | _, _ => 0
  label := fun t => match t with | .a₁ => .a | .a₂ => .a | .b => .b | .c => .c

def one2 (p : P2) : N2.Marking := fun q => match p, q with
  | .s0, .s0 => 1 | .s1, .s1 => 1 | .s2, .s2 => 1 | .sb, .sb => 1 | .sc, .sc => 1
  | _, _ => 0

def B0 : Conf Lab := ⟨N2, one2 .s0⟩
def B1 : Conf Lab := ⟨N2, one2 .s1⟩
def B2 : Conf Lab := ⟨N2, one2 .s2⟩
def BB : Conf Lab := ⟨N2, one2 .sb⟩
def BC : Conf Lab := ⟨N2, one2 .sc⟩

/-! ### Step relations, state by state -/

theorem A0_step {x : Lab} {d : Conf Lab} : A0.Step x d ↔ x = .a ∧ d = A1 := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    cases t
    · refine ⟨hl.symm, ?_⟩
      simp only [A0, A1, one1, LNet.fire, N1]
      congr 1; funext p; cases p <;> rfl
    · have := he .s1; simp [A0, N1, one1] at this
    · have := he .s1; simp [A0, N1, one1] at this
  · rintro ⟨rfl, rfl⟩
    refine ⟨.a, fun p => by cases p <;> simp [A0, N1, one1], rfl, ?_⟩
    simp only [A0, A1, one1, LNet.fire, N1]
    congr 1; funext p; cases p <;> rfl

theorem A1_step {x : Lab} {d : Conf Lab} :
    A1.Step x d ↔ (x = .b ∧ d = AB) ∨ (x = .c ∧ d = AC) := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    cases t
    · have := he .s0; simp [A1, N1, one1] at this
    · left; refine ⟨hl.symm, ?_⟩
      simp only [A1, AB, one1, LNet.fire, N1]
      congr 1; funext p; cases p <;> rfl
    · right; refine ⟨hl.symm, ?_⟩
      simp only [A1, AC, one1, LNet.fire, N1]
      congr 1; funext p; cases p <;> rfl
  · rintro (⟨rfl, rfl⟩ | ⟨rfl, rfl⟩)
    · refine ⟨.b, fun p => by cases p <;> simp [A1, N1, one1], rfl, ?_⟩
      simp only [A1, AB, one1, LNet.fire, N1]
      congr 1; funext p; cases p <;> rfl
    · refine ⟨.c, fun p => by cases p <;> simp [A1, N1, one1], rfl, ?_⟩
      simp only [A1, AC, one1, LNet.fire, N1]
      congr 1; funext p; cases p <;> rfl

theorem AB_step {x : Lab} {d : Conf Lab} : ¬ AB.Step x d := by
  rintro ⟨t, he, -, -⟩
  cases t
  · have := he .s0; simp [AB, N1, one1] at this
  · have := he .s1; simp [AB, N1, one1] at this
  · have := he .s1; simp [AB, N1, one1] at this

theorem AC_step {x : Lab} {d : Conf Lab} : ¬ AC.Step x d := by
  rintro ⟨t, he, -, -⟩
  cases t
  · have := he .s0; simp [AC, N1, one1] at this
  · have := he .s1; simp [AC, N1, one1] at this
  · have := he .s1; simp [AC, N1, one1] at this

theorem B0_step {x : Lab} {d : Conf Lab} :
    B0.Step x d ↔ (x = .a ∧ d = B1) ∨ (x = .a ∧ d = B2) := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    cases t
    · left; refine ⟨hl.symm, ?_⟩
      simp only [B0, B1, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl
    · right; refine ⟨hl.symm, ?_⟩
      simp only [B0, B2, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl
    · have := he .s1; simp [B0, N2, one2] at this
    · have := he .s2; simp [B0, N2, one2] at this
  · rintro (⟨rfl, rfl⟩ | ⟨rfl, rfl⟩)
    · refine ⟨.a₁, fun p => by cases p <;> simp [B0, N2, one2], rfl, ?_⟩
      simp only [B0, B1, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl
    · refine ⟨.a₂, fun p => by cases p <;> simp [B0, N2, one2], rfl, ?_⟩
      simp only [B0, B2, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl

theorem B1_step {x : Lab} {d : Conf Lab} : B1.Step x d ↔ x = .b ∧ d = BB := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    cases t
    · have := he .s0; simp [B1, N2, one2] at this
    · have := he .s0; simp [B1, N2, one2] at this
    · refine ⟨hl.symm, ?_⟩
      simp only [B1, BB, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl
    · have := he .s2; simp [B1, N2, one2] at this
  · rintro ⟨rfl, rfl⟩
    refine ⟨.b, fun p => by cases p <;> simp [B1, N2, one2], rfl, ?_⟩
    simp only [B1, BB, one2, LNet.fire, N2]
    congr 1; funext p; cases p <;> rfl

theorem B2_step {x : Lab} {d : Conf Lab} : B2.Step x d ↔ x = .c ∧ d = BC := by
  constructor
  · rintro ⟨t, he, hl, rfl⟩
    cases t
    · have := he .s0; simp [B2, N2, one2] at this
    · have := he .s0; simp [B2, N2, one2] at this
    · have := he .s1; simp [B2, N2, one2] at this
    · refine ⟨hl.symm, ?_⟩
      simp only [B2, BC, one2, LNet.fire, N2]
      congr 1; funext p; cases p <;> rfl
  · rintro ⟨rfl, rfl⟩
    refine ⟨.c, fun p => by cases p <;> simp [B2, N2, one2], rfl, ?_⟩
    simp only [B2, BC, one2, LNet.fire, N2]
    congr 1; funext p; cases p <;> rfl

theorem BB_step {x : Lab} {d : Conf Lab} : ¬ BB.Step x d := by
  rintro ⟨t, he, -, -⟩
  cases t
  · have := he .s0; simp [BB, N2, one2] at this
  · have := he .s0; simp [BB, N2, one2] at this
  · have := he .s1; simp [BB, N2, one2] at this
  · have := he .s2; simp [BB, N2, one2] at this

theorem BC_step {x : Lab} {d : Conf Lab} : ¬ BC.Step x d := by
  rintro ⟨t, he, -, -⟩
  cases t
  · have := he .s0; simp [BC, N2, one2] at this
  · have := he .s0; simp [BC, N2, one2] at this
  · have := he .s1; simp [BC, N2, one2] at this
  · have := he .s2; simp [BC, N2, one2] at this

/-! ### Trace sets -/

/-- Traces of a dead configuration: only the empty one. -/
theorem trace_dead {c : Conf Lab} (h : ∀ x d, ¬ c.Step x d) (w : List Lab) :
    Trace c w ↔ w = [] := by
  constructor
  · intro ht
    cases ht with
    | nil => rfl
    | cons hs _ => exact absurd hs (h _ _)
  · rintro rfl; exact Trace.nil _

theorem trace_AB (w) : Trace AB w ↔ w = [] := trace_dead (fun _ _ => AB_step) w
theorem trace_AC (w) : Trace AC w ↔ w = [] := trace_dead (fun _ _ => AC_step) w
theorem trace_BB (w) : Trace BB w ↔ w = [] := trace_dead (fun _ _ => BB_step) w
theorem trace_BC (w) : Trace BC w ↔ w = [] := trace_dead (fun _ _ => BC_step) w

/-- The common trace set: `ε, a, ab, ac`. -/
def Common (w : List Lab) : Prop :=
  w = [] ∨ w = [.a] ∨ w = [.a, .b] ∨ w = [.a, .c]

theorem trace_A1 (w) : Trace A1 w ↔ w = [] ∨ w = [.b] ∨ w = [.c] := by
  cases w with
  | nil => simp [Trace.nil]
  | cons x w =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      rcases A1_step.mp hs with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · rw [trace_AB] at ht; subst ht; simp
      · rw [trace_AC] at ht; subst ht; simp
    · rintro (h | ⟨h⟩ | ⟨h⟩) <;> first | cases h | skip
      · exact ⟨AB, A1_step.mpr (Or.inl ⟨rfl, rfl⟩), (trace_AB _).mpr rfl⟩
      · exact ⟨AC, A1_step.mpr (Or.inr ⟨rfl, rfl⟩), (trace_AC _).mpr rfl⟩

theorem trace_B1 (w) : Trace B1 w ↔ w = [] ∨ w = [.b] := by
  cases w with
  | nil => simp [Trace.nil]
  | cons x w =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      obtain ⟨rfl, rfl⟩ := B1_step.mp hs
      rw [trace_BB] at ht; subst ht; simp
    · rintro (h | h)
      · cases h
      · simp at h
        obtain ⟨rfl, rfl⟩ := h
        exact ⟨BB, B1_step.mpr ⟨rfl, rfl⟩, (trace_BB _).mpr rfl⟩

theorem trace_B2 (w) : Trace B2 w ↔ w = [] ∨ w = [.c] := by
  cases w with
  | nil => simp [Trace.nil]
  | cons x w =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      obtain ⟨rfl, rfl⟩ := B2_step.mp hs
      rw [trace_BC] at ht; subst ht; simp
    · rintro (h | h)
      · cases h
      · simp at h
        obtain ⟨rfl, rfl⟩ := h
        exact ⟨BC, B2_step.mpr ⟨rfl, rfl⟩, (trace_BC _).mpr rfl⟩

theorem trace_A0 (w) : Trace A0 w ↔ Common w := by
  cases w with
  | nil => simp [Trace.nil, Common]
  | cons x w =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      obtain ⟨rfl, rfl⟩ := A0_step.mp hs
      rcases (trace_A1 w).mp ht with rfl | rfl | rfl <;> simp [Common]
    · intro h
      rcases h with h | h | h | h <;> simp at h
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨A1, A0_step.mpr ⟨rfl, rfl⟩, (trace_A1 _).mpr (Or.inl rfl)⟩
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨A1, A0_step.mpr ⟨rfl, rfl⟩, (trace_A1 _).mpr (Or.inr (Or.inl rfl))⟩
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨A1, A0_step.mpr ⟨rfl, rfl⟩, (trace_A1 _).mpr (Or.inr (Or.inr rfl))⟩

theorem trace_B0 (w) : Trace B0 w ↔ Common w := by
  cases w with
  | nil => simp [Trace.nil, Common]
  | cons x w =>
    rw [Trace.cons_iff]
    constructor
    · rintro ⟨d, hs, ht⟩
      rcases B0_step.mp hs with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · rcases (trace_B1 w).mp ht with rfl | rfl <;> simp [Common]
      · rcases (trace_B2 w).mp ht with rfl | rfl <;> simp [Common]
    · intro h
      rcases h with h | h | h | h <;> simp at h
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨B1, B0_step.mpr (Or.inl ⟨rfl, rfl⟩), (trace_B1 _).mpr (Or.inl rfl)⟩
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨B1, B0_step.mpr (Or.inl ⟨rfl, rfl⟩), (trace_B1 _).mpr (Or.inr rfl)⟩
      · obtain ⟨rfl, rfl⟩ := h
        exact ⟨B2, B0_step.mpr (Or.inr ⟨rfl, rfl⟩), (trace_B2 _).mpr (Or.inr rfl)⟩

/-- **The two nets are trace equivalent** (equal in the PAST). -/
theorem traceEq_A0_B0 : TraceEq A0 B0 :=
  fun w => (trace_A0 w).trans (trace_B0 w).symm

/-- **…but not bisimilar** (different in the FUTURE): after `a`, `N₂` has
committed to `b` or to `c`, `N₁` still offers both. -/
theorem not_bisimilar_A0_B0 : ¬ Bisimilar A0 B0 := by
  rintro ⟨R, hR, h0⟩
  -- A0 -a-> A1; B0 must answer with B1 or B2 and stay related.
  obtain ⟨d, hd, r⟩ := (hR _ _ h0).1 .a A1 (A0_step.mpr ⟨rfl, rfl⟩)
  rcases B0_step.mp hd with ⟨-, rfl⟩ | ⟨-, rfl⟩
  · -- B1 cannot answer A1 -c-> AC
    obtain ⟨e, he, -⟩ := (hR _ _ r).1 .c AC (A1_step.mpr (Or.inr ⟨rfl, rfl⟩))
    obtain ⟨hx, -⟩ := B1_step.mp he
    cases hx
  · -- B2 cannot answer A1 -b-> AB
    obtain ⟨e, he, -⟩ := (hR _ _ r).1 .b AB (A1_step.mpr (Or.inl ⟨rfl, rfl⟩))
    obtain ⟨hx, -⟩ := B2_step.mp he
    cases hx

/-- **Trace equivalence does not imply bisimilarity.** -/
theorem traceEq_not_bisimilar :
    ∃ c d : Conf Lab, TraceEq c d ∧ ¬ Bisimilar c d :=
  ⟨A0, B0, traceEq_A0_B0, not_bisimilar_A0_B0⟩

end Tense
end Pflow
