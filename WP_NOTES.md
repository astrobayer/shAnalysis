# WP19 - Readers and time (numerics review 9.3.1): CHANGELOG text

A PATCH release. Rows 19a-19e of CLAUDE.md §5 WP19, one commit each.

### Fixed
- `shReadGFC` takes the column layout from the header's `errors` keyword
  (N-007; ICGEM format 2023, pp. 3-4): `no` 0, `formal`/`calibrated` 2,
  `calibrated_and_formal` 4 sigma columns. The epochs t0/t1 and the period
  follow the sigmas, in icgem1.0 and icgem2.0 files, on the bulk path and
  on the line parser. Before, the layout was always the 2-sigma one:
  `errors no` gave C20(t) = NaN, `calibrated_and_formal` read t0 from a
  sigma column (2e-8 in C20(2006.25)), icgem2.0 `errors no` crashed. A
  file without the keyword is read with 2 sigma columns, and under 2
  columns the reader's icgem1.0 rules (8-column acos/asin = period,
  >= 9 columns = t0/t1) are kept. A gfc line keeps columns 5-6 as sigmas
  under every layout (DGM-1S and GRIM4S4G carry them under `errors no`).
  One file of the data pool changes: **EIGEN-GRACE02S**
  (`calibrated_and_formal`), whose three `dot` terms had t0 = 0 (a sigma
  column of 0.0) and now have t0 = 1997.0 from their gfct lines: C20 at
  2004.0 moves by -2.32e-8. Every other one of 434 files (all 105 static
  models, the fixtures of `tests/data/excerpts` and the pool's
  `test_data`, three files of each series folder) reads bitwise as before.
- `shReadGFC` refuses a header `norm` other than `fully_normalized`
  (`notFullyNormalized`; R-007) - `norm unnormalized` was read as fully
  normalised, C20 sqrt(5) too large - and a time-variable record shorter
  than its layout (`badLayout`). One onCleanup closes the file and then
  removes the gunzip folder on every exit path; before, every error after
  fopen leaked the handle.
- `icgemDate2Year` reads .hhmm as one integer, `hm = round(frac*1e4)`
  (N-020): 66 of 8640 codes (.hh00 stored just below its decimal value)
  were 2400 s late. All 1440 codes of six dates now agree with datetime
  (measured difference 0). Month, day, hour (0-23) and minute are
  checked (`badDate`). Minute 60 is accepted as the next full hour:
  EIGEN-6S4 (v2), CNES_GRGS.RL05MF and EIGEN-GRGS.RL04.MEAN-FIELD carry
  the piece boundary 20041226.0060. The 296 distinct date codes of the
  pool's icgem2.0 models and TN-13 files convert bitwise as before.
- `hydroExtremeIndex` bins DSI/WSDI by calendar month, from the decimal
  year under the toolbox convention, not by 12 equal bins (N-021), and
  refuses a monthly series with an epoch within 0.01 d of a month
  boundary (`notMidMonth`; Q3, mid-month epochs required). The rule is
  that loose because real epochs are: the 309 distinct GSM file-name
  epochs of the pool lie up to 15.0 d from mid-month and 0.5 d from a
  boundary, the 768 TN-13 epochs up to 15.48 d and 0.0205 d - all
  accepted, the closest with a margin of 2.05x. On those real epochs the
  month is the same as before (0 of 685 and 274 change). Daily data on
  `Climatology = "monthly"` are binned by calendar month too (56 of 2190
  days of the DOY test series change month) and are not refused.
- `hydroExtremeIndex` treats a NaN or Inf value as a gap (R-003): a cell
  with gaps is detrended on its finite epochs (fewer than 2: NaN) and its
  climatology and sigma use its finite epochs (per month, NaN below
  MinYears), so one gap blanks only itself - before, the whole series
  went NaN. Gap-free cells take the plain path, bitwise unchanged.
- `readTN14` takes the epochs from the MJD columns, not the 4-decimal
  year columns (up to 4.7e-5 yr = 0.41 h off on the fixture).
- `readSINEX` reads a 4-digit-year epoch (`2008:107:00000`); it was NaN.
- `writeGFC` writes every number with `%.16e`: C, S, sigmas, GM and R
  round-trip through `shReadGFC` bitwise (before, `%22.14e` lost up to
  4.7e-15 relative, GM and R had 11 digits).

### Changed
- `shEvalGFCT` finds the gfct piece of every (n,m) in one pass over the
  pieces (P-001), bit-identical: `isequal` on EIGEN-6S4 (v2) (nmax 300)
  at 2004.0, 2008.37, 2010.5, 2015.5 and 2019.999 and on
  `test_variable.gfct`. EIGEN-6S4 (v2) truncated to N 60: 10.0 s -> 0.19 s
  (52x) on MATTHIASPC, one run each.

### Tests (12 added, each failing on the code before and passing after)
- testCorrectness (+6): `testShReadGFCLayoutFromErrorsKeyword`,
  `testIcgemDate2YearEveryHhmmCode`, `testHydroExtremeIndexCalendarMonth`,
  `testReadTN14EpochsFromMJD`, `testReadSINEXFourDigitYearEpoch`,
  `testWriteGFCRoundTripIsBitwise`.
- testRobustness (+2): `testShReadGFCClosesFileOnEveryPath`,
  `testHydroExtremeIndexOneGapBlanksOnlyItself`.
- testContract (+3): `testShReadGFCLayoutAndNormIDs`,
  `testIcgemDate2YearBadDateID`, `testHydroExtremeIndexNotMidMonthID`.
- testPerformance (+1, speed tier): `benchEvalGFCTPieceSearch` (32.5 s
  per-key, 0.11 s one pass; budget 2 s).
- `count_tests` 515 -> 527 runs; `tools/tests/test_count_tests.py`
  EXPECTED_RUNS bumped accordingly.

### New identifiers
- `shLowLevel:shReadGFC:notFullyNormalized`, `shLowLevel:shReadGFC:badLayout`,
  `shLowLevel:icgemDate2Year:badDate`, `shLowLevel:hydroExtremeIndex:notMidMonth`
  (all documented in their help and driven by testContract).
