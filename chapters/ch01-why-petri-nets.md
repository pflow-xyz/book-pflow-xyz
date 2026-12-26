# A Model You Can Check

**Learning objective**: Read a net as places, transitions, arcs and tokens, fire a traffic light by hand, and see how far a check reaches: consistent and re-runnable, not correct.

A system usually gets described three ways at once: in prose, in a diagram on a whiteboard, and in the code that implements it. Only the code runs, and nothing checks it against the other two, so nobody can say whether they agree. This book follows a different path. We write the system down as a model that a machine can execute, drawn by hand or described in plain language to an assistant, and run checks on it, where each check states how far it reaches. What a passing check supports is that the model is consistent with the property tested and that anyone can re-run the test. It does not support the claim that the model is the right one for the system we had in mind.

In pflow you describe the system to an AI assistant that is connected to pflow.xyz ([Chapter 18: From Description to Checked Model](ch18-code-generation.md)), or draw it yourself in the editor ([Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md)). The assistant writes the model, and an engine, not the assistant, computes what the model does; no pflow tool builds a net from words. This chapter teaches the vocabulary that such a model is written in and fires a small net by hand. Chapter 18 does the work of going from a description to a checked model, with real tool calls.

## The Problem with Informal Models

Every software project starts with a model, whether the team knows it or not. Someone draws boxes and arrows on a whiteboard. Someone else writes a state machine in an enum. A third person embeds the workflow directly in if-else chains. All three believe they're describing the same system.

They usually aren't.

Informal models fail in predictable ways:

**Flowcharts can't express concurrency.** A flowchart is a sequence with branches. It handles "do A then B" and "do A or B" well enough. But "do A and B at the same time, then wait for both to finish" requires awkward workarounds — swim lanes, join bars, footnotes — and real systems are concurrent.

**State machines explode.** A state machine with $n$ boolean variables has $2^n$ possible states. A system tracking 10 independent conditions has 1,024 states. Most of those states are meaningless combinations, but the machine doesn't know that. You end up either enumerating impossible states or pretending they can't happen.

**Ad-hoc models can't be analyzed.** When the workflow lives in code — scattered across handlers, middleware, and database triggers — there's no way to ask "can this system deadlock?" or "is this queue bounded?" You find out in production.

The root problem is the same in each case: the model doesn't capture the structure of the system it represents. Concurrency, resources and state are left implicit, and you can't analyze what you haven't modeled. The form of model this book uses, the Petri net, writes all three down.

## A Brief History

