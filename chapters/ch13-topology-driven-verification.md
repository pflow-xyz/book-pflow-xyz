# Rates from Topology, and What Belongs in the Marking

**Learning objective**: Read a net's wiring as a graph to derive rate constants and rankings, and decide whether a number belongs in the net's marking or outside it.

[Chapter 12](ch12-zero-knowledge-proofs.md) turned a net's topology into circuit constants. The same wiring carries numbers for another purpose: once the modeler says which transitions are moves and which are goals, rate constants for the ODE can be read off the bipartite graph, with no training data and no hand-tuned constants beyond that split, and counting win-line connections reproduces the classic tic-tac-toe heuristic (center > corner > edge).

Some of this is checked and some is stated. The counts are public and re-runnable: go-pflow's `TestIntegerReduction` asserts the win-line count of every cell on n × n boards for n = 3 to 7, and passes. The traversal that reads those counts off a game net, as this chapter states it, is the author's rule, hand-checkable on the 3 × 3 board, and we ran it on a public net as well. The generator that applied it to the constants of a ZK ODE circuit is not public, a fact the author's earlier post on the technique ([The Incidence Reduction](https://blog.stackdump.com/posts/integer-reduction)) also records. The second half turns the question around. A number computed from a net can be stored in its marking, and the last section asks when it should be.

## From Graph Connectivity to Rate Constants

Chapter 3 introduced mass-action kinetics with hand-tuned rate constants, and Chapter 6 ran the tic-tac-toe heatmaps with uniform rates. But where do rate constants come from?

For chemical reactions, rates encode physical properties — activation energies, temperature dependence, catalytic effects. You measure them in a lab. For games and workflows, there's no lab. The rate constants encode strategic value, and once the modeler has said which transitions are moves and which are goals, that value can be read off the graph.

### The Algorithm

The rate auto-derivation algorithm operates on the bipartite directed graph of the Petri net:

1. Identify **candidate** transitions (the moves a player can make) and **target** transitions (the goals — win conditions, completion states)
2. For each candidate, find its **unique output places** — places it produces that no other candidate produces
3. Count how many target transitions take those unique places as inputs
4. That count is the rate constant

A generator for a ZK ODE circuit applied this rule to produce the circuit's rate constants. That generator is not public, so the rule is stated here from the author's account, and the numbers are checked by hand, against public tests and by scratch scripts of ours below, run on public nets. In that generator, candidates and targets were given as globs over transition names (`x_play_*`, `x_win_*`), so the move/goal split is the modeler's input, not something the graph decides. Two details of its behavior, as the author states them: a count of 0 or 1 leaves the default rate of 1, and a rate other than the default 1 written in the model is kept rather than derived.

### Tic-Tac-Toe: Strategy from Topology

[Chapter 6](ch06-game-mechanics.md) names three tic-tac-toe nets, and this walk is on the third, the variant that [Chapter 12](ch12-zero-knowledge-proofs.md) compiles, with 33 places and 35 transitions. Chapter 6's first net has 30 places and 34 transitions, and its tournament net 34 and 35. That variant is public: pflow-rs ships it as `build_game_net` in [`crates/pflow/examples/zk_tictactoe.rs`](https://github.com/pflow-xyz/pflow-rs/blob/main/crates/pflow/examples/zk_tictactoe.rs), and running the example printed `Game net: 33 places, 35 transitions, 236 arcs`. We rebuilt it in a scratch script from that source (the script's counts agree with the printout) and ran the walk below on it and, again, on the tournament net, whose file ships with the book. Each play transition (like `x_play_11`) produces a piece at a position (like `x11`). Each win transition (like `x_win_diag`) requires three specific pieces as inputs. Applying the algorithm to a center, a corner and an edge:

| Position | Unique output place | Win transitions that take it as input | Rate |
|----------|---------------------|---------------------------------------|------|
| center, `x_play_11` | `x11` | `x_win_row1`, `x_win_col1`, `x_win_diag`, `x_win_anti` | 4 |
| corner, `x_play_00` | `x00` | `x_win_row0`, `x_win_col0`, `x_win_diag` | 3 |
| edge, `x_play_01` | `x01` | `x_win_row0`, `x_win_col1` | 2 |

The other outputs of each play transition (`o_turn` and `move_tokens`) are produced by every X move and are filtered out, as the next section explains. The same 4, 3 and 2 are the incidence degrees of the nine cells in [Chapter 6](ch06-game-mechanics.md), where they are counted as arcs from a cell's history place to the win transitions.

