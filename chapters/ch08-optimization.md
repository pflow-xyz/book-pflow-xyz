# Optimization — The Knapsack Problem

**Learning objective**: See why a continuous relaxation of a knapsack net cannot read item values, and what a one-at-a-time exclusion pass, a technique that works on any net, adds.

The previous chapter derived, from go-pflow's generator and solver, that a continuous relaxation of its Sudoku net as built scores every candidate move 0. This chapter applies the same kind of relaxation to a combinatorial optimization problem small enough that the dynamics can be solved by hand, so we can say exactly what the relaxation sees and what it misses.

The 0/1 knapsack problem asks: given items with weights and values, select a subset that maximizes total value within a weight budget. It's NP-hard, though only weakly: with integer weights, dynamic programming over the capacity solves it in time proportional to items times capacity. That program and branch-and-bound, systematic enumeration with pruning, are the standard exact approaches (Kellerer, Pferschy and Pisinger, *Knapsack Problems*, Springer, 2004). The net approach lets items compete for capacity through mass-action dynamics, and repeating the simulation with one item removed at a time shows which removal raises the value the dynamics settle at. The result is consistent and re-runnable, and it is not the optimum.

## The 0/1 Knapsack as a Petri Net

### Problem Definition

Four items with different weights and values, capacity budget of 15:

| Item | Weight | Value | Efficiency (v/w) |
|------|--------|-------|-------------------|
| item0 | 2 | 10 | 5.0 |
| item1 | 4 | 10 | 2.5 |
| item2 | 6 | 12 | 2.0 |
| item3 | 9 | 18 | 2.0 |

These are the values in go-pflow's [`examples/knapsack`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/knapsack/cmd/main.go) (v0.36.0), whose [README](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/knapsack/README.md) records its output; no test pins them. We re-ran them for this edition. The pflow.xyz engine (go-pflow's Tsit5 solver, behind the `pflow_simulate` tool) reproduces the base case (at $t = 100$) and the item2 exclusion (at $t = 100$ and $t = 1000$), and our own fixed-step RK4 reproduces every row of the exclusion table at $t = 10$ and the gaps at $t = 10$ and $t = 100$. Each number also follows from the closed form derived below.

