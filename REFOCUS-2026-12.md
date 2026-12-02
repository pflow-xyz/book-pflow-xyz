# The December 2026 refocus: what changed and why

A working document for review of branch `refocus-2026-12`, cut from `origin/main` at `ed5ca54`. Delete it at merge or keep it as a record. Nothing here is merged, published or deployed.

## In one paragraph

The book now serves two products on one foundation. **pflow**, for people who want to model, keeps Parts I to V (Chapters 1 to 20), reframed around a path from a plain-language description to a checked, re-runnable model, with every check saying how far it reaches. **bitwrap and BeatScript**, for people who want to play and compose, get a Part of their own (Chapters 21 and 22), a reading track in the Preface that starts by playing, and a hands-on path that was run against the live site. Under both sits the foundation the book names in its Preface and Epilogue: **categorical bedrock** (structure that cannot be otherwise, Appendix E, with the engineering mirror of pins and drift tests), **text and net as two presentations of one thing** (Chapters 4, 11 and 21, used loosely and said so), **deterministic content IDs** (a new Chapter 15), **val as the software factory** (a new Chapter 23, described and not receipted), and **grammar to blocks through a syntax graph and its cut** (a new Chapter 22). Chapters 1 to 20 keep their numbers and URLs.

## The outline, before and after

