# Book: Petri Nets as a Universal Abstraction

## Project Structure

```
book-pflow-xyz/
├── chapters/          # Markdown chapter files
├── figures/           # SVG diagrams and images
├── examples/          # Standalone code examples referenced in text
└── outline.md         # Master table of contents and chapter plan
```

## Writing Conventions

- **Format**: Markdown with LaTeX math blocks where needed
- **Figures**: SVG preferred, referenced as `![caption](../figures/filename.svg)`
- **Code examples**: Inline for short snippets, separate files in `examples/` for anything >20 lines
- **Cross-references**: Use `[Chapter N: Title](chNN-slug.md)` format
- **Voice**: Technical but accessible — assume the reader knows programming but not Petri nets. Before publishing a chapter, run the `voice-audit`, `math-audit` and `model-audit` skills (`../blog-stackdump-com/.claude/skills/*/SKILL.md`) — it lists the LLM-draft tells and the argument defects (B-checks) this material is prone to.
- **Proof status of the categorical claims** lives in `PROOF-ROADMAP.md` (what is computed vs. kernel-checked vs. asserted; items P1–P4).
- **The core–observer boundary is two boundaries** (ρ, inside C; contextual arcs, outside C). The canonical statement is Appendix E, "Where the Free Structure Stops". Chapters cite it; they do not restate the table. See `../blog-stackdump-com/REVISION-ROADMAP.md` for the audit that produced it.

## Source Material

Content draws from sibling projects in this workspace:

| Source | Path | Content |
|--------|------|---------|
| blog.stackdump.com | `~/Workspace/blog-stackdump-com/content/posts/` | ~45 blog posts; `metamodel.md` is the canonical Metamodel statement |
| go-pflow | `~/Workspace/go-pflow/` | 60+ docs, 18 examples, research paper outline |
| pflow-polyglot | `~/Workspace/pflow-polyglot/` | One model, five forms, golden trace (`FORMS.md`) |
| sim (hosted service) | private source | **Retired**: sim.pflow.xyz answers 301 to pflow.xyz and its API answers 410 (observed 2026-11-30). Describe it in the past tense and cite tools and routes, never files. The live tool surface is `https://pflow.xyz/mcp` (list at `https://pflow.xyz/llms.txt`) |
| stackdump/beatscript | github.com/stackdump/beatscript (public; code MIT, programs and docs CC0) | The BeatScript language, grammar (`crates/djlive/grammar.ebnf`), `docs/BEATSCRIPT.md`, the nets-all-the-way-down design and its phase-1 proof. Chapters 21 and 22. The Blocks crate (`crates/beatscript-blocks`) has been in the public main branch since 30 November 2026 (merge commit ca63979); Chapter 22 cites it by that commit, never by branch. Label what is still direction (a declared cut file, scoring of cuts) and what the public CI did not run when it was read |
| val (the factory) | private | Chapter 23 describes it as the author's own account, *a description, not a receipt*. Name no tool, file, host, run, figure or private repository. Repoint to receipts only if val is open-sourced |

**Editorial rule (2026-08-23):** the book serves the Metamodel narrative
(model is a value; four primitives; declare then derive). Mathematical
connections that do not serve it are cut rather than kept for their own
sake — the comonad/coKleisli material went this way and stays cut. The
tense-logic material, cut on the same date, is reinstated as its own chapter
(Chapter 24, *Past, Present, Future — One Equality per Tense*, in Part VIII
*What Is Proved*; Matt, 2026-12-02), because its equalities are now Lean
theorems in pflow-lean's `PflowLean/Tense/` (github.com/pflow-xyz/pflow-lean, which `proofs/` requires at a tag) that serve the Metamodel claim. ZK is
presented as a derived artifact, not a headline.

**Refocus (2026-12):** the book now serves two products on one foundation —
pflow, for people who want to model, and bitwrap/BeatScript, for people who
want to play and compose — and the Metamodel claim is the bridge between them.
The foundation is the categorical bedrock (structure that cannot be otherwise,
Appendix E), the text/net duality (a language and a net are two presentations
of one thing, Chapters 4, 11 and 21), deterministic content IDs (Chapter 15),
the factory that builds both (Chapter 23), and the generated-view pattern of
grammar, cut and drift test (Chapter 22). House rules that follow:

- Pitch pflow as a path from a plain-language description to a checked,
  re-runnable model; "Petri net" is the engine, so keep it out of headline copy
  (titles, learning objectives, descriptions) and use it freely in bodies.
- Consistent, not right: every check says how far it reaches. Never promise a
  fidelity verdict or correctness.
- Say what a machine checked and what is only stated. Work that is unmerged,
  designed but not built, or private is labelled as such and never linked as
  if stable.
- Public, reuse-permitted sources only; nothing proprietary. Never name or
  link the retired private generator repository, and never treat
  sim.pflow.xyz as live.
- Every numbered chapter carries exactly one `**Learning objective**:` line;
  `seo-postprocess.py` turns it into the page description (the preface and
  appendices use their opening sentences or an override in that script).
  `genindex.py` (`make index`) copies it into `outline.md` and the chapter
  entries of `llms.txt`, and `TestIndexesCarryObjectives` fails when either
  departs from a chapter; `TestInternalLinksResolve` does the same for links
  and anchors.
- The "Try it" blocks at the end of chapters, the "Try it" lines of the
  glossary and that section of `llms.txt` are generated: never edit one by
  hand. Which net shows which term, and in which chapter, comes from the pflow
  ontology; `tryit.nt` is the slice of its release this repo carries, held by
  `tryit.lock`. After an ontology release: `python3 trylinks.py sync && make
  tryit`. To change a link, change the ontology. `TestTryItLinksAreCurrent`
  fails on a link that is not what the triples say.
- A chapter number in prose must match the sidebar number, which is the
  position in `SUMMARY.md`; filenames carry the same number. When chapters
  move, add `redirects.json` entries (no chains) and update the two tests that
  pin file names.

## Building & Publishing

- **HTML site**: `make book` (mdbook)
- **EPUB/PDF**: `make epub` / `make pdf` — requires pandoc and xelatex, which are only on `pflow.dev`
- **Full rebuild** (epub + pdf + webserver): `make build` — run on `pflow.dev`, not locally
- **Local dev**: `make serve` for mdbook hot-reload, or `make build-web` for the Go webserver (no pandoc needed)
- **Deploy**: push to main, then on pflow.dev: `cd ~/Workspace/book-pflow-xyz && git pull && make build && ~/services restart book-pflow-xyz`
- **Releases**: tag with `git tag vX.Y.Z`, create GitHub release with `gh release create`, attach `build/book.epub` and `build/book.pdf` built on pflow.dev

## Workflow

- Draft chapters in `chapters/` as markdown
- Pull and adapt content from source projects — don't copy verbatim, rewrite for book narrative
- Each chapter should have a clear learning objective stated at the top
- Every concept introduced should have a corresponding working example

## Decommissioning

The book at book.pflow.xyz (pflow.dev :8087).

See [Archiving, backing up and taking down a project](../stackdump-com/CLAUDE.md#archiving-backing-up-and-taking-down-a-project) for the ecosystem-wide procedure and the ordering. This section records only what **this** project holds, which is the part that differs.

**State that is not in git** (every path below is gitignored):

| Host | Path | Size | What it is |
|---|---|---|---|
| pflow.dev | `~/Workspace/book-pflow-xyz/` | - | no database found; content is in git |

**Specific to this project:**

- Content lives in the repo, so archiving the GitHub repo preserves the book itself.
