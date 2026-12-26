# Process Mining

**Learning objective**: Recover an executable model from an event log, measure how far the log and the model agree, and read the model as a language that the log only samples.

The previous chapters built Petri net models by hand — designing places, transitions, and arcs to capture known rules. But what about systems where the rules aren't written down? Where the actual process diverges from the official procedure? Process mining reverses the direction: instead of building a model and running it, you collect data from a running system and discover the model automatically.

The pipeline runs from event logs, through discovery algorithms that extract Petri net structure and timing analysis that learns transition rates, to predictive monitoring that forecasts how a running case will finish and conformance checking that measures how far the model and the log agree. One idea sits underneath it: the set of traces a net can fire is its language, and a log is a finite sample of some language, so mining goes from a sample back to a net and conformance compares the two. The last section develops it.

## Event Logs: The Raw Material

Most information systems already record events. Hospital admissions systems record when patients register, get triaged, see a doctor, and are discharged. ERP systems record when orders are placed, approved, shipped, and invoiced. The events are already there — process mining extracts structure from them.

An event log has three required fields:

| Field | Example | Purpose |
|-------|---------|---------|
| **Case ID** | P001 | Which process instance |
| **Activity** | Registration | What happened |
| **Timestamp** | 2024-01-15 08:00:00 | When it happened |

The examples are the first row and the traces of the hospital log this chapter uses throughout. Optional fields — resource (who did it), lifecycle (start/complete), cost, outcome — enrich the analysis but aren't required for discovery.

A **trace** is the sequence of activities for a single case. Patient P003's trace in that log is:

```
Registration -> Triage -> Doctor_Consultation -> Prescription -> Discharge
```

Patient P001, who needed lab work:

```
Registration -> Triage -> Doctor_Consultation -> Lab_Test -> Results_Review -> Discharge
```

These are **process variants** — different paths through the same system. How often each variant occurs is itself something the log records; discovery starts by counting variants, and the simplest algorithm keeps only the most frequent one.

### Loading Event Logs

```go
config := eventlog.DefaultCSVConfig()
log, _ := eventlog.ParseCSV("hospital.csv", config)

summary := log.Summarize()
// NumCases 4, NumEvents 26, NumActivities 11, NumVariants 4
```

