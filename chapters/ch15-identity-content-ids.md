# Identity — What a Content ID Names

**Learning objective**: Say what a content ID commits to for a model and for a program, recompute one yourself, and know where the name stops.

A content identifier, a CID, is a name computed from the thing it names. A fixed recipe turns the document into bytes, SHA-256 turns the bytes into a 32-byte digest, and a short header in front of the digest says which hash and encoding were used. Anyone who holds the document and the recipe can recompute the name and compare it with the one they were given, so nobody has to be asked. Later chapters lean on this: the editor of [Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md) names a saved model by its CID, and the parity tests of [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md) compare two implementations by the names they compute. This chapter says what is hashed in the two places where the book relies on it, a pflow model and a BeatScript program, and what the name does not promise. For a model the intended name is of the net itself, whatever its places are called and in whatever order it is written; [What a Model's Name Is Meant to Name](#what-a-models-name-is-meant-to-name) says what the book's Lean formalization proves about that target and how far today's sealer is from it. [Chapter 16: Declarative Infrastructure](ch16-declarative-infrastructure.md) is about the declared document; this chapter is about what the hash of it commits to.

## What a Content ID Names

Take `first-beat`, a five-line BeatScript program from the site's example list; its text is printed [further down](#how-beatscript-names-a-program). Its name is `z4EBG9jCXhR8sXzrqXeyyqFsnSwiLFrxQ54eKDSRYLUcomN1pVB`. Written again with extra spaces, upper-case notes and a comment, it has the same name. Move its first kick hit one step later and change each of the bass's three `a2` to `d2`, and the name is `z4EBG9j5XvFQCgA3re1XdDa8WyFv6244V177An1DQiBzA8ZZkby`. We got these answers from the public `fmt` and `check` tools on 2026-11-30. A name follows the program's canonical spelling, so a change of spacing leaves it where it was and a change of music moves it. The rest of this section is what a name is made of.

The header is the whole of the IPLD convention the book needs. In the CIDv1 form used here a name is five bytes, `01 a9 02 12 20` (version 1, the dag-json codec, SHA-256, a 32-byte digest), followed by the digest: 37 bytes, written in base58 with a leading `z`. We decoded one pflow CID and one BeatScript CID, and both begin with exactly those five bytes, which is why every CID quoted here begins `z4EBG9`.

The header is shared and the recipe is not. pflow hashes the canonicalised triples of a model's JSON-LD, written out as N-Quads text. BeatScript hashes a small JSON document that wraps the program's canonical text. Two documents get one name exactly when the recipe turns them into the same bytes, so the recipe, not the header, decides what "the same" means.

Four identifier schemes exist in the ecosystem, and only the first two are CIDs in the sense of this chapter.

| Scheme | Where | What is hashed | What the book means by it |
|---|---|---|---|
| Sealed model CID | pflow-xyz, `internal/seal` | the URDNA2015 N-Quads of the model's JSON-LD, top-level `@id` dropped | "a model's CID", here and across the book, most of all in Chapters 16, 17 and 20 |
| BeatScript program CID | the BeatScript repository | the canonical program text, inside a small JSON wrapper | "a program's CID" |
| `metamodel` model id | go-pflow, package `metamodel` | the SHA-256 of the marshalled `metamodel.Model` JSON, by its source comments | named only where [Appendix C](appendix-c-json-schema.md)'s format comes up |
| `tokenmodel` hash | go-pflow, package `tokenmodel` | the SHA-256 of a token-language schema's name, version, states, actions and arcs, written `cid:` and hex | not used |

When the book says "CID" with nothing more, it means the first two. We read the last two from go-pflow's source ([`tokenmodel/cid.go`](https://github.com/pflow-xyz/go-pflow/blob/main/tokenmodel/cid.go) and `metamodel/schema.go` on `main`, 2026-11-30) and did not run them. The `tokenmodel` hash carries no constraints, so two schemas that differ only in a constraint hash alike.

## What a Model's Name Is Meant to Name

Two documents can describe one net. Call a place `p` in one and `r` in the other, or list the arcs in another order, and nothing a run could observe has changed. The two nets are isomorphic: a renaming of places and transitions carries one onto the other and keeps every arc weight, every transition's label and the marking. The name the book wants for a model is a name for that class, the net up to isomorphism. The way to get one is a canonical form, a function that gives isomorphic nets the same output and other nets different outputs. Hash it, and the name follows the class.

The book's Lean formalization builds such a form and proves it complete ([`proofs/PflowProofs/Tense/Canonical.lean`](https://github.com/pflow-xyz/book-pflow-xyz/blob/594f225/proofs/PflowProofs/Tense/Canonical.lean), at commit `594f225`). There, `FNet.canon` writes a finite net with a marking as a list of numbers under every ordering of its places and transitions and keeps the lexicographically least. `FNet.canon_eq_iff` proves that two such nets have the same canonical form exactly when they are isomorphic, given a code for transition labels that is injective. The CID theorems take a hash `H` of the canonical form. `FNet.cid_eq_of_iso` says isomorphic nets get the same CID for any `H` at all. `FNet.iso_or_collision` says equal CIDs mean isomorphic nets or a collision of `H` on two different canonical forms. `FNet.cid_eq_iff` makes that an "exactly when" only for an injective `H`, an idealised hash. That SHA-256 is collision resistant is an assumption about the hash and not one of the theorems.

Two limits come with those results. The net in them has arc weights, transition labels and a marking, and nothing else: capacities, inhibitor arcs, colours, layout and descriptions are outside it, and the file does not claim that a pflow document is such a net. The form is computed by brute force over all $n_P! \cdot n_T!$ orderings, exponential in the size of the net, because the file is about correctness and not speed; practical canonical labelling, nauty and Traces ([McKay and Piperno, 2014](https://arxiv.org/abs/1301.1493)), prunes the same search, and that pruning is not formalized. Canonical labelling of graphs is known mathematics, so the Lean file is a formalization of it for nets, a kernel check that this form is complete, and not a new result.

Today's sealer is looser than that target. It hashes the serialised model, names included. The canonicalisation in the next section relabels only blank nodes, the anonymous nodes of the RDF graph. A pflow document keys its places and transitions by name, its arcs point at those names, and `arcs` is an ordered list, so all three reach the hash. Two isomorphic nets can therefore get different CIDs. On 2026-12-02 we sealed a net of two places and one transition with `seal-cid.mjs` (the file is identical on pflow-xyz's public `main` at `caf3e9f`). Renaming one place from `p` to `r` in the place list and in its arc gave a second CID, and listing the two arcs in reverse order gave a third. The book's "a model's CID" means this looser name, the name of a document, and it is unchanged.

A second name for the class now exists beside it. Since 2026-12-02 pflow.xyz also computes a `shape_cid`, specified in pflow-rs's [`docs/shape-cid.md`](https://github.com/pflow-xyz/pflow-rs/blob/38783f1/docs/shape-cid.md) and implemented in its `pflow-canon` crate and in a Go port held to the same test vectors: saving a model returns it next to the `cid`, and a stored model's page carries it in an `X-Shape-CID` header. Its shape drops every name, coordinate and the order of the arcs, and keeps markings, capacities, arc weights, inhibitor arcs, guards with their place names replaced by positions, and which transitions share a role, so it covers more of a pflow net than the Lean fragment does. It is not the hash of the Lean `FNet.canon`, which is too slow to run: it hashes the least leaf of an individualisation-refinement search, the scheme of nauty and Traces. The Lean theorems say what any complete canonical form gives once hashed; that this search is complete is tested, not proved. On every net of the Lean fragment up to a small size, 793,585 nets in 158,504 isomorphism classes, a port of `FNet.canon` and `shape_cid` agree on which nets are the same; a brute-force check over the full shape agrees on 9,000 random nets; and pairs that colour refinement cannot tell apart, the Lean's own six-cycle and two triangles among them up to Cai–Fürer–Immerman graphs, get different `shape_cid`s.

## How pflow Seals a Model

The document is the model's JSON-LD in the editor shape of [Chapter 16](ch16-declarative-infrastructure.md). Sealing it is a function of that document and of nothing else, in five steps.

1. Drop the top-level `@id`. It holds the CID itself, so leaving it in would put the name inside its own preimage and sealing a stored file again would give a different answer.
2. Read what remains against a copy of the `https://pflow.xyz/schema` context compiled into the sealer. Every key becomes a full IRI, and a schema that grows on the server cannot move a CID, because the server's copy is never fetched. Everything left is content: a key the context does not define lands in the preimage through `@vocab`.
3. Under sealing contract version 2, keep a `null` that comes before a value in a list term, as the IRI `https://pflow.xyz/schema#null`.
4. Canonicalise the RDF with URDNA2015, which labels each blank node by what surrounds it in the graph and sorts the statements, so key order and whitespace fall out.
5. Hash the N-Quads text with SHA-256 and put the header in front.

Six terms are ordered lists in that context: `arcs`, `token`, `weight`, `capacity`, `initial` and `parents`. Every other array hashes as an unordered set, so the `steps` of a saga could be reordered without moving a CID. pflow-xyz's identity note therefore embeds any ordered payload as canonical JSON text, a string hashed as given.

Step 3 exists because of a collision. JSON-LD drops a `null` inside a list, so `capacity: [null, 3]` (colour 0 unbounded, colour 1 capped at 3) and `capacity: [3]` (colour 0 capped at 3), different nets, sealed to one CID. Version 2, dated 2026-11-24 in the repository, seals the first one differently. Trailing nulls are still dropped on purpose: `[3, null]` and `[3]` read the same in every engine, and `[null]` is how the editor writes an unbounded place, which keeps almost every stored CID where it was. The sealer keeps a version 1 entry point so that an older CID can still be checked, and the repository's [`docs/model-identity.md`](https://github.com/pflow-xyz/pflow-xyz/blob/main/docs/model-identity.md) records which CIDs moved.

We say URDNA2015 and not RDFC-1.0, the standardised successor in [W3C's RDF Dataset Canonicalization](https://www.w3.org/TR/rdf-canon/). pflow-rs's source records that an RDFC-1.0 library produced graphs isomorphic to the Go sealer's but labelled the blank nodes differently on all five fixtures it then had, so the hashes differed; its Rust sealer is a hand-written URDNA2015 held to the Go output. That is the authors' comment, which we did not re-run, so a third-party RDFC-1.0 tool is not promised to reproduce a pflow CID; the reference sealers are json-gold in Go and jsonld.js in the browser. The header also says dag-json while the bytes hashed are N-Quads text, so in a pflow CID the codec number is a label and not a description of what is hashed (our reading of the code, not a sentence in any repository).

The golden file `parity/golden.json` on pflow-xyz's public `main` pairs eight fixtures with the CIDs they must seal to. We fetched it on 2026-11-30 and found the coffee-shop net there with `z4EBG9jDsuUdvVN4bUXRHxoDG3p274FfhcJd8BiruRcE1jLCHi8`. To see what moves a name, we tried small changes on a two-place, one-transition net of our own with the browser sealer, [`public/seal-cid.mjs`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/seal-cid.mjs), on the same day; each row is one call to its `computeCid`.

| Change to the net | CID |
|---|---|
| the document's keys in reverse order, or a top-level `@id` added | same |
| a place moved, `x` from 10 to 11 | different |
| `parents` added, then reversed in order | different, then different again |
| `capacity: [3]` against `[3, null]` | same |
| `capacity: [null, 3]` against `[3, null]` | different |
| an extra key, `"note": "hi"` | different |
| `steps: [a, b, c]` against `[c, a, b]`, not a list term | same |
| an arc's `weight: [1, 2]` against `[2, 1]`, a list term | different |
| one isolated place named `a b` against one named `a c` | same |
| the same two places named `ab` and `ac` | different |

The last two rows are explained in the next section.

### A Composition Names Its Parts by CID

A composition in pflow-xyz's identity note is a document of subnets and typed links, sealed as written. A subnet taken by reference appears as the CID of a stored net and not as the net, so changing a link changes the composition's CID and no part's, and editing a part is a new net with a new CID and so a new composition CID. We took this from the note and did not run its tests. It is the identity half of composition as gluing along shared places: [Chapter 4: The Token Language](ch04-token-language.md) has the links, and [Appendix E](appendix-e-categorical-foundations.md#where-the-free-structure-stops-two-boundaries) says what gluing does to behaviour and where the free structure stops. The glue is data in the document, so the name of the whole follows the links and the parts' names. BeatScript's `import` takes the same step: in the canonical text the imported snippet's name is replaced by its CID.

## How BeatScript Names a Program

A BeatScript program is text, so the question is which text, and the answer is the formatter's. The program is parsed and printed again in one canonical form, and that canonical text is what is hashed. In it a statement takes one line with one space between tokens, comments and header lines are dropped (the version line stays), numbers take one plain spelling (`18k` becomes `18000`, `124.0` becomes `124`), notes are lower case with sharps (`Bb4` is `a#4`), and parameters are sorted by name. The canonical text goes into a small JSON object that also names the language version, `{"format":2,"text":"#! beatscript 2\ntempo 124\n…","type":"beatscript"}`, printed with sorted keys and no whitespace, hashed with SHA-256 and given the header above. The CID is of that object and not of the file you saved, so `sha256sum` of a saved program does not reproduce it; we compared the two for the example below and they differ.

The whole recipe fits in a short listing. It reads the site's public list of example programs, fetches each program's canonical text, and compares the CID it computes with the one the site reports. It handles BeatScript 2 only; the BeatScript 1 wrapper differs in its `format` and `type` fields and leaves the version line out of the text, as the language's [reference](https://beatscript.app/docs/BEATSCRIPT.md) lists, and is left out.

```python
import json, hashlib, urllib.request

ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"

def base58(data):
    n, out = int.from_bytes(data, "big"), ""
    while n:
        n, r = divmod(n, 58)
        out = ALPHABET[r] + out
    return "1" * (len(data) - len(data.lstrip(b"\0"))) + out

def program_cid(canonical):
    assert canonical.startswith("#! beatscript 2\n")      # BeatScript 2 only
    doc = {"format": 2, "text": canonical, "type": "beatscript"}
    body = json.dumps(doc, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=False).encode()
    header = bytes([0x01, 0xA9, 0x02, 0x12, 0x20])  # CIDv1, dag-json, sha2-256, 32 bytes
    return "z" + base58(header + hashlib.sha256(body).digest())

def get(url):
    return urllib.request.urlopen(url).read().decode()

for e in json.loads(get("https://beatscript.app/api/examples")):
    text = get(f"https://beatscript.app/p/{e['cid']}.beatscript")
    print(program_cid(text) == e["cid"], e["name"])
```

On 2026-11-30 the list held sixteen programs, from 71 bytes to 4,191, all plain ASCII, and the listing printed `True` sixteen times. That shows this recipe reproduces what the site reports for those sixteen texts. For non-ASCII text or unusual escapes the language's own implementation is the authority, since we exercised neither.

A small example from that list is `first-beat`, whose canonical text is five lines:

```text
#! beatscript 2
tempo 124
deck A: kick x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ | snare ~ ~ ~ ~ x ~ ~ ~ ~ ~ ~ ~ x ~ ~ ~ | hihat ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ vel=60..90
deck B: bass a2 ~ ~ a2 ~ ~ a2 ~ ~ ~ c3 ~ e2 ~ ~ ~ inst=sub-bass | harmony chord(am) inst=warm-pad
end at bar 8
```

Its CID is `z4EBG9jCXhR8sXzrqXeyyqFsnSwiLFrxQ54eKDSRYLUcomN1pVB`. The messy copy that gave it back was `tempo   124.0`, upper-case `A2`, `C3` and `chord(Am)`, a deck line continued with a leading `|`, a trailing comment, a comment line and a `#! name` header line, and the public `fmt` tool returned the same canonical text for it. The same program without the version line, BeatScript 1's spelling, has `z4EBG9jFzzkVrdxGXZhj7EUYYSYzLhhZJ4rGkQXpuGm7KeDA7Ya`: `check` reports it as `renamed_cid` and `fmt` as `from_cid` when it upgrades the text (observed 2026-11-30). Compiling the program gives each deck a net with a CID of its own and the same header, `z4EBG9jGw7gWUbiGcDcEHQtTamnQiV1W69nAD1qQrCyQ1qJvGXs` for deck A and `z4EBG9jEWVxsNsfhztQfuiRvsdQ1sP6MNNvtWS9Pi7hHgT5BwrG` for deck B, from the same `check` call. Those hash the net and not the text.

To name a program of your own, run it through `fmt` or `check`, take the `canonical` field of the answer exactly as it comes, trailing newline included, and hash that with the same function. From a shell, `jq -Rs '{text: .}' mine.beatscript | curl -s https://beatscript.app/api/check -H 'content-type: application/json' -d @- | jq -j .canonical > mine.canonical` writes that field to a file (`jq -j` prints the string as it is, trailing newline and all); on 30 November 2026 hashing the file this way gave the `cid` that `check` reported for the same program:

```python
canonical = open("mine.canonical").read()   # fmt's canonical field, saved as it came
mine = program_cid(canonical)               # BeatScript 2 only
print(mine)                                 # it must equal the cid that check reports
```

We did this for the edited copy of `first-beat` from the start of the chapter, which we wrote with extra spaces, upper-case notes and comments: `fmt`, `check` and `program_cid` all gave `z4EBG9j5XvFQCgA3re1XdDa8WyFv6244V177An1DQiBzA8ZZkby`. A miss means one of two things, and we met both. The program is BeatScript 1, with no version line, which the function's `assert` refuses. Or the text was not the canonical field: the same edited program with its last newline cut off hashes to `z4EBG9j9Ls95vpazPRqfmPo1DdmmYEybBS9REfLanv46q57jbD6`, and `first-beat` as the site publishes it, with its `#!` name, license and visibility lines and a comment, hashes to `z4EBG9j78AXUMj35c8xXx6cfu5hWrXjE3xUvZ8v4T47sSYHJb5d` and not to its name.

The version line is part of the program. Renaming the language gave every program a second CID under the new line while the old one stays valid; the language's documentation says old CIDs keep working, that the site redirects an old program link to the upgraded program, and that the dice of chance and mutation are seeded from the BeatScript 1 CID, so a program and its upgrade play the same notes. We read that and did not test the redirect.

## What the Name Does Not Promise

A CID names a document, not what the document does. Two nets that fire identically but differ in layout, in lineage or in a label have different CIDs, and moving a place on the canvas changes the CID although nothing about the net's behaviour moved. Nothing about liveness or correctness is in a name. It says which model, not whether the model is right.

Going the other way, two documents can share a name where a reader would say they differ. A trailing `null` in a list is dropped on purpose. An array outside the six ordered terms is a set. A key containing a space is left out of the hash by the JSON-LD library the contract was defined against: in our probe two one-place nets whose places are called `a b` and `a c` sealed alike, and `ab` and `ac` did not. The exposed case is an isolated place. In a real net the arcs spell place names in `source` and `target` strings that are hashed, so we expect that renaming a place and its arcs together still moves the CID, but we tried only the isolated case.

BeatScript's name is of the canonical spelling and not of the music. A program refactored with a `let` plays the same notes and has a different CID: we gave the public `check` tool `let hit = x ~ x ~` followed by `kick hit`, with `kick x ~ x ~` as the other program, and got two program CIDs and one net CID. That is why the language also compares compiled nets, with `same_as`, and that comparison reaches notes and song-level settings only. We gave it two programs that differed in a filter sweep, `400 -> 8000` against `400 -> 9000` over four bars, and got different program CIDs, identical net CIDs and `same: true`. The language's design notes say as much: no CID today covers a control line such as a filter or a move. They propose a performance CID naming the decks together with the control, for which a function and a first proof exist on `main` and which nothing stores or serves, and a timeline CID of the stream of events, which is a recommendation and not built ([Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#what-is-built-and-what-is-designed) says what is built). Canonicalisation reaches the formatter's limits and no further: `e(3, 8, 10)` and `e(3, 8, 2)` play the same and are two programs, as are `emit c2` and `emit bass c2`. The documentation lists these, with the order of statements, sections and a pattern's steps, among what the formatter leaves as written because it is meaning.

Both recipes have versions, and a CID does not say which one made it. The pflow contract changed on 2026-11-24; the repository's note says the CID the editor computes moved for 5 of the 29 stored objects that day, and we did not re-run its scan. The same note reports that of 26 live stored objects when it was written, 8 re-seal to their stored CID and 18 were sealed under an earlier contract, so "for those 18 the identity is the key". "Given a CID you can check the model has not changed" therefore holds for a document you hold and re-seal, and for a stored object only as far as that scan went.

A BeatScript CID is of text, and the audio is what the renderer makes of it. The same text always has the same name, and bitwrap.io states that a friend hears what you heard; the book checks the name here and reports two renders the author compared sample for sample in [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#what-is-built-and-what-is-designed). Those two come from the repository's round-trip document, a local render and the server's render bit-identical on two fixtures, measured on 2026-11-21 by the author; the same document says the render version belongs in the record because the CID does not carry it. We did not repeat the measurement. The name and the audio are two claims, and the tests hold the first. Finally, a CID names and does not store: a stored model can be deleted by its author ([Chapter 17](ch17-visual-editor.md)), and the note lists as not done that a composition can reference a net that has since been deleted.

## What Holds the Implementations Together

pflow-xyz keeps the golden file as a contract: both sealers, the Go one in `internal/seal` and the browser one in `public/seal-cid.mjs`, must reproduce every CID in it, and `make test-parity` runs both sides. We counted the file at each of its three commits: five entries at its first, on 2026-06-12, six after `with-rates` was added on 2026-10-25, and eight since 2026-11-24, when the version-2 change added a pair of nets with a null before a value (UTC dates; `git log` shows the committer's local time, a day earlier for the last two). On 2026-11-30, at commit `7675452`, we ran the two halves separately on files extracted from the public tarball, `go test ./internal/seal/` and `node parity/parity_check.mjs`, and all eight fixtures matched on both sides. We did not run `make test-parity` itself. We read the CI workflow (`.github/workflows/test.yml` at that commit): its `test` job runs `make test`, whose list includes `test-parity`, and its header says the deploy webhook ships no commit on main until a check named `test` passes. We did not watch a CI run, so "any divergence fails the build" is read from the configuration and not seen.

Four more sealers are tested against copies of these fixtures, in some cases only some of them: go-pflow's `composite.SealNet`, a dependency-free port that [refuses a document a general processor would expand differently](https://github.com/pflow-xyz/go-pflow/blob/main/composite/cid.go); Rust sealers in pflow-rs and pflow-native; and a Julia one in pflow-jl. With the two in pflow-xyz that makes six implementations in four languages, counted from the files; we read their headers and test names and did not run them. The Julia port is the instructive one. Besides the fixtures it checks two hand-built nets whose arcs and places share weights and capacities, and its fixtures README (`test/testdata/cid/README.md` on `main`, read 2026-11-30) names the second, `tie2.jsonld`, as the fixture that found two real bugs, one a position argument that the spec's prose leaves ambiguous; the spec text alone, it says, was not enough to catch either. pflow-rs's source says why such nets matter: the JSON-LD shape makes a blank node for every singleton list, so only the canonicaliser's tie-breaking can tell a net's arcs apart. Agreement on fixtures chosen for that symmetry is stronger evidence than agreement on easy ones.

The ports do not follow the contract in step. We searched each for the version-2 null IRI on 2026-11-30: pflow-xyz in Go and JavaScript, go-pflow's `composite` package and pflow-native mention it, and pflow-rs's `canonical_cid.rs` and pflow-jl's `cid.jl` do not. pflow-xyz's note lists pflow-native's `cid.rs`, pflow-rs's sealers and the wasm build of pflow-native that the editor loads as not yet following, and says they agree with version 2 on every document except one with a null before a value. For `cid.rs` the note and the code disagree, and we trust the code, which is a search and not a run.

BeatScript's mechanism is a pin. [`cid-pins.json`](https://github.com/stackdump/beatscript/blob/main/crates/beatscript-api/tests/cid-pins.json) records, for every `.beatscript` program under the repository's examples, docs and test directories, its program CID, each deck's net CID, each song net CID and a CID of the envelope handed to the player. It holds 96 entries on `main`, which we counted on 2026-11-30, and [its test](https://github.com/stackdump/beatscript/blob/main/crates/beatscript-api/tests/cid_pins.rs) fails when any pinned CID moves. A second set, [`canonical.rs`](https://github.com/stackdump/beatscript/blob/main/crates/djlive/tests/canonical.rs), reformats fixture programs 150 times each at random (spacing, tabs, comments, line wrapping, number and note spelling) and requires the same CID every time, changes one note 40 times per fixture and requires a different CID, and refuses a link whose CID does not match its text. We read these tests and did not run them. The block editor of [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md), whose crate has been in the public main branch since 30 November 2026, holds the same invariant, text to blocks and back with the same CID, by a round-trip test over 77 programs that Chapter 22 reports we ran.

These pins are the engineering form of the book's "constraints that cannot be otherwise", in a weaker form. A failing test stands in for what [Appendix E](appendix-e-categorical-foundations.md) gets from structure, and the pin file is rewritten with `BEATSCRIPT_BLESS=1`, "only ever for a program that is new, or one whose change is meant". The constraint is a failing test that a person can bless, where a type or a grammar would make the other program impossible to write. The pflow side has the same shape, a golden file and a parity test, with its changes recorded in a dated note and not ruled out in advance.
