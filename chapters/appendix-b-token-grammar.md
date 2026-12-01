# Appendix B: Token Language Grammar

This appendix describes the S-expression DSL for token model schemas, which [Chapter 4: The Token Language](ch04-token-language.md) introduces along with the guard expressions it carries. The implementation is go-pflow's [`tokenmodel/dsl`](https://github.com/pflow-xyz/go-pflow/tree/v0.36.0/tokenmodel/dsl) package at v0.36.0 (`lexer.go`, `parser.go` and `interpret.go`). The description is kept by hand, and the parser is its authority. We checked it two ways: the package's tests pass (`go test ./tokenmodel/...`, macOS arm64, Go 1.25.6), and a recognizer that we wrote from the grammar and the lexical paragraph below accepts and rejects the same inputs as `dsl.Parse` on 13,538 inputs. They are the two schemas of the examples section, the minimal schema `(schema Test (version v1.0.0))`, the one-token variants of those three, and 25 hand-written cases. A variant deletes a token, repeats it, replaces it with one of 33 fixed tokens, inserts one of them before it, or appends one at the end. The 33 are `(`, `)`, `->`, the words `schema`, `version`, `states`, `actions`, `arcs`, `constraints`, `state`, `action`, `arc`, `constraint`, `map`, `list`, `nil`, `x` and `token`, the keywords `:type`, `:kind`, `:initial`, `:exported`, `:guard`, `:keys`, `:value` and `:bogus`, the integers `42`, `-7` and `99999999999999999999`, `3.5`, the string `"s"`, the guard `{a > 0}` and `@`. Of the 13,538 inputs both accept 1,079 and both refuse 12,459. That is agreement on accept or reject over those inputs, not on the tree the parser builds, and the recognizer and the generator of the inputs are scratch programs that are not in the repository.

## The Grammar

```ebnf
schema     = "(" "schema" SYMBOL { clause } ")" ;
clause     = "(" "version" SYMBOL ")"
           | "(" "states" { state } ")"
           | "(" "actions" { action } ")"
           | "(" "arcs" { arc } ")"
           | "(" "constraints" { constraint } ")" ;
state      = "(" "state" SYMBOL { ":type" SYMBOL | ":kind" SYMBOL
                                | ":initial" value | ":exported" } ")" ;
action     = "(" "action" SYMBOL { ":guard" GUARD } ")" ;
arc        = "(" "arc" SYMBOL "->" SYMBOL
                  { ":keys" "(" { SYMBOL } ")" | ":value" SYMBOL } ")" ;
constraint = "(" "constraint" SYMBOL GUARD ")" ;
value      = INT | STRING | "nil" | "(" "map" ")" | "(" "list" ")" ;
```

