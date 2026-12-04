# WP16 notes for the CHANGELOG (coordinator copies; not CHANGELOG.md)

Tests only: no toolbox file changes, no numbers change. From the
numerics review of 9.3.1 (L-001, L-002, L-004 to L-008, L-010).

### Tests
- `gridScaling` is checked against an independent per-pixel regression
  (L-001): `testCorrectness/testGridScalingIsThePerPixelRegression`,
  moved from `probes_g5/L_g5_gridScalingIsThePerPixelRegression`.
- Tolerances tightened to about 3x the value measured on R2026a (L-002,
  L-007, L-008, L-010); each test names the measured value and the claim:
  - `testScaledLegendreSumRule`: 1e-9 for every latitude -> 1e-14 (0 deg),
    6e-13 (45 deg), 1.5e-11 (89 deg), measured 2.7e-15, 1.8e-13 and
    5.0e-12. 89.99 deg stays at 1e-9: its 2.57e-10 refutes the help's
    3e-11 claim (N-010, WP21).
  - `testAnalysisRingRoundTrip`: 1e-10 -> 1.2e-14 (C, S) and 3.2e-14
    (residRMS); measured 3.7e-15 and 1.0e-14.
  - `testFFTSynthesisNonZeroStartLon`: 1e-10 -> 5e-15 relative; measured
    1.7e-15.
  - `testTvANSBlocksMatchFull`: 1e-12 / 1e-10 -> 2.1e-16 / 6.5e-15
    relative; measured 6.9e-17 / 2.1e-15.
  - `testVdkApplyCore`: 1e-8 / 1e-10 / 1e-9 -> 8e-15 / 7e-16 / 1.2e-14;
    measured 2.7e-15 / 2.2e-16 / 4.0e-15.
  - `testCondFunIdentityAtInf`: 1e-10 -> 1.4e-14 relative; measured
    4.6e-15.
  - `testLeakageCorrectRecoversAKnownDisc`: the disc mean 0.02 -> 1e-3,
    the help's claim; measured -2.4e-4.
  - `testKalmanRTSEqualsBatchAdjustment`: states 1e-9 -> 1e-12 relative,
    and the smoothed sigmas are now checked against the batch posterior,
    also at 1e-12; measured 5.4e-16 and 3.7e-16.
- Sigma paths (L-004):
  - `testArithmeticAndSigmaRSS` also checks S and sigmaS of plus and minus.
  - `testClimatologyWhiteNoiseSigmasMonteCarlo`: 3969 white-noise series
    in one climatology call, all six coefficients, the scatter and the
    claimed variance each against sigma^2 inv(A'A) at +-3 sampling sd.
  - `testFitDeterministicModelARCorrectTrendMonteCarlo`: 4000 AR(1)
    series in one call; the trend scatter / claimed sigma against the
    documented 1.028 at +-3 sd, and `ar1` against the Kendall-corrected
    lag-1 autocorrelation. The seasonal ARCorrect sigmas are left to WP18
    (N-005).
  - `testSeriesMeanModelSigmaMonteCarlo`: `mean(Estimator="model")` over a
    6.48-year window, 3969 series, against sigma^2 u inv(A'A) u'.
  - `testClimatologyEvalWithExtraPeriods`: `clim.eval` between epochs with
    two extra periods, against the generating model.
- Kernels pinned to independent oracles (L-005, L-006):
  - `testGaussianWeightsAgainstTheBesselRatio`: W_n = I_{n+1/2}(b) /
    I_{1/2}(b) for n <= 60 at 300 km, at the help's 2.4e-14 (measured
    3.1e-15; besseli agrees with the review's mpmath table to 8.6e-15).
  - `testShDestripeAgainstAnIndependentLeastSquaresFit`: MinOrder 10 and
    the windowed P3/W7 variant against a centred-Vandermonde fit.
  - `testShEvalGFCTAsinSineAndSemiannual`: asin with S ~= 0, annual and
    semi-annual terms, against the ICGEM formula.
  - `testIcgemDate2YearMinutesWithinAnHour`: hhmm codes with minutes ~= 0
    against datetime arithmetic (full hours are N-020, WP19).
  - `testEstimateDegree1NoiseFreeIsExact`: a noise-free case at 1e-12
    relative (measured 1.2e-15).

### Test methods added
- testCorrectness: +10 (1 in 16a, 4 in 16d, 5 in 16e); 245 -> 255 methods,
  501 -> 511 in all (count_tests). testContract,
  testRobustness, testScience, testPerformance: +0.
- Edited without adding a method: testCorrectness's
  testScaledLegendreSumRule, testAnalysisRingRoundTrip,
  testFFTSynthesisNonZeroStartLon, testTvANSBlocksMatchFull,
  testVdkApplyCore, testCondFunIdentityAtInf,
  testLeakageCorrectRecoversAKnownDisc,
  testKalmanRTSEqualsBatchAdjustment (16b) and
  testArithmeticAndSigmaRSS (16d).
