# Complex State Machines — Texas Hold'em

**Learning objective**: Read what a five-seat, four-street process holds in its arcs, phase order and turn order, and where the structure stops: guards, chips and roles.

The earlier chapters each used a focused subset of net features: resources, alternating turns, constraints, optimization, chemistry. Texas Hold'em asks for several at once: sequential phases, multi-player turn control, role-based permissions, conditional betting, and event sourcing for audit trails.

The model in this chapter is a tutorial Hold'em net of five seats and four streets, 18 places and 32 transitions, declared as one JSON document in the source of a service that is now retired. An application generator produced an event-sourced Go service and a browser demo from it. The model, the generated code and the demo are private or retired, so what this chapter says about them is stated by the author and cannot be re-run by a reader. What a reader can re-run is a net we rebuilt from the chapter's own listing ([A Reconstruction You Can Run](#a-reconstruction-you-can-run)); the invariants below are the author's, first derived by hand from the private model's full arcs, which this chapter prints only in part (stated, not checked here), and on the reconstruction they are a consistency check, as that section says. Chips, bet sizing and the winner do not fit into this net, and the chapter marks where the structure stops.

## The Challenge

Poker has intricate state: sequential phases, turns that skip the folded, actions (fold, check, call, raise) whose preconditions involve chips and bets, a dealer role, and a log that has to support replay. A Petri net makes the parts it can carry explicit: where a rule is in the structure, an illegal move is not enabled rather than checked for at runtime. The rest of this chapter shows how far that reaches in this model.

## Phase Places

The core flow is a **WorkflowNet** — a sequential state machine where a single token traces a path through phases:

```
waiting -> preflop -> flop -> turn_round -> river -> showdown -> complete
```

Each phase is a place. Phase transitions move the game forward:

```
preflop --> deal_flop --> flop
             ^
betting_done +
```

The `deal_flop` transition requires two things: a token in `preflop` (we're in that phase) and a token in `betting_done` (the betting round is over). Both must be present for the transition to fire, so cards are not dealt mid-betting. "Over" is narrower than in real poker: `betting_done` is produced by seat 4's action, so each street is exactly one orbit of the table, p0 through p4, and a raise does not reopen the action to seats that already acted. Re-raise loops are not in this net.

The phase token is a cursor — exactly one phase place holds a token at any time. The P-invariant:

$$M(\text{waiting}) + M(\text{preflop}) + M(\text{flop}) + M(\text{turn\_round}) + M(\text{river}) + M(\text{showdown}) + M(\text{complete}) = 1$$

Reading the arcs, every one of the 32 transitions either moves one token along this chain or leaves it untouched. The chapter prints the arcs of only a few of them (`deal_flop` above, a check, a fold and a skip below), so for the rest this is the author's reading of the private model, stated and not checked here; on the reconstruction, where we chose the phase arcs ourselves, the solver run later in the chapter returns this sum as a consistency check and no more. This is the WorkflowNet property, mutual exclusion, and it holds on the arcs as described: the game is always in exactly one phase.

## Turn Tokens

Each player has a **turn place**: `p0_turn`, `p1_turn`, ..., `p4_turn`. When it's Player 0's turn, only `p0_turn` holds a token. Player actions consume their turn token and produce the next player's. From the model file:

```
p0_check:
  inputs:  [p0_turn, p0_active]
  outputs: [p0_active, p1_turn]
```

Player 0 can only check when two conditions hold: it's their turn (`p0_turn` has a token) AND they're still in the hand (`p0_active` has a token). Checking hands the active token back and moves the turn token to Player 1. Call and raise have the same arcs.

This is the turn control mechanism from tic-tac-toe ([Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md)), generalized from the `x_turn`/`o_turn` pair of its tournament net, where one turn token passes back and forth, to a ring of five turn places. The turn order is a conservation law of the net. Reading the arcs, every transition preserves

$$M(\text{waiting}) + \sum_{i=0}^{4} M(p_i\text{\_turn}) + M(\text{betting\_done}) + M(\text{showdown}) + M(\text{complete}) = 1$$

so at most one seat holds the turn at any reachable marking. A player action moves the token from one seat to the next (seat 4 hands it to `betting_done`), each deal transition turns `betting_done` back into `p0_turn`, and the phase transitions at either end of the hand pass it through `showdown`, `complete` and `waiting`. As with the phase invariant, the printed arcs are examples and the rest are described, so for the private model this is the author's reading, and the solver run below returns it for the reconstruction as a consistency check.

### Folding and Skipping

When a player folds, their `p_active` token is consumed:

```
p2_fold:
  inputs:  [p2_turn, p2_active]
  outputs: [p3_turn]
  // Note: p2_active is NOT returned
```

A folded seat has no active token, so its fold, check, call and raise are all disabled. Only the skip transition, which needs nothing but the turn token, can pass the turn along:

```
p2_skip:
  inputs:  [p2_turn]  // No p2_active required
  outputs: [p3_turn]
```

The model declares no guard on the skip, and its description reads "Skip player 2 (all-in/eliminated)". So `p2_skip` is also enabled for a seat that is still in the hand: nothing in the net forces an active player to act rather than pass. Restricting the skip to folded seats needs the net to see that a seat is out, and an input arc cannot test for the absence of `p2_active`. Two devices would do it: an inhibitor arc from `p2_active`, a contextual arc outside the incidence matrix ([Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries)), or a guard. A third stays inside the free structure: the complement place of [A Defect in the Arcs](#a-defect-in-the-arcs) below, a `p2_folded` that fold sets and that skip takes and returns, so that with the seat sum `p2_active + p2_folded = 1` the skip is enabled only while the seat is out, on ordinary weight-1 arcs. The model has none of the three, and the patched reconstruction adds that place for another purpose and leaves the skips as they were. So what holds on the arcs is that a folded seat can only pass, not that an active seat must play.

## Betting Conditions as Guard Expressions

Some actions require conditions beyond token availability. **Guards** from [Chapter 4: The Token Language](ch04-token-language.md) handle this. This model declares none; the generated README's transition table showed `-` in the Guard column for all 32 transitions. The guard a raise would need looks like this (a sketch in Chapter 4's syntax, not from the model):

```lisp
(action p0_raise
  :guard {bets[0] >= current_bet && chips[0] >= raise_amount})
```

It would require the player to have matched the current bet and to hold enough chips. In the demo, chip stacks, bets, blinds and the pot lived in the browser's JavaScript state, not in the net.

Guards add business logic without changing the net's structure: the net handles *what can happen*, guards handle *when*. A guard can only disable a firing the structure allows, so every marking the guarded net reaches is also reachable without guards, and invariants and mutual exclusion proved from the net alone still hold. Deadlock freedom does not carry over the same way: a guard that is never true disables a transition the structural analysis counted on.

### The Full Action Set

Each player has four actions. Fold consumes the active token; check, call and raise return it, and all four move the turn to the next seat. What separates check from call from raise (no outstanding bet, sufficient chips, bet matched) is poker condition that this model leaves to code. Five players × four actions = 20 player transitions, plus 5 skip transitions, plus 7 phase transitions (start, deal flop/turn/river, showdown, determine winner, end hand). Total: **32 transitions**.

## The Model Structure

The full model:

```
Places (18):
  waiting, preflop, flop, turn_round,     -- Phase places
  river, showdown, complete
  p0_turn, p1_turn, p2_turn,              -- Turn tokens
  p3_turn, p4_turn
  p0_active, p1_active, p2_active,        -- Active markers (initial 1)
  p3_active, p4_active
  betting_done                            -- Sync signal

Transitions (32):
  start_hand, deal_flop, deal_turn,        -- Phase transitions
  deal_river, go_showdown,
  determine_winner, end_hand
  p0_fold, p0_check, p0_call, p0_raise,   -- Player 0 actions
  p1_fold, p1_check, p1_call, p1_raise,   -- Player 1 actions
  ...                                      -- (5 players x 4 actions)
  p0_skip, p1_skip, ...                    -- Pass the turn (needs only pN_turn)
```

### A Reconstruction You Can Run

[`examples/ch10-holdem-reconstruction/holdem-as-described.json`](https://github.com/pflow-xyz/book-pflow-xyz/blob/main/examples/ch10-holdem-reconstruction/holdem-as-described.json) in the book's repository is a net we built from the listing above: 18 places, 32 transitions and 112 arcs, all of weight 1, with `waiting` and the five `pN_active` places marked. The listing does not print every phase arc, so we inferred the arcs of the seven phase transitions from the two invariants and the prose (`betting_done` is produced by seat 4's action, each deal returns the turn to `p0_turn`, `end_hand` refills every `pN_active`). The file models the net as this chapter describes it, not the private file. Its content ID, which we recomputed with the `pflow_cid` tool, is `z4EBG9j6VjvxvNLproEy2HECKkjyY1Jokbq34jq4UceNFrqUeBT`.

The `pflow_invariants` tool returns exactly two P-invariants for it, the phase sum and the turn-ring sum above, each valued 1, and reports `structurally_bounded: false`. The two sums are a consistency check on the description and nothing more, because we chose the phase arcs to fit them. The unboundedness is different: it follows from arcs the chapter states directly.

### A Defect in the Arcs

One defect is visible in the arcs. `end_hand` puts a fresh token into every `pN_active` without consuming the old one, and check, call and raise return the active token they take. So a seat that played a hand to the end starts the next hand with two active tokens; a single fold then leaves it with one, and on the next street that seat can check, call or raise again. The active places are not 1-bounded across hands, which is what the solver's `structurally_bounded: false` says.

The fix is to restore only the seats that folded, and the arcs can do that without a check. Let each fold also put a token into a new place `pN_folded`, add a transition `pN_rejoin`, enabled only while `waiting` is marked, that moves it back to `pN_active`, and drop `end_hand`'s five arcs into the `pN_active` places. Each seat then carries the sum `pN_active + pN_folded = 1`: in the hand or out of it, never both and never neither. The first version holds the rule in a refill that nothing constrains; the second holds it in a sum the arcs preserve.

We did not patch the private model. We patched the reconstruction (`holdem-patched.json` beside it: 23 places, 37 transitions, 132 arcs), and `pflow_invariants` returns the five seat sums besides the two above and reports the net structurally bounded. The patch leaves one rule open: nothing forces a folded seat to rejoin before the next `start_hand`, so a seat that has not rejoined sits out the next hand.

### Role-Based Access Control

The model's `access` block restricts the seven phase transitions (`start_hand` through `end_hand`) to a `dealer` role and declares `admin` as inheriting from `dealer`. There are no per-seat roles. Nothing in the model binds `p0_raise` to the person in seat 0, so any caller can fire any seat's action while that seat holds the turn token. Enforcement was also thinner than the declaration: the generated example passed its permission middleware an empty rule list, and its router applied only an optional authentication middleware. The roles were a declaration the runtime did not enforce.

## Event Sourcing for Audit Trails

Every transition in the model named an event type (`p0_raise` → `p0_raised`, `deal_flop` → `flop_dealt`), and every firing in the generated service appended one event to an event store. This is the event-sourcing pattern of [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md): each event is a transition firing, each state is a marking, and replay is the firing rule applied in sequence. Three facts are specific to this service, and all three are our record of code that is retired and not public, so they are stated and not checked. An endpoint replayed the stream up to a given version. `Execute` in the generated aggregate refused any transition that could not fire from the current marking before it appended an event, so a firing that was not enabled cannot appear in the log. And the routes included a truncate endpoint, listed as Undo in that record, that discarded every event after a target version. We give it as something that route did, not as a feature of the generator, and nothing a reader can fetch confirms it. If it behaved as recorded, it rewrote the stream, and the log was append-only only as long as nobody called it.

## Hand Strength Lives Outside the Net

The demo ranked actions with a small separate net per decision, whose marking and rates came from card heuristics and whose output was blended with fixed weights and hand-written expected-value formulas. The ranking therefore came from the heuristic, not from the topology of the 18-place game net. That is the opposite of tic-tac-toe ([Chapter 6](ch06-game-mechanics.md)), where the ODE runs on the game net itself. Hidden information, the opponents' hole cards, is modeled by neither net. Poker hand ranking returns in [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md#what-belongs-in-the-marking), as a question of what belongs inside a net and what belongs outside it.

## Compositional Design

The model combines a WorkflowNet for the phase sequence, a GameNet for turn control and player actions, and roles in the `access` block. Two patterns a full poker engine needs are not in the net: a **ResourceNet** for chips (bets, the pot, conservation of total chips) and **guards** for conditional betting. In this model both lived in frontend code.

The patterns that are present each carry a property you can check from the arcs: the phase sequence gives mutual exclusion (one phase at a time), and turn control gives at most one seat holding the turn. The `betting_done` place links them, connecting turn control to phase advancement, and both invariants above hold in the linked net, stated by the author for the whole model and returned by the solver on the reconstruction, where we chose the phase arcs to fit them. This is the shape of the assume-guarantee reasoning from [Chapter 4](ch04-token-language.md): verify components in isolation, check only the boundaries. Here the two components share a place, and [Appendix E](appendix-e-categorical-foundations.md#composition-preserves-safety-not-liveness) explains why gluing along a place needs that boundary check rather than getting the invariants for free.

In this model, keeping phase order and turn order in the arcs buys an invariant for each, a replayable log in which every entry was an enabled firing, and a structure in which defects such as the `end_hand` refill can be found by reading the arcs. Adding rules such as side pots or all-in needs the chip arithmetic in the net or in guards first; the model does not yet show that this can be done without the net growing out of proportion.
