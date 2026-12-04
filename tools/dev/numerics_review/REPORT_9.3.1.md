# Numerics review: shAnalysis 9.3.1 (main @ 8909131b)

Review of 2026-12-04. Correctness, robustness, reliability and speed. Read-only on the repository; all probes ran on a scratch clone.

## 1. Summary

- **Mode, depth and tier.** Full review at Standard depth. Tier A: MATLAB R2026a, Windows 11, run with `matlab -batch` on a clone of `main`.
- **Baseline.** The suite's own tests, unchanged: 515 run, as predicted by `count_tests.py`. 513 passed, 0 failed, 2 filtered by design: `testVersionMetadataIsConsistent` needs the folder to be named shAnalysis, and the full-size closed loop is opt-in. Test time was 445 s and line coverage 91 %.
- **Verdict by aspect.**

  | Aspect | Verdict |
  |---|---|
  | Correctness | Mostly sound: the closed loop recovers a known load to 0.04 %, and most accuracy claims in §6 are confirmed. There are **4 Critical findings: silent wrong results**. |
  | Robustness | Many silent NaN or degenerate outputs at the edges (135 of about 500 swept pairs not fine). |
  | Reliability | Bit-reproducible, and thread-invariant to ≤ 1e-15 almost everywhere (largest 5e-14). Fault detection is 122/143, but the sigma and uncertainty paths are largely untested, and several tests are 30× to 10⁶× looser than their claims. |
  | Speed | Three measured hot spots: 9× to 109× speed-ups, bit-identical or at rounding level. |

- **The most important findings.** The four Critical ones and the one wrong-uncertainty High:
  - **N-001:** the default `synthesisPoints` path returns NaN without an error for nmax ≥ 1500.
  - **N-002:** `poleTideConvert` uses the wrong ocean S21 factor and sign (IERS 2010 eq. 6.24).
  - **N-003:** `shCoefficients` plus and minus mix tide systems silently. A zero-tide field minus a tide-free one is off by up to 0.79 m EWH.
  - **N-004:** `mcPropagate`'s variance cancels, giving 3× too large a sigma for C20-sized means.
  - **N-005 (High):** `fitDeterministicModel(ARCorrect=true)` inflates the seasonal sigmas by 1.3× to 2×.

## 2. Scope, context and baseline

**Files in scope.** All 157 product `.m` files: 3 classes, 134 `+shLowLevel` functions and 20 private ones. That is 15,975 lines of code.
- **Excluded:** `Contents.m`, `runAllTests.m`, `demo_shAnalysis.m`, `setup_shAnalysis.m`, the tests (assessed under L), tools and html.
- **123 files read in full,** by six reviewers working on kernel groups:

  | Group | Content |
  |---|---|
  | g1 | Legendre, synthesis, analysis, kernels, rotation, sea level |
  | g2 | Filters |
  | g3 | I/O, time, corrections, combination |
  | g4 | Estimation, Kalman, VCE, uncertainty |
  | g5 | Leakage, regional, chains, comparison |
  | g6 | The three classes and their hand-overs |

- **34 files not reached:** downloading, plotting and data-folder plumbing (see `riskmap.md`).

**Context.**

| Item | Value | Source |
|---|---|---|
| Computes | SH analysis and synthesis of GRACE fields; filtering, corrections, regional masses, temporal estimation | CLAUDE.md §1 |
| Conventions | C(n+1,m+1); 4π-normalised, no Condon-Shortley phase; geocentric latitude; `legendreALF` in radians; GM 3.986004415e14 and R 6378136.3 by default; decimal years | CLAUDE.md §2 and help texts |
| Time | Decimal years (mid-month epochs for GRACE products); UTC calendar, no time-scale conversion | help texts; parseGraceFilename |
| Required accuracy | **Not stated** anywhere. Judged against the claims only (open question Q1). | — |
| Input domain | nmax up to 2190 (`legendreALF` claim); monthly series T ≈ 100–300; 1° and 0.5° grids | help texts, tests |
| Release / toolboxes | R2021a+, base MATLAB only | CLAUDE.md §2 |
| Domain modules applied | Spherical harmonics, time systems, rotations and frames (excitation, deformation frames), least squares and VCE, filtering (Kalman, Wiener, spectral) | — |

**Sources.**

Read:
- IERS Conventions 2010, ch. 6 (update of 2018);
- the ICGEM format specification 2023;
- the reference DDK implementation filterSH (strawpants/GRACE-filter);
- Blewitt 2003 for the CE/CF/CM frames, from the reviewer's knowledge of the frame relations, as stated in the code.

Not available (paywalled or refused): Swenson & Wahr 2006, Swenson et al. 2008, Holmes & Featherstone 2002, Horvath et al. 2018 (403), Simons 2006, Reager & Famiglietti 2009, Bretherton 1999, Kurtenbach 2012, Kvas 2019, Woehnke 2025, and IERS 2010 ch. 8 (the fetched PDF held only the tables). Every formula from these sources is marked **source not checked**.

**Machine.** MATTHIASPC, PCWIN64, 16 cores, `maxNumCompThreads` 16, R2026a. All timings refer to it, taken on a quiet machine. The reviewers' own runs were made under concurrent load and only share-of-time figures are used from them.

## 3. Risk map

The full table, with all 157 files and their scores, is in `riskmap.md`. Each file gets a score from 0 to 2 on five factors:
- sensitivity;
- risk-pattern count;
- complexity (max cyclomatic number from `checkcode -cyc`);
- coverage gap (line rate);
- reach (number of callers).

The top of the map:

| file | sens | patt | cyc | cov | reach | total | done |
|---|---|---|---|---|---|---|---|
| shAnalysisGrid | 2 | 2 | 33 | 0.93 | 2 | 9 | read, probed, fault-injected 6/6 |
| fitDeterministicModel | 2 | 2 | 20 | 1.00 | 2 | 8 | read, probed (Monte Carlo), fault-injected 4/6 |
| kalmanFilter | 2 | 2 | 36 | 0.92 | 1 | 8 | read, probed, fault-injected 6/6 |
| leakageCorrect | 2 | 2 | 20 | 0.94 | 1 | 8 | read, closed loop, fault-injected 6/6 |
| shSynthesis | 2 | 2 | 36 | 1.00 | 2 | 8 | read, probed, timed, fault-injected 6/6 |
| shSeries / shCoefficients | 2 | 2 | 16 / 10 | 0.98 / 0.93 | 2 | 8 | read, probed, fault-injected 25/30 over 5 class kernels |
| gravisRegionChain, oceanChain | 1 | 2 | 22 / 20 | **0.53 / 0.17** | 1 | 8 | read (lowest coverage of any numerical file) |
| shReadGFC | 1 | 2 | **106** | 0.92 | 2 | 8 | read, probed against the ICGEM spec |
| combineCenters, tvANSFilter, rtsSmoother, regionalKalman, … | 2 | 2 | 17–55 | ≥ 0.97 | 1 | 7 | read; fault-injected for tvANSFilter and rtsSmoother |

## 4. Findings

All findings below were measured: their probe was rerun by the coordinator in a fresh session, and each fails as reported. N-002 is additionally derived line by line against the IERS text.

Fix classes: **T** test only, **G** guard, **B** bit-identical change, **N** numerical change, **I** interface.

### Critical

