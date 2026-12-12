"""validate_neq_conventions: oracle for shLowLevel.neqConvert (9e, 6.3.0).

Two centres' monthly normal equations can describe one field in
different conventions: GFZ RL06.3 and ITSG operational n96 of 2019-04
differ in the reference radius (6378136.46 against 6378136.3 m) and the
tide system (tide_free against zero_tide), with GM equal. Combined as
they are, the same field enters twice under two meanings.

A coefficient set in (GM1, R1) describes the potential
    V = GM1/r sum (R1/r)^n Y_n C1,
so the same V in (GM2, R2) has C2 = s C1 with s_n = (GM1/GM2)(R1/R2)^n.
For a normal equation N1 x1 = b1 that gives
    N2 = D^-1 N1 D^-1,  b2 = D^-1 b1,  x2 = D x1   (D = diag(s)),
and for a covariance C2 = D C1 D. The permanent tide moves C20 alone:
    C20(zero tide) = C20(tide free) + dC,
with dC the caller's (about -4.17e-9 to -4.20e-9, depending on k20); a
shift of x leaves N unchanged and moves b by N dC e20.

Claims, bounds written before their run:
  CLAIM 1  the scaled normal equation holds for the scaled solution:
           N2 (D x1) = b2, to 1e-13 relative of b2. The identity is the
           product, not a solve.
  CLAIM 1R refuted, kept: "N2 \\ b2 = D (N1 \\ b1) and inv(N2) = D inv(N1) D
           to 1e-13". Written first; at cond(N) = 1e6 two separate solves
           differ by cond * eps (1.1e-11 measured), which bounds the solves,
           not the conversion. Reported, not asserted.
  CLAIM 2  the converted coefficients synthesise the same potential at
           random points above the sphere, to 1e-13 relative
  CLAIM 3  the tide shift moves C20 by exactly dC and nothing else in the
           solution of the shifted normal equation, to 1e-13 of C20
  CLAIM 4  converting there and back returns the input to 4 eps
           relative (s * (1/s) rounds; the identity is not bitwise)
  CLAIM 5  closed loop: two centres observe one truth, one in
           (R1, tide free), one in (R2, zero tide). Combined unconverted,
           C20 is off by more than 100 combined formal sigmas; converted
           to one convention, the combined error is consistent with its
           formal covariance: chi^2 / P within 0.8..1.25 pooled over 40
           seeds.
  Optional (paths to the GFZ and ITSG 2019-04 files as arguments): the
           C20 difference of the two real solutions before and after the
           tide conversion with the given dC - printed, not claimed.

Run: python3 tests/oracles/validate_neq_conventions.py [gfz.snx itsg.snx]

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-11-19.
"""
import sys
import numpy as np

FAIL = []


def check(name, ok, msg):
    print(f"{'PASS' if ok else 'FAIL'} {name}: {msg}")
    if not ok:
        FAIL.append(name)


def index(nmax, nmin=2):
    """(n, m, cs) in shIndex order: degree-major, C then S per order."""
    out = []
    for n in range(nmin, nmax + 1):
        for m in range(n + 1):
            out.append((n, m, 0))
            if m > 0:
                out.append((n, m, 1))
    return out


def scale(idx, gm1, r1, gm2, r2):
    n = np.array([k[0] for k in idx], float)
    return (gm1 / gm2) * (r1 / r2) ** n


def convert_neq(N, x, s):
    return N / np.outer(s, s), s * x


def potential(x, idx, gm, R, lat, lon, r):
    """V at points from coefficients, 4pi-normalised Legendre (recursion)."""
    nmax = max(k[0] for k in idx)
    out = np.zeros(lat.size)
    sl, cl = np.sin(lat), np.cos(lat)
    P = np.zeros((nmax + 1, nmax + 1, lat.size))
    P[0, 0] = 1.0
    for m in range(1, nmax + 1):
        P[m, m] = np.sqrt((2 * m + 1) / (2 * m) * (1 if m > 1 else 2)) * cl * P[m - 1, m - 1] \
            if m > 1 else np.sqrt(3.0) * cl
    for m in range(nmax + 1):
        if m + 1 <= nmax:
            P[m + 1, m] = np.sqrt(2 * m + 3) * sl * P[m, m]
        for n in range(m + 2, nmax + 1):
            a = np.sqrt((2 * n - 1) * (2 * n + 1) / ((n - m) * (n + m)))
            b = np.sqrt((2 * n + 1) * (n + m - 1) * (n - m - 1) / ((n - m) * (n + m) * (2 * n - 3)))
            P[n, m] = a * sl * P[n - 1, m] - b * P[n - 2, m]
    for (n, m, cs), v in zip(idx, x):
        trig = np.cos(m * lon) if cs == 0 else np.sin(m * lon)
        out += v * (R / r) ** n * P[n, m] * trig
    return gm / r * out


def spd(P, rng, cond=1e6):
    Q, _ = np.linalg.qr(rng.standard_normal((P, P)))
    return Q @ np.diag(np.logspace(0, np.log10(cond), P)) @ Q.T


rng = np.random.default_rng(9)
nmax = 12
idx = index(nmax)
P = len(idx)
GM1, R1, GM2, R2 = 3.9860044150e14, 6378136.46, 3.986004418e14, 6378136.3
i20 = idx.index((2, 0, 0))
dC = -4.1736e-9

