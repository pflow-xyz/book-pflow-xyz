import PflowProofs.Examples.GameNets

/-!
# A second worked example: tic-tac-toe, with win detection

Core Lean 4 only; no `sorry`, no new axioms, no `native_decide`: every Bool
check is evaluated by the kernel (`decide +kernel`).
`#print axioms` on the headline theorems: `propext`, `Quot.sound`, and
`Classical.choice` where `simp`/`omega` lemmas bring it in.

The net is pflow.xyz's own tic-tac-toe model (`proofs/models/tic-tac-toe.jsonld`,
CID `z4EBG9j1YQFZ…`, from pflow-xyz `examples/landing/tic-tac-toe.jsonld`, MIT):
31 places, 34 transitions, 200 arcs, all of weight 1, no inhibitor arcs, no
capacities, one colour.  Per cell `ij` there are three places, `pij` (empty),
`xij` and `oij`; `x_turn` / `o_turn` hold the turn; `win_x` / `win_o` record a
win.

```
  x_play_ij : pij + x_turn → xij + o_turn          (and o_play_ij, symmetrically)
  x_win_L   : x-cells of line L + o_turn → the same x-cells + win_x
  o_win_L   : o-cells of line L + x_turn → the same o-cells + win_o
  initial marking: every pij, and x_turn
```

A win claim *reads* its three cells (takes and returns them) and *consumes the
turn token*, so after a win nothing can move.  Nothing in the net forces the
claim: the player to move may play on instead.  That is the one place where
the net, read on its own, is not tic-tac-toe, and the reason this file has
**two readings** of the same generated net (`GameNets.lean`):

* `X`, **as authored**: layer 7's unguarded step.  7,144 reachable markings,
  pflow's own count, re-checked by the kernel.  Some of them are not legal
  positions (`authored_reaches_illegal`): X completes a row, O plays on instead
  of the claim firing, and O completes a row too.
* `XAuto`, **as pflow's game search reads it**: the win claims are pflow's
  `auto` transitions (they "fire as soon as they are enabled, before anyone
  chooses", pflow-xyz `internal/gamesearch`, configured with `x_win_`, `o_win_`
  as in its tests), modelled as a priority guard (`BitNet.guard`): a move may
  fire only when no claim is enabled.  6,420 reachable markings.  pflow's
  search fires the lowest-numbered enabled claim; the guard here lets any
  enabled claim fire.  Two claims of one player enabled together reach the same
  marking, so the reachable sets agree.  That is an observation about this net,
  not a theorem here.

The P/T semantics and the encoding are layer 1's and `BitNet.lean`'s; the
reachable sets come from exporter-computed certificates the kernel checks
(`BitNet.certOK`), so `BitNet.reach_iff` makes them exact.

## What is proved

1. **Win detection is sound and complete**, for any guard (so in both
   readings): at every reachable marking, some X claim is enabled **iff** the
   board has an X line **and** it is O's turn (`x_win_detect`; `o_win_detect`).
   For any marking, not only reachable ones, claim `L` is enabled iff the
   three cells of `L` and the turn place are marked (`x_win_enabled_iff`).
   In the game-search reading, before anyone has won, "it is O's turn" is
   automatic: a claim is enabled iff there is a line (`auto_x_win_exact`,
   `auto_o_win_exact`).  As authored this fails, which is why it is stated
   only for `XAuto`.
