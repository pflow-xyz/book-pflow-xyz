# Preface

Write a system down so that a machine can check it and anyone can re-run the checks. Two results follow: models you can check, and music you can play. The first is pflow, where you describe a system to an AI assistant that is connected to pflow.xyz ([Chapter 18: From Description to Checked Model](ch18-code-generation.md)), or draw it yourself, and get a model that an engine runs and checks, each check saying how far it reaches. The second is bitwrap, a place to make tracks and push them around live like a DJ, with BeatScript, a small language for writing a whole track as text, in one canonical form, so that the same text always has the same content ID. The two rest on one foundation, named below.

What we mean by a check is narrower than it may sound, and the rest of the book keeps to it. A passing check shows that a model is consistent with the property that was tested, and that anyone can run the test again. The code is open, so you do not have to take our word for it. A passing check does not show that the model is the right one for the system you had in mind. Each chapter says how far its checks reach, and which of its claims a machine tested and which are only argued.

## Who This Book Is For

There are two readers, and the book is built so that each can reach their half without the other's.

The first wants to model: to take a process, a protocol, a game, a recipe or a reaction, write it down as a model, and find out what a machine can say about it, such as whether it can deadlock, what it conserves, and what a seeded run does. This reader knows how to program and may never have met the formalism underneath. [Chapter 1: A Model You Can Check](ch01-why-petri-nets.md) introduces it from nothing: places, transitions, arcs and tokens, a traffic light fired by hand, and the questions a net can answer, with how far each answer reaches. The second wants to play and compose: to make music in bitwrap or write it in BeatScript, and to know what a track's name promises. The same text always has the same name, and bitwrap.io states that a friend hears what you heard; the book checks the name ([Chapter 15](ch15-identity-content-ids.md)) and reports two renders the author compared sample for sample ([Chapter 21](ch21-beatscript-language-on-nets.md)). This reader needs a little of the formalism, as much as it takes to see that a line of text can become a net, and the tracks below say which chapters give it.

The examples are in Go and JavaScript, with BeatScript programs where music is the subject. The mathematics uses standard notation: vectors, matrices, differential equations. Where a result comes from code, the chapter links it, or says that the source is not public and what was checked instead.

## How to Read This Book

There are three tracks, and the order of the book is a fourth.

To model, the fast path has four stops:

1. [Chapter 1](ch01-why-petri-nets.md), as far as the intersection, for the vocabulary and the firing rule.
2. [Chapter 18](ch18-code-generation.md), to describe a small system to an assistant and read what the engine says about it.
3. [Chapter 5](ch05-resource-modeling.md), for weights and conservation on a worked recipe.
4. [Chapter 2](ch02-mathematics-of-flow.md) and [Chapter 4](ch04-token-language.md), when you want the notation: the incidence matrix and invariants, and the token language.

The problem you have points to a chapter:

- queues and shared resources: [Chapter 5](ch05-resource-modeling.md) and [Chapter 18](ch18-code-generation.md)
- mutual exclusion and turn-taking: [Chapter 1](ch01-why-petri-nets.md) and [Chapter 6](ch06-game-mechanics.md); a process with phases and a turn order: [Chapter 10](ch10-complex-state-machines.md)
- rules that a move must not break: [Chapter 7](ch07-constraint-satisfaction.md)
- choosing under a limit: [Chapter 8](ch08-optimization.md)
- rates, reactions and continuous behaviour: [Chapter 3](ch03-discrete-to-continuous.md) and [Chapter 9](ch09-enzyme-kinetics.md)
- an event log you already hold: [Chapter 11](ch11-process-mining.md)
- a system made of parts that share places: [Chapter 4](ch04-token-language.md)

No chapter models a business process end to end. The nearest are the lunch counter of Chapter 18, the Orders and Inventory composition of Chapter 4 and the coffee shop of Chapter 5.

The longer track reads Part I (Chapters 1-4) for the formalism and the token language, then the worked examples of Part II (Chapters 5-10) nearest your problem, then Part V (Chapters 17-20): the editor, the path from a description to a checked model, the go-pflow library and the parity tests. Part IV (Chapters 15-16) says what a saved model's content ID names and why a model is one declared document, and Part III (Chapters 11-14) reads a net in other ways when you want them.

