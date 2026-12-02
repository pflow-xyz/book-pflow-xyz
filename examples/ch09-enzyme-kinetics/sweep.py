# Peak reaction rate k_cat*[ES] of the integrated net against the Michaelis-Menten value
# Vmax*S0/(Km+S0), over a range of initial substrate (E0 = 10), plus the E0=50, S0=20 case.
from rk4 import integrate, k1, km1, kc
Km = (km1 + kc) / k1
def peak(S0, E0, T=40.0):
    return max(kc * s[2] for t, s in integrate(T=T, h=0.002, every=5, S0=S0, E0=E0))
print("Km = %g, E0 = 10" % Km)
for S0 in (10, 25, 50, 100, 200, 500, 1000):
    mm = kc * 10 * S0 / (Km + S0)
    print("S0 %5d  peak rate %.3f  MM %.3f  ratio %.3f" % (S0, peak(S0, 10), mm, peak(S0, 10) / mm))
mm = kc * 50 * 20 / (Km + 20)
print("E0 50, S0 20: peak rate %.3f  MM %.3f  bound k_cat*S0 = %.1f" % (peak(20, 50), mm, kc * 20))
def t_half(S0, E0):
    return next(t for t, s in integrate(T=60.0, h=0.001, every=10, S0=S0, E0=E0) if s[0] <= S0 / 2)
print("time for free substrate to halve: defaults (S0 100, E0 10) %.2f s; E0 50, S0 20: %.2f s" % (t_half(100, 10), t_half(20, 50)))
