# Resource Modeling — The Coffee Shop

**Learning objective**: Model inventory as token flow, read the depletion order from recipe arithmetic and an ODE run, and see why a conservation law still holds when the run fails.

A shop owner asks how long the milk will last. This chapter answers it with a model small enough to check by hand: a coffee shop's ingredients, recipes and orders as a Petri net, built first and then asked which ingredient runs out first, how soon, and what would change that. The first four chapters built the machinery (bipartite graphs, incidence matrices, ODEs, a DSL); here we use it.

The coffee shop is a **ResourceNet**, one of the net types of [Chapter 4: The Token Language](ch04-token-language.md). Tokens represent fungible quantities — grams of beans, milliliters of milk, cups. The model's P-invariants hold for every firing sequence, because each firing moves tokens from one place to another and none creates or destroys one; whether a real shop behaves that way is a question the model cannot answer. The continuous relaxation of [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) turns the model into a capacity-planning tool.

## The Problem

A coffee shop has limited inventory. Different drinks consume ingredients at different rates:

| Drink | Beans | Water | Milk | Syrup | Cups |
|-------|-------|-------|------|-------|------|
| Espresso | 18g | 30ml | — | — | 1 |
| Americano | 18g | 200ml | — | — | 1 |
| Latte | 18g | 30ml | 180ml | — | 1 |
| Cappuccino | 18g | 30ml | 120ml | — | 1 |
| Mocha | 18g | 30ml | 150ml | 2 pumps | 1 |

Starting inventory: 1,000g beans, 5,000ml milk, 10,000ml water, 500 pumps of syrup, 100 cups.

The questions are straightforward. Which ingredient runs out first? How many drinks can we serve before something depletes? If we increase latte production, what's the knock-on effect on bean consumption?

A spreadsheet answers them with static arithmetic, multiplying rates by time, and the chapter's first answer is that arithmetic: at the baseline rates the milk lasts about 23 minutes, the beans about 25, the cups 45, the water 85 and the syrup about 1,250 (the table is under "Predicting Runout"). That linear answer needs no net. What the net adds is narrower. In the net the arc weights are the recipes, and a tool can list the conservation laws that follow from them, one of which already says the beans end before the cups. A continuous run adds dynamics, rates that change as resources deplete and several transitions competing for the same inputs, and that is where this chapter's trouble lies: on this net a default continuous run fails without saying so, and "Time Units, and a Run That Fails Quietly" shows how to see it and what works.

## Defining the Net

The coffee shop net has three categories of places:

**Ingredient places** hold the current stock. Each starts with an initial token count representing the inventory on hand:

```
coffee_beans: 1000    (grams)
milk:         5000    (milliliters)
water:        10000   (milliliters)
cups:         100
syrup:        500     (pumps)
```

**Consumption tracking places** count what's been used. They start at zero and accumulate as drinks are made:

```
beans_used:  0
milk_used:   0
water_used:  0
cups_used:   0
syrup_used:  0
```

**Transitions** represent drink preparation — one per drink type:

```
make_espresso
make_americano
make_latte
make_cappuccino
make_mocha
```

