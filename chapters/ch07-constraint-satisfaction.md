# Constraint Satisfaction — Sudoku

**Learning objective**: Write a puzzle's rules as arcs so that a rule-breaking move cannot fire, and see why a collector wired as one conjunction never fires.

[Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md) and [Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md) applied nets to resource flows and games. This chapter applies them to constraint satisfaction. Sudoku asks for a grid in which every row, column and block holds each digit exactly once; there is no optimization and no opponent, only the rules.

A rule can go into a net in two places. It can be a check: a transition that fires when a pattern is complete, as the win lines of tic-tac-toe do, feeding a `solved` place. Or it can be part of the move: an input arc that a rule-breaking move lacks, so that the move is not enabled when it would break the rule. go-pflow's Sudoku example takes the first route, and read against its generator, its checks can never succeed. We build the second net, with the rules as ordinary arcs, and run one script on it: a count of its parts and of its rule sums, a search of every firing sequence on a 4×4 puzzle, and a deletion test that asks which of those two notices a missing arc. That script is the machine check in this chapter. What we say about go-pflow's net and its ODE comes from reading its generator and solver, not from running them.

## The Puzzle

We use a 4×4 mini-Sudoku: each row, column and 2×2 block must hold the digits 1–4 once. It is the sample puzzle in `getSamplePuzzle` in [`examples/sudoku/cmd/main.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/cmd/main.go) (go-pflow v0.36.0), with cells written (row, column) from 0. The 9×9 version uses digits 1–9 and 3×3 blocks, the same structure with more of it.

```
  Puzzle:             Solution:
+---+---+---+---+    +---+---+---+---+
| 1 | . | . | . |    | 1 | 2 | 4 | 3 |
+---+---+---+---+    +---+---+---+---+
| . | . | 2 | . |    | 3 | 4 | 2 | 1 |
+===+===+===+===+ -> +===+===+===+===+
| . | 3 | . | . |    | 4 | 3 | 1 | 2 |
+---+---+---+---+    +---+---+---+---+
| . | . | . | 4 |    | 2 | 1 | 3 | 4 |
+---+---+---+---+    +---+---+---+---+
```

The solution grid is not the one go-pflow's sample prints. That sample pairs this puzzle with `2 3 1 4` and `4 1 3 2` as its last two rows, a grid whose rows, columns and blocks are all valid but which has a 2 at (3,3) where the puzzle gives a 4. The grid above is the one the search below reaches, and the search finds no other.

## Rules as Arcs

Give each cell an `Open` token, marked while the cell is empty, and give each digit that could go in it a transition. The rule rides on the transition. A digit may appear once in a row, once in a column and once in a block, so each (row, digit), (column, digit) and (block, digit) pair gets one token (`Row0_2`, `Col1_2`, `Blk0_2`) meaning that a 2 is still free in that row, column or block, and the transition consumes it. Writing a 2 at (0,1) looks like this:

```
D2_01   (write a 2 at row 0, column 1)
  inputs:  Open01, Row0_2, Col1_2, Blk0_2
  outputs: Put2_01, Done01
```

`Put2_01` is the history place of Chapter 6, recording which digit went where; `Done01` records only that the cell is filled. Once `D2_01` fires, `Row0_2`, `Col1_2` and `Blk0_2` are spent, so every other transition that writes a 2 into row 0, column 1 or block 0 has an input missing. Nothing checks the placement after the fact and rejects it: at that marking, the second 2 is not a move.

The puzzle is a marking, not part of the net. For each given, the net starts with its `Open` token absent, its `Put` and `Done` places marked and the three free-digit tokens it would use already spent: the 1 at (0,0) leaves `Row0_1`, `Col0_1` and `Blk0_1` unmarked and `Put1_00` and `Done00` marked. Another puzzle is another initial marking of the same net.

`Solve` is a plain conjunction: one input arc from each of the 16 `Done` places and one output arc into `solved`. The disjunction "this cell holds some digit" is four transitions, one per digit, feeding one `Done` place. Every arc has weight 1, and the net has no read arc, inhibitor arc, guard or capacity, so it sits on the ordinary-arcs side of the boundary described in [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries). It has 145 places, 65 transitions and 401 arcs.

The rule is also a conservation law. For a row and a digit, the free token plus the `Put` places for that digit across the row's cells always sum to 1: the token is either still there or has become a placement. The same holds for each column and block, 48 sums in all for the 4×4 net (three kinds of line, four lines, four digits). By the arcs, every transition leaves every sum unchanged, so no reachable marking has a digit twice in a row, column or block, whatever order the moves are tried in. This is the shared-token device that keeps two lights from both being green in [Chapter 1: A Model You Can Check](ch01-why-petri-nets.md), applied to a digit instead of an intersection. It also shows what a marking with a token in `solved` is: all 16 cells hold a digit and no line repeats one, so by counting each line holds every digit once. We argued that from the sums; the search below confirms it for this puzzle.

### What We Ran

[`examples/ch07-sudoku-arcs/check.py`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch07-sudoku-arcs/check.py) in the book's repository is one file of standard-library Python. It builds the net from the rules and the sample puzzle's marking and fires it by the generic rule (consume from every input, produce to every output), with nothing puzzle-specific in the search. We ran it and read these results.

- Counts and sums: 145 places, 65 transitions, 401 arcs. Each of the 48 sums is 1 at the start and is unchanged by every transition.
- Search: every firing sequence from the sample marking reaches 10,899 distinct markings. 80 of them are dead ends, where nothing is enabled and `solved` is empty, and exactly one has a token in `solved`; its grid is the solution above.
- Deleted arcs (`python3 check.py mutants`, from about one minute to four depending on the machine and its load: 2 min 19 s and 3 min 47 s of wall-clock time, 101 s and 174 s of CPU, in two runs of ours with other work on the machine): for each of the 144 ways to delete one row, column or block arc from one of the 48 write transitions of the 12 open cells, the sums fail in all 144, while the search still finds exactly one valid solved marking in all 144.

A dead end is a partial filling in which an earlier legal choice left some cell with no digit it may take. The net forbids bad moves without choosing good ones: reaching `solved` is a search, and what the arcs add is that a wrong turn ends in a dead end and never in a filled but invalid grid.

The last result says how far each check reaches. The search covers one puzzle with one encoding. This puzzle has a unique solution, and the search saw none of the 144 missing arcs; we read that as the other arcs covering the gap, and the script tries no other puzzle. The sums are a statement about the arcs themselves and notice every one of the 144 deletions. We repeated the structural check on the 9×9 build with `python3 check.py 9x9`, which builds go-pflow's 30-clue sample (`getSamplePuzzle(9)` in the same `main.go`) and prints 1,135 places, 730 transitions, 4,456 arcs, 4 inputs on every write transition and 243 sums, all preserved. We did not search the 9×9 state space, and we did not run an ODE on either net.

## The Same Rules as Collectors

go-pflow's Sudoku example writes the rules the other way. Its generator, `createODENet` in [`examples/sudoku/cmd/model.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/cmd/model.go), follows the shape of Chapter 6: a place per cell whose token means "empty"; a transition per empty cell and digit that spends that token and marks a history place such as `_D2_01` ("digit 2 is at (0,1)"); and constraint collectors that feed `solved`. The nets it produced are committed beside it as [`sudoku-4x4-ode.jsonld`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/sudoku-4x4-ode.jsonld) and [`sudoku-9x9-ode.jsonld`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/sudoku-9x9-ode.jsonld). The node names below are the committed ones (`P01`, `D2_01`, `Block00_Complete`); the current generator writes a separator between row and column (`P0_1`, `D2_0_1`) for the same structure.

