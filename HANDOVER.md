# HANDOVER.md — shAnalysis single point of truth

**Status: DRAFT FOR REVIEW. Nothing below is approved. Every work package (WP)
carries an approval box; Matthias ticks it, Claude implements. Final merge
authority stays with Matthias.**

This file (named `CLAUDE.md` until 13.0.1, when the common layout gave the single
point of truth one name in every repository and `CLAUDE.md` became the short session
entry) replaces the chat-delivered `HANDOVER_shAnalysis.md` as the one
record Claude Code reads first. The handover is retired; its last surviving
full text (2026-08-10, v3.1.0 era) is archived verbatim with staleness marks
at `docs/dev/HANDOVER_shAnalysis_RETIRED.md`, and its still-valid
operational rules are carried into §2–§4 below.
Where this file and any skill or memory disagree, this file is right.
The history behind it - every earlier decision, the full verification
board and the lessons in full - is `docs/dev/RECORD.md`, append-only
(split out in v5.24.1).

Provenance: audit of `astrobayer/shAnalysis` @ `0225c8d3` (main, pushed
2026-09-06), read in a sandbox on 2026-09-08 18:30 UTC by Claude Fable 5.1.
Execution tier during the audit: **Tier B** (no MATLAB MCP bridge reachable;
static reading + Python only; nothing was run in MATLAB). Every finding below
says whether it was *read* or *inferred*.

---

## 1. What the toolbox is (verified state)

