# Appendix C: Model Format Reference

This appendix documents the model format of go-pflow's `metamodel.Model` ([`metamodel/schema.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/metamodel/schema.go), at v0.36.0): places, transitions and arcs, plus optional blocks for constraints, presentation intent (`view`, `views`), declared parameters and simulation. This is the metamodel JSON, in which places and transitions are arrays and an arc says `from` and `to`. It is not the JSON-LD that the pflow.xyz editor and its tools read, in which places and transitions are objects keyed by id, an arc says `source` and `target`, and `initial`, `capacity` and `weight` are vectors with one entry per token colour (the [editor's format](https://pflow.xyz/llms-full.txt)); that is the form whose content ID [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md) explains. The metamodel JSON is what go-pflow's simulators and verifier read, and what the hosted service sim.pflow.xyz stored and ran until it was retired ([Chapter 18: From Description to Checked Model](ch18-code-generation.md#what-the-retired-service-did) keeps the record).

The Go types decide what is accepted, and where this appendix says what a field does it follows them. The field tables were read from `schema.go`, and the minimal example at the end was run against the types at v0.36.0. Earlier editions of this appendix wrote some conventions as rules: the shapes of names and ids as patterns, an initial count of at least 0, an arc weight of at least 1, and a minimum of one place, one transition and one arc. The tables now mark the first three as conventions and drop the minimums. We found no code in go-pflow v0.36.0 that applies the patterns, the two lower bounds or a minimum of one arc, and a scratch test agrees: a model named `Not A Kebab Name!` with a place `Off-Place` and a transition `S T`, a model with two places of one id, a model with no arc, and a model with an initial count of $-3$ all decode with `DisallowUnknownFields` and pass `ValidateArcs`. The one check that asks for more, `ValidateForCodegen`, wants a name, a place and a transition, that every element be connected, that a data place have a type, and that arc types be ones the build can run. We also checked once, by script, that every JSON field name reachable from `Model` at v0.36.0 appears somewhere in this appendix; the script compares names, not meanings.

## Top-Level Structure

A model is a JSON object with four required fields and several optional ones:

```json
{
  "name": "order-processing",
  "version": "1.0.0",
  "description": "Order fulfillment workflow",
  "places": [...],
  "transitions": [...],
  "arcs": [...],
  "constraints": [...],
  "view": "...",
  "views": [...],
  "parameters": [...],
  "simulation": {...}
}
```

| Field | Required | Type | Description |
|-------|----------|------|-------------|
| `name` | Yes | string | The model's name; the examples write it in kebab-case, a convention that nothing in go-pflow checks |
| `version` | No | string | Semantic version (e.g., `"1.0.0"`) |
| `description` | No | string | Human-readable description |
| `places` | Yes | array | States in the Petri net |
| `transitions` | Yes | array | Actions/events |
| `arcs` | Yes | array | Connections between places and transitions |
| `constraints` | No | array | Invariants that must hold |
| `view` | No | string | Presentation intent: prose saying what an application built on the model should be |
| `views` | No | array | Screens of that application, each a checked projection of the model |
| `parameters` | No | array | Arc weights or capacities exposed as named structural knobs |
| `simulation` | No | object | Objective, players and ODE solver configuration |

"Required" in this table is the format's claim as the book states it. The decoder accepts a model without any of the four fields, and the one check that insists on some of them, `ValidateForCodegen`, is described above.

`metamodel.Model` has a few more optional fields, among them `events` (the data contract for transitions), `decimals` and `unit` (token display), `assertedClasses` and `presentation` (machine-readable console hints); [Parameters and Other Fields](#parameters-and-other-fields) below names them with the rest. `views` has the shape described under [Views](#views).

## Places

A place holds state — either token counts (classic Petri net) or structured data.

```json
{
  "id": "order_received",
  "description": "Order has been received but not yet validated",
  "initial": 1,
  "kind": "token",
  "type": "string",
  "initial_value": null,
  "exported": false,
  "persisted": false
}
```

| Field | Required | Type | Default | Description |
|-------|----------|------|---------|-------------|
| `id` | Yes | string | — | Identifier that arcs refer to, meant to be unique; the examples write it in snake_case, a convention that nothing in go-pflow checks |
| `description` | No | string | — | Human-readable description |
| `initial` | No | integer | `0` | Initial token count, not negative by convention; the Go type is a signed integer and nothing rejects a negative one |
| `kind` | No | `"token"` or `"data"` | `"token"` | Whether this place holds token counts or structured data |
| `type` | No | string | — | Data type for `data` kind places |
| `initial_value` | No | any | — | Initial value for data places |
| `exported` | No | boolean | `false` | Whether externally visible |
| `persisted` | No | boolean | `false` | Whether persisted in event store |
| `capacity` | No | integer | `0` | Upper bound on the token count: the discrete firing rule disables a transition whose firing would leave the place above it. `0` means unbounded |

### Data Types

For `kind: "data"` places, the `type` field specifies the data type:

| Type | Description |
|------|-------------|
| `string` | Text value |
| `int64` | 64-bit integer |
| `float64` | 64-bit floating point |
| `bool` | Boolean |
| `time.Time` | Timestamp (listed in `schema.go`) |
| `map[string]int64` | Map from string keys to integer values |
| `map[string]string` | Map from string keys to string values |
| `map[string]map[string]int64` | Nested map (e.g., per-user balances by asset) |

## Transitions

A transition is an action that fires when enabled.

```json
{
  "id": "validate_order",
  "description": "Validate the order details",
  "guard": "amount > 0",
  "event_type": "OrderValidated",
  "http_method": "POST",
  "http_path": "/api/validate",
  "bindings": [
    {"name": "amount", "type": "number", "value": true}
  ]
}
```

| Field | Required | Type | Default | Description |
|-------|----------|------|---------|-------------|
| `id` | Yes | string | — | Identifier that arcs refer to, meant to be unique (snake_case in the examples, by convention) |
| `description` | No | string | — | Human-readable description |
| `guard` | No | string | — | Boolean precondition (guard DSL) |
| `event_type` | No | string | PascalCase of id | Custom event type name (go-pflow marks it deprecated) |
| `http_method` | No | string | `"POST"` | HTTP binding hint: `GET`, `POST`, `PUT`, `DELETE`, `PATCH` |
| `http_path` | No | string | `/api/{id}` | HTTP binding hint; go-pflow's simulators ignore both |
| `bindings` | No | array of objects | — | Operational data the transition reads or writes |
| `rate` | No | number | — | Firing rate for simulation |
| `delay` | No | number | — | A deterministic firing duration, in model time units. The transition starts the instant it is enabled, consumes its inputs then, and produces its outputs exactly `delay` later; `rate` is ignored, and a delayed transition must consume something |
| `stages` | No | integer | — | A phase-type (Erlang-k) duration: the delay is the sum of `stages` exponential stages, each at `stages` times `rate`, so the mean is unchanged and the variance falls by a factor of `stages`. `0` and `1` both mean plain exponential |
| `schedule` | No | array of `{until, value}` | — | The rate as piecewise-constant over model time: `value` firings per unit time until model time `until`, the last segment holding to the end of any run. When declared it defines the rate for the whole horizon, and `rate` becomes the nominal figure tools display |

`delay`, `stages` and `schedule` are the transition fields that decide whether the continuous reading of [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) applies, and go-pflow's continuous engine, `stochastic.Forecast`, declines each of them. We ran the minimal example below with one of them added to its `switch` transition at go-pflow v0.36.0. `Model.Gating()` names `delay: 2.5` and `stages: 3`, and `stochastic.Forecast` returns a result marked as diverged, with the reason, instead of integrating them as plain exponential. A `schedule` of two segments does not appear in `Gating()`, but `Forecast` declines it too, saying that it would run the declared day shape flat. For `stages`, the schema's own comment adds that `ExpandStages` turns the declaration into an ordinary chain of stage places and transitions, which any engine can run.

go-pflow's `Transition.Bindings` is an array of `Binding` objects with fields `name`, `type`, `keys` (map access path), `value` (true for the transferred amount) and `place`. Go's JSON decoder does not turn an object into an array, so an object-form `bindings` fails to parse by the types. The old map form survives as the separate field `legacy_bindings`. The binding in the example above is copied from pflow-xyz's [`extend-operations.json`](https://github.com/pflow-xyz/pflow-xyz/blob/7675452ed0cb209f5bf35bcfd73239c1d601a077/examples/showcase/fixtures/extend-operations.json) fixture.

### Guard Syntax

Guards are boolean expressions evaluated against the current state, in go-pflow's guard DSL, [`tokenmodel/guard`](https://github.com/pflow-xyz/go-pflow/tree/v0.36.0/tokenmodel/guard). Its operators and built-in functions are described in the guards section of [Chapter 4: The Token Language](ch04-token-language.md), and [Appendix B](appendix-b-token-grammar.md) shows where a guard sits in a DSL schema. The marking aggregates `tokens`, `sum`, `count`, `minOf` and `maxOf` are defined under [Objective Functions](#objective-functions) below, where they serve as the vocabulary of the `objective` field.

## Arcs

An arc connects a place to a transition (input) or a transition to a place (output).

```json
{
  "from": "balances",
  "to": "transfer",
  "weight": 1,
  "keys": ["from"],
  "value": "amount"
}
```

| Field | Required | Type | Default | Description |
|-------|----------|------|---------|-------------|
| `from` | Yes | string | — | Source element ID |
| `to` | Yes | string | — | Target element ID |
| `weight` | No | integer | `1` | Tokens consumed or produced, a positive integer by convention; a threshold on read and inhibitor arcs. An absent weight decodes to 0 in the Go type and reads as 1 |
| `type` | No | `"inhibitor"` or `"read"` | normal | Arc kind |
| `kinetic` | No | boolean | `true` | Whether an input place scales the firing rate |
| `keys` | No | array of strings | — | Map access keys for data places |
| `value` | No | string | `"amount"` | Value binding name |

Neither contextual kind moves tokens. A fragment such as `{"from": "queue", "to": "start", "type": "inhibitor"}` blocks the transition `start` while the place `queue` holds at least `weight` tokens, and `"type": "read"` allows it only while the place holds at least `weight` tokens. These are the contextual arcs of [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries), outside the incidence matrix. Setting `kinetic: false` keeps an input arc's enabling and consumption but removes its place from the rate product. go-pflow's [`metamodel/validation.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/metamodel/validation.go) rejects three things here: an unknown `type`, which is not quietly run as a normal arc; a read arc that does not run place → transition; and `kinetic: false` on any arc other than a consuming place → transition arc.

## Constraints

An invariant that must always hold.

```json
{
  "id": "conservation",
  "expr": "received + validated + shipped + completed == 1"
}
```

| Field | Required | Type | Description |
|-------|----------|------|-------------|
| `id` | Yes | string | Unique identifier |
| `expr` | Yes | string | Boolean expression over place token counts |

## Views

`view` is one prose statement of what an application built on the model should be ("let two players play on the board; a click fires that cell's move transition"). `views` decomposes it into screens. Each entry is a named projection of the model, the places and transitions one screen shows, plus a prompt for whoever builds that screen and links to the screens it can navigate to.

```json
{
  "id": "board",
  "title": "Play",
  "role": "board",
  "prompt": "The nine cells as a grid; a click fires that cell's move for the player whose turn it is.",
  "places": ["x00", "o00", "turn_x", "turn_o"],
  "transitions": ["x_play_00", "o_play_00"],
  "links": ["trust"]
}
```

| Field | Required | Type | Description |
|-------|----------|------|-------------|
| `id` | Yes | string | Unique view identifier, referenced by `links` |
| `title` | No | string | Human-readable screen name |
| `role` | No | string | Kind of screen; conventional values are `board`, `dashboard`, `controls`, `advisor`, `trust` and `log` |
| `prompt` | No | string | This screen's share of the presentation intent, as prose |
| `places` | No | array of strings | Places the screen shows (empty means all) |
| `transitions` | No | array of strings | Transitions the screen may fire (empty means all) |
| `links` | No | array of strings | IDs of the views reachable from this one |

Nothing executes `view` or a view's `prompt`; they are read by whoever writes the application. The references are checkable in principle, and the comment on `Views` in `schema.go` calls them so: a view that names a place the model lacks "is an error, not a stale comment". We searched go-pflow at v0.36.0 for code that makes it one and found none. Outside `Clone` and its test, no Go source in the repository names `Model.Views`, and the package's two view tests check only that an empty list leaves a model's marshalled bytes alone and that a clone carries the views. So the types accept a view that names a place, a transition or a linked view that does not exist, a repeated view `id`, or a `role` outside the six listed above. The author's record is that the retired hosted service refused to store such a model; that is stated, and neither its source (never public) nor the service (retired) can be checked now. Both fields are part of the marshalled model that a model id is a hash of (see [Identity and Change](#identity-and-change)), so the same net presented as a game and as a dashboard is two models.

## Parameters and Other Fields

A `parameters` entry names a decision variable that lives in structure and not in the marking or the rates: `arcs` binds the weight of every listed arc (each named by its `from` and `to`), moved together, or `capacity` binds the capacity of the named place, and `min` and `max` bound an assignment, inclusive, with zero meaning unbounded. The remaining fields are metadata, display and application data, summarised here from the comments in `schema.go`:

| Type | Fields | What they are |
|------|--------|---------------|
| `Place` | `resource`, `tags`, `x`, `y` | A consumable-resource flag; metadata, where a key prefixed `refine.` seeds colour refinement and every other key changes no derivation; layout |
| `Transition` | `guardUnrepresentable`, `event`, `emits`, `fields`, `duration`, `minDuration`, `maxDuration`, `clearsHistory`, `tags`, `x`, `y` | A flag for a source precondition that could not be written as a guard, so the net over-approximates it; event references; SLA durations as strings; layout and metadata |
| `Model` | `events`, `decimals`, `unit`, `assertedClasses`, `presentation` | Event contracts, token display, declared parameter classes and console theming, detailed in the rows below |
| `Event`, `EventField` | `id`, `name`, `description`, `fields`; `name`, `type`, `of`, `required`, `description` | The data contract of an event and its typed fields (`of` is the element type of an array or object) |
| `TransitionField`, `FieldOption` | `name`, `label`, `type`, `required`, `default`, `autoFill`, `placeholder`, `options`, `description`; `value`, `label` | The input form a transition's action presents |
| `AssertedClass` | `id`, `members`, `note` | Elements a modeller declared to be one parameter class, which a tool must treat as an assumption and not as a discovery |
| `Presentation` | `title`, `accent`, `labels`, `units`, `groups`, `disruptions` | Console theming; a console must render the model without it |
| `ControlGroup` | `id`, `title`, `description`, `members` | A caption and the place and transition ids it groups; every member must exist |
| `Disruption` | `id`, `label`, `description`, `marking`, `rates`, `schedule` | A named one-click hypothetical: a starting marking, rate overrides or piecewise schedules, merged into the run |

## Simulation

ODE simulation configuration for AI move evaluation.

```json
{
  "objective": "win_x - win_o",
  "players": {
    "x": {
      "maximizes": true,
      "turnPlace": "turn_x",
      "transitions": ["move_x_0", "move_x_1"]
    },
    "o": {
      "maximizes": false,
      "turnPlace": "turn_o",
      "transitions": ["move_o_0", "move_o_1"]
    }
  },
  "solver": {
    "tspan": [0, 10],
    "dt": 0.01,
    "rates": {
      "move_x_0": 1.0,
      "move_o_0": 1.0
    }
  }
}
```

In the Go type a player's `maximizes` has no default: when the key is absent it decodes as `false` and the player minimizes. Write it out for every player.

### Objective Functions

The `objective` field is a numeric guard-DSL expression, using arithmetic and the aggregate functions below. The same functions are available to guards and constraints. Except for `tokens`, each function takes a place-ID **prefix** and ranges over every token place whose ID starts with the argument. The definitions are `MakeAggregates` in go-pflow's [`tokenmodel/guard/aggregate.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/guard/aggregate.go), which also accepts `min` and `max` as names for `minOf` and `maxOf`. The same file's `MakeAggregatesWithData` extends the four prefix functions to a map-valued data place, ranging over the map's values; the table describes the marking-only `MakeAggregates`.

| Function | Description | Example |
|----------|-------------|---------|
| `tokens('place')` | Token count at exactly that place | `tokens('goal')` |
| `sum('prefix')` | Total tokens across matching places | `sum('score')` |
| `count('prefix')` | Number of matching places holding at least one token | `count('inventory')` |
| `minOf('prefix')` | Smallest count among matching places (0 if none match) | `minOf('health')` |
| `maxOf('prefix')` | Largest count among matching places (0 if none match) | `maxOf('score')` |

### Solver Configuration

| Field | Type | Description |
|-------|------|-------------|
| `tspan` | `[number, number]` | Time-span hint |
| `dt` | number | Time-step hint |
| `rates` | object | Per-transition firing rates; each transition's `rate`, else `1.0`, where a transition is not listed |

go-pflow's `SolverConfig` documents `tspan` and `dt` as hints for clients that read them and applies no default to either. Its `stochastic` package uses `rates` but takes the horizon and sample grid from its own options, not from these fields.

## Identity and Change

Two facts about identity are stated in comments in `schema.go`, and we read them there. The first is that model ids are the sha256 of the marshalled model, and that downstream consumers pin against them. No function in the `metamodel` package computes that id, so the sentence records the practice of the consumers, such as the retired sim.pflow.xyz, and not code in this repository. The second is that the format grows without moving the id of an old model. The fields added later (`view`, `views`, `parameters`, `schedule`, `stages`, `delay` and `tags`) carry `omitempty`, and their comments give the reason: a model written before the field existed marshals byte for byte as it did, so its id does not move. `kinetic` is a `*bool` for the same reason, so that absence means true and the non-default is the value that gets written. `view` and `views` are in the hash on purpose: intent is part of what a model is, so a content id should say whether you have the game or the dashboard, and the references in `views` are checkable.

One gap is stated in the same file. Nothing rejects unknown JSON fields: Go's default decoder drops a key the type does not define, so a binary written before `kinetic` existed reads `"kinetic": false` as a kinetic arc and quietly runs the old rate law. We confirmed the decoder behaviour at v0.36.0: `json.Unmarshal` accepts a model with an unknown key and ignores it, and a decoder with `DisallowUnknownFields` rejects it. The retired sim.pflow.xyz service, by the author's record, used a stricter decoder of its own that refused an unknown key and named the key it most likely meant ([Chapter 18](ch18-code-generation.md#what-the-retired-service-did) gives the account); its source was never public and the service is gone, so that is stated and not checkable. go-pflow also keeps the field set honest with a test. `TestModelLDContextCoversTheSchema` in [`metamodel/jsonld_test.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/metamodel/jsonld_test.go) fails when a JSON field of `Model` has no term in the package's JSON-LD context, so a new field cannot merge without a definition. This appendix is the opposite case, a table kept by hand, and the name check in the introduction is a one-time comparison and not a gate.

Which JSON a content ID names is a separate question. The CIDs of [Chapter 15](ch15-identity-content-ids.md) are computed over the editor's JSON-LD after canonicalisation, not over this metamodel JSON, so a hash of this JSON is not one of those CIDs and says nothing about one. The two are also not interchangeable spellings of one document: the description of the pflow.xyz tool `pflow_bundle_net` says that the editor's format cannot say a guard or a data place, and that the tool refuses, naming it, a composition that needs one. A model in this format that has either has no spelling in the editor's.

## Minimal Example

A small model that satisfies the format:

```json
{
  "name": "toggle",
  "places": [
    {"id": "off", "initial": 1},
    {"id": "on"}
  ],
  "transitions": [
    {"id": "switch"}
  ],
  "arcs": [
    {"from": "off", "to": "switch"},
    {"from": "switch", "to": "on"}
  ]
}
```

This defines a one-shot toggle: a token starts in `off`, the `switch` transition fires, and the token moves to `on`, where it stays because nothing consumes from `on`. The model uses only the four required fields. `on` takes the default `initial` of 0, and both arcs take the default weight of 1. We ran this example against go-pflow v0.36.0: it decodes into `metamodel.Model` with `DisallowUnknownFields`, `ValidateArcs` and `ValidateForCodegen` return nothing, `Gating()` is empty, and `stochastic.Forecast` over a horizon of 10 gives `on` ≈ 0.99995 and `off` ≈ 0.00005. Running the forecast checks that the engine reads the model and that the toggle completes; it does not check that the model says what its author meant.
