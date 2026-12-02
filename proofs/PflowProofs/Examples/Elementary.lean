import PflowProofs.Examples.MutexNets
import PflowProofs.Tense.Canonical

/-!
# A worked example: an elementary net, end to end

Core Lean 4 only; no `sorry`, no new axioms.  `#print axioms` on the headline
theorems gives `propext` and `Quot.sound`, plus `Classical.choice` in the
theorems that go through layer 7's decision (`relIter_stable`) or layer 8's
enumeration (`enumBij`), see the roadmap's open items, and in
`fire_is_set_update` (from the `simp` proof of `FinNet.toSet_fire`).  No `native_decide`: every `decide`
here is checked by the kernel.

The net is a two-process mutual exclusion lock, authored as a pflow.xyz
JSON-LD model (`proofs/models/mutex.jsonld`): each process is idle or
critical, and entering the critical section takes the shared `lock` token.

```
  enterA : idleA + lock → critA        enterB : idleB + lock → critB
  exitA  : critA → idleA + lock        exitB  : critB → idleB + lock
  initial marking {idleA, idleB, lock}
```

**Pipeline** (`tools/gen-examples.sh`, all pflow's own tooling):
pflow-xyz's sealer names the model (CID `z4EBG9jDEB…`), go-pflow's
`pflow verify` analyses it (3 reachable states, 1-safe, deadlock-free, live,
mutex, three P-invariants), and `tools/pflow2lean.py` exports it to
`MutexNets.lean`, where the kernel re-checks each of those findings.  The Lean
net is generated from the same model file, never typed by hand.  Two more
models are exported beside it: a **renamed copy** (other place and transition
ids, other order, same labels; a different pflow CID) and the same two
processes **without the lock**.

**What this file proves**, every statement about all reachable markings of the
generated net (layer 2's step relation), not about a list:

1. *Elementary.*  1-safe (`elementary`); a reachable marking is a set of
   places (`marking_is_set`); P/T enabling is the condition/event rule
   (`enabled_iff_en`) and firing is the set update `(m \ pre) ∪ post`
   (`fire_is_set_update`).  General lemmas in `Finite.lean`.
2. *Invariants.*  pflow's three P-invariants are structural (`yᵀC = 0`,
   generated `decide` checks), and layer 7's `LNet.wsum_reach` turns each into
   conservation on every reachable marking (`inv_lock`, `inv_A`, `inv_B`).
   The lock invariant is also *derived* from one process component by L1's
   `invariant_lift`, gluing two copies along `lock` (`inv_lock_lifted`).
3. *Safety and progress.*  Mutual exclusion **from the invariant**
   (`mutex`), with no enumeration, and again by enumeration
   (`mutex_by_enumeration`); deadlock-freedom (`deadlock_free`); the initial
   marking is a home state (`home`); every transition stays live (`live`).
   Without the lock, mutual exclusion fails (`nolock_violates_mutex`).
4. *Codegen (layer 7).*  A three-state backend that stores only who holds
   the lock is `Backend.Correct` for the net, decided by
   `Backend.correct_iff_decideCorrect` (`lock_correct`); the library's
   corollaries then give it the net's guards, safety and invariants
   (`lock_accepts_iff`, `lock_mutex`).  A backend with one wrong transition is
   decided incorrect (`bad_not_correct`).
5. *Future equality (layers 2, 7).*  The mutex and the lock-free variant are
   **not** bisimilar, by the finite decision `bisimilar_iff_decideBisim`
   (`not_bisimilar_nolock`).
6. *Identity (layer 8).*  The renamed copy has a different pflow CID
   (`cids_differ`) and the **same canonical form**: computed by the kernel
   (`canon_renamed`), and predicted without computing it from an explicit
   renaming by `FNet.canon_eq_of_iso` (`canon_renamed'`).  By completeness the
   computed equality *proves* the two models isomorphic (`iso_renamed`), hence
   bisimilar and trace-equivalent (`bisimilar_renamed`, `traceEq_renamed`);
   any hash of the canonical form names both alike (`canon_cid_eq`).  The
   lock-free net has a different canonical form, so it is not isomorphic
   (`not_iso_nolock`).

## Which general theorems apply, and which do not yet

Applied here: `invariant_lift` (L1), `LNet.wsum_reach` (layer 7 / L3), `Backend.correct_iff_decideCorrect`,
`Backend.Correct.accepts_iff_guard`, `.safety_iff`, `.invariant`,
`bisimilar_iff_decideBisim`, `covers_of_closed` (layer 7),
`Isomorphic.bisimilar`, `Bisimilar.traceEq` (layer 2), `FNet.canon_eq_of_iso`,
`Conf.canon_present_eq_iff`, `FNet.cid_eq_of_iso` (layer 8).

Not applicable yet, per the roadmap's open items:
* **pflow's own CID** is not `canon`: the sealer hashes a named presentation,
  so the renamed copy gets a different CID (`cids_differ`).  The theorems say
  what a CID computed as `H (canon …)` would mean, not what today's CID means.
* **Capacities** are outside `LNet`.  The model declares capacity 1 on every
  place; the Lean net ignores capacities and *proves* they are never reached
  (`elementary`), so for this net the two semantics agree.  That is a fact
  about this net, not a theorem about capacity semantics.
* **Guards** (CEL) are not in the model; the backend uses the trivial guard.
* **Composition** is instantiated only at the level of invariants (L1).
  Layer 6a's `OpenBisimilar.glue` (bisimilarity as a congruence for gluing) and
  layer 6b's nesting are not: no second, open-bisimilar process component is
  swapped in here.
* The backend here is written by hand, not generated by a pflow-rs codegen
  backend; what is proved is that *this* LTS is correct, by the same check the
  oracle would need to run.
* **Speed**: `canon` is brute force (`nP! · nT!` orderings, 2880 here); the
  kernel evaluates it in a few seconds at this size and not much beyond.
-/

namespace Pflow
namespace Examples
namespace Elementary

open Tense

/-! ## 1. The mutex is an elementary net -/

/-- The reachable markings are exactly the three the search found. -/
theorem reachable_iff (m : Mutex.net.Marking) :
    RReach Mutex.net.MStep Mutex.m0 m ↔ m ∈ Mutex.X.reach :=
  Mutex.X.reach_iff Mutex.closed m

/-- **1-safe**: no reachable marking puts two tokens on a place. -/
theorem elementary : ∀ m, RReach Mutex.net.MStep Mutex.m0 m → ∀ p, m p ≤ 1 :=
  Mutex.X.one_safe Mutex.closed Mutex.one_safe_b

/-- A reachable marking **is** a set of places. -/
theorem marking_is_set {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    Mutex.X.ofSet (Mutex.X.toSet m) = m :=
  Mutex.X.ofSet_toSet (elementary m hm)

/-- **P/T enabling is the elementary-net-system rule**: inputs marked, and
outputs that are not inputs empty. -/
theorem enabled_iff_en {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m)
    (t : Mutex.T) :
    Mutex.net.Enabled t m ↔
      (∀ p, Mutex.net.pre t p = 1 → m p = 1) ∧
      (∀ p, Mutex.net.post t p = 1 → Mutex.net.pre t p = 0 → m p = 0) :=
  FinNet.en_enabled_iff Mutex.closed Mutex.one_safe_b Mutex.weights01_b hm t

/-- **Firing is the set update** `(m \ pre t) ∪ post t`. -/
theorem fire_is_set_update {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m)
    {t : Mutex.T} (he : Mutex.net.Enabled t m) (p : Mutex.P) :
    Mutex.X.toSet (Mutex.net.fire t m) p =
      ((Mutex.X.toSet m p && !decide (Mutex.net.pre t p = 1)) ||
        decide (Mutex.net.post t p = 1)) :=
  FinNet.toSet_fire Mutex.closed Mutex.one_safe_b Mutex.weights01_b hm he p

/-! ## 2. pflow's P-invariants, conserved (layer 7's `LNet.wsum_reach`) -/

/-- `critA + critB + lock` stays 1. -/
theorem inv_lock {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    Mutex.net.wsum Mutex.Ps Mutex.inv1 m = 1 := by
  rw [LNet.wsum_reach Mutex.net _ Mutex.Ps Mutex.inv1 Mutex.Ts Mutex.hTs
    Mutex.inv1_structural hm]
  exact Mutex.inv1_initial

/-- `critA + idleA` stays 1. -/
theorem inv_A {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    Mutex.net.wsum Mutex.Ps Mutex.inv2 m = 1 := by
  rw [LNet.wsum_reach Mutex.net _ Mutex.Ps Mutex.inv2 Mutex.Ts Mutex.hTs
    Mutex.inv2_structural hm]
  exact Mutex.inv2_initial

/-- `critB + idleB` stays 1. -/
theorem inv_B {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    Mutex.net.wsum Mutex.Ps Mutex.inv3 m = 1 := by
  rw [LNet.wsum_reach Mutex.net _ Mutex.Ps Mutex.inv3 Mutex.Ts Mutex.hTs
    Mutex.inv3_structural hm]
  exact Mutex.inv3_initial

/-- The lock invariant, read as arithmetic on the marking. -/
theorem wsum_inv1 (m : Mutex.net.Marking) :
    Mutex.net.wsum Mutex.Ps Mutex.inv1 m =
      (m .critA : Int) + (m .critB : Int) + (m .lock : Int) := by
  simp only [LNet.wsum, sumOver, Mutex.Ps, Mutex.inv1, List.map, List.sum_cons,
    List.sum_nil]
  omega

/-! ### The lock invariant, lifted from one process (L1, `invariant_lift`)

The mutex is two copies of one *process* component (`idle`, `crit` and the
`lock` it borrows) glued along `lock`.  The component conserves
`crit + lock`; L1's `invariant_lift` turns that into the composite's
`critA + critB + lock`, the invariant pflow reported, without looking at the
composite.  The glued net's columns are the generated net's, so the lifted
invariant is the same fact as `Mutex.inv1_structural` reached another way. -/

inductive PP where
  | idle
  | crit
  | lock
  deriving DecidableEq, Repr

def PPs : List PP := [.idle, .crit, .lock]

/-- One process: `enter` takes `idle` and `lock` to `crit`; `exit` gives them back. -/
def proc : Net PP :=
  [⟨fun | .idle => 1 | .lock => 1 | _ => 0, fun | .crit => 1 | _ => 0⟩,
   ⟨fun | .crit => 1 | _ => 0, fun | .idle => 1 | .lock => 1 | _ => 0⟩]

/-- The component's invariant `crit + lock`. -/
def yProc : PP → Int
  | .crit => 1
  | .lock => 1
  | .idle => 0

theorem proc_inv : IsInvariant PPs proc yProc := isInvariant_of_invB (by decide)

/-- The gluing: each copy's own places, one shared `lock`. -/
def glueMap : PP ⊕ PP → Mutex.P
  | .inl .idle => .idleA
  | .inl .crit => .critA
  | .inl .lock => .lock
  | .inr .idle => .idleB
  | .inr .crit => .critB
  | .inr .lock => .lock

/-- **The composite invariant, by the lift theorem.** -/
theorem inv_lock_lifted_glued :
    IsInvariant Mutex.Ps (glue PPs PPs glueMap proc proc) Mutex.inv1 :=
  invariant_lift PPs PPs Mutex.Ps Mutex.Ps_nodup glueMap
    (fun s => Mutex.hPs (glueMap s)) proc proc yProc yProc Mutex.inv1
    (fun p => by cases p <;> rfl) (fun p => by cases p <;> rfl) proc_inv proc_inv

/-- …and on the net generated from the pflow model. -/
theorem inv_lock_lifted : IsInvariant Mutex.Ps (Mutex.net.toNet Mutex.Ts) Mutex.inv1 :=
  isInvariant_of_cols inv_lock_lifted_glued (by decide)

/-! ## 3. Safety and progress -/

/-- **Mutual exclusion, from the invariant alone** (no state enumeration):
at most one process is critical in any reachable marking. -/
theorem mutex {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    m .critA + m .critB ≤ 1 := by
  have h := inv_lock hm
  rw [wsum_inv1] at h
  omega

theorem not_both_critical {m : Mutex.net.Marking} (hm : RReach Mutex.net.MStep Mutex.m0 m) :
    ¬ (m .critA = 1 ∧ m .critB = 1) := by
  have := mutex hm
  omega

/-- **Mutual exclusion again, by enumerating** the reachable set. -/
theorem mutex_by_enumeration :
    ∀ m, RReach Mutex.net.MStep Mutex.m0 m → m .critA + m .critB ≤ 1 := by
  intro m hm
  have := Mutex.X.forall_reach (q := fun m => decide (m .critA + m .critB ≤ 1))
    Mutex.closed (by decide) m hm
  exact of_decide_eq_true this

/-- **No reachable deadlock.** -/
theorem deadlock_free : ∀ m, RReach Mutex.net.MStep Mutex.m0 m → ∃ t, Mutex.net.Enabled t m :=
  Mutex.X.deadlock_free Mutex.closed (by decide)

/-- **The initial marking is a home state**: the net is reversible. -/
theorem home : ∀ m, RReach Mutex.net.MStep Mutex.m0 m → RReach Mutex.net.MStep m Mutex.m0 :=
  Mutex.X.home Mutex.closed (by decide)

/-- **Live (L4)**: from every reachable marking every transition can be made
enabled again, so no reachable marking leaves a transition permanently dead.
This is possibility, not fairness: a scheduler that always picks A can still
starve B. -/
theorem live : ∀ m, RReach Mutex.net.MStep Mutex.m0 m →
    ∀ t, ∃ m', RReach Mutex.net.MStep m m' ∧ Mutex.net.Enabled t m' :=
  Mutex.X.live Mutex.closed (by decide) (by decide)

/-- **Without the lock, mutual exclusion fails**: some reachable marking has
both processes critical (`pflow verify` refutes `mutex:critA,critB` there too). -/
theorem nolock_violates_mutex :
    ∃ m, RReach MutexNolock.net.MStep MutexNolock.m0 m ∧ m .critA = 1 ∧ m .critB = 1 := by
  have h : MutexNolock.X.reach.any (fun m => decide (m .critA = 1 ∧ m .critB = 1)) = true := by
    decide
  obtain ⟨m, hm, e⟩ := List.any_eq_true.mp h
  exact ⟨m, MutexNolock.X.reachable_of_mem hm, of_decide_eq_true e⟩

/-! ## 4. A backend, checked (layer 7)

The backend is what a code generator might emit for this net: it stores only
*who holds the lock*, three states instead of a five-place marking, and reads
the full marking back on demand. -/

inductive Lock where
  | free
  | heldA
  | heldB
  deriving DecidableEq, Repr

/-- The backend's transitions, as a successor list. -/
def Lock.next : Lock → List (Act × Lock)
  | .free => [(.enterA, .heldA), (.enterB, .heldB)]
  | .heldA => [(.exitA, .free)]
  | .heldB => [(.exitB, .free)]

/-- Read-back: the marking the backend's getters report. -/
def Lock.read : Lock → Mutex.P → Nat
  | .free, p => Mutex.m0 p
  | .heldA, .critA => 1
  | .heldA, .idleB => 1
  | .heldB, .critB => 1
  | .heldB, .idleA => 1
  | _, _ => 0

/-- Deployment: translate a marking into a backend state. -/
def Lock.enc (m : Mutex.P → Nat) : Lock :=
  if m .critA = 1 then .heldA else if m .critB = 1 then .heldB else .free

abbrev lockBackend : Backend Mutex.net := ⟨Lock, Next Lock.next, Lock.enc, Lock.read⟩

def lockStates : List Lock := [.free, .heldA, .heldB]

/-- The net side's cover, for layer 7's decision. -/
theorem covN : ∀ m, RReach (Mutex.net.GStep fun _ _ => true) Mutex.m0 m → m ∈ Mutex.X.reach :=
  fun _ hm => Mutex.X.mem_of_reachable Mutex.closed hm

theorem covB : ∀ s, RReach lockBackend.step (lockBackend.enc Mutex.m0) s → s ∈ lockStates :=
  covers_of_closed (next := Lock.next) (by decide) (by decide)

/-- **The lock backend is correct**: bisimilar to the net with exact read-back,
decided by layer 7's finite check. -/
theorem lock_correct : lockBackend.Correct (fun _ _ => true) Mutex.m0 :=
  (Backend.correct_iff_decideCorrect lockBackend _ Mutex.hTs Mutex.hPs
    (nextB := Lock.next) (fun _ _ _ => Iff.rfl) covN covB).mpr (by decide)

/-- The library's corollary: the backend accepts an action exactly when the
net enables a transition with that label at the read-back marking. -/
theorem lock_accepts_iff {s : Lock} (hs : RReach lockBackend.step (lockBackend.enc Mutex.m0) s)
    (a : Act) :
    (∃ s', lockBackend.step s a s') ↔
      ∃ t, Mutex.net.label t = a ∧ Mutex.net.Enabled t (Lock.read s) ∧ true = true :=
  lock_correct.accepts_iff_guard hs a

/-- The library's corollary: the net's lock invariant holds on everything the
backend reports, so the backend keeps mutual exclusion. -/
theorem lock_mutex {s : Lock} (hs : RReach lockBackend.step (lockBackend.enc Mutex.m0) s) :
    Lock.read s .critA + Lock.read s .critB ≤ 1 := by
  have h := lock_correct.invariant Mutex.Ps Mutex.inv1 Mutex.Ts Mutex.hTs
    Mutex.inv1_structural hs
  rw [Mutex.inv1_initial] at h
  simp only [LNet.wsum, sumOver, Mutex.Ps, Mutex.inv1, List.map, List.sum_cons,
    List.sum_nil] at h
  omega

/-- A backend with one wrong transition: holding the lock, A's state also
accepts `enterB`. -/
def Lock.badNext : Lock → List (Act × Lock)
  | .heldA => [(.exitA, .free), (.enterB, .heldB)]
  | s => Lock.next s

abbrev badBackend : Backend Mutex.net := ⟨Lock, Next Lock.badNext, Lock.enc, Lock.read⟩

/-- **The wrong backend is decided incorrect.** -/
theorem bad_not_correct : ¬ badBackend.Correct (fun _ _ => true) Mutex.m0 := by
  intro h
  have covB' : ∀ s, RReach badBackend.step (badBackend.enc Mutex.m0) s → s ∈ lockStates :=
    covers_of_closed (next := Lock.badNext) (by decide) (by decide)
  have := (Backend.correct_iff_decideCorrect badBackend _ Mutex.hTs Mutex.hPs
    (nextB := Lock.badNext) (fun _ _ _ => Iff.rfl) covN covB').mp h
  revert this
  decide

/-! ## 5. Future equality: the lock is observable -/

/-- **The mutex and the lock-free net are not bisimilar**, by layer 7's finite
decision of layer 2's `Bisimilar`. -/
theorem not_bisimilar_nolock : ¬ Bisimilar Mutex.X.toConf MutexNolock.X.toConf := by
  intro h
  have := (bisimilar_iff_decideBisim Mutex.hTs Mutex.hPs MutexNolock.hTs MutexNolock.hPs
    (l₁ := Mutex.X.reach) (l₂ := MutexNolock.X.reach)
    (fun _ hm => Mutex.X.mem_of_reachable Mutex.closed hm)
    (fun _ hm => MutexNolock.X.mem_of_reachable MutexNolock.closed hm)).mp h
  revert this
  decide

/-! ## 6. Identity: one canonical form, two pflow CIDs (layer 8) -/

/-- The mutex, presented in its model's order (layer 8's `FNet`). -/
def mutexF : FNet Act := Conf.present Mutex.X.toConf Mutex.Ps Mutex.Ts
def renamedF : FNet Act := Conf.present MutexRenamed.X.toConf MutexRenamed.Ps MutexRenamed.Ts
def nolockF : FNet Act := Conf.present MutexNolock.X.toConf MutexNolock.Ps MutexNolock.Ts

/-- pflow's sealer gives the renamed copy a different CID: it hashes names. -/
theorem cids_differ : Mutex.cid ≠ MutexRenamed.cid := by decide

/-- **Same canonical form**, computed by the kernel (2880 orderings each). -/
theorem canon_renamed : mutexF.canon Act.code = renamedF.canon Act.code := by
  set_option maxRecDepth 100000 in decide +kernel

/-- The renaming between the two models, written out. -/
def renameP : Mutex.P → MutexRenamed.P
  | .idleA => .p3 | .critA => .p1 | .lock => .p0 | .idleB => .p4 | .critB => .p2
def unrenameP : MutexRenamed.P → Mutex.P
  | .p3 => .idleA | .p1 => .critA | .p0 => .lock | .p4 => .idleB | .p2 => .critB
def renameT : Mutex.T → MutexRenamed.T
  | .enterA => .t2 | .exitA => .t0 | .enterB => .t3 | .exitB => .t1
def unrenameT : MutexRenamed.T → Mutex.T
  | .t2 => .enterA | .t0 => .exitA | .t3 => .enterB | .t1 => .exitB

/-- The explicit renaming is an isomorphism of the two configurations. -/
def renameIso : ConfIso Mutex.X.toConf MutexRenamed.X.toConf where
  eP := ⟨renameP, unrenameP, fun p => by cases p <;> rfl, fun p => by cases p <;> rfl⟩
  eT := ⟨renameT, unrenameT, fun t => by cases t <;> rfl, fun t => by cases t <;> rfl⟩
  pre := fun t p => by cases t <;> cases p <;> rfl
  post := fun t p => by cases t <;> cases p <;> rfl
  label := fun t => by cases t <;> rfl
  mark := fun p => by cases p <;> rfl

/-- **Same canonical form, predicted without computing it**: layer 8's
soundness theorem applied to the explicit renaming. -/
theorem canon_renamed' : mutexF.canon Act.code = renamedF.canon Act.code := by
  have E := Isomorphic.equivalence (Λ := Act)
  apply FNet.canon_eq_of_iso
  exact E.trans (Mutex.X.toConf.present_iso Mutex.Ps_nodup Mutex.hPs Mutex.Ts_nodup Mutex.hTs)
    (E.trans ⟨renameIso⟩ (E.symm (MutexRenamed.X.toConf.present_iso MutexRenamed.Ps_nodup
      MutexRenamed.hPs MutexRenamed.Ts_nodup MutexRenamed.hTs)))

/-- **The computed canonical forms prove the two models isomorphic**: layer 8's
completeness, with no renaming supplied. -/
theorem iso_renamed : Isomorphic Mutex.X.toConf MutexRenamed.X.toConf :=
  (Conf.canon_present_eq_iff Act.code_inj Mutex.Ps_nodup Mutex.hPs Mutex.Ts_nodup Mutex.hTs
    MutexRenamed.Ps_nodup MutexRenamed.hPs MutexRenamed.Ts_nodup MutexRenamed.hTs).mp
    canon_renamed

/-- Present ⇒ future: isomorphic, hence bisimilar (layer 2). -/
theorem bisimilar_renamed : Bisimilar Mutex.X.toConf MutexRenamed.X.toConf :=
  iso_renamed.bisimilar

/-- Future ⇒ past: bisimilar, hence trace-equivalent (layer 2). -/
theorem traceEq_renamed : TraceEq Mutex.X.toConf MutexRenamed.X.toConf :=
  bisimilar_renamed.traceEq

/-- **Any hash of the canonical form names both models alike** (layer 8's
`FNet.cid_eq_of_iso`), whatever the hash. -/
theorem canon_cid_eq {H : Type} (hash : List Nat → H) :
    hash (mutexF.canon Act.code) = hash (renamedF.canon Act.code) :=
  congrArg hash canon_renamed

/-- Every encoding, so the canonical form too, starts with the number of places. -/
theorem canon_head (F : FNet Act) : (F.canon Act.code).head? = some F.nP := by
  obtain ⟨σP, σT, -, -, e⟩ := FNet.mem_encs.mp (FNet.canon_mem Act.code F)
  rw [e]
  rfl

/-- The lock-free net has a different canonical form (its first entry, the
place count, is 4, not 5), so by layer 8 it is not isomorphic to the mutex. -/
theorem not_iso_nolock : ¬ Isomorphic Mutex.X.toConf MutexNolock.X.toConf := by
  intro h
  have hc : mutexF.canon Act.code = nolockF.canon Act.code :=
    (Conf.canon_present_eq_iff Act.code_inj Mutex.Ps_nodup Mutex.hPs Mutex.Ts_nodup Mutex.hTs
      MutexNolock.Ps_nodup MutexNolock.hPs MutexNolock.Ts_nodup MutexNolock.hTs).mpr h
  have := congrArg List.head? hc
  rw [canon_head, canon_head] at this
  exact absurd this (by decide)

end Elementary
end Examples
end Pflow