| Fact | Value | Evidence |
|---|---|---|
| Version | **14.0.2**, 19-Dec-2026 | `Contents.m` line 2, `CITATION.cff`, `CHANGELOG.md` line 3 agree |
| Branches | `main` only; `claude/getframe-recapture` and `claude/readshm` are gone (merged/deleted) | `GET /branches` |
| Public surface | 3 classes / 108 methods, 134 `+shLowLevel` functions (+20 private), 3 root functions. 99 of the 134 are reachable from a class method; each of the other 35 is a named exception with its reason, and the backlog is empty (v5.24.0). v8.0.0 deleted the 12 download functions (`fetch*`, `httpFetch`, `httpRetryDelay`, `listICGEM`, `listITSG`) and added `dataCatalogue`; v9.1.0 added `downloadData`, the one function that downloads, over eleven of those restored as private lanes (`network_call_audit`'s LANE rule); v9.2.0 added the GravIS, Love-number and CSR mascon lanes and `"all"`; v9.3.0 added `seriesFiles` (series folders read as downloaded, archives included) | `tools/dev/api_extract.py`; `tools/dev/class_surface_audit.py` |
| Tests | 5 classes and the 2 carried suites of the options standard (14.0.0: `tOptionsEngine` 42, `tOptionsConformance` 6, fast tier), **723 methods / 737 runs**; until 13.0.1 5 classes, **675 methods / 689 runs** (13.0.0): Correctness 302, Contract 272, Robustness 78, Science 9, Performance 14 methods (28 runs, `budgetCase` x14 + `nmaxP` x2). Three tiers since v8.0.0 (`tests/shxTestTier.m`), run since 13.0.0 by the one entry point `runTest_shAnalysis("fast" | "deep")`: **fast 650** (every PR; committed excerpts only; on a pool of workers since 12.3.2, the tests that write preferences or the saved path serially after it), realdata 10, speed 29 (the 28 performance runs and the opt-in full-size closed loop; dispatch only). No correctness test is in speed because it is slow (CI_GUIDE D-27). What follows is the pre-8.0.0 record of the opt-in filters: on A8 8 filtered out in an ordinary run - the optional real-data fixtures and the opt-in full-size closed loop (v5.27.2), 7 on a manual run that sets `closed_loop_nmax` (the GravIS-grid test joined them in v5.8.0, the ESMGFZ check in v5.11.0, the HLSST check in v5.12.0); on MATTHIASPC only 2 do, because `E:\DATAPOOL` supplies the SINEX files, the GravIS folder and - with `SHX_EARTHROTATION_FOLDER` and `SHX_BRIDGE_FOLDER` set for the run, no preference is stored - the ESMGFZ and HLSST series. The counter has matched the runner EXACTLY on the last ten green A8 runs and on every local Tier-A run. | `python3 tools/dev/count_tests.py` |
| Python oracles | 42 `tests/oracles/validate_*.py` (+ `regional_oracle_lib.py`, shared by the WP8 oracles) + `tools/audit/*` (in `tools/dev/` until 13.0.1) | listing |
| Docs | **25** hand-written `html/*.html` (24 per-entity duplicates retired in v5.0.1, WP6 stage 3; `regionalBasis.html` added in v5.14.0; `fetchITSG.html` and `icgemSeries.html` retired in v8.0.0) + **247 generated `html/ref/*.html`** (one per entity + index, `make_refpages.py`), one shared `html/shAnalysis.css`, `helptoc.xml`, `info.xml`, guide PDF (built by CI and attached to each GitHub release since v5.24.1, not committed - `doc_sync_audit` refuses a tracked copy), generated `html/apiReference.html`. `docs/` holds `apiExamples.json` and, where it was built, the PDF - no HTML page lives outside `html/` (gated). | listing |
| CI | one job, `local / MATLAB local` on A8 (11.0.2): the gates in Git Bash before MATLAB (help_audit, doc_sync_audit, no_map_renderer, toolbox_dependency_audit, nv_casing_audit, network_call_audit, gate self-tests `tools/tests/`, `count_tests`, `name_coverage`, `class_surface_audit`, `error_id_audit`, `option_values_audit`, `refpages_audit`, `make_demos --check`, `perf_baseline_audit`) + the fast tier on A8/R2026a (`timeout-minutes` 8); no fixture checkout since v8.0.0 - the excerpts are committed in `tests/data/excerpts`; realdata and speed on `workflow_dispatch` (input `tier`) | `.github/workflows/ci.yml` |
| Namespace | `+shLowLevel` (renamed from `+shx` in v3.0.0). Any memory saying `shx.*` is stale. | README §History |

### 1.1 Already implemented — do NOT propose again

Read from `Contents.m`, `README.md`, source. The first audit draft (research
agent, no repo access) listed several of these as gaps; that was wrong.

Numerics: Holmes–Featherstone scaled Legendre recursion to degree 2190
(`legendreALF`), FFT-along-longitude + latitude-parity synthesis
(`shSynthesis Method="fft"`), latitude-banded streaming (`MaxMemGB`), exact
per-order ring analysis and chunked scattered LS (`shAnalysisGrid`),
`gaussLegendre`, Legendre cache, `synthesisPoints`, NEU gradient of any kernel
quantity + full tensor at altitude, exact `legendreALFDeriv`.

Filtering: Swenson–Wahr destriping, Gaussian (Jekeli recursion with
negativity guard), Han fan filter, all 8 DDK files + `designFilter` (build
DDK-class filters from own covariances), **VDK from ITSG monthly SINEX**
(`vdkApply`), tvANS time-variable anisotropic Wiener filter with VCE bands,
block-diagonal fast path, posterior sigmas.

Leakage/regional: `leakageCorrect` (forward model, discrepancy-principle
stopping, `oceanRMS` noise metric), `gridScaling`, `basinScaling`,
`sensitivityKernel` (Swenson–Wahr tailored kernels), `basinKernel`, Slepian
basis + projection, `basinDeconvolve`.

Low degrees / corrections: TN-13, TN-14 (C20 + C30), `estimateDegree1`
(Swenson 2008, self-consistent), `poleTideConvert`, `removeGIA`, GAX/AOD
restore (`restore`; the GAX files placed by the user), S2/K2/K1 alias removal, `normalFieldCS`,
GM/R rescaling, geodetic↔geocentric.

Uncertainty: `mcPropagate` (independent or full SINEX covariance),
`errorMap` (analytic, Cholesky), AR(1)-corrected climatology sigmas, exact
constrained tvANS posterior, `threeCorneredHat`.

Temporal: Kurtenbach/Kvas Kalman chain (`estimateVAR`
full/diagonal/orderblock, `kalmanFilter` solution + NEQ form, Joseph update,
innovation QC, `rtsSmoother` bounded lag, `neqCombine` VCE on NEQ level,
matfile covariance store).

Applications: Greenland/Antarctica/TWS/ocean/OBP validated chains against
GravIS/AWI, `seaLevelFingerprint` (elastic sea-level equation, mass
conserved), `shSynthesisDeformation` (GNSS **forward**: up/north/east at
stations, CE/CF/CM frame conversion of degree-1 Love numbers per Blewitt
2003), `hydroExtremeIndex` (GRACE-DSI, Reager deficit), EOF analysis and
separation, `combineCenters`, comparison suite (Taylor, NSE, effective
correlation, difference spectra), mascon reader, GRAVIS SHM reader, netCDF
CF-1.8 export, provenance sidecars, geoMap bridge (`toGrid`, `gridHandover`).

---

## 2. Non-negotiable conventions (unchanged, carried from the handover)

- `C(n+1,m+1)` indexing; geocentric latitudes; `legendreALF` takes **radians**.
- **Numerical error budget** (decided 2026-12-04, Q1 of 4.5): no required
  accuracy is set, because accuracy depends on the input data. The
  calculations must contribute a bounded, ideally no, error to the error
  budget. A lane's own numerical error is either at rounding level or
  bounded and stated in its help, and a review judges it by that, not by
  a target.
- Monthly epochs are **mid-month decimal years** (decided 2026-12-04, Q3 of
  4.5). Real ones sit up to 15.5 d from the calendar mid-month (GSM file
  names, TN-13), so the rule enforced is **not on a calendar-month
  boundary**: a function that bins by calendar month refuses a monthly
  epoch within 0.01 d of one (ruled 2026-12-04).
- No hardcoded physical constants or version strings. `Contents.m` line 2 is
  the only version; `shLowLevel.version` reads it. Defaults
  `GM=3.986004415e14`, `R=6378136.3`, `f=1/298.257223563`, overridable.
- Love numbers always user-supplied (`readLoveNumbers`; the files placed in `<dataFolder>/loveNumbers`).
- **Base MATLAB only** (R2021a+). Enforced by `tools/toolbox_dependency_audit.py`.
  Consequence: shAnalysis may not `import` sibling private toolboxes
  (`lsqvce`, `referenceSystem`, ...). Reuse is by re-implementation or by
  optional, checked dependency in the `requireGeoMap` pattern — never a hard
  dependency.
- geoMap is the single cartographic authority; `no_map_renderer.py` gates it.
- Python numerical pre-validation before MATLAB; the oracle is committed under
  `tests/oracles/validate_*.py` in the same PR.
- Provenance stamp on every deliverable: `Developed by Matthias Weigelt with
  the help of Claude (<model>), <date>`; help blocks carry the model line.
- Version bumped together in `Contents.m`, `CITATION.cff`, `CHANGELOG.md`,
  `html/shAnalysis.html`; `doc_sync_audit.py` VERSION check enforces it.
- Semantic versioning: MINOR for new API, PATCH for fixes/docs, MAJOR when a
  documented call or error identifier stops working.

## 3. Session protocol for Claude Code

1. Read this file. Then `git log -3`, open PRs, `Contents.m` line 2.
2. Declare the tier in the first line: **A** = MATLAB reachable on the working
   tree (MCP bridge or local `matlab -batch`); **B** = static + Python only.
   Never report "green" without the tier.
3. One WP = one branch `wp<N>-<slug>` = one draft PR opened immediately
   (`on: pull_request` — no PR, no CI run). One commit per WP row.
4. Gates before push, in this order, all zero findings:
   `python tools/help_audit.py`, `python tools/doc_sync_audit.py`,
   `python tools/dev/no_map_renderer.py`, `python tools/toolbox_dependency_audit.py`,
   `python tools/nv_casing_audit.py`, `python tools/network_call_audit.py`,
   `python tools/dev/mlint_lite.py <changed files>`, `python tools/dev/check_api.py`,
   `python tools/dev/api_audit.py`, `python tools/dev/attribution_sweep.py`,
   `python tools/dev/refpages_audit.py`, `python tools/dev/name_coverage.py`,
   `python tools/dev/class_surface_audit.py`, `python tools/error_id_audit.py`,
   `python tools/dev/option_values_audit.py`,
   `python tools/dev/count_tests.py` (also §5's prediction),
   `python tools/dev/make_demos.py --check`,
   `python tools/dev/perf_baseline_audit.py`;
   then every `tools/tests/test_*.py`.
   **This list must CONTAIN what `ci.yml` runs.** It did not, and CI failed
   on `make_demos --check` at `0ab29b5` while eleven local gates were green.
   Four entries are local-only by design and have no CI step: `mlint_lite`
   (run on changed files), `check_api`, `api_audit`, `attribution_sweep`.
   Regenerate before auditing when help blocks changed:
   `api_extract.py` -> `make_apiref.py` -> `make_refpages.py` -> `make_guide.py`.
5. Predict the test count before running (`runAllTests`) with
   `python3 tools/dev/count_tests.py`; a missed prediction is a finding.
   Do NOT count with `grep -c '^function test'` - it counts the
   script-based entry point and misses `bench*` and parameterised
   methods; it said 261 where the runner ran 268 (A16).
6. Never widen a tolerance to pass. Every tolerance carries a comment naming
   the term it bounds and the oracle it was measured against.
7. Push with `HEAD:refs/heads/<branch>`, read the SHA back with `git ls-remote`.
   Token read from file at call time, never echoed, never in a URL.
8. Close each WP with: a CHANGELOG entry under a **new version heading**
   (`doc_sync_audit.py` requires the top `## [x.y.z]` to equal `Contents.m`
   and rejects any `Unreleased` heading — bump in the same commit), verdict
   per tier, debt named, next action as a command.
9. Regenerate what the version stamps: `tools/dev/make_apiref.py`,
   `tools/dev/make_refpages.py`, `tools/dev/make_demos.py` and
   `tools/dev/make_guide.py` (the last needs
   `pip install -r tools/dev/guide-requirements.txt`). **Four** artifacts
   carry the version, not two: `apiReference.html`, `html/ref/*`,
   `demos.xml` and the guide PDF. All four stamps are gated by
   `doc_sync_audit.py`; `demos.xml` was not until v3.34.1, which is how a
   bump alone shipped a stale one. Since v5.24.1 the guide is NOT
   committed: build it locally to check its stamp (the gate checks a
   built copy, and requires one in CI), and leave it untracked - CI builds
   it on every run and `release.yml` attaches it to the release.

Machine facts: acceptance machine `C:\Users\matth\Documents\MATLAB\shAnalysis`,
data `E:\DATAPOOL\GravityField`; self-hosted runner A8 (R2026a, MinGW64,
16 OpenMP threads, Parallel Computing Toolbox present — which is why the
base-MATLAB rule is gated by source reading, not by the environment).
Composite action `astrobayer/ci-actions/matlab-probe@v1.0.0` (immutable tags).

Acceptance machine, measured 2026-09-09 (each of these cost a wrong turn):
- MATLAB is at `C:\Program Files\MATLAB\R2026a\bin\matlab.exe`. The MATLAB
  MCP tool TIMES OUT on anything suite-sized; run
  `matlab -batch "run('<script>.m')"` detached and read the log instead.
- Two Python interpreters. `python3` is 3.14 and runs every gate;
  `python` is 3.13 and is the one `pip` installs into, so
  `make_guide.py` (reportlab + matplotlib) must be run as `python`.
- The perf machine label is `MATTHIASPC` (upper-cased since v5.3.0 — see
  A23; `COMPUTERNAME` and `hostname` disagree in case here).
- Only 2 tests filter locally rather than A8's 4: `E:\DATAPOOL` supplies
  the SINEX and GravIS fixtures, so those two run for real.

---

## 4. Audit findings (2026-09-08)

Severity: **H** = wrong or misleading for a user; **M** = rot that the gates
do not see; **L** = polish.

### 4.1 Read from the repository (verified)

| # | Sev | Finding | Evidence |
|---|---|---|---|
| A1 | H | **CLOSED v3.33.1** — guide PDF rebuilt at the current version; `doc_sync_audit.py` now reads its page-1 running head (standard library, ASCII85+Flate) and fails on disagreement, fault-injected both ways. Original finding: Shipped guide PDF is stamped **v3.28.0** while the toolbox is v3.33.0. Five releases missing, including the BREAKING `MinDegree`→`Nmin` rename of v3.33.0. The doc_sync VERSION check covers `apiReference.html`, not the PDF. "Stamps are not content" — but here even the stamp is stale. | `docs/shAnalysis_workflow_guide.pdf` page 1 footer |
| A2 | M | **CLOSED v4.0.0** — all six take `arguments` blocks in house casing, and seven `html/` pages were rewritten to `Name=value`. The important measurement: **only `n0`/`N0` -> `Nmin` actually breaks a caller.** Every other rename is case-only, and MATLAB matches Name-Value names case-insensitively, so old call sites keep working — pinned by a test that the old spelling returns the IDENTICAL numbers. `nv_casing_audit.py` now rejects `inputParser` outright, since a function using it is invisible to that gate (which is exactly how these six survived v3.33.0's sweep). `plotSHSpectrum` was the one non-mechanical case: it used `p.UsingDefaults`, which an arguments block has no equivalent of; the legacy `Field` override keeps its behaviour through an empty-string sentinel. | `python3 tools/nv_casing_audit.py` |
| A3 | M | **CLOSED v4.0.0** — the remaining 17 raise sites were swept, all nine affected files gained an `Error identifiers` help block, and `tools/error_id_audit.py` gates ownership with no backlog. Two were wrong in ways the audit had not seen: `gridHandover`'s warning named `shCoefficients:toGrid` although `shSeries.toGrid` calls it too, and `writeFrames` raised `shLowLevel:writeAnimation:*` beside its own `shLowLevel:writeFrames:badSize`. **PARTIALLY CLOSED v3.33.1** — `shSynthesisDeformation` now raises `shLowLevel:shSynthesisDeformation:*`, documented in its own ERRORS block and pinned by `testDeformationIDs`. The rest stays open, and is wider than stated: see A15. Original finding: Error-identifier ownership is inconsistent: 147 identifiers are `shLowLevel:<fn>:<reason>`, but 12 are two-part (`shSynthesis:badP`, `shReadGFC:noData`, `shEvalGFCT:epochOutside`, `shSpectralCrossover:missingField`, `shAnalysis:geoMapRequired`), and `shSynthesisDeformation` raises `shSynthesis:*` identifiers — a caller cannot catch by owner. | `grep -ho "error('[A-Za-z:]*'"` |
| A4 | M | **CLOSED v3.33.1** — and much wider than stated — 13 files in `+shLowLevel` (Outputs, Options AND Inputs) and 52 class methods, 65 help blocks in all. Repaired against the source, not against either block: `readTN14`, `parseGraceFilename`, `resolutionMap`, `shAnalysisGrid`, `basinDeconvolve`, `buildSignalCov`, `vceRescale`, `mcPropagate` all documented fields, shapes or formulas the code does not produce. `help_audit.py` v3.0.2 rejects duplicate and below-the-footer sections; `fix_help.py` (the writer that injected them) refuses to add a second one. Original finding: Seven help blocks contain **two** `Outputs` sections (`errorMap`, `mcPropagate`, `parseGraceFilename`, `readTN14`, `resolutionMap`, `shSynthesis`, `shSynthesisDeformation`). `help_audit.py` checks presence, not uniqueness, so this passed. | sandbox scan of help blocks |
| A5 | M | **CLOSED v3.33.1** — `docs/apiReference.html` deleted — nothing wrote it or read it. `doc_sync_audit.py` now fails on any HTML page outside `html/`, fault-injected. Original finding: `docs/apiReference.html` is a byte-identical copy of `html/apiReference.html`. Two locations, one authority rule violated; nothing compares them. | `cmp` |
| A6 | L | **CLOSED v3.33.1** — README points at `ci.yml` instead of naming a tag it would have to keep in step (`fixture_tag_audit.py` already gates the tag itself). Original finding: README line 108 still says CI "pulls the orphan branch 'testdata'"; CI has pinned the tag `fixtures-2026-08` since v3.26.1/ci v2.9.0. | `README.md`, `ci.yml` |
| A7 | M | **CLOSED v3.34.0**, and partly wrong as written — `demos.xml` now exists, generated from the `demo_shAnalysis` registry (16 cases, gated both ways), and the Help browser reaches a page per entity via `html/ref/index.html`. The search database was **never missing as a capability**: `setup_shAnalysis(Docs=true)` has always run `builddocsearchdb` on `html/`; only the built index is absent from the repo, deliberately (a binary artifact belongs on the machine that searches it). No second option was added. **Unverified in Tier B**: whether `builddocsearchdb` descends into `html/ref/` — confirm on the acceptance machine. Original finding: `doc` integration is incomplete: no `helpsearch-v*` database, no `demos.xml`, `info.xml` present. | `ls html/` |
| A8 | M | **CLOSED v3.34.0** — all 250 pages link one `html/shAnalysis.css`; the inline blocks turned out to be ONE stylesheet copied fifty times (49 byte-identical + one in the generated reference), so merging them lost nothing, and `make_apiref.py` emits the link so the copy cannot return. 46 structural headings renamed to one spelling. `doc_sync_audit.py` gates the stylesheet, the link and the heading vocabulary; `refpages_audit.py` gates the generated skeleton. Original finding: The 50 hand-written `html/` pages use five different heading vocabularies for the same thing ("See also"/"See Also", "Outputs"/"Output Arguments", "Example"/"Examples", "Inputs / Outputs", "Options") and each page inlines its own `<style>` block (no shared stylesheet). 196 API entities have a dedicated page only inside the 304 KB monolith. | heading histogram over `html/*.html` |
| A9 | M | **CLOSED v5.4.1.** Every lane it names - `legendreALF`, `shSynthesis`, `shAnalysisGrid`, `applyDDK`, `leakageCorrect`, the Kalman step - now has a budget on A8 that fails CI on a 1.3x regression, which is the finding's own wording. The road there: v5.3.0 refuted a global 1.3 (a 23 ms workload swung 1.306 on A8, untouched); v5.4.1 found the cause - small-grid multithreaded BLAS (one thread was 1.32x faster and steadier) - and replaced four workloads with sizes where threading pays. Eight are tight at `TightFactor` 1.3 (A8 spreads 1.002-1.072); the rest are small by construction or are crossover brackets and stay at 3x. Stated limit: a desktop moves ~1.2x between sessions, so the 1.3x guarantee holds on A8, the CI gate; on a workstation the budgets err loose. | `tests/perf_baseline.csv` |
| A10 | L | **CLOSED v3.34.1** — and the finding was **larger than recorded**: 13 package functions plus **22 public class methods** (A18). `tools/dev/name_coverage.py` measures it now, over the whole public surface, with comments stripped so a name in a `% see also` line does not count; it states its own reach in its last line (naming is not exercise). 32 new tests, each asserting a property the function's own help states. One allowed exception, `runAllTests`, with its reason in the gate. Original finding: package functions never named in `tests/`, coverage by name not measured. | `python3 tools/dev/name_coverage.py` |
| A17 | M | **CLOSED v3.34.1** — `gridHandover` continues its signature with `...`, so `api_extract.py` (single-line regex) parsed the file to NOTHING: no entity in `api_data.py`, no reference page, while `apiReference.html` sent the reader to "as built by shLowLevel.gridHandover, which documents every field". `refpages_audit`'s COVER check compares pages against that same artifact, so it was silent by construction. **Four parsers of the public surface exist; two were blind the same way and agreed with each other** — which is why the new SURFACE check in `doc_sync_audit.py` compares against the FILESYSTEM (MATLAB's file/function rule is ground truth), not a second parser. `api_extract` now refuses to write an incomplete artifact. Pinned by `tools/tests/test_api_extract.py` (5 of 7 fail pre-fix). | `python3 tools/doc_sync_audit.py` |
| A18 | M | **CLOSED v3.34.1** — A10's blind spot was not only the package: **22 public class methods** were named by no test either — every operator (`plus`, `minus`, `uminus`, `mtimes`, `times`), `disp` on all three classes, `compare`, `fan`, `spectrum`, `triangle`, and eight `shClimatology` methods. Operators were deliberately NOT allowlisted: they are callable by name, and a test checking `plus(a,b)` against `a + b` is stronger than one checking either alone. | `python3 tools/dev/name_coverage.py` |
| A19 | M | **CLOSED v4.0.1** — `tools/dev/option_values_audit.py` reads `api_data.py`, where each option already carries its OWN `allowed` set and its OWN help row, so the scoping problem that made the grep useless disappears. The rule is deliberately narrow: only a row's LEADING ALTERNATIVES RUN (pipe-separated quoted values, the house way of writing the choices) is compared against `mustBeMember`; a row without one documents prose and is not checked. 42 of the 61 restricted options carry such a run. Verified against the historical defect: fed `opApply`'s pre-v3.34.1 row it fires, fed the fixed row it is silent, and it stays silent on the three shapes that made the naive version lie — another option's value quoted in prose, a parenthetical inside the run, and a numeric member list. **A false finding was nearly recorded here**: a probe of mine reported `readLoveNumbers`' allowed set as `[', ']`, which looked like an extractor bug; it was my own regex matching the gap between `""` and `"CE"`. The stored value was correct all along. Original finding: | `opApply`'s help offered `mode` values `'apply' | 'applyT'` that the arguments block rejects (`'forward' | 'transp'`) — the same help block's syntax lines had it right. Fixed and pinned in v3.34.1, found while writing the A10 test, not by any gate. **The general check is not built**: a crude scan (any quoted word on a comment line naming the option) produced 25 hits of which 24 were false positives — output-field docs, prose, and the wrong method's options in a class file. A correct gate must scope each help row to its OWN arguments block; `api_data.py` already carries exactly that pairing (`args[].validators` + `args[].desc`), so the instrument is cheap — it just has to be written against the scoped data, not by grepping. | `grep -n "mustBeMember" +shLowLevel/*.m` |
| A20 | M | **CLOSED v4.0.2** — and the recorded count was wrong: the backlog held **208** identifiers, not 165; nobody had measured it. All 61 files carry an `Error identifiers` block written against the raise site and its guard, the writer refusing any file whose documented set was not exactly the set the file raises. `UNDOCUMENTED` is drained to empty, so the DOCUMENTED rule holds with no exemption, and the gate now reads the root functions too. Two things surfaced that the finding did not name: `demo_shAnalysis` raises `demo:unknownCase` as well as `demo:casesFailed` (both now `shAnalysis:demo:*`, a PATCH — neither was documented anywhere), and `setup_shAnalysis` BUILDS five identifiers at runtime (`"shAnalysis:setup:no" + locs(li,1)`) that no scan of the file can name. Read as a literal that invents `shAnalysis:setup:no`, which nothing raises — which is exactly what the extended gate reported first. A concatenated literal is now a PREFIX: the help must document at least one identifier under it, because the gate cannot enumerate them. | `python3 tools/error_id_audit.py` |
| A21a | M | **CLOSED v4.0.3** — 31 public methods across the three classes document every identifier they can raise. A class needed a different instrument, not a wider loop: identifiers belong to METHODS, and four of them are raised by PRIVATE helpers (`checkPair`, `checkEpochs`, `assertClean`, `rangeToYears`) where `help` cannot reach. The rule follows REACHABILITY, one hop — a public method documents what it raises plus what the private helpers it calls raise — and the one-hop depth is CHECKED, not assumed: a private helper calling another makes the gate say the rule has gone too shallow. The map caught a distinction prose would have blurred: `plus` calls `checkEpochs`, `minus` does not (a difference has no single epoch, so it sets `epoch = NaN`). Nine fault injections, both directions. | `python3 tools/error_id_audit.py` |
| A21b | M | **CLOSED v5.0.0** — 29 two-part identifiers became 46 three-part ones across 47 raise sites, each rewrite scoped to the function it sits in: one old id maps to SEVERAL new ones (`shSeries:noEpoch` to four, `shCoefficients:badInput` to four), which is why a repo-wide replace would have been wrong — A15's lesson, applied per raise site. The middle segment is the raising PUBLIC method, constructor included, with one deliberate exception: the four private shared checks carry a stable CONCEPT segment (`operands`, `stack`, `range`) instead of the helper's own name, so renaming a private function is not a breaking change. The gate now PROVES the middle segment names either a method of that class or a declared shared check, so three-part is a rule and not a spelling convention. 47 test pins were remapped BY LINE to the method each call actually reaches. | `python3 tools/error_id_audit.py` |
| A22 | H | **CLOSED v5.3.0** — `synthesisPoints`'s `auto` sent every station list below 150 points down the SLOWER path. `ClenshawFrom = 150` was the crossover of the numpy prototype, transplanted to MATLAB where **there is no crossover at all**: `benchPointsCrossover` timed both summations on the SAME points and `clenshaw` won at every count measured — P = 1..2000 at nmax 60 and 120, P = 1..200 at nmax 360 — by 2.3x at the narrowest margin and 37x at a single point. The cause is structural: `direct` is bounded by `legendreALF`, which `clenshaw` never calls, so the margin GROWS with degree. Confirmed independently on A8 by the n50/n60 matched pairs, both in the SAME run (`b65f9a2`): 3.56x at 50 points, 6.99x at 200. The run before it put the 200-point pair at 4.61x, which is the between-run spread these small budgets are known for — the direction is what is reproducible, not the factor. Default is now 1, so `auto` is `clenshaw` everywhere; the option stays because `direct` is the bitwise path. `testSynthesisPointsAutoPicksTheFasterPath` needed NO edit — it pins the rule while driving `ClenshawFrom` by hand, which is exactly what that design bought. | `benchPointsCrossover` |
| A23 | M | **CLOSED v5.3.0** — one machine had two labels. `machineId()` read `COMPUTERNAME` (`MATTHIASPC`) before falling back to `hostname` (`MatthiasPC`), so which label a baseline row needed depended on how MATLAB was launched. The failure is silent by construction: a row that misses does not FAIL its budget, it FILTERS it, so the machine looks green while guarding nothing. Label is now upper-cased (upper, so the committed `A8` rows are untouched) and `perf_baseline_audit.py` rejects a row that is not, fault-injected both ways plus a digits/punctuation case so the rule cannot reject legal names. | `python3 tools/dev/perf_baseline_audit.py` |
| A24 | M | **CLOSED v5.3.0** — `mlint_lite` could not see a parse error. An edit put a real newline inside an `fprintf` format; the gate reported zero findings and MATLAB refused to parse the whole `testPerformance` class, so every test in it would have VANISHED rather than failed — and a Tier-B session has no other syntax check. **R7** reports a literal running off its line, read off the scanner that already had to know where a literal stops rather than from a second parser (the A17 lesson). Silent on the two legal shapes that look like it: a transpose after a value, and a literal split with `...`. Zero findings across all 149 `.m` files. | `python3 tools/dev/mlint_lite.py` |
| A25 | M | **CLOSED v5.7.0** - `shLowLevel.filterSpec` is the one parser; the eight lanes call it and keep their own identifiers and admitted subsets. Every valid spec is bitwise unchanged on 19 captured outputs (plus 4 from oceanChain and greenlandChain, run on an extracted copy of the old tree and on the new; obpChain not run, for want of GAD data). It was worse than recorded, measured on the old code: `twsChain` turned `"gaussX"` into NaN in 255 of 507 outputs without an error, and four chains took a negative radius as no filter at all. Original finding: The filter-spec vocabulary (`"none"`, `"gauss<radiusKm>"`, `"DDKn"`, a W struct) is parsed in **eight** places: a local `resolveFilter` copied into `leakageCorrect`, `leakageDataDriven` and `gridScaling`, and inline code in `standardChain`, `twsChain`, `gravisRegionChain`, `oceanChain` and `obpChain`. They do not accept the same set - `gravisRegionChain`, `oceanChain` and `obpChain` take only `"none"` and `"gaussN"` - so a spelling one lane learns is silently refused by another, and no gate compares them. The A17 shape: several parsers of one fact. Fix: one `+shLowLevel` resolver every lane calls, each lane stating the subset it admits. A generic class `filter(spec)` was declined for WP7 partly because it would have been a ninth. | `grep -nE 'resolveFilter\|startsWith\(.*"gauss"' +shLowLevel/*.m` |
| A26 | L | **CLOSED v5.7.1** - `twsChain` looks in `<dataFolder>/DDK` first and keeps `ddk` after it, for files placed there by hand. Verified by reading: on Windows, A8 included, the two spellings name one folder, so no test here can tell them apart. Original finding: `twsChain` looks for DDK files in `dataFolder/ddk`; `fetchDDK` stores them in `dataFolder/DDK`. The two agree only on a case-insensitive filesystem, so on Linux or macOS a fetched DDK file is not found there (`DDKFolder` and the GravIS folder still are). Left alone in A25 so that release stayed bitwise. | `grep -n "'ddk'\|'DDK'" +shLowLevel/twsChain.m +shLowLevel/fetchDDK.m` |
| A27 | M | **CLOSED v5.7.0** - `shLowLevel.vdkApply`'s documented `badSize` identifier could never be raised: its message passed `size(N)` to a `%d` slot, so `error` itself threw "Formatted arguments must be scalar". `error_id_audit` saw an identifier raised and documented and could not see that the raise throws; the bitwise test written for `g.vdkApply`, which drives the guard, found it. | `testCoefficientsVdkApplyIsTheLane` |
| A28 | M | **CLOSED v5.7.1** - both ocean chains refuse a missing mask with their own `noOcean`, before any data is read. `obpChain` had the same defect, and a quieter one: read from its code (no GAD data here to run it), an empty mask masked nothing, so the grid kept its land values and the ocean mean came back empty, without an error. Original finding: `oceanChain` documents `OceanMask` as REQUIRED, defaults it to `[]`, and does not refuse it: without a mask it fails with `MATLAB:badsubscript` in its trend fit, whatever the filter. `gravisRegionChain` refuses the same omission with `noOcean`. First misread as a consequence of `Filter = "DDK3"` - the same error for `"gauss445"` and `"none"` is what placed it. | `oceanChain` line 280, run with the preferences' data |
| A29 | M | **CLOSED v5.7.1** - the guide PDF is pure ASCII (reportlab, ASCII85 streams), so git took it for text and `core.autocrlf` rewrote it on a Windows checkout: the pull of #107 inserted 3589 CR bytes and left `startxref` pointing into a stream. Nothing noticed - the committed blob was intact, and `doc_sync`'s stamp check decodes the streams, which ignore the bytes. `.gitattributes` marks `*.pdf` (and the other binary types) `binary`; `doc_sync` now checks the attribute and the xref offset, and the offset check fired on the corrupted copy before it was rebuilt. | `git ls-files --eol docs/` |
| A30 | M | **CLOSED v5.12.1** - the lane refuses NaN too (`shAnalysisGrid:nanInGrid`), and its two NaN-exposed callers refuse under their own identifiers: `leakageCorrect` without a Mask, which reported `diverged`, and `gridScaling` with a NaN model, which returned no finite k, silently. Measured before the fix: one NaN polar cap put NaN into 153 of 289 C coefficients. **PARTIALLY CLOSED v5.8.0** - a grid holding NaN (a land-only model grid, a masked field) reached every coefficient of `shCoefficients.analysis` without an error. The class now refuses it until `Fill = value` says what the gaps mean. The lane `shLowLevel.shAnalysisGrid` still passed NaN through. | `testAnalysisRefusesNaNUntilToldWhatTheyMean`, `testNaNNeverReachesAnAnalysis` |
| A31 | L | **CLOSED v5.8.0** - `readMascon` read its time axis with a pattern of its own that took two-digit months only, so it refused GravIS's `days since 2002-4-18 00:00:00`. `readGrid` needed the same decoding, and a second copy would have been the A17 shape; both now call one private `cfTimeToYears`, and `readMascon` is bitwise unchanged on the real CSR file. | `testCFTimeUnitsAreReadOneWay` |
| A32 | H | **CLOSED v5.13.1** - an audit of the help, the html pages and the guide, asked for by Matthias, run as read-only probes over what the documentation gates do NOT read. With all 19 gates green it found: **wrong for a user** - the README quick start called `clim.amplitudeMap` with five positional arguments (three allowed); ten guide snippets and two html pages assigned `Idx=` and then used `idx`; guide G9 called `shLowLevel.plotSHMap`, removed in v3.32.0; `shSynthesis.html` and `legendreALF.html` called both functions without `shLowLevel.`; `demo_shAnalysis` looked for fetched ITSG data only in the pre-v3.16 folders, so D05/D06 never found a fetch made since (Tier A: 257 months found now, 0 before); six guide paragraphs printed a literal `%%` and one a mangled path; six html pages opened `<body>` twice and one closed `</head>` twice. **Stale** - the refuted "5-20x" on two pages; GIA "treated as exact" (v5.2.0 propagates it); "two" opt-in tests (seven); the pre-v3.16 download layout in five pages, four help blocks and the guide; fixtures "shipped in tests/test_data" (a plain clone has none); "four" suites; "six" CI gates; the guide's Edition 5, "169 unit tests" and two-part identifier convention; `standardChain`'s "DDKn (fetched on demand)". **Missing** - 28 public methods from the three class pages; guide chapters for everything after v3.26 (now 28-32 and G14); 51 of 128 functions in the guide's "Utilities" index (now 5, the utilities). The four probe rules that fire only on defects, and a one-head-one-body check, are gated as `doc_sync_audit` PROSE, fault-injected in `tools/tests/test_doc_sync_prose.py`. | `python3 tools/doc_sync_audit.py` |
| A34 | M | **CLOSED v5.22.0**, as an option - `FitClimatology = "filtered"` on `kalmanChain`, `regionalKalman` and their class routes fits the climatology to a first pass run without one, removes it, filters the residual and restores it. In the 8e closed loop 0.89-1.96 cm grid RMS against the default's 14.5 cm, never more than 2% above `Climatology = false` and better than it with a strong climatology; on the SH basis 0.43 of the default's error at worst with noise above the signal, 0.95-1.00 with noise below it. The default stays `"observations"`, by Matthias's decision, bitwise. Original finding: `Climatology = true` (`kalmanChain`, and `regionalKalman` after it) fits the observation climatology to the NOISY observations and restores it unfiltered, so the climatology's noise comes back in every output. | `tools/dev/validate_climatology_restore.py` |
| A36 | M | **CLOSED v5.23.0**, measured on A8 at `82fabb2`: the three tests ran 0.86, 0.86 and 7.04 s, and the new contract test 17.96 s - 26.7 s where 130 s were, **103 s off every run**. The remainder is not backoff: a refused connection to 127.0.0.1:1 costs about 3 s per attempt on Windows, which is why the 4-attempt half of the contract test, kept to pin that an omitted `MaxTries` is `httpFetch`'s own default, is the largest of them. Original finding: 130 s of the suite's 248 s of test time on A8 (53%) was three OFFLINE tests sleeping: `testICGEMListFixtureAndResolve` 65.5 s, `testFetchICGEMSeriesOffline` 34.0 s, `testFetchProxyPlumbing` 30.3 s, identical to 0.03 s over four runs. Each URL they make fail on purpose paid `httpFetch`'s backoff (4 tries, 2 s base, about 15 s), and `fetchTN`/`fetchICGEM` gave a caller no way to shorten it. v5.23.0 forwards `MaxTries`/`BaseDelay` (no defaults of their own) and the tests pass `MaxTries = 1`. No numerical lane is slow: the largest is `benchPointsCrossover` at 9.9 s. | A8 job logs, per-test durations |
| A37 | H | **CLOSED v5.23.1** - `designFilter` never filtered C, from v3.1.0 on. Its blocks stored `cs` as the char `'c'`/`'s'`, `applyDDK` branches on `cs == 0` (the numeric 0/1 `readDDK` stores), so every block took the S branch; `g.applyDDK(W)`, `ts.applyDDK(W)` and `standardChain(Filter = W)` with a designed W passed C unfiltered. `testDesignFilter` checked the degree RMS of C and S TOGETHER, which the S filtering alone damps. Blocks carry 0/1 now; `applyDDK` refuses any other `cs` (`badBlock`). Found by reading `readDDK`'s help, which also said `'c'\|'s'` - the help was the likely origin of the bug. | `testDesignFilterFiltersBothCoefficients` (bitwise per block) |
| A38 | H | **CLOSED v5.23.1** - `obpChain` could not finish a run: its last line called `shLowLevel.shxVersion`, a name gone since the v3.0.0 rename. Every call that passed the guards failed after the synthesis; the tests reached the guards only. Same release: `readSINEX(Only = "estimate")` returned `sigma` (not `sig`) and ignored `Index`; `hydroExtremeIndex`'s `int8` category turned NaN into -6 (now double, NaN where Z is - Matthias's call, merged). | `testObpChainRunsToTheEnd` |
| A39 | M | **CLOSED v5.23.2** - `tools/dev/fix_help.py` documented a missing default by writing ` (<default>)` after the FIRST mention of the option anywhere in the help. From v3.0.1 (`9bd487f`, the "328 findings to zero" sweep) that left 125 markers in 32 files: syntax lines that are not MATLAB (`setup_shAnalysis(Permanent (false) = true)`) and prose such as `Convert to another (GM (NaN), R (NaN)) reference`, copied into 31 generated pages. `help_audit`'s default check was satisfied by them - it only asks that the default appear on SOME line naming the option. 41 options had no other record of their default and got a proper row. `help_audit` rejects a marker outside the option's own row (`misplaced_defaults`); the writer writes only into that row. A writer that satisfies a gate by putting text where the gate looks is the A12 shape. | `python3 tools/help_audit.py`; `tools/tests/test_help_audit.py` |
| A40 | M | **CLOSED v5.23.3** - a help-versus-code review of all 234 entities, asked for by Matthias, found about 80 places where a help block contradicted its code, with all 18 gates green. Wrong for a user: `gravisRegionChain`'s `sigTrend`/`residRMS` shapes swapped; `shClimatology.periodic(k)` "1 = annual"; `Nmax` for the property `nmax`; five `ts.filter("tvANS")` option rows; inputs the help accepted and the code refused (`ts.at(year)`, `removeGIA(file)`, `restore`/`read` with a folder, `readDDK(folder)`). Corrected with the CODE as the authority, comment lines only; code defects were listed, not bent into the help (A41). | CHANGELOG 5.23.3 |
| A41 | H | **CLOSED v5.23.4** - fifteen code defects A40 recorded. The worst: `twsChain` joined its DDK candidate paths as char rows with `[;]`, a dimension error on every default `Filter = "DDK3"` call (confirmed on A8 by the first test to reach it). Also: `standardChain(OnMissing = "drop")` stopped on an interior table gap; `combineCenters` dropped GM/R and fixed ProductType "GSM" (now kept, mixed types "unknown", mixed references refused); `estimateDegree1` hardcoded R in its basis; `fetchICGEM`, `fetchITSGBackground`, `fetchITSG` (daily Catalog rows now skipped with `dailySkipped` - Matthias's call, merged), `fetchLoveNumbers` (deformation tables, two columns - inferred from the layout in 6.3, pinned on synthetic files); `shSynthesis` Method, `writeGrid` 2-D epoch, `plotSHSpectrum` struct arrays, `demo_shAnalysis(OutDir = "")`, `obpChain`/`oceanChain` Quiet; two opt-in tests now read the stored preference. | 10 tests, A8 445 runs at `b8c487b` |
| A42 | L | **OPEN** - recorded by A40/A41, deliberately not changed: `readSINEX` misreads an estimate line without a std field (needs a file of that layout); `synthesisPoints` quotes 2.0x/34x where A22 says 2.3x/37x (needs a run); `gravisRegionChain` has `rep.basins` for Antarctica only; `standardChain`'s `rep.files` is the raw listing; MaxFailures counts in total. And one test whose reach is unverified: `testStandardChainDropsAnEpochInAnInteriorGap` assumes the TN-13 fixture spans 2017-07..2018-05; if the fixture copy ends earlier it tests the end of the table instead. | CHANGELOG 5.23.4 "Recorded, not changed" |
| A35 | H | **CLOSED v5.20.0** - `estimateVAR` with `Order` >= 2 built its Yule-Walker block matrix from Sigma(i - j) where E[x_(t-i) x_(t-j)'] = Sigma(j - i) belongs: each block transposed. Exact for `Order = 1` and for 1 x 1 blocks, so no default call and no earlier test could see it; a multivariate VAR(2) of a stationary truth (radius 0.76) came back with radius 1.45, missing its own Yule-Walker equations by 0.30 of Sigma(0). Present since the function was written (2026-08-17); `kalmanChain` and `regionalKalman` at `Order >= 2` inherited it. The Python oracles built the matrix correctly and so never disagreed with anything MATLAB was asked; 8i's VAR(2) identity test on A8 is what reached it. | `testEstimateVAROrderTwoSolvesTheYuleWalkerEquations` |
| A33 | M | **CLOSED v5.21.0** - `twsChain` and `gravisRegionChain` (and through it the Greenland and Antarctica chains) take their masks from `readBasin`; `jsondecode` lives there only. **The finding's premise was wrong, measured**: the chains recentre each polygon at its circular-mean longitude, so Loire, Niger and Volta were never broken. The defect was elsewhere - Antarctic basin 302's ring winds once around the pole, and the old rule left the cap south of -88.54 outside: 686 cells of the 1-degree grid differ, net 137,000 km2, 1.2 percent of the Antarctic area. Every other basin agrees cell for cell except two ring-edge cells (Mekong, Volga, distance 1e-14 deg). Pinned by `testGravisChainMasksAreReadBasinRegions`, which keeps the old rule as the captured reference. Original finding: GravIS basin GeoJSON is parsed in four places (`twsChain`, `gravisRegionChain`, `greenlandChain`, `antarcticaChain`), each converting `[lon lat]` rings itself; three rivbas basins (Loire, Niger, Volta) cross lon 0, where `evalMask`'s planar polygon test in `[0, 360)` breaks. | `grep -ln jsondecode +shLowLevel/*.m` |
| A15 | M | **CLOSED v4.0.0** with A3 — `kernelFactors`, `shSynthesisGradient` and `seaLevelFingerprint` now own their identifiers, and the tests that pinned the old names were remapped per raising file (the same old id mapped to two different owners, so a global replace would have been wrong). Original finding: A3 is **wider than the audit's 12**: `kernelFactors` (`shSynthesis:missingLoveNumbers`, `:badQuantity`, `:heightInvalid`), `shSynthesisGradient` (`shSynthesis:badInput`) and `seaLevelFingerprint` (`shSynthesis:missingLoveNumbers`) also raise identifiers they do not own. Unlike `shSynthesisDeformation`'s, these ARE documented and pinned by `testContract`/`testCorrectness`, so renaming them is a MAJOR change. Belongs in WP1's identifier sweep, not in a patch. | `grep -rn "shSynthesis:" --include=*.m` |
| A14 | M | **CLOSED v3.33.1** — the three gate self-tests in `tools/tests/` (committed in v3.32/v3.33) were **never run by CI**, and `test_legacy_name_tolerated` had been broken since the v3.33.0 sweep drained `LEGACY` to empty — an untested instrument, silently. CI now runs `tools/tests/`; the stale test asserts the mechanism with a temporary entry instead of pinning a member name. | `.github/workflows/ci.yml` before/after |
| A13 | L | **CLOSED v3.34.0** — the km conversion is the `RadiusKm` option, default unchanged at 6371 so no number moves, documented as the MEAN radius (deliberately not the coefficients' reference radius 6378.1363 km) and overridable. Pinned by `testResolutionMapRadiusIsAChoice`, a metamorphic test: the angular half-widths are radius-invariant, every km figure scales exactly with it, and `anisotropy` — a ratio — does not. That test also removes `resolutionMap` from A10's never-named list. | `+shLowLevel/resolutionMap.m` |
| A16 | M | **CLOSED v3.34.0** — the **test count in this file was wrong** and so was the v3.33.1 prediction. `grep -c '^function test'` counts the script-based harness entry point as a test and misses every `bench*` method and every parameterised expansion: it said 261, the prediction said 262, the self-hosted runner ran **268**. `tools/dev/count_tests.py` now reports methods and runs per class, expands `TestParameter`, and exits non-zero on `--executed` mismatch; CI prints it. | PR #95 `runAllTests (self-hosted)` log vs `count_tests.py` |
| A12 | M | **CLOSED v3.34.0** — `help_audit.py` checks struct output fields in BOTH directions: documented ⇒ assigned, and assigned ⇒ documented. **Every one of the 96 documented struct outputs is now covered**: 79 carry a field list verified against the source, 17 name the function that builds them (delegation), **0 are prose**. The sweep found **eleven** help blocks naming fields the code does not produce — `shIndex`'s `nmax`/`Nmin` (the FIELDS are `Lmax`/`minDegree`, so `idx.nmax` errored), `shReadGFC`'s `tide` (it lives in `header.tide_system`), `readSINEX`'s `header`, `gravisL2B`'s `files`, and the eight found by hand in v3.33.1 — plus 55 fields the code returns that the help never named. A mechanical prose→list rewrite was written and **discarded**: it produced confident nonsense (`'full-blocks'` split at a field name, nested struct-array subfields hoisted), so all 79 were converted by hand against the source. | `python3 tools/help_audit.py` (last line) |
| A11 | L | **CLOSED v3.33.1** — `Contents.m` is 78 lines; the 74 'New in v…' sections moved to `CHANGELOG.md`. The six versions that existed ONLY in `Contents.m` (v2.1, v2.2, v2.3, v2.4, v2.4.1, v2.4.2) were written into the changelog in the same commit and the version sets were diffed to prove nothing was lost. Original finding: `Contents.m` (1149 lines) is a full changelog duplicate: "New in v…" sections for 60+ releases, out of chronological order (v2.5 after v2.4.2, v3.1.0 inside the v2.4.1 block). `help shAnalysis` prints all of it. The CHANGELOG is the authority; Contents.m should carry the product line, the class overview and the quick start only. | `grep -n "New in" Contents.m` |

### 4.2 Inferred (needs Tier A measurement before any decision)

| # | Topic | What was read | What must be measured |
|---|---|---|---|
| B1 | **MEASURED, NOT BUILT v5.12.2** - the latitude-first recursion is 1.11-1.69x faster raw and 0.92-0.99x as a drop-in (the permute back), below WP2's 2x bar; bitwise identical. Original: `legendreALF` writes every `P(n+1,m+1,:)` into a 3-D array with page stride `(nmax+1)^2`; the inner `for n` loop touches `nlat` non-contiguous doubles per iteration. A `(nlat, n1*(n1+1)/2)` packed layout or per-latitude 2-D slabs is typically 2–5× faster in MATLAB. | source | wall time n=96/180 lat and n=720/1441 lat, 15 repeats, median ratio |
| B2 | `shSynthesis` forms the full `P` (or streams bands) and reduces with `sum(KC .* Pk, 1)` per latitude — two `(n1×n1)` dense passes per latitude. A Clenshaw/per-order recursion needs no `P` and is the standard for point synthesis (`synthesisPoints`, station lists). | source | same protocol; expected win largest for scattered points |
| B3 | **ADDRESSED v5.5.0 (WP3)**: `Surface = "ellipsoid"` in synthesis and gradient, the radius from `shLowLevel.ellipsoidRadius`. Measured, the ellipsoid lies 21.4 km inside the sphere at the poles and (R/b)^(n+2) there is 1.23 at n 60 and 1.84 at n 180. Original: Evaluation surface is a sphere of radius `R` (+ scalar `Height`). Evaluating on the ellipsoid surface `r(φ)` (latitude-dependent height in the existing `(R/r)^p` law) is not offered. For geoid/gravity users the sphere approximation leaves a known ~few-cm/mGal signature at high latitudes. | `kernelFactors`, `shSynthesis` | closed-form check against ellipsoidal reference values (Python oracle) |

### 4.3 Missing functionality (keyword scan, 0 hits in source → verified absent)

| # | Capability | Why it belongs here | Nearest existing building block |
|---|---|---|---|
| C1 | *(moved out to a GNSS toolbox, 2026-09-10 - see WP4)* **GNSS inversion** (displacements → loading coefficients / TWS) and **joint GRACE+GNSS** estimation | forward exists (`shSynthesisDeformation`), inverse does not; the joint NEQ combination machinery (`neqCombine`, VCE) exists | `shAnalysisGrid` ("ls" mode), `neqCombine`, `vceRescale`, `slepianBasis` |
| C2 | *(moved out to a GNSS toolbox, 2026-09-10 - see WP4)* GNSS time-series I/O and station-wise comparison metrics (WRMS reduction, annual amplitude/phase, correlation with `effectiveCorr`) | today a user must write the reader and the metrics | `compareSeries`, `effectiveCorr`, `fitDeterministicModel` |
| C3 | Earth-rotation excitation (χ1, χ2 from C21/S21; ΔLOD from C20) | degree-2 is the best-determined GRACE signal; standard in SHBundle/GRAMAT lanes | `shSeries`, `poleTideConvert` conventions |
| C4 | Data-driven leakage correction (Vishwakarma et al. 2017) | model-independent alternative to the forward-model lane; "data-driven" appears only for the tvANS covariance | `leakageCorrect`, `basinKernel`, `shGaussianFilter` |
| C5 | GIA as an ensemble (mean + per-coefficient σ, e.g. Caron 2018) propagated into basin sigmas | `removeGIA` takes one deterministic rate field | `removeGIA`, `mcPropagate` |
| C6 | Swarm / kinematic-orbit series for the 2017–2018 gap | ICGEM lists Swarm series (the user places them in `series/`); reading them is untested, gap-bridging (rescaling to GRACE noise) does not exist | `shSeries.fromFolder`, `combineCenters` |
| C7 | Hydrological-model comparison (GLDAS/WGHM netCDF → grid → `shCoefficients.analysis` → same filter as GRACE) | needed for scaling factors and for C4; `analysis` exists, the reader/regridder does not | `writeGrid` (netCDF write exists; read does not) |
| C8 | Clenshaw summation / MEX-OpenMP option / single precision | none present; MEX is optional-only under the base-MATLAB rule (pure fallback mandatory) | B1/B2 |

### 4.4 Documentation vs the MathWorks layout

MathWorks reference pages have a fixed skeleton: title + one-line H1 →
**Syntax** (one call form per line, each a link) → **Description** (one
paragraph per syntax) → **Examples** (collapsible, runnable) → **Input
Arguments** (positional, then *Name-Value Arguments* with `Name=value`
form, type, default) → **Output Arguments** → **More About** → **Algorithms**
→ **References** → **Version History** → **See Also**. Category pages list
functions in a two-column table (name | H1 line). The browser needs
`info.xml` + `helptoc.xml` + `builddocsearchdb(<html>)` → `helpsearch-v4`
(R2022a+), and `demos.xml` for the Examples tab. shAnalysis has the first two
(A7) and a page skeleton that varies per page (A8). The existing generator
already parses every help block into `api_data.py`; the missing step is a
per-entity page template, a shared CSS and the search database.

### 4.5 Numerics review of 9.3.1 (2026-12-04)

The full report is `tools/dev/numerics_review/REPORT_9.3.1.md`. The probes beside it reproduce every finding. The IDs below are the report's.

**How it was run.**
- Tier A on MATTHIASPC (R2026a), on a clone of `8909131b`.
- Full mode, standard depth.
- Baseline: 515 runs, 513 passed, 0 failed, 2 filtered by design.
- Six parallel reviewers covered 123 files. Every defect probe was rerun by the coordinator in a fresh session and fails as reported: 82 probes pass, 56 fail, and the failures are exactly the defect probes.

**What held.**
- The closed loop recovers a 1 m cap to −0.040 % after leakage correction.
- Filter + RTS equals joint least squares to 6e-16.
- Ring analysis is exact to 5e-16.
- Results are bit-reproducible and thread-invariant to ≤ 5e-14.

**What did not.** Every finding below is measured; N-002 is also derived against the IERS text. Severity: C = Critical, H = High.

| ID | Sev | Finding | Effect | WP |
|---|---|---|---|---|
| N-001 | C | `synthesisPoints` Clenshaw (the default path) multiplies an unscaled degree sum by the 1e-280-scaled P̄mm, giving Inf·0 | NaN without error from nmax ≈ 1500 (89°) and from nmax 2000 at ≥ 60° | WP17 |
| N-002 | C | `poleTideConvert` ocean S21 uses −2.1778e-10·(m2 **+** 0.03365 m1). IERS 2010 eq. 6.24: −1.7232e-10·(m2 **−** 0.03365 m1) | 2.6–5.4 % of ΔS21 (≤ 3.1e-12); its test pins come from a transcription of the same formula | WP17 |
| N-003 | C | `shCoefficients` plus/minus never compare `tideSystem`; shSeries carries none | zero_tide − tide_free: ΔC20 4.2e-9, up to 0.79 m EWH | WP17 |
| N-004 | C | `mcPropagate` one-pass variance `acc2/N − mu²` | sigma 3.04× the truth for a C20 functional | WP17 |
| N-005 | H | `fitDeterministicModel` ARCorrect applies the zero-frequency AR(1) factor to periodic columns | annual sigma 1.33×, semi-annual 2.04× too large (Monte Carlo, 4000 series) | WP18 |
| N-006 | H | `fitDeterministicModel` dof counts zero-weight epochs | sigmas 0.64× too small | WP18 |
| N-007 | H | `shReadGFC` ignores the header's `errors` keyword (ICGEM spec pp. 3–4) | `errors no`: C20(t) NaN; `calibrated_and_formal`: C20(t) off by 2e-8 | WP19 |
| N-008 | H | `combineCenters`: a single-centre month has zero redundancy, so s2 becomes 1e-300 | sigma 1.4e-23 instead of about 9e-10 | WP18 |
| N-009 | H | `shAnalysisGrid` rings `residRMS` ignores orders > nmax | reports 1.7e-17 where the truth is 0.295 | WP21 |
| N-010 | H | `legendreALF` near-pole claim (3e-11) is refuted | 2.57e-10 at n 2190, 89.99° | WP21 |
| N-011 | H | `chi2Quantile` claim of ≤ 3.5 % for k ≤ 10 is refuted | 7.1 % at α 1e-4, 15 % at 1e-6; lower tail −85 % | WP18 |
| L-001 | H | `gridScaling` tests detect 2 of 6 injected faults | — | WP16 |

**Smaller findings, by work package.** These are 25 Medium and 30 Low findings:
- non-finite input that comes out silently as 0, eps or NaN fields (WP20);
- GM/R and sigma handling in the series operators (WP18, WP20);
- reader and time edge cases (WP19);
- tolerances 30× to 10⁶× looser than their claims, and sigma paths no test reaches (WP16).

Fault detection is 122 of 143 mutations. None of the sigma defects above is caught by a test.

**Open questions** (report §15):
- Q1: no output has a required accuracy. **Decided 2026-12-04:** none is set, because accuracy depends on the input data. The criterion is that the calculations contribute a bounded, ideally no, error to the budget (§2).
- Q2: does Horvath 2018 eq. 2 mean a degree RMS or a per-coefficient sigma? This decides N-024, the Kaula fit feeding VDK, which is too weak by up to (2l+1) if read one way. **Decided 2026-12-04:** [a, b] is the average sigma per coefficient of a degree, the Kaula rule. vdkApply reads it right; signalVarianceKaula must fit that, not the degree RMS (21d).
- Q3: are mid-month epochs required toolbox-wide (N-021)? **Decided 2026-12-04: yes** (§2; 19c).
- Q4: what should happen to DDK degrees above the filter's Lmax (R-005)? **Decided 2026-12-04: zero them**, as filterSH does (20d).
- Q5: the LOD scale, 86164 s or 86400 s. **Decided 2026-12-04 from the IERS Conventions (2010) v1.3.0, supplied by Matthias:** 86400 s (Glossary: the length of day against 86400 SI s; eq. 7.21: m3 the fractional rate variation). Built in 10.4.0.

### 4.6 Readability review of 10.4.0 (2026-12-04)

The full report is `tools/dev/readability_review/REPORT_10.4.0.md`; the IDs below are the report's.

**How it was run.**
- Tier A on MATTHIASPC (R2026a), full mode, at `main` `6e0ad629`. Read-only.
- Pre-pass: `checkcode` on 162 files, plus the repo's ten documentation and API gates on a clean clone (0 findings each).
- Six parallel reviewers, merged and de-duplicated by the coordinator; every High was re-read at its cited line.
- Help examples were traced through the code, not run.

**Result.** 40 High and 90 Medium findings; Low counted per category. Every proposal is bit-identical, or marked "needs a numerical change, not proposed here".
- **One name, two meanings or units** (A-001 … A-012): `R` in km in the Gaussian weights against m everywhere else; `Kaula`, `Shrink`, `Covariance`, `Mask`; two spellings for water density and the ellipsoid.
- **Help wrong for the user** (E-001 … E-026, A-013, A-014): the README quick start fails as typed; six examples do not run; wrong units or meanings for `trendGrid`, `GroundNoise`, `negLogLik`, `plotBasinSeries`' input; `fan` lists its radii in reverse.
- **Structure** (C-001 … C-021): 64 functions above McCabe 15; about a dozen helpers in 3–9 copies.

**Decisions** (taken 2026-12-04, Matthias: "R1 PascalCase", "R2 approved"):
- R1: shared physical options are PascalCase toolbox-wide (`RhoWater`, `SemiMajorAxis`); the snake_case spellings (`rho_water`, `rho_ave`, `a`, `f`) become deprecated aliases in WP27.
- R2: `Algorithm`/`Method` choose the compute path, `Mode` chooses the output shape (A-016); WP28 applies it.

**Found during WP24, outside a text-only WP** (closed in 10.6.1):
- `kalmanChain(..., Smoother=false, StoreCov="full")` read `filt.dPf`, which `kalmanFilter` fills only for "diag" and "matfile". Fixed: it reads diag(Pf); the three stores give the same series bit for bit (`testKalmanChainFilterOnlyStoresAnyWay`, which fails on 10.6.0 with MATLAB:nonExistentField).
- `buildCondFun`: Kvas (2019, p. 34, below eq. 2.120, f(psi) = exp(-psi/psi0)) chooses "a psi0 corresponding to a half-width of approximately 1100 km". His psi0 is 1100/ln 2 = 1587 km; the help example now passes that. The thesis title was wrong in six helps and is corrected ("... from satellite data in near real-time", doi:10.3217/978-3-85125-771-7).

---

## 5. Work packages (proposals — tick to approve)

Every WP below states: goal, scope, acceptance, tests (categories per
`scientific-toolbox-discipline`), oracle, dependencies, size, version. Sizes:
S ≤ 1 session, M 2–3, L 4–6, XL > 6. "Oracle" names what the result is
checked against that was not built here; a WP without one is not ready.

Proposed order: WP0 → WP1 → WP6 → WP2 → WP3 → WP4 → WP5 → WP7. WP0/WP1/WP6
are hygiene and can run in one release train (3.34.0 or 4.0.0, see WP1).

### WP0 — Record and hygiene   `[x] DONE in v3.33.1` (2026-09-08)
- **Goal**: this file becomes the single point of truth; the rot in §4.1 is
  removed and made impossible to recur.
- **Scope**: commit `CLAUDE.md`; delete the retired handover reference in
  CHANGELOG line 82 wording ("from the v3.28 handover" → "from CLAUDE.md
  §…"); fix A4 (7 duplicate `Outputs`) and extend `help_audit.py` to reject
  duplicate section headers; fix A5 (delete `docs/apiReference.html`, or make
  `make_apiref.py` write both and `doc_sync_audit.py` compare them); fix A6;
  A1: regenerate the guide PDF and add a VERSION check of the PDF footer to
  `doc_sync_audit.py` (parse page 1 text; fails if ≠ `Contents.m`); A3 partial:
  `shSynthesisDeformation` gets its own identifiers (its callers are
  `g.deformation` tests — update); A11: move the "New in v…" history out of
  `Contents.m` into `CHANGELOG.md` (check no entry is lost by diffing the two),
  keep product line + class overview + quick start + "see CHANGELOG".
- **Acceptance**: gates zero; `help shAnalysis` < 120 lines; PDF footer
  version = `Contents.m`; fault-injection: a duplicated `Outputs` header and a
  stale PDF stamp each make the gate exit non-zero.
- **Tests**: `contract` (identifiers of `shSynthesisDeformation`), gate
  self-tests in `tools/tests/`.
- **Oracle**: none needed (documentation and tooling).
- **Size**: S–M. **Version**: PATCH (3.33.1) unless bundled with WP1.

### WP1 — Legacy-core modernisation   `[x] DONE in v4.0.0` (2026-09-09)
Approved by Matthias on 2026-09-09 as option (a), the hard break.
- **Goal**: A2 + A3. The six `inputParser` functions get `arguments` blocks,
  `Name=value` options in the house casing (`Quantity`, `Nmin`, `Nmax`,
  `Method`, `MinOrder`, `PolyOrder`, `WindowLength`, `Units`, …) and
  `shLowLevel:<fn>:<reason>` identifiers; the 9 html syntax blocks follow.
- **Scope**: `shSynthesis`, `shDestripe`, `shGaussianWeights`, `shDegreeRMS`,
  `plotSHSpectrum`, `plotSHCoeffTriangle`; `shReadGFC`, `shEvalGFCT`,
  `shSpectralCrossover`, `requireGeoMap` identifiers. Decision needed from
  Matthias: (a) hard break in **4.0.0** (consistent with the v3.0.0 and
  v3.33.0 precedents, no shim), or (b) one release with a shim that maps the
  old lowercase names and raises the old identifiers with a deprecation
  warning. Recommendation: (a) — the class methods already hide these calls
  and a shim doubles the surface the gates must check.
- **Acceptance**: `grep -l inputParser +shLowLevel` returns nothing; every
  raised identifier is documented in that file's ERRORS block and starts with
  `shLowLevel:`; `nv_casing_audit.py` extended to fail on any lowercase
  option name; bitwise-identical numerical output before/after
  (`metamorphic` test against frozen fixtures of v3.33.0).
- **Tests**: `contract` for every renamed option and identifier; `metamorphic`
  old-vs-new on the shipped fixtures.
- **Oracle**: v3.33.0 outputs frozen into `tests/test_data` (fixtures tag
  bump `fixtures-2026-09`).
- **Size**: M. **Version**: MAJOR (4.0.0) under (a).

### WP2 — Speed budgets, then speed   `[x] STEP 1 DONE, A9 CLOSED (v5.4.1); STEP 2 B2 DONE (v5.1.0), CORRECTED (v5.3.0); B1 MEASURED, NOT BUILT (v5.12.2)`
Approved by Matthias on 2026-09-09 ("Go ahead with WP2"), which
supersedes the "A9 is ok" acceptance recorded the same day.

**v5.3.0 closed the two halves that needed a machine.** The acceptance
machine has baselines for all fourteen budgets, so WP2's "green on both
machines" is satisfied for the first time; and B2's dispatch constant was
re-measured IN MATLAB, where the crossover it encoded turns out not to
exist (A22). The budget factor stopped being a specification and became a
measurement — two of them, because one number could not serve a set that
holds both 171 ms guards and 0.8 ms crossover brackets. A9 is still open;
see its row for the specific remaining work.

**Step 1 shipped in two halves.** v5.0.2 built the HARNESS (ten
budgets, 15 repeats, median against 3x a per-machine baseline,
`perf_baseline_audit.py`, 24 self-tests) with every budget FILTERING,
because a budget cannot be asserted before it has been measured.
v5.0.3 committed the BASELINES that A8 then measured, drained
`NO_BASELINE`, and the budgets assert.

**A9 is downgraded, not closed**, and the reason is the factor rather
than the machinery: 3x catches a blow-up, not the 1.3x creep A9 names.
The statistic that would justify tightening it is the BETWEEN-run
spread, and one run cannot measure it. Do not tighten from the
within-run figures the first run produced (median/min <= 1.043 above
20 ms) — they describe 15 repeats inside one process, not two runs on
a shared machine.

**Step 2, row B2: DONE in v5.1.0.** `synthesisPoints` gained
`Method = "auto" | "direct" | "clenshaw"`. Measured in
`tools/dev/validate_points_clenshaw.py` against the per-point code it
replaces: `direct` (batched Legendre, BITWISE) 52-61x, `clenshaw`
(per-order lumped coefficients, no `Pbar` ever formed) 68-356x over
three configurations (nmax 60 at 200 and 2000 points, nmax 120 at
2000). On A8 the 2000-point clenshaw case measured **0.0221 s against
the retired path's 2.2829 s - 103x**; the MATLAB win is smaller than
numpy's because MATLAB's array ops were never the bottleneck. The two
shipped paths cross between 100 and 200 points at BOTH nmax 60 and 120 —
the crossover barely moves with degree, which is why `ClenshawFrom` is
one scalar (150) and not a rule in `nmax`. **That 150 is numpy, not
MATLAB**, and both paths are budgeted so A8 can replace it.

**Two things that did NOT need changing, checked rather than assumed.**
The GRID default was already the faster one: `shSynthesis`'s `auto`
picks FFT for any uniform full-circle longitude vector, measured at
1.40x direct in v5.0.3 (where `benchSynthesisFFTvsDirect`'s comment had
claimed 5-20x). And `shSynthesisDeformation` does NOT share the
per-point pathology — it calls `legendreALFDeriv` once with the whole
latitude vector. An earlier note in this session said the restructure
applied to it; that was wrong.

**B1 (packed Legendre) is the weaker candidate** on the v5.0.3 numbers:
`legendre_n720` is 0.285 s against `synthesisPoints`' 2.28 s.

Two deviations from the scope below, both stated rather than smuggled:
the budget is an absolute median per machine, NOT a per-repeat ratio
against a calibration workload (a ratio is machine-independent only if
the calibration scales like the workload, and none tracks both a
BLAS-bound reduction and a memory-bound recursion); and the acceptance
machine half of "both machines" is unreachable while the bridge is
gone, so A8 is the only machine that can be calibrated from here.

- **Goal**: A9 + B1/B2. First make speed measurable, then only what the
  measurement justifies.
- **Scope, step 1 (budgets)**: `testPerformance` gains ratio budgets for
  `legendreALF` (n96/n360/n720), `shSynthesis` fft and direct, `synthesisPoints`,
  `shAnalysisGrid` rings, `applyDDK`, one `leakageCorrect` iteration, one
  `kalmanFilter` step; each budget = 3× a baseline measured on the acceptance
  machine and A8 in the same repeat, 15 repeats, median of per-repeat ratios;
  N and provenance in `tests/perf_log.csv`. **Step 2 (candidates, each its own
  row, each measured before built)**: B1 packed/2-D Legendre layout; B2
  Clenshaw path for `synthesisPoints` and station-mode deformation; optional
  `shLowLevel.legendreALF(..., Layout="packed")` only if the win is ≥ 2×.
  Explicitly out of scope: MEX/OpenMP (C8) until a pure-MATLAB row shows a
  hot spot ≥ 30 % of a validated chain's wall time; single precision (no
  demonstrated need at n ≤ 2190 and it breaks the 1e-15 identities the tests
  pin).
- **Acceptance**: budgets green on both machines; any accepted optimisation
  is bitwise (or ≤ 4 eps with the term named) against the current code.
- **Tests**: `speed` (ratios), `metamorphic` (old = new), `precision`
  (addition theorem Σ_m P²_nm = 2n+1 at n=2190, lat 89.99°, existing 3e-11).
- **Oracle**: `tools/audit/audit_alf_ref.json` (50-digit mpmath references)
  for Legendre; `validate_gradient.py` for synthesis.
- **Size**: M (step 1) + M (step 2). **Version**: MINOR. **Tier A required.**

### WP3 — Ellipsoidal surface and accuracy completeness   `[x] DONE in v5.5.0` (2026-09-10)
Approved by Matthias on 2026-09-10 with **self-consistency acceptance only**
("Yes, but you can drop the EGM2008 reference. Self-consistency is fine").
Shipped: `Surface = "sphere" | "ellipsoid"` in `shSynthesis`,
`shSynthesisGradient`, `g.synthesis` and `g.gradient`; the new
`shLowLevel.ellipsoidRadius` as the one place r(phi) is computed. Oracle
`tools/dev/validate_ellipsoid.py` (five claims, every one against an
independent route inside the file). The sphere path is bitwise unchanged on
26 of 26 outputs captured from the pre-WP3 code; with f = 0 and a = R the
ellipsoid path reproduces the sphere bitwise. Three deviations from the text
below, each in the changelog and in 6.1: the geoid is REFUSED on the
ellipsoid (it also needs gamma(phi)), `synthesisPoints` got the helper and
not an option, and the class methods forward `Surface`.

- **Goal**: B3. `Surface="sphere"|"ellipsoid"` in `shSynthesis`,
  `synthesisPoints`, `shSynthesisGradient`: evaluate at `r(φ)` of the default
  ellipsoid (`f` overridable) for every quantity that has a radial law
  (`kernelFactors` already returns the exponent; surface quantities keep
  erroring, as `gradient` does for `up`).
- **Acceptance**: geoid/gravity disturbance on the ellipsoid agree with a
  Python oracle (per-point upward continuation) to 1e-12 relative; the
  `Surface="sphere"` path is bitwise unchanged.
- **Tests**: `precision`, `metamorphic` (sphere path unchanged), `robustness`
  (poles, `Height` + `Surface` combined), `contract`.
- **Oracle**: `tools/dev/validate_ellipsoid.py` (new, numpy); published
  EGM2008 geoid undulations at a handful of points as `reference`.
- **Size**: S–M. **Version**: MINOR.

### WP4 — GNSS lane (C1, C2)   `[-] MOVED OUT` (2026-09-10)
**Moved out of shAnalysis by Matthias on 2026-09-10**, to become a GNSS
toolbox of its own, to be worked on later ("GNSS data need preprocessing";
"Inversion and joint combination shall also be part of the GNSS
toolbox"). Nothing of WP4 was built. The proposal below, the facts
gathered for it and the six questions that were open went into a
handover note that is kept OUTSIDE this repository, by the same
decision. Do not start WP4 here: the reader, the preprocessing,
`compareGNSS`, `invertLoading` and `combineGRACEGNSS` belong to that
toolbox. What shAnalysis offers it is the forward side - the
deformation synthesis (`shSynthesisDeformation`, `g.deformation`), the
Love numbers and their CE/CF/CM frames, and `neqCombine`. The original
proposal stays below as the record.

- **Goal**: close the loop forward ↔ inverse and make station comparison a
  one-call operation. Base MATLAB only; `lsqvce`/`referenceSystem` are not
  dependencies — VCE is already inside `neqCombine`/`vceRescale`, frames are
  in `readLoveNumbers`.
- **Proposed functions** (names/signatures for approval, not final):
  - `shLowLevel.readGNSSSeries(files, Format=("tenv3")|"pos"|"csv") → table`
    with columns `site (string)`, `lat`, `lon` (geodetic deg, converted
    internally), `t (datetime)`, `dN dE dU (m)`, `sN sE sU (m)`, `frame`.
  - `shSeries.deformation(stations, kn=,hn=,ln=, Frame=("CF"), Nmin=1)
    → table` : per-epoch NEU prediction at station list; epoch matching via
    `shSeries.at`; degree-1 handled by the same CE/CF/CM conversion the Love
    numbers carry (GNSS lives in CF, GSM+TN-13 in CM — the function refuses
    when `Frame` and the coefficients' degree-1 frame are not both declared).
  - `shLowLevel.compareGNSS(gnssTable, predTable, Detrend=true, Periods=[1 0.5])
    → stats` : WRMS before/after subtraction, WRMS reduction %, correlation
    with `effectiveCorr`, annual amplitude/phase for both, per site and
    network median.
  - `shLowLevel.invertLoading(gnssTable, Nmax, Method=("global")|"slepian",
    Basis=…, Regularisation=("kaula")|"tikhonov"|"none", Lambda=…, Frame="CF")
    → [shSeries, info]` : per-epoch LS of NEU residuals on loading
    coefficients (design from the deformation kernels
    `R h'/(1+k')`, `R l'/(1+k')` and `legendreALFDeriv`), regularisation via
    the existing Kaula path of `shAnalysisGrid`, posterior covariance
    returned; Slepian variant for regional networks.
  - `shLowLevel.combineGRACEGNSS(neqGrace, neqGnss, …)` : thin wrapper over
    `neqCombine` with the GNSS NEQ built by `invertLoading(…, Output="neq")`.
- **Acceptance**: checkerboard/synthetic-load recovery to 1e-10 in the
  noise-free case; with realistic station noise the posterior σ matches a
  1000-run Monte Carlo within 10 %; frame round-trips exact; on a real
  network (Greenland GNET or Amazon) the WRMS reduction is positive and
  reported, not asserted.
- **Tests**: all seven categories for `invertLoading`; `reference` against
  Kusche & Schrama 2005 / Fu & Freymueller 2012 magnitudes; `robustness`
  (missing epochs, single-component sites, poles).
- **Oracle**: `tools/dev/validate_gnss.py` (numpy: synthetic load → NEU →
  inversion) plus one published station series comparison.
- **Size**: XL. **Version**: MINOR (new API; nothing existing changes).

### WP5 — Geoscience add-ons (C3–C7)   `[x] DONE - 5e v5.8.0, the method of scale v5.9.0, 5a v5.10.0 + v5.11.0, 5d v5.12.0` (tick per row)
| Row | Function | Oracle | Size |
|---|---|---|---|
| 5a `[x]` **DONE v5.10.0 + v5.11.0** (approved 2026-09-10; Chen & Wilson 2003 eq. (1), supplied): `shLowLevel.rotationExcitation` and `ts.excitation`, with the IERS 2010 constants by default and dLOD in ms (ESMGFZ PDD eq. 2.8, read as 2 pi / Omega and confirmed against the observed length of day); checked against ESMGFZ HAM + SLAM by an opt-in test | `shSeries.excitation(kn=…, Convention=…) → table(t, chi1, chi2, dLOD)` from C21/S21/C20 with the IERS 2010 conventions and the Love-number/frame factors; input in the pole-tide convention `poleTideConvert` knows | Chen & Wilson formulas; a published GRACE excitation series | S–M |
| 5b `[x]` **DONE v5.4.0**; its follow-on, the method of scale (`Method = "scale"`, thesis eq. 3.28), **DONE v5.9.0** | `shLowLevel.leakageDataDriven(gridSeries, latDeg, lonDeg, Mask=, Filter=)` - Vishwakarma's method of deviation. **Unblocked by Matthias supplying the author's PhD thesis** (chapter 3, eqs. 3.19-3.29) on 2026-09-09; the row had been STOPPED because the equations were unreachable, and that block was real - two details decide whether the method works and neither is guessable: the deviation integral is weighted by the FILTERED catchment function, and the leakage extrapolation corrects a PHASE while the deviation integral deliberately gets none. Oracle `tools/dev/validate_leakage_datadriven.py`: decomposition closes to 4.3e-15, filter self-adjointness 5.0e-16, phase measure/shift are mutual inverses to 7.1e-15 deg, closed loop removes 63% of the damage (MATLAB 55.3% on the `testCorrectness` fixture, whose grid and basin geometry differ). Three deviations from this row's sketch, all recorded in the changelog: `Filter=` not `Radius=` (matches `leakageCorrect`), a grid stack not an `shSeries` (a class method is WP7), and NOT `leakageCorrect`'s `info` layout - the two return different things, a corrected field against a corrected series. | thesis eqs. + closed loop | M |
| 5c `[x]` **DONE v5.2.0** (the row was never ticked when it shipped; corrected in v5.4.1) | `removeGIA(gia, Sigma=…)` accepting a σ field; σ propagated into `basinAverage` sigmas and `mcPropagate` | analytic vs MC on a synthetic ensemble | S |
| 5d `[x]` **DONE v5.12.0** (approved, and its method set, 2026-09-10): `shLowLevel.bridgeGaps` and `ts.bridgeGaps` - the Kalman-filtered QuantumFrontiers HLSST_SLR_COMB2023s at 750 km, calibrated on the overlap by an offset, a per-degree scale and a per-degree sigma, every month GRACE lacks filled and flagged in the epoch names. Held out and bridged back, the fill's error is 0.38 of the GRACE signal | Swarm: `fetchICGEM` Swarm series read and `combineCenters`-style rescaling to GRACE noise for 2017-07..2018-05; `shSeries.select` gap policy | published Swarm-vs-GRACE degree-RMS ratio | M |
| 5e `[x]` **DONE v5.8.0** (approved 2026-09-10): `shLowLevel.readGrid`, and `Fill` on `analysis`; the real file is the GravIS TWS grid instead of GLDAS | `shLowLevel.readGrid(ncfile, Var=…)` (netCDF → grid + metadata, inverse of `writeGrid`) so GLDAS/WGHM enter `shCoefficients.analysis` | `writeGrid` roundtrip; one GLDAS file | S |
Version: MINOR per approved row.

### WP6 — Documentation to the MathWorks layout   `[x] STAGES 1-2 DONE in v3.34.0, STAGE 3 in v5.0.1; topic categories deferred`

**Stage 1 (done)**: `make_refpages.py` + `html/shAnalysis.css` + the
`refpages_audit.py` gate + `helptoc.xml` entry — 199 pages, one skeleton,
one stylesheet. Items (1), (2) partly, (3) partly, (4) partly.
**Stage 1 measurements that changed the plan**: item (6), per-entity
Version History, FAILS its own >80% bar (74% strict / 81% loose-and-wrong)
and is dropped; item (3)'s "existing tag categories" do not exist in the
data (helptoc-derived mapping: 163/198, 75 in one catch-all), so topic
categories need an editorial decision from Matthias.
**Stage 2 (done in v3.34.0)**: the 50 narrative pages link the shared
stylesheet and use one structural heading vocabulary (A8 closed);
`demos.xml` generated from the demo registry (A7's Examples tab);
`setup_shAnalysis(Docs=true)` already built the search index, so no
`BuildSearch` option was added — the WP proposed something that existed.
**Stage 3 (DONE in v5.0.1)**: approved by Matthias 2026-09-09 as scope
item (7). 24 of the 50 hand-written pages retired; 26 remain. The set was
COMPUTED, not chosen by file name: retire a page only if every entity
stays covered afterwards. 30 qualify; the other 6 are the last narrative
mention of 11 entities. Of the 30, six read as narrative by the WP's own
rule (`standardChain` a chain, `shSeries` a class overview,
`legendreALF`/`seaLevelFingerprint`/`eofAnalysis`/`slepianBasis` theory)
and were kept, leaving 24. **The COVERAGE question did not arise**: since
no entity lost coverage, the check keeps its meaning unchanged. Every
inbound link and helptoc target was repointed at `html/ref/` first.

Original scope below.

- **Goal**: A7, A8; `doc`, `help`, `lookfor` and the Help-browser search all
  work; every public entity has a reference page with the MathWorks skeleton.
- **Scope**: (1) `tools/dev/make_refpages.py`: from `api_data.py` emit
  `html/ref/<entity>.html` with Syntax / Description / Examples / Input
  Arguments / Name-Value Arguments / Output Arguments / More About /
  References / Version History / See Also; the help block is the authority
  (R1) — pages are derived, and `doc_sync_audit.py` diffs generated bodies
  against the help block (content, not stamp). (2) Shared `html/shAnalysis.css`
  modelled on the MathWorks doc look (system font stack, 14 px body,
  `#0076a8` link colour, grey `Syntax` code panel, bordered argument tables,
  collapsible example blocks with plain JS); every page links it; inline
  `<style>` removed. (3) Category pages: Getting Started / Functions (by the
  existing `tag` categories) / Classes / Examples / Release Notes, two-column
  tables (name | H1). (4) `helptoc.xml` rebuilt from the same source;
  `demos.xml` pointing at `demo_shAnalysis` cases and the Live Scripts.
  (5) `builddocsearchdb(fullfile(root,'html'))` runs in the self-hosted CI job
  after the tests and the resulting `helpsearch-v4/` is uploaded as an
  artifact and committed on release (decision: commit or build-on-setup —
  recommendation: `setup_shAnalysis(BuildSearch=true)` builds it locally so
  the repo stays free of binary indexes). (6) Version History per entity from
  `CHANGELOG.md` by name match — "could", only if the match rate is > 80 %.
  (7) Retire the hand-written duplicates where a generated page now exists;
  keep narrative pages (chains, theory) as "More About" links.
- **Acceptance**: `doc shAnalysis` shows the TOC with categories; Help-browser
  search finds `applyDDK`; every entity in `api_data.py` has a page and every
  page has every section (a section may say "None"); zero inline `<style>`;
  headings vocabulary is exactly the MathWorks set (gate).
- **Tests**: gate self-tests; `contract` for `setup_shAnalysis(BuildSearch=)`.
- **Oracle**: MathWorks "Display Custom Documentation" and
  "Create Help Summary Files" pages (R2026a) for the file contract.
- **Size**: L. **Version**: MINOR.

### WP7 — Class surface completeness (UI simplification)   `[x] DONE in v5.6.0` (2026-09-10)
The last of the order agreed on 2026-09-10; its scope was settled by four
answers the same day (6.1). Shipped: `ts.kalman`, `ts.eof`,
`ts.leakageCorrect`, `ts.leakageDataDriven`, `ts.gradient`, `ts.write`,
`g.basinAverage`, `g.errorMap`, and `Surface` through `toGrid` and `map`
on both classes - each a thin delegate pinned BITWISE by `testContract`,
with options and without. The acceptance's reachability clause is
`tools/dev/class_surface_audit.py`, in CI: 69 of 124 public functions
reachable from a class (58 before), each of the other 55 a named
exception (34) or in a backlog that may only shrink (21). Deviations from
the text below, each in the changelog and 6.1: no generic
`shCoefficients.filter` and no `shSeries.chain` (declined by decision);
`deformation` and `excitation` stay with WP4 and 5a, whose functions do
not exist; the "only argument forwarding" gate was not built - the
bitwise tests prove more than a reading of the body could; and the
exception list lives in the gate, not in this file.

**v5.7.0** took the backlog's three cheapest routes - `g.synthesisPoints`,
`g.gradientTensor`, `g.vdkApply` - so 18 lanes remain there; reach is 73
of 125. **v5.13.0** took four more - `poleTideConvert` and
`slepianProject` on both classes, `estimateDegree1` and `combineCenters`
on the series - so 14 remain; reach is 79 of 128. **v5.24.0** emptied
it: seven lanes got nine routes (`basinKernel` and `sensitivityKernel`
on both classes, `g.designFilter`, `g.mcPropagate`,
`ts.signalVarianceKaula`, `ts.basinScaling`, `ts.buildCondFun`) and six
became exceptions (6.1, 2026-10-22); reach is 94 of 134.

- **Goal**: `Contents.m` promises "Classes (single point of access)", but the
  validated chains, the Kalman lane, EOF, leakage, error maps, deformation
  series and export exist only as `shLowLevel.*` calls with C,S,GM,R
  plumbing the user must unpack. Surface them as methods; the low-level
  functions stay as they are.
- **Scope (proposed methods)**: `shCoefficients.filter(method, …)` generic
  dispatch (gauss | fan | destripe | DDK | designed W) mirroring
  `shSeries.filter`; `shCoefficients.basinAverage`; `shCoefficients.errorMap`;
  `shSeries.kalman(…)` → `kalmanChain`; `shSeries.leakage(…)` →
  `leakageCorrect`/5b; `shSeries.eof(…)`; `shSeries.deformation(…)` (WP4);
  `shSeries.gradient`; `shSeries.write(folder, …)`; `shSeries.chain(name, …)`
  → the four validated chains with their provenance report;
  `shSeries.excitation` (5a). Consistent return pattern `[obj, op, info]`.
- **Acceptance**: every method is a thin delegate (no numerics of its own —
  gate: method bodies contain only argument forwarding); `metamorphic` test
  method = low-level call bitwise; `api_data.py` shows every `shLowLevel`
  numerical lane reachable from a class (list of deliberate exceptions in
  this file).
- **Tests**: `contract`, `metamorphic`.
- **Oracle**: none (delegation).
- **Size**: M. **Version**: MINOR.

### WP8 — Regional Kalman with local basis functions   `[~] 8a DONE (v5.14.0), 8b DONE (v5.15.0), 8c DONE (v5.16.0), 8d DONE (v5.17.0), 8e DONE (v5.18.0), 8h DONE (v5.19.0), 8i DONE (v5.20.0), 8j MEASURED (v5.28.1); 8f, 8g POSTPONED` (approved 2026-10-20)
Approved by Matthias on 2026-10-20 in four answers to the review of
Kurtenbach (DGK C-683) and the work since: (1) the state is a set of
LOCAL basis functions (RBF, Slepian), not global SH; (2) the existing
filter is REUSED - `estimateVAR`, `kalmanFilter`, `rtsSmoother`,
`neqCombine` are already generic in the state vector; (3) ALL
observation levels, in the row order below; (4) it is part of
shAnalysis, the basin is selectable, and otherwise a test area.

- **Goal**: Kurtenbach's NEQ-form filter (C-683 eqs. 3.84-3.88,
  3.112-3.113, RTS 3.127-3.129) on the coefficients of a regional
  basis, so that daily or monthly gravity information of every level
  updates one regional state. The outlook of C-683 (local support,
  extra observation groups) and the closed loops of Woehnke et al.
  2025 (RBF, GEM 16:2) and Steffen et al. 2026 (Slepian, IAG Symp.)
  are the starting point.
- **The one design idea**: every basis is a LINEAR MAP `T` from its
  coefficients to SH coefficients (`x_SH = T a`, `P x K`), band-limited
  at the series' nmax. RBF: `T(:,k) = phi_n .* Ybar(x_k)'` (addition
  theorem); Slepian: the tapers `G`; SH: the identity. Everything else
  is then SH machinery the toolbox already validates: an SH solution or
  NEQ enters as `T' N T`, `T' b`; a grid or point functional as
  `A_SH T`; the process model as `estimateVAR` on projected model
  output. **SH with T = I is the oracle**: the regional chain must
  reproduce `kalmanChain` there.
- **Rows** (each its own release, each measured before built):

| Row | Content | Oracle |
|---|---|---|
| 8a `[x]` **DONE v5.14.0** | `readBasin` (GravIS GeoJSON -> wrap-safe region; the basin is selectable by name), `regionalBasis` (RBF on an icosahedral or Reuter grid with a degree-amplitude, Kaula or Shannon kernel; Slepian by threshold or count; SH), `regionalProject` (region-weighted LS projector), class routes `regionalBasis`/`regionalProject` | `validate_regional_basis.py`: node counts, kernel = Legendre series, projector normal equations, projector = `G'` for Slepian, polygon area of the Elbe |
| 8b `[x]` **DONE v5.15.0** (approved 2026-10-20: "Go ahead") | process model in the basis: model series -> basis coefficients -> climatology reduced -> `estimateVAR`; diagnostics (spectral radius, Q PSD, signal variance ratio), Kurtenbach's alpha and ground-noise options | Order 1 = C-683 eqs. 3.84-3.85 on the projected series |
| 8c `[x]` **DONE v5.16.0** (approved 2026-10-20: "Go ahead") | observation adapters to basis NEQs: SH solution + covariance, SH NEQ (SINEX), grid (EWH + covariance, observation area = region + buffer, Woehnke's dO), point functionals (potential, gravity disturbance, gravity vector along a direction, differences of two points = LGD) | `T' N T` against the SH NEQ; grid design against `synthesisPoints` |
| 8d `[x]` **DONE v5.17.0** (approved 2026-10-21: "Go ahead"; the basis is passed in, not built inside - 6.1) | the chain and its single point of access, `ts.regionalKalman(Region=, Basis=, ModelSeries=, ...)`: filter + RTS (reused), output as basis coefficients, EWH grids on the region, basin mean with sigma through T, an shSeries of `T a` | SH basis = `kalmanChain` (machine precision) |
| 8e `[x]` **DONE v5.18.0** (approved 2026-10-21: "Go ahead"; the background built, the observation area measured and not built - 6.1) | regional consistency: remove-compute-restore against a global background (low degrees / outside signal), the investigation/observation/computation areas of Woehnke 2025 | closed loop with signal outside the region |
| 8f `[-]` **POSTPONED** (2026-10-21: the bridge is unavailable, and A8 cannot hold the covariances - 6.1) | closed loop of Woehnke 2025 / Steffen 2026: ESA ESM truth, ITSG-Grace2018 covariance noise, monthly, then daily | their published RMSD 0.62 / 0.58 cm, correlation 0.98 |
| 8g `[-]` **POSTPONED** with 8f (needs the same data machine) | daily real data: ITSG daily NEQs (SINEX) in the basis; the Elbe (2013) and the September 2024 central-European flood as test cases | ITSG daily Kalman product, GravIS basin series |
| 8h `[x]` **DONE v5.19.0** (approved 2026-10-21: "Go ahead in this order: 8h, 8i, A33 and A34") | LGD observations: the point-functional design here; along-track preprocessing, transfer function and noise PSD stay in lgdToolbox, which hands over records (toolboxes stay independent) | lgdToolbox forward model |
| 8i `[x]` **DONE v5.20.0** (approved 2026-10-21 with 8h; the closed loop synthetic, 8f being postponed - 6.1; A35, `estimateVAR`'s Order >= 2, fixed on the way) | adaptive process noise (VCE of Q per block from the innovations, replacing Kurtenbach's hand-tuned alpha), VAR(p > 1), space-domain conditioning through `CondFun` | closed loop of 8f |
| 8j `[x]` **MEASURED v5.28.1** (lgdToolbox D141, Matthias 2026-11-06: "Go ahead with all three of them") | LGD records in a mascon basis with a model-series prior: does the chain give a localised load an honest sigma, and how does it fail (lgdToolbox F171/F175 in this chain). Without a background NO - the global signal the regional basis cannot carry makes sigma too small even for the right model; with 80% of it as `Background`, yes. Isotropic and 5x-too-small models stay overconfident at the point, `EstimateQScale` repairs part, a wrong footprint nothing | `validate_regional_lgd_mascon.py`: filter = dense posterior; 20-seed closed loop |

- **GNSS and terrestrial gravimetry** enter as SH NEQs or point
  records built OUTSIDE shAnalysis: WP4's decision of 2026-09-10 put
  GNSS inversion and joint combination into a GNSS toolbox, and this
  WP does not reverse it - the regional filter only accepts the NEQ.
- **Tests**: per row; `metamorphic` (SH basis = global chain),
  `precision` (projector identities), `reference` (Woehnke/Steffen
  numbers), `robustness` (dateline basins, polar regions, gaps).
- **Size**: XL over the rows. **Version**: MINOR per row.

### WP9 — More from existing observations   `[~] 9a DONE (v5.25.0), 9b DONE (v5.26.0), 9c DONE (v5.27.0), 9d MEASURED (v5.27.2), 9e DONE (v6.3.0, two real files read), 9f DONE (v5.28.0, as pseudo-observations), 9g DONE (v5.29.0, the published SPDE), 9h DONE (v5.30.0), 9i DONE (v5.31.0, from release differences; reviewed v6.0.5), 9j DONE (v6.1.0) - WP9 complete` (approved 2026-10-23)
Approved by Matthias on 2026-10-23 ("Go ahead") on a ranked proposal of
2026-10-22 whose premise was that the toolbox mostly consumes finished
solutions, while much of the information sits in normal equations,
covariances and the series it does not combine. Each row is its own
release, measured before built; the order is the proposal's - the rows
that need no new data first.

| Row | Content | Oracle | Size |
|---|---|---|---|
| 9a `[x]` **DONE v5.25.0** | a second observation group on `kalmanChain` / `ts.kalman` (`SecondSeries`): an HLSST or Swarm series calibrated on the overlap (offset, per-degree scale with the errors-in-variables correction, per-degree noise) and added as a normal equation, so the gap is bridged by the estimator | `validate_kalman_bridge.py`: joint posterior, calibration consistency, closed loop against `bridgeGaps` | S-M |
| 9b `[x]` **DONE v5.26.0** | `shLowLevel.neqClimatology`: the six climatology terms from ALL monthly normal equations, each month's deviation reduced (Schur complement, never inverting N) - instead of fitting filtered solutions. The gain is the month-to-month change of the noise pattern, nil for a constant one; not measured on real NEQs | `validate_neq_climatology.py`: GLS fit with full covariance, joint reduction, closed loop | M |
| 9c `[x]` **DONE v5.27.0** | basin-scale mascons (spherical caps) as a fourth `regionalBasis` type; T analytic: an rbf with the cap kernel c_n / ((2n+1) f_n), coefficients in EWH metres, equal-area default radius. The `readMascon` comparison is debt (no product reachable) | `validate_regional_mascon.py`: c_n against 40-digit values, the column against scipy's Legendre series, area, telescoping centre, projector | S |
| 9d `[x]` **MEASURED v5.27.2** (opt-in, Matthias 2026-10-24): one month at a time, the peak is two P x P - 0.21 GB at nmax 60, 1.32 GB at nmax 96, 2.2 s/month - against A8's 21 GB largest array; memory does not stop 8f there. The loop's honesty RMS is 11.7 / 5.6 without a background (outside signal in the basis) | 8f on A8: measure whether a truncated closed loop (nmax 60, 3721^2 doubles = 0.11 GB per month) or order-block covariance storage fits A8 - measured, then decided | memory and wall time on A8 | S |
| 9e `[x]` **DONE v6.3.0** (Matthias 2026-11-19: "Let's continue with 9e", "Go ahead"; checked from the desk in v5.27.4): GFZ RL06.3 and ITSG operational n96 of 2019-04 read - both shIndex(96), both self-consistent, but R 6378136.46 against 6378136.3 m and tide_free against zero_tide. `readSINEX` reads GM/R/tide, `shLowLevel.neqConvert` converts, `kalmanChain` refuses a mix unless `Conventions = "convert"`. A combination in MATLAB on real files is acceptance-machine debt (A8 does not reach ISDC) | normal-equation combination of analysis centres with VCE: `neqCombine` does it already (inside `kalmanChain`'s multi-center mode too); what is missing is DATA - which centres besides ITSG publish usable NEQs. A check first; possibly nothing to build | COST-G combined solutions | M |
| 9f `[x]` **DONE v5.28.0, as pseudo-observations** (approved 2026-10-29: "Go ahead with 9f", then "Also include degree 1"): no public SLR normal equations exist, so `shLowLevel.neqAddCoefficients` adds TN-14 C20/C30 and TN-13 degree 1 (value + sigma) to a GRACE NEQ, extending the index to degree 1. C20/C30 are joint; degree 1 is exactly substitution, the GRACE NEQ carrying no degree-1 information (6.1) | C20, C30 and degree 1 estimated jointly from SLR and GRACE normal equations instead of the TN-14 substitution | blocked on a source of SLR NEQs -> `validate_neq_low_degree.py`: stacked LS, l'Pl, degree 1 = substitution, exact gain against correlation | M |
| 9g `[x]` **DONE v5.29.0** (Matthias 2026-11-06: "Go ahead with 9g"): `shLowLevel.maternCovariance` (Lindgren et al. 2011, alpha 2, Galerkin in SH, local range and sigma as fields) and `ProcessCov` / `StartCov` on `regionalKalman`; HB-STAR's own field parameterisation was not found, so the fields are the caller's (6.1) | HB-STAR's non-stationary SPDE-Matern prior as a Q / Sigma0 option of `regionalKalman` (8i's block scales are its coarse form) | closed-form stationary Matern covariance on the sphere -> `validate_matern_prior.py`: closed form 1.1e-14, constant fields exact, locality within 0.5%, closed loop z-rms 0.98-1.02 | M-L |
| 9h `[x]` **DONE v5.30.0** (Matthias 2026-11-06: "Merge and go ahead with 9h"): `regionalBasis(..., Ocean = ...)` - each column the land part of its function plus its elastic sea-level response, mass zero per column; `out.landMean` on `regionalKalman` | land mass and sea-level fingerprint solved jointly: `seaLevelFingerprint` inside T, mass conserved by construction | closed loop with leakage across the coast -> `validate_sea_level_basis.py`: dense solve 7.5e-15, mass 1.2e-15, ocean bias +5.7/+6.6% removed to 0.6/0.2% of the representation floor | M |
| 9i `[x]` **DONE v5.31.0** (Matthias 2026-11-06: "Merge and go ahead with 9i"): `shLowLevel.backgroundErrorCov` (half the covariance of two releases' differences) and `AddNoiseCov` on `regionalKalman`; no real release pair read here | background-model error (AOD1B, ocean tides) as an additive empirical SH covariance - L2 only, so limited; the full gain is an L1B inversion (HB-STAR) | release differences of the background products -> `validate_background_error.py`: consistent to 0.064, shared error leaves (1 - rho) C, closed loop z-rms 1.38 -> 0.97 | L |
| 9j `[x]` **DONE v6.1.0** (Matthias 2026-11-12: "proceed as suggested"): `shLowLevel.seaLevelBudget` (mass against total - steric, AR(1)-corrected closure at 2 sigma) and `shLowLevel.bprCompare` (a recorder against `obpChain`'s nearest ocean pixel, hPa to cm EWH); no real product read here | validation lane: ocean mass against altimetry minus Argo steric sea level, and against bottom-pressure recorders | the published sea-level budget -> `validate_ocean_validation.py`: identity 4.4e-16, a closed budget closed in 92.8%, a 0.6 mm/yr gap open in 100% of 400 seeds; the published budget is acceptance-machine debt | M |

- **Not here**: L1B processing (range acceleration, accelerometer, LRI)
  belongs to the processing toolboxes and HB-STAR; GNSS to the GNSS
  toolbox (WP4). shAnalysis takes in their normal equations.

### WP10 — Speed without loss of precision   `[x] DONE - 6.1.1 profile, 6.1.2 bitwise, 6.2.0 rounding level` (2026-11-18)
Asked for by Matthias on 2026-11-18 ("Make the calculation 20 times
faster without loss of precision", for all lanes; "Go ahead and
profile"). Profile first, then build only where the profile shows
repeated work, each change held to the captured old code on A8.

| Step | Content | Result on A8 |
|---|---|---|
| 1 `[x]` **6.1.1** (#165) | `tools/dev/profileChains.m`, six lanes, CI input `profile` | leakage 11.885 s, 90% in 160 analyses of one grid; the other lanes showed no repeated work |
| 3a `[x]` **6.1.2** (#166) | `shAnalysisGrid` rings keeps its per-order systems per grid | BITWISE (captured test); leakage 3.005 s (3.96x), analysis 0.320 -> 0.050 s (6.4x) |
| 3b `[x]` **6.2.0** (#167) | `leakageCorrect` applies its chain as one factored operator per order; `Algorithm` keeps the old path | "chain" BITWISE, operator within 1e-12 (oracle 1.3e-15) and the same stop; leakage 0.263 s (45x over 6.1.1) |

- **Not reached**: synthesis (0.034 s), point synthesis (0.09 s),
  `kalmanChain` (0.67 s) and `regionalKalman` (0.44 s) have no avoidable
  recomputation in the profile - their time is dense linear algebra in
  BLAS. 20x there would cost precision or need MEX (C8), which WP2 keeps
  out of scope; neither was proposed.
- **Seen, not explained**: the rings analysis read 0.090 s in the 6.2.0
  profile run against 0.050 s in 6.1.2's, on unchanged code - one run's
  spread until a second `profile` run says otherwise.

### WP16–WP22 — From the numerics review of 9.3.1 (4.5)   `[x] ALL DONE 2026-12-04, 9.3.2 → 10.3.0` (approved: Matthias, "All work packages are approved")

**Shared rules.**
- Proposed from the review in 4.5; the finding IDs are the report's.
- Each WP is its own branch, PR and release (§3); each row is one commit.
- The row's probe from `tools/dev/numerics_review/` moves into `tests/` in the same PR. It fails before the change and passes after.
- **Order: WP16 first.** It makes the defects visible to the suite, so every later fix is held by a test that failed without it.
- Rows marked **decision** needed Matthias' choice; all five were decided on 2026-12-04, as stated in each row.

**WP16 — Tests that can see the defects** `[x] DONE in v9.3.2, merged (#187)` (approved 2026-12-04)
- Version: PATCH. Size: M. Fix class T.
- Product code: none. It flips nothing.

| Row | Content | Oracle |
|---|---|---|
| 16a | `gridScaling` against an independent per-pixel regression (L-001; the probe detected 6/6 of the mutants the suite missed) | the regression formula, looped independently |
| 16b | Tighten the tolerances to about 3× the measured value (L-002, L-007, L-008). Cases: the sum rule (1e-9 → 1e-14 / 6e-13 / 1.5e-11 at 0 / 45 / 89°, measured 5.0e-12 at 89°, so 1e-12 there is not reachable; 89.99° stays 1e-9 until 21b), ring round trip, FFT start longitude, tvANS blocks, VDK core, condFun, leakage disc (0.02 → 1e-3 on the mean) | the measured values in report §6 |
| 16c | **Moved to WP17 (17b)** (2026-12-04): the pole tide re-pinned from IERS 2010 eqs. 6.22/6.24 written from the text, not from `validate_poletide.py` (L-003). It fails until 17b, so the two land together. | IERS text |
| 16d | Sigma paths. Monte Carlo with 4000 series in one call, ±3 sd, over all six climatology coefficients (L-004). The ARCorrect seasonal case fails until 18a, so it lands with 18a. A test that fails on a known defect lands with that defect's fix, never here. Plus S and sigmaS in the plus/minus tests, the mean-model sigma, and the eval extra periods. | Monte Carlo scatter |
| 16e | Gaussian weights against the Bessel ratio I_{n+½}(b)/I_{½}(b). A destripe case at m = MinOrder and a windowed P3/W7 case. The shEvalGFCT asin-S, minute and semi-annual cases. estimateDegree1 noise-free at 1e-12, measured 1.2e-15 (L-005, L-006). | mpmath CSV; independent LS; the spec formula |

**WP17 — Silent wrong results (the four Critical findings)** `[x] DONE in v10.0.0, merged (#188)` (approved 2026-12-04)
- Version: PATCH per row, except 17c.

| Row | Content | Oracle | Fix |
|---|---|---|---|
| 17a | `synthesisPoints` Clenshaw on pre-scaled coefficients, so the sum and P̄mm are both carried at 1e-280 (N-001) | `direct` at nmax 2190, lat 60/70/89°, r = R and R + 450 km, 1e-13 | N |
| 17b | `poleTideConvert` S21: separate C/S ocean constants, −1.7232e-10·(m2 − 0.03365 m1) (N-002) | IERS 2010 eq. 6.24 | N |
| 17c | **decided** ("D17c approved"): refuse a tide-system mismatch in plus/minus (`shCoefficients:operands:tideMismatch`), and carry `tideSystem` on shSeries (N-003). It makes a call that ran before stop working: MAJOR by §2's rule, unless Matthias rules it a fix | IERS eq. 6.13 offset in a test | G/I |
| 17d | `mcPropagate` accumulates `y − y0` (N-004). Also restore the caller's RNG after `Seed=` (L-009) | true sigma of a C20 functional, Monte Carlo | B |

**WP18 — Uncertainty outputs** `[x] DONE in v10.1.0, merged (#189)` (approved 2026-12-04)
- Version: PATCH, or MINOR where an option is added. Size: M.

| Row | Content | Oracle |
|---|---|---|
| 18a | `fitDeterministicModel`: the sandwich covariance with Σ_AR(i,j) = s²r^\|i−j\| for every column (N-005); `dof = nnz(w > 0) − ncol` (N-006) | Monte Carlo, 4000 series |
| 18b | `combineCenters`: when the redundancy is ≤ 0, keep the previous s2 and flag the month in info (N-008) | the neighbouring months' scale |
| 18c | `chi2Quantile = 2*gammaincinv(p, k/2)` (N-011) | exact |
| 18d | Series minus series takes the RSS of the sigmas when both sides carry them; a sigma-free side is exact, so the other side's sigmas carry through (ruled 2026-12-04, "All approved") (N-014). `g.fan` scales its sigmas (N-016). Epochs are sorted in the raw constructor and before the AR fit (N-015). | `shCoefficients.minus`; `ts.fan`; permutation invariance |
| 18e | `kalmanFilter` for VAR order > 1 starts from the stationary companion covariance, i.e. estimateVAR's block-Toeplitz S (N-019) | joint least squares with the true prior |
| 18f | **decided** ("area-normalized"): estimateDegree1's formal sigmas are area-normalised (N-022) | the 1° / 2° / 4° ratio |

**WP19 — Readers and time** `[x] DONE in v10.1.1, merged (#190)` (approved 2026-12-04)
- Version: PATCH. Size: S–M.

| Row | Content | Oracle |
|---|---|---|
| 19a | `shReadGFC`: the column layout comes from `header.errors` (0, 2 or 4 sigma columns). Refuse `norm unnormalized`. Close the file with `onCleanup` on every path (N-007, R-007). | ICGEM format 2023, pp. 2–4 |
| 19b | `icgemDate2Year`: `hm = round(frac*1e4)`, with day, hour and minute validated (N-020) | all 1440 hhmm codes on 6 dates |
| 19c | **decided (Q3: "yes")**: mid-month epochs are required, so `hydroExtremeIndex` refuses epochs that are not mid-month (N-021). The same row adds the NaN-aware detrend (R-003). | month counts on month-start epochs |
| 19d | Low: readTN14 epochs from the MJD; readSINEX 4-digit years; writeGFC `%.16e` | the file's own MJD; a round trip |
| 19e | `shEvalGFCT` piece search hoisted out of the loop (P-001: **measured 48–109×, bit-identical**) | `isequal` at three epochs |

**WP20 — Refuse what is not finite or not valid** `[x] DONE in v10.1.2, merged (#191)` (approved 2026-12-04)
- Version: PATCH, as new identifiers on paths that gave a silent NaN, 0 or eps. Size: M.
- One rule: **non-finite input is refused with an identifier, unless the function documents how it handles gaps.**

| Row | Content |
|---|---|
| 20a | The NaN rule in signalVarianceKaula, vceRescale, threeCorneredHat, mcPropagate, hydroExtremeIndex, trendBreaks, removeGIA (epochs), estimateVAR, buildNoiseCov and eofSeparate (R-003, N-017, N-018, R-011) |
| 20b | Validation: kalmanFilter R and l (R-004); the 1+kn = 0 guard in shSynthesisDeformation and sleSolve (R-001); legendreALF casts to double (R-002); shDestripe, buildCondFun and readDDK options (R-006); ChunkSize must be an integer (R-008) |
| 20c | GM/R checks on series minus, restore and removeGIA (N-012); GM tolerance 1e-9 → 1e-12 (N-013) |
| 20d | **decided (Q4: "zero them")**: `applyDDK` sets degrees above the filter's nmax to zero, as filterSH does, and says so in its help (R-005) |

**WP21 — Claims and remaining numerics** `[x] DONE in v10.2.0, merged (#192)` (approved 2026-12-04)
- Version: PATCH or MINOR. Size: M.

| Row | Content |
|---|---|
| 21a | `shAnalysisGrid` residRMS counts every order of the grid (N-009) |
| 21b | `legendreALF`: the claim is corrected to the measured 2.6e-10. The loss is not fixed: it was located as the column recursion's own n² rounding growth near t = 1, and a double-double t changed nothing (N-010) |
| 21c | A `NoiseSigma` option for the Kaula-regularised analysis, the default keeping today's numbers (N-023) |
| 21d | **decided (Q2)**: [a, b] is the average sigma per coefficient of a degree (the Kaula rule), as vdkApply reads it. signalVarianceKaula fits degree RMS / sqrt(2n+1) instead of the degree RMS (N-024). |
| 21e | slepianBasis states its boundary-quantisation error, or weights cells by fractional coverage (N-025) |
| 21f | The mass integrals use the EWH radius R, not 6371 km: −0.224 % in every Gt figure (N-026). Plus the other Low N findings of report §4. |

**WP22 — Speed, measured** `[x] DONE in v10.3.0, merged (#193)` (approved 2026-12-04)
- Version: MINOR as built (new `Algorithm` options, the 6.2.0 precedent, and oceanRMS `R`). Size: S per row. The review's timings were taken on MATTHIASPC on a quiet machine (`speed_baseline.json`). The built code was re-timed once, old vs new, on the rebased tree; the results are in CHANGELOG 10.3.0.

| Row | Content | Measured | Results |
|---|---|---|---|
| 22a | `gridScaling` and `leakageDataDriven` through leakageCorrect's once-built per-order operator (P-002) | review 8.9× / 11.7×; built 7.2× (T 24) to 12.7× (T 120), leakageDataDriven 10.3× to 14.3× | rounding level, 1.8e-15; approved |
| 22b | tvANSFilter: the per-month loops batched per block (P-003) | review 7.2× on the loops; built 5.7–6.1× on the loops, 2.2–2.6× per call | rounding level, 4e-16; approved |

- P-001 is in WP19 because it is bit-identical.
- P-004 to P-006 (1.0–1.8×) are not proposed.

### WP23–WP28 — From the readability review of 10.4.0 (4.6)   (proposed 2026-12-04; Matthias: "Yes and start working on the work package")

**Shared rules.**
- Proposed from the review in 4.6; the finding IDs are the report's.
- Each WP is its own branch, PR and release (§3).
- Numerical invariance: no row changes a result. A row that would is moved out and named.
- **Order:** WP23 → WP24 → WP25 → WP26 → WP27 → WP28. Text before renames, renames before splits (the splits then use the new names), interface last.
- WP27 and WP28 follow decisions R1 and R2 (4.6), taken 2026-12-04.

| WP | Content | Findings | Fix class | Version | Size |
|---|---|---|---|---|---|
| **WP23 — Help that is wrong for the user** `[x] DONE in v10.4.1 (#197)` | Every High help and comment finding: the README and Contents quick starts, examples that do not run, wrong units and meanings, stale statements | E-001 … E-026, A-014 | T | PATCH | M |
| **WP24 — Help that is incomplete** `[x] DONE in v10.4.2 (#198)` | Missing Inputs and units, epoch units, house sections, internal labels in help, references, benchmark history out of help | E-027 … E-048, B-001 … B-006, A-022, A-025, D-006, D-012, D-015, D-016 | T | PATCH | M |
| **WP25 — Internal renames** `[x] DONE in v10.4.3 (#199)` | `latVec`→`latDeg`, `N`→`noiseCov`, `lat`→`latRad`, eofSeparate `R`→`resid`, oceanRMS local `erodeMask`, shReadGFC locals, webFetch options, private option names | A-013, A-021, A-023, A-024, A-026, A-030, D-019, R part of A-019 | R | PATCH | S |
| **WP26 — Shared helpers and splits** `[x] DONE in v10.4.4 (#200)` | Private helpers for the copied blocks first, then the McCabe > 15 splits named in the report | C-001 … C-021 | S | PATCH | L |
| **WP27 — One name per quantity** `[x] DONE in v10.5.0 (#201)` | The High interface renames, each with a one-release deprecation alias | A-001 … A-012 | I | MINOR | M |
| **WP28 — Interface consistency** `[x] DONE in v10.6.0 (#202)` | The Medium interface items: Tolerance, noise and variant vocabulary, retry options, chain outputs, arguments blocks, missing ids | A-015 … A-020, A-027 … A-034, D-001 … D-005, D-007 … D-011, D-013, D-014, D-017, D-018, D-020, D-021 | I | MINOR | L |

**Acceptance (every WP).**
- 0 findings from the gates of §3 on a clean clone.
- The fast tier runs the predicted count and passes.
- WP23 and WP24 change no executable line, except E-007, whose help promises a behaviour the code does not have: setup passes `DataPool` to its probes, as DryRun already does.
- WP25 and WP26 are bit-identical; the existing tests hold them.
- WP27 and WP28 add a `verifyWarning` test per deprecated name.

### Deliberately not proposed
- MAGIC/GRACE-C/NGGM readiness — no product format exists to read; revisit
  when simulated L2 products are public.
- Replacing the Python doc toolchain with MATLAB `publish` — the gates and
  the guide generator are Python and run without a licence on the ubuntu job.
- ARMA/DAWG filters (Ditmar) — VDK with true monthly covariance covers the
  same need with a published oracle; add only on request.

---

## 6. Records

### 6.1 Decisions (append-only; date, decision, evidence)
Current entries only; every earlier one is in `tools/dev/RECORD.md` §1,
verbatim. An entry moves there when it stops describing the current
state; nothing is deleted.
- 2026-12-12 — **13.0.1: the common repository layout** (Matthias,
  2026-12-12: "Consolidate the file structure of each repo. They should be
  similar for easy orientation"; ci-admin `docs/REPO_LAYOUT.md`). The single
  point of truth is `HANDOVER.md` (this file, `CLAUDE.md` until now) and
  `CLAUDE.md` is the short session entry; `NOTICE` is
  `THIRD_PARTY_NOTICES.md`; the oracles are in `tests/oracles/`; `RECORD.md`,
  the retired handover and the two reviews in `docs/dev/`; the guide's
  figures in `docs/src/guide_assets`. The root classes stay at the root
  (Matthias: "Keep at root"), named as the layout's one exception.
  `tools/dev/` keeps the generators and the repository checks. PATCH.
- 2026-12-11 — **13.0.0: one setup, one test entry point, absolute
  paths** (Matthias, "Go for shAnalysis", in the rollout of ci-admin
  CI_GUIDE D-28 / `docs/SETUP_TEST_DATA.md`, whose four decisions he took
  after the gracefoReading pilot: common text of DATA_POOL.md 1, 4, 5;
  relative paths refused in readers too; archive cache below tempdir
  unless DataPool; the preference astrobayer/dataPool neither read nor
  written).
  - `setup_shAnalysis` saves the path, reports the optional geoMap and
    prints the data instructions; it downloads, creates, sets and stores
    nothing, and `DataPool` is only inspected. The location options are
    removed.
  - `runAllTests` became `runTest_shAnalysis(tier)`, tiers fast and deep;
    it calls the setup with `Save = false` and restores path and
    `DATAPOOL`; CI calls it.
  - Every reader takes an absolute folder, and a file by its absolute
    path or a bare name which() finds on the MATLAB path (amended the
    same day, Matthias: "A filename on the Matlab path shall be fine";
    files only, all repositories); a name with a folder part is refused.
    Nothing else is looked up -
    `readDDK` names need `DDKFolder`, `standardChain` needs its TN files,
    `downloadData` needs `DataPool` or `Dest`; `dataPool`, `dataFolder`,
    `dataLocation` are helpers reading the argument, else `DATAPOOL`.
    `docs/DATA_POOL.md` 6.5 is the migration table. MAJOR.
  - Found on MATTHIASPC, not caused here: `E:\DATAPOOL` still holds the
    ITSG series in the flat `series/itsg/monthly` that 12.0.0 stopped
    reading (257 files; one in the new layout), so the three ITSG
    realdata tests filter or fail there until the files are moved
    (6.6's table). `testGravisChainsRealData`, which no default ever
    reached on that pool, now reads COST-G RL02.1 by name and passes.
- 2026-12-10 — **12.3.2: the 8j closed loops back in the fast tier; the
  fast tier on a pool** (Matthias, "go", on the D-27 proposal for this
  repository; ci-admin CI_GUIDE D-27: a test's tier follows from what it
  protects, not from its time).
  - The speed prefix `testCorrectness/testRegionalKalmanLgdMascon` held the
    two 8j correctness tests out of every pull request; it is removed, and
    the tests run at their seeds and bounds. A new contract test holds the
    speed tier to the performance runs and the opt-in study.
  - `runAllTests` runs the fast and realdata tiers on a process pool
    (`Parallel = "auto"`), chunks by the last run's per-test durations,
    one suite per chunk. Tests that write preferences or the saved path
    run serially after the pool: the workers share one preference folder,
    and a read during a write failed in orbitintegration (its D-107). The
    rule is `tests/shxWritesSharedState.m`, by local-function reach;
    `setup_shAnalysis` counts as a writer, since it can save the path.
  - CI calls `runAllTests` instead of repeating the selection, so the tier
    list is read in one place.
  - PATCH: tests and the runner only.
- 2026-12-10 — **12.3.1: the check covers the whole ICGEM catalogue**
  (Matthias, 2026-12-10: "`downloadData("all", Check = true)` only
  compares the 01_GRACE/GFZ but no other models on ICGEM"). 12.3.0's
  deviation - only the held series - is withdrawn: every catalogue
  series is reported, an unheld one as ONE `missing` row (not listed,
  so still one request for the catalogue rather than one per series),
  and a `series/` folder no catalogue series names as `extra`. The
  catalogue was read live (73 series). PATCH.
- 2026-12-10 — **12.3.0: `downloadData(..., Check = true)`** (Matthias,
  2026-12-10: "Go ahead with Check = true as 12.3.0", on the proposal
  answering "I need a tool to compare existing files against available
  files on ICGEM or ITSG or other sources"). An option, not a function:
  the listings are read in the lanes already, and a second reader of
  them would be the A17 shape. ITSG and ICGEM are compared by name from
  listings (immutable files; ICGEM rate-limits, so no request per file);
  the fixed-name lanes and GravIS by a HEAD request, since TN, the
  GravIS grids and the mascon grid are rewritten under one name.
  Deviation from the proposal: `"all"` and an empty `"icgem"` selection
  check the series the pool holds, not the whole ICGEM catalogue,
  which would be a listing request per catalogue series against a rate
  limit. Built on top of 12.2.1 on the same branch, so one PR carries
  both. MINOR.
- 2026-12-10 — **12.2.1: a series named by its label is a series**
  (Matthias, 2026-12-10, from the acceptance machine: two
  `downloadData("icgem", T.series(k))` calls fetched 0.1 and 0.6 MB and no
  series appeared). Read from the code: a name resolved to a temporal
  catalogue row went to the static-model path, which stored the series'
  web page in `static`. A name now takes the series path, as a row and a
  row number did. PATCH. Asked in the same message, not built here: a
  tool that compares the pool's files with the servers' listings,
  proposed first (6.4).
- 2026-12-10 — **12.2.0: GAX per release series; `Update = "new"`**
  (Matthias, 2026-12-10: "each release of CSR, GFZ and JPL has its own GAX
  product. Please rectify this. I also need an update option ... it shall
  not require the download of the entire series again. Consider that the
  server quickly limits the number of connections").
  - Read first, this time: `icgem.gfz.de` was added to the environment
    "astrobayer toolboxes" (approved in the session). Every CSR, GFZ and
    JPL release page lists `<series>/GAX_products/<product>/` (CSR: GAC,
    GAD only), and the folder URL serves the product as ONE archive under
    the server's name; a product a release lacks answers 404. ISDC holds
    the same products as SHM `.gz`, which the GAX readers do not read, so
    the lane stays on ICGEM.
  - GAX: `series/GAX/<series tag>/<product>`, the tag of the release's
    own series folder; each product through `fetchICGEM`'s series path
    (archive in one request, kept as downloaded; else file by file).
    `GADFolder`/`GAAFolder` take a folder list so a GRACE and a GRACE-FO
    release read as one. `fetchFileSet` retired.
  - `Update = "new"`: one listing request, then only the files the folder
    lacks, single or as archive members; more than half missing takes the
    archive (one request beats many); a rate limit now ends the call's
    remaining selections too. Not seen: a file replaced under its old
    name (`Update = true` is). `"new"` was chosen over a new option name
    because the user asked for an update option and `Update` is the one
    the lanes share; for the lanes that already fetch by name it is
    `false`.
  - A single file wins over an archive member of its name in
    `seriesFiles`, and a fresh archive removes the single files it holds,
    so no month is read twice.
  - MINOR, by the 9.3.0 precedent (a series' `files` naming the archive
    was MINOR there): no documented call stops working, the readers take
    any folder they are given. What moves: the default GAX folder, a
    given `Dest`'s layout (`<Dest>/<tag>/<product>`), and the old flat
    `series/GAX/<product>` no longer counted present by `dataCatalogue`.
    Matthias' call in the PR, as at 6.0.0/7.0.0.
- 2026-12-09 — **12.1.1: the ITSG SINEX folder per degree, read from the
  server** (Matthias, 2026-12-09, reporting `downloadData("itsg", "all",
  Product = ["monthly", "sinex", "background"])` failing with
  `emptyFolder`). 12.1.0 guessed that `normals_SINEX` holds the files; the
  listing, read this time through the environment "astrobayer toolboxes"
  (ftp.tugraz.at allowed), shows only `monthly_n96/` and `monthly_n120/`
  in it, the files `<release>_n<N>_<yyyy-mm>.snx.gz` below. The lane
  reads `normals_SINEX/monthly_n<Nmax>`; `Nmax = 60` is refused, and
  with several Products before anything is fetched, rather than silently
  taking n96 for the SINEX beside an n60 monthly series. The background
  folder is flat as guessed (12 `model_<name>_<yyyy-mm>.gfc` a month).
  The 12.1.0 test mirror held the guess, so it passed (6.3: a test built
  from the code's own assumption cannot see it). PATCH: a documented call
  that failed now works; `Nmax = 60` with "sinex", ignored before, is
  refused, but no such call ever downloaded a file.
- 2026-12-09 — **12.1.0: every ITSG product through `downloadData`**
  (Matthias, 2026-12-09: "Go ahead with the Product option as 12.1.0", on
  the proposal of a `Product` option for the ITSG lane). `Product =
  "monthly" | "daily" | "sinex" | "background" | "all"`, several allowed;
  `Daily = true` stays as `Product = "daily"`. The SINEX and background
  files are found by month in the folder's LISTING, not by a built name:
  TU Graz refused the sandbox proxy, so no name could be read, and the
  GravIS lane's precedent (2026-12-01, find by pattern) avoids a guess.
  **Deviation from the proposal**, which said "every product inside
  `"all"`": `downloadData("all")` keeps ITSG monthly only and refuses
  `Product` - the SINEX files are ~0.46 GB a month (catalogue), and an
  update call would have started to fetch ~120 GB. `downloadData("itsg",
  2002:2026, Product = "all")` is the one call for every product.
  MINOR: an option is added, no documented call changes.
- 2026-12-09 — **12.0.0: the ITSG folders laid out like the server** (Matthias,
  2026-12-09: "Go ahead with the ITSG server layout as 12.0.0", on a
  proposal answering "setup expects ITSG-Grace2018 at series\itsg\monthly
  but there are monthly products of different kind and also SINEX
  files"). `series/itsg/` mirrors `ftp.tugraz.at/pub/ITSG/GRACE`
  (`<release>/monthly/monthly_n<N>`, `normals_SINEX`, `monthly_background`,
  `daily_kalman/daily_n40/<yyyy>`), as DATA_POOL.md section 2 already asked;
  the flat folders are not read, no fallback (MAJOR). Because one series
  now spans two release folders, `SeriesFolder` is a 1 x K list
  (`pathsep` in the variable or preference) and `fromFolder`,
  `seriesFiles` and `standardChain` take a list. **An epoch held by two
  folders comes from the first** - the default order puts ITSG-Grace2018
  first, which is what `downloadData`'s routing by epoch (before 2017-07)
  did; within one folder nothing is dropped, as before. A given `Dest`
  stays flat. The names `normals_SINEX` and `monthly_background` are the
  catalogue's; TU Graz was refused by the sandbox proxy, so the live
  listing was not read. Branch `claude/clever-lamport-r8ml34` (the
  session's assigned branch) instead of §3's `wp<N>-<slug>`.
- 2026-12-09 — **11.0.2: one A8 job per pull request** (Matthias, 2026-12-09:
  "The work is consuming too many resources on Github ... The work shall
  be done on the A8 runner as much as possible"). The hosted `gates` job is
  the `script` of `matlab-local.yml@v2.1.0`, same gates, same order; the
  required check is `local / MATLAB local` alone. Given up: the Linux run
  of the gates (filename case). `testDocSyncAuditIsWired` reads the new
  layout; PATCH, no function changes.
- 2026-12-06 — **11.0.1: the convention amended for gracefoReading.downloadItsg**
  (Matthias, "All approved", 2026-12-05; gracefoReading HANDOVER O-76; asked
  for from lgdToolbox R-140). `docs/DATA_POOL.md` sections 1-5 copied verbatim
  again (SHA-256 `d7b421ad...79c8`): section 4 names `gracefoReading.downloadItsg`.
  No shAnalysis check holds sections 1-5, so the text alone changed. PATCH:
  documentation only.
- 2026-12-05 — **11.0.0 merged; nothing open.**
  - 11.0.0 merged as #205 (`36854484`); CI green (board 6.2); released. The readability review of 10.4.0 (WP23–WP28), its open items (10.6.1), the C-018/C-019/C-021 rulings (10.7.0) and the 11.0.0 removals are all done.
- 2026-12-05 — **10.7.0 merged; 11.0.0 started.**
  - 10.7.0 merged as #204 (`8c833f71`); CI green (board 6.2). Matthias: "#204 is merged. Please continue". The one open item was 11.0.0, so it is built on a branch; Matthias decides by merging.
  - 11.0.0 (MAJOR) removes what 10.4.0–10.6.0 deprecated "until 11.0.0" and makes the four changes held back:
    - **Names removed:** every option, option value, output field, method and function documented as deprecated:
      - WP27/WP28 aliases (`rho_water`, `rho_ave`, `a`/`f`/`omega`, the Gaussian `R`, `Kaula`, `Index`, `Covariance`, `Shrink`, `negLogLik`, the reader/chain/combineCenters/trendBreaks fields, `MatchTolerance`, `SecondNoise`, `Mode`/`Method` of hydroExtremeIndex/leakageDataDriven, `Pause`/`Retries`, synthesisPoints' short Quantity values);
      - `shLowLevel.gravisDataFolder`, `shClimatology.eval`, `rotationExcitation`'s `Omega` (10.4.0), readSINEX's `sigma` (5.23.1).
      - An old option name now fails with MATLAB's own unknown-argument error; an old field is simply absent.
      - Exception, found while building: MATLAB matches any unique prefix of an option name. A removed name that is a prefix of a remaining option would be silently taken as that option; `normalFieldCS(..., a = 6378136)` set AngularVelocity. Each such name (the WP27/WP28 PREFIX_BASELINE pairs: `a`, `f`, `G`, `R` of the Gaussian functions, `Kaula`, `Shrink`, `Pause`) stays declared without a default, only to raise `<pkg>:<function>:removedName` ("X was removed in 11.0.0; use Y"), documented in that help.
    - **D-002:** every chain returns `rep.version` as a struct (the form gravisRegionChain/twsChain/oceanChain use) and `rep.steps` as a row string.
    - **D-003:** obpChain/oceanChain `Quiet` defaults to false, like the other chains.
    - **D-007:** gridHandover takes its metadata as one struct instead of 13 positionals (an internal helper of the two toGrid bridges).
    - **D-009:** shSeries' object-array form refuses name-value options with `shSeries:shSeries:badInput` instead of ignoring them.
  - CHANGELOG [11.0.0] carries a migration table (old → new) for every removed name.
- 2026-12-05 — **10.6.1 merged; C-018, C-019, C-021 to be unified (10.7.0).**
  - 10.6.1 merged as #203 (`1bd50acc`); CI green (board 6.2).
  - Matthias: "C019 yes", "C018 unify them", "C021 unify". These change behaviour, so the release is 10.7.0, MINOR. The behaviour each one unifies on (my proposal, made before the code):
    - **C-021, one day-of-year convention.** Day d of year y spans [y + (d-1)/D, y + d/D], with D = 365 or 366 days in that year. One private helper converts. For a YYYYDDD-YYYYDDD span (parseGraceFilename's GRACE names, gravisL2B, addGADFolder):
      - epochStart is the start of the first day and epochStop the end of the last day;
      - epoch = (epochStart + epochStop)/2, computed the same way everywhere, so the GravIS and GSM epochs of one file agree to the bit.
      - Before, parseGraceFilename gave the middle of the first and the last day. ITSG daily names also take the day's bounds (before: middle ± 0.5/365.25); their epoch stays the middle. Monthly names keep their twelfths (E-043 documents them). Mid-epochs change only by rounding, and only for spans across a year boundary by more.
    - **C-018, one N/b reader.** One private helper reads a normal equation from either form for neqCombine, neqAddCoefficients and regionalNEQ:
      - A readSINEX result of kind "NEQ" with a non-empty M wins: N = M, b = M x, ltpl = stats.wsos, nobs = stats.nobs.
      - Otherwise non-empty fields N and b are used, with ltpl and nobs from their fields.
      - ltpl and nobs are each NaN when absent or empty; each is read on its own.
      - An M without kind "NEQ" (e.g. a COVA covariance) is never read as a normal matrix. regionalNEQ used to accept it; each function now raises its existing identifier.
      - neqCombine used to prefer N/b over M when both were present. neqAddCoefficients used to take the SINEX statistics only when both were present.
    - **C-019, one fetch-verify-swap.** One private helper copies from the mirror or downloads to `.part`, verifies with the lane's own check, swaps with safeMove, and cleans up. Every lane behaves the same way:
      - a missing mirror file warns in every lane;
      - one failure-entry format, "<name> (<identifier>): <message>";
      - one warning-text format;
      - a failed refresh keeps the old file and re-verifies it, as fetchTN did;
      - an existing file that is skipped is not re-read;
      - the same progress lines.
      Each lane keeps its own URLs, file names, verify check and identifiers.
- 2026-12-05 — **WP28 merged; the readability review is done; 10.6.1 closes the open items.**
  - WP28 merged as #202 (`ac06f50c`); CI green (board 6.2). WP23–WP28 are all done.
  - Matthias: "Go ahead". 10.6.1 (PATCH) closes the items that need no decision: the kalmanChain no-smoother "full" defect, Kvas' psi0 (4.6), and readSHM's Nmax [] (it now means no truncation, like NaN, as in readDDK and readLoveNumbers).
  - Still open, each a decision for Matthias: C-019 (the six download lanes' verify-and-swap behaviour), C-021 (two decimal-year conventions), C-018 (the three N/b normalisers), and the 11.0.0 removals (the deprecated names of WP27/WP28; D-002, D-003, D-007, D-009).
- 2026-12-05 — **WP27 merged; RhoEarth approved; WP28 started.**
  - WP27 merged as #201 (`b2dfdf4a`); CI green (board 6.2). Matthias: "R1 decision is approved" - `rho_ave` → `RhoEarth` stands.
  - WP28 (the Medium interface items) is built as 10.6.0, MINOR. Renames follow WP27's rules (deprecated alias, `deprecatedName` warning, removed in 11.0.0). A renamed public function keeps its old file as a one-line wrapper that warns `shLowLevel:<old>:deprecatedName` and calls the new one. New validation rejects only calls that are already wrong or silently ignored.
  - Not changed in 10.6.0, because no deprecation path exists for them (the report's own fallback is applied, and the change waits for 11.0.0):
    - D-002: the chains' `rep.version` (struct or string) and `steps` (row or column) shapes. Each help states its shape.
    - D-003: obpChain/oceanChain's `Quiet=true` default. It is documented; `SpanEnd` [] means no cut.
    - D-007: gridHandover's 13 positionals. Its help marks it as the toGrid bridges' internal helper.
    - D-009: shSeries' object-array constructor ignoring name-value options. The help says the options apply to the raw-stack form only.
  - A-031: an error identifier cannot carry an alias. obpChain/oceanChain raise `noKn`, like the sibling chains, and the help names `missingKn` as the identifier before 10.6.0.
- 2026-12-05 — **WP26 merged; WP27 started.**
  - WP26 merged as #200 (`a646abd3`); CI green (board 6.2).
  - WP27 (one name per quantity, A-001 … A-012) is built as 10.5.0, MINOR. How a rename is made:
    - Options: the new name carries the default; the old name is declared without a default, so it is absent unless passed. Passed, it warns `<pkg>:<function>:deprecatedName` (one identifier per function; the message names the old and the new name) and its value is used. Help lists the old name as "DEPRECATED since 10.5.0, use X; removed in 11.0.0".
    - Output fields: the new field is added beside the old one with the same value; the old field is documented as deprecated since 10.5.0, removed in 11.0.0. A struct field cannot warn on read.
    - Class wrappers translate an old name to the new one before forwarding, so a call warns once.
  - Names (R1 and the report's section 5): `rho_water` → `RhoWater`, `rho_ave` → `RhoEarth` (mean Earth density; the report left this name open), bprCompare `G` → `Gravity`, `a`/`f`/`omega` → `SemiMajorAxis`/`Flattening`/`AngularVelocity`, shGaussianWeights/Filter `R` [km] → `RadiusKm`, designFilter `Kaula` → `KaulaRMS`, `Index` → `Idx`, errorMap `Covariance` → `Cov`, neqCombine `Covariance` → `ReturnCov`, backgroundErrorCov `Shrink` → `Shrinkage`, `negLogLik` → `minus2LogLik`, the reader fields of A-010/A-011, `annualAmp`/`annualPhaseDay` (A-012). synthesisPoints accepts `gravity_disturbance`/`gravity_anomaly`; the short values warn.
- 2026-12-05 — **WP25 merged; WP26 started.**
  - WP25 merged as #199 (`c03a4a33`); CI green (board 6.2).
  - WP26 (shared helpers and splits) is built as 10.4.4, PATCH, bit-identical: code moves into private helpers and local functions with the expressions unchanged; where the copies behave differently (C-018 N/b normalisers, C-019 verify-and-swap, C-021 the two decimal-year conventions) only the identical copies are merged.
- 2026-12-04 — **WP24 merged; WP25 started.**
  - WP24 merged as #198 (`c95e9784`); CI green (board 6.2).
  - WP25 (internal renames) is built as 10.4.3, PATCH, bit-identical: no caller-visible name changes; positional argument names, locals and private option names only.
- 2026-12-04 — **R1 and R2 decided; WP23 merged; WP24 started.**
  - Matthias: "R1 PascalCase", "R2 approved", "Continue with the next WPs". R1: the shared physical options are PascalCase, the snake_case names become deprecated aliases (WP27). R2: `Algorithm`/`Method` = compute path, `Mode` = output shape (WP28).
  - WP23 merged as #197 (`f3172be6`); CI green (4.6, board 6.2).
- 2026-12-04 — **Readability review of 10.4.0; WP23–WP28 proposed; WP23 built as 10.4.1.**
  - Matthias asked for the review, then: "Yes and start working on the work package". The findings are in 4.6, the WPs in 5.
  - WP23 fixes the 26 High help findings and A-014, help and comments only. The exception is E-007: setup's help promised that a given `DataPool` answers the call, and the code let `DATAPOOL` override it; the code now does what the help said (the dry run already did).
  - R1 and R2 (4.6) were open then; they gate WP27 and WP28.
  - PATCH.
- 2026-12-04 — **Q1 and Q5 answered; 10.4.0.**
  - Q1 (Matthias): "Accuracy depends on the input data and therefore a required accuracy is not useful. The important thing is that the calculations have a bounded, ideally no, contribution to the error budget." Recorded as a §2 convention.
  - Q5: Matthias supplied the IERS Conventions (2010) v1.3.0 (TN36). Chapter 8 has no explicit ΔLOD-from-χ3 formula, but the Glossary defines the LOD against 86400 SI s, and eq. 7.21 makes m3 = −χ3 the fractional rate variation. So dLOD = L0 χ3 with L0 = 86400 s, not the sidereal 2π/Ω of ESMGFZ's eq. 2.8: +0.274 % on every dLOD.
  - New option `DayLength`; `Omega` is deprecated with a warning and still gives the old scale for one release.
  - `validate_excitation.py` CLAIM 5 now uses L0. CLAIM 6, the EOP slope near one, is opt-in and was not re-run here: it would move by 0.27 %.
  - MINOR.
- 2026-12-04 — **10.3.0: WP22, measured speed-ups, plus the leakage items WP21 left.**
  - gridScaling and leakageDataDriven run through leakageCorrect's once-built operator; the chain helpers now live in one private `leakageChain.m`. `Algorithm = "chain"` keeps the old path `isequaln`.
  - tvANSFilter batches its months per block, still within WP16's tightened tolerances.
  - leakageCorrect returns the Morozov iterate itself. leakageDataDriven uses the direct deviation form for W structs (DDK 2.5e-3).
  - oceanRMS (new `R` option) and bprCompare use evalMask's radius.
  - Gt figures:
    - The chain figures in leakageCorrect's help and the guide are scaled by 1.0022415.
    - The guide's wrong-noise control is the re-run −203.0, not the scaled −201.5, because the Morozov fix moves it as well.
    - Still on 6371 km and not changed: the guide's V3 recipe and the figures −196.4, −170.3, −240.0, −234.9, −227.4, Antarctica −125.7/−112.8 and +312 Gt/yr, plus resolutionMap's RadiusKm default (a stated choice since A13).
    - The README's "independent 2026-08 audit" sentence is history and keeps that audit's own numbers (−225.7 vs −224.6, control −201.0). 10.2.0 had rewritten its headline, and 10.3.0 restores it.
  - MINOR.
- 2026-12-04 — **10.2.0: WP21, claims and remaining numerics.**
  - residRMS counts every order of the grid, and equals the RMS of grid minus synthesis to 2.2e-16.
  - The legendreALF claim is corrected (21b row).
  - New `NoiseSigma` option: the Kaula-regularised estimate becomes unit-invariant (3.6e-16 m vs mm). The default `[]` is bitwise unchanged.
  - signalVarianceKaula fits the per-coefficient sigma (Q2): b −0.490 and a ×0.677 over LRange [10, 60]. A VDK Alpha tuned before needs retuning.
  - slepianBasis states its boundary error. It is not monotone in OverSample (4: −10.9 %, 8: −1.9 %, 16: −2.8 %).
  - The mass integrals use the EWH radius: every Gt ×1.00224, Greenland −225.7 → −226.2. The figures in the help and the README are scaled exactly, not re-run.
  - Gaussian weights switch to the Bessel ratio where the recursion drifts by more than 1e-12; destripe polyfit is centred; designFilter gainRange is the eigenvalues; erodeMask uses evalMask's R (new option); gaussian passes obj.R.
  - MINOR.
  - **Left for later:**
    - the same 6371 km in oceanRMS's local erode, in bprCompare's distanceKm and in tools/audit;
    - the Gt figures in make_guide.py and in leakageCorrect's help;
    - leakageCorrect's Morozov iterate and leakageDataDriven's Rbar shortcut, deferred to WP22's files.
- 2026-12-04 — **WP20's GM/R ruling** (Matthias: "Go for 1").
  - WP20 as first built refused a GM/R mismatch in restore and removeGIA. That broke CSR RL06.3 GSM restoring CSR's own GAC/GAD (3.986004415e14 / 6378136.3 against 3.986004418e14 / 6378136.6), and GravIS ICE-6G_D (R 6378136.46) on an R 6378136.3 series.
  - Ruled: restore, ts.removeGIA and clim.removeGIA convert the added or removed product to the series' GM/R exactly (rescaleGMR, as toReference does). They record the conversion in the history; for CSR's GAD it is 2.4e-8 relative.
  - Plain series minus keeps refusing.
- 2026-12-04 — **10.1.2: WP20, refusing what is not finite or not valid.**
  - The NaN rule in signalVarianceKaula, vceRescale, threeCorneredHat, estimateVAR, buildNoiseCov, eofSeparate, trendBreaks and removeGIA epochs. assertClean also refuses Inf.
  - mcPropagate propagates NaN as a NaN sigma instead of refusing: it is the functional's output, not input.
  - Validation of the kalmanFilter R/l/N/b and of 1+kn in deformation and fingerprint (the fingerprint guard lives in seaLevelFingerprint, not the shared private sleSolve, because of the error-id ownership rule). legendreALF computes in double. The options of shDestripe, readDDK, buildCondFun and shAnalysisGrid are validated.
  - GM/R: series minus checks it, and the GM tolerance is 1e-12. On the pool, every series folder carries a single GM/R pair, so the tolerance refuses no real combination.
  - DDK zeroes degrees above the filter's nmax; real n96 calls are bitwise unchanged.
  - PATCH: refusals of silent wrong results, as ruled for WP19.
- 2026-12-04 — **10.1.1: WP19, readers and time.**
  - shReadGFC takes its column layout from the `errors` keyword. One real file changes: EIGEN-GRACE02S's three `dot` terms get t0 = 1997.0 instead of 0, moving C20(2004.0) by −2.32e-8. The review's "none in the pool" was wrong. 433 of 434 sampled files read bitwise as before.
  - shReadGFC refuses `norm` other than fully normalised, and closes the file on every path.
  - icgemDate2Year is exact on all 1440 hhmm codes; minute 60 is the next hour, as ruled.
  - hydroExtremeIndex bins by calendar month, refuses boundary epochs (as ruled), and lets a gap blank only itself.
  - readTN14 takes its epochs from the MJD; readSINEX reads 4-digit years; writeGFC round-trips bitwise.
  - shEvalGFCT is 52× faster and bit-identical.
  - PATCH, as ruled.
- 2026-12-04 — **Four rulings on WP18 and WP19** (Matthias: "All approved").
  - 18d: in series minus series, a side without sigmas is exact, so the other side's sigmas carry through; both sides with sigmas give their RSS. kalmanChain, regionalKalman and standardChain therefore stay bitwise, and `tsObs - sigmaFreeModel` keeps working.
  - 19b: minute 60 in an ICGEM date is read as the next full hour (EIGEN-6S4 (v2), CNES_GRGS.RL05MF and EIGEN-GRGS.RL04.MEAN-FIELD carry `20041226.0060`); minutes above 60 are refused.
  - 19c: the mid-month rule is "not within 0.01 d of a calendar-month boundary", applied to monthly-spaced series (§2). Real epochs sit up to 15.5 d from mid-month, and TN-13 epochs come as close as 0.0205 d to a boundary.
  - The new refusals of WP19 (`notMidMonth`, `badDate`) are bug fixes, not MAJOR: they stop only calls that returned a wrong month or date.
- 2026-12-04 — **10.1.0: WP18, uncertainty outputs.**
  - ARCorrect is the AR(1) sandwich covariance with s² = rss/tr(MR), unbiased under AR(1); resVar was 3–4 % optimistic for bias and trend. Seasonal sigmas fall to 0.72× (annual) and 0.49× (semi-annual), and the trend ratio is 1.01 (was 1.028).
  - Zero weights are no longer counted as degrees of freedom.
  - combineCenters gives single-centre months a median s2 and flags them in the new `info.noRedundancy`.
  - chi2Quantile is exact.
  - Series sigma rules and epoch sorting as in 18d.
  - VAR(p > 1) starts from estimateVAR's new `SigmaCompanion`.
  - estimateDegree1's sigmas are area-normalised with nEff = ocean fraction·(Nmax+1)² (Shannon number, Simons et al. 2006), reported in the new `info.nEff`.
  - MINOR: three new output fields, and no documented call stops working.
- 2026-12-04 — **10.0.0: WP17, the four Critical findings fixed.**
  - 17a: the `synthesisPoints` Clenshaw sums are carried at the 1e-280 scale. At nmax 2190 they agree with "direct" to 4.5e-15 (potential) and 6.6e-14 (disturbance) of the field RMS.
  - 17b: the pole-tide S21 term follows IERS 2010 eq. 6.24 and the test is re-pinned from the text. The C21 option is **renamed `OceanCoefC`** beside the new `OceanCoefS`: `OceanCoef` would be a prefix of a sibling option, which `nv_casing_audit` refuses. This rename is breaking.
  - 17c: tide-system refusals in plus/minus, series minus and restore, the shSeries constructor and combineCenters. There is a new `shSeries.tideSystem`. `bridgeGaps` only labels its output, because its calibration takes up the offset.
  - 17d: `mcPropagate` takes moments about fun(G) (sigma 3.04× → 0.998× the truth) and restores the caller's RNG.
  - **Gap left open:** there is no tide-system conversion for shCoefficients or shSeries (only `neqConvert`, for SINEX). Combining CSR (zero_tide) with GFZ (tide_free) now needs a manual C20 shift by eq. 6.13 plus a relabel. A conversion method would be new API, proposed in 6.4, not built.
- 2026-12-04 — **9.3.2: WP16, tests that can see the defects.**
  - Ten new tests in testCorrectness and eight tightened tolerances (16a, 16b, 16d, 16e). No toolbox file changes.
  - 19 mutations the review found undetected are now detected: 0 before, 19 after, on scratch copies.
  - Two table values were corrected to what was measured: the sum rule at 89° is 5.0e-12, so its tolerance is 1.5e-11 and not 1e-12; estimateDegree1 noise-free is at 1e-12.
  - 16c and the ARCorrect seasonal test moved to 17b and 18a, because they fail until those fixes land.
  - Pre-existing, not changed here: `shxTestTier.m` names `testRegionalKalmanLgdMascon`, which matches no test. The real `testRegionalKalmanLgdMasconFailureModes` (42 s) therefore runs in the fast tier.
  - **Corrected 12.3.2:** the line above is wrong. `testRegionalKalmanLgdMascon` is a prefix (`startsWith`); it matched both 8j tests, `...NeedsTheBackground` and `...FailureModes`, so both ran only in the speed tier. 12.3.2 removes the prefix.
- 2026-12-04 — **WP16–WP22 approved, with five decisions** (Matthias: "All
  work packages are approved").
  - 17c: "D17c approved". Plus and minus refuse a tide-system mismatch and shSeries carries the tide system. This is MAJOR, 10.0.0.
  - 18f: "area-normalized". estimateDegree1's sigmas are area-normalised.
  - 19c (Q3): "yes". Mid-month epochs are required (§2), and hydroExtremeIndex refuses others.
  - 20d (Q4): "zero them". applyDDK zeroes degrees above the filter's nmax.
  - 21d (Q2): "It is an average sigma per degree and relates to the Kaula rule". [a, b] is the per-coefficient average sigma of a degree, so signalVarianceKaula changes and vdkApply stays.
  - Q1 (required accuracy) and Q5 (the LOD scale) stay open.
  - The plan: one branch and one PR per WP (§3), in the order 16 → 22, each based on the one before, so the version bumps follow that order.
- 2026-12-04 — **Numerics review of 9.3.1 recorded; WP16–WP22 proposed**
  (Matthias: "Go ahead" on turning the review into work packages).
  - **The review:** Tier A on MATTHIASPC at `8909131b`, six parallel reviewers, the probes rerun by the coordinator. The findings are in 4.5.
  - **What the review left behind:** the report, the probes, the speed baseline and the risk map, under `tools/dev/numerics_review/`.
  - **Nothing is approved.** WP16 is proposed first, so that each later fix lands with a test that failed before it.
  - **Release:** none. No toolbox file changes, so there is no version bump.
- 2026-12-04 — **9.3.1: the convention amended for gracefoReading**
  (Matthias, through the coordinating session; gracefoReading HANDOVER
  O-20). `docs/DATA_POOL.md` sections 1-5 copied verbatim again: section 3
  names the ACX2 sets of GRACE-FO Level-1B and Level-1A, section 4 four
  download functions with `gracefoReading.downloadL1b`/`downloadL1a`.
  No shAnalysis check holds sections 1-5 (only `testContract` reads 6.1),
  so the text alone changed. PATCH: documentation only.
- 2026-12-01 — **9.3.0: the data pool as downloaded** (Matthias, through
  the coordinating session: "The code shall be able to deal with the
  data download as is. No unzipping or sorting shall be required.";
  new layout only, no fallback to unpacked copies). `docs/DATA_POOL.md`
  sections 1-5 copied verbatim from the revised convention. The one
  archive shAnalysis meets is the ICGEM series `.zip`: `downloadData`
  keeps it under the server's name, and `shLowLevel.seriesFiles` - public,
  because `shSeries.read` (a root class) cannot reach a package-private
  helper - extracts its members to `<pool>/cache/shAnalysis/...` for every
  reader of a series folder. One identifier, `badArchive`, covers a
  corrupt archive and an unwritable cache, so no undriven identifier was
  added. The GravIS basin replies keep `basins_<name>.json`: their
  endpoints serve no file name (the convention's exception). The name
  ICGEM gives an archive was not observed; without Content-Disposition it
  is the URL's last segment + `.zip`. The branch is
  `data-pool-as-downloaded`, one ready PR, as the coordinating brief set
  it; the new help block's provenance line names no model, as the brief
  asks. MINOR: an API is added; `downloadData`'s `files` for a series
  taken whole now names the archive.
- 2026-12-01 — **9.2.0: GravIS, Love numbers and "all" in
  `downloadData`** (Matthias: "Why is there no option for GravIS and
  mascon or GIA? ... I also need an option to download/update all", then
  "a) all b) no c) yes" on the proposal: ICGEM "all" inside "all", no
  ITSG SINEX, mascons from CSR only). GravIS, mascons and GIA never had a
  fetcher (the v7.0.0 tree and the CHANGELOG read for it); GIA comes
  with GravIS, as the Level-2B table the chains read. The session's
  environment "shAnalysis" got gravis.gfz.de, isdc-data.gfz.de,
  download.csr.utexas.edu and www2.csr.utexas.edu to read the layouts.
- 2026-12-01 — **The GravIS lane finds files by pattern in the server's
  listing**, not by a fixed name: the products carry a version (`_0001`)
  that GFZ bumps, and a fixed name would turn a new version into a
  silent miss. The layout and the five patterns were checked against the
  live listings (COST-G, 2026-12-01) by a Python mirror of the regex.
- 2026-12-01 — **"all" refreshes TN-13/14 and the GravIS tables,
  skips the rest.** Those files grow monthly under one name, so a skip
  would never update them; the grids (0.5-0.9 GB) are refreshed only
  with `Update = true`. `Dest` and the per-product options are refused
  under "all"; `BaseURL` is a mirror root, one folder per product, which
  is what makes "all" testable offline against a temporary pool.
- 2026-12-01 — **The CSR mascon lane is built on a URL read from
  search results, not from a transfer** (Matthias: "CSR data can be
  downloaded as netCDF from https://www2.csr.utexas.edu/grace/RL0603_mascons.html").
  Both CSR hosts present a chain ending in "emSign Root CA - G1", absent
  from the session's (Mozilla) trust store, and TLS verification is not
  disabled to read them. The URL joins two independent facts the search
  returned - the file name on CSR's RL06.3 page and the RL0603_mascons/
  folder in the server's index - so it is assembled, not guessed; but no
  byte was transferred. The first real download, and whether MATLAB's
  certificate store accepts the chain, are acceptance-machine debt.
- 2026-12-01 — **The grids are refreshed only with `Update = true`, in
  "all" too.** GravIS TWS and the CSR mascons are rewritten monthly under
  one name, like TN, but at 0.2-0.9 GB a refresh on every call is a
  cost the caller chooses; the small tables (TN, GravIS aux) are always
  refreshed.
- 2026-12-01 — **`httpFetch(Stream = true)`, used by the GravIS lane
  only.** The 0.9 GB OBP grid held in memory, and a GeoJSON body decoded
  by matlab.net.http into a struct, are both avoided by a FileConsumer;
  the other lanes keep their path unchanged, so no captured behaviour
  moves.
- 2026-11-30 — **9.1.0: downloading is back, as one function** (Matthias:
  "I need a function that is fetching available L2 data", then
  "Reinstate downloading but as a function to download/update data. it
  is not part of the setup", "Also include TN, DDK and GAX", and "A, go
  ahead" on one public entry point over private lanes, against restoring
  the seven public fetchers). This reverses 8.0.0's D1 ("no toolbox
  fetches data") for `shLowLevel.downloadData` only; the setup still
  downloads nothing, and the fast tests make no request beyond
  127.0.0.1. The v7.0.0 fetchers live in `+shLowLevel/private`, called
  only by `downloadData`, which `network_call_audit`'s LANE rule holds.
  Their identifiers are `shLowLevel:downloadData:*`: an identifier must
  not name a private helper the user cannot see (A21b). MINOR: an API
  is added, nothing documented stops working.
- 2026-11-30 — **A per-file failure names its identifier in
  `info.failed`.** `mirrorMissing` and `httpFailed` are caught per file,
  so no `verifyError` can see them; v7.0.0 kept them in the DRIVEN
  backlog for that reason. Writing the identifier into the report lets a
  test check the real thing, and tells a user which failure it was.
  Writing the literal into a test without that would have satisfied the
  gate where it looks (A39).
- 2026-11-30 — **Two identifiers enter the DRIVEN backlog, knowingly.**
  `httpStatus` needs a server answering 404 and `proxyHttpError` a proxy
  answering other than 200; no offline input reaches either, and the
  fast tier makes no request. `tools/undriven_ids.txt` says a new raise
  arrives with its test; these two are the exception, stated in the PR
  for Matthias to accept or refuse.
- 2026-11-30 — **Not restored:** `fetchITSGSINEX`, `fetchITSGBackground`
  and `fetchLoveNumbers` (outside the request), ITSG `Catalog`
  (`"all"` with `Release` and `Nmax` selects the same folder), ICGEM
  static models as a product, and the pre-v3.16 layout warnings.
- 2026-12-01 — **9.0.1: the CI path cleanup keeps the runner's folders**
  (Matthias: "Fix both"). 9.0.0's cleanup also removed
  matlab-actions/run-command's `dist/plugins` from the job's path; every
  entry below `_work\_*` now stays. PATCH, CI only.
- 2026-11-30 — **9.0.0: the one-release fallbacks end** (the cleanup
  after the rollout, `toolboxInstaller/docs/rollout/CLEANUP_PROMPTS.md`;
  Matthias approved the change list, "Go ahead"). `READING_DATA_POOL`,
  the preference `shAnalysis/dataFolder` and the old fixture folders are
  no longer read; `dataFolder(PATH)`/`("reset")` raise
  `shLowLevel:dataFolder:removed`, `DataFolder`, `MovePool` and
  `Permanent` raise `optionRemoved`. This supersedes the fallback halves
  of the 2026-11-28 entries below (7.0.0, MovePool). The test proves the
  removal by setting both old names and expecting no pool and no
  warning. ci-actions v1.6.0 for both workflows; `tools/ci/` (the
  vendoring template) deleted. MAJOR: documented calls stop working.
  The first CI run failed only `testVersionMetadataIsConsistent`: A8's
  saved path held orbitintegration's checkout of shAnalysis. `ci.yml`
  now drops foreign `_work` entries for the job (warning, no savepath);
  A8 itself is left as it is (Matthias' instruction, via the
  coordinating session).
- 2026-11-29 — **8.0.0: the user provides the data** (Matthias' approved
  `PLAN_USER_DATA_LEAN_CI.md`, wave 1, and his answers to the inventory:
  "1 Commit them", "2 Approved", "3 Move it", "4 Approved"). The twelve
  download functions and the setup's download and fixture options are
  deleted; setup prints `shLowLevel.dataCatalogue`. The fixtures became
  committed excerpts (1.02 MB), the ITSG and GROOPS files included by
  decision 1 although NOTICE calls the ITSG data TU Graz' property.
  `fixture_tag_audit.py` retired and `network_call_audit.py` added
  (decision 2), `TestDataFolder` and `SHX_TESTDATA_FOLDER` removed with
  it. The GROOPS parser moved into `readLoveNumbers` (decision 3).
  `SOURCES.json` kept as the provenance record, schema 2 (decision 4).
  MAJOR, because documented functions and options stop working.
- 2026-11-29 — **The excerpts are cut from the tag's blobs, not from a
  checkout.** The main clone's `tests/test_data` copies were CRLF-converted:
  every text file had a different SHA-256 from the one v7.0.0 recorded, and
  the `.gz` was broken. `make_excerpts` read the blobs with
  `git cat-file` (local, no network); every original digest then equals
  the recorded one, checked again in Python. The folder is `-text`.
- 2026-11-29 — **`readDDK("DDK<n>")` no longer falls back to the test
  data.** With the DDK3 excerpt cut to degree 30, the old fallback would
  have handed a user a truncated filter under the released name. A name
  resolves in the DDK location only, else `notInPool`.
- 2026-11-29 — **The tiers are names, not TestTags.** The suites are
  function-based, which carry no tags; `tests/shxTestTier.m` (renamed from
  `extendedTests.m`, `shx` so `fromFolder` never takes it for a test)
  lists the realdata and speed prefixes, read by CI and
  `runAllTests(Tier = ...)`. D5's tag names `realdata` and `speed` are the
  tier names.
- 2026-11-29 — **`docs/DATA_POOL.md` section 3 is left as copied**; its
  "Owner (fetches it)" column is the convention's, which the plan updates
  in toolboxInstaller afterwards. Sections 4 and 5 are the plan's text.
- 2026-11-28 — **The data-pool convention, 7.0.0** (Matthias, through
  the coordinating session: toolboxInstaller is deprecated, "another
  layer of a job that a git command is doing"; each toolbox's own setup
  does the whole installation, and all data follow
  `toolboxInstaller/DATA_POOL_CONVENTION.md`, approved the same day).
  `docs/DATA_POOL.md` holds its sections 1-5 verbatim and this
  toolbox's section 6. `shLowLevel.dataPool` is the one pool resolver
  (argument > `DATAPOOL` > `astrobayer/dataPool` > `READING_DATA_POOL`
  with a warning); `dataFolder` is `<pool>/GravityField`, the old
  preference read only without a pool. `setup_shAnalysis` does
  everything by default (`Save`, `Download = "all"`, `Docs`, `Fixtures`)
  and states the size first (~150 MB upper bound); no pool is a warning
  and a skip, never a refusal. The fixtures go to
  `<pool>/Fixtures/shAnalysis`, SHA-256 checked, read with git from the
  fixture tag's commit with the user's own credential.
- 2026-11-28 — **The switch is `Fixtures`, not `TestData`.** The
  convention names `TestData=false` as an example; `nv_casing_audit`
  refuses it because `TestData` is a prefix of the existing location
  option `TestDataFolder` (an abbreviation would raise
  AmbiguousInputName). Renaming `TestDataFolder` would break a
  documented option, its preference and its `SHX_` variable, so the new
  switch took the other name; its helpers are `FixtureFetcher` and
  `FixtureList` (`FixtureSources` was refused the same way: `fixtures`
  is a prefix of `fixturesources`).
- 2026-11-28 — **MAJOR, not MINOR.** A bare `setup_shAnalysis` now saves
  the path and downloads, the old preference no longer wins over a
  pool, and a download without a pool no longer refuses. Every old call
  still runs, so a MINOR reading is possible; it is Matthias' call in
  the PR, as at 6.0.0.
- 2026-11-28 — **MovePool moves listed files only out of the toolbox.**
  From `<pool>/GravityField/test_data` it moves every file (the
  user-supplied SINEX archives live there); from `<toolbox>/tests/test_data`,
  the CI checkout, only the listed files with their recorded digest, so
  a run cannot carry anything else out of the repository folder. A
  listed file whose digest differs (a CRLF copy) stays and is fetched.
- 2026-11-28 — **CI keeps `tests/test_data` for this release.** The
  shared `matlab-local` workflow checks the tag out there; `testDataDir`
  reads it after the pool folder. Moving CI to the pool is a change of
  `ci.yml` and of `astrobayer/ci-actions`, due when the one-release
  fallback ends.
- 2026-11-28 — **The data locations default below DataFolder, 6.6.0**
  (Matthias, through the installer session: the toolbox installer shows
  shAnalysis with ONE folder option, DataFolder; "all other folders live
  below it with their default names"). `shLowLevel.dataLocation` is the
  one resolver: environment > preference > `<DataFolder>/series/itsg/
  monthly` | `DDK` | `GravIS` | first `*.nc` in `mascon` | `test_data`,
  each only when it exists, else absent - never an error, nothing
  created. The names are the fetchers' (`fetchITSG`, `fetchDDK`) and the
  data pool's as found on E:\DATAPOOL\GravityField. The setup options
  stay. The trend test's rule "not wired to the persistent data folder"
  (v3.x) is withdrawn by this request: no test downloads, and a filled
  data folder is what a machine meant to hold. testDataDir puts the pool
  default before the toolbox's tests/test_data, as the stated order
  says; a runner whose environment names a pool with a test_data folder
  reads that instead of its tag checkout.
- 2026-11-27 — **The written .gfc states its tide system, 6.5.0**
  (Matthias: "Fix the tide-system"). The Route B guide's run wrote the
  `standardChain(Reference = ...)` anomaly with `ts.write`, whose header
  said `tide_system unknown` - an shSeries carries no tide system - and
  orbitintegration's force model (through lgdToolbox's
  `lgdGraceFoForces`) refuses a monthly field of unknown tide system.
  `TideSystem` on `ts.write` and `g.write` states it; omitted, nothing
  changes. A field that states its own refuses another. Not chosen: a
  tide-system property on shSeries (read, kept through every operation,
  written) - the deeper fix, a design call of its own; this option is
  where the caller states what the series cannot know.
- 2026-11-26 — **`standardChain(Reference = static)`, 6.4.0** (Matthias:
  the Route B guide's `monthlyAnomaly` moves into the toolboxes, "Move them
  as suggested in the table"). The anomaly month - static belongs to the
  chain that already orders TN-14, degree 1, GIA and the filter, so it is an
  option there, not a function beside it: the static field is subtracted
  after the corrections and before the filter. A .gfct is read at its
  reference epoch (the offset), the convention orbitintegration made its
  default the same day (its D-76), so the three toolboxes agree on one
  field without a derived file. The Atlas grid stays in lgdToolbox.
  `shSeries.minus` checks neither GM/R nor the tide system; the option
  rescales and refuses differing declared tide systems itself, and
  `minus` is left as it is (a change there is its own decision).
- 2026-11-19 — **9e read from the data, built as 6.3.0** (Matthias:
  "Let's continue with 9e. Data is available at" the ISDC RL06.3 folder,
  then "Go ahead" on the findings). The session reached ISDC and TU Graz
  through a new personal environment, "astrobayer toolboxes"
  (isdc-data.gfz.de, ftp.tugraz.at), the Default left unchanged. The two
  files are sound and on one index; what stands between them is the
  convention - R and the tide system - which nothing in the toolbox read.
  readSINEX now reads it, `neqConvert` converts it, and kalmanChain's neq
  mode refuses a mix instead of combining it.
- 2026-11-19 — **PermanentTide has no default.** Its value depends on the
  k20 a convention uses (-4.173e-9 from the IERS 2003 EGM96 C20 pair,
  about -4.20e-9 from A0 H0 k20 = 0.30190); the IERS 2010 text could not
  be fetched to settle it, and the real files' C20 difference
  (-3.79e-9) cannot tell 3e-11 apart under 4e-10 of solution difference.
  A constant chosen from memory is 6.3's confident nonsense, so the
  caller states it.
- 2026-11-19 — **The convert target is ModelSeries' GM and R.** The
  process model is estimated from the model series, so the observations
  must share its constants; the tide system, which shSeries does not
  carry, follows the first file that states one. MINOR: the new refusal
  stops only calls whose files state different conventions, which were
  wrong before. Matthias approved MINOR on 2026-11-19, after the merge
  of #170.
- 2026-11-19 — **CLAIM 1 amended after its first run.** Written as "two
  solves agree to 1e-13"; at cond(N) = 1e6 they differ by cond * eps
  (1.1e-11), which bounds the solver, not the conversion. Claimed now on
  the product N2 (D x) = b2 (2.1e-16); 1R prints the refuted form.
- 2026-11-18 — **WP10 step 3b, 6.2.0: `leakageCorrect` inverts one
  operator per order, at rounding level**, as planned with 6.1.2. For a
  degree filter the chain is M_m = A_m diag(w) pinv(A_m) per order, built
  once and kept factored (the size of the Legendre array, not nlat^2 per
  order). The pre-6.2.0 path stays selectable as `Algorithm = "chain"`,
  bitwise (the 6.0.6 capture pattern); the operator is held to it at the
  oracle's 1e-12 and to the same stopping iteration. `shAnalysisGrid`
  decides whether the grid is a ring grid, not a second test in
  `leakageCorrect` (A17). MINOR, because an option is added and the
  default's rounding changes; no documented call stops working.
- 2026-11-18 — **WP10 step 3a, 6.1.2: the repeated work is in
  `shAnalysisGrid`, and only there** (Matthias: "continue as suggested",
  on the plan of 6.1.2 bitwise, then 6.2.0 at rounding level). The A8
  profile put 90% of `leakageCorrect` in 160 analyses of one grid, half
  of that in `rank`/`cond` SVDs of matrices that never change; the other
  lanes showed no repeated work. 6.1.2 keeps the per-order systems per
  grid and leaves every solve as it was, so it is bitwise; 6.2.0 will
  reuse the factorisation itself, which changes the rounding (about
  1e-15 relative), and gets its own oracle.
- 2026-11-18 — **WP10, speed without loss of precision: profile first,
  as 6.1.1** (Matthias: "Make the calculation 20 times faster without
  loss of precision", for all lanes, then "Go ahead and profile. It is
  possible to gain the speed without loss of precision"). No lane has an
  end-to-end profile; the speed budgets time single workloads. Step 1 is
  `tools/dev/profileChains.m`, run on A8 by a manual CI run; step 2 ranks
  each lane's avoidable recomputation from that profile; step 3 builds
  per lane, each change bitwise (or <= 4 eps, the term named) against the
  captured old code, as in 6.0.6. Nothing is built before the profile.
- 2026-11-12 — **9j built as 6.1.0, WP9 complete.** Two functions, no
  class route (their inputs are means and chain outputs): the budget
  closes when the residual trend is within 2 AR(1)-corrected sigma - one
  design for all three fits, so the residual trend is exactly the
  difference of the two sides; the recorder is compared at the nearest
  OCEAN pixel and converted from hPa with g and rho_w as options. No
  altimetry, Argo or BPR product is reachable here: the published budget
  is debt for the acceptance machine, and no number for it is written.
- 2026-11-12 — **6.0.6, one sea-level equation, proven not argued.** The
  private `sleSolve` serves both callers; `seaLevelFingerprint`'s pre-6.0.6
  body lives verbatim in `testCorrectness` (identifiers renamed) and A8
  must find the two BITWISE equal - the 6.3 rule "capture references
  BEFORE an edit" met without a Tier-A session.
- 2026-11-12 — **The 9i review fixed in one PR, 6.0.5** (Matthias: "Fix
  all of them in a single PR and proceed as suggested", on a plan that
  put all ten findings of a code review of 5.31.0 into one patch). Two
  calls made as recommended: an epoch that pairs with two is REFUSED
  (`ambiguousEpochs`) rather than paired silently - a duplicated month
  is a data defect; and only the `AddNoiseCov` path factorises a
  constant noise covariance once - the older constant-noise paths keep
  their per-epoch `regionalNEQ` call and their rounding, which existing
  tests pin. The factor-once route repeats `regionalNEQ`'s weighting in
  its order, so it is bitwise the per-epoch route, not merely close.
- 2026-11-12 — **The covariance check stops at symmetry and the
  diagonal.** Definiteness is left to the one Cholesky factor of noise +
  C: a rank-deficient empirical C (T < P) is legal when added to a
  definite noise covariance, and a P x P eigenvalue check would cost
  what the cache saves. A failure there is re-raised as `badAddNoiseCov`
  so the message names the option.
- 2026-11-12 — **Next, as the plan put it:** 6.0.6 makes the sea-level
  equation one implementation, with the old `seaLevelFingerprint` loop
  kept test-local as the captured reference so A8 proves bitwise (the
  A33 pattern) - no Tier-A session needed; then 9j as 6.1.0.
- 2026-11-08 — **6.0.0: every download goes to the data pool**
  (Matthias: "All data go always to the data pool. Only model code or
  libraries go to the toolbox."; contract: the installer's
  `docs/DATA_POOL.md`). `dataFolder()` is the stored preference, then
  `<DATAPOOL>/GravityField`, then `<READING_DATA_POOL>/GravityField`,
  else `noDataPool`; no `<toolbox>/data` default, and a folder inside
  the toolbox is refused. Lookups with a fallback use `Probe = true`.
  Committed `data/gravis` and the fixtures are not read through it.
  MAJOR, because a documented call - `dataFolder()` or a fetcher's
  default `Dest` on a machine with no pool set - stops working; a
  MINOR reading is possible and is Matthias' call in the PR. One
  spelling per folder, the writer's: `standardChain` read `tn` where
  `fetchTN` writes `TN`, `twsChain` tried `ddk` as well as `DDK`.
  `setup_shAnalysis` keeps its `DataFolder=` option; no `DataPool=`
  option was added (the contract allows the existing one).
- 2026-11-08 — **5.31.3: GravIS tests hold on a newer download** (Matthias:
  "ensure that the test will also work with future downloads"). The
  basin GeoJSON falls back to `data/gravis` in both GravIS chains. The
  twsChain anchor runs on its validated span (SpanEnd 2025.96, 252
  months). GFZ rewrites the TWS grid each month: its earlier months move
  by about 1e-7 relative, as scipy confirms. So the scipy pins hold for
  the 256-month edition only, and a newer edition is checked against the
  raw netCDF read, bit for bit. A wider tolerance was never an option.
- 2026-11-07 — **5.31.2: the real-data tests trim to TN-14, the fixture
  stays** (Matthias: "Go for 1"). A growing series outruns the pinned
  table: COST-G reaches July 2026, the table's last entry is centred at
  2026.45. The two tests that apply TN-14 themselves now keep the months
  applyTN14's 0.05 yr rule accepts; standardChain already drops
  uncovered months. Re-pinning a newer table was the alternative, not
  chosen.
- 2026-11-07 — **5.31.1: `fetchICGEM` resumes a partial series and stops
  on a rate limit** (Matthias: "Fix the two weaknesses"). Measured on the
  acceptance machine with HLSST_SLR_COMB2023s: the archive was refused,
  480 per-file requests went into the limit, and the 168 files left were
  then "present, skipped" for good. A marker `.fetchICGEM-incomplete`
  now says a folder is unfinished. A refused archive does not fall back
  to per-file, and the per-file loop stops at the first file still
  refused. 80 of the 114 failures were a bare "A low level error has
  occurred", not reproduced afterwards (the server answered 429). It is
  left as an ordinary failure, not guessed into a rate limit.
- 2026-11-06 — **9i built as 5.31.0 from release differences**
  (Matthias: "Merge and go ahead with 9i"). `backgroundErrorCov` takes
  two releases or models of a background product and returns half the
  covariance of their differences, mean removed; `AddNoiseCov` adds it
  to every epoch's noise in `regionalKalman`'s solution mode. The row's
  own limit is stated where the function is: an error both releases
  share is invisible, (1 - rho) C. No real pair (AOD1B RL06/RL07, two
  tide models) is reachable here; its size is acceptance-machine debt.
- 2026-11-06 — **`kalmanChain` got no `AddNoiseCov`.** With constant
  formal sigmas `NoiseCov = diag(sigma^2) + C` is the same thing - the
  identity the new test pins for `regionalKalman` - and kalmanChain's
  per-epoch sigma path was not touched without a run.
- 2026-11-06 — **9h built as 5.30.0, an option of `regionalBasis`**
  (Matthias: "Merge and go ahead with 9h"). `Ocean = ...` turns every
  column into the land part of its function plus its elastic sea-level
  response, so every downstream function (8b-8j, 9g) takes the basis
  unchanged; `regionalKalman` adds `out.landMean`, the land EWH the
  coefficients carry. A new function would have needed its own copy of
  the projector; an option reuses it.
- 2026-11-06 — **The coastal mask is half the gain, measured.** In the
  closed loop an unmasked rbf basis recovers 0.64 / 0.83 of the land
  loss with or without the ocean response in the truth - band-limited
  functions put land mass over the ocean. Masking the columns to land is
  what the sea-level equation needs anyway; the fingerprint then
  removes the +5.7 / +6.6% the ocean response adds to a masked basis.
- 2026-11-06 — **CLAIM 4 amended after its first run, against the
  floor.** Written as "within 2% of the truth" from a coarser
  exploratory selection; at 300 km the basis' representation error
  (-6.1%) exceeds the bias and cancels it in the masked basis. Claimed
  now against the same basis on a truth without ocean response; 4R
  keeps the refuted form.
- 2026-11-06 — **Two implementations of the sea-level equation,
  knowingly.** The column solve is a vectorised copy of
  `seaLevelFingerprint`'s loop, pinned to it by a test; merging them
  would change `seaLevelFingerprint` without a captured reference
  (6.3), which a Tier-B session cannot take. A follow-up for a Tier-A
  session.
- 2026-11-06 — **9g built as 5.29.0 on the published SPDE** (Matthias:
  "Go ahead with 9g"). HB-STAR's own parameterisation of the range and
  sigma fields was not found by search; Lindgren, Rue and Lindstroem
  (2011) publish the equations HB-STAR's prior rests on, with log kappa
  and log tau as fields (the R-INLA form). So 6.3's rule - no equations,
  no row - did not stop it: the equations are published, only HB-STAR's
  choice of fields is not, and that choice is left to the caller.
- 2026-11-06 — **Galerkin in SH, not finite elements.** The toolbox's
  basis is band-limited SH, so the SPDE is discretised there: Gram
  matrices of kappa^2 and 1/tau on an over-sampled grid, degrees 0..Lmax
  solved, the index' degrees taken as the sub-matrix. Exact for constant
  fields; for varying ones the multiplications are truncated at the band
  limit. Five (Lmax+1)^2 matrices: 0.55 GB at Lmax 60, 3.5 GB at 96.
- 2026-11-06 — **A prior replaces Q, it does not replace the dynamics.**
  `ProcessCov` sets Q0 = Proj C Proj' and QScale / QBlocks /
  EstimateQScale scale it, so 8i's scales estimate the prior's overall
  sigma from the innovations; Phi stays the model series'. `StartCov` is
  separate because a prior for the start and one for the noise are
  different statements.
- 2026-11-06 — **CLAIM 4's bounds were set after an exploratory run**
  (0.2 / 0.7 percent measured, 1 / 2 percent asserted), and the closed
  loop (CLAIM 6) runs in the oracle only: the MATLAB tests pin the
  covariance and the chain's identities. The gain measured is honesty
  (z-rms 1.00 against 1.14) more than error (0.94).
- 2026-11-06 — **8j measured, as 5.28.1** (lgdToolbox R-049, Matthias on
  its D138: "Go ahead with all three of them"; (c) is this row). No
  function changed: the chain already had what the row needed (mascon
  basis 9c, LGD records 8h, Background 8e, EstimateQScale 8i). lgdToolbox
  decided in the same release that it hands over records, not a Route C
  state (its D141).
- 2026-11-06 — **CLAIM 2 refuted, recorded, not moved.** Written before
  the run as "the right model is calibrated"; it gave basin z-rms 1.80.
  An exploratory run (8 seeds) placed the cause in the global broad
  field, which the regional basis represents only partly; the amendment
  (claims 7-10, written before their run) adds the 8e background at 80%.
  The refuted claim stays in the oracle and fails if it ever holds.
- 2026-11-06 — **The MATLAB test's E first ran on model A's series**, a
  test bug (the oracle's E is C with EstimateQScale); its alpha came out
  0.24 and the alpha check failed. Fixed to C; alpha median 2.42 (oracle
  2.08). Recorded because the first red was the test's, not the chain's.
- 2026-10-29 — **9f built as pseudo-observations, 5.28.0** (Matthias:
  "Go ahead with 9f"; asked how, given no public SLR normal equations:
  "Also include degree 1"). `shLowLevel.neqAddCoefficients` adds a
  coefficient's value and sigma to N and b - the stacked least-squares
  row - and extends the index to degree 1 when the values need it. The
  desk check found no public SLR gravity NEQs: ILRS weekly SINEX are
  station coordinates and EOP; AIUB and CNES give theirs to COST-G.
- 2026-10-29 — **Degree 1 from TN-13 is substitution, read and proven,
  not chosen.** A GRACE normal equation holds nothing of degree 1, so
  the padded block is uncoupled: its estimate is the observed value and
  no other coefficient moves (oracle CLAIM 3, exact). The double count
  of GRACE that TN-13 would bring to a joint estimate cannot happen, and
  nothing is gained over substitution either. Joint degree 1 needs a
  normal equation that observes it.
- 2026-10-29 — **The gain claim moved from a Monte Carlo to the exact
  covariance, after it failed.** Written first as "the 40-seed RMS ratio
  of the other zonals, joint over substitution, below 1", it came out
  1.005 at a C20 correlation of 0.12, where the expected gain is about
  rho^2 in variance and 40 seeds cannot resolve it. The exact ratio is
  0.993 there and 0.749 at rho 0.77; the Monte Carlo is kept as its
  check (0.793 against 0.749). Recorded because a claim moved after a
  run looks like one bent to fit; the design was not changed.
- 2026-10-27 — **9e checked from the desk, as 5.27.4; nothing built**
  (Matthias: "Go ahead with 9e"). Found by web search, no file opened:
  GFZ's monthly RL06 (GRACE) and RL06.x (GRACE-FO) normal equations in
  SINEX to d/o 96 at ISDC since 2020 (RL06.3 release notes:
  `isdc-data.gfz.de/grace-fo/Level-2/GFZ/RL06.3_NEQs_SINEX/`, files
  `GSM-2_..._GRFO_GFZOP_BB01_0603.snx`); a Zenodo dataset (record
  22122647, PyHawk) with monthly reduced NEQs in SINEX, degrees 2-60,
  2002-04 to 2026-06; CNES/GRGS and AIUB, both COST-G analysis centres,
  provide unconstrained monthly NEQs to COST-G, with no public download
  found for either. COST-G's own NEQ-level work (EGU26) uses AIUB, GFZ
  and TUG NEQs. Nothing was built because no second centre's file was
  read: `readSINEX` says "verify once against your provider's file", and
  this sandbox reaches neither data host, nor does A8 reach
  `isdc-data.gfz.de` or `isdcftp.gfz.de` (`probe-8f`, 2026-10-24,
  tcp443 = False; `ftp.tugraz.at` and `isdc.gfz.de` do answer).
- 2026-10-27 — **What a combination would meet first, read from the
  code.** `neqCombine` requires every contribution on the SAME
  `shIndex` and the SAME background models, and says no algebra will
  warn if they are not. GFZ's d/o 96 matches ITSG's degree-96 product in
  index; their backgrounds are not known to agree and were not checked.
  The PyHawk NEQs stop at degree 60, so combining them with a degree-96
  one needs the higher degrees reduced out (a Schur complement, as
  `neqClimatology` does internally), which no public function does for a
  SINEX NEQ today - the one build candidate, and only once a file is
  read. A 2023 GJI paper notes that most providers' NEQ stochastic models
  are unrealistic and need empirical scaling, which is what
  `neqCombine`'s VCE estimates.
- 2026-10-26 — **The DRIVEN tests ported onto 5.27.2 as 5.27.3; the
  history rewrite skipped** (Matthias: "Go ahead with 1 and 2, skip the
  rewrite"). The sixteen tests written as 5.24.2 on the rewritten
  history were re-applied to `main`; the WP9 releases between had not
  touched a guard they drive (`kalmanChain`'s new guards sit behind
  `SecondSeries`, which none of them passes). The branch was reset to
  `main`. The 112 guide PDFs stay in `.git`; the rewrite script was not
  committed, and the 5.24.2 commit that holds it (`50cf4dc`) is the
  record if the question returns.
- 2026-10-24 — **9d's answer: memory does not stop 8f on A8.** Measured
  on A8, one month at a time: 0.21 GB peak at nmax 60, 1.32 GB at nmax
  96 (two P x P; the predicted third is a temporary between samples),
  2.2 s per month at nmax 96, against 27.8 GB physical and a 21.2 GB
  largest array. What still blocks 8f is the DATA - ESA ESM output and
  the ITSG-Grace2018 monthly covariances - not the machine; whether A8
  may fetch or hold them is Matthias's call. And the synthetic loop is
  not honest yet (sigma ratio 11.7 / 5.6): without a background the
  outside signal enters the basis. 8f must run with 8e's
  remove-compute-restore, and the opt-in test can grow a background
  before it does.
- 2026-10-24 — **9d is an opt-in test** (Matthias: "Make it opt-in", on
  the choice between that and a one-off workflow). It is filtered in every
  ordinary run and switched on by `SHX_CLOSEDLOOP_NMAX`, the preference
  `ClosedLoopNmax`, or on CI by a manual run's `closed_loop_nmax` input -
  so the suite carries the instrument and A8 runs it only when asked.
- 2026-10-24 — **9d measures the data flow 8g would use, not a covariance
  stack.** One SH normal matrix per month is built, used and released
  (`regionalNEQ(B, "neq")` keeps only K x K), so the predicted peak is
  three P x P matrices - 0.31 GB at nmax 60, 1.98 GB at nmax 96
  (`tools/dev/closed_loop_budget.py`). Whether 8f fits A8 is then a
  question of one month at a time, which the 2026-10-21 postponement did
  not separate from holding the covariances of every month. The data are
  synthetic (no ESA ESM, no ITSG covariances here); the honesty statistic
  is logged, not asserted - no oracle has measured it at this size.
- 2026-10-24 — **The README is a release, 5.27.1** (Matthias: "Where is
  the pdf? It is not part of the repo. Also the readme of the repo is
  outdated"). The PDF question was the README's fault as much as anyone's:
  it said "attached to every release rather than committed" once, at the
  end of a paragraph. It now says so first, with the `releases/latest`
  link. The README's quick-start fence is contract-checked by
  `doc_sync_audit` (a misspelled option fails it), so the two variables
  it used undefined (`kn`, `B`) were invisible to the gate - it checks
  calls, not that their arguments exist. Recorded, not gated.
- 2026-10-24 — **#138-#140 merged in order** by Matthias; each release
  carries the guide PDF (`release.yml`, confirmed on v5.25.0, v5.26.0,
  v5.27.0).
- 2026-10-23 — **9c shipped as 5.27.0**: `Type = "mascon"` in
  `regionalBasis`, an rbf with the cap kernel, so every downstream
  function (8b-8i) takes it unchanged. The coefficients are the caps' EWH
  [m], which needs the EWH kernel and so `kn` - required, as everywhere
  else Love numbers enter; degrees below the index's first are zeroed
  before `kernelFactors` sees them, so a CM-frame k_1 = -1 is usable.
- 2026-10-23 — **The default cap radius is equal-area** (cos psi0 = 1 -
  2/N over the GLOBAL grid), one rule tied to the rbf level rule, rather
  than a fixed 3 deg of the JPL product. At nmax 60 it gives 201.7 km
  caps whose band-limited centre value is 0.73: smaller than nmax
  resolves. Stated in the help with the closed form 1 - (P_L + P_L+1)/2,
  not hidden by a coarser default; `Level` and `CapRadiusKm` change it.
- 2026-10-23 — **CLAIM 0's first bound was the quadrature's error, not
  the formula's.** Against Gauss-Legendre quadrature the closed form
  missed 1e-12 by 2.9x; 40-digit mpmath values put the closed form at
  4.3e-17 and the quadrature at 2.8e-13 (1200 terms times (2n+1)/2).
  The reference became mpmath; the quadrature stays as a second route
  with its own bound.
- 2026-10-23 — **What a coefficient means for a smooth load is measured,
  not promised**: a uniform 1 m layer projects to interior caps of median
  1.02 m, 0.53 to 1.20 (nmax 30, level 6). The test asserts the median
  within 0.1 of 1, the oracle's bound set before it ran.
- 2026-10-23 — **9b shipped as 5.26.0**: `shLowLevel.neqClimatology`,
  without a class route (it reads normal equations; an exception in
  `class_surface_audit`, like `kalmanChain`'s neq mode).
- 2026-10-23 — **9b's first closed loop showed no gain, and that was the
  finding.** With a noise covariance of the same shape every month the
  normal-equation trend equals a per-coefficient weighted fit (ratio
  1.000): GLS with identical regressors and a time-invariant correlation
  reduces to it. The gain appears only when the stripe pattern changes
  between months (0.44 of the equal-weight error at the strength
  measured). The claim names that condition, the help states it, and the
  real-data size of the effect is debt for the acceptance machine.
- 2026-10-23 — **The honesty claim is made on the pooled ratio.** It was
  first written per seed (0.8-1.25) and one seed gave 0.75: a seed's
  ratio is an RMS over trends correlated within each stripe block, with
  few effective degrees of freedom. Pooled over the seeds it is 0.98;
  the per-seed range is printed beside it.
- 2026-10-23 — **The MATLAB closed loop moved from nmax 5 to 8, not its
  bound.** At nmax 5 the stripe blocks hold at most three coefficients
  and the worst of 20 seeds was 0.977; at nmax 8 it is 0.583, and the
  test keeps the bound 0.8 written before either run.
- 2026-10-23 — **The solve's memory is three (6P x 6P) matrices** (the
  normal matrix, its factor, the factor's inverse for the sigmas), and
  `MaxMemGB` (8) refuses beyond them: nmax 40 fits, nmax 60 needs 12 GB.
- 2026-10-23 — **WP9 approved, in the proposed order** (Matthias: "Go
  ahead", on a ranked list of further improvements asked for the day
  before: "Find other ways to make use of existing GRACE like
  observations for better gravity field estimates"). 9a shipped as
  5.25.0. Row 9e was rewritten on recording: `neqCombine` already
  combines centres on the NEQ level, so that row is a data question.
- 2026-10-23 — **9a is an option on the Kalman chain, not a second
  `bridgeGaps` method.** The second series is a general observation
  group (HLSST, Swarm, any noisier series of the field); bridging is one
  use. `bridgeGaps` stays as it is: it needs no process model and no
  covariance memory, which the chain does.
- 2026-10-23 — **The scale is calibrated with an errors-in-variables
  correction.** Regressing B on the noisy primary underestimates s_n
  where the primary is noisy (0.41 of the truth at degree 8 in CLAIM 2);
  subtracting the primary's noise variances from the denominator makes
  the estimate consistent. `bridgeGaps` regresses the other way, for a
  prediction, and keeps its own rule.
- 2026-10-23 — **The second series' noise is never better than the
  primary's**: sigma_n is floored at s_n^2 times the primary's mean
  variance. Without the floor a degree where the two agree to within the
  primary's noise would give the second series a near-zero sigma and an
  unbounded weight.
- 2026-10-23 — **Measured on synthetic data only.** No HLSST or COST-G
  series is reachable from this session; the real-data comparison with
  `bridgeGaps` (the 0.38 of testBridgeGapsAgainstGRACE) is debt for the
  acceptance machine, and no number for it is written anywhere.
- 2026-10-23 — **The closed-loop test asserts 0.9, the oracle 0.8.** The
  0.8 was set before the oracle ran and holds over its 40 seeds (worst
  0.794); the MATLAB fixture is not one of them, so the test asserts a
  bound above the oracle's worst rather than at it. Recorded because a
  bound moved after a measurement looks like one bent to fit.
- 2026-10-22 — **Five refinements, one PATCH, 5.24.1** (Matthias: "Go
  ahead with 1, 5 and 2", "3: go for (a)", "4: go ahead", on a list of
  six that ranked them). 1: `obpChain:emptyRefPeriod`, the third raise
  that threw on a non-scalar format argument. 5: `upload-artifact` on
  Node 24. 2: the DRIVEN rule, R8, and the first 56 identifiers driven.
  3(a): the guide is built by CI and attached to releases. 4: this
  file split, its history into `tools/dev/RECORD.md`. Item 6 (a Tier-A
  checklist script) was offered and not taken up.
- 2026-10-22 — **DRIVEN measures naming, and says so.** 395 raised
  identifiers, 164 named by no test, 108 after the first batch. A name
  in a `verifyError` proves the test asks; only MATLAB proves the call
  reaches the guard (the PINS limit). The backlog may only shrink, and
  a new raise must arrive with its test - there is no third list.
- 2026-10-22 — **R8 reads declarations, not values.** It flags `opts.X`
  or an input declared non-scalar, and a bare `size(x)`; a vector held
  in a local variable is not seen. It fires on all three historical
  defects and on nothing in the tree; `size(x, dim)` is a scalar and
  was the one false positive the probe showed.
- 2026-10-22 — **The guide's history stays in `.git`.** Removing the
  file stops the growth (about 3 MB per bump); the 43.5 MB already
  committed remain until the history is rewritten, which would change
  every commit SHA on `main` and need a force-push. That is a call for
  Matthias, not a ride-along. The gates job builds the guide in a venv
  from `tools/dev/guide-requirements.txt` (ubuntu-latest refuses a
  system-wide pip), and `release.yml` attaches it only when the release
  lacks it, so the asset is always the tagged commit's.
- 2026-10-22 — **The split moved text, it did not rewrite it.** Every
  non-blank line of the old file is in the new one or in the record
  (checked by script; the one exception is the 5.24.0 board row, which
  gained its merge date). 6.3's rules are new one-line summaries; their
  stories are the old bullets, verbatim, in the record.
- 2026-10-22 — **The class-surface backlog is empty, as 5.24.0**
  (Matthias: "Go ahead with the class-surface backlog"). Thirteen lanes:
  seven got nine thin delegates, pinned bitwise in `testContract`; six
  became EXCEPTIONS with their reason in the gate. A new lane now goes
  into a class or into EXCEPTIONS; there is no third list to park it in.
- 2026-10-22 — **A lane is routed when a class object is its natural
  input, and not when it takes a grid.** `eofSeparate`, `gridScaling`,
  `hydroExtremeIndex` and `oceanRMS` read grids or pixel stacks; a method
  would run `toGrid` first and carry two option sets - the
  `writeGrid` reasoning of WP7. `resolutionMap` reads a filter operator,
  `seaLevelFingerprint` a load region; neither reads a field.
- 2026-10-22 — **Where a route fills an argument from the object, it is
  the one the class already owns.** The kernels take `shIndex(nmax)`,
  the index `basinAverage` refuses any other kernel in, and no `Nmin`
  option for that reason; `buildCondFun` takes `shIndex(nmax)` with the
  series' GM and R (the `errorMap` precedent - field constants), while
  the kernels' R stays the lane's (the `regionalBasis` precedent - a
  buffer radius). `g.designFilter` passes NaN for absent sigmas, so the
  lane's own `badSigma` refuses them rather than a new identifier.
- 2026-10-22 — **`designFilter`'s NaN guard fixed in the same release.**
  `any(sigma <= 0)` let NaN through and built a NaN block silently; the
  route made it reachable from the most natural input there is, a field
  after `applyDDK`, whose sigmas are NaN. Refused as `badSigma`.
- 2026-10-22 — **The review closed in four releases, 5.23.1 to 5.23.4**
  (Matthias: "Review the current status of the repo ... Review the
  documentation and help text of each function if it is in sync with
  the code", then "Go ahead" for each step). The order was code defects
  first, then the injector, then the help, then the code defects the
  help review recorded - so no help text was ever written to describe a
  bug that the same release fixed.
- 2026-10-22 — **Help follows code; a code defect is listed, not
  described away.** In 5.23.3 every help correction took the code as
  the authority, and where the code looked wrong the help was made to
  say what the code did and the defect went into the CHANGELOG. 5.23.4
  then fixed those defects with a test each, and updated the same help
  rows again. The alternative - writing the intended behaviour into the
  help - would have left help promising what the code did not do, which
  is the defect the review existed to remove.
- 2026-10-22 — **Comment-only releases are checked on the diff, not
  trusted.** 5.23.2 and 5.23.3 were edited partly by parallel agents; a
  filter of the diff for changed lines not starting with `%` came back
  empty before each commit. That is the proof a "documentation only"
  release needs; a reviewer's statement is not.
- 2026-10-22 — **Three calls left to Matthias and merged as proposed**:
  `hydroExtremeIndex`'s `category` is double (NaN where Z is) instead of
  `int8`; `fetchITSG(Catalog = ...)` skips a daily row with a warning
  rather than fetching tens of GB; `combineCenters` labels mixed product
  types "unknown". Each was named in its PR as a decision to confirm or
  overrule.
- 2026-10-22 — **Five items stay open on purpose (A42)**: each needs data
  or a run this session did not have, and a fix built from a guess is
  6.3's confident nonsense.
- 2026-11-09 — **An install leaves `git status` empty, as 6.0.1**
  (Matthias: "This shall not generate uncommitted changes."). Everything
  an install or a test run writes into the toolbox is ignored:
  `tests/test_data/`, `tests/runAllTests_results.txt`,
  `html/helpsearch-v*/`, `html/custom_toolbox.json` (the last two
  written by `builddocsearchdb`, measured on R2026a). The fixtures stay in `tests/test_data`
  (Matthias' earlier decision); only git stops reporting them. The
  `head12.snx` negation is dropped, not honoured: v3.26.3 (`dc01482`)
  removed that file with the other 19 fixtures, so the rule from
  `671d6e8` had described a tracked file that has not existed since.
  Not tracking it again keeps one source for all 20, the tag.
  6.0.2: `doc_sync_audit`'s one-location walk skips what git ignores
  (Matthias: "skip files that git ignores"): the fetched
  `icgem_*_fixture.html` pages were its only findings once the fixtures
  were present. Tracked or unignored pages are still findings.
- 2026-11-09 — **6.0.4: every listed fixture is read by the code** (Matthias,
  "fix all"): `test_static.gfc.gz`, read by nothing, left
  `tests/data/SOURCES.json` (the tag still carries it; 19 of its 20 files
  are listed). `testEveryListedFixtureIsNamedOrCarried` counts `tools/`
  code beside the suites, so `gravis_gis_basins.geojson`
  (`tools/audit/audit_gravis.m`) is named and the test passes without a
  fixture folder instead of filtering. The installer's registry copy
  changes in toolboxInstaller 2.4.0. PATCH: no function changes.
- 2026-11-09 — **6.0.3: the repository owns its fixture list** (Matthias:
  the installer reads the test-data list from the repository, no longer
  from its registry). `tests/data/SOURCES.json`, `{"schema": 1,
  "sources": [...]}`, the registry's `tests.data.sources` copied
  verbatim. Not `tests/test_data/SOURCES.json`: that folder is the
  ignored fixture checkout (6.0.1). Four `testContract` tests hold it to
  the suites in both directions, reading the names from the code. Two
  listed fixtures are named by no suite (`gravis_gis_basins.geojson`,
  `test_static.gfc.gz`); kept, because the list is the registry's
  verbatim - dropping them is Matthias' call (decided 6.0.4: the first is
  read by a tool and stays, the second left the list). PATCH: no function
  changes.

- 2026-12-21 — **Records-only commits skip MATLAB** (no release). CI only, no version change: the pull-request job `local` runs on ci-actions v3.1.0 with `records-only: HANDOVER.md, docs/dev/RECORD.md` and `actions: read` (the owner, 2026-12-19: "Do 1 to 5", item 2; the runner group admits v3.1.0 since 2026-12-21). A commit that changes only these files since MATLAB last ran green on the pull request runs the static script and skips MATLAB; the job still reports. No MATLAB test reads them; CHANGELOG.md is not among them, since `testVersionMetadataIsConsistent` reads it. Piloted in gracefoReading #11: its HANDOVER-only commit ran in 45 s, both MATLAB steps skipped.
- 2027-01-01 — **Unpacked files are deleted, 14.3.1 (PATCH).** "The harddisk was filled which should not happen" (Matthias). `readSINEX` (full mode) and `readTN13` made a folder with `tempname`, unpacked into it and never removed it; every other reader has an `onCleanup`. On matthiaspc 488 folders had stayed, the largest file 1.17 GB. Left as it is: `kalmanFilter(StoreCov="matfile")`, whose file is an output the caller deletes (its help says so).
- 2026-12-30 — **`writeSINEX`, 14.3.0 (MINOR).** Matthias wants the normal matrix and vector of routeB's monthly solutions as SINEX ("Yes to both"). It belongs here because `readSINEX` and the combination of normal equations (`neqCombine`, `kalmanChain`) do; routeB only fills in its solution. The layout is that of the ITSG-Grace normal equations, not one of the free choices SINEX leaves (three elements per line, upper triangle, conventions in FILE/COMMENT), because the reader is verified against it. `readSINEX` still does not return the a priori values and the right-hand side: nothing here uses them.
- 2026-12-24 — **`degreeToRanging`, 14.2.0 (MINOR).** Matthias asked how a degree difference is expressed as range or range-rate. It belongs here because it converts the degree spectra this toolbox defines; lgdToolbox owns the admittance of range acceleration to LGD, orbitintegration the exact partials. The function takes the geometry as positional arguments (no options target). Evidence: mpmath 40 digits 3.4e-13 (degree 180), the addition theorem with `ylm`, and the partials of routeB's equations of 2020-01-05 (r 6873.7 km, 183 km): RMS above 3 cycles per revolution 0.95 of the formula, median over the degrees 10 to 96; below that the orbit's own response is not in the formula, said in the help.
- 2026-12-19 — **14.0.2: the version test reads the tree under test** (Matthias,
  2026-12-19: "Do 1 to 5", item 4 of the suggestions). `testVersionMetadataIsConsistent` took
  the product name and version from `ver('shAnalysis')`, which searches the whole path: on
  the owner's machine it found the installed copy beside a scratch clone and the test was red
  for a reason that was not the tree's (697 of 698 at 14.0.0 and 14.0.1). It now reads the
  two lines `ver` reports (name, `Version <v>`) from the `Contents.m` of the tree under test
  and checks the same three facts (version equal to `shLowLevel.version`, name under 60
  characters, no digits in the name). PATCH; the count unchanged (737 runs, fast 698).
- 2026-12-19 — **14.0.1: the common entry helper with a memo** (Matthias, 2026-12-19: "Yes
  go ahead", to the fast path for options already checked). `+shLowLevel/+internal/optionsEntry.m`
  and `tests/tOptionsConformance.m` are ci-admin's 1.3.0 word for word (ci-admin #69): a call of
  small name-value pairs alone, or of a stamped struct alone, is answered from a memo of the
  struct the engine returned for the same input. PATCH; the count unchanged (737 runs, fast 698).
- 2026-12-19 — **14.0.0: every option through the common options engine** (Matthias,
  2026-12-18: "I want every public function to be switched to the options engine", "one
  scheme for all", "Ok. Let's go for the three waves"; shAnalysis is wave 1). 170 targets
  (99 functions, 71 class methods; `optionSet` lists them), generated by ci-admin
  `options/tools/convertToEngine.py` with the hand decisions in `tools/optionsTypes.json`:
  (a) arrays sized by the data are DATA, not options (series and coefficient stacks,
  covariances, masks, Love numbers kn/hn/ln, epochs, weights per epoch) - an option is a
  choice, and the stamp hashes every option's value; (b) the 29 class methods whose block
  only listed names to hand on (`synthesisPoints`, `kalman`, `regionalBasis`, ...) declare
  them as data too: the function they reach is the one authority for their classes and
  defaults, so no second schema can drift from it; (c) `Filter` takes a string or a W
  struct, `Update` false, true, 0, 1 or "new" as before; (d) three defaults that read a
  positional argument (`synthesisMatrix` NLat/NLon, `tvANSFilter` VCEMinDegree,
  `vceRescale` Nmin) are empty in the schema and derived after the call. The checks that
  read arguments blocks read them through `tools/options_source.py`, which puts the old
  declarations back; its test holds the restored names equal to the engine's for every
  converted function (171 measured equal to 13.0.1's blocks when written). MAJOR: names
  are exact and case-sensitive, and the engine's identifiers replace MATLAB's validators.

### 6.2 Verification board (◑ = one tier only, ☑ = both)
The last releases only; the full board, in version order, is
`tools/dev/RECORD.md` §2.

| WP | Static gates | Tier A (MATLAB) | CI | Merged |
|---|---|---|---|---|
| v5.23.4 (A41: fifteen code defects recorded by A40) | ☑ 17 gates + mlint (21 files) + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**. ☑ **CI self-hosted (A8) at `b8c487b` via PR #134, green — 445 runs, 438 passed, 0 failed, 7 filtered**; the count prediction matched EXACTLY, and all ten new tests and the three extended ones passed on their first run - the `twsChain` one is the first to reach the DDK lookup on A8 | ☑ PR #134 | ☑ 2026-10-22 |
| v5.24.0 (the class-surface backlog: nine routes, six exceptions; `designFilter` NaN, `signalVarianceKaula` badRange) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings; reach 87 -> 94 of 134, backlog 13 -> 0 | ◑ **Tier B locally**. ☑ **CI self-hosted (A8) at `7b0d331` via PR #136, green — 448 runs, 441 passed, 0 failed, 7 filtered**; the count prediction matched EXACTLY, per class as well as in total (Contract 130). One red round first, at `962b4b8`: the new series test drove `signalVarianceKaula`'s range guard, whose `error` call threw `nonScalarInput` on its vector format argument - a lane defect of the A27 shape, fixed | ☑ PR #136 | ☑ 2026-10-22 |
| v5.24.1 (`obpChain:emptyRefPeriod`; DRIVEN + R8 and 56 identifiers driven; the guide built by CI; Node 24 artifact action; this file split) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings; DRIVEN: 231 -> 287 of 395 raised identifiers named by a test, backlog 164 -> 108 | ◑ **Tier B locally**. ☑ **CI self-hosted (A8) at `392d9a6` via PR #137, green — 452 runs, 445 passed, 0 failed, 7 filtered**; the count prediction matched EXACTLY, per class as well as in total (Contract 134), and all five new or extended tests passed on their first run. The gates job built the guide (2.2 MB artifact) and `doc_sync_audit` checked it there; no Node 20 warning | ☑ PR #137 | ☑ 2026-10-22 |
| v5.25.0 (WP9 9a: `SecondSeries` on `kalmanChain` and `ts.kalman`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally** (no bridge). ☑ **CI self-hosted (A8) at `fe9fe24` via PR #138, green — 456 runs, 449 passed, 0 failed, 7 filtered** (the optional real-data fixtures); the count prediction matched EXACTLY, and the four 9a tests passed on their first run - no red round | ☑ PR #138 | ☑ 2026-10-24 |
| v5.27.0 (WP9 9c: `Type = "mascon"` in `regionalBasis`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally** (no bridge). ☑ **CI self-hosted (A8) at `de4e0c4` via PR #140, green — 464 runs, 457 passed, 0 failed, 7 filtered** (the optional real-data fixtures); the count prediction matched EXACTLY, and the four 9c tests passed on their first run - no red round | ☑ PR #140 | ☑ 2026-10-24 |
| v5.27.1 (the README brought up to date; documentation only) | ☑ 17 gates + make_demos + 15 self-test suites, 0 findings; README fence contract-checked, fault-injected | ◑ **Tier B locally**; no MATLAB file changed. ☑ **CI self-hosted (A8) at `4552eab` via PR #141, green — 464 runs, 457 passed, 0 failed, 7 filtered** | ☑ PR #141 | ☑ 2026-10-24 |
| v5.27.2 (WP9 9d: the opt-in full-size closed loop, `closed_loop_budget.py`, the manual-run inputs) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**. ☑ **CI self-hosted (A8) at `953fa26` via PR #142, green — 465 runs, 457 passed, 0 failed, 8 filtered** (prediction exact); ☑ **manual run 40062134202 with `closed_loop_nmax = 60,96`: 465 runs, 458 passed, 7 filtered**, the closed loop 31.7 s - numbers in CHANGELOG 5.27.2 | ☑ PR #142 | ◐ pending |
| v5.27.3 (DRIVEN: 98 identifiers driven, 10 left with reasons; tests only) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings; DRIVEN 301 -> 399 of 409 | ◑ **Tier B locally**; predicted 481 runs (Contract 153). First A8 run at `809a071`: 1 failed - `makeTutorials:noConverter` not raised, the converter wrote through a folder at the `.mlx` target; the check removed and the identifier listed. ☑ **CI self-hosted (A8) at `780e4de` via PR #144, green — 481 runs, 473 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY | ☑ PR #144 | ☑ 2026-10-27 |
| v5.27.4 (WP9 9e: the NEQ sources, a desk check; documentation only) | ☑ 17 gates + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B**; no MATLAB file changed. ☑ **CI self-hosted (A8) at `590b322` via PR #145, green on the third attempt — 481 runs, 473 passed, 0 failed, 8 filtered**; the first two failed three speed budgets (`legendre_n360`/`n720`, `apply_ddk_n300`, 1.4-1.6x) while Windows Update ran on A8, and the post-update run matched the baselines to 2% | ☑ PR #145 | ☑ 2026-10-27 |
| v5.28.0 (WP9 9f: `neqAddCoefficients`, low degrees as pseudo-observations) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 484 runs (Correctness 232, Contract 154). ☑ **CI self-hosted (A8) at `8801b4a` via PR #146, green — 484 runs, 476 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY, and the three new tests passed on their first run | ☑ PR #146 | ☑ 2026-10-29 |
| v5.28.1 (WP8 8j: LGD records in a mascon basis, oracle + two tests) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle (claims 1, 3-10 pass, CLAIM 2 refuted as recorded), 0 findings | ☑ **Tier A on MATTHIASPC** (temp clone, R2026a): the two 8j tests 2 of 2 at `8325964` (77 s; one red round first at `f37a4e7`, the test's own case E on the wrong series). ☑ **CI self-hosted (A8) at `c0d43b9` via PR #147, green — 486 runs, 478 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY; the 8j tests 27 s and 65 s | ☑ PR #147 | ☑ 2026-11-06 |
| v5.29.0 (WP9 9g: `maternCovariance`, `ProcessCov` / `StartCov` on `regionalKalman`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 490 runs (Correctness 237, Contract 155). ☑ **CI self-hosted (A8) at `d1e82e0` via PR #149, green — 490 runs, 482 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY, and the four 9g tests passed on their first run (1.6, 2.6, 0.55 and 0.23 s) | ☑ PR #149 | ☑ 2026-11-06 |
| v5.30.0 (WP9 9h: `regionalBasis(Ocean = ...)`, `out.landMean`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 493 runs (Correctness 239, Contract 156). ☑ **CI self-hosted (A8) at `47dd85e` via PR #150, green — 493 runs, 485 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY, and the three 9h tests passed on their first run (0.07, 0.45 and 0.30 s) | ☑ PR #150 | ☑ 2026-11-06 |
| v5.31.0 (WP9 9i: `backgroundErrorCov`, `AddNoiseCov`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 496 runs (Correctness 241, Contract 157). ☑ **CI self-hosted (A8) at `ab7acec` via PR #151, green — 496 runs, 488 passed, 0 failed, 8 filtered**; the count prediction matched EXACTLY, and the three 9i tests passed on their first run | ☑ PR #151 | ☑ 2026-11-06 |
| v6.0.0 (the data pool: `dataFolder` resolves `<DATAPOOL>/GravityField`, no `<toolbox>/data`; `TN`/`DDK` spelled as written) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ☑ **Tier A on MATTHIASPC** (worktree, copied prefdir): predicted 499 runs (Contract 159), ran 499 in both configurations - owner's preferences and no pool at all. Failures outside the change: `testVersionMetadataIsConsistent` (worktree name) and speed budgets under load (an `origin/main` control failed the same). `testAPIExamplesRun` red with no pool, fixed, then green | ☑ PR #155, green on A8 | ☑ 2026-11-09 |
| v6.0.4 (every listed fixture is read by the code: `test_static.gfc.gz` left the list; the converse test counts `tools/`) | ☑ doc_sync, error_id, help, nv_casing, toolbox_dependency, fixture_tag audits + make_demos --check, 0 findings; apiReference, refpages, demos regenerated | ◑ **Tier A on MATTHIASPC** (worktree): the four fixture-list tests of `testContract` - 3 passed and the folder test filtered without fixtures; with `SHX_TESTDATA_FOLDER` = the main clone's fixtures both folder-dependent tests passed. `testEveryListedFixtureIsNamedOrCarried` now PASSES without a fixture folder (it filtered at 6.0.3). Predicted 503 runs (no test added); the full suite was not run here | ☑ PR #159, green on A8 | ☑ 2026-11-10 |
| v6.0.5 (the 9i review: ten findings - scalar NoiseCov with AddNoiseCov, divisor T, GM/R, NaN and one-to-one epochs in `backgroundErrorCov`, early and shared covariance checks, factor-once noise, no P x P SVD) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the extended oracle, 0 findings | ◑ **Tier B locally**; predicted 505 runs (Correctness 242, Contract 164). ☑ **CI self-hosted (A8) at `5f5525a` via PR #160, green**; the new tests passed on their first run. The totals line was not read (the log download is refused from the sandbox). Before it ran, three CI rounds failed on settings, not code: the runner group did not serve the then-public repository, the actions policy, then a SHA pin to a tag-only commit, reverted | ☑ PR #160 | ☑ 2026-11-15 |
| v6.0.6 (one sea-level equation: private `sleSolve` for `seaLevelFingerprint` and `regionalBasis(Ocean)`, the old loop kept test-local) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**; predicted 506 runs (Correctness 243). ☑ **CI self-hosted (A8) at `bdb3b22` via PR #163, green**; `testSeaLevelFingerprintIsItsCapturedLoop` passed (0.22 s), so `sleSolve` is BITWISE the pre-6.0.6 loop. The totals line was not read | ☑ PR #163 | ☑ 2026-11-15 |
| v6.1.0 (WP9 9j: `seaLevelBudget`, `bprCompare`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 509 runs (Correctness 245, Contract 165). ☑ **CI self-hosted (A8) at `bacf3bd` via PR #164, green**; the two 9j correctness tests passed (0.03, 0.04 s) and the captured-loop test again. The totals line was not read | ☑ PR #164 | ☑ 2026-11-15 |
| v6.1.1 (WP10 step 1: `tools/dev/profileChains.m`, the CI input `profile`; no function change) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**. ☑ **A8, manual run 44210439733 with `profile`**: all six lanes ran (wall: synthesis 0.034 s, analysis 0.320 s, points 0.096 s, leakage 11.9 s, kalman 0.66 s, regional 0.43 s; numbers in CHANGELOG 6.1.2). ☑ **CI self-hosted (A8) via PR #165, green** | ☑ PR #165 | ☑ 2026-11-18 |
| v6.1.2 (WP10 step 3a: `shAnalysisGrid` rings keeps its per-order systems per grid; bitwise) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**; predicted 510 runs (Correctness 246). ☑ **CI self-hosted (A8) at `dc20e13` via PR #166, green - unit suite 481 runs, 473 passed, 0 failed, 8 filtered**; `testShAnalysisGridIsItsCapturedSelf` passed, so the rings path is BITWISE the pre-6.1.2 function. ☑ **A8 profile run 44250712605**: leakage 11.885 -> 3.005 s (3.96x), analysis 0.320 -> 0.050 s (6.4x), the other four lanes unchanged | ☑ PR #166 | ☑ 2026-11-18 |
| v6.2.0 (WP10 step 3b: `leakageCorrect`'s chain as one operator per order; `Algorithm`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally**; predicted 512 runs (Correctness 248). ☑ **CI self-hosted (A8) at `a5e5d7b` via PR #167, green - unit suite 483 runs, 475 passed, 0 failed, 8 filtered**; `testLeakageCorrectChainIsItsCapturedSelf` (BITWISE) and `testLeakageCorrectOperatorIsTheChain` passed. ☑ **A8 profile run 44297731475**: leakage 3.005 -> 0.263 s (11.4x over 6.1.2, 45x over 6.1.1) | ☑ PR #167 | ☑ 2026-11-18 |
| v6.3.0 (WP9 9e: `readSINEX` GM/R/tide, `neqConvert`, `kalmanChain` `Conventions`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings; the oracle's optional real-file check run on GFZ and ITSG 2019-04 | ◑ **Tier B locally**; predicted 516 runs (Correctness 251, Contract 166). First A8 run at `edd7141`: 2 errored - the test helper grew its header lines as a row and joined them as a column (`MATLAB:catenate:dimensionMismatch`), before any check ran; fixed in the helper. ☑ **CI self-hosted (A8) at `2f94cc5` via PR #170, green - unit suite 487 runs, 479 passed, 0 failed, 8 filtered**; all four new tests passed | ☑ PR #170 | ☑ 2026-11-19 |
| v6.4.0 (`standardChain` Reference: the anomaly month - static) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**; predicted 518 runs (Contract 168). ☑ **Tier A on MATTHIASPC** (clone of the branch, the main clone's fixtures): the six `testStandardChain*` tests 6 / 6 at `83d5c64`; the first run at `bc6d61c` failed the path case - a written .gfc keeps the ICGEM writer's digits, so the oracle became the field read back. ☑ **CI self-hosted (A8) at `83d5c64` via PR #173, green - 0 failed, 8 filtered** (the optional real-data fixtures) | ☑ PR #173 | ☑ 2026-11-26 |
| v6.5.0 (`TideSystem` on `ts.write` and `g.write`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites, 0 findings | ◑ **Tier B locally**; predicted 519 runs (Contract 169). ☑ **CI self-hosted (A8) at `9977e84` via PR #174, green - unit suite 490 runs, 482 passed, 0 failed, 8 filtered** (the optional real-data fixtures); `testWriteStatesTheTideSystem` passed. Used since in the Route B guide's step 3 (`ts.write(..., TideSystem = ...)`): on MATTHIASPC its file holds the same coefficients and `zero_tide` as the `writeGFC` file it replaced | ☑ PR #174 | ☑ 2026-11-27 |
| v6.6.0 (`shLowLevel.dataLocation`: the five data locations default below DataFolder; `summary.locations`) | ☑ 16 gates + mlint (7 files) + make_demos + 15 self-test suites, 0 findings | ◑ **Tier A on MATTHIASPC** (worktree, copied prefdir, no DATAPOOL, the owner's preferences): predicted 520 runs (Contract 170), ran 520 - 518 passed, 1 filtered (`testRegionalClosedLoopAtFullSize`), 1 failed outside the change: `testVersionMetadataIsConsistent` (`ver` finds the main clone, 6.5.0 - the worktree name, as at v6.0.0). All five locations resolved from the stored preferences here, so the defaults ran only in the new test. First CI run at `b8f2608`: `local / MATLAB local` errored `testGravisChainsRealData` - its pool has `series/itsg/monthly` (ITSG files), which the default enabled, while twsChain reads COST-G `GSM-2_*`; a default without that series now filters (reproduced here with no preferences) | ◐ PR #176 | ◐ pending |
| v9.0.0 (the one-release fallbacks end: `READING_DATA_POOL`, `shAnalysis/dataFolder`, `dataFolder(PATH)`, `DataFolder`/`MovePool`/`Permanent`; ci-actions v1.6.0; `tools/ci` retired) | ☑ 17 gates + mlint (9 files) + make_demos + 15 self-test suites, 0 findings; count 489 / 503 as predicted | ◑ **Tier A on MATTHIASPC** (worktree `shAnalysis-cleanup`): fast tier predicted 464, ran 464 in 183.8 s - 463 passed, 1 failed: `testVersionMetadataIsConsistent`, whose `ver()` read the main checkout `shAnalysis` (8.0.0) on the saved path because the worktree folder has another name; with it off the session path the file checks pass and `ver()` filters - CI, in a folder named shAnalysis, checks it | ◐ pending | ◐ pending |
| v8.0.0 (the user provides the data: the 12 download functions deleted, `shLowLevel.dataCatalogue`, committed excerpts 1.02 MB, three test tiers, `network_call_audit`) | ☑ 17 gates + mlint (30 files) + make_demos + 15 self-test suites, 0 findings; the two new MATLAB checks and the new gate fault-injected both ways | ◑ **Tier A on MATTHIASPC** (worktree, the owner's preferences): fast tier predicted 464 runs, ran 464 in 81.5 s wall - 463 passed, 1 failed: `testVersionMetadataIsConsistent`, on the stale CHANGELOG head and API reference of that moment, fixed after; the realdata tests run against `E:\DATAPOOL` passed (the SINEX one 341 s) | ◐ pending | ◐ pending |
| v9.1.0 (`shLowLevel.downloadData`: ITSG, ICGEM series, TN, DDK, GAX into the pool; the v7.0.0 fetchers as private lanes; LANE rule, private-reach rule) | ☑ 16 gates + mlint (23 files) + make_demos + 15 self-test suites, 0 findings; both new gate rules fault-injected both ways | ◑ **Tier B** (no MATLAB here); predicted 510 runs (Contract 168, Robustness 61), fast tier 471. The seven new tests have not run | ◐ pending | ◐ pending |
| v9.2.0 (`downloadData`: "gravis", "loveNumbers", "mascon" (CSR), "all"; `httpFetch` Stream) | ☑ 18 gates + mlint (11 files) + make_demos + 15 self-test suites, 0 findings; guide built, stamp checked; the GravIS patterns checked against the live ISDC listings | ◑ **Tier B locally** (no MATLAB here); predicted **514 runs** (Robustness 65), fast tier 475. CI pending | ◐ pending | ◐ pending |
| v9.3.1 (DATA_POOL.md sections 3-4 amended: ACX2 sets, gracefoReading's download functions; doc only) | ☑ 18 gates + mlint (1 file) + make_demos + 15 self-test suites, 0 findings; guide built, stamp checked | ◑ **Tier B** (no MATLAB in the session); predicted 515 runs, unchanged; CI pending | ◐ pending | ◐ pending |
| v9.3.2 (WP16: ten tests and eight tightened tolerances from the numerics review; tests only) | ☑ 18 gates + mlint (1 file) + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 486, ran 486 - 486 passed, 0 failed; 19 of 19 injected faults detected (0 before) | ☑ A8 run 47320420421 on `19730c2a`: 486 tests (fast tier), all passed; gates green | ☑ #187 → `a515d99f`, released |
| v10.0.0 (WP17: Clenshaw at nmax 2190, pole-tide S21 per IERS eq. 6.24, tide-system refusals + `shSeries.tideSystem`, mcPropagate moments about fun(G); MAJOR) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 491, ran 491 - 491 passed, 0 failed; the four Critical probes pass | ☑ A8 run 47321512528 on `ebcc2de6`: 491 tests (fast tier), all passed; gates green | ☑ #188 → `831fc5c7`, released |
| v10.1.0 (WP18: AR(1) sandwich covariance, dof of zero weights, combineCenters single-centre months, exact chi2Quantile, series sigma rules and epoch order, VAR(p) stationary start, area-normalised degree-1 sigmas; MINOR) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 502, ran 502 - 502 passed, 0 failed; kalmanChain/regionalKalman isequal to 10.0.0 | ☑ A8 run 47332382666 on `96195a1a`: 502 tests (fast tier), all passed; gates green | ☑ #189 → `559cc9e1`, released |
| v10.1.1 (WP19: ICGEM layouts from `errors`, norm refusal, exact hhmm dates, calendar months and boundary refusal in hydroExtremeIndex, MJD epochs, 4-digit SINEX years, lossless writeGFC, shEvalGFCT 52x bit-identical; PATCH as ruled) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 513, ran 513 - 513 passed, 0 failed; 433 of 434 pool files read bitwise (EIGEN-GRACE02S is the real N-007 case) | ☑ A8 run 47334237693 on `ed0d3744` (`d20e1209` + main merged in on GitHub)`: 513 tests (fast tier), all passed; gates green | ☑ #190 → `12e2486e`, released |
| v10.1.2 (WP20: the NaN rule, input validation, GM/R check on minus and 1e-12 tolerance, restore/removeGIA convert to the series' GM/R as ruled, DDK zeroes above its nmax; PATCH) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 536, ran 536 - 536 passed, 0 failed; 34 outputs of 21 changed functions isequaln to 10.1.1 on valid input; CSR GSM + own GAD restore runs (realdata test) | ☑ A8 run 47339361153 on `2e3dabf8`: 536 tests (fast tier), all passed; gates green | ☑ #191 → `14bc9b02`, released |
| v10.2.0 (WP21: residRMS over every order, legendreALF claim measured, NoiseSigma, per-coefficient Kaula fit, slepianBasis error stated, mass on the EWH radius, Low N items; MINOR) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 547, ran 547 - 547 passed, 0 failed | ☑ A8 run 47341921552 on `456fe06c`: 547 tests (fast tier), all passed; gates green | ☑ #192 → `ddd2984f`, released |
| v10.3.0 (WP22: gridScaling/leakageDataDriven through the once-built operator, tvANS batched per block, Morozov iterate, direct deviation for W structs, oceanRMS/bprCompare on evalMask's R; MINOR) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed; `Algorithm = "chain"` isequaln to 10.2.0 | ☑ A8 run 47347438142 on `792bcb00`: 553 tests (fast tier), all passed; gates green | ☑ #193 → `31bf9ce4`, released |
| v10.4.0 (dLOD on the IERS nominal day L0 = 86400 s, `DayLength`, `Omega` deprecated; Q1 and Q5 answered; MINOR) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked; validate_excitation CLAIMs 0-5 OK | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed | ☑ A8 run 47351868727 on `e6d4c1c3`: 553 tests (fast tier), all passed; gates green | ☑ #195 → `dc4ebb85`, released |
| v10.4.1 (WP23: the 26 High help findings of the readability review, A-014, setup's DataPool probe; PATCH) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed | ☑ A8 run 47374364807 on `46f663de`: 553 tests (fast tier), all passed; gates green | ☑ #197 → `f3172be6`, released |
| v10.4.2 (WP24: the incomplete help of the readability review - Inputs, units, epochs, options, labels, references, examples; message strings only; PATCH) | ☑ 18 gates + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built, stamp checked | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed | ☑ A8 run 47426266583 on `d4947866`: 553 tests (fast tier), all passed; gates green | ☑ #198 → `c95e9784`, released |
| v10.4.3 (WP25: internal renames of the readability review - positional argument names, locals, private option names, webFetch declared options; bit-identical; PATCH) | ☑ 15 CI gates + api_audit + mlint + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed | ☑ A8 run 47439721275 on `5801630d`: 553 tests (fast tier), all passed; gates green | ☑ #199 → `c03a4a33`, released |
| v10.4.4 (WP26: shared helpers and splits of the readability review - 11 private helpers for the copied blocks, the McCabe > 15 splits C-001 ... C-015, C-020's explicit sigma rows; bit-identical; PATCH) | ☑ 15 CI gates + api_audit + mlint (65 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone; guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 553, ran 553 - 553 passed, 0 failed; before/after probe of 1141 calls on the changed functions (outputs, warnings, error ids and messages) isequaln to `c4ee46ba` | ☑ A8 run 47493921950 on `6a4e7648`: 553 tests (fast tier), all passed; gates green | ☑ #200 → `a646abd3`, released |
| v10.5.0 (WP27: one name per quantity, A-001 … A-012 - deprecated aliases for the renamed options, new output fields beside the old, 23 testWP27* tests; MINOR) | ☑ 15 CI gates + api_audit + mlint (45 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone (tripwires bumped: 617 runs, 48 class methods); guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 576 (553 + 23), ran 576 - 576 passed, 0 failed; no deprecatedName warning outside testWP27*; default-option outputs isequaln to the pre-WP27 tree (17 + 31 probe calls) | ☑ A8 run 47500473439 on `610a9420`: 576 tests (fast tier), all passed; gates green | ☑ #201 → `b2dfdf4a`, released |
| v10.6.0 (WP28: interface consistency, the Medium interface items - renames with deprecated aliases, GravisFolder=/GM/R/Ax options, declared and forwarded options, validation of already-wrong calls, documented ids; D-002/003/007/009 help-only until 11.0.0; MINOR) | ☑ 15 CI gates + api_audit + mlint (57 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone (tripwires: 646 runs, 51 class methods); guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 605 (576 + 29), ran 605 - 605 passed, 0 failed; no deprecation warning outside testWP28*; default-option outputs isequaln to the pre-WP28 tree in every lane's probe | ☑ A8 run 47505986355 on `0d59ff72`: 605 tests (fast tier), all passed; gates green | ☑ #202 → `ac06f50c`, released |
| v10.6.1 (the review's open items: kalmanChain Smoother=false + StoreCov="full" reads diag(Pf); Kvas' psi0 = 1100 km / ln 2 and the thesis title; readSHM Nmax []; PATCH) | ☑ 15 CI gates + api_audit + mlint (9 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone (tripwire 647 runs); guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 606 (605 + 1), ran 606 - 606 passed, 0 failed; the new test fails on 10.6.0 (fault-injected) | ☑ A8 run 47507288029 on `000806a2`: 606 tests (fast tier), all passed; gates green | ☑ #203 → `1bd50acc`, released |
| v10.7.0 (C-018 one N/b reader, C-019 one fetch-verify-swap, C-021 one day-of-year convention, as ruled 2026-12-05; MINOR) | ☑ 15 CI gates + api_audit + mlint (23 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone (tripwire 659 runs); guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 618 (606 + 12), ran 618 - 618 passed, 0 failed, 6 warnings as before; the 12 testU107* fail on 10.6.1; base-vs-new probes move only what the rulings name (C-021: bounds by half a day, mid-epochs by rounding, +-59 s across leap/common year ends) | ☑ A8 run 47511812760 on `6025b78b`: 618 tests (fast tier), all passed; gates green | ☑ #204 → `8c833f71`, released |
| v11.0.0 (the deprecated names of 10.4.0-10.6.0 removed, removedName guards for the prefix names, D-002/D-003/D-007/D-009, migration table in CHANGELOG; MAJOR) | ☑ 15 CI gates + api_audit + mlint (46 files) + make_demos + 15 self-test suites, 0 findings, on a clean clone (tripwires 674 runs, 42 class methods); guide built | ◑ **Tier A on MATTHIASPC**: fast tier predicted 633 (618 + 15), ran 633 - 633 passed, 0 failed, 6 warnings as before; with the current names every lane's probe is isequaln to 10.7.0 | ☑ A8 run 47518394276 on `08519e9e`: 633 tests (fast tier), all passed; gates green | ☑ #205 → `36854484`, released |
| v11.0.1 (DATA_POOL.md section 4 amended: gracefoReading.downloadItsg, O-76; doc only) | ☑ gates as listed in §3.4 + make_demos + self-test suites, 0 findings (PR body) | ◑ **Tier B** for the toolbox (no MATLAB file changed but `Contents.m`'s version line); count unchanged | ◐ pending | ◐ pending |
| v12.0.0 (the ITSG folders laid out like the server; `SeriesFolder` a folder list; `fromFolder`/`seriesFiles`/`standardChain` take a list, the first folder wins an epoch; MAJOR) | ☑ 16 gates + mlint (17 files) + make_demos + 15 self-test suites, 0 findings; guide built, stamp checked | ◑ **Tier B** (no MATLAB in the session); predicted 676 runs (Contract 267, Robustness 70), fast tier 635. ☑ **A8 at `d97fd0a`: 635 tests (fast tier), all passed** after one red round (`dir()` takes no `[56]`, fixed in the test) | ☑ PR #210 | ☑ #210 → `d0d41ff`, released |
| v12.1.0 (`downloadData("itsg", ..., Product = ...)`: SINEX and background by listing, several products, "all"; MINOR) | ☑ gates of §3.4 + mlint + make_demos + self-test suites, 0 findings (see PR) | ◑ **Tier B** (no MATLAB in the session); predicted 677 runs (Robustness 71), fast tier 636. ☑ A8 green on PR #211; the SINEX lane then failed on the real server (12.1.1) | ☑ PR #211 | ☑ #211 → `dc50f21`, released |
| v12.1.1 (the ITSG SINEX folder per degree, `normals_SINEX/monthly_n<96\|120>`, read from the server's listing; `Nmax = 60` with "sinex" refused; PATCH) | ☑ gates of §3.4 + mlint + make_demos + self-test suites, 0 findings (see PR) | ◑ **Tier B** (no MATLAB in the session); no test method added: 677 runs, fast tier 636. ☑ A8 at `15953e4`: 636 tests (fast tier), all passed; `testDownloadITSGProducts` 0.55 s | ☑ PR #212 | ☑ #212 → `7ef9e4f`, released |
| v12.2.0 (GAX per release series `series/GAX/<series tag>/<product>`, each product's ICGEM archive in one request; `Update = "new"` for ICGEM series and GAX; a rate limit ends the call; `seriesFiles` single file wins; `GADFolder`/`GAAFolder` lists; MINOR) | ☑ 16 gates + mlint (11 files) + make_demos + 15 self-test suites, 0 findings; guide built | ◑ **Tier B** (no MATLAB in the session); predicted 679 runs (Robustness 73), fast tier 638. ☑ A8 at `99590e2`: 638 tests (fast tier), all passed, after two red rounds (an absorbed single file kept; the v9.3.0 resume test's pin) | ☑ PR #213 | ☑ #213 → `9de8c18`, released |
| v12.2.1 (an ICGEM series named by its label downloads as a series, not as a static model's page; the summary names the series' folder; PATCH) | ☑ gates of §3.4 + mlint + make_demos + self-test suites, 0 findings (see PR) | ◑ **Tier B** (no MATLAB in the session); predicted 680 runs (Robustness 74), fast tier 639. ☑ A8 at `e03e9f2`: `local / MATLAB local` green | ☑ PR #214 | ☑ #214 → `7219963`, released |
| v12.3.0 (`downloadData(..., Check = true)`: the pool against the servers' listings and HEAD requests, one row per file, nothing downloaded; MINOR) | ☑ gates of §3.4 + mlint + make_demos + self-test suites, 0 findings (see PR) | ◑ **Tier B** (no MATLAB in the session); predicted 683 runs (Robustness 77), fast tier 642. ☑ A8 at `9adb531`: 642 tests (fast tier), all passed | ☑ PR #214 | ☑ #214 → `7219963`, released |
| v12.3.1 (`Check = true` reports every ICGEM catalogue series - unheld ones as one `missing` row - and foreign `series/` folders as `extra`; PATCH) | ☑ gates of §3.4 + mlint + make_demos + self-test suites, 0 findings (see PR) | ◑ **Tier B** (no MATLAB in the session); predicted 684 runs (Robustness 78), fast tier 643 | ◐ pending | ◐ pending |
| v14.1.0 (every message through the carried logbook, ci-admin R8: FileID and ShowOnScreen in every printing function; MINOR) | ☑ the gates of §3.4 + mlint_lite (33 files) + make_demos + every `tools/tests/test_*.py`, 0 findings; guide built | predicted 747 runs (737 + tOptionsConformance 3 + tLogbook 7), fast **708** (698 + 10). **matthiaspc, scratch clone at `ec25dced` (every setup `Save=false`, `pathdef.m` unchanged): 708 run, 708 passed, 0 failed**, 192 s - as predicted | ☑ A8 green at `12a16c4` (PR #226) | ☑ #226 → `fe0bcf5` |
| v14.2.0 (`degreeToRanging`; MINOR) | ◑ the gates of §3.4, 0 findings | predicted 749 runs (747 + 2), fast **710** (708 + 2). **matthiaspc, scratch clone (`Save=false`, `pathdef.m` unchanged): 710 run, 710 passed**, 139 s - as predicted | ☐ A8 | ☐ |
| v14.3.1 (unpacked files deleted; PATCH) | ☑ the gates of §3.4 | predicted 752 runs, fast **713**: unchanged (assertions added to `testWriteSINEXRoundTrip` and `testRealTN13GzipRoundTrip`) | ☐ A8 | ☐ |
| v14.3.0 (`writeSINEX`; MINOR) | ☑ the gates of §3.4 + mlint_lite + every `tools/tests/test_*.py`, 0 findings | predicted 752 runs (749 + 3), fast **713** (710 + 3). Measured fast **713 / 713** (matthiaspc, R2026a, scratch clone) | ☐ A8 | ☐ |
| v14.0.2 (the version test reads the tree under test; PATCH) | ☑ gates in the session | predicted 698 (fast), unchanged. **matthiaspc, scratch clone at `761d0fd6` (the same folder `sh` beside the owner's installed copy that made 14.0.0 and 14.0.1 read 697): 698 run, 698 passed, 0 failed**, 138 s, `pathdef.m` unchanged | ◐ pending | ◐ pending |
| v14.0.1 (the common entry helper with a memo; PATCH) | ☑ gates in the session | **matthiaspc, scratch clone at `eb4b7cf`: 698 run, 697 passed, 1 failed** - `testContract/testVersionMetadataIsConsistent`, the environment's as at 14.0.0 (`ver` finds the owner's installed copy beside the scratch clone); **A8 green at `eb4b7cf`** (job 5 min 12 s) |
| v14.0.0 (every option through the common options engine; MAJOR) | ☑ 16 gates + make_demos + every `tools/tests/test_*.py`, 0 findings; guide built | predicted 737 runs, fast **698** (650 + the 48 carried points, engine 1.3.3). **First run on matthiaspc (`47ebc455`, scratch clone): 698, 688 passed, 10 failed** - the count as predicted. Fixed in the next commit: `tOptionsConformance` did not look at the classes at the root (1.2.0 of the carried test does), so 23 class targets read as named by no function; `shSeries.mean`/`select` `Range` admits datetime and `kalmanChain` `SecondSigma` admits double (types in `tools/optionsTypes.json`); two API examples gave `Kaula = true` for a constant and one `'sigmaC'` in the old casing (now `Kaula = 1e-5`, `SigmaC =`); four tests named the identifiers of the removed validators (`mustBeMember` -> `options:notAllowed`, `mustBePositive` -> `options:badRange`, `Earth = 42` -> `options:badType`) and one still expected case-insensitive matching (now `options:unknownName`). Not a defect: `testVersionMetadataIsConsistent` read 13.0.1 because `ver` found the owner's installed shAnalysis - the scratch clone's folder is named `sh`. Second run predicted 698. CI on A8 at `28be3078`: 698, **697 passed, 1 failed** - `testRotationExcitationContract` named `MATLAB:validators:mustBeMember` for `Reference = "median"` once more (now `options:notAllowed`); on the PC the same test had stopped at its earlier line. Since then also the common files (engine 1.3.4, optionsEntry 1.2.0). **Second run on matthiaspc (`a79e11b`): 698, 697 passed, 1 failed** - `testVersionMetadataIsConsistent` only, the environment's (`ver` finds the owner's installed shAnalysis beside the scratch clone named `sh`); every test of the toolbox's own green. | ◐ pending | ◐ pending |
| v13.0.1 (the common repository layout: HANDOVER.md, THIRD_PARTY_NOTICES.md, tests/oracles, docs/dev, docs/src; PATCH) | ☑ 16 gates + make_demos + every `tools/tests/test_*.py`, 0 findings; guide built | ◑ **Tier B** (no MATLAB in the session); count unchanged, 689 runs, fast 650 | ◐ pending | ◐ pending |
| v13.0.0 (one setup, `runTest_shAnalysis` fast/deep, absolute paths, nothing looked up, `downloadData` needs `DataPool`; MAJOR) | ☑ 16 gates + mlint + make_demos + every `tools/tests/test_*.py`, 0 findings; guide built | ◑ **Tier A on MATTHIASPC** (copy in Downloads): fast predicted 650, ran 650 - 650 passed, path and `DATAPOOL` restored, `pathdef.m` unchanged; again 650/650 after the bare-name amendment. Deep with `DataPool = E:\DATAPOOL`: 689 runs, 683 passed, 3 failed, 4 filtered - `testExcitationAgainstESMGFZ`, `testBridgeGapsAgainstGRACE` (and `testPublishedTrendOnARealSeries`, `testUserSuppliedSINEXFiles` filtered) on the pool's unmigrated flat ITSG folders (6.1), `testRegionalClosedLoopAtFullSize` opt-in; the third failure, `testGravisChainsRealData`, picked the wrong COST-G folder and passes after the fix (252 months) | ◐ pending | ◐ pending |
| v12.3.2 (the 8j closed loops back in the fast tier; `runAllTests` runs fast/realdata on a pool, shared-state writers serially; CI calls `runAllTests`; PATCH) | ☑ 16 gates + mlint (6 files) + make_demos + every `tools/tests/test_*.py`, 0 findings | ◑ **Tier A on MATTHIASPC** (own clone, 16 workers): fast tier predicted 647, ran 647 - 646 passed, 1 failed outside the change: `testVersionMetadataIsConsistent` (`ver` finds the owner's clone on the saved path, as at v6.0.0); wall 118.8 s, 18 chunks. First A8 run at `4367f8f` failed `testShReadGFCClosesFileOnEveryPath`: its `tempdir` diff saw another worker's folder; fixed, fault-injected. ☑ **A8 at `4084fbb`: 647 runs, 647 passed**; 17 chunks on 8 workers, 15 serially; wall 175.2 s, job 4:53; the 8j tests 57.9 s and 135.6 s | ◐ PR #216 | ◐ pending |
| v9.3.0 (the data pool as downloaded: `seriesFiles`, the ICGEM series `.zip` kept and read in place, DATA_POOL.md sections 1-5 revised) | ☑ 18 gates + mlint (14 files) + make_demos + 15 self-test suites (290 passed, 1 skipped), 0 findings; guide built, stamp checked | ◑ **Tier B** (no MATLAB in the session); predicted 515 runs (Robustness 66); CI pending | ◐ pending | ◐ pending |
| v7.0.0 (the data-pool convention: `shLowLevel.dataPool`, `<pool>/GravityField`, setup does everything by default - `Save`, `Download = "all"`, `Docs`, `Fixtures` into `<pool>/Fixtures/shAnalysis`, SHA-256 checked) | ☑ 17 gates + mlint (13 files) + make_demos + 15 self-test suites, 0 findings | ◑ **Tier A on MATTHIASPC** (worktree, copied prefdir, savepath stubbed, real pathdef SHA-256 unchanged): predicted 521 runs (Contract 171), ran 521 - 512 passed, 1 filtered (`testRegionalClosedLoopAtFullSize`), 8 failed outside the change: `testVersionMetadataIsConsistent` (`ver` finds the main clone and the worktree) and 7 speed budgets under ten parallel sessions' load (82 MATLAB processes); an `origin/main` control of `testSpeedBudget` in the same hour failed 9 of 14. The setup tests passed on their first run; the git fixture fetch was run by hand from the clone (19 files, then 19 skipped) and over the network (shallow fetch by SHA with the stored credential, digest matched) | ◐ pending | ◐ pending |
| v6.0.3 (the fixture list: `tests/data/SOURCES.json`, four `testContract` tests) | ☑ 14 CI gates + mlint + check_api/api_audit/attribution_sweep + 15 self-test files, 0 findings; guide built locally | ☑ **Tier A on MATTHIASPC** (worktree, copied prefdir, `SHX_TESTDATA_FOLDER` = the main clone's fetched fixtures): predicted 503 runs (Contract 163), ran 503, 493 passed, 2 filtered (`testUserSuppliedSINEXFiles`, `testRegionalClosedLoopAtFullSize`), 8 failed outside the change: `testVersionMetadataIsConsistent` (`ver` finds the main clone, 6.0.2 - the worktree name, as at v6.0.0) and seven 1.3x speed budgets on a desktop; an `origin/main` control in the same session failed `legendre_n360`/`n720` alike. The four new tests passed, and seven single-defect injections turned exactly the expected ones red or filtered | ☑ PR #158, green on A8 | ☑ 2026-11-09 |
| v5.26.0 (WP9 9b: `shLowLevel.neqClimatology`) | ☑ 17 gates + mlint + make_demos + 15 self-test suites + the new oracle, 0 findings | ◑ **Tier B locally** (no bridge). ☑ **CI self-hosted (A8) at `4aa3aa9` via PR #139, green — 460 runs, 453 passed, 0 failed, 7 filtered** (the optional real-data fixtures); the count prediction matched EXACTLY, and the four 9b tests passed on their first run - no red round | ☑ PR #139 | ☑ 2026-10-24 |

### 6.3 What the next session could be wrong for not reading

One line per rule; the incident behind each, with its numbers, is in
`tools/dev/RECORD.md` §3. Read the rule here, the story there when it bites.

**Numbers and measurement**
- Write no number into this file that you did not just read from the tree or a run; quote the shipped instrument, never its prototype.
- A constant measured in a prototype (numpy) is not a constant of the product - re-measure it in MATLAB (A22's `ClenshawFrom`).
- Capture references BEFORE an edit, even one that only moves code; "bitwise unchanged" is proven, not argued.
- Measure a finding's defects before fixing them, and measure before asking for a decision - the measurement is sometimes the decision.
- Run the control before explaining the treatment: the same failure on a valid input points elsewhere (A28).
- Read the warnings of a failing run before its numbers; a warning's number can be the finding (A35).

**Tests**
- A static gate cannot see a raise that throws; only a test that DRIVES the guard can (A27, then twice more - hence DRIVEN and R8).
- Code no test reaches can be broken in a way only a run shows: ask what the test must run before it gets there, and build that input (A41).
- A statistic over two things cannot see one of them broken - test each half (A37); pin the half that is NOT true as well as the one that is.
- An oracle finds an implementation's bug only on the configuration where the two differ - name what a test exercises against what the code admits (A35).
- Assert an estimator's inverse; a sign error otherwise reads as a weak method.
- `isequal` is false on NaN - compare structs that can carry NaN with `isequaln`.
- A failing assertion may be the wrong assertion: ask what statistic a documented tolerance bounds. Never widen it (§3.6).
- Before sizing a fixture, grep the function for `error(`/`assert(` and read its helpers' defaults (`shIndex`'s `Nmin` is 2).
- A fixture can favour a method by construction (a uniform layer is exact for the method of scale) - name what it makes exact.
- Identity tests need an identifiable, stationary model, asserted in the test; two rounding paths through an explosive one drift.
- A dense product rounds differently for a different row count; compare routes where the product is exact.
- Write error identifiers whole in tests - the PINS and DRIVEN rules read literals.
- A mirror test built from the code's own guess of a server layout passes with it; read the real listing before writing the fixture (12.1.1).
- Drive every documented input form of a call, not one of them: a series by row was tested, by name it took another path (12.2.1).
- A folder can hold a file inside an archive: compare a listing with its single files AND its archives' members (`Mode = "files"` re-downloaded archived series until 12.2.0).
- Tripwire counts in the self-tests (`EXPECTED_RUNS`, raising-method counts) move with the surface; bump them with a comment.

**Gates and instruments**
- A green gate is not a correct document: read what an instrument inspects before trusting its silence; prefer one that states its reach.
- A new checker lies before it tells the truth - fault-inject every rule in both directions.
- Two parsers of one fact will disagree, and the newer one is usually wrong; check both against ground truth (the filesystem), never against each other (A17).
- A gate can be silenced by its own inputs - ask what a rule reads, and whether the checked thing is inside that set.
- A reach or coverage check must blank strings as well as comments; reuse `mlint_lite.strip_tokens`.
- A writer that satisfies a gate by inserting text where the gate looks will satisfy it anywhere - gate where the writer writes (A39).
- Draining a backlog disarms any test that loops over it; assert the mechanism with a temporary entry instead.
- One constant must answer one question; split a name that serves two purposes.
- A character class is an enumeration: test a sweep's pattern on the awkward member (`noC30`), and verify a sweep by searching for what must be absent.
- An identifier can be built at runtime; treat a concatenated literal as a prefix and let the help name the members.
- Rename identifiers per raise site, never globally; an identifier must not name a private helper the user cannot see (A21b).

**MATLAB in a Tier-B session**
- `mlint_lite` on every changed `.m` is the only syntax check here: R3 dot on `(expr)`, R5 `name=value` before `{:}`, R6 arguments block first, R7 unterminated literal, R8 non-scalar `error` format argument.
- `regexp(..., 'tokens', 'once')` drops the tokens of an optional group that did not take part; index by count.
- Much of what a time-series method reaches for is a toolbox (`hilbert`) - check `toolbox_dependency_audit` before designing around it.
- A mechanical refactor must not smuggle in validation; and check whether a rename breaks at all - Name-Value matching is case-insensitive.
- Option names avoid every prefix of a house option (`R`, `Climatology`); `nv_casing_audit` refuses them.

**Process and CI**
- Read the branch before choosing a version: `git ls-remote` and `git log main..origin/<branch>`.
- A pushed SHA is not a running CI: after a PR merges, a push to its branch raises no event - open a new PR.
- Do not push while a run is in flight; the cancelled MATLAB process skips its `onCleanup`. A queued self-hosted job is not an offline runner.
- A speed budget can fail on runner load: compare the neighbouring runs, never re-baseline from the slow one. Under ~3 ms a benchmark measures the timer; try one thread first; size on the path the budget times; retire the baseline an optimisation invalidates; write the stopping rule before tuning.
- Profile the suite from the runner's per-test durations; a duration that repeats to 0.03 s is a sleep (A36).
- The A8 log is the artifact: `get_job_logs` with a large tail saves a file you can grep; the suite runs alphabetically, so `testPerformance` sits mid-log.
- With parallel agents, give each disjoint files and check the diff for non-comment lines before committing.
- Shell: generator edits with raw strings or the Edit tool, scripts in files when a command carries `''`, chains with `&&`; `git log -S` on a shallow clone names the wrong commit.

**Science and documentation**
- A method's published description is not its equations; without the equations the row is STOPPED.
- Check the units of every equation taken from a document, and confirm a correction against data (ESMGFZ eq. 2.8).
- A file's name is not its content, and a file-name parser decides whether a series has epochs at all.
- A promise in help outlives the path that kept it; correct a refuted claim everywhere it appears (grep the number).
- A documentation gate reads constructs, not documents - list every place a call is written and check each is read.
- Git's text detection looks at bytes: binaries are marked in `.gitattributes`. A check can pass a file the damage has broken - check the property the damage breaks.
- A work package can contradict itself: resolve it by its own explicit rule and record the choice in 6.1.
- §1 is the only place in this file that states the version; the package is `+shLowLevel` (`shx.*` is stale). Do not re-propose what §1.1 lists.

### 6.4 Next action

**State, 2026-11-19.** `main` is `64e7b1c` (#170, v6.3.0, 9e - released
as MINOR, approved by Matthias). WP9 completed with 6.1.0
and WP10 with 6.2.0; 9e moved from desk check to DONE with 6.3.0. Every release since v5.24.1 carries
`shAnalysis_workflow_guide.pdf`. A re-measurement is a manual run of the
CI workflow with `closed_loop_nmax`, read from the log's `CLOSEDLOOP`
lines. Every finding in 4.1 is CLOSED except A42, which holds five low
items that need data or a run, not effort. Read the version from 1's
table or `Contents.m` line 2, never from this paragraph.

**Open, in the order of what they buy:**

**−1. WP16–WP22 (2026-12-04): done and merged, 9.3.2 → 10.3.0, each one green on A8.**
- **Proposed, not approved: a tide-system conversion** `toTideSystem(target)` on shCoefficients and shSeries. It would apply the IERS 2010 eq. 6.13/6.14 C20 shift and relabel. 17c made mixing refuse, so combining CSR with GFZ now needs it by hand.
- The numerics review of 9.3.1 (4.5) found four silent wrong results (N-001 to N-004) and seven High findings.
- The proposal is WP16 first (tests that fail on the defects), then WP17 (the Critical rows).
- The five decisions are recorded in 6.1. Q1 and Q5 stay open.

0. **WP9, in its table's order** (approved 2026-10-23): 9e is DONE as
   6.3.0 (6.1, 2026-11-19); what remains is a run in MATLAB on the
   acceptance machine (A8 does not reach ISDC): `readSINEX` on the two
   1.17 GB files - its time is not measured - and `kalmanChain` with
   both folders, `Conventions = "convert"` and the providers'
   PermanentTide. 9f is done as pseudo-observations (6.1, 2026-10-29); its gain on
   real normal equations - their C20/C30 correlations - is debt for the
   acceptance machine. 9g is done (6.1, 2026-11-06); choosing the range
   and sigma fields from data is not part of it. 9h is done (6.1,
   2026-11-06); its column solve and `seaLevelFingerprint` share one
   solver since 6.0.6, proven bitwise against the captured old loop. 9i is done (6.1, 2026-11-06) and its review fixed as
   6.0.5; its size on a real release pair is acceptance-machine debt.
   9j is done as 6.1.0 (6.1, 2026-11-12); the published sea-level
   budget and real recorders are acceptance-machine debt. WP9 has no
   open row. Waiting on
   Matthias: whether 8f now runs on A8 - memory is measured to suffice;
   it needs ESA ESM output and the ITSG-Grace2018 covariances there. Real-data
   debt for the acceptance machine: 9a against `bridgeGaps` on COST-G and
   HLSST, 9b's gain on ITSG normal equations (it is the month-to-month
   change of their noise pattern, not measured), and 9c's mascons against
   a `readMascon` product.
1. **A42**, each a small, separate change once its input exists:
   - one look at `tests/test_data` on A8 or MATTHIASPC settles whether
     the TN-13 fixture spans 2017-07..2018-05, i.e. whether
     `testStandardChainDropsAnEpochInAnInteriorGap` reaches an interior
     gap or the table's end;
   - a Tier-A run of `benchPointsCrossover` settles 2.0x/34x against
     A22's 2.3x/37x in `synthesisPoints`' help;
   - a SINEX file whose estimate lines lack the std column is what a
     `readSINEX` fix needs - until then the parser's assumption stands,
     documented;
   - `gravisRegionChain`'s Greenland `rep.basins`, `standardChain`'s
     `rep.files`, MaxFailures: documented as they behave; changing any
     is a design call for Matthias.
2. **A7, unverified on Tier A**: whether `builddocsearchdb` descends into
   `html/ref/` - the acceptance machine only.
3. **WP8 8f and 8g**, POSTPONED until the bridge returns (6.1,
   2026-10-21): they need ESA ESM output and full covariances that A8
   cannot hold.
4. **The DRIVEN backlog** is 10 identifiers since v5.27.3, each with
   the reason no offline test reaches it (`tools/undriven_ids.txt`);
   it shrinks only when one of those reasons goes away.
5. **WP6's topic categories** for the reference index: an editorial call
   for Matthias (6.1, 2026-09-08).

**What a Tier-A session should know about running the suite here.** The
MATLAB MCP tool times out on anything suite-sized. Run it detached and
read the log:
```
"/c/Program Files/MATLAB/R2026a/bin/matlab.exe" -batch "run('<script>.m')" > run.log 2>&1
```
The machine label for baselines is `MATTHIASPC` (upper-cased since
v5.3.0). Only 2 tests filter here rather than A8's 7, because
`E:\DATAPOOL` supplies the real-data fixtures (with the environment
variables of 1's Tests row set for the run).

To re-run the gates and the prediction from a fresh sandbox (the list
of 3.4; `mlint_lite` takes the changed files as arguments):
```
pip install -r tools/dev/guide-requirements.txt && python3 tools/dev/make_guide.py && \
  for g in tools/help_audit.py tools/doc_sync_audit.py \
      tools/dev/no_map_renderer.py tools/toolbox_dependency_audit.py \
      tools/nv_casing_audit.py tools/network_call_audit.py \
      tools/dev/check_api.py tools/dev/api_audit.py \
      tools/dev/attribution_sweep.py tools/dev/refpages_audit.py \
      tools/dev/name_coverage.py tools/dev/class_surface_audit.py \
      tools/error_id_audit.py tools/dev/option_values_audit.py \
      "tools/dev/make_demos.py --check" tools/dev/perf_baseline_audit.py; \
    do python3 $g || echo "FAILED: $g"; done && \
  for t in tools/tests/test_*.py; do python3 $t || echo "FAILED: $t"; done && \
  python3 tools/dev/count_tests.py
```

---
*Audit of shAnalysis v3.33.0, 2026-09-08, and every release since -
the full provenance is in `tools/dev/RECORD.md` §4. Developed by
Matthias Weigelt with the help of Claude.*
