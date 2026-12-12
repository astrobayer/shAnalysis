"""validate_leakage_operator: oracle for leakageCorrect's operator form (WP10, 6.2.0).

leakageCorrect iterates m <- m + gain (grid - Chain(m)), where
Chain = synthesis . filter . analysis, the analysis being shAnalysisGrid's
"rings" method on the same ring grid every step. For an isotropic filter
(Gaussian, any degree-only weight w_n, or none) Chain separates by order:
with the grid's Fourier columns a_m, b_m (cosine and sine parts),

    analysis   C_m = pinv(A_m) a_m,     A_m = P_m(lat) diag(k_n)   (nlat x (L+1-m))
    filter     C_m <- diag(w_n) C_m
    synthesis  a_m' = A_m C_m           (shSynthesis: sum_n k_n C_nm P_nm)

so a_m' = M_m a_m and b_m' = M_m b_m with M_m = A_m diag(w) pinv(A_m), which
does not depend on the field. It is kept factored, A_m and
B_m = diag(w) R^-1 Q' from the economy QR of A_m. Built once per call,
it replaces 160 analyses and syntheses by two small matrix products per
order and iteration. This changes the order of the floating-point
operations, not the mathematics: the claims bound the difference.

Claims, bounds written before their run:
  CLAIM 1  one chain step: the operator form equals analysis (per-order
           least squares) -> filter -> synthesis (direct sum) to 1e-13
           relative (max abs over the grid / max abs of the chain), on
           five random fields, nmax 24 and 40, Gaussian and no filter, a
           geoid-like and a degree-dependent kernel
  CLAIM 2  identity: with w = 1, M_m is the orthogonal projector onto the
           column space of A_m: M_m M_m = M_m and M_m = M_m' to 1e-13
  CLAIM 3  the whole iteration: 160 steps of leakageCorrect's update with
           a mask, gain 1, nmax 24 - the operator form's final field
           equals the chain form's to 1e-12 relative (rounding cannot grow
           faster than linearly: I - gain Chain has spectral radius <= 1)

Timing is printed, not claimed: numpy is not MATLAB (A22).

Run: python3 tests/oracles/validate_leakage_operator.py   (numpy)

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-11-18.
"""
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import regional_oracle_lib as rl  # noqa: E402

FAIL = []


def check(name, ok, msg):
    print(f"{'PASS' if ok else 'FAIL'} {name}: {msg}")
    if not ok:
        FAIL.append(name)


def ring_grid(L):
    # leakageCorrect's test grid: 2L+1 rings, 2L+2 longitudes
    lat = np.radians(np.linspace(-89, 89, 2 * L + 1))
    nlon = 2 * L + 2
    lon = np.arange(nlon) * (2 * np.pi / nlon)
    return lat, lon


def chain(grid, lat, lon, L, k, w, P):
    """analysis (per-order lstsq) -> filter -> synthesis (direct sum)."""
    nlon = lon.size
    G = np.fft.fft(grid, axis=1) / nlon
    C = np.zeros((L + 1, L + 1))
    S = np.zeros((L + 1, L + 1))
    for m in range(L + 1):
        gm = G[:, m] * np.exp(-1j * m * lon[0])
        am = gm.real if m == 0 else 2 * gm.real
        A = P[m:, m, :].T * k[m:]
        C[m:, m] = np.linalg.lstsq(A, am, rcond=None)[0]
        if m > 0:
            S[m:, m] = np.linalg.lstsq(A, -2 * gm.imag, rcond=None)[0]
    C *= w[:, None]
    S *= w[:, None]
    Am = np.einsum('n,nm,nmk->mk', k, C, P)      # (m, lat)
    Bm = np.einsum('n,nm,nmk->mk', k, S, P)
    mm = np.arange(L + 1)
    return Am.T @ np.cos(np.outer(mm, lon)) + Bm.T @ np.sin(np.outer(mm, lon))


def operators(lat, L, k, w, P):
    """leakageCorrect's factors: M_m = A_m B_m, B_m = diag(w) R^-1 Q'
    from the economy QR of A_m - what MATLAB keeps (nlat x n and n x nlat
    per order, the size of P, instead of nlat x nlat)."""
    M = []
    for m in range(L + 1):
        A = P[m:, m, :].T * k[m:]
        Q, R = np.linalg.qr(A)
        M.append((A, w[m:, None] * np.linalg.solve(R, Q.T)))
    return M


