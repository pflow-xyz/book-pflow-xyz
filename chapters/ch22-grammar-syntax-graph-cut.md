# One Grammar, Many Views — The Syntax Graph and Its Cut

**Learning objective**: Read a grammar as a graph, say what a person decides in a block editor and what the grammar supplies, and tell a structural constraint from a skippable check.

[Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#text-and-net-two-faces-of-one-object) read one program two ways, as text and as the nets that text compiles to, and found the same program under both. A block editor is a third way to read the same text: pieces on a canvas that snap together like Scratch blocks, where dragging a piece into a slot edits the program. Such an editor has to answer a question the other two faces never ask, which piece fits which slot, and the usual answer is a table that the editor's authors keep beside the language. A table kept beside a language drifts from it.

BeatScript's block editor, which is in progress and not yet in the public main branch, computes that table from the grammar file that already defines the language. It leaves a person the cut, which is where the block boundaries fall, and also the hand-kept slot labels and piece kinds; the drift test, which fails the build when the cut leaves a gap and which a later section describes, covers the piece kinds and not the labels. The grammar already has other views. Its opening comment says that the [Grammar page](https://beatscript.app/grammar) (railroad diagrams), the grammar block of the language reference and the cheat sheet are generated from it, and that a test holds the file to the parser both ways: every example program is a sentence of the grammar, and every sentence the grammar writes is a program the parser reads. The test's header adds that a mismatch fails the build. We read the comment and the test file and did not run the test. The block editor is one more view, with one difference: it needs a human decision, and the arrangement makes sure the decision is made for every production its walk reaches.

The grammar file, the Grammar page and the example programs are public, on the main branch of the [BeatScript repository](https://github.com/stackdump/beatscript). The block editor is not: its crate is in progress and not yet in the public main branch, so we describe it as work in progress, from reading its source and tests on branches that have not been merged, and link to none of it. Nine real productions of the grammar are enough to show the arrangement, and we use the same nine throughout.

<!-- REVIEW(refocus): the Blocks crate was merged to public main (ca63979, 2026-11-30 19:44 -06:00) after the shared wording was fixed. The numbers below were re-run against main's generated tables and are unchanged (114 decisions: 14 piece, 48 field, 15 inline, 37 raw; 71 reached; 38 without a decision). Reword 'in progress, not yet in the public main branch' in this chapter, Chapters 21 and 24 and Appendix E once the lead decides, and let the example script fetch the tables by default -->

## The Grammar as a Graph

A grammar, for a reader who has not met one, is a list of rules. Each rule names a *production* and says what it can be made of. `statement = setting | headed | let | ...` says that a statement is one of the listed things; `call = NAME "(" [ arg { "," arg } ] ")"` says that a call is a name, a bracket, an optional list of arguments and a closing bracket. Quoted words are terminals, written as they appear in a program; `[ x ]` is optional, `{ x }` repeats zero or more times, `|` separates alternatives, and an upper-case name that is not itself a production, such as `NAME` or `INT`, is a token class that the lexer recognises. BeatScript's grammar is one file, [`grammar.ebnf`](https://github.com/stackdump/beatscript/blob/main/crates/djlive/grammar.ebnf), 278 lines defining 152 productions. We counted them by reading the file with a script of our own.

Read each production as a node. An alternative is a *unit alternative* when, setting aside optional and repeated parts, it consists of exactly one other production, and the *unit edge* runs from the production that has the alternative to that one. Two bookkeeping rules complete the definition: an end-of-line token is not counted, so `line = [ statement ] NEWLINE` has an edge to `statement`, and a bare optional part counts as the production it holds. Here are nine connected productions, quoted with their line numbers and without the trailing notes. Of the thirteen alternatives of `atom`, on lines 72 to 84, only the three that are a single bare production are shown.

```ebnf
49  parts   = pitem { "|" pitem } ;
50  pitem   = part
51          | "stack" "(" pargs ")"
52          | "then" "(" pargs ")" ;
53  pargs   = { pexpr "," } pitem { "," pexpr } ;
55  part    = role [ "/" INT ] pattern { param }
56          | role ref { param } ;
67  pattern = term { term } ;
68  term    = atom [ mark ] [ "*" ( INT | "(" arith ")" ) ] { "?" [ prob ] } [ "~" INT ] ;
72  atom    = ...          (* thirteen alternatives, lines 72 to 84 *)
77          | degrees
82          | choose
83          | call
85  call    = NAME "(" [ arg { "," arg } ] ")" ;
86  arg     = arith | KEY | CHORD | ROMAN [ "/" INT ] | NAME | NAME "=" ( arith | WORD ) | "[" pattern "]" | degrees | call | PARAM ;
```

To look at these in a browser, open the [Grammar page](https://beatscript.app/grammar) and go to `#rule-part`, `#rule-pattern` and `#rule-call`: it has a railroad diagram for each production (we counted 152 headings and 152 diagrams in the page, the same as the production count). The second part of the last deck line of the public example `first-beat`, `harmony chord(am) inst=warm-pad`, is a `part` whose `pattern` is a single `call`.

| from | unit edges to | which alternatives made them |
|---|---|---|
| `parts` | `pitem` | `pitem { "\|" pitem }`: one required item |
| `pitem` | `part` | the bare `part` alternative; the other two each need four pieces |
| `pargs` | `pitem` | `{ pexpr "," } pitem { "," pexpr }`: `pitem` is the only required item |
| `part` | none | each alternative has a role and at least one more required item |
| `pattern` | `term` | `term { term }` |
| `term` | `atom` | `atom` followed only by optional or repeated parts |
| `atom` | `call`, `choose`, `degrees` | the three bare-production alternatives |
| `call` | none | `NAME "(" ... ")"` |
| `arg` | `arith`, `call`, `degrees` | the three bare-production alternatives; `KEY`, `CHORD`, `ROMAN`, `NAME` and `PARAM` are token classes, and `"[" pattern "]"` needs three pieces |

Eleven edges leave the nine: seven stay inside the set and four leave it (`atom` to `choose` and to `degrees`, `arg` to `arith` and to `degrees`). One more, from `pexpr` to `pitem`, comes in from outside. Over the whole grammar there are 96 unit edges, leaving 55 productions; the other 97 have none.

A production *derives* another when the second can be reached from the first by walking unit edges, counting the empty walk, so every production derives itself. That is the reflexive transitive closure of the edges, and its meaning is practical: if a place in a program wants an `X`, it takes a bare `Y` exactly when `X` derives `Y`. In the whole grammar `statement` derives 29 other productions, `line` 30 and `def_line` 31, which is why a slot for a line accepts so many kinds of statement.

We recomputed these numbers with a Python script that reads `grammar.ebnf` and ports the walk the editor's generator makes. The script is `examples/ch22-syntax-graph-cut/unit_edges.py` in the book's repository, standard-library Python; it fetches the public grammar and prints the production count, the unit edges, the nine-production table, the closure sizes, the slot table and the worked cases of the section below, and marks each headline count as matching this chapter or not. We ran it before linking it, and every figure in this section came out as printed. It cannot reproduce the cut counts of the next section or most of the drift table further on, because those come from the editor's generated tables, which are in a crate that is in progress and not yet in the public main branch; given that file with `--generated PATH` it prints them as well, and without it it says so and stops. Its edge table equals the generated table in the editor's source row for row. It is a port of the logic, not the Rust code. The grammar file is byte-identical on the main branch, on the in-progress branch and at beatscript.app/grammar.ebnf.

## The Cut

A graph with 152 nodes is not an editor. If every production became a block, the number in `tempo 124` would sit under five levels of nesting (`arith`, `sum`, `product`, `unary`, `primary`), and nobody would drag those apart. Someone has to decide, production by production, how each appears. The editor's generator allows four answers.

| decision | what the editor shows | example |
|---|---|---|
| piece | a block of its own, which can be dragged | `part`, `call`, `section` |
| field | one editable value; the text it covers is edited as a whole | `role`, `deck`, the arithmetic tower |
| inline | no block of its own: its words become its parent's labels and its parts the parent's slots | `pitem`, `term`, `atom` |
| raw | a grey block that keeps its text exactly as written and is edited as text | `evolve`, `sing`, `assert` |

The decisions are one table in the generator, a Rust constant with a line for each production it covers. We counted 114 lines: 14 piece, 48 field, 15 inline and 37 raw, the same in the hand-written table and in the file generated from it. The fourteen pieces are `setting`, `headed` (a deck line), `control`, `part`, `param`, `pattern`, `call`, `let`, `def`, `invoke`, `section`, `arrange`, `end` and `loop`. The other 38 productions have no decision, and none needs one. The walk from `statement`, which stops at every field and raw production, reaches 71 productions, each with a decision. Of the 38 it does not reach, 35 lie beneath a field or a raw production (`rule` and `op` sit under `evolve`, which is raw). The other three are special cases: `STEM`, whose upper-case name makes the generator take it for a token class, and `lyric_text` and `escape`, which describe the text inside a lyric string: no production refers to `lyric_text` (the `lyric` rule names it only in a comment), and only `lyric_text` refers to `escape`.

![The nine productions, their unit edges and the cut: part, pattern and call are pieces; parts, pitem, term, atom and arg are folded away; pargs stays raw text; choose, degrees and arith, outside the nine, are fields](../figures/ch22-syntax-graph-cut.svg)

The table gives the figure's information as text, with what the editor does about each decision, as the crate's documentation describes it.

| production | decision | what the editor does with it |
|---|---|---|
| `parts` | inline | the deck line's list of parts, joined by ` \| ` |
| `pitem` | inline | folded: its only unit alternative is `part` |
| `pargs` | raw | `stack(...)` and `then(...)` over parts stay text, a grey value in the deck line |
| `part` | piece | a block with a role, a pattern slot and params |
| `pattern` | piece | a grid of cells when no cell hides anything, otherwise a row of term pieces |
| `term` | inline | folded into the pattern's row |
| `atom` | inline | its simple cases are fields (a step, a note); `<...>` cycles and `[...]` groups are pieces that stand for `atom` |
| `call` | piece | `e(5,8)`, `arp()`, `chord(am)` and the like, with an argument list |
| `arg` | inline | the call's argument slot |

The neighbours outside the nine are fields: `arith` and its tower are one editable value, and so is `deg(...)`. Take `harmony chord(am) inst=warm-pad`, the second part of the last deck line of the public example `first-beat`. As we read the builder, it becomes a part piece with a role, a pattern piece holding a single call piece `chord(am)` whose argument is a field, and a param piece for `inst=warm-pad`. The folded productions leave no trace on the canvas, which is the point of folding them.

The cut is where the arrangement asks for judgment. Nothing in the grammar says that `pargs` should stay text or that arithmetic should be one field; the grammar says only what the productions are. The crate's documentation lists what it leaves for a second version, as grey raw pieces with their text kept exactly: `evolve`, vocals, the control deck, many other statements, and any part that is `stack(...)` or `then(...)` or holds a `choose` or a string.

## What Fits Where

A connector in the editor is typed by a production. A slot accepts a piece when the slot's production derives the production the piece stands for, and that is the whole rule. A part piece stands for `part`, a call piece for `call`, a cycle or group piece for `atom`. The builder labels its slots by hand: a section's body is typed `line`, a def's body `def_line`, a deck line's list of parts `pitem`, a part's params `param`, a pattern's terms `term`, a group's comma-separated lists `pattern` and a call's arguments `arg`. For the nine, the closure says this.

| a slot typed | also takes a piece standing for |
|---|---|
| `parts`, `pargs` | `pitem`, `part` |
| `pitem` | `part` |
| `pattern` | `term`, `atom`, `call`, `choose`, `degrees` |
| `term` | `atom`, `call`, `choose`, `degrees` |
| `atom` | `call`, `choose`, `degrees` |
| `arg` | `arith`, `call`, `degrees`, and below `arith` the tower `sum`, `product`, `unary`, `primary` |
| `part`, `call` | nothing |

Three cases show it working. A part piece fits a deck line's parts slot, because `pitem` derives `part`, and is refused by a pattern's slot (`term`) and a section's body (`line`), because neither derives it. A call piece fits a pattern's slot, two steps away (`term` to `atom` to `call`), and a call's argument slot, one step away. A cycle or a group stands for `atom`, so it fits a pattern's slot but not an argument slot, because `arg` does not derive `atom`. The grammar's `arg` does list `"[" pattern "]"`, but that alternative needs three pieces and is not a unit edge, so the table never makes it a drop target. The table is conservative by construction: it admits what the grammar says is that thing and nothing more. The editor's own test puts it in a comment: a step is not a call's argument; a call is.

One test in the crate's snapping tests asserts twelve derivations, these among them. We read it and did not run it, and our port agrees with each of the twelve. The shipped script prints the table and the cases above and does not read that test file, so the twelve are not in it. The function `accepts` decides a drop, and the snap preview, the drop and the move of an existing piece all call it. Its two exceptions are stated in the source: a comment or a raw statement fits any statement slot, and no slot accepts the header piece that holds the `#!` lines.

Two checks stand behind the table. A property test draws pseudo-random pairs of piece and place from the example and generated programs. It requires that a refused move changes nothing, that an accepted move is kept only if the program still reads, and that undoing every move returns the original text and CID. And every change is checked by reading it back: made, printed, parsed, and put back if the text does not read. The table decides what the preview offers; the parser decides what is kept.

## A View of the Text, Not a Second Language

The crate's contract states the stance briefly: a block view is another way of seeing the text and no second language, and reading a program into blocks and printing it back gives the same canonical text, and so the same CID. That makes the editor a third face of one program, after the text and the nets of [Chapter 21](ch21-beatscript-language-on-nets.md). An edit made with blocks is an edit of the text, and the nets compile from the text as before. Comments and the `#!` header lines survive the round trip, and apart from the version line they are not part of what the CID names ([Chapter 15](ch15-identity-content-ids.md#how-beatscript-names-a-program)).

The round trip is built to hold rather than hoped to. The crate formats the text and reads it line by line along the canonical layout. Every piece can print itself, and the reader checks each one against its source line: where a piece would print something other than the line it came from, the line is kept as a raw piece instead, and if the tree as a whole still fails to print the formatted text byte for byte, containers and then top-level chunks fall back to raw as well. A test holds the property over a corpus: for the example programs the web can read (57 of the 58, since one needs `import`, which the web has no store for) and 20 programs from the generator (it asserts at least 70 in all), the CID of the workspace read from the text equals the CID of the text, and the text the workspace writes equals the formatter's output. We read the test and did not run it. Its reach is that corpus.

## Why the Cut Is Structural

Split the editor's tables by origin. The generated file holds the list of 152 productions, the 96 unit edges and the fixed words each piece carries, under a notice that it is generated and must not be edited. The closure is computed from the edges when the editor runs, and "what fits where" is that closure and nothing else. The hand-written part is small: the 114-line decision table and the 21 piece kinds, both in the generator's source, and the slot labels in the builder, which are strings.

A drift test holds the halves together. Its first part regenerates the file from the grammar and fails if the checked-in copy differs. Its second fails when a production reachable from `statement` has no decision, or when a decision names a production the grammar no longer has, and it checks that twelve named productions are reachable. Its third checks that every piece kind names a production the grammar has. A new production that the walk from `statement` can reach therefore cannot enter the grammar without somebody making the decision, and since a new statement can always fall back to raw, making it costs one line and nothing is silently dropped. One added beneath a field or a raw production needs only a regeneration of the file and no decision, and is held as text, because the production above it already keeps its whole text. The crate's documentation records that adding the test turned up productions with no decision, those for music taken from elsewhere (`seed`, `gen`, `template` and others); they are raw now.

To see the logic work we ran four edits through our Python port, each on a scratch copy of the grammar text. This simulates the drift logic and is not the Rust test, which we did not run: it shows what the logic reports, not that a build fails. The script's default run does the last row, which needs the grammar alone; the other rows need the editor's generated tables, which it reads only with `--generated`.

| edit to a scratch copy of `grammar.ebnf` | what the port reports |
|---|---|
| none | regenerated tables equal the checked-in ones; no coverage problem |
| a new statement `shout = "shout" INT ;`, listed under `statement` | "`shout` is reachable from `statement` in v1 and has no piece kind and no raw fallback: add it to COVERAGE"; regeneration refuses |
| the same, plus one line for `shout` as raw | no coverage problem, but `shout` joins the list of productions and `statement` gains an edge to it, so the regenerated file differs from the checked-in one until the generator is rerun |
| `end` renamed `finish` | "`finish` is reachable ... and has no piece kind", and "COVERAGE names `end`, which grammar.ebnf no longer has" |
| `pitem` gains the alternative `param` | no coverage problem; the row for `pitem` changes from `part` to `param`, `part`, so the first test would fail until the file is regenerated, after which `pitem` slots accept param pieces with no further edit |

The last row shows the other half of the arrangement. A change to what the grammar derives needs no decision, only a regeneration, and the new fit follows.

Set this against [Appendix B: Token Language Grammar](appendix-b-token-grammar.md#a-grammar-that-is-a-source-versus-a-grammar-that-is-a-copy). The token language's grammar there is kept by hand, written out from go-pflow's lexer and parser, and checked once against the parser: the appendix reports that the grammar and `dsl.Parse` agree on accept or reject over 10,063 inputs, and says that no test in the repository holds the two together. If the parser moved and the appendix did not, nothing would fail. That is a check that was run once and can be skipped, in an appendix that is exact about its reach. The difference is where the grammar lives. BeatScript's lives in one file that the other views are generated from, and a build step compares the generated file with it. The grammar test on the main branch is the public instance of that arrangement for the parser; the Blocks crate carries it one step further out, to a view.

Calling the cut structural is a claim about arrangement, not about the test's force. What the grammar supplies is computed, the closure and the unit-edge table among it, so it cannot go stale. What it leaves a person is the cut, and also the hand-kept slot labels and piece kinds; the drift test covers the piece kinds and not the labels. If a build never ran that test, the arrangement would degrade to a check, which is what Appendix B is. We have not examined how the project's build runs it, and the crate is not yet in the public main branch.

The shape has a rhyme in the generator behind [Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md#derived-not-edited). go-pflow's `petrigen` reads a model and writes Go files, and each of its [templates](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/templates.go) begins with a notice that the code is generated and not to be edited. We note the rhyme and claim no more. Its [integration tests](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/integration_test.go), as we read them, generate into a temporary directory, build the result and run the generated tests, which shows that the output works; we found no test in its generator or integration files that compares the output with a stored copy, so nothing there plays the part of the drift test. And the line it draws between the arcs it can encode and the ones it refuses sits in the generator's code, in [`context.go`](https://github.com/pflow-xyz/go-pflow/blob/main/zkcompile/petrigen/context.go), not in a table that a test holds to the code.

## Three Typed Gluings

Three places in the book decide whether two things may be joined by consulting a relation on types first. In go-pflow, a link between two nets is legal only if a small function says the link's kind allows the two nets' types: a token link joins only nets whose places count fungible things, so a workflow cursor cannot be fused with an inventory counter, and the refusal says what to use instead ([Chapter 4: The Token Language](ch04-token-language.md) describes it; the function is `linkLegal` in [`compose_matrix.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_matrix.go)). In BeatScript, the ports of a `def` have nine types that form a preorder (the language reference says a rhythm fits a bass, a melody or drums, and each of those fits a pattern), and `wire` joins an output to an input only when the types fit; the relation is `PortType::accepts` in [`ports.rs`](https://github.com/stackdump/beatscript/blob/main/crates/djlive/src/ports.rs), a function of three clauses. In the block editor, a slot takes a piece when its production derives the piece's.

We are noting a rhyme, not claiming a theorem. In each, a relation is consulted before two things are joined, and refusal is the answer when it says no. The relations differ in origin. The first two are authored: a table and a three-clause function that someone wrote and a reader can check against what was meant. The third is computed from the grammar, so it follows the grammar when the grammar changes. Chapter 4 and [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md) read composition of nets as gluing along shared places; we do not claim that dropping a piece into a slot is a gluing in that sense. All we can say of the slot relation is what its construction gives, that it is reflexive and transitive.

## What Is Built and What Is Not

| item | status | what we did with it |
|---|---|---|
| `grammar.ebnf`, the Grammar page, the generated docs and cheat sheet, the test that holds the grammar to the parser | public, on the main branch | read the file and the test, recomputed the numbers; did not run the test |
| the Blocks crate: piece model, generated tables, snapping, the drift test, the round-trip test | in progress; not yet in the public main branch | read the source and tests on unmerged branches; did not run them |
| hosts for the crate (a web page, the Android app, native tests) | in progress; not yet in the public main branch | read only the crate's documentation of them |
| a declared, versioned cut configuration; scoring of cuts; a model proposing cuts | direction, stated in the crate's documentation | searched the source; nothing is built |

The last row needs spelling out. The crate's documentation has a short paragraph of core directives. It says that blocks are derived from a syntax graph of the whole grammar; that a cut chooses where block boundaries fall and is a declared, versioned configuration, so that grammar plus cut gives blocks by a pure, deterministic function; that taste calls may be proposed by a model but take effect only once committed to the configuration; and that cuts are validated by round-tripping every example with unchanged CIDs and may be scored, for instance by block count per typical program. Two of those are built: the graph covers every production, and the round trip is tested. The rest is not. There is no separate cut file: the cut is the constant inside the generator's source, and the crate's version constant, `CONTRACT_VERSION`, versions the interface that hosts use, not the cut. A search of the crate's source for scoring finds nothing, and nothing proposes a cut. The classes that are built are piece, field, inline and raw, where the paragraph speaks of repetition, alternation and terminals; we read the paragraph as direction.

Four more limits belong with the numbers. The slot labels in the builder are strings that the drift test does not cover: it checks that each piece kind names a production, not that a slot is typed by one, and the snapping tests reach the labels only through the pieces that use them. The table is conservative, as the case of `arg` and `"[" pattern "]"` showed. The editor models a first version of the language and keeps the rest raw; the crate's documentation reports that 1625 of 1800 statements across its example and generated programs are modelled (90%), a figure we did not recompute. And everything on an unmerged branch can change before it is merged, including names, counts and files, so the numbers here are the branches as we read them on 30 November 2026.

Whether a proposed cut can be judged by anything beyond looking at the blocks it produces is open here. The one measure the directive names is block count per typical program. No code computes it, and a count says nothing about whether the blocks read well.