| New | Title (before → after) | What happened | Words before → after | Note |
|---|---|---|---|---|
| Preface | Preface | reframe | 2,458 → 4,324 | Leads with models you can check and music you can play; two reading tracks; the five ideas under both; the evidence paragraph moves to Appendix E |
| 1 | Why Petri Nets? → A Model You Can Check | reframe | 2,573 → 3,279 | Title, objective, opener and the LLM section; the technical body is unchanged |
| 2 | The Mathematics of Flow | keep + fixes | 2,853 → 3,745 | Adds the input/output matrix pair the Preface depends on; one notation |
| 3 | From Discrete to Continuous | trim | 4,029 → 3,716 | Solver internals move to Appendix A; corrects which engines refuse gated nets |
| 4 | The Token Language | reframe | 4,253 → 5,211 | place/transition/arc/guard like the rest of the book; text-and-net paragraph; what each link glues; a music-free traffic-light example |
| 5 | Resource Modeling — The Coffee Shop | trim + fix | 3,798 → 4,923 | Names a try-it recipe that converges; attributes step counts to the call that made them; example file added |
| 6 | Game Mechanics — Tic-Tac-Toe | trim + fix | 6,975 → 8,095 | Turn control was not structural in the 30-place net (a complement pair is); harness reported as a spread; "perfect play" becomes exact search over the declared net |
| 7 | Constraint Satisfaction — Sudoku | reframe | 2,430 → 2,522 | Rules written as arcs, searched exhaustively on the 4x4 puzzle; the printed solution no longer fails its puzzle |
| 8 | Optimization — The Knapsack Problem | trim | 2,215 → 1,817 | Objective now says what the chapter shows (the relaxation is value-blind) |
| 9 | Biochemistry — Enzyme Kinetics | keep + fixes | 2,079 → 2,544 | Figure regenerated from a cross-checked RK4 run; model pinned by content ID |
| 10 | Complex State Machines — Texas Hold'em | trim | 2,575 → 2,576 | Private evidence labelled stated; a public reconstruction added |
| 11 | Process Mining | reframe | 3,651 → 4,237 | Names the language of a net (traces a net can fire; a log samples it) |
| 12 | Zero-Knowledge Proofs → A Firing, Proved | reframe | 2,950 → 5,000 | ZK as a derived artifact; absorbs the generator half of old Chapter 13 |
| 13 | Topology-Driven Verification → Rates from Topology, and What Belongs in the Marking | reframe + absorb | 2,812 → 3,349 | Rate derivation and integer reduction; absorbs the rule of the retired Chapter 15 |
| 14 | On-Chain ZK Verification → On-Chain Verification | trim | 4,356 → 3,798 | Material resting on a retired private repository replaced by public sources; discloses that the generated Go does not build |
| 15 | Identity — What a Content ID Names | NEW (slot reused) | 0 → 3,897 | pflow and BeatScript content IDs: what is hashed, how it is versioned, where the name stops. Old Chapter 15 merged into 13; its URL redirects |
| 16 | Declarative Infrastructure | reframe + fix | 2,403 → 2,407 | Brought to the sealing contract as it stands; CID detail now points to Chapter 15 |
| 17 | The Visual Editor — pflow.xyz | trim | 2,276 → 2,237 | Adds the assistant-driven mode; parity moves to Chapter 20 |
| 18 | sim.pflow.xyz — From Description to Checked Model → From Description to Checked Model | reframe | 3,138 → 3,699 | sim was retired; rewritten around the live tools at pflow.xyz/mcp with printed, reproduced calls; sim kept as a dated past-tense record |
| 19 | The go-pflow Library | reframe | 3,157 → 5,156 | The engine, composition and refusals; where higher-level packages lower to nets |
| 20 | Dual Implementation and Verification | keep + update | 2,941 → 4,090 | Six CID implementations in four languages; the arm64 finding as measured; 39 programs in ten languages |
| 21 | BeatScript — A Language on the Same Nets | NEW | 0 → 5,641 | The second product: text, nets and the program CID; what is built and what is only designed; a hands-on path that works |
| 22 | One Grammar, Many Views — The Syntax Graph and Its Cut | NEW | 0 → 5,791 | The grammar as a graph, the cut, the drift test; numbers re-verified against the merged crate; a script to reproduce them |
| 23 | The Factory — Declare, Derive, Recover | NEW | 0 → 3,799 | val described as the author's account, not a receipt; structure versus check, mechanism by mechanism |
| 24 | Epilogue (old 21) → What the Abstraction Sits On | moved + reframe | 3,446 → 2,778 | Moved from 21 to 24 with a redirect; two products on one foundation |
| A | Solver Parameter Reference | keep + receives | 2,083 → 3,018 | Receives Chapter 3's solver internals |
| B | Token Language Grammar | trim | 2,048 → 1,873 | A grammar that is a copy, set against one that is a source |
| C | JSON Schema Reference → Model Format Reference | reframe | 2,410 → 3,703 | Retitled; identity and change; claims about enforced patterns relabelled |
| D | Glossary | keep + extend | 2,913 → 5,368 | New vocabulary for BeatScript, content IDs, the cut, the factory; one stale definition corrected |
| E | Categorical Foundations | trim + extend | 3,989 → 5,902 | Receives the composition-views evidence; adds the shapes BeatScript shares; two unchecked sections cut |
| – | Exponential Weights and Scoring Systems (old 15) | retired | 2,235 → 0 | Merged into Chapter 13; `/ch15-exponential-weights.html` redirects there |

Chapters 1 to 20 keep their numbers and file names. The Epilogue moved from 21 to 24 and Chapter 15's slot was reused; both URLs redirect (`redirects.json`, with the two tests that pinned file names updated). (Later, 2026-12-02: the Epilogue moved again, to 25, when a new Chapter 24 on the tense equalities took Part VIII; `/ch24-epilogue.html` and the older Epilogue URLs redirect to `/ch25-epilogue.html`.) The appendices are unnumbered suffix chapters, which fixes a sidebar that numbered them 22 to 26 while the text said A to E.

**Keep**: the technical bodies of Chapters 1 to 10, Chapter 16, Chapter 20, Appendices A and D; the Preface's section on what the book claims and does not.
**Cut or merged**: the old Chapter 15 (into 13); the schema.org and ActivityPub detour in Chapter 16; the Analysis Functor and Lenses sections of Appendix E (unchecked readings); about 1,000 words of solver internals from Chapter 3 (into Appendix A); the sections of Chapter 14 that rested on a retired private repository.
**Added**: Chapters 15, 21, 22, 23; the input/output matrix pair in Chapter 2; a text-and-net paragraph in Chapter 4; Appendix E's two new sections; vocabulary in the Glossary; `examples/` data and scripts that the chapters cite; the structural tests below.
**Reordered**: seven Parts instead of four; the appendices unnumbered; the BeatScript Part sits after the pflow tooling, reached from the Preface's play track.

