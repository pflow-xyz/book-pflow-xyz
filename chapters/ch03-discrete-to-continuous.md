# From Discrete to Continuous

**Learning objective**: Convert a net into an ODE system, and learn which constructs the continuous reading cannot express.

The previous chapter gave you a toolkit for analyzing nets: incidence matrices, state equations, P-invariants. All of that works by tracking integer tokens through discrete firing events. This chapter shows what happens when you let go of the integers — when tokens become real-valued concentrations and transitions fire continuously at rates determined by the net's structure. The state equation becomes a differential equation, and the entire apparatus of calculus becomes available.

## Why Discrete Event Simulation Hits Walls

Discrete Petri net simulation is straightforward. Pick an enabled transition. Fire it. Update the marking. Repeat.

For small nets this works fine. But as systems grow, three problems compound.

First, event volume scales with population. A hospital ER with 10 patients might generate 50 events (arrivals, triages, consultations, discharges). The same ER with 10,000 patients generates 500,000 events. Each event must be processed sequentially — check which transitions are enabled, choose one, fire it, update the marking, record the event. The cost scales linearly with the number of tokens moving through the system.

Second, the state space explodes. The reachability set $R(M_0)$ grows combinatorially with the number of tokens and places. If a net's transitions can spread 100 tokens over 10 places in every possible way, there are $\binom{109}{9} \approx 4.3 \times 10^{12}$ reachable markings (a stars-and-bars count, derived by hand rather than enumerated). Enumerating them becomes infeasible long before the model is "large" by real-world standards.

Third, individual identity is usually irrelevant. Discrete simulation tracks which specific token moved where. But for capacity planning, bottleneck analysis, or throughput estimation, you don't care about Patient 47. You care about how many patients are waiting, on average, and how fast the queue drains. Tracking individuals is expensive bookkeeping for information you don't need.

