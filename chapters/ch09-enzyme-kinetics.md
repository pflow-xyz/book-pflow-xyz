# Biochemistry — Enzyme Kinetics

**Learning objective**: See a reaction written as places and transitions give its rate equations and two conservation laws with no one typing them, and where Michaelis-Menten enters.

The previous chapters applied the continuous semantics of [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) to domains that borrowed it — resource flows, games, puzzles, optimization. This chapter returns to the domain that rate law came from: chemistry. Enzyme kinetics is the study of how enzymes catalyze reactions, and the Michaelis-Menten equation is its central rate law.

Textbooks start from four rate equations, assume the enzyme-substrate complex sits at a quasi-steady state, and do the algebra. A 4-place Petri net with mass-action rates gives you those four rate equations without anyone typing them, and the solver integrates them as they stand, with no steady-state assumption. Michaelis-Menten is still an approximation of that system, and it still comes from the algebra; what the net changes is that the system being approximated is the model itself rather than a hand transcription of it.

## Substrate, Enzyme, Product

An enzyme catalyzes the conversion of substrate to product in three steps:

$$E + S \rightleftharpoons ES \rightarrow E + P$$

1. **Binding**: enzyme and substrate combine to form a complex (rate $k_1$)
2. **Unbinding**: the complex falls apart without producing product (rate $k_{-1}$)
3. **Catalysis**: the complex converts substrate to product, releasing the enzyme (rate $k_{cat}$)

The enzyme is not consumed; it cycles between free and bound states, and that cycle maps directly onto token flow.

## The Petri Net

Four places, three transitions:

| Place | Initial | Role |
|-------|---------|------|
| `substrate` | 100 | Free substrate molecules |
| `enzyme` | 10 | Free enzyme molecules |
| `complex` | 0 | Enzyme-substrate complex |
| `product` | 0 | Converted product |

| Transition | Rate | Arcs |
|------------|------|------|
| `bind` | $k_1 = 0.01$ | substrate + enzyme → complex |
| `unbind` | $k_{-1} = 0.1$ | complex → substrate + enzyme |
| `catalyze` | $k_{cat} = 0.5$ | complex → product + enzyme |

![Enzyme kinetics reaction network, and concentration curves from a fixed-step RK4 run of its four rate equations over 30 seconds](../figures/ch09-enzyme-kinetics.svg)

The curves in the lower half are generated, not drawn: [`examples/ch09-enzyme-kinetics/figure.py`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch09-enzyme-kinetics/figure.py) integrates the four rate equations below with fixed-step RK4 and writes the figure. We checked that integration against the pflow.xyz engine at 31 sample times; the largest difference is 0.004, at t = 1 s, and it is under 0.001 at every later sample.

The arc structure encodes the chemistry directly. `bind` consumes a free enzyme, and both `unbind` and `catalyze` give one back. The enzyme is not an input of `catalyze`; it is a catalyst because every path out of `complex` returns it.

