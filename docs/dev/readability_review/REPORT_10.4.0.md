# Readability and usability review — shAnalysis 10.4.0

Mode **Full**, at `main` 6e0ad629 (2026-12-04). Tier A: MATLAB R2026a reachable on MATTHIASPC.
The pre-pass used MATLAB (`checkcode`, `requiredFilesAndProducts`). The reading and help tests
were done by six parallel reviewers, then merged, de-duplicated and verified here. Every help test
was **traced, not run**: the shared MATLAB was kept free, and most examples need pool data.

## 1. Summary

- **Verdict.** The mechanical layer is clean: the repo's ten help, identifier and API gates
  report 0 findings. The judgement layer is not.
- **Count.** 40 High and 90 Medium findings after merging; Low findings are counted per
  category.
- **Problem 1 — one name, two meanings or units.**
  - `R` is km in the Gaussian weights but m in 38 other places. `R=6378136.3` silently disables
    the smoothing.
  - `Kaula`, `Shrink`, `Covariance` and `Mask` each mean two different things.
  - Water density and the ellipsoid constants each have two spellings.
- **Problem 2 — help that is wrong for the user.**
  - The README quick start fails as typed.
  - Six examples would not run.
  - Several outputs are documented with the wrong unit or meaning: `trendGrid` is m/yr, not
    cm/yr; `GroundNoise` is a sigma, not a variance; `negLogLik` is −2 log L.
  - Two `toGrid` methods default to geodetic latitudes, unlike `synthesis`, and do not say so
    where it matters.
- **Problem 3 — long functions and copied helpers.** 64 functions have McCabe > 15:
  - `shReadGFC` 116;
  - `regionalKalman` 55;
  - `kalmanChain` 53.

  About a dozen helpers exist in 3–9 verbatim copies (`tern`, `writeSidecar`, `resolveFilter`,
  the synthesis-stack loop, the fetch/verify/swap block).

## 2. Scope and conventions used

**Files.** 162 `.m` files:
- the 3 classes;
- `Contents.m`, `setup_shAnalysis.m`, `runAllTests.m`, `demo_shAnalysis.m`;
- 134 `+shLowLevel` functions;
- 21 `+shLowLevel/private` helpers.

Together about 32 700 lines. `README.md` was also reviewed.

Excluded: `tests/`, `tools/`, the generated `html/`, and the untracked `.claude/worktrees/`
copies.

**Public interface.** The three classes, every `+shLowLevel` function outside `private/`, and
the four root files. This matches `Contents.m` and `class_surface_audit`.

**Parallel split.** G1 `shSeries`; G2 `shCoefficients`, `shClimatology` and the root files; G3
estimation; G4 I/O and data; G5 SH core and filters; G6 chains, basins and plots.

| Item | Settled convention | Source |
|---|---|---|
| Help sections | `Inputs`, `Outputs`, `Options`, `Example`, `Error identifiers`, `References`, exact spelling, each once, none after the footer; order not prescribed | stated, `tools/help_audit.py` |
| Footer | `Developed by Matthias Weigelt with the help of Claude (<model>), <date> (v<x>)`, version = when written | stated, CLAUDE.md §2 |
| Identifiers | `shLowLevel:<fn>:<reason>`, `<Class>:<method>:<reason>`, `shAnalysis:setup:/demo:`; raiser owns and documents; private fetch lanes raise `downloadData`'s | stated, `error_id_audit.py` |
| Validation | one `arguments` block; R2021a minimum | stated, CLAUDE.md §2 |
| Name-value names | PascalCase | stated, `nv_casing_audit.py` |
| Indexing / angles | `C(n+1,m+1)`; geocentric latitude; `legendreALF` radians, others degrees (`latDeg`) | stated + inferred |
| Time | monthly epochs are mid-month decimal years (double) | stated, CLAUDE.md §2 |
| Constants | GM 3.986004415e14, R 6378136.3 m, f 1/298.257223563, overridable | stated |
| Unit suffixes | `Km`, `Deg`, `Sec` in option names | inferred (majority) |
| Line length | 100 | default |
| Printing | only as the function's job or behind `Quiet`/`Verbose` | default |
| Dependencies | base MATLAB only | stated, gated |
| Interface changes | SemVer; deprecated name kept one release with a `…Deprecated` warning and a help note naming the version | stated + inferred (`Omega`, 10.4.0) |

## 3. Findings

Fix class: **T** text, **R** internal rename, **S** structural (expressions unchanged), **I**
interface (needs a deprecation path). Every **I** proposal keeps the old name for one release.
Every proposal is bit-identical, except where it is marked "needs a numerical change, not
proposed here".