def apply_ops(grid, lon, L, M):
    nlon = lon.size
    G = np.fft.fft(grid, axis=1) / nlon
    mm = np.arange(L + 1)
    a = np.zeros((grid.shape[0], L + 1))
    b = np.zeros((grid.shape[0], L + 1))
    for m in range(L + 1):
        gm = G[:, m] * np.exp(-1j * m * lon[0])
        am = gm.real if m == 0 else 2 * gm.real
        A, B = M[m]
        a[:, m] = A @ (B @ am)
        if m > 0:
            b[:, m] = A @ (B @ (-2 * gm.imag))
    return a @ np.cos(np.outer(mm, lon)) + b @ np.sin(np.outer(mm, lon))


def gauss(L, radius_km, R=6378.1363):
    # Jekeli recursion, as shGaussianWeights
    b = np.log(2) / (1 - np.cos(radius_km / R))
    W = np.zeros(L + 1)
    W[0] = 1
    if L >= 1:
        W[1] = (1 + np.exp(-2 * b)) / (1 - np.exp(-2 * b)) - 1 / b
    for n in range(1, L):
        W[n + 1] = -(2 * n + 1) / b * W[n] + W[n - 1]
        if W[n + 1] < 0 or not np.isfinite(W[n + 1]):
            W[n + 1:] = 0
            break
    return W


# ---------------------------------------------------------------- CLAIM 1
worst1 = 0.0
rng = np.random.default_rng(1)
for L in (24, 40):
    lat, lon = ring_grid(L)
    P = rl.alf(L, lat)
    n = np.arange(L + 1)
    for kname, k in (("geoid", np.full(L + 1, 6378136.3)),
                     ("degree", 6378136.3 * (2 * n + 1) / (1 + 0.1 * n))):
        for wname, w in (("gauss500", gauss(L, 500)), ("none", np.ones(L + 1))):
            M = operators(lat, L, k, w, P)
            for _ in range(5):
                g = rng.standard_normal((lat.size, lon.size))
                ref = chain(g, lat, lon, L, k, w, P)
                new = apply_ops(g, lon, L, M)
                worst1 = max(worst1, np.abs(new - ref).max() / np.abs(ref).max())
check("CLAIM 1", worst1 < 1e-13, f"one chain step, worst relative difference {worst1:.2e}")

# ---------------------------------------------------------------- CLAIM 2
worst2 = 0.0
L = 24
lat, lon = ring_grid(L)
P = rl.alf(L, lat)
M = operators(lat, L, np.full(L + 1, 6378136.3), np.ones(L + 1), P)
for A, B in M:
    Mm = A @ B
    sc = np.abs(Mm).max()
    worst2 = max(worst2, np.abs(Mm @ Mm - Mm).max() / sc, np.abs(Mm - Mm.T).max() / sc)
check("CLAIM 2", worst2 < 1e-13, f"w = 1: projector identities to {worst2:.2e}")

# ---------------------------------------------------------------- CLAIM 3
L = 24
lat, lon = ring_grid(L)
P = rl.alf(L, lat)
k = np.full(L + 1, 6378136.3)
w = gauss(L, 500)
LA, LO = np.meshgrid(np.degrees(lat), np.degrees(lon), indexing="ij")
mask = np.degrees(np.arccos(np.clip(np.sin(np.radians(15)) * np.sin(np.radians(LA))
                                    + np.cos(np.radians(15)) * np.cos(np.radians(LA))
                                    * np.cos(np.radians(LO - 30)), -1, 1))) <= 6
truth = mask.astype(float)
obs = chain(truth, lat, lon, L, k, w, P)
M = operators(lat, L, k, w, P)
mc = obs * mask
mo = mc.copy()
t0 = time.perf_counter()
for _ in range(160):
    mc = mc + (obs - chain(mc, lat, lon, L, k, w, P))
    mc[~mask] = 0
tc = time.perf_counter() - t0
t0 = time.perf_counter()
for _ in range(160):
    mo = mo + (obs - apply_ops(mo, lon, L, M))
    mo[~mask] = 0
to = time.perf_counter() - t0
d3 = np.abs(mo - mc).max() / np.abs(mc).max()
check("CLAIM 3", d3 < 1e-12, f"160 iterations, final field relative difference {d3:.2e}")
print(f"   numpy timing (not a claim): chain {tc:.3f} s, operator {to:.3f} s, ratio {tc / to:.1f}")

print("FAILED: " + ", ".join(FAIL) if FAIL else "ALL CLAIMS PASS")
sys.exit(1 if FAIL else 0)
