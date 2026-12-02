# Prior work for the tense formalization roadmap

Research note, 2026-12-01 (val run 79b862fa). **No code.** For each layer of
[`ROADMAP-formalization.md`](ROADMAP-formalization.md)
this lists the closest public prior work, what it already proves, and a verdict:

- **KNOWN**: we are formalizing a known result. Cite it; do not present it as new.
- **PARTIAL**: known in a nearby setting; ours differs in the stated way.
- **POSSIBLY NOVEL**: no prior result found. The searches are listed. This is "I
  did not find it", not "it does not exist".

Only public sources were used. Nothing here comes from private notes.

**Citation status marks.** ✔ = I opened or searched the record this run and the
title, authors, venue and link match. ◦ = cited from memory; the paper is
well known, but I did not re-check the bibliographic details (volume, pages) this
run. Before a ◦ item goes into the book, check it. Items marked ◦ carry no link
where I could not confirm a stable one.

## Summary

| # | Layer | Verdict | Closest prior work |
|---|---|---|---|
| 1 | Core: P/T nets, VASS, tropical summaries | **KNOWN** | Karp–Miller 1969 ◦; Baccelli et al. 1992 ◦ (max-plus); Simon 1988 ◦ (tropical weighted automata); Coq: Yamamoto et al. CPP 2017 ✔ |
| 2 | Three equalities | **KNOWN** | Milner 1989 ◦, Park 1981 ◦, van Glabbeek 1990/2001 ◦; van Glabbeek on nets ✔; Hennessy–Milner 1985 ✔ |
| 3 | Canonicity | **KNOWN** (general theory); nets-specific packaging **PARTIAL** | Aczel–Mendler 1989 ✔, Rutten 2000 ✔, Hasuo–Jacobs–Sokolova 2007 ✔, Worrell ◦; Bruni–Montanari–Sammartino 2015 ✔; Lean: CSLib HML theorem ✔ |
| 4 | Zipper as a type | Zipper laws **KNOWN**; "marking is a primitive type separating inductive history from coinductive behaviour" **POSSIBLY NOVEL** | Huet 1997 ◦, McBride 2001 ◦, Abbott et al. ◦, Uustalu–Vene ✔, Schultz–Spivak ✔, Genovese et al. ✔ |
| 5 | Quantities | Parts **KNOWN**; the combination **POSSIBLY NOVEL** (candidate a) | Atkey 2018 ✔, Moon–Eades–Orchard 2021 ✔, Buchholz 2008 ◦, Ćirić et al. 2024 ✔, Miculan–Peressotti ✔, Engberg–Winskel ◦ |
| 6a | Gluing | **KNOWN** (our theorem re-presents a special case of a published one: the strong firing case of BCEHK Thm 4.9 with bidirectional open places, place-only interfaces, no closing) | Baldan–Corradini–Ehrig–Heckel–König 2008 ✔ (Thm 4.9), Bruni–Melgratti–Montanari–Sobociński 2013 ✔, Baez–Master 2020 ✔ |
| 6b | Nesting | Object nets and their decidability **KNOWN**; nested bisimulation as a congruence at bounded depth **POSSIBLY NOVEL** (candidate c) | Valk 1998 ✔, Lomazova–Schnoebelen 1999 ✔, Köhler-Bußmeier 2014 ✔, Bashkin–Lomazova–Jančar ✔, Genovese et al. ✔, Leifer–Milner / Milner bigraphs ✔ |
| 7 | Codegen correctness | **PARTIAL** | CompCert ◦, Pnueli et al. 1998 ◦, VeriSolid ✔, Petri-net-to-Solidity leads ✔ |
| 8 | Canonical identity | **PARTIAL** | McKay–Piperno ✔, Babai ◦, W3C RDFC-1.0 ✔, Hogan 2017 ✔ |

