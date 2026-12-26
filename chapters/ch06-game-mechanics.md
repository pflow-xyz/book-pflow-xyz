# Game Mechanics — Tic-Tac-Toe

**Learning objective**: Encode board, turn and win rules as token flow, score moves by ODE simulation with no game heuristics, and see where that needs an exact search behind it.

The coffee shop modeled resources — fungible tokens flowing through recipes. This chapter models a game — structured tokens encoding board state, turn order, move history, and win detection. The Petri net is the same formalism, but the pattern is fundamentally different: a **GameNet** instead of a ResourceNet.

The claim this chapter tests is that strategic value can be read from model topology. We don't code "prefer the center." The Petri net's structure — which positions participate in more winning patterns — produces that preference through the ODE dynamics. Blocking is where the claim starts to fail, and the second half of the chapter is about that boundary and what closes it.

A second thread runs through the chapter: which rules the net holds as structure and which sit in a program beside it. The turn control section runs that question on a real example, and the last sections end with one declared net from which the evaluator, the referee and an exact search are all read.

## The Board as Places

A tic-tac-toe board has nine cells. Each cell is a place, initialized with one token meaning "available":

```
P00: 1    P01: 1    P02: 1
P10: 1    P11: 1    P12: 1
P20: 1    P21: 1    P22: 1
```

The naming convention is `P{row}{col}`, zero-indexed. `P00` is the top-left corner, `P11` is the center, `P22` is the bottom-right corner.

When a player claims a cell, the token is consumed from the position place. An empty place ($M(P_{ij}) = 0$) means the cell is occupied. This is the enabling condition in action: a move transition for cell $(i,j)$ requires $M(P_{ij}) \geq 1$. Once the token is consumed, no other transition can claim that cell. The bipartite structure of the Petri net enforces the rule "you can't play in an occupied cell" without any conditional logic.

## Turn Control: A Constraint and a Check

Tic-tac-toe alternates between X and O. The first net of this chapter says so with a single place, `Next`, and that encoding enforces less than it appears to.

In the 30-place net `Next` is a one-bit turn marker: 0 means X's turn, 1 means O's. Each X move transition produces a token into `Next`:

```
P_ij  -->  PlayX_ij  -->  X_ij
                      -->  Next
```

Each O move transition consumes a token from `Next`:

```
Next  -->  PlayO_ij  -->  O_ij
P_ij  -->
```

X goes first (`Next` starts at 0, so O transitions are blocked). After X plays, `Next` becomes 1, enabling O. After O plays, `Next` returns to 0.

