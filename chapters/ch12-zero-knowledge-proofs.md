# A Firing, Proved — Zero-Knowledge Proofs

**Learning objective**: Turn one firing of a net into a statement a third party can check without seeing the marking, and say what it leaves visible and does not establish.

Every Petri net model in this book has been transparent — all token counts visible to all participants. The coffee shop owner sees inventory levels. Both tic-tac-toe players see the board. The hospital monitor sees patient states. But some applications require privacy. A voter should prove they cast a valid ballot without revealing their choice. A financial institution should verify a transfer is valid without exposing account balances. A player should prove their move is legal without revealing their strategy.

A net is already a formal specification of valid state transitions, so a proof system can be pointed at it directly. The circuit's per-net inputs are generated from the net, which makes a proof one more thing derived from a model, beside a simulation or an invariant check. go-pflow's own account of what a model can be asked puts it last: a cryptographic rung, whether a third party can verify an execution without trusting the party that ran it, after well-formedness, invariants, behavior, dynamics and comparison with logs ([`docs/MODEL-CORRECTNESS.md`](https://github.com/pflow-xyz/go-pflow/blob/main/docs/MODEL-CORRECTNESS.md)). We write the circuit out by hand first so that each constraint can be read, and then show it generated.

## The Statement Being Proven

Every ZK proof in this system proves one statement:

> "I know a valid marking that, when transition T fires, produces the claimed next state."

More precisely:

1. The **pre-state root** (a hash) matches a specific private marking
2. The **post-state root** matches a specific private marking
3. The chosen **transition was enabled** — all input places had sufficient tokens
4. The **marking change follows the net** — post = pre + delta, where delta comes from the net topology

The verifier sees only the two state roots and the transition ID. The token counts are not inputs to verification; whether they stay hidden depends on what else is public, which [What ZK Doesn't Hide](#what-zk-doesnt-hide) takes up.

What the statement certifies is consistency with the net as declared: this firing, from a marking that matches this root, is one the net allows. Whether the net is the right model of the game or the ledger is outside what these proofs check.

### Public vs. Private

| | What | Who Sees It |
|-|------|-------------|
| **Public** | Pre-state root (hash) | Everyone |
| **Public** | Post-state root (hash) | Everyone |
| **Public** | Transition ID | Everyone |
| **Private** | Pre-marking (all token counts) | Prover only |
| **Private** | Post-marking (all token counts) | Prover only |

The state roots are commitments. They bind the prover to a specific marking without revealing it.

## State Commitment via MiMC Hashing

The hash function matters. Inside a ZK circuit, every operation becomes arithmetic constraints on a finite field. SHA-256 is built from bitwise operations, each of which must be decomposed into bits, and is commonly quoted at roughly 25,000 constraints per compression (a literature figure, not measured here). **MiMC** (Minimal Multiplicative Complexity) is designed for arithmetic circuits: it operates over the same finite field the circuit uses. gnark's BN254 MiMC absorbs one field element at a time, running 110 rounds of $x \mapsto x^5$ on each, and each round costs three multiplications ([`encryptPow5`](https://github.com/Consensys/gnark/blob/v0.14.0/std/internal/mimc/encrypt.go) in gnark v0.14.0, the version the circuit code below pins; 110 rounds is `mimcNbRounds` in gnark-crypto's `bn254/fr/mimc`). That is 330 constraints per element, so hashing a marking of $N$ places costs $330N$. The figure is derived from the code. As a check we compiled a scratch circuit that hashes $N$ values and asserts the result equals a public root: under gnark v0.14.0 it has 1,321 constraints for $N = 4$ and 10,891 for $N = 33$, which is $330N$ plus one, presumably the equality assertion.

The hash used throughout this chapter is `petriMimcHash` in the circuit template of go-pflow's [`zkcompile/petrigen`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/templates.go) package:

```go
func petriMimcHash(api frontend.API, values []frontend.Variable) frontend.Variable {
    h, _ := mimc.NewMiMC(api)
    for _, v := range values {
        h.Write(v)
    }
    return h.Sum()
}
```

The state root is:

$$\text{stateRoot} = \text{MiMC}(\text{marking}[0], \text{marking}[1], \ldots, \text{marking}[N-1])$$

Inverting MiMC is believed to be infeasible, so the root binds the prover to one marking. It hides that marking only conditionally: the root carries no random salt, so anyone who can list the candidate markings can hash each one and compare. A net with a small reachable set, like tic-tac-toe's, offers no protection by the hash alone.

## The Circuit in Five Steps

The gnark circuit for a Petri net transition proof has five steps. Each adds constraints that the prover must satisfy. The excerpts below are from `PetriTransitionCircuit.Define` in the same template, which `petrigen` emits for every model, adding a guard block when the model has guards. A hand-built tic-tac-toe circuit had the same five steps, by the author's account; its source is not public, so the template is what we read.

### Step 1: Hash the Pre-Marking

Compute the MiMC hash of every place's token count and assert it equals the public pre-state root:

```go
preRoot := petriMimcHash(api, c.PreMarking[:])
api.AssertIsEqual(preRoot, c.PreStateRoot)
```

This binds the private marking to the public commitment. The prover can't lie about what state they started from.

### Step 2: Hash the Post-Marking

Same check for the post-state:

```go
postRoot := petriMimcHash(api, c.PostMarking[:])
api.AssertIsEqual(postRoot, c.PostStateRoot)
```

Now both states are committed.

### Step 3: Compute the Delta from Topology

From the transition ID, look up the Petri net topology to build a delta vector. The topology is **baked into the circuit as constants** — the incidence matrix encoded as input/output lists:

```go
for t := 0; t < NumTransitions; t++ {
    isThis := api.IsZero(api.Sub(c.Transition, t))

    for _, p := range Topology[t].Inputs {
        deltas[p] = api.Sub(deltas[p], isThis)
    }
    for _, p := range Topology[t].Outputs {
        deltas[p] = api.Add(deltas[p], isThis)
    }
}
```

The `isThis` variable is 1 for the selected transition and 0 for all others. This multiplexes over all transitions without branching — arithmetic circuits can't branch, so we compute all possibilities and select. Only the chosen transition's delta contributes to the result.

### Step 4: Assert Marking Change

For every place, check that the post-marking equals the pre-marking plus the delta:

```go
for p := 0; p < NumPlaces; p++ {
    expected := api.Add(c.PreMarking[p], deltas[p])
    api.AssertIsEqual(c.PostMarking[p], expected)
}
```

This ensures the marking changed exactly as the topology dictates, with no token appearing or vanishing anywhere else. Each listed place moves by exactly one token, so every arc has weight 1, and the generator reads no arc weights, as the closing section shows. The ERC-20 circuit later in the chapter replaces the 1 with an amount.

### Step 5: Assert Enabledness

Every input place of the selected transition must hold at least one token (excerpt, comments trimmed):

```go
for p := 0; p < NumPlaces; p++ {
    isInput := frontend.Variable(0)
    for t := 0; t < NumTransitions; t++ {
        isThis := api.IsZero(api.Sub(c.Transition, t))
        for _, inp := range Topology[t].Inputs {
            if inp == p {
                isInput = api.Add(isInput, isThis)
            }
        }
    }
    diff := api.Sub(c.PreMarking[p], isInput)
    api.ToBinary(diff, 8) // pre[p] - isInput must be non-negative
}
```

`isInput` is 1 when place `p` is an input of the selected transition and 0 otherwise. `ToBinary` decomposes `pre[p] - isInput` into 8 bits. If an input place were empty, the difference would wrap to a huge field element, the decomposition would fail, and no proof could be generated. This is the standard gnark pattern for range checks: decompose into bits to prove non-negativity. Because the check runs on every place, it also bounds every pre-marking count to at most 256, in line with the `uint8` marking type that the generated `petri_state.go` declares.

## Topology as Circuit Constants

The central property of this approach is that **the Petri net topology is baked into the circuit as constants**. For the order workflow built in the closing section, this is the `Topology` that the generator wrote into `petri_state.go` when we ran it (formatted with `gofmt`):

```go
var Topology = [NumTransitions]ArcDef{
    Approve: {Inputs: []int{0}, Outputs: []int{1}},
    Ship:    {Inputs: []int{1}, Outputs: []int{2}},
    Cancel:  {Inputs: []int{0}, Outputs: []int{3}},
}
```

This means:

1. The circuit contains no application-specific logic. The same `Define()` method works for any net whose arcs have weight 1; guards add a generated block of their own ([Chapter 14](ch14-on-chain-verification.md)).
2. Topology changes require recompilation. Adding a place or transition means a new trusted setup.
3. The circuit is auditable. Anyone can inspect the topology to check that it matches the claimed rules.

The circuit encodes net semantics: hash the marking, compute the delta from topology, assert the change, check enabledness. The application's rules live in the net, and a proof certifies that one firing followed them.

## Groth16 Proofs

The proving system is Groth16, implemented by gnark. It needs a trusted setup for each circuit, and in return its proofs are three curve points (two in G1, one in G2) and its verification time does not grow with the size of the circuit, apart from a term linear in the number of public inputs. For BN254, gnark can also write the verifier as a Solidity contract (`VerifyingKey.ExportSolidity` in `backend/groth16/bn254`).

The proof size follows from its shape: on BN254 a compressed G1 point is 32 bytes and a G2 point 64, so $2 \times 32 + 64 = 128$. gnark's own serialization is a little larger. In a scratch run, `WriteTo` wrote 164 bytes for a proof of the order workflow of the closing section: the 128 for the three points plus 36 for the commitment fields that gnark's proof type also carries, a length prefix and one more point (read from gnark v0.14.0's `marshal.go`). Verification off-chain is typically a matter of milliseconds, a literature figure we did not benchmark. PLONK-style systems trade the per-circuit setup for a universal one at the price of larger proofs, and hash-based systems such as STARKs need no setup and larger proofs still; we measured neither here, and the rest of the book uses Groth16 only.

For applications with small, fixed circuits and many proofs, such as games or token transfers, small proofs and cheap verification usually outweigh the cost of a per-circuit setup.

## ZK Tic-Tac-Toe: A Complete Example

The ZK build of tic-tac-toe uses the third of the three nets that [Chapter 6](ch06-game-mechanics.md) names, a variant with 33 places and 35 transitions. Chapter 6's first net has 30 places and 34 transitions and keeps the turn in one `Next` place; its tournament net, with 34 and 35, and this variant keep it in separate `x_turn`/`o_turn` places beside a `game_active` flag. That net is public. pflow-rs ships it as `build_game_net` in [`crates/pflow/examples/zk_tictactoe.rs`](https://github.com/pflow-xyz/pflow-rs/blob/main/crates/pflow/examples/zk_tictactoe.rs), and running the example (pflow-rs at commit `1a6a830`, 30 November 2026) printed `Game net: 33 places, 35 transitions, 236 arcs`. That example proves its moves with a different stack from this chapter's, arkworks Groth16 over BN254 with Poseidon state roots (it printed `Proof system: groth16-bn254` and a 128-byte proof for each move), and we did not run it against the gnark circuits below. What is not public is the author's hand-built gnark circuits for it. The circuits below are the ones `petrigen` generates from it, and there are two, both encoding the full net:

**PetriTransitionCircuit** proves a move is legal. It's the general circuit described above — works for any transition in the net. Used for every move.

**PetriReadCircuit** proves that a named place holds a token, which is how a win is proved with the generated circuits. The win condition is already in the Petri net topology (win-detection transitions from Chapter 6 fire when three cells align), so the circuit only has to show that the `win_x` or `win_o` place has a token. The generated circuit takes the place as a public `TargetPlace` (comments trimmed):

```go
func (c *PetriReadCircuit) Define(api frontend.API) error {
    root := petriMimcHash(api, c.Marking[:])
    api.AssertIsEqual(root, c.StateRoot)

    tokens := frontend.Variable(0)
    for p := 0; p < NumPlaces; p++ {
        isTarget := api.IsZero(api.Sub(c.TargetPlace, p))
        tokens = api.Add(tokens, api.Mul(c.Marking[p], isTarget))
    }
    api.ToBinary(api.Sub(tokens, 1), 8)

    return nil
}
```

The generated circuit leaves one thing to the application: restricting `TargetPlace` to `win_x` or `win_o`. Without a restriction a prover could name any marked place, an occupied cell for instance, as the winner. The hand-built tic-tac-toe circuit added four lines for this (stated by the author; its source is not public), and a verifier of any application built on the generated circuit has to check the public `TargetPlace` itself.

Because the game logic lives in the net topology, the transition circuit knows nothing about tic-tac-toe, and the read circuit knows only which place index it is asked about. Change the topology constants and you get ZK proofs for a different game.

The hand-built circuits had tests for a full game won by X, for a witness that fires an X move on O's turn, and for a win claimed after two moves. Those tests are not public and were not re-run for this chapter, so they are stated, not checked. The public, generated tests are described in the closing section.

### Constraint Counts

The tests that petrigen generates compile both circuits but do not print `GetNbConstraints`, so no test of the generated circuits logs a count (go-pflow's `zkcompile` tests do log counts for the hand-written circuits they build), and the counts of the author's hand-built tic-tac-toe circuits are not public. We generated the circuits for the public 33-place, 35-transition net and compiled them in a scratch program (gnark v0.14.0, go-pflow's main as of 30 November 2026): `PetriTransitionCircuit` has 24,492 constraints and `PetriReadCircuit` 10,999, of which 10,891 are the hash and its equality assertion, the figure of the scratch circuit above. Those are generated circuits, not the hand-built ones, and the generated circuit is for a net with weight 1 on every arc, as the limits below explain. What can be read off the code for the transition circuit:

| Component | Constraints | Source |
|-----------|-------------|--------|
| MiMC hash (pre) | $33 \times 330 = 10{,}890$ | 33 elements at 330 each (derived above) |
| MiMC hash (post) | $10{,}890$ | same |
| Delta accumulation | none of its own | additions are linear and fold into the constraints that use them |
| Transition selectors | 35 `IsZero` calls in step 3, a further $33 \times 35$ in step 5 | per-call cost not measured |
| Marking assertion | 33 | one `AssertIsEqual` per place |
| Enabledness | 33 eight-bit decompositions | one `ToBinary(·, 8)` per place |

The two hashes dominate: about 21,780 of the measured 24,492, which leaves about 2,700 for the other rows. Only the hash rows are checked on their own, by the scratch circuit above, which hashes 33 values in 10,891 constraints; the other rows are not measured one by one. Proving and verification times for the generated circuits have not been benchmarked for this chapter. The circuit compiles once, and proofs are generated per move.

### The Game Protocol

A ZK tic-tac-toe game runs roughly as follows (a sketch of the protocol, not code):

```
Initial: state_hash = hash(empty_board)

Round n:
  1. Current player fires transition locally (computes new marking)
  2. Computes new_state_hash = MiMC(new_marking)
  3. Generates Groth16 proof: (old_hash, new_hash, transition_id, proof)
  4. Opponent verifies proof
  5. If valid: state_hash = new_hash, continue
  6. If invalid: cheating detected, game forfeited
```

The opponent knows *which* transition fired, because the move is public. Win detection is a separate proof demonstrating that a win place has a token. What the opponent can and cannot learn about the board is taken up in [What ZK Doesn't Hide](#what-zk-doesnt-hide) below.

## Beyond Games: Token Transfers

The same circuit structure handles token transfers. An ERC-20 transfer is a Petri net transition:

- `balances[from]` is an input place (tokens consumed)
- `balances[to]` is an output place (tokens produced)
- The guard `balances[from] >= amount` is the enabledness check

The author built a companion circuit for a two-account ERC-20 net with 5 places (`totalSupply`, two balances, two allowances) and 10 transitions. Its source is not public, so this paragraph is stated, not checked. Two things change from the circuit above. `Amount` becomes a public input that weights every arc, so a transfer of 100 debits 100 and credits 100, and the enabledness check subtracts the amount consumed rather than 1 and decomposes the difference into 64 bits instead of 8. Approve transitions are the exception: they set an allowance to `Amount` and skip the enabledness check. The 64-bit check itself is public: go-pflow's generator emits `api.ToBinary(..., 64)` for a guard of the form `balance >= amount` (`generateGuardCode` in [`zkcompile/petrigen/generator.go`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/generator.go)), its integration test for a guarded model builds and passes, and [Chapter 14](ch14-on-chain-verification.md) follows the guard compiler.

A note on what that guard is. In a model that states it explicitly, as the DSL of [Chapter 4](ch04-token-language.md) does, it is a *read* of `balances[from]` — a contextual arc, not a column of the incidence matrix — and contextual arcs are exactly the thing that stops a net from generating the free symmetric monoidal category of [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries). Inside the circuit that distinction disappears: a proof certifies one firing, one firing has only interleaving semantics, and under interleaving semantics a read arc and a consume-then-restore self-loop are the same thing. So encoding the guard as a range check on a witnessed balance, as the ERC-20 circuit does, is exact rather than an approximation. The other boundary, the $\rho$ boundary of the same appendix, where a transition consumes more tokens than it produces, is a fact about $C$. Reading the generator, Step 5 visits every place for every transition whatever its arity, and the extra arcs are two longer lists in `Topology` and linear additions, so a circuit generated from a table has no block that fan-in could enlarge, where a hand-written circuit with a separate block for each shape of transition would. We also gave `approve` in the order workflow three input places and one output place in a scratch run on go-pflow's main as of 30 November 2026, which reported 2,712 constraints, the same as with one input and one output; we did not keep that program, so it is a note and not a result, and no measured comparison of a $\rho > 1$ transition with a $\rho = 1$ one is made here.

A flat hash over every balance does not scale to many accounts, because every proof would hash the whole marking. [Chapter 14](ch14-on-chain-verification.md) replaces it with a Merkle tree, so that a proof touches only the accounts involved and only the root is published on-chain.

| Application | Places | Transition | Enabledness |
|-------------|--------|------------|-------------|
| **Tic-Tac-Toe** | 33 board+game states | Player move | Cell empty, correct turn |
| **ERC-20 Transfer** | Account balances | Transfer | Sufficient balance |
| **Workflow** | Process stages | State change | Required approvals |
| **Voting** | Ballot states | Cast vote | Eligible, hasn't voted |

Only the first two rows are built on this circuit in code. The workflow row is the same mapping on paper. The vote circuit in the stackdump/bitwrap-io repository ([`prover/vote_gen.go`](https://github.com/stackdump/bitwrap-io/blob/main/prover/vote_gen.go), generated from a schema, in a project whose README says it is no longer in active development) is a different construction: it proves membership in a Merkle registry of voters, binds a nullifier so that nobody votes twice, and commits to the choice, rather than proving a marking change.

## What ZK Doesn't Hide

A common misconception is that ZK hides the transition ID. It doesn't: the verifier sees *which* transition fired. What can be hidden is the *state*, the full marking of every place, but only to the extent the verifier cannot reconstruct it from public data.

In tic-tac-toe it can. The initial marking is a constant of the model (`InitialMarking` in `petri_state.go`), and every move's transition ID is public, so the opponent can replay the moves and recover all 33 places. This is the event-sourcing fold of [Chapter 20](ch20-dual-implementation.md) applied to public events. The tic-tac-toe proofs show that every move was legal; they hide nothing about the board. In the ERC-20 circuit, `Amount` is public as well, so balances stay hidden only if the verifier does not know the starting balances. Even then, as noted under MiMC above, an unsalted root gives away any marking drawn from a set small enough to enumerate.

An application that must hide the transition as well needs a proof that *some* valid transition fired without saying which. For the circuit in this chapter that step is small, because it already multiplexes over every transition: make `Transition` a private input instead of a public one. One constraint would have to be added, that exactly one selector `isThis` equals 1, since an out-of-range ID selects no transition and would let a prover pass off an unchanged marking as a move. This is read off the code; no such circuit has been built.

## Generating the Circuit

Writing the circuit out by hand is instructive, and not something to repeat for every model. Given a net in go-pflow's JSON model format, the [`petrigen`](https://github.com/pflow-xyz/go-pflow/tree/main/zkcompile/petrigen) package writes four Go files: the gnark circuits, a witness generator and their tests. The Solidity verifier is a separate step ([Chapter 14](ch14-on-chain-verification.md)): `SolidityExporter` in [`zkcompile/solidity.go`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/solidity.go) compiles a circuit, runs a Groth16 setup on BN254 and calls gnark's `ExportSolidity`.

| File | Purpose |
|------|---------|
| `petri_state.go` | Place/transition constants, topology arrays, marking operations |
| `petri_circuits.go` | `PetriTransitionCircuit` and `PetriReadCircuit` definitions |
| `petri_game.go` | Game state tracking and witness generation |
| `petri_circuits_test.go` | Compilation and proof verification tests |

The topology encoding, which places each transition consumes from and produces to, becomes the compile-time constant arrays of [Topology as Circuit Constants](#topology-as-circuit-constants), and the selector trick of the walk above (evaluate every transition and use `IsZero` to select one) is wired up automatically.

Two limits follow from that encoding ([`context.go`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/context.go)). Each arc moves exactly one token: the arc's weight is not read, so petrigen is only faithful on nets whose arcs all have weight 1, and nothing warns when one does not. We generated the order workflow below with one arc given weight 3, and all four files came out byte-identical to those of the weight-1 net. The public tic-tac-toe net has an arc of this kind: its `draw` transition takes nine tokens from `move_tokens` with one weight-9 arc, and generating its circuits with that weight and with weight 1 gave the same four files, byte for byte. A proof of a draw from them checks one token in `move_tokens`, as steps 4 and 5 read the topology, and not nine. And a read or inhibitor arc moves no tokens, which two lists of decremented and incremented places cannot express, so petrigen refuses such a model with an error rather than prove a net that consumes from the tested place. Adding a read arc from `approved` to `cancel` to the same workflow gave `arc approved -> cancel is a "read" arc, which moves no tokens`, followed by an explanation of what the topology cannot express; go-pflow's `TestBuildContextRefusesTokenlessArcs` pins that refusal.

The two limits differ in kind. After the refusal no circuit exists for a net the generator cannot encode, a constraint that cannot be otherwise. After the weight gap a circuit exists for a different net than the model, and only a reader who knows the limit will notice. Contextual arcs sit outside the incidence matrix, and [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) gives the boundary they mark.

### An Order Workflow

Consider a simple order processing workflow:

```
[pending] --approve--> [approved] --ship--> [shipped]
     |
     +----cancel----> [cancelled]
```

Define it as JSON:

```json
{
  "name": "order-workflow",
  "places": [
    {"id": "pending", "initial": 1},
    {"id": "approved"},
    {"id": "shipped"},
    {"id": "cancelled"}
  ],
  "transitions": [
    {"id": "approve"},
    {"id": "ship"},
    {"id": "cancel"}
  ],
  "arcs": [
    {"from": "pending", "to": "approve"},
    {"from": "approve", "to": "approved"},
    {"from": "approved", "to": "ship"},
    {"from": "ship", "to": "shipped"},
    {"from": "pending", "to": "cancel"},
    {"from": "cancel", "to": "cancelled"}
  ]
}
```

Generate the circuits:

```go
gen, _ := petrigen.New(petrigen.Options{
    PackageName:  "main",
    OutputDir:    ".",
    IncludeTests: true,
})

files, _ := gen.Generate(&model)
for _, f := range files {
    fmt.Println("Generated:", f.Name)
}
```

Run on this model, it prints the four file names of the table, in that order, and the `Topology` shown earlier is part of the generated `petri_state.go`. This is the circuit of the hand-built walk, generated: its `Define()` method iterates over `Topology`, computing deltas and enforcing the firing rule, and nobody edits circuit code. go-pflow's [`integration_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/integration_test.go) runs the pipeline end to end on the same workflow with a `deliver` step added (5 places, 4 transitions): it generates the four files in a temporary directory, builds them, and runs the generated tests, which compile both circuits and check with gnark's test harness that a proof succeeds for the first enabled transition. A second test does the same for a model with guards. We ran `go test ./zkcompile/petrigen` on go-pflow's main as of 30 November 2026, without `-short`, which skips the integration tests, and both passed.

### Proving a Transition

With the generated code, proving a valid state transition takes five steps. The listing below is a sketch against the generated API and gnark's Groth16 backend, with errors ignored for brevity; the generated test performs the equivalent check through gnark's test harness:

```go
// 1. Compile the circuit
ccs, _ := frontend.Compile(ecc.BN254.ScalarField(),
    r1cs.NewBuilder, &PetriTransitionCircuit{})
fmt.Printf("Circuit has %d constraints\n", ccs.GetNbConstraints())

// 2. Trusted setup (one-time per circuit)
pk, vk, _ := groth16.Setup(ccs)

// 3. Fire a transition locally
game := NewPetriGame()
witness, _ := game.FireTransition(Approve)

// 4. Generate proof
assignment := witness.ToPetriTransitionAssignment()
w, _ := frontend.NewWitness(assignment, ecc.BN254.ScalarField())
proof, _ := groth16.Prove(ccs, pk, w)

// 5. Verify
publicWitness, _ := w.Public()
err := groth16.Verify(proof, vk, publicWitness)
// err == nil: proof valid
```

The verifier sees three public inputs — `PreStateRoot`, `PostStateRoot` and `Transition` — and confirms that the state changed as the net says it should. The marking stays hidden only as far as [What ZK Doesn't Hide](#what-zk-doesnt-hide) allows: here the initial marking is a constant of the generated code and every transition is public, so a verifier can replay the whole history and learn every marking.

We ran this sequence in a scratch test with gnark v0.14.0; it is not part of go-pflow's suite, and we did not time it. Step 1 reports 2,712 constraints for the order workflow, 2,640 of them the two four-element hashes ($2 \times 4 \times 330$) and 72 the rest, and the proof verifies. The count grows with the number of places, and for a net this small the two hashes dominate it.

### Invalid Transitions Are Unprovable

What happens if someone tries to ship an order that hasn't been approved?

```go
game := NewPetriGame()  // Initial: pending=1
_, err := game.FireTransition(Ship)
// err: "transition ship failed: transition ship is not enabled"
```

The `FireTransition` function checks enabledness before generating a witness. But even if someone bypasses this check and constructs a malicious witness, the circuit's bit decomposition will fail — `PreMarking[Approved]` is 0, and `0 - 1` wraps to a huge field element that can't be decomposed into 8 bits, so no proof can be generated. Soundness comes from the circuit, not from the application code. Note what the generated tests check: `TestPetriTransitionCircuit_InvalidTransition` exercises only the application-level check, and the circuit-level claim follows from the enabledness constraint (`api.ToBinary(diff, 8)` in the template). We also fed the circuit a bad witness in the scratch test, an assignment that fires `ship` at the initial marking with a post-marking of `approved = -1` and `shipped = 1` and roots hashed to match. gnark's test engine (`test.IsSolved`) refused it at the `ToBinary` call, reporting the decomposition of the field element $p - 1$ into 8 bits, and the R1CS solver that Groth16 proving uses refused it too, as an unsatisfied constraint (`constraint #2681 is not satisfied`, of the 2,712). A witness for `approve` built the same way was accepted by both, and proving it returned no error. That check is ours, not go-pflow's.

### Derived, Not Edited

Every file the generator writes opens with the line `// Code generated by go-pflow petrigen. DO NOT EDIT.`, the form Go's tooling recognizes for generated source (the [`go generate` documentation](https://pkg.go.dev/cmd/go) gives the pattern). The edit that matters is to the model: change an arc, regenerate, and the circuit, the witness code and the tests follow. The integration test above is a build gate of a limited kind: it regenerates, builds and tests in a temporary directory, so a generator that stopped producing compilable code fails there and not in a reader's project, but it does not compare fresh output with a stored copy and so is not the kind of drift test that [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md#why-the-cut-is-structural) describes for BeatScript's block editor, whose crate has been in the public main branch since 30 November 2026: a test that fails when a generated file departs from its source, and that the public workflow did not run when we read it. The vote circuit mentioned earlier carries a header of the same form, from a different generator.

State roots have a related property. The generated `ComputeMarkingRoot` hashes the marking vector in the model's place order, so the same marking always has the same root, and the generated tests include a check that two calls agree. That is a rhyme with the content ID of a model, not the same mechanism: a content ID ([Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#what-a-content-id-names)) names a model document, while a state root names one marking, under a hash chosen for its cost inside a circuit. What the two share is that a name computed from a canonical value can be recomputed by anyone, which lets a verifier check a root without trusting its sender, and which is also why an unsalted root of a small state space hides nothing.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Approval desk](https://pflow.xyz/?cid=z4EBG9j5Wqs7Dp1yDURGYRQbiAPzJyBLXu7f3BPAxZymmqyyDjX)

<!-- /Try it -->
