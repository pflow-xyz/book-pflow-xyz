# Sudoku with the rules written as ordinary input arcs; the puzzle is only a marking.
# Exhaustive search over every firing sequence. Standard library only.
# python3 check.py           the 4x4 sample: counts, rule sums, search
# python3 check.py mutants   also delete each single row/column/block arc in turn (from about one minute to four, depending on the machine and its load: 2 min 19 s and 3 min 47 s wall, 101 s and 174 s CPU, in two runs of ours)
# python3 check.py 9x9       the 30-clue 9x9 sample puzzle of go-pflow v0.36.0: counts and rule sums only, no search
def rules(n, bs):
    """The net: places and transitions. No puzzle appears here."""
    blk = lambda r, c: (r // bs) * bs + c // bs
    T = {}
    for r in range(n):
        for c in range(n):
            for d in range(1, n + 1):   # write digit d in cell (r,c): needs the cell open and d free in its row, column, block
                T[f"D{d}{r}{c}"] = ([f"Open{r}{c}", f"Row{r}_{d}", f"Col{c}_{d}", f"Blk{blk(r,c)}_{d}"],
                                    [f"Put{d}{r}{c}", f"Done{r}{c}"])
    T["Solve"] = ([f"Done{r}{c}" for r in range(n) for c in range(n)], ["solved"])
    return T

def marking(puz, bs):
    """The puzzle: which tokens start where."""
    n = len(puz); blk = lambda r, c: (r // bs) * bs + c // bs
    m = {p: 0 for i, o in rules(n, bs).values() for p in i + o}
    for k in range(n):
        for d in range(1, n + 1):
            for f in ("Row", "Col", "Blk"): m[f"{f}{k}_{d}"] = 1
    for r in range(n):
        for c in range(n):
            d = puz[r][c]
            if not d: m[f"Open{r}{c}"] = 1
            else:                        # a given is a write already made
                m[f"Put{d}{r}{c}"] = m[f"Done{r}{c}"] = 1
                m[f"Row{r}_{d}"] = m[f"Col{c}_{d}"] = m[f"Blk{blk(r,c)}_{d}"] = 0
    return m

def explore(m0, T):
    names = sorted(m0); key = lambda m: tuple(m[p] for p in names)
    seen, stack, ends = {key(m0)}, [m0], []
    while stack:
        m = stack.pop(); en = [t for t, (i, o) in T.items() if all(m[p] > 0 for p in i)]
        if not en: ends.append(m)
        for t in en:
            m2 = dict(m)
            for p in T[t][0]: m2[p] -= 1
            for p in T[t][1]: m2[p] += 1
            if key(m2) not in seen: seen.add(key(m2)); stack.append(m2)
    return len(seen), ends

def rule_sums(m0, T, n, bs):
    """Row r, digit d: Row{r}_{d} + every Put{d}{r}{c} in that row. Same for columns and blocks.
    Does each transition leave each sum unchanged, and is each sum 1 at the start?"""
    units = [("Row", k, [(k, c) for c in range(n)]) for k in range(n)]
    units += [("Col", k, [(r, k) for r in range(n)]) for k in range(n)]
    units += [("Blk", k, [(r, c) for r in range(n) for c in range(n) if (r//bs)*bs + c//bs == k]) for k in range(n)]
    ok, count = True, 0
    for f, k, cells in units:
        for d in range(1, n + 1):
            y = {f"{f}{k}_{d}"} | {f"Put{d}{r}{c}" for r, c in cells}
            count += 1; ok &= sum(m0[p] for p in y) == 1
            ok &= all(sum(p in y for p in o) == sum(p in y for p in i) for i, o in T.values())
    return count, ok

def grid(m, n):
    g = [[0] * n for _ in range(n)]
    for p, v in m.items():
        if p.startswith("Put") and v: g[int(p[4])][int(p[5])] = int(p[3])
    return g

def valid(g, bs):
    n = len(g)
    units = g + [list(col) for col in zip(*g)]
    units += [[g[r][c] for r in range(br, br + bs) for c in range(bc, bc + bs)] for br in range(0, n, bs) for bc in range(0, n, bs)]
    return all(sorted(u) == list(range(1, n + 1)) for u in units)

def mutants(m0, T, n, bs):
    """Delete one Row/Col/Blk input arc from one write transition (any open cell). Which checks notice?"""
    total = sums = search = 0
    for t, (i, o) in T.items():
        if t == "Solve" or not m0[i[0]]: continue
        for f in ("Row", "Col", "Blk"):
            T2 = dict(T); T2[t] = ([p for p in i if not p.startswith(f)], o)
            total += 1; sums += not rule_sums(m0, T2, n, bs)[1]
            done = [m for m in explore(m0, T2)[1] if m["solved"]]
            search += len(done) != 1 or not valid(grid(done[0], n), bs)
    return total, sums, search

if __name__ == "__main__":
    import sys
    if "9x9" in sys.argv:
        # The 30-clue puzzle of getSamplePuzzle(9) in go-pflow v0.36.0, examples/sudoku/cmd/main.go.
        big = [[5,3,0,0,7,0,0,0,0],[6,0,0,1,9,5,0,0,0],[0,9,8,0,0,0,0,6,0],
               [8,0,0,0,6,0,0,0,3],[4,0,0,8,0,3,0,0,1],[7,0,0,0,2,0,0,0,6],
               [0,6,0,0,0,0,2,8,0],[0,0,0,4,1,9,0,0,5],[0,0,0,0,8,0,0,7,9]]
        T, m0 = rules(9, 3), marking(big, 3)
        print("clues", sum(v > 0 for row in big for v in row))
        print("places", len(m0), "transitions", len(T), "arcs", sum(len(i) + len(o) for i, o in T.values()))
        print("inputs per write transition:", sorted({len(i) for t, (i, o) in T.items() if t != "Solve"}))
        print("rule sums (count, all preserved and equal to 1):", rule_sums(m0, T, 9, 3))
        sys.exit()   # counts and sums only: no search of the 9x9 state space
    puz = [[1,0,0,0],[0,0,2,0],[0,3,0,0],[0,0,0,4]]
    T, m0 = rules(4, 2), marking(puz, 2)
    print("places", len(m0), "transitions", len(T), "arcs", sum(len(i) + len(o) for i, o in T.values()))
    print("rule sums (count, all preserved and equal to 1):", rule_sums(m0, T, 4, 2))
    nm, ends = explore(m0, T)
    done = [m for m in ends if m["solved"]]
    print("reachable markings", nm, "| dead ends", len(ends) - len(done), "| with solved", len(done))
    for m in done: print(grid(m, 4))
    if "mutants" in sys.argv:
        t, s, e = mutants(m0, T, 4, 2)
        print(f"single-arc deletions {t}: flagged by the rule sums {s}, by the search (not exactly one valid solved marking) {e}")