Only O's moves read `Next`, though. An X move needs only its cell token, so nothing stops X from moving twice. We ran this on go-pflow's public model of the net (v0.23.1, `examples/tictactoe/metamodel`; the DSL lowers the first letter of each name, so the runtime's IDs are `playX00` and `next`). After `playX00`, `playX01` is still enabled, and after three X moves with no O move `Next` holds 3. An exhaustive search of the move layer from the starting marking, collectors left unfired, reaches 11,411 markings; in 5,365 of them X has more than one mark more than O (up to nine), and the other 6,046 are the boards that alternating play can produce. `Next` counts X's moves minus O's: a semaphore that gates O and leaves X free, and not a lock.

In the public example it is the game driver that alternates the turns. `game.go` keeps a `currentTurn` field, flips it after every move, and writes `Next` as 1 or 0 straight into the marking, so the host program and not the net enforces alternation. That is a check, a rule held in code beside the model, and any other program that fires the same net can skip it.

The tournament net of the later sections encodes the turn with two places instead, `x_turn` (one token at the start) and `o_turn` (none). An X move consumes `x_turn` and produces `o_turn`; an O move does the reverse:

```
x_turn + P_ij  -->  PlayX_ij  -->  X_ij + o_turn
o_turn + P_ij  -->  PlayO_ij  -->  O_ij + x_turn
```

Every move now hands the one turn token to the other player, which is the device of the shared `Intersection_Free` token in [Chapter 1](ch01-why-petri-nets.md), where `Intersection_Free + Green_A + Green_B = 1`. A tool can confirm it here: on the tournament net, `pflow_invariants` returns `x_turn + o_turn + win_x + win_o = 1` (the turn token, or the verdict that absorbed it, as the halting section below explains), beside one law per cell (`p00 + x00 + o00 = 1` and so on). Our own breadth-first search of that net, firing the win detectors too, reaches 7,270 markings. In none of them does X have more than one mark more than O, or fewer than O, and in none do both turn places hold a token; the move layer alone reaches 6,046. No marking puts X to move twice, so no driver has to remember to prevent it. These are checks on the net as built; they say nothing about any program that drives it.

That is the distinction the book comes back to: a constraint that cannot be otherwise against a check that can be skipped. BeatScript's design notes for nets all the way down use the same device for a mixer strip, which is muted or free, "never both, never neither", `free + muted = 1` ([the design note](https://github.com/stackdump/beatscript/blob/main/docs/design/NETS-ALL-THE-WAY-DOWN.md)). That note is a design with a phase-1 proof, and it says the proof reads the sum off the marking in a test and does not prove it with the engine's invariant tools; [Chapter 21](ch21-beatscript-language-on-nets.md#nets-all-the-way-down) says what is built and what is not. Which state belongs in the marking and which is better held beside it is the question of [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md#what-belongs-in-the-marking), whose test (who reads it?) applies to the turn place as well.

## History Places for Pattern Detection

The basic model tracks where tokens are (board state) but not where they came from (move history). Adding history places upgrades the model from "what's on the board" to "who played where."

For each cell, two history places record which player claimed it:

```
X00, X01, X02, ..., X22    (9 places — X's moves)
O00, O01, O02, ..., O22    (9 places — O's moves)
```

When X plays at position (1,1):
- Consume token from `P11` (cell becomes occupied)
- Produce token in `X11` (record X played here)
- Produce token in `Next` (pass turn to O)

When O plays at position (0,2):
- Consume token from `Next` (it's O's turn)
- Consume token from `P02` (cell becomes occupied)
- Produce token in `O02` (record O played here)

The history layer doesn't change the game mechanics — it adds information without altering what moves are legal. But it enables win detection, which needs to know not just that a cell is occupied, but *which player* occupies it.

The history places are **write-once**: no move transition takes a token back, and only the pattern collectors of the next section consume one. That lets us read the net in three tenses. The history places are its past, monotone and accumulating facts that a pattern collector can AND together without replaying the moves. The board and turn places are its present, the marking the next step is about. The move transitions and their enabling conditions are its future, recomputed from the marking on every step and stored nowhere. This is a way of reading, not a theorem here; [Chapter 24: Past, Present, Future — One Equality per Tense](ch24-one-equality-per-tense.md#tropical-past-predicate-future) states the split formally and gives each tense its equality.

### The Full Place Set

The complete model has 30 places:

| Category | Places | Count |
|----------|--------|-------|
| Board positions | P00–P22 | 9 |
| X history | X00–X22 | 9 |
| O history | O00–O22 | 9 |
| Turn control | Next | 1 |
| Win detection | WinX, WinO | 2 |

And a conservation constraint ties them together:

$$\sum_{i,j} M(P_{ij}) + \sum_{i,j} M(X_{ij}) + \sum_{i,j} M(O_{ij}) = 9$$

Every cell is in exactly one state: available ($P_{ij} = 1$), claimed by X ($X_{ij} = 1$), or claimed by O ($O_{ij} = 1$). The total is always 9 — the board size. This is a P-invariant of the move layer, and you can check it by hand from the incidence matrix: every move column takes one token from a $P$ place and puts one in an $X$ or $O$ place, so the weighted sum is unchanged. go-pflow's example declares it as the `board_size` constraint in [`examples/tictactoe/metamodel/tictactoe.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/tictactoe/metamodel/tictactoe.go), which is also where the struct and flows below come from. The pattern collectors of the next section deliberately break it, since a collector consumes history tokens without returning them. That breakage is the point made there.

### In the DSL

Using the struct tag syntax from Chapter 4:

```go
type TicTacToe struct {
    _ struct{} `meta:"name:tic-tac-toe,version:v1.0.0"`

    // Board positions (1 = available)
    P00 dsl.TokenState `meta:"initial:1"`
    P01 dsl.TokenState `meta:"initial:1"`
    // ... P02 through P22

    // X move history (0 = not played)
    X00 dsl.TokenState `meta:"initial:0"`
    X01 dsl.TokenState `meta:"initial:0"`
    // ... X02 through X22

    // O move history
    O00 dsl.TokenState `meta:"initial:0"`
    // ... O01 through O22

    // Turn control and win detection
    Next dsl.TokenState `meta:"initial:0"`
    WinX dsl.TokenState `meta:"initial:0"`
    WinO dsl.TokenState `meta:"initial:0"`

    // Move actions (18 total: 9 for X, 9 for O)
    PlayX00 dsl.Action `meta:""`
    PlayO00 dsl.Action `meta:""`
    // ...

    // Win detection (16 total: 8 for X, 8 for O)
    XRow0 dsl.Action `meta:""`  // X00, X01, X02
    XDg0  dsl.Action `meta:""`  // X00, X11, X22
    // ...
}
```

The flows define the arc structure:

```go
func (TicTacToe) Flows() []dsl.Flow {
    return []dsl.Flow{
        // X moves: Position -> PlayX -> History + Next
        {From: "P00", To: "PlayX00"},
        {From: "PlayX00", To: "X00"},
        {From: "PlayX00", To: "Next"},

        // O moves: Next + Position -> PlayO -> History
        {From: "Next", To: "PlayO00"},
        {From: "P00", To: "PlayO00"},
        {From: "PlayO00", To: "O00"},

        // Win detection: 3-in-a-row -> WinX
        {From: "X00", To: "XRow0"},
        {From: "X01", To: "XRow0"},
        {From: "X02", To: "XRow0"},
        {From: "XRow0", To: "WinX"},
        // ... all 8 patterns for each player
    }
}
```

The total model: 30 places, 34 transitions, 118 arcs (27 for X's moves, 27 for O's, 64 for the sixteen collectors; the example's README prints the same counts when it loads the net, and the schema we loaded in go-pflow v0.23.1 reports 30, 34 and 118). Occupied cells and win conditions are encoded purely in arc structure. Turn alternation, as the section above found, is not.

## Win Detection Without Search

Win detection is where the model becomes compositionally interesting. There are 8 winning patterns in tic-tac-toe: 3 rows, 3 columns, 2 diagonals. Each pattern is a transition that consumes three history tokens and produces a win token.

For the top row (X wins):

```
X00 --> XRow0 --> WinX
X01 -->
X02 -->
```

The transition `XRow0` is enabled when $M(X_{00}) \geq 1$ AND $M(X_{01}) \geq 1$ AND $M(X_{02}) \geq 1$ — all three top-row cells claimed by X. When it fires, it produces a token in `WinX`.

This is a **pattern collector**: a transition that recognizes a specific configuration of history tokens. Each winning pattern gets its own collector. No conditional logic, no "check all rows and columns" procedure — just 8 independent transitions, each watching for its specific three-token combination.

The 16 pattern collectors (8 for X, 8 for O) are the complete game-over detection system. When any one fires, the game has been won. Multiple can potentially fire (if a player completes two lines simultaneously), but in practice the first one to fire determines the winner.

### Why Composition Matters

Each pattern collector is independent. Adding a new win condition (say, for a variant game) means adding a new transition with three input arcs and one output arc. Removing a condition means removing a transition. The rest of the model is untouched.

The collectors are also the first place this book's core–observer split shows up. A core transition consumes as many tokens as it produces; an observer consumes more than it produces, so it uses up state to leave a verdict. Every collector consumes three history tokens (four, once the halting fix below adds the turn token) and produces one, so its compression ratio $\rho$, tokens consumed over tokens produced, is at least 3. That makes the collectors algebraic observers (the boundary is a count of tokens) and not categorical ones (the other boundary, set by arcs that test the marking without consuming it): they are ordinary transitions with ordinary arcs, and they compose exactly as this section says. What they break is the one-producer-one-consumer property that throughput analysis needs and the uniformity of the circuit in [Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md). [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) states that boundary, separates it from the other one (guards, which tic-tac-toe does not have), and carries the throughput bound.

Independent collectors are the compositional advantage of a net over procedural game logic. In code, win detection is typically a function that iterates over patterns:

```go
winPatterns := [][]string{
    {"00", "01", "02"}, {"10", "11", "12"}, ...
}
for _, pattern := range winPatterns {
    if allMarked(pattern) { return true }
}
```

The procedural version works, but it's monolithic — changing the win conditions means changing the function. The Petri net version is modular — each pattern is an independent structural element that composes with the rest.

### Position Value from Topology

Each board position participates in a different number of winning patterns:

| Position | Patterns | Type |
|----------|----------|------|
| Center (1,1) | 4 | Row + Column + 2 Diagonals |
| Corners (0,0), (0,2), (2,0), (2,2) | 3 | Row + Column + 1 Diagonal |
| Edges (0,1), (1,0), (1,2), (2,1) | 2 | Row + Column |

![Position value heatmap: the incidence degree of each cell to the win transitions, 4 at the center, 3 at a corner, 2 at an edge. The ODE scores printed in the figure, 0.430 : 0.316 : 0.218 for center, corner and edge, are the ones we got by running go-pflow's example on the empty board; the text below gives the run.](../figures/ch06-ttt-heatmap.svg)

The center participates in 4 winning patterns. Corners participate in 3. Edges participate in 2. This structural fact — encoded in the arc connectivity — is the source of strategic value. More connections to pattern collectors means more paths to victory, which the ODE dynamics translate into higher scores.

No game theory is needed to derive this. It falls directly from the net's topology.

## ODE-Guided Strategy

With the model defined, we can use the continuous relaxation to evaluate moves. The algorithm is simple:

1. For each available move, create a hypothetical state after making that move
2. Run the ODE simulation forward from that state
3. Read the final values of `WinX` and `WinO`
4. Score = my_win - opponent_win

The evaluator plays the move with the highest score; whether that is the best move is what the tournament below measures.

### The Scoring Function

Condensed from `ODEAIMove` in go-pflow's [`examples/tictactoe/cmd/game.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/tictactoe/cmd/game.go), which runs it on the 30-place net with every rate set to 1.0:

```go
targetPlace := "win_x"
oppPlace := "win_o"
if currentTurn == PlayerO {
    targetPlace = "win_o"
    oppPlace = "win_x"
}

for _, move := range availableMoves {
    // Create hypothetical state
    hypState := copyState(currentState)
    hypState[position] -= 1
    hypState[historyPlace] += 1

    // Run ODE
    prob := solver.NewProblem(net, hypState,
        [2]float64{0, 3.0}, rates)
    sol := solver.Solve(prob, solver.Tsit5(), opts)
    final := sol.GetFinalState()

    // Score
    score := final[targetPlace] - final[oppPlace]
}
```

The mass-action ODE advances every enabled move at once instead of choosing one. When X has tokens in positions that participate in many patterns, the flow toward `WinX` is higher. When O can block a pattern, that flow is diverted. The final values of `WinX` and `WinO` aggregate that relaxed flow; they are not an average over discrete games, and how far apart the two are is what the tournament below measures.

### What the ODE Discovers

On the empty board X evaluates all 9 positions. On the 30-place net above, we ran go-pflow's example in verbose mode (`go run . -v -x ode -o random` in `examples/tictactoe/cmd`, at v0.23.1; every release from v0.14.4 to v0.36.0 that we tried printed the same scores to three digits): the center (1,1) scores 0.430, the highest, because 4 pattern connections create the most flow toward WinX; the corners score 0.316, with 3 patterns each; the edges score 0.218, with 2 each. The example's [README](https://github.com/pflow-xyz/go-pflow/blob/main/examples/tictactoe/README.md) records 0.487, 0.359 and 0.248 for the same three cells, and [the tic-tac-toe blog post](https://blog.stackdump.com/posts/tic-tac-toe-model) quotes 1.27 / 0.95 / 0.63, which come from an earlier version of the net (quoted from the post, not re-run). No run of ours printed the README's scores, and we do not know what produced them. The closest we found is go-pflow's `TestIntegerReduction` (below), which for 3 × 3 with uniform rates from t = 0 to 9 printed 0.484 : 0.357 : 0.247 when we ran it at v0.23.1, within 1% of the README's three numbers. The three sets rank the cells alike, and their ratios to the edge score are close (see the integer reduction below), so we quote the scores we printed. The ODE ranks the center first with no minimax tree, no alpha-beta pruning and no opening book, only mass-action kinetics flowing through the net's topology.

The same evaluator reproduces more of the textbook. After X takes the center, all of O's scores are negative (X has the advantage), but the corners (-1.04) minimize X's lead better than the edges (-1.38), the defensive principle of playing a corner against the center. When X has center and a corner, the opposite corner scores best (1.39), because it creates a two-way threat, a fork that completes one diagonal while opening another; the pattern collectors amplify fork positions because they have higher connectivity. When X has two in a row, O's best move is the blocking position (0.80 against 0.74-0.77 for the other moves), because the flow toward WinX along the threatened pattern is dramatically higher and a token placed to block cuts it off. Note how thin that margin is: a forced block wins by hundredths where the opening preferences differ by tenths. Tactical necessities are second-order effects in the relaxed flow, a weakness the tournament results below make concrete.

These sets of numbers do not come from one net. The center-response and fork scores come from the same earlier version as 1.27 / 0.95 / 0.63; their magnitudes exceed 1, which a net that halts on a win cannot produce. The blocking scores, positive for O, come from the halting, draw-detecting net of the next section, in a test whose source is not public. Neither the center-response and fork scores nor the blocking scores were re-run for this edition. The rankings within each example are what we expect to carry between versions, and that has not been checked.

### Performance

Each move evaluation requires one ODE solve. With 9 possible moves on an empty board, that's 9 solves. Using tuned solver options:

```go
opts := &solver.Options{
    Dt:     0.2,
    Reltol: 1e-3,
}
```

The example's README reports about 0.04 seconds per move evaluation and about 1.8 seconds for a full ODE-vs-ODE game, which is 45 evaluations (9 + 8 + … + 1). We have not re-timed it. That is fast enough for interactive play.

How well does this evaluator actually play? Measuring that fairly requires two refinements the model does not yet have — the game must stop when someone wins, and a draw must be worth something to the defender. Both come next; the tournament follows them.

## Game Halting and Draw Detection

What happens when a player wins? In the basic model, tokens continue flowing after a win — the ODE doesn't know the game should stop. This distorts strategic values because the simulation averages over impossible continuations.

The fix is **game halting**: win transitions consume the turn token without returning it. In the two-place encoding above, a line completed by X is detected just after X's move, when the turn token sits in `o_turn`, so X's detectors consume `o_turn`; O's detectors consume `x_turn`.

```
X00 --> XRow0 --> WinX
X01 -->
X02 -->
o_turn -->           (consume turn -- game stops)
```

When X wins, `XRow0` consumes `o_turn` and returns no turn token. Every move transition needs a turn token (`x_play_*` takes `x_turn`, `o_play_*` takes `o_turn`), so all of them are blocked. The win state is an **absorbing state**: once reached, no further flow is possible. It is also why the invariant of the previous section reads `x_turn + o_turn + win_x + win_o = 1`, since the single turn token has become the verdict. With the one-bit `Next` this halting does not work: an X move does not read `Next`, so X could go on moving, and after O's move `Next` is 0, so an O-line detector would have no token to consume.

### Draw Detection

Draw detection adds a move counter. Each play transition deposits a token into `move_tokens`. A `draw` transition fires when:
- 9 move tokens have accumulated (all squares filled)
- `game_active` is still marked (no winner)

The draw transition deposits into its own `draw` place, and the scoring objective counts it for the defender: `win_x - win_o - draw`, which X maximizes and O minimizes. This encodes the principle that "a draw is a win for the defender" — tic-tac-toe is asymmetric, O cannot force a win, so O's goal is "X does not win" and a draw counts fully. (Keeping the draw in its own place, rather than crediting `WinO` directly, also keeps the outcome announceable: an application reading the marking can tell a draw from a win.)

That is the discrete reading. In the ODE the weight-9 arc does not make the draw a count to nine. go-pflow's flux is the rate times each input place's marking to the first power — here $M(\texttt{move\_tokens}) \cdot M(\texttt{game\_active})$ ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/main/solver/ode.go)) — and the weight scales only how much is consumed. So the relaxed draw starts firing from the first fractional move, as a hazard linear in `move_tokens`. Even so, adding it changes the ODE dynamics. Without draw detection, O's scores are always negative: the model only sees win paths, so it favors positions with more winning lines even when blocking is essential. With it, O's scores become positive because draws count as partial victories, and blocking a threat has measurable value, since it preserves the possibility of a draw, which has positive worth.

### Tournament Results

With halting and draw detection in place, the complete model can play. The scoring function from earlier now reads the declared objective — `score = win_x - win_o - draw`, negated for O — and the tournament is repeatable in its setup: 100 games per matchup, the random player seeded, ODE ties broken by declared move order. The harness is [`examples/ch06-ttt-tournament/main.go`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch06-ttt-tournament/main.go), pinned to go-pflow v0.23.1, and prints this table plus an ODE-vs-ODE game trace. The tables below give the lowest and highest value seen over eight runs of the shipped harness, made for this edition on one machine (macOS, arm64, Go 1.25.6). A run is a sample and not a pinned value: the solver's floating-point summation order follows map iteration and flips near-tied ODE scores, so runs on one machine differ by several points, as the ranges show, and another platform may differ again. A single run of yours can fall outside these ranges; we did not measure how often.

Its net is the halting, draw-detecting construction on the two turn places, with two differences from the diagrams above. A `game_active` token is spent by every detector and by the draw. And each detector reads its three history places catalytically, consuming and returning them, so a detected line stays on the board and the board-size sum survives the detectors. A catalytic detector consumes five tokens and produces four, so its $\rho$ is $5/4$ rather than the 4 of the halting diagram: still above 1, still on the observer side.

The book has three tic-tac-toe nets, and the numbers of any chapter belong to one of them. The 30-place net of the first half of this chapter has `Next` (30 places, 34 transitions, 118 arcs). The tournament net used from here on has 34 places, 35 transitions and 237 arcs, counted by running the harness's model builder. Serialised as JSON-LD without layout coordinates by a script of ours (the harness does not write it; the file is [`examples/ch06-ttt-tournament/tournament-net.jsonld`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch06-ttt-tournament/tournament-net.jsonld) in the book's repository, `pflow-xyz/book-pflow-xyz`), it seals under `pflow_cid` to the content ID `z4EBG9jFV6i6kMVhddKaBQtdVwnBAhZP9RsuHmJSdtc7mtaNwCx`. The third is the variant [Chapter 12](ch12-zero-knowledge-proofs.md) compiles for zero-knowledge proofs, with 33 places and 35 transitions, the counts its source states: pflow-rs ships it as `build_game_net` in [`crates/pflow/examples/zk_tictactoe.rs`](https://github.com/pflow-xyz/pflow-rs/blob/main/crates/pflow/examples/zk_tictactoe.rs), and Chapters 12 and 13 say what we read of it. We computed a content ID for the tournament net only.

| Matchup | X Wins | O Wins | Draws |
|---------|--------|--------|-------|
| ODE vs Random | 94–99% | 0% | 1–6% |
| Random vs ODE | 2–7% | 79–91% | 4–14% |
| ODE vs ODE | **100%** | 0% | 0% |

The ODE evaluator dominates random play from either side. As O — the seat that only exists to deny X — it converted 79–91% of games into wins against a random X across the eight runs, which the draw-blind scorer could never do: without the draw term, blocking has no measurable value. The ODE-vs-ODE row was 100% X in every run.

The third row looks wrong and is the most instructive number in the table. Two identical players, and X wins *every* game — where a naive reading expects all draws. But "same player both sides means a tie" is a property of players that always choose a move of best value (the exact search below is one), and not of every evaluator. Two copies of an evaluator that is not exact lose in whichever seat their shared weakness is punished, and tic-tac-toe's seats are not symmetric: X's job is threat *creation*, a strategic property the aggregate flow measures well, while O's job is threat *denial* — exact, discrete, forced. So the same evaluator that went 79–91% as O against random play fumbles reliably against the one opponent that punishes a single missed block every time: itself. (On the draw-blind model, `score = win_x - win_o`, with unseeded tie-breaking, this matchup came out mostly drawn in an earlier version of the harness; that run was not repeated for this edition, and the shipped harness breaks ties by declared order and has no such mode. We read the difference as an artifact of the scorer and not a property of the evaluator, which is our reading and not a check.) A representative game from an earlier run (the move sequences vary from run to run; in all eight runs made for this edition the game ended the same way, with X winning at ply 7 after O's move at ply 6 missed a forced block; a script of ours over the eight printed traces found, each time, one open X threat after ply 5 and O's ply-6 move not on it):

```
ply 1: X takes center        ply 2: O takes corner (2,0)
ply 3: X takes corner (0,0)  ply 4: O blocks the diagonal at (2,2)
ply 5: X takes edge (2,1), threatening column 1
ply 6: O plays (0,2) — the losing move
ply 7: X completes column 1 at (0,1)
```

At ply 6 the block at (0,1) is forced: X holds (1,1) and (2,1), so every other reply lets X complete column 1. The exact values agree. We gave `pflow_game_value` at [pflow.xyz/mcp](https://pflow.xyz/mcp.html), which runs alpha-beta search over a net's firing rule, the tournament net's JSON-LD with the marking after each of O's four possible replies (X at (0,0), (1,1) and (2,1), O at (2,0) and (2,2), plus the reply), with `x_play_` as the +1 side, `o_play_` as the −1 side, `win_x` worth +1 and `win_o` worth −1, and the detectors and the draw call fired automatically. The value is from X's side, so 0 is a draw and 1 an X win: the block at (0,1) gives 0 and each of the other three replies gives 1, exact in every case. The relaxation's own numbers show why it fails. The forced block scores 0.248 while two losing moves, the corner (0,2) and the edge (1,2), score 0.275 (the fourth reply, (1,0), scores −0.036). The harness prints the trace and not these per-move values; they come from a scratch probe of the position that we re-ran for this edition (0.2476 and 0.2753), so they still cannot be regenerated from the harness as shipped. A block's value is conditional on the opponent's *next discrete move*; in the continuous flow that conditionality is a second-order effect, and 0.027 of aggregate connectivity outweighs it. The forced block is the thin-margin tactical judgment flagged earlier, and the margin goes the wrong way.

That exhibit is configuration-dependent in a way the failure class itself is not. This harness runs its win detectors fast (rate 720 against the plays' rate 1), so the referee dominates the relaxed flow; at uniform rates the same evaluator finds this particular block, and the margin flips back the right way. A tactic whose correctness depends on a solver rate choice was never being *seen* — it was balanced on an artifact, in whichever direction the rates happened to lean. What did not flip at any horizon, detector rate, or draw rate in a later sweep is the **double-corner fork**: X in opposite corners, O in the center, no threat on the board yet, where every corner reply loses and every edge draws. There the losing moves outscore the drawing edge replies on every final-state coordinate under every configuration tried (27, by the count at the time; the sweep code has since been pruned, so that count cannot be re-checked) — the fork is the relaxation's true boundary, and the missed block above is its rate-sensitive shadow.

Two parts of that can be re-checked today. The exact values: `pflow_game_value` on the position (X at (0,0) and (2,2), O at the center, O to move), after each of O's six possible replies, gives 1 (X wins) for the two corner replies and 0 (a draw) for the four edge replies. And at the harness's own configuration (horizon 3, detector rate 720) the relaxation scores the two losing corner replies at win_x 0.175, win_o 0.496 and draw 0.329, against 0.224, 0.455 and 0.322 for the edge replies: the losing moves are better for O on every coordinate. The sweep over other configurations has not been re-run.

That is the boundary of the relaxation used *alone*. It is a **strategic prior** derived from topology — it finds the center opening, the corner defense, forks, and most blocks, with no game knowledge anywhere — but a tactical necessity is a second-order effect in the relaxed flow, and it will occasionally miss one. The right place for a prior is not the driver's seat. Where its right seat is — and what it does there — closes this chapter, once the integer reduction has given the prior its closed form.

## The Integer Reduction

The ODE scores from the empty board are suspiciously proportional. Dividing each by the smallest gives, for the scores we printed, the README's and the earlier net's (center : corner : edge):

| Source | Scores | Divided by the edge score |
|--------|--------|---------------------------|
| our run of the public example | 0.430 : 0.316 : 0.218 | 1.97 : 1.45 : 1 |
| the example's README | 0.487 : 0.359 : 0.248 | 1.96 : 1.45 : 1 |
| the earlier net | 1.27 : 0.95 : 0.63 | 2.02 : 1.51 : 1 |

All three are close to $4 : 3 : 2 = 2 : 1.5 : 1$. The ODE is tracking three integers — not computing them exactly, since the ratios are off by a few percent, but recovering the ranking and grouping that the integers predict.

### Incidence Degree to Terminals

The win transitions in this model are **terminal** — they are sinks in the net. The number of arcs from a position's history place to downstream win transitions is its **incidence degree**. This is a graph property — count the arcs, get an integer. No simulation needed.

| Position | Win patterns | Incidence degree |
|----------|-------------|-----------------|
| Center (1,1) | Row + Column + 2 Diagonals | 4 |
| Corners (0,0), (0,2), (2,0), (2,2) | Row + Column + 1 Diagonal | 3 |
| Edges (0,1), (1,0), (1,2), (2,1) | Row + Column | 2 |

The full board heatmap is `[3, 2, 3, 2, 4, 2, 3, 2, 3]`. The strategic value of a position in a game with terminal win states is determined by its incidence degree to those terminals. The ODE recovers this ranking through dynamics; the graph gives it directly.

### Generalizing to Any Board Size

The incidence degree formula works for any $n \times n$ board. Each position at $(i, j)$ gets:

- 2 (its row + its column), always
- +1 if on the main diagonal ($i = j$)
- +1 if on the anti-diagonal ($i + j = n - 1$)

So the only possible degrees are {4, 3, 2}, and degree 4 only occurs at the center of odd-sized boards. go-pflow's `TestIntegerReduction`, in [`examples/tictactoe/cmd/nxn_bench_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/examples/tictactoe/cmd/nxn_bench_test.go), builds the N×N game net for N = 3 to 7, checks each history place's arc count against that formula, and scores every opening move by the uniform-rate ODE from t = 0 to 9. It asserts two properties at every size:

- Positions with the same incidence degree score within 5% of each other
- A higher incidence degree scores higher

It prints, but does not assert, each degree's score as a ratio to the degree-2 score. As recorded in the blog post [*The Incidence Reduction*](https://blog.stackdump.com/posts/integer-reduction), and as the test printed when we ran it at go-pflow v0.23.1 (it passes), the error against the integer ratio is −2.0% (degree 4) and −3.6% (degree 3) at 3×3, −19.2% and −14.7% at 5×5, and −13.3% and −9.7% at 7×7. Our explanation for the drift is that more positions compete for flow through shared win transitions, since each win transition consumes every history place on its line at once. The ranking — which is what move selection needs — held at every size tested, so on the empty board the ODE's opening move is the arc-counting opening move.

### Dynamic Evaluation: Injecting Current State

The empty board is the easy case. The real utility comes from injecting the current game state as the marking and recomputing.

When a position is occupied, its token has been consumed — it drops out of the calculation. The incidence degree is now computed only against still-reachable win transitions. A corner that participates in 3 win patterns on an empty board might participate in only 1 if the opponent has blocked the other two. The heatmap updates to reflect the live topology.

This is the general "next step" evaluator. Given any board state:

1. Identify which win transitions are still reachable (not blocked by opponent pieces)
2. For each empty position, count the number of reachable win transitions it connects to
3. The highest count is the strategically strongest move — which, as the tournament showed, is not always the right move when a forced tactic is on the board

go-pflow's example does not package this counting procedure; what it runs is the ODE version, re-scoring every legal move each turn. The count itself is a few lines over the arcs.

### The Boundary Between Counting and Simulation

Tic-tac-toe's opening reduces to `{4, 3, 2}`: the incidence count reproduces the ODE's ranking of the opening moves, because the win transitions are independent sinks and no position competes with another for resources, so the incidence structure has no dynamics, just a direct count. That is a statement about the ranking only. The tactical limit stands: neither the count nor the relaxed flow is enough to play, as the forced block and the double-corner fork above show.

For more complex games — poker with its multi-phase betting structure, or governance models with competing resource flows — the incidence structure is rich enough that positions do not reduce to small integers. Multiple paths interact, resource constraints create bottlenecks, and the dynamics through the net have real work to do. The ODE earns its keep in those cases, and the mechanism is the same: model the system as a net with terminal (win, loss, goal) transitions, inject the current state as the marking, and compute the evaluation from token flow to reachable terminals. For simple nets that last step is integer counting; for complex nets it is ODE simulation. What we have is a static evaluation function defined purely by net topology and current state, with no training data and no game-specific knowledge beyond the net itself: *for each position, how connected is it to winning?* The net is the domain knowledge, and its incidence structure is the strategic prior.

## Exact Search over the Declared Net

The tournament showed where the static evaluator's honesty runs out: it is a strategic prior, and a prior that drives loses to a forced block. This section puts it in its right seat, ordering an exact search. What the search establishes is narrow: exact minimax over this net's rules and this leaf objective. Its value for the empty board is a draw, which agrees with the known result for tic-tac-toe; that agreement is evidence that the net's rules match the game, and it is not a proof that they do. The search reads legality, turn and outcome from the net, and the few names the harness writes in are listed below.

### The Search Is Already in the Net

Exact minimax needs four things: the legal moves, whose turn it is, when the game is over, and what the outcome was. The net declares all four. Legal moves are **enabled transitions** — an occupied cell's move is not pruned by game logic, it is simply not enabled, because the position token is gone. The turn is whichever turn place holds a token. The win detectors and the draw call are **the referee**: fired to quiescence between moves, they decide the game exactly as they did during simulation. Game over has two forms. A win absorbs the turn token, so a missing turn token is a finished game; a draw leaves `o_turn` marked with no move enabled, because the board is full. The search over those semantics is about a page of code, and it is not free of tic-tac-toe: it names the places `x_turn`, `o_turn`, `win_x` and `win_o`, builds move names from the prefixes `x_play_` and `o_play_` and the nine cell names, and scores a leaf as `win_x - win_o`. The referee is every transition that is not one of those moves, and which moves are legal it reads from the net. Condensed from `minimax` in the tournament harness, leaving out the drawn board (a turn token with no enabled move, scored the same way as a leaf):

```go
func minimax(mk Marking, alpha, beta int) int {
    mk = fireHouse(mk)              // detectors and the draw call referee
    switch {
    case mk["x_turn"] > 0:
        // maximize over enabled x_play_* moves, prior-ordered
    case mk["o_turn"] > 0:
        // minimize over enabled o_play_* moves, prior-ordered
    default:                        // turn token absorbed: game over
        return mk["win_x"] - mk["win_o"]   // win +1, loss -1, draw 0
    }
}
```

Because legality, turn and outcome come from the net's enabled transitions and its turn and verdict places, a change to arcs that keeps those place and transition names changes the player with it, as the code reads; we did not try such a change. A different board or reward does not come for free: the harness hard-codes its list of nine cells and its leaf value, so a 4x4 board needs a new cell list and net builder, and a misère rule, where completing a line loses, needs the leaf's sign flipped in code. The public `pflow_game_value` tool takes the sides, the reward and the transitions that fire on their own as arguments. The rules live in the net and the search reads them from it; the names it must be told are the part that does not.

### The Prior Takes Its Seat

The static evaluator's role changes from *player* to **oracle**: its ranking decides which move the search examines first, and never what any position is worth. That division of labor is exactly what alpha-beta wants — cutoffs come from trying strong moves early, so an ordering heuristic pays in pruned subtrees while remaining unable to corrupt the answer. And the integer reduction is what makes the oracle cheap: the ranking is the incidence degree, readable off the graph, with the ODE solve needed only where topology alone stops being enough.

The prior's value is measurable, not rhetorical: from the empty board, the harness reports that the exact search expands 18,297 positions taking moves in declared order (the same in all eight of our runs) and between 6,612 and 7,302 with the prior ordering them, so 2.5 to 2.8 times less work for the same returned value. The prior's count varies by a few percent from run to run, because near-tied prior scores resolve by floating-point summation order. Trying center before edge is most of what there is to know about tic-tac-toe move ordering, and the prior knows it from the arc structure alone.

### What the Search Scored in the Tournament

The same tournament harness, with the oracle seated, over the same eight runs:

| Matchup | X Wins | O Wins | Draws |
|---------|--------|--------|-------|
| Oracle vs Oracle | 0% | 0% | **100%** |
| ODE vs Oracle | 0% | 0% | **100%** |
| Oracle vs ODE | 33–41% | 0% | 59–67% |

Every game between two oracles was a draw, and so was every game of the ODE evaluator as X against the oracle as O, in all eight runs. The "identical players tie" intuition holds once both players are the same exact search, and the search's value for the empty board of this net is the draw, with the scope given above: it agrees with the known result for tic-tac-toe and does not prove that the net is the game. The oracle lost no game from either seat in any run. Minimax cannot choose a move whose value is lower than the best available on this net and this leaf objective, and the table is what that looks like in play: as O it blocked every threat the bare relaxation missed, and as X it converted the heuristic's missed blocks into wins in 33–41% of games and drew the rest. This construction, a topological prior ordering an exact search over the same net, is a player whose search has no tic-tac-toe rules written into it beyond the names listed above; the rules are in the net. The public `pflow_game_value` tool runs the search half on any net read through `sides`, `reward` and `auto`: on the tournament net's JSON-LD it reports the empty board's value as 0, the draw, exact, in 2,090 nodes. That differs from the harness's 18,297 because the tool keeps a transposition table (its published description says so), and anyone can repeat the call from the JSON-LD. [Chapter 18: From Description to Checked Model](ch18-code-generation.md) shows the route from a description to a net like this one, with its checks.

### The Objective Is a Modelling Statement

One detail in the harness deserves its own paragraph, because it is a lesson about declaring objectives rather than about search. The oracle's leaves score win +1, loss -1, draw 0 — the three outcomes must rank for the search to tell a draw from a loss. The model's *declared* objective, `win_x - win_o - draw`, instead folds the draw into the defender's win. That is the right encoding for the asymmetric question it was written to ask — O cannot force a win, so O's goal is "X does not win," and a draw counts fully for O. But it makes X indifferent between drawing and losing. An earlier version of the harness, whose oracle X maximized the declared objective, lost 59% of its games against itself, every loss a position it valued identically to the draw it could have had; that version is not the one in the repository, which scores leaves win +1, loss −1, draw 0, and we did not re-run it. Same net, same search, one term moved in the objective — and what the search returned quietly meant something else. An objective is a modelling statement, and this is what getting one wrong looks like from the inside.

## Declaring the Opponent

One more result is the author's and has not been checked for this edition: the experiment behind it lives in a source tree that is not public, and we did not re-run it. The relaxation's blind spot at the double-corner fork is not a tuning problem. Mass-action flow with uniform rates advances every legal continuation in proportion to availability, which reads as a mean-field version of both players moving at random, and the losing corner replies there outscore the optimal edges on every coordinate of the relaxed final state (we reproduced that at the harness's own configuration, above), so no monotone scoring function over that state can pick the right move. What the relaxation lacks is an opponent model, and an opponent model is declarable: for each win line and each of its cells, add a copy of that cell's play transition, catalyzed (read arcs only) by the opponent holding the line's other two cells. The author reports that an evaluation net derived from the declared net this way, with two fitted scalars, made no value-losing move and missed no win over every opponent line an exhaustive referee walked, in both seats, with one ODE solve per candidate and no search.

What anyone can inspect is the machinery: go-pflow v0.23.1's `derive` package (`AddCatalyzedCopy`, `ReplaceWithHazard`, `WriteOnlyPlaces`, `DropPlaces`, `DropReadbacks`) and `learn` package (`Minimize`, `HingeRankLoss`). The lesson that does not depend on the number is about modelling: the declared net stays the single source of truth and the referee, and the evaluation net is a compiled artifact derived from it by transforms with stated semantics. The header of `derive.go` adds a caution that fits the integer reduction: a prior the topology already computes must not be written in again, because duplicating it measurably degrades the evaluation. The exact search stands either way, since it is exact over the declared net.

## What Carries to Other Games

The GameNet label of [Chapter 4: The Token Language](ch04-token-language.md) comes down to a few choices made here: cells as places, history as places, a complement pair for the turn, collectors as transitions, and an evaluator read off the same net. The same shape scales to larger games by adding places and patterns, not logic. A Connect Four model would have 42 position places (7 columns × 6 rows) and more pattern collectors (horizontal, vertical, diagonal sequences of 4). A Go model would have 361 position places. When the game is simple enough, the strategic prior is a set of integers you can read off the graph without running the solver at all; whether the prior is enough to play well is the question the tournament and exact-search sections answer for this game, and it has to be asked again for each new one.

To try it, give the tournament net's JSON-LD ([`examples/ch06-ttt-tournament/tournament-net.jsonld`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch06-ttt-tournament/tournament-net.jsonld)) to `pflow_game_value`, `pflow_invariants` and `pflow_simulate` at [pflow.xyz/mcp](https://pflow.xyz/mcp.html), changing the marking to the position you want to ask about; the exact values quoted in this chapter came from calls of that shape.

The next chapter writes Sudoku's rules as arcs, so that a rule-breaking move cannot fire, and argues from go-pflow's generator that its collector encoding, which the relaxation would have to rank, never fires. [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md) returns to the integer reduction from a different angle, deriving rate constants from graph connectivity.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE): [Write-once place](https://ontology.pflow.xyz/term/write-once-place)
> - [Coffee recipe](https://pflow.xyz/?cid=z4EBG9j274ATFfvpqx4TroGoM1tZ55oBKU117BzCgapPRHq5TfZ): [Compression ratio](https://ontology.pflow.xyz/term/compression-ratio)

<!-- /Try it -->
