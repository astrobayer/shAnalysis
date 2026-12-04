# WP20 notes for the coordinator (CHANGELOG text and test record)

Not for the release: the coordinator folds the text below into CHANGELOG.md
under the version heading it chooses, and drops this file.

## CHANGELOG text

A PATCH release (WP20, approved 2026-12-04): non-finite input is refused
with an identifier unless the function documents how it handles gaps, and
invalid options are refused. Each new refusal stops a call that returned a
silent NaN, 0 or eps, or a misleading error. Findings R-001 to R-006,
R-008, R-010, R-011, N-012, N-013, N-017 and N-018 (CLAUDE.md 4.5). On
valid input every changed function is bitwise unchanged (34 outputs of 21
functions compared with `isequaln` against 10.1.1).

### Fixed
- The NaN rule (R-003, R-011). `signalVarianceKaula`, `vceRescale`,
  `threeCorneredHat`, `estimateVAR`, `buildNoiseCov` (Mode `empirical`)
  and `eofSeparate` refuse NaN or Inf input (`notFinite`); none of them
  documents gap handling. Before, one NaN epoch made its calendar month's
  [a, b] NaN (and the fallback median of the absent months), a NaN epoch
  was binned as January, a NaN month got VCE scale eps (near-infinite
  weight), an all-NaN series got sigma 0 from the three-cornered hat, a
  NaN gave a NaN VAR model with only MATLAB's singular-matrix warning, a
  NaN block of the noise covariance came back silently (all NaN: the
  misleading `allZeroVariance`), and `eofSeparate` kept no mode with
  rmsNoise NaN. `eofSeparate` also requires finite weights.
- `estimateVAR` refuses a state with zero variance in Sigma(0) after
  Shrink, Sigma0Add and CondFun (`zeroVariance`): an all-zero row of X
  made the Yule-Walker solve singular and the model NaN. Shrink > 0 still
  takes such a row. A constant non-zero row was already caught by the
  `unstable` warning (spectral radius 1).
- `buildNoiseCov` refuses fewer than 2 epochs (`tooFewEpochs`): with one
  epoch `cov` took the coefficients as samples and filled the block with
  their variance.
- `mcPropagate`: an entry the functional returns as NaN or Inf has a NaN
  sigma, not 0 (`max(NaN, 0)` = 0); the other entries are unchanged,
  bitwise. This is propagated, not refused: the functional's output is
  not input data, and a partial NaN (e.g. east deformation at a pole)
  keeps the call useful.
- `ts.mean(Estimator = "model")` with as many epochs as parameters
  returns NaN sigmas, not 0 (N-017).
- `ts.trendBreaks` runs the shared stack check (a NaN coefficient gave
  F = 0, p = 1, "no break"), refuses a non-finite epoch (`noEpoch`) and a
  model without residual degrees of freedom (`tooFewEpochs`: with
  d2 = 0, p = 0 everywhere, "break") (N-017).
- `ts.removeGIA` refuses a non-finite epoch (`noEpoch`): T0 =
  mean(epochs) was NaN, so one NaN epoch turned all epochs NaN (N-018).
- The shared stack check (`shSeries:stack:nanInSeries`) refuses Inf as
  well as NaN (R-010): an Inf passed `climatology` and came back as NaN
  components.
- `kalmanFilter` refuses an R with a NaN or Inf entry or a negative
  variance (`badR`) and a non-finite l, N or b (`notFinite`) (R-004): a
  negative variance gave a filtered variance of 9 above a prior of 1.33,
  and NaN or Inf spread through every later epoch.
- `shSynthesisDeformation` and `seaLevelFingerprint` refuse 1+kn = 0 or a
  non-finite 1+kn at a degree they use (`badLoveNumbers`, each its own
  identifier; R-001): CM-frame Love numbers (k1 = -1) gave a 100 % NaN
  field. `shSynthesisDeformation` checks degrees >= Nmin only, since the
  lower ones are zeroed, so k1 = -1 with Nmin = 2 still runs.
- `legendreALF` computes in double whatever the class of the latitude
  (R-002): a single latitude overflowed `1e280 * u` (110 of 242 entries
  Inf or NaN at nmax 10). A double input is bitwise unchanged.
- Options are validated (R-006, R-008): `shDestripe` MinOrder and
  PolyOrder non-negative integers, WindowLength a positive integer
  (MinOrder 5.5 or NaN filtered nothing, WindowLength 0 or -3 was
  accepted); `readDDK` Nmax a non-negative integer (NaN kept no block);
  `shAnalysisGrid` ChunkSize a positive integer (0.5 was reported as
  `rankDeficient`); `buildCondFun` refuses NLat < Lmax+1 or NLon <
  2*Lmax+1 (`badGrid`; NLat < Lmax+1 broke the exact inverse quadrature,
  identity error 2.35).