## Where each thread now lives

| Thread | Where | What a reader gets |
|---|---|---|
| Two products | Preface; Parts I-V and VI | Two reading tracks; each reader reaches their half without the other's |
| Categorical bedrock | Appendix E; Chapters 2, 4; Epilogue | Structure that cannot be otherwise versus a check that can be skipped; BeatScript's canonical form as a law made concrete; hedges kept |
| Petri-net / language duality | Chapters 4, 11, 21; Epilogue | Two presentations with maps both ways; what is built versus designed; stated not to be a formal categorical duality |
| Deterministic CIDs | Chapter 15; 16, 20, 21 | What is hashed, how it is versioned, six implementations in four languages, where the name stops; a listing you can run |
| val as the factory | Chapter 23 | Structural versus check, mechanism by mechanism; "a description, not a receipt" |
| Grammar to blocks, the syntax graph and its cut | Chapter 22 (and 21) | A real nine-production example; 152 productions, 96 unit edges, a cut of 114 decisions; the drift test run on five deliberate edits; a script to reproduce the numbers |

## Facts the pass corrected

Each of these was found by a reader who re-ran something, then confirmed by a second who had not seen the first.

- Chapter 7 printed a Sudoku solution that did not solve its puzzle (inherited from go-pflow's sample).
- Chapter 6 said turn alternation was structural in the 30-place net; it is not (a complement pair of turn places is). The tournament harness is nondeterministic, so its figures are now a spread over repeated runs, and "perfect play" became exact search over the declared net.
- Chapter 5's quoted ODE run truncates with negative stocks, its step counts were attributed to a call that did not produce them, and its try-it did not converge on the live tool; it now names a recipe that does.
- Chapter 9's hand-drawn figure drifted up to four units from the engine; it is regenerated from a cross-checked RK4 run.
- The arm64 deviation of the bit-exact ODE fixtures is not one unit in the last place: 984 of 1,779 compared values differ, up to 115 units, while the same tests built for amd64 pass.
- Chapter 4 called the primitives cell, func, arrow and guard; the rest of the book says place, transition, arc and guard.
- `sim.pflow.xyz` was retired (301 to pflow.xyz, API 410) but presented as live in about 19 files, in `llms.txt` and in the generator of `llms-full.txt`; the retired generator repository was still named in Chapters 9, 13 and 14.
- The Preface said twenty implementations in four languages and linked a 404; it is 39 programs in ten languages.
- Chapters 12 and 13 said the 33-place, 35-transition tic-tac-toe net was not public; pflow-rs ships it.
- Appendix E said chyp-rs left typed wires out and annotated a reference with a subject it does not treat; both were wrong.
- Chapter 16 said six golden fixtures and described sealing contract version 1; it is eight, and version 2 since 2026-11-24.
- Chapter 14's generated Go does not build; the chapter now says so.
- The Makefile's pandoc list omitted Appendix E, so the EPUB and PDF shipped without the book's bedrock appendix.
- Blocks was merged into public main while this pass ran; every mention was brought to the true status and its numbers re-verified against the merge.

## What the build now enforces

- `links_test.go`: every internal link names a chapter that exists and an anchor that is a real heading id in the built HTML, and link text that says "Chapter N" points at chapter N.
- `index_test.go` with `genindex.py` (`make index`): `outline.md` and the chapter entries of `llms.txt` are copies of each chapter's learning objective, which is also the page description; the test fails when either drifts. Negative controls were run on both files.
- The two tests that pinned moved file names were updated, with a redirect for each moved or merged URL.
- Every numbered chapter carries one learning objective of at most 160 characters.

## How it was checked

Three independent passes by reviewers who had not seen the writers' reasoning (axiom 13). The first, at `dc9af5c`, used 15 reviewers (hygiene, facts by chapter group, imperatives, voice, semantic cross-references, two fresh readers) and reported 226 findings (2 blockers, 58 majors, 112 minors, 54 nits). Writers applied them (166 fixed, 21 partly, 1 declined, 1 deferred). The second, on the changes since, used 6 reviewers and reported 77 findings (2 blockers, 18 majors, 40 minors, 17 nits). The blockers and majors are fixed; the minors and nits are mostly fixed, and the ones left are listed under "Known and left" below. Mechanical checks: `mdbook build`, `go test ./...`, `go vet ./...`, the EPUB build, a check of all 305 outbound URLs, shingle scans for runs copied from private notes (no run of 12 words or more), and greps for the employer, hosts, ids, paths, private repositories and retired names (clean).

Numbers re-run rather than read: the Sudoku net's 10,899 reachable markings; every CID printed (including a 16-of-16 reproduction of the site's example programs by the listing in Chapter 15); the Blocks crate's 27 tests, the grammar test's 17, the real Rust drift test on five edits; the coffee-shop and tic-tac-toe runs; the Chapter 18 calls against `pflow.xyz/mcp`.