The `eventlog` package handles CSV and JSONL formats with configurable column mappings ([`eventlog/csv.go`](https://github.com/pflow-xyz/go-pflow/blob/main/eventlog/csv.go), [`eventlog/jsonl.go`](https://github.com/pflow-xyz/go-pflow/blob/main/eventlog/jsonl.go)). The log used throughout this chapter is go-pflow's [`examples/mining_demo/hospital.csv`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/mining_demo/hospital.csv): four patients, 26 events, eleven distinct activities, and four variants, because no two patients took the same path. The counts in the comment are what `Summarize` printed when we ran it on that CSV on 30 November 2026 (go-pflow's main, with a scratch program of ours and not the demo), and they agree with a count by hand. Four cases are enough to show every step of the pipeline and far too few to trust any number it produces; the chapter uses them only for the first purpose.

## Process Discovery

Given an event log, a discovery algorithm produces a Petri net that explains the observed behavior. Three algorithms illustrate the design space.

### Common-Path Discovery

The simplest approach: find the most frequent trace variant and build a linear Petri net for it.

```
Most frequent variant: Reg -> Triage -> Doctor -> Discharge

Discovered model:
[start] -> Reg -> [p1] -> Triage -> [p2] -> Doctor -> [p3] -> Discharge -> [end]
```

Each activity becomes a transition. Places are inserted between transitions to carry the control flow token. A token in `start` means the case has arrived; a token in `end` means it's complete; a token in `p2` means the patient has been triaged and is waiting for the doctor.

Common-path discovery is fast and always produces a sequential net, but it ignores every other variant. It's useful as a starting point or when the process is genuinely linear.

```go
discovery, _ := mining.Discover(log, "common-path")
net := discovery.Net
// discovery.CoveragePercent: share of cases that follow the chosen variant exactly
```

On the hospital log every variant occurs exactly once, so "most frequent" is a four-way tie. [`DiscoverCommonPath`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/discovery.go) breaks it by iterating over a Go map, whose order is randomized, so repeated runs can return different nets; each covers 25% of cases. The net committed as [`discovered_hospital_net.json`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/mining_demo/discovered_hospital_net.json) is patient P003's path, Registration → Triage → Doctor_Consultation → Prescription → Discharge: six places and five transitions. Calling `Discover(log, "common-path")` 200 times in a scratch program, on go-pflow's main as of 30 November 2026, returned four distinct nets, one per variant. This is a step where the pipeline is not re-runnable: the same log can give a different net, and the committed file is a snapshot of one draw.

### The Alpha Algorithm

The Alpha algorithm (van der Aalst, Weijters and Maruster, 2004, *IEEE Transactions on Knowledge and Data Engineering* 16(9)) discovers concurrent structure, not just sequences, by analyzing **ordering relations** between activities.

The algorithm builds a **footprint matrix** from the event log. For every pair of activities (A, B), it classifies their relationship:

| Relation | Symbol | Meaning |
|----------|--------|---------|
| Causality | A → B | B directly follows A somewhere, never the reverse |
| Parallel | A ‖ B | Each directly follows the other somewhere |
| Choice | A # B | Neither directly follows the other |

Given traces:
```
Case 1: A -> B -> D -> E
Case 2: A -> C -> D -> E
```

The footprint matrix reveals: A → B (causal), A → C (causal), B # C (choice — neither directly follows the other), B → D and C → D (both causal), D → E (causal).

From these relations, the Alpha algorithm constructs a Petri net:

```
                +-> B -+
[start] -> A -> [p1]   [p2] -> D -> [p3] -> E -> [end]
                +-> C -+
```

Brackets mark places and bare names transitions, as in the common-path sketch. The place `p1` stands for the pair ({A}, {B, C}), `p2` for ({B, C}, {D}) and `p3` for ({D}, {E}). B and C are alternative paths after A, both converging at D. The algorithm discovers this branching structure automatically — no human specified that B and C are alternatives.

The implementation, [`mining/alpha.go`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/alpha.go), enumerates candidate places (X, Y), where every activity in X is causally followed by every activity in Y and the activities within X, and within Y, are pairwise in choice. It then keeps only the maximal candidates. The footprint is built in [`mining/footprint.go`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/footprint.go), and [`mining/mining_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/mining_test.go) exercises the miner on sequential and parallel logs. The A–E example above is worked by hand; it is not one of those tests. A scratch run of the miner on that two-trace log returns the five places drawn above (`p_A_B_C`, `p_B_C_D` and `p_D_E` in the code, plus `start` and `end`), five transitions and ten arcs.

```go
miner := mining.NewAlphaMiner(log)
net := miner.Mine()
```

The Alpha algorithm has known limitations, listed in the source: it can't handle loops of length 1 or 2, and it's sensitive to noise in the log. For real-world data, the heuristic miner tolerates noise better.

### Heuristic Miner

The heuristic miner (after Weijters and van der Aalst, 2003, *Integrated Computer-Aided Engineering* 10(2)) tolerates noise by scoring each ordered pair of activities from directly-follows counts, instead of treating a single observation as a relation. [`mining/heuristic.go`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/heuristic.go) uses the dependency measure

$$a \Rightarrow b = \frac{|a > b| - |b > a|}{|a > b| + |b > a| + 1}$$

where $|a > b|$ counts how often $b$ directly follows $a$. An edge is kept when its score reaches `DependencyThreshold`, which defaults to 0.5:

```
Observations               Score
A -> B: 100, B -> A: 0     100/101 ≈ 0.99
A -> B: 100, B -> A: 3      97/104 ≈ 0.93
C -> X: 2,   X -> C: 0       2/3   ≈ 0.67
C -> X: 1,   X -> C: 0       1/2   = 0.50
```

A few reversed observations barely dent a strong relation, and that is where the noise tolerance comes from. A rare edge seen in only one direction is another matter: at the default threshold even a single observation scores exactly 0.5 and survives. Filtering the two-observation C → X edge takes a stricter threshold:

```go
opts := mining.DefaultHeuristicOptions()
opts.DependencyThreshold = 0.8 // drops one-way edges seen fewer than four times
res, _ := mining.DiscoverHeuristicWithOptions(log, opts)
```

The scores are computed by hand from the formula, not from a run. A higher threshold gives a cleaner model at the cost of ignoring rare behavior, which may be exactly the behavior you wanted to find.

## Timing Analysis and Rate Learning

Discovery tells us the process structure — which activities exist and how they connect. Timing analysis tells us the dynamics — how long each activity takes and how fast cases flow through the system.

### Extracting Timing Statistics

```go
stats := mining.ExtractTiming(log)

// Per-activity statistics, hospital.csv
meanTriage := stats.GetMeanDuration("Triage") // 1650 seconds (27.5 min)
stdTriage := stats.GetStdDuration("Triage")   // 300 seconds
rateTriage := stats.EstimateRate("Triage")    // 0.000606 /sec
```

[`ExtractTiming`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/timing.go) collects, for each activity, its durations and occurrence count; the methods above turn those into a mean, a sample standard deviation and a rate. It also records inter-arrival times (how frequently new cases appear) and total case durations (end-to-end cycle time). The log has one timestamp per event and no start/complete lifecycle, so an activity's "duration" is the time from its event to the next event in the same case, which includes any wait before the next step. The last event of a case has no successor and contributes no duration. Triage's four observations are 30, 30, 20 and 30 minutes, which give the values in the comments (worked by hand from the CSV).

### From Durations to Rates

The key conversion: $\text{rate} = 1 / \text{mean duration}$. If triage takes an average of 10 minutes, the triage rate is $1/600 = 0.00167$ per second. This assumes exponentially distributed service times — the same memoryless property that mass-action kinetics uses.

For the hospital log (worked by hand from the CSV; the first five rates match the learned rates printed in go-pflow's [`mining/README.md`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/README.md)):

| Activity | Observations | Mean Duration | Estimated Rate |
|----------|--------------|---------------|----------------|
| Registration | 4 | 12.5 min | 0.00133 /sec |
| Triage | 4 | 27.5 min | 0.000606 /sec |
| Doctor_Consultation | 4 | 31.2 min | 0.000533 /sec |
| Lab_Test | 2 | 97.5 min | 0.000171 /sec |
| Results_Review | 3 | 50.0 min | 0.000333 /sec |
| Discharge | 0 | — | 0.1 /sec (default) |

Discharge is the last event of every case, so it has no duration at all, and `EstimateRate` falls back to a default of 0.1 per second: a ten-second mean that comes from the code, not the data. The five activities seen once each (X-Ray, Surgery, Recovery, Prescription, Specialist_Referral) are left out of the table.

Lab_Test has the lowest rate among the activities observed more than once, which makes it the first candidate for the bottleneck. With two observations it is a candidate, not a finding, and Surgery's single 180-minute observation is longer still.

### Learning Rates for Simulation

The learned rates plug directly into the ODE solver (from [`examples/mining_demo/main.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/mining_demo/main.go)):

```go
rates := mining.LearnRatesFromLog(log, net)

initialState := net.SetState(nil)
prob := solver.NewProblem(net, initialState, [2]float64{0, 10000}, rates)
sol := solver.Solve(prob, solver.Tsit5(), solver.DefaultOptions())
```

The simulation now uses rates derived from the log rather than guesses. What it does with them follows from go-pflow's rate law ([Appendix A: Solver Parameter Reference](appendix-a-solver-reference.md)): a transition's flux is its rate times the product of its input places' tokens, each to the first power. Every transition in a common-path net has a single input place, so the net is a cascade of first-order decays. The token's mass lingers longest in the place whose outgoing rate is smallest, and the mass in `end` at time $t$ is the probability that a case with these exponentially distributed step times has finished by $t$. Its mean completion time is therefore the sum of the step means. For the committed Prescription-path net that is 12.5 + 27.5 + 31.2 + 15 minutes plus Discharge's ten seconds, about 86 minutes. The other three variants that can win the tie give about 219 minutes for P001's path through Lab_Test and Results_Review, about 249 for P004's, which adds Specialist_Referral after them, and about 466 for P002's, through X-Ray, Results_Review, Surgery and Recovery. The four figures are derived from the rate law, with the step means summed by a scratch script of ours; no run of the demo printed them.

This closes the loop: **event log → discovered model → learned rates → simulation → prediction**. The same Petri net formalism works for hand-crafted models (Parts I and II) and data-driven models (this chapter).

## Predictive Monitoring

With a learned model, we can forecast how a running case will finish. A patient who has completed registration and triage but not yet seen a doctor — what's their expected remaining time? Will they violate the 4-hour SLA?

### State Estimation

The first step is mapping the patient's event history to a Petri net marking. Each observed activity corresponds to firing a transition:

```go
currentState := monitoring.EstimateCurrentState(activeCase, net)
```

The function replays the event history through the net: start with a token in the `start` place, fire each observed transition in sequence, and the resulting marking represents the patient's current position in the process. If the patient has completed Registration and Triage, the token sits in the place between Triage and Doctor_Consultation.

[`monitoring/predictor.go`](https://github.com/pflow-xyz/go-pflow/blob/main/monitoring/predictor.go) assumes the net has places named `start` and `end`, which the common-path and Alpha miners both produce. The replay is best-effort: an activity the net does not contain is skipped, and a transition that is not enabled is fired anyway, with its input places clamped at zero. A case that has left the model's path therefore shows up as a marking that makes no sense, not as an error.

### Simulation-Based Prediction

From the current state, the ODE solver simulates forward to predict completion:

```go
predictor := monitoring.NewPredictor(net, rates)
pred := predictor.PredictFromState(currentState, currentTime)

remainingTime := pred.PredictedEndTime - pred.CurrentTime
confidence := pred.Confidence
```

The predictor simulates up to 24 hours ahead and reports the first time the token mass in `end` reaches 0.5 as the predicted completion time. On a chain like the one above, that is the median of the remaining-time distribution, not its mean. The confidence is the mass in `end` at the 24-hour horizon: how much of the case the model expects to have finished by then, not a calibrated probability that the prediction is right.

### SLA Violation Detection

Suppose a patient who arrived at 8:00 AM is still in the system at 9:30, 90 minutes in, and the model predicts 180 more minutes because the next step is the lab. The predicted total of 270 minutes exceeds a 4-hour (240-minute) SLA, so the alert fires two and a half hours before the breach would happen. That leaves time to expedite the lab order, assign additional staff, or tell the patient about the wait.

Those figures are illustrative arithmetic, not model output. [`examples/monitoring_demo/main.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/monitoring_demo/main.go) runs the real loop: it learns from three synthetic historical cases, streams three patients against a 4-hour SLA, and raises alerts through `monitoring.Monitor`. Its [README](https://github.com/pflow-xyz/go-pflow/blob/main/examples/monitoring_demo/README.md) shows sample output, which was not re-run for this chapter.

### Next Activity Prediction

Beyond completion time, the model predicts which activity happens next and how likely each option is:

```go
predictions := monitoring.PredictNextActivity(activeCase, predictor)
// []NextActivity{Activity, Probability, ExpectedTime}, one per enabled transition
```

Each enabled transition gets an effective rate, its rate constant times the product of its input places' tokens, and its probability of firing first is its share of the total: the race between exponential clocks. Two consequences follow from the code. On a common-path net only one transition is ever enabled, so the prediction is a single activity with probability 1; branch probabilities need a model with choices, such as the Alpha miner's. And because the rate constants are learned from durations, at a choice the faster activity is predicted to be the likelier one. How often each branch was taken in the log does not enter the calculation.

## What the Hospital Case Does and Does Not Show

[`examples/mining_demo/main.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/mining_demo/main.go) strings the steps above together on `hospital.csv`: parse the log, extract timing, discover a common-path net, learn rates, simulate, and build a predictor. The values in the comments of the snippets above are worked by hand from that file, not taken from a run of the demo.

The four cases in the log took 210, 510, 60 and 240 minutes, a mean of 255. A single common-path net cannot reproduce that spread: it models one path, and its mean completion time is about 86, 219, 249 or 466 minutes, depending on which of the four variants won the tie (derived above). The demo also integrates for only 10,000 seconds, about 167 minutes, which stops short of the mean completion time of three of the four paths. With four cases, the case study shows the pipeline running end to end; it does not validate the numbers.

### What-If Analysis

The learned model enables scenario planning. "What if we add another lab technician?" — double the Lab_Test rate and re-simulate. "What if we add a fast-track for simple cases?" — add a bypass transition from Doctor to Discharge with a guard on case complexity.

Each scenario is a parameter change or a structural change to the same Petri net. A rate change needs no new data. A structural change does: the bypass transition needs a rate, and the log cannot supply one until the bypass exists.

## Conformance Checking

Discovery produces a model. Conformance checking asks: how well does the model match reality?

**Fitness** measures how well the log replays on the model. If the model says A must precede B, but a trace shows B before A, that trace doesn't fit. [`CheckConformance`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/conformance.go) uses token-based replay (the approach of Rozinat and van der Aalst, 2008, *Information Systems* 33(1); the formula below is the one `conformance.go` implements, which we did not check against the paper): it fires each trace's activities in order and counts tokens produced ($p$), consumed ($c$), missing ($m$: needed but absent, plus one for each activity the model lacks) and remaining ($r$: left outside a final place at the end). It reports

$$\text{fitness} = \tfrac{1}{2}\left(1 - \tfrac{m}{c}\right) + \tfrac{1}{2}\left(1 - \tfrac{r}{p}\right).$$

A trace fits when it has no missing and no remaining tokens, and `FittingTraces` counts those separately. A fitness of 1.0 means every trace replays cleanly.

**Precision** measures how much of the model's allowed behavior actually occurs. `CheckPrecision` counts escaping edges, transitions enabled in a replayed state but never taken there, and reports 1 − escaping/enabled. A model that allows everything fits every trace but has low precision, because it is too general to be useful. A model that captures only the observed paths has high precision.

Good models balance both: high fitness (captures real behavior) with high precision (doesn't over-generalize). Adding paths to a model usually raises the first and lowers the second.

Both numbers measure agreement with the log in hand, and that is as far as they reach. A high fitness says the recorded behavior replays; it does not say the recorded behavior is the process anyone intended, and neither number speaks for cases the log never held. go-pflow makes the same cut: conformance is the empirical rung of its correctness ladder, after well-formedness, boundedness and liveness, and its [`docs/MODEL-CORRECTNESS.md`](https://github.com/pflow-xyz/go-pflow/blob/main/docs/MODEL-CORRECTNESS.md) notes that a model can pass those and still not describe the process it claims to.

```go
conf := mining.CheckConformance(log, net)
// committed Prescription-path net vs hospital.csv:
// Fitness ≈ 0.58, FittingTraces 1 of 4
```

Those values are worked by hand from the replay rules in `conformance.go`, not re-run. P003, the variant the net was built from, replays cleanly. The other three are charged one missing token for each activity the net does not contain, find Discharge's input place empty when they rejoin the path, and leave a token stranded mid-net. Summed over the log, $m = 12$, $c = 17$, $r = 3$ and $p = 21$. The non-fitting traces are the variants common-path discarded. A miner that keeps them, Alpha or heuristic, should fit better at some cost in precision; that comparison has not been run on this log.

## Generator and Recognizer: Net and Language

Process mining infers structure from observations. The complementary
move is *executing* a declared structure to produce observations.
Both end at the same artifact — a Petri net — but they travel in opposite
directions.

Take a streaming pipeline of the kind Apache Beam popularised: a chain of
windowed aggregations over a keyed event stream. The `tokenmodel/dataflow`
package lowers such a pipeline to a bundle of Petri net subnets — one per
key, one per (key, window) accumulator, one for the watermark. Feed the
pipeline an event stream and every order becomes a token in the net. The
pipeline is the *generator*.

Mining is the *recognizer*. Give it the execution trace and ask it to
recover the structure that produced it:

```go
log := pipeline.ToEventLog()
res, _ := mining.DiscoverPipeline(log, mining.PipelineDiscoveryOptions{
    IdealEventsPerWindow: 7,
})
// Truth: kind=fixed, size=60, 6 keys. Recovered: kind=fixed, size=50, 6 keys.
```

[`loop_closure_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/coffeeshop/dataflow/loop_closure_test.go)
runs the coffee shop's sample order stream (58 orders over eight hours)
through a pipeline with fixed 60-minute windows, exports the input
history, and hands it to
[`DiscoverPipeline`](https://github.com/pflow-xyz/go-pflow/blob/main/mining/dataflow_discovery.go).
The test asserts that the recovered window kind and key count match the
spec, and that the window size is within a factor of two of 60. The
recovered size is 50. We ran the test with `go test ./examples/coffeeshop/dataflow -run TestLoopClosure_DiscoverPipeline -v` on go-pflow's main as of 30 November 2026,
and it logged `truth: kind=fixed size=60 keys=6` against `recovered: kind=fixed size=50 keys=6`,
the same value go-pflow's mining README prints: the heuristic aims for about
`IdealEventsPerWindow` events per window and then snaps to the nearest
entry in a list of round sizes, which does not include 60. The stream's
timing cannot reveal that 60 was chosen because it is an hour. Nor is the
trigger recovered: `DiscoverPipeline` returns after-watermark, its default,
unless the caller supplies an `EarlyFireRate`.

The two directions differ in kind. The generator is total and
deterministic: a spec fully determines the net. The recognizer is partial
and statistical: a log under-determines the net, which is why there are
algorithms like Alpha and the heuristic miner to choose between
candidates. Both end at a Petri net, and whether it was declared or
induced, it is analysed with the same incidence matrix and simulated with
the same solver. A coffee shop model built by hand ([Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md)) and a hospital process discovered from logs are the same kind of object, and the solver does not know which was hand-crafted and which was mined.

Both directions can be read through one idea. The set of traces a net can fire, from `start` to `end` for the workflow-shaped nets the miners produce, is its *language*. An event log is a finite sample of some language, which is why discovery under-determines its answer: many nets have languages that contain the sample, and Alpha and the heuristic miner differ in which one they pick. Discovery goes from a language, as sampled, to a net. Conformance goes the other way and compares the two. A trace that fits is a firing sequence of the net from `start` to `end`, so fitness grades how nearly the log lies inside the net's language, and precision asks how much of what the net allows the log ever uses, estimated from one-step escapes and not by comparing whole languages.

The generator runs the same correspondence forward, from a declared structure to the traces it produces. The dataflow lowering is also a small instance of composition as gluing: go-pflow's own description is that the per-key, per-window and watermark subnets are "glued through port aliasing in one `subnet.Bundle`", the operation [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md) treats as composition.

BeatScript gives the pair a second instance in which the generator is deterministic, so the recognizer's answer can be checked exactly and not graded. A program renders to audio through a deterministic renderer, and a search over programs scored by re-rendering recovered a program from the audio alone. Whether the recovered program is the same song is then a question for `check` with `same_as` (the same compiled nets) and for the content ID, not for a fitness score. The round-trip document ([`docs/ROUNDTRIP.md`](https://github.com/stackdump/beatscript/blob/main/docs/ROUNDTRIP.md)) records that comparison closing on one fixture, with the recovered text carrying the original's own content ID, and limits its claim to that: the claim is "rung 1 closes", not "round trips work". [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#what-is-built-and-what-is-designed) says what is built.

Any system that writes timestamped events per case can be fed to this pipeline. How far its predictions can be trusted depends on the log: the hospital log here has four cases, enough to show every step and too few to support any of the numbers.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE): [Language of a net](https://ontology.pflow.xyz/term/language-of-a-net)

<!-- /Try it -->
