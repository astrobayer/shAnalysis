# shAnalysis

![CI](https://github.com/astrobayer/shAnalysis/actions/workflows/ci.yml/badge.svg)
![MATLAB](https://img.shields.io/badge/MATLAB-base%20only%2C%20R2026a%20tested-orange)
![Platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Linux-lightgrey)
![Latest tag](https://img.shields.io/github/v/tag/astrobayer/shAnalysis?label=version)
![License](https://img.shields.io/github/license/astrobayer/shAnalysis)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.21871298.svg)](https://doi.org/10.5281/zenodo.21871298)

Class-based MATLAB toolbox for spherical harmonic (Stokes coefficient)
analysis of GRACE/GRACE-FO, GOCE, and static gravity field models.
Three user-facing classes cover the whole chain - reading, spectra,
filtering, synthesis, climatology, basin averages, Kalman smoothing,
regional bases - and every numerical building block is callable directly
from the `+shLowLevel` package.

Requires MATLAB R2021a or newer (`arguments` name=value syntax) and
**nothing beyond base MATLAB**: no toolboxes.

**Maps are drawn by [geoMap](https://github.com/astrobayer/geoMap),
not by this toolbox** (v3.32.0). shAnalysis renders no cartography of
its own; `g.map` and `shLowLevel.writeAnimation` synthesize, hand the
grid over, and let `geo.map` draw - a CI gate keeps it that way. The
dependency is checked, not required: everything numerical runs without
geoMap, including `g.toGrid`, which returns the field together with its
units, latitude convention and provenance so that any renderer - or a
plain `imagesc` - can draw it honestly. Only the two drawing entry
points ask for geoMap, and they say so before doing any work.

## What it covers

- **Reading.** GFC, SHM (GravIS Level-2B), SINEX normal equations,
  mascon and CF-netCDF grids, TN-13/TN-14, DDK matrices, Love numbers
  (the GROOPS layouts too), AOD1B products. **The setup downloads
  nothing** (v8.0.0): the data go into the data pool,
  `<DATAPOOL>/GravityField` (`shLowLevel.dataFolder`), never into the
  toolbox - by hand, or with `shLowLevel.downloadData` (v9.1.0), the one
  function that downloads: ITSG monthly and daily solutions, normal
  equations (SINEX, per degree since v12.1.1) and background models
  (`Product`, v12.1.0), ICGEM
  time-variable series, TN-13/TN-14, DDK filters, AOD1B GAX means,
  GravIS products (the correction tables with the GIA rate, basins,
  grids), the GROOPS Love numbers and CSR's RL06.3 mascon grid, each
  into its folder as a download by hand would leave it (v9.3.0: an
  ICGEM series stays its `.zip`; `shSeries.fromFolder` and the chains
  read the members through `shLowLevel.seriesFiles`, which extracts them
  to `<pool>/cache/shAnalysis/`), skipping
  what is there, so calling it again is the update -
  `downloadData("all")` does all of them. `setup_shAnalysis` prints, for every product, whether it
  is there and, if not, where to download it, which files and the folder
  they go to (`shLowLevel.dataCatalogue`, the table of
  `docs/DATA_POOL.md` section 6). The GravIS correction tables ship
  frozen in `data/gravis`. The pool root is resolved as in every
  astrobayer toolbox: the `DataPool` argument, the `DATAPOOL`
  environment variable, the preference `astrobayer/dataPool`. The data
  locations default below the data folder (the ITSG release folders
  `series/itsg/<release>/monthly/monthly_n96`, laid out like the TU Graz
  server since 12.0.0 and read as one series,
  `DDK`, `GravIS`, `mascon`; `shLowLevel.dataLocation`), or persist
  across sessions via
  `setup_shAnalysis(SeriesFolder=..., GravisFolder=..., DDKFolder=...)`.
- **Synthesis and analysis.** Holmes-Featherstone Legendre functions to
  degree 2190, FFT grid synthesis, Clenshaw point synthesis, gradients and
  the full tensor at altitude, evaluation on the sphere or the ellipsoid,
  exact ring analysis and scattered least squares.
- **Filtering.** Gaussian, fan, Swenson-Wahr destriping, DDK1-8,
  DDK-class filters designed from your own covariances, VDK from the ITSG
  monthly normals, and the time-variable anisotropic tvANS filter - one
  filter vocabulary (`"gauss<km>"`, `"DDKn"`, a W struct) everywhere.
- **Corrections.** TN-13/TN-14 substitution, self-consistent degree 1,
  pole tide, GIA with its uncertainty, GAX/AOD restore, S2/K2/K1 alias
  removal, GM/R rescaling.
- **Basins and leakage.** Basin kernels and exact deconvolution,
  forward-model and data-driven leakage correction, tailored sensitivity
  kernels, scaling factors, Slepian projection.
- **Time series.** Climatology with AR(1)-corrected sigmas, EOFs, trend
  breaks, gap bridging from HLSST/SLR series, and the Kurtenbach/Kvas
  Kalman chain (VAR process model, filter in solution and normal-equation
  form, RTS smoother, multi-centre VCE) - including a second, noisier
  observation group and the climatology estimated directly from the
  monthly normal equations.
- **Regional estimation.** A regional Kalman filter on local basis
  functions - radial basis functions, Slepian tapers or mascons, for any
  GravIS basin by name - fed by SH solutions, normal equations, grids,
  point functionals or line-of-sight gravity differences, with
  remove-compute-restore against a global background.
- **Applications.** Validated Greenland, Antarctica, terrestrial-water
  and ocean-mass chains, ocean bottom pressure, the elastic sea-level
  fingerprint, GNSS loading deformation (forward), Earth-rotation
  excitation, GRACE-DSI drought and flood indices, and a comparison suite
  (Taylor diagrams, NSE, effective correlation, three-cornered hat).
- **Uncertainty.** Monte-Carlo and analytic error propagation with full
  SINEX covariances, posterior sigmas of the tvANS filter and of the
  Kalman filter and smoother.

## Validation

Against the published GravIS Greenland ice-mass series: 2.8% on the mass
trend over 2002-04..2023-02 (217 monthly solutions - the span of the
auxiliary correction tables at the time of the reproduction), matching
their documented processing step for step (see the guide's *Validation
against GravIS* chapter). The span dates matter: the reference trend
moves by ~10 Gt/yr over two years of end date, so the percentage is only
meaningful together with them. An independent 2026-08 audit reproduced
the chain end-to-end from public data (headline -225.7 vs -224.6 Gt/yr;
the wrong-noise control -201.0 exactly). The same chain reproduces the
GravIS terrestrial water storage product over eleven major river basins
to 0.032 cm/yr trend RMS and a 1.001 median amplitude ratio (DDK3 +
ICE-6G_D GIA, full 252-month span), and locates the Antarctic
one-map-inversion limit at 14% against the AWI joint-basin product - with
a 0.905 difference-pattern correlation to the official TU Dresden kernel
grid, i.e. a method-class distance, not a chain defect (guide chapters
V7/V8). All three are one-call methods with exchangeable inputs:
`shLowLevel.greenlandChain`, `shLowLevel.antarcticaChain` and
`shLowLevel.twsChain`.

New numerics are pre-validated by an independent numpy oracle committed
in the same release (`tools/dev/validate_*.py`), and the MATLAB suite
runs on every pull request on a self-hosted R2026a runner.

## Documentation

- **The workflow & theory guide (PDF)** is **not committed to the
  repository**; since v5.24.1 CI builds it on every run and attaches it to
  every [GitHub release](https://github.com/astrobayer/shAnalysis/releases).
  The newest one is always at
  **[releases/latest/download/shAnalysis_workflow_guide.pdf](https://github.com/astrobayer/shAnalysis/releases/latest/download/shAnalysis_workflow_guide.pdf)**.
  It covers the processing chain, filter theory, uncertainty propagation,
  the Kalman and regional chains, worked recipes, and a chapter reproducing
  the GravIS Greenland series step by step. To build it from a checkout:
  `pip install -r tools/dev/guide-requirements.txt`, then
  `python3 tools/dev/make_guide.py`, which writes
  `docs/shAnalysis_workflow_guide.pdf` (left untracked on purpose).
- **MATLAB help.** Every public function and method carries a help block
  with typed inputs and outputs; `doc` opens the pages in `html/` - a
  reference page per entity under `html/ref/`, narrative pages for the
  chains and the theory (`setup_shAnalysis(Docs=true)` builds the search
  index).
- **API reference.** `html/apiReference.html`, generated from the help
  blocks, with an executable example per function.
- **Live Scripts.** `shLowLevel.makeTutorials` writes them;
  `demo_shAnalysis` runs 16 selectable demonstration cases.

## Layout

```
shAnalysis/
  shCoefficients.m   one coefficient set (value class, immutable)
  shSeries.m         time series of coefficient sets
  shClimatology.m    bias/trend/annual/semi-annual model
  +shLowLevel/       numerical internals (stable, package-qualified)
  setup_shAnalysis.m path, saved path, data catalogue (downloads nothing),
                     data locations, doc search index
  runAllTests.m      full validation suite
  demo_shAnalysis.m  16 selectable demonstration cases
  Contents.m         product line and version (help shAnalysis)
  CHANGELOG.md       every release with its reasoning
  data/gravis/       GravIS correction tables, frozen (committed; the
                     only data in the toolbox - downloads go to the pool)
  docs/              apiExamples.json; the guide PDF when built locally
  html/              doc pages for MATLAB's `doc` browser (html/ref/:
                     one generated page per public entity)
  tests/             correctness / contract / robustness / science /
                     performance; tests/data/excerpts holds the small
                     real-data excerpts (1.0 MB) the tests read, cut by
                     tests/data/make_excerpts.m and recorded with source,
                     licence and SHA-256 in tests/data/SOURCES.json
                     (attribution in NOTICE); tests/shxTestTier.m names
                     the realdata and speed tiers
  tools/             CI gates; tools/dev/ the doc generators and the
                     Python oracles (see its README)
```

## Quick start

```matlab
cd shAnalysis
% the saved path, the docs, and the data catalogue: for every product,
% [ok] or [missing] with where to download it and the folder below the
% pool it goes to (setup downloads nothing); DataPool = stores the pool
setup_shAnalysis(DataPool = "E:/DATAPOOL")
% or just the path, for this session:
%   setup_shAnalysis(Save = false, Docs = false)
shLowLevel.makeTutorials(Cases = "core");   % Live Scripts to open and run

% the data go to the pool, never into the toolbox folder
shLowLevel.downloadData("itsg", 2004:2010);  % ITSG monthly solutions
shLowLevel.downloadData("gax");              % AOD1B GAD and GAA monthly means
shLowLevel.downloadData("loveNumbers");      % load Love numbers (GROOPS set)

ts  = shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"));
gad = shSeries.fromFolder(fullfile(shLowLevel.dataFolder(), "series", "GAX", ...
    ["01_GRACE_GFZ_GFZ_Release_06", "01_GRACE_GFZ_GFZ_Release_06.3__GFO_"], ...
    "GAD"));                            % GFZ's GAD, where downloadData("gax") puts it
ts  = ts.restore(gad);                  % GSM+GAD, epoch-matched
dts = ts - ts.mean;                     % anomalies about the mean field

LN = shLowLevel.readLoveNumbers(fullfile(shLowLevel.dataFolder(), ...
    "loveNumbers", "loadLoveNumbers_Gegout97.txt"));   % user-supplied, never built in
kn = LN.kn(1:ts.nmax + 1);                        % degrees 0..nmax

[clim, resid] = dts.climatology(Robust=true);   % shClimatology + residuals
A = clim.amplitudeMap("annual", -89:89, 0:359, Quantity="ewh", kn=kn);

tsA = dts.destripe(MinOrder=6).gaussian(300);   % classic chain
[tsF, op] = dts.filter("tvANS", SignalMode="inhomogeneous");
B   = dts.basinKernel(shLowLevel.readBasin("Elbe"));     % a GravIS basin
avg = tsF.basinAverage(B, Deconvolve=true, Op=op);   % unbiased basin series

% a model series for the process model, e.g. the ESA ESM, which has no
% download lane: place it by hand under <pool>/ESAESM (docs/DATA_POOL.md)
tsm = shSeries.fromFolder(esmFolder);           % a model series: the process
[tsK, rep] = dts.kalman(ModelSeries = tsm - tsm.mean);   % Kalman filter + smoother
```

## Test tiers and real data

Every pull request runs the **fast** tier: only the excerpts committed in
`tests/data/excerpts`, never the network or the pool, in five minutes or
less. The **realdata** tier reads your pool and the **speed** tier runs
the budgets, benchmarks and studies; both run only when started by hand
(a manual CI run with the input `tier`, or `runAllTests(Tier = ...)`),
and `tests/shxTestTier.m` is the one list. Each realdata test reads its
location from an environment variable or a MATLAB preference - or, for
the four setup locations, from a default below the data folder when it
exists (`shLowLevel.dataLocation`) - and reports as *filtered*, never as
passed, when there is none:

```matlab
% four locations through setup: setenv for this session AND setpref
setup_shAnalysis(SeriesFolder = "D:/grace/itsg", ...
                 MasconFile = "D:/grace/GRCTellus_JPL.nc", ...
                 GravisFolder = "D:/grace/gravis", DDKFolder = "D:/grace/DDK");
% the other two as preferences
setpref("shAnalysis", "EarthRotationFolder", "D:/grace/earthRotation");
setpref("shAnalysis", "BridgeFolder", "D:/grace/hlsst");
```

| Test | Needs | Looks in |
|---|---|---|
| `testPublishedTrendOnARealSeries` | monthly GSM `.gfc` files, > 24 epochs | `SHX_SERIES_FOLDER` or preference `SeriesFolder`, else the ITSG release folders `<DataFolder>/series/itsg/<release>/monthly/monthly_n96` |
| `testMasconReaderOnARealFile` | a real mascon product: CSR (no login), GSFC, or JPL PO.DAAC | `SHX_MASCON_FILE` or preference `MasconFile`, else the first `.nc` in `<DataFolder>/mascon` |
| `testReadGridOnTheGravISGrid` | the GravIS Level-3 TWS grid | `SHX_GRAVIS_FOLDER` or preference `GravisFolder`, else `<DataFolder>/GravIS` |
| `testGravisChainsRealData` | the GravIS folder, a monthly series and the DDK binaries | `SHX_GRAVIS_FOLDER`, `SHX_SERIES_FOLDER`, `SHX_DDK_FOLDER` or the matching preferences, else their defaults (`GravIS`, the ITSG release folders, `DDK`) |
| `testExcitationAgainstESMGFZ` | the ESMGFZ angular momentum functions (`ESMGFZ/HAM`, `ESMGFZ/SLAM`) and a series | `SHX_EARTHROTATION_FOLDER` or preference `EarthRotationFolder`, plus the series |
| `testBridgeGapsAgainstGRACE` | an HLSST series such as HLSST_SLR_COMB2023s, and a series | `SHX_BRIDGE_FOLDER` or preference `BridgeFolder`, plus the series |
| `testUserSuppliedSINEXFiles` | ITSG monthly SINEX files | `<DataFolder>/series/itsg/<release>/monthly/normals_SINEX/monthly_n<96\|120>` |
| `testUserSuppliedDDKFiles`, `testRealDDKWbdBinaryFullFile` | the released DDK filters (Lmax 120) | `SHX_DDK_FOLDER` or preference `DDKFolder`, else `<DataFolder>/DDK` |

One speed-tier test needs no data, only time and memory:
`testRegionalClosedLoopAtFullSize` (testRobustness, v5.27.2) runs the
regional Kalman filter's closed loop at full size - one full SH normal
matrix per month, carried into an RBF basis of the Elbe - and logs memory
and wall time per degree to `tests/closedloop_log.csv`. Switch it on with
`SHX_CLOSEDLOOP_NMAX` (e.g. `"60,96"`) or the preference `ClosedLoopNmax`;
on CI, run the workflow by hand with the tier `speed` and the input
`closed_loop_nmax`.
`tools/dev/closed_loop_budget.py` prints what it should find.

They exist because the fixture suite cannot see the class of failure that
only appears on real data of real length - three bugs surfaced the first
time the toolbox ran against a full 24-year series.

## Running the tests

```matlab
results = runAllTests;        % writes tests/runAllTests_results.txt
```
The complete console output plus a per-test table always land in
`tests/runAllTests_results.txt` (fixed name, overwritten) - upload that
file for review; pasted console text gets truncated.

Five suites run: numerical correctness, API contract, robustness,
**science** (regression against values published outside this toolbox -
defining constants, load Love numbers, the closed-form EWH kernel,
geocentre amplitudes) and performance (speed budgets measured per
machine). The opt-in real-data tests above run whenever their data is
set up.

## Selected headlines (v3.0.0 - v5.27.0)

A few headlines of those releases; later releases, and the full history
with the reasoning behind each change, are in the
**[CHANGELOG](CHANGELOG.md)**.

**More from the observations (v5.25.0 - v5.27.0).** A second, noisier
series - an HLSST + SLR combination, Swarm - enters `ts.kalman` as a
second observation group (`SecondSeries`), calibrated on the overlap per
degree with an errors-in-variables scale, so the 2017-18 gap is bridged
by the estimator itself. `shLowLevel.neqClimatology` estimates bias,
trend and the annual and semi-annual terms directly from every monthly
normal equation, each month's deviation reduced without inverting N; it
gains over a fit of the solutions when the noise pattern changes from
month to month. And `regionalBasis(Type="mascon")` adds spherical-cap
mascons, whose coefficients are equivalent water height in metres.

**The regional Kalman filter (v5.14.0 - v5.22.0).** `ts.regionalKalman`
runs Kurtenbach's filter and RTS smoother on the coefficients of a local
basis - radial basis functions, Slepian tapers or the SH basis itself,
which is its oracle - for any GravIS basin selected by name
(`shLowLevel.readBasin("Elbe")`). The process model is estimated in the
basis from a model series; observations enter as normal equations from SH
solutions, SINEX normals, grids, point functionals or line-of-sight
gravity differences; a global background is removed and restored; the
process-noise scales can be estimated from the innovations. The output is
the smoothed series, the EWH grid of the region and its basin mean with
a sigma. `FitClimatology = "filtered"` fits the restored climatology to
a first filter pass instead of the noisy observations.

**A help-versus-code review (v5.23.x, v5.24.x).** Every help block was
read against its code; about 80 contradictions and nineteen code defects
were fixed, among them `designFilter`, which had never filtered C, and
`twsChain`'s default DDK lookup. Every public function is now reachable
from a class or is a named exception, and a new error identifier must
arrive with a test that drives it.

**Filling the mission gap (v5.12.0).** `ts.bridgeGaps(tsH)` fills the
months a GRACE series lacks - the eleven between the missions and those
lost to battery management - from a high-low SST + SLR series such as
QuantumFrontiers HLSST_SLR_COMB2023s, calibrated per degree on the months
both have (offset, scale and an empirical sigma). Each filled month is
named `bridge:...`. Held out and bridged back against COST-G at 750 km,
the fill's error is 38% of the GRACE signal over degrees 3-60.

**Earth-rotation excitation (v5.10.0, v5.11.0).** `ts.excitation(kn = kn,
TN14 = tn)` gives the polar-motion excitation chi1, chi2 [mas] of C21/S21
(Chen & Wilson 2003) and, with the SLR C20 of TN-14, chi3 and the change
in the length of day [ms], with the IERS 2010 constants by default.

**Every lane behind the classes (v5.6.0 - v5.13.0).** Kalman smoothing,
EOFs, both leakage corrections, gradients, export, error maps, basin
averages, pointwise synthesis, the gradient tensor, VDK, pole-tide
conversion, degree-1 estimation, multi-centre combination and Slepian
projection are methods of `shSeries` and `shCoefficients`, each a thin
delegate pinned bitwise to its function.

**Data-driven leakage correction (v5.4.0, v5.9.0).**
`shLowLevel.leakageDataDriven` repairs a filtered catchment mean with no
hydrological model: Vishwakarma's method of deviation, and with
`Variant = "scale"` the method of scale.

**Model grids in, NaN refused (v5.8.0, v5.12.1).** `shLowLevel.readGrid`
reads CF netCDF grids - GravIS Level-3, hydrological models - and
`shCoefficients.analysis` refuses NaN until `Fill = value` says what the
gaps mean.

**The ellipsoid (v5.5.0).** `Surface = "ellipsoid"` evaluates syntheses
and gradients on the WGS84 ellipsoid instead of the sphere r = R; at the
poles its surface lies 21.4 km lower.

**GIA with its uncertainty (v5.2.0).** `ts.removeGIA(gia, Sigma = s)`
propagates the model's rate sigma, and returns separately the term a
trend needs: the GIA error is fully correlated in time.

**Pointwise synthesis, about 100x faster (v5.1.0, v5.3.0).**
`shLowLevel.synthesisPoints` sums by Clenshaw's recursion: 2000 points at
nmax 60 in 0.022 s on the CI machine, against 2.28 s before.

**One filter vocabulary (v5.7.0).** `"none"`, `"gauss<km>"`, `"DDK1"` to
`"DDK8"` or a W struct, read by `shLowLevel.filterSpec` wherever a
`Filter` is taken; a malformed spec is refused before any data is read.

**Name=value everywhere (v4.0.0, v5.0.0).** Every function declares an
`arguments` block with house-cased options, and every error identifier
has three parts, `owner:function:reason`.

**Leakage correction (v3.2.0+).** `shLowLevel.leakageCorrect` recovers the
mass field whose filtered image matches the observation;
`shLowLevel.gridScaling` gives per-pixel scaling factors from a model
series; `shLowLevel.sensitivityKernel` (v3.7.0) trades leakage against
propagated noise *explicitly* - closed form, no iteration, no stopping
criterion.

Two rules that cost real accuracy when broken, both measured:

* **The mask must cover every region that can hold mass**, not only the
  one you are measuring. A Greenland-only mask forces the Canadian
  Arctic and Svalbard into Greenland: +12% instead of +4%.
* **Declare the filter the forward model sees**, not the one your input
  file carries. GravIS ice basin averages start from *unfiltered*
  coefficients and still apply a Wiener filter inside the inversion;
  declaring `"none"` instead of `"gauss445"` moved the trend by 3%.

**Stopping is regularisation (v3.5.0+).** `leakageCorrect` solves an
ill-posed problem and semiconverges: the error against the truth falls,
then *rises*, while the residual keeps shrinking. Pass `NoiseLevel` -
from `shLowLevel.oceanRMS`, the open-ocean noise metric - and the run
stops on the discrepancy principle. `info.stoppedBy` says whether the
answer was regularised at all.

**Self-consistent geocentre (v3.6.0).** `shLowLevel.estimateDegree1`
derives C10/C11/S11 from the data plus an ocean model (Swenson et al.
2008), so you no longer depend on somebody having published a TN-13
series for your exact Level-2 product. Output layout identical to
`readTN13`.

**GRAVIS Level-2B (v3.3.0).** `shLowLevel.readSHM` reads the SHM format
(`GRCOF2` fields, `GRDOTA` rate models) used by GravIS mean fields, GIA
models and monthly solutions - gzip transparent, GM/R from the header.

**The standard chain (v3.1.0).** `shLowLevel.standardChain` runs
read -> TN-14 -> degree 1 -> GIA -> filter in the one correct order and
returns a provenance report. Correction tables always trail the
solutions, so uncovered epochs are dropped and recorded rather than
raising an error.

**Documentation is gated (v3.1.2+).** The CI gates job runs before the
test suite (its list is in `.github/workflows/ci.yml`); `tools/doc_sync_audit.py` checks the in-file help, `html/` and
the workflow guide against the source and against each other - every
documented call is contract-checked, including option value *types*.

## Data sources

`shLowLevel.downloadData` downloads the products its column names into
the pool; the others you download yourself. `setup_shAnalysis` prints
the folder below the pool each goes to (`docs/DATA_POOL.md` section 6.1).

```matlab
shLowLevel.downloadData("all");                  % every product below; again = update
shLowLevel.downloadData("itsg", "all");          % every ITSG month at n96; again = update
shLowLevel.downloadData("tn", Update = true);    % TN-13/TN-14 grow monthly
R = shLowLevel.downloadData("all", Check = true); % what is missing or out of date
shLowLevel.downloadData("ddk", 3);
T = shLowLevel.downloadData("icgem", List = true);   % the ICGEM series
```

| What | Where | Read by | `downloadData` |
|---|---|---|---|
| ITSG monthly / daily solutions | ftp.tugraz.at/pub/ITSG/GRACE | `shSeries.fromFolder`, `shCoefficients.read` | `"itsg"` |
| ICGEM static models and time series | icgem.gfz.de | `shCoefficients.read`, `shSeries.fromFolder` | `"icgem"` (series) |
| TN-13 (degree 1), TN-14 (C20/C30) | GFZ ISDC technical notes | `shLowLevel.readTN13`, `readTN14` | `"tn"` |
| DDK filter matrices | github.com/strawpants/GRACE-filter | `shLowLevel.readDDK` | `"ddk"` |
| Load and deformation Love numbers (GROOPS set) | ftp.tugraz.at/pub/ITSG/groops | `shLowLevel.readLoveNumbers` | `"loveNumbers"` |
| GravIS Level-2B tables (GIA included), basins, Level-3 grids | gravis.gfz.de, ISDC | `shLowLevel.readSHM`, `shLowLevel.readGrid`, the GravIS chains | `"gravis"` |
| CSR RL06.3 mascon grid (JPL, GSFC: Earthdata login, by hand) | download.csr.utexas.edu | `shLowLevel.readMascon` | `"mascon"` |
| AOD1B monthly means (GAA/GAB/GAC/GAD) | ICGEM / GFZ | `shSeries.read`, the ocean chains | `"gax"` |
| ITSG monthly SINEX normals and background models | ftp.tugraz.at/pub/ITSG/GRACE | `shLowLevel.readSINEX` | |
| HLSST + SLR series for the mission gap | icgem.gfz.de | `shSeries.fromFolder`, `ts.bridgeGaps` | `"icgem"` |
| ESMGFZ angular momentum functions | esmdata.gfz.de | the excitation check | |

**On COST-G covariances.** COST-G publishes its combined *solutions*
through ICGEM, and combines on the normal-equation level internally, but
does not distribute per-month SINEX normal equations or covariance
matrices as a public product - Dahle et al. (2025) note the
variance-covariance information is not available for the combined
solutions. There is therefore no COST-G SINEX product to read. For a
full covariance use **ITSG**, which does publish monthly SINEX normal
equations (`shLowLevel.readSINEX`), or the GravIS **VDK-filtered**
Level-2B products if what you want is the filtered result rather than
the covariance itself.

## History

Releases before v3.0.0 are described in the CHANGELOG. v3.0.0 was a
breaking change: the package was renamed `+shx` -> `+shLowLevel`, and the
`compat/` folder with the v1 function API was removed together with the
v1 legacy test suite. The v1 function names live on inside the package -
call `shLowLevel.shReadGFC(...)` instead of `shReadGFC(...)`, or use the
classes.

## Citing

See [CITATION.cff](CITATION.cff). The committed third-party test
excerpts and their licences are listed in [NOTICE](NOTICE) and
`tests/data/excerpts/README.md`.

Developed by Matthias Weigelt with the help of Claude.