## Known and left

- **Length**: 83,046 words before, 118,495 after (+43%). The four new chapters are 19,128; existing chapters and appendices grew by about 16,000, mostly hedges, receipts and "we re-ran it" statements. Cut candidates, largest leverage first: the Preface's Part table and its three extra ecosystem rows; Chapter 19's composition section; Chapter 12's generator section; the new glossary entries; Chapter 6's harness tables; Appendix C's identity section.
- Links to files under `examples/` point at `blob/main` and answer 404 until this branch is merged.
- Not applied from the second check: the Preface's repeated plain-language hedge on the cut; Chapter 15's second section assumes a definition from the first; Chapter 6's harness ranges are a sample that fresh runs still exceed in three of nine; a few clarity nits in Chapters 21 and 23; Appendix B's differential-check scripts are scratch programs, not in the repo.
- Pre-existing and not touched: `CLAUDE.md` and `ROADMAP.md` name private sibling repositories and a deploy host; `ROADMAP.md` and `PROOF-ROADMAP.md` now say they are records.

## Questions for the author (defaults are applied; reply with the numbers to change)

1. **Title.** Kept "Petri Nets as a Universal Abstraction — A Practitioner's Guide to Modeling with pflow". The site and EPUB descriptions already say two products. A candidate: "Models You Can Check, Music You Can Play". Keep or retitle?
2. **Placement.** BeatScript (Chapters 21 and 22) sits after the pflow tooling, reached by the Preface's play track. Moving it forward renumbers Chapters 17 to 24 and about 100 references. Keep at the back?
3. **Length.** +43%. Keep as is, or ask for a trim pass (the cut candidates are above)?
4. **Zero-knowledge.** Three trimmed chapters (12 to 14) presented as derived artifacts. Keep, or fold into one?
5. **val.** Named "val" in prose; "a description, not a receipt"; no tools, files, hosts or figures; says what is switched on today is not stated. One paragraph offers, labelled not built and not planned, writing the queue's table as a pflow model with a drift test. Keep that paragraph?
6. **Duality and layering.** "Duality" is used loosely and disclaimed once (Chapter 21); "a small language above the net layer" is labelled the book's framing, with the public evidence and its limits. The public BeatScript docs use neither "duality" nor "layer 2". Keep both words?
7. **Fidelity.** No chapter promises a fidelity verdict (no live tool produces one; `sim_fidelity_verdict` went with sim). If one is planned, say where it may be mentioned.
8. **Licences.** The book says BeatScript programs and docs are CC0 and code MIT, and repeats bitwrap.io's and beats.bitwrap.io's own CC BY 4.0 for DJ sets and shared renders without extending CC0 to them. README now says `examples/` data is CC0 and its programs MIT. Correct?
9. **Blocks.** Chapter 22 reports that the public workflow does not run the crate's tests, so its drift test is, for now, a check that can be skipped. Adding `beatscript-blocks` to the CI crate list would make it structural (a factory item).
10. **Confirm**: `stackdump/chyp-rs` is public on GitHub and the book links it, but an internal note says it has no remote yet; a monitoring vendor is named in `cmd/webserver/metrics.go` and `ROADMAP.md`, pre-existing: personal infrastructure?; the Google Analytics tag in `seo-postprocess.py` sits against the no-growth axiom: keep?
11. **Preface.** It keeps the specialist "what this book claims" section in the front matter, with its densest paragraph marked as reading for later. Move it to Appendix E instead?
12. **Chapter 5.** It now leads with the linear answer and condenses the ODE failure, but keeps its section order. Restructure further?

