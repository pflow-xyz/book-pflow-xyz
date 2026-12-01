# Appendix E: Categorical Foundations

This appendix is the canonical statement of the structure the book stands on: what a net generates, what gluing keeps and loses, and where it stops. It is also the one place that says which of that is checked by machine and which is only argued, and the chapters cite it for both. No chapter of the main text needs the category theory, because each states and uses its own results directly; the appendix answers why the compositions behave as they do. It is also the book's reference list. The Preface sends readers here for the sources of the free-category theorem, of open nets as cospans and of the decidability results, and the References at the end gather them. Baez and Stay's *Rosetta Stone* (2011) is the expository route into the vocabulary for a reader who wants one.

Most of what follows is a reading, not a construction. The free-category theorem is published mathematics; the functors and sub-categories built on it below are asserted, not formally defined and checked. What is checked by machine — one Lean theorem about invariants under gluing, the generated per-model Lean proofs, and tests of the go-pflow and pflow-jl composition code — is named where it is used, and its status is tracked in the book's [`PROOF-ROADMAP.md`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/PROOF-ROADMAP.md). The last two sections before the references are records and not readings: [one lists the evidence behind the Preface's composition claim](#the-composition-views-evidence), the other [what BeatScript's reference says of the same shapes in its own language](#the-same-shapes-in-beatscript).

## Symmetric Monoidal Categories

A **symmetric monoidal category** (SMC) is a category $\mathcal{C}$ equipped with:

- A bifunctor $\otimes : \mathcal{C} \times \mathcal{C} \to \mathcal{C}$ (the monoidal product)
- A unit object $I$ such that $A \otimes I \cong A \cong I \otimes A$
- Natural isomorphisms for associativity: $(A \otimes B) \otimes C \cong A \otimes (B \otimes C)$
- A symmetry: $\sigma_{A,B} : A \otimes B \cong B \otimes A$

satisfying coherence conditions (the pentagon and hexagon diagrams).

In plain terms: objects can be placed side by side ($\otimes$), the grouping doesn't matter (associativity), doing nothing is an option ($I$), and the order doesn't matter (symmetry).

## Petri Nets as Free SMCs

The central theorem, due to Meseguer-Montanari (1990) and refined by Sassone (1995):

> **Theorem.** A Petri net $N = (P, T, \text{pre}, \text{post})$ generates a free symmetric monoidal category $\mathcal{F}(N)$ whose:
>
> - **Objects** are elements of $\mathbb{N}^P$ — multisets of places (i.e., markings)
> - **Morphisms** are equivalence classes of firing sequences
> - **Monoidal product** is multiset addition: $(m_1 \otimes m_2)(p) = m_1(p) + m_2(p)$
> - **Unit** is the empty marking: $I(p) = 0$ for all $p$
> - **Symmetry** permutes components of the multiset

"Free" means the only equalities between morphisms are those forced by the SMC axioms. The category captures exactly the net's concurrent behavior.

We state the theorem at the level of markings, which is how the chapters use it, and we have not re-derived the papers' exact constructions. One point to read with care: when objects are multisets, so that $A \otimes B = B \otimes A$ outright, the symmetry is the identity and "permutes components" has nothing to permute. The symmetry line has content only in a construction whose objects keep an order, and which of the two papers states which construction is a question for their text, not for this box.

### Generators

Each transition $t \in T$ is a generating morphism:

$$t : \text{pre}(t) \to \text{post}(t)$$

where $\text{pre}(t)$ and $\text{post}(t)$ are the multisets of input and output places. Every morphism in $\mathcal{F}(N)$ is built from these generators by sequential composition ($;$) and parallel composition ($\otimes$).

### What "Free" Buys You

The free construction means:

1. **No hidden identifications.** Two firing sequences are equal in $\mathcal{F}(N)$ only if the SMC axioms force them to be. If two sequences differ in their causal structure, they're different morphisms.

2. **Universal property.** Any assignment of the net's places and transitions into another symmetric monoidal category extends uniquely to a monoidal functor out of $\mathcal{F}(N)$; the precise statement, with its strictness conditions, is Sassone's. The functors of the next section are offered as interpretations of this kind.

3. **Concurrency is structural.** Two transitions that share no places compose via $\otimes$, not $;$, so concurrency is expressed directly by the monoidal product rather than simulated by interleaving.

## Functors: Structure-Preserving Maps

A **monoidal functor** $F : \mathcal{C} \to \mathcal{D}$ maps objects to objects and morphisms to morphisms while preserving the monoidal structure: $F(A \otimes B) \cong F(A) \otimes F(B)$.

Two kinds of derived artifact in this book can be read as functors out of $\mathcal{F}(N)$. Neither has been constructed as one; each subsection says what the reading maps where, and what in the code backs it.

### The ODE Functor

Mass-action kinetics can be read as a monoidal functor from the discrete net category to a category of dynamical systems:

$$\text{ODE} : \mathcal{F}(N) \to \textbf{Dyn}$$

- Objects (markings) map to concentration vectors; places, the generators, to their coordinates
- Transitions (morphisms) map to rate equations: $v_t = k_t \prod_{p \in \text{pre}(t)} M(p)$, the product taken over the distinct input places of $t$, each to the first power whatever its arc weight; the weight scales only how much is consumed ([go-pflow `solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go))
- The monoidal product maps to independence: $\text{ODE}(A \otimes B) = \text{ODE}(A) \times \text{ODE}(B)$

The last property is the shape of the decoupling lemma behind the integer reduction of Chapters 6 and 13 (the author's paper calls it incidence reduction). In the analysis net, each accumulator place has its own catalytic source and its own drain transitions and shares no place with any other accumulator, so the net is a $\otimes$ of components. With unit rates each accumulator obeys $\dot{x}_i = 1 - n_i x_i$, where $n_i$ is its drain count, and setting $\dot{x}_i = 0$ gives the equilibrium $x_i^* = 1/n_i$. The lemma is proved directly, without category theory, in the incidence-reduction paper ([pflow-rs `papers/integer-reduction/main.tex`](https://github.com/pflow-xyz/pflow-rs/blob/main/papers/integer-reduction/main.tex)), and the equilibria are asserted by the `test_integer_reduction_*` tests in [pflow-rs `crates/pflow/src/lib.rs`](https://github.com/pflow-xyz/pflow-rs/blob/main/crates/pflow/src/lib.rs) for tic-tac-toe, poker, Connect Four and Hex. The functor reading describes why the equations separate; it does not prove that they do.

### The Proof Forms

The two proof forms are the weakest fit for the functor reading. The Groth16 compilation maps markings to witness vectors and transitions to R1CS constraint blocks, one block per transition, with the fired transition selected by its public index ([Chapter 12](ch12-zero-knowledge-proofs.md)); the circuit construction is fixed, and only the topology arrays generated from the incidence matrix change from net to net. The Lean form is generated per model: pflow-polyglot's `tools/codegen -lang lean` emits theorems about the net's step function — the reachable set is closed under firing, every reachable marking is 1-safe, each vector of a basis of the P-invariants (the left nullspace of the incidence matrix $C$, places by transitions, [Chapter 2](ch02-mathematics-of-flow.md)) is conserved, and, when the net is conflict-free and has a single terminal marking, that marking is its only deadlock — which the Lean kernel checks by `decide` over the reachable set ([`lean/proof.lean`](https://github.com/stackdump/pflow-polyglot/blob/main/lean/proof.lean)). What the two share is the property the Metamodel needs: neither proof is written by hand for a particular net. Change the document and the proof is regenerated from it.

## Tropical Past, Predicate Future

The free SMC $\mathcal{F}(N)$ says which compositions are valid. It has no privileged present: every marking is just another object. Execution needs one — the marking a simulation reads on every step — and it can be added as a reading of what the net's own document already contains, rather than as a second structure beside the net.

Every executing model in this book carries three kinds of data, and each has a tense:

| Data | Tense | Algebra | Property |
|------|-------|---------|----------|
| Write-once places and the event log | Past | Boolean semiring; in timed nets, $(\max, +)$ | Monotone: no move takes a token back |
| The marking $M \in \mathbb{N}^P$ | Present | Free commutative monoid | The state the step is *about* |
| Guards and enabledness | Future | Predicates on $M$ | Recomputed on every step, never stored |

**The past is tropical.** History places (Chapter 6) are write-once: no move transition takes a token back, and the only transitions that consume one are the pattern collectors that turn a completed line into a verdict. Under the moves, a set of write-once places behaves as the boolean semiring — OR to accumulate, AND to detect a pattern — which is the degenerate case of the tropical semiring $(\max,+)$ that timed nets use to accumulate longest paths (the blog post [*Tropical Petri Nets*](https://blog.stackdump.com/posts/tropical-petri-nets)). The same monotonicity is what makes the event log replayable (Chapter 20) and the schema safe to grow (Chapter 16): a fact, once absorbed, never changes.

**The future is predicate.** A guard is a question — *am I enabled?* — answered from the current marking and discarded, never a value held in the model. Nothing about the future is stored, which is why nothing about it can drift: the only way two implementations disagree about what fires next is to disagree about $M$.

**The present is the boundary.** The marking is simultaneously the output of accumulation and the argument to every guard. Change it and a different past is relevant and a different future is enabled. Chapter 6 shows the split on a net small enough to see whole: history places past, board and turn places present, the eighteen move transitions and their enabling conditions future. (Tic-tac-toe has no guards in the contextual sense; its future is plain enabledness.)

This is where the categorical reading stops and the Metamodel reading (Chapter 24) begins. The SMC is structure without execution. Execution is the same document read with tenses — and because all three tenses are data in that one document, two implementations that disagree about any of them can be caught by a byte-for-byte trace comparison (the golden trace of Chapter 20) wherever the trace exercises the disagreement, rather than by argument.

## Net Types as Sub-SMCs

A net type classifies whole nets, so the level to read it at is one up from $\mathcal{F}(N)$: the category of open nets, whose morphisms are whole nets between boundary multisets of places. There, each of the five net types from Chapter 4 is a candidate sub-SMC — a class of nets with extra structure that should be closed under composition:

| Net Type | Additional Structure |
|----------|---------------------|
| WorkflowNet | Single-token restriction: morphisms are paths in a free category |
| ResourceNet | Conservation: a P-invariant, a vector $y$ in the left kernel of the incidence matrix ($y^T C = 0$) |
| GameNet | Both: sequential paths with conserved resources |
| ComputationNet | Rate structure: a monoidal functor to $\textbf{Dyn}$ |
| ClassificationNet | Threshold structure: a transition needs $k$ tokens of evidence — an input arc of weight $k$ (a threshold written as a guard is contextual, and falls outside $\mathcal{F}(N)$; see below) |

Two rows (WorkflowNet and ComputationNet) state structure on a single net, and the other three state classes of nets; closure under composition is the question for the classes. It is asserted, not proved, for all five. The nearest thing to a check is for a different class, the settlement nets of the blog post *The Category Settle*: pflow-jl gives a membership predicate and tests closure under random wirings ([`src/settle.jl`](https://github.com/pflow-xyz/pflow-jl/blob/main/src/settle.jl)), and says itself that this is a test, not a proof.

The typed links (EventLink, DataLink, TokenLink, GuardLink) are the gluing data for composition. The CompositeNet is a **pushout**, not a coproduct. The coproduct is the disjoint sum of the components — every net side by side, nothing shared, which is what you get from a bundle with no links. Each link then glues along a boundary: a TokenLink or DataLink identifies two places, an EventLink identifies two transitions. Gluing a coproduct along a shared boundary is a pushout, and go-pflow computes it the way the universal property suggests — as a quotient by the equivalence relation the links generate, rather than pairwise; the claim is about that quotient and not about a proof of the universal property ([`metamodel/compose_flatten.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_flatten.go), with a union-find over places and another over transitions). Taking the equivalence closure is what makes the construction associative: linking $A \to B$ and $B \to C$ yields one three-element class regardless of the order the links are given. A GuardLink identifies nothing. go-pflow lowers it to a read or inhibitor arc across the boundary, or to a conjunct of the target transition's guard, so a GuardLink makes the composite contextual and takes it outside $\mathcal{F}(N)$ in the sense of the next section.

The distinction matters for behavior, not just bookkeeping. The coproduct preserves each component's behavior; a quotient identifies, and can therefore *remove* behavior. That is the formal reason composition refines rather than extends (Chapter 4): a rendezvous is a coequalizer, and a coequalizer can take behavior away.

## Where the Free Structure Stops: Two Boundaries

Every chapter that splits a net into a *core* and an *observer* (Chapters 6 and 12) is using one of two different boundaries, and they do not coincide. This section is the canonical statement; the chapters cite it rather than restate it.

**The $\rho$ boundary is algebraic and lives inside $C$.** For a transition $t$ write $\rho(t) = |\text{pre}(t)| \,/\, |\text{post}(t)|$, the ratio of tokens consumed to tokens produced. A core transition has $\rho = 1$ and, in the nets of this book, one producer and one consumer per place — the *timed event graph* property. A transition with $\rho > 1$ (a win detector consuming three history tokens and a turn token to produce one verdict) breaks that property. Three consequences follow, all of them facts about $C$: the tropical eigenvalue $\lambda$ is undefined across it (*Tropical Petri Nets*; the pflow-jl netting experiment below shows the one-producer-one-consumer property failing at exactly the fan-in places), a hand-written circuit with a block for each shape of transition would stop being uniform (Chapter 12 reads the generated circuit as built from one table of arcs and has no measured comparison of a $\rho > 1$ transition with a $\rho = 1$ one), and the ODE treats it as a sink. What does *not* follow is any failure of composition. The Meseguer–Montanari theorem above has no hypothesis about fan-in; a $\rho > 1$ transition is an ordinary generating morphism of $\mathcal{F}(N)$.

**The contextual boundary is categorical and lives outside $C$.** A *read arc* tests that a place holds a token without consuming it; an *inhibitor arc* tests that it holds none. Neither has an entry in the incidence matrix — $C$ records net change, and these arcs change nothing. Contextual nets were introduced by Montanari and Rossi (1995). That nets with such arcs do not generate the free SMC is the reading this appendix takes, and the algebraic treatment of them is Bruni, Meseguer, Montanari and Sassone (2003); we have not checked either text for that statement. The reason, as we read it, is that a transition's enablement depends on marking that its pre/post boundary does not express, so the morphism is no longer determined by its source and target. This breaks composition. It does not touch $\rho$: a contextual arc adds nothing to either count, so the guarded transition keeps whatever $\rho$ it had — $\rho = 1$ for the ERC-20 transfer of Chapter 12, which moves `amount` tokens from one balance to another.

| | ordinary arcs only | has contextual arcs |
|---|---|---|
| $\rho = 1$ | core | guard — outside $\mathcal{F}(N)$, algebraically invisible |
| $\rho > 1$ | verdict transitions — composes freely, breaks $\lambda$; a hand-written uniform circuit would pay, and Chapter 12 has no measured comparison for the generated one | crosses both |

The two worked examples in this book sit in the two off-diagonal cells, which is what makes the boundaries easy to conflate: each example breaks exactly one thing. The ERC-20 balance guard of Chapter 12 (the overdraft guard of Chapter 4) is categorically an observer and algebraically core; the tic-tac-toe pattern collectors of Chapter 6 are algebraically observers and categorically core.

In tense terms, the contextual boundary is where the predicate future lives. A read arc *is* a predicate on the marking that $C$ cannot express, recomputed every step — which is why guards sit outside $\mathcal{F}(N)$ rather than inside it.

**The circuit dissolves one boundary and not the other.** The standard encoding of a read arc as a self-loop (consume, then produce back) is inequivalent under partial-order semantics: it serializes firings the read arc allowed to be concurrent, so the unfolding changes (Vogler, Semenov & Yakovlev, 1998). Under interleaving semantics the reachability set is identical. A Groth16 proof certifies one firing, and one firing has only interleaving semantics; so inside the circuit the self-loop is exact, and a guard pulled into the proof as a range check on an auxiliary witness is a faithful encoding. The $\rho$ boundary survives compilation unchanged, because the circuit is a compilation of $C$.

**Throughput composes as a bound, not a value.** For open timed event graphs glued along a boundary place, $\lambda(A ;_p B) \geq \max(\lambda(A), \lambda(B))$, with equality only when no cycle through the glue has a larger mean weight than the best local cycle. Gluing creates cycles that belong to neither component, so throughput cannot be read off the parts. What can be: the lower bound for free, and Karp's algorithm (1978) run over the glue cycles only. The circuit composes outright, and conservation composes under the compatibility condition of the next section; $\lambda$ does not.

## Composition Preserves Safety, Not Liveness

Composing two typed nets along links is a pushout: it identifies places or transitions, and identifies nothing else. What a component keeps depends on which it identifies.

When only transitions are identified (EventLinks), the fused transition fires only when every participant can, so every firing sequence of the composite, projected onto one component's transitions, is a firing sequence of that component alone. A *safety* property of the component — "no reachable marking looks like this" — then survives composition. go-pflow checks this on the Orders + Inventory bundle of Chapter 4, which is linked by two EventLinks: every reachable composite marking, projected onto Orders, is reachable in Orders alone (`TestProjectionRefinement`), and composition shrinks Inventory's reachable state space (`TestEventLinkRestrictsBehavior`), both in [`metamodel/compose_verify_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_verify_test.go). That is a check on one bundle, not a proof for every one.

When places are identified (TokenLinks, DataLinks), the other component can put tokens into the shared place or take them out, and the guarantee weakens. The two kinds differ in direction. A DataLink is read-only for the observer: go-pflow's bundle validation refuses it, with the code `E_DATALINK_CONSUMES`, when the observer has an arc into or out of the fused place that is not a read or inhibitor arc ([`metamodel/compose.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose.go), `validateDataLinkObserver`; we read the validator on `main` on 30 November 2026 and did not run it). Only the observed side can then change the shared place, so the observer's conservation laws are the ones at risk, while a TokenLink can move tokens both ways. The netting experiment in pflow-jl ([`docs/netting-experiment.md`](https://github.com/pflow-xyz/pflow-jl/blob/main/docs/netting-experiment.md), tests in `test/test_netting.jl`) glues a $\rho = 3$ netting transition onto a three-party settlement cycle along the cycle's three pending places. The composite reaches a marking whose restriction to the cycle is all zeros, which the cycle alone can never reach; the cycle's bound of three tokens in flight survives only as an inequality, because the glued transition only removes tokens. P-invariants go the same way:

