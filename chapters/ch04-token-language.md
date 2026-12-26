# The Token Language

**Learning objective**: Write a model as text that compiles to a net, with guards, invariants and typed state, and compose typed nets by links.

The first three chapters built Petri nets from mathematical primitives — places, transitions, arcs, tokens, rate constants. That's sufficient for analysis but awkward for specification. You wouldn't write a web application by specifying its state machine as a 5-tuple. You'd want a language.

This chapter introduces the token language — a small, interpreted DSL for defining net models with rich data semantics. We call it that after go-pflow's `tokenmodel` package, whose states hold either counted tokens or typed data. It extends the mathematical foundation with guards, typed state, invariants, and typed nets, while keeping the structural vocabulary to four terms. The implementation is go-pflow's [`tokenmodel/dsl`](https://github.com/pflow-xyz/go-pflow/tree/main/tokenmodel/dsl) package, and [Appendix B: Token Language Grammar](appendix-b-token-grammar.md) is the full grammar reference. The behaviour described below was read from that code and the tests named alongside it. We ran those tests for this chapter against go-pflow commit `2a9a0e5` (29 November 2026), and they pass; of the sketches that are not tests in go-pflow, the traffic light and the `Counter` were run, and the weighted `brew` recipe and the `Buffer` are derived by hand.

## The Four Primitives

The structure of a model in the token language is four primitives: place, transition, arc and guard. [Chapter 1](ch01-why-petri-nets.md) introduced the first three, and tokens, the other kind of thing in an ordinary net, as state and not structure; the guard is the fourth structural term, and this chapter is where it is defined.

| Primitive | DSL keyword | Purpose |
|-----------|-------------|---------|
| place | `state` | Containers for tokens or data |
| transition | `action` | Operations that transform state |
| arc | `arc` | Flow connections with optional bindings |
| guard | `:guard {...}` | Boolean conditions gating actions |

The DSL spells the primitives with its own keywords, which is why the table has two names for each: a place is written `state`, a transition `action`, an arc `arc`, and a guard is attached to an action as `:guard {...}`. A further form, `constraint`, declares an invariant; it adds no place, action or arc and gates no firing, so we count it as annotation and not as a structural term. We make no claim that four is a minimum. They are the four structural terms every model in this book needs, and the rest of the language is annotation on them, with the marking as the state.

## S-Expression Syntax

The DSL uses an S-expression syntax. This ERC-20 token is the `erc020DSL` schema from go-pflow's [`tokenmodel/dsl/dsl_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/dsl/dsl_test.go), copied with only the indentation changed; the test spells the name ERC-020, and so does the listing:

```lisp
; ERC-020 Fungible Token Standard
(schema ERC-020
  (version v1.0.0)

  (states
    (state totalSupply :type uint256)
    (state balances :type map[address]uint256 :exported)
    (state allowances :type map[address]map[address]uint256 :exported))

  (actions
    (action transfer :guard {balances[from] >= amount && to != address(0)})
    (action approve)
    (action transferFrom :guard {balances[from] >= amount && allowances[from][caller] >= amount})
    (action mint :guard {to != address(0)})
    (action burn :guard {balances[from] >= amount}))

  (arcs
    (arc balances -> transfer :keys (from))
    (arc transfer -> balances :keys (to))
    (arc approve -> allowances :keys (owner spender))
    (arc balances -> transferFrom :keys (from))
    (arc allowances -> transferFrom :keys (from caller))
    (arc transferFrom -> balances :keys (to))
    (arc mint -> balances :keys (to))
    (arc mint -> totalSupply)
    (arc balances -> burn :keys (from))
    (arc totalSupply -> burn))

  (constraints
    (constraint supply_conservation {sum(balances) == totalSupply})))
```

`TestInterpret_ERC020` parses and interprets this text and checks that the result has 3 states, 5 actions, 10 arcs and 1 constraint; `TestRoundTrip_ParseAndValidate` passes it through schema validation.

Each kind of declaration lives in its own group — `states`, `actions`, `arcs`, `constraints` — and the parser rejects a bare `(state ...)` placed directly under `schema`. Within the groups:

- **`state`** declares a place with a name and type. The `:exported` keyword marks states that are visible across schema boundaries.
- **`action`** declares a transition, optionally with a guard expression in braces.
- **`arc`** declares an arc; `->` separates source from target. The parser accepts any two names; validation then requires one end to be a state and the other an action. `:keys` names the bindings that select an entry in a map-valued state.
- **`constraint`** declares an invariant, checked after each action the runtime executes (see [Guard vs. Invariant](#guard-vs-invariant)).

The DSL has no variable declarations, control flow or modules, so the structure of the model is visible in the shape of the text.

### In Go

The same model can be constructed with a fluent builder. This is `TestBuilder_ERC020` from [`tokenmodel/dsl/builder_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/dsl/builder_test.go):

```go
schema := Build("ERC-020").
    Version("1.0.0").
    Data("totalSupply", "uint256").
    Data("balances", "map[address]uint256").Exported().
    Data("allowances", "map[address]map[address]uint256").Exported().
    Action("transfer").Guard("balances[from] >= amount && to != address(0)").
    Action("approve").
    Action("transferFrom").Guard("balances[from] >= amount && allowances[from][caller] >= amount").
    Action("mint").Guard("to != address(0)").
    Action("burn").Guard("balances[from] >= amount").
    Flow("balances", "transfer").Keys("from").
    Flow("transfer", "balances").Keys("to").
    Flow("approve", "allowances").Keys("owner", "spender").
    Flow("balances", "transferFrom").Keys("from").
    Flow("allowances", "transferFrom").Keys("from", "caller").
    Flow("transferFrom", "balances").Keys("to").
    Flow("mint", "balances").Keys("to").
    Flow("mint", "totalSupply").
    Flow("balances", "burn").Keys("from").
    Flow("totalSupply", "burn").
    Constraint("supply_conservation", "sum(balances) == totalSupply").
    MustSchema()
```

The test checks the same counts — 3 states, 5 actions, 10 arcs, 1 constraint — and that validation passes. Both front ends build the same kind of syntax tree and hand it to the same interpreter, but the trees are not always identical: the builder gives token states the type `int` and defaults the version to `v1.0.0`, where the parser leaves both empty unless the source sets them (Appendix B).

### As Struct Tags

A third front end declares the schema as a Go struct ([`tokenmodel/dsl/tags.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/dsl/tags.go)). Fields of the marker types `DataState`, `TokenState` and `Action` become states and actions, their `meta` tags carry the type, initial value, `exported` flag or guard, and a `Flows()` method lists the arcs. This is the `ERC20` struct from [`tokenmodel/dsl/tags_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/dsl/tags_test.go), with its `Flows()` method cut after the first two entries:

```go
type ERC20 struct {
    _ struct{} `meta:"name:ERC-020,version:ERC-020:1.0.0"`

    TotalSupply DataState `meta:"type:uint256"`
    Balances    DataState `meta:"type:map[address]uint256,exported"`
    Allowances  DataState `meta:"type:map[address]map[address]uint256,exported"`

    Transfer     Action `meta:"guard:balances[from] >= amount && to != address(0)"`
    Approve      Action `meta:""`
    TransferFrom Action `meta:"guard:balances[from] >= amount && allowances[from][caller] >= amount"`
    Mint         Action `meta:"guard:to != address(0)"`
    Burn         Action `meta:"guard:balances[from] >= amount"`
}

func (ERC20) Flows() []Flow {
    return []Flow{
        {From: "Balances", To: "Transfer", Keys: []string{"from"}},
        {From: "Transfer", To: "Balances", Keys: []string{"to"}},
        // ... the other eight arcs of the S-expression version
    }
}
```

`SchemaFromStruct` reads the struct by reflection and lowercases the first letter of each name, so the field `Balances` becomes the state `balances`. `TestTagsERC20` checks the result: 3 states, 5 actions, 10 arcs, the `transfer` guard, and `balances` exported with type `map[address]uint256`. The test's struct also has a `Constraints()` method declaring two invariants, so it expects 2 constraints where the S-expression version has 1.

### One Tree, Several Spellings

Text becomes a net by parsing and interpreting, and the smallest case is the traffic light of [Chapter 1](ch01-why-petri-nets.md) written as text:

```lisp
(schema TrafficLight
  (states
    (state green :kind token :initial 1)
    (state yellow :kind token :initial 0)
    (state red :kind token :initial 0))
  (actions
    (action go_yellow)
    (action go_red)
    (action go_green))
  (arcs
    (arc green -> go_yellow)
    (arc go_yellow -> yellow)
    (arc yellow -> go_red)
    (arc go_red -> red)
    (arc red -> go_green)
    (arc go_green -> green)))
```

Each `state` is a place, and `:initial` is its token count at the start; each `action` is a transition; each `arc` joins a place to a transition or a transition to a place. This is a sketch for this chapter and not a test in go-pflow. We ran it against go-pflow commit `2a9a0e5`: `dsl.ParseSchema` accepted the text and returned a schema with 3 states, 3 actions and 6 arcs, the shape of Chapter 1's net. Through `tokenmodel.NewRuntime`, `Execute("go_yellow")`, `Execute("go_red")` and `Execute("go_green")` in turn moved the one token from `green` to `yellow` to `red` and back to `green`, with one action enabled at each step, and `Execute("go_green")` with the token in `yellow` returned `ErrActionNotEnabled`. That reaches as far as those three firings and one refusal. Nothing earlier in this chapter is needed to follow this example; the rest of the section is about the tree that sits between the text and the net, and its last paragraph is where BeatScript chooses the other way round.

The S-expression above and in the ERC-20 listing, the builder (a fluent Go API) and the struct tags (a schema declared as a Go struct), both shown in the sections before this one, are three spellings of one thing. Each produces the same Go type, a `SchemaNode` syntax tree (`Parse`, `Builder.AST`, `ASTFromStruct`), though not always the same tree for one model, as the builder's defaults above show. `Interpret` turns the tree into the schema that is the net, and `ToSExpr` prints a tree back as text, so a model written in any of the three can be printed and parsed again. The tests of that round trip compare element counts, not nets ([Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md)), so we call it designed and partly checked. The JSON model of [Appendix C](appendix-c-json-schema.md) is a fourth form of a different kind: go-pflow converts between it and the schema (`metamodel.FromTokenModel`, `ToTokenModel`), but it holds arc weights, arc kinds and rates that the tree has no syntax for, so a JSON model cannot in general be written back as DSL ([Appendix B](appendix-b-token-grammar.md#equivalence-with-json)).

Here the tree is what the interpreter reads and the text is one way to write it. BeatScript chooses the other way round: its canonical text is the value, nets are compiled from it, and the same program text always gives the same net CIDs and the same program CID ([Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#text-and-net-two-faces-of-one-object); the sentence is in the public [BeatScript language reference](https://beatscript.app/docs/BEATSCRIPT.md)).

## Guards and Conditional Firing

In a basic Petri net, a transition fires whenever its input places have enough tokens. Guards add a second condition: even if tokens are available, the transition fires only when its guard expression evaluates to true.

### Expression Syntax

Guards support a familiar expression language:

```
Comparison:    balances[from] >= amount
               to != address(0)

Logical:       condition1 && condition2
               condition1 || condition2
               !condition

Indexing:      balances[key]
               allowances[owner][spender]

Field access:  schedule.revocable
               data.timestamp

Functions:     address(0)
               tokens("count")
               sum("balances_")
```

go-pflow's evaluator ([`tokenmodel/guard/eval.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/eval.go)) short-circuits: `&&` stops on the first false and `||` on the first true, so the right operand is not evaluated when the left one decides the result. Every evaluation gets the built-in functions that `addBuiltins` in [`guard.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/guard.go) installs: `address`, `len`, two-number `min` and `max`, `abs`, the string tests `contains`, `startsWith` and `endsWith`, `includes` for arrays, and `hasRole`, which looks for a role name in the `roles` list of a `user` binding. A function the caller supplies under the same name replaces the built-in. The marking aggregates are `tokens("p")`, the token count at exactly the place `p`, and four that take a place-ID prefix and range over every place whose ID starts with it: `sum` (the total of their tokens), `count` (how many of them hold at least one token), and `minOf` and `maxOf` (the smallest and largest count, 0 if no place matches). They are `MakeAggregates` in [`tokenmodel/guard/aggregate.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/aggregate.go), read at commit `2a9a0e5` and not run, and [Appendix C: Model Format Reference](appendix-c-json-schema.md#objective-functions) lists them with examples. They are supplied when an expression is evaluated as an invariant, and a guard has them only if the caller passes them in.

### Guard vs. Invariant

Both guards and invariants are boolean expressions, but they serve different purposes and fire at different times:

| Aspect | Guard | Invariant |
|--------|-------|-----------|
| When checked | Before action fires | After state update |
| On failure | Action is blocked, nothing changes | Error returned; the update is not undone |
| Purpose | Precondition | System property |
| Scope | Single action | Entire schema |

A guard asks: "Is this action allowed right now?" An invariant asks: "Did this action break anything?"

The "on failure" row is go-pflow's `tokenmodel.Runtime` ([`runtime.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/runtime.go)). It applies the arcs first and checks constraints afterwards, and a violated constraint makes `Execute` return `ErrConstraintViolated` with the new state already in place. A caller that wants all-or-nothing behaviour runs the action on `Runtime.Clone()` and keeps the clone only if no error comes back. Both checks also need an evaluator: `Runtime.GuardEvaluator` is an interface that go-pflow declares but does not implement, and with it left nil the runtime skips guards and constraints alike.

For the ERC-20 transfer, the guard `balances[from] >= amount` prevents overdrafts. The invariant `sum(balances) == totalSupply` states that no action creates or destroys tokens. Evaluating it needs the map, which go-pflow's `EvaluateInvariantWithData` ([`guard/invariant.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/invariant.go)) binds by name; `tokenmodel.Runtime` does not call it, and its constraint check receives only the token counts, so the runtime cannot check a constraint over the `balances` map (Appendix B gives the detail). Either way, a constraint is a runtime assertion about the states a run actually visits; it does not prove the property for every reachable state.

### Evaluation Context

go-pflow's guard evaluator ([`guard/eval.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/eval.go)) works from bindings, a map from every name the expression mentions to a value, plus the built-in functions above and any the caller supplies; there is no separate state. In `balances[from] >= amount`, `from` and `amount` come from the action's parameters, and `balances` resolves only if the caller has put the current map into the bindings; a name with no binding is an error ("unknown identifier"). Checked as an invariant ([`guard/invariant.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/guard/invariant.go)), the bindings are built from the marking, one per place, so `pending + confirmed + shipped == 1` reads token counts by place name. Indexing a map with a key it lacks returns 0 rather than an error.

## Weighted Arcs and Inhibitor Arcs

Basic arcs have an implicit weight of 1 — one token consumed, one token produced. Weighted arcs generalize this.

### Weighted Arcs

An arc with weight $w$ from a place to a transition means "this transition consumes $w$ tokens from this place when it fires." An arc with weight $w$ from a transition to a place means "this transition produces $w$ tokens in this place when it fires."

The DSL has no syntax for arc weights. Its `:value` keyword names the binding whose value a data arc moves (Appendix B); it is not a weight, and the parser rejects a number in that position. Every arc written in the DSL has weight 1. A weighted arc is written in the JSON model format of [Appendix C](appendix-c-json-schema.md), or in Go. This fragment, a sketch rather than a file in any repository, is a coffee recipe that takes 2 units of water and 1 unit of grounds:

```json
"places": [
  {"id": "water", "initial": 10},
  {"id": "grounds", "initial": 5},
  {"id": "coffee", "initial": 0}
],
"transitions": [{"id": "brew"}],
"arcs": [
  {"from": "water", "to": "brew", "weight": 2},
  {"from": "grounds", "to": "brew", "weight": 1},
  {"from": "brew", "to": "coffee", "weight": 1}
]
```

The `brew` action consumes 2 water and 1 grounds, producing 1 coffee. The enabling condition requires $M(\text{water}) \geq 2$ and $M(\text{grounds}) \geq 1$. From the initial marking, water allows $\lfloor 10/2 \rfloor = 5$ firings and grounds allows 5, so `brew` fires exactly five times and stops at water 0, grounds 0, coffee 5. That follows from the arcs by hand; it was not run. In the continuous simulation of [Chapter 3](ch03-discrete-to-continuous.md) the weight scales how much water each firing consumes, not the rate law.

### Inhibitor Arcs

An **inhibitor arc** is the opposite of a normal arc: it prevents a transition from firing when the source place *has* tokens, rather than when it doesn't. Drawn as an arc with a small circle instead of an arrowhead, an inhibitor arc from place $p$ to transition $t$ means "$t$ can only fire when $p$ is empty."

Inhibitor arcs add expressiveness beyond standard Petri nets. They can test for zero, which basic Petri nets cannot do; that is enough to simulate a counter machine, so nets with inhibitor arcs are in general Turing-complete and reachability for them is undecidable. An inhibitor arc moves no tokens, so it has no entry in the incidence matrix: it is one of the contextual arcs of [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries), which sit outside the free structure the matrix describes. go-pflow's runtime generalizes the test with the arc's weight $w$: the transition is blocked while the place holds at least $w$ tokens, so weight 1 means "fire only when empty". Like weights, inhibitor arcs have no DSL syntax; in JSON they are `"type": "inhibitor"` on the arc (Appendix C).

Capacity limits are a common use. A buffer with maximum capacity 5 can also be built without one:

```lisp
(schema Buffer
  (states
    (state buffer :kind token :initial 0)
    (state empty_slots :kind token :initial 5))
  (actions
    (action produce)
    (action consume))
  (arcs
    (arc empty_slots -> produce)
    (arc produce -> buffer)
    (arc buffer -> consume)
    (arc consume -> empty_slots)))
```

This uses a complementary place (`empty_slots`) rather than an inhibitor arc, a common pattern that achieves the same effect while staying within the standard Petri net formalism. `produce` moves one token from `empty_slots` to `buffer` and `consume` moves it back, so with weight vector $y = (1, 1)$ over (`buffer`, `empty_slots`) we have $y^T C = 0$, and the P-invariant $M(\text{buffer}) + M(\text{empty\_slots}) = 5$ holds in every reachable marking. That is derived from the four arcs by hand.

## Tokens vs. Data

The token language distinguishes two kinds of state, for two different ways that places hold information.

### TokenState

Integer counters representing discrete quantities. This is classic Petri net semantics:

- Firing consumes and produces tokens
- The enabling condition checks token counts
- Tokens are fungible — we track counts, not identities

A place declared `:kind token` behaves like a place in the mathematical Petri nets of [Chapter 2](ch02-mathematics-of-flow.md): its marking is an integer, its arcs consume and produce whole tokens, and the incidence-matrix results of that chapter apply to it. In the DSL a state is a data state unless it says `:kind token`; the JSON format of Appendix C has the opposite default.

### DataState

Typed containers holding structured data — maps, records, scalar values. This extends Petri nets to handle real-world state:

- Arc keys select an entry (`balances[from]`)
- Data arcs move a value between entries; the container itself is never consumed
- Types are declared (`map[address]uint256`, `bool`, `string`) but stored as written; neither the parser nor validation checks them

A data state holds a value, not a count, and that value is state outside the marking of [Chapter 1](ch01-why-petri-nets.md) and [Chapter 2](ch02-mathematics-of-flow.md), which holds token counts only. The `balances` place in the ERC-20 schema holds a map from addresses to amounts. When the runtime executes an action with bindings ([`runtime.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/runtime.go), `applyDataArc`), an input data arc subtracts the bound value — `amount`, unless `:value` names another binding — from the entry its `:keys` select, and an output data arc adds it. So `transfer` subtracts `amount` from `balances[from]` and adds it to `balances[to]`. A data input never blocks enablement: whether there is enough to move is the guard's job, which is why `transfer` carries `balances[from] >= amount`.

The combination of TokenState and DataState lets you model systems where both control flow (tokens tracking "where we are") and data transformations (balances, permissions, configuration) matter. A workflow token tracks the order through `pending → confirmed → shipped`. Data states track the order's contents, the customer's address, the payment amount.

## Net Types and Typed Links

Not all Petri nets are alike. An order-processing workflow and an epidemiological simulation both use places, transitions, and arcs, but their tokens mean fundamentally different things. **Net types** classify Petri nets by how their tokens behave, what invariants hold, and how they compose.

### The Five Types

The five types are declared in go-pflow's [`metamodel/compose.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose.go) as the `NetType` of a subnet in a composed bundle.

| Type | Token Semantics | Intended invariant |
|------|----------------|-----------|
| **WorkflowNet** | Single control-flow token (cursor) | Mutual exclusion — cursor in exactly one state |
| **ResourceNet** | Countable inventory tokens | Conservation — total tokens constant |
| **GameNet** | Turn-based tokens with player roles | Both mutual exclusion and conservation |
| **ComputationNet** | Continuous quantities via ODE rates | Flux balance at steady state |
| **ClassificationNet** | Signal tokens with threshold activation | Threshold firing conditions |

The last column is what each type is for, not what go-pflow checks. Bundle validation checks one of these properties itself: it warns when a WorkflowNet does not start with exactly one token. The rest are the modeller's to declare as constraints and to verify, as the composition example below does for Orders and Inventory. [Appendix E](appendix-e-categorical-foundations.md#net-types-as-sub-smcs) reads each type as a candidate sub-symmetric-monoidal category and says plainly that closure is asserted, not proved, for all five.

Each type has a typical example. In a WorkflowNet a single token is a cursor through a sequential process, such as an order moving through `pending → confirmed → shipped → delivered`; with one token it is a finite state machine drawn as a net. In a ResourceNet the tokens are countable, fungible things, such as a warehouse's 100 tokens in `available`, consumed by `reserve` and produced into `reserved`, and the P-invariant says nothing is created or destroyed. A GameNet combines the two: in tic-tac-toe, empty cells hold tokens that a move consumes, and a pair of turn places that together hold one token alternates the players ([Chapter 6](ch06-game-mechanics.md) builds the pair, and shows what a single turn place leaves unenforced). A ComputationNet has continuous quantities that fire at rates, the mass-action kinetics of [Chapter 3](ch03-discrete-to-continuous.md), and an SIR epidemic model is the usual example. In a ClassificationNet tokens accumulate as evidence and a transition fires when a threshold is met, as a spam filter might for suspicious-sender and link-density signals; this book does not build that model.

### Why Types Matter

At the structural level, all five types are Petri nets. The type annotations matter because they constrain composition. When you connect two nets, the types determine what connections are valid:

- An **EventLink** connects transitions to transitions across schemas — when one fires, the other fires too
- A **DataLink** connects places to places — read-only observation across schema boundaries
- A **TokenLink** transfers tokens between schemas — resource coupling with cross-boundary conservation
- A **GuardLink** gates a transition in one schema on a place in another — constraint coupling

The legality rules are a small table in [`metamodel/compose_matrix.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_matrix.go). A TokenLink may join only nets whose places count fungible things, ResourceNets and GameNets, so a workflow cursor cannot be fused with an inventory counter. An EventLink is refused if either side is a ComputationNet, whose transitions have no discrete firing instant to synchronise on. DataLinks and GuardLinks are legal between any two types. A subnet with no declared type is legal with every link, so the check protects only the nets that declare a type.

### Composition

Real systems are compositions of multiple nets. An order system combines a WorkflowNet (order lifecycle) with a ResourceNet (inventory), linked by EventLinks:

```
Orders (WorkflowNet):    pending -> confirm -> confirmed -> ship -> shipped
Inventory (ResourceNet): available -> reserve -> reserved -> ship_out -> consumed
```

EventLinks:
1. `orders.confirm → inventory.reserve` — confirming reserves stock
2. `orders.ship → inventory.ship_out` — shipping consumes reserved stock

This bundle exists as code: `ordersInventoryBundle` in go-pflow's [`metamodel/compose_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_test.go), with one token in `pending` and 10 in `available`. Each schema declares its own property. The Orders WorkflowNet declares mutual exclusion, `tokens("pending") + tokens("confirmed") + tokens("shipped") == 1`; the Inventory ResourceNet declares conservation, `tokens("available") + tokens("reserved") + tokens("consumed") == 10`.

This is **assume-guarantee reasoning**: each component is verified in isolation, and composition only needs to check the boundaries. `TestComponentInvariantsSurviveComposition` in [`metamodel/compose_verify_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_verify_test.go) flattens the bundle, recomputes the P-invariants from the incidence matrix of the whole, and checks that for each component some composite invariant covers all three of its places. It checks the support of the invariants, not their weights.

The flattened net does not depend on the order in which subnets and links are declared. `TestFlattenAssociativity` checks this on a chain of three subnets, swapping the order of the links and of the subnets and comparing the results.

Composition here is a gluing, which is why the order does not matter. With no links the composite is the disjoint sum of the subnets; each link then glues along a boundary. A TokenLink or a DataLink identifies two places, an EventLink identifies two transitions, and a GuardLink identifies nothing, lowering to an inhibitor arc or a guard instead. In plain words the composite is the subnets side by side, with the places or transitions that an EventLink, a DataLink or a TokenLink joins made one; in the vocabulary of [Appendix E](appendix-e-categorical-foundations.md#net-types-as-sub-smcs) it is a pushout, not a coproduct, built as a quotient by the equivalence the links generate.

One of the link rules refuses a bundle and names its own repair. A DataLink is read-only observation, so go-pflow rejects one whose observer has an ordinary arc on the observed place (`E_DATALINK_CONSUMES`), and the message says to express the dependency as a read arc (`tokens >= n`), an inhibitor arc or a guard. `FlattenWithMap` validates before it builds anything, so such a bundle does not flatten, and `TestDataLinkRejectsConsumingArc` pins the case. Unlike a check the caller can leave unset, such as the guard evaluator of the runtime above, the rule holds for every composite go-pflow flattens, and its error points at the fix. Its reach is the validator's own rules: it does not say that a bundle means what its author intended.

Composition is not monotonic. Adding an *unlinked* schema just sets the two nets side by side (the monoidal product of Appendix E) — they share nothing, so each behaves exactly as it did alone. But adding a *link* restricts. An EventLink is a rendezvous: the fused transition fires only when every participant is enabled, so `inventory.reserve` can no longer fire whenever stock exists — it must wait for an order to confirm. A GuardLink gates by construction. A TokenLink introduces a shared place that constrains its consumers. Each of these removes behavior rather than adding it. In the example above the restriction can be counted by hand. Inventory alone can reach every marking whose three counts are non-negative and sum to 10, and there are $\binom{12}{2} = 66$ of them. Composed with Orders, `reserve` fires only with `confirm` and `ship_out` only with `ship`, each at most once, so the composite reaches 3 markings. `TestEventLinkRestrictsBehavior` checks that the composed count is smaller and logs both; run at the commit above, it logged `inventory alone: 66 states; composed: 3 states`, which matches the hand count.

What survives an EventLink is **refinement**: every firing sequence of the composite, projected onto a component's transitions, is a firing sequence of that component alone. `TestProjectionRefinement` checks the marking form of this on the Orders + Inventory bundle: every reachable composite marking, projected onto Orders, is reachable in Orders alone. Refinement is what assume-guarantee needs, and it is what preserves *safety* — invariants, mutual exclusion, conservation. It does not preserve *liveness*: a component that could always eventually fire may, once linked, wait forever on a partner. Links that fuse places (TokenLinks, DataLinks) give a weaker guarantee, because the other side can add or remove tokens in the shared place (with a DataLink only the observed side can, since the observer may only read it); there a component's conservation law carries over only when the other side has an invariant that agrees with it on the shared places. Appendix E, [Composition Preserves Safety, Not Liveness](appendix-e-categorical-foundations.md#composition-preserves-safety-not-liveness), states both cases with their evidence.

## The Execution Pipeline

From source text to running model, the token language follows a classic interpreter pipeline (lexer, parser, interpreter, runtime), whose lexer, parser and interpreter [Appendix B](appendix-b-token-grammar.md) describes. The interpreter ([`interpret.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/dsl/interpret.go)) validates the tree it is given: IDs unique and non-empty, every arc joining a declared state to a declared action. The runtime ([`runtime.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/runtime.go)) executes actions against a snapshot of the state, and `Runtime.ExecuteWithBindings` runs an action in this order:

1. **Guard check**: evaluate the guard with the caller's bindings, if a guard evaluator is set
2. **Enablement**: every token input holds at least its arc's weight (an inhibitor input, fewer)
3. **Input processing**: consume tokens on token arcs; subtract the bound value on data arcs
4. **Output processing**: produce tokens on token arcs; add the bound value on data arcs
5. **Sequence**: increment `Runtime.Sequence`
6. **Invariant check**: evaluate every constraint against the token counts, if checking is on and an evaluator is set

If the guard fails or the action is not enabled, the call returns an error and nothing changes. If a constraint fails, the call returns an error but the update stays, as described under [Guard vs. Invariant](#guard-vs-invariant). `Sequence` counts executed actions; a caller can compare it to detect a stale snapshot, but the runtime itself does no concurrency control.

```go
schema, err := dsl.ParseSchema(`
  (schema Counter
    (states
      (state count :kind token :initial 10)
      (state done :kind token :initial 0))
    (actions
      (action decrement))
    (arcs
      (arc count -> decrement)
      (arc decrement -> done)))
`)
```

The `ParseSchema` function runs the full pipeline — lexing, parsing, interpretation, and validation — returning an executable schema or an error. `decrement` needs no guard: its input arc already requires a token in `count`, so starting from 10 it is enabled exactly ten times, after which `count` is 0, `done` is 10 and `Execute("decrement")` returns `ErrActionNotEnabled`. Every firing moves one token from `count` to `done`, so `count + done == 10` throughout. This counter is a sketch for this chapter, not a test in go-pflow. We ran it against go-pflow commit `2a9a0e5` through `tokenmodel.NewRuntime`: `Execute("decrement")` succeeded ten times and then returned `ErrActionNotEnabled`, with `count` at 0 and `done` at 10, as derived above.

[Chapter 6: Game Mechanics — Tic-Tac-Toe](ch06-game-mechanics.md) uses this package directly, writing tic-tac-toe in its Go struct-tag form; the other application chapters present their models in other notations, and each of them comes down to the places, transitions, arcs and guards defined here. The guard and the inhibitor arc are the part that falls outside the incidence matrix of [Chapter 2](ch02-mathematics-of-flow.md) and [Chapter 3](ch03-discrete-to-continuous.md), which is where [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) draws the contextual boundary.

## Which Notation When

The notations of this book write the same kind of net by different routes, and they are not interchangeable: the DSL of this chapter has no syntax for weights or inhibitor arcs, and a JSON model that has them cannot in general be written back as DSL ([Appendix B](appendix-b-token-grammar.md#equivalence-with-json)). The table says which to reach for.

| You want to | Write it as | Where |
|---|---|---|
| draw a net and fire it by hand | the visual editor | [Chapter 17](ch17-visual-editor.md) |
| describe a system in plain language | words, given to an AI assistant that is connected to pflow.xyz and builds the net with the connector's tools | [Chapter 18](ch18-code-generation.md) |
| use weights or inhibitor arcs, or exchange a model between tools | the JSON model format | [Appendix C](appendix-c-json-schema.md) |
| build or run a net from Go code | go-pflow's `petri` package and its builder | [Chapter 19](ch19-go-pflow-library.md); [Chapter 5](ch05-resource-modeling.md) builds the coffee shop with it |
| state guards, typed data and constraints as text | the token language | this chapter; [Appendix B](appendix-b-token-grammar.md) |

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Circuit breaker](https://pflow.xyz/?cid=z4EBG9jBUJuK3JKicWuChjYLcw1LTYcVAiiLBcH4XpuPtxzVSmt): [Contextual arc](https://ontology.pflow.xyz/term/contextual-arc)

<!-- /Try it -->