### 3.1 High

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| A-001 | I | +shLowLevel/shGaussianWeights.m:9-13,49; shGaussianFilter.m:12-14; callers shFanFilter.m:30-34, oceanRMS.m:106 | Option `R` is the sphere radius in **km** (6378.1363). The other 38 declarations of `R` are in **m**. `shGaussianFilter(C,S,300,R=6378136.3)` runs and smooths nothing. Callers convert by hand (`opts.R/1e3`). | Add `RadiusKm` (default 6378.1363). Deprecate `R` there (`shLowLevel:shGaussianWeights:RDeprecated`). shFanFilter and oceanRMS pass `RadiusKm`. |
| A-002 | I | bprCompare.m:81-82 vs kernelFactors.m:99-100, shSynthesis.m:129-130, shSynthesisGradient.m:188-189, shAnalysisGrid.m:117-118, seaLevelFingerprint.m:82 (13 declarations) | Water density is `rho_water` in 13 places and `RhoWater` in bprCompare. bprCompare's `G` is gravity, but in geodesy G is the gravitational constant. | Decide the spelling once. Cheapest: bprCompare `RhoWater`→`rho_water`, `G`→`Gravity`, old names deprecated. If PascalCase is preferred toolbox-wide, record that as a decision and rename `rho_water`/`rho_ave`. |
| A-003 | I | normalFieldCS.m:24-29,61-64; shCoefficients.m:803-816 (subtractNormalField) vs ellipsoidRadius.m:58-59, shSynthesis.m:137-138, shCoefficients synthesis/map/toGrid/gradient | The ellipsoid is `a`/`f`/`omega` in two places and `SemiMajorAxis`/`Flattening` in nine. The single letters are not PascalCase. | Add `SemiMajorAxis`, `Flattening`, `AngularVelocity`. Deprecate `a`, `f`, `omega`. |
| A-004 | I | designFilter.m:26-27,78 vs shAnalysisGrid.m:35-40,120, shCoefficients.m:2133,2174 | `Kaula` is the RMS constant K (default 1e-5) in designFilter but a multiplier of 1e-5/n² (default 0) in shAnalysisGrid and `analysis`. `Kaula=1` in designFilter gives a prior 1e5 times too weak. | In designFilter rename to `KaulaRMS` and deprecate `Kaula`. Until then, the help says "K itself, NOT shAnalysisGrid's multiplier". |
| A-005 | I | synthesisPoints.m:63-65,123-124 vs kernelFactors.m:13-14, shSynthesis.m:31-32 | `Quantity` is `"disturbance"`/`"anomaly"` here and `"gravity_disturbance"`/`"gravity_anomaly"` in every other synthesis function. A value copied over is refused. | Accept the long names too and map them onto the existing cases. Deprecate the short names later. |
| A-006 | I | shCoefficients.m:1321,1460,1472 (`Index`); readSINEX.m:102 vs shCoefficients.m:1940,1954,1984,1996, designFilter, mcPropagate, compareSeries, basinScaling (`Idx`) | The shIndex struct is `Index` in errorMap, vdkApply and readSINEX but `Idx` in seven other declarations, within one class. | `Index`→`Idx`, deprecating `Index`. |
| A-007 | I | shCoefficients.m:1300,1320 (`Covariance` matrix); neqCombine.m:104 (`Covariance` **logical**) vs shCoefficients.m:1789,1804,1995, regionalNEQ.m:194, mcPropagate.m:64 (`Cov`) | The coefficient covariance is `Covariance` in errorMap and `Cov` elsewhere. In neqCombine, `Covariance` is a logical meaning "return Cx". | errorMap: `Covariance`→`Cov`. neqCombine: `Covariance`→`ReturnCov`. Deprecate both old names. |
| A-008 | I | backgroundErrorCov.m:50,99; shSeries.m:2698,2704 vs estimateVAR.m:32, kalmanChain.m:98, regionalKalman.m:132, regionalProcessModel.m:58; buildNoiseCov.m:69, tvANSFilter.m:134 | `Shrink` is additive diagonal loading (s ≥ 0) in four lanes. In backgroundErrorCov it is the convex blend that buildNoiseCov and tvANSFilter call `Shrinkage`. | backgroundErrorCov and its shSeries wrapper: `Shrink`→`Shrinkage`, deprecating `Shrink`. |
| A-009 | I | kalmanFilter.m:105,322; regionalKalman.m:249,614,665 | Output field `negLogLik` holds −2 log L. The help says so, but the name says half that. | Add `minus2LogLik`. Keep `negLogLik` as a documented alias, deprecated next MINOR. Rename internal `nll` to `m2ll`. |
| A-010 | I | readTN13.m:14-18 vs readTN14.m:25-31, parseGraceFilename.m:22 | The sibling readers name the same fields differently: interval `t0/t1` vs `epochStart/epochStop`; sigmas `sigC10/sigC11/sigS11` vs `sigmaC20/sigmaC30`. | readTN13 adds `epochStart`, `epochStop`, `sigmaC10`, `sigmaC11`, `sigmaS11`. The old fields stay as aliases for one release. Move shCoefficients.m:506-508 to the new names. |
| A-011 | I | readMascon.m:41,44; readTN13.m:15; readTN14.m:27 (`epoch` (T,1)); gridScaling.m:202 (`info.epochs` = a **count**) vs readGrid.m:48, gravisL2B, shSeries (`epochs` vector); readMascon `name` / readDDK `W.name` / readLoveNumbers `info.source` vs readGrid/readBasin `info.file` | An epoch **vector** is called `epoch` in three readers. In gridScaling `epochs` is a count. The file read has three field names. | Vectors become `epochs`, counts `nEpochs`, files `file`. Add the new fields and deprecate the old ones. |
| A-012 | I | twsChain.m:244 (`amplitude`, `phase` [rad]); oceanChain.m:327 (`ampAnnual` [mm]); seaLevelBudget.m:109 (`annualAmp`, `annualPhase` [day of year]); compareSeries.m:228 (`ampRatio`, `phaseLagDays`) | The annual amplitude has three field names; the annual phase has two units (rad, day of year). | Adopt `annualAmp`/`annualPhaseDay` (unit in the name) in the tws and ocean chains, beside the old fields, and deprecate the old ones. Until then each help names its sibling. |
| A-013 | R+T | shCoefficients.m:642-656,694-695 (synthesis); shClimatology.m:243-257,272-273 (amplitudeMap); +shLowLevel/shSynthesis.m:1,4,6; shAnalysisGrid.m:1,5,8 | The most-used synthesis entry points take `latVec`/`lonVec` and never say degrees (the code does `deg2rad`). Their `lat`/`lon` outputs have no unit. Every sibling uses `latDeg`/`lonDeg` with "[deg]". | Rename to `latDeg`/`lonDeg` (internal: positional). Add Inputs rows "latDeg (1,:) double [deg], geocentric unless LatType", and mark the outputs [deg]. |
| A-014 | T | kalmanChain.m:53-64,202-206; bridgeGaps.m:21-25,58-62 | `scale`, `offset` and `sigma` mean different things in the two files, and kalmanChain refers the reader to bridgeGaps. kalmanChain maps R→B (B ≈ sR+o); bridgeGaps maps B→R with a plain mean offset. bridgeGaps' sigma is the fill error; kalmanChain's is B's own noise. | One sentence in each help naming the direction and the meaning of the other file's fields. |
| E-001 | T | README.md:171-198; Contents.m:33-39 | **The quick start fails as typed.** After `cd shAnalysis`, `shSeries.read("GSM-2_*.gfc")` finds no files. Downloaded ITSG files are named `ITSG-Grace…`, and GAX files sit in `series/GAX/GAD`. ESM has no download source. `readLoveNumbers` needs `downloadData("loveNumbers")` first, which is never called. In Contents.m `B` is undefined. | Start with `shLowLevel.downloadData("itsg","all"); …("gax"); …("loveNumbers");`, then `shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"))` and `fromFolder(fullfile(dataFolder(),"series","GAX","GAD"))`. Mark the ESM line "by hand, <pool>/ESAESM (docs/DATA_POOL.md)". In Contents.m add `B = dts.basinKernel(shLowLevel.readBasin("Elbe"));`. |
| E-002 | T | shSeries.m:702-706; shCoefficients.m:361-362 (fan); also shCoefficients.m:77-78,158-159,198-199,947-948,982-983,2124-2127 | `fan` lists `rOrdKm` before `rDegKm`, the reverse of the signature, so the radii get swapped with no error. Six more methods list their inputs in reverse order (S before C, b before a, lon before lat). | Put every Inputs list in signature order. Syntax `OUT = ts.fan(RDEGKM, RORDKM)`. |
| E-003 | T | shSeries.m:1655-1657 (vs basinDeconvolve.m:16-23) | basinAverage's `Ridge` reads as absolute. It is relative: lam = Ridge·‖A‖₂. | "Ridge (0) relative Tikhonov parameter: lam = Ridge*norm(A,2), added as lam^2 to the normal matrix (shLowLevel.basinDeconvolve)". |
| E-004 | T | shSeries.m:1636-1643,1671-1676 | With `Deconvolve=true`, the averages come from the data stored in `Op`, not from this object, so `tsOther.basinAverage(B, Deconvolve=true, Op=op)` returns the basins of the series that made `op`. `Deconvolve` is listed under Inputs; `B` is not documented. | Inputs: `B (P x K) double basin kernels, shIndex(ts.nmax) order`. Move `Deconvolve` to Options with the sentence "…the averages come from the data in Op…". |
| E-005 | T | shSeries.m:1694-1733,1761-1762; shCoefficients.m:1129-1131 vs 682-684 | `toGrid` (both classes) and `map` default to `LatType="geodetic"`. `synthesis`, `gradient`, `deformation`, `analysis` and the leakage methods default to geocentric, the toolbox convention. shCoefficients.toGrid says it "synthesizes exactly as g.synthesis does"; shSeries.toGrid gives no warning. | shSeries.toGrid Inputs: "latDeg [deg], GEODETIC unless LatType="geocentric"", with shCoefficients' warning paragraph. shCoefficients.toGrid: "exactly as g.synthesis, except LatType defaults to geodetic". synthesis help: "(toGrid/map default to geodetic)". |
| E-006 | T | demo_shAnalysis.m:69-72 (48-50,128) | `casesFailed` says "ask for the report struct". There is none: the output is the registry, with no status. | "Raised only when nargout == 0; with an output, failures are only printed (the registry carries no status). Use StopOnError=true to catch them." |
| E-007 | T (or code) | setup_shAnalysis.m:69-72 vs 288-292 (DryRun 265-268) | The help says a given `DataPool` "is used for this call". A real run stores the preference and then probes without the argument, so an env `DATAPOOL` wins. The summary then shows the env pool, and DryRun and a real run disagree. | Pass `DataPool = opts.DataPool` to both probes, as DryRun does. Otherwise document the precedence. |
| E-008 | T | README.md:148 | The Layout says setup does "downloads". It has downloaded nothing since v8.0.0, as README:33-34 itself says. | "path, saved path, data catalogue (downloads nothing), data locations, doc search index". |
| E-009 | T | regionalProcessModel.m:32,36,67,134; regionalKalman.m:143 | `GroundNoise` is a standard deviation (the code squares it). The error text at :134 and the help at :32 call it a variance. | Change :134 and :32 to "standard deviation [m EWH]". regionalKalman:143 and :67: "pointwise standard deviation of the ground noise [m EWH]". |
| E-010 | T | buildCondFun.m:83 | The example passes the readLoveNumbers **struct** as `kn` (a double). | `LN = shLowLevel.readLoveNumbers(lovePath); kn = LN.kn;` |
| E-011 | T | regionalBasis.m:251-252 | The example `M.Proj * [C; S]` has mismatched dimensions, and its comment is wrong. | `ewh = M.Proj * shLowLevel.vecFromCS(C, S, idx);` |
| E-012 | T | regionalBasis.m:255-256 (code :330) | `missingRegion` is documented for rbf/slepian, but it is raised for every Type except "sh" (mascon too). | "Type other than "sh" without a region". |
| E-013 | T | rtsSmoother.m:29,45-50 | The `filt` Inputs line stops mid-sentence. Its continuation (StoreCov must be full or matfile) sits under the `Functionals` option. | Join 45-50 to line 29. |
| E-014 | T | downloadData.m:43-45; private/fetchGravIS.m:13 (setup_shAnalysis.m:89-91 likewise) | It says GravIS files land "where twsChain, gravisL2B, greenlandChain and antarcticaChain look". Not true: with `gravisFolder=""` they use the shipped frozen copy (gravisL2B.m:96-98); no library code reads `dataLocation("GravisFolder")`. | "…into dataLocation("GravisFolder"). The chains do not look there on their own: pass that folder as GRAVISFOLDER (GravisFolder= in obpChain, oceanChain)". |
| E-015 | T | downloadData.m:18-19,198-199; private/fetchITSG.m:173-183 | `info.missing` is documented as "months the server did not offer". A bare catch also puts timeouts, proxy errors and parse failures there, without the promised `updateFailed` warning. | Document it as "not obtained, whether not offered or failed". Changing the behaviour is a code decision (see §11). |
| E-016 | T | shReadGFC.m:9-32 vs 54-71 | Two output lists that disagree: sigma "formal or calibrated" vs "formal"; variableTerms types; `modelname` only in one. No Inputs; "See SHEVALGFCT" has no prefix. | Fold "MODEL fields:" into one Outputs. Add Inputs. Change to `See also shLowLevel.shEvalGFCT`. |
| E-017 | T | writeGrid.m:6-8 | "readable back by shLowLevel.readMascon (roundtrip-tested)". readMascon only finds lwe_thickness/lwe/water_thickness/ewh, so the default `Name="field"` raises `readMascon:unknownLayout`. readGrid is the inverse, and the help never names it. | "…readable back by shLowLevel.readGrid (any Name); readMascon too when Name is "lwe_thickness"". Add See also readGrid. |
| E-018 | T | safeMove.m:8-9 | "The fetch* functions … are gone; shAnalysis downloads nothing". False since v9.1.0: seven private fetch lanes call it. | "It is the swap step of every shLowLevel.downloadData lane." |
| E-019 | T | tvANSFilter.m:76-77 vs 327 | `op.Xfres` is "filled by the caller"; the function fills it itself. | "Xfres (P x T) double the filtered residuals (Xf − model)". |
| E-020 | T | diffSpectrum.m:22-24 vs shDegreeRMS.m:7 | diffSpectrum's "degree amplitude" is the dimensionless degree RMS. shDegreeRMS's `degAmplitude` is R × that, in m (a factor 6.4e6). | "amp1 … dimensionless degree RMS (shDegreeRMS's degRMS, NOT its degAmplitude)". |
| E-021 | T | gravisRegionChain.m:24 (greenlandChain.m:61-62, antarcticaChain.m:45-46 point to it) | `rep.trendGrid` is documented in "[cm/yr EWH]". It is the trend of an `'ewh'` synthesis in **m** (line 143), and `local_mass` treats it as m. | "[m/yr EWH]". |
| E-022 | T | obpChain.m:34,112; oceanChain.m:19,54-55 | The help sends GAD/GAA to `<dataFolder>/series/GAX`. fetchGAX writes to `series/GAX/<product>` (fetchGAX.m:54), and seriesFiles does not recurse, so the documented folder finds nothing. | "<dataFolder>/series/GAX/GAD" (and …/GAA). |
| E-023 | T | greenlandChain.m:73; antarcticaChain.m:51 | Both examples pass `OceanMask=@(la,lo) abs(la)<60`, the pure latitude band that greenlandChain:47-52 warns against (≈5 Gt/yr bias). antarcticaChain's example has `kn` undefined. | Use the oceanChain form `@(la,lo) abs(la)<=66 & ~yourLandFcn(la,lo)` and add the `kn` line. |
| E-024 | T | greenlandChain.m:52-53 | A sentence breaks off ("…reproduces the headline") and runs into the next option. | Finish it: "…the headline number." |
| E-025 | T | plotBasinSeries.m:12-13 | It says to pass `out.c` from basinDeconvolve as the "basin averages". `out.c` holds the K×T span coefficients; the averages are `avgHat` (the demo passes those). | "(e.g. avgHat(k,:).' from shLowLevel.basinDeconvolve, sigma out.sigma(k,:).')". |
| E-026 | T | leakageCorrect.m:121-123,327 | The help and the `noOperator` message offer "a weight vector" as a filter. filterSpec refuses numeric input (filterSpec.m:111-112). | Delete "or a weight vector" in both places. |

