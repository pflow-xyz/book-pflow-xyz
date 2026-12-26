# The go-pflow Library

**Learning objective**: Know what the engine behind pflow.xyz computes and refuses to compute, how separately written nets compose, and how far its higher-level packages reach.

go-pflow is the library the previous chapters' examples run on, and the engine behind pflow.xyz's tools. The header of pflow-xyz's [`cmd/webserver/mcp.go`](https://github.com/pflow-xyz/pflow-xyz/blob/7675452/cmd/webserver/mcp.go) says the tools served at [pflow.xyz/mcp](https://pflow.xyz/mcp.html) run on go-pflow's parser, Tsit5 solver and reachability analyzer, and go-pflow's own README says the library is neither a service nor an MCP server: the tools import it. For a reader of this book the useful questions about an engine like that are what it refuses to answer and how far each answer reaches, more than which package does what.

The snippets below follow the go-pflow source but are not compiled as part of this book; where a test in the repository exercises the same calls, the section links it. We read the library at commit [`2a9a0e5`](https://github.com/pflow-xyz/go-pflow/commit/2a9a0e5) (2026-11-29) and pflow-xyz at `7675452` (2026-11-30), and the links point at those commits. Where a claim rests on something we ran rather than read, the text says so.

## Package Overview

go-pflow is organized into packages that map to different concerns:

| Package | Purpose |
|---------|---------|
| `petri` | Core types, fluent Builder API |
| `solver` | ODE solvers (Tsit5, RK45, implicit), equilibrium detection |
| `stochastic` | Gillespie's SSA, the chemical Langevin SDE, and the continuous `Forecast`; the last two refuse gated nets |
| `stateutil` | State map utilities (Copy, Apply, Merge, Sum, Diff) |
| `reachability` | Discrete state space, deadlock and liveness analysis |
| `verify` | Declared properties, each proved, refuted or unknown, with a method |
| `validation` | Structural validation with located errors and suggested fixes |
| `metamodel` | The engines' input schema; `Bundle` and `Flatten` compose typed subnets |
| `composite` | Tools over a bundle: its flat net, a proof record and its check, a parts catalog |
| `hypothesis` | Move evaluation for game AI |
| `sensitivity` | Parameter sensitivity analysis |
| `cache` | Memoization for repeated simulations |
| `eventlog` | Parse CSV/JSONL event logs |
| `mining` | Process discovery (Alpha, Heuristic), rate learning |
| `monitoring` | Real-time case tracking, SLA alerts |
| `statemachine` | Hierarchical states compiled to Petri nets |
| `workflow` | Task dependencies, resources, SLA tracking |
| `actor` | Actor model with message passing |
| `visualization` | SVG rendering |
| `tokenmodel` | Token model schemas with DSL |

The library has more: parameter fitting (`learn`), the prover and circuit compiler of [Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md), Solidity generation, event sourcing and a saga package. The [README's package table](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/README.md#packages) lists them all.

### Decision Tree

| Problem | Package |
|---------|---------|
| Business workflows | `workflow` |
| Event-driven state machines | `statemachine` |
| Message-passing systems | `actor` |
| Game AI and move evaluation | `hypothesis`, `cache` |
| Parameter optimization | `sensitivity` |
| Process discovery from logs | `mining`, `eventlog` |
| Deadlock and liveness checking | `reachability` |
| Population dynamics (epidemics, ecology) | `petri` + `solver` |
| Properties you can state, with a counterexample if they fail | `verify` |
| Separately written nets that must work together | `metamodel` (`Bundle`), `composite` |
| General state and resource flow | `petri` |

## Two Shapes, One Converter

A model has two JSON shapes in this ecosystem. The editor's is JSON-LD, with places and transitions keyed by id, arcs with `source` and `target`, and a CID as `@id`; it is the wire and identity format of [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md) and [Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md). The stochastic engines and the composition tools read `metamodel.Model`, with arrays of `{id}` objects and arcs that may be of `type` `read` or `inhibitor`, which [Appendix C: Model Format Reference](appendix-c-json-schema.md) documents; the solver, the reachability analyzer and `verify` read a `petri.PetriNet`, as the last section sets out. An editor document reaches the `metamodel.Model` through one converter, `parser.ModelFromJSON`, which according to the README unfolds colours, turns an output-side inhibitor into an explicit read arc and sums a per-colour capacity. The converter builds on `parser.FromJSON`, which reads the same document into a `petri.PetriNet` and is the reader the ODE parity test of Chapter 20 calls directly; `ModelFromJSON` calls it first (`parser/model.go`). Seven golden files pin that reading, and the README says pflow-xyz and pflow-rs replay them; we did not run those replays. So "the tools share one model" is true of the editor's shape and of these two readers, which is how [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md) uses them.

## Building Nets

The fluent builder API ([`petri/builder.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/petri/builder.go)) constructs Petri nets in a single expression:

```go
net := petri.Build().
    Place("A", 10).Place("B", 0).
    Transition("t1").
    Arc("A", "t1", 1).Arc("t1", "B", 1).
    Done()
```

Each method returns the builder, allowing chaining. `Place` takes a name and initial token count. `Transition` takes a name. `Arc` takes source, target, and weight. `Done` returns the `*petri.PetriNet`. The builder also assigns each place and transition a screen position, left to right in the order they are added, which the SVG renderer draws from.

### Chain Helper

For linear sequences — common in workflows — the `Chain` helper eliminates repetitive arc declarations:

```go
net := petri.Build().
    Chain(10, "start", "t1", "middle", "t2", "end").
    Done()
```

This creates places `start` (10 tokens), `middle`, and `end`, transitions `t1` and `t2`, and all connecting arcs, each of weight 1. The first argument is the initial token count for the first place. The element list must alternate place, transition, place and so end on a place; a list of the wrong length is ignored and the builder is returned unchanged.

### Rates

Transition rates are separate from the net structure. The `WithRates` method assigns a default rate to all transitions:

```go
net, rates := petri.Build().
    Place("S", 100).Place("I", 1).Place("R", 0).
    Transition("infect").Transition("recover").
    Arc("S", "infect", 1).Arc("I", "infect", 1).Arc("infect", "I", 2).
    Arc("I", "recover", 1).Arc("recover", "R", 1).
    WithRates(1.0)
```

`WithCustomRates(map[string]float64{"infect": 0.3, "recover": 0.1})` returns the net with a rate map you supply instead. The separation of structure and rates is deliberate — the same net can be simulated with different rate constants for sensitivity analysis or parameter fitting.

### Shortcut Builders

Common model patterns have dedicated builders:

```go
// SIR epidemic model
net, rates := petri.Build().SIR(999, 1, 0).WithRates(1.0)
```

This creates the susceptible-infected-recovered net from the previous snippet — places `S`, `I`, `R`, transitions `infect` and `recover`, the same five arcs — with the specified initial populations and a default rate of 1.0 for both transitions. `TestBuilderSIR` in [`petri/builder_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/petri/builder_test.go) checks the places, transitions and arcs it produces.

## Running Simulations

The solver package implements numerical ODE integration:

```go
prob := solver.NewProblem(net, net.SetState(nil), [2]float64{0, 100}, rates)
sol := solver.Solve(prob, solver.Tsit5(), solver.DefaultOptions())
final := sol.GetFinalState()
```

`NewProblem` takes the net, initial state, time span, and rates. `net.SetState(nil)` returns the net's initial marking as a map; passing a map instead overrides the places it names. `Solve` runs the integration. The result contains the full trajectory — token counts at each time step for every place. The rate law is the one from [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md): a transition's flux is its rate times the product of its input places' token counts, and arc weights scale how much each firing consumes and produces, not the kinetics ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/solver/ode.go)). `Solve` does not check the net for constructs that rate law cannot express; the section on what the engine refuses says where that check lives.

### Solver Methods

| Method | Description |
|--------|-------------|
| `Tsit5()` | Tsitouras 5(4) Runge-Kutta. Default choice. Adaptive stepping, high accuracy. |
| `RK45()` | Dormand-Prince 5(4), the method behind MATLAB's `ode45`. Similar to Tsit5, slightly different error estimation. |
| `ImplicitEuler(prob, opts)`, `TRBDF2(prob, opts)` | For stiff systems where explicit methods require impractically small steps. These are functions that return a solution directly, not a method passed to `Solve`. |
| `SolveImplicit(prob, opts)` | Detects stiffness and chooses between explicit and implicit integration. |

`RK4`, `Euler`, `Heun`, `Midpoint` and `BS32` are also available; [Appendix A: Solver Parameter Reference](appendix-a-solver-reference.md) describes each.

Tsit5 is the library's default: `Solve` and `SolveUntilEquilibrium` fall back to it when passed a nil method, and the `hypothesis` and `sensitivity` packages call it internally. The adaptive step size shrinks where dynamics are fast (early transients) and grows where they are smooth (approaching equilibrium).

### Solver Presets

| Preset | Use Case |
|--------|----------|
| `DefaultOptions()` | General purpose — balanced accuracy and speed |
| `FastOptions()` | Game AI, interactive use — looser tolerances, fewer steps |
| `AccurateOptions()` | Research, publishing — high precision |
| `GameAIOptions()` | Move evaluation — optimized for hypothesis testing |
| `EpidemicOptions()` | SIR/SEIR models — tuned for population dynamics |

Each preset sets the `Options` fields: initial, minimum and maximum step size (`Dt`, `Dtmin`, `Dtmax`), tolerances (`Abstol`, `Reltol`), the iteration cap (`Maxiters`) and whether stepping is `Adaptive`. `solver/ode.go` defines further presets — `StiffOptions`, `WorkflowOptions`, `LongRunOptions`, and `JSParityOptions` for matching the pflow.xyz browser solver — and Appendix A tabulates every preset's values. For most applications, `DefaultOptions()` works. For interactive use where latency matters more than precision, `FastOptions()` trades accuracy for speed; its doc comment estimates a tenfold speedup, which is not benchmarked — `TestFastOptionsSpeed` in [`solver/solver_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/solver/solver_test.go) checks only that it takes fewer steps than `AccurateOptions` on an SIR net.

### Equilibrium Detection

Many models converge to a steady state where token counts stop changing:

```go
finalState, reached := solver.FindEquilibrium(prob)
```

`FindEquilibrium` integrates with Tsit5 and watches the largest absolute derivative across all places. With the default settings it checks every ten accepted steps, starting 0.1 time units into the run, and stops once that maximum has stayed below 10⁻⁶ on five consecutive checks ([`solver/equilibrium.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/solver/equilibrium.go)). `reached` reports whether that happened before the time span ran out; if it did not, `finalState` is the state at the end of the span. Stopping early saves the steps a fixed horizon would spend after the system has settled. `TestFindEquilibrium` in [`solver/solver_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/solver/solver_test.go) runs a single transition moving tokens from `A` to `B`, starting from 50 each, and checks that `A` ends below 5 and that `A + B` stays within 1 of 100. It logs, but does not fail, when `reached` is false, so it tests the final state rather than the stopping rule.

## Reading Results

The solution object provides the full trajectory. Continuing the SIR example:

```go
sol := solver.Solve(prob, solver.Tsit5(), solver.DefaultOptions())

// Final state
final := sol.GetFinalState()
fmt.Println(final["R"])

// Full trajectory
for i, t := range sol.T {
    fmt.Printf("t=%.1f: I=%.1f\n", t, sol.U[i]["I"])
}
```

`sol.T` is the time points. `sol.U[i]` is the state at time `sol.T[i]` — a map from place names to token counts. The time points are not evenly spaced — the adaptive solver places more points where dynamics are fast. Check `sol.Truncated` when comparing many solves: it is set when the solver hit `Maxiters` before the end of the time span, and a truncated solution otherwise looks like a complete one.

## Reachability Analysis

For discrete analysis — where tokens are integers and transitions fire one at a time — the reachability package explores the state space breadth-first ([`reachability/analyzer.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/reachability/analyzer.go)):

```go
analyzer := reachability.NewAnalyzer(net).WithMaxStates(10000)
result := analyzer.Analyze()
```

The result reports, among other fields:

- `Bounded` — false if some place exceeded the token limit (`WithMaxTokens`, default 1,000) during exploration. This is a cut-off, not a proof: a bounded net whose places legitimately hold more than 1,000 tokens also reads as unbounded.
- `HasCycle` — whether the explored state space contains a cycle (the system can return to a previous state); `Cycles` lists the transition sequences.
- `Live` — liveness in the [Glossary](appendix-d-glossary.md)'s sense: from every reachable marking, every transition can eventually fire again. It is reported true only when exploration finished. `QuasiLive` is the weaker property that every transition fires somewhere in the graph; a quasi-live net can still deadlock. `Liveness` holds both as three-valued verdicts (true, false, unknown) and, when one is refuted, a `Witness`: a replayable firing sequence to the dead marking or to the closed region the net cannot leave ([`reachability/liveness.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/reachability/liveness.go)). `TestPhilosophersDeadlockIsNotLive` and `TestLivelockIsDeadlockFreeButNotLive` in [`reachability/liveness_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/reachability/liveness_test.go) check one refutation of each kind.
- `Deadlocks` — terminal states, where no transition is enabled, whose marking is not empty. A terminal state with no tokens left counts as a normal end. This is a heuristic for "stuck, not finished"; `DeadMarkings` lists every terminal state under the standard definition, empty ones included.

This is the discrete counterpart to ODE simulation. Where ODE simulation tracks continuous dynamics ([Chapter 3](ch03-discrete-to-continuous.md)), reachability analysis enumerates discrete states. It is exact when the exploration completes, but the state space can grow exponentially with the size of the net. `WithMaxStates` (10,000 is also the default) caps the exploration; a capped run sets `Truncated`, lists unfired transitions as `PotentiallyDead` rather than dead, and reports `Live` and `QuasiLive` as false. Its `Liveness` verdicts are never true; they read false only when the explored part already refutes them, with a dead marking that was reached or a closed region whose markings were all expanded, and unknown otherwise.

## What the Engine Refuses

go-pflow declines to answer in some places and says how far an answer reaches in others, and both are part of what it computes.

The continuous engines decline gated nets. `stochastic.Forecast` (the mean-field ODE) and `stochastic.SimulateSDE` (the chemical Langevin equation) call `Model.Gating()` before they integrate anything ([`stochastic/stochastic.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/stochastic/stochastic.go), [`stochastic/sde.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/stochastic/sde.go)). A read arc, an inhibitor arc, a capacity that some transition can reach, a guard, or an input arc that gates without scaling the rate puts a model on that list, and the call returns a `Result` with `Diverged` set, an empty `Final` and a `Reason`. It returns no error, so a caller that checks only `err` receives an empty answer. [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) gives the reasoning and the refusal text.

The solver underneath does not decline. We built one transition `t` with rate 1, an arc from `A` (10 tokens), an arc to `C` and an inhibitor arc from `B` (5 tokens), and solved it from t = 0 to 5 with `solver.Solve`. The integrator read the inhibitor as one more input and consumed it: `B` fell to nearly zero, and `A` and `C` ended near 5. The discrete engine on the same net, written as a `metamodel.Model` with a `type: "inhibitor"` arc, fired nothing. The refusal lives in `stochastic`, so a program that calls `solver.Solve` on a gated net gets a smooth curve and no warning. This was a probe we ran once against the commit above, not a test in the repository.

A `stochastic.Result` also says how far it reaches, in two lists the code keeps apart on purpose. `Caveats` name constraints the model states that the run could not enforce, so an empty list is the claim that everything the net says was applied. `Assumptions` name what the method assumes of every model; the discrete engine, for one, draws every duration from an exponential distribution. A method's assumption filed under `Caveats` would stop that list from ever being empty.

## What a Verdict Reaches

`verify` gives every answer a status and a method ([`verify/property.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/verify/property.go)). A property is proved, refuted with a replayable trace, or unknown, and the method says how far a proof generalises. `structural` is linear algebra on the incidence matrix and holds for every initial marking. `exhaustive` is a complete enumeration and holds for the marking analysed. `witness` rests on a finite constructive witness, such as a firing sequence that pumps a place without bound. `partial` means exploration was truncated, so only a refutation is sound. `Report.OK` is true only when every property was proved, so unknown is not a pass, and the default search stops at 20,000 states. We ran a small case against the commit above (a scratch program, not a test in the repository):

```go
net := petri.Build().
    Place("A", 3).Place("B", 0).
    Transition("t1").
    Arc("A", "t1", 1).Arc("t1", "B", 1).
    Done()

report := verify.New(net).Check(
    verify.Property{Kind: verify.KindConserves},
    verify.Property{Kind: verify.KindDeadlockFree},
    verify.Property{Kind: verify.KindLive},
    verify.Property{Kind: verify.KindL4Live},
)
```

| Property | Status | Method | Evidence |
|----------|--------|--------|----------|
| `conserves` | proved | structural | `A + B` is a P-invariant |
| `deadlock-free` | refuted | exhaustive | the trace `t1, t1, t1` reaches a terminal marking with three tokens in `B` |
| `live` | proved | exhaustive | `t1` fires somewhere in the state space |
| `l4-live` | refuted | exhaustive | after that trace `t1` can never fire again |

Two rows are easy to misread. In `verify`, `live` is quasi-liveness, that every transition fires somewhere, and the code's comment warns that it does not imply deadlock-freedom; the textbook property is `l4-live`. And the refuted `deadlock-free` is the heuristic described under Reachability Analysis: the net finished with its tokens in a final place, which this check counts as stuck. With `WithMaxStates(2)` the net's four states do not fit, the deadlock and liveness verdicts come back `unknown` with method `partial`, and `OK` is false.

The conversion from a `metamodel.Model` to the net the analyses read is lossy, and the library records the loss ([`metamodel/metapetri`](https://github.com/pflow-xyz/go-pflow/tree/2a9a0e5/metamodel/metapetri)). Nothing in go-pflow evaluates a guard while exploring a state space, so `metapetri.Convert` drops it and notes `GUARD_DROPPED` as permissive: the analysed net admits every firing of the model and some the model forbids. `metapetri.Verify` reads those notes against a table with one row per property kind and degrades a verdict to unknown when the direction of the loss breaks its argument. A proof of boundedness or of conservation over a superset still holds for the model. A proof that every transition can fire does not, and neither a proof nor a refutation of deadlock-freedom survives. It only ever weakens a verdict. We ran it on a three-place model with one guarded transition: `bounded` and `conserves` stayed proved, while `live` and `deadlock-free` came back `unknown`, each naming the dropped guard.

None of this reaches whether the net describes the process its author meant. go-pflow's [`docs/MODEL-CORRECTNESS.md`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/docs/MODEL-CORRECTNESS.md) arranges its layers as a ladder of questions and notes that a model can be deadlock-free, bounded and live and still not describe the process it claims to. A verdict from any layer is about the net, consistent and re-runnable; reading it back as a claim about the process stays with a person.

## Composing Nets

The builder makes one net. Larger systems are written as several, each with its own author and its own checks, and `metamodel` has the type for joining them: a `Bundle` holds subnets, the ports on each subnet's boundary and typed links between ports ([`metamodel/compose.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/metamodel/compose.go)). [Chapter 4: The Token Language](ch04-token-language.md) gives the four link kinds and says which net types may take which; this section is about what the engine does with a bundle.

`Bundle.Flatten` ([`metamodel/compose_flatten.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/metamodel/compose_flatten.go)) lowers a bundle to a single `Model`, the shape every engine reads (through `metapetri.Convert` for those that want a `petri.PetriNet`). It validates first. An illegal link, a port on a place its subnet does not export, a token or data link that would fuse a counter with a data cell, and a data link whose observing side moves tokens through the fused place are errors, and each names the link. Then it merges. Every place starts in a class of its own, each token or data link joins two classes, and the flat net has one place per class; transitions merge the same way under event links. A guard link merges nothing. It raises a warning, because it restricts the net it gates, and lowers to a read or inhibitor arc across the boundary or to a conjunct of the gated transition's guard.

Place fusion is the engineering form of gluing along shared places: the composite is the disjoint union of the parts with the linked places identified, and [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md#net-types-as-sub-smcs) says why that is a pushout and what it does to behaviour. Because classes are computed over the whole bundle, the result does not depend on the order in which links or subnets are given. `TestFlattenAssociativity` (described in [Chapter 4](ch04-token-language.md)), `TestWireAssociativity` and `TestFlattenDeterministic` check this on bundles their authors wrote, and we ran the `metamodel` and `composite` test suites at the commit above and they pass. When two fused transitions touch the same place their arc weights add by default, so each component still consumes what it declared.

The `composite` package makes a bundle readable by the rest of the toolbox and checks its glue ([`composite/composite.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/composite/composite.go)). `Net` writes the flattened bundle as an editor-format net, so simulation, reachability, invariants, `verify`, the CID and export read a composite as they read any net; what that format cannot say, a guard or a data place, is refused and named rather than dropped. `Prove` lifts each conservation law a part carries onto the composite and classifies it as preserved (still $y^T C = 0$), extended (the part's share of a larger law) or changed (the composite moves it, and the residual names the transitions that do). It also asks whether the composite is bounded, deadlock-free and quasi-live, each answered proved, refuted with a replayable witness, or unknown when a search did not finish, and it judges each link by taking it out and searching again. `CheckProof` re-checks the resulting record by arithmetic and replay. The package comment says that a record from another implementation checks here and the other way round, and that the tools are ports of pflow-rs's, its reference, with `testdata/composite.json` as their golden. [pflow.xyz/mcp](https://pflow.xyz/mcp.html) serves them as `pflow_bundle_net`, `pflow_bundle_prove`, `pflow_bundle_check_proof` and `pflow_bundle_parts`. We did not run `Prove` on a bundle of our own.

A composition is also a value with a CID ([Chapter 15](ch15-identity-content-ids.md) covers how pflow seals a model). Under the rule in pflow-xyz's [`docs/model-identity.md`](https://github.com/pflow-xyz/pflow-xyz/blob/7675452/docs/model-identity.md) its CID is that of the document as written, which names its parts by CID, so changing a link changes only the composition's CID. Composition refines rather than extends, and [Composition Preserves Safety, Not Liveness](appendix-e-categorical-foundations.md#composition-preserves-safety-not-liveness) in Appendix E says what survives a link.

## Higher-Level Abstractions

The core `petri` package provides the mathematical foundation. Three packages build domain-specific abstractions on top: statecharts, workflows and actors. Each lowers to a net, and they differ in how far down. In all three the net is built from the description, and in none of them is the library's firing rule what runs the system; each subsection says where the Go code takes over.

### State Machines

The `statemachine` package implements hierarchical statecharts that compile to Petri nets:

```go
chart := statemachine.NewChart("traffic_light").
    Region("light").
        State("red").Initial().
        State("green").
        State("yellow").
    EndRegion().
    When("timer").In("light:red").GoTo("light:green").
    When("timer").In("light:green").GoTo("light:yellow").
    When("timer").In("light:yellow").GoTo("light:red").
    Build()

m := statemachine.NewMachine(chart)
m.SendEvent("timer")
m.State("light")  // "green"
```

This is the chart from `TestSimpleStateMachine` in [`statemachine/statemachine_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/statemachine/statemachine_test.go), which asserts that three `timer` events take the light from red to green to yellow and back to red.

The statechart API is familiar to anyone who has used UML state diagrams. `Chart.ToPetriNet` ([`statemachine/builder.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/statemachine/builder.go)) compiles it: each state becomes a place named `region_state`, and each chart transition becomes a net transition with one arc in from its source state and one arc out to its target; an `Increment` action adds an output arc to a counter place outside the region. For a flat region like this one, every transition therefore moves exactly one token within the region, so the region's token count — one, placed on the initial state — is a P-invariant. That follows from the arcs; it is derived here, not computed by a test. `NewMachine` runs on the compiled net's marking but routes events itself: `SendEvent` takes the first transition for the event whose source place is marked and whose guard holds, then clears the source and marks the target. Nested substates use the same one-token pattern, with extra arcs for the parent states.

### Workflows

The `workflow` package models task dependencies with resources and SLA tracking:

```go
wf := workflow.New("order").
    ManualTask("receive", "Receive", 2*time.Minute).
    AutoTask("validate", "Validate", 30*time.Second).
    ManualTask("ship", "Ship", 5*time.Minute).
    From("receive").Then("validate").To("ship").
    Start("receive").End("ship").
    WithSLA(4 * time.Hour).
    Build()

engine := workflow.NewEngine(wf)
engine.StartCase("case-1", nil, workflow.PriorityMedium)
```

Tasks are labelled manual (human-performed) or automatic (system-performed). The engine does not treat the two differently; your code moves each task along with `StartTask` and `CompleteTask` either way. `WithSLA` sets a deadline per case with warning and critical thresholds at 80% and 95% of it ([`workflow/sugar.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/workflow/sugar.go)), and `Engine.CheckSLAs` returns alerts for cases past those thresholds. `NewEngine` compiles the workflow with `Workflow.ToPetriNet`, but it tracks cases and resource pools in its own Go structures ([`workflow/engine.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/workflow/engine.go)). Formal properties are therefore something you check rather than something the engine guarantees: passing `wf.ToPetriNet()` to the reachability analyzer is how you would establish that every started case can complete. `TestInventoryAndWorkflowIntegration` in [`examples/coffeeshop/coffeeshop_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/examples/coffeeshop/coffeeshop_test.go) does pass a compiled order workflow to the analyzer, capped at 100 states, but it checks only that the net is bounded. No test yet checks the completion property.

### Actors

The `actor` package implements the actor model — concurrent entities that communicate via message passing:

```go
system := actor.NewSystem("sys").DefaultBus().
    Actor("worker").
        Handle("task", func(ctx *actor.ActorContext, s *actor.Signal) error {
            ctx.Emit("done", map[string]any{"result": "ok"})
            return nil
        }).
        Done().
    Start()
```

At runtime the actors are goroutines exchanging signals over a bus, and a handler like the one above is an ordinary Go function, not a Petri transition. The Petri-net view is structural. `ActorSystem.ToBundle` ([`actor/subnet.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/actor/subnet.go)), the first of its two emitters, emits one subnet per actor, with an in-port place for each signal type it subscribes to, an out-port for each type its behaviours emit, and a transition per behaviour trigger; links join every emitter of a signal type to every subscriber, which is the bus's fan-out. The bundle is meant for visualization, deployment specs and event-log conformance checking. An actor's behaviour can also carry its own net (`WithNet`), which `SimulateBehavior` integrates with the ODE solver. Analysing the bundle for deadlock does not prove the running system free of it, since the handlers sit outside the net.

### Which of Them Compose

The three differ in a second way, which matters for composition. `Chart.ToMetaSubnet` and `Workflow.ToMetaSubnet` emit a `metamodel.Subnet`, so a chart or a workflow can be a part in a `Bundle`. The chart becomes a WorkflowNet with an in-port for each event and an out-port for each terminal state, and each region's mutual exclusion is emitted as a constraint, so that it stays provable of whatever the chart is composed into ([`statemachine/metasubnet.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/statemachine/metasubnet.go)). The workflow gets `start`, `done` and shared-resource ports, with each resource's conservation law as a constraint ([`workflow/metasubnet.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/workflow/metasubnet.go)), and the `saga` package lowers a saga the same way ([`saga/metasubnet.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/saga/metasubnet.go)).

An actor system has two emitters, and they answer differently. `ActorSystem.ToBundle` emits a bundle of the older `tokenmodel/subnet` package. According to comments in `metamodel/compose.go` and `statemachine/metasubnet.go`, that package composes a model whose arcs all weigh one and which has no inhibitor arcs or constraints, and in it the bus is place fusion: an emitter's out-port place is aliased to a subscriber's in-port place, so a signal is a token parked in a shared slot. `ActorSystem.ToMetaBundle` ([`actor/metabundle.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/actor/metabundle.go)) emits a `metamodel.Bundle`, so an actor system can be a part in the composition tools above, and it writes the bus as event links: an emitter's firing and its subscriber's handler are one fused transition. The file's own comment names the cost. That is a rendezvous, so an emitter cannot outrun its subscribers, which matches a synchronous bus and not a buffered one (for a buffered bus the comment says to put a `metamodel.NewQueue` between them), and a signal with three subscribers becomes a single four-way rendezvous. `TestActorMetaBundleFusesEmitterAndHandler` in [`actor/metabundle_test.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/actor/metabundle_test.go) checks that a two-actor pipeline validates, flattens and fuses the emitter with the handler, and we ran the `actor` package's tests at the commit above, which pass. Neither emitter sees into a handler. Its body is opaque Go code, so a system whose emissions are all dynamic produces a bundle with no links, and a behaviour's guard, which is a Go closure, is flagged unrepresentable in `ToMetaBundle`'s output and over-approximated, which the file's comment says is sound for safety and not for liveness.

### A Language Built the Same Way

BeatScript, the language of [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md), is the first small language built above the net layer in the way this section describes. The description is this book's, not the BeatScript documentation's, which says that pattern lines become Petri nets on the decks and that every other line is a call on a control-language registry ([`docs/BEATSCRIPT.md`](https://github.com/stackdump/beatscript/blob/6753ad8/docs/BEATSCRIPT.md), commit `6753ad8`). Its depth is uneven. A deck's notes are nets that the engine fires, so for them the net is what runs, further down than any of the three packages above. A program's control lines run as timed calls beside those nets, much as an actor's handlers run beside its bundle. A [design note](https://github.com/stackdump/beatscript/blob/6753ad8/docs/design/NETS-ALL-THE-WAY-DOWN.md) proposes compiling them into a net too, and its first phase ([`crates/djlive/src/nets.rs`](https://github.com/stackdump/beatscript/blob/6753ad8/crates/djlive/src/nets.rs)) is on the public `main` branch, used by the offline render and, as far as we found, not by the live runtime. [What Is Built and What Is Designed](ch21-beatscript-language-on-nets.md#what-is-built-and-what-is-designed) tabulates the rest. We read the relevant parts of these files and did not run the language's tests.

## The Rest of the Tour

Four of the other packages are toured where they are used. `sensitivity` is in [Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md), and `eventlog`, `mining` and `monitoring` are in [Chapter 11: Process Mining](ch11-process-mining.md). The rest have no tour elsewhere in this book. [Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md) scores moves by calling `solver.Solve` in a loop, which is the pattern the `hypothesis` package wraps, and [Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md) describes the renderer of pflow-xyz's server, a separate code base from go-pflow's `visualization` package. Four facts about these packages are particular to the library and easy to get wrong. By default the hypothesis evaluator simulates each candidate with Tsit5 and `FastOptions` over t = 0 to 5 and does not run to equilibrium; `WithTimeSpan` and `WithOptions` change both ([`hypothesis/hypothesis.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/hypothesis/hypothesis.go), which calls the pattern the core of game AI and move evaluation). The `cache` package keys its entries by a hash of the state alone ([`cache/cache.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/cache/cache.go)), so one cache is valid for one set of rates. `sensitivity.AnalyzeRates` sets each transition's rate to zero in turn and re-simulates, so its ranking is of removal, not of small changes ([`sensitivity/sensitivity.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/sensitivity/sensitivity.go)). And `visualization.RenderSVG` has no layout step: it draws each place and transition at its stored coordinates ([`visualization/svg.go`](https://github.com/pflow-xyz/go-pflow/blob/2a9a0e5/visualization/svg.go)).

## Which Type Each Package Reads

The shared `*petri.PetriNet` type is what lets the simulation and analysis packages compose: the builder, the miners, and the statechart and workflow compilers produce it, and the solver, the reachability analyzer, `verify`, the evaluators and the renderer consume it. The stochastic engines, `Bundle` and the composite tools read a `metamodel.Model` instead, with `metapetri.Convert` as the bridge to the analysis net and the losses it records. The token-model packages of [Chapter 4: The Token Language](ch04-token-language.md) carry a third representation for the declarative schemas, with a bridge of its own (`tokenmodel/petri` converts to a `petri.PetriNet`). So "one type everywhere" holds for the builder, solver and reachability sections of this chapter, not for the whole library.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [SIR epidemic](https://pflow.xyz/?cid=z4EBG9jEDV8cLrLKtgrikBNHzrR9gdruUvxocdyXrK63SnJ322x)

<!-- /Try it -->
