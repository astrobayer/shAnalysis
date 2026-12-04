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
- Series minus (a field or a series), `ts.restore`, `ts.removeGIA` and
  `clim.removeGIA` compare GM and R with shCoefficients' rule
  (`constantsMismatch`, one identifier per method; N-012): ITSG minus an
  EIGEN model (R 6378136.3 against 6378136.46) moved C20 by -2.4e-11, 25 %
  of a monthly C20, 5.3 mm EWH. The message names the conversion
  (`toReference`; for a series, epoch by epoch).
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
- **A real combination that ran before is refused:** CSR RL06.3 GSM
  (GM 3.986004415e14, R 6378136.3) `restore` of CSR's own GAC or GAD
  (3.986004418e14, 6378136.6) raises `shSeries:restore:constantsMismatch`
  (R differs by 4.7e-8, beyond R's 1e-9 as well). `shCoefficients` plus
  already refused the same pair. The conversion
  `shSeries(arrayfun(@(k) gad.at(k).toReference(GM = ts.GM, R = ts.R),
  1:gad.nEpochs))` changes the GAD coefficients by 2.4e-8 relative
  (1.1e-17 absolute) and then restores. GFZ RL06, GFZ RL06.3 and JPL
  RL06.3 GSM restore all four of their GAX products as before.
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
  testSeriesOperatorsConstantsMismatchIDs, testGMToleranceIsOnePartIn1e12
  (20c).
- testCorrectness (5 added), block `% ---- WP20 (numerics review 9.3.1) ----`:
  testMcPropagateNonFiniteEntryGivesNaNSigma,
  testMeanModelSigmaIsNaNWithoutDof (20a);
  testLegendreALFSingleLatitudeIsCastToDouble,
  testAnalysisChunkSizeMustBeInteger (20b);
  testApplyDDKZeroesDegreesAboveFilterNmax (20d).
- testRobustness (0 added, 1 changed): testDDKRoundTripAndIdentity pinned
  the pass-through above the filter's nmax and now pins the zeros (20d).
- Each new test fails on 10.1.1 (d20e1209) and passes here; so does the
  changed one.

---

# WP21 notes for the coordinator (CHANGELOG text and test record)

Not for the release: fold into CHANGELOG.md under the version heading
chosen (MINOR: 21c adds an option, erodeMask gains `R`), then drop.

## CHANGELOG text

A MINOR release (WP21, approved 2026-12-04): claims corrected to what is
measured, and the remaining numerics of the review. Findings N-009,
N-010, N-023, N-024 (Q2 decided), N-025, N-026, N-027, N-028 and the Low N
items of report §4 (CLAUDE.md 4.5).

### Added
- `NoiseSigma` option of `shLowLevel.shAnalysisGrid` and
  `shCoefficients.analysis` (N-023): the data sigma in the units of GRID
  that the Kaula prior is weighed against, normal equations
  A'A/NoiseSigma^2 + diag(1/sigma_K^2). With it the Kaula-regularised
  estimate no longer depends on the grid's unit: a geoid in mm (grid, R
  and NoiseSigma in mm) gives the coefficients of the same geoid in m to
  3.6e-16 ("rings") and 6.6e-15 ("ls"); without it they differed by
  1.1e-2 and 4.4e-5. The default `[]` keeps the implied sigma of 1 grid
  unit, now documented: every output is `isequaln` to 10.1.1's for both
  methods, with and without Kaula, and through the class route.