The optimal solution takes items 0, 1, and 3 — total weight 15, total value 38. The example prints that as a constant rather than computing it; it is checked by enumeration under [Comparison with Branch-and-Bound](#comparison-with-branch-and-bound). Item2 and item3 tie on efficiency at 2.0, so the ratio can't choose between them; capacity does.

### Net Structure

The Petri net encodes the knapsack as a dynamic system:

- **Item places**: Each holds 1 token (item available) or 0 (item taken). Under the discrete firing rule this enforces the 0/1 constraint: an item is taken once or not at all. The ODE relaxes it, so an item place can settle anywhere between 0 and 1.
- **Capacity place**: Holds tokens representing available weight budget. Initial marking = 15 (the weight limit).
- **Take transitions**: One per item. Consumes the item token plus capacity tokens equal to the item's weight. Produces tokens into value and weight tracking places.

For item0 (weight 2, value 10), with arc weights in parentheses:

```
item0 ----(1)---> take_item0 ---(10)--> value
                   ^        \
capacity ---(2)----+         `--(2)---> weight
```

`createKnapsackNet` in `main.go` builds these places and arcs. The same net is a public file, [`parity/fixtures/knapsack.jsonld`](https://github.com/pflow-xyz/pflow-xyz/blob/2764bb05c9870f6f25de33a9df7e566ed64f0766/parity/fixtures/knapsack.jsonld) in pflow-xyz's repository, with transitions named `txn0`–`txn3`. Its content ID, which we recomputed with the `pflow_cid` tool by the recipe in [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-pflow-seals-a-model), is `z4EBG9jAJRwz8xUfq4ELvGPvUNfD13DqHERooMvJaqkb8bUHKaQ`. The file's own `@id` is an older identifier that the sealer ignores, and pflow.xyz has no stored page for the ID, so the file is what to fetch.

Taking item0 costs 2 units of capacity, so it is enabled only while $M(\text{item0}) \geq 1$ and $M(\text{capacity}) \geq 2$. All items compete for the same capacity pool, and that competition is encoded in the shared input place, not in any explicit exclusion logic.

## Why Every Item Is Taken Equally

In the basic model, all transitions have rate 1.0. go-pflow's mass-action kinetics are first-order in every input place ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/solver/ode.go)):

$$v(\text{take\_item}_i) = k_i \cdot M(\text{item}_i) \cdot M(\text{capacity})$$

The arc weight $w_i$ scales how much capacity each firing consumes and does not appear as an exponent, as [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) explains.

This makes the dynamics solvable by hand. Let $\tau(t) = \int_0^t M(\text{capacity})\,ds$. Each item place obeys $\dot M(\text{item}_i) = -M(\text{item}_i)\,M(\text{capacity})$, so

$$M(\text{item}_i) = e^{-\tau}$$

— the same curve for every item, whatever its weight or value. Values never enter the dynamics at all; they sit on output arcs into a place nothing reads. All active items are therefore taken in one common fraction $f = 1 - e^{-\tau}$, and the remaining capacity is $15 - W f$, where $W$ is the total weight of the active items. If $W > 15$, capacity runs out at $f = 15/W$ and the net settles at value $15V/W$, with $V$ the total value of the active items. If $W \le 15$, $f \to 1$ and the net eventually collects all of $V$. Every number in the rest of this chapter follows from that formula.

## Continuous Relaxation and Rounding

Running the ODE simulation with uniform rates settles at value 35.71, weight 15.00 and no capacity left. The continuous relaxation takes *fractional* amounts of each item — all at exactly $15/21 = 71.4\%$, as the formula predicts ($W = 21$, $V = 50$, value $15 \cdot 50/21 = 35.71$). The total value is 35.71, compared to the discrete optimum of 38.

The fractional solution looks like the LP (linear programming) relaxation of the knapsack, but it is not one: an LP relaxation is an upper bound on the integer optimum (here the LP value is 38 — items 0 and 1 whole, then 9 units at ratio 2.0), while the ODE settles at 35.71, *below* the integer optimum of 38. Mass-action kinetics spreads consumption across items proportionally; it is a smooth dynamics, not a maximiser, and the gap between 35.71 and 38 means simple rounding won't find the optimum.

## Exclusion Analysis for Sensitivity

**Exclusion analysis** disables each item's transition one at a time (`main.go` sets the item's token and its rate to 0) and re-runs the ODE to $t = 10$. Nothing in it is specific to knapsacks: it is a what-if on any net, removing one transition's ability to fire and comparing what the dynamics settle at.

| Excluded | Final Value | Relative to Baseline |
|----------|-------------|---------------------|
| none | 35.71 | 100.0% |
| item0 | 31.58 | 88.4% |
| item1 | 35.29 | 98.8% |
| item2 | 37.75 | 105.7% |
| item3 | 32.00 | 89.6% |

Three of the four items behave as expected — excluding them reduces the total value. But item2 is anomalous: **excluding it *increases* the value from 35.71 to 37.75**.

The formula explains the whole table. While the active items overweigh the capacity, the value is $15V/W$ — capacity times the aggregate value density of the active set. Excluding item0 costs the most because it is the densest item: $V/W$ falls from $50/21 = 2.38$ to $40/19 = 2.11$, giving 31.58. Excluding item3 leaves items weighing 12, which fit, so the net collects their full value of 32. Item2 is the only exclusion that raises the value, because without it the remaining weights sum to exactly 15 and the net can take all of items 0, 1 and 3.

So item2 is "hurting" the solution in a precise sense: its exclusion is the one that makes the rest fit. On this instance one sensitivity pass — five ODE runs — points at the optimum. Single exclusions only examine subsets of size $n-1$, though, and on a larger instance the optimum can drop several items; that this heuristic finds the optimum in general is not shown here.

### Convergence After Exclusion

With item2's transition disabled, the ODE converges toward the discrete optimum:

| Time | Value | Gap to Optimal |
|------|-------|----------------|
| t=10 | 37.75 | 0.2517 |
| t=100 | 37.97 | 0.0253 |
| t=1000 | 38.00 | 0.0025 |

Given enough simulation time, the continuous relaxation without item2 converges to the exact discrete optimum of 38. The remaining items (0, 1, 3) weigh exactly the capacity, so capacity and items drain together: $M(\text{capacity}) = 15e^{-\tau}$ integrates to $e^\tau = 1 + 15t$, and the gap to 38 is $38/(1 + 15t)$ (0.2517, 0.0253 and 0.0025 at the three times, matching the table) — algebraic rather than exponential, which is why it takes until $t = 1000$ to close. It reaches the integer optimum because $2 + 4 + 9 = 15$, not because the dynamics select it.

## Comparison with Branch-and-Bound

Branch-and-bound searches a tree of take-or-skip choices, pruned by upper bounds; the ODE makes no decisions at all. For the exact answer, an exact algorithm wins. No branch-and-bound was run on this instance, and go-pflow has no implementation, but on four items plain enumeration settles it: of the 16 subsets, three are over capacity ({0, 2, 3} at 17, {1, 2, 3} at 19, all four at 21), and of the thirteen that fit, {0, 1, 3} is the best at 38, then {0, 1, 2} at 32. Any exact method has to return that subset. The ODE reaches 35.71 by taking the same fraction of everything.

What the ODE adds is the sensitivity table. The closed form says how much it can carry: the dynamics never read the values, so on this instance the signal is the weight fit, since without item2 the remaining items fill capacity exactly. Items of equal efficiency, like item2 and item3 here, are separated only by how their weights fit. A second constraint (volume, say) would be a second capacity place and a third input to each take transition, with every item still draining along one shared curve; that follows from the same derivation, and `examples/knapsack` has no such variant to run. We have not benchmarked larger instances.

The knapsack net is a fourth application pattern beside resources ([Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md)), games ([Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md)) and constraints ([Chapter 7: Constraint Satisfaction — Sudoku](ch07-constraint-satisfaction.md)): decision variables become places, and a resource constraint becomes a shared capacity place with weighted arcs.

> **Try it live:** pflow.xyz serves stateless tools over the Model Context Protocol (MCP) at `https://pflow.xyz/mcp` ([tool list](https://pflow.xyz/llms.txt), [setup](https://pflow.xyz/mcp.html)); the ones used here need no sign-in. `pflow_cid` recomputes this net's content ID from the fixture file. `pflow_simulate` integrates it with go-pflow's Tsit5 solver and gave value 35.714 and weight 15 at $t = 100$, and its `rates` argument takes a map of transition rates, so `{"txn2": 0}` is the item2 exclusion. `pflow_what_if` runs the discrete simulator, a different experiment from this chapter's ODE pass, so we did not run it.