- `readDDK` refuses an ASCII block header with n1 > n2 or non-integer
  entries (`badLine`), and a DDK name outside DDK1..DDK8 that is not a
  file (`badSource`; "DDK9" raised `fileNotFound`).
- Series minus (a field or a series) compares GM and R with
  shCoefficients' rule (`shSeries:minus:constantsMismatch`; N-012): ITSG
  minus an EIGEN model (R 6378136.3 against 6378136.46) moved C20 by
  -2.4e-11, 25 % of a monthly C20, 5.3 mm EWH. The message names the
  conversion (`toReference`).
- `ts.restore`, `ts.removeGIA` and `clim.removeGIA` convert the product
  they add or remove - a GAX series, a GIA rate field and its Sigma - to
  the series' GM and R before combining, exactly as `toReference` does
  (`shLowLevel.rescaleGMR`), and record it in the history ("GAD rescaled
  from GM=..., R=... to ..."; N-012, option 1 as ruled 2026-12-04). They
  combined mismatched constants unconverted before. CSR RL06.3 GSM
  (3.986004415e14 / 6378136.3) restoring CSR's own GAC/GAD
  (3.986004418e14 / 6378136.6) now converts the GAD by 2.4e-8 relative
  (1.1e-17 absolute); the GravIS ICE-6G_D GIA rate (R 6378136.46) is
  converted the same way on an R 6378136.3 series. Equal constants take
  the old path, bitwise.
- The GM tolerance of shCoefficients' arithmetic and of the shSeries
  constructor is 1e-12 relative, was 1e-9 (N-013): 3.986004415e14
  against 3.986004418e14 (7.5e-10) passed, and its exact rescale moves C00
  by 7.5e-10, 4.8 mm of geoid. R stays at 1e-9. Measured on the data
  pool: every series folder carries a single GM/R pair, so no real
  combination is refused by the new tolerance.

### Changed
- `applyDDK`, `g.applyDDK` and `ts.applyDDK` set degrees (and so orders)
  above the filter's nmax to zero, as the reference filterSH does (R-005,
  Q4 decided "zero them"). They passed through unfiltered. Measured: the
  released DDK1..DDK8 (Lmax 120) on a real n96 CSR month, and
  `readDDK("DDK3", Nmax = 96)`, are bitwise unchanged; only a field of
  higher degree than the filter changes.
- GFZ RL06, GFZ RL06.3 and JPL RL06.3 GSM restore all four of their GAX
  products bitwise as before (equal constants).
- Help text: `ts.applyDDK` said the sigma stacks become NaN; they are
  dropped ([]), as the code does.

### Tests
- testContract (16 added), block `% ---- WP20 (numerics review 9.3.1) ----`:
  testSignalVarianceKaulaNotFiniteID, testVceRescaleNotFiniteID,
  testThreeCorneredHatNotFiniteID, testEstimateVARNotFiniteAndZeroVarianceIDs,
  testBuildNoiseCovNotFiniteAndTooFewEpochsIDs, testEofSeparateNotFiniteID,
  testTrendBreaksNonFiniteAndNoDofIDs, testRemoveGIANoEpochID,
  testStackCheckRefusesInf (20a); testKalmanFilterBadRAndNotFiniteIDs,
  testDeformationAndFingerprintBadLoveNumbersIDs,
  testShDestripeOptionValidation, testBuildCondFunBadGridID,
  testReadDDKOptionAndHeaderValidation (20b);
  testSeriesMinusConstantsMismatchID, testGMToleranceIsOnePartIn1e12
  (20c).
- testCorrectness (7 added), block `% ---- WP20 (numerics review 9.3.1) ----`:
  testMcPropagateNonFiniteEntryGivesNaNSigma,
  testMeanModelSigmaIsNaNWithoutDof (20a);
  testLegendreALFSingleLatitudeIsCastToDouble,
  testAnalysisChunkSizeMustBeInteger (20b);
  testRestoreRescalesToSeriesConstants,
  testRemoveGIARescalesToSeriesConstants (20c);
  testApplyDDKZeroesDegreesAboveFilterNmax (20d).
- testRobustness (1 added, 1 changed), block `% ---- WP20 ... ----`:
  testRestoreCSRGADRealData (20c, realdata tier: added to
  tests/shxTestTier.m); testDDKRoundTripAndIdentity pinned the
  pass-through above the filter's nmax and now pins the zeros (20d).
- Counts: 553 + 24 = 577 runs (tools/tests/test_count_tests.py).
- Each new test fails on 10.1.1 (d20e1209) and passes here; so does the
  changed one.