The net is a model with a content ID. Its JSON-LD is [`examples/ch09-enzyme-kinetics/enzyme-s100.jsonld`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch09-enzyme-kinetics/enzyme-s100.jsonld) in the book's repository: the four places and three rates above, and nine arcs, all of weight 1 (pflow.xyz's format keeps four colour slots per place, and this net uses one per place). Its content ID, which we recomputed with the `pflow_cid` tool by the recipe in [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-pflow-seals-a-model), is `z4EBG9jAG3S1vTMQyn5p4QBpXESRvSBJoKMdfe8CJE2yYiMQ9jk`. It is not stored on pflow.xyz, so there is no page for that ID. The public net you can open is the [Enzyme Kinetics example on pflow.xyz](https://pflow.xyz/?cid=z4EBG9j1aMiBny6hgTAKFXfXxTASCD5vT6NVY3opfQx4FfBf42a) (source: [`examples/landing/enzyme-kinetics.jsonld`](https://github.com/pflow-xyz/pflow-xyz/blob/38060b45a64dc8bb23ec778dc9a1ac7c9b4ec70d/examples/landing/enzyme-kinetics.jsonld), pinned to the commit we read; `main` held the same file when we looked). It has the same four places and the same nine weight-1 arcs, but it starts from 50 substrate and stores no rate constants, so its curves are not the ones in this chapter. The file and the stored net both carry an `author` block, and the id on that page, which is also the file's own `@id`, is the CID of the net without the block; sealing the file as it stands, block included, gives `z4EBG9jANVP5ZZDDWzQ3j9Z5CfG3UNYUAma89X7d8TVJiVA3EzW`. We computed both with `pflow_cid`, so a reader who applies the recipe to this file gets the second id and not the one in the link.

### In Code

The same net in go-pflow's builder API ([`petri/builder.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/petri/builder.go), v0.36.0). There is no enzyme example in go-pflow's `examples/`, so this snippet is not a file in the repository. We compiled it against v0.36.0 and, with a call to the solver added (`solver.Tsit5()`, the default options, $t = 30$), ran it; it returns the same final state as the engine readouts under Simulation Readouts (free substrate 26.490, free enzyme 6.802, complex 3.198, product 70.312):

```go
net, rates := petri.Build().
    Place("substrate", 100).
    Place("enzyme", 10).
    Place("complex", 0).
    Place("product", 0).
    Transition("bind").
    Transition("unbind").
    Transition("catalyze").
    Arc("substrate", "bind", 1).
    Arc("enzyme", "bind", 1).
    Arc("bind", "complex", 1).
    Arc("complex", "unbind", 1).
    Arc("unbind", "substrate", 1).
    Arc("unbind", "enzyme", 1).
    Arc("complex", "catalyze", 1).
    Arc("catalyze", "product", 1).
    Arc("catalyze", "enzyme", 1).
    WithCustomRates(map[string]float64{
        "bind":     0.01,
        "unbind":   0.1,
        "catalyze": 0.5,
    })
```

`WithCustomRates` returns the net and the rate map together; `WithRates` takes a single default rate for every transition, which is not what this model needs.

## Mass-Action Kinetics as Native Semantics

With mass-action kinetics, each transition fires at a rate proportional to the product of its input concentrations:

$$v(\text{bind}) = k_1 \cdot [S] \cdot [E]$$
$$v(\text{unbind}) = k_{-1} \cdot [ES]$$
$$v(\text{catalyze}) = k_{cat} \cdot [ES]$$

Every input arc here has weight 1, so go-pflow's first-power rate law and textbook chemical mass action coincide for this net (Chapter 3 explains where they differ). The ODE system follows from the topology as $dM/dt = C \cdot v(M)$, with $C$ the incidence matrix (rows are places, columns are transitions) and $v(M)$ the vector of the three rates:

$$\frac{d[S]}{dt} = -k_1 \cdot [S] \cdot [E] + k_{-1} \cdot [ES]$$

$$\frac{d[E]}{dt} = -k_1 \cdot [S] \cdot [E] + k_{-1} \cdot [ES] + k_{cat} \cdot [ES]$$

$$\frac{d[ES]}{dt} = k_1 \cdot [S] \cdot [E] - k_{-1} \cdot [ES] - k_{cat} \cdot [ES]$$

$$\frac{d[P]}{dt} = k_{cat} \cdot [ES]$$

Nobody writes these equations into the simulation. go-pflow's solver builds each derivative from the arcs ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/solver/ode.go): flux is the rate times the product of the input markings), as Chapter 3 describes.

## Michaelis-Menten as an Approximation

Set $d[ES]/dt \approx 0$ (the quasi-steady-state assumption):

$$k_1 \cdot [S] \cdot [E] = (k_{-1} + k_{cat}) \cdot [ES]$$

Solving for the reaction rate $v = k_{cat} \cdot [ES]$ and using $[E]_{total} = [E] + [ES]$:

$$v = \frac{V_{max} \cdot [S]}{K_m + [S]}$$

where $K_m = (k_{-1} + k_{cat}) / k_1$ and $V_{max} = k_{cat} \cdot [E]_{total}$.

This is the **Michaelis-Menten equation**, and it comes from the algebra, not from the solver. The solver integrates the full four-equation system; Michaelis-Menten approximates it well when $[E]_{total}$ is small against $[S] + K_m$ (at the defaults below, 10 against 160).

The saturation curve itself, rate against initial substrate, comes from a sweep: integrate the net across a range of initial substrate, take the peak of $d[P]/dt$ at each, and compare it with $V_{max} [S] / (K_m + [S])$. We ran that with [`examples/ch09-enzyme-kinetics/sweep.py`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch09-enzyme-kinetics/sweep.py), our own fixed-step RK4, at $[E]_{total} = 10$. The peak falls below the Michaelis-Menten value at every point, as expected when some substrate is already bound by the time the rate peaks, and the shortfall shrinks as substrate grows: the ratio is 0.766 at $[S]_0 = 10$, 0.886 at 50, 0.945 at 100, 0.981 at 200 and 0.999 at 1000. We did not run this sweep on the pflow.xyz engine.

### The Saturation Effect

Why does the rate saturate? The Petri net makes it visible through token flow.

At low substrate, most enzyme tokens are in the `enzyme` place (free). Increasing [S] means more `bind` events, so the rate climbs linearly. But at high substrate, almost all enzyme tokens are tied up in `complex`. Adding more substrate can't speed things up — there's no free enzyme to bind with.

$K_m$ is the substrate concentration at half-maximum rate. With the default parameters, $K_m = (0.1 + 0.5) / 0.01 = 60$. It is often read as binding affinity, but that reading holds only when $k_{cat} \ll k_{-1}$. Here $k_{cat}$ is five times $k_{-1}$, and the dissociation constant $k_{-1} / k_1$ is 10, so most of $K_m = 60$ is turnover rather than loose binding.

$V_{max}$ is the rate with all enzyme bound. With 10 enzyme molecules and $k_{cat} = 0.5$, $V_{max} = 0.5 \times 10 = 5.0$.

Both values are the two formulas above applied to the rate constants. Neither is fitted to a simulated curve.

### Simulation Readouts

The pflow.xyz engine, go-pflow's Tsit5 solver behind the `pflow_simulate` tool, integrates the net above over a 30-second window (`t_end = 30`) and returns free substrate 26.490, free enzyme 6.802, complex 3.198 and product 70.312 at the end. An independent fixed-step RK4 integration of the four equations (`examples/ch09-enzyme-kinetics/rk4.py`, our own code) agrees with the engine at all 31 whole-second samples to within 0.004, and supplies the other readouts:

| Readout | Value | What It Is |
|------------|---------------|---------------|
| Time for free substrate to halve | 17.3 s | First time free substrate falls to half its initial value; about 45 is product by then and about 5 is still bound in the complex |
| Peak reaction rate | 2.95 | Largest $d[P]/dt = k_{cat} [ES]$, reached at about $t = 3.1$ s |
| Final yield | 70.3% | Product as a percentage of initial substrate at $t = 30$ |
| $K_m$ / $V_{max}$ | 60 / 5.0 | Computed from the rate constants, not measured from the run |

The first three come out of the integration; the last row is the two formulas. The two conservation sums of the next section stay constant to within $10^{-12}$ at every one of the RK4 run's 30,001 samples; `rk4.py` prints the largest drifts, 4.3e-14 and 7.7e-13.

The peak can be checked by hand. Since $d[P]/dt = k_{cat} [ES]$ and $[ES]$ can never exceed the 10 enzyme molecules, the peak rate is bounded by $V_{max} = 5$. The Michaelis-Menten approximation gives a closer estimate: at $[S] = 100$ it predicts $5 \times 100 / 160 \approx 3.1$, and free substrate only falls from there. A peak of about 2.95 sits just under that estimate, as expected when some substrate is already tied up in complex by the time the rate peaks. The bound and the estimate are derivations; the 2.95 is from the run.

In the figure, substrate depletes as product accumulates. The complex climbs to about 4.9 within the first second, peaks at 5.91 at about 3.1 s and then falls as substrate runs out, while free enzyme dips from 10 to about 4.1 and recovers.

## Conservation Laws from P-Invariants

The net's structure carries two conservation laws.

**Enzyme conservation:**

$$[E] + [ES] = [E]_{total} = 10$$

Free enzyme plus bound enzyme always equals the initial enzyme count. Nothing in the model states this as a constraint; it follows from the arcs. The enzyme circulates through `enzyme → complex → enzyme` but never leaves the system.

Check via P-invariant: the weight vector $y = [0, 1, 1, 0]$ (for places [substrate, enzyme, complex, product]) satisfies $y^T \cdot C = \vec{0}$:

- `bind` column: $0(-1) + 1(-1) + 1(+1) + 0(0) = 0$
- `unbind` column: $0(+1) + 1(+1) + 1(-1) + 0(0) = 0$
- `catalyze` column: $0(0) + 1(+1) + 1(-1) + 0(+1) = 0$

**Mass conservation:**

$$[S] + [ES] + [P] = [S]_{initial} = 100$$

Substrate is either free, bound in complex, or converted to product. The weight vector is $y = [1, 0, 1, 1]$:

- `bind` column: $1(-1) + 0(-1) + 1(+1) + 1(0) = 0$
- `unbind` column: $1(+1) + 0(+1) + 1(-1) + 1(0) = 0$
- `catalyze` column: $1(0) + 0(+1) + 1(-1) + 1(+1) = 0$

Both checks above are by hand, against the nine arcs. We also ran the `pflow_invariants` tool on the net with content ID `z4EBG9jAG3S1vTMQyn5p4QBpXESRvSBJoKMdfe8CJE2yYiMQ9jk`. It returns the same two laws, $[E] + [ES] = 10$ and $[S] + [ES] + [P] = 100$, written per colour slot and valued at the initial marking, with trivial one-place invariants for the unused colour slots, and it reports the net structurally bounded. Because $y^T C = 0$, the exact ODE gives $d(y^T M)/dt = y^T C \, v(M) = 0$, so both sums are constant along every trajectory. They make a useful test: if $y^T M$ drifts in a simulation, an arc is missing, a weight is wrong, or the solver has a bug. go-pflow's solver tests make that check for small nets (`TestSolveConservation` in [`solver/solver_test.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/solver/solver_test.go)), not for this one.

## Parameter Exploration and Sensitivity

Changing the rate constants explores the model. The values below follow from the formulas, and only the first scenario has been integrated, by the same `sweep.py` as above.

**High enzyme, low substrate** ($E_0=50, S_0=20$): there is plenty of enzyme, so the reaction runs much faster: in the same RK4 run free substrate halves in 1.65 s, against 17.3 s at the defaults. This is also where the Michaelis-Menten constants stop meaning much. With 50 enzyme against $S_0 + K_m = 80$, the quasi-steady-state condition fails, and the formula's $V_{max} = 25$ is unreachable: by the second conservation law, the complex can hold at most the 20 substrate molecules there are, so $d[P]/dt$ never exceeds $0.5 \times 20 = 10$. The integrated peak is lower still, 3.23, against 6.25 from the Michaelis-Menten formula at this substrate.

**Low $k_1$** ($k_1=0.001$): binding becomes the bottleneck. $K_m = (0.1 + 0.5)/0.001 = 600$, six times the default initial substrate.

**High $k_{cat}$** ($k_{cat}=2.0$): the enzyme turns over faster and $V_{max}$ rises to 20, but $K_m$ also rises, to $(0.1 + 2.0)/0.01 = 210$. Faster catalysis empties the complex faster, so more substrate is needed to keep it populated.

**Equal $k_{-1}$ and $k_{cat}$** ($k_{-1}=0.5, k_{cat}=0.5$): a complex is equally likely to unbind or to catalyze, so half the binding events are "wasted" on unbinding. $K_m = (0.5 + 0.5)/0.01 = 100$, higher than the default.

Each scenario is a different set of rate constants on the same net; the structure does not change.

## Beyond Chemistry

The shape — a limited resource cycling between free and occupied, with throughput capped by how much of it there is — resembles processes and cores, callers and agents, jobs and machines. None of those has been built as a net here, and the mapping is looser than swapping labels. A call center has no obvious `unbind` (a caller abandoning mid-service, perhaps), and a context switch is overhead on the core rather than a reversible binding. What should carry over is the enzyme invariant, free plus busy is constant, and the ceiling that comes with it: throughput cannot exceed rate × servers, for the same reason $d[P]/dt$ cannot exceed $k_{cat} \cdot [E]_{total}$. BeatScript's design note on nets all the way down gives a muted strip the same shape: `free + muted = 1`, so a strip is never both muted and free ([Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#nets-all-the-way-down)). There the sum is read off the marking by a test at each tick; it is not yet a structural guarantee.

The enzyme net is a ComputationNet in the sense of [Chapter 4: The Token Language](ch04-token-language.md): continuous quantities, rate-based firing, and conservation laws carried by the arcs. It is small enough to understand completely.
