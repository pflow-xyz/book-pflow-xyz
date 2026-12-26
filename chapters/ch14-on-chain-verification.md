# On-Chain Verification

**Learning objective**: Read how guards, invariants and a Merkle tree become ZK constraints and what a contract compares on-chain, see where the generated code does not build, and find the contract path that is checked against shared vectors.

[Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md) ends with how `petrigen` compiles a model's topology into gnark circuits ([Generating the Circuit](ch12-zero-knowledge-proofs.md#generating-the-circuit)), and [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md) shows how graph connectivity determines strategic value. This chapter covers the rest of the pipeline: guards become arithmetic constraints, state is committed with a Merkle tree, invariants become circuit constraints, and a contract checks each proof against a stored state root. The compiler stages are go-pflow's [`zkcompile`](https://github.com/pflow-xyz/go-pflow/tree/v0.36.0/zkcompile) package, read at v0.36.0, and the poker contract is rendered by a template in pflow-rs, read at commit `d3f256c`.

We ran the following against those two sources, on one machine (macOS, arm64, Go 1.25.6). The package's own tests pass (`go test ./zkcompile/`). Its `QuickCompile` produced the constraint counts quoted below for the ERC-20 transfer guard. pflow-rs's `zk_holdem` example, run with `--export-solidity`, printed the net sizes and payout values quoted in the Hold'em section and wrote the contract, which [does not compile as written](#zk-holdem-topology-derived-payouts). The code that `Pipeline.Compile` emits does not build at all. We wrote out its files for five guards, from `amount > 0` to the ERC-20 transfer guard, most recently on 26 December 2026 at commit [`ed94407`](https://github.com/pflow-xyz/go-pflow/tree/ed94407648c9d8f5417174be3b3e1d2618d640e4/zkcompile), where the package is unchanged from v0.36.0, and the Go compiler rejected all five. The circuit declares its two state roots twice, any range check carries a 64-bit constant that overflows `int`, the circuit for the ERC-20 guard reads an address field it never declares, and the proving helper names a type that gnark v0.14.0 does not have. The Solidity wrapper emitted beside them does not compile either, for a reason given [below](#a-stored-root-and-a-proof). The package's tests compare the emitted text and never compile it, while its integration tests build, prove and verify hand-written circuits of the same shape.

The Go listings below are therefore excerpts of the compiler's own source, which builds, and none is a generated circuit. The chapter describes the constraints the compiler produces, checked by reading the code and by those counts. It does not describe a generated circuit that has been built and proved. Gas figures and any constraint count not marked as run are derived by hand.

## Guard Compilation

[Chapter 4: The Token Language](ch04-token-language.md) introduced guards — boolean expressions that add conditions beyond simple token availability. A guard like `balances[from] >= amount` on a transfer transition means: even if the input places have tokens, the transition only fires when the guard is satisfied.

In a ZK circuit, guards become arithmetic constraints. The `GuardCompiler` in go-pflow ([`zkcompile/guard.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/guard.go)) transforms guard expressions into the constraint IR that the gnark code generator consumes.

### Boolean Logic as Field Arithmetic

ZK circuits operate over a finite field. There are no `if` statements, no booleans, no branches. Everything is multiplication and addition over integers mod a prime. The compiler transforms each logical operation:

**AND**: `A && B` becomes `A * B`. Both must be 1 for the product to be 1.

**OR**: `A || B` becomes `A + B - A * B`. At least one must be 1.

**NOT**: `!A` becomes `1 - A`. The operand must be boolean (0 or 1).

These formulas compute a value; they do not by themselves constrain it. In the current compiler the constraints come from comparisons, each of which is asserted unconditionally and then returns the constant 1, and the value of the guard as a whole is never asserted to equal 1 (`Compile` discards it). A conjunction of comparisons, like the ERC-20 guard `balances[from] >= amount && to != address(0)` that `guard_test.go` compiles, is therefore enforced exactly. A comparison under `||` is enforced as though it stood alone, and `!revoked` adds only the check that `revoked` is 0 or 1, so disjunction and negation are not yet enforced.

### Comparisons as Range Checks

The more subtle transformations handle comparisons:

**Greater-or-equal**: `left >= right` becomes:
1. Compute `diff = left - right`
2. Assert `diff` is non-negative with a range check

Non-negativity in a finite field is tricky — every field element is technically positive. The trick from [Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md) applies: require `diff` to fit in a fixed number of bits. The package's hand-written [balance-check circuit](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/gnark_integration_test.go) does this with `api.ToBinary(diff, 64)`, which builds and is proved in its test. The generator ([`zkcompile/gnark.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/gnark.go)) asks for the same bound, `diff <= 2^64 - 1`, but writes the bound as the constant Go rejects. If the original value was negative, it wraps to a huge field element that won't fit in 64 bits, and the check fails.

**Strict greater-than**: `left > right` reduces to `left - right - 1 >= 0`.

**Equality**: `left == right` is a direct `AssertIsEqual` constraint.

**Inequality**: `left != right` requires proving the inverse exists. The compiler introduces a witness `inv` and constrains `(left - right) * inv = 1`. This is satisfiable only when `left - right` is non-zero — zero has no multiplicative inverse in a field.

### State Access and Merkle Proofs

Guards often reference state: `balances[alice] >= amount`. The `compileIndexExpr` function handles map lookups by registering a state read. Each state read becomes a Merkle proof obligation — the prover must demonstrate that the claimed value actually exists in the committed state tree.

For nested maps like `allowances[owner][spender]`, the compiler generates composite key hashing: `key = Poseidon(owner, spender)`. The resulting key looks up a single leaf in the Merkle tree. The excerpt below has its error checks trimmed:

```go
func (c *GuardCompiler) compileIndexExpr(idx *guard.IndexExpr) *Expr {
    // Check for nested index (e.g., allowances[owner][spender])
    if innerIdx, ok := idx.Object.(*guard.IndexExpr); ok {
        return c.compileNestedIndex(innerIdx, idx.Index)
    }

    // Simple index: place[key]
    placeIdent, _ := idx.Object.(*guard.Identifier)
    keyIdent, _ := idx.Index.(*guard.Identifier)

    // Register state read — triggers Merkle proof generation
    witness := c.witnesses.AddStateRead(placeIdent.Name, []string{keyIdent.Name})
    return VarExpr(witness.Name)
}
```

The guard compiler doesn't verify Merkle proofs itself. It registers what state needs to be proven, and the pipeline ([`zkcompile/pipeline.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/pipeline.go)) hands those reads to the Merkle proof compiler, which generates the verification constraints.

## Merkle State Commitment

Chapter 12 committed state with a flat MiMC hash: feed all place values into a single hash and publish the result. That chapter derives 330 constraints per element absorbed, so the 33-place ZK tic-tac-toe marking costs about $33 \times 330 = 10{,}890$ constraints per hash. That is affordable for a small net.

But real applications have thousands or millions of state entries. An ERC-20 token has one balance per address. A workflow system has one case state per process instance. Flat hashing doesn't scale.

### From Flat Hash to Merkle Tree

A Merkle tree organizes state as leaves and hashes pairs up to a single root:

```
            root
           /    \
        h01      h23
       /   \    /   \
     h0    h1  h2    h3
     |     |   |     |
   leaf0 leaf1 leaf2 leaf3
```

To prove a single value, the prover provides the leaf and the sibling hashes along the path to the root — $O(\log n)$ hashes instead of $O(n)$. The compiler fixes the depth at 20 (`MerkleProofDepth` in [`zkcompile/merkle.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/merkle.go)), which supports $2^{20}$ (~1 million) leaves with 20 hashes up the path plus one for the leaf.

### Poseidon or MiMC

The Merkle compiler's constraint IR names its hash Poseidon, a ZK-friendly hash usually cheaper in circuits than MiMC. The IR constraint is marked as a placeholder in `merkle.go`, though, and the gnark code generator currently lowers every Poseidon constraint to a two-input MiMC call (`mimcHash` in `gnark.go`). As generated today, then, each hash in a Merkle proof is a MiMC hash of two elements, $2 \times 330 = 660$ constraints by Chapter 12's derivation. go-pflow's [research outline](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/RESEARCH_PAPER_OUTLINE.md) estimates about 182 constraints for a Poseidon call; that is an estimate, not a count taken from a compiled circuit.

### Verification in the Circuit

The Merkle proof verification algorithm in the circuit (`CompileProof` in `merkle.go`):

1. Compute the leaf hash: `leaf = Poseidon(key, value)`
2. Walk up the tree: at each level, select left/right based on the path index, then hash the pair
3. Assert the computed root equals the committed state root

The path selection uses the same no-branching pattern as transition selection — arithmetic multiplexing:

```
left  = pathIndex * sibling + (1 - pathIndex) * current
right = pathIndex * current + (1 - pathIndex) * sibling
hash  = Poseidon(left, right)
```

Each level adds one hash, a boolean check on the path index and the two selections; the leaf adds one more hash and the root one equality. A proof is therefore 21 two-input hashes plus 61 small constraints. With the MiMC the generator emits, that is about $21 \times 660 + 61 = 13{,}921$ constraints per state access; with Poseidon at the outline's estimate it would be about $21 \times 182 + 61 = 3{,}883$. Both figures are derived, not measured. Run through `QuickCompile`, the ERC-20 guard `balances[from] >= amount && to != address(0)` reports 82 Merkle constraints for its one state read, 21 of them hashes, which is the 21 plus 61 above (it also reports 4 guard constraints and no invariant constraints). The outline quotes about 7,280 constraints per depth-20 proof, which is 40 hashes at 182 each, but the generated list holds 21 hashes, not 40, so this chapter counts 21. Every state access costs one proof, but the circuit does not grow with the number of entries in the tree.

The pipeline proves reads against the pre-state root only. It declares a public post-state root but generates no constraints for writing the new values into the tree, so proving the updated root is not yet part of the generated circuit.

### Nested Maps

For data structures like `allowances[owner][spender]`, the compiler hashes the key pair into a single composite key:

```
compositeKey = Poseidon(owner, spender)
leaf = Poseidon(compositeKey, value)
```

This flattens nested maps into a single Merkle tree. The prover includes the raw keys and the composite key hash in the witness, and the circuit verifies the key composition.

## State Invariants in Circuits

[Chapter 2: The Mathematics of Flow](ch02-mathematics-of-flow.md) introduced P-invariants — weighted sums of places that remain constant across all firings. In its three-place chain, $M(p_1) + M(p_2) + M(p_3)$ never changes: tokens are neither created nor destroyed, only moved.

Offline, an invariant is something you check. Compiled into a proof circuit as a constraint, it becomes something the prover cannot get around: no valid proof exists for a step that breaks it. go-pflow's `InvariantCompiler` ([`zkcompile/invariant.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/invariant.go)) generates these constraints. It is exercised on its own by [`invariant_test.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/invariant_test.go) (mint, transfer and burn against `sum(balances) == totalSupply`, and an NFT supply bound), but `Pipeline.Compile` does not yet call it: the pipeline passes no invariant constraints to the code generator.

### Conservation Laws

Consider an ERC-20 token with the invariant `sum(balances) == totalSupply`. In a ZK circuit, we can't iterate over all balances — the circuit doesn't know how many accounts exist. Instead, we verify the invariant *differentially*:

$$\Delta(\text{totalSupply}) = \sum \Delta(\text{balances}_{\text{touched}})$$

Untouched balances don't change, so their deltas are zero. The circuit only needs to verify that the changes to touched balances sum to the change in total supply. Condensed from `CompileConservation`:

```go
func (c *InvariantCompiler) CompileConservation(
    sumPlace string,
    totalPlace string,
    transitions []StateTransition,
) []*Constraint {
    // Sum deltas for the summed place (e.g., balances)
    var sumDeltaExpr *Expr
    for _, t := range transitions {
        if t.Place == sumPlace {
            delta := SubExpr(VarExpr(t.PostVar), VarExpr(t.PreVar))
            if sumDeltaExpr == nil {
                sumDeltaExpr = delta
            } else {
                sumDeltaExpr = AddExpr(sumDeltaExpr, delta)
            }
        }
    }

    // Find delta for total place (e.g., totalSupply); 0 if untouched.
    // ...

    // Conservation: delta(total) == sum(deltas)
    return []*Constraint{{
        Type:  Equal,
        Left:  totalDeltaExpr,
        Right: sumDeltaExpr,
        Tag:   fmt.Sprintf("conservation: delta(%s) == sum(delta(%s))", totalPlace, sumPlace),
    }}
}
```

This is Chapter 2's P-invariant argument applied to differences: if $y^T M$ is the same before and after a step, then $y^T (M' - M) = 0$, and only the places the step touched contribute non-zero terms.

### Non-Negativity

Token counts can't go negative. The `CompileNonNegative` function adds range checks on every touched place's post-transition value:

```go
func (c *InvariantCompiler) CompileNonNegative(
    place string,
    transitions []StateTransition,
) []*Constraint {
    var constraints []*Constraint
    for _, t := range transitions {
        if t.Place == place {
            constraints = append(constraints,
                RangeConstraint(VarExpr(t.PostVar),
                    fmt.Sprintf("%s[%v] >= 0", place, t.Keys)))
        }
    }
    return constraints
}
```

In the generated circuit this is the same 64-bit range check the guard compiler uses, the trick Chapter 12 used for enabledness checks. If a balance would go negative, the field element wraps to a huge value that fails the range check.

### Boundedness

Some places have capacity limits; an NFT's supply of each token ID, for instance, is at most 1, which is the case `TestInvariantCompiler_Bounded` compiles. The `CompileBounded` function constrains post-values to not exceed a maximum, again by a range check on the difference:

```go
// max - post >= 0
diff := c.witnesses.AddComputed(fmt.Sprintf("bound_%s", t.PostVar))
constraints = append(constraints,
    EqualConstraint(
        VarExpr(diff.Name),
        SubExpr(ConstExpr(maxValue), VarExpr(t.PostVar)),
        fmt.Sprintf("%s[%v] <= %s", place, t.Keys, maxValue),
    ),
    RangeConstraint(VarExpr(diff.Name), "bounded check"),
)
```

### From Schema to Constraints

`CompileFromSchema` reads invariants from the model schema, but its parser (`parseSchemaConstraint`) recognises only two shapes:

```
sum(balances) == totalSupply    → Conservation constraint
balances >= 0                   → Non-negative constraint
```

Any other expression, an upper bound such as `votes <= maxVotes` included, is skipped; a bound has to be compiled by calling `CompileBounded` directly.

Each invariant adds one to three constraints to the IR: one equality for conservation, one range check for non-negativity, an equality and a range check for a bound. In R1CS the equalities are cheap and each 64-bit range check costs on the order of the bit width; no compiled count is recorded. Once such a constraint is in a circuit, a step that violates it has no valid proof.

## What the Chain Checks

A proof accepted on-chain says one thing: for some private witness the circuit's constraints hold, and the proof's public pre-state root equals the root the contract stores. The circuit was compiled from the model's guards, so it is consistent with the model exactly as far as that compilation was faithful, and a wrong guard compiles to a circuit that proves its own wrongness. Chapter 12 covers what a proof hides and what it leaves visible. This section covers only what a contract compares.

### A Stored Root and a Proof

go-pflow's `GenerateZKWrapper` ([`zkcompile/solidity.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/zkcompile/solidity.go)) writes a contract meant to wrap the Groth16 verifier that gnark exports. The wrapper stores `stateRoot` and an `epoch` counter. Its `verifyAndExecute` takes a proof, the public inputs and the claimed new root, and after a length check it makes two comparisons:

```solidity
require(bytes32(publicInputs[0]) == stateRoot, "Pre-state root mismatch");
require(bytes32(publicInputs[1]) == newStateRoot, "Post-state root mismatch");
```

It is then written to call the verifier, store `newStateRoot` and add one to `epoch`. That call is the part that does not compile, so it is not listed here. The wrapper passes four arguments and expects a boolean back. The verifier that gnark v0.14.0 exports takes two, the proof as eight words and the public inputs as a fixed-length array, and returns nothing: a bad proof reverts. We exported a verifier with the package's own `SolidityExporter` and gave both files to solc 0.8.28, which refused the call. The two comparisons do not depend on it, and they are what the design rests on.

Each accepted step is meant to move the stored root, so that a proof made against an earlier root fails the first comparison: a step could not be replayed, nor two steps applied out of order. A state root names a marking the way a content ID names a document ([Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#what-a-content-id-names)). The recipes differ, so we note the likeness and no more. The pflow-rs `ZKHoldem` template below makes the same two comparisons in `playerAction` and `houseAction`.

### What the Wrapper Does Not Bind

Three limits, each read from the code.

The claimed new root is tied to the proof's second public input and to nothing else. As the Merkle section above notes, the generated circuit declares `PostStateRoot` as a public input and constrains nothing about it: reads are proved against the pre-state root, and no constraint writes new values into the tree. A proof can therefore show that the claimed new root is the one it was made with. It cannot yet show that the root follows from the old one by the step's writes.

The verifier does not come out of `Pipeline.Compile`. `PipelineResult` has a `SolidityVerifier` field that `Compile` never fills. `SolidityExporter.ExportVerifier` compiles a circuit and runs `groth16.Setup` in the same process, then discards the proving key; `ExportVerifierWithKeys` returns the pair. gnark's [documentation for `groth16.Setup`](https://github.com/Consensys/gnark/blob/v0.14.0/backend/groth16/groth16.go) (v0.14.0, the version go-pflow v0.36.0 requires) says that if the process or machine leaks the randomness the setup uses, an attacker could break the protocol, and names a multi-party setup, or PLONK, as the production remedies. Chapter 12 explains why Groth16 needs a setup per circuit. A verifier exported this way comes from a local setup, not from a ceremony.

Any caller may submit a step, because `verifyAndExecute` has no access check. A proof is valid whoever sends it, and the wrapper does not decide whose move it is.

### Gas, Derived

Neither repository records a measured gas figure. The wrapper is written to emit the gas a call used in its `ProofVerified` event, but it has to compile before a deployment can record one. go-pflow's [draft paper](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/docs/paper-draft-verifiable-petri-nets.md) and a [code comment](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/prover/wrapper.go) give round figures (about 200,000 and about 250,000) with no measurement attached. We derive one from the EVM's prices for the BN254 precompiles (EIP-1108). The pairing check of a Groth16 verification costs $45{,}000 + 4 \times 34{,}000 = 181{,}000$ gas, and each public input adds one scalar multiplication (6,000) and one addition (150). The ERC-20 guard has five public inputs, two roots and three bindings, which is the count `QuickCompile` reports. Verification therefore comes to $181{,}000 + 5 \times 6{,}150 = 211{,}750$ gas, before the 21,000 base cost of a transaction, the calldata and the two storage writes. That is an estimate from prices, not a transaction, and what it costs in money depends on the chain's gas price at the time.

## The Contract Path That Is Checked

A reader who wants a contract from a net, with no proof system, can take a path whose output is compiled and compared. In pflow-rs, [`pflow-solidity`](https://github.com/pflow-xyz/pflow-rs/blob/1498611835e52c7a5ecb9d413cd464754de7f501/crates/pflow-solidity/README.md) writes a Solidity contract from a token net, and [`pflow-cel`](https://github.com/pflow-xyz/pflow-rs/blob/1498611835e52c7a5ecb9d413cd464754de7f501/docs/cel-validation.md) takes a proposed firing (the marking before, a transition with its bindings, the marking claimed after) and says whether the net allows it. Neither is taken at its word. Both answer to one committed file, [`conformance.json`](https://github.com/pflow-xyz/pflow-rs/blob/1498611835e52c7a5ecb9d413cd464754de7f501/crates/pflow-cel/testdata/conformance.json), whose version field reads 6 at the commit linked here. It holds 26 nets, 666 single firings and 166 traces that carry state from step to step, each with the outcome the net expects. go-pflow commits the same bytes for its CEL validator.

From a checkout (at the time of writing neither crate is on crates.io), with Foundry installed for the second command:

```sh
make verify-cel        # regenerate the vectors, compare, run them through pflow-cel
make verify-solidity   # compile the contracts with solc, replay the vectors on them
```

We ran both on 26 December 2026 at that commit, and both pass. `pflow-cel` agrees on every firing and every trace. The second command compiles contracts for fourteen standard nets, from Ownable to ERC-5725 and one that combines several, with solc 0.8.28. It replays 560 of the 592 firings recorded for those nets and all 162 of their traces, and each comes out as the net says. The other 32 firings leave out a binding that a contract call cannot leave out, so they are counted apart and not as passes.

Agreement says that the contract did what the net did on those firings and traces, and it says nothing past them. The traces are cut from an exploration limited in depth and breadth, so a difference beyond the bound goes unseen, and a net with the wrong guard yields a contract that agrees with it. This is consistency with the net you declared; whether you declared the right one is still yours to answer. [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md#three-witnesses-and-a-fourth) sets this check beside the others.

## ZK Hold'em: Topology-Derived Payouts

The poker hand analysis net from [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md) produces hand strength values from its topology, in which the drain counts encode how common each hand is. pflow-rs's [`zk_holdem.rs`](https://github.com/pflow-xyz/pflow-rs/blob/d3f256c65052317d365fbbe34b4bc9c4cae41665/crates/pflow/examples/zk_holdem.rs) example carries those values into a game contract as payout multipliers. Run with `--export-solidity`, as we did, it renders a `ZKHoldem` contract from the template `render_holdem_contract` in [`pflow-zk-arkworks/src/solidity_export.rs`](https://github.com/pflow-xyz/pflow-rs/blob/d3f256c65052317d365fbbe34b4bc9c4cae41665/crates/pflow-zk-arkworks/src/solidity_export.rs). The contract as rendered does not compile. solc 0.8.28 rejects one line of `revealAndSettle`, which stores the block number in a 64-bit field without a conversion; with that conversion added by hand, and with solc's `viaIR` pipeline and optimizer on (without them it stops at "stack too deep"), the contract and its verifier compile. The excerpt below is unaffected by either change. We have not deployed or run the contract. Its proofs come from a different stack from the go-pflow wrapper's: arkworks Groth16 over BN254 with Poseidon state roots. The contract adds three poker-specific mechanisms.

**Commit-reveal shuffle.** The example shuffles the deck with Fisher-Yates driven by a seeded linear congruential generator (`shuffle_deck`) and publishes a Poseidon commitment to the seed; the contract stores it through `commitShuffle`. At showdown the house reveals the seed, so anyone can recompute the commitment and the cards off-chain. The generated `revealAndSettle` does not yet do either check itself: its body says the Poseidon check and the card derivation are left for production, and it takes both hand ranks as arguments. A `claimTimeout` function is meant to close a game the house abandons; as generated, its 100-block timeout counts from block 0 rather than from showdown, so it does not yet enforce a reveal window.

**State root chaining per action.** Each game action — deal, check, bet, call, fold — fires a transition on a reduced heads-up game net (`build_game_net`: 18 places, 16 transitions, as the example prints them, and not the [Chapter 10: Complex State Machines — Texas Hold'em](ch10-complex-state-machines.md) model) and produces a Groth16 proof. `playerAction` and `houseAction` require the proof's pre-state root to equal the stored root and then store its post-state root, the same two comparisons as the go-pflow wrapper above.

**Topology-derived bonus payouts.** The winner takes the pot plus a bonus proportional to the integer reduction value of their hand. The example rounds Chapter 13's values, $32 / \text{num\_drains}$, to integers and writes them into the contract:

```solidity
uint256[9] private HAND_STRENGTH = [
    uint256(1), 1, 2, 3, 4, 6, 8, 16, 32
];
// Index: 0=HC, 1=Pair, 2=2P, 3=3K, 4=Str, 5=Flush, 6=FH, 7=4K, 8=SF

uint256 bonus = HAND_STRENGTH[playerRank] * SMALL_BLIND;
```

Run, the example prints 32.00, 16.00, 8.00, 6.40, 4.00, 2.67, 2.00, 1.33 and 1.00 for the nine hands from the analysis net's equilibrium, which match the closed form, and the array values are their rounding. A straight flush win pays 32 times the small blind as bonus, a pair 1 time. As Chapter 13 notes, the ordering went into the net with the drain counts, which were chosen by hand from the combination counts. The net does not discover the payout schedule; it gives a mechanical, inspectable path from the frequency table to the multipliers, which is what makes the schedule auditable.

The example's house plays a deterministic strategy based on hand strength and pot odds, so it could in principle be checked on-chain. The generated contract does not check it: `houseAction` accepts any action that comes with a valid transition proof. Nor does it restrict who calls. The errors `NotPlayer` and `NotHouse` are declared and never raised, and the `action` argument of both functions reaches only an event, so nothing ties it to the proof's public signals.

## Two Games, Two Sources of Value

A proof covers the discrete step: the inputs the transition consumes were present, its outputs are written, its guards held. The topology-derived values that rank moves or hands are a separate matter. They are numbers read off the net's connectivity, and the proof says only that a step is consistent with the declared model. Whether the ranking is a good one is the question of [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md). The games themselves are small and discrete. Tic-tac-toe has 5,478 legal positions (a standard count of the game, recounted here by enumeration, and not the number of markings of the 33-place net), and Chapter 13 scores it by counting the win transitions reachable through each move.

Two games now carry topology-derived values into a proof system:

| Game | What is recovered | How | Net |
|------|-------------------|-----|-----|
| Tic-Tac-Toe | Position value: center=4, corner=3, edge=2 | Count of win transitions reachable from each move | 33 places, 35 transitions (the ZK variant of Chapters 12 and 13, the third tic-tac-toe net of Chapter 6) |
| Hold'em | Hand ranking: SF=32, 4K=16, ..., HC=1 | Equilibrium of an analysis net, normalised and rounded | 18 places, 113 transitions (analysis net) |

The two differ in where the game knowledge enters. Tic-tac-toe's values are counted from the game's own win transitions; Hold'em's come from a separate analysis net whose drain counts encode the hand-frequency table, so the poker knowledge enters as data. The proof stack is not what separates them. The tic-tac-toe circuits of [Chapter 12](ch12-zero-knowledge-proofs.md) are generated for gnark, Groth16 over BN254 with MiMC state roots, and the compiler and wrapper of this chapter are go-pflow's too. pflow-rs's two examples, tic-tac-toe on the same 33 by 35 net and Hold'em, both use its `pflow-zk-arkworks` crate, whose header says it compiles net topology into R1CS constraints and proves with Groth16 over BN254 and Poseidon state commitments; the tic-tac-toe example printed `Proof system: groth16-bn254` when we ran it. In the go-pflow stack the circuit is compiled from the net's topology and contains no game-specific code, as Chapter 12 shows; for the pflow-rs crate we have only its header's word, and we did not audit it.
