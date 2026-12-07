# proofs/ — the book's Lean, from pflow-lean

The Lean 4 proofs the chapters cite live in their own repository,
[pflow-lean](https://github.com/pflow-xyz/pflow-lean) (with the history they
had here). This directory is a Lake project that requires it at the tag the
chapters link to (`v0.1.1`, `lakefile.toml`) and builds every cited theorem:

```bash
cd proofs
~/.elan/bin/lake build        # fetches pflow-lean v0.1.1, builds PflowLean and PflowLeanTests
```

| Was here | Now in pflow-lean |
|---|---|
| `PflowProofs/InvariantLift.lean` | `PflowLean/Core/InvariantLift.lean` |
| `PflowProofs/Tense/*.lean` | `PflowLean/Tense/*.lean` (`LNet` and the reachability lemmas moved down to `PflowLean/Core/`) |
| `PflowProofs/Examples/Finite.lean` | `PflowLean/Core/Finite.lean` |
| `PflowProofs/Examples/{MutexNets,Elementary,BitNet,GameNets,TicTacToe}.lean` | `PflowLeanTests/` (examples are tests) |
| `models/`, `tools/`, `LEAN-ROADMAP.md`, `ROADMAP-formalization.md`, `PRIOR-WORK.md` | same names, at the root |

To move the book to a new release: change `rev` here and the `v0.1.1` in the
chapters' pflow-lean links together.
