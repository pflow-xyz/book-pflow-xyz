//! The cut's numbers as the Rust crate itself computes them, and the piece tree of one program. Chapter 22 reproduces the
//! same counts with the Python port in unit_edges.py; this is the check that the port and the code agree.
//!
//! Not part of this book's build. Copy it into crates/beatscript-blocks/examples/ in a checkout of
//! github.com/stackdump/beatscript (the merge commit named in unit_edges.py), then, from that directory:
//!
//!     cargo run -q --example cut_counts                    # the counts
//!     cargo run -q --example cut_counts program.beatscript # the counts, then each piece: id, parent id, kind, nonterminal, text
use beatscript_blocks::codegen::{coverage_problems, reachable, unit_edges, Class, COVERAGE, KINDS};
use beatscript_blocks::generated::{COVERAGE as GENERATED_COVERAGE, NONTERMINALS, UNIT_EDGES};
use beatscript_blocks::model::piece_text;
use beatscript_blocks::Workspace;

fn main() {
    let g = djlive::grammar::grammar();
    let (mut piece, mut field, mut inline, mut raw) = (0, 0, 0, 0);
    for (_, c) in COVERAGE {
        match c {
            Class::Piece(_) => piece += 1,
            Class::Field => field += 1,
            Class::Inline => inline += 1,
            Class::Raw => raw += 1,
        }
    }
    let undecided = NONTERMINALS.iter().filter(|n| !COVERAGE.iter().any(|(m, _)| m == *n)).count();
    let edges: usize = UNIT_EDGES.iter().map(|(_, ys)| ys.len()).sum();
    let recomputed = unit_edges(&g);
    println!("productions {}", NONTERMINALS.len());
    println!("decisions {} in the hand-written table ({piece} piece, {field} field, {inline} inline, {raw} raw), {} in the generated file", COVERAGE.len(), GENERATED_COVERAGE.len());
    println!("reached from statement {}; without a decision {undecided}; coverage problems {:?}", reachable(&g).len(), coverage_problems(&g));
    println!("UNIT_EDGES: {} rows, {edges} edges; recomputed from the grammar: {} rows, {} edges", UNIT_EDGES.len(), recomputed.values().filter(|v| !v.is_empty()).count(), recomputed.values().map(|v| v.len()).sum::<usize>());
    println!("piece kinds {}", KINDS.len());
    if let Some(path) = std::env::args().nth(1) {
        let ws = Workspace::from_text(&std::fs::read_to_string(&path).unwrap()).unwrap();
        let t = ws.tree();
        for id in t.live() {
            let p = t.get(id);
            let parent = t.parent_of(id).map_or("-".to_string(), |q| q.to_string());
            println!("{id:>4} in {parent:>4}  {:?} [{}] {}", p.kind, p.nt, piece_text(t, id).lines().next().unwrap_or(""));
        }
    }
}