To play and compose, start by playing: open [beatscript.app](https://beatscript.app/?example=first-beat), press play and change a step. Then read:

1. [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md), as far as [A First Beat](ch21-beatscript-language-on-nets.md#a-first-beat), which shows how to see a program's content ID, and then [Text and Net: Two Faces of One Object](ch21-beatscript-language-on-nets.md#text-and-net-two-faces-of-one-object).
2. When you want to see text become a net, Chapter 1 as far as its first net, the traffic light, and then the one section of Chapter 4 that starts from it, [One Tree, Several Spellings](ch04-token-language.md#one-tree-several-spellings), which needs nothing before it in that chapter.
3. [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md), only at [How BeatScript Names a Program](ch15-identity-content-ids.md#how-beatscript-names-a-program) and [What the Name Does Not Promise](ch15-identity-content-ids.md#what-the-name-does-not-promise); the section on how pflow seals a model can be skipped.
4. Optionally [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md), the grammar from which BeatScript's views are generated; its opening, [The Cut](ch22-grammar-syntax-graph-cut.md#the-cut) and the closing paragraphs are for a player, and the sections between them are for a reader who wants to re-run the numbers.
5. Optionally Chapter 23, the process that builds the software, only at [Where the Gates Stop](ch23-the-factory.md#where-the-gates-stop), on how nothing stands between an idea and hearing it; and the Epilogue, Chapter 25, on what the abstraction sits on.

The section "What This Book Claims, and What It Does Not", below, is written for the modeling and mathematics readers, and this track does not need it.

For the foundations alone, read Appendix E for the mathematics of gluing, then Chapter 2 for the mathematics of a single net, Chapter 4 for the token language in which composition is first built, and Chapter 15 for what a content ID names. Appendix E asks for some category theory, and says that no chapter of the main text requires it.

| Part | Chapters | What it holds |
|---|---|---|
| I Foundations | 1-4 | A model you can check; firing rules, the incidence matrix and invariants; the continuous reading; the token language, which adds the guard as one more structural term, and typed composition |
| II Applications | 5-10 | Six worked models: a coffee shop, tic-tac-toe, Sudoku, the knapsack problem, enzyme kinetics and Texas Hold'em |
| III A Net, Read Other Ways | 11-14 | Process mining; a firing proved to a third party without showing the marking; rates read from a net's wiring, and what belongs in the marking; on-chain verification. Zero-knowledge proofs appear as a derived artifact, not a destination |
| IV Models as Values | 15-16 | What a content ID names; the model as one declared document from which the tools are derived |
| V Building with pflow | 17-20 | The visual editor; from a description to a checked model; the go-pflow library; the parity tests that hold implementations to one golden output, two at first and thirty-nine by the end |
| VI A Second Language on the Same Nets | 21-22 | BeatScript; the grammar from which its views are generated |
| VII The Factory | 23 | How the software is built, as its author describes it |
| VIII What Is Proved | 24 | One equality per tense: traces for the past, isomorphism for the present, bisimilarity for the future, with the Lean theorems behind each |
| Epilogue | 25 | What the abstraction sits on |
| Appendices | A-E | Solver parameters; the token-language grammar; the model format; this glossary; categorical foundations |

The quickest start for the first reader is pflow.xyz: draw a system and press play, or describe it to an AI assistant that is connected to pflow.xyz ([Chapter 18](ch18-code-generation.md)). For the second it is beatscript.app: paste the five-line program of [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md) into the editor, press play, and change a step. A sketch that goes nowhere is a fine result.

## The Foundation Under Both

A model written down this way is a **value, not a program**: a document that can be hashed, diffed, composed with another model by sharing a place, and checked by a machine that has never seen any of our code. That is what lets one document be a state machine that handles concurrency, a workflow whose properties a machine can check, a simulation model that converts to differential equations, and a specification from which a running application, a kernel-checked theorem and a zero-knowledge proof are *derived* rather than written: declare, then derive. The checks show that what is derived is consistent with the document and that anyone can re-run them, and they leave open whether the document is the right one. BeatScript is the same kind of thing seen from the text side. A program is canonical text with a content ID, and its pattern lines compile to nets.

Five ideas hold the two halves together. The first is the difference between structure that cannot be otherwise and a check that can be skipped. A conservation law read off the arcs of a net holds for every firing sequence whether or not anyone looks, where an assertion in running code that the total is still one can be left out, run late or pointed at the wrong place ([Chapter 2: The Mathematics of Flow](ch02-mathematics-of-flow.md)). [Appendix E](appendix-e-categorical-foundations.md) is the mathematics behind that difference: nets as free symmetric monoidal categories, composition as gluing along shared places, and the two boundaries where the free structure stops. The difference has an engineering form too. A content ID pinned by a test, a grammar from which the documentation is generated, and a drift test that fails the build when a generated file disagrees with its source are attempts at constraints in place of checks. They are weaker than a type, since a person can edit a pinned value to match whatever the code now produces, and we say so where they appear.

The second is that a language and a net are two presentations of one object. A model written in the token language of [Chapter 4: The Token Language](ch04-token-language.md) is text that compiles to a net. A net has a language of its own, the firing sequences it accepts, and [Chapter 11: Process Mining](ch11-process-mining.md) moves between event logs, which are collections of such words, and the nets that accept them. BeatScript writes a whole track as text whose pattern lines compile to nets, and it is the text that gets the name. We use "duality" loosely for this symmetry and claim no formal categorical duality. Chapter 21 says which of the maps in each direction are built and how far each is checked.

The third is that identity is computed and not assigned. A content ID is a name derived from a document by a fixed recipe, so anyone who holds the document and the recipe can recompute it and compare. pflow names a model by sealing its JSON-LD and BeatScript names a program by hashing its canonical text; the recipes differ, and the recipe decides when two documents get one name. Chapter 15 says what each hashes, how the recipes are versioned, and where the name stops: it names a document and not what the document does.

The fourth is one source with many views. BeatScript's grammar is one file, and its own comment says that the Grammar page, the grammar block of the language reference and the cheat sheet are generated from it, with a test that holds the file to the parser. A block editor, whose crate has been in the public main branch since 30 November 2026, computes which piece fits which slot from the same grammar, and leaves a person the cut, where the block boundaries fall, and also the hand-kept slot labels and piece kinds; the drift test covers the piece kinds and not the labels. [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md) describes it, says what we read and what we ran, and says which parts are still only a direction.

The fifth is the way the software is built, by an orchestrator the author calls val. val is not yet public. [Chapter 23: The Factory — Declare, Derive, Recover](ch23-the-factory.md) is the author's account of it, a description, not a receipt: you cannot run it, and nothing you can run vouches for it. Where a claim reaches the public record, in the history and deploy script of the BeatScript repository, the chapter points there.

We call the practice built on a model that is a value **Metamodel**. The plain definition is the literal one: *a model for making models.* Its structural vocabulary is place, transition, arc and guard, with the marking as state and local rules for how two models fit together, and it is not a model of any particular thing, not a coffee shop and not a token. The pflow ecosystem is where it is tested. You draw a net in a browser editor, or describe it to an assistant connected to pflow.xyz, and simulate it, all from the same JSON-LD model, and pflow-polyglot holds one model to one golden trace in thirty-nine programs across ten languages, twenty of them built and compared by one command ([Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md)). A coffee shop, a token standard, a poker game, a drum machine (beats.bitwrap.io describes its arrangement as a net) and the infrastructure that serves this book (stated by the author, source not public) are the cases we offer that the vocabulary travels, and the Epilogue says how far that evidence goes.

## What This Book Claims, and What It Does Not

A reader who has not met the formalism needs three things from this section, and they are in its first three paragraphs. The claim, which we argue and check only in part, is that gluing two nets along a place they share gives the same net whichever notation for composition describes it. What a machine checks of that claim is narrower than the claim. And the claim covers systems built from parts, not every system. The paragraphs after those three fence the claim for readers who know the mathematics: what is hard to decide about nets, what guards and inhibitor arcs cost, and what composition keeps. Chapters 1 and 4 each state, in their own words, the limits they lean on, so a first read can skip to [The Ecosystem](#the-ecosystem).

The title says *universal*, and the word needs fencing before Chapter 1 uses the formalism for anything. A system built from parts has to be written down in some notation for composition, and several are in use: cospans of sets, string diagrams, ZX-style spiders, operad wiring diagrams, incidence matrices. Each was designed for its own community, and each has its own rules for what "plug these two together" means. The open Petri net — places, transitions, arcs, and a boundary of places left open for gluing — has a presentation in every one of them, and the claim is that each presentation is faithful and that gluing two open nets along a shared place gives the same net in all of them. We call that being a **canonical carrier** for compositional systems: one structure, many faithful presentations, and one meaning of composition across all of them. The claim is about composition. It is not a claim about computation, and not a claim about every kind of system.

The evidence is public, in pflow-native's [composition views](https://github.com/pflow-xyz/pflow-native/tree/main/crates/app/src/compviews), which draw two compositions ten ways, and what a machine checks of it is narrower than the claim. Two implementations of the gluing agree: pflow-native, which composes with pflow-rs, matches every verdict go-pflow recorded for one bundle's links, flattenings and runs. That each notation, composing by its own rules, reaches the same net is not tested, and neither is that a presentation loses nothing; [Appendix E](appendix-e-categorical-foundations.md#the-composition-views-evidence) gives the counts and says exactly what each check reaches.

The scope is systems built from parts: components with state, events that change it, and resources or conditions that two components can share. A queue, a protocol, a recipe, a game, a ledger and a chemical reaction network all fit. A system whose meaning sits in a continuous field, in a learned weight matrix or in unstructured text does not become a Petri net by being drawn as one, and the book makes no claim about those. A language is a different kind of thing from a net, and the scope reaches BeatScript in one respect only: a program is text, its pattern lines compile to nets, and what the book says about nets applies to those. A program as a whole is not a net, the language's own composition has its own implementation, and nothing we read shows it going through pflow's bundle format (Chapter 21). The content IDs the book leans on name documents and not behavior (Chapter 15), and no check here shows that a model describes the system its author meant.

Several limits are worth naming now, because later chapters lean on them.

Ordinary place/transition nets are not Turing-complete. Their reachability problem is decidable (Mayr 1981; Kosaraju 1982), which is a real strength: "can this workflow finish?" has an algorithm. The algorithm is impractical in the worst case, though. Reachability is Ackermann-complete (upper bound Leroux and Schmitz 2019; lower bound Czerwiński and Orlikowski 2021, and independently Leroux 2021), and even coverability is EXPSPACE-complete (Lipton 1976; Rackoff 1978). The tools in this book explore bounded nets of modest size and stop at a configurable state limit (Chapter 1), which is an engineering bound, not a decision procedure for every net.

Extensions buy expressiveness and spend the guarantees. An inhibitor arc tests a place for zero, and inhibitor arcs on just two places are enough to simulate a two-counter machine (Minsky 1967), so nets with inhibitor arcs are in general Turing-complete and their reachability is undecidable (Chapter 4). A guard over typed data, such as `balances[from] >= amount`, is a predicate the incidence matrix cannot see. Both kinds of contextual test also leave the free symmetric monoidal category that makes composition well behaved ([Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries)). The canonical-carrier claim covers place, transition and arc. The guard is the one structural term the token language adds, and the one that steps outside the claim; a model that uses one is checked by exploring states, not read off the structure.

Faithful means faithful to a pair of matrices, not to their difference. The incidence matrix $C$ of Chapter 2 records net change, so a self-loop cancels to zero and two different nets can share a $C$. The presentation that carries a net without loss is the [pair of input and output matrices](ch02-mathematics-of-flow.md#the-input-and-output-matrices) together with the boundary. Gluing along a shared place is the composition the presentations are meant to agree on.

Composition preserves safety and not liveness, and safety only for one kind of composition. Fusing transitions can only restrict what each component can do, so a property of the form "no reachable marking looks like this" survives; go-pflow checks this on one bundle, which is a test, not a proof for every bundle. Gluing along a shared place is weaker, because the other side can add tokens to that place or take them away: a component's conservation law survives when the other side has an invariant that agrees with it on the shared places — the case the Lean theorem `invariant_lift` proves ([`proofs/PflowProofs/InvariantLift.lean`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/proofs/PflowProofs/InvariantLift.lean)) — and not otherwise. "This transition can always fire again" survives neither: [Composition Preserves Safety, Not Liveness](appendix-e-categorical-foundations.md#composition-preserves-safety-not-liveness) in Appendix E glues one netting transition onto a settlement cycle whose every transition is live, and the composite reaches a dead marking.

None of this is new mathematics. The free-category theorem is Meseguer and Montanari's and Sassone's, open nets as cospans are Baez and Master's, and the decidability results are decades old; Appendix E lists the references for each. What this book adds is a working ecosystem in which the same document passes through each of these readings, and the implementations are made to agree by machine, with each chapter saying how far the agreement reaches.

Reading for later; a first read can skip to the next section. Fusing two transitions into a rendezvous, Chapter 4's EventLink, is a second kind of composition besides gluing along a shared place, and it has a string-diagram presentation of its own: the link is a synchronising spider on the transitions' event ports, a special commutative Frobenius algebra. chyp-rs, an unofficial Rust port of part of Aleks Kissinger's [Chyp](https://github.com/akissinger/chyp) string-diagram prover, takes the Frobenius, commutativity and speciality rules as given and checks that the laws which make that presentation well behaved follow from them — two connected sync points fuse into one, their legs are unordered, and fusing three transitions gives the same sync point whichever pair is fused first ([`laws/sync_spiders.chyp`](https://github.com/stackdump/chyp-rs/blob/main/laws/sync_spiders.chyp)). A rendezvous still refines rather than extends, so the safety-not-liveness caveat above applies to it as well.

## The Ecosystem

The projects referenced throughout this book form one ecosystem:

| Project | Purpose | URL |
|---------|---------|-----|
| **go-pflow** | Core Go library: ODE simulation, reachability, process mining | https://github.com/pflow-xyz/go-pflow |
| **pflow.xyz** | Visual browser-based editor for designing nets, and the model format | https://pflow.xyz |
| **pflow.xyz connector** | Tools an assistant calls over the Model Context Protocol, MCP (simulate, invariants, content ID, what-if, composition), each running go-pflow's engines on the net passed in the call | https://pflow.xyz/mcp.html |
| **pflow-polyglot** | One model, five forms, ten languages, one golden trace | https://github.com/stackdump/pflow-polyglot |
| **pflow-rs** | Rust engine: ODE, SSA and SDE solvers, analysis, composition | https://github.com/pflow-xyz/pflow-rs |
| **pflow-native** | Native editor and simulator on pflow-rs, whose composition views the evidence above draws on | https://github.com/pflow-xyz/pflow-native |
| **chyp-rs** | An unofficial Rust port of part of Chyp, with the event-link laws described above | https://github.com/stackdump/chyp-rs |
| **bitwrap** | Music apps for people who want to play: tracks from seeded randomness and music-theory rules, pushed around live like a DJ | https://bitwrap.io |
| **beats.bitwrap.io** | A browser beat sequencer whose arrangement, by its own description, is a net, and where renders are shared under CC BY 4.0 | https://beats.bitwrap.io |
| **BeatScript** | A small, total, deterministic language for writing whole tracks as text; code MIT, programs and docs CC0 | https://beatscript.app, https://github.com/stackdump/beatscript |
| **djrust** | The Rust audio engine under bitwrap and BeatScript; bitwrap.io states that it produces the same samples on each platform | https://github.com/stackdump/djrust |

The editor writes one JSON-LD document, and go-pflow's [`parser.ModelFromJSON`](https://github.com/pflow-xyz/go-pflow/blob/main/parser/model.go) converts it into the metamodel shape that its engines and tools read; that conversion is the one place the two shapes meet ([Chapter 19: The go-pflow Library](ch19-go-pflow-library.md)). The model is the source of truth. sim.pflow.xyz, a hosted service that stored and ran models, has been retired: on 30 November 2026 its address answered with a redirect to pflow.xyz, and the connector above is the live surface ([Chapter 18: From Description to Checked Model](ch18-code-generation.md) keeps the record of what the service did).

## Conventions

- Code examples appear inline for short snippets and in separate files for longer programs; BeatScript programs are quoted as plain text
- Mathematical notation is plain linear algebra without bold type: a marking is $M$ and the initial marking $M_0$, the incidence matrix is $C$, with input and output matrices $C^-$ and $C^+$, and a P-invariant is $y$ (Chapter 2)
- Cross-references link between chapters: "the coffee shop model (Chapter 5)" or "mass-action kinetics (Chapter 3)"
- Content IDs are written as the tools print them; a pflow model's and a BeatScript program's CID begin alike (Chapter 15)
- Go code uses the `go-pflow` library API (`github.com/pflow-xyz/go-pflow`; the chapters that ran it name the version or commit, v0.23.1, v0.36.0, commit 2a9a0e5 or the main branch on 30 November 2026; the others cite the library without one); JavaScript uses the pflow.xyz browser modules
- JSON-LD models use `@context: "https://pflow.xyz/schema"`; the one example that borrows schema.org terms (Cross-Vocabulary References, in Chapter 16) resolves them through `@vocab`

## Acknowledgments

This book grew from blog posts, documentation, and working code written over two years. The pflow ecosystem is open source, and the ideas draw on sixty years of Petri net theory — from Carl Adam Petri's 1962 dissertation through the process mining work of Wil van der Aalst and the categorical semantics of Meseguer, Montanari and Sassone. The event-link laws above are checked with chyp-rs, an unofficial port of part of Aleks Kissinger's Chyp, from the Frobenius rules taken as given, and Chapter 21 reads BeatScript's sections through Hudak's algebra of music.

## License

To the extent possible under law, the author has dedicated this book to the public domain under the [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) dedication. You may copy, modify, translate, redistribute and build on it for any purpose, with no permission and no attribution required. The Go code that builds the book and the site is separate and is released under the MIT license; see the repository.

The projects the book describes are licensed in their own repositories, and we report their terms without granting them. BeatScript's code is MIT, and its programs and documentation are CC0, as are the programs stored on beatscript.app by default. That does not reach bitwrap.io's DJ sets, which it states are CC BY 4.0, or the renders that beats.bitwrap.io shares, which it licenses CC BY 4.0.
