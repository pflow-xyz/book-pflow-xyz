# Declarative Infrastructure

**Learning objective**: Read a model file as one declared document that the editor, solver, renderer and seal derive from, and see why a context that only grows keeps old models valid.

The earlier chapters built models, analyzed them, proved their transitions in zero knowledge, and ([Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md)) said what a model's name commits to. But how do those models travel between systems? How does a model created in the browser editor reach the Go solver? How does a model saved before the schema grew remain valid after it?

The answer is JSON-LD — a serialization format that is purely declarative and monotonically expansive. This chapter argues that these two properties are what let independent tools share one file. The file is the book's single-source principle in its smallest instance: one declared document, many derived views. The editor draws it, the solver integrates it, the server renders it as SVG, and the sealer hashes it; each of those is read from the document, and none is a second place the model is written.

## A Model Is a Declared Document

The pflow.xyz editor writes a model as JSON-LD (trimmed here — a saved file also carries `@version`, `token`, layout coordinates and authorship, as in the fixtures under [`parity/fixtures/`](https://github.com/pflow-xyz/pflow-xyz/tree/main/parity/fixtures)):

```json
{
  "@context": "https://pflow.xyz/schema",
  "@type": "PetriNet",
  "places": {
    "Idle": { "@type": "Place", "initial": [1], "capacity": [1] }
  },
  "transitions": {
    "Brew": { "@type": "Transition" }
  },
  "arcs": [
    { "@type": "Arrow", "source": "Idle", "target": "Brew", "weight": [1] }
  ]
}
```

The `@context` names the vocabulary that defines the terms, and nothing in the file is an instruction: every line is an assertion about a net. Other vocabularies, schema.org and ActivityStreams among them, use the same envelope, and Cross-Vocabulary References below shows what happens where they meet the pflow.xyz context.

## Purely Declarative

A JSON-LD document is a serialized RDF graph: a set of subject-predicate-object triples. It makes statements about the world but never tells you what to *do* with them. There are no callbacks, no event handlers, no conditionally-included fields.

This matters for interoperability. The same `.jsonld` Petri net file is read by two tools:

1. **JavaScript** — the pflow.xyz browser editor ([`public/petri-view.js`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/petri-view.js)) loads it, renders the net, and runs simulations
2. **Go parser** — go-pflow's `FromJSON` ([`parser/json.go`](https://github.com/pflow-xyz/go-pflow/blob/main/parser/json.go)) reads it for ODE-based analysis and validation

They are independent readers. They do not coordinate at runtime; the file is assertions, not a protocol. What keeps the readers in agreement is a shared contract rather than a conversation: go-pflow pins its reading of the editor format to the goldens in [`parser/testdata/editor-shape/`](https://github.com/pflow-xyz/go-pflow/tree/main/parser/testdata/editor-shape) ([`editor_shape_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/parser/editor_shape_test.go)), and other readers replay the same inputs. Neither runs a JSON-LD processor on the file. Each reads the fields it understands and ignores the rest: the Go simulator doesn't care about `x`/`y` layout coordinates or `parents` lineage. The RDF reading of the file matters at one point, sealing, described below.

Declarative data lets a reader skip what it does not use. In a format where the order of fields implies a processing sequence, or where consumers must execute embedded logic to reconstruct the data, skipping a step changes the result. Here the `@context` fixes what each term means, and each consumer decides what to do with it.

The two readers are not the only views. The server's SVG renderer ([Chapter 17](ch17-visual-editor.md)) draws a stored model from the same document, and the sealer hashes it. In the book's terms this is one declared document with many derived views: the file is the single source, and the editor's picture, the solver's trajectories, the server's SVG and the seal are read from it and not kept beside it. The model format does not know about editors, solvers or code generators; it describes a net, and each consumer reads the places, transitions and arcs it needs. BeatScript applies the same principle with a text as the source: its canonical text is the declared document, and its nets and its CID are derived from that text ([Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md#text-and-net-two-faces-of-one-object)).

## Monotonic Expansion

The pflow.xyz context, served at `https://pflow.xyz/schema` from [`public/schema`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/schema) in the pflow-xyz repository, has this history there:

| Commit date (UTC) | Terms added |
|------|------------|
| 2025-10-24 (first version in the repository) | `PetriNet`, `Place`, `Transition`, `Arrow`; marking and layout terms (`initial`, `capacity`, `weight`, `inhibitTransition`, `x`, `y`); the seal vocabulary (`PetriNetSeal`, `InvariantClaim`, `Signature`, `PetriRuntime`, `TransitionFireEvent`) |
| 2026-02-06 | net types (`WorkflowNet`, `ResourceNet`, `GameNet`, `ComputationNet`, `ClassificationNet`) and composition (`CompositeNet`, `links`, `DataLink`, `EventLink`, `TokenLink`, `GuardLink`); then `claim` and `bound` for invariant claims |
| 2026-06-12 | `parents`, the ordered list of CIDs a net derives from |
| 2026-10-25 | `rate`, a transition's rate, with default 1.0 |

Each change added terms. The file's git history shows no term removed or redefined; the only deleted lines, on 2026-02-14, were comments that had made the file invalid JSON. A model that uses only the October 2025 terms is still valid under the current context, and the reason is structural: the context only grows.

This is **monotonic expansion**: new facts can be added, but existing facts are never retracted. It's the same discipline that makes append-only logs reliable and RDF graphs composable — and the same property the history places of Chapter 6 have. A schema that only grows is a past-tense object, like an event log or a write-once place: once absorbed, a fact never changes.

Practically, adding terms cannot break an old model. A net saved before `CompositeNet` existed still loads in an editor that understands composition; the editor sees a net that composes with nothing — a valid state. The additions needed no migration scripts, no version negotiation, no "this file was created with an older version" warnings. What *can* break an old model is a change to a reader, and that is what the editor-shape goldens above guard against. The schema's structure keeps old models meaningful; the goldens keep the readers reading them the same way.

Monotonic is a claim about what a reader can read, and not about what the seal hashes. The sealer pins its own copy of the context, and the source blog post, [*JSON-LD as Declarative Infrastructure*](https://blog.stackdump.com/posts/json-ld-declarative-infrastructure), says that adding a term there can change a CID, which is why pflow-xyz updates the sealer's context and the published schema together and pins CIDs with goldens. The `rate` term of 2026-10-25 went the other way: the commit message in the public history says the sealing context needed no change, because its `@vocab` already mapped `rate`, and that a new golden fixture pins the Go and JavaScript sealers on transitions with rates. [Chapter 15](ch15-identity-content-ids.md#how-pflow-seals-a-model) covers the one change to the sealing contract itself that the repository records, version 2.

Monotonic expansion is a property of the document, and it stops at behavior. A document can only grow, but a composed net can shrink: linking two subnets ([Chapter 4: The Token Language](ch04-token-language.md)) restricts what each can do, because a link is a rendezvous or a gate rather than an addition (see "Composition Preserves Safety, Not Liveness" in [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md#composition-preserves-safety-not-liveness)). Monotonic serialization and monotonic semantics are different claims, and only the first one holds here.

## Identity Is Read From the Document

If JSON-LD is declarative, a model's identity can derive from *what it says* and not from how it was serialized. The pflow-xyz sealer, `SealJSONLD` in [`internal/seal/seal.go`](https://github.com/pflow-xyz/pflow-xyz/blob/main/internal/seal/seal.go), strips the top-level `@id`, reads the document against a copy of the context compiled into it, canonicalizes the RDF with URDNA2015, hashes the N-Quads with SHA-256 and writes a CIDv1. [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-pflow-seals-a-model) owns that recipe, including the sealing contract's version-2 step, and says [what the name does not promise](ch15-identity-content-ids.md#what-the-name-does-not-promise): two documents can share a CID where a reader would call them different. This chapter keeps what belongs to the document.

The resulting CID becomes the model's `@id`. Because the sealer resolves `https://pflow.xyz/schema` against a context compiled into it rather than fetching it, a CID cannot change because the served schema grew.

What counts as content is wider than the context's list of terms. Apart from the top-level `@id`, everything in the document is content, because a key the context does not define still lands in the preimage through `@vocab`; the context decides what each key means and which six arrays are ordered, and every other array hashes as an unordered set. `x`, `y` and `parents` are terms in the sealing context, so layout and lineage are assertions like any other: moving a place on the canvas changes the CID, and so does adding a parent or reversing the order of two. Reordering keys or whitespace does not. Chapter 15 tries each of these on the browser sealer.

These properties are tested in pflow-xyz, not just argued. [`cid_consistency_test.go`](https://github.com/pflow-xyz/pflow-xyz/blob/main/internal/seal/cid_consistency_test.go) seals one net with its keys in two different orders, and again after re-marshaling through Go's `encoding/json`, and requires a single CID. In [`parity_test.go`](https://github.com/pflow-xyz/pflow-xyz/blob/main/internal/seal/parity_test.go), `TestSealIgnoresTopLevelID` requires that adding or changing `@id` leaves the CID alone, and `TestParentsLineageContract` requires that `parents`, and their order, change it. The layout half of the previous paragraph follows from `x` and `y` being in the context; no test of that package that we found pins it. Finally, the browser's sealer ([`public/seal-cid.mjs`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/seal-cid.mjs)) and the Go sealer must both reproduce the CIDs recorded in [`parity/golden.json`](https://github.com/pflow-xyz/pflow-xyz/blob/main/parity/golden.json), and `make test-parity` runs both sides. [Chapter 15](ch15-identity-content-ids.md#what-holds-the-implementations-together) gives our run of both halves on 2026-11-30, the number of fixtures at each point in the file's history, and what the run did not cover, and [How pflow Seals a Model](ch15-identity-content-ids.md#how-pflow-seals-a-model) quotes the golden CID of the coffee-shop fixture.

## What @context Does

A JSON-LD context maps local terms (short names like `Place`, `Transition`) to global IRIs (like `https://pflow.xyz/schema#Place`). There is a categorical reading of that map, and it should be stated at the strength it has been checked, which is not much. Read as a functor between discrete categories it is a function and nothing more, and extending a context — adding mappings while keeping the old ones — makes the old map the restriction of the new one to the old terms. The first version of that post called this a natural transformation. Its revision, marked modified on 2026-11-08, says that wording did not type-check, because a natural transformation needs two functors on the same domain, and calls the relation extension. We follow the revision: the old context is a restriction of the new one, and nothing in the book rests on more. [Appendix E](appendix-e-categorical-foundations.md) is the book's categorical statement.

Combining vocabularies needs the most care. The IRIs of pflow.xyz, schema.org and ActivityStreams are namespace-disjoint, so on the global side the three behave like a coproduct under the sealing context (under the served context, whose `@vocab` is schema.org, the claim is weaker, as Cross-Vocabulary References shows). The local names are not disjoint: schema.org's context defines `Place` and `Person`, and ActivityStreams also defines `Person`. When a document lists several contexts, JSON-LD processes them in order and a term defined more than once takes its last definition. Combining contexts is ordered override, not a disjoint sum. Cross-Vocabulary References, below, shows where that bites.

Canonicalization supplies identity. URDNA2015 gives isomorphic RDF graphs the same canonical N-Quads, so — under the same context, after the sealing contract's one preprocessing step, and up to hash collision — two documents share a CID exactly when their expanded graphs are isomorphic. That is less than asserting the same net. After expansion a trailing `null` in a list, the order of an array outside the six ordered terms and a key the JSON-LD library drops are all invisible, so documents a reader would call different can share a graph and a CID; [Chapter 15](ch15-identity-content-ids.md#what-the-name-does-not-promise) shows each case.

## Practical Implications

### Model Interchange

A model created in the pflow.xyz visual editor (JavaScript) can be:
1. Saved as JSON-LD with `@context: "https://pflow.xyz/schema"`
2. Loaded by go-pflow for ODE simulation and analysis
3. Converted by go-pflow's `parser.ModelFromJSON` into the `metamodel.Model` that go-pflow's analysis and composition code works on ([Chapter 19: The go-pflow Library](ch19-go-pflow-library.md#two-shapes-one-converter); the format itself is in [Appendix C: Model Format Reference](appendix-c-json-schema.md))
4. Sealed with a content-addressed CID for immutable reference ([Chapter 15](ch15-identity-content-ids.md))
5. Shared via URL, embedded in a page as a `<petri-view>` element, or stored under its CID (the three example nets in pflow-xyz's [`examples/`](https://github.com/pflow-xyz/pflow-xyz/tree/main/examples) directory are stored under file names that are their CIDs, the same values `parity/golden.json` records for the coffee-shop, net-a and net-b fixtures)

Nobody converts the file between steps. Each tool converts it into its own internal form on read, but the file that travels is the same file, with the same assertions, consumed by different tools for different purposes.

### Schema Evolution

When the net-type and composition terms arrived in February 2026, existing models remained valid — they are nets that don't compose with anything. go-pflow's composition code makes the same guarantee from the other side: a bundle holding one subnet and no links flattens back to exactly that net (`TestFlattenIdentity` in [`metamodel/compose_test.go`](https://github.com/pflow-xyz/go-pflow/blob/main/metamodel/compose_test.go)). The readers handle the absence of new terms because a missing field is unknown, not invalid — JSON-LD's open-world reading, which the readers implement by ignoring keys they do not use.

### Cross-Vocabulary References

A pflow.xyz file can use schema.org terms without listing a second context. The served pflow.xyz context sets `@vocab` to `https://schema.org/`, so any key it does not define resolves there. Saved editor files use this for authorship (trimmed from [`parity/fixtures/net-a.jsonld`](https://github.com/pflow-xyz/pflow-xyz/blob/main/parity/fixtures/net-a.jsonld)):

```json
{
  "@context": "https://pflow.xyz/schema",
  "@type": "PetriNet",
  "author": {
    "@type": "Person",
    "identifier": "https://github.com/stackdump",
    "name": "stackdump"
  },
  "places": { ... }
}
```

`PetriNet` is defined by the pflow.xyz context; `author`, `Person` and `name` are not, and fall through `@vocab` to schema.org. (The context compiled into pflow-xyz's two sealers sets `@vocab` to `https://pflow.xyz/schema#` instead, so inside a CID's preimage these terms land in the pflow namespace. Identity is unaffected, since every sealer uses the same fixed context, but the served and sealing contexts do not agree on these terms. Nor do they agree on `transitions`, `arcs`, `source` and `target`: the sealing context defines them in the pflow namespace, while the served context leaves them to `@vocab` as well.)

Listing both contexts explicitly, as `["https://pflow.xyz/schema", "https://schema.org"]`, would be a mistake. schema.org's context defines `Place`; as the later definition it would win, and every place in the net would expand to schema.org's geographic `Place`. Order matters when contexts are combined, which is the ordered override described under What @context Does above.