- `R` option of `shLowLevel.erodeMask` (sphere radius [m], default
  6378136.3, evalMask's).

### Changed
- **`signalVarianceKaula` fits the sigma per coefficient** (N-024; Q2
  decided: [a, b] is the average sigma per coefficient of a degree, the
  Kaula rule, as `vdkApply` reads it). It fitted the degree RMS, so the
  VDK prior fed from it was too weak by up to (2l+1). The fit now takes
  the degree RMS divided by sqrt(2l+1). The shift is deterministic, a
  linear log-log fit of -0.5*log(2l+1): over the default LRange [10, 60]
  b falls by 0.490 and a is multiplied by 0.677 (about -0.5 and
  1/sqrt(2)). `vdkApply` is unchanged; a VDK run fed from the new [a, b]
  regularises more strongly, so a previously tuned Alpha needs retuning.
- **Mass integrals on the EWH radius** (N-026): `greenlandChain`,
  `antarcticaChain` (through `gravisRegionChain`) and `oceanChain`
  integrate mass on the sphere of radius R the EWH layer is defined on
  (opts.R; 6378136.3 m), not 6371 km. Every Gt figure grows by
  (R/6371 km)^2 = 1.00224 exactly (the leakage inversion does not depend
  on the radius). The help figures follow, derived by that scale and not
  re-run (no realdata test runs the chains): Greenland -225.7 -> -226.2
  Gt/yr (2.1 % from the published -231.1), the noise-mask example
  -220.7/-225.6 -> -221.2/-226.1; Antarctica -125.7 -> -126.0, its GIA
  figure +52.2 -> +52.3. `obpChain`'s ocean mean is an area-weighted
  ratio, so only its rounding changes.
- `shGaussianWeights` (N-027): from the first degree where the forward
  recursion and the closed form I_{n+1/2}(b)/I_{1/2}(b),
  b = ln2/(2 sin^2(x/2)), disagree by more than 1e-12 relative, the
  closed form is used; below it the recursion's values, bitwise. The
  switch sits at n = 195, 76, 49, 23 and 13 for 50, 300, 500, 1000 and
  2000 km. The weights are now good to 1e-12 relative against 60-digit
  mpmath (50..2000 km, n <= 240); before, the guard zeroed weights of
  about 1e-8 and the relative error reached 1 (from n 85 at 300 km). At
  300 km / nmax 96 the weights move by at most 1.7e-13, at 500 km by
  7.3e-9.
- `g.gaussian` and `ts.gaussian` use the object's R (in km) for the
  weights; bitwise unchanged on the default R.
- `shDestripe` (N-028) fits each polynomial in the centred, scaled degree
  (polyfit's [p, S, mu]): PolyOrder 8 at n180 is 1.4e-13 from a scaled
  least-squares fit (was 6.1e-2, with polyfit's badly-conditioned
  warning). At the default P3 the result moves by at most 2.0e-11 (n96,
  N(0,1) coefficients; 2.8e-10 windowed W7).
- `designFilter` `info.gainRange` is the min and max of real(eig(M)), as
  documented; it was taken from the symmetric part (M+M')/2. "fullcov"
  example: [0.0099 0.8184] -> [0.0123 0.8168]. "diagonal" is bitwise
  unchanged (M is diagonal).
- `erodeMask` measures distances on evalMask's radius (6378136.3 m), not
  6371 km: distances 0.112 % longer. A 300 km buffer of a 1-deg ocean
  mask sheds the same pixels as before.

### Fixed
- `shAnalysisGrid` rings `info.residRMS` counts the orders above nmax
  (N-009): it summed orders 0..nmax only, so a pure cos(12 lambda) with
  nmax 10 reported 1.7e-17 against the true 0.295. It now equals the RMS
  of grid minus synthesis to 2.2e-16 (Parseval over the whole longitude
  spectrum, the Nyquist bin of an even nlon once). Band-limited data:
  1.03e-14 -> 1.16e-14 on testAnalysisRingRoundTrip. C, S and every other
  info field are bitwise unchanged.

### Documentation (claims corrected to the measurement)
- `legendreALF` (N-010): the claim "sum rule to 3e-11 at n 2190, 89.99
  deg" was refuted (2.57e-10). The help now states the measured values:
  2.9e-13 at |lat| <= 60 deg, 5.2e-12 to 89 deg, 2.6e-10 near the poles
  (the worst of a 89..90 deg sweep, at 89.99 deg), and 7.8e-11 against
  mpmath at (2190, 1, 89.99 deg). The loss was located and is not fixed:
  it is the column recursion's own rounding near t = 1, where its two
  solutions coalesce and an error grows linearly with the degrees after
  it (measured n^2 growth: 5.3e-12 at n 300, 7.8e-11 at 1200, 2.6e-10 at
  2190). A double-double t = sin(lat) changed nothing (bitwise), so it is
  not the representation of t; a fix would be a different recursion near
  the poles, not a clear bitwise-safe change.
- `slepianBasis` (N-025): "exact quadrature" and "Shannon number exact"
  hold for the region quantised to the grid. The help states the error
  against the exact cap kernel (30-deg polar cap, Lmax 12): at the
  default OverSample 2 the Shannon number is -7.5 % off and the top-12
  concentrations by up to 0.070; at OverSample 8, -1.9 % and 0.018. The
  error is not monotone (OverSample 4: -10.9 %, 16: -2.8 % for this
  cap); the help recommends OverSample 8 or more and comparing
  info.areaFraction with the region's true area. The default stays 2.

### Not changed (deferred or open)
- `rotationExcitation`'s LOD scale (Q5 open).
- `leakageCorrect`'s Morozov stopping iterate and the `leakageDataDriven`
  Rbar shortcut: their files belong to WP22, deferred.

### Tests
- testCorrectness (11 added), block `% ---- WP21 (numerics review 9.3.1) ----`:
  testAnalysisResidRMSCountsEveryOrder (21a),
  testLegendreALFNearPoleClaimIsTheMeasuredValue (21b),
  testKaulaAnalysisWithNoiseSigmaIsUnitInvariant (21c),
  testSignalVarianceKaulaIsPerCoefficient (21d),
  testSlepianBasisStatesItsBoundaryQuantisationError (21e),
  testMassIntegralsUseTheEwhRadius (21f),
  testGaussianWeightsHighDegreesAgainstMpmath,
  testGaussianUsesTheObjectRadius,
  testShDestripeHighPolyOrderIsWellConditioned,
  testDesignFilterGainRangeIsTheEigenvalues,
  testErodeMaskUsesTheEvalMaskRadius (Low N).
- testCorrectness (4 changed): testShAnalysisGridIsItsCapturedSelf
  compares info without residRMS (21a); testScaledLegendreSumRule's
  89.99 deg tolerance 1e-9 -> 8e-10, 3x the measured 2.57e-10 (21b);
  testSignalVarianceKaula simulates a*l^b per coefficient (21d);
  testShDestripeAgainstAnIndependentLeastSquaresFit 1.5e-10 -> 1e-14,
  3x the measured 3.1e-15 now that both fits are centred (N-028).
- Each new test fails on the WP20 tip (98614c2f) and passes here; the
  changed testSignalVarianceKaula and testShDestripeAgainst... too.
- tools/tests/test_count_tests.py EXPECTED_RUNS 574 -> 585.