### 3.2 Medium

**A Naming**

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| A-015 | I | shSeries.m:2384-2399 (combineCenters `Tolerance` and `Tol` in one call); compareSeries.m:85 `MatchTolerance` (0.02) vs `Tolerance` (0.05) in 22 places; basinScaling.m:96 and shSeries.m:1221-1222,1255 hard-wired 0.05 yr | Epoch matching is `Tolerance` almost everywhere, with one `MatchTolerance` and two hidden literals (minus, basinScaling). | compareSeries `MatchTolerance`→`Tolerance` (deprecated). Document the fixed 0.05 yr in the minus error text and in the basinScaling help. Keeping `Tol` = convergence and `Tolerance` = epochs is consistent; say so in the glossary. |
| A-016 | I | leakageCorrect/gridScaling/leakageDataDriven `Algorithm`; leakageDataDriven.m:215 `Method`; hydroExtremeIndex.m:128 `Mode`; shSynthesis/shAnalysisGrid/synthesisPoints `Method`; poleTideConvert/buildNoiseCov/buildSignalCov/shSynthesisGradient `Mode`; shSeries.mean `Estimator` | The choice-of-variant vocabulary is inverted between lanes. `Method` is a compute path in synthesis, a scientific variant in leakageDataDriven; `Algorithm` is a compute path in leakage; `Mode` means four things. | Record a rule: `Algorithm`/`Method` = compute path, `Mode` = output shape (grid/points). When touching a lane, rename hydroExtremeIndex `Mode`→`Method` and leakageDataDriven `Method`→`Variant`, with deprecation. |
| A-017 | I | kalmanChain.m:163-166,275 `SecondNoise` (per-degree **sigma**) vs `NoiseCov` (variances); designFilter `Noise` (P×P covariance); sensitivityKernel `Noise` (covariance or sigma vector); `NoiseSigma`, `NoiseLevel` (sigmas) | Seven noise options with three different kinds of value. | kalmanChain `SecondNoise`→`SecondSigma` (deprecated). In every help, state "sigma" or "covariance" in the first words. |
| A-018 | I | gravisDataFolder.m:1; dataFolder.m:1; dataLocation("GravisFolder"); testDataDir.m:1,19 | There are two "GravIS folders": the shipped copy (`gravisDataFolder`) and the pool's (`dataLocation("GravisFolder")`). testDataDir alone says "Dir" and returns char. | `gravisDataFolder`→`shippedGravisFolder` (deprecated alias). H1: "the frozen GravIS copies shipped with the toolbox (not the pool's GravIS folder)". Document testDataDir's char output. |
| A-019 | I | downloadData.m:133-140,321-333,444; safeMove.m:30-35,63-64; private/fetchFileSet.m:22-23, fetchGAX.m:25, httpFetch.m:26-28 | `Pause` is the wait between downloads in downloadData but the first backoff in safeMove (which httpFetch calls `BaseDelay`). downloadData passes `Pause` on as `PauseSec`. `Retries` counts retries; `MaxTries` counts attempts. The `Sec` suffix is used only in places. | downloadData `Pause`→`PauseSec`, `Retries`→`RateLimitRetries`; safeMove `Pause`→`BaseDelay`; each deprecated. Private: fetchICGEM `Pause`→`PauseSec`, `List`→`Catalogue`; fetchGAX `Listing`→`FileList`. |
| A-020 | I | combineCenters.m:45-47,304 (`s2`, `weights`) vs neqCombine.m:48-50, kalmanChain.m:189 (`sigma2`, `w`) | The VCE variance factors have two field-name sets. | combineCenters adds `sigma2`/`w`, with the old names as aliases. |
| A-021 | R | buildNoiseCov.m:1-3,34; buildSignalCov.m:1-3,27,55,93; vceRescale.m:1-4,35 | `N` names a noise **covariance** here but a **normal matrix** in every NEQ function of the same lane: the inverse kind of object. | Rename to `noiseCov` / NOISECOV; formulas `S (S + Cn)^-1`. |
| A-022 | T | estimateVAR.m:12,39; regionalProcessModel.m:18,26,41; buildCondFun.m:21,57-61; kalmanFilter.m:96 | Symbol overload within single helps. `B` is the VAR transition, the basis struct and the companion matrix; `T` is the taper and the basis map in one paragraph. | Write `Phi_1` in formulas ("Kurtenbach's B"), and `B.T` for the basis map. |
| A-023 | R | legendreALF.m:1,27-29,41 | The only radians routine names its argument `lat`; every other `lat` is degrees, and its siblings say `latRad`. | `lat`→`latRad`. |
| A-024 | R | eofSeparate.m:1,26,69 | Positional `R` (residual stack) is the toolbox's radius name. | `R`→`resid`. |
| A-025 | T | shIndex.m:1,8-10,22-26 (field `Lmax`, `minDegree`; option `Nmin`); tvANSFilter.m:44,103; synthesisMatrix.m:14-15 | The maximum degree is `Lmax` in the shIndex struct (29 readers) and `Nmax` everywhere else. | Rename only the positional argument to `nmax`. The help states "Lmax (field) = Nmax; minDegree (field) = the Nmin option". |
| A-026 | R | oceanRMS.m:105,126 | The local `erodeMask` shadows the public `shLowLevel.erodeMask` with different semantics. | Local → `openOceanPoints`. |
| A-027 | I | shClimatology.m:137 `eval` vs shCoefficients.m:1516 `evalAt` | The same operation has two names, and `eval` shadows the built-in. | Add `shClimatology.evalAt`; deprecate `eval` (callers kalmanChain:435,476,714, regionalKalman:551,823). |
| A-028 | I | shSeries.m:619-622,687,694-697 (trendBreaks) | Output fields are asymmetric: `trend1C/S`, `hingeC/S`, but `F/pValue` (cosine) beside `FS/pValueS`. | Add `FC`/`pValueC`; deprecate `F`/`pValue`. |
| A-029 | T | shSeries.m:1630/1647, 2583/2600, 1808/1828 | The diagnostics output is `info` in most methods, `rep` in kalman and `out` in basinAverage/regionalKalman, while `out` is the returned shSeries everywhere else. | Name it `info` in help and code (positional, so no API break). |
| A-030 | R | shReadGFC.m:163-307,343 | The bulk parser uses unreadable names (`kk`, `Gv`, `Gn`, `ki`, `nc`, `J`, `w`, `uw`, `tc0`, `N2`). `isV2f`/`isV2` test one fact two ways. | `recordKeys`, `groupValues`, `groupWidths`, `iKey`, `nCols`, `groupText`, `lineWidths`, `firstEpochCol`, `nRec`; one `isIcgem2`. |
| A-031 | R | obpChain.m:106, oceanChain.m:180 `missingKn` vs gravisRegionChain.m:85, twsChain.m:114 `noKn` | The same failure has two reason names. | `noKn` everywhere; document the old id as an alias for one release. |
| A-032 | I | leakageCorrect.m:223 `Mask` (logical), leakageDataDriven.m:212 `Mask` (fractional catchment function), compare*/spatialStats `Mask` (logical selection) | One option, two classes and semantics. A fractional mask passed to leakageCorrect is binarised silently. | Help: leakageCorrect "non-zero counts as inside"; leakageDataDriven "fractional allowed, unlike leakageCorrect's logical Mask". |
| A-033 | I | oceanChain `CoastBufferKm`, oceanRMS `MinDistanceKm`, erodeMask positional `bufferKm`, evalMask/basinKernel `BufferKm` (negative = shrink) | The coast-erosion distance has three names, and BufferKm's sign convention is the opposite of erodeMask's. | One line per help: "same quantity as …"; state the sign. |
| A-034 | I | plotSHSpectrum.m:60 (`Units`, 'mm'/'m', unvalidated), plotBasinSeries `Units` (label), bprCompare `Units` (input unit) | One name, three meanings. In plotSHSpectrum, `Units="cm"` labels metre values as cm. | plotSHSpectrum: `mustBeMember(opts.Units,["mm","m"])` (rejects only already-wrong calls). |

