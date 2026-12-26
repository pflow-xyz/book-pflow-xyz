# From Description to Checked Model

**Learning objective**: Turn a plain-language description into a model that an engine checks and anyone can re-run, and say which claims are checked and which are only judged.

The visual editor ([Chapter 17: The Visual Editor — pflow.xyz](ch17-visual-editor.md)) shows a model you drew, or one an assistant built from your words, and the Go library ([Chapter 19: The go-pflow Library](ch19-go-pflow-library.md)) analyzes it. Between the two sits a path: someone writes down what a system should do, a model is built from the words, and an engine answers questions about the model. The path has two halves that look alike on the page. An engine decides what is true of the model: whether it can deadlock, which sums it conserves, what a seeded run does. Whether the model says what the words meant is a judgment, made by a person or by another model, and no engine reaches it. The rules of the chapter come from keeping the halves apart. Unknown is never a pass. An input the tool cannot honour is refused, not guessed at. Every check says how far it reaches.

A hosted service that tried this path, sim.pflow.xyz, has since been retired, and the section [What the Retired Service Did](#what-the-retired-service-did) keeps its record. The live ground is the tool server at `https://pflow.xyz/mcp`. It speaks the Model Context Protocol (MCP), the protocol by which an assistant calls the tools a server lists; on the wire that is JSON-RPC over HTTP POST, one request per call (a browser's GET gets a 405). The tools are listed at [pflow.xyz/mcp.html](https://pflow.xyz/mcp.html) and [pflow.xyz/llms.txt](https://pflow.xyz/llms.txt). Each tool runs go-pflow's engines on the net passed in the call, and only `pflow_save` and the tools that drive a linked editor page need a sign-in. No tool in the list of 45 we fetched on 2026-11-30 calls a language model or returns a fidelity verdict, going by their descriptions, and we know of none that does, so building the net from words, and judging whether it fits them, belong to the assistant the person brings ([Chapter 17](ch17-visual-editor.md) shows the editor used with one). Every output below comes from our own calls on that date, on public data and without an account. The calls are printed so that anyone with `curl` and `jq` can repeat them, and the box at the end is the short route for doing so from Claude.

## From a Sentence to a Net

Take one sentence: "Customers queue at a lunch counter. Two cooks; a free cook takes the next customer, makes the order, and is free again." An assistant turns it into a net with `pflow_edit`, which takes an ordered list of edits and applies all of them or none. One reading of the sentence is the request below, printed whole: the JSON-RPC envelope (`method` is `tools/call`, `params.name` the tool) and then the tool's `arguments`, here the list of edits. It runs as it stands in a shell with `curl` and `jq`, saves the answer in `open.json` and prints the part of it that matters.

```bash
curl -s https://pflow.xyz/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d @- -o open.json <<'EOF'
{"jsonrpc": "2.0", "id": 1, "method": "tools/call",
 "params": {"name": "pflow_edit", "arguments": {"ops": [
  {"op": "add_place", "id": "queue"},
  {"op": "add_place", "id": "cook", "initial": 2},
  {"op": "add_place", "id": "making"},
  {"op": "add_place", "id": "served"},
  {"op": "add_transition", "id": "arrive"},
  {"op": "add_transition", "id": "start", "rate": 2},
  {"op": "add_transition", "id": "finish"},
  {"op": "add_arc", "source": "arrive", "target": "queue"},
  {"op": "add_arc", "source": "queue", "target": "start"},
  {"op": "add_arc", "source": "cook", "target": "start"},
  {"op": "add_arc", "source": "start", "target": "making"},
  {"op": "add_arc", "source": "making", "target": "finish"},
  {"op": "add_arc", "source": "finish", "target": "cook"},
  {"op": "add_arc", "source": "finish", "target": "served"},
  {"op": "set_details", "name": "lunch-counter", "description": "Customers queue at a lunch counter. Two cooks; a free cook takes the next customer, makes the order, and is free again."}
]}}}
EOF
jq '.result.structuredContent | {applied, cid, summary}' open.json
```

The answer is the net in the editor's JSON-LD ([Chapter 17](ch17-visual-editor.md)), a size (four places, three transitions, seven arcs) and the net's CID, `z4EBG9j4BH9CFiimRXKkmeEeFbtnJDtwmABnHBf2isEaAK98GD8`. Nothing is stored. The same call returned the same CID each time we sent it, because the same edits build the same document, layout included; [Chapter 15: Identity — What a Content ID Names](ch15-identity-content-ids.md#how-pflow-seals-a-model) says what that CID names. The sentence is part of the document: the `description` field is sealed with everything else, so a call without it gives a different CID, and so does one whose description lacks the final full stop.

Every later call has the same envelope, so from here on only the arguments are printed, and a small shell function sends the rest. It takes a tool's name and its arguments as JSON and prints the answer (or, for a refusal, the tool's message). The second line keeps the net just built, because the analysis tools take the net as an argument and store nothing between calls:

```bash
call() {  # call TOOL 'ARGUMENTS AS JSON'
  curl -s https://pflow.xyz/mcp \
    -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
    -d "$(jq -nc --arg name "$1" --argjson args "$2" \
      '{jsonrpc:"2.0",id:1,method:"tools/call",params:{name:$name,arguments:$args}}')" |
    jq 'if .result.isError then .result.content[0].text else .result.structuredContent end'
}
NET=$(jq -c '.result.structuredContent.net' open.json)
```

The builder refuses what a hand-written document might slip past. Appended after the fifteen edits above, an arc to a node that does not exist came back as `ops[15] (add_arc): "nowhere" is not a place or transition`, and an edit of an unknown kind came back with the list of kinds there are.

## What the Engine Decides

The assistant asks `pflow_verify` for three properties: that the net is bounded, that it cannot deadlock, and that `cook + making == 2`, the law the sentence implies, since each of two cooks is either free or busy. The arguments are the net and a list of properties, each a `kind` and, for an invariant, an expression (`jq` puts the saved net in the `net` field):

```bash
call pflow_verify "$(jq -nc --argjson net "$NET" '{net: $net, properties: [
  {kind: "bounded"},
  {kind: "deadlock-free"},
  {kind: "invariant", expr: "cook + making == 2"}]}')"
```

Every verdict is proved, refuted or unknown, with a method that says how far it reaches:

| Property | Verdict | Method | The engine's detail |
|----------|---------|--------|---------------------|
| bounded | refuted | witness | place(s) queue grow without bound |
| deadlock-free | unknown | partial | no deadlock in the 2000 states explored, but the state space was truncated |
| `cook + making == 2` | proved | structural | cook + making is a P-invariant of the net and holds at the initial marking |

The three verdicts reach three different distances. The refutation comes with a firing sequence, and `pflow_fire` replays it, with arguments `{"net": …, "sequence": ["arrive", "arrive"]}`: firing `arrive` twice leaves two customers in the queue and both cooks free. The unknown is a budget. The default search stops at 2000 states and this net has infinitely many, so the verdict stays unknown; the tool's description says that unknown means the search hit its state budget, not a pass. The proof is structural. It comes from the incidence matrix of [Chapter 2: The Mathematics of Flow](ch02-mathematics-of-flow.md), where weights of 1 on `cook` and `making` give yᵀC = 0, so the sum is 2 in every marking reachable from this one without searching any of them. It says nothing about whether two is the number of cooks anyone wanted.

`pflow_reachability` on the same net answers `bounded` with `unknown: the search stopped at max_states`, where `pflow_verify` refuted it. The two do not conflict. The reachability tool reports what its search covered and notes that a claim about every state holds only when `complete` is true, and the verify tool went looking for the one sequence that settles the question. The reachability tool's own description puts the rule in a sentence: a search stopped by its budget answers unknown, never yes.

## One Sentence, Two Nets

The refutation points at something the sentence left open. "Customers queue" can mean that customers keep arriving without limit, which is the net above: `arrive` has no input place, so nothing bounds the queue. It can also mean a fixed group of three who come in, are served, leave and may come back. The second reading is the same call with three changes: the fourth place is `{"op": "add_place", "id": "outside", "initial": 3}` in place of `served`, the seventh arc runs from `finish` to `outside`, and an eighth arc from `outside` to `arrive` comes just before `set_details`. Its CID is `z4EBG9j1cNPFAi3VqNF4fSVgedb1BjSrgmE3j8MvRERFXF15aAD`. Written out in full as the arguments of a `call`, which keeps the answer in `closed.json` and the net in `$CLOSED`:

```bash
call pflow_edit '{"ops": [
  {"op": "add_place", "id": "queue"},
  {"op": "add_place", "id": "cook", "initial": 2},
  {"op": "add_place", "id": "making"},
  {"op": "add_place", "id": "outside", "initial": 3},
  {"op": "add_transition", "id": "arrive"},
  {"op": "add_transition", "id": "start", "rate": 2},
  {"op": "add_transition", "id": "finish"},
  {"op": "add_arc", "source": "arrive", "target": "queue"},
  {"op": "add_arc", "source": "queue", "target": "start"},
  {"op": "add_arc", "source": "cook", "target": "start"},
  {"op": "add_arc", "source": "start", "target": "making"},
  {"op": "add_arc", "source": "making", "target": "finish"},
  {"op": "add_arc", "source": "finish", "target": "cook"},
  {"op": "add_arc", "source": "finish", "target": "outside"},
  {"op": "add_arc", "source": "outside", "target": "arrive"},
  {"op": "set_details", "name": "lunch-counter", "description": "Customers queue at a lunch counter. Two cooks; a free cook takes the next customer, makes the order, and is free again."}
]}' > closed.json
CLOSED=$(jq -c '.net' closed.json)
```

The verify call above, run with `$CLOSED` in place of `$NET`, gives:

| Property | Open reading | Closed reading |
|----------|--------------|----------------|
| bounded | refuted (witness) | proved (structural): every place is covered by a P-invariant |
| deadlock-free | unknown (partial): 2000 states, truncated | proved (exhaustive): no deadlock among all 9 reachable states |
| `cook + making == 2` | proved (structural) | proved (structural) |

Both columns are answers about the net each was given. The closed column reaches further, because nine states can be searched to the end, and "exhaustive" then means every state reachable from this initial marking and not one more. Neither column says which net the sentence meant.

## What Stays with the Reader

Which reading is the lunch counter is a question about the description, not about either net, and we know of no check that decides it. (An earlier hosted service listed a tool for a fidelity verdict; [What the Retired Service Did](#what-the-retired-service-did) says what is known of it.) Today the judgment is made by the person reading the net, or by the assistant, which is a model, so what it says about fit is a model's output and belongs under that label. The server's own instructions to a client lean the same way: they tell the assistant not to hand-write a page that shows a net's verdicts, because those verdicts "would be your own rather than the engine's".

What an assistant can do is turn the sentences of the description into properties, check them, and say which sentence each came from. "Two cooks" became `cook + making == 2`, and it was proved. "Customers queue" became the question above, which no property settles, so the useful move is to ask the person which reading was meant and keep the answer beside the model. A net that passes every property written from its description agrees with those properties, which is as far as the check reaches; whether the properties capture the intent is the part that stays judged. The sentence belongs in the document for the same reason that it is in the CID: the CID names the model together with the words it was built from, and says nothing about whether the two match.

## Refusing Rather Than Guessing

A check that guesses is worse than one that fails, because its answer looks the same either way. The clearest case is the rule of [Chapter 3: From Discrete to Continuous](ch03-discrete-to-continuous.md): a continuous solver has no instant at which to test an inhibitor arc or a reachable capacity, so it must refuse such a net or model it wrongly. To see it, we passed the closed net back to `pflow_edit` with one more edit, `{"op": "add_arc", "source": "queue", "target": "arrive", "inhibit": true}`, so that no customer arrives while anyone waits. `pflow_sde`, the continuous-noise engine, refused:

```
sde refused: this model constrains firing in ways continuous diffusion cannot
express, so the SDE would silently model an unconstrained system. Use the
discrete engine (Simulate). Specifically: 1 inhibitor arc(s) block a firing
above a threshold; a continuous solver cannot test them
```

`pflow_simulate`, which asks for the mass-action ODE, did not refuse but ran the net on the discrete engine instead, as a mean of 20 seeded paths, and said so in three fields, `engine`, `gates` and `why`: "the net has gates a continuous solver cannot test, so it ran on the discrete engine the page uses". Either way the answer names the engine that produced it, so the reader knows what the numbers are numbers of. The editor's own code takes the same stance toward its assistant: its [engine guard](https://github.com/pflow-xyz/pflow-xyz/blob/main/public/petri-engine-guard.js) refuses a plan or tool call that asks for the ODE on a net only the discrete engine can read, and its comments say why. A live test had run the ODE on such a net and "returned a confident, wrong ranking", and a prompt does not fix that. We read the file and did not run it.

The discipline stops short at the tools that read a document. We took the closed net, spelt `initial` as `intial` on the place `outside`, and handed the document to the tools. `pflow_check` answered `ok: true`, with four places, three transitions and eight arcs. `pflow_info` listed the place with `initial: null` and a marking of zero. `pflow_validate` called the net valid, warned that `arrive` could not fire for lack of tokens in `outside`, and reported the conservation law `making + outside + queue == 0`, where the net we meant has 3. Nothing was refused. The connector page says, of compositions, that fields a tool does not know are ignored, and the single-net tools behaved the same way. An arc to a node that does not exist passed `pflow_check` as well, and `pflow_validate` read it as a new transition. Each answer was right about the document as the tool read it, and the document it read had lost three tokens. The description of `pflow_check` points to the editor's Check net for the strict check; we did not run it. This is a gap in the checking tools, and we count it as theirs to close, not as care that a person should supply: a misspelt key ought to be refused, as `pflow_edit` refuses an arc to a missing node. Until it is, two habits keep the gap from reaching a conclusion. Build with `pflow_edit` where possible, since the builder refuses what the document readers accept. And have the assistant read back what the tool read (`pflow_info` echoes the marking and the arcs it understood) before it reports what `pflow_validate` concluded.

## Seeded Runs, Re-Run by Anyone

A verdict is about every state, and a run is about one sample; the discipline is to say which. `pflow_what_if` runs the closed net as it is and again with one more token in a place, both arms on one seed, so the difference measures the change and not the dice. The arguments name the net, the `place` to add to, the number of tokens (`delta`), the horizon `t_end`, the `runs` per arm and the `seed`, and the answer's `finals` holds one table per arm, the net as it is and then the changed one:

```bash
call pflow_what_if "$(jq -nc --argjson net "$CLOSED" \
  '{net: $net, place: "cook", delta: 1, t_end: 8, runs: 16, seed: 7}')" |
  jq -c '.finals[].rows[] | select(.[0] == "queue") | {mean: .[1], sd: .[2]}'
```

With one more cook, a horizon of 8, 16 runs per arm and seed 7, the mean number of customers still waiting at the end fell from 0.69 to 0.31, with a standard deviation of 0.46 in both arms. Every final value was 0 or 1, so those means are 11 and 5 of the 16 runs. Sending the call twice returned the same answer byte for byte. What we hold is a seeded sample of 16, a reading and not an interval, for rates we chose for the example (`start` at 2, the others at the default of 1) and never compared with a real counter.

What lets someone else re-run it is a short chain: the edits build one document, the document has one CID ([Chapter 15](ch15-identity-content-ids.md) says what that CID names), and the seed fixes the run, so a reader holding the call can reproduce the CID and the table. The CID ties a result to the model it was computed from. It does not say the result is right.

## The Same Stance in a Smaller Language

BeatScript, the small language of [Chapter 21: BeatScript — A Language on the Same Nets](ch21-beatscript-language-on-nets.md), refuses a mistake in the same way: the whole program, with a place to look. In the five-line `first-beat` program of that chapter, a deck line with `snarre` where the role `snare` belongs came back from BeatScript's checker as `ok: false` with no CID, an error at line 3, column 48, and the eight roles it expected. The language reference says a mistake is an error with "a line, a column, what was expected and the nearest name"; this case gave the first three and no nearest name, though a misspelt voice, `inst=sub-bas`, is only a warning whose help line names `sub-bass`. Chapter 21's section [Same Song, Different Text](ch21-beatscript-language-on-nets.md#same-song-different-text) shows the other half of the stance, a comparison made on compiled nets and not on text.

## What the Retired Service Did

Earlier editions of this chapter described sim.pflow.xyz, a hosted store and runner built on go-pflow's engines, with 60 tools by the count in the pflow-xyz ROADMAP of 2026-11-01. It is gone. On 2026-11-30, `GET https://sim.pflow.xyz/` answered 301 to `https://pflow.xyz/`, and `/mcp` and `/api/models` answered 410 with a body saying the service is retired and its models archived. Its source is private, so what follows is the author's record from when it ran, stated and not re-checked, and cites tools and routes only.

It put the two halves in two places. `sim_generate` asked a language model to write a net from a description and then ran the engine over the answer: the net had to decode, pass structural validation, and pass behavioural checks for disconnected parts, transitions that never fire and places nothing fills, with the problems sent back for a bounded number of retries. The response said whether the stored model was clean and listed what was left, so a stored model was not a passed model, and none of the checks could tell whether the net described the process the caller had in mind. Its decoder refused any key the model schema did not define and named the key it most likely meant, because Go's JSON decoder drops an unknown key silently, and a misspelt `initial` would have stored an empty place whose every run reported zeros with full confidence. That is the failure we reproduced above on the live connector. Its verdicts were proved, refuted or unknown with the same four methods (structural, exhaustive, witness, partial), and its continuous engine refused gated nets in nearly the words `pflow_sde` uses now. It also issued receipts, a signature over a result plus a replay of the run: the signature shows who reported the result, and the replay shows that it was not invented. And it listed a tool for a fidelity verdict, `sim_fidelity_verdict`, which we have not checked. The public [pflow-xyz ROADMAP](https://github.com/pflow-xyz/pflow-xyz/blob/7675452/ROADMAP.md) of 2026-11-01 puts it in a proposed triage under the tools to leave behind, with the reason "The fidelity verdict stays out unless what the engine decided and what a model judged can be told apart".

What the connector carries over is narrower. The ROADMAP's triage found that, as of 2026-11-01, listing the library, seeded scenario runs, side-by-side comparison and ranked diagnosis had no equivalent on pflow.xyz, and the tool list we fetched has `pflow_what_if` (two arms on one seed), `pflow_rate_scan` and `pflow_optimize`, and no tool for ranked diagnosis, for comparing a list of scenarios, or for receipts. The connector page describes `pflow_bundle_prove` and `pflow_bundle_check_proof`, which judge what each link in a composition does to the parts it joins and re-check the record by replaying its counterexamples; we did not call them. None of these tools decides whether a net matches its description. That half is still judged.

> **Try it now.** No account is needed except for `pflow_save` and the tools that drive a linked editor page, and saved models are public, so save nothing private.
>
> 1. *Connect.* In Claude on the web or desktop (the menu names are as we saw them on 30 November 2026 and not re-checked since), open Customize, then Connectors, add a custom connector and paste `https://pflow.xyz/mcp`. In Claude Code, run `claude mcp add --transport http pflow https://pflow.xyz/mcp`. With neither, the `curl` calls above reach the same server.
> 2. *Ask.* Give the assistant the chapter's sentence and the questions that follow it: "Customers queue at a lunch counter. Two cooks; a free cook takes the next customer, makes the order, and is free again. Use pflow to build this as a net, check whether it is bounded and deadlock-free, and tell me which reading of 'customers queue' each answer depends on." We did not run this prompt in an assistant for this chapter; it asks for what the calls above did.
> 3. *Check next.* Read each verdict's method before its status: a `partial` or an `unknown` is a budget that ran out, not a pass. Then ask for the closed reading, three customers who come back, and compare. The assistant's CID will match ours only if it builds the same document, which the same edits in the same order do, because the layout is sealed with the rest of the document ([Chapter 15](ch15-identity-content-ids.md#how-pflow-seals-a-model)).
> 4. *Go on.* [Chapter 19: The go-pflow Library](ch19-go-pflow-library.md) covers the Go library whose engines these tools run.

<!-- Try it: written by trylinks.py from tryit.nt. Do not edit. -->

> **Try it:** small nets on pflow.xyz for what this chapter covers. After a net, the terms it shows.
>
> - [Resource pool](https://pflow.xyz/?cid=z4EBG9j86zmCW6FvhPkqJzLmowthj3bN8QBczwfum272SDWJvCh)

<!-- /Try it -->