A digit transition there has one input arc, from its cell, and one output arc, to its history place. Nothing from the cell's row, column or block touches it, so `D1_01` is exactly as enabled as `D2_01`, and the net does not stop a second 1 being written into row 0. Whatever constraint the model carries lives in 12 collectors: 4 rows, 4 columns and 4 blocks, each with one output arc into `solved`, whose capacity is 12. The intent is that `Row0_Complete` fires when row 0 contains 1, 2, 3 and 4. The generator wires it to every history place in the row, 4 digits × 4 cells = 16 input arcs:

```
_D1_00  _D2_00  _D3_00  _D4_00  -->
_D1_01  _D2_01  _D3_01  _D4_01  -->  Row0_Complete --> solved
_D1_02  _D2_02  _D3_02  _D4_02  -->
_D1_03  _D2_03  _D3_03  _D4_03  -->
```

A transition is enabled only when every input place holds a token, so this collector asks every cell of the row to hold every digit at once. A cell has one token to give, so on any legal fill exactly 4 of the 16 places are marked, and the collector stays disabled. As built, `solved` cannot leave 0. The counts check against the committed net: 81 places (16 cells, 64 history places, `solved`), 60 transitions (48 digit moves, 12 collectors) and 300 arcs.

The tic-tac-toe collectors of Chapter 6 do not have this problem, because a win line is a plain conjunction: X at three named cells, three input arcs. "Row 0 is complete" is a conjunction over digits of a *disjunction* over cells (a 1 is in some cell of the row, and a 2 is, and so on), and a transition's enabling rule is a conjunction over its inputs. Wiring every (digit, cell) pair as an input turns the disjunction into a conjunction. The arcs net above puts the disjunction in an intermediate place, `Done`, that four transitions feed.