2. **Turns alternate**, and the game stops: an X move is never followed by
   another X move, nor an O move by an O move (`x_moves_alternate`,
   `o_moves_alternate`); X moves first (`o_cannot_open`); there is never more
   than one winner (`one_winner`); after a win no transition is enabled
   (`no_move_after_win`).  All of these hold for any guard, from pflow's
   P-invariants (via layer 7's `LNet.wsum_reach`), with no enumeration;
   1-safety likewise (`one_safe`).
3. **Legal positions.**  `legal` is the textbook rule on a 3×3 board (as many
   X as O or one more; a line for X means X moved last; a line for O means O
   did), stated on boards, independent of the net.  There are exactly 5,478
   legal boards (`legal_count`).  In the game-search reading every reachable
   marking's board is legal (`auto_legal`) and every legal board is the board
   of a reachable marking (`auto_complete`).  So the **reachable boards are
   exactly the 5,478 legal positions** (`auto_boards_iff_legal`).  The net
   counts 6,420 markings because each won game also has a marking after its
   claim has fired (same board, `win_x` or `win_o` marked, no turn token).  As
   authored, the net reaches 7,144 markings and some illegal boards.

## Scope

* Capacities: the model declares none (`[null]`, unbounded), which is exactly
  `LNet`'s semantics; nothing was dropped.  1-safety is proved, not assumed.
* `FNet.canon` (layer 8) is brute force and is not attempted on this net.
* The legal-position count is a kernel computation over all 3^9 boards
  (`legal_count`); 5,478 is also the figure in the literature, which this file
  does not cite as a proof.
-/

-- Kernel checks one declaration at a time (memory is per declaration).
set_option Elab.async false

namespace Pflow
namespace Examples
namespace TTT

open Tense Games Games.TicTacToe

/-! ## The board, independent of the net -/

inductive Cell where
  | c00 | c01 | c02 | c10 | c11 | c12 | c20 | c21 | c22
  deriving DecidableEq, Repr

def cells : List Cell := [.c00, .c01, .c02, .c10, .c11, .c12, .c20, .c21, .c22]

theorem mem_cells : ∀ c, c ∈ cells := by intro c; cases c <;> decide

/-- Position of a cell on the board, row by row. -/
def Cell.ix : Cell → Nat
  | .c00 => 0 | .c01 => 1 | .c02 => 2 | .c10 => 3 | .c11 => 4 | .c12 => 5
  | .c20 => 6 | .c21 => 7 | .c22 => 8

inductive Line where
  | row0 | row1 | row2 | col0 | col1 | col2 | diag | anti
  deriving DecidableEq, Repr

def lines : List Line := [.row0, .row1, .row2, .col0, .col1, .col2, .diag, .anti]

theorem mem_lines : ∀ L, L ∈ lines := by intro L; cases L <;> decide

def Line.cells : Line → List Cell
  | .row0 => [.c00, .c01, .c02] | .row1 => [.c10, .c11, .c12] | .row2 => [.c20, .c21, .c22]
  | .col0 => [.c00, .c10, .c20] | .col1 => [.c01, .c11, .c21] | .col2 => [.c02, .c12, .c22]
  | .diag => [.c00, .c11, .c22] | .anti => [.c02, .c11, .c20]

/-- A board: nine digits, row by row; 0 empty, 1 X, 2 O. -/
abbrev Board := List Nat

def Board.at (b : Board) (c : Cell) : Nat := b.getD c.ix 0

def Board.count (b : Board) (v : Nat) : Nat := (b.filter (· == v)).length

def Board.line (b : Board) (v : Nat) : Bool :=
  lines.any fun L => L.cells.all fun c => b.at c == v

/-- **The legal positions of tic-tac-toe**: nine cells, each empty, X or O; as
many X as O, or one more; if X has a line X moved last; if O has a line O
moved last (so not both). -/
def legal (b : Board) : Bool :=
  b.length == 9 && b.all (· < 3) &&
  (b.count 1 == b.count 2 || b.count 1 == b.count 2 + 1) &&
  (!b.line 1 || b.count 1 == b.count 2 + 1) &&
  (!b.line 2 || b.count 1 == b.count 2)

/-! ### Enumerating boards -/

/-- The first `n` base-3 digits of `k`, least significant first. -/
def digits : Nat → Nat → Board
  | 0, _ => []
  | n + 1, k => k % 3 :: digits n (k / 3)

def enc : Board → Nat
  | [] => 0
  | d :: ds => d + 3 * enc ds

theorem length_digits : ∀ n k, (digits n k).length = n
  | 0, _ => rfl
  | n + 1, k => by simp [digits, length_digits n]

theorem digits_enc : ∀ b : Board, (∀ d ∈ b, d < 3) → digits b.length (enc b) = b
  | [], _ => rfl
  | d :: ds, h => by
    have hd := h d List.mem_cons_self
    simp only [List.length_cons, digits, enc]
    rw [show (d + 3 * enc ds) % 3 = d by omega, show (d + 3 * enc ds) / 3 = enc ds by omega,
      digits_enc ds fun x hx => h x (List.mem_cons_of_mem _ hx)]

theorem enc_lt : ∀ b : Board, (∀ d ∈ b, d < 3) → enc b < 3 ^ b.length
  | [], _ => by decide
  | d :: ds, h => by
    have hd := h d List.mem_cons_self
    have := enc_lt ds fun x hx => h x (List.mem_cons_of_mem _ hx)
    simp only [enc, List.length_cons, Nat.pow_succ]
    omega

theorem enc_digits : ∀ n k, k < 3 ^ n → enc (digits n k) = k
  | 0, k, h => by simp at h; simp [digits, enc]; omega
  | n + 1, k, h => by
    rw [Nat.pow_succ] at h
    simp only [digits, enc, enc_digits n (k / 3) (by omega)]
    omega


/-- Is code `k` a legal board? -/
def legalB (k : Nat) : Bool := legal (digits 9 k)

/-- The legal boards, as codes below `3 ^ 9 = 19683`. -/
def legalCodes : List Nat := (List.range 19683).filter legalB

-- The kernel counts the legal codes, 729 at a time (27 declarations).
#decide_count legal_count_r : legalB, 19683, 729

theorem legal_count_b : legalCodes.length = 5478 := by
  rw [legalCodes, List.range_eq_range', length_filter_range']
  exact legal_count_r

/-- **There are exactly 5,478 legal boards**: the legal boards are the decodings
of `legalCodes`, without repeats, and there are 5,478 codes. -/
theorem legal_count :
    (legalCodes.map (digits 9)).Nodup ∧
      (∀ b : Board, legal b = true ↔ b ∈ legalCodes.map (digits 9)) ∧
      legalCodes.length = 5478 := by
  refine ⟨?_, fun b => ?_, legal_count_b⟩
  · refine BitNet.nodup_map_of_injOn _ (fun a ha b hb e => ?_)
      (List.Pairwise.sublist List.filter_sublist List.nodup_range)
    have ha' := List.mem_range.mp (List.mem_filter.mp ha).1
    have hb' := List.mem_range.mp (List.mem_filter.mp hb).1
    rw [← enc_digits 9 a ha', ← enc_digits 9 b hb', e]
  · constructor
    · intro h
      have h' := h
      simp only [legal, Bool.and_eq_true, beq_iff_eq, List.all_eq_true, decide_eq_true_eq] at h'
      have hl : b.length = 9 := h'.1.1.1.1
      have hd : ∀ d ∈ b, d < 3 := h'.1.1.1.2
      refine List.mem_map.mpr ⟨enc b, List.mem_filter.mpr ⟨List.mem_range.mpr ?_, ?_⟩, ?_⟩
      · have := enc_lt b hd; rwa [hl] at this
      · have := digits_enc b hd; rw [hl] at this; show legal (digits 9 (enc b)) = true; rw [this]; exact h
      · have := digits_enc b hd; rwa [hl] at this
    · intro h
      obtain ⟨k, hk, rfl⟩ := List.mem_map.mp h
      exact (List.mem_filter.mp hk).2

/-! ## The net's view of the board -/

abbrev M := net.Marking

def xp : Cell → P
  | .c00 => .x00 | .c01 => .x01 | .c02 => .x02 | .c10 => .x10 | .c11 => .x11
  | .c12 => .x12 | .c20 => .x20 | .c21 => .x21 | .c22 => .x22

def op : Cell → P
  | .c00 => .o00 | .c01 => .o01 | .c02 => .o02 | .c10 => .o10 | .c11 => .o11
  | .c12 => .o12 | .c20 => .o20 | .c21 => .o21 | .c22 => .o22

def pp : Cell → P
  | .c00 => .p00 | .c01 => .p01 | .c02 => .p02 | .c10 => .p10 | .c11 => .p11
  | .c12 => .p12 | .c20 => .p20 | .c21 => .p21 | .c22 => .p22

/-- The board a marking shows: 1 where an X place is marked, 2 where an O place is. -/
def board (m : M) : Board := cells.map fun c => m (xp c) + 2 * m (op c)

/-- X has three in a row (on the X places). -/
def xLine (m : M) : Bool := lines.any fun L => L.cells.all fun c => m (xp c) == 1

def oLine (m : M) : Bool := lines.any fun L => L.cells.all fun c => m (op c) == 1

def xWin : Line → T
  | .row0 => .x_win_row0 | .row1 => .x_win_row1 | .row2 => .x_win_row2
  | .col0 => .x_win_col0 | .col1 => .x_win_col1 | .col2 => .x_win_col2
  | .diag => .x_win_diag | .anti => .x_win_anti

def oWin : Line → T
  | .row0 => .o_win_row0 | .row1 => .o_win_row1 | .row2 => .o_win_row2
  | .col0 => .o_win_col0 | .col1 => .o_win_col1 | .col2 => .o_win_col2
  | .diag => .o_win_diag | .anti => .o_win_anti

def xPlays : List T := [.x_play_00, .x_play_01, .x_play_02, .x_play_10, .x_play_11,
  .x_play_12, .x_play_20, .x_play_21, .x_play_22]

def oPlays : List T := [.o_play_00, .o_play_01, .o_play_02, .o_play_10, .o_play_11,
  .o_play_12, .o_play_20, .o_play_21, .o_play_22]

/-! ## 1-safety and the turn, from pflow's P-invariants (any guard) -/

section Invariants

variable {g : net.Guard} {m : M}

theorem wsum_nonneg {Λ : Type} (N : LNet Λ) (y : N.P → Int) (m : N.Marking) :
    ∀ L : List N.P, (∀ q ∈ L, 0 ≤ y q) → 0 ≤ N.wsum L y m
  | [], _ => by simp [LNet.wsum, sumOver]
  | q :: L, hy => by
    have := wsum_nonneg N y m L fun r hr => hy r (List.mem_cons_of_mem _ hr)
    have h0 : 0 ≤ y q * (m q : Int) :=
      Int.mul_nonneg (hy q List.mem_cons_self) (Int.natCast_nonneg _)
    simp only [LNet.wsum, sumOver, List.map_cons, List.sum_cons] at this ⊢
    omega

theorem wsum_ge {Λ : Type} (N : LNet Λ) (y : N.P → Int) (m : N.Marking) :
    ∀ L : List N.P, (∀ q ∈ L, 0 ≤ y q) → ∀ p ∈ L, y p * (m p : Int) ≤ N.wsum L y m
  | [], _, _, h => by cases h
  | q :: L, hy, p, hp => by
    have hy' : ∀ r ∈ L, 0 ≤ y r := fun r hr => hy r (List.mem_cons_of_mem _ hr)
    have hL := wsum_nonneg N y m L hy'
    have h0 : 0 ≤ y q * (m q : Int) :=
      Int.mul_nonneg (hy q List.mem_cons_self) (Int.natCast_nonneg _)
    rcases List.mem_cons.mp hp with rfl | hp
    · simp only [LNet.wsum, sumOver, List.map_cons, List.sum_cons] at hL ⊢
      omega
    · have := wsum_ge N y m L hy' p hp
      simp only [LNet.wsum, sumOver, List.map_cons, List.sum_cons] at this hL ⊢
      omega

/-- For each place, a P-invariant from `pflow verify` with weight 1 on it, all
weights nonnegative and initial value 1: the cell invariant `pij + xij + oij = 1`
or the turn invariant `x_turn + o_turn + win_x + win_o = 1`. -/
def cover : P → (P → Int)
  | .o00 | .p00 | .x00 => inv2
  | .o01 | .p01 | .x01 => inv3
  | .o02 | .p02 | .x02 => inv4
  | .o10 | .p10 | .x10 => inv5
  | .o11 | .p11 | .x11 => inv6
  | .o12 | .p12 | .x12 => inv7
  | .o20 | .p20 | .x20 => inv8
  | .o21 | .p21 | .x21 => inv9
  | .o22 | .p22 | .x22 => inv10
  | .x_turn | .o_turn | .win_x | .win_o => inv11

theorem cover_inv (p : P) :
    IsInvariant Ps (net.toNet Ts) (cover p) ∧ net.wsum Ps (cover p) m0 = 1 := by
  cases p
  all_goals first
    | exact ⟨inv2_structural, inv2_initial⟩ | exact ⟨inv3_structural, inv3_initial⟩
    | exact ⟨inv4_structural, inv4_initial⟩ | exact ⟨inv5_structural, inv5_initial⟩
    | exact ⟨inv6_structural, inv6_initial⟩ | exact ⟨inv7_structural, inv7_initial⟩
    | exact ⟨inv8_structural, inv8_initial⟩ | exact ⟨inv9_structural, inv9_initial⟩
    | exact ⟨inv10_structural, inv10_initial⟩ | exact ⟨inv11_structural, inv11_initial⟩

theorem cover_ok : (Ps.all fun p => decide (cover p p = 1) && Ps.all fun q => decide (0 ≤ cover p q)) = true := by
  decide +kernel

/-- **1-safe, for any guard**: no reachable marking has two tokens on a place.
From the invariants alone, with no enumeration. -/
theorem one_safe (hm : RReach (net.GStep g) m0 m) (p : P) : m p ≤ 1 := by
  have hv := LNet.wsum_reach net g Ps (cover p) Ts hTs (cover_inv p).1 hm
  rw [(cover_inv p).2] at hv
  have hc := cover_ok
  simp only [List.all_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hc
  have h1 := (hc p (hPs p)).1
  have := wsum_ge net (cover p) m Ps (fun q hq => (hc p (hPs p)).2 q hq) p (hPs p)
  rw [h1, hv] at this
  omega

/-- The turn invariant, read as arithmetic. -/
theorem turn_sum (hm : RReach (net.GStep g) m0 m) :
    m .x_turn + m .o_turn + m .win_x + m .win_o = 1 := by
  have hv := LNet.wsum_reach net g Ps inv11 Ts hTs inv11_structural hm
  rw [inv11_initial] at hv
  simp only [LNet.wsum, sumOver, Ps, inv11, List.map, List.sum_cons, List.sum_nil] at hv
  omega

/-- **Never two winners.** -/
theorem one_winner (hm : RReach (net.GStep g) m0 m) : m .win_x + m .win_o ≤ 1 := by
  have := turn_sum hm; omega

/-- Every transition needs the turn token: an X or an O turn place is among its inputs. -/
theorem needs_turn : (Ts.all fun t => net.pre t .x_turn + net.pre t .o_turn == 1) = true := by
  decide +kernel

/-- **After a win nothing moves**: no transition is enabled once `win_x` or
`win_o` is marked. -/
theorem no_move_after_win (hm : RReach (net.GStep g) m0 m)
    (hw : m .win_x = 1 ∨ m .win_o = 1) (t : T) : ¬ net.Enabled t m := by
  intro he
  have := turn_sum hm
  have h := needs_turn
  simp only [List.all_eq_true, beq_iff_eq] at h
  have ht := h t (hTs t)
  have e1 := he .x_turn
  have e2 := he .o_turn
  omega

theorem plays_turn :
    (xPlays.all fun t => net.pre t .x_turn == 1 && net.post t .x_turn == 0) = true ∧
    (oPlays.all fun t => net.pre t .o_turn == 1 && net.post t .o_turn == 0) = true := by
  constructor <;> decide +kernel

/-- **Turns alternate (X)**: right after an X move, no X move is enabled. -/
theorem x_moves_alternate (hm : RReach (net.GStep g) m0 m) {t : T} (ht : t ∈ xPlays)
    (he : net.Enabled t m) : ∀ t' ∈ xPlays, ¬ net.Enabled t' (net.fire t m) := by
  intro t' ht' he'
  have h := plays_turn.1
  simp only [List.all_eq_true, Bool.and_eq_true, beq_iff_eq] at h
  have a := h t ht
  have b := h t' ht'
  have e := he' .x_turn
  have e0 := he .x_turn
  have s := one_safe hm .x_turn
  simp only [LNet.fire] at e
  omega

/-- **Turns alternate (O)**: right after an O move, no O move is enabled. -/
theorem o_moves_alternate (hm : RReach (net.GStep g) m0 m) {t : T} (ht : t ∈ oPlays)
    (he : net.Enabled t m) : ∀ t' ∈ oPlays, ¬ net.Enabled t' (net.fire t m) := by
  intro t' ht' he'
  have h := plays_turn.2
  simp only [List.all_eq_true, Bool.and_eq_true, beq_iff_eq] at h
  have a := h t ht
  have b := h t' ht'
  have e := he' .o_turn
  have e0 := he .o_turn
  have s := one_safe hm .o_turn
  simp only [LNet.fire] at e
  omega

/-- **X moves first.** -/
theorem o_cannot_open : ∀ t ∈ oPlays, ¬ net.Enabled t m0 := by
  intro t ht he
  have h := plays_turn.2
  simp only [List.all_eq_true, Bool.and_eq_true, beq_iff_eq] at h
  have := he .o_turn
  rw [(h t ht).1] at this
  exact absurd this (by decide)

end Invariants

/-! ## Win detection -/

theorem enabled_iff_of_pre {t : T} {S : List P} (hpre : ∀ p : P, net.pre t p = if p ∈ S then 1 else 0)
    (m : M) : net.Enabled t m ↔ ∀ p ∈ S, 1 ≤ m p := by
  constructor
  · intro he p hp; have := he p; rw [hpre p, if_pos hp] at this; exact this
  · intro h p; rw [hpre p]; split
    · exact h p ‹_›
    · exact Nat.zero_le _

theorem xWin_pre_b : (lines.all fun L => Ps.all fun p =>
    net.pre (xWin L) p == if p ∈ .o_turn :: L.cells.map xp then 1 else 0) = true := by
  decide +kernel

theorem oWin_pre_b : (lines.all fun L => Ps.all fun p =>
    net.pre (oWin L) p == if p ∈ .x_turn :: L.cells.map op then 1 else 0) = true := by
  decide +kernel

/-- **Claim `L` for X is enabled exactly when the three X cells of `L` and
`o_turn` are marked**, at any marking. -/
theorem x_win_enabled_iff (L : Line) (m : M) :
    net.Enabled (xWin L) m ↔ (∀ c ∈ L.cells, 1 ≤ m (xp c)) ∧ 1 ≤ m .o_turn := by
  have h := xWin_pre_b
  simp only [List.all_eq_true, beq_iff_eq] at h
  rw [enabled_iff_of_pre (fun p => h L (mem_lines L) p (hPs p)) m]
  simp only [List.mem_cons, List.mem_map, forall_eq_or_imp, forall_exists_index, and_imp,
    forall_apply_eq_imp_iff₂]
  exact and_comm

theorem o_win_enabled_iff (L : Line) (m : M) :
    net.Enabled (oWin L) m ↔ (∀ c ∈ L.cells, 1 ≤ m (op c)) ∧ 1 ≤ m .x_turn := by
  have h := oWin_pre_b
  simp only [List.all_eq_true, beq_iff_eq] at h
  rw [enabled_iff_of_pre (fun p => h L (mem_lines L) p (hPs p)) m]
  simp only [List.mem_cons, List.mem_map, forall_eq_or_imp, forall_exists_index, and_imp,
    forall_apply_eq_imp_iff₂]
  exact and_comm

/-- **Win detection for X, sound and complete, for any guard**: at a reachable
marking some X claim is enabled iff the board has an X line and it is O's turn
(X has just moved). -/
theorem x_win_detect {g : net.Guard} {m : M} (hm : RReach (net.GStep g) m0 m) :
    (∃ L, net.Enabled (xWin L) m) ↔ xLine m = true ∧ m .o_turn = 1 := by
  have s := one_safe hm
  simp only [x_win_enabled_iff, xLine, List.any_eq_true, List.all_eq_true, beq_iff_eq]
  constructor
  · rintro ⟨L, hc, ht⟩
    exact ⟨⟨L, mem_lines L, fun c hc' => by have := hc c hc'; have := s (xp c); omega⟩,
      by have := s .o_turn; omega⟩
  · rintro ⟨⟨L, -, hc⟩, ht⟩
    exact ⟨L, fun c hc' => by rw [hc c hc']; exact Nat.le_refl 1, by omega⟩

theorem o_win_detect {g : net.Guard} {m : M} (hm : RReach (net.GStep g) m0 m) :
    (∃ L, net.Enabled (oWin L) m) ↔ oLine m = true ∧ m .x_turn = 1 := by
  have s := one_safe hm
  simp only [o_win_enabled_iff, oLine, List.any_eq_true, List.all_eq_true, beq_iff_eq]
  constructor
  · rintro ⟨L, hc, ht⟩
    exact ⟨⟨L, mem_lines L, fun c hc' => by have := hc c hc'; have := s (op c); omega⟩,
      by have := s .x_turn; omega⟩
  · rintro ⟨⟨L, -, hc⟩, ht⟩
    exact ⟨L, fun c hc' => by rw [hc c hc']; exact Nat.le_refl 1, by omega⟩