# ---------------------------------------------------------------- CLAIM 1
N1 = spd(P, rng) * 1e22
x1 = rng.standard_normal(P) * 1e-9
b1 = N1 @ x1
s = scale(idx, GM1, R1, GM2, R2)
N2, x2 = convert_neq(N1, x1, s)
b2 = b1 / s
e1 = np.abs(N2 @ (s * x1) - b2).max() / np.abs(b2).max()
check("CLAIM 1", e1 < 1e-13, f"N2 (D x1) against b2 {e1:.1e}")
sol = np.linalg.solve(N2, b2)
e1r = np.abs(sol - s * x1).max() / np.abs(s * x1).max()
C1, C2 = np.linalg.inv(N1), np.linalg.inv(N2)
e1b = np.abs(C2 - C1 * np.outer(s, s)).max() / np.abs(C2).max()
print(f"     1R (refuted, not asserted): solves {e1r:.1e}, inverses {e1b:.1e}; "
      f"cond(N1) * eps = {np.linalg.cond(N1) * np.finfo(float).eps:.1e}")

# ---------------------------------------------------------------- CLAIM 2
lat = rng.uniform(-np.pi / 2, np.pi / 2, 50); lon = rng.uniform(0, 2 * np.pi, 50)
r = 6378136.3 + rng.uniform(0, 5e5, 50)
x1v = rng.standard_normal(P) * 1e-6 / np.array([k[0] for k in idx]) ** 2
V1 = potential(x1v, idx, GM1, R1, lat, lon, r)
V2 = potential(s * x1v, idx, GM2, R2, lat, lon, r)
e2 = np.abs(V2 - V1).max() / np.abs(V1).max()
check("CLAIM 2", e2 < 1e-13, f"potential at 50 points {e2:.1e}")

# ---------------------------------------------------------------- CLAIM 3
e = np.zeros(P); e[i20] = 1.0
xs = x1 + dC * e
bs = b1 + N1 @ (dC * e)
sol3 = np.linalg.solve(N1, bs)
d3 = sol3 - x1
others = np.delete(d3, i20)
e3 = max(abs(d3[i20] - dC), np.abs(others).max()) / abs(x1[i20] + 4.84e-4)
check("CLAIM 3", e3 < 1e-13, f"C20 moved by {d3[i20]:.6e} (dC {dC:.4e}), others max {np.abs(others).max():.1e}")

# ---------------------------------------------------------------- CLAIM 4
N3, x3 = convert_neq(N2, x2, 1 / s)
e4 = max(np.abs(N3 - N1).max() / np.abs(N1).max(), np.abs(x3 - x1).max() / np.abs(x1).max())
check("CLAIM 4", e4 <= 4 * np.finfo(float).eps, f"round trip {e4:.1e} ({e4 / np.finfo(float).eps:.1f} eps)")

# ---------------------------------------------------------------- CLAIM 5
chi, bias_raw = [], []
for seed in range(40):
    g = np.random.default_rng(100 + seed)
    truth = g.standard_normal(P) * 1e-9            # in convention 2 (R2, zero tide)
    truth[i20] = -4.8417e-4
    NA = spd(P, g, 1e3) * 1e22                      # centre A in (GM1, R1, tide free)
    NB = spd(P, g, 1e3) * 3e22                      # centre B in (GM2, R2, zero tide)
    # centre A's truth: undo the tide and the scaling
    tA = (truth - dC * e) / s
    xA = tA + np.linalg.cholesky(np.linalg.inv(NA)) @ g.standard_normal(P)
    xB = truth + np.linalg.cholesky(np.linalg.inv(NB)) @ g.standard_normal(P)
    # unconverted: sum the normal equations as they are
    Nu = NA + NB
    xu = np.linalg.solve(Nu, NA @ xA + NB @ xB)
    su = np.sqrt(np.diag(np.linalg.inv(Nu)))
    bias_raw.append(abs(xu[i20] - truth[i20]) / su[i20])
    # converted: A into (GM2, R2), then tide free -> zero tide
    NAc, xAc = convert_neq(NA, xA, s)
    xAc = xAc + dC * e
    Nc = NAc + NB
    xc = np.linalg.solve(Nc, NAc @ xAc + NB @ xB)
    err = xc - truth
    chi.append(err @ Nc @ err / P)
pooled = np.mean(chi)
check("CLAIM 5", min(bias_raw) > 100 and 0.8 <= pooled <= 1.25,
      f"unconverted C20 off by {min(bias_raw):.0f}..{max(bias_raw):.0f} sigma; "
      f"converted chi2/P pooled {pooled:.3f} (seeds {min(chi):.2f}..{max(chi):.2f})")

# ---------------------------------------------------------------- real files (optional)
if len(sys.argv) == 3:
    def c20(fn):
        hdr, val, inEst = {}, None, False
        with open(fn) as f:
            for L in f:
                if L.startswith("+SOLUTION/ESTIMATE"):
                    inEst = True
                    continue
                p = L.split()
                if len(p) == 2 and p[0] in ("radius", "tide_system", "earth_gravity_constant"):
                    hdr[p[0]] = p[1]
                if inEst and len(p) > 3 and p[1] == "CN" and p[2] == "2" and p[4] == "0" and val is None:
                    val = float(p[-2])
                if L.startswith("-SOLUTION/ESTIMATE"):
                    break
        return hdr, val
    hg, cg = c20(sys.argv[1]); ht, ct = c20(sys.argv[2])
    sg = (float(hg["earth_gravity_constant"]) / float(ht["earth_gravity_constant"])) * \
         (float(hg["radius"]) / float(ht["radius"])) ** 2
    print(f"   real 2019-04: GFZ {hg} C20 {cg:.12e}; ITSG {ht} C20 {ct:.12e}")
    print(f"   ITSG - GFZ unconverted       {ct - cg:+.4e}")
    print(f"   ITSG - GFZ(R, then tide)     {ct - (cg * sg + dC):+.4e}   (dC = {dC:.4e})")

print("FAILED: " + ", ".join(FAIL) if FAIL else "ALL CLAIMS PASS")
sys.exit(1 if FAIL else 0)
