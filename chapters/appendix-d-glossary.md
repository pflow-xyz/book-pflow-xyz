# Appendix D: Glossary

**Arc**
: A directed connection between a place and a transition (input arc) or a transition and a place (output arc). Arcs define the flow relation of the net. Each arc has a weight (default 1) specifying how many tokens are consumed or produced.

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**BeatScript**
: The repository describes it as "a small, total, deterministic language for writing whole music tracks as text: one line per deck, 16 steps a bar, sections and an arrange". Total means no recursion and every count written out; deterministic means that chance is a hash of the text and the bar. A program is canonical text with a content ID; its pattern lines compile to nets, and the program as a whole is not a net. Code is MIT, and programs and documentation are CC0 (Chapter 21; beatscript.app).

**Bipartite graph**
: A graph whose nodes divide into two disjoint sets, with edges only between sets, never within. Petri nets are bipartite: places connect to transitions, transitions connect to places, but places never connect directly to places.

  *Try it:* [WIP-limited stage](https://pflow.xyz/?cid=z4EBG9jAAbsCosB9H8GfF9L17d38eDqXEsYSdB5ocGJS4B5Kkwa)

**bitwrap**
: The music side of the ecosystem: apps for people who want to play and not produce, whose tracks come from seeded randomness, Euclidean rhythms, music-theory rules and hand-weighted Markov chains, so that, the site states, the same genre and seed give the same track. By its own description a track's arrangement is a net. BeatScript is its language and djrust its engine. bitwrap.io states CC BY 4.0 for its DJ sets, and the CC0 of BeatScript programs is not extended to them (Chapter 21).

**Blocks**
: BeatScript's block editor: pieces on a canvas that snap together, as a view of a program's text and not a second language; reading into blocks and writing out is held to the same canonical text and CID by a round-trip test over 77 programs. Its crate has been in the public main branch since 30 November 2026, and beatscript.app served the Code and Blocks toggle when we looked; a declared cut configuration and scoring of cuts are still only a direction. Chapter 22 describes it from its source, its tests and a run.

**Bounded**
: A net is bounded if every place has a finite maximum token count across all reachable markings. A net is $k$-bounded if no place ever exceeds $k$ tokens. Boundedness is a safety property of the net as written: the model cannot accumulate unbounded tokens, whatever the system it describes can do.

  *Try it:* [Bounded queue](https://pflow.xyz/?cid=z4EBG9jEwvL7DqFsavgsvY74VhbVZZsAAo1y7zwC5TrW54f8Jrz)

**Bundle (ports and typed links)**
: A composition of nets. In go-pflow a bundle holds subnets, the ports on each subnet's boundary and typed links between ports, and flattening validates the links and merges them into one net. The link kinds are EventLink (joins transitions), DataLink (read-only observation of a place), TokenLink (couples resources across a boundary) and GuardLink (gates a transition on a place in another net) (Chapters 4 and 19).

**Canonical text**
: The one printed form of a BeatScript program that its formatter produces: the program is parsed and printed again, with one statement a line, one space between tokens, comments and header lines dropped (the version line stays), numbers in one plain spelling (`18k` becomes `18000`), notes in lower case with sharps, and parameters sorted by name. The program CID is taken from it, so formatting and comments never fork a program (Chapters 15 and 21).

**CID (content ID)**
: A name computed from a document by a fixed recipe: the recipe turns the document into bytes, SHA-256 turns the bytes into a digest, and a short header says which hash and encoding were used. Anyone who holds the document and the recipe can recompute it. A CID names the document and not what the document does, and the recipe differs between a pflow model and a BeatScript program and is versioned, so "the same document, the same CID" holds under one recipe version (Chapter 15). See *Sealing contract version*, *Program CID* and *Net CID*.

**Compression ratio ($\rho$)**
: For a transition, tokens consumed divided by tokens produced. $\rho = 1$ is the core; $\rho > 1$ is an algebraic observer that destroys state to produce a verdict. It is read from the transition's input and output arc weights, its columns of $C^-$ and $C^+$, so it lies inside the incidence structure, where every analysis of $C$ can see it. See *Core–observer boundary*.

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**Conservation law**
: An equation $y^T C = \vec{0}$ where $y$ is a vector of weights and $C$ is the incidence matrix. Conservation laws prove that weighted sums of token counts remain constant across all firings. Example: in the traffic light of Chapter 1 one token moves among Green, Yellow and Red, so Green + Yellow + Red = 1 in every reachable marking. A law read off the arcs holds whether or not anyone checks, which is the difference between a constraint and a check (Chapter 2).

  *Try it:* [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b)

**Contextual arc**
: A read arc (fires only if a place holds a token, without consuming it) or an inhibitor arc (fires only if it holds none). Neither appears in the incidence matrix, since neither changes the marking. Nets with contextual arcs do not generate the free symmetric monoidal category of ordinary nets (contextual nets are Montanari and Rossi's, 1995; that they do not generate it is Appendix E's reading); they are the categorical half of the core–observer boundary, and the natural home of guards.

  *Try it:* [Circuit breaker](https://pflow.xyz/?cid=z4EBG9jBUJuK3JKicWuChjYLcw1LTYcVAiiLBcH4XpuPtxzVSmt)

**Continuous relaxation**
: Replacing discrete token counts with continuous concentrations and firing rules with differential equations. The Petri net becomes a system of ODEs via mass-action kinetics, enabling simulation with numerical solvers (Chapter 3).

  *Try it:* [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

**Core–observer boundary**
: Two distinct boundaries that older material treated as one. The *algebraic* boundary ($\rho$) lies inside $C$ and separates transitions the tropical eigenvalue can handle from those it cannot; it does not affect composition. Whether it costs anything in a circuit is not measured here (Chapter 12 reads the generator's code and notes one scratch run, not kept). The *contextual* boundary (read/inhibitor arcs) lies outside $C$ and breaks free composition; it does not affect $\rho$. Canonical statement in Appendix E.

**Cospan**
: Two maps into a common apex, $A \to N \leftarrow B$. For an open net the apex $N$ is the net and $A$ and $B$ are the boundaries of places left open on either side; two cospans compose by gluing their apexes along the boundary they share (Baez and Master 2020; see *Open net* and *Pushout*; Appendix E).

**Cut (of a syntax graph)**
: How each production of a grammar appears in a block editor: a *piece* (a block of its own), a *field* (one editable value), *inline* (no block of its own; its parts become the parent's slots) or *raw* (a grey block that keeps its text as written). The cut is the table a person decides; which piece fits which slot is computed from the grammar, while the slot labels and piece kinds are kept by hand (Chapter 22). BeatScript's lives in the Blocks crate, in the public main branch since 30 November 2026.

**Deadlock**
: A marking where no transition is enabled. The system is stuck — no further computation is possible. go-pflow's `reachability` analyzer reports every such marking it explores as `DeadMarkings`; its narrower `Deadlocks` list is a heuristic for "stuck, not finished" that skips a marking which drained to empty ([`reachability/analyzer.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/analyzer.go)).

  *Try it:* [Two philosophers](https://pflow.xyz/?cid=z4EBG9jCPCvLajA8Wsndp6kksaSNHsNDVfmbPnHoCn4Q5UmFoSf)

**Derives**
: A production derives another when the second can be reached from the first by walking unit edges, counting the empty walk, so every production derives itself. A slot in a block editor accepts a piece exactly when the slot's production derives the production the piece stands for (Chapter 22). See *Unit edge*.

**djrust**
: The engine under the bitwrap apps and BeatScript: a Rust crate under the MIT licence, which fires the nets a program compiles to (Chapter 21; github.com/stackdump/djrust).

**Enabled**
: A transition is enabled at a marking $M$ if every input place has at least as many tokens as the corresponding arc weight: $M(p) \geq W(p, t)$ for all input places $p$, where $W$ is read as 0 outside the flow relation. An enabled transition may fire; a disabled one cannot.

  *Try it:* [Bounded queue](https://pflow.xyz/?cid=z4EBG9jEwvL7DqFsavgsvY74VhbVZZsAAo1y7zwC5TrW54f8Jrz)

**Equilibrium**
: A state where all derivatives are approximately zero — the system has stopped changing. go-pflow's `SolveUntilEquilibrium` stops early once the largest absolute derivative stays below a tolerance (default $10^{-6}$) for several consecutive checks (`solver/equilibrium.go`; Appendix A).

  *Try it:* [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b)

**Event sourcing**
: A state management pattern where state is computed by replaying an immutable log of events from the initial state: $\text{State}(t) = \text{fold}(\text{apply}, \text{initialState}, \text{events}[0..t])$. In Petri net terms, events are transition firings and state is the marking (Chapter 20).

**Firing rule**
: The execution semantics of Petri nets. When a transition fires, it atomically removes tokens from input places and adds tokens to output places according to arc weights: $M'(p) = M(p) - W(p, t) + W(t, p)$ for every place $p$. In matrix form $M' = M + C \cdot \vec{\sigma}$, where $\vec{\sigma}$ counts the firings, the unit vector of $t$ for one firing (Chapter 2).

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**Golden file**
: A stored expected output that implementations are held to, so that a divergence is a diff. The pflow-xyz repository's golden file pairs a set of fixture models with the CIDs they must seal to, and both of its sealers must reproduce every one (Chapter 15); the polyglot's is the six-line golden trace (see *Golden trace*; Chapter 20). Like a pin, it fixes what the tools do today and catches change, not wrongness (Chapters 15 and 23).

**Groth16**
: A zero-knowledge proof system used in pflow to prove one Petri net firing between two committed markings. A proof is three curve points, 128 bytes compressed on BN254 (two in G1 and one in G2; gnark's own serialization wrote 164 bytes in a scratch run for the order workflow of Chapter 12), and verification time does not grow with the size of the circuit, apart from a term linear in the number of public inputs, at the cost of a per-circuit trusted setup (Chapter 12).

**Guard**
: A boolean expression attached to a transition that must evaluate to true for the transition to be enabled, in addition to the standard token requirements. Guards extend the firing rule with data-dependent conditions. A guard reads the marking without changing it, so, like a contextual arc, it has no entry in $C$ and takes the transition outside the free structure of Appendix E; it is recomputed from the marking on every step and stored nowhere.

**Incidence matrix**
: The matrix $C = C^+ - C^-$ where $C^+$ is the output matrix (tokens produced) and $C^-$ is the input matrix (tokens consumed). Each column represents a transition and each row a place. The entry $C[i, j]$ is the net change in place $i$ when transition $j$ fires, and column $j$ of $C^-$ and of $C^+$ is the $\text{pre}(t_j)$ and $\text{post}(t_j)$ of Appendix E. The difference forgets a self-loop, so two different nets can share a $C$; the pair $C^-$ and $C^+$ carries the net (Chapter 2).

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**Interleaving vs. partial-order semantics**
: Two readings of concurrent behavior. Interleaving semantics considers one firing at a time and asks which markings are reachable; partial-order (unfolding) semantics additionally records which firings were independent. Encoding a read arc as a consume-then-restore self-loop is exact under the first and inequivalent under the second (Vogler, Semenov & Yakovlev, 1998). A single-transition ZK proof has only interleaving semantics.

**JSON-LD**
: JSON for Linked Data. The pflow ecosystem uses JSON-LD as its model interchange format, with `@context: "https://pflow.xyz/schema"`. JSON-LD makes models self-describing and, once sealed, content-addressable (Chapters 15 and 16).

**Language of a net**
: The set of firing sequences a net accepts from its initial marking, each read as a word over the transitions; the set is closed under taking prefixes. A log of events samples it, and process mining recovers a net from such a sample (Chapters 2 and 11). Chapter 11 works with the complete traces, from start to end, of the workflow-shaped nets its miners produce; the prefix-closed set defined here is the larger language.

  *Try it:* [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE)

**Liveness**
: A transition is live if it can eventually fire from every reachable marking (possibly after other transitions fire first). A net is live if all transitions are live. Liveness means the system never permanently loses capability. go-pflow reports this as `Live`, and the weaker *quasi-liveness* — every transition fires in some reachable marking — as `QuasiLive`; a quasi-live net can still deadlock ([`reachability/analyzer.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/analyzer.go)). Its `verify` package names the weaker check `live` and the textbook one `l4-live` ([`verify/property.go`](https://github.com/pflow-xyz/go-pflow/blob/main/verify/property.go); Chapter 1).

  *Try it:* [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b)

**Marking**
: The distribution of tokens across all places at a given moment; the state of the Petri net. Written as a vector $M$ where $M(p)$ is the token count at place $p$. The initial marking $M_0$ is the starting state.

  *Try it:* [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW)

**Mass-action kinetics**
: A rate law from chemistry where the rate of a reaction is proportional to the product of reactant concentrations. As go-pflow implements it, the continuous firing rate of transition $t$ is $v(t, M) = k(t) \prod_{p \in \bullet t} M(p)$, where $k(t)$ is the rate constant: first order in every input place, whatever the arc weight. The weight $W(p, t)$ enters only the stoichiometry, so place $p$ drains at $W(p, t)$ times the flux ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go); Chapter 3).

  *Try it:* [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

**MCP (Model Context Protocol)**
: The protocol by which an assistant calls the tools a server lists. pflow.xyz serves its tools at `https://pflow.xyz/mcp` (Chapter 18).

**MiMC (Minimal Multiplicative Complexity)**
: A hash function designed for efficiency inside arithmetic circuits. Used in pflow's zero-knowledge proofs to hash Petri net markings into state roots. In gnark's BN254 implementation it costs 330 constraints per field element (110 rounds of three multiplications — derived from the code in Chapter 12, not measured).

**Monotonic expansion**
: The discipline of a schema that only grows: new facts can be added, existing facts are never retracted, so learning more never invalidates what was already known (Chapter 16). The history places of Chapters 6 and 7 follow the same discipline at the level of a single net. See *Write-once place*.

**Net CID**
: The content ID of a compiled deck's net, which BeatScript reports beside the program CID. It names the net and not the text, so two programs with different text can share one (a pattern moved into a `let` gives the same deck net), and a control line such as a filter sweep does not move it; it is not the CID of a pflow model, which names a sealed JSON-LD document (Chapters 15 and 21).

**ODE (Ordinary Differential Equation)**
: An equation relating a function to its derivatives. The continuous relaxation of a Petri net produces a system of ODEs: $\frac{dM}{dt} = C \cdot v(M)$ where $v(M)$ is the rate vector (Chapter 3).

  *Try it:* [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

**Open net**
: A net with a boundary of places left open for gluing. Two open nets compose by identifying places of their boundaries. In the cospan presentation of Baez and Master (2020), an open net is a morphism between two boundaries and composition is the gluing along the shared boundary (the Preface; Appendix E).

**P-invariant**
: A non-zero vector $y \geq 0$ such that $y^T C = \vec{0}$. The weighted sum $y^T M$ is constant for all reachable markings. P-invariants prove conservation laws — they identify quantities that are preserved by every transition firing (Chapter 2).

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**Petri net**
: A mathematical modeling language consisting of places, transitions, arcs, and tokens. Formally, a tuple $(P, T, F, W, M_0)$ where $P$ is a set of places, $T$ is a set of transitions, $F \subseteq (P \times T) \cup (T \times P)$ is the flow relation, $W: F \to \mathbb{N}^+$ is the weight function (read as 0 outside $F$), and $M_0$ is the initial marking (Chapter 2).

  *Try it:* [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW)

**Place**
: A node in a Petri net representing a condition, resource, or state. Places hold tokens. Drawn as circles. In the continuous relaxation, token counts become continuous concentrations.

  *Try it:* [WIP-limited stage](https://pflow.xyz/?cid=z4EBG9jAAbsCosB9H8GfF9L17d38eDqXEsYSdB5ocGJS4B5Kkwa)

**Production**
: A rule of a grammar, which names a thing and says what it can be made of. `statement = setting | headed | let | ...` says that a statement is one of the listed things. BeatScript's grammar is one file, `grammar.ebnf`, from which the Grammar page, the reference's grammar block and the cheat sheet are generated (Chapter 22).

**Program CID**
: The content ID of a BeatScript program: its canonical text goes into a small JSON object that also names the language version, printed with sorted keys, hashed with SHA-256 and given the CID header. It is the CID of that object and not of the saved file; the version line is part of the program, other header lines and comments are not hashed, and the CID names the spelling and not the sound (Chapter 15). See *Canonical text*.

**Pushout**
: The gluing of two things along a part they share: the result holds everything in both, with the shared part counted once. Composing two typed nets along links is a pushout and not a coproduct, which would be the two nets side by side with nothing shared (Chapter 4; Appendix E).

**Reachability graph**
: The graph of all markings reachable from the initial marking through sequences of transition firings. Each node is a marking, each edge is a transition firing. The reachability graph may be infinite for unbounded nets.

  *Try it:* [Two philosophers](https://pflow.xyz/?cid=z4EBG9jCPCvLajA8Wsndp6kksaSNHsNDVfmbPnHoCn4Q5UmFoSf)

**same_as (levels of sameness)**
: BeatScript's test of whether two programs compile to the same deck net CIDs and share song-level settings (tempo, key, swing, length, end and loop), whatever their text. It is one of three levels of sameness: the program CID names the canonical text, so two spellings of one song are two programs; `same_as` names notes and settings but not control lines, so two programs with different filter sweeps are the same song to it; and neither says the sound is the same, which the book reports for two fixtures and did not repeat (Chapter 21).

**SDE (Stochastic Differential Equation)**
: Here, specifically the chemical Langevin equation: continuous state evolving under the same propensities SSA uses, but with intrinsic firing noise built into the diffusion term rather than sampled as discrete events. Cheap to sweep like the ODE, with an honest variance band like SSA — the regime between them. Distinct from a layer of exogenous Brownian motion added to an ODE for external uncertainty (a price feed, say), which answers a different question (Chapter 3).

  *Try it:* [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

**Sealing contract version**
: The version of the recipe that seals a pflow model to its CID. Version 2, dated 2026-11-24 in the repository, keeps a `null` that comes before a value in a list term, so that `capacity: [null, 3]` and `capacity: [3]` no longer share a CID; the sealer keeps a version 1 entry point so an older CID can still be checked. A CID does not say which version made it (Chapter 15).

**SSA (Stochastic Simulation Algorithm)**
: The discrete engine's execution method (Gillespie's direct method): pick the next transition to fire and the time until it fires, both drawn from the model's own propensities, then repeat. Produces one exact discrete sample path, or an ensemble of them, rather than a mean-field trajectory — the right tool when small counts or gating (read arcs, inhibitors, reachable capacities, guards) make the continuous relaxation inapplicable (Chapter 3).

  *Try it:* [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

**State equation**
: The algebraic relation $M = M_0 + C \cdot \vec{\sigma}$ for a marking $M$ reached from $M_0$, where $\vec{\sigma}$ is the firing count vector (how many times each transition has fired). A necessary but not sufficient condition for reachability — the actual firing sequence must also be valid.

  *Try it:* [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW)

**State root**
: A hash that stands for a state. In the gnark circuits of Chapters 12 and 14 it is the MiMC hash of a marking, a public commitment to a private state; it carries no salt, so it hides the marking only when the candidate markings are too many to enumerate. The Hold'em example of Chapter 14 uses Poseidon roots in arkworks instead. What Chapter 20 compares exactly is not a state root but the model's content ID (see *CID*); simulated trajectories are compared within a tolerance.

**Symmetric monoidal category**
: A category whose objects can be placed side by side with a product $\otimes$, with a unit object, and in which neither the grouping nor the order of that placing matters. A net generates a free one: its objects are markings (multisets of places), each transition is a generating morphism from its input places to its output places, and two transitions that share no place compose side by side. *Free* means that the only equalities are those the axioms force (Meseguer and Montanari 1990; Sassone 1995; Appendix E).

**Syntax graph**
: A grammar read as a graph: each production is a node, and a unit edge runs from a production to another when the first has an alternative made of the second alone. The block editor's tables are computed from it, with the cut, the slot labels and the piece kinds left to a person; the drift test covers the piece kinds and not the labels (Chapter 22). See *Unit edge*, *Derives* and *Cut*.

**Token**
: A marker in a place. Tokens represent the presence of a resource, the truth of a condition, or a unit of something being processed. In the discrete model, tokens are non-negative integers. In the continuous relaxation, they become non-negative real numbers.

  *Try it:* [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW)

**Transition**
: A node in a Petri net representing an event, action, or chemical reaction. Transitions consume tokens from input places and produce tokens in output places. Drawn as rectangles. In the continuous relaxation, transitions have firing rates.

  *Try it:* [WIP-limited stage](https://pflow.xyz/?cid=z4EBG9jAAbsCosB9H8GfF9L17d38eDqXEsYSdB5ocGJS4B5Kkwa)

**Tsit5**
: Tsitouras 5th-order Runge-Kutta method with embedded 4th-order error estimator. The default ODE solver in go-pflow (`solver.Solve` uses it when no method is given, [`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go)) and in pflow.xyz (`petri-solver.js`). Steps adaptively, rejecting a step whose embedded error estimate exceeds the `Abstol`/`Reltol` tolerance (Appendix A).

**Unit edge**
: In a grammar, an edge from a production to another when the first has an alternative that, setting aside optional and repeated parts, is made of that one production alone. An end-of-line token is not counted, and a bare optional part counts as the production it holds (Chapter 22).

**URDNA2015**
: Universal RDF Dataset Normalization Algorithm 2015. Used in pflow to canonicalize JSON-LD models before hashing, so that, under the same sealing contract version, documents whose expanded graphs are isomorphic, after the contract's own preprocessing, seal to the same content ID regardless of key order or formatting (`SealJSONLD` in [`internal/seal/seal.go`](https://github.com/pflow-xyz/pflow-xyz/blob/main/internal/seal/seal.go); Chapter 15). A third-party tool for its standardised successor, RDFC-1.0, is not promised to reproduce a pflow CID.

**val**
: The orchestrator that builds, checks, lands, deploys and, when it must, reverts the author's code. val is not yet public: its repository is private, and open-sourcing it is planned and not done. What the book says about it is the author's account, a description and not a receipt (Chapter 23).

**Weight**
: The number of tokens consumed or produced by an arc when its transition fires. A weight of $k$ on an input arc means the transition requires at least $k$ tokens in the source place and removes $k$ tokens when firing. Default weight is 1.

  *Try it:* [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ)

**Zero-knowledge proof**
: A cryptographic protocol where a prover convinces a verifier that a statement is true without revealing any information beyond the truth of the statement. In pflow, a proof shows that one named transition fired validly between two committed markings. The transition ID is public; the marking stays hidden only as far as the verifier cannot reconstruct it from public data (Chapter 12, "What ZK Doesn't Hide").

---

## Ecosystem Vocabulary

Terms coined in this book and the blog it grew from, rather than inherited from Petri net theory. Each entry names where the term was introduced.

**Canonical carrier**
: A structure with a faithful presentation in each of several notations for composition, and one meaning of composition across all of them. The book's claim is that the open Petri net is one for systems built from parts. It is a claim about composition and not computation, and what a machine checks of it is narrower than the claim (the Preface; Appendix E).

**Core–observer boundary** — see the entry above; introduced in *Earned Compression*.

**Declare, then derive**
: The Metamodel working discipline. The model is declared once as data; analysis, the running application, proofs and, in this ecosystem's own deployment tooling, the infrastructure that serves it are computed from that document. Nothing downstream is hand-written to agree with the model, so a downstream artifact that disagrees with it has gone stale or been edited by hand, and re-deriving it exposes the difference (see *Drift*; Chapters 23 and 25; *The Model Is the App*). The deployment tooling and the factory of Chapter 23 are private, described and not reproducible from public source.

**Drift**
: Disagreement between a declared artifact and the world it describes — a manifest and a host, a vendored module and its upstream, two implementations of one net, a generated file and the grammar it came from. Metamodel does not prevent drift; it makes drift detectable by comparing two values: a trace against the golden trace (Chapter 20), or a regenerated file against the checked-in one (Chapters 22 and 23).

**Drift test**
: A test that regenerates a generated file from its source and fails the build when the checked-in copy differs, so that a view cannot go stale unnoticed. The one in the Blocks crate also fails when a production reachable from `statement` has no decision in the cut (Chapter 22). It is a constraint only while the build runs it; a build that never ran it would leave a check that can be skipped, and the public workflow did not run the Blocks crate's when we read it (Chapter 22).

**Edge-matching composition**
: Two nets compose by sharing a place, the way two tiles meet because their edges agree. No glue code is written to make them fit; the shared place *is* the interface. The chapters call this gluing along a shared place; edge-matching is the blog's name for it. Invariants carry across in a specific sense: if a P-invariant of each component agrees with the other on the shared places, together they define a P-invariant of the composite — the theorem `invariant_lift`, kernel-checked in Lean ([`PflowLean/Core/InvariantLift.lean`](https://github.com/pflow-xyz/pflow-lean/blob/v0.1.1/PflowLean/Core/InvariantLift.lean)). A component's invariant extended by zeros is not in general an invariant of the composite, and liveness does not carry across at all (Appendix E; Chapter 4; *A Tiling for Computation*).

**Golden trace**
: A canonical firing sequence and its resulting markings, compared byte-for-byte with each implementation's output. `pflow-polyglot/parity/trace.golden` is one six-line trace for thirty-nine programs in ten languages. `make parity` runs the twenty Go, Rust, Python and JavaScript programs under Bazel and fails the build on any divergence; `make parity-native` checks the Ruby, Julia, Haskell, Bash and Lean programs against the same file, skipping any toolchain that is not installed. The two Solidity programs are in neither gate (`pflow-polyglot/README.md`; Chapter 20).

**Holdout**
: A BeatScript program kept with its expected outcomes (whether it checks, which diagnostics must appear, its canonical content ID) in a store outside every repository, which the runs that build the software are denied. It pins the language against regressions; it does not rate tracks, and it catches change and not wrongness. Part of the factory of Chapter 23, a description and not a receipt.

**Integer reduction**
: In a net whose win transitions are terminal, a position's strategic value ranks like its incidence degree to those terminals, the number of arcs from its history place to downstream win transitions (4, 3 and 2 for the center, corners and edges of the 3×3 board). The ODE recovers the ranking through dynamics and the graph gives it directly. The author's manuscript calls the same technique incidence reduction (Chapters 6 and 13).

**Internal DSL (as a failure mode)**
: A model expressed as *code in a host language* that constructs a net — Rust macros, Python calls, Solidity structs. Five such ports of an early version of this work claimed to encode the same thing and could not prove it, because the specification existed only as five programs. The fix was to make the model a document (Chapter 20; book `ROADMAP.md` §Lineage).

**Journey**
: A workflow whose control flow is a Petri net declared in a markdown document's frontmatter, with one prompt per transition in the body. The document is both the documentation and the runtime — there is no second copy of the control flow to drift. Private tooling, described and not reproducible from public source (Chapter 25).

**Manifest**
: The declared description of an application — a handful of fields and a marking in one YAML file — from which its service entry, virtual host, certificate and uptime check are derived. The infrastructure instance of declare-then-derive, in private tooling that is described and not reproducible from public source (Chapter 25).

**Metamodel**
: Capitalised: a model for making models — the cross-cutting claim of this book. A small, fixed alphabet of structure — place, transition, arc, guard — with the marking as state, whose local composition rules generate an unbounded space of specific, checkable systems, because a model written in it is a value rather than a program. Lowercase `metamodel`, in code font, is a Go package implementing one instance of the vocabulary (the Preface; Chapter 25; *A Tiling for Computation*).

**Model is a value, not a program**
: The single fact Metamodel rests on. A value can be hashed, diffed, composed and checked by a machine that has never seen any of our runtimes; what a program does can, in general, only be found by running it. Content addressing (Chapter 15), dual implementation (Chapter 20) and the golden trace all depend on it. A BeatScript program is the same kind of value seen from the text side (Chapter 21).

**Null, never green**
: A check that could not run is neither passed nor failed: the batch waits, so the absence of evidence cannot fire anything. A regeneration that prints no result marker counts as a failure and a malformed or missing reviewer verdict as not reviewed. A habit of the factory of Chapter 23, which is a description and not a receipt.

**Polyglot forms**
: The five shapes an implementation of one model can take — *interpreter* (a generic engine reads the document), *lambda* (the net as a pure step function), *generated* (source emitted from the document), *contract* (on-chain), *proof* (the program checks its claims over every reachable marking before it prints anything; in Lean the check is a theorem the kernel accepts at compile time) — all held to one golden trace (*The Proof Form*; `pflow-polyglot/FORMS.md`).

**Text and net**
: The book's loose name for two presentations of one object: a grammar, a canonical text and a CID on the language side; places, transitions and a marking on the net side; and a map each way, each checked to a stated extent. A BeatScript program has both (Chapter 21), the token language writes a net as text (Chapter 4), and process mining moves between event logs and nets (Chapter 11). It is not a formal categorical duality; no adjunction or dual category is claimed.

**Tropical past, predicate future**
: The tense structure of an executing model. Write-once places and the event log are the *past* — monotone and irreversible, the boolean case of tropical $(\max,+)$ accumulation. Guards are the *future* — predicates recomputed from the marking on every step and stored nowhere. The marking is the *present*, the boundary where they meet. All three are data in the one model document, and each has its own equality: trace equivalence for the past, isomorphism for the present, bisimilarity for the future (Chapter 6; [Chapter 24](ch24-one-equality-per-tense.md#tropical-past-predicate-future); *The Zipper Whose Hole Is a Universe*).

**Write-once place**
: A place that no move takes a token back from: once a token arrives, the transitions that wrote it never consume it. History places are the canonical case — `X11` and `O02` in the tic-tac-toe net of Chapter 6, `_D2_01` in go-pflow's committed Sudoku net (Chapter 7). Their only downstream transitions are the pattern and constraint collectors that turn a completed pattern into a verdict. The smallest instance of tropical accumulation (Appendix E).

  *Try it:* [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE)