Counting connections ranks center above corner above edge, the classic opening heuristic, without game-tree search or training data.

Here is what has been checked, and how far. The three counts are the number of win lines through a cell: a row, a column, and each diagonal the cell lies on. The public test `TestIntegerReduction` in [`examples/tictactoe/cmd/nxn_bench_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/tictactoe/cmd/nxn_bench_test.go) builds the n × n game net for n = 3 to 7 and asserts that each cell's history place has exactly that many arcs. We ran it on go-pflow's main as of 30 November 2026, and it passes. Those nets have a `Next` place that no arc touches, so no two play transitions share an output place and they never meet the shared-place problem below. Its companion `TestSpectralVsIntegerReduction` builds the analysis net of the author's paper, one drain per cell and win line, and prints the degrees 3 2 3 / 2 4 2 / 3 2 3 for the 3 × 3 board; we ran that too.

What no public library code implements is the candidate and target traversal itself, with its filter. We ran it only in scratch scripts of ours, on the 33-place net of pflow-rs and on the tournament net of Chapter 6 (`examples/ch06-ttt-tournament/tournament-net.jsonld` in the book's repository), which use the same transition names. With the `x_play_*` transitions as candidates and the `x_win_*` as targets, each gives 4 for the center, 3 for each corner and 2 for each edge, and 8 for every cell when shared places are not filtered out. That reaches two nets and the split we chose; it is not the generator's own run. The generator that did implement it had a cross-validation test that checked every derived rate against a hand-coded table (center 4, corners 3, edges 2, all win transitions 1); that test is stated by the author, its source is not public, and it was not re-run.

The technique is the one this book calls integer reduction, and the author's paper calls it incidence reduction: "Incidence Reduction: Extracting Exact Strategic Values from Game Topologies via Petri Net ODE Equilibrium", a manuscript kept in the pflow-rs repository under [`papers/integer-reduction`](https://github.com/pflow-xyz/pflow-rs/tree/main/papers/integer-reduction). It reaches the same hierarchy for the 3 × 3 board by a different construction, an analysis net in which each cell has one drain per win line through it (the pflow-rs example above builds one, with 18 places and 33 transitions as it prints them, and prints 2.00 for the center, 1.50 for each corner and 1.00 for each edge, which is the ratio 4 : 3 : 2), and it observes that one incidence matrix admits a discrete reading (firing rules), a continuous one (ODE equilibrium) and a cryptographic one (Groth16 proofs); Chapter 12 and this chapter are two of those three. The paper's proofs are its own, and we have not checked them.

### Filtering Shared Places

The algorithm has one non-obvious step: filtering shared output places. Without it, every candidate gets the same rate.

Every `x_play_*` transition produces three output places: the piece (e.g., `x00`), the opponent's turn token (`o_turn`), and a move counter (`move_tokens`). The piece place is unique to that candidate — only `x_play_00` produces `x00`. But `o_turn` and `move_tokens` are produced by all 9 x-play transitions identically.

The problem: `o_turn` is an input to every `x_win_*` transition (win detection happens on the opponent's turn; in the 33-place net's source and in the tournament net's file, all eight `x_win_*` transitions take `o_turn`, and `game_active` as well, which we checked). If you include `o_turn` in the connectivity count, every candidate connects to all 8 win targets through it, giving every position rate=8. The heatmap collapses to a flat field — center, corner, and edge become indistinguishable.

The fix: exclude any output place produced by more than one candidate. A shared place connects every candidate that produces it to the same targets, and because each target is counted once, it saturates the count at the same value for all of them. Only places unique to a single candidate can distinguish one candidate from another.

### Graph Theory First

The rate auto-derivation is pure graph theory. It operates on a bipartite directed graph — nodes are candidates and targets, edges pass through output places — and computes degree centrality of candidates with respect to targets through unique edges. Nothing about the algorithm requires Petri net firing semantics, token counts, or conservation laws.

The algorithm resembles a single message-passing step in a graph neural network, aggregating over neighbors, but the resemblance is one of shape: a GNN learns its aggregation function from data, while the rate derivation uses a fixed one, a count of target connections, so there is nothing to train.

What the Petri net formalism adds sits above the rate derivation. Firing semantics make transitions consume and produce tokens atomically, which gives state machines that graph connectivity alone cannot express. The mass-action rate law, $v[t] = k[t] \times \prod M[\text{inputs}[t]]$ (first power in every input place, as in go-pflow's solver), couples the topology-derived constants to the current marking. P-invariants constrain the state space in ways centrality cannot. And the pre- and post-place lists of each transition define the gnark circuit's constraints of [Chapter 12](ch12-zero-knowledge-proofs.md): their difference, the incidence matrix with unit weights, gives the marking change, and the pre-places alone give the enabledness check. The rate derivation says how much each candidate matters; the net's semantics say what happens when one fires.

### Poker Hand Ranking: Integer Reduction

The tic-tac-toe example derives strategic value from *outgoing* connectivity — more connections to win transitions means higher value. But the same mechanism works in reverse. In poker, we want to rank hand categories by *rarity*. Rare hands should have high value; common hands, low.

The construction encodes combinatorial frequency as structural outflow. The analysis net is `build_hand_analysis_net` in pflow-rs's [`zk_holdem.rs`](https://github.com/pflow-xyz/pflow-rs/blob/main/crates/pflow/examples/zk_holdem.rs) example; each hand category gets:

- A **source place** `src_H` (1 token) — constant inflow via catalytic arc
- A **value place** `val_H` (0 tokens) — accumulation target
- A **play transition** `play_H` — moves tokens from source to value, returning the source token
- **N drain transitions** — consume tokens from `val_H` at a rate proportional to hand frequency

The drain counts are chosen by hand to rise with the 5-card combination counts. The source comment calls them log-scaled, but they are not a fixed log or power transform of the counts: one pair to two pair is a factor of 8.9 in combinations and 1.5 in drains.

| Hand | 5-Card Combos | Drains |
|------|--------------|--------|
| Straight Flush | 40 | 1 |
| Four of a Kind | 624 | 2 |
| Full House | 3,744 | 4 |
| Flush | 5,108 | 5 |
| Straight | 10,200 | 8 |
| Three of a Kind | 54,912 | 12 |
| Two Pair | 123,552 | 16 |
| One Pair | 1,098,240 | 24 |
| High Card | 1,302,540 | 32 |

The full net has 18 places and 113 transitions (9 play + 104 drain).

At equilibrium under mass-action kinetics, inflow equals outflow for each value place:

$$\text{rate} \times [src_H] = \text{num\_drains} \times \text{rate} \times [val_H]$$

Since `src_H` is catalytic (always 1) and rates are uniform:

$$val_H = \frac{1}{\text{num\_drains}}$$

Rare hands have fewer drains, accumulate more tokens, and produce higher equilibrium values. Common hands drain fast, accumulate little, and score low. Each accumulator is its own decoupled linear ODE, so this equilibrium is exact and needs no solver. The example runs Tsit5 to equilibrium anyway (`hand_integer_reduction`) and divides every value by the smallest, High Card's $1/32$, which gives $32 / \text{num\_drains}$. The values below are that closed form, derived rather than re-run:

```
Straight Flush:  32.0  (1 drain)
Four of a Kind:  16.0  (2 drains)
Full House:       8.0  (4 drains)
Flush:            6.4  (5 drains)
Straight:         4.0  (8 drains)
Three of a Kind:  2.7  (12 drains)
Two Pair:         2.0  (16 drains)
One Pair:         1.3  (24 drains)
High Card:        1.0  (32 drains)
```

The poker ordering comes out of the ODE because it went in with the drain counts. The frequency table is the poker knowledge, and what the net adds is a mechanical, inspectable path from that table to the values. Nothing in the net counts poker hands, which is the difference from tic-tac-toe, where the win-line counts are read off the game's own transitions.

### TTT vs. Poker: Same Mechanism, Inverted Reading

In tic-tac-toe, more connections to win transitions means *higher* strategic value: in Chapter 6's ODE heatmap the center scores highest because it feeds the most win lines.

In poker, fewer drain connections means *higher* hand value. The raw concentration of `val_H` rises as the drain count falls, so the straight flush, with one sink, holds the most.

Both cases read a ranking back from token flow, exactly as $1/\text{num\_drains}$ for poker and approximately (within a few percent, per Chapter 6) as 4 : 3 : 2 for tic-tac-toe. The routes differ: a tic-tac-toe move that feeds more win collectors sends more flow toward the win place, while a poker value place with fewer drains keeps more of its inflow.

The two nets also differ in what the numbers are for. In the poker net the drain transitions take part in the dynamics: they are what makes each value place settle where it does. The scoring is still a design choice, moved from the multipliers into the drain counts, but it is now in a form the net computes with rather than one it merely stores. The next section asks when that is the right place for a number.

## What Belongs in the Marking

Power-of-two weights are another way to put a ranking into a net, and one we tried for poker hands. Give rank $n$ the weight $2^n$ and one higher rank outweighs every lower rank together, because $2^n > 2^{n-1} + \dots + 2^0 = 2^n - 1$. With A at 4096 and K at 2048, a King outweighs Queen through Two, which sum to 2047, so for two hands with no repeated rank the sums compare as the ranks do, highest first. Linear weights lose this:

| Hand | Linear weights (A = 13 down to 2 = 1) | Rank powers |
|------|---------------------------------------|-------------|
| A K 5 4 3 | 34 | 6158 |
| A Q J T 9 | 51 | 6016 |

The linear sums say the second hand wins, and poker says the King beats the Queen. The sum is also a marking. Take the hand {K, T, 5, 2}: its rank powers add up as below, and the sum, written in thirteen binary digits with Ace leading, has one digit per rank place:

```
K = 2^11 = 2048
T = 2^8  = 256
5 = 2^3  = 8
2 = 2^0  = 1
Sum = 2313 = 0100100001001
```

A vector of 0/1 token counts over thirteen rank places carries exactly the information of the score, so the score can sit in the net as tokens. The construction needs one token per place and one power of two per place, and a suit tiebreaker of `rank_power × 4 + suit_value` breaks both, with `suit_value` running clubs 0, diamonds 1, hearts 2, spades 3, the assignment under which the totals below reproduce. {A♠, K♣} and {A♣, K♠} each total 24579 (16387 + 8192 and 16384 + 8195), so the sum no longer identifies the cards. Two high-card hands can also misorder, since neither is a flush or a straight and the first is better on its fourth card, 4 over 3:

| Hand | Card weights | Sum |
|------|--------------|-----|
| A♣ K♣ Q♣ 4♦ 2♣ | 16384 + 8192 + 4096 + 17 + 4 | 28693 |
| A♠ K♠ Q♥ 3♠ 2♠ | 16387 + 8195 + 4098 + 11 + 7 | 28698 |

A factor above three times the number of cards repairs the order, so `rank_power × 32` serves hands of up to ten cards. All of this arithmetic is worked by hand, and we recomputed it in a scratch script for this edition.

We built the score into the poker-hand net once: a `kicker_score` place and 52 detection transitions, one per card, each consuming its card's token and depositing the card's weight. It ran, and two hands' scores could be compared. We removed it, because nothing in the net read the number. No transition was enabled or disabled by it, no arc weight depended on it, and recovering which cards had contributed meant decomposing the sum outside the net. The model that remained encoded a pair as structure instead, a transition with input arcs from two cards of one rank, enabled exactly when both hold tokens, which needs no decoding. That poker-hand model was one that sim.pflow.xyz served before it was retired, its source is not public, and its counts, the 52 included, are the author's account and were not re-run.

The rule that comes out is a question about the number: who reads it? If a transition does, because a place's token count enables, disables or scales a firing, it belongs in the net, and the drain counts above are the example, since they set where each value place settles. If the engine or another reader needs the marking itself, as a verifier needs the win place or a debugger needs to know how far a process has run, it belongs in the marking too, and the model should name the reader. If nothing reads it, it is bookkeeping beside the model, and a function of the event stream would do the same work without 52 transitions. This is a boundary of modeling scope, not either of the two boundaries of [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries).

go-pflow can ask the structural half of the question mechanically. [`derive.WriteOnlyPlaces`](https://github.com/pflow-xyz/go-pflow/blob/main/derive/derive.go) lists the places that no arc reads, `derive.DropPlaces` removes them, and its test asserts that dropping such a place changes no surviving trajectory; we ran the package's tests on main as of 30 November 2026, and they pass. A `kicker_score` place is the kind it would list. The list is a prompt, not a verdict. An output place such as a win place is write-only by design, and the function's own comment leaves the case of a place that a score reads to the caller, whose knowledge it is, not the net's.

The encoding itself remains useful where the reader is outside the net: with one power of two per item it maps a set to an integer, and with rank powers on distinct items it orders them, so two results compare with one integer comparison. The mistake was putting it inside the net instead of applying it where the net's output meets the world.

BeatScript's nets-all-the-way-down design reaches for the marking on purpose, and its reason is the same test. It would keep a knob's value as a level place, a token count, because the engine's own seek is a marking computation and its debugger reads places; until then the value stays on the label of the last transition that fired. That is a design with a phase-1 proof on public main that uses the label and not the level place; the design note lists the label as the option for phases 1 and 2 and the level place as phase 5, and [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#nets-all-the-way-down) sets out the design, with [what is built and what is designed](ch21-beatscript-language-on-nets.md#what-is-built-and-what-is-designed) beside it.
