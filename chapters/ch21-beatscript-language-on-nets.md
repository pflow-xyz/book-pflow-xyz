# BeatScript — A Language on the Same Nets

**Learning objective**: Read a BeatScript program as text and as the nets it compiles to, and say what is built, what is only designed, and where a content ID stops.

The chapters so far served someone who wants to model a system and check it. This part serves someone who wants to play: to make a beat, push it around and send it to a friend. The same text always has the same name, and bitwrap.io states that a friend hears what you heard; the book checks the name ([Chapter 15](ch15-identity-content-ids.md)) and reports two renders the author compared sample for sample (below, in [Same Song, Different Text](#same-song-different-text)). The Petri nets are still underneath. [Chapter 4: The Token Language](ch04-token-language.md) wrote a model as text and compiled it to a net; BeatScript does the same for music, with a language small enough to learn quickly and one rule that carries most of the weight, that the same text always means the same thing.

The project's design notes describe more than exists: part is built and public, part is a design with a one-phase proof, and part is a direction. Everything we cite is on the public `main` of [stackdump/beatscript](https://github.com/stackdump/beatscript) or on [beatscript.app](https://beatscript.app) as of the end of November 2026. Where we ran something for this chapter we give the answer. Where we read a test or a note and did not run it, we say so.

## What bitwrap and BeatScript Are For

[bitwrap.io](https://bitwrap.io) describes itself as music apps "for people who want to play, not produce": pick a genre, get a track, push it around live like a DJ, and send it to a friend who hears exactly what you heard. The site says tracks come from seeded randomness, Euclidean rhythms, music-theory rules and hand-weighted Markov chains, that no model writes the music, and that the same genre and seed give the same track every time. The site says a track's arrangement is a net, with each note a transition firing and each rhythm tokens circulating through places (for BeatScript the claim is narrower, as below), and a share is a short JSON record named by the hash of its contents, its content ID (CID). The engine under the apps is [djrust](https://github.com/stackdump/djrust), a Rust crate under the MIT licence.

BeatScript is bitwrap's language, and [beatscript.app](https://beatscript.app) is where it lives: an editor that plays a program in the browser, a checker, a store of programs, and the documentation. The repository describes it as "a small, total, deterministic language for writing whole music tracks as text: one line per deck, 16 steps a bar, sections and an arrange". Total means no recursion and every count written out. Deterministic means that chance is a hash of the text and the bar, and nothing reads a clock, a random source or the machine. The reference is [BEATSCRIPT.md](https://beatscript.app/docs/BEATSCRIPT.md).

The site also keeps a phrasebook of public-domain verse and a library of public-domain themes that a program may borrow for their shape ([found phrases](https://beatscript.app/docs/found-phrases.md), [forms](https://beatscript.app/docs/forms.md)). They are there to try, and nothing requires them. To hear one, open [`such-stuff-as-dreams-122`](https://beatscript.app/?example=such-stuff-as-dreams-122) in the editor: one line, a public-domain verse as the vocal. A sketch is a fine outcome. The site's privacy page says that sharing a program or having the server render it stores a public program under CC0 unless its header names another Creative Commons licence, that private programs stay on your devices and are never stored, and that compose sends its prompt to a third-party model. Pressing Play on your own edit, as far as we could see, uses the engine in the browser and stores nothing.

On licences, the repository says code is MIT, and that BeatScript programs and the documentation are CC0, as are the examples, the grammar, the phrasebooks and the ontology. Programs stored on beatscript.app are CC0 by default. That covers BeatScript's programs and documents. bitwrap.io states other licences for other things (its DJ sets are CC BY 4.0, and beats.bitwrap.io says the same of the renders it shares), and we do not stretch the CC0 over them.

## A First Beat

A good first program is the site's `first-beat` example, published as CC0. Its canonical text, the one spelling the formatter prints, is five lines and 273 bytes:

```text
#! beatscript 2
tempo 124
deck A: kick x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ | snare ~ ~ ~ ~ x ~ ~ ~ ~ ~ ~ ~ x ~ ~ ~ | hihat ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ vel=60..90
deck B: bass a2 ~ ~ a2 ~ ~ a2 ~ ~ ~ c3 ~ e2 ~ ~ ~ inst=sub-bass | harmony chord(am) inst=warm-pad
end at bar 8
```

A deck line names a deck (here A and B, as on a DJ's two decks) and then its parts, joined by `|`. Each part is a role (`kick`, `snare`, `hihat`, `bass`, `harmony` and a few more) and sixteen steps for a bar, with optional parameters, and `inst=` picks its voice: `x` is a hit, `~` a rest, `a2` a note, `chord(am)` an A minor chord. `vel=60..90` gives each hat a velocity in that range drawn from a hash of its place, so nothing random differs between runs. `end at bar 8` stops after eight bars. Count the steps and the beat is all there: the kick lands on 1, 5, 9 and 13, the snare on 5 and 13, and the hats between them, on 3, 7, 11 and 15.

To try it, open [beatscript.app/?example=first-beat](https://beatscript.app/?example=first-beat) and press play; if you would rather paste the five lines, select everything in the editor first (the page remembers the view you last used, so if it opens on the block canvas, press Code first). Then change one thing: move the first kick, turn an `a2` into a `d2`, add a `#` comment line and notice that nothing changes. A changed note is a new program with a new CID; a changed space or comment is not. A throwaway is a perfectly good result. When you want the next line to write, the one-page [cheat sheet](https://beatscript.app/docs/cheatsheet.md) has the grammar.

> **See the CID yourself.** The editor does not display one (we found none on its page after loading the example), so ask the check tool, which is one POST to a public route. This needs `curl` and `jq`, the second only to wrap the text in JSON:
>
> ```bash
> curl -s https://beatscript.app/examples/first-beat.beatscript | jq -Rs '{text: .}' \
>   | curl -s https://beatscript.app/api/check -H 'content-type: application/json' -d @- \
>   | jq '{ok, cid, renamed_cid, nets}'
> ```
>
> The answer's `cid` field is the program's name, `renamed_cid` is the same program in the other version's spelling, and `nets` holds one CID per deck. We ran this on 30 November 2026 and got the four names in the table below. In the editor, the `fmt` button runs the formatter, which is the `fmt` tool of the paragraphs below, and the line under the text read `no problems` for this program. The check tool also takes an optional second argument, `same_as` (a CID or another program's text), which compares two programs as [Same Song, Different Text](#same-song-different-text) does; that is an argument of the MCP `check` tool, and the HTTP route above ignored it when we tried.
>
> To check your own edit, copy the editor's text into a file, `mine.beatscript`, and run `jq -Rs '{text: .}' mine.beatscript | curl -s https://beatscript.app/api/check -H 'content-type: application/json' -d @- | jq '{ok, cid}'`. On 30 November 2026 we moved the first kick of the example to the next step and got a different `cid`, and we added a comment and extra spaces to the `tempo` line and got the same one: a changed note is a new program, a changed space or comment is not.

We gave the five lines to the public `check` tool. It answered `ok` with no errors and no warnings, version 2, tempo 124, eight bars, 15.484 seconds, and the same five lines back as the canonical text. It also gave four names:

| What it names | CID |
|---|---|
| the program, BeatScript 2 | `z4EBG9jCXhR8sXzrqXeyyqFsnSwiLFrxQ54eKDSRYLUcomN1pVB` |
| the same music in BeatScript 1, the older spelling with no version line (`renamed_cid`) | `z4EBG9jFzzkVrdxGXZhj7EUYYSYzLhhZJ4rGkQXpuGm7KeDA7Ya` |
| deck A's net | `z4EBG9jGw7gWUbiGcDcEHQtTamnQiV1W69nAD1qQrCyQ1qJvGXs` |
| deck B's net | `z4EBG9jEWVxsNsfhztQfuiRvsdQ1sP6MNNvtWS9Pi7hHgT5BwrG` |

A program with an error is refused whole, and the refusal says where. We misspelt `snare` as `snarre` in the second part of deck A and gave the program to the same tool on 30 November 2026: it answered `ok: false` with one error, at line 3, column 48, saying it expected a role and found `snarre`, listing the roles it knows (`kick`, `snare`, `hihat`, `clap`, `bass`, `melody`, `harmony`, `arp`), and giving no CID. It names the place and the choices; it did not name the nearest role, which the language's reference says a refusal should. A program that does not check has no name. A near miss that is only a warning is a different case: we changed `inst=sub-bass` to `inst=sub-bss` and the tool answered `ok: true` with one warning that `sub-bss` has no voice of its own and plays the generic `sub` family voice, and gave the program a CID.

We also recomputed the first two with a few lines of Python, and both matched. The first follows the recipe in [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-beatscript-names-a-program), whose listing covers BeatScript 2 only. The second uses the older wrapper that the language's [reference](https://beatscript.app/docs/BEATSCRIPT.md) gives for BeatScript 1: the same canonical text without its version line, under a different format number and type name. We do not repeat the recipe. For this chapter it is enough that the program CID names the canonical text and each deck's CID names that deck's net: different names for different things, whose promises and limits [Chapter 15](ch15-identity-content-ids.md#what-the-name-does-not-promise) sets out.

The published file carries three more header lines (a name, a licence, a visibility) and a comment. None enters the CID, because every header line except the version line is a comment. We also gave the public `fmt` tool a deliberately messy copy: extra spaces in the version line, `tempo   124.0`, upper-case notes (`A2`, `C3`, `E2`, `chord(Am)`), the snare and hat on a continuation line, two comments, stray blank lines, `end   at   bar   8`. It answered the same CID and the same canonical text. It keeps comments in its formatted `text` and drops them from its `canonical` field, which is what the CID is taken from.

## From Text to Nets

The reference puts the compile step in one sentence: pattern lines become Petri nets on the decks, and every other line is a call on the control-language registry. A deck's net has a place, a transition and two arcs for each step of each part, up to 64 bars (1,024 steps); a deck whose parts take longer to come round is chained from several nets. The engine fires them.

The reference says in so many words that a program is not a net, and the design note says that its notes are. A program is a text with structure around its patterns (`let`, `def`, `repeat`, sections, an `arrange`). The reference describes a `let` as put in place of each later use of its name, a `def` as a macro expanded at each call and a `repeat` as copies of its body, and of the pattern sugar it says that each form "compiles to exactly the nets of that longhand". A `let` is the case we ran. The one-deck program with `let hit = x ~ x ~` and `deck A: kick hit`, and the plain program `deck A: kick x ~ x ~`, have different program CIDs and the same deck net, `z4EBG9izdf3gE7AW3r5Q9sc21pKxgdNanWxvT2XfpBQEFvgS3dD`.

Control lines are the other half of a program, and they are not nets. A ramp such as `master: filter lp 400 -> 8000 over 4 bars`, a move, a mixer call, a section boundary: these run beside the nets as timed calls in a runtime. Adding the filter ramp to the plain program left its deck net CID exactly where it was. The net names the notes and does not name the sweep. [Nets All the Way Down](#nets-all-the-way-down) is about closing that gap, and [What Is Built and What Is Designed](#what-is-built-and-what-is-designed) says how far the closing has got.

## Text and Net: Two Faces of One Object

The book uses "duality" loosely, and we say plainly once what it means here. A program has two presentations. On the language side are a grammar, a canonical text and a CID. On the net side are places, transitions and a marking. There are maps in both directions, described below, and each is checked to a stated extent. We make no claim of a formal categorical duality: no adjunction, no dual category. The word names a working symmetry, and the claims that matter are the checkable ones about the maps.

From text to net the map is the compile step, and it is built: the same text gives the same net CIDs and the same program CID, which the reference states and a test suite holds. This is where BeatScript differs from the pflow side of the book. In pflow a model is a net-shaped value, a document that is sealed and hashed ([Chapter 16: Declarative Infrastructure](ch16-declarative-infrastructure.md) shows the document and [Chapter 15](ch15-identity-content-ids.md) what its name commits to). The token language of [Chapter 4: The Token Language](ch04-token-language.md) is a different route to a net: its DSL, Go builder and struct tags are three front ends that produce one syntax tree, which `Interpret` turns into go-pflow's token-model schema, a representation separate from that document ([Chapter 19: The go-pflow Library](ch19-go-pflow-library.md) says how the library's representations relate). In BeatScript the canonical text is the value and the nets are derived from it. The arrow points the other way, and the reference's own slogan is "text in, same net out".

From net to text we found two narrow maps and no general one, and we do not claim a way to print an arbitrary net as a program. In the control net described below, a transition's label is a typed text such as `set Master filter.sweep 0.43` or `mute A on`; `crates/djlive/src/nets.rs` prints and parses these, and a test named `the_events_are_typed_labels_that_round_trip` holds the two to each other (read, not run). The second map is the `beatscript-round` crate, which takes audio and tries to recover a program, scoring the result with `same_as`, so the comparison passes through nets. Its note reports that for `first-beat`, from the audio alone, the recovered text has the original's own CID, in its BeatScript 1 spelling (the second row of the table above), since the recovered text carries no version line. The same note says this is one fixture, searched over a short list of voices that contained the answer, and that the claim is "rung 1 closes", not "round trips work". The acceptance test is marked `#[ignore]` and takes minutes; we did not run it.

[Chapter 11: Process Mining](ch11-process-mining.md) is the book's account of the same direction for pflow nets: from a record of firings back to a net that could have produced them. There the recovery is partial and statistical. Here it can work because the renderer is deterministic, so a candidate program can be rendered and compared.

A third presentation has been in the public main branch since 30 November 2026: a block view of the same text, which beatscript.app offered, when we looked, as a Code and Blocks toggle. The requirement it is held to is that reading a program into blocks and writing it out gives the same canonical text, so the same CID. Its round-trip test holds that over 77 programs, 57 of the repository's examples and 20 from the generator, and we ran it. [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md) says what the view is, where its code is and where it stops.

## Same Song, Different Text

A program CID is intensional: it names the canonical spelling, so two texts for one song are two programs. The reference's `same_as` asks a different question, whether two programs compile to the same nets, and the public `check` tool exposes it. It compares deck net CIDs, section by section or on the song written out longhand, and it compares the song-level settings: tempo, key, swing, length, end and loop.

The reference's example is `trance-138`, a 64-bar track said once with lets, two defs, four sections and an arrange, and the same song written longhand as one 64-bar alternation per part. It puts the two texts at 3,184 and 17,577 bytes and says they have the same song-level net CIDs; a test in `crates/djlive/tests/trance.rs` asserts it, and we read the test without running it. We ran three smaller cases through the public `check` tool, each against the plain program below as `text` (the second row adds one line to both programs):

```text
#! beatscript 2
tempo 124
deck A: kick x ~ x ~
end at bar 4
```

| `same_as` differs from `text` by | Program CID | Deck net CID | Answer |
|---|---|---|---|
| the pattern moved into a `let` (`let hit = x ~ x ~` above the deck line, which then reads `kick hit`) | differs | same | `same: true`, `text_same: false` |
| a filter sweep: both programs have `master: filter lp 400 -> 8000 over 4 bars` before `end`, and `same_as` has 9000 | differs | same | `same: true`, `text_same: false` |
| the last step becomes a hit (`kick x ~ x x`) | differs | differs | `same: false`; the diff's last line reads "the program kick: filled (1 hits added to 2 per bar)" |

The third row depends on direction. With the two programs swapped the diff's last line reads "the program kick: thinned (1 of 3 hits per bar taken out)", and the answer is still `same: false`.

The second row is the limit. `same_as` does not compare control lines: its source header says they "are not nets and are not compared". Two programs with different filter sweeps are, to `same_as`, the same song. That is a true statement about nets and an incomplete one about sound. In the other direction, `same: false` with basis `none` also arises when no longhand exists for a part that changes instrument between sections, so a false answer does not prove the sound differs. The check reaches as far as the notes and the song settings.

The round-trip note scores a recovery on three levels, strictest first. We reuse its labels for this passage only; they have nothing to do with the layering of languages below. Level 0 is that the recovered render equals the original audio sample for sample. Level 1 is that `same_as` holds. Level 2 is the musical diff, which says what changed when level 1 fails. Level 0 needs a deterministic renderer, and the note reports that on 21 November 2026 the author found the local `beatscript render` and the server's render bit-identical on two fixtures: `first-beat` (682,839 frames, no sample different) and `acid-line` (1,282,909 frames). That is a reported measurement of one local build against one server, and we did not repeat it.

## The Laws the Canonical Form Keeps

Take two sections, `riff`, a kick pattern on deck A, and `wash`, a pad chord on deck B, each four bars long:

```text
#! beatscript 2
tempo 124
section riff 4 bars {
  deck A: kick x ~ ~ ~ x ~ ~ ~ x ~ ~ ~ x ~ ~ ~
}
section wash 4 bars {
  deck B: harmony chord(am) inst=warm-pad
}
arrange stack(riff, wash)
```

`stack` plays sections together and `then` plays them one after another, so the arrangement above is four bars long, the longer of the two, and `arrange then(riff, wash)` would be eight, their sum. To a player the order inside a `stack` carries no meaning: `stack(wash, riff)` is the same arrangement. We gave both to the public `check` tool on 30 November 2026 and it answered one program CID, `z4EBG9j4AmyBAi6kvCvJT8Qivgn5tQTw6nFCMgLLWqSLRnEA3iH`, and one canonical text, which writes `stack(riff, wash)` with the operands in one order. The order inside a `then` does carry meaning: `arrange riff wash` and `arrange wash riff` have different program CIDs, and `then(riff, wash)` is canonicalised to `arrange riff wash`, the CID of the plain pair.

The reference states these facts as laws of a symmetric monoidal structure in the sense of Hudak's music algebra, the `:+:` and `:=:` of Haskore (the reference cites no paper, so the pointer is ours: Hudak, Makucevich, Gadde and Whong, "Haskore Music Notation: An Algebra of Music", Journal of Functional Programming, 1996). The axioms it names are associativity, a unit and a braiding, which is the swap of a `stack`'s operands. [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md#the-same-shapes-in-beatscript) has that vocabulary, and a longer comparison on a program it prints. We take the structure as the reference's reading: its tensor is given only on pairs of sections that start at the same bar line, so we have not checked that it is a monoidal product on objects, and we rely only on the equations the formatter normalises.

In a player's terms, the canonical form normalises exactly those. Nested `then`s and `stack`s flatten, so `then(then(a, b), c)` is `then(a, b, c)`. `silence`, the empty section, is dropped, and a call with one operand is its operand. The operands of a `stack` are sorted by canonical text. Programs equal by those laws have the same canonical text and so the same CID. Length follows two rules: it adds for `then` and takes the longer for `stack`.

The reference is just as plain about what it does not do. The interchange law, `stack(then(a, b), then(c, d))` equal to `then(stack(a, c), stack(b, d))` when `a` and `c` have the same length, holds for what is played but is not normalised, so the two are different programs with different CIDs. A `let` names a composition and a name is opaque to the laws. `stack(a, a)` plays `a` twice, so `stack` is not idempotent. And the laws say nothing about whether two sections sound alike. We are reporting the reference's statement of these laws and did not prove them; the tests we know of check that the canonical form is a fixed point and that reformatting leaves the CID alone in the cases they sample.

Typed ports are the second structure. A `def` with `in:` and `out:` ports has an interface, and `wire` composes two defs along an interface they share. Its nine port types form a preorder (a rhythm fits a bass, a melody or drums). The reference reads a def as an open system with one cell in its interface for each port, and a composite as the two glued along the cells they share: the two cells of a wired pair become one. (Appendix E names this reading, a cospan whose apex is a pushout, and says where it differs from gluing open nets.) It adds a restriction that gluing open nets lacks: a wire from a def's output back to its own input is refused, so the wirings are the acyclic ones, because a def that feeds itself would not expand in finitely many steps. The reference lists the laws its tests hold (`crates/djlive/tests/ext_ports.rs`), among them that wiring is associative and that a loop is reported exactly when the wiring has one. We read that list and did not run the tests.

Gluing two interfaces along shared cells is the move [Appendix E: Categorical Foundations](appendix-e-categorical-foundations.md#the-same-shapes-in-beatscript) makes for open nets, which compose by identifying shared places. The shapes rhyme, and we claim no more than that. The canonical form's side of it is a constraint enforced by tests, such as reformatting the repository's programs at random and demanding the same CID. A person can re-bless such a test, which makes it weaker than a type. [Chapter 15](ch15-identity-content-ids.md#what-holds-the-implementations-together) says what holds the implementations together and where that stops.

## Nets All the Way Down

The design note [Nets All the Way Down](https://github.com/stackdump/beatscript/blob/main/docs/design/NETS-ALL-THE-WAY-DOWN.md) sits on `main`, under CC0. Its starting point is that a program is a performance and only its notes are nets: its control lines (ramps, moves, mixer and insert calls, sections) run as timed calls beside the nets. Its aim is a track that is one net from its first note to its last control change, so that the marking is the complete state and the engine's only job is to fire transitions and apply the events they carry. The stated reason is inspectability: seeking would become a computation on a marking, and a debugger would read places.

The design is specific. A control line compiles to a chain of transitions on the step clock, and a transition's label is a small typed event from a closed alphabet. A ramp is a chain whose per-step values come from a table computed at compile time. A move, which cuts a strip and puts it back on a later phrase line, becomes a subnet in which the put-back cannot fire before its own cut: `free + muted = 1` is a P-invariant of it, so a strip is never both muted and free. The note says the engine has `p_invariants` that could prove this and that its proof does not run them; a test reads the sum off the marking at every tick instead. That is a check, not yet a structural guarantee.

Phase 1 of the note's plan is built and public, and `main` has grown past it. The note's phase 1 is ramps and two moves. `crates/djlive/src/nets.rs` (614 lines) turns those into a net that an ordinary engine graph runs, with six events on `main`: `Set`, `Insert`, `Mute`, `Trick`, `Fire` and `Release`. It also turns the one-shot calls that fall in that alphabet into events: an insert effect switched on or off and an insert knob, the FX unit's drive, a macro fired and released, and the mixer's mute, master, crossfader and a deck's volume and EQ. The note files the mixer under phase 2, so that part of its plan has been overtaken. A duck, a mix, an LFO or a sing line, and a move other than the two, still stay beside the net, and the file handles no sections, `end` or `loop`. We read the source on `main` on 30 November 2026; the drive and macro cases are named in tests in `crates/djlive/tests/ext_drive.rs` and `macros.rs`. `crates/djlive/tests/nets.rs` has thirteen tests, among them that a program with no control lines has no net and that deck net CIDs do not move while the performance CID sees what they cannot. The note reports that across an eight-bar filter sweep the spectral centroid climbs from 71 Hz to 4,600 Hz, against about 4,900 Hz flat when the net is left out, and that on a real 64-bar track 42 of 43 control lines are in the net. Those are the note's numbers; the tests on `main` assert inequalities, not those values, and we did not run them. The note's header still says the proof lives on a feature branch; the code is on `main`.

The control net is used by the offline render and, as far as a search of `main` for its constructor showed, by nothing else: the live runtime and the browser do not drive from it. The rest of the note's plan (the runtime driving from the net, the calls that still stay beside it, sections as slots, `end`, `loop` and `stop` as nets, one project for a whole program, parameters held as level places, tempo curves and LFOs) is a plan, and the note ends with nine open questions that the file leaves unanswered.

Two points in the note bear on identity. The first is a performance CID that names the decks together with the control net. Its function, `performance_cid`, exists on `main` and, as far as the same search showed, is called only from an example and a test; nothing stores or serves it. The second is a timeline CID, a hash of the stream of (tick, event) pairs, which the note recommends so that two texts with the same sound could share one name. No such function exists on `main`. The note also records that a net CID is itself intensional: `repeat 16 { ... }` and `every 1 bars: ...` compile to different nets that emit the same events.

On the marking being the complete state, the control net has `marking_at(tick)`, and a test says the marking is the state of the control lines at that tick. For a knob's value to be in the marking, the note proposes a place whose token count is the value, which is phase 5. [Chapter 13: Rates from Topology, and What Belongs in the Marking](ch13-topology-driven-verification.md#what-belongs-in-the-marking) is the book's own argument about what a marking should hold, and the same question is open here.

## A Small Language Above the Nets

The framing in this section is the book's, and the BeatScript documentation does not use it: a small, total language sits above the net layer and lowers to nets, and such languages compose at typed interfaces. We found three public things that support it. Programs compile to nets with CIDs of their own, as shown above. The language's own composition has typed ports, cospans and a pushout, with feedback refused. And the sites link to each other: the beats.bitwrap.io `llms.txt` lists pflow.xyz and this book under related sites, and bitwrap.io says its ontology is linked to the pflow ontology. The phrases "Layer 2", "lowers to nets" and "cozy" do not appear in the public BeatScript documents we read.

What the three do not show is as plain. BeatScript's composition has its own implementation, and nothing we read shows it going through pflow's bundle format. The two products also name things in the same container, a CIDv1 over a SHA-256 digest, while hashing different things: pflow hashes the canonicalised triples of a JSON-LD document, and BeatScript hashes a small JSON document that wraps its canonical text. [Chapter 15](ch15-identity-content-ids.md) sets the two side by side, and [Chapter 19: The go-pflow Library](ch19-go-pflow-library.md) says how the pflow side layers its own front ends onto nets.

## What Is Built and What Is Designed

| Claim | Status | Where it can be checked |
|---|---|---|
| A program's canonical text is unique under formatting, and the same text has the same CID | built | the reference's "Canonical form"; tests that reformat repository programs at random; we ran `check` and `fmt` on `first-beat` |
| Pattern lines compile to nets with CIDs of their own | built | `check` reports them; we ran it |
| Lets, defs, repeats and sugar are expanded in place before nets are built | built | we ran a `let` case; the reference names a test for the sugar, which we did not run |
| Two programs with equal nets and settings are "the same song" | built; control lines are not compared | `same_as`; we ran three cases |
| A control line is a net the engine's own executor fires | built for ramps, two moves and the one-shot calls of a six-event alphabet, in the offline render only | `nets.rs` and its tests, read, not run |
| A net event is a typed text that round-trips | built, offline only | one test, read, not run |
| Audio back to a program with the same CID | closed on one fixture | the round-trip note, not rerun |
| Local and server renders are bit-identical | reported, 21 November 2026, two fixtures | the round-trip note, not rerun |
| The marking is the complete state | partly built for the control net, a design for the rest | `marking_at`; the note's phase 5 |
| A performance CID; a timeline CID | the first exists as a function and nothing uses it; the second is not built | `performance_cid` in `nets.rs`; the note |
| The whole program as one net: ducks, mixes, LFOs and sings, sections as slots, `end`, `loop`, tempo curves | design | the note's phases 2 to 5 |
| A block view of the same text | built; in the public main branch since 30 November 2026; the live site served its toggle when we looked; the public workflow did not run its tests when we read it | its crate's tests, which we ran, and the live page: [Chapter 22](ch22-grammar-syntax-graph-cut.md) |
| A declared, versioned cut for the block view, scoring of cuts, a model proposing cuts | direction, stated in the crate's documentation; not built | [Chapter 22](ch22-grammar-syntax-graph-cut.md) |
| BeatScript as a small language above the net layer | the book's framing, with the public evidence above | this chapter |

The block view in that table is the subject of [Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut](ch22-grammar-syntax-graph-cut.md), which says what the grammar supplies to it, what a person must still decide, and how far it has got.

A program is not a net. Its notes are, and in the offline proof most of one real track's control lines are as well. That the marking is the complete state, and that a name could say how a program sounds rather than how it is spelled, are directions. Three things would move rows in this table: the live runtime driving from the control net, a performance CID that something stores and serves, and a second fixture for the audio round trip.