**N-001 · Critical · N · `+shLowLevel/synthesisPoints.m:240-254`**
- **What is wrong:** the Clenshaw sums `bc1`/`bs1` run unscaled, and only Pbar_mm carries the 1e-280 factor. Near the poles the degree sum overflows to Inf while `pmm*rescalem` underflows to 0, so the result is Inf·0 = NaN. The help says Clenshaw "makes very high degree reachable" and that `auto` means Clenshaw everywhere.
- **Effect:** NaN with no error. Measured onsets: nmax 1500 at 89°; 1700 at ≥ 70°; 2000–2190 at ≥ 60°; at 450 km altitude with nmax 2190, |lat| ≥ 65°. Below the onset Clenshaw agrees with direct to ≤ 1.6e-14.
- **Trigger:** the default method with nmax ≳ 1500 (EGM2008 or XGM2019e class) at mid and high latitudes.
- **Probe:** `probes_g1/N_synthesisPointsClenshawHighDegree`.
- **Proposed fix:** run the recurrence on coefficients pre-scaled by 1e-280, then multiply the scaled sum by f_mm and then by rescalem (Holmes & Featherstone 2002 §3; source not checked). Alternatively make `auto` fall back to `direct` above about nmax 1000. Add a test at nmax 2190, lat 70° and 89°, against `direct`, at 1e-13.

**N-002 · Critical · N · `+shLowLevel/poleTideConvert.m:102` (help :27-28, :38)**
- **What is wrong:** the ocean pole tide S21 term uses `OceanCoef*(dm2 + 0.03365*dm1)` with OceanCoef = -2.1778e-10. IERS 2010 eq. 6.24 gives ΔS̄21 = −1.7232e-10·(m2 − 0.03365·m1): **both the factor and the sign are wrong**. The C21 term and the solid tide are correct (probes pass at RelTol 1e-9).
- **Effect:** the error in ΔS21 is −5.7e-13 (2005), +1.80e-12 (2015) and +3.12e-12 (2020). That is 2.6–5.4 % of the full mean-pole conversion. Practically it is sub-millimetre in EWH.
- **Trigger:** every call with Mode "ocean" or "both" (the default).
- **Probe:** `probes_g3/N_poleTideOceanS21MatchesIERS2010Eq624`.
- **Proposed fix:** `dS = dS + opts.OceanCoefS*(dm2 - 0.03365*dm1)` with `OceanCoefS = -1.7232e-10`, i.e. separate C and S constants. Re-pin `testPoleTideConvert` from eq. 6.24 (see L-003).

**N-003 · Critical · G · `shCoefficients.m:2180-2195` (checkPair), `:2220` (combine)**
- **What is wrong:** plus and minus never compare `tideSystem`. A zero_tide field minus a tide_free one is accepted, and the result is labelled zero_tide. The class header says tide systems are "never converted silently".
- **Effect:** ΔC20 = −4.20e-9 (IERS 2010 eq. 6.13). That is up to **0.79 m EWH** and **6.0 cm geoid** (nmax 60, Gegout97 kn), against a monthly C20 signal of about 1e-10.
- **Trigger:** plausible and common. The ITSG series is zero_tide, while EGM2008, EIGEN-6C4 and the other static models in the pool are tide_free. shSeries carries no tide system, so `ts - static` cannot check either.
- **Probe:** `probes_g6/minusRefusesTideSystemMismatch`.
- **Proposed fix:** refuse when both systems are known and differ (new id `shCoefficients:operands:tideMismatch`), and carry the tide system on shSeries. This is a MINOR or MAJOR interface change.

**N-004 · Critical · B · `+shLowLevel/mcPropagate.m:99, 103`**
- **What is wrong:** the sample variance is one-pass: `acc2/N - mu.^2`. When |mean| ≫ sigma this cancels catastrophically.
- **Effect:** with fun = C20 (mean −4.84e-4, true sigma 1e-11, N 2000) the returned sigma is **3.04× the truth**. The claimed Monte Carlo error is about 3 %. A control with mean 0 gives a ratio of 1.00.
- **Trigger:** any functional with |mean|/sigma ≳ 1e6–1e7: C20 itself, the EWH or geoid of a full GSM month, static-field functionals. The help promises "ANY functional".
- **Probe:** `probes_g4/mcPropagateSigmaLostToCancellation`.
- **Proposed fix:** accumulate `y - y0` (y0 = fun(g) is already computed at line 82), or use Welford's update. Bit-identical for the mean apart from rounding. Add a test with a C20 functional.

### High

**N-005 · High · N · `+shLowLevel/fitDeterministicModel.m:170`**
- **What is wrong:** ARCorrect multiplies every coefficient's sigma by the zero-frequency AR(1) factor sqrt((1+r)/(1−r)). For the periodic columns the factor that applies is the AR(1) spectral ratio at their frequency.
- **Effect:** Monte Carlo with 4000 series, φ 0.6, monthly sampling, T = 120. Scatter/sigma ratios:

  | bias | trend | annual | semi-annual |
  |---|---|---|---|
  | 1.06 | 1.02 | 0.75 | 0.49 |

  So the annual sigma is 1.33× and the semi-annual 2.04× too large (the asymptotic derivation predicts 1.42× and 2.18×).