- *Restriction holds.* Every P-invariant of the composite, restricted to a component's places, is a P-invariant of that component — a component's transitions touch only its own places.
- *Extension by zero fails.* The cycle's invariant, all six places weighted 1, is not an invariant of the composite; the composite's only invariant weights the new `cleared` place 3, i.e. $(1,1,1,1,1,1,3)$.
- *Gluing compatible invariants holds, and is proved.* If $y_1$ and $y_2$ are P-invariants of the two parts and agree on the identified places, the $y$ they induce is a P-invariant of the glued net. This is the theorem `invariant_lift`, checked by the Lean kernel in core Lean 4 ([`proofs/PflowProofs/InvariantLift.lean`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/proofs/PflowProofs/InvariantLift.lean)). It covers gluing along places only, not transition fusion.

So the assume-guarantee reasoning of Chapter 4 — each component is verified in isolation, and composition only needs to check the boundaries — holds as stated for rendezvous along transitions. For shared places the boundary check has real work to do: a component's conservation law is guaranteed to carry over when the other side has an invariant that agrees with it on the shared places, and not otherwise.

*Liveness* — "this transition can always eventually fire" — is a statement about what the component *can* do, and a quotient can take that away under either kind of link. In the netting experiment every transition of the cycle is live; in the composite, the four firings `send_ab`, `send_bc`, `send_ca`, `net_abc` reach a dead marking, and none of the seven transitions is live. Composition refines; it does not extend.

