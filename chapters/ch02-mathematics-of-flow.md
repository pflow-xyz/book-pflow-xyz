# The Mathematics of Flow

**Learning objective**: Read and write the formal notation: firing rules, the incidence matrix and its input/output pair, the state equation and invariants.

[Chapter 1](ch01-why-petri-nets.md) introduced Petri nets informally — circles, bars, arrows, dots. That's enough for intuition, but not enough for analysis. To check that a model can't deadlock or that a resource pool in it never loses a unit, you need precise definitions. This chapter provides them.

The notation looks heavier than it is. Everything here follows from two ideas: a net is a bipartite graph with weights, and a marking is a vector of integers. The rest is matrix arithmetic.

## The Formal Definition

A **Petri net** is a 5-tuple:

$$PN = (P, T, F, W, M_0)$$

Where:

- $P = \{p_1, p_2, \ldots, p_n\}$ is a finite set of **places**
- $T = \{t_1, t_2, \ldots, t_m\}$ is a finite set of **transitions**
- $F \subseteq (P \times T) \cup (T \times P)$ is the **flow relation** — the set of arcs
- $W: F \to \mathbb{N}^+$ is the **arc weight function**
- $M_0: P \to \mathbb{N}$ is the **initial marking**

Two constraints keep things clean: $P \cap T = \emptyset$ (nothing is both a place and a transition) and $P \cup T \neq \emptyset$ (the net isn't empty).

That is the whole definition. Places are where tokens live. Transitions are what moves them. Arcs say who connects to whom. Weights say how many tokens an arc carries. The initial marking says where tokens start.

One convention keeps the formulas short: we read $W(x, y)$ as $0$ whenever $(x, y) \notin F$, so a weight is defined for every pair of a place and a transition even though the arcs are only some of those pairs. The firing rule below uses it that way.

We write a marking $M$, an initial marking $M_0$, the incidence matrix $C$ and a P-invariant $y$, with no bold type. [Appendix E](appendix-e-categorical-foundations.md#petri-nets-as-free-smcs) uses the same letters and writes the net as $(P, T, \text{pre}, \text{post})$, the input and output multisets of each transition, which the matrices below record as columns.

### Presets and Postsets

Every transition has inputs and outputs, written in a compact notation:

- $\bullet t = \{p \in P \mid (p, t) \in F\}$ — the **preset** of $t$ (input places)
- $t\bullet = \{p \in P \mid (t, p) \in F\}$ — the **postset** of $t$ (output places)

The same notation works for places:

- $\bullet p = \{t \in T \mid (t, p) \in F\}$ — transitions that feed into $p$
- $p\bullet = \{t \in T \mid (p, t) \in F\}$ — transitions that $p$ feeds into

The bullet notation reads naturally: $\bullet t$ means "what comes before $t$," and $t\bullet$ means "what comes after $t$."

## Markings and the State Vector

A **marking** $M$ assigns a non-negative integer to each place — how many tokens it holds. Since a net has $n$ places, we can write the marking as a column vector:

$$M = [M(p_1), M(p_2), \ldots, M(p_n)]^T \in \mathbb{N}^n$$

This is the **state vector**. It captures everything about the system's current state. Two markings are equal if and only if every place has the same token count in both. For the nets of this chapter there is no state outside the vector.

The initial marking $M_0$ is the starting state. For the traffic light from [Chapter 1](ch01-why-petri-nets.md):

$$M_0 = \begin{bmatrix} 1 \\ 0 \\ 0 \end{bmatrix} \quad \text{(one token in Green, none in Yellow or Red)}$$

Every marking you can reach by firing transitions is a point in $\mathbb{N}^n$ — non-negative integer coordinates, one per place. The set of all reachable markings, starting from $M_0$, is the **reachability set** $R(M_0)$. For the traffic light, $R(M_0)$ contains exactly three points: the token in Green, the token in Yellow, the token in Red.

## Firing Rules and Reachability

A transition fires by consuming tokens from its input places and producing tokens in its output places. But it can only fire when it has enough tokens to consume. The **enabling condition** is:

$$\text{Transition } t \text{ is enabled at marking } M \iff \forall p \in \bullet t: M(p) \geq W(p, t)$$

Every input place must have at least as many tokens as the arc weight demands. If any input place is short, the transition is blocked.

When an enabled transition $t$ fires, the new marking $M'$ is:

$$M'(p) = M(p) - W(p, t) + W(t, p)$$

For every place $p$: subtract the tokens consumed (arc from $p$ to $t$) and add the tokens produced (arc from $t$ to $p$). If $p$ isn't connected to $t$, both weights are zero and $M'(p) = M(p)$ — unconnected places are unaffected.

### A Worked Example

Consider a simple three-place chain:

```
[p1] -> t1 -> [p2] -> t2 -> [p3]
```

With initial marking $M_0 = [1, 0, 0]^T$ (one token in $p_1$).

**Step 1:** Is $t_1$ enabled? Its only input is $p_1$, and $M_0(p_1) = 1 \geq 1$. Yes. Fire $t_1$:

$$M_1 = [1 - 1, 0 + 1, 0]^T = [0, 1, 0]^T$$

**Step 2:** Is $t_2$ enabled? Its only input is $p_2$, and $M_1(p_2) = 1 \geq 1$. Yes. Fire $t_2$:

$$M_2 = [0, 1 - 1, 0 + 1]^T = [0, 0, 1]^T$$

The token has moved from $p_1$ through $p_2$ to $p_3$. The reachability set is $R(M_0) = \{[1,0,0]^T, [0,1,0]^T, [0,0,1]^T\}$. Three reachable markings, matching intuition — the token can be in exactly one of three places.

### Firing Sequences

A **firing sequence** is an ordered list of transitions: $\sigma = t_1, t_2, \ldots, t_k$. The sequence is **valid** from marking $M$ if each transition is enabled when it's supposed to fire — $t_1$ is enabled at $M$, $t_2$ is enabled at the marking after $t_1$ fires, and so on.

We write $M \xrightarrow{\sigma} M'$ to mean "firing sequence $\sigma$ is valid from $M$ and leads to $M'$." The reachability set is then:

$$R(M_0) = \{M' \mid \exists \sigma: M_0 \xrightarrow{\sigma} M'\}$$

### Nondeterminism

When multiple transitions are enabled simultaneously, either one could fire. The Petri net doesn't prescribe which. This **nondeterminism** is deliberate: it models concurrency, where the order of independent events is unspecified.

In the traffic light, only one transition is ever enabled at a time, so there's no nondeterminism. But in the intersection model from [Chapter 1](ch01-why-petri-nets.md), when the shared token is available, both lights could claim it. The net structure constrains what's possible; it doesn't dictate the schedule.

What the structure does fix is the set of schedules it allows. A firing sequence is also a word: read each transition's name as a letter, and $\sigma = t_1 t_2 \ldots t_k$ is a string over the alphabet $T$. The net accepts exactly the strings that are valid from $M_0$, a set closed under taking prefixes, which we call the language of the net. This is the reading the later chapters return to: [Chapter 4: The Token Language](ch04-token-language.md) gives a net a text form, [Chapter 11: Process Mining](ch11-process-mining.md) moves between event logs, which are collections of such words, and the nets that accept them, and [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md) writes whole programs as text that compile to nets.

A simulator still has to pick one transition among those enabled. go-pflow's stochastic engine takes a seed, and a zero seed picks a fixed one rather than a random one, so the same model, marking and options replay the same run ([Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) returns to this).

## The Incidence Matrix

Computing markings by hand gets tedious. The **incidence matrix** makes it mechanical.

The incidence matrix $C \in \mathbb{Z}^{n \times m}$ has one row per place and one column per transition. Each entry is the *net effect* of firing that transition on that place:

$$C[i, j] = W(t_j, p_i) - W(p_i, t_j)$$

Positive means the transition produces tokens in that place. Negative means it consumes. Zero means no net effect, which includes a self-loop that consumes and produces the same number. Inhibitor and read arcs, which test a place without moving tokens, have no entry in $C$ at all; [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) explains what that costs.

go-pflow builds this matrix in `IncidenceMatrix` ([`reachability/invariants.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/invariants.go)) with the same orientation, rows for places and columns for transitions, sorted by name, and it skips inhibitor arcs for the same reason.

### Building the Matrix

For the three-place chain:

| | $t_1$ | $t_2$ |
|:---:|:---:|:---:|
| $p_1$ | $-1$ | $0$ |
| $p_2$ | $+1$ | $-1$ |
| $p_3$ | $0$ | $+1$ |

Reading column $t_1$: firing $t_1$ removes one token from $p_1$ and adds one to $p_2$. Reading column $t_2$: firing $t_2$ removes one from $p_2$ and adds one to $p_3$. Each column is a change vector — the delta applied to the marking when that transition fires.

### The Input and Output Matrices

The incidence matrix is a difference, and a difference forgets how it was formed. Split it into the two matrices it comes from. The **input matrix** $C^-$ has $C^-[i, j] = W(p_i, t_j)$, the tokens $t_j$ consumes from $p_i$. The **output matrix** $C^+$ has $C^+[i, j] = W(t_j, p_i)$, the tokens it produces into $p_i$. Then $C = C^+ - C^-$. For the chain:

$$C^- = \begin{bmatrix} 1 & 0 \\ 0 & 1 \\ 0 & 0 \end{bmatrix}, \quad C^+ = \begin{bmatrix} 0 & 0 \\ 1 & 0 \\ 0 & 1 \end{bmatrix}, \quad C^+ - C^- = \begin{bmatrix} -1 & 0 \\ 1 & -1 \\ 0 & 1 \end{bmatrix}$$

Column $j$ of $C^-$ is the preset of $t_j$ with multiplicities, and column $j$ of $C^+$ is its postset: the $\text{pre}(t_j)$ and $\text{post}(t_j)$ of Appendix E.

The pair carries the net of this chapter without loss, given the names of the places and transitions and the initial marking: an arc from $p_i$ to $t_j$ exists exactly where $C^-[i, j] > 0$, with that weight, and an arc from $t_j$ to $p_i$ exactly where $C^+[i, j] > 0$. The difference alone does not. Take two nets on places $p, q$, each with one transition $t$. In net A the only arc runs from $t$ to $q$. Net B has that arc too, plus an arc from $p$ to $t$ and one back from $t$ to $p$, a self-loop. Worked by hand, with weights 1,

$$C^-_A = \begin{bmatrix} 0 \\ 0 \end{bmatrix}, \; C^+_A = \begin{bmatrix} 0 \\ 1 \end{bmatrix}, \qquad C^-_B = \begin{bmatrix} 1 \\ 0 \end{bmatrix}, \; C^+_B = \begin{bmatrix} 1 \\ 1 \end{bmatrix}, \qquad C_A = C_B = \begin{bmatrix} 0 \\ 1 \end{bmatrix}.$$

The two nets share a $C$ and behave differently. From $M_0 = [0, 0]^T$ the enabling condition holds vacuously for $t$ in A, which has no input place, so A can fire without end. In B, $M_0(p) = 0 < 1$ keeps $t$ disabled and the marking never leaves $M_0$. The state equation below sees only $C$ and predicts $[0, 1]^T$ after one firing for both nets, which is right for A and, for B, an instance of its caveat that it does not check enabling. Run through go-pflow at commit `2a9a0e5` (29 November 2026), `IncidenceMatrix` returns the same `[[0] [1]]` for both, and a reachability exploration capped at 20 states fills the cap in A and finds a single marking in B.

This is the sense of "faithful" in the [Preface](preface.md#what-this-book-claims-and-what-it-does-not): faithful to the pair, not merely to its difference. The state equation and the P-invariants below use $C$ alone, so their conclusions hold for every net with that $C$. Reachability and deadlock need the firing rule, which reads the pair, and so does composition, which [Appendix E](appendix-e-categorical-foundations.md#petri-nets-as-free-smcs) states on the pair together with a choice of boundary places.

### The State Equation

With the incidence matrix, the firing rule becomes matrix multiplication:

$$M' = M + C \cdot \vec{\sigma}$$

Where $\vec{\sigma} \in \mathbb{N}^m$ is the **firing count vector** — how many times each transition fires. For a single firing of $t_1$, $\vec{\sigma} = [1, 0]^T$:

$$M_1 = \begin{bmatrix} 1 \\ 0 \\ 0 \end{bmatrix} + \begin{bmatrix} -1 & 0 \\ 1 & -1 \\ 0 & 1 \end{bmatrix} \cdot \begin{bmatrix} 1 \\ 0 \end{bmatrix} = \begin{bmatrix} 1 \\ 0 \\ 0 \end{bmatrix} + \begin{bmatrix} -1 \\ 1 \\ 0 \end{bmatrix} = \begin{bmatrix} 0 \\ 1 \\ 0 \end{bmatrix}$$

Fire both transitions once ($\vec{\sigma} = [1, 1]^T$) to go directly from $M_0$ to $M_2$:

$$M_2 = \begin{bmatrix} 1 \\ 0 \\ 0 \end{bmatrix} + \begin{bmatrix} -1 & 0 \\ 1 & -1 \\ 0 & 1 \end{bmatrix} \cdot \begin{bmatrix} 1 \\ 1 \end{bmatrix} = \begin{bmatrix} 1 \\ 0 \\ 0 \end{bmatrix} + \begin{bmatrix} -1 \\ 0 \\ 1 \end{bmatrix} = \begin{bmatrix} 0 \\ 0 \\ 1 \end{bmatrix}$$

The state equation is linear: given any firing count vector, one matrix multiplication gives the resulting marking. The caveat is that it doesn't check enabling. A firing count vector might describe a sequence that isn't valid — some transition might need tokens that aren't there yet. The state equation gives you a necessary condition for reachability, not a sufficient one.

### A Richer Example

Consider a net where a transition has two inputs — the synchronization pattern:

```
[p1] --> t1 --> [p3]
[p2] --/
```

Transition $t_1$ needs a token from both $p_1$ and $p_2$ to fire. The incidence matrix:

| | $t_1$ |
|:---:|:---:|
| $p_1$ | $-1$ |
| $p_2$ | $-1$ |
| $p_3$ | $+1$ |

With $M_0 = [1, 1, 0]^T$, firing $t_1$ gives $M_1 = [0, 0, 1]^T$. With $M_0 = [1, 0, 0]^T$, $t_1$ is not enabled — $p_2$ has no token. The synchronization is enforced by the structure.

## P-Invariants and Conservation Laws

The incidence matrix also shows what *cannot change*, whatever sequence of transitions fires.

A **P-invariant** (place invariant) is a non-zero vector $y \in \mathbb{N}^n$ such that:

$$y^T \cdot C = \vec{0}$$

The vector $y$ assigns a weight to each place such that the weighted sum of tokens is preserved by every transition. If $y$ is a P-invariant, then for any reachable marking $M$:

$$y^T \cdot M = y^T \cdot M_0$$

The proof is one line of the state equation. If $M_0 \xrightarrow{\sigma} M$, then $M = M_0 + C \cdot \vec{\sigma}$, so

$$y^T \cdot M = y^T \cdot M_0 + (y^T \cdot C) \cdot \vec{\sigma} = y^T \cdot M_0 + \vec{0} \cdot \vec{\sigma} = y^T \cdot M_0$$

This is a **conservation law**: whatever fires, in whatever order, the weighted token count stays constant. The argument needs only the state equation, which holds for every valid firing sequence, so the caveat about enabling does not weaken it.

A conservation law read off the arcs is a constraint that cannot be otherwise: no firing sequence of the net can break it, whether or not anyone looks. A runtime assertion that the total is still 1 is a check, and a check can be left out, run late or pointed at the wrong marking. What the law covers is every marking reachable from $M_0$ under the arcs as written. Whether the arcs describe the system we meant is a different question, and no matrix answers it.

### Finding P-Invariants

For the three-place chain, try $y^T = [1, 1, 1]$:

$$y^T \cdot C = [1, 1, 1] \cdot \begin{bmatrix} -1 & 0 \\ 1 & -1 \\ 0 & 1 \end{bmatrix} = [0, 0]$$

It works. The invariant says:

$$M(p_1) + M(p_2) + M(p_3) = M_0(p_1) + M_0(p_2) + M_0(p_3) = 1$$

The total number of tokens is always 1. go-pflow's `TestPInvariantThreePlaces` ([`reachability/farkas_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/farkas_test.go)) builds the same chain with five tokens in the first place, asserts that the only minimal invariant found is `a + b + c == 5`, and checks it on every reachable marking (the test passes at go-pflow commit `2a9a0e5`, 29 November 2026, where we ran it).

[Chapter 1](ch01-why-petri-nets.md) argued informally that the traffic light keeps exactly one token. The same check makes that argument formal. With places Green, Yellow, Red as rows and transitions `go_yellow`, `go_red`, `go_green` as columns, the light's incidence matrix and the all-ones vector give

$$[1, 1, 1] \cdot \begin{bmatrix} -1 & 0 & 1 \\ 1 & -1 & 0 \\ 0 & 1 & -1 \end{bmatrix} = [0, 0, 0]$$

so $M(\text{Green}) + M(\text{Yellow}) + M(\text{Red}) = 1$ in every reachable marking. Each column sums to zero because each transition moves one token from one place to the next.

### What Conservation Laws Tell You

P-invariants answer practical questions:

**"Can tokens leak?"** If $y = [1, 1, \ldots, 1]$ is an invariant, the total token count is constant. The net is closed — nothing is created or destroyed. This is the Petri net equivalent of conservation of mass.

**"Is this resource pool conserved?"** If two places $p_a$ (available) and $p_b$ (busy) satisfy $M(p_a) + M(p_b) = c$ for some constant $c$, then resources are always either available or busy, never duplicated or lost.

**"Is the net bounded?"** If every place appears in at least one P-invariant with a positive coefficient, then no place can accumulate unbounded tokens: $M(p) \leq y^T M_0 / y(p)$ for any invariant $y$ covering $p$. The net is **structurally bounded**, bounded from every initial marking, with the bound depending on $M_0$. The test is sufficient, not necessary; a net can be bounded without a covering invariant. go-pflow implements this test as `StructuralBoundedness` in [`reachability/invariants.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/invariants.go).

### Partial Invariants

Not every net has a P-invariant covering all places. A net with a "source" transition (one that produces tokens from nothing) or a "sink" transition (one that consumes tokens into nothing) breaks total conservation. But subsets of places may still be conserved.

For example, in an open producer-consumer system, $t_{produce}$ has no input place and $t_{consume}$ has no output place:

```
t_produce -> [buffer] -> t_consume
```

The buffer's row of $C$ is $[+1, -1]$, and no non-zero $y \geq 0$ makes $y \cdot [+1, -1] = [0, 0]$, so this net has no P-invariant at all. go-pflow's `TestPInvariantNoneForUnbounded` ([`reachability/farkas_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/farkas_test.go)) checks the producer half of this net and expects an empty result.

Now add a capacity limit by looping a token back to a pool of empty slots, and let $t_{consume}$ also record each delivery:

```
[empty_slots: 5] -> t_produce -> [buffer] -> t_consume -> [empty_slots]
                                                      \-> [delivered]
```

The incidence matrix, with rows empty\_slots, buffer, delivered:

| | $t_{produce}$ | $t_{consume}$ |
|:---:|:---:|:---:|
| empty\_slots | $-1$ | $+1$ |
| buffer | $+1$ | $-1$ |
| delivered | $0$ | $+1$ |

Solving $y^T C = \vec{0}$ by hand: the first column forces $y_{\text{empty}} = y_{\text{buffer}}$, and the second then forces $y_{\text{delivered}} = 0$. So $y = [1, 1, 0]$, and $M(\text{empty\_slots}) + M(\text{buffer}) = 5$ in every reachable marking. The buffer can never exceed 5. The `delivered` place is in no invariant, and it grows by one on every consumption without limit: the conservation law covers part of the net and not the rest.

### In Code

The go-pflow library computes incidence matrices and checks invariants directly. The net below is this chapter's three-place chain with five tokens in the first place, built the way `TestPInvariantThreePlaces` builds it; the calls after it are the analyzer's public methods:

```go
net := petri.Build().
    Place("a", 5).Place("b", 0).Place("c", 0).
    Transition("t1").Transition("t2").
    Arc("a", "t1", 1).Arc("t1", "b", 1).
    Arc("b", "t2", 1).Arc("t2", "c", 1).
    Done()
initial := reachability.Marking{"a": 5, "b": 0, "c": 0}

analyzer := reachability.NewInvariantAnalyzer(net)
matrix, places, transitions := analyzer.IncidenceMatrix()
fmt.Println(places, transitions, matrix)

for _, inv := range analyzer.FindPInvariants(initial) {
    fmt.Println(inv.String()) // the test expects exactly one: "a + b + c == 5"
}

fmt.Println(analyzer.CheckConservation(initial)) // is the all-ones vector an invariant?
```

`IncidenceMatrix` builds $C$ from the net's arcs and sorts places and transitions by name, so for this net it returns rows `a`, `b`, `c` and columns `t1`, `t2`: the table printed earlier in this chapter. We ran this block unchanged against go-pflow commit `2a9a0e5` (29 November 2026) and it printed `[a b c] [t1 t2] [[-1 0] [1 -1] [0 1]]`, then `a + b + c == 5`, then `true`; the four tests named in this chapter (`TestPInvariantThreePlaces`, `TestPInvariantNoneForUnbounded`, `TestEmptyDeadMarkingCounts`, `TestGraphDeadlock`) pass there too. `FindPInvariants` solves $y^T \cdot C = \vec{0}$ for semi-positive $y$ with the Farkas algorithm and returns the minimal-support invariants, each with its constant evaluated at the given marking; every semi-positive invariant is a non-negative combination of these, so an empty result means the net has no conservation law (provided the search did not hit its row limit, which `PInvariantBasis` reports). `CheckConservation` tests only whether the all-ones vector is an invariant, that is, whether the total token count is preserved. All three are in [`reachability/invariants.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/invariants.go); the tests in [`reachability/farkas_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/farkas_test.go) cover weighted invariants, invariants over three places, and the mutual-exclusion net with its three separate laws.

## What the Matrix Decides, and What It Does Not

The 5-tuple, the incidence matrix, the state equation and the P-invariants are the toolkit for structural analysis. From the arcs alone we can write down $C$, rule out markings, find conservation laws and, when invariants cover every place, bound the net. The state equation $M' = M + C \cdot \vec{\sigma}$ rules a marking out when it has no non-negative integer solution $\vec{\sigma}$, though a solution does not prove reachability, and the covering test for boundedness is sufficient, not necessary. These are static results: we reason about the structure without running the net, and they hold for every firing sequence.

Deadlock is different. It depends on which markings are reachable, so it is found by building the reachability graph: a marking is dead when no transition is enabled in it, which is the definition used here, and by that definition the chain's final marking $[0, 0, 1]^T$ is dead. go-pflow's `Analyzer.BuildGraph` ([`reachability/analyzer.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/analyzer.go)) collects every explored marking of that kind in `Result.DeadMarkings`. The separate `Result.Deadlocks` list is a heuristic for "stuck, not finished" that leaves out a marking drained to empty; `TestEmptyDeadMarkingCounts` in [`reachability/liveness_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/liveness_test.go) pins the case where the two disagree, and `TestGraphDeadlock` in [`reachability/reachability_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/reachability/reachability_test.go) checks the heuristic on a net that stalls for want of a second resource token.

That exploration is where discrete nets run into their limit. They track individual tokens and individual firings, and for large systems — thousands of tokens, complex topologies — the reachability set can be enormous. The next chapter trades exactness for scale by letting tokens be real numbers and transitions fire continuously, turning the state equation into a differential equation.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Bounded queue](https://pflow.xyz/?cid=z4EBG9jEwvL7DqFsavgsvY74VhbVZZsAAo1y7zwC5TrW54f8Jrz): [Enabled](https://ontology.pflow.xyz/term/enabled)
> - [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE): [Language of a net](https://ontology.pflow.xyz/term/language-of-a-net)
> - [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ): [Firing rule](https://ontology.pflow.xyz/term/firing-rule), [Incidence matrix](https://ontology.pflow.xyz/term/incidence-matrix), [P-invariant](https://ontology.pflow.xyz/term/p-invariant)
> - [Resource pool](https://pflow.xyz/?cid=z4EBG9j86zmCW6FvhPkqJzLmowthj3bN8QBczwfum272SDWJvCh)
> - [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b): [Conservation law](https://ontology.pflow.xyz/term/conservation-law)
> - [Two philosophers](https://pflow.xyz/?cid=z4EBG9jCPCvLajA8Wsndp6kksaSNHsNDVfmbPnHoCn4Q5UmFoSf): [Reachability graph](https://ontology.pflow.xyz/term/reachability-graph)
> - [Vending machine](https://pflow.xyz/?cid=z4EBG9j7oV6PPveaRnhmytyTyMNYBLX1L64o8r3EzBWKtF1viDW): [Marking](https://ontology.pflow.xyz/term/marking), [Petri net](https://ontology.pflow.xyz/term/petri-net), [State equation](https://ontology.pflow.xyz/term/state-equation)
> - [WIP-limited stage](https://pflow.xyz/?cid=z4EBG9jAAbsCosB9H8GfF9L17d38eDqXEsYSdB5ocGJS4B5Kkwa): [Bipartite graph](https://ontology.pflow.xyz/term/bipartite-graph)

<!-- /Try it -->