- **Trigger:** `shSeries.climatology(ARCorrect=true)` and its amplitude sigmas.
- **Probe:** `probes_g4/fitDetARCorrectionOverinflatesSeasonalSigmas`.
- **Proposed fix:** the sandwich covariance (A'A)⁻¹A'Σ_AR·A(A'A)⁻¹ with Σ_AR(i,j) = s²r^|i−j|. It covers Periods and Breaks too.

**N-006 · High · N · `+shLowLevel/fitDeterministicModel.m:134`**
- **What is wrong:** `dof = T - ncol` counts zero-weight epochs, although Weights are documented as non-negative.
- **Effect:** with w = 0 on 20 of 40 epochs, the coefficients equal the subset fit to 3e-16, but resVar is 14/34 of it, so the **sigmas are 0.64× too small**.
- **Trigger:** zero weights through any caller. None in the toolbox passes them; `shSeries.climatology(Weights=…)` can.
- **Probe:** `probes_g4/fitDetZeroWeightsCountInDof`.
- **Proposed fix:** `dof = nnz(w > 0) - ncol`.

**N-007 · High · N · `+shLowLevel/shReadGFC.m:302-313, 350-356` (bulk path 209-247)**
- **What is wrong:** the column layout is hard-wired to `errors formal`. The ICGEM spec ties it to the header's `errors` keyword (pp. 3–4), which is never read.
- **Effect:**
  - `errors no` (icgem1.0): t0 becomes NaN, so C20(t) is NaN with no warning, and 5-parameter acos/asin lines lose their period.
  - `calibrated_and_formal`: t0 is read from a sigma column, giving C20(2006.25) off by 2.0e-8, which is 2000× the trend term.
- **Trigger:** spec-conformant files with those keywords. None are in the local pool (uncommon).
- **Probes:** `probes_g3/N_icgemV1ErrorsNoLayout`, `probes_g3/N_icgemV1CalibratedAndFormalLayout`.
- **Proposed fix:** derive the number of sigma columns (0, 2 or 4) from `header.errors` and index t0, t1 and the period from it. Error on a mismatch.

**N-008 · High · N · `+shLowLevel/combineCenters.m:202, 211, 219`**
- **What is wrong:** in a month seen by one centre only, the redundancy is 0, so s2 = max(0, 1e-300). The next iteration then has H ≈ 1e-300·N.
- **Effect:** the posterior sigma collapses. The RSS sigmaC of that month is **1.4e-23 against 9.4e-10** in its neighbours (13 orders of magnitude, silent). The help calls the sigma a lower bound.
- **Trigger:** AllowMissing = true (the default) and any month with a single centre. Common.
- **Probe:** `probes_g3/L_combineCentersSingleCentreMonthSigma`.
- **Proposed fix:** keep the previous s2 (or that centre's median s2) when the redundancy is ≤ 0, and flag it in info.

**N-009 · High · N · `+shLowLevel/shAnalysisGrid.m:189-212`**
- **What is wrong:** the rings-mode `info.residRMS` uses Parseval over orders 0..nmax only. Grid energy at orders above nmax is never counted.
- **Effect:** a pure cos(12λ) signal analysed with nmax 10 reports residRMS 1.7e-17, while the true residual RMS is 0.295. The help says "RMS of the post-fit residuals".
- **Trigger:** any grid that is not band-limited in order, i.e. all real data and masks.
- **Probe:** `probes_g1/N_analysisResidRMSMissesHighOrders`.
- **Proposed fix:** add `nlon*sum(abs(G(:,nmax+2:nlon-nmax)).^2)` (with care at Nyquist), or compute grid − synthesis.

**N-010 · High (refuted claim; practical effect about 1e-10) · N or I · `+shLowLevel/legendreALF.m:13-15`**
- **What is wrong:** the near-pole accuracy is worse than claimed.
- **Effect:** the sum rule Σ_m P̄²/(2n+1) − 1 at n = 2190, 89.99° is **2.57e-10 against the claimed 3e-11**. Against mpmath at 60 digits, (2190, 1, 89.99°) is off by 7.8e-11 relative. At ≤ 60° the error is ≤ 3.7e-14.
- **Trigger:** |lat| > 89° at high n.
- **Probes:** `probes_g1/N_legendreSumRuleNearPolesClaim`, `probes_g1/N_legendreALFvsMpmathNearPole`.
- **Proposed fix:** correct the claim to the measured value, or locate the loss in the m ≥ 1 columns near t = 1. Tighten the test (L-002).

**N-011 · High (refuted claim) · N · `+shLowLevel/chi2Quantile.m:13, 39`**
- **What is wrong:** the claim is a relative error ≤ 3.5 % for k ≤ 10.
- **Effect:** measured against 2·gammaincinv(p, k/2):
  - α 1e-4: 7.1 % (k = 1) and 4.7 % (k = 2);
  - α 1e-6: 14.9 %;
  - lower tail p = 0.01, k = 2: −85 %.

  The claims at k = 50 and k ≥ 500 hold. The impact on kalmanFilter QC is small (dof in the hundreds).
- **Probes:** `probes_g4/chi2QuantileAccuracyClaims`, `probes_g4/chi2QuantileLowerTail`.
- **Proposed fix:** `x = 2*gammaincinv(p, k/2)` (exact, base MATLAB).

**L-001 · High · T · tests of `+shLowLevel/gridScaling.m:137-148`**
- **What is wrong:** fault detection is **2/6**. These mutants are not caught:
  - k·(1+1e-6);
  - the last epoch dropped;
  - the denominator not accumulated;
  - the summary threshold ×100.

  The only numeric test checks k > 1, amplitude invariance and the NaN pattern.
- **Proposed fix:** adopt `probes_g5/L_g5_gridScalingIsThePerPixelRegression` as a test. It is an independent per-pixel regression and detected 6/6 of the same mutants.

### Medium

| ID | Fix | file:line | What is wrong | Effect | Trigger | Probe | Proposed fix |
|---|---|---|---|---|---|---|---|
| N-012 | G | shSeries.m:1075-1095, 1034-1052, 883-922; shClimatology.m:112-120 | Series minus, restore and removeGIA never compare GM/R. shCoefficients.minus refuses the same pair. | ITSG − EIGEN-51C (R differs by 0.16 m): ΔC20 −2.4e-11 (25 % of monthly C20), 5.3 mm EWH | `ts - staticModel` with EIGEN, GRGS or AIUB models | `probes_g6/seriesMinus*`, `restoreRefuses…`, `removeGIARefuses…` | Call checkPair's constantsMismatch rule in all four places. |
| N-013 | G | shCoefficients.m:2190; shSeries.m:124 | The GM tolerance of 1e-9·GM lets 3.986004415e14 against …418e14 through. | 4.8 mm geoid and 8.9 mm EWH through C00 | Mixing EGM-class and GRACE GM | `probes_g6/plusRefusesGMDifferenceOf7p5e10` | Tolerance 1e-12, or exact equality. |
| N-014 | N | shSeries.m:1093-1094 | Series minus series keeps a's sigmas; shCoefficients takes the RSS. | Sigma understated by up to √2 | Any difference of two series with errors | `probes_g6/seriesMinusSeriesCombinesSigmas` | Take the RSS when both sides carry sigmas, else []. |
| N-015 | N | shSeries.m:501-504 (and the raw-stack constructor) | Epochs are not sorted before the AR(1) lag-1 product, although the help promises an "epoch-sorted" stack. | The same data in permuted order gives AR sigmas differing by 22 % | Series built with `select` or from a raw stack | `probes_g6/climatologyARSigmaIndependentOfStorageOrder`, `rawStackConstructorSortsEpochs` | Sort in the constructor and before the fit. |
| N-016 | N | shCoefficients.m:924-943 | `g.fan` does not scale sigmas; `ts.fan` and `gaussian` do. | 440 of 441 sigmas differ, by 0.4–100 % | Any `g.fan` with sigmas | `probes_g6/coefficientFanScalesSigmasLikeSeriesFan` | Scale by Wmat. |
| N-017 | G | shSeries.m:411; :589-593 | `mean(Estimator="model")` with T = nPar, and trendBreaks with d2 = 0, report sigma = 0 and p = 0 where the result is undefined. A NaN stack in trendBreaks gives p = 1 ("no break"). | Silent, plausible-looking statistics | T at the parameter count; NaN months | `probes_g6/meanModelSigmaIsNaN…`, `trendBreaks*` | Propagate NaN; require d2 ≥ 1; call assertClean. |
| N-018 | G | shSeries.m:889-890 | removeGIA sets T0 = mean(epochs), so one NaN epoch turns every epoch NaN. | 36 of 36 epochs NaN | NaN epochs (kept on purpose by the constructor) | `probes_g6/removeGIAKeepsFiniteEpochs…` | `'omitnan'` plus a finite-epoch check. |
| N-019 | N or I | kalmanFilter.m:156-158 (help 17-21) | For VAR order p > 1 the start covariance kron(I, Σ0) is not the stationary prior. The comment calls it "conservative": refuted, min eig = −2.0. The help says the result equals joint LS with no restriction. | Smoothed states differ from joint LS by up to 0.041 σ (VAR(2), P 3, T 8). p = 1 holds to 6e-16. | `kalmanChain` / `regionalKalman` with Order ≥ 2 | `probes_g4/kalmanVAR2StartIsNotTheStationaryPrior` | Start from estimateVAR's block-Toeplitz S (the stationary companion covariance). |
| N-020 | N | icgemDate2Year.m:33-34 | `hh = floor(frac*1e2)`, `mins = round(mod(frac*1e4,100))`: .hh00 stored just below its decimal value gives hh − 1 and 100 minutes. | 66 of 8640 hhmm codes off by +2400 s. Whole days 1950–2030 are exact. | ICGEM 2.0 validity bounds at full hours | `probes_g3/N_icgemDate2YearFullHourCodes` | `hm = round(frac*1e4); hh = floor(hm/100); mins = mod(hm,100)`, and validate. |
| N-021 | N | hydroExtremeIndex.m:138, 145 | The calendar month comes from 12 equal bins of the decimal year. Epochs on the first of a month land one bin early from March on. | 10 years of month-start epochs give counts [10 20 10 … 7 13 10 10 0]: Feb mixes Feb and Mar, December is empty. | Any epoch convention other than mid-month | `probes_g5/R_g5_4_…MonthStartEpochs` | Derive the month via datetime, or require mid-month epochs. |
| N-022 | N | estimateDegree1.m:190-201 | The "formal" sigmas treat grid pixels as independent and scale as 1/√nPix. | sigC10 1.48e-12, 7.67e-13 and 3.73e-13 at 4°, 2° and 1° | Any user grid | `probes_g3/L_estimateDegree1SigmaGridInvariant` | Use an area-normalised effective dof, or document it. |
| N-023 | N or I | shAnalysisGrid.m:234-236, 302-305 | The Kaula prior 1/σ_K² is added to A'A in grid units, with an implied undocumented data sigma of 1. | Geoid in m vs mm: max relative change of C 4.5e-3 (should be 0) | Any Kaula > 0 | `probes_g1/N_kaulaRegularisationDependsOnGridUnits` | Add a NoiseSigma option, or document the unit. |
| N-024 | N (**source not checked**) | signalVarianceKaula.m:6-7, 69-74 vs vdkApply.m:36-38, 77-78 | signalVarianceKaula fits the degree RMS; vdkApply takes [a, b] as the sigma per coefficient. | Used as documented, the VDK prior is too weak by up to (2l+1): 21–193× over l = 10–96 | Every VDK run fed from signalVarianceKaula | `probes_g1/N_signalVarianceKaulaIsDegreeRMSNotPerParameter` | Read Horvath 2018 eq. 2; divide by sqrt(2l+1) on one side; state the unit in both help texts. |
| N-025 | I | slepianBasis.m:8-13, 36-43 | "Exact quadrature" and "Shannon number exact" hold only for the region quantised to the grid. | Default OverSample 2: Shannon −7.5 %, λ off by up to 0.070 against the exact cap kernel | Default settings | `probes_g5/C_g5_slepianEigenvaluesAgainstTheExactCapKernel` | State the boundary error; recommend OverSample, or use fractional cell weights. |
| R-001 | G | shSynthesisDeformation.m:206-209; sleSolve.m:171-172 | No 1+kn = 0 guard, so CM-frame Love numbers (k1 = −1) give Inf·0. | 100 % NaN output | CM-frame Love files (e.g. GROOPS ak135) | `probes_g1/R_deformationCM…`, `R_seaLevelFingerprintCM…` | Reuse kernelFactors' badLoveNumbers check. |
| R-002 | G | legendreALF.m:31-55 | A single-precision latitude overflows `1e280*single(u)`. | 110 of 242 entries Inf or NaN | Direct calls with single latitudes (netCDF) | `probes_g1/R_legendreALFSingleLatitudeGivesInf` | `lat = double(lat)`. |
| R-003 | G | signalVarianceKaula.m:68-91; vceRescale.m:44-46; threeCorneredHat.m:63; mcPropagate.m:103; hydroExtremeIndex.m:132-136 | A single NaN poisons the result or is turned into a degenerate number: a NaN month [a, b]; VCE scale = eps (near-infinite weight); sigma 0 from max(NaN, 0); DSI all NaN for one gap. | Silent | Gap months stored as NaN | `probes_g1/R_signalVarianceKaula…`, `probes_g4/vceRescaleNaN…`, `threeCorneredHatNaN…`, `mcPropagateNaN…`, `probes_g5/R_g5_3_…` | Refuse non-finite input with an identifier, or use omitnan and report the count. |
| R-004 | G | kalmanFilter.m:207-214 | R is not validated: a negative variance is accepted (filtered variance 9 above a prior of 1.33); Inf or NaN spread NaN through all later epochs. | Silent | Bad noise model | `probes_g4/kalmanNegativeVarianceAccepted` | Error unless R is finite and ≥ 0 and l is finite. |
| R-005 | G or I | applyDDK.m:147-156 | Degrees above W.nmax pass through **unfiltered**; the reference filterSH zeroes them. | n61..180 returned bitwise unfiltered (Lmax-120 file on an n180 field) | Field nmax > filter nmax | `probes_g2/defectDDKTruncatedFilterLeavesHighDegreesUnfiltered` | Error or warn, or zero them, and document the choice. |
| R-006 | G | shDestripe.m:40-55; buildCondFun.m:116-135; readDDK.m:96 | Options are not validated: MinOrder 5.5 or NaN filters nothing; WindowLength 0 or −3 is accepted; NLat < Lmax+1 breaks the exact inverse quadrature (identity error 2.35); Nmax NaN keeps 0 blocks. | Silent no-op filters | Typos in options | `g2/sweep.m` | `mustBeInteger`, `mustBeNonnegative` and range checks. |
| R-007 | G | shReadGFC.m:318-341, 77-80 | icgem2.0 with `errors no` crashes with badsubscript, and the fid leaks on every parse error. `norm unnormalized` is accepted silently, returning C20 = −1.08e-3 as if normalised (factor √5). | Crash plus leaked handle; silent wrong normalisation | Spec-conformant but uncommon files | `probes_g3/R_icgemV2ErrorsNoLayout`, `R_shReadGFCClosesFileOnParseError`, `R_shReadGFCUnnormalizedIsNotSilent` | Add `onCleanup(@() fclose(fid))`, the layout fix of N-007, and refuse or convert non-normalised files. |
| R-008 | G | shAnalysisGrid.m:109, 226-227 | A non-integer ChunkSize is reported as `rankDeficient`. | Misleading error | ChunkSize 0.5 or 1.5 | `probes_g1/R_analysisNonIntegerChunkSizeMisreported` | `mustBeInteger`. |
| L-002 | T | testCorrectness.m:350-377, 340-348, 1655-1688 | Test tolerances are far wider than the claims: sum rule 1e-9 vs a 3e-11 claim (hides N-010); ring round trip AbsTol 1e-10 vs 8.7e-15 claimed and 5e-16 measured; FFT start-longitude 1e-10 vs 3e-13 claimed and 2e-15 measured. Clenshaw is tested only to nmax 60 (hides N-001); residRMS only on band-limited data (hides N-009). | Margins of 30× to 10⁵× | — | g1 probes | Tighten to about 3× the measured value; add the high-degree, out-of-band and near-pole cases. |
| L-003 | T | testPoleTideConvert; tools/dev/validate_poletide.py:15-16, 50-51 | The pins (AbsTol 1e-22) come from a Python transcription of the same wrong S21 formula, so they cannot detect N-002. | Regression only, not correctness | — | — | Pin from IERS eq. 6.22 and 6.24. |
| L-004 | T | testClimatologySigmaMonteCarlo (testCorrectness.m:646-666), testARCorrectInflatesSigmas (testRobustness.m:786-809), testClimatologyRecovery | Monte Carlo with 60 runs and a [0.6, 1.6] band (± 4–6 sd); trend-only AR checks; recovery tolerances 330×–650× the noise error. | Missed mutants: fitDeterministicModel dof −1 and the Kendall correction dropped (4/6 detected); class: mean-model sigma unit, plus/minus S and sigmaS, eval extra periods. | — | g4 and g6 probes | A Monte Carlo test with 4000 series in one call at ±3 sd over all six coefficients, with and without ARCorrect; S and sigmaS checks in the arithmetic tests. |
| L-005 | T | shGaussianWeights.m:41-49, shDestripe.m:52, 90 | No test pins the Gaussian weights against an independent oracle, and the MinOrder boundary and window variant are untested. | Detection 4/6 for each kernel (the −1/b term of W1 dropped and log2·(1+1e-6) both pass all 45 selected tests) | — | `probes_g2/claimGaussianWeights300kmTo60`, `destripeEqualsIndependentLeastSquares` | Pin W_n to the Bessel ratio I_{n+½}(b)/I_{½}(b); add a test at m = MinOrder and a windowed P3/W7 case. |
| L-006 | T | shEvalGFCT.m:95-99; icgemDate2Year.m:42; estimateDegree1 (RelTol 0.05) | Undetected faults: the asin C↔S swap, 2π·(1+1e-6), mins/60 → /100, rhoAve·(1+1e-6), and k1 dropped from 3/(1+k1). The estimateDegree1 tolerance has 3× margin over the measured 1.7 % although the help claims "exact recovery". | Detection 4/6, 5/6, 4/6 | — | g3 fault log | Add an asin S ≠ 0 case, a minutes ≠ 0 code, a semi-annual case, and a noise-free case at 1e-6. |
| L-007 | T | sensitivityKernel.m:123; slepianBasis.m:69; leakageCorrect help 159-161 vs testLeakageCorrectRecoversAKnownDisc | Undetected default changes (FarField 1/(n+2), NKeep +1); the test tolerance (0.02) is 20× the help's 1e-3 claim. | 5/6, 5/6 | — | g5 probes | Pin the defaults and tighten to about 1e-3. |
| L-008 | T | testCorrectness `testTvANSBlocksMatchFull`, `testVdkApplyCore`, `testCondFunIdentityAtInf` | Tolerances 1e3–1e6× the claims (1e-12 vs 1.8e-15; 1e-10 vs 3.5e-16; 1e-9 vs 1e-15). | — | — | g2 probes | Tighten to about 100× the measured values. |
| P-001 | B | shEvalGFCT.m:67 | `pcs([pcs.n]==n & [pcs.m]==m)` rebuilds two vectors of about 50k elements for every key, O(K·P). | **Measured 48× (N 60: 8.61 → 0.180 s), 109× (N 100: 34.6 → 0.318 s); bit-identical** (`isequal` at three epochs) | Any ICGEM 2.0 model | `verify/speed_baseline.json` | Hoist [pcs.n], [pcs.m], t0 and t1 out of the loop; choose the piece with unique + accumarray (g3 `evalGFCTvec.m`). |
| P-002 | N (rounding) | gridScaling.m and leakageDataDriven.m (applyChain) | Each epoch runs a full analysis plus synthesis, with legendreALF recomputed every call. | **Measured 8.9× (T 24: 0.718 → 0.081 s), 11.7× (T 60: 1.76 → 0.150 s)**; max \|dk\| 1.8e-15, same NaN pattern. leakageDataDriven same pattern (rel 9.1e-16), not timed. | Every call | `speed_baseline.json` | Route through leakageCorrect's per-order operator, built once (g5 `proto_speed.m`). |
| P-003 | N (rounding) | tvANSFilter.m:303-321 | Per-month loops for opApply and the posterior sigma. | **Measured 7.2× on the loops (0.278 → 0.039 s at Lmax 96, T 200)**; the loops are 67 % of the 0.417 s call, so about 2.4× overall is expected; relative difference 3.7e-16 (X) and 4.3e-16 (sigma) | Every tvANS run | `speed_baseline.json` | Batch per block over all months (g2 `speed.json`). |

### Low

There are 30 Low findings, listed by category with the largest effects first; the probes in this folder reproduce each one; the sweep logs stayed in the reviewers' scratch folders (not committed).

- **N (12).**
  - *N-026:* gravisRegionChain.m:211, oceanChain.m:193/279/300 integrate mass on 6371 km instead of the EWH radius R: −0.224 % in Gt on every Greenland, Antarctica and ocean trend (probe `N_g5_1`).
  - *N-027:* shGaussianWeights loses all relative accuracy before its guard fires (relative error > 1e-6 from n = 120 at 300 km, and from n = 20 at 2000 km). The absolute error is ≤ 2.5e-8 and no caller divides by W_n. The Bessel-ratio form is measured at ≤ 2e-12.
  - *N-028:* shDestripe `polyfit` on uncentred degrees is ill-conditioned for PolyOrder ≥ 6 (0.18 absolute at P8, n180); negligible at the default P3.
  - The rest:
    - leakageCorrect returns one Landweber step past the Morozov stopping iterate;
    - designFilter `gainRange` is computed from the symmetric part (7.3 % off);
    - the leakageDataDriven Rbar shortcut assumes a self-adjoint filter (DDK 2.5e-3);
    - gaussian ignores obj.R;
    - the readTN14 epoch is taken from the 4-decimal year (0.43 h);
    - writeGFC `%22.14e` gives a lossy round trip at 5e-15;
    - erodeMask uses 6371 km while evalMask uses 6378 km;
    - rotationExcitation dLOD uses 86164 s (source not checked; 0.27 %).
- **R (12).**
  - *R-009:* the shSeries arithmetic-mean epoch includes all-NaN months (a 15-day shift).
  - *R-010:* assertClean checks only isnan, so Inf passes climatology.
  - *R-011:* estimateVAR on NaN or a constant row gives a NaN model with only a MATLAB warning.
  - The rest are silent or misleading results for out-of-domain input:
    - neqCombine with a singular N;
    - icgemDate2Year day 32 or minute 60;
    - resolutionMap at latitude 100°;
    - sensitivityKernel with Alpha = Inf;
    - taylorDiagram negative correlations drawn off-axis;
    - effectiveCorr on a constant series;
    - shSynthesisGradientTensor without latitude banding (about 21 GB at nmax 2190, derived);
    - readSINEX with a 4-digit-year epoch;
    - normalFieldCS with f = 0.
- **L (3).**
  - *L-009:* mcPropagate `Seed=` reseeds the global RNG and does not restore it.
  - *L-010:* the RTS-versus-batch test tolerance is 1e-9·max against a measured 6e-16, and it does not check sigmas.
  - *L-011:* `rng(17)` at testCorrectness.m:2043 is not restored.
- **P (3).**
  - *P-004:* the shSynthesis parity variant measured 1.3× (L 96), 1.65× (L 180) and 1.77× (L 360), not bitwise (4.9e-16).
  - *P-005:* rank and cond computed from one svd in the shAnalysisGrid first call (expected; that call measured 0.06, 0.11 and 0.58 s against cached 0.007, 0.027 and 0.19 s).
  - *P-006:* the Woodbury update for the neq Kalman step measured 1.4× at P 437 and 1.0× at P 957 (no real gain).

## 5. Suspected findings (not settled)

| ID | Where | Suspicion | Probe that settles it | Why not run |
|---|---|---|---|---|
| S-001 | shDestripe help 17-28 | "Single polynomial = original Swenson & Wahr"; "WindowLength 6 = P3M6" (in Chen 2007, M6 is the start order) | Read S&W 2006 and Chen 2007 | Paywalled |
| S-002 | resolutionMap.m:131-136 | The kernel is formed in Stokes space; for degree-mixing filters the EWH kernel D·W·D⁻¹ differs | Compare with the EWH-transformed kernel for a tvANS op | Time |
| S-003 | fitDeterministicModel AR(1) lag across the 2017–18 gap | Months either side of the gap are treated as adjacent | Gapped series, coefSigma with and without a time-aware lag | Not run |
| S-004 | shSeries TN-14 epoch matching | TN-14 spans differ by about 0.5 d from the GSM file spans | `replaceC20` on real TN-14 plus GSM names | Not run |
| S-005 | readMascon | Longitudes are not sorted after mod(…, 360) | Synthetic nc with lon −179:2:179 | Time |
| S-006 | hydroExtremeIndex.m:215-216 | Running maximum vs full-record maximum (Reager & Famiglietti) | Read the paper | Paywalled; the code documents the choice |
| S-007 | Test-order dependence | 5 tests failed when run as a subset from a copied tree (testLeakageCorrectStopsOnTheDiscrepancyPrinciple, testEstimateDegree1RecoversAKnownGeocentre, and three testContract guards); all pass in the full suite | Run each alone, then after `rng shuffle` | Cause not isolated |

## 6. Accuracy table (selection; every row has a probe)

| Claim | Where | Claimed | Test (tolerance) | Measured | Verdict |
|---|---|---|---|---|---|
| ALF sum rule at n 2190, 89.99° | legendreALF help | 3e-11 | 1e-9 | 2.57e-10 | **refuted** |
| ALF vs mpmath at mid latitudes | legendreALF | machine precision, moderate n | — | ≤ 1.6 eps (n ≤ 60); 2.6e-13 (2190, 45°) | confirmed |
| Clenshaw ≈ direct | synthesisPoints | tens of eps | 5e-14 at nmax ≤ 60 | ≤ 1.6e-14, then NaN from nmax about 1500 | **refuted at high degree** |
| Ring analysis exact | shAnalysisGrid | 8.7e-15 | 1e-10 | 5.0e-16 relative (L 180) | confirmed; test loose |
| FFT = direct; banded = monolithic | shSynthesis | 3e-13; bitwise | 1e-10 | 2.0e-15; bitwise | confirmed |
| Gauss-Legendre exactness | gaussLegendre | exact to 2N−1 | indirect | ≤ 12 eps (N up to 1000) | confirmed |
| WGS84 normal field | normalFieldCS | 12 digits | 1e-12 | J2 3.6e-13 … C80 4.9e-12 | confirmed |
| Gradient tensor trace | shSynthesisGradientTensor | 7e-16 | yes | 1.75e-15 (L 120) | confirmed |
| Gaussian weights | shGaussianWeights | 2.4e-14 (n ≤ 60, 300 km) | none against an oracle | 6.05e-15 | confirmed, untested |
| DDK = block products | applyDDK | exact | 1e-24 | bitwise over all 193 n96 blocks | confirmed |
| tvANS Wiener / posterior sigma | tvANSFilter | 1.8e-15 / 3.5e-16 | 1e-12 / 1e-10 | 7.4e-17 / 1.0e-15 | confirmed; tests loose |
| Ocean pole tide | poleTideConvert | IERS 2010 | 1e-22 (self-pinned) | S21 off by 5.4 % of ΔS21 | **refuted** |
| ICGEM 2.0 support | shEvalGFCT | spec | 1e-12 | formal layout exact; other layouts wrong | **partly refuted** |
| Decimal-year dates | icgemDate2Year | exact | 1e-12 (only .1200) | days exact; 0.76 % of hhmm codes +2400 s | **partly refuted** |
| writeGrid/readGrid time | cfTimeToYears | inverse | yes | 0 s at Feb 29, Dec 31, 2100 | confirmed |
| Kalman+RTS = joint LS, p = 1 | kalmanFilter | machine precision | 1e-9·max | 6.3e-16 states, 1.6e-15 sigmas | confirmed |
| Same identity for p > 1 | kalmanFilter | identical | none | 0.041 σ | **refuted** |
| Kalman QC ~ χ²(P) | kalmanFilter | — | — | exceedance 0.0512 for 0.05 | confirmed |
| neqCombine fixed = stacked GLS; VCE | neqCombine | exact | yes | 1e-12; 1.013 / 4.004 | confirmed |
| χ² quantile k ≤ 10 | chi2Quantile | 3.5 % | none | 7.1 % (α 1e-4) | **refuted** |
| Monte Carlo sigma | mcPropagate | about 3 % | none | 3.04× for a C20 functional | **refuted** |
| White-noise fit sigmas | fitDeterministicModel | 0.99–1.02 | [0.6, 1.6] with 60 runs | 0.991–1.015 | confirmed; test loose |
| AR trend sigma | fitDeterministicModel | 1.028 | ratio only | 1.0286 | confirmed |
| AR seasonal sigmas | fitDeterministicModel | (all coefSigma) | none | 0.75 / 0.49 | **refuted** |
| Three-cornered hat | threeCorneredHat | 1 % | — | 0.993–1.005 | confirmed |
| errorMap = a'Ma | errorMap | — | — | 4.4e-16; Monte Carlo 0.985–1.016 | confirmed |
| Disc recovered | leakageCorrect | 1e-3 | 0.02 | mean −2.4e-4, pointwise 5.2e-3 | confirmed (mean); test 20× loose |
| Sensitivity kernel gain | sensitivityKernel | 1 | 1e-10 | KKT oracle 5.6e-16 | confirmed |
| Shannon number exact | slepianBasis | exact | invariants | −7.5 % at the default | **misleading** |
| Cap area | basinKernel | 18 % / 5 % | 0.08 | −17.8 % / +4.6 % | confirmed |
| Neff false-positive rate | effectiveCorr | about 6 % | Neff < T/2 | 5.70 % | confirmed |
| Arithmetic refuses differing constants | classes | refuse | yes | GM 7.5e-10 accepted; series ops unchecked; tide system unchecked | **refuted** |
| Climatology eval + residual = series | shClimatology | exact | 1e-6 | 0 | confirmed |
| Model-mean window integral | shSeries.mean | exact | 1e-9 | 3.1e-14 | confirmed |
| Greenland −225.7 vs −231.1 Gt/yr | greenlandChain | 2.4 % | realdata only | contains −0.22 % from N-026 | not probed |
| Required accuracy | — | **not stated** | — | — | open question Q1 |

## 7. End-to-end result (closed loop, g5)

**Setup.**
- Truth: a uniform 1 m EWH spherical cap of 6° radius at (50° N, 20° E).
- Oracle: closed-form cap coefficients, giving 1400.22 Gt.
- Processing: nmax 60 on a 1° grid, as a user would run it.

| Stage | Basin mean (m) | Mass vs truth |
|---|---|---|
| Truncation at nmax 60 (oracle coefficients) | 0.909 | −9.24 % |
| Toolbox analysis of a 0.5° grid | 0.914 | −8.79 % |
| + Gaussian 300 km, uncorrected | 0.702 | −29.9 % |
| leakageCorrect, exact mask | 1.0012 | **−0.040 %** |
| gridScaling from the true pattern | 1.0001 | −0.149 % |

**Attribution.** The filter dominates the raw error and leakage correction removes it to about 0.1 %. The remaining systematic part is the area radius: with the chains' 6371 km the result is −0.263 %, i.e. −0.22 points from N-026. The 1° mask area is 0.998 of the exact cap. Per-function probes cannot see this hand-over; the closed loop does.

## 8. Robustness

Pairs swept per group:

| Group | Pairs swept | Not fine |
|---|---|---|
| g1 | 124 | 26 |
| g2 | 92 | 24 |
| g3 | 48 | 20 |
| g4 | 78 | 30 |
| g5 | 84 | 17 |
| g6 | 74 | about 18 |

That is about 500 function-input pairs, of which about 135 were not "correct result" or "clear identified error". The silent wrong results are N-003, N-012, N-017, N-018, R-001 to R-007 and their Low relatives. A dominant pattern: **NaN enters through `median`, `mean` or `max(NaN, 0)` and comes out as 0, eps or a NaN field**, in ten places across four groups. One shared rule ("refuse non-finite input with an identifier, unless the function documents gap handling") would close most of them. The full cell lists stayed in the reviewers' scratch logs (not committed); each silent result above has a probe here.

## 9. Reproducibility

**Same call twice:** bitwise identical for every main output of every group.

**`maxNumCompThreads(1)` vs 16:**

| Result | Outputs |
|---|---|
| Bitwise identical | legendreALF, shSynthesis, synthesisPoints, applyDDK, shDestripe, shGaussianWeights, kalman neq, neqCombine, sensitivityKernel, basinKernel, oceanRMS |
| Within 1e-15 relative | tvANS, kalman+RTS, estimateVAR, fitDeterministicModel, leakageCorrect, gridScaling, hydroExtremeIndex, class climatology and mean |
| Larger | slepianBasis 5e-14 (up to sign); removeAlias 2.1e-14; estimateDegree1 1.8e-14; shAnalysisGrid 1.3e-21 absolute |

No difference approaches a claim.

**Persistent caches:**
- The shAnalysisGrid and legendreCached keys cover every input (a key-collision probe misses correctly).
- One hidden-state finding: L-009 (mcPropagate reseeds the global RNG).

**Machines:** a second machine was not run.

## 10. Speed measurements

Quiet machine, median of 7 runs after a warm-up, spread = (max − min)/median. The data are in `speed_baseline.json`.

| Call | Size | Median | Spread | Notes |
|---|---|---|---|---|
| shSynthesis direct | L 96 / 180 / 360 (192×384 … 720×1440) | 0.0146 / 0.0782 / 0.492 s | ≤ 0.14 | empirical order L^2.66 (direct cost is nlat·L² ∝ L³) |
| legendreALF | L 96 / 180 / 360 | 0.0072 / 0.0361 / 0.206 s | ≤ 0.11 | L^2.54 |
| shAnalysisGrid, first call | L 60 / 96 / 180 | 0.062 / 0.114 / 0.578 s | ≤ 0.14 | rank + cond ≈ 40 % (g1 profile) |
| shAnalysisGrid, cached | L 60 / 96 / 180 | 0.0073 / 0.0266 / 0.190 s | 1.8 / 0.5 / 0.14 | |
| synthesisPoints, 90 points | L 60 / 96 / 180 | 0.0020 / 0.0028 / 0.0069 s | 3.6 / 2.0 / 0.8 | too fast for stable timing |
| tvANSFilter | Lmax 60 T 180 / Lmax 96 T 200 | 0.203 / 0.417 s | ≤ 0.14 | loops 67 % |
| gridScaling | 1°, nmax 89, T 24 / 60 | 0.718 / 1.76 s | 0.03 | linear in T (exponent 0.98) |
| shEvalGFCT, EIGEN-6S4 (v2) | N 60 / 100 / 150 | 8.61 / 34.6 / 34.9 s | ≤ 0.01 | N 100 and N 150 have the same work: no variable terms above degree 100 in this model |

The proposals (P-001 to P-006) are in §4. There is no earlier baseline file to compare with; this file is the first.

## 11. Test assessment

**Fault injection.** One mutation at a time in the reviewers' copies, restored afterwards; both copies diff clean against the clone. Tests were selected by procedures that name the kernel or a caller one level up.

| Kernel | Score | Undetected |
|---|---|---|
| legendreALF | 6/6 | — |
| shSynthesis | 6/6 | — |
| shAnalysisGrid | 6/6 | 3 mutants caught by one test only, one of them a self-captured regression |
| kernelFactors | 6/6 | — |
| applyDDK | 5/5 | — |
| tvANSFilter | 6/6 | — |
| poleTideConvert | 6/6 | caught only against self-pinned values (L-003) |
| kalmanFilter | 6/6 | — |
| rtsSmoother | 6/6 | — |
| estimateVAR | 6/6 | — |
| leakageCorrect | 6/6 | — |
| icgemDate2Year | 5/6 | mins/60 → /100 |
| sensitivityKernel | 5/6 | FarField default |
| slepianBasis | 5/6 | NKeep default |
| shClimatology eval | 5/6 | extra-period unit |
| shSeries.mean model | 5/6 | sigma unit |
| shSeries.removeAlias | 6/6 | — |
| shGaussianWeights | 4/6 | −1/b dropped; log2·(1+1e-6) |
| shDestripe | 4/6 | MinOrder+1; window scale |
| shEvalGFCT | 4/6 | asin C↔S; 2π·(1+1e-6) |
| estimateDegree1 | 4/6 | rhoAve; k1 term |
| fitDeterministicModel | 4/6 | dof − 1; Kendall correction |
| shCoefficients arithmetic | 4/6 | S and sigmaS of plus/minus |
| **gridScaling** | **2/6** | (L-001) |

Overall 122 of 143 applied mutations were detected. **The pattern: values are well tested, sigma paths are not.** 4 of the 21 misses are on uncertainty outputs. Of the sigma defects this review found (N-005, N-006, N-008, N-014, N-016), no test catches any.

**Oracles.** Most tests use analytic or invariant oracles. Self-generated pins:
- testPoleTideConvert, whose Python oracle transcribes the code (L-003);
- testShAnalysisGridIsItsCapturedSelf;
- the chain "captured self" tests.

These are regression checks, not evidence of correctness.

**Tolerances.** See L-002, L-004, L-007, L-008 and L-010: margins of 30× to 10⁶× over the claims.

**Coverage gaps.** oceanChain at 17 % and gravisRegionChain at 53 % are the lowest numerical files; shDestripe is at 68 %.

## 12. Apply order

**T (tests first):**
1. Pin the current behaviour and the corrected oracles: L-003 (pole tide from IERS), L-001 (gridScaling regression), L-002, L-004, L-005, L-006, L-007, L-008.
2. Copy the defect probes into the suite as expected-fail tests, then flip them with each fix.

**G (guards, no numbers change for valid input):**
1. N-003 tide system and N-012/N-013 GM/R checks (these are I-adjacent: new refusals).
2. R-004, R-001, R-003 (the NaN rule), R-005, R-007, R-002, R-006, R-008, N-017, N-018.

**B:** N-004 mcPropagate variance; P-001 shEvalGFCT search (bit-identical, measured).

**N (results change):**
1. N-001 Clenshaw scaling.
2. N-002 pole tide S21.
3. N-007 ICGEM layouts.
4. N-008 combineCenters single-centre months.
5. N-005 and N-006 fitDeterministicModel sigmas.
6. N-009 residRMS.
7. N-011 chi2Quantile.
8. N-019 VAR(p) start.
9. N-014, N-015, N-016 class sigmas and order.
10. N-020 to N-024.
11. N-026 area radius.
12. P-002, P-003 (rounding-level changes; decide).

**I:** N-010 and N-025 (claims and help); N-023 NoiseSigma; R-005 if DDK truncation becomes an error; N-003 tide system on shSeries.

## 13. Withdrawn during verification

- **estimateVAR's mixed /T and /(T−h) normalisation:** suspected loss of guaranteed stability. Refuted: 0 % unstable estimates in 8000 draws over four configurations.
- **twsChain polar or duplicate box rows:** refuted for all 132 shipped basins.
- **g6 robustness cells:** 4 of 74 were artefacts of the probe script; excluded.
- **P-g4-1 (Woodbury neq update):** measured 1.4× at P 437 and none at P 957. Kept only as Low P-006.
- **P-g4-2 (`(K.*r')*K'`):** bit-identical but at most 1.3× on about 6 % of the call. Not a finding.
- **Tolerance change in one probe:** g5's `C_g5_oceanRMSErosionAndWeights` was loosened from 1e-15 to 1e-13 after its first run. The oracle is exact (2.5) and the sum has about 3e4 terms (worst-case rounding about 6.7e-12), so 1e-13 is still tighter than the a-priori bound. Recorded, not a finding.

## 14. Checks run

| Check | Status |
|---|---|
| Baseline suite | run, unchanged, on a clone |
| Coverage (Cobertura, all 157 files) | run |
| `checkcode -cyc` | run, all files (max cyc in riskmap.md) |
| Risk-pattern pre-pass (16 pattern classes) | run (`prepass.tsv`) |
| Literal constants list | run (`literals.tsv`, 328 literals) |
| Call graph | run as reach counts |
| Reading | 123 files in full |
| Probes | 138 methods across six files; **rerun by the coordinator in a fresh session: 82 pass, 56 fail, exactly the defect probes reported** |
| Robustness sweeps | run in all groups |
| Fault injection | 24 kernels, 143 mutations |
| Monte Carlo uncertainty checks | run for mcPropagate, errorMap, Kalman smoother sigmas, fitDeterministicModel, threeCorneredHat, neqCombine VCE and effectiveCorr |
| End-to-end closed loop | run |
| Thread comparison | run |
| Speed | profiles per group, plus quiet-machine timings (`speed_baseline.json`) |
| Higher-precision oracles | mpmath at 60 digits (ALF, normal field, Gaussian weights via the Bessel ratio), complex step (ALF derivatives), gammaincinv (χ²), IERS and ICGEM texts |
| Second machine | not run |
| Independent refutation agents (Deep only) | not run |

## 15. Not reviewed and open questions

**Not reviewed:**
- The 34 plumbing files: download, http, data folders, plotting, frame writers.
- Deep-only steps: fault injection beyond the top kernels, sweeps of non-public functions, independent refutation.
- regional* robustness, kalmanChain, bridgeGaps, backgroundErrorCov and neqClimatology robustness (read but not swept).
- twsChain basin averaging (not fault-injected: its only guard is a realdata anchor).
- The source equations of Swenson & Wahr, Holmes & Featherstone, Horvath, Kurtenbach, Kvas, Woehnke and Simons (source not checked).

**Open questions:**
- **Q1, required accuracy.** None is stated for any output. Which outputs have one (e.g. basin mass to 1 %? geoid to 1 mm?)? Several Low findings (N-026, N-027) change rank depending on the answer.
- **Q2, N-024.** Is [a, b] in Horvath 2018 eq. 2 the degree RMS or the per-coefficient sigma? This decides which side of signalVarianceKaula/vdkApply is wrong.
- **Q3, epoch convention.** Is "mid-month decimal year" a toolbox-wide requirement? If yes, hydroExtremeIndex (N-021) should refuse month-start epochs; if no, it needs a calendar-aware month.
- **Q4, DDK above the filter's Lmax (R-005).** Zero, refuse or pass through?
- **Q5, the rotationExcitation LOD scale (86164 s vs 86400 s).** It needs the IERS ch. 8 text.

## 16. Outside this review (candidates for the readability review)

- legendreALF.m:31 uses `lat(:)'`, a conjugate transpose (`.'` intended).
- testScience.m:67 labels k′₁ = 0 as the CM frame; per Blewitt 2003 that is CE.
- kernelFactors.m:47-48 has a garbled help line.
- shDegreeRMS.m:122-123 and shGaussianWeights.m:28-31 have their Outputs block below the authorship line.
- spatialStats.m:177: `nUsed` counts zero-weight pole points.
- geodetic2geocentric.m:112 and geocentric2geodetic.m:82 require Flattening > 0 while other functions allow 0.
- shFanFilter takes R in metres; shGaussianWeights takes km.
- readDDK is case-insensitive for "ddk3"; filterSpec is case-sensitive.
- vdkApply.m:243: a 1×2 sigM is ambiguous when P = 2.
- shDestripe.m:27 says "The value is not validated".
- kalmanFilter.m:63 calls Wilson-Hilferty "essentially exact" against chi2Quantile's own note.
- eofAnalysis: "unit-variance pcs" holds only with Center = true.
- threeCorneredHat help: `pairVar` size.
- mcPropagate evaluates fun(g) three times.
- shCoefficients.m:392-397 (applyTN14 help) lists ReplaceC30 twice; :454-458 has a duplicated Outputs block.
- shClimatology.m:318-325: broken indentation in the fromCoef help; disp does not list the extra Periods.
- shSeries applyTN14 and addDegree1 drop the series history.
- poleTideConvert has a single OceanCoef for the C and S terms, and calls its oracle "Python-validated".
- shReadGFC help still describes the annual-only periodic convention.
- estimateDegree1 claims "exact recovery".
- parseGraceFilename does not state the mid-day epochStart/epochStop semantics.
- shCoefficients.toGrid defaults LatType "geodetic" while the chains synthesise geocentric.
- standardChain.m:156: unused `say`.
- greenlandChain: −225.7 vs −225.6 in the same help.
- twsChain: an unbacked "1 ms per epoch" claim.
- compareSeries and taylorDiagram: doubled defaults in the help.

---

**Deliverables, in `tools/dev/numerics_review/`:**
- `REPORT_9.3.1.md` (this report);
- `probes_g1.m` … `probes_g6.m` (138 methods), the oracle CSVs, and `runProbes.m`. Run `runProbes(<repo root>)`; the g2 DDK probes read `E:\DATAPOOL\GravityField\DDK`;
- `speed_baseline.json`;
- `riskmap.md`.

The probes are six class files rather than one, because each group's helpers and fixtures differ. A defect probe fails on 8909131b and passes once its defect is fixed. It moves into `tests/` with that fix, not before.

Reviewed by Claude Opus 5.5 (Anthropic) with six parallel reviewers; coordinator verification on MATTHIASPC, R2026a.