## The Composition-Views Evidence

The Preface's claim is that the open net is a canonical carrier for composition. Several notations for systems built from parts exist (cospans of sets, string diagrams, ZX-style spiders, operad wiring diagrams, incidence matrices); the claim is that the open net has a presentation in each, that each presentation is faithful, and that gluing two open nets along a shared place gives the same net in all of them. This section records the public evidence for it, which is narrower than the claim, and says what each check reaches. We re-counted the figures below from the fixture files on 30 November 2026 and did not run the tests that hold them.

The evidence is pflow-native's [composition views](https://github.com/pflow-xyz/pflow-native/tree/main/crates/app/src/compviews). They draw two compositions ten ways: as a cospan, as spiders, as an operad wiring diagram, as a string diagram, as the flat net, as a net with boundaries, as lenses, as incidence matrices, as runs (processes) and as composition laws. One composition is a model bundle, `orders`, which links a queue, a resource pool and a payment saga. The other is a search plan, `connect4`, which assembles a Connect-4 solver from pieces. Four records stand behind the drawings.

| Checked | What is recorded | How far it reaches |
|---|---|---|
| The bundle, by go-pflow | go-pflow's verdicts on all 5,576 possible links between the ports of six subnets, on eleven flatten cases (one refused, four glued along shared places) and on four scenario runs, in a [receipt](https://github.com/pflow-xyz/pflow-native/blob/main/crates/core/tests/fixtures/views/gopflow.json). pflow-native, which composes with pflow-rs, [matches every one](https://github.com/pflow-xyz/pflow-native/blob/main/crates/core/tests/views_compose.rs) | Two implementations of the gluing, go-pflow's and pflow-rs's, agree on this bundle |
| The plans, by pflow-rs | pflow-rs's verdicts on 289 plans, a [second receipt](https://github.com/pflow-xyz/pflow-native/blob/main/crates/core/tests/fixtures/views/plancheck.json), made before pflow-rs changed some of them on purpose. [The test](https://github.com/pflow-xyz/pflow-native/blob/main/crates/core/tests/views_plan.rs) names each difference and asserts its count: 197 plans get the same verdict and 92 differ, 89 because pflow-rs changed on purpose (seven kinds of change, each counted) and 3 only in the wording of a refusal of a malformed plan, which comes from how pflow-native builds pflow-rs | The receipt holds parse, check and solver-construction verdicts. The solver's printed values and node counts are not compared, and this is pflow-rs against its own earlier verdicts, not a second implementation |
| The laws, by Chyp | What follows from the composition laws: event links as synchronising spiders, and how plan pieces chain, meet and wrap. Upstream Chyp [computed its verdicts](https://github.com/pflow-xyz/pflow-native/blob/main/crates/app/assets/chyp/README.md) on four theories, [33 rewrites](https://github.com/pflow-xyz/pflow-native/blob/main/crates/app/assets/chyp/index.json), of which the 30 meant to hold are valid and the three negative controls are rejected | Given the laws as rules, it checks each rewrite. The laws themselves are stated, not checked against go-pflow or pflow-rs, and pflow-native draws these verdicts without re-checking them |
| The drawings, by goldens | Each view records what it draws as a scene manifest, and the [goldens](https://github.com/pflow-xyz/pflow-native/blob/main/parity/composition-views/goldens.json) hold 100 of them (ten views of two compositions in five states) and ten more for the string view's transition level. [pflow-native's test](https://github.com/pflow-xyz/pflow-native/blob/main/crates/app/tests/composition_views.rs) redraws each one headless and requires it to equal its golden, and pflow.xyz's browser views are [held to a vendored copy of the same file](https://github.com/pflow-xyz/pflow-xyz/blob/main/parity/composition-views/parity_test.ts), pinned by a lock file. [Screenshots](https://github.com/pflow-xyz/pflow-native/tree/main/docs/composition-views) show all ten views of both compositions (the Boundaries view has nothing to draw for the search plan) | Each drawing is held to its own record, which shows that a view still draws what it recorded |

What none of this checks is that each notation, composing by its own rules, reaches the same net. Every view but Laws, which draws Chyp's precomputed exports, draws the one composite pflow-native computes (the flat net, or the plan's net), so the views agree by construction, and the cross-check is between two implementations of the gluing, go-pflow's and pflow-rs's. Faithfulness, that a presentation loses nothing, is not tested here either.

[chyp-rs](https://github.com/stackdump/chyp-rs), an unofficial Rust port of part of Chyp, holds two sets of theories, and they are not the same files. Its `laws/` take the Frobenius, commutativity and speciality rules of a synchronising spider as given and check that the laws which make that presentation well behaved follow from them: two connected sync points fuse into one, their legs are unordered, and fusing three transitions gives the same sync point whichever pair is fused first ([`laws/sync_spiders.chyp`](https://github.com/stackdump/chyp-rs/blob/main/laws/sync_spiders.chyp)). chyp-rs states those laws itself, on the same four subjects as the views, and upstream Chyp agrees with it on every step of them. Its `tests/fixtures/pflow/` holds the views' own four theories, copied from pflow.xyz's public repository and using typed wires (chyp-rs has parsed typed wires since a commit of 1 November 2026), and `tests/faithfulness.rs` holds chyp-rs to what upstream Chyp decides on them. The four fixture files have the same SHA-256 as the sources recorded beside the 33 rewrites above, which we compared, so they are the same theories. We did not run chyp-rs on them. Its test compares chyp-rs with Chyp's verdicts on those files; it is not a second check of the 33 recorded rewrites. [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md) applies the same discipline to runtimes.

## The Same Shapes in BeatScript

BeatScript's language reference has a section of "Categorical notes", which say what the algebra of three pieces of the language promises and what it does not. We report the notes on sections and ports from the [reference](https://beatscript.app/docs/BEATSCRIPT.md) on public `main`, read on 30 November 2026. They are BeatScript's own statements. Nothing here is machine-checked across the two projects, the tests the reference names (`ext_algebra.rs`, `ext_ports.rs`) were read and not run, and the rhyme with this appendix is ours. The vocabulary is that of the sections above. [Chapter 21](ch21-beatscript-language-on-nets.md#the-laws-the-canonical-form-keeps) says the same laws in a player's terms, and the program below is the quickest way in.

Sections compose by `then` (one after another) and `stack` (together), with `silence` as the empty section. The reference reads them as a symmetric monoidal structure in the sense of Hudak's music algebra, the `:+:` and `:=:` of Haskore (Hudak et al. 1996, below; the reference cites no paper, so the pointer is ours). Objects are bar lines, a section of n bars is an arrow from line k to line k + n, `then` is composition, `stack` is the tensor, `silence` is the unit, and swapping the operands of a `stack` is the braiding. Length is a homomorphism, to addition for `then` and to maximum for `stack`. We take this as the reference's reading of Hudak's two composition laws. The tensor is given only on arrows that start at the same bar line, so we have not checked that it is a monoidal product on objects, and the only equations we rely on are the ones the formatter normalises.

The canonical form normalises exactly the axioms of that structure. Nested `then`s and `stack`s flatten (associativity), `silence` is dropped (the unit), and the operands of a `stack` are sorted by canonical text, which the reference calls the braiding made canonical. Programs equal by those laws share one canonical text and so one CID. That is the engineering mirror of this appendix: a law of the structure became a rule of the formatter. The interchange law holds for what is played and is not normalised, so equal music is not always equal text, and a `let` name is opaque to the laws. We ran the comparisons below through the public `check` tool on 30 November 2026, on this program, which has a kick pattern on deck A and a pad chord on deck B. The variants differ only in the last line, the `arrange` line:

```text
#! beatscript 2
tempo 124
section intro 4 bars {
  deck A: kick x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~
}
section verse 4 bars {
  deck A: kick x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ x ~
}
section wash 4 bars {
  deck B: harmony chord(am) inst=warm-pad
}
section haze 4 bars {
  deck B: harmony chord(f) inst=warm-pad
}
arrange stack(intro, wash) verse haze
```

| `arrange` lines compared | Answer | Program CID |
|---|---|---|
| `stack(intro, wash) verse haze` and `stack(wash, intro) verse haze` | one CID, the operands written in one order | `z4EBG9jG2U7kSRdEo6tafRQpMmB7BNJjjdmKmUzXdfMXYhpzf79` |
| `then(then(intro, verse), then(wash, haze))` and `then(intro, verse, wash, haze)` | one CID, written `arrange intro verse wash haze` | `z4EBG9jFfkJGmN368y6nNKZDb97cZF1mCBNJGa23V8zXs8RSsj7` |
| `then(verse, intro, wash, haze)` against the second | a different CID | `z4EBG9j17QBTE5ZjntsjrA1cBQKMEVdM7gqRTU5b4Jr5MFYprRU` |
| `stack(then(intro, verse), then(wash, haze))` and `then(stack(intro, wash), stack(verse, haze))` | two CIDs, the same two song nets (`same_as` answered `same: true`, `text_same: false`) | `z4EBG9jH2PzHsJm1hiDFuAqcU2nHQ1bgkpjrK7hStaVePxbJkkP` and `z4EBG9j9G8dX4vFeZcbaFgLvue14HS49XfZdAAPYVsHmYu5i5HK` |

The last row is the interchange law: the same notes, not the same text. These are programs of ours, not a proof.

Typed ports are the second structure. A `def` with `in:` and `out:` ports is an open system with an interface, and its nine port types form a preorder. The reference reads a def as a cospan with one apex cell for each port, which we take to be a decorated cospan in Fong's sense, and `wire` composes two along a shared interface into the cospan whose apex is the pushout of the two apexes. That is the move this appendix makes for open nets, which glue along shared places. Two differences matter. A wiring may copy an output but never merges two, and a cell holds a value set by an emit function where a shared place holds tokens either side may add to. And a wire from a def's output back to its own input is an error, because a def that fed itself would not expand in finitely many steps, so only acyclic wirings compose. Open nets have no such rule, and the cycles gluing creates through the glue are why throughput composes only as a bound.

Three places in the book consult a relation on types before joining two things: go-pflow's link-legality function, BeatScript's port types, and, in the block editor, whose crate has been in the public main branch since 30 November 2026, a slot that accepts a piece when its nonterminal derives the piece's. [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md#three-typed-gluings) sets them side by side. It is a rhyme and not a theorem: the first two relations are authored, the third is computed from the grammar, and none is shown to be a gluing in the sense of the pushout.

## References

The first group is the mathematics this appendix draws on, and the Preface cites part of it. The second is cited by the Preface and Chapter 1 for what nets cannot decide cheaply.

### Categories, composition and contextual nets

- **Meseguer, J. & Montanari, U.** (1990). *Petri Nets are Monoids.* Information and Computation, 88(2). The original proof that firing sequences form a free commutative monoidal category.
- **Sassone, V.** (1995). *On the Category of Petri Net Computations.* TAPSOFT. Refines the construction to symmetric monoidal categories with the correct equivalence on morphisms.
- **Baez, J.C. & Stay, M.** (2011). *Physics, Topology, Logic and Computation: A Rosetta Stone.* New Structures for Physics, Springer. An expository introduction to closed symmetric monoidal categories through physics, topology, logic and computation (diagrams, cobordisms, proofs, programs); background for the vocabulary of this appendix. It does not discuss Petri nets (we searched its text for the word and found none).
- **Baez, J.C. & Master, J.** (2020). *Open Petri Nets.* Mathematical Structures in Computer Science, 30(3). Open nets as morphisms between boundaries of places, composed by gluing (cospans); the structure the Preface's canonical-carrier claim is about.
- **Fong, B.** (2016). *The Algebra of Open and Interconnected Systems.* DPhil thesis, University of Oxford (arXiv:1609.05382). Formalizes composition of open systems (including Petri nets) via decorated cospans in a symmetric monoidal category.
- **Master, J.** (2020). *Petri Nets Based on Lawvere Theories.* Mathematical Structures in Computer Science, 30, 833–864. Nets presented over a Lawvere theory; further reading, not used above.
- **Hudak, P., Makucevich, T., Gadde, S. & Whong, B.** (1996). *Haskore Music Notation — An Algebra of Music.* Journal of Functional Programming, 6(3). The algebra of sequential and parallel composition of music (`:+:` and `:=:`) that BeatScript's reference names for `then` and `stack`; the reference gives no citation.
- **Montanari, U. & Rossi, F.** (1995). *Contextual Nets.* Acta Informatica, 32(6). Introduces nets with read arcs as contextual dependencies. That nets with them do not generate the free SMC is the reading this appendix takes; we have not checked this paper for that statement.
- **Bruni, R., Meseguer, J., Montanari, U. & Sassone, V.** (2003). *Algebraic Theories for Contextual Pre-nets.* Springer Lecture Notes in Computer Science, 256–270. The algebraic treatment of contextual nets, cited for its subject as its title gives it; we did not read it.
- **Vogler, W., Semenov, A. & Yakovlev, A.** (1998). *Unfolding and Finite Prefix for Nets with Read Arcs.* CONCUR 1998. The self-loop encoding of a read arc is inequivalent under unfolding semantics — and only there.
- **Karp, R.M.** (1978). *A characterization of the minimum cycle mean in a digraph.* Discrete Mathematics, 23(3). Computes the tropical eigenvalue; restricted to glue cycles, it is the compositional throughput step.

### Decidability and complexity

- **Mayr, E.W.** (1981). *An Algorithm for the General Petri Net Reachability Problem.* STOC 1981. With Kosaraju (1982), reachability for ordinary nets is decidable.
- **Kosaraju, S.R.** (1982). *Decidability of Reachability in Vector Addition Systems.* STOC 1982.
- **Leroux, J. & Schmitz, S.** (2019). *Reachability in Vector Addition Systems is Primitive-Recursive in Fixed Dimension.* LICS 2019. The Ackermann upper bound.
- **Czerwiński, W. & Orlikowski, Ł.** (2021). *Reachability in Vector Addition Systems is Ackermann-complete.* FOCS 2021. The matching lower bound, shown independently by Leroux (2021), *The Reachability Problem for Petri Nets is Not Primitive Recursive*, FOCS 2021.
- **Lipton, R.J.** (1976). *The Reachability Problem Requires Exponential Space.* Yale technical report 62. With Rackoff (1978), coverability is EXPSPACE-complete.
- **Rackoff, C.** (1978). *The Covering and Boundedness Problems for Vector Addition Systems.* Theoretical Computer Science, 6(2).
- **Minsky, M.L.** (1967). *Computation: Finite and Infinite Machines.* Prentice-Hall. Two-counter machines are Turing-complete; zero tests on two places are all an inhibitor net needs to simulate one.
