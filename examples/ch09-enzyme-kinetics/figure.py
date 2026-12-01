# Regenerates figures/ch09-enzyme-kinetics.svg: keeps the reaction-network half of the
# existing figure and redraws the concentration curves from a fixed-step RK4 run of the
# model's four rate equations (S0=100, E0=10, k1=0.01, k-1=0.1, kcat=0.5), 0..30 s.
# Usage: python3 figure.py OLD_SVG NEW_SVG  (rk4.py is imported; engine-t30.json is the cross-check in rk4.py)
import sys
from rk4 import integrate
old, new = sys.argv[1], sys.argv[2]
head = open(old).read().split("  <!-- Part 2:")[0]
head = head.replace('viewBox="0 0 540 520"', 'viewBox="0 0 540 700"')
# move two rate labels off the dashed enzyme-recycling arc (they were overprinted in the old figure)
for a, b in [('<text x="375" y="126" text-anchor="middle" font-size="9" fill="#999">k_cat=0.5</text>', '<text x="388" y="126" text-anchor="start" font-size="9" fill="#999">k_cat=0.5</text>'),
             ('<text x="165" y="186" text-anchor="middle" font-size="9" fill="#999">k&#x208B;&#x2081;=0.1</text>', '<text x="176" y="170" text-anchor="start" font-size="9" fill="#999">k&#x208B;&#x2081;=0.1</text>')]:
    head = head.replace(a, b)
tr = integrate(T=30.0, h=0.001, every=1)
keep = [(t, s) for t, s in tr if (t <= 5.0 + 1e-9 and round(t * 1000) % 100 == 0) or (t > 5.0 and round(t * 1000) % 500 == 0)]
X0, X1 = 60.0, 500.0
fx = lambda t: X0 + (X1 - X0) * t / 30.0
def panel(top, height, vmax, ticks, series, title):
    bot = top + height; fy = lambda v: bot - height * v / vmax
    o = [f'  <text x="{X0:.0f}" y="{top-10}" font-size="11" font-weight="bold" fill="#333">{title}</text>']
    for v in ticks:
        y = fy(v)
        o.append(f'  <line x1="{X0:.0f}" y1="{y:.1f}" x2="{X1:.0f}" y2="{y:.1f}" stroke="#eee" stroke-width="0.5"/>')
        o.append(f'  <text x="{X0-8:.0f}" y="{y+3:.1f}" text-anchor="end" font-size="9" fill="#666">{v:g}</text>')
    for t in range(0, 31, 5):
        o.append(f'  <line x1="{fx(t):.1f}" y1="{top}" x2="{fx(t):.1f}" y2="{bot}" stroke="#eee" stroke-width="0.5"/>')
        o.append(f'  <text x="{fx(t):.1f}" y="{bot+14}" text-anchor="middle" font-size="9" fill="#666">{t}</text>')
    o.append(f'  <line x1="{X0:.0f}" y1="{bot}" x2="{X1:.0f}" y2="{bot}" stroke="#333" stroke-width="1.5"/>')
    o.append(f'  <line x1="{X0:.0f}" y1="{bot}" x2="{X0:.0f}" y2="{top}" stroke="#333" stroke-width="1.5"/>')
    for idx, color in series:
        pts = " ".join(f"{fx(t):.1f},{fy(s[idx]):.1f}" for t, s in keep)
        o.append(f'  <polyline fill="none" stroke="{color}" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" points="{pts}"/>')
    return o, fy
parts = [head.rstrip(), "",
         "  <!-- Part 2: Concentration curves. Generated, not drawn: see examples/ch09-enzyme-kinetics/figure.py (fixed-step RK4, h=0.001,",
         "       sampled every 0.1 s to 5 s and every 0.5 s after). The pflow.xyz engine (Tsit5) agrees at 31 sample",
         "       times to within 0.004. Model: S=100, E=10, k1=0.01, k-1=0.1, kcat=0.5. -->",
         '  <text x="280" y="258" text-anchor="middle" font-size="14" font-weight="bold" fill="#333">Concentration Over Time</text>']
a, fyA = panel(290, 150, 100, [0, 25, 50, 75, 100], [(0, "#1565c0"), (3, "#2e7d32")], "Substrate and product (tokens)")
b, fyB = panel(490, 120, 10, [0, 2, 4, 6, 8, 10], [(1, "#e65100"), (2, "#7b1fa2")], "Free enzyme and complex (tokens)")
parts += a + b
t_half = next(t for t, s in tr if s[0] <= 50.0)
t_pk, s_pk = max(tr, key=lambda x: x[1][2])
parts.append(f'  <line x1="{fx(t_half):.1f}" y1="290" x2="{fx(t_half):.1f}" y2="{fyA(0):.1f}" stroke="#888" stroke-width="1" stroke-dasharray="3,3"/>')
parts.append(f'  <text x="{fx(t_half)+4:.1f}" y="304" font-size="9" fill="#555">[S] = 50 at {t_half:.1f} s</text>')
parts.append(f'  <circle cx="{fx(t_pk):.1f}" cy="{fyB(s_pk[2]):.1f}" r="3" fill="#7b1fa2"/>')
parts.append(f'  <text x="{fx(t_pk)+7:.1f}" y="{fyB(s_pk[2])-6:.1f}" font-size="9" fill="#555">[ES] peaks at {s_pk[2]:.2f} (t = {t_pk:.1f} s), where d[P]/dt = {0.5*s_pk[2]:.2f}</text>')
for i, (lab, col, x, y) in enumerate([("[S] Substrate", "#1565c0", 380, 414), ("[P] Product", "#2e7d32", 380, 428), ("[E] Free enzyme", "#e65100", 360, 584), ("[ES] Complex", "#7b1fa2", 360, 598)]):
    parts.append(f'  <line x1="{x}" y1="{y}" x2="{x+25}" y2="{y}" stroke="{col}" stroke-width="2.5"/>')
    parts.append(f'  <text x="{x+30}" y="{y+4}" font-size="10" fill="{col}">{lab}</text>')
parts.append('  <text x="280" y="648" text-anchor="middle" font-size="11" fill="#444">Time (s)</text>')
parts.append('  <text x="280" y="672" text-anchor="middle" font-size="8.5" fill="#777">Fixed-step RK4 of the four rate equations; S&#x2080;=100, E&#x2080;=10; the pflow.xyz engine agrees at 31 sample times to within 0.004.</text>')
parts.append("</svg>")
open(new, "w").write("\n".join(parts) + "\n")
print("t_half %.3f  peak ES %.3f at t=%.2f" % (t_half, s_pk[2], t_pk))
