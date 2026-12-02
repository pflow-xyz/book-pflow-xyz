# The Visual Editor — pflow.xyz

**Learning objective**: Draw a net, or describe a system and have an assistant build it, then export it as JSON-LD and iterate on it in the browser.

The earlier parts worked with nets through code and mathematics: builder APIs, incidence matrices, ODE solvers. A net also has a standard drawing, with circles for places, rectangles for transitions and arrows for arcs, and in pflow.xyz the drawing is a view of the model, not the model. You can draw the net, or describe the system and have an assistant build it, and either way the JSON-LD document behind the canvas (topology, initial marking, layout) is the model, kept in step with what you see.

## The Editor Interface

The pflow.xyz editor is a custom HTML element, `<petri-view>`, defined in [`public/petri-view.js`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/petri-view.js) together with a few sibling ES modules: the firing rules in `petri-sim.js`, the ODE solver in `petri-solver.js`, seeded stochastic runs in `petri-ssa.js` and `petri-sde.js`, CID computation in `seal-cid.mjs`. It is plain JavaScript with no framework and no build step. It provides a toolbar of six editing modes (select, place, transition, arc, token, delete) and a play button for the discrete simulation, a canvas with pan, zoom and undo/redo, an optional JSON-LD panel, editable in place, and an Analysis workbench for continuous-time (ODE) simulation, rate scans, sweeps and phase plots.

Models are JSON-LD documents with `"@context": "https://pflow.xyz/schema"` and `"@type": "PetriNet"`; the editor fills them in if a loaded document lacks them.

### The Web Component

The entire editor is a custom HTML element. A page loads the module and its stylesheet, and gives the element its model as a child JSON-LD script:

```html
<link rel="stylesheet" href="https://pflow.xyz/petri-view.css"/>
<script type="module" src="https://pflow.xyz/petri-view.js"></script>

<petri-view data-json-editor>
  <script type="application/ld+json">
  {"@context": "https://pflow.xyz/schema", "@type": "PetriNet", ...}
  </script>
</petri-view>
```

The component reads that script when it connects to the page and writes every edit back into it, so the page always holds the current document; it also autosaves to the browser's local storage. Scripts can read and replace the model and listen for events such as `marking-changed` (see the [pflow-xyz README](https://github.com/pflow-xyz/pflow-xyz#events--api)).

## Describing Instead of Drawing