go-pflow's rate law sets a transition's flux to its rate times the product of its input places' token counts, and to 0 outright if any input is at or below 0 ([`solver/ode.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/solver/ode.go)). Every row, column and block of the sample puzzle contains one given cell. A given cell has no digit transitions, so three of its four history places are 0 for all t, and every collector over that row, column or block has them among its inputs. Every collector's flux is therefore 0 from the first step, whichever move was tried.

The history layer cannot separate the candidates either. The four digit transitions out of an empty cell share one input and one rate (`SetRates` gives every transition 1.0 unless overridden, [`petri/net.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/petri/net.go)), so the ODE splits the cell's token evenly among its four history places, and with the collectors inert nothing connects one cell to another. The tic-tac-toe method of ranking a move by the flow it sends toward `solved` therefore scores every candidate 0 on this net. At (0,1) the rules exclude 1 (row 0 already has it) and 3 (column 1 has it) and leave 2 and 4; the net has all four enabled by the same token and cannot tell them apart. We derived this by reading the generator and the solver against the committed net; the simulation was not re-run.

Nothing in go-pflow's repository ranks a Sudoku move. The example's [README](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/README.md) does describe the method: under its heading on ODE win detection it lists comparing digit placements by their effect on `solved`, and points to an `ODE_ANALYSIS.md` that is not in the repository at this tag. The benchmark in [`sudoku_bench_test.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/examples/sudoku/cmd/sudoku_bench_test.go) times Tsit5 solves of this net with a looser absolute tolerance (1e-4 against the default 1e-6) and a larger first step (0.2 against 0.01) and discards the result, and the example's `--analyze` flag prints a description of the method without calling the solver.

## Scaling from 4×4 to 9×9

| | 4×4 | 9×9 |
|---|---|---|
| Collector net (go-pflow, committed): places | 81 | 811 |
| transitions | 60 | 486 |
| arcs | 300 | 3,132 |
| inputs per collector | 16 | 81 |
| capacity of `solved` | 12 | 27 |
| Arcs net (`check.py`): places | 145 | 1,135 |
| transitions | 65 | 730 |
| arcs | 401 | 4,456 |
| inputs per write transition | 4 | 4 |

The committed 9×9 net is built for go-pflow's 30-clue sample, so it has 51 empty cells and 459 digit transitions; with the 27 collectors that makes the 486 transitions in the table. Every row, column and block of that puzzle also contains a given, so its collectors are starved as the 4×4 ones are. The arcs net has one build per grid size, and the puzzle is its marking.

## What Carries Over

The arcs net suggests a layering for constraints of the all-different kind, which is what Sudoku's rules are:

1. Variables become places: a cell is open, then done.
2. Domain values become transitions, one per variable and value.
3. Each all-different group gets one token per value, which every transition that would put that value into the group consumes.
4. A solution is a marking in which every variable's done place is marked.

A rule of the other kind, "some cell holds X", is a disjunction and needs an intermediate place to be enabled on, as `Done` does for "some digit". N-queens has the first kind: a queen at (r, c) would consume a token for its row, its column and its two diagonals. We have not built it. Whether a continuous relaxation of the arcs net separates 2 from 4 at (0,1) is untested; on the collector net every score is 0.

The collector net kept the rule in a check that had to fire, and its wiring let that check fail silently: `solved` stayed at 0, which is also what an unsolved puzzle looks like. The arcs net keeps the rule in the enabling condition of every move, where the 48 sums can be read off the arcs without a run, and the run we did make tests only that the net can still reach a solution. [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md#why-the-cut-is-structural) draws the same line for the slots of a block editor, between a constraint the structure holds and a check someone can skip.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Breakfast order](https://pflow.xyz/?cid=z4EBG9j5JYp1XR8paBuTFMwFswR3AF78NFQhgGwZCWncQRQNDfE): [Write-once place](https://ontology.pflow.xyz/term/write-once-place)

<!-- /Try it -->