![Coffee shop net, simplified drawing: beans, water, milk and cups feed espresso, latte, cappuccino and mocha, and only some of the arcs into the tracking places are drawn. The americano, the syrup stock and the mocha's syrup arc are not in the drawing.](../figures/ch05-coffee-shop.svg)

The drawing is a simplification. It leaves out the americano, the syrup stock and the mocha's syrup arc, puts a weight on five of its fifteen input arcs, and draws nine of the fifteen arcs into the tracking places. The recipe table above has all five drinks and the syrup.

The structure is bipartite: ingredient places connect to transitions (input arcs), and transitions connect to tracking places (output arcs). No place connects to another place. No transition connects to another transition. The Petri net enforces this separation by construction.

### In Code

The code in this chapter is adapted from `NewInventoryNet` in go-pflow's [`examples/coffeeshop/inventory.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/coffeeshop/inventory.go). That net is larger than the one built here: it adds an iced latte (200ml milk), a sugar-packet condiment and a refill transition for every ingredient. The chapter keeps the five drinks in the table above, so its numbers are for the five-drink net.

```go
net := petri.NewPetriNet()

// Ingredient places
net.AddPlace("coffee_beans", 1000, nil, 100, 100, nil)
net.AddPlace("milk", 5000, nil, 100, 200, nil)
net.AddPlace("water", 10000, nil, 100, 300, nil)
net.AddPlace("cups", 100, nil, 100, 400, nil)
net.AddPlace("syrup", 500, nil, 100, 600, nil)

// Tracking places
net.AddPlace("beans_used", 0, nil, 300, 100, nil)
net.AddPlace("milk_used", 0, nil, 300, 200, nil)
net.AddPlace("water_used", 0, nil, 300, 300, nil)
net.AddPlace("cups_used", 0, nil, 300, 400, nil)
net.AddPlace("syrup_used", 0, nil, 300, 600, nil)
```

The positional arguments, once: `AddPlace(label, initial, capacity, x, y, labelText)` takes the starting tokens, a capacity (`nil` declares none) and layout coordinates that play no part in the model, and `AddTransition(label, role, x, y, labelText)` takes a role string that go-pflow's solver does not read (we searched `solver`, `stochastic` and `metamodel` in v0.23.1 and found no use of it). `AddArc(source, target, weight, inhibitTransition)` takes the arc's weight and a flag that makes it an inhibitor arc, `false` throughout this chapter. The snippets are fragments, not a program: they use the `petri` and `solver` packages of `github.com/pflow-xyz/go-pflow`, and the book's repository holds no compiled Go for this chapter, only the JSON-LD file of "To try it".

Each place gets an initial token count. The tracking places start at zero — they're sinks that accumulate evidence of consumption. Together with the ingredient places, they form a conservation system: every bean consumed from `coffee_beans` appears in `beans_used`.

## Weighted Arcs as Recipes

Each drink requires specific quantities of ingredients. The arc weights encode these recipes directly in the net's structure.

For espresso — 18g beans, 30ml water, 1 cup:

```go
net.AddTransition("make_espresso", "consume", 200, 150, nil)

// Input arcs (consumption)
net.AddArc("coffee_beans", "make_espresso", 18, false)
net.AddArc("water", "make_espresso", 30, false)
net.AddArc("cups", "make_espresso", 1, false)

// Output arcs (tracking)
net.AddArc("make_espresso", "beans_used", 18, false)
net.AddArc("make_espresso", "water_used", 30, false)
net.AddArc("make_espresso", "cups_used", 1, false)
```

For a latte — 18g beans, 30ml water, 180ml milk, 1 cup:

```go
net.AddTransition("make_latte", "consume", 200, 350, nil)

net.AddArc("coffee_beans", "make_latte", 18, false)
net.AddArc("water", "make_latte", 30, false)
net.AddArc("milk", "make_latte", 180, false)
net.AddArc("cups", "make_latte", 1, false)

net.AddArc("make_latte", "beans_used", 18, false)
net.AddArc("make_latte", "water_used", 30, false)
net.AddArc("make_latte", "milk_used", 180, false)
net.AddArc("make_latte", "cups_used", 1, false)
```

The arc weight from `milk` to `make_latte` is 180. This means `make_latte` is enabled only when $M(\text{milk}) \geq 180$. Each firing consumes 180 tokens from milk and produces 180 tokens in milk_used. Inside the net, the recipe is the arc structure. The example also keeps a separate `Recipes` map in `inventory.go`, which `CanMakeDrink` reads instead of the arcs, so the same numbers exist twice there and have to be kept in step by hand.

### The Incidence Matrix

The incidence matrix for the full model captures every recipe in a single data structure. Each column is a drink type. Each row is an ingredient (or tracking place). Reading column `make_latte`:

$$C[\text{coffee\_beans}, \text{make\_latte}] = -18$$
$$C[\text{milk}, \text{make\_latte}] = -180$$
$$C[\text{water}, \text{make\_latte}] = -30$$
$$C[\text{cups}, \text{make\_latte}] = -1$$

Negative entries are consumption. Positive entries in the tracking rows mirror them:

$$C[\text{beans\_used}, \text{make\_latte}] = +18$$
$$C[\text{milk\_used}, \text{make\_latte}] = +180$$

### Conservation Laws

The paired structure — every token consumed from an ingredient place appears in the corresponding tracking place — creates P-invariants. For coffee beans:

$$M(\text{coffee\_beans}) + M(\text{beans\_used}) = 1000$$

For milk:

$$M(\text{milk}) + M(\text{milk\_used}) = 5000$$

These hold for all time, under any firing sequence. The conservation law is structural — it follows from the arc weights summing to zero across each ingredient/tracking pair. No beans are created or destroyed. They're consumed from stock into the "used" counter.

It reads like double-entry bookkeeping: every debit (consumption) has a matching credit (tracking), and the invariant is the balance equation.

A tool can find these laws without our derivation. Given the five-drink net as JSON-LD, `pflow_invariants` at [pflow.xyz/mcp](https://pflow.xyz/mcp.html) returns seven minimal P-invariants: the five stock-plus-used pairs and two that tie the beans to the cups, such as `coffee_beans + 18·cups_used = 1000`. Those two exist because every recipe takes 18g of beans and one cup, and they already say which stock binds: 1,000g of beans is $1000/18 \approx 55.6$ cups' worth, so the beans end before the 100 cups do. The call reads the incidence matrix and says the model is consistent with the arcs we wrote, not that a shop's recipes are these. Serialised as JSON-LD without layout coordinates ([`examples/ch05-coffee-net/coffee-shop.jsonld`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch05-coffee-net/coffee-shop.jsonld) in the book's repository, `pflow-xyz/book-pflow-xyz`), the net seals under `pflow_cid` to the content ID `z4EBG9jB1LxiMBxuY3ZMbH11uw93dfTjwDh86GL72cZskbsobRH`: the same places, arcs and weights give the same ID, and a changed weight gives another. [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md) says what such an ID covers and what it does not.

## ODE Simulation for Capacity Planning

With the net defined, the continuous relaxation from Chapter 3 turns it into a dynamical system. Each transition gets a rate constant; `InventoryRates()` in `inventory.go` labels them drinks per minute at peak:

```go
rates := map[string]float64{
    "make_espresso":   0.5,  // 30/hr
    "make_americano":  0.3,  // 18/hr
    "make_latte":      0.8,  // 48/hr — most popular
    "make_cappuccino": 0.4,  // 24/hr
    "make_mocha":      0.2,  // 12/hr
}
```

go-pflow's solver ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go)) computes each transition's flux as its rate constant times the *first* power of every input place, and the arc weight scales only how much each firing consumes:

<div>$$v(\text{make\_latte}) = k_{\text{latte}} \cdot M(\text{beans}) \cdot M(\text{water}) \cdot M(\text{milk}) \cdot M(\text{cups})$$</div>

<div>$$\frac{dM(\text{milk})}{dt} = -180\,v(\text{make\_latte}) - 120\,v(\text{make\_cappuccino}) - 150\,v(\text{make\_mocha})$$</div>

The weight 18 on the bean arc does not become an 18th power. Chemistry's mass-action law would raise each input to its stoichiometric coefficient; go-pflow's solver, which its own comments call simplified mass action, puts the weight in the stoichiometry only.

### Time Units, and a Run That Fails Quietly

Even with first powers, the product of four or five large stocks is enormous: 1,000 × 10,000 × 5,000 × 100 for a latte. Mass-action kinetics was designed for chemical concentrations, which are small numbers; coffee shop inventory has large integer token counts. The example's [`simulation.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/coffeeshop/simulation.go) multiplies every rate constant by the same small factor:

```go
scaledRates := make(map[string]float64)
for k, v := range rates {
    scaledRates[k] = v * 0.0001
}

prob := solver.NewProblem(net, initialState, [2]float64{0, duration}, scaledRates)
opts := solver.DefaultOptions()
opts.Dt = 0.001

sol, eqResult := solver.SolveUntilEquilibrium(
    prob, solver.Tsit5(), opts, nil,
)
```

Multiplying every rate constant by the same factor stretches the time axis and changes nothing else: the trajectory passes through the same markings in the same order, only on a different clock. The example's comment gives numerical stability as the reason for the scaling; mathematically, it is a choice of time units, and for this net it does not by itself make the solve behave.

We ran the five-drink net with this code shape (rates times 0.0001, `DefaultOptions()` with `Dt = 0.001`, Tsit5, t from 0 to 30) on go-pflow v0.23.1 and v0.36.0. Both versions stop at `Maxiters` (100,000), whether the solver is called as plain `solver.Solve` or as the `SolveUntilEquilibrium` printed above: `Solution.Truncated` is true after 100,001 solution points, at t = 0.1 of the 30 asked for, and every stock is negative, the beans at about −1.7 million times their starting 1,000. The `pflow_simulate` tool on pflow.xyz, given the same net and rates, answers `"truncated": true` with negative stocks too, and in its answer `coffee_beans` and `beans_used` still sum to exactly 1,000. The conservation check described below passes on an answer that means nothing.

The cause is the step floor. In the run that does converge, the fastest stock, the milk, is half gone at t ≈ 7 × 10⁻¹⁰ on this clock, while `DefaultOptions()` sets `Dtmin` to 10⁻⁶. [Appendix A](appendix-a-solver-reference.md#how-adaptive-stepping-works) describes what follows: a step already at `Dtmin` is accepted whatever its error, and nothing reports it. Setting `opts.Dtmin = 1e-12` on the same code lets it converge, and the two calls then differ in where they stop. The printed `SolveUntilEquilibrium` ends on reaching equilibrium, at t ≈ 1.77 on v0.23.1 (0.94 on v0.36.0), after 1,841 solution points (99 on v0.36.0), with `Truncated` false. Plain `solver.Solve` over the whole span, t = 0 to 30, takes 2,523 points on v0.23.1 (1,490 on v0.36.0), also with `Truncated` false, and ends in the same state to the digits quoted below. On v0.23.1, over the whole run, the stock plus its used counter stays within 4 × 10⁻¹¹ of its starting sum and the most negative stock is −1.2 × 10⁻¹⁰ of its starting value, which is solver tolerance and not a model result.

Scaling also cannot undo the reweighting the product causes. Because the stocks multiply into the flux, a drink's ODE flux depends on how many ingredients it uses, not just on its $k$. At the initial marking (derived by hand from the rate law, not re-run; we re-checked the arithmetic in a script):

- $v(\text{make\_latte}) / v(\text{make\_espresso}) = (0.8 \times 5000) / 0.5 = 8000$, from latte's extra milk factor
- $v(\text{make\_mocha}) / v(\text{make\_latte}) = (0.2 \times 500) / 0.8 = 125$, from mocha's extra syrup factor

So in the ODE the rate constants are not drinks per minute, and the drink mix is not 0.8 lattes to every 0.5 espressos. The drinks-per-minute reading belongs to the linear estimate in the next section.

### What the Model Predicts

Which stock goes first follows from how much of each stock a single drink takes. A milk drink takes 120–180ml of 5,000ml milk (2.4–3.6%), 18g of 1,000g beans (1.8%), one of 100 cups (1%) and 30ml of 10,000ml water (0.3%). So milk goes first, and as it runs low all three milk drinks stall, because milk is a factor in each of their fluxes. Beans go next: every drink uses 18g, and once the milk drinks stall only espresso and americano still draw on them. Cups are the smallest number, so intuition says they go first. They do not, because the weights decide it: a latte takes 180 tokens of milk and one token of cups. Water lasts longer than any of these, and syrup longest of all, since only the mocha draws on it. The table in the next section puts minutes on this order.

The converged ODE run gives the same order. On its clock the milk is half gone at t ≈ 7 × 10⁻¹⁰ and the beans at 3 × 10⁻⁹; but the second half of the beans takes some 10⁶ times longer once the milk drinks have stalled, reaching 10% at 2 × 10⁻³, the instant the cups reach 50% (the invariant above ties the two). At the end of the run (t = 30 for plain `Solve`; the printed `SolveUntilEquilibrium` stops earlier, in the same state to these digits) milk and beans are zero to within solver tolerance, and water stands at 0.69, cups at 0.44 and syrup at 0.87 of their starting values; the cups' 0.44 is what the invariant predicts once the beans are gone (about 44.4 of the 100 cups). This is one setup: go-pflow v0.23.1, the code shape above with `Dtmin` lowered, in a scratch program that is not part of the book's repository. v0.36.0 agrees at the end of its run on water, cups and syrup to the four digits quoted (0.6915, 0.4444, 0.8685).

Under product kinetics no place reaches exactly zero in the exact solution. Each stock decays toward zero and every transition that reads it slows down with it, so "goes first" here means "falls fastest", and the minute figures above are linear estimates on a different clock from the ODE's. The library's own `TestSimulateInventoryDynamics` in [`coffeeshop_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/coffeeshop/coffeeshop_test.go) runs the ODE but checks only that some beans were used and the beans stock fell, which a negative stock also satisfies.

The conservation laws hold at every point of an ODE trajectory, because the solver adds $18v$ to `beans_used` for every $18v$ it takes from `coffee_beans`:

$$M(\text{coffee\_beans}) + M(\text{beans\_used}) = 1000$$

Checking this sum in the solver output is a quick test that the arcs were wired correctly, and only that: the truncated run above satisfies it too. Check that `Truncated` is false and that no place is negative as well.

### Predicting Runout

Rather than running the full ODE, we can estimate depletion times from the rates and arc weights, reading each rate constant as drinks per minute. An ingredient's draw is the sum over drinks of weight times rate, and its runout is its stock divided by that draw; `PredictRunout` in `simulation.go` computes exactly this (and also covers the iced latte and sugar packets).

With the baseline rates the arithmetic can be checked by hand. The table below was derived that way, and we re-checked it in a script; the example's `TestPredictRunout` checks only that every runout time is positive, so no test pins these values:

| Ingredient | Draw per minute | Stock | Linear runout |
|---|---|---|---|
| milk | 180(0.8) + 120(0.4) + 150(0.2) = 222 ml | 5,000 ml | ≈ 23 min |
| coffee_beans | 18 × 2.2 = 39.6 g | 1,000 g | ≈ 25 min |
| cups | 2.2 | 100 | ≈ 45 min |
| water | 30(0.5 + 0.8 + 0.4 + 0.2) + 200(0.3) = 117 ml | 10,000 ml | ≈ 85 min |
| syrup | 2 × 0.2 = 0.4 pumps | 500 | ≈ 1,250 min |

The linear estimate assumes every drink keeps its rate until a stock hits zero. The ODE instead slows each transition as its inputs decline. The two agree on the order (the converged run gave milk, beans, cups, water, syrup, as the table does) but not on the timings, and they do not share a clock, because the ODE's rate constants are not drinks per minute (see "Time Units, and a Run That Fails Quietly").

## Bottleneck Analysis from Equilibrium

When the ODE reaches steady state ($dM/dt = 0$), the marking shows where tokens are left over, and the path to that state shows the order in which the bottlenecks hit. A drink transition stalls when one of its inputs is near zero. In the converged run that has happened to the milk and then to the beans by the end of the run, which stalls all five drinks, and the water, cups and syrup that remain are the slack. The order of the stalls is the depletion order of the previous section: milk first, then beans, with cups and water never the bottleneck at these rates.

### Scenario Analysis

Change the rates to model different days. The minute figures are linear estimates, computed from the table above. Halving every rate (`rates["make_latte"] = 0.4`, likewise for the others) doubles every runout time: milk lasts about 45 minutes and beans about 50, so halving demand delays the bottleneck but keeps it in the same place, and 5,000ml of milk still does not last a shift. Doubling every rate halves them: milk in about 11 minutes, beans next. Tripling the latte rate alone (`rates["make_latte"] = 2.4`) makes milk a sharper bottleneck: consumption rises to about 510ml per minute, so 5,000ml lasts roughly 10 minutes, and beans deplete sooner too, from about 25 minutes to about 15, since every extra latte costs 18g and the other drinks keep their own rates. Each scenario is the same net with different rate constants; places, arcs and weights are unchanged.

### Sensitivity Analysis

go-pflow's [`sensitivity`](https://github.com/pflow-xyz/go-pflow/blob/main/sensitivity/sensitivity.go) package sets each transition's rate to zero in turn, simulates the ODE, and ranks the transitions by how far the score moves from the baseline run (`AnalyzeRates` and `AnalyzeRatesParallel`, which we read). `OptimalDrinkMix` in `simulation.go` calls the parallel one with the cups served as the score. The ranking says which transition's absence changes the number of drinks served most; it measures taking a transition away, so it is not a list of where added capacity buys the most. We did not run it for this chapter, and no test in the example pins its output. Given what the step floor did above, each of its solves would need its `Truncated` flag read before the ranking means anything, and the flux ratios in "Time Units, and a Run That Fails Quietly" mean the ODE's ranking need not follow the rate constants' order of popularity, because each extra input stock multiplies into a drink's flux.

## Restocking and Capacity Limits

A real coffee shop doesn't run until depletion — it restocks. The Petri net models this with **refill transitions** that move tokens from supply places into ingredient places:

```go
// Supply places (incoming inventory)
net.AddPlace("beans_supply", 0, nil, 500, 100, nil)
net.AddPlace("milk_supply", 0, nil, 500, 200, nil)

// Refill transitions
net.AddTransition("refill_beans", "refill", 400, 100, nil)
net.AddArc("beans_supply", "refill_beans", 500, false)
net.AddArc("refill_beans", "coffee_beans", 500, false)

net.AddTransition("refill_milk", "refill", 400, 200, nil)
net.AddArc("milk_supply", "refill_milk", 1000, false)
net.AddArc("refill_milk", "milk", 1000, false)
```

The supply places start at zero — no restocking scheduled. When external events add tokens to `beans_supply` (a delivery arrives), the `refill_beans` transition becomes enabled and transfers 500g into the active inventory.

With refills in the net, the two-place law no longer holds: `refill_beans` adds 500 to `coffee_beans` without touching `beans_used`. The invariant widens to three places. `refill_beans` moves 500 from supply to stock and every drink moves 18 from stock to used, so for the vector $y$ that is 1 on all three bean places, $y^T C = 0$:

$$M(\text{beans\_supply}) + M(\text{coffee\_beans}) + M(\text{beans\_used}) = c$$

A delivery is not a transition but an external change to the marking that raises $c$. Between deliveries, the law tells you whether beans leak; comparing successive values of $c$ with `beans_used` tells you whether deliveries keep up with consumption.

### Low-Stock Alerts

The model can trigger alerts based on inventory thresholds. `CheckLowStock` in `inventory.go` flags an ingredient whose stock is below a threshold: 100g of beans (about five drinks), 500ml of milk (about three lattes) and 10 cups, and it also watches water, sugar and syrup.

In a guard-based formulation (Chapter 4), these thresholds would be guards on the make transitions:

```lisp
(action make_latte :guard {tokens("coffee_beans") >= 118 && tokens("milk") >= 680})
```

The guard checks not just whether there's enough for *this* drink, but whether stock is above the alert threshold plus one recipe's worth (100 + 18 and 500 + 180). This is precautionary guarding: production stops before the resource reaches critical levels. A guard is evaluated at a firing instant, though, and that has a consequence for which engine can run the model.

### A Caveat About the ODE

The analysis so far assumes the continuous relaxation from Chapter 3 applies, and the net built here qualifies for it. Its places declare no capacities (the third argument to every `AddPlace` is `nil`), and it has no read arcs, inhibitors or guards, so none of the four constructs that Chapter 3's "When the Relaxation Doesn't Apply" lists is present.

Two small changes would remove it from that safe ground. Adding the precautionary guard above is one. Turning the `Max…` constants into real shelf capacities on the ingredient places is the other: `refill_beans` can then push `coffee_beans` against its bound, which is a **reachable** capacity rather than a bound that is declared and never approached. go-pflow's `stochastic.Forecast`, the continuous engine in its `stochastic` package (on go-pflow's main branch; not in v0.23.1), checks `Model.Gating()` and refuses such a model, because mass action has no firing instant at which to ask "did this refill just hit the cap?" The discrete engine, `stochastic.Simulate`, fires one event at a time and can check the bound when it matters.

The public tool surface draws the same line. We called `pflow_simulate` on the five-drink net with a capacity of 1,100 on `coffee_beans`, a `beans_supply` place holding 500 and a `refill_beans` transition. It did not run the ODE: its answer names the gate ("capacity is declared on [coffee_beans] but is a post-firing bound, which has no continuous analogue") and says it ran on the discrete engine instead, as the mean of 20 seeded paths. The rule for the browser solver is stated under "Which one for which question" in pflow.xyz's [llms.txt](https://pflow.xyz/llms.txt).

Population size matters too, even without gating. A thousand grams of beans drawn down 18 at a time is the large-population case the ODE is built for, and there the average is the useful number. A shop that stocks four shots' worth of beans overnight and wants to know how often it runs dry before the morning delivery is asking a different question: how much a single night varies. That calls for `stochastic.Simulate`, run across enough realizations to see the spread, rather than one solver run. As Chapter 3 notes, the two engines also handle an arc weight above 1 differently. The ODE takes $M(\text{beans})$ once into the flux of an 18g espresso, while the discrete engine's propensity counts the ways to draw 18 tokens, so they will not agree quantitatively on this recipe.

## Full Day Simulation

The last analysis simulates a whole business day with varying demand. `RunDaySimulation` in `simulation.go` runs fifteen hourly solves from 06:00 to 20:00, with each hour's rates multiplied by 2.5 at a peak hour and 1.5 on either side, and each hour's final state becomes the next hour's initial state. The example's command-line demo (`examples/coffeeshop/cmd/main.go`) calls it with peaks at 8am, noon and 5pm. Nothing adds tokens to the supply places, so the refill transitions never fire. We did not run the day for this chapter, so there is no hourly table here, and given the step-floor failure above a real run should read `Truncated` for each of the fifteen solves.

Each hour is a separate solve, and `FastOptions()` trades precision for speed, with looser tolerances (10⁻²) and an iteration cap of 1,000, which suits fifteen short solves in a row.

## From Model to Application

The pattern the chapter followed is the one the rest of the book uses. Define the net, with recipes as arc weights. Check what the structure alone says: P-invariants, and a bounded search for deadlocks (`AnalyzeInventoryReachability` in `simulation.go` runs one). Simulate only after checking that nothing in the net is something the ODE must refuse. Read the bottleneck order off the result. Each of these checks has a reach: the invariants and the search say the model is consistent with itself, and the ODE run says what that model does under the stated rates. None of them says the shop behaves this way, which only measuring a shop could.

The aim is for the net to be the system's specification rather than an approximation of it: the arc weights are the recipes and the conservation laws are the accounting rules. The go-pflow example falls short of this in one place, the duplicate `Recipes` map noted under "Weighted Arcs as Recipes", which a change to an arc weight would leave stale. It is the smallest case in Part II of why a model should hold each fact once and let the rest be derived from it. We built this net by hand; [Chapter 18: From Description to Checked Model](ch18-code-generation.md) starts from a description instead. The same ResourceNet pattern fits wherever a system counts things, such as inventory, budgets, resource schedules and supply chains.

To try it, hand the JSON-LD file linked under "Conservation Laws" to `pflow_invariants`, `pflow_cid` and `pflow_simulate` at [pflow.xyz/mcp](https://pflow.xyz/mcp.html), or change a recipe weight and compare the content ID that `pflow_cid` returns. The first two work as they are. `pflow_simulate` does not: its default settings fail on this net. With no `rates` and the default `t_end` of 10, which runs every transition at rate 1, our call answered `"truncated": true` with the beans at about −6 × 10³⁶, and the chapter's rates times 0.0001 with `t_end` 30 answered `"truncated": true` with the beans at about −1.7 × 10⁹. The tool's description says it integrates with go-pflow's Tsit5, and its inputs are `net`, `rates`, `t_end` and `points`, so there is no `Dtmin` to lower there. We take the cause to be the step floor of the section above, and we have not read the tool's source.

What works there is a smaller clock. Pass the rates as `{"make_espresso": 5e-13, "make_americano": 3e-13, "make_latte": 8e-13, "make_cappuccino": 4e-13, "make_mocha": 2e-13}` (the drinks-per-minute figures times 10⁻¹²) with `t_end` 30. Our call answered `"truncated": false`, with the beans at 400.4, the milk at about 5 × 10⁻³⁹, the cups at 66.7, the syrup at 434.2 and the water at 9,000.3, and `coffee_beans` plus `beans_used` still 1,000. That is the milk gone with a good part of every other stock left, milk first and then beans, as in the converged Go run, on a different clock, and not a run to equilibrium. Scaling by 10⁻¹¹ also came back untruncated, with the milk at −2 × 10⁻⁹, a negative of the size of solver tolerance. Scaling by 10⁻⁹ with `t_end` 10,000 came back `"truncated": true` although its water, cups and syrup (6,915, 44.4 and 434.2) already sat where the converged Go run ends. So read `truncated` first, then look for negative stocks, and rerun on a smaller clock when the flag is true.

The next chapter applies a different pattern — the GameNet — to tic-tac-toe, where tokens encode board positions and whose turn it is, and an ODE run from each candidate move scores it.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ): [Weight](https://ontology.pflow.xyz/term/weight)
> - [Stock with reordering](https://pflow.xyz/?cid=z4EBG9jBj1rkjQvYgM8HnTbS46STgGJ5TCUH37duJPS6URCpbhR)

<!-- /Try it -->