pflow.xyz now leads with a different way in. Its own description calls the page an IDE you link to an assistant: you describe a system, the assistant builds the net with the connector's tools and reports what the engines computed, and the page shows one model at three levels, the outcome in plain words, the model, and the math. The page's claim is that every view is computed from the same net, so the views cannot disagree, which is a claim about the views agreeing with one another and not about the net agreeing with what you meant. We read this description at [pflow.xyz/llms.txt](https://pflow.xyz/llms.txt) and [pflow.xyz/mcp.html](https://pflow.xyz/mcp.html) on 2026-11-30 and did not exercise the linked page; [Chapter 18: From Description to Checked Model](ch18-code-generation.md) works through the tools with real calls.

## Drawing Nets: Click-to-Place Workflow

Building a net by hand follows a direct manipulation pattern.

1. **Place or transition**: Choose the mode and click the canvas. A circle or a rectangle appears with a generated id; label mode gives it a readable `label`, ideally the action a transition represents.

2. **Arc**: Choose arc mode, click a source, then click a target. The editor asks for a weight (default 1) and adds the arc. Right-clicking the target, or long-pressing it on a touch screen, makes an inhibitor arc instead: one that disables its transition while the place holds at least the arc's weight in tokens. Inhibitor arcs are contextual arcs; [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md) explains why they sit outside the algebra the rest of the net obeys. Resource models need weights above 1, as in the coffee shop of [Chapter 5: Resource Modeling — The Coffee Shop](ch05-resource-modeling.md), where an espresso consumes 18 g of beans and 30 ml of water; right-clicking an existing arc changes its weight.

3. **Tokens**: In token mode, click a place to add or remove tokens; right-clicking a place does the same.

### The Bipartite Constraint

The editor enforces the bipartite structure that defines a Petri net: an arc connects a place to a transition or a transition to a place, never two nodes of the same kind. The firing rule, the conservation laws and reachability analysis all assume it.

If, in arc mode, you click a place and then another place, the editor flashes both and discards the draft (`_arcNodeClicked` in `petri-view.js`). The check runs when you draw. The file format does not encode the restriction: an arc in the JSON is a `source` id and a `target` id, and a hand-edited document could name two places.

The assistant's builder keeps the rule: `pflow_edit` refused an arc between two places with "an arc joins a place and a transition". A document handed to the server's reading tools as it stands is read without it. With an arc from `queue` to `cook` added by hand to the closed reading of the lunch-counter net in [Chapter 18](ch18-code-generation.md), `pflow_check` answered `ok: true` and `pflow_validate` called the net valid (2026-11-30). Its warnings spoke of a transition `cook` that cannot fire, though `cook` is a place, and none said that an arc joined two places. The firing rule of [Chapter 2](ch02-mathematics-of-flow.md) reads $W(p, t)$ for what a transition consumes and $W(t, p)$ for what it produces, and its flow relation holds no pair of two places, so the rule is held by the paths that construct a net and not by the format that stores one.

## From Visual to Formal

Each editing action writes a corresponding change into the JSON-LD model:

| Visual Action | Formal Effect |
|---------------|---------------|
| Click the canvas in place mode | A new entry in `places`: `{"@type": "Place", "initial": [0], "x": …, "y": …}`, with an unbounded `capacity` |
| Click the canvas in transition mode | A new entry in `transitions`: `{"@type": "Transition", "x": …, "y": …}` |
| Draw an arc from beans to brew, weight 18 | `{"@type": "Arrow", "source": "beans", "target": "brew", "weight": [18], "inhibitTransition": false}` |

Counts and weights are arrays because a net can carry several token colours, one array entry per colour in the `token` list; a single-colour net uses one-element arrays.

The editor stores x/y coordinates for layout. They do not affect firing or the ODE, so two models with identical topology but different layouts behave identically, though they are different documents with different CIDs (see Content-Addressed Storage below).

### The JSON-LD Model

A small model in the editor's format, with readable ids and the espresso weights from [Chapter 5](ch05-resource-modeling.md), trimmed by hand: a file saved by the editor also carries `capacity` and `offset` on every place. [`parity/fixtures/coffee-shop.jsonld`](https://github.com/pflow-xyz/pflow-xyz/blob/main/parity/fixtures/coffee-shop.jsonld) is a file exactly as saved, for a different, three-colour coffee-shop net.

```json
{
  "@context": "https://pflow.xyz/schema",
  "@type": "PetriNet",
  "@version": "1.1",
  "token": ["https://pflow.xyz/tokens/black"],
  "places": {
    "beans": { "@type": "Place", "initial": [1000], "x": 100, "y": 200 },
    "water": { "@type": "Place", "initial": [10000], "x": 100, "y": 300 },
    "espresso": { "@type": "Place", "initial": [0], "x": 300, "y": 250 }
  },
  "transitions": {
    "brew": { "@type": "Transition", "x": 200, "y": 250 }
  },
  "arcs": [
    { "@type": "Arrow", "source": "beans", "target": "brew", "weight": [18], "inhibitTransition": false },
    { "@type": "Arrow", "source": "water", "target": "brew", "weight": [30], "inhibitTransition": false },
    { "@type": "Arrow", "source": "brew", "target": "espresso", "weight": [1], "inhibitTransition": false }
  ]
}
```

The same file loads back into the editor, goes to go-pflow's [`parser`](https://github.com/pflow-xyz/go-pflow/blob/main/parser/json.go) for ODE simulation ([Chapter 3](ch03-discrete-to-continuous.md)), converts through [`parser.ModelFromJSON`](https://github.com/pflow-xyz/go-pflow/blob/main/parser/model.go) into the `metamodel.Model` format that go-pflow's analysis engines read ([Chapter 18](ch18-code-generation.md) follows what they say about a model), and seals to a CID ([Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md)).

## In-Browser Simulation

### Discrete-Event Mode

Step through the model one transition at a time. The editor fills enabled transitions (those with sufficient input tokens) green; click one to fire it, and the token counts update immediately. The play button fires enabled transitions automatically.

### Continuous-Time Mode

The Analysis workbench integrates the ODE forward. Token counts become continuous values, so a place might hold 47.3 tokens. Its tabs plot each place over the time span, scan one rate, overlay trajectories across rate values, and plot one place against another.

The workbench uses the same Tsit5 solver as go-pflow, with the same mass-action kinetics: each transition's flux is its rate times the product of its input places' token counts, and arc weights scale how much is consumed (Chapter 3). On the models the parity tests cover, a model designed in the browser therefore has the same dynamics when loaded into the Go library: the browser solver ([`public/petri-solver.js`](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/petri-solver.js)) takes the same defaults as go-pflow's `DefaultOptions`, and [Chapter 20: Dual Implementation and Verification](ch20-dual-implementation.md) gives the tests and their scope. We did not re-run them for this chapter.

One edge needs care. Inhibitor arcs and reachable capacities have no continuous reading ([Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md) gives the rule), and [pflow.xyz/llms.txt](https://pflow.xyz/llms.txt) says `petri-solver.js` refuses such a net. We found no code that does in the module as served, and we did not run the workbench on a gated net, so we do not say what it shows. [Chapter 18](ch18-code-generation.md) gives the refusals the server's tools do make.

## Export Formats

### JSON-LD

The native format. The menu's Download JSON item saves the model, including its x/y layout, as a file named after its CID.

### SVG

SVG comes from the Go backend rather than from the editor's canvas. `GET /img/{cid}.svg` renders any stored model, and `POST /api/svg` renders a posted document; the renderer is [`internal/svg/svg.go`](https://github.com/pflow-xyz/pflow-xyz/blob/main/internal/svg/svg.go). Without a `layout` parameter it draws the model at its stored coordinates. With one (`GET /img/{cid}.svg?layout=circular`), it rearranges the net first, using the same algorithms the editor's Layout Algorithms menu applies to the canvas: `circular`, `sugiyama` (layered), `grid`, `bipartite` and `string-diagram`. The server marks each response cacheable for a year, which suits generated documentation and CI pipelines: the model behind a CID does not change. The editor's own SVG download is the one inside its String Diagram view.

### Content-Addressed Storage

When you save to the pflow.xyz server (the editor's Save asks you to log in with GitHub first; the `POST /api/save` endpoint itself also accepts an anonymous document and stores it with no author), the server seals the model to a CID, and the editor computes the same one in the browser with `seal-cid.mjs`. [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-pflow-seals-a-model) gives the recipe, its versioning and what the name does not promise.

```
POST /api/save   ->  { "cid": "z4EBG9j..." }
GET  /o/{cid}    ->  { "@context": "https://pflow.xyz/schema", ... }
```

Moving a node changes the CID, because coordinates and labels are sealed with the rest of the document, though the move changes nothing about how the net behaves. The block view of BeatScript ([Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md)) has been in the public main branch since 30 November 2026, and its own documentation holds it to a different requirement: a program read into blocks and written back out is the same canonical text, and so has the same CID. Position gets into that text by one route, according to the same documentation. The editor's crate keeps a loose stack's position, and top-level stacks print in order of position, top to bottom and then left to right, so where a stack is dropped can reorder the printed program and change its CID. We read that documentation and ran the crate's tests on the merge commit named in Chapter 22, and they passed.

## Sharing and Embedding Models

### URL Sharing

A saved model opens in the editor at `https://pflow.xyz/?cid={cid}`; `GET /o/{cid}` returns the stored JSON-LD itself. Because the identifier is content-addressed, the document behind a CID cannot change. It can disappear: the author of a saved model can delete it (`DELETE /o/{cid}`). Without logging in, Save Permalink writes the model into the page URL instead of storing it on the server.

### Embedding in Web Pages

The `<petri-view>` element can be embedded in any HTML page; server saving and GitHub login appear only when it carries the `data-backend` attribute. Blog posts at blog.stackdump.com link to models instead, with the snippet the editor's Share dialog produces: the server-rendered SVG wrapped in a link to the editor.

```markdown
[![pflow](https://pflow.xyz/img/{cid}.svg)](https://pflow.xyz/?cid={cid})
```

## The Editor as a Design Tool

A model often begins as a sketch: a domain expert draws "a waiting room, a triage station, a doctor's office" and connects them with arcs, then adds tokens and weights and runs it. "The tokens pile up before the doctor — that's the bottleneck." Adjust rates, add a second doctor transition, simulate again. Because the model is on screen while it runs, this loop can be quicker than editing code. When it stabilizes, the same document goes to go-pflow for formal analysis, to the connector's tools at pflow.xyz/mcp for the same engines on the net passed in a call ([Chapter 18](ch18-code-generation.md)), and, when its firings must be proved, to a ZK circuit derived from the same net ([Chapter 12: A Firing, Proved — Zero-Knowledge Proofs](ch12-zero-knowledge-proofs.md)).

The circles and rectangles on screen are the same places and transitions that appear in incidence matrices, ODE systems and ZK circuits. The drawing is one view of a document that the other tools also read.

> **Try it live:** Draw a net or describe a system to an assistant at [pflow.xyz](https://pflow.xyz/), and see the connector's tools at [pflow.xyz/mcp.html](https://pflow.xyz/mcp.html).