The capitalised names are lexer tokens. A `SYMBOL` is a letter or `_` followed by letters, digits and `_ - [ ] .`, so `map[string]int64`, `v1.0.0` and `ERC-020` are single symbols; a `-` not followed by `>` or a digit also starts one. A `:keyword` is a colon and then the same characters. An `INT` has no decimal point and must fit in 64 bits (the parser refuses a larger one, with `strconv.ParseInt`'s "value out of range"), a `STRING` is double-quoted with backslash escapes, and a `GUARD` is the text between `{` and its matching `}`, kept as one string. Whitespace separates tokens, and `;` starts a comment to the end of the line.

The name and the version are symbols, so a quoted string in either place is a parse error. No clause is required (`(schema Test (version v1.0.0))` is complete, per `TestParser_MinimalSchema`), clauses come in any order, and a repeated clause replaces the earlier one. An unknown keyword inside a form, or an unknown clause name, is an error.

Three behaviours are outside the grammar, because the parser is lenient there. The package's tests do not cover them, and our checks did. The lexer reports a character it does not recognise, such as `@` or `#`, as end of input; inside a clause that is a parse error, but between clauses it ends the schema, and every later clause is dropped without a word. The parser stops at the `)` that closes the schema or at the end of the input, so a missing final `)` and trailing text are both accepted. And the lexer tests bytes, so non-ASCII text falls into the first case: `(schema café (version v1))` parses, as a schema named `caf` plus one stray byte, with no version.

## Defaults and Traps

A state's `:kind` defaults to `data`. The parser accepts any symbol there, and `Interpret` treats anything but `token` as `data`, whereas the JSON model format defaults a place to `token`, so a token-counting place in the DSL needs `:kind token`. A state's `:type` is stored as written and never checked, `:initial` takes `(map)` or `(list)` for an empty map or list, and an arc's `:value` defaults to `amount` at runtime.

The parser accepts any two symbols around `->`. `Interpret` checks afterwards, through `Schema.Validate` ([`tokenmodel/validate.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/validate.go)), that an arc joins a state and an action and that both ends are declared. The DSL has no syntax for arc weight or for inhibitor and read arcs: go-pflow's `tokenmodel.Arc` has `Weight` and `Type` fields, but the parser, the builder and the struct-tag dialect never set them, so every DSL arc is normal with weight 1, and the contextual arcs of [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) have to be written in JSON or Go.

A guard is a string to the DSL. The parser stores it, and go-pflow's [`tokenmodel/guard`](https://github.com/pflow-xyz/go-pflow/tree/v0.36.0/tokenmodel/guard) package evaluates it later, as the guards section of [Chapter 4](ch04-token-language.md) describes. A constraint takes the same braces, and `Schema.Validate` does not look at it. `tokenmodel.Runtime` ([`runtime.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/runtime.go)) evaluates constraints against the token counts after each action, provided `CheckConstraints` is true (the default) and a guard evaluator has been supplied. A constraint is therefore a runtime assertion about the markings a run visits, not a proof over every reachable marking. `EvaluateInvariantWithData` ([`guard/invariant.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/guard/invariant.go)) can total a map, so that `sum(balances)` works, but the runtime does not call it. Its check receives only token counts and cannot see the `balances` map in the first example below.

## Complete Examples

Neither example is in go-pflow's test suite, so we ran both. Each parses, interprets and validates at v0.36.0: the ERC-20 schema has 2 states, 2 actions, 4 arcs and 1 constraint, and the order workflow has 4 states, 3 actions, 6 arcs and 1 constraint. The nearest tested schema is `erc020DSL` in [`dsl_test.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/dsl/dsl_test.go), a fuller ERC-20 with allowances and `burn`.

```lisp
(schema erc20-token
  (version v1.0.0)

  (states
    (state balances :type map[string]int64 :exported)
    (state total_supply :type int64 :initial 0 :exported))

  (actions
    (action transfer :guard {balances[from] >= amount && amount > 0})
    (action mint :guard {amount > 0}))

  (arcs
    (arc balances -> transfer :keys (from) :value amount)
    (arc transfer -> balances :keys (to) :value amount)
    (arc mint -> balances :keys (to) :value amount)
    (arc mint -> total_supply :value amount))

  (constraints
    (constraint conservation {sum(balances) == total_supply})))
```

```lisp
(schema order-processing
  (version v1.0.0)

  (states
    (state received :kind token :initial 1)
    (state validated :kind token)
    (state shipped :kind token)
    (state completed :kind token))

  (actions
    (action validate)
    (action ship)
    (action deliver))

  (arcs
    (arc received -> validate)
    (arc validate -> validated)
    (arc validated -> ship)
    (arc ship -> shipped)
    (arc shipped -> deliver)
    (arc deliver -> completed))

  (constraints
    (constraint conservation {received + validated + shipped + completed == 1})))
```

The conservation constraint of the order workflow holds by construction: each action has one input arc and one output arc of weight 1, so every firing moves the single token one place along the chain. We also ran it. On go-pflow's `tokenmodel.Runtime`, `validate`, `ship` and `deliver` in turn left the four counts summing to 1 each time, and a fourth `deliver` returned "action not enabled". The runtime had no guard evaluator, so it did not evaluate the constraint itself; the sums are ours.

## Equivalence with JSON

The DSL is one of three front ends (the parser, a fluent builder `dsl.Build` and a struct-tag dialect `dsl.ASTFromStruct`) that build one syntax tree, which `Interpret` turns into a `tokenmodel.Schema` and validates. They do not always agree: the builder and struct-tag paths default the version to `v1.0.0` and give token states the type `int`, where the parser leaves both empty unless the source sets them.

A parsed schema also has two JSON forms, and this table is the correspondence between the language and the model. The first is `tokenmodel.Schema` itself ([`tokenmodel/schema.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/tokenmodel/schema.go)). The second is the model format of [Appendix C: Model Format Reference](appendix-c-json-schema.md). go-pflow's `metamodel.FromTokenModel` ([`metamodel/convert.go`](https://github.com/pflow-xyz/go-pflow/blob/v0.36.0/metamodel/convert.go)) converts the first into the second:

| DSL | `tokenmodel.Schema` JSON | Appendix C model JSON |
|-----|--------------------------|-----------------------|
| `(state id :kind token :initial 1)` | `{"id": "id", "kind": "token", "initial": 1}` | `{"id": "id", "kind": "token", "initial": 1}` |
| `(action id :guard {expr})` | `{"id": "id", "guard": "expr"}` | `{"id": "id", "guard": "expr"}` |
| `(arc src -> tgt :keys (k) :value v)` | `{"source": "src", "target": "tgt", "keys": ["k"], "value": "v"}` | `{"from": "src", "to": "tgt", "weight": 1, "keys": ["k"], "value": "v"}` |
| `(constraint id {expr})` | `{"id": "id", "expr": "expr"}` | `{"id": "id", "expr": "expr"}` |

`FromTokenModel` drops each data state's `:initial`, so a tool that accepts DSL input this way has to copy it into the place's `initial_value` itself. Arc weights and types, transition rates, views, parameters and the other fields of Appendix C have no DSL syntax, so every DSL schema has a JSON model, but a JSON model cannot in general be written as DSL without losing fields. The correspondence loses information in one direction only.

## A Grammar That Is a Source Versus a Grammar That Is a Copy

The grammar above is a copy. The parser came first, the grammar was read out of its code, and nothing but the comparison we ran for this edition keeps the two in step. The repository holds no grammar file for the DSL and no test that compares one with the parser, so the next change to `parser.go` can make this appendix wrong while every build passes.

BeatScript, the language of [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md), is built the other way round. It keeps one file, [`grammar.ebnf`](https://beatscript.app/grammar.ebnf), which its reference calls the language's one source of truth. The grammar block in that [reference](https://beatscript.app/docs/BEATSCRIPT.md) and the [Grammar page](https://beatscript.app/grammar), which draws every production as a railroad diagram, are generated from the file. Tests in [`crates/djlive/tests/grammar.rs`](https://github.com/stackdump/beatscript/blob/main/crates/djlive/tests/grammar.rs) hold it to the parser in both directions: every example program must be a sentence of the grammar, every sentence the grammar writes must be a program the parser reads, and a docs block that stops matching the file fails the build. We read those tests and ran them on the commit named in Chapter 22, and its 17 passed. A program with an error is refused whole, with its line and column, where this DSL's parser can drop the rest of a schema without a word.

A copy is as good as the last comparison with the code, and this appendix can say only that it agreed on the inputs we tried. A generated page cannot drift silently from its source for as long as the build runs the check that regenerates it and compares. For these tests the public repository's workflow does name the crate that holds them; we read the workflow and did not read a run's log. A block editor whose tables are generated from the same grammar has a drift test of its own, in the public main branch since 30 November 2026; [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md) describes it and reports that the same workflow did not name that crate when we read it.