/-! ## As authored: 7,144 markings, some of them illegal -/

theorem X_guard : X.guard = fun _ _ => true := BitNet.guard_nil X fun _ => rfl

/-- **As authored, the reachable markings are exactly the 7,144 certified ones**
(pflow's count), without repeats. -/
theorem authored_reach :
    (∀ m, RReach net.MStep m0 m ↔ m ∈ X.reach.map X.dec) ∧
      (X.reach.map X.dec).Nodup ∧ (X.reach.map X.dec).length = 7144 := by
  refine ⟨fun m => ?_, BitNet.markings_nodup wf_b ccertOK, by rw [List.length_map]; exact reach_length⟩
  have := BitNet.mem_markings_iff wf_b ccertOK m
  rw [X_guard] at this
  exact this

/-- A reachable marking of the authored net: X took the top row, O played on
instead of the claim, and O took the middle row.  Trace (pflow verify can
replay it): `x_play_00 o_play_10 x_play_01 o_play_11 x_play_02 o_play_12`. -/
def illegalWitness : Nat :=
  BitNet.fireN X (BitNet.fireN X (BitNet.fireN X (BitNet.fireN X (BitNet.fireN X
    (BitNet.fireN X n0 .x_play_00) .o_play_10) .x_play_01) .o_play_11) .x_play_02) .o_play_12

theorem illegalWitness_found : (X.cert.find illegalWitness).isSome = true := by decide +kernel

theorem illegalWitness_board : legal (board (X.dec illegalWitness)) = false := by decide +kernel

theorem illegalWitness_lines :
    xLine (X.dec illegalWitness) = true ∧ oLine (X.dec illegalWitness) = true := by
  constructor <;> decide +kernel

/-- **As authored, the net reaches an illegal position**: both players have a
line.  Nothing forces a claim, so play can go on past a win. -/
theorem authored_reaches_illegal :
    ∃ m, RReach net.MStep m0 m ∧ legal (board m) = false ∧ xLine m = true ∧ oLine m = true := by
  have hf := illegalWitness_found
  rw [Option.isSome_iff_exists] at hf
  obtain ⟨d, hd⟩ := hf
  obtain ⟨p, t, he⟩ := Cert.find_sound _ _ _ hd
  have r := (BitNet.reach_sound wf_b ccertOK illegalWitness (List.mem_map.mpr ⟨_, he, rfl⟩)).2
  rw [X_guard] at r
  exact ⟨_, r, illegalWitness_board, illegalWitness_lines⟩

/-! ## As pflow's game search reads it: exactly the legal positions -/

/-- The game-search step: a move may fire only when no win claim is enabled. -/
abbrev AStep := net.GStep XAuto.guard

/-- The property checked at every certified marking of `XAuto`: the board is
legal, and before anyone has won, a line means its owner has just moved. -/
def autoProp (m : M) : Bool :=
  legal (board m) &&
  (!(m .win_x == 0 && m .win_o == 0) ||
    ((!xLine m || m .o_turn == 1) && (!oLine m || m .x_turn == 1)))

/-- `autoProp` on certificate entries. -/
def autoQ : Nat → Nat → Nat → Nat → Bool := fun n _ _ _ => autoProp (XAuto.dec n)

/-- The cut of `XAuto`'s certificate that `GameNets` checks chunk by chunk. -/
def autoCut : List (Nat × Nat × Cert) := Cert.cut 6 0 (2 ^ 31) XAuto.cert

theorem autoCut_length : autoCut.length = 64 := by decide +kernel

theorem autoProp_top : Cert.checkTop autoQ 6 0 (2 ^ 31) XAuto.cert = true := by decide +kernel

-- The kernel checks `autoProp` one certificate chunk per declaration.
#decide_range autoProp_r : Cert.chunkAt autoQ autoCut, 64, 1

theorem autoProp_b : XAuto.cert.check autoQ 0 (2 ^ 31) = true :=
  Cert.check_of_cut 6 0 _ _ autoProp_top
    (chunksOK_of_allRange (l := autoCut) (by
      show allRange (Cert.chunkAt autoQ autoCut) 0 autoCut.length = true
      rw [autoCut_length]; exact autoProp_r))

theorem autoProp_reach {m : M} (hm : RReach AStep m0 m) : autoProp m = true :=
  BitNet.forall_reach_check XAuto_wf_b acertOK autoProp_b m hm

/-- **Every position the game search reaches is legal.** -/
theorem auto_legal {m : M} (hm : RReach AStep m0 m) : legal (board m) = true := by
  have := autoProp_reach hm
  simp only [autoProp, Bool.and_eq_true] at this
  exact this.1

/-- **Win detection is exact in the game search**: before anyone has won, some X
claim is enabled iff X has a line. -/
theorem auto_x_win_exact {m : M} (hm : RReach AStep m0 m) (hx : m .win_x = 0)
    (ho : m .win_o = 0) : (∃ L, net.Enabled (xWin L) m) ↔ xLine m = true := by
  rw [x_win_detect hm]
  have := autoProp_reach hm
  simp only [autoProp, hx, ho, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
    beq_iff_eq, beq_self_eq_true, Bool.and_self, Bool.not_true, Bool.false_or] at this
  constructor
  · exact fun h => h.1
  · intro h
    refine ⟨h, ?_⟩
    rcases this.2.1 with h' | h'
    · rw [h] at h'; cases h'
    · exact h'

theorem auto_o_win_exact {m : M} (hm : RReach AStep m0 m) (hx : m .win_x = 0)
    (ho : m .win_o = 0) : (∃ L, net.Enabled (oWin L) m) ↔ oLine m = true := by
  rw [o_win_detect hm]
  have := autoProp_reach hm
  simp only [autoProp, hx, ho, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
    beq_iff_eq, beq_self_eq_true, Bool.and_self, Bool.not_true, Bool.false_or] at this
  constructor
  · exact fun h => h.1
  · intro h
    refine ⟨h, ?_⟩
    rcases this.2.2 with h' | h'
    · rw [h] at h'; cases h'
    · exact h'

/-- The marking, as bits, of a legal board before any claim: its X, O and empty
places, and the turn of the player due to move. -/
def keyOf (b : Board) : Nat :=
  (cells.zip b).foldl
    (fun acc cd => acc ||| (1 <<< idx (if cd.2 = 1 then xp cd.1 else if cd.2 = 2 then op cd.1
      else pp cd.1)))
    (1 <<< idx (if b.count 1 = b.count 2 then .x_turn else .o_turn))

/-- Every legal board's marking is a certified marking of `XAuto` showing that board. -/
def completeB (k : Nat) : Bool :=
  !legal (digits 9 k) ||
    ((XAuto.cert.find (keyOf (digits 9 k))).isSome &&
      board (XAuto.dec (keyOf (digits 9 k))) == digits 9 k)

-- The kernel checks every code, 243 at a time (81 declarations).
#decide_range complete_b : completeB, 19683, 243

/-- **Every legal position is reached by the game search.** -/
theorem auto_complete (b : Board) (hb : legal b = true) :
    ∃ m, RReach AStep m0 m ∧ board m = b := by
  obtain ⟨k, hk, rfl⟩ := List.mem_map.mp ((legal_count.2.1 b).mp hb)
  have hk' := List.mem_range.mp (List.mem_filter.mp hk).1
  have := allRange_spec complete_b k (Nat.zero_le _) (by simpa using hk')
  simp only [completeB, hb, Bool.not_true, Bool.false_or, Bool.and_eq_true,
    beq_iff_eq] at this
  obtain ⟨hf, hboard⟩ := this
  rw [Option.isSome_iff_exists] at hf
  obtain ⟨d, hd⟩ := hf
  obtain ⟨p, t, he⟩ := Cert.find_sound _ _ _ hd
  exact ⟨_, (BitNet.reach_sound XAuto_wf_b acertOK _ (List.mem_map.mpr ⟨_, he, rfl⟩)).2, hboard⟩

/-- **The boards the game search reaches are exactly the legal positions**, and
there are 5,478 of them. -/
theorem auto_boards_iff_legal :
    (∀ b : Board, (∃ m, RReach AStep m0 m ∧ board m = b) ↔ legal b = true) ∧
      (legalCodes.map (digits 9)).length = 5478 := by
  refine ⟨fun b => ⟨?_, auto_complete b⟩, by rw [List.length_map]; exact legal_count_b⟩
  rintro ⟨m, hm, rfl⟩
  exact auto_legal hm

/-- **The game search reaches exactly 6,420 markings**: the 5,478 positions, and
for each won position the marking after its claim. -/
theorem auto_reach :
    (∀ m, RReach AStep m0 m ↔ m ∈ XAuto.reach.map XAuto.dec) ∧
      (XAuto.reach.map XAuto.dec).Nodup ∧ (XAuto.reach.map XAuto.dec).length = 6420 :=
  ⟨BitNet.mem_markings_iff XAuto_wf_b acertOK, BitNet.markings_nodup XAuto_wf_b acertOK,
    by rw [List.length_map]; exact XAuto_reach_length⟩

end TTT
end Examples
end Pflow