## Upstream findings (outside this repository)

go-pflow: `solver.Solve` integrates an inhibitor arc as an ordinary consuming input (only `Forecast` and `SimulateSDE` refuse); `petrigen` ignores arc weights silently (a weight-9 `draw` arc generates the same four files as weight 1); a step at `Dtmin` is accepted whatever its error and the coffee-shop example's "numerical stability" comment is wrong for its own net; `Pipeline.Compile`'s generated Go does not build; the Sudoku sample's printed solution does not solve its puzzle; the tic-tac-toe README's scores are not what the example prints (0.430 / 0.316 / 0.218, not 0.487 / 0.359 / 0.248); `mining.DiscoverCommonPath` breaks ties by map order (200 calls gave four different nets); `tokenmodel` `Schema.CID()` omits constraints; `metamodel.ToTokenModel` drops arc weights and kinds; four `stochastic` tests fail on darwin/arm64; `docs/MODEL-CORRECTNESS.md` frames itself as "is this model correct" and names sim.

pflow.xyz: the `pflow_check` and `pflow_validate` tools answer ok for a misspelt key, an arc to a missing node and a place-to-place arc, where `pflow_edit` refuses them; `pflow_simulate` returns a truncated run with astronomically negative stocks at default settings and exposes no solver options; `llms.txt` says the browser solver refuses gated nets but the served module has no such code; `ROADMAP.md` still calls sim live; `parity/ode` bit-exact fixtures fail on arm64 for 7 of 8; `docs/model-identity.md` says pflow-native lacks sealing contract v2, which its code implements; the home page's example cards claim the conservation laws "guarantee you never oversell a latte" and that "ODE heatmaps reveal optimal play from topology alone", against the book's own consistent-not-right rule (reported by the blog refocus run).

BeatScript: `docs/design/NETS-ALL-THE-WAY-DOWN.md` still says its proof is on `feat/nets-down` (it is on main); `ROUNDTRIP.md` says its crate is on a branch (it is on main); `BEATSCRIPT.md` contradicts itself on what the offline render plays; `check` refuses a misspelt role without the nearest name its reference promises; the HTTP check route silently ignores `same_as`; the public CI does not run the Blocks crate's tests; the legacy `btw` prefix is still in many public docs.

Other: the `bitwrap-io` repository's README says it is not in active development, which collides with the product name; `gnark` v0.14.0 serialises a Groth16 proof as 164 bytes where the glossary said 128 (the three curve points); "integer reduction" (book, go-pflow) and "incidence reduction" (the author's manuscript) name one technique.

## Disclosures

- The branch was built in a separate git worktree of this repository; remove that worktree after merging. The main checkout received a `git fetch` (remote-tracking refs only), and the older worktree on `book/link-composition-views` was not touched.
- Agents read the BeatScript development checkout read-only (a few ran `git fetch` there before switching to `git show`; none modified a working tree), ran code in scratch directories outside this repository, called `pflow.xyz/mcp` and the public BeatScript `check` and `fmt` tools on public data, and used a browser on the live site. The only private source read for the book was the author's own design notes for Chapter 23, which were paraphrased; no run of twelve words or more carries over.