**C Structure**

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| C-001 | S | shReadGFC.m:1-566 (McCabe 116) | Two complete parsers in one body. The legacy branch (312-426) is not indented, and the column rules are written twice. | `parseGfcHeader` (130-148), `parseGfcBulk` (149-309, with `parseRaggedGroup` 194-218), `parseGfcByLine` (311-427), `assembleStatic` (433-443), `warnIfTruncated` (445-485), `warnBadRecords` (486-497), `assembleVariableTerms` (506-541), `referenceConstants` (543-564). |
| C-002 | S | regionalKalman.m:351-617 (55) | 267 code lines. | `checkKalmanInputs` (378-421), `basisProcessModel` (424-454), `solutionObservations` (459-487), `recordObservations` (488-509), `gridRecords` (514-526, shared with kalmanChain 402-423), `packSeries` (559-576), `regionOutputs` (579-604). |
| C-003 | S | kalmanChain.m:254-515 (53); secondCalibration 587-670 (22) | Six chain steps in one body. | `chainProcessModel` (294-316), `solutionObservations` (321-343), `neqObservations` (345-393), `epochGrid` (402-412), `addSecondObservations` (424-445), `chainReport` (498-514). Hoist the duplicated `delete(filt.covFile)`. In secondCalibration: `checkSecondNoise` (604-614), `calibrateByDegree` (646-662). |
| C-004 | S | regionalBasis.m:300-485 (45) | Validation, region setup and the column builders in one body. | `checkBasisOptions` (330-372), `regionOnGrid` (375-398), `slepianColumns` (408-432), `nodeColumns` (434-469). |
| C-005 | S | kalmanFilter.m:143-328 (44) | Two update branches, and the QC-reject block written twice (243-248, 285-290). | `solutionUpdate` (220-268), `neqUpdate` (270-303); one local `storeEpoch`. Keep the storage writes in the loop (Pf is T·(pP)²). |
| C-006 | S | combineCenters.m:88-309 (41) | | `checkCenters` (96-130), `noiseShapes` (135-166), `matchEpochs` (169-186), `coefficientStacks` (189-199), `vceMonth` (214-254), `interCenterCorr` (271-285). |
| C-007 | S | neqAddCoefficients.m:98-198 (37); neqCombine.m:99-206 (35); estimateVAR.m:138-303 (36) | Each mixes validation and the computation. | neqAddCoefficients: `normalEquationFrom` (105-126), `checkObservations` (135-162), `extendIndex` (165-178). neqCombine: `normaliseContributions` (117-149), `vceIterate` (163-191). estimateVAR: `empiricalCovariances` (166-198), `solveBlocks` (205-222), `yuleWalker` (223-256), `companionCovariance` (287-300). |
| C-008 | S | private/fetchITSG.m (48); private/fetchICGEM.m:1-198 (43), 239-407 (43); downloadData.m (39) | Long lanes. | fetchITSG: `resolveMonths` (50-100), `fetchOneFile` (147-184). fetchICGEM: `fetchSelections` (36-109), `resolveCatalogueRow` (110-151), `fetchModel` (152-198). downloadData: `mergeLaneReport` (433-435, 471-473, 482-484, 493-495), `laneOptions`. |
| C-009 | S | readSINEX.m:100-269 (47); readLoveNumbers.m:120-278 (36); readDDK.m:98-199 (34) | Long readers. | readSINEX: `scanSinexBlocks` (131-216), `assembleMatrix` (222-235), `parseStatistics` (241-253), `neqToCovariance` (256-265). readLoveNumbers: `parseLoveTable` (159-194), `applyDegreeCoverage` (207-237), `shiftDegree1Frame` (239-272). readDDK: `readDDKByName` (103-136), `readDDKAscii` (147-179), `truncateFilter` (185-198). |
| C-010 | S | shSynthesis.m:223-305 (36); shAnalysisGrid.m:177-284 (34) | The uniform-grid test is written twice as complementary inequalities; the sphere/ellipsoid reduction is written twice. | shSynthesis: `resolveMethod` (280-305), `reduceRow` (both loop bodies). shAnalysisGrid: `analyseRings` (177-231), `analyseScattered` (233-284). |
| C-011 | S | tvANSFilter.m:1-382 (32); rotationExcitation.m:176-206 (26) | | tvANSFilter: `noiseShape` (172-199), `blockEigen` (235-280), `constrainedSigma` (337-367). rotationExcitation: `resolveEarth` (176-206). |
| C-012 | S | setup_shAnalysis.m:1-365 (34) | | `rejectRemovedOptions` (204-225), `dryRunSummary` (263-287), `setDataLocations` (321-345). |
| C-013 | S | shSeries.m:74-228 constructor (23); removeGIA 899-1079 (21); mean 435-465 | | `fromCoefficientArray` (131-183), `fromStacks` (186-226); `giaToSeriesConstants` (984-998), `giaRateSigma` (1007-1025), `addGiaRateSigma` (1044-1074); `modelWindowMean` (435-465). |
| C-014 | S | oceanChain.m:222-247 (20); hydroExtremeIndex.m:190-278 (34, nesting 4); compareSeries.m:231-267 (33); standardChain.m:168-212 (30) | | `local_separateLandLeakage`; `doyClimatology` (192-225), `monthlyClimatology` (227-251); `plotComparison`; `applyCorrectionTable`; delete the unused `say` (standardChain 156-157). |
| C-015 | S | McCabe 16-27: regionalNEQ (27), neqClimatology (26), backgroundErrorCov (26), buildNoiseCov (24), neqConvert (22), fitDeterministicModel (22), buildCondFun (21), rtsSmoother (17) | | Split points as listed by G3: neqClimatology `readMonths`/`deviationCov`/`assembleTheta`/`toClimatology`; backgroundErrorCov `matchEpochs`; buildNoiseCov one `orderParityBlocks` (89-97 = 138-146); neqConvert `rescaleConstants`/`shiftTide`; fitDeterministicModel `huberFit`/`coefficientSigmas`; buildCondFun `spatialWeight`; regionalNEQ `neqKind`; rtsSmoother `fixedLagPass`. |
| C-016 | S | the synthesis-stack loop: gravisRegionChain.m:126-135, obpChain.m:161-169, oceanChain.m:265-273,359-365, twsChain.m:220-227, shSeries.m:2192-2202,2271-2279 | One loop, seven copies. | private `synthesizeEwhStack(Cs,Ss,GM,R,lat,lon,kn)`. |
| C-017 | S | `resolveFilter` leakageCorrect.m:421-439 = leakageDataDriven.m:400-418 = gridScaling.m:224-242; basin GeoJSON lookup and harmonic design matrix (gravisRegionChain.m:97-108,138; twsChain.m:176-187,233; oceanChain.m:285) | Copies that differ only in the error id. | private `resolveLeakageFilter(F,nmax,errId)`, `resolveBasinFile`, `harmonicDesign`. |
| C-018 | S | `writeSidecar` writeGFC.m:89-102 = writeGrid.m:121-134 = writeFrames.m:99-112; `tern`/`ternary`/`stringIf` in 9 files; climatology series kalmanChain.m:706-719 = regionalKalman.m:815-828; mask grid points in regionalBasis/regionalProcessModel/regionalKalman; N/b normalisers in neqCombine/neqAddCoefficients/regionalNEQ | Copied helpers drift. The three N/b normalisers already behave differently. | private `writeSidecar.m`, `ternary.m`, `climatologySeries.m`, `maskGridPoints.m`. Unify `neqFromStruct` only after the behaviour difference is decided. |
| C-019 | S | private: retry forwarding in 9 places; mirror→verify→swap block in 6 lanes (fetchDDK 42-86, fetchGravIS 90-132, fetchLoveNumbers 57-96, fetchMascon 59-100, fetchTN 53-113, fetchITSG 147-184) | Silent differences between the copies (fetchITSG warns nothing; fetchTN re-verifies). | `retryOptions.m`, `fetchVerifySwap.m`. Unifying the behaviour is a decision. |
| C-020 | S | shClimatology.m:384-409,164-207 (`componentRow`) | Sigma rows are found by substring-matching display labels, which depends on test order. Renaming a label silently drops the sigmas. | Pass the row index explicitly from each accessor, as `periodic` does; delete `componentRow`. |
| C-021 | S | parseGraceFilename.m:94-97; gravisL2B.m:118,123; private/addGADFolder.m:26,30 | Year/day-of-year → decimal year is written in five places with two conventions. gravisL2B and addGADFolder carry an identical lambda. | private `yyyydddToYear` for the identical pair; merging the conventions needs a numerical change, not proposed here. |