The continuous approach addresses all three. Tokens become real numbers — concentrations, not counts. Transitions fire continuously at rates determined by the current state. The evolution of the system is described by a set of ordinary differential equations (ODEs), one per place, and the cost of solving them depends on the number of places and on how quickly the rates change the marking, not on the number of tokens as such. The qualification matters: with product rate laws, very large token counts can make the system stiff, and [Chapter 5](ch05-resource-modeling.md#time-units-and-a-run-that-fails-quietly) shows a run that fails without saying so.

## Mass-Action Kinetics

The bridge from discrete to continuous comes from chemistry, where it's called **mass-action kinetics**: the rate of a reaction is proportional to the product of the concentrations of its reactants.

Consider a transition $t$ with rate constant $k$ and two input places $p_1$ and $p_2$:

```
[p1] --> t[k] --> [p3]
[p2] --/
```

In the discrete world, $t$ fires when both $p_1$ and $p_2$ have at least one token. In the continuous world, $t$ fires at a **rate** that depends on how many tokens are in its inputs:

$$v(t) = k \cdot M(p_1) \cdot M(p_2)$$

More tokens in the input places means a higher firing rate. Zero tokens in any input place means zero rate — the transition stalls. This is the continuous analog of the enabling condition: instead of a binary enabled/disabled, you get a smooth rate that goes to zero as inputs deplete.

### The General Rate Law

For a transition $t$ with rate constant $k(t)$ and input places $p_1, p_2, \ldots, p_r$, go-pflow's solver uses:

$$v(t, M) = k(t) \cdot \prod_{i=1}^{r} M(p_i)$$

Each input place enters the rate once, to the first power, whatever its arc weight. The weight $w_i$ appears only in the stoichiometry: while $t$ flows at rate $v$, it drains $p_i$ at $w_i \cdot v$ and fills each output place at that arc's weight times $v$. A transition that consumes two tokens of $A$ per firing empties $A$ twice as fast as one that consumes one, but its rate is still linear in $M(A)$. This is the law in go-pflow's [`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go) (`buildVecODEFunction`), which also sets a transition's flux to zero whenever any of its input places is at or below zero.

Textbook chemical mass action differs on this point: it raises each concentration to its stoichiometric coefficient, $M(p_i)^{w_i}$, so a reaction $2A \to B$ is quadratic in $A$. go-pflow does not. The two agree when every input arc has weight 1 and diverge otherwise; "When the Relaxation Doesn't Apply" below returns to what that means when two engines are compared.

### Why This Works

Mass action is the natural rate law when transitions fire at random with probability proportional to the availability of inputs. If a transition needs one token from $p_1$ and one from $p_2$, and tokens are selected at random, the probability of a successful firing scales as $M(p_1) \times M(p_2)$.

Chemistry discovered this in the 19th century. The same logic applies to any system where events happen stochastically and depend on resource availability: customers joining queues, orders consuming inventory, players taking turns.

## The Continuous Relaxation

With mass-action rates defined, we can write the ODE system for any Petri net. Recall the incidence matrix $C$ from [Chapter 2](ch02-mathematics-of-flow.md), where $C[i,j]$ is the net change in place $p_i$ when transition $t_j$ fires. Collect all transition rates into a vector:

$$v(M) = [v(t_1, M), v(t_2, M), \ldots, v(t_m, M)]^T$$

The **continuous state equation** is:

$$\frac{dM}{dt} = C \cdot v(M)$$

This says: the rate of change of the marking is the incidence matrix times the rate vector. Each place's token count changes by the weighted sum of all transition rates affecting it; the weights are the entries of $C$, which is where arc weights enter the continuous model. Tokens flow in from transitions that produce, and flow out to transitions that consume.

### Example: Three-Place Chain

The simplest non-trivial example:

```
[p1] -> t1[k1] -> [p2] -> t2[k2] -> [p3]
```

Incidence matrix and rate vector:

$$C = \begin{bmatrix} -1 & 0 \\ 1 & -1 \\ 0 & 1 \end{bmatrix}, \quad v(M) = \begin{bmatrix} k_1 \cdot M(p_1) \\ k_2 \cdot M(p_2) \end{bmatrix}$$

The ODE system:

$$\frac{dM(p_1)}{dt} = -k_1 \cdot M(p_1)$$

$$\frac{dM(p_2)}{dt} = k_1 \cdot M(p_1) - k_2 \cdot M(p_2)$$

$$\frac{dM(p_3)}{dt} = k_2 \cdot M(p_2)$$

Starting from $M_0 = [10, 0, 0]^T$ with $k_1 = 0.2$ and $k_2 = 0.1$:

![ODE trajectories for the three-place chain](../figures/ch03-ode-trajectories.svg)

Because the system is linear, it has a closed form, which we derived by hand rather than from a solver run:

$$M(p_1, t) = 10\, e^{-0.2t}, \qquad M(p_2, t) = \frac{10\, k_1}{k_2 - k_1}\left(e^{-k_1 t} - e^{-k_2 t}\right) = 20\left(e^{-0.1t} - e^{-0.2t}\right)$$

and $M(p_3, t) = 10 - M(p_1, t) - M(p_2, t)$. Tokens drain from $p_1$ exponentially; $p_2$ fills, peaks at $t = \ln(k_1/k_2)/(k_1 - k_2) = \ln 2 / 0.1 \approx 6.9$ with exactly 5 tokens, then drains into $p_3$, which approaches 10. The figure plots these formulas. go-pflow checks its own solver against the same kind of closed form: `TestConsistencyLinearChain` in [`stochastic/consistency_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/stochastic/consistency_test.go) runs a three-place chain (100 tokens, rates 1 and 0.5) and requires a tight-tolerance ODE solve (`AccurateOptions` with `Dtmax` lowered to 0.01) to stay within 0.1 token of $100e^{-t}$, $200(e^{-t/2} - e^{-t})$ and their complement, and the discrete engine's mean over 400 runs to stay within 1 token.

The conservation law still holds — $M(p_1) + M(p_2) + M(p_3) = 10$ for all time — because $[1, 1, 1] \cdot C = [0, 0]$. Tokens aren't created or destroyed, just redistributed continuously.

### What Changes, What Stays

The continuous relaxation changes the execution model (real-valued tokens, rate-based firing) but preserves the structural properties:

- **Conservation laws** still hold. If $y^T \cdot C = \vec{0}$ in the discrete case, the same identity holds in the continuous case, and the weighted token sum is constant for all time.
- **The incidence matrix** is identical. The structure of the net doesn't change.
- **Boundedness** from P-invariants still applies.

What you gain is speed at scale. The cost of a solve depends on the number of places and transitions and on how quickly the rates make the marking change, not on how many tokens there are to move one at a time; for a linear net like the chain, multiplying the initial marking by 1,000 multiplies the solution by 1,000 without changing its time scales. And the solution gives you a smooth trajectory — the entire evolution of the system, not just a sequence of discrete snapshots.

What you lose is individual identity. Token 47 no longer exists. You have 4.3 tokens in $p_2$ — a concentration, an average, a continuous quantity. For capacity and throughput questions that is usually the trade-off you want; "When the Relaxation Doesn't Apply" below covers the cases where it is not.

## Numerical Integration

Most ODE systems can't be solved analytically. Even the three-place chain above has a closed-form solution only because it's linear. Add a synchronization transition (two inputs) and the system becomes nonlinear — the rate depends on the product of two state variables, and closed forms are generally no longer available.

Instead, we solve numerically: start at the initial marking, compute the derivatives $f(t, M) = C \cdot v(M)$, step forward in time, repeat. The methods differ in how many derivative evaluations a step uses and how fast the error falls as the step shrinks; [Appendix A](appendix-a-solver-reference.md#order-and-error) states the orders and what they cost.

go-pflow's default is **Tsit5**, a 5th-order Runge-Kutta method published by Charalampos Tsitouras in 2011 ([`solver/tsit5.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/tsit5.go) carries the reference and the coefficients). It is adaptive, so you state an error tolerance rather than a timestep and the solver takes large steps where the solution is smooth and small ones where it changes quickly. As an explicit method it needs very small steps when time scales differ by orders of magnitude; for that case go-pflow provides implicit methods in [`solver/implicit.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/implicit.go). [Appendix A: Solver Parameter Reference](appendix-a-solver-reference.md) has the method table, the step-control rule, the option presets and the equilibrium settings.

In code, the three-place chain above:

```go
net, rates := petri.Build().
    Place("p1", 10).Place("p2", 0).Place("p3", 0).
    Transition("t1").Transition("t2").
    Arc("p1", "t1", 1).Arc("t1", "p2", 1).
    Arc("p2", "t2", 1).Arc("t2", "p3", 1).
    WithCustomRates(map[string]float64{"t1": 0.2, "t2": 0.1})

prob := solver.NewProblem(net, net.SetState(nil), [2]float64{0, 50}, rates)
sol := solver.Solve(prob, solver.Tsit5(), solver.DefaultOptions())

final := sol.GetFinalState()
// closed form at t = 50: p1 ≈ 0.0005, p2 ≈ 0.13, p3 ≈ 9.87
```

The builder calls are those in go-pflow's [`petri/builder.go`](https://github.com/pflow-xyz/go-pflow/blob/main/petri/builder.go), and `NewProblem` builds the mass-action derivative from the net's arcs. We ran this snippet unchanged against go-pflow commit `2a9a0e5` (29 November 2026). It printed p1 = 0.00045, p2 = 0.13385 and p3 = 9.8657, which agree with the closed form derived earlier in this chapter (the comment in the code rounds it: $10e^{-10} = 0.00045$ and $20(e^{-5} - e^{-10}) = 0.13385$, both worked by hand). The caller specifies the net, the rates and the time span; the solver chooses the steps.

## Equilibrium Detection

Many systems settle into a steady state where nothing changes anymore. The ODE solver can detect this automatically.

**Equilibrium** means:

$$\frac{dM}{dt} = C \cdot v(M^*) = \vec{0}$$

All derivatives are zero. Tokens still exist, but the flow in equals the flow out at every place. The system has reached a balance.

For the three-place chain, equilibrium is $M^* = [0, 0, 10]^T$, all tokens in $p_3$. The trajectory approaches it as $t \to \infty$ without reaching it: under the product rate law neither input place empties exactly, but both rates decay toward zero. This is a **terminal equilibrium** — the system winds down to a stop.

Other nets reach **dynamic equilibrium** where transitions still fire but the marking doesn't change. A net with a cycle:

```
[p1] -> t1[k1] -> [p2] -> t2[k2] -> [p1]
```

reaches equilibrium when $k_1 \cdot M(p_1) = k_2 \cdot M(p_2)$ — the flow from $p_1$ to $p_2$ equals the flow back. The tokens are still moving, but the concentrations are stable.

### Why Equilibrium Matters

Equilibrium tells you the long-run behavior of the system, and three uses recur. In capacity planning, a hospital ER at equilibrium has stable queue lengths, and those lengths tell you whether you have enough doctors, whether patients wait too long, whether the system is overloaded. For bottleneck identification, tokens accumulate before the slowest transition at equilibrium, so a place with a high equilibrium concentration is a bottleneck: work piles up there because the downstream transition can't keep up. And for optimization, the equilibrium value of an objective function (profit, throughput, win probability) tells you how good a configuration is: change a rate constant, re-solve to equilibrium, compare.

go-pflow can stop a solve once it detects equilibrium rather than integrating to an arbitrary end time, with `solver.SolveUntilEquilibrium` in [`solver/equilibrium.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/equilibrium.go). [Appendix A](appendix-a-solver-reference.md#equilibrium-detection) describes the detector, what it returns and its settings, and [Chapter 5](ch05-resource-modeling.md) uses it on the coffee shop.

## When the Relaxation Doesn't Apply

Everything above rests on one assumption: that a transition's firing rate is a smooth function of the current marking. That assumption is false for four common modeling constructs.

Read arcs, inhibitor arcs, reachable capacities, and guards all depend on a firing instant — a specific moment where the marking is checked against a threshold. Mass action has no such moment. It treats every input as a continuous flow, all the time, so there is no point at which it can ask "is this inhibitor's threshold exceeded right now?" or "did this firing just hit the capacity bound?" go-pflow's `stochastic.Forecast`, the continuous engine in its `stochastic` package, calls `Model.Gating()` ([`metamodel/firing.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/firing.go)) first. `Gating()` names these four, plus three rarer constructs (non-kinetic input arcs, fixed delays, and multi-stage durations that have not been expanded into a chain), and a capacity counts only if some transition can raise its place. When the list is not empty, `Forecast` refuses rather than guess; it refuses a model with rate schedules the same way ([`stochastic/stochastic.go`](https://github.com/pflow-xyz/go-pflow/blob/main/stochastic/stochastic.go)):

```go
result, err := stochastic.Forecast(model, marking, stochastic.Options{})
// Diverged: true
// Reason: this model constrains firing in ways a continuous solution cannot
// express... Use the discrete engine (Simulate).
```

The refusal is deliberate: the ODE has no instant at which to ask the question. It comes back inside the result, with `Diverged` set, an empty `Final` and the `Reason`, and a nil `err`, so a caller that tests only `err` receives an empty answer (we read this in `stochastic.go` on go-pflow's main branch on 30 November 2026, and [Chapter 19](ch19-go-pflow-library.md#what-the-engine-refuses) reports the same). A model with a capacity that the net's own transitions can actually reach needs the discrete engine, `stochastic.Simulate`, which fires one event at a time and can check the bound at the instant it matters. [Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md) shows both sides of this line. The go-pflow coffee shop net built there declares no capacities and no guards, so the relaxation applies to it; the same shop with a declared capacity that its refill can reach is the kind `Forecast` refuses, and `pflow_simulate` answers such a net by running the discrete engine instead (Chapter 5 shows the call). Chapter 5's "A Caveat About the ODE" works through the difference.

The refusal lives in the engines of the `stochastic` package. The lower-level `solver.Solve`, which the chain snippet above calls, does not look at arc kinds: a net with an inhibitor arc is integrated as if that arc were an ordinary input. We checked this against go-pflow commit `2a9a0e5` (29 November 2026). A place `p1` holding 10 tokens feeds `p2` through a transition of rate 0.2, and an inhibitor arc of weight 1 runs from a place `blocker` holding 5 tokens to the same transition. Integrated to $t = 20$ with `Tsit5()` and `DefaultOptions()`, the net ends at $p_1 = 5.0$, $p_2 = 5.0$ and `blocker` $= 0$: the inhibitor's source was drained like a consumed input. Without the arc, the same net ends at $p_1 \approx 0.18$, $p_2 \approx 9.82$ and `blocker` $= 5$. To get the refusal, a gated net has to go through `Forecast` or `SimulateSDE`; handed straight to the solver, it yields numbers and no warning. [Chapter 19](ch19-go-pflow-library.md#what-the-engine-refuses) reports the same behaviour from a second probe, and [Chapter 18](ch18-code-generation.md#refusing-rather-than-guessing) shows the refusal as pflow.xyz's tools return it.

Below the gating constructs, a second and separate question is population size. On an ungated net whose input arcs all have weight 1, the discrete engine's *average* over many runs follows the ODE: exactly when every transition has a single input (the chain), and approximately when a transition multiplies two inputs together, with the gap shrinking as the population grows. go-pflow's [`stochastic/consistency_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/stochastic/consistency_test.go) checks both: the linear chain against its closed form, and an SIR epidemic at 1,000 and 10,000 individuals, where the gap between the discrete mean and the ODE must stay within 5% of the population at 1,000, within 2% at 10,000, and be smaller at the larger size. A thousand customers served one at a time behave like a smooth curve; the discreteness averages out. Three baristas and a milk supply that runs dry five orders into a rush are a different regime. There, the *variance* is the answer you're after — how often does the shop actually run dry, not what it does on average — and the ODE has no ran-dry event to count. The rule of thumb: large populations and you want the average, use the ODE; small counts and you want the distribution of outcomes, or "how often does X happen," run the discrete engine and look at the spread across realizations.

Both the discrete engine and the SDE take a seed, and a zero seed picks a fixed one rather than a random one, so the same model, marking and options replay the same realizations on one machine; the ODE is deterministic and needs none. The spread we read is therefore re-runnable there, not a fresh draw. We do not claim the same realizations across machines: at go-pflow v0.36.0, four tests in the `stochastic` package, among them `TestParityCoffeeshopSeed42` and `TestPortableNormalVectors`, fail on macOS arm64 (`go test ./stochastic/`, Go 1.25.6, which we ran).

An arc weight above 1 gives the two engines different rate laws, not one law computed with different precision. The ODE's mass-action rate multiplies the input place's concentration into the flux once per input arc, no matter the weight — a transition that consumes 20g of beans per firing still contributes $M(\text{beans})$ to the rate, not $M(\text{beans})^{20}$ or any combinatorial term in 20. The discrete engine's propensity, by contrast, uses the full combinatorial count, $k \cdot \prod_p \binom{M(p)}{w_p}$ — the number of distinct ways to draw 20 indistinguishable tokens from however many are on hand, which is the stochastic (Gillespie) form of chemical mass action (the package comment at the top of [`stochastic/stochastic.go`](https://github.com/pflow-xyz/go-pflow/blob/main/stochastic/stochastic.go) states both laws). The two conventions coincide exactly at weight 1, where there's only one way to draw one token, and diverge for any recipe that consumes more than a single unit of an ingredient per firing. Neither is wrong — "what does the concentration do on average" and "how many indistinguishable tokens can I draw" are different questions once more than one token is consumed per firing — but don't expect a weight-20 arc to produce quantitatively matching numbers from both engines, even on a net the ODE doesn't refuse. go-pflow pins this disagreement in a test: on the dimerisation $2A \to B$ with 200 tokens of $A$, `TestConsistencyPreconditionIsHonest` requires the discrete mean and the ODE to differ by more than one token.

A third engine sits between the two. The chemical Langevin equation — a stochastic differential equation built from the same propensities the discrete engine uses, but with continuous state — gives *intrinsic* firing noise: a variance band, cheap enough to sweep like the ODE because its cost does not grow with the population. go-pflow implements it as `stochastic.SimulateSDE` ([`stochastic/sde.go`](https://github.com/pflow-xyz/go-pflow/blob/main/stochastic/sde.go)), and like `Forecast` it refuses a gated net. That is a different thing from layering exogenous volatility, such as geometric Brownian motion, onto chosen "volatile" places on top of the ODE — the right tool for a DeFi price feed or an external demand shock, but noise imposed from outside the model rather than noise the net's own structure produces. Use the SDE path when the population is too large for the discrete engine's per-firing cost to be worth paying, but small enough that the ODE's zero-variance answer would be misleading, and the model has no gating for the ODE to refuse over in the first place.

### Choosing an Engine

| Your model has... | Use |
|---|---|
| a read arc, inhibitor, reached capacity, or guard | the discrete engine; `Forecast` and `SimulateSDE` refuse such a net, and the low-level solver does not warn |
| large populations, no gating, you want the average | the ODE |
| small counts, you want the distribution or "how often does X happen" | the discrete engine |
| any input arc with weight > 1 | expect the two engines to disagree quantitatively — decide which rate law your model actually means |
| exogenous continuous uncertainty (price, demand) on top of the ODE | the volatility layer, not the relaxation itself |
| intrinsic firing noise, cheap enough to sweep | the chemical Langevin SDE |

The incidence matrix and every P-invariant carry over to the continuous form unchanged, because the relaxation changes how fast transitions flow and not what a firing does. What does not carry over is whatever $C$ cannot see. Read arcs, inhibitors and guards are the contextual constructs that [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) puts outside the free structure, and a declared capacity is a bound that $C$ does not record either ([Chapter 4: The Token Language](ch04-token-language.md) shows the complementary-place form that does). That is why `Forecast` and `SimulateSDE` refuse nets that use them, and the relaxation fits the nets whose behavior $C$ describes in full. Where it applies, the continuous form is cheaper to simulate at large populations and opens the way to equilibrium analysis, sensitivity analysis and gradient-based optimization.

The remaining chapters use it where it applies. The coffee shop in [Chapter 5](ch05-resource-modeling.md) uses equilibrium analysis for capacity planning, the knapsack problem in [Chapter 8](ch08-optimization.md) reads what a continuous relaxation settles at (35.71 against the integer optimum 38), and the enzyme kinetics in [Chapter 9](ch09-enzyme-kinetics.md) recover classical biochemistry equations directly from the net's structure.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Circuit breaker](https://pflow.xyz/?cid=z4EBG9jBUJuK3JKicWuChjYLcw1LTYcVAiiLBcH4XpuPtxzVSmt): [Contextual arc](https://ontology.pflow.xyz/term/contextual-arc)
> - [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x): [Continuous relaxation](https://ontology.pflow.xyz/term/continuous-relaxation), [Mass-action kinetics](https://ontology.pflow.xyz/term/mass-action-kinetics), [ODE](https://ontology.pflow.xyz/term/ode), [SDE](https://ontology.pflow.xyz/term/sde), [SSA](https://ontology.pflow.xyz/term/ssa)
> - [Traffic light](https://pflow.xyz/?cid=z4EBG9izQLd9Aae1XqPe1ZbemWVsmJEWcBvzY9KCt38qozo1k4b): [Equilibrium](https://ontology.pflow.xyz/term/equilibrium)

<!-- /Try it -->