**Candidate-novel points** (details in [the section below](#the-three-candidate-novel-points)):

- (a) tropical QTT grades tied to token counts, with a graded bisimulation:
  **POSSIBLY NOVEL as a combination**. Every ingredient exists separately.
- (b) one equality per tense, marking as a primitive type, one type theory:
  **POSSIBLY NOVEL as a type theory**. The three equalities and past-aware
  equalities for nets are known.
- (c) nested bisimulation as a congruence at bounded nesting depth:
  **POSSIBLY NOVEL for object nets**. The congruence technique exists for
  bigraphs and open nets. The bounded-depth object-net statement was not found.

---

## Layer 1. Core: P/T nets, VASS, tropical summaries

**Verdict: KNOWN.** Novelty, if any, is only that it is mechanized in Lean 4
without mathlib.

Closest prior work:

- Karp & Miller, *Parallel program schemata*, JCSS 3(2), 1969 ◦. The origin of
  vector addition systems and the coverability tree.
- Meseguer & Montanari, *Petri nets are monoids*, Information and Computation
  88(2):105–155, 1990 ✔ ([record](https://portal.mardi4nfdi.de/wiki/Publication:922720)).
  Nets as algebras with parallel and sequential composition. Sassone, *On the
  category of Petri net computations*, TAPSOFT '95, LNCS 915
  ([doi:10.1007/3-540-59293-8_205](https://link.springer.com/doi/10.1007/3-540-59293-8_205)) ✔.
- Baez, Genovese, Master, Shulman, *Categories of Nets*, LICS 2021 ✔
  ([LICS page](https://lics.siglog.org/archive/2021/BaezGenoveseMasterS-CategoriesofNets.html)).
  Three kinds of net and the monoidal categories they generate.
- Max-plus: Baccelli, Cohen, Olsder, Quadrat, *Synchronization and Linearity*,
  Wiley 1992 ◦ (timed event graphs are max-plus linear). Tropical weighted
  automata: I. Simon, *Recognizable sets with multiplicities in the tropical
  semiring*, MFCS 1988 ◦. A language-to-tropical map that turns union into max
  and concatenation into + is exactly a weighted-automaton behaviour over the
  tropical semiring, so `sigma_union` / `sigma_cat` are the standard
  semiring-homomorphism property of a "weight of a language".
- Mechanized: Yamamoto, Sekine, Matsumoto, *Formalization of Karp-Miller tree
  construction on Petri nets*, CPP 2017, pp. 66–78 ✔
  ([doi:10.1145/3018610.3018626](https://dl.acm.org/doi/10.1145/3018610.3018626)),
  Coq. The ANR project
  [Certified Petri Nets (CoqoPetri)](https://anr.fr/Project-ANR-25-CE48-6933) ✔
  aims at a Coq Petri-net library. Coloured-net refinement in Coq (symmetric
  nets): [ResearchGate record](https://www.researchgate.net/publication/220245851_Coloured_Petri_net_refinement_specification_and_correctness_proof_with_Coq) ✔.

**Searched for a Lean Petri net / VASS library** (web search,
2026-12-01): none found. Mathlib has none that I could find. So "Lean 4, no
mathlib, P/T nets with a tropical past summary" is an engineering first, not a
mathematical one. Say "formalized", not "discovered".

## Layer 2. The three equalities

**Verdict: KNOWN.** `iso ⇒ bisim ⇒ trace` and the failure of the converses
(`a.(b+c)` vs `a.b + a.c`) are textbook.

- Milner, *Communication and Concurrency*, Prentice Hall 1989 ◦. Park,
  *Concurrency and automata on infinite sequences*, LNCS 104, 1981 ◦.
- Hennessy & Milner, *Algebraic laws for nondeterminism and concurrency*, JACM
  32(1):137–161, 1985 ✔
  ([doi:10.1145/2455.2460](https://doi.org/10.1145/2455.2460)). The logical
  characterization of bisimilarity on image-finite systems (used in layer 3).
- van Glabbeek, *The linear time – branching time spectrum*, CONCUR 1990, LNCS
  458 ◦, and the Handbook of Process Algebra chapter (2001) ◦. The place of
  trace, bisimilarity and everything between.
- On **Petri nets in particular** (so the three-equalities claim is not new for
  nets either): van Glabbeek, *Structure Preserving Bisimilarity, Supporting an
  Operational Petri Net Semantics of CCSP*, arXiv
  [1509.05842](https://arxiv.org/abs/1509.05842) ✔. He argues that
  structure-preserving bisimilarity (a refinement of bisimilarity close to
  isomorphism on nets) is the right net equivalence. Isomorphism of nets as the
  finest "same net" equality is therefore a known tier, not our idea.
- Mechanized for LTSs: CSLib (the Lean Computer Science Library) has an LTS API
  with bisimulation, and a formalization of CCS with bisimilarity a congruence
  ([Henson & Montesi, arXiv 2602.15078](https://arxiv.org/abs/2602.15078) ✔).
  CSLib builds on mathlib; ours does not, which is the reason it is not reusable
  as is. Spectrum and games in Isabelle: Bisping's work on linear-time–branching-time
  spectroscopy ◦ (not re-checked).

What is ours: the specific *three-tier bundle for P/T nets with markings as
hole* and its Lean proofs. The individual theorems are not.

## Layer 3. Canonicity

**Verdict: KNOWN** for "bisimilarity is equality in the final coalgebra" and
"traces are the Kleisli / free-monoid semantics". **PARTIAL** for the nets
statement `canonical_equalities`: the three canonical characterizations
packaged together for P/T nets is ours, each is known.

- Aczel & Mendler, *A final coalgebra theorem*, Category Theory and Computer
  Science, LNCS 389, 1989, pp. 357–365 ✔
  ([doi:10.1007/BFb0018361](https://doi.org/10.1007/BFb0018361)).
- Rutten, *Universal coalgebra: a theory of systems*, TCS 249(1):3–80, 2000 ✔
  ([doi:10.1016/S0304-3975(00)00056-6](https://doi.org/10.1016/S0304-3975(00)00056-6),
  [CWI copy](https://ir.cwi.nl/pub/48)). Bisimilarity as equality in the final
  coalgebra, the Hennessy–Milner-style argument for finitely branching systems.
- Hasuo, Jacobs, Sokolova, *Generic trace semantics via coinduction*, LMCS 3(4),
  2007 ✔ ([arXiv:0710.2505](https://arxiv.org/abs/0710.2505)). Trace
  equivalence as bisimilarity in a Kleisli category, final coalgebra there =
  initial algebra in Sets. Layer 3 formalizes only the free-monoid half of
  this "past side": `Path` is the unique monoid homomorphism extending single
  steps (`path_unique`), and `TraceEq` is, by definition, equality of the
  languages `w ↦ ∃ e, Path c w e` (`traceEq_iff_trace_eq` is near-definitional).
  Nothing Kleisli is formalized.
- Worrell, *On the final sequence of a finitary set functor*, TCS 338, 2005 ◦.
  The ω+ω-step terminal sequence for finitary 𝒫_fin. The roadmap's "Honest
  scope" note already cites it. Note: the Lean `Beh` is the terminal sequence
  of the full powerset 𝒫; it coincides with 𝒫_fin's level by level only when
  the label set Λ is finite.
- Graded view of the whole spectrum: Dorsch, Milius, Schröder, *Graded monads
  and graded logics for the linear time – branching time spectrum*, CONCUR 2019
  ✔ ([arXiv:1812.01317](https://arxiv.org/abs/1812.01317),
  [doi:10.4230/LIPIcs.CONCUR.2019.36](https://drops.dagstuhl.de/entities/document/10.4230/LIPIcs.CONCUR.2019.36)).
  Ford, Milius, Schröder, *Behavioural preorders via graded monads*, LICS 2021
  ✔ ([arXiv:2011.14339](https://arxiv.org/abs/2011.14339)). Bisimilarity,
  trace and the spectrum as graded semantics of one functor. **Terminology
  trap:** "graded" here means *depth-graded* (n-step behaviour), not
  *semiring-graded resource use*. It is not our layer 5, but it is the closest
  published unification of the three equalities and layer 3 should cite it.
- **Coalgebraic treatments of Petri nets specifically:**
  - Bruni, Montanari, Sammartino, *A coalgebraic semantics for causality in
    Petri nets*, arXiv [1507.06462](https://arxiv.org/abs/1507.06462) ✔.
    Causal case graphs and History-Dependent automata; causal trees as the
    final coalgebra; its bisimilarity matches Darondeau–Degano's causal
    bisimilarity. It lists the hereditary-history-preserving extension as open.
  - Bonchi & Montanari, *Symbolic and asynchronous semantics via normalized
    coalgebras*, LMCS 2011 ✔ ([arXiv:1103.0437](https://arxiv.org/abs/1103.0437)).
    Open Petri nets and asynchronous π, saturated and normalized coalgebras.
  - Caltais, *Coalgebraic tools for bisimilarity and decorated trace
    semantics*, arXiv [1502.02910](https://arxiv.org/abs/1502.02910) ✔.
  I found no paper giving a complete trace-and-bisimulation coalgebraic
  treatment of plain P/T nets with markings. The interleaving LTS of a net is
  an ordinary image-finite LTS, so the general theory applies directly; that is
  why this is KNOWN in substance.
- Mechanized: Lean has M-types as final coalgebras of polynomial functors
  (Avigad, Carneiro, Hudon, *Data types as quotients of polynomial functors*,
  ITP 2019 ✔, [doi:10.4230/LIPIcs.ITP.2019.6](https://drops.dagstuhl.de/entities/document/10.4230/LIPIcs.ITP.2019.6)),
  with a bisimulation principle `M.bisim`. CSLib has the Hennessy–Milner theorem
  for image-finite LTSs (Montesi, Peressotti, Rademaker, arXiv
  [2602.15409](https://arxiv.org/abs/2602.15409) ✔), presumably the
  characterisation by HML formulas (not re-checked). Our
  `hbisimilar_iff_forall_approx` is the ω-approximation lemma (`~ = ⋂ₙ ~ₙ` on
  image-finite systems), often also called Hennessy–Milner; the modal logic is
  not formalized here. Ours differs by building `Z` concretely as the
  terminal-sequence limit without mathlib and by the `InfBranch` counterexample
  packaged with it; neither is a new theorem.

## Layer 4. Zipper as a type

**Verdict, split:**
- Zipper, plug/focus, "moving the hole forward is firing": **KNOWN**.
- "A type theory in which the marking is a *primitive type* separating
  inductive history from coinductive behaviour": **POSSIBLY NOVEL**.

Prior work on the pieces:

- Huet, *The Zipper*, JFP 7(5):549–554, 1997 ◦. McBride, *The derivative of a
  regular type is its type of one-hole contexts*, 2001 (unpublished note,
  [PDF](https://people.cs.nott.ac.uk/psztxa/publ/regular.pdf)) ✔ (note exists;
  link is to the Nottingham copy). Abbott, Altenkirch, Ghani, McBride,
  *Derivatives of containers*, TLCA 2003, LNCS 2701
  ([PDF](https://people.cs.nott.ac.uk/psztxa/publ/tlca03.pdf)) ✔, and
  *∂ for data*, Fundamenta Informaticae 65(1–2), 2005 ✔
  ([record](https://content.iospress.com:443/articles/fundamenta-informaticae/fi65-1-2-02)).
  These make the *left/inductive* half (context of a hole) a derivative.
- Zippers as comonads on coinductive structures: Uustalu & Vene, *Comonadic
  notions of computation*, ENTCS 203(5):263–284, 2008 ✔
  ([doi:10.1016/j.entcs.2008.05.029](https://doi.org/10.1016/j.entcs.2008.05.029)).
  The "stream zipper" is a comonad; layer 4 states the laws but not the comonad
  (the roadmap says so), which is where this literature applies.
- Quantitative type theory: Atkey, *Syntax and semantics of quantitative type
  theory*, LICS 2018 ✔
  ([doi:10.1145/3209108.3209189](https://doi.org/10.1145/3209108.3209189),
  [Strathprints PDF](https://core.ac.uk/download/157766809.pdf)); McBride, *I got
  plenty o' nuttin'*, 2016 ◦. Graded modal dependent type theory: Moon, Eades,
  Orchard, ESOP 2021 ✔ ([arXiv:2010.13163](https://arxiv.org/abs/2010.13163),
  [doi:10.1007/978-3-030-72019-3_17](https://doi.org/10.1007/978-3-030-72019-3_17));
  Choudhury, Eades, Eisenberg, Weirich, *A graded dependent type system with a
  usage-aware semantics*, POPL 2021 ✔ ([doi:10.1145/3434331](https://dl.acm.org/doi/pdf/10.1145/3434331)).
  None has a marking or state as a primitive type.
- Temporal: Schultz & Spivak, *Temporal type theory: a topos-theoretic approach
  to systems and behavior*, Birkhäuser 2019 ✔
  ([arXiv:1710.10258](https://arxiv.org/abs/1710.10258),
  [doi:10.1007/978-3-030-00704-1](https://doi.org/10.1007/978-3-030-00704-1)).
  Types are sheaves on a time line, behaviours over intervals; there is a
  type-theoretic account of past and future windows, but time is the base, not
  a marking, and there is no inductive/coinductive split with a hole.
- Nets and type theory (Statebox): Genovese et al., *The mathematical
  specification of the Statebox language*, arXiv
  [1906.07629](https://arxiv.org/abs/1906.07629) ✔; Genovese, Herold, Loregian,
  Palombi, *A categorical semantics for hierarchical Petri nets*, arXiv
  [2102.00096](https://arxiv.org/abs/2102.00096) ✔; Genovese et al., *idris-ct*,
  arXiv [1912.06191](https://arxiv.org/abs/1912.06191) ✔; Genovese, Loregian,
  Palombi, *A categorical semantics for bounded Petri nets*, arXiv
  [2101.09100](https://arxiv.org/abs/2101.09100) ✔. Nets as presentations of
  free symmetric monoidal categories, formalized in Idris. The book's own post
  argues this loses the hole ([The Zipper Whose Hole Is a Universe](https://blog.stackdump.com/posts/tense-type-theory));
  that is the author's claim, not a published result.
- Marking-as-state in a type system is not unknown in *programming*: typestate
  (Strom & Yemini 1986 ◦; Aldrich et al., Plaid ◦), indexed/Hoare-style state
  types (Nanevski et al., Hoare Type Theory ◦), session types as linear logic
  (Caires & Pfenning, CONCUR 2010 ◦). Those track a state in the type, but none
  separates an *inductive history* from a *coinductive future* around a
  primitive state, and none is one type theory with an equality per tense.
- Past as a first-class object in nets: reversible Petri nets (Melgratti,
  Mezzina, Ulidowski, *Reversing place transition nets*, LMCS 2020 ◦; Philippou
  & Psara 2018 ◦) and back-and-forth bisimulation (see candidate b).

**Searched (web, alphaXiv not needed):** "type theory state primitive type
zipper past future inductive history coinductive behavior Petri net", "tense
type theory", Statebox / Genovese type theory, temporal type theory. Nothing
matched except the book's own post.

## Layer 5. Quantities

**Verdict: the ingredients are KNOWN; the combination is POSSIBLY NOVEL**
(candidate a). This is the deferred, hardest layer, and the cleanest novelty
claim.

- Grades: Atkey 2018 ✔, Moon–Eades–Orchard 2021 ✔, Choudhury et al. 2021 ✔
  (above). Also: Orchard, Liepelt, Eades, *Quantitative program reasoning with
  graded modal types*, ICFP 2019 ◦; Ghica & Smith, *Bounded linear types in a
  resource semiring*, ESOP 2014 ◦; Girard, Scedrov, Scott, *Bounded linear
  logic*, TCS 97, 1992 ◦ (exponentials graded by polynomials, the ancestor of
  resource-indexed modalities). All treat a *general* semiring. I found no
  instance named tropical/max-plus, and none tied to counts of anything that
  evolves under a transition system.
- Nets as linear resources (the ℕ-grade ancestor): Engberg & Winskel, *Petri
  nets as models of linear logic*, CAAP 1990, LNCS 431:147–161 ✔
  ([doi:10.1007/3-540-52590-4_46](https://www.doi.org/10.1007/3-540-52590-4_46));
  Martí-Oliet & Meseguer, *From Petri nets to linear logic*, LNCS 389:313–340,
  1989 ✔ ([doi:10.1007/BFb0018359](https://www.doi.org/10.1007/BFb0018359);
  MSCS version 1991 ✔ [record](https://www.cambridge.org/core/journals/mathematical-structures-in-computer-science/article/from-petri-nets-to-linear-logic/AA81DDFAA733B6F8D7B6DC7B47E4E4F0)).
  A token is a linear resource; places are propositions. This is the closest
  precursor to "grade = token count", but it is *linear logic over a net*, with
  no semiring grade and no graded equality.
- Weighted/semiring bisimulation: Buchholz, *Bisimulation relations for
  weighted automata*, TCS 393(1–3), 2008 ◦ (cited by others ✔); Buchholz &
  Kemper, *Model checking for a class of weighted automata*, arXiv
  [cs/0304021](https://arxiv.org/abs/cs/0304021) ✔; Damljanović, Ćirić,
  Ignjatović, *Bisimulations for weighted automata over an additively
  idempotent semiring* ✔
  ([record](https://www.researchgate.net/publication/260442051_Bisimulations_for_weighted_automata_over_an_additively_idempotent_semiring));
  Ćirić, Micić, Matejić, Stamenković, *Simulations and bisimulations for
  max-plus automata*, Discrete Event Dynamic Systems 34(2):269–295, 2024 ✔
  ([doi:10.1007/s10626-024-00395-1](https://doi.org/10.1007/s10626-024-00395-1));
  Miculan & Peressotti, *Weak bisimulations for labelled transition systems
  weighted over semirings*, arXiv [1310.4106](https://arxiv.org/abs/1310.4106) ✔;
  Bonchi et al., *Up-to techniques for weighted systems*, arXiv
  [1701.05001](https://arxiv.org/abs/1701.05001) ✔. These define bisimulation
  where a step has a *weight* in a semiring and related states must agree on
  weights. Max-plus is covered for *automata*, not for nets with a marking, and
  the weight is an edge weight, not a typing grade.
- Max-plus and nets: timed event graphs / safe timed nets as (max,+) automata
  ([Modeling of safe time Petri nets by interval weighted automata](https://www.sciencedirect.com/science/article/pii/S2405896321000495) ✔;
  Baccelli et al. ◦). Here tropical is a *timing* algebra, not a resource
  grade.
- Graded semantics (different sense): Dorsch–Milius–Schröder ✔, Ford–Milius–Schröder ✔
  (depth-graded). Do not confuse with semiring grades.
- A 2026 paper reads "places as types, tokens as resources" for causal
  inference: Delbianco, Tohmé, Bodanza, *From Type to Token: Petri nets,
  individual token philosophy, and individualized causal effects*, arXiv
  [2611.05703](https://arxiv.org/abs/2611.05703) ✔ (listing only; unrelated
  aim). It shows the place/type slogan is in the air, with no type theory.

**Searched:** "graded type theory Petri nets resource semiring tokens
quantitative type theory"; "tropical semiring graded bisimulation weighted
Petri nets max-plus bisimulation"; QTT + tropical. No result joins them.

A check for the Lean worker: Atkey's model needs conditions on the grade
semiring (my recollection is positivity-type conditions, zero-sum-free and
without zero divisors). The tropical semiring `(ℕ ∪ {−∞}, max, +)` looks like
it meets them, but verify against Atkey §2 and the layer-1 `Trop` laws before
asserting it. ◦

## Layer 6a. Gluing

**Verdict: KNOWN.** The congruence theorem is published for open Petri nets.
Our `OpenBisimilar.glue` is a mechanized re-presentation of a **special case**
of it: the strong firing case of BCEHK Thm 4.9, for open places that are both
input and output, place-only interfaces (no transition synchronisation), and no
closing of open places. Do not describe it as new, and do not describe it as
the whole of Thm 4.9.

How the Lean differs from BCEHK (checked against the paper, review run 41cee4cc):

1. BCEHK open places are input (`+s`), output (`−s`) or both (§1). In the Lean
   every boundary place is both: the environment may set any boundary marking
   before any step.
2. BCEHK compose `Z₁ +_{Z₀} Z₂` along an interface **net** `Z₀`, which may
   contain transitions (synchronisation), and §5.1 closes places. `ONet.glue`
   is places only, over one common boundary `B`, and keeps all of `B` open.
3. BCEHK observe environment moves as labels `±s` and relate whole markings up
   to a correspondence `η` of open places. The Lean quantifies over the
   boundary marking, relates internal markings only, and fixes `η = id`. For
   bidirectional places with no hiding these are interchangeable.
4. Thm 4.9 is strong **and weak** firing bisimilarity; the Lean is strong only.

BCEHK §7 remarks that the case with no input/output distinction and no
synchronisation is the one covered by Milner–Leifer's bigraph encoding and by
Sassone–Sobociński (refs [27, 35] there). That is the closest match to the Lean.

Since the review, `Composition.lean` also has `OpenBisimilar.closePart` (closing
part of the boundary at a fixed marking preserves open bisimilarity, the
analogue of BCEHK Prop. 5.1 in the same restricted setting), `OpenBisimilar.lift`
(widening the boundary) and `OpenBisimilar.seq` (congruence for cospan
composition `I → N ← J`, `J → M ← K`, with `J` closed at a marking). Plain
`OpenBisimilar.glue` is shared-place gluing along a common open boundary, not
cospan composition.

- **Baldan, Corradini, Ehrig, Heckel, König, *Bisimilarity and
  behaviour-preserving reconfigurations of open Petri nets*, LMCS 4(4:3), 2008
  ✔ ([arXiv:0809.4115](https://arxiv.org/abs/0809.4115)).** Open nets with
  input/output interface places and a colimit (pushout) composition. Their
  bisimulations observe the open places by labels `+s` / `−s` (the environment
  inserting or removing a token), "pivotal for the congruence results" (§4.1).
  Strong and weak, step and firing bisimilarity are congruences for
  composition (Thm 4.5; strong step 4.7, weak step 4.8, firing 4.9). Our
  `IsOpenBisim` (quantify over boundary markings, require matched boundary
  marking) is the same idea, restricted as listed above: the environment acts
  *between* steps. Their step
  vs firing split (Fig. 5) is outside our scope.
- Bruni, Melgratti, Montanari, Sobociński, *Connector algebras for C/E and P/T
  nets' interactions*, LMCS 9(3), 2013 ✔
  ([arXiv:1307.0204](https://arxiv.org/abs/1307.0204)). Nets with boundaries;
  bisimilarity is a congruence for `;` and parallel composition, in strong and
  banking (weak) semantics. Origin: Sobociński, *Representations of Petri net
  interactions*, CONCUR 2010 ◦; Bruni, Melgratti, Montanari, CONCUR 2011 ◦
  (titles not re-checked).
- Sassone & Sobociński, *A congruence for Petri nets*, PNGT 2004 ✔ (cited in
  Baldan et al. as [35]); Nielsen, Priese, Sassone, *Characterizing behavioural
  congruences for Petri nets*, CONCUR 1995 ✔ (cited as [29]); both derive a
  congruence by putting the net in a universal context.
- Baez & Master, *Open Petri nets*, MSCS 30(3):314–341, 2020 ✔
  ([arXiv:1808.05415](https://arxiv.org/abs/1808.05415),
  [doi:10.1017/S0960129520000043](https://doi.org/10.1017/S0960129520000043)).
  Cospan composition, the reachability and operational semantics as double
  functors. No bisimulation congruence there. Baez & Pollard, *A compositional
  framework for reaction networks*, Rev. Math. Phys. 29, 2017 ◦.
  Genovese, *The essence of Petri net gluings*, 2019 ✔ (listed; see the Statebox
  references above).
- Resource bisimilarity (a congruence for *marking sum*, a different
  composition): Lomazova, Bashkin, Jančar, *Resource bisimilarity in Petri nets
  is decidable*, Fundamenta Informaticae 186(1–4), arXiv
  [2101.07711](https://arxiv.org/abs/2101.07711) ✔.

What differs in ours: (i) mechanization in Lean 4 without mathlib; (ii) the
explicit boundary-marking quantification rather than ± labels; (iii) the
negative results `bisimilar_not_congruence` and `bisimilar_everywhere_not_congruence`
(plain bisimilarity, and "bisimilar from every boundary marking", are not
congruences), which BCEHK handle implicitly by observing the interface. If
the worker wants to claim (iii) is new, first check §4 of arXiv:0809.4115 for an
equivalent counterexample. Open items on the roadmap (pushout universal
property, associativity up to `OIso`) are covered in Baez–Master (cospan
category) and Baldan et al. (colimit composition).

## Layer 6b. Nesting

**Verdict:** nets-within-nets and their decidability profile are **KNOWN**.
"Nested bisimulation is a congruence for nesting, recursively, at bounded
depth `d`" is **POSSIBLY NOVEL** for Valk/Lomazova-style object nets
(candidate c). The technique has precedents (below), so it is a gap in the
literature I could find, not a surprising theorem.

- Valk, *Petri nets as token objects: an introduction to elementary object
  nets*, ICATPN 1998, LNCS 1420:1–25 ✔
  ([doi:10.1007/3-540-69108-1_1](https://doi.org/10.1007/3-540-69108-1_1),
  [Hamburg PDF](https://www2.informatik.uni-hamburg.de/tgi/publikationen/public/data/1998/Valk98/Valk98.pdf)).
  Introduction only, no theorems.
- Köhler-Bußmeier, *A survey on decidability results for
  elementary object systems*, Fundamenta Informaticae 130(1):99–123, 2014 ✔
  ([doi:10.3233/FI-2014-983](https://doi.org/10.3233/FI-2014-983)). EOS are
  equivalent to counter programs; reachability and liveness are undecidable
  even for conservative EOS; boundedness is decidable for conservative EOS.
  EOS nesting depth is two.
- Lomazova & Schnoebelen, *Some decidability results for nested Petri nets*,
  Perspectives of System Informatics 1999, LNCS 1755:208–220 ✔
  ([Springer chapter 10.1007/3-540-46562-6_18](https://link.springer.com/chapter/10.1007/3-540-46562-6_18)).
  Reachability and boundedness undecidable; termination and inevitability
  decidable. Lomazova, *Nested Petri nets: multi-level and recursive systems*,
  Fundamenta Informaticae 47(3–4), 2001 ✔
  ([record](https://content.iospress.com/articles/fundamenta-informaticae/fi47-3-4-09)):
  termination decidable for multi-level and recursive NP-nets.
- Hierarchical nets via category theory: Genovese, Herold, Loregian, Palombi
  (arXiv [2102.00096](https://arxiv.org/abs/2102.00096) ✔). Functorial
  semantics and a smart-contract implementation sketch. **No bisimulation
  or congruence statement**.
- Bisimulation notions near nesting: Lomazova–Bashkin–Jančar resource
  bisimilarity ✔ (decidable; a congruence for adding tokens, not for replacing
  a nested net); Gorrieri & Lanese on reversible equivalences ✔ (below).
- The **congruence technique that would carry candidate (c)**: Milner's
  bigraphs, where nesting (locality) is a first-class structure and bisimilarity
  of the derived labelled transition system is a congruence for all contexts,
  by relative pushouts. Leifer & Milner, *Deriving bisimulation congruences for
  reactive systems*, CONCUR 2000 ✔ (cited in Baldan et al. as [20]); Leifer's
  dissertation and Milner's *Pure bigraphs*, Cambridge TR-614 ✔
  ([PDF](https://www.cl.cam.ac.uk/techreports/UCAM-CL-TR-614.pdf));
  Jensen–Milner TR-580 ✔ ([PDF](https://www.cl.cam.ac.uk/techreports/UCAM-CL-TR-580.pdf)).
  Leifer–Milner use Petri nets as a case study, but only the link-graph half
  (no nesting), TR-598 ✔ ([PDF](https://www.cl.cam.ac.uk/techreports/UCAM-CL-TR-598.pdf)).
  I found no statement encoding Valk-style object nets in bigraphs and
  deriving congruence for token-net replacement.

**Deviations from Valk/Lomazova in the Lean (`Nesting.lean`).** The
congruence is for this variant, and claim (c) should say so:

- No horizontal synchronisation: two tokens in one place never synchronise with
  each other; only system-with-token (vertical) synchronisation exists.
- Autonomous token steps are observable, with the token's own label; in the
  object-net literature they are usually internal events of the object.
- Value semantics: moving or copying a token copies its whole state; there is no
  reference semantics.

Also: `NBisim d` is strong bisimilarity of the flattened depth-`d` system
(`NBisim.spec`), not a token-wise recursive equality. Token-wise correspondence
(`TokEq`) is what the congruence assumes. The token-wise notion is `NEq`, with
`NEq.nbisim` (`NEq ⊆ NBisim`) and `NBisim.not_tokenwise` (strict).

**What the decidability literature already implies for the roadmap's caveat.**
Bounding each level is not enough: EOS and NP-net reachability and boundedness
are undecidable ✔. By Jančar 1995 ✔ bisimilarity is undecidable for unbounded
P/T nets, and a P/T net is an object net with trivial token nets, so
(my inference) nested bisimilarity is undecidable without a bound on the
number of live token-net instances, matching the roadmap's warning. I did not
find a result for "bounded depth *and* bounded instances per place". A system
with bounded depth, finitely many places, transitions and templates at every
level, and a bound on the tokens per place at every level (token-net instances
*and* black tokens) is finite-state, so ordinary partition refinement decides it
(Layer 7); the roadmap's decidable fragment is that case. Bounding instances
alone is not enough: one instance of a token net whose own P/T marking is
unbounded already breaks finiteness.

**Searched:** "bisimulation congruence nested Petri nets object nets
elementary object systems bounded nesting depth"; Valk / Köhler-Bußmeier /
Lomazova bisimulation; resource bisimulation for nested nets. Nothing proves a
congruence for token-net replacement. (An abstract snippet suggested the
resource-bisimulation line "treats ordinary, high-level and nested nets";
I could not confirm that for arXiv:2101.07711 and it concerns marking sums.)

## Layer 7. Codegen correctness

**Verdict: PARTIAL.** Bisimulation/simulation as compiler correctness is
standard; Petri-net-to-contract generators exist; I found none with a
bisimulation proof of the net-to-contract translation.

- Verified compilation by simulation: Leroy, *Formal verification of a
  realistic compiler*, CACM 52(7), 2009 ◦ (CompCert; forward/backward
  simulation diagrams); Pnueli, Siegel, Singerman, *Translation validation*,
  TACAS 1998 ◦; Necula, *Translation validation for an optimizing compiler*,
  PLDI 2000 ◦. These are the template for "backend bisimilar to its net".
- Decision procedure for bounded nets: Paige & Tarjan, *Three partition
  refinement algorithms*, SIAM J. Comput. 16(6), 1987 ◦; Kanellakis & Smolka,
  *CCS expressions, finite state processes, and three problems of equivalence*,
  Information and Computation 86, 1990 ◦. Decidability for the *bounded* case
  of the finer equivalences: Cesco & Gorrieri, *Decidability of two truly
  concurrent equivalences for finite bounded Petri nets*, arXiv
  [2104.14856](https://arxiv.org/abs/2104.14856) ✔.
- Smart contracts from transition systems or nets: Mavridou, Laszka,
  Stachtiari, Dubey, *VeriSolid: correct-by-design smart contracts for
  Ethereum*, FC 2019, arXiv [1901.01292](https://arxiv.org/abs/1901.01292) ✔
  (transition-system models, verified properties, Solidity code generation;
  builds on FSolidM ◦). *Secure Smart Contract Generation Based on Petri
  Nets* ✔ ([record](https://www.researchgate.net/publication/338358356_Secure_Smart_Contract_Generation_Based_on_Petri_Nets),
  lead only). Idani, *Transpilation of Petri nets into B* ✔ (lead, correct by
  design transpiler to C/Ada).
  Genovese et al. (arXiv [2102.00096](https://arxiv.org/abs/2102.00096) ✔)
  discuss implementing hierarchical nets in a transaction-based contract
  environment (engineering overview, no proof).
- Bisimulation proofs of net encodings: *Encoding Petri nets into CCS*, arXiv
  [2404.14385](https://arxiv.org/abs/2404.14385) ✔ (weak bisimilarity between
  a net and its encoding); a bisimulation-equivalent transition-system/net
  translation is in the *Translations between textual transition systems and
  Petri nets* lead ✔.
- CEL guard preservation under bisimulation (a state predicate closed under
  bisimilarity) is the standard HML-invariance of bisimilarity (Hennessy–Milner ✔);
  P-invariant preservation by a bisimilar backend follows because invariants
  are state predicates.

Not searched: verified Solana/CosmWasm toolchains, and Lean verified
partition refinement (Isabelle has verified minimization; ◦ not checked).

## Layer 8. Canonical identity

**Verdict: PARTIAL.** The technique is known graph canonization. "A CID names
an isomorphism class of P/T nets" is an application; I found no published
treatment of content-addressing nets up to isomorphism.

- A net is a bipartite weighted digraph, so net isomorphism reduces to labelled
  graph isomorphism (my observation; the converse, GI-completeness, follows
  because any graph embeds as a net with unit arcs, ◦ not re-checked).
  Canonical labelling: McKay & Piperno, *Practical graph isomorphism, II*,
  J. Symbolic Computation 60:94–112, 2014 ✔
  ([arXiv:1301.1493](https://arxiv.org/abs/1301.1493),
  [doi:10.1016/j.jsc.2013.09.003](https://doi.org/10.1016/j.jsc.2013.09.003)),
  nauty / Traces. Babai, *Graph isomorphism in quasipolynomial time*, STOC 2016
  ([arXiv:1512.03547](https://arxiv.org/abs/1512.03547)) ◦.
- Content addressing of *labelled graphs / RDF up to isomorphism*: W3C
  *RDF Dataset Canonicalization (RDFC-1.0)* ✔ ([w3.org/TR/rdf-canon](https://www.w3.org/TR/rdf-canon/)),
  whose abstract says a hash of the canonical form supports the isomorphism
  and digital-signing use cases; Hogan, *Canonical forms for isomorphic and
  equivalent RDF graphs: algorithms for leaning and labelling blank nodes*,
  ACM Transactions on the Web 11(4):1–62, 2017 ✔
  ([doi:10.1145/3068333](https://doi.org/10.1145/3068333)). The pflow JSON-LD
  nets sit squarely in this setting; the roadmap's "sorted-incidence or
  refinement-based canonical form" is color refinement (1-WL) plus
  individualization, the algorithm family above. The completeness direction
  is the hard one, and for general graphs it is exactly the canonical-labelling
  problem, so a *complete* form is as hard as GI; a sound-only form (equal
  canon ⇒ iso) is easy, matching the roadmap's ordering.
- Symmetry reduction in coloured nets (canonical representatives of markings,
  Schmidt, 2000 ◦): canonization of *states*, not of the net.
- Content-addressed code (Unison, Nix) ◦ identifies terms by hash after
  normalization, not by graph-iso class.

**Searched:** "canonical labeling Petri net isomorphism content addressing";
the RDF canonicalization line. No Petri-net-specific CID/canonical-form paper.

## Decidability (cross-cutting)

- **Bisimilarity:** undecidable for labelled P/T nets: Jančar, *Undecidability
  of bisimilarity for Petri nets and some related problems*, TCS 148(2):281–301,
  1995 ✔ ([doi:10.1016/0304-3975(95)00037-W](https://doi.org/10.1016/0304-3975(95)00037-W),
  [PDF](https://mimuw.edu.pl/~sl/teaching/22_23/TW/LITERATURA/Jancar1995.pdf)).
  Holds with a fixed net structure and only 2 unbounded places; also language
  equivalence and reachability-set equality. Preliminary: STACS 1994, LNCS 775,
  Edinburgh TR ECS-LFCS-93-261 ✔. Decidable if deterministic up to
  bisimilarity, and for semilinear bisimulations (extends BPP). Decidable for
  finite-state (bounded) nets by partition refinement ◦ (above).
- **Reachability:** decidable (Mayr, STOC 1981 ◦; Kosaraju, STOC 1982 ◦;
  Lambert, TCS 99, 1992 ◦; Leroux, POPL 2011 ◦). Lower bounds:
  Czerwiński, Lasota, Lazić, Leroux, Mazowiecki, *The reachability problem
  for Petri nets is not elementary*, arXiv [1809.07115](https://arxiv.org/abs/1809.07115) ✔.
  **Ackermann-complete:** Czerwiński & Orlikowski, *Reachability in vector
  addition systems is Ackermann-complete*, arXiv
  [2104.13866](https://arxiv.org/abs/2104.13866) ✔ (FOCS 2021 ◦); Leroux,
  *The reachability problem for Petri nets is not primitive recursive*, arXiv
  [2104.12695](https://arxiv.org/abs/2104.12695) ✔ (independent lower bound;
  the arXiv page calls v4 a journal version of a FOCS paper, venue year not
  settled). Upper bound: Leroux & Schmitz, *Reachability in vector addition
  systems is primitive-recursive in fixed dimension*, LICS 2019 ✔
  ([doi:10.1109/LICS.2019.8785796](https://doi.org/10.1109/lics.2019.8785796)).
- **Truly concurrent equivalences (past-aware):** history-preserving
  bisimilarity is decidable for safe and bounded nets; hereditary
  history-preserving bisimilarity is undecidable even for safe nets (Jurdziński
  & Nielsen, STACS 2000 ◦; stated in Gorrieri & Lanese, *Decidable reversible
  equivalences for finite Petri nets*, arXiv
  [2506.11517](https://arxiv.org/abs/2506.11517) ✔, which also shows
  causal-net bisimilarity and its hereditary version coincide).
- **Nested:** reachability/boundedness undecidable, termination decidable ✔
  (Layer 6b).
- Mechanized: Karp–Miller tree in Coq ✔ (Layer 1). No mechanized
  undecidability of net bisimilarity found.

---

## The three candidate-novel points

### (a) QTT grades in the tropical semiring tied to token counts, with a graded bisimulation: POSSIBLY NOVEL (combination)

Found separately: QTT and graded modal dependent type theories over *any*
semiring (Atkey ✔, Moon–Eades–Orchard ✔, Choudhury et al. ✔); nets as linear
logic, tokens as linear resources (Engberg–Winskel ✔, Martí-Oliet–Meseguer
✔); bisimulation weighted over semirings including max-plus, for automata
(Buchholz ◦/✔ by citation, Ćirić et al. ✔, Miculan–Peressotti ✔); max-plus
algebra for timed nets (Baccelli ◦). Not found: a type theory whose grades
are drawn from the tropical semiring and *account for* tokens/markings; a
bisimulation on nets that matches *typing grades* (rather than edge weights);
a tropical-semiring QTT instance. Watch the terminology collision with
"graded monads" (Dorsch–Milius–Schröder ✔, Ford–Milius–Schröder ✔), where
grade means observation depth.

Search coverage: web search with graded/QTT/tropical/Petri/token queries
(three phrasings) plus title searches for each strand; alphaXiv and
Semantic Scholar were not queried directly. Absence of a hit is weak evidence;
the strongest nearby text is linear-logic semantics of nets, so frame the
contribution as "semiring-graded refinement of Engberg–Winskel with an
equality that respects the grade", not as a new type theory from scratch.

### (b) The tense reading: one equality per tense, marking a primitive type, one type theory: POSSIBLY NOVEL (as stated)

Known and citable: the three equalities (layer 2); equalities that look at the
past (back-and-forth bisimulation, De Nicola–Montanari–Vaandrager, *Back and
forth bisimulations*, CONCUR 1990 ◦; history-preserving and hereditary
history-preserving bisimilarity for nets, via Gorrieri & Lanese arXiv
[2506.11517](https://arxiv.org/abs/2506.11517) ✔ and Bruni–Montanari–Sammartino
arXiv [1507.06462](https://arxiv.org/abs/1507.06462) ✔); a uniform bisimulation
across models by open maps (Joyal, Nielsen, Winskel, *Bisimulation from open
maps*, Information and Computation 127(2):164–185, 1996 ✔, [BRICS RS-94-7](https://www.brics.dk/RS/94/7/));
zippers (layer 4); temporal type theory (Schultz–Spivak ✔). Prior's tense
logic ◦ is the name's source but I found no tense-logic account of nets as a
type theory. Not found: a single type theory whose judgement splits a state
into an inductive past, a primitive present, and a coinductive future, each
with its own equality. Read this claim carefully before using it: for nets,
"past-sensitive equalities exist" is known. What would be new is the
*assignment* of equalities to the zipper components inside one type theory.

### (c) Nested bisimulation as a congruence at bounded nesting depth: POSSIBLY NOVEL for object nets

See Layer 6b. Congruence by relative pushouts exists for bigraphs (nesting is
native there) and bisimilarity is a congruence for open-net composition ✔. For
object nets, decidability papers exist ✔, a hierarchical-net semantics exists
✔ without bisimulation, and resource bisimilarity ✔ is a congruence for a
different operation. Not found: congruence of a recursive nested bisimulation
under token-net replacement at bounded depth `d`. Likely proof route to try
first: reduce to the 6a congruence at depth 0, then induct on `d`; the
BCEHK/Leifer–Milner RPO route is the fallback. Warning for the worker: unlike
6a, bounding depth does not bound state, so do not claim decidability without
the instance bound.

Scope as proved (after review run 41cee4cc): the congruence (`NBisim.congr`) is
for the object-net variant in `Nesting.lean`, which deviates from
Valk/Lomazova (no horizontal synchronisation, observable autonomous token
steps, value semantics; see Layer 6b). `NBisim` is flattened bisimilarity, so
the claim is "flattened bisimilarity is preserved by replacing token nets with
bisimilar ones", not a token-wise recursive equality.

---

## For workers: cite-this, don't-rederive list

- Layers 1, 2: cite Karp–Miller, Milner/Park, van Glabbeek; do not call
  `iso ⇒ bisim ⇒ trace` or the `a.(b+c)` counterexample a result.
- Layer 3: cite Aczel–Mendler, Rutten, Hasuo–Jacobs–Sokolova, Worrell,
  Hennessy–Milner; mention CSLib's mathlib-based HML theorem so a reader does
  not think the proof of `hbisimilar_iff_forall_approx` (the ω-approximation
  lemma) is the first in Lean.
  Cite Dorsch–Milius–Schröder as the graded-semantics unification.
- Layer 6a: cite BCEHK LMCS 2008 (Thm 4.9, and §7's remark) as the source
  theorem, plus Bruni–Melgratti–Montanari–Sobociński 2013 and Baez–Master 2020.
  Say it is the special case (strong, bidirectional open places, place-only
  interfaces) and state the difference (boundary-marking quantification,
  mechanization) plainly. Cite the LMCS 2008 paper, not the MSCS 2005
  deterministic-processes paper.
- Layer 6b: read Valk 1998, Lomazova 2001 and the Köhler-Bußmeier survey for
  definitions before fixing the Lean encoding; bigraph/RPO papers for the
  congruence method.
- Layer 7: the exact-on-bounded-nets claim is partition refinement (Paige–Tarjan);
  cite it. Jančar 1995 is why the unbounded case cannot be exact.
- Layer 8: cite nauty/Traces and RDFC-1.0 for the canonical-form technique.

## Method and limits

Web searches (standard and extended) for each layer's starting points and the
three candidate points; abstracts of the arXiv entries were opened to confirm
authors, titles and claims; the Baldan et al. text was read to compare its
bisimulation definition with `IsOpenBisim`. Not done: no paper PDFs read beyond
Baldan et al. (other claims rest on abstracts and search snippets), no
Semantic Scholar/alphaXiv citation-graph sweeps, no check of items marked ◦.
Verdicts of POSSIBLY NOVEL should be re-checked by a citation search from the
nearest hits before any public claim of novelty.