**D Interface**

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| D-001 | I | antarcticaChain.m:1, greenlandChain.m:1, twsChain.m:1, gravisL2B.m:1 (positional `gravisFolder`) vs obpChain.m:90, oceanChain.m:159 (`GravisFolder=`); gravisDataFolder.m:8-10 says "pass gravisFolder=" | The same input has two calling forms. | Add `GravisFolder=` to the positional chains and keep the positional argument. Fix gravisDataFolder's help. |
| D-002 | I | gravisRegionChain.m:195-196, twsChain.m:246-247, oceanChain.m:332 vs standardChain.m:254-256, obpChain.m:198 | Across chains, `rep.version` is a struct in three and a string in two. `steps` is a row in some and a column in others. | One form (struct `version`, row `steps`), shipped with a release note. Meanwhile, state it in each help. |
| D-003 | I | obpChain.m:97, oceanChain.m:171 `Quiet=true` vs the others `false`; `SpanEnd` 2023.099 / Inf / [] | The defaults surprise a user moving between chains. | Document "[] = no cut (Inf)". Aligning `Quiet` is a default change and needs its own release note. |
| D-004 | I | obpChain.m:125, oceanChain.m:193 | GM and R are literals; the sibling chains expose `GM`/`R` options. | Add the options with the same defaults (bit-identical at default). |
| D-005 | I | compareSeries.m:233, compareSolutions.m:94 (`figure`); taylorDiagram.m:52 (gca, no `Ax`) | The compare functions compute and plot, and always open a new figure. taylorDiagram alone has no `Ax`. | taylorDiagram `Ax` (default [] = gca). Document "Plot=true opens a new figure". |
| D-006 | T | compareSeries.m:8-9,129 vs compareSolutions.m:66-69 | Sibling functions treat GM/R differently, and the comment at :129 says compareSeries does what it does not. | Fix the comment; add "See also compareSolutions (rescales instead)". |
| D-007 | I | gridHandover.m:1-2 | 13 required positionals, public, with two callers. | Mark it as an internal helper of the two toGrid bridges, or move `units…nmin` into one `meta` struct. |
| D-008 | I | shSeries.m:1105-1121 (compare); shCoefficients.m:270,625,633 (compare/spectrum/triangle) | `varargin` pass-through in public methods, against the WP7 pattern (declared options, forwarded). | Declare the lane options without defaults and forward them with `namedargs2cell`. |
| D-009 | I | shSeries.m:74-183 | The object-array constructor form ignores every name-value option silently. | Help: "Options apply to the raw-stack form only". Optionally refuse them with `shSeries:shSeries:badInput`. |
| D-010 | I | shSeries.m:204,212-220 | In the raw-stack form, sigma stacks and `Names` of the wrong size pass, and are then attached to the wrong epochs. | Validate the sizes (this rejects only already-wrong input). |
| D-011 | I | shSeries.m:2254-2264 (leakageDataDriven drops `Algorithm`); shSeries.m:526-533 (climatology drops `HuberK`, `MaxIter`) | The wrappers drop lane options that their siblings forward. | Forward them without defaults, as "(lane default)". |
| D-012 | T | shSeries.m:2468,2779,2825 vs 2752-2753,2958-2959 | regionalBasis, basinKernel and sensitivityKernel use the lane's R, not `ts.R`; the other methods pass `ts.R`. Passing it needs a numerical change, not proposed here. | Help: "R (lane default 6378136.3 m, NOT ts.R)". |
| D-013 | I | legendreALF.m:1-41; shEvalGFCT.m:1,44; shSpectralCrossover.m:1; shGaussianFilter.m:1,25 (`varargin`); poleTideConvert.m:1,79-93 | Public functions without an `arguments` block. A degree latitude in legendreALF gives plausible numbers. | Add the blocks (legendreALF: `mustBeInRange(latRad,-pi/2,pi/2)`). shGaussianFilter gets `opts.R` with the same default. poleTideConvert: note that argument errors name `doConvert`. |
| D-014 | I | shSynthesisDeformation.m:30-32,70-82; seaLevelFingerprint.m:79-80 | The help says `kn`/`hn`/`ln` are REQUIRED, but there is no default, so omitting one gives MATLAB's "Unrecognized field" instead of the documented `missingLoveNumbers`. | `isfield` check raising the documented id (rejects only already-failing calls). |
| D-015 | T | shSynthesis.m:39 (Nmin 0); shSynthesisGradient.m:67 (0); shSynthesisDeformation.m:33 (1); shSynthesisGradientTensor.m:183, synthesisPoints.m:66, shIndex.m:17, designFilter.m:36 (2) | The same option defaults to 0, 1 or 2 across the synthesis family. | Help only: "Nmin (2) — shSynthesis defaults to 0; pass Nmin when comparing". |
| D-016 | T | kalmanChain.m:135-141,269; kalmanFilter.m:146; regionalKalman.m:178,372 | `StoreCov` has three value sets. kalmanChain names "diag" as an outcome that cannot be passed. | Help as G3 proposes. |
| D-017 | I | buildNoiseCov.m:74,126; buildSignalCov.m:64; vceRescale.m:52; fitDeterministicModel.m:96,112; private/fetchICGEM.m:178 | `assert` without an identifier: the caller cannot catch by id, and error_id_audit does not see it. | Add ids (`:badFullCov`, `:sizeMismatch`, `:noRows`, `:badWeights`) and document them. |
| D-018 | I | readDDK.m:100; readLoveNumbers.m:125 vs readSHM.m:71, downloadData.m:323 and about 14 more | The "no truncation" sentinel for Nmax is `[]` in two readers and `NaN` elsewhere. | Accept both; document "[] or NaN". |
| D-019 | R | private/webFetch.m:1,23-43 | Positional timeout and proxy, then `varargin`. On the proxy path the forwarded MaxTries/BaseDelay/Stream are ignored silently. | `webFetch(url, dest, opts)` with declared options. |
| D-020 | I | demo_shAnalysis.m:102-104 | An unknown case id is caught only inside the loop, after earlier cases have run. | Check `setdiff(cases,[reg.id])` before the loop. |
| D-021 | I | readSINEX.m:18-20,399 | Field `sigma` duplicates `sig` "so callers do not break", with no deprecation mark or removal version. | Outputs: "sigma same as sig; deprecated since 5.23.1, removed in 11.0.0". |