In 1962, Carl Adam Petri submitted his doctoral dissertation, *Kommunikation mit Automaten* (Communication with Automata), to the Technical University of Darmstadt. The notation is older than the thesis. Petri and Reisig date the graphics to August 1939, when Petri was thirteen, and say he invented them to describe chemical processes ([Petri and Reisig, Scholarpedia, 2008](https://doi.org/10.4249/scholarpedia.6477)); the dissertation described the algebraic side of the idea for distributed systems.

Petri's insight was simple to state: concurrent systems need a model where multiple things can be true at the same time. State machines force you to enumerate every combination of conditions as a single global state. Petri's nets decompose the state into independent pieces — *places* — each holding its own local truth. The interactions between these pieces are explicit in the structure of the net.

The formalism found its first serious applications in hardware design, where concurrency is unavoidable. By the 1980s they were in wide use for manufacturing systems and communication protocols, and workflow modeling took them up in the 1990s. Business process notations such as BPMN describe their execution in terms of tokens moving through a diagram (the [BPMN 2.0 specification](https://www.omg.org/spec/BPMN/2.0/), OMG 2011, introduces a token for exactly this purpose in its execution semantics), and formal analyses of such diagrams have gone by way of a translation into a Petri net: [Dijkman, Dumas and Ouyang](https://doi.org/10.1016/j.infsof.2008.02.006) (*Information and Software Technology* 50(12), 2008) propose a mapping from BPMN to Petri nets so that existing net tools can analyse the models.

Petri worked at the University of Bonn and then at the GMD (German National Research Centre for Computer Science), refining the theory and advocating for precise models of concurrent systems. He died in 2010. The formalism he created — places, transitions, and the flow of tokens between them — is still the base that colored, timed and stochastic Petri nets extend, and it is the base this book builds on.

## Places, Transitions, Arcs, Tokens

A Petri net has exactly four kinds of things:

**Places** are drawn as circles. A place represents a condition that can be true or false, a resource that can be available or consumed, a state that a piece of the system can be in. Think of a place as a container.

**Tokens** are drawn as dots inside places. Tokens represent the *current state* of the system: which conditions hold, how many resources are available, where entities are in a process. The distribution of tokens across all places is called the **marking** — it's the complete snapshot of an ordinary net at a moment in time (a model with typed data, [Chapter 4](ch04-token-language.md), also holds values outside the marking).

**Transitions** are drawn as rectangles (or bars). A transition represents an event, an action, something that *happens*, such as registering a user or brewing a coffee. A transition changes the state of the system by moving tokens around.

**Arcs** are arrows connecting places to transitions and transitions to places. An arc from a place to a transition means "this transition needs a token from this place." An arc from a transition to a place means "this transition produces a token in this place." Arcs define the flow — who needs what, and who produces what.

That is the whole vocabulary of an ordinary Petri net: four kinds of things. A traffic light, a biochemical pathway, a poker game and a sixteen-step drum pattern are all built from them (BeatScript compiles each step of a pattern line to a place, a transition and two arcs, [Chapter 21](ch21-beatscript-language-on-nets.md#from-text-to-nets)), and so is anything else that decomposes into parts with local state and shared resources, the scope [the Preface](preface.md) sets.

One distinction is worth fixing now, because the rest of the book leans on it. Places, transitions and arcs are **structure** — they are what a model *is*. Tokens are **state** — the marking is what a model is *doing* right now, and it changes on every firing while the structure does not. Structure is what composes: leave some places open as a boundary and two nets can be glued along them, which [Chapter 4: The Token Language](ch04-token-language.md) and [Appendix E](appendix-e-categorical-foundations.md) develop.

The token language of Chapter 4 adds one more structural term, the **guard**, a condition on when a transition may fire. The structure it writes in is then place, transition, arc and guard, and its state is still the marking. The guard is not on the same footing as the other three. The incidence matrix of [Chapter 2: The Mathematics of Flow](ch02-mathematics-of-flow.md) records places, transitions and arcs; a guard is a predicate on the marking that the matrix does not see, so a property that depends on a guard is checked by exploring states rather than by linear algebra, and a guarded net leaves the structure that makes composition well behaved. [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) states exactly where that line falls.

### The Firing Rule

The one rule that makes the whole thing work:

> A transition **fires** when every input place has at least one token. When it fires, it removes one token from each input place and adds one token to each output place.

This single rule gives you sequencing (token moves from A to B), concurrency (two transitions can fire independently if they don't share input places), synchronization (a transition with two input places waits for both), and resource management (a place with $n$ tokens represents $n$ available resources).

### Weighted Arcs

Sometimes a transition needs more than one token from a place, or produces more than one. A number on an arc — its **weight** — specifies how many tokens are consumed or produced. An arc with weight 3 from a place to a transition means "this transition needs 3 tokens from this place to fire." The firing rule generalizes accordingly: a transition is enabled when each input place holds at least its arc's weight, and firing removes that many tokens and adds each output arc's weight to its place. The rule above is the case where every weight is 1; [Chapter 2](ch02-mathematics-of-flow.md) gives the formal version.

## Your First Net: A Traffic Stoplight

A traffic light cycles through three states: green, yellow, red. At any moment, exactly one light is on. Here's the Petri net:

```
    *
   [Green]--> [go_yellow] --> [Yellow]--> [go_red] --> [Red]--> [go_green]
      ^                                                              |
      +--------------------------------------------------------------+
```

![Traffic light Petri net — one token cycles through three places](../figures/ch01-traffic-light.svg)

Three places: `Green`, `Yellow`, `Red`. Three transitions: `go_yellow`, `go_red`, `go_green`. One token, starting in `Green`.

The token's position tells you which light is on. Fire `go_yellow` and the token moves from `Green` to `Yellow`. Fire `go_red` and it moves from `Yellow` to `Red`. Fire `go_green` and it cycles back to `Green`.

The same net is in go-pflow as [`examples/stoplight/petri_net.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/stoplight/petri_net.go), with the token starting in `Red` and the transitions named `RedToGreen`, `GreenToYellow` and `YellowToRed`; its test checks the shape — three places, three transitions, six arcs ([`petri_net_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/stoplight/petri_net_test.go)).

For one light, a state machine would work as well. The net's advantage shows in three properties that follow from its structure:

**Conservation.** Each transition takes one token from one place and puts one token into the next, so no firing changes the sum $M(\text{Green}) + M(\text{Yellow}) + M(\text{Red})$. It starts at 1 and stays at 1: exactly one light is on in every reachable marking. That follows from the arcs alone, with no runtime check. [Chapter 2](ch02-mathematics-of-flow.md) restates the argument in matrix form, as a P-invariant $y$ with $y^T C = 0$ and $y = [1, 1, 1]$.

**Impossible states are unreachable.** A hand-written state machine for this light keeps the color in a variable, and a bug can set it to something outside the three valid values. In the net you can write down a marking with tokens in both `Green` and `Red`, but its token sum is 2, so the conservation law rules it out of every run that starts from the initial marking. The bad state is excluded by a property you can check rather than by a convention you have to keep.

**Composability.** Want to model an intersection? Add a second traffic light net. Connect them with a coordination mechanism — a shared place that ensures one direction is red when the other is green. Each light keeps its internal structure; the coordination is explicit in the arcs between them.

### An Intersection

Two lights need to coordinate. To keep the example small, each light here has only red and green. We add a shared place `Intersection_Free` that acts as a mutual exclusion lock. Written as each transition's inputs and outputs:

```
go_green_A:  Red_A + Intersection_Free  -->  Green_A
go_red_A:    Green_A                    -->  Red_A + Intersection_Free
go_green_B:  Red_B + Intersection_Free  -->  Green_B
go_red_B:    Green_B                    -->  Red_B + Intersection_Free

initial marking:  Red_A = 1, Red_B = 1, Intersection_Free = 1
```

![Intersection mutual exclusion — a shared token prevents both lights from being green](../figures/ch01-intersection.svg)

The token in `Intersection_Free` is consumed when one light turns green and returned when it turns red. Every transition moves that one token between `Intersection_Free` and a `Green` place, so the token count of `Intersection_Free`, `Green_A` and `Green_B` together stays at its initial value of 1, and the two lights are never green together. As with the single light, this is derived from the arcs by hand. The same net, with `idle`/`busy` in place of `Red`/`Green` and `sem` in place of `Intersection_Free`, is the `mutexNet` fixture in go-pflow's [`verify/verify_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/verify/verify_test.go): `TestMutualExclusionProvedStructurally` requires the verifier to prove "at most one of `busy1`, `busy2`" from the semaphore invariant rather than by enumerating states, and `TestMutualExclusionRefutedWithCounterexample` removes the semaphore arcs from one client and requires a replayable firing sequence that makes both busy (the tests are cited, not re-run for this chapter).

This pattern — a shared resource place controlling access — models mutexes, semaphores, limited capacity, and turn-taking. It returns in [Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md) as a pair of turn places that together hold one token.

## Small Models, and Who Writes Them

The models in this book are small, executable, and readable all the way down. A coffee shop with five ingredients and five recipes is ten places and five transitions ([Chapter 5](ch05-resource-modeling.md)). The tutorial Texas Hold'em model of [Chapter 10](ch10-complex-state-machines.md), a simplified five-player table with all four betting rounds, has 18 places and 32 transitions. A Sudoku solver is larger but still finite and fully visible.

Size matters because it is what lets someone other than the author check the model. Its structure is on the page, so we can read the places, transitions and arcs as they stand, and two models compose by connecting shared places. It runs on its own, since tokens flow, so a claim about its behavior can be tested by running it. And the run can be repeated: the same firing sequence from the same marking gives the same markings every time. The one open point, which of several enabled transitions fires, is for the simulator to settle, and [Chapter 2: The Mathematics of Flow](ch02-mathematics-of-flow.md) says how a seeded simulator settles it.

Who writes the model is a separate question from what the model is. We can draw it, a script can generate it, or a large language model can write it from a plain-language description, which is the path [Chapter 18: From Description to Checked Model](ch18-code-generation.md) describes. The language model is one way to produce the net, and the net is what makes its output checkable: an engine computes the checks from the arcs and the marking, so a generated model is a draft that anyone can run and test rather than an answer to be trusted. What those tests cannot say is whether the net describes the process its author had in mind, and that limit holds for a hand-drawn net as much as for a generated one.

A Petri net model lets you answer questions before writing implementation code:

**Reachability**: "Given this initial state, can the system reach that target state?" This tells you whether a workflow is completable, whether a game has a winning move, whether an order can be fulfilled from current inventory.

**Boundedness**: "Does the system stay within limits?" This tells you whether a queue can overflow, whether a resource pool is properly managed, whether your system is closed or leaking.

**Deadlock and liveness**: "Can the system get stuck?" Deadlock-freedom means no reachable marking leaves every transition disabled. Liveness is stronger: every transition can always fire again, from every reachable marking. go-pflow's `pflow verify` checks `deadlock-free` directly and this textbook liveness as `l4-live`, computed from the terminal strongly connected components of the reachability graph. Its property named `live` is the weaker check that every transition fires from some reachable marking, and the code's own comment warns that a proved `live` does not imply deadlock-freedom ([`verify/property.go`](https://github.com/pflow-xyz/go-pflow/blob/main/verify/property.go)).

These are questions about the model's state space, so they can be asked before the implementation exists. They are answered in two different ways. Invariants come from the incidence matrix by linear algebra and hold for any initial marking. Reachability, boundedness and deadlock are decided by exploring the reachable markings ([`reachability/analyzer.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/analyzer.go)), which finishes for a bounded net of modest size and otherwise stops at a configurable state limit (10,000 states by default in the library; the pflow.xyz tools use 2,000, [Chapter 18](ch18-code-generation.md)) and marks the result truncated; an unbounded net is caught instead by a finite witness, a firing sequence that strictly grows the marking (the Karp–Miller criterion; [`reachability/coverability.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/coverability.go)).

Exploring states is a decision procedure only in principle. Reachability for ordinary nets is decidable (Mayr 1981) but Ackermann-complete in the worst case (Czerwiński and Orlikowski 2021, and independently Leroux 2021; [the Preface](preface.md#what-this-book-claims-and-what-it-does-not) lists the rest), so for a net of real size the state limit, not the theory, is what ends the search. Inhibitor arcs, which let a net test a place for zero, make reachability undecidable for general nets ([Chapter 4: The Token Language](ch04-token-language.md)). A guard puts a property out of the matrix's reach as well, though we make no claim here about what it does to decidability.

Each of these answers has a stated reach. An invariant holds in every marking reachable under the arcs as written, from any initial marking. An exploration covers the markings it visited and says when it stopped at the state limit. Neither says that the arcs describe the system we meant. A passing check shows that the model is consistent with the property tested and that anyone can re-run the test, which is a weaker thing than the model being right.

### Models as Specification

Here's the workflow this book advocates:

1. **Sketch the net** — places for states and resources, transitions for events, drawn by hand or drafted by an assistant from a description
2. **Simulate** — run the ODE solver to see if tokens flow the way you expect
3. **Analyze** — check invariants, reachability, boundedness
4. **Generate code** — derive the implementation from the checked model ([Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md) holds one model to implementations in ten languages, one form of which is source generated from it)

The model becomes the specification and the code a derived artifact, regenerated when the model changes. When the two disagree, find out which is wrong. If it is the model, change it first: it is the artifact the code is derived from and the one whose checks anyone can re-run. Whether it says what you meant remains a judgment, and the implementation may be the one telling you that it does not. In most software the code is the model, and the specification, if there is one, drifts out of date.

A model of this kind is also a document, and a document can be hashed: the same document sealed under the same rules gets the same content ID, so two people can confirm they hold the same model before they compare results ([Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md)).

The rest of the book writes models in these terms, from a coffee shop inventory to chemistry, and then reads the same net several other ways: as an event log, as a proof, and as a document with a content ID.

> **Try it live:** Build the traffic light in the browser editor at [pflow.xyz](https://pflow.xyz/) ([Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md)): three places, three transitions, one token in `Green`. The editor fills enabled transitions green; click one to fire it and watch the token move. The page's HTML on 2026-11-30 linked six example models and no empty canvas, and we did not drive the editor, so if the page opens on an example, delete its nodes first.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Bounded queue](https://pflow.xyz/?cid=z4EBG9jEwvL7DqFsavgsvY74VhbVZZsAAo1y7zwC5TrW54f8Jrz): [Bounded](https://ontology.pflow.xyz/term/bounded)
> - [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ): [Arc](https://ontology.pflow.xyz/term/arc)
> - [Lock](https://pflow.xyz/?cid=z4EBG9j8V9c5wScKwgoRKKysF7Ea1TfdV8drjMwHNh344jKWNkj)
> - [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b): [Conservation law](https://ontology.pflow.xyz/term/conservation-law), [Liveness](https://ontology.pflow.xyz/term/liveness)
> - [Two philosophers](https://pflow.xyz/?cid=z4EBG9jCPCvLajA8Wsndp6kksaSNHsNDVfmbPnHoCn4Q5UmFoSf): [Deadlock](https://ontology.pflow.xyz/term/deadlock)
> - [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW): [Token](https://ontology.pflow.xyz/term/token)
> - [WIP-limited stage](https://pflow.xyz/?cid=z4EBG9jAAbsCosB9H8GfF9L17d38eDqXEsYSdB5ocGJS4B5Kkwa): [Place](https://ontology.pflow.xyz/term/place), [Transition](https://ontology.pflow.xyz/term/transition)

<!-- /Try it -->