**E Help**

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| E-027 | T | shSeries.m:2336,2345-2348 vs estimateDegree1.m:31-49 | The wrapper's help disagrees with the lane on the `ocean` handle form, the default grid, `kn` REQUIRED, and the OceanModel bias. | Copy the lane's statements. |
| E-028 | T | shSeries.m:1971-1974 | The `write` example passes a scalar `FileNames` to a multi-epoch series, which raises `badFileNames`. | `ts.select(1).write(…)`. |
| E-029 | T | shSeries.m:1392-1394; shCoefficients.m:405-414,471-475 | Duplicated Outputs and options described twice (dropNaN, applyTN14 `ReplaceC30`, addDegree1). `Tolerance` is listed under Inputs or missing. | Delete the duplicates; give `tn` an Inputs row; move `Tolerance (0.05) [yr]` to Options. |
| E-030 | T | shSeries.m:733-772,1081-1093 | `applyTN14`/`addDegree1`/`applyDDK` do not document `tn`/`W`. applyDDK accepts "DDK1".."DDK8", files and structs (it calls readDDK itself). | Inputs rows as G1 proposes. |
| E-031 | T | shSeries.m:2407-2411,2510-2513; 2590-2599 | "REC the series rebuilt" (it is a struct); "smoothed series T a" (`T` is nEpochs in this class). | "REC a struct whose Cs/Ss stacks hold…"; "B.T*a". |
| E-032 | T | shClimatology.m:27-30,245-248 | The public read-only properties (biasC…sinSemiS, periods, extra*, coefSigma and its row layout) are undocumented, though used directly. The amplitudeMap syntax line is garbled, with no Inputs. | Property rows; syntax `[A,LAT,LON,PHASE] = clim.amplitudeMap(WHICH, LATDEG, LONDEG, …)`. |
| E-033 | T | shClimatology.m:137-141; shCoefficients.m:1516-1523; poleTideConvert.m:15; readSINEX.m:44 | `epoch` inputs and outputs carry no unit or time scale. | "epoch (1,1) double decimal year (mid-month convention)". readSINEX: "first SOLUTION/ESTIMATE epoch; NaN when Only="estimate"". |
| E-034 | T | demo_shAnalysis.m:47-77; README.md:262; README.md:265-394 | The demo has a footer line before its sections. "The seven opt-in tests" sits above a list of nine. "What is new" stops at v5.27.0. | Delete demo:47; no count in README:262; retitle "Selected headlines v3.0.0 – v5.27.0; later: CHANGELOG.md". |
| E-035 | T | shGaussianWeights/shDegreeRMS/shSpectralCrossover/shGaussianFilter/shDestripe/shEvalGFCT (attribution mid-help); shSynthesis.m:4-8 (no Inputs; GM/R units); shSynthesisGradientTensor.m:26; shEvalGFCT.m:4-9,28-30 (MODEL fields) | Core functions with no Inputs and no units for GM/R, and attribution lines placed before Outputs. | Inputs sections with units, geocentric latitudes and the shReadGFC model fields; move the credits to the end. |
| E-036 | T | shAnalysisGrid.m:21-26; shSynthesisGradient.m:31,33,69; diffSpectrum.m:27-28,66; vdkApply.m:47-48,95; kernelFactors.m:47; legendreALFDeriv.m:14-17 | The Quantity list is incomplete. "G.up" should be DQ.up. `ncross` starts at degree 2. `cholOK` is always true. The Height help breaks off. The derivative reads as "calibrated by least squares" when it is the closed-form identity. | Rewrite each line as G5 proposes. |
| E-037 | T | tvANSFilter.m:38-45,98-103; mcPropagate.m:18-28; writeGFC.m:10-22; runAllTests.m:30-33; vceRescale, threeCorneredHat, fitDeterministicModel (no Inputs); threeCorneredHat.m:20 | Options listed under Inputs as `opts.X`; missing Inputs sections; `P` used for the pair count. | Move to `Options` in the house form `Name (default) class meaning`; add Inputs; write "(N(N-1)/2, 3)". |
| E-038 | T | kalmanChain.m:107-109 vs regionalKalman.m:153-158 | The P×M with M = P "read as full covariance" rule is documented in one of the two lanes that apply it. | Add it to kalmanChain's NoiseCov. |
| E-039 | T | buildCondFun.m:44-46,86 | Is 1100 km ψ0 or the half-width? For exp(−ψ/ψ0) the half-width is ψ0·ln2, and the example passes Psi0Km=1100. | State which; make the example match (check against Kvas eq. 2.120). |
| E-040 | T | regionalNEQ.m:123; regionalKalman.m:145 vs regionalBasis.m:164; threeCorneredHat etc. | `kn` without size or indexing. | Use regionalBasis' line "(>=Lmax+1,1), kn(1) is degree 0". |
| E-041 | T | readLoveNumbers.m:19-20,295; readDDK.m:12-14,93-95,128-131; listICGEM.m:117-120 | Stale since v9.1/9.2: the help points to "download by hand" and to the "retired" fetchLoveNumbers (live again) and fetchITSG (now private). | "fetch it with shLowLevel.downloadData("ddk", n)"; correct the history notes. |
| E-042 | T | readGrid.m:82-86; seriesFiles.m:46-49; seaLevelBudget.m:52; leakageCorrect.m:175-179; obpChain example; vdkApply.m:52-53; synthesisPoints.m:97; shCoefficients.m:1467 | Examples that would not run: getpref unset, wrong file name or folder, an `oc` name clash, undefined variables, and leakageCorrect showing the unregularised call its own help warns against. | Rewrite each as proposed by G4/G6 (dataLocation, downloadData's folder naming, `NoiseLevel=noise`). |
| E-043 | T | parseGraceFilename.m:9-11,20-25,53-56,69,96 | `epochStart`/`epochStop` mean the middle of the first/last day for GRACE names, start/end of day for ITSG and month boundaries for monthly names. ITSG returns productType "GSM", while the help says "unknown". | Document each convention; unifying them needs a numerical change, not proposed here. |
| E-044 | T | readSHM.m:17-18,44-45,99-100,160 | GM/R are NaN when absent (shReadGFC falls back to defaults instead). The keys named in the help are not those matched. | "matched by long_name; NaN when absent (no default)". |
| E-045 | T | writeGrid.m:20-25; downloadData.m:115-118,133-140 | Options with no meaning (Name, Units, LatType, Description). Timeout/MaxTries/BaseDelay omit the List and Proxy behaviour. | One line each. |
| E-046 | T | basinDeconvolve.m:1-54; basinScaling.m:26,74,82 | No Inputs section, and the fields of `op` are not named. The help and messages say `tYears=`/`idx=` for the options `TYears`/`Idx`, and the handle's `t` is an epoch index. | Inputs rows; correct the casing; "@(x, k), k the epoch index into TYears". |
| E-047 | T | oceanChain.m:94-104; seaLevelFingerprint.m:39 | Garbled `SeparateCirculation` help; S is "per unit load" when it is m for the load actually given. | Rewrite as G6 proposes. |
| E-048 | T | legendreCached.m:11-13,24 | No byte cap: one entry at nmax 2190 is about 7 GB and 4 are kept. The help quotes only 47 MB. | State the formula and `legendreCached('clear')`. |

**B Comments**

| ID | Fix | file:line | What is wrong | Proposed change |
|---|---|---|---|---|
| B-001 | T | regionalKalman.m:5-6,113,165,169; kalmanChain.m:115,118; regionalBasis.m:12,82; regionalNEQ.m:33,57,68-69,85; regionalProject.m:16; backgroundErrorCov.m:19; estimateVAR.m:110,234; shSeries.m:1845,1853,2462,2620; bprCompare.m:11; seaLevelBudget.m:15; slepianProject.m:9; fitDeterministicModel.m:154,184; signalVarianceKaula.m:92; dataCatalogue.m:171 | User help cites internal labels a reader cannot resolve: "CLAUDE.md WP8", "HANDOVER D1", "8e", "A34", "WP9 9h", "N-005", PLAN_USER_DATA_LEAN_CI.md (not in the repo). | Keep the tags in footers and code comments. In help, replace each with its content (e.g. "the closed loop of tools/dev/validate_…py"). |
| B-002 | T | shSynthesis.m:68-77; synthesisPoints.m:46-54,71-87; filterSpec.m:31-37 | Option help carries benchmark history and machine names ("on A8", "on MATTHIASPC"). | One sentence of current behaviour; move the measurements to the CHANGELOG. |
| B-003 | T | buildSignalCov.m:21; maternCovariance.m:13; backgroundErrorCov.m:23; fitDeterministicModel.m:21; threeCorneredHat.m:10; estimateDegree1.m:6,245; neqCombine.m:69-71; estimateVAR.m:5,107; buildCondFun.m:95 | Methods and papers named without a full reference ("Klees-style", HB-STAR, R-INLA, Grubbs, Swenson et al.). "Kurtenbach et al. (2012)" vs "Kurtenbach (2012)". | `References` sections with full citations. |
| B-004 | T | twsChain.m:201-202 | "[lat lon], as the GeoJSON has them". GeoJSON is [lon lat]; readBasin has already swapped them. | "readBasin returns them [latDeg lonDeg]". |
| B-005 | T | shSynthesis.m:160-162 | The parity-trick comment is in the wrong branch. | Move it above line 229. |
| B-006 | T | writeGFC.m:64; version.m:37; demo_shAnalysis.m:126 | "Claude (Fable 5)" hard-coded into every written file and every printed provenance line. | Take it from the footer authority, or drop the model name. |

### 3.3 Low (counts and the worst three per category)

- **A — about 40.**
  - `which` as an argument: shSeries.m:1406 (select), shClimatology.m:243.
  - `cat`/`corr` as variables: hydroExtremeIndex.m:211,272.
  - `pi` as a loop variable: private/fetchGAX.m:52.
  - Also `line`, `lines`, `days`, `clock`, `version`, `path`, `grid`, `rms`; and `SC`/`SS` beside `Ss` in bridgeGaps.m:190-191.
- **B — about 30.**
  - 11 stale `%#ok` suppressions (checkcode MSNU), e.g. shReadGFC.m:108,129; readDDK.m:176,226.
  - Dead code: oceanChain.m:223,322; evalMask.m:83; shAnalysisGrid.m:159.
  - A no-op `years(0)` (writeGrid.m:83) and `.* 1` (buildSignalCov.m:123).
- **C — about 15.**
  - estimateDegree1.m:222-225 recomputes a loop-invariant inverse.
  - private/sleSolve.m (9 positionals) and private/leakageChain.m (8).
  - The "core" case set is duplicated in demo_shAnalysis.m:92 and makeTutorials.m:81-82.
- **D — about 25.**
  - `fitDeterministicModel` has 7 positional outputs.
  - Untyped plot options: plotSHCoeffTriangle.m:39, plotSHSpectrum.m:59-68.
  - `clim.amplitudeMap('annual',…)` (char) fails validation instead of reaching `badInput` (shClimatology.m:271).
- **E — about 45.**
  - Footers without a date or version in about 20 files, e.g. basinDeconvolve, gridHandover, shReadGFC:87, dataFolder:88.
  - Lower-case option names in prose: "minOrder" (shDestripe.m:8-9, shSeries.m:1290), "'names'" (plotSHSpectrum.m:8).
  - Two-line H1 lines: shAnalysisGrid.m:2-3, shSpectralCrossover.m:2-4, shCoefficients.m:2111-2112.
  - Lines over 100 characters: 41 (`out/long_lines.tsv`).

The full Low list is available on request.

Categories with no findings: none. Every category A–E has findings.

## 4. Glossary (quantities at the public interface; † = more than one name or an unclear unit)

| Preferred name | Meaning | Unit | Frame / time | Class & size | Other names found |
|---|---|---|---|---|---|
| C, S | fully normalised Stokes coefficients, C(n+1,m+1) | – | – | (nmax+1)² double | Cs/Ss (stacks), cnm/snm |
| sigmaC, sigmaS † | formal 1σ | as C | – | as C, [] or NaN | SigmaC/SigmaCs (options), sig/sigma (readSINEX), sigC10…(readTN13), sigmaC20 (readTN14), coefSigma (clim); absent = NaN (shReadGFC) vs 0 (readSHM) |
| GM | GM of the coefficients | m³/s² | – | (1,1) | – |
| R † | reference radius | **m**; **km** in shGaussianWeights/Filter `R` | – | (1,1) | RadiusKm (6371 km sphere in resolutionMap; 750 km smoothing in bridgeGaps); E.R; positional R = residuals in eofSeparate (A-001, A-024) |
| SemiMajorAxis, Flattening † | ellipsoid | m, – | WGS84 default | (1,1) | a, f, omega (A-003) |
| latDeg, lonDeg † | evaluation grid | deg | geocentric, except toGrid/map (geodetic default) | (1,:) | latVec/lonVec, lat/lon, LAT (A-013, E-005) |
| latRad † | latitude | rad | geocentric | – | `lat` in legendreALF (A-023) |
| epochs † | epoch per layer | decimal year | mid-month | (T,1) | epoch (readMascon/TN13/TN14), tYears/TYears, Epochs, `epochs` = count in gridScaling (A-011) |
| epochStart/epochStop † | coverage bounds | decimal year | mid-day vs start-of-day vs month boundary | – | t0/t1 (readTN13), begins (gravisL2B) (A-010, E-043) |
| T0 † | reference epoch of a model | decimal year | – | (1,1) | GIAEpoch (2011 or NaN), t0 |
| Nmax, Nmin † | degree range | – | – | (1,1) | nmax, Lmax/idx.Lmax, idx.minDegree, LRange, VCEMinDegree; "not set" [] or NaN (A-025, D-018) |
| Idx † | shIndex struct | – | – | struct | Index (A-006) |
| Cov † | coefficient covariance | coef² | – | (P,P)/(P,1) | Covariance (matrix and logical), N (buildNoiseCov), Noise, FullCov (A-007, A-021) |
| NoiseCov / *Sigma † | observation noise | coef² / coef | per epoch | – | Noise, NoiseSigma, NoiseLevel, SecondNoise (sigma), GroundNoise (sigma, called a variance) (A-017, E-009) |
| Shrinkage † | convex blend toward the diagonal | – | – | [0,1] | Shrink (backgroundErrorCov); Shrink = additive loading elsewhere (A-008) |
| Kaula † | Kaula prior | – | – | (1,1) | RMS constant (designFilter) vs multiplier (shAnalysisGrid) (A-004) |
| kn, hn, ln | load Love numbers, kn(1) = degree 0 | – | CE/CF/CM | (≥nmax+1,1) | LN.kn |
| rho_water † | water density | kg/m³ | – | (1,1) | RhoWater (A-002) |
| Tolerance | epoch match | yr | – | (1,1) | MatchTolerance (0.02), hard-wired 0.05 (A-015) |
| radiusKm | Gaussian half-response radius | km | – | (1,1) | radius_km, rDegKm/rOrdKm, "gauss300" |
| BufferKm † | coast erosion | km | – | (1,1) | CoastBufferKm, MinDistanceKm, positional bufferKm; sign differs (A-033) |
| annual amplitude/phase † | seasonal cycle | cm/mm/unit; rad/day-of-year | – | – | amplitude, ampAnnual, annualAmp; phase, annualPhase, phaseLagDays (A-012) |
| −2 log L † | innovation log-likelihood | – | – | (1,T)/(1,1) | negLogLik (A-009) |
| gravisFolder † | GravIS aux data | path | – | string | GravisFolder=, gravisDataFolder (shipped), dataLocation("GravisFolder") (A-018, D-001) |
| trendGrid † | pixel EWH trend | **m/yr** (documented as cm/yr) | – | nlat×nlon | – (E-021) |

## 5. Proposed renames (old → new)

| Old → new | Confusion removed | Fix | Files that must change |
|---|---|---|---|
| shGaussianWeights/Filter `R` → `RadiusKm` | km vs m | I | shGaussianWeights, shGaussianFilter, shFanFilter, oceanRMS, basinKernel (call), shSeries/shCoefficients gaussian/fan (`R/1e3`), tests, html |
| bprCompare `RhoWater` → `rho_water`, `G` → `Gravity` | spelling; G = gravitational constant | I | bprCompare, tests, html |
| normalFieldCS/subtractNormalField `a, f, omega` → `SemiMajorAxis, Flattening, AngularVelocity` | spelling | I | normalFieldCS, shCoefficients, tests, html |
| designFilter `Kaula` → `KaulaRMS` | two meanings | I | designFilter, shCoefficients.designFilter, tests, html |
| errorMap/vdkApply/readSINEX `Index` → `Idx` | spelling | I | shCoefficients, readSINEX, tests, html |
| errorMap `Covariance` → `Cov`; neqCombine `Covariance` → `ReturnCov` | spelling; logical vs matrix | I | shCoefficients, neqCombine, callers, tests |
| backgroundErrorCov `Shrink` → `Shrinkage` | two meanings | I | backgroundErrorCov, shSeries.backgroundErrorCov, tests |
| `negLogLik` → `minus2LogLik` (field) | half the value | I | kalmanFilter, regionalKalman, tests (testCorrectness.m:6589-6612), tools/dev/api_data.py |
| readTN13 `t0/t1/sigC10/sigC11/sigS11` → `epochStart/epochStop/sigmaC10/sigmaC11/sigmaS11`; readMascon/TN13/TN14 `epoch` → `epochs`; gridScaling `info.epochs` → `nEpochs`; `name/source` → `file` | sibling field names | I | readTN13, readTN14, readMascon, gridScaling, readDDK, readLoveNumbers, shCoefficients.addDegree1, tests |
| twsChain/oceanChain amplitude fields → `annualAmp`, `annualPhaseDay` | three names, two units | I | twsChain, oceanChain, seaLevelBudget (unit), tests |
| `latVec/lonVec` → `latDeg/lonDeg` | unit | R | shCoefficients (synthesis, analysis), shClimatology (amplitudeMap), shSynthesis, shAnalysisGrid |
| compareSeries `MatchTolerance` → `Tolerance` | spelling | I | compareSeries, shSeries.compare, tests |
| kalmanChain `SecondNoise` → `SecondSigma` | sigma vs covariance | I | kalmanChain, shSeries.kalman, tests/testContract.m:2710-2716 |
| `gravisDataFolder` → `shippedGravisFolder` | two GravIS folders | I | gravisDataFolder (+alias), gravisL2B, gravisRegionChain, twsChain, readBasin, tests |
| downloadData `Pause` → `PauseSec`, `Retries` → `RateLimitRetries`; safeMove `Pause` → `BaseDelay` | retry vocabulary | I | downloadData, safeMove, private fetch*, tests |
| combineCenters `s2/weights` → `sigma2/w` | sibling field names | I | combineCenters, tests |
| trendBreaks `F/pValue` → `FC/pValueC` | asymmetry | I | shSeries, tests |
| shClimatology `eval` → `evalAt` | sibling method name; shadows a built-in | I | shClimatology, kalmanChain, regionalKalman, tests, html |
| `missingKn` → `noKn` (obpChain, oceanChain) | sibling reason ids | I | obpChain, oceanChain, tests |
| buildNoiseCov/buildSignalCov/vceRescale `N` → `noiseCov` | N = normal matrix elsewhere | R | those three |
| legendreALF `lat` → `latRad`; eofSeparate `R` → `resid`; shIndex arg `Lmax` → `nmax`; oceanRMS local `erodeMask` → `openOceanPoints`; private fetchICGEM `List` → `Catalogue`, fetchGAX `Listing` → `FileList`, fetchICGEM `Pause` → `PauseSec`; shReadGFC locals (A-030) | units, shadowing, readability | R | the files named |

Before each I-rename, grep `tests/`, `html/`, `docs/`, `tools/dev/api_*.py` and the CHANGELOG for the old name. The reviewers found no collisions for the new names.

## 6. Interface changes

Not applicable (full mode).

## 7. Apply order

1. **T, High:** E-001 … E-026, A-014. The README quick start E-001 comes first.
2. **T, Medium:** E-027 … E-048, B-001 … B-006, A-022, A-025, D-006, D-012, D-015, D-016.
3. **R:** A-013 (before any help text that uses the new names), then A-021, A-023, A-024, A-026, A-030, D-019, and the R part of A-019.
4. **S:** C-016 … C-021 (shared private helpers first: later splits call them), then C-001 … C-015.
5. **I, High:** A-001 … A-012, each with a deprecation alias.
6. **I, Medium:** A-015 … A-020, A-027 … A-034, D-001 … D-005, D-007 … D-011, D-013, D-014, D-017, D-018, D-020, D-021.

**Dependencies:**
- A-003 and A-002 need a toolbox-wide spelling decision first: PascalCase or the existing snake_case `rho_*`.
- A-016 needs the vocabulary rule recorded in CLAUDE.md before any rename.
- C-018's `neqFromStruct` waits for a decision on the behaviour difference.

## 8. Help-test log (all traced, not run)

**Failed or insufficient.** About 150 public functions and methods were traced. The rest traced
OK, given user-supplied variables; the per-group logs are in the reviewer reports.

| Function | Call written from the help | Result |
|---|---|---|
| README quick start | as written, after `cd shAnalysis` | **fails**: `shSeries:read:noFiles` at line 180 (E-001) |
| Contents quick start | as written | **fails**: `B` undefined (E-001) |
| shSeries.write | second example on T > 1 | fails: `badFileNames` (E-028) |
| buildCondFun | example | fails: struct as `kn` (E-010) |
| regionalBasis | example line 251 | fails: dimension mismatch (E-011) |
| readGrid | example | fails: getpref unset, wrong file name (E-042) |
| seaLevelBudget | example | fails: `oc` clash, undefined inputs (E-042) |
| writeGrid → readMascon | round trip as documented | fails: `readMascon:unknownLayout` (E-017) |
| plotBasinSeries | `(t, out.c, out.sigma)` as suggested | wrong data (E-025) |
| shSeries.fan, shCoefficients.fan | inputs in listed order | radii swapped, no error (E-002) |
| shGaussianFilter | `R = 6378136.3` | no smoothing, no error (A-001) |
| greenlandChain / antarcticaChain | example | runs with the mask the help forbids; `kn` undefined (E-023) |
| leakageCorrect | example | runs unregularised with a warning (E-042) |
| downloadData("gravis") → chains | as documented | the chains ignore the download (E-014) |
| synthesisPoints | `Quantity="gravity_disturbance"` | refused (A-005) |
| shSynthesisDeformation | without `ln` | MATLAB error, not the documented id (D-014) |
| shSeries.basinAverage | `Ridge`, `Deconvolve` on another series | silently uses Op's data (E-003, E-004) |
| setup_shAnalysis | `DataPool=` with `DATAPOOL` set | summary shows the env pool (E-007) |
| demo_shAnalysis | `r = demo_shAnalysis(...)` | no failure report (E-006) |
| parseGraceFilename | ITSG name | productType "GSM", against the help (E-043) |
| vdkApply, synthesisPoints, shCoefficients.vdkApply | examples | undefined variables (E-042) |

## 9. Checks run

| Check | Status |
|---|---|
| `checkcode -cyc -id -struct`, 162 files | run (MATLAB R2026a batch): 633 messages; 64 functions McCabe > 15; 25 stale `%#ok` (MSNU) |
| Lines > 100, function lengths, nesting estimate | run (Python): 41 long lines, 489 functions |
| Raised identifiers vs same-file help | run: 46 not in the raising file's help, all private fetch lanes (documented in downloadData, verified) or setup/demo (documented, verified) |
| Option-name inventory | run: 334 distinct names, synonym groups in §3 and §4 |
| global/persistent/eval/nargin/nargout/varargin/disp/fprintf/figure/plot | run: the 6 `eval` hits are the `shClimatology.eval` method (false matches); 2 persistent caches documented; varargin/nargout findings in D-008, D-013, D-019 |
| `requiredFilesAndProducts` | run: "Parallel Computing Toolbox" for the root entry points. A per-file `toponly` pass gives no toolbox for any file, so it comes only from the transitive closure; no repo file uses PCT. Not a finding (toolbox_dependency_audit 0). |
| Shadowing via `exist` on a clean path | not run as a separate pass; built-in shadowing found by reading (Low A) |
| Contents.m / README lists vs files | run (G2): every name referenced exists; neither claims completeness |
| File name vs first function | run: the 3 classdef files flagged only because a `set.history` is the first `function` (not a finding) |
| Repo gates on a clean clone | run, 0 findings each: help_audit, error_id_audit, nv_casing_audit, toolbox_dependency_audit, doc_sync_audit, check_api, api_audit, option_values_audit, class_surface_audit, name_coverage |
| Help examples | traced, not run (see §8) |

## 10. Not reviewed

- `tests/`, `tools/`, the generated `html/` and `docs/*.pdf`.
- The untracked `.claude/worktrees/` copies. They live inside the checkout, so any tree-walking scan sees duplicates.
- Live server layouts (ICGEM, CSR, GFZ): the download examples were traced against the code only.
- Running the help examples: deliberately not done (shared MATLAB; most need pool data).

## 11. Outside this review (noticed, not investigated)

**Data, file and time handling**
- fetchITSG.m:173: the bare catch turns network, proxy and parse failures into "missing", with no updateFailed warning.
- fetchICGEM.m:110-151: a scalar series name skips the zip check and falls into the static-model path; this path is untested.
- obpChain.m:137, addGADFolder.m:32-40: with no GAD match the run continues with nGad = 0 and no warning, so "OBP" becomes GSM only.
- shSeries.m:753-759, 778-783: applyTN14/addDegree1 rebuild through `shSeries(arr)` and lose the series history.
- shSeries.m:3061, 3067: excitation with TN14 on an unsorted series pairs the chi values with the wrong epochs.
- writeGFC.m:54: NaN sigmas are written as 0, so a round trip turns "absent" into 0. readSHM.m:147 likewise fills 0 where shReadGFC uses NaN.
- readTN13.m:45, readSINEX.m:117: gunzip temporary folders are never removed.
- readMascon.m:90: longitudes are not sorted (readGrid sorts them).
- hydroExtremeIndex.m:194, 261: the day-of-year bin uses 365.25; calendarMonth uses 365 + leap.
- parseGraceFilename.m:53-54: the daily half-day uses 365.25, while decYear uses the year's own length.
- shSeries.m:3238-3245: rangeToYears' datetime → decimal year was not checked against icgemDate2Year.

**Numerics and estimation**
- shSynthesis.m:285-286 vs shAnalysisGrid.m:180-181: different tolerances for "uniform full-circle longitude".
- shSynthesis.m:290-296: Method="fft" with a NaN longitude does not raise badMethod.
- synthesisPoints.m:178-179 vs 232: cosd vs cos(deg2rad) in the two paths.
- basinKernel.m:61: the taper calls shGaussianWeights without basinKernel's own R (always the km default).
- kalmanFilter.m:282-284: an all-zero N gives qcDof = 0, and chi2Quantile refuses k = 0.
- neqConvert.m:117: the tide system is compared before it is lowercased.
- neqAddCoefficients.m:112 vs neqCombine.m:134-135: ltpl is taken under different conditions.
- leakageCorrect.m:405-407: a discrepancy stop prints "step 0.00e+00".
- shCoefficients.m:2273-2282 vs shSeries.m:1206-1212: the subtraction sigma rule differs between the classes.
- shCoefficients.m:1328: errorMap's default index drops degrees 0-1 (Nmin = 2), and the help does not say so.

**Release floor**
- plotCovariance.m:43, plotSHCoeffTriangle.m:97 and demo_shAnalysis.m:565 call `clim(...)`, which needs R2022a. The floor is R2021a.

---
Developed by Matthias Weigelt with the help of Claude (Opus 5.5), 2026-12-04.
Read-only review of `main` 6e0ad629; the pre-pass scripts were run outside the repo.
