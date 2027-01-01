# Changelog

## [14.3.1] - 2027-01-01 - Unpacked files are deleted

A PATCH release (Matthias, 2027-01-01: "The harddisk was filled which should not happen").

### Fixed
- `shLowLevel.readSINEX` (full mode) and `shLowLevel.readTN13` left the unpacked copy of every
  `.gz` file they read in the temporary folder. 488 such folders were found on one computer; the
  largest file, the normal equations of a month to degree 96, had 1.17 GB. The copy is now deleted
  when the function ends, with an error too. Folders of earlier versions stay until they are deleted
  by hand: `tp*` in `tempdir`.

## [14.3.0] - 2026-12-30 - Normal equations as SINEX

A MINOR release (Matthias, 2026-12-30, on normal matrix and vector of routeB's monthly solutions
as SINEX: "Yes to both").

### Added
- `shLowLevel.writeSINEX(filename, neq, GM, R)`: estimate, a priori values, normal matrix, right-hand
  side and statistics of a gravity-field solution as SINEX 2.02, in the layout of the ITSG-Grace
  normal equations. `shLowLevel.readSINEX` reads the file back; a name ending in `.gz` compresses it.

## [14.2.0] - 2026-12-24 - A degree of the field as range-rate

A MINOR release (Matthias, 2026-12-24: "I would also like to learn how you express degree
residuals in terms of range or range-rate").

### Added
- `shLowLevel.degreeToRanging(n, r, separation, GM, R)`: the RMS range, range-rate and range
  acceleration that one metre of geoid height at a degree causes between two satellites following
  each other - the potential difference by the addition theorem, the velocity by the energy
  integral. With it the degree amplitudes of `degreeRMS` or a formal error can be held against
  the noise of a K-band or laser ranging. Checked against the variational partials of a GRACE-FO
  day: 0.95 of the formula above 3 cycles per revolution (median, degrees 10 to 96).

## [14.1.0] - 2026-12-21 - Every message through the common logbook

A MINOR release (Matthias, 2026-12-21: "Adopt for all messaging in all repos the attached
function for messaging. fileID and showOnScreen become Options in every function that prints
messages on the screen"; ci-admin `docs/OPTIONS_STANDARD.md` R8).

### Added
- `shLowLevel.internal.logbook(msg, fileID, showOnScreen)`, carried word for word from
  ci-admin `options/` (1.0.0, pinned by `tests/tLogbook.m` and `tests/tOptionsConformance.m`
  1.3.0): writes a message to a file identifier (`-1`: none) and, unless told not to, to the
  screen. Every message of the package goes through it.
- The options `FileID` (default -1) and `ShowOnScreen` (default true) in every function that
  prints: `downloadData` (and every download lane, down to `httpFetch`), `gravisL2B`,
  `gridScaling`, `leakageCorrect`, `makeTutorials`, `obpChain`, `oceanChain`, `standardChain`,
  `twsChain`, `antarcticaChain`, `greenlandChain` (through `gravisRegionChain`), `version`
  (new options target: it prints when called without an output), `setup_shAnalysis` and
  `runTest_shAnalysis`. The chains hand both to `gravisL2B`. `Quiet` and `Verbose` still say
  whether a function speaks; `FileID` and `ShowOnScreen` say where.

### Changed
- `optionSet`'s printed option table goes through the logbook. The `disp` methods of
  `shCoefficients`, `shSeries` and `shClimatology` print themselves (MATLAB calls them with the
  object alone) and are exempted in `tests/optionsExempt.txt`. Defaults unchanged: a call that
  names neither option prints as before.

## [14.0.2] - 2026-12-19 - The version test reads the tree under test

### Fixed
- `testVersionMetadataIsConsistent` checks the name and version lines MATLAB's `ver` reports
  by reading them from the `Contents.m` of the tree under test, instead of calling `ver`,
  which searches the whole path: with an installed shAnalysis beside a scratch clone it found
  both, and the test was red on the owner's machine for a reason that was not the tree's
  (one of 698 at 14.0.0 and 14.0.1). Tests only; no function changes.

## [14.0.1] - 2026-12-19 - The common entry helper with a memo

### Changed
- The common entry helper `optionsEntry` 1.3.0 (ci-admin #69): a call that gives only small
  name-value pairs, or only a stamped options struct, is answered from a memo of what the
  engine returned for the same input (not for a derived default, a former name or a failed
  call). `tests/tOptionsConformance.m` re-pinned. No result changes.

## [14.0.0] - 2026-12-19 - Every option through the common options engine

A MAJOR release (Matthias, 2026-12-18: "I want every public function to be switched to the
options engine" and "one scheme for all"): every function and class method that takes
name-value options takes them through the engine every astrobayer toolbox carries
(ci-admin `docs/OPTIONS_STANDARD.md`). Calls with exact names keep working unchanged.

### Changed (breaking)
- Option names are exact and case-sensitive. A name MATLAB used to match by case or by a
  prefix (`quantity`, `Quant`) is refused with `shLowLevel:options:unknownName`, which names
  the nearest option.
- A value the schema refuses raises `shLowLevel:options:badType`, `badSize`, `badRange`,
  `notAllowed` or `badValue` instead of MATLAB's `MATLAB:validators:*` (the documented
  identifiers of the functions are unchanged).
  `shLowLevel:downloadData:badUpdate` is now `shLowLevel:options:badValue`.

### Added
- `shLowLevel.optionSet`, the single point of access to the options: the list of targets
  (one per function, `Class_method` for a method), the table of a target's options
  (`"-doc"`), a completed, checked set stamped with a SHA-256 for a run record.
- The carried suites `tests/tOptionsEngine.m` (42) and `tests/tOptionsConformance.m` (6)
  run in the fast tier.

### Kept as data, not options
What a function takes by name but that is data - series, coefficient stacks, covariance
matrices, masks, Love numbers, handles, objects, and the names a class method only hands on
to the function it calls - is passed as before and checked where it is used; it is not in
`optionSet` (`tools/optionsTypes.json` lists these decisions). The removed names (`a`, `f`,
`R`, `Shrink`, `G`, `Pause`, `Kaula`) are still refused with their pointed messages.

### Repository checks
- `tools/options_source.py` puts the old declarations back for the checks that read
  arguments blocks (help, doc sync, casing, API, option values): they see every option as
  before, and a test holds the restored names equal to the schema's.
- `error_id_audit`, `doc_sync_audit`, `no_map_renderer`, `class_surface_audit` know the
  engine's prefix, the schema file and the front.

## [13.0.1] - 2026-12-12 - The common repository layout

A PATCH: the file layout every astrobayer toolbox shares (ci-admin
`docs/REPO_LAYOUT.md`; Matthias, 2026-12-12: "Consolidate the file structure
of each repo. They should be similar for easy orientation"). No function,
option or error identifier changes; the root classes stay at the root.

### Changed
- The single point of truth is `HANDOVER.md` (the former `CLAUDE.md`);
  `CLAUDE.md` is now the short session entry (commands, layout).
- `NOTICE` is `THIRD_PARTY_NOTICES.md`.
- The Python oracles `tools/dev/validate_*.py` and `regional_oracle_lib.py` are
  in `tests/oracles/` (the duplicate `tools/validate_poletide.py` is removed).
- `tools/dev/RECORD.md`, `HANDOVER_shAnalysis_RETIRED.md`, `numerics_review/`
  and `readability_review/` are in `docs/dev/`; the guide's figures
  (`guide_assets/`) are in `docs/src/`.
- The README opens with Install, Tests, Data, Layout, Documentation and Licence.

## [13.0.0] - 2026-12-11 - One setup, one test entry point, absolute paths

A MAJOR release: the setup, the test entry point and the data handling
follow the convention every astrobayer toolbox now shares (ci-admin
`docs/CI_GUIDE.md` D-28 and `docs/SETUP_TEST_DATA.md`; Matthias,
2026-12-11, "Go for shAnalysis"). Documented calls stop working, listed
with their replacement in `docs/DATA_POOL.md` section 6.5.

### One setup, one test entry point

- `setup_shAnalysis` adds the path and saves it (`Save = false` for the
  session only), builds the help index (`Docs`), reports the optional
  geoMap (`summary.optional`) and prints the data instructions: for every
  product where to download it, which files, that they stay as
  downloaded, and the folder they go to. It downloads nothing, creates
  no folder, sets no environment variable and reads or writes no
  preference. `DataPool` must be an absolute, existing folder; it is
  inspected (`[ok]`/`[missing]`, `summary.locations`) and not stored -
  the preference `astrobayer/dataPool` it wrote until now is gone.
  `SeriesFolder`, `MasconFile`, `GravisFolder` and `DDKFolder` raise
  `shAnalysis:setup:optionRemoved`. New identifiers
  `shAnalysis:setup:pathNotAbsolute`, `:poolNotFolder`.
- `runAllTests.m` is renamed `runTest_shAnalysis.m`, in the root:
  `runTest_shAnalysis(tier)` with `"fast"` (default) and `"deep"` (fast,
  then realdata and speed); `DataPool` (deep only, set as `DATAPOOL` for
  the run), `Exit`, `LogFile`, `Parallel`. It calls
  `setup_shAnalysis(Save = false, Docs = false)` and restores the path
  and `DATAPOOL`; the fast tier clears `DATAPOOL` for the run. The tiers
  `"all"`, `"realdata"`, `"speed"` and `SkipPerformance` are gone
  (`shAnalysis:runTest:badTier`); the log is
  `tests/runTest_shAnalysis_results.txt`. CI calls it; the workflow input
  `tier` is `fast` or `deep`.

### Absolute paths; nothing is looked up

- Every reader takes its folder as an absolute path, and its file as an
  absolute path or as a bare file name which() finds on the MATLAB path
  (the current folder included; Matthias, 2026-12-11: "A filename on the
  Matlab path shall be fine"), read from that full path. A name with a
  folder part, a relative folder and a bare name nowhere on the path are
  refused with the reader's own `pathNotAbsolute`
  (private `resolveDataFile`):
  `shReadGFC` (and through it `shCoefficients.read`), `readSHM`,
  `readSINEX`, `readTN13`, `readTN14`, `readLoveNumbers`, `readMascon`,
  `readGrid`, `readDDK`, `seriesFiles` (and `shSeries.fromFolder`),
  `shSeries.read` for a wildcard pattern (a folder: absolute only).
  `readBasin` takes an absolute path, the name of a file the toolbox
  ships in `data/gravis`, or else a bare name on the MATLAB path.
- `readDDK("DDK3")` needs `DDKFolder`; `standardChain` needs `TN14File`,
  `Degree1File` and, for a DDK name, `DDKFolder` (each refused before
  any file is read); `twsChain` searches `DDKFolder` and its GravIS
  folder only; `leakageCorrect`, `leakageDataDriven`, `gridScaling` and
  `applyDDK` take a DDK as its W struct.
- `downloadData` needs `DataPool` (an existing folder) or `Dest`
  (`shLowLevel:downloadData:noDataPool`, `:pathNotAbsolute`,
  `:poolNotFolder`); the lanes are given the data folder instead of
  looking it up.
- `dataPool`, `dataFolder`, `dataLocation` are optional helpers: the
  `DataPool` argument, else `DATAPOOL`; no preference, no `SHX_*`
  variable, no `MustExist`; `dataFolder` creates nothing; a relative pool
  is refused. `dataCatalogue` inspects only a pool it is given;
  `seriesFiles` caches below `tempdir` unless given `DataPool`;
  `demo_shAnalysis` takes `DataPool`.
- The realdata tests read the pool of the run and nothing else: the
  `SHX_SERIES_FOLDER`, `SHX_MASCON_FILE`, `SHX_GRAVIS_FOLDER`,
  `SHX_DDK_FOLDER`, `SHX_EARTHROTATION_FOLDER` and `SHX_BRIDGE_FOLDER`
  variables and their preferences are not read.
  `testGravisChainsRealData` reads the COST-G RL02.1 series by its
  folder name, the series its anchor was measured on.

### Documentation and tests

`docs/DATA_POOL.md` sections 1-5 copied byte for byte from the
convention (gracefoReading); section 6 says how they read here and has
the before/after table. The setup, data-management, standardChain and
overview pages, the README, `Contents.m`, the guide and the help of
every changed function follow. Three new contract tests
(`testReadersTakeAbsolutePathsOnly`, `testDownloadDataNeedsADataPool`,
`testRunTestIsTheOneTestEntryPoint`); the tests that resolved a pool,
a location or a preference now pass paths. 689 runs (fast 650,
realdata 10, speed 29).

## [12.3.2] - 2026-12-10 - The 8j closed loops back in the fast tier; the fast tier on a pool

A PATCH release: tests and the test runner only, no toolbox function
changes. It applies ci-admin's CI_GUIDE D-27 (a test's tier follows from
what it protects, not from its time) to this repository.

### Changed
- `tests/shxTestTier.m`: the speed prefix
  `testCorrectness/testRegionalKalmanLgdMascon` is removed. It matched
  both 8j closed loops (`testRegionalKalmanLgdMasconNeedsTheBackground`,
  `...FailureModes`), so two correctness tests ran on no pull request.
  They run in the fast tier again, at their seeds and bounds. Fast tier
  643 -> 647 runs (these two, and the two tests below).
- `runAllTests(Tier = "fast" | "realdata")` runs on a pool of worker
  processes when the Parallel Computing Toolbox is usable (`Parallel`,
  default `"auto"`; `"off"` is the serial run as before). The tests are
  cut into chunks, the longest first, by the durations of the last run
  on the machine; each chunk stays within one suite, so its `setupOnce`
  is the suite's own. Tests that write preferences or the saved path,
  which every worker shares, run serially afterwards
  (`tests/shxWritesSharedState.m`). The speed and all tiers stay serial,
  so contention cannot distort their timings. The pool calls live in
  `tests/shxRunOnPool.m`: the toolbox itself stays base MATLAB
  (`toolbox_dependency_audit`), and without the Parallel Computing
  Toolbox `runAllTests` runs serially.
- `testRobustness/testShReadGFCClosesFileOnEveryPath` counts as left
  behind only a new temporary folder that holds the unpacked `f4.gfc`.
  It compared the whole of `tempdir` before and after the read, and on
  the pool it saw another worker's temporary folder (the first A8 run).
  Fault-injected: with `shReadGFC`'s `rmdir` removed it fails.
- CI calls `runAllTests(Tier = ...)` instead of repeating its selection;
  `tests/shxTestTier.m` is read in one place. The run's log
  `tests/runAllTests_results.txt` is uploaded with the artifacts.

### Added
- `testContract/testEveryTierPrefixMatchesATest`: every tier prefix
  names a test, and the speed tier holds no correctness test but the
  opt-in full-size closed loop.
- `testContract/testSharedStateWritersRunSerially`: the serial rule on a
  constructed file (direct, through one and two local functions, the
  pool helper, setup, a comment, a plain test; a classdef file) and on
  `testContract.m` itself.

### Corrected
- CLAUDE.md said the prefix above matched no test (6.1, the 9.3.2
  entry). It matched two; they ran only in the speed tier.

## [12.3.1] - 2026-12-10 - `Check = true` covers every ICGEM series

A PATCH release. On the acceptance machine `downloadData("all", Check =
true)` compared one ICGEM series and said nothing of the others: 12.3.0
checked only the series whose pool folder exists, so a series the pool
lacks, or one held under another folder name, did not appear at all.

### Fixed
- `Check = true` with no ICGEM selection, and under `"all"`, reports
  every series of the temporal catalogue. A held series is compared file
  by file as before; every other series is ONE row, status `missing`,
  named by its series, its note giving the call that fetches it. Its
  files are not listed: that would be one request per series against
  ICGEM's rate limit, while the catalogue page is one request.
- A folder under `series/` that no catalogue series names (other than
  `itsg` and `GAX`, which have their own lanes) is one `extra` row, so a
  series placed by hand under another name is seen rather than skipped.

### Not verified
- Tier B: no MATLAB here. The catalogue's 73 series paths were read from
  the live page (`/sl/temporal`); the folder names are built from them
  as before, so a folder the toolbox wrote still matches.

## [12.3.0] - 2026-12-10 - `downloadData(..., Check = true)`: the pool against the servers

A MINOR release. Asked for on the acceptance machine ("a tool to compare
existing files against available files on ICGEM or ITSG or other
sources"), approved as `Check = true` on `downloadData`: the listings
it needs are already read there.

### Added
- `Check = true` on `shLowLevel.downloadData`, for every product and
  for `"all"`. Nothing is downloaded or written; the first output is a
  table, one row per file (product, set, name, status, path, local and
  remote size and time, note), and `info.check` counts the statuses per
  folder or series, printed unless `Quiet`. The statuses: `present`,
  `missing` (offered, not held), `stale` (held, the server's copy has
  another size or a later time), `extra` (held, no longer offered),
  `notOffered` (asked for, not on the server), `unchecked` (the server
  could not be asked).
  - `"itsg"`: one listing per release folder the months route to, as a
    download routes them; names only (ITSG files are not rewritten), so
    never `stale`. The selection defaults to `"all"`; the daily product
    needs years. With a flat `Dest` the two releases share a folder, and
    a held file is `extra` only when neither listing carries it.
  - `"icgem"`: one listing per series against the names its folder
    holds, loose or as archive members. No selection checks the series
    whose folder the pool holds - `"all"` does the same, rather than
    asking ICGEM for every series of its catalogue.
  - `"gax"`: one listing per series and product.
  - `"gravis"`: one listing per item, then a HEAD request per file;
    files of the item's pattern the listing no longer carries (an older
    `_0001` beside `_0002`) are `extra`.
  - `"tn"`, `"ddk"`, `"loveNumbers"`, `"mascon"`: a HEAD request per
    file. TN-13/14 and the mascon grid are rewritten under the same
    name, so `stale` is what says a refresh (`Update = true`) is due.
  - A local mirror (`BaseURL` a folder) is read with `dir` instead.
- `shLowLevel:downloadData:checkOption`: `Check` with `List`.
- `info.check` on every `downloadData` report (`[]` without `Check`).

### Changed
- `httpFetch` and `webFetch` (private) take `Head = true`: a HEAD
  request, nothing written, the Content-Length and Last-Modified time
  returned. `fetchVerifySwap`, the per-file step of six lanes, answers
  a check from it; the lanes book the rows and create no folder.
- `fetchICGEM`'s series folder rule is one local function
  (`seriesDest`), shared by the download and the check.

### Not verified
- Tier B: no MATLAB in the session. The three tests are offline
  (mirror folders, a FileList); the HEAD requests, ICGEM's listing
  pages under a check, and whether each server sends Content-Length and
  Last-Modified are first exercised on the acceptance machine. A server
  that sends neither gives `present` for a held file: a check can then
  not see that it is stale.

## [12.2.1] - 2026-12-10 - an ICGEM series named by its label downloads as a series

A PATCH release. Reported from the acceptance machine:
`downloadData("icgem", T.series(3))` and `downloadData("icgem",
T.series(12))` ended with "1 fetched" of 0.1 and 0.6 MB, and no series
appeared below `series`.

### Fixed
- A series given by NAME (a string, as `T.series(k)` of the catalogue)
  was resolved to its temporal catalogue row and then handed to the
  static-model path (`fetchModel`), which is only right for a static
  model. That path downloaded the row's `url` - the series' ICGEM web
  page, not its files - into `<pool>/GravityField/static`, named after
  the URL's last segment (`Grace-Grace-FO_RL02.1`,
  `CSR%20Release%2006.3%20(GFO)`), and checked only that it was not
  empty. A named series now goes the way a catalogue row (a table) or
  a row number always went: the series path, archive or files, into
  `<pool>/GravityField/series/<group>_<center>_<series>`. Present since
  the name form was documented; the tests drove the series path with a
  table row only. Pinned by `testDownloadICGEMSeriesByName`.
- The summary line `-> <folder>` of a one-series `"icgem"` call names
  the series' own folder instead of the series root; `info.dest` with
  it.

### To do by hand
- The two pages fetched by the defect are not data and are not read by
  anything; delete them from `<pool>/GravityField/static`.

### Not verified
- Tier B: no MATLAB in the session. The test runs on A8 in the PR.

## [12.2.0] - 2026-12-10 - GAX per release series; Update = "new"

A MINOR release. Two requests: every centre's release carries its own
GAX products, and `downloadData("gax")` put the GFZ ones of two releases
into one `series/GAX/<product>`; and a series that grows every month
should not need the whole series again to be brought up to date, with a
server that limits connections quickly.

Read from the servers for this release (2026-12-10, `icgem.gfz.de`,
allowed for the session's environment): every CSR, GFZ and JPL release
page lists `<series path>/GAX_products/<product>/` (CSR: GAC and GAD
only; GFZ and JPL: all four, e.g. 164 files each for GFZ RL06, 89 for
GFZ RL06.3 (GFO)); the folder URL `/getseries/<series path>/GAX_products/
<product>` serves the product as ONE archive under the server's name
(`CSR_CSR-Release-06_GAX_products_GAD.zip`, 53 MB; a product the release
does not carry answers 404). The COST-G Grace-FO_RL02 archive held
exactly the 80 files its page lists. ISDC (`isdc-data.gfz.de`) has the
same products per centre and release, but in the SHM `.gz` format the
GAX readers do not read; the lane stays on ICGEM.

### Added
- `Update = "new"` on `downloadData` for `"icgem"` and `"gax"` (and
  forwarded by `"all"`): a series folder that holds the series is
  compared with ONE listing request of its page, and only the files it
  lacks - as single files or as members of its archive - are fetched,
  one by one with `PauseSec` between them, kept beside the archive. More
  than half of the listed files missing takes the archive again (one
  request), and a single file the new archive holds is then removed. A
  file the server replaced under its old name is not seen this way
  (`Update = true` is). For the other products `"new"` is `false`:
  they already fetch only the files missing by name. New identifier
  `shLowLevel:downloadData:badUpdate`.
- `"gax"` takes `BaseURL` (a server base or a local mirror laid out like
  ICGEM), `Mode`, `Proxy`, `RateLimitRetries`, `MaxTries`, `BaseDelay`;
  `"all"` hands it `<root>/gax` of a mirror root.
- `obpChain` `GADFolder`, `oceanChain` `GADFolder` and `GAAFolder` take
  a folder list (a GRACE and a GRACE-FO release read as one).

### Changed
- `"gax"`: each release series in `GAXSeries` gets its own folder,
  `series/GAX/<series tag>/<product>`, the tag being the folder name the
  release's own ICGEM series gets (`01_GRACE_CSR_CSR_Release_06`). Each
  product is fetched as ICGEM serves it: its archive in one request, kept
  as downloaded, else its files from the release page one by one. A
  product a release does not carry is in `info.missing` as
  `"<series> <product>"` and leaves no folder; `noGAXFiles` now means no
  series carries any of the products. A given `Dest` receives
  `<Dest>/<series tag>/<product>` (before: `<Dest>/<product>`). `files`
  names the archive where one was taken. `info.updated` and `info.modes`
  are filled for `"gax"` as for `"icgem"`.
- A rate-limited ICGEM request now also ends the remaining selections of
  the call (`"icgem"` with several series or `"all"`, `"gax"` with
  several series or products), instead of sending each into the limit.
- An incomplete ICGEM series folder (rate-limited before) is brought up
  to date from its listing, not by fetching the archive again, unless
  more than half of its files are missing.
- An archive fetched into a series folder removes the single files it
  holds (before, a file fetched one by one stayed beside the archive and
  its month was listed twice); `testDownloadICGEMResumesAndStopsWhenRateLimited`
  pins the new outcome.
- `shLowLevel.seriesFiles`: a file that lies in the folder wins over an
  archive member of the same name there, so a month is listed once.
- `dataCatalogue` and `docs/DATA_POOL.md` 6.1 name the new GAX folder; a
  pool's old `series/GAX/<product>` no longer counts as present, and is
  still read where a caller passes it as `GADFolder`/`GAAFolder`.
- `fetchFileSet`, the GAX lane's own download loop, is retired: the lane
  uses `fetchICGEM`'s series path (per-file loop with `MaxFailures`).

### Fixed
- `Mode = "files"` compared the listing with the single files only, so a
  series kept as its archive was downloaded again file by file.
- `html/dataManagement.html` named the pre-12.0.0 ITSG folders.

### Not verified
- Tier B: no MATLAB in the session. The three new tests
  (`testDownloadGAXPerReleaseSeries`, `testDownloadICGEMSeriesUpdateNew`,
  `testSeriesFilesSingleFileWinsOverMember`) ran first on A8 (`a76d54d`):
  the second failed - a refreshed archive kept the single file it now
  holds, because the members were read through `seriesFiles`, whose new
  rule hid exactly that member behind the single file. The single files
  are now set aside while the new archive is read.
- No real GAX archive or update was downloaded in MATLAB; the server
  facts above were read with curl.

## [12.1.1] - 2026-12-09 - the ITSG SINEX folder per degree

A PATCH release. `downloadData("itsg", "all", Product = "sinex")` failed
with `emptyFolder` on the real server: `normals_SINEX` holds no files,
only the folders `monthly_n96` and `monthly_n120`, and the lane of 12.1.0
read `normals_SINEX` itself. 12.1.0 was built without the server's listing
(the proxy refused TU Graz), and its test mirror carried the same guess.
The listing was read for this release (2026-12-09):
`<release>/monthly/normals_SINEX/monthly_n<96|120>/<release>_n<N>_<yyyy-mm>.snx.gz`
(0.46 GB a month at n96, 1.1 GB at n120; 162 months of ITSG-Grace2018 and
98 of ITSG-Grace_operational), and `<release>/monthly/monthly_background/
model_<name>_<yyyy-mm>.gfc`, 12 models a month, flat as 12.1.0 assumed.

### Fixed
- `Product = "sinex"` reads `normals_SINEX/monthly_n<Nmax>` and lands
  there below `series/itsg`; `Nmax` (96 by default, or 120) chooses the
  degree. `Nmax = 60` is refused (`badNmax`: there is no n60 normal
  equation), and with several Products before any of them is fetched.
- `downloadData("itsg", List = true)` lists one `sinex` row per degree
  folder, with its `nmax`.
- `dataCatalogue`, `docs/DATA_POOL.md`, `kalmanChain`, `dataFolder`, the
  README and `kalman.html` name the degree folder; the realdata test
  `testUserSuppliedSINEXFiles` reads `normals_SINEX/monthly_n*`.
- `testDownloadITSGProducts`' mirror has the server's layout and names.
  No SINEX file had been downloaded into the flat `normals_SINEX` by
  12.1.0 (it failed before fetching), so no pool needs moving.

## [12.1.0] - 2026-12-09 - every ITSG product through downloadData

A MINOR release (Matthias, 2026-12-09: "Go ahead with the Product option
as 12.1.0"): `downloadData("itsg", ...)` fetched the monthly solutions at
one degree or, with `Daily = true`, the daily ones; the SINEX normal
equations and the background models had no lane since 9.1.0.

### Added
- `shLowLevel.downloadData("itsg", MONTHS, Product = ...)`: `"monthly"`
  (the default, as before), `"daily"`, `"sinex"`
  (`<release>/monthly/normals_SINEX`), `"background"`
  (`<release>/monthly/monthly_background`), several of them, or `"all"`
  for the four. Each lands in the server's folder below `series/itsg`
  (a given `Dest` stays flat). `downloadData("itsg", 2002:2026,
  Product = "all")` takes every ITSG product at the default degree in
  one call.
- SINEX and background files are not named by the lane: every file of the
  release's folder whose name carries the month (`YYYY-MM`) is taken, as
  the server's listing shows it (`*.snx`, `*.snx.gz`; `*.gfc`,
  `*.gfc.gz`). The names were not readable from the session that built
  this (TU Graz refused the proxy), so a listing is the only way that
  cannot guess a name wrong. A month routes to its release by epoch as
  the monthly solutions do. A SINEX file is checked for gzip magic (not
  read: ~0.46 GB a month, `readSINEX` reads it where it is used); a
  background file is read with `shReadGFC`.
- With several Products, `info.missing` holds `"<product> <month>"`
  (`"sinex 2010-01"`); with one it is unchanged.
- `downloadData("itsg", List = true)` lists `sinex` and `background`
  rows where a release has those folders.

### Unchanged, on purpose
- `downloadData("all")` still takes the ITSG monthly solutions only, and
  refuses `Product` (`allOption`): the SINEX files alone are ~0.46 GB a
  month, and a call that updated the pool would have started to fetch
  them. `MONTHS = "all"` stays refused for the daily product
  (`allDaily`), now also when `Product` includes `"daily"`.
- `Daily = true` is `Product = "daily"`; beside any other Product it is
  refused (`badProduct`).

### Tests
- `testRobustness/testDownloadITSGProducts` (new): a local mirror with
  SINEX, background, monthly and daily files; the refusals; the listing.

### Verdict
- Tier B: static gates and their self-tests; nothing run in MATLAB.

## [12.0.0] - 2026-12-09 - the ITSG folders laid out like the server

A MAJOR release: the default ITSG folders move, and the old flat folders
are not read any more (Matthias, 2026-12-09: "Go ahead with the ITSG
server layout as 12.0.0"). Before it, `series/itsg/monthly` mixed both
releases and every degree in one folder, beside `daily`, `sinex` and
`background`; `docs/DATA_POOL.md` section 2 says the folders below a
product are the server's.

### Changed
- `shLowLevel.downloadData("itsg", ...)` without `Dest` writes below
  `<dataFolder>/series/itsg` in the folders of
  `ftp.tugraz.at/pub/ITSG/GRACE`: `<release>/monthly/monthly_n<N>/`, and
  with `Daily = true` `<release>/daily_kalman/daily_n40/<yyyy>/`.
  `info.dest` is `series/itsg`. A given `Dest` still receives the files
  flat. The pool's `series/itsg` is then itself a mirror that `BaseURL`
  accepts.
- `shLowLevel.dataLocation("SeriesFolder")` defaults to the `monthly_n96`
  folders of `ITSG-Grace2018` and `ITSG-Grace_operational` that exist, in
  that order: a 1 x K string. A value in `SHX_SERIES_FOLDER`, the
  `SeriesFolder` preference or `setup_shAnalysis(SeriesFolder = ...)` may
  list folders separated by `pathsep` and comes back split; `MustExist`
  needs every folder of a list.
- `shLowLevel.dataCatalogue` and `docs/DATA_POOL.md` 6.1 name the server's
  folders for the four ITSG products (monthly, daily, `normals_SINEX`,
  `monthly_background`). A folder with placeholders counts a file only
  in a folder of that shape (`<a|b>` one of the names, `<word>` any
  folder), so a SINEX or daily file no longer marks the monthly product
  present. The daily row names `<release>`, as the lane writes it.

### Added
- `shSeries.fromFolder`, `shLowLevel.seriesFiles` and
  `shLowLevel.standardChain` take a list of folders, read as one series.
  An epoch held by more than one folder is taken from the FIRST folder
  of the list (with the default, ITSG-Grace2018 wins an overlap, as
  `downloadData`'s routing by epoch did); within one folder nothing is
  dropped. One folder is read as before.
- `docs/DATA_POOL.md` 6.6: where each file of the old folders goes.

### Fixed
- `standardChain(Reference = ...)` read the series' tide system from
  `fullfile(folder, <first file name>)`, which missed a member of a
  series archive; it reads the first file by its full path.

### Migration (no fallback)
| Before 12.0.0 | Since 12.0.0 |
|---|---|
| `series/itsg/monthly/<release>_n<N>_<yyyy-mm>.gfc` | `series/itsg/<release>/monthly/monthly_n<N>/` |
| `series/itsg/daily/<release>_Kalman_n40_<yyyy-mm-dd>.gfc` | `series/itsg/<release>/daily_kalman/daily_n40/<yyyy>/` |
| `series/itsg/sinex/*.snx.gz` | `series/itsg/<release>/monthly/normals_SINEX/` |
| `series/itsg/background/` | `series/itsg/<release>/monthly/monthly_background/` |
| `dataLocation("SeriesFolder")` returns one folder | returns 1 x K folders; pass it on unchanged |

The server names of `normals_SINEX` and `monthly_background` are those
the catalogue already used; the live listing was not reachable from the
session that built this release.

### Tests
- `testContract/testFromFolderReadsSeveralFoldersFirstWins` (new);
  `testRobustness/testDownloadITSGIntoTheServerLayout` (new);
  `testDataLocationsDefaultBelowTheDataFolder` and
  `testSetupPrintsTheDataCatalogue` follow the new folders and pin that
  the flat ones are not read; the real-data tests take a folder list.

### Verdict
- Tier B: static gates and their self-tests; nothing run in MATLAB.

## [11.0.2] - 2026-12-09 - one A8 job per pull request

A PATCH release: CI and one test's reading of the workflow, no function changes.

### CI
- The hosted job `gates` is gone. Its gates run, in the same order, as the
  `script` of `matlab-local.yml@v2.1.0`, in Git Bash on A8 before MATLAB
  starts; the guide is built in a venv there and checked by
  `doc_sync_audit` with `SHX_GUIDE_REQUIRED`, and uploaded with the
  job's artifacts. The required check is `local / MATLAB local` alone
  (Matthias, 2026-12-09: hosted minutes are spent where asked for, the
  work done on A8 as much as possible).
- What is given up: the Linux run of the gates, and with it the
  filename-case coverage Windows forgives.

### Tests
- `testContract/testDocSyncAuditIsWired` reads the new layout: the gate
  must sit in the `script:` of the shared workflow's call, before its
  `command:`. Same count.

## [11.0.1] - 2026-12-06 - the data-pool convention amended: gracefoReading.downloadItsg

A PATCH release: documentation only, no function changes.

### Documentation
- `docs/DATA_POOL.md` section 4 follows the convention as amended on
  2026-12-05 (Matthias, "All approved"; gracefoReading HANDOVER O-76),
  sections 1-5 copied verbatim (SHA-256 `d7b421ad...79c8`): section 4
  names `gracefoReading.downloadItsg`, TU Graz's daily orbit products
  into `ITSG/operational/<sat>/<product>/<yyyy>/`. Section 6 is
  unchanged; no shAnalysis product is affected.

### Verdict
- Tier B for the toolbox (no MATLAB file changed except `Contents.m`'s
  version line); the gates and their self-tests pass.

## [11.0.0] - 2026-12-05 - the deprecated names removed; four held-back changes

A MAJOR release (CLAUDE.md 6.1, 2026-12-05 "10.7.0 merged; 11.0.0
started"). It removes every name 10.4.0 - 10.6.0 deprecated "until
11.0.0" - the WP27/WP28 aliases of the readability review of 10.4.0,
`shLowLevel.gravisDataFolder`, `shClimatology.eval`,
rotationExcitation's `Omega` - and readSINEX's `sigma` (deprecated
since 5.23.1). With the current names every result is unchanged.

### Removed
- Every deprecated option, option value, output field, function and
  method; the migration table below lists each with what an old call
  does now. An old option name fails with MATLAB's unknown-argument
  error (`MATLAB:TooManyInputs`); an old field is absent.
- A removed name that is a prefix of a remaining option (`a`, `f`,
  `G`, the Gaussian `R`, `Kaula`, `Shrink`, `Pause`) would be matched
  silently to that option by MATLAB - `normalFieldCS(..., a = ...)`
  would set AngularVelocity. These raise
  `<package>:<function>:removedName` instead.
- addDegree1/applyTN14 no longer fall back to the old TN-13/TN-14
  field names.

### Changed
- Every chain returns `rep.version` as the version struct and
  `rep.steps` as a row (obpChain and standardChain returned a string,
  obpChain and oceanChain a column; D-002).
- obpChain and oceanChain default to `Quiet = false` like the other
  chains, and print only their own steps after gravisL2B's (D-003).
- gridHandover takes its metadata as one struct,
  `gridHandover(Z, lat, lon, meta)`, instead of 13 positionals;
  `badMeta` names a missing or unknown field (D-007).
- shSeries' object-array form refuses name-value options
  (`shSeries:shSeries:badInput`); they were ignored (D-009).

### Tests
- The testWP27*/testWP28* tests pin 11.0.0: the new name works, the old
  one fails or is absent; 15 testV11* tests pin every removedName guard
  and badMeta (fast tier 618 -> 633).

### Migration
Built from the lane commits (6c36d1e3, e3383160, a58741a6, b2a529db, 69f5d086), the
integration pass and `git diff bd9af738..HEAD`. Kinds: **option** (name-value
argument), **value** (an option value), **field** (an output-struct field), **input
field** (a field the function reads from a struct you pass), **function/method**,
**behaviour** (the four held-back changes).

What an old call does now:

- **TooManyInputs**: MATLAB's own unknown-argument error, identifier
  `MATLAB:TooManyInputs` ("Invalid argument name 'X'. Name must be ...").
- **removedName**: the old name is a prefix of a remaining option, so MATLAB would match
  it silently to that option. It stays declared without a default, only to raise
  `<pkg>:<function>:removedName` with the message "X was removed in 11.0.0; use Y."
  (any value; raised before anything else runs).
- **absent**: the field is no longer written; reading it raises
  `MATLAB:nonExistentField`.

#### Options and option values

| function | old | new | kind | what an old call does now |
|---|---|---|---|---|
| shLowLevel.kernelFactors | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shLowLevel.shSynthesis | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shLowLevel.shSynthesisGradient | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shLowLevel.shAnalysisGrid | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shLowLevel.seaLevelFingerprint | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shCoefficients.synthesis | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shCoefficients.map | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shCoefficients.gradient | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shCoefficients.toGrid | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shCoefficients.analysis (static) | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shSeries.toGrid | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shSeries.gradient | `rho_ave`, `rho_water` | `RhoEarth`, `RhoWater` | option | TooManyInputs |
| shLowLevel.bprCompare | `G` | `Gravity` | option | removedName (`shLowLevel:bprCompare:removedName`) |
| shLowLevel.normalFieldCS | `a` | `SemiMajorAxis` | option | removedName (`shLowLevel:normalFieldCS:removedName`) |
| shLowLevel.normalFieldCS | `f` | `Flattening` | option | removedName (`shLowLevel:normalFieldCS:removedName`) |
| shLowLevel.normalFieldCS | `omega` | `AngularVelocity` | option | TooManyInputs |
| shCoefficients.subtractNormalField | `a` | `SemiMajorAxis` | option | removedName (`shCoefficients:subtractNormalField:removedName`) |
| shCoefficients.subtractNormalField | `f` | `Flattening` | option | removedName (`shCoefficients:subtractNormalField:removedName`) |
| shCoefficients.subtractNormalField | `omega` | `AngularVelocity` | option | TooManyInputs |
| shLowLevel.shGaussianWeights | `R` [km] | `RadiusKm` | option | removedName (`shLowLevel:shGaussianWeights:removedName`) |
| shLowLevel.shGaussianFilter | `R` [km] | `RadiusKm` | option | removedName (`shLowLevel:shGaussianFilter:removedName`, raised by the filter itself) |
| shLowLevel.designFilter | `Kaula` | `KaulaRMS` | option | removedName (`shLowLevel:designFilter:removedName`) |
| shCoefficients.designFilter | `Kaula` | `KaulaRMS` | option | removedName (`shCoefficients:designFilter:removedName`) |
| shLowLevel.synthesisPoints | `Quantity = "disturbance"` | `Quantity = "gravity_disturbance"` | value | `MATLAB:validators:mustBeMember` |
| shLowLevel.synthesisPoints | `Quantity = "anomaly"` | `Quantity = "gravity_anomaly"` | value | `MATLAB:validators:mustBeMember` |
| shLowLevel.rotationExcitation | `Omega` (2 pi / Omega scale, deprecated in 10.4.0) | `DayLength` (L0 [s], default 86400) | option | TooManyInputs |
| shSeries.excitation | `Omega` | `DayLength` | option | TooManyInputs |
| shLowLevel.readSINEX | `Index` | `Idx` | option | TooManyInputs |
| shCoefficients.errorMap | `Index` | `Idx` | option | TooManyInputs |
| shCoefficients.errorMap | `Covariance` (matrix) | `Cov` | option | TooManyInputs |
| shCoefficients.vdkApply | `Index` | `Idx` | option | TooManyInputs |
| shLowLevel.neqCombine | `Covariance` (logical) | `ReturnCov` | option | TooManyInputs |
| shLowLevel.backgroundErrorCov | `Shrink` | `Shrinkage` | option | removedName (`shLowLevel:backgroundErrorCov:removedName`) |
| shSeries.backgroundErrorCov | `Shrink` | `Shrinkage` | option | removedName (`shSeries:backgroundErrorCov:removedName`) |
| shLowLevel.compareSeries | `MatchTolerance` | `Tolerance` | option | TooManyInputs |
| shSeries.compare | `MatchTolerance` | `Tolerance` | option | TooManyInputs |
| shLowLevel.kalmanChain | `SecondNoise` | `SecondSigma` | option | TooManyInputs |
| shSeries.kalman | `SecondNoise` | `SecondSigma` | option | TooManyInputs |
| shLowLevel.hydroExtremeIndex | `Mode` | `Method` | option | TooManyInputs |
| shLowLevel.leakageDataDriven | `Method` | `Variant` | option | TooManyInputs |
| shSeries.leakageDataDriven | `Method` | `Variant` | option | TooManyInputs |
| shLowLevel.downloadData | `Pause` | `PauseSec` | option | removedName (`shLowLevel:downloadData:removedName`, before any network or disk access) |
| shLowLevel.downloadData | `Retries` | `RateLimitRetries` | option | TooManyInputs |
| shLowLevel.safeMove | `Pause` | `BaseDelay` | option | TooManyInputs (safeMove has no option `Pause` prefixes) |

#### Output fields

| function | old | new | kind | what an old call does now |
|---|---|---|---|---|
| shLowLevel.readTN13 | `t0`, `t1` | `epochStart`, `epochStop` | field | absent |
| shLowLevel.readTN13 | `epoch` | `epochs` | field | absent |
| shLowLevel.readTN13 | `sigC10`, `sigC11`, `sigS11` | `sigmaC10`, `sigmaC11`, `sigmaS11` | field | absent |
| shLowLevel.estimateDegree1 | `t0`, `t1`, `epoch`, `sigC10`, `sigC11`, `sigS11` | `epochStart`, `epochStop`, `epochs`, `sigmaC10`, `sigmaC11`, `sigmaS11` | field | absent |
| shLowLevel.readTN14 | `epoch` | `epochs` | field | absent |
| shLowLevel.readMascon | `epoch` | `epochs` | field | absent |
| shLowLevel.readMascon | `name` | `file` | field | absent |
| shLowLevel.readLoveNumbers | `info.source` | `info.file` | field | absent |
| shLowLevel.readSINEX | `sigma` (Only = "estimate" path) | `sig` | field | absent |
| shLowLevel.neqConvert | conversion of a `sigma` field | `sig` (converted as before) | field | a `sigma` field is passed through unconverted |
| shLowLevel.gridScaling | `info.epochs` (a count) | `info.nEpochs` | field | absent |
| shLowLevel.combineCenters | `info.s2` | `info.sigma2` | field | absent |
| shLowLevel.combineCenters | `info.weights` | `info.w` | field | absent |
| shLowLevel.kalmanFilter | `negLogLik` | `minus2LogLik` | field | absent |
| shLowLevel.regionalKalman | `negLogLik` | `minus2LogLik` | field | absent |
| shLowLevel.seaLevelBudget | `annualPhase` | `annualPhaseDay` | field | absent |
| shLowLevel.twsChain | `amplitude` | `annualAmp` | field | absent |
| shLowLevel.twsChain | `phase` [rad] | `annualPhaseDay` [day of year] | field | absent |
| shLowLevel.oceanChain | `ampAnnual` | `annualAmp` | field | absent |
| shSeries.trendBreaks | `F`, `pValue` | `FC`, `pValueC` | field | absent |

#### Input fields

| function | old | new | kind | what an old call does now |
|---|---|---|---|---|
| shCoefficients.addDegree1 | TN-13 struct with `epoch`, `sigC10`, `sigC11`, `sigS11` | `epochs`, `sigmaC10`, `sigmaC11`, `sigmaS11` (what readTN13 returns) | input field | `MATLAB:nonExistentField` (the fallback to the old fields is gone; noEpoch still fires first for an object without epoch) |
| shCoefficients.applyTN14 | TN-14 struct with `epoch` | `epochs` (what readTN14 returns) | input field | `MATLAB:nonExistentField` |

#### Functions and methods

| function | old | new | kind | what an old call does now |
|---|---|---|---|---|
| shLowLevel | `shLowLevel.gravisDataFolder()` | `shLowLevel.shippedGravisFolder()` | function | deleted: `MATLAB:undefinedVarOrClass` |
| shClimatology | `clim.eval(epoch)` | `clim.evalAt(epoch)` | method | deleted: `MATLAB:noSuchMethodOrField` |

#### Behaviour changes (D-002, D-003, D-007, D-009)

| function | old | new | kind | what an old call does now |
|---|---|---|---|---|
| shLowLevel.standardChain, shLowLevel.obpChain | `rep.version` the string "<Name> <Version>" | `rep.version` the `shLowLevel.version()` struct (Name, Version, Date, Root, Provenance), as gravisRegionChain/twsChain/oceanChain | behaviour (D-002) | code treating it as text fails (e.g. `contains(rep.version, ...)`: `MATLAB:string:MustBeCharCellArrayOrString`); use `rep.version.Name`, `rep.version.Version` |
| shLowLevel.obpChain, shLowLevel.oceanChain | `rep.steps` a column (K,1) | `rep.steps` a row (1,K), as every other chain | behaviour (D-002) | same contents, transposed |
| shLowLevel.obpChain, shLowLevel.oceanChain | `Quiet` default `true` | `Quiet` default `false`, as every other chain | behaviour (D-003) | a call without `Quiet` now prints its progress; pass `Quiet = true` for silence. `Quiet = false` prints gravisL2B's stages once (before: twice) |
| shLowLevel.gridHandover (internal helper of the toGrid bridges) | `gridHandover(Z, lat, lon, units, latType, quantity, productType, name, epoch, c00, history, nmax, nmin)` | `gridHandover(Z, lat, lon, meta)`, `meta` a struct with exactly the fields `units`, `latType`, `quantity`, `productType`, `name`, `epoch`, `c00`, `history`, `nmax`, `nmin` | behaviour (D-007) | 13 positionals: `MATLAB:TooManyInputs`; a META with a field missing or unknown: `shLowLevel:gridHandover:badMeta`. toGrid output unchanged (isequaln vs bd9af738) |
| shSeries (object-array form) | `shSeries(arr, Name=Value ...)` options silently ignored | options refused | behaviour (D-009) | `shSeries:shSeries:badInput`. The constants, tide system, names, sigmas, epochs and ProductType come from the shCoefficients elements; use the raw-stack form `shSeries(Cs, Ss=..., Epochs=..., ...)` to set them |

## [10.7.0] - 2026-12-05 - one behaviour where three copies differed

A MINOR release: the three copied blocks the readability review of
10.4.0 found behaving differently (C-018, C-019, C-021) now behave
alike, as ruled 2026-12-05 (CLAUDE.md 6.1). Each changes behaviour
only where its copies disagreed.

### Changed
- **One day-of-year convention (C-021).** Day d of year y spans
  [y + (d-1)/D, y + d/D], D = 365 or 366 (private `dayOfYearToYear`).
  parseGraceFilename's GRACE names now give `epochStart`/`epochStop`
  at the start of the first and the end of the last day (before: their
  middles, half a day inside); ITSG daily names span their day (before:
  the middle +- 0.5/365.25). The mid-epoch is
  (epochStart + epochStop)/2 in parseGraceFilename and gravisL2B alike,
  so a GSM file and GravIS agree on it to the bit. Mid-epochs move by
  rounding only, except for spans across a leap/common year end:
  +-1.87e-6 yr (59 s). Monthly names are unchanged.
- **One normal-equation reader (C-018)** for neqCombine,
  neqAddCoefficients and regionalNEQ (private `normalEquation`): a
  readSINEX result of kind "NEQ" wins over fields N/b (neqCombine
  preferred N/b); wsos and nobs are read each on its own and are NaN
  when absent or empty (neqAddCoefficients took them only in pairs); an
  M without kind "NEQ", e.g. a COVA covariance, is never read as a
  normal matrix (regionalNEQ accepted it; it now raises
  `missingInput`).
- **One fetch-verify-swap (C-019)** for the six download lanes
  (private `fetchVerifySwap`): a file on disk is skipped and not read
  unless Update; a missing mirror file warns `mirrorMissing` in every
  lane; failure entries read "NAME (identifier): message" and warnings
  "NAME: message"; a failed refresh keeps the old file, checks it again
  and warns `updateFailed` (now also in the TN and ITSG lanes); every
  lane prints "fetching|updating NAME ..." before a transfer. TN no
  longer re-reads a skipped file.

### Tests
- 12 `testU107*` tests (C-018 4, C-019 5, C-021 3), each failing on
  10.6.1; testRobustness' TN download test and one regionalNEQ test
  follow the new behaviour (fast tier 606 -> 618).

## [10.6.1] - 2026-12-05 - the open items of the readability review

A PATCH release: the three items the readability review of 10.4.0
left open that need no decision (CLAUDE.md 4.6).

### Fixed
- `kalmanChain(..., Smoother = false, StoreCov = "full")` failed with
  MATLAB:nonExistentField: the no-smoother branch read the diagonals
  `dPf`, which kalmanFilter keeps only for "diag" and "matfile". It now
  takes diag(Pf) for "full", which is the same vector element for
  element, so all three stores give the same series to the last bit.
- `buildCondFun`: Kvas (2019, p. 34, below eq. 2.120) chooses the
  taper exp(-psi/psi0) with a half-width of about 1100 km, so his psi0
  is 1100/ln 2 = 1587 km. The help example now passes
  `Psi0Km = 1100/log(2)`; the help says `Psi0Km = 1100` would be a
  762 km half-width.
- The Kvas (2019) thesis is cited under its title, "Estimation of
  high-frequency mass variations from satellite data in near
  real-time" (doi:10.3217/978-3-85125-771-7), in six helps.

### Changed
- `readSHM` takes `Nmax = []` for no truncation, like NaN, as readDDK
  and readLoveNumbers do since 10.6.0.

### Tests
- `testKalmanChainFilterOnlyStoresAnyWay` (fails on 10.6.0); the
  readSHM test checks `Nmax = []` (fast tier 605 -> 606).

## [10.6.0] - 2026-12-05 - WP28: interface consistency

A MINOR release: WP28 of the readability review of 10.4.0, the Medium
interface items (`tools/dev/readability_review/REPORT_10.4.0.md`;
CLAUDE.md 4.6 and 6.1). Renamed names keep working until 11.0.0 and
warn `<package>:<function>:deprecatedName`; new checks reject only
calls that already failed or were silently ignored. With the default
options every result is unchanged.

### Changed (old name deprecated, removed in 11.0.0)
- compareSeries and `shSeries.compare` `MatchTolerance` -> `Tolerance`
  (default still 0.02 yr); the fixed 0.05 yr of `minus` and
  basinScaling is stated (A-015).
- hydroExtremeIndex `Mode` -> `Method`; leakageDataDriven and
  `shSeries.leakageDataDriven` `Method` -> `Variant`: `Algorithm`/
  `Method` choose the compute path, `Mode` the output shape (R2, A-016).
- kalmanChain and `shSeries.kalman` `SecondNoise` -> `SecondSigma`; the
  noise options say "sigma" or "covariance" first (A-017).
- `shLowLevel.gravisDataFolder` -> `shLowLevel.shippedGravisFolder`, the
  frozen copies shipped with the toolbox, not the pool's GravIS folder
  (A-018).
- downloadData `Pause` -> `PauseSec`, `Retries` -> `RateLimitRetries`;
  safeMove `Pause` -> `BaseDelay` (A-019).
- `shClimatology.eval` -> `shClimatology.evalAt` (A-027).
- New output fields beside the old: combineCenters `sigma2`/`w` (A-020),
  `shSeries.trendBreaks` `FC`/`pValueC` (A-028).
- obpChain/oceanChain raise `noKn`, like the other chains; the
  identifier was `missingKn` before 10.6.0 (A-031). An identifier cannot
  carry an alias: code that catches `missingKn` must change.

### Added
- `GravisFolder=` on gravisL2B, twsChain, greenlandChain and
  antarcticaChain beside the positional folder; two different folders
  raise `twoGravisFolders` (D-001).
- obpChain/oceanChain `GM` and `R` options with the former literals as
  defaults (D-004). taylorDiagram `Ax` (D-005).
- `shSeries.compare` and `shCoefficients.compare`/`spectrum`/`triangle`
  declare the lane options instead of passing `varargin` on (D-008);
  `shSeries.leakageDataDriven` forwards `Algorithm`,
  `shSeries.climatology` forwards `HuberK` and `MaxIter` (D-011).

### Fixed (calls that were already wrong now say so)
- shSeries' raw-stack form checks the sigma stacks and `Names`
  (`badSigma`, `badNames`; D-010).
- `arguments` blocks for legendreALF (latitude within +-pi/2, so
  degrees are refused), shEvalGFCT and shSpectralCrossover (D-013).
- shSynthesisDeformation and seaLevelFingerprint raise their documented
  `missingLoveNumbers` when kn/hn/ln are absent (D-014).
- Every bare `assert` has a documented identifier (D-017).
- readDDK and readLoveNumbers take `Nmax` [] or NaN for no truncation
  (D-018). plotSHSpectrum refuses `Units` other than "mm"/"m" (A-034).
- demo_shAnalysis checks the case ids before the first case runs
  (D-020).

### Documented, unchanged until 11.0.0
- The chains' `rep.version`/`steps` shapes (D-002), obpChain/oceanChain
  `Quiet=true` and `SpanEnd` (D-003), gridHandover's positional inputs
  (D-007), the options of shSeries' object-array form (D-009),
  readSINEX's deprecated `sigma` (D-021), and the `Mask`, coast-buffer
  and `Units` meanings (A-032, A-033).

### Tests
- 29 `testWP28*` tests in testContract (fast tier 576 -> 605).

## [10.5.0] - 2026-12-05 - WP27: one name per quantity

A MINOR release: WP27 of the readability review of 10.4.0
(`tools/dev/readability_review/REPORT_10.4.0.md`, A-001 ... A-012;
CLAUDE.md 4.6 and 6.1). One quantity, one name. Every old name still
works in 10.5.x: an old option warns `<package>:<function>:deprecatedName`
and is used as the new one; an old output field stays beside the new
one with the same value. The old names are removed in 11.0.0. With the
default options every result is unchanged.

### Changed (old name deprecated, removed in 11.0.0)
- Options, toolbox-wide PascalCase (decision R1): `rho_water` ->
  `RhoWater`, `rho_ave` -> `RhoEarth` (kernelFactors, shSynthesis,
  shSynthesisGradient, shAnalysisGrid, seaLevelFingerprint and the
  shCoefficients/shSeries methods); bprCompare `G` -> `Gravity`;
  normalFieldCS and `subtractNormalField` `a`/`f`/`omega` ->
  `SemiMajorAxis`/`Flattening`/`AngularVelocity` (A-002, A-003).
- shGaussianWeights and shGaussianFilter: the radius in km is
  `RadiusKm`; `R` was km here and m everywhere else (A-001).
  shGaussianFilter now has an arguments block.
- designFilter `Kaula` -> `KaulaRMS`, the RMS constant K itself, not
  shAnalysisGrid's multiplier (A-004).
- synthesisPoints accepts `"gravity_disturbance"`/`"gravity_anomaly"`
  like every other synthesis function; `"disturbance"`/`"anomaly"`
  warn (A-005).
- `Index` -> `Idx` (readSINEX, errorMap, vdkApply); errorMap
  `Covariance` -> `Cov`; neqCombine's logical `Covariance` ->
  `ReturnCov` (A-006, A-007).
- backgroundErrorCov and `shSeries.backgroundErrorCov` `Shrink` ->
  `Shrinkage`, the convex blend buildNoiseCov and tvANSFilter call by
  that name (A-008).
- Output fields: `minus2LogLik` beside `negLogLik` (kalmanFilter,
  regionalKalman; A-009); readTN13 `epochStart`/`epochStop`/
  `sigmaC10`/`sigmaC11`/`sigmaS11` (A-010), as estimateDegree1;
  `epochs` for the epoch vectors of readTN13/readTN14/readMascon,
  gridScaling `info.nEpochs`, `file` in readMascon and readLoveNumbers
  (A-011); `annualAmp` in twsChain and oceanChain and `annualPhaseDay`
  (day of year of the annual maximum, seaLevelBudget's convention) in
  twsChain and seaLevelBudget (A-012). `addDegree1`/`applyTN14` read
  the new fields and still accept a struct with only the old ones.

### Tests
- 23 `testWP27*` tests in testContract: each deprecated name warns
  with its identifier, exactly once through a class method, and gives
  the identical result; each new field equals the old one (fast tier
  553 -> 576).

## [10.4.4] - 2026-12-05 - WP26: shared helpers and splits

A PATCH release: WP26 of the readability review of 10.4.0
(`tools/dev/readability_review/REPORT_10.4.0.md`, CLAUDE.md 4.6). Code
moves into private helpers and local functions with the expressions
unchanged. No interface, output, warning or error changes; a
before/after probe of 1141 calls on the changed functions was
`isequaln` throughout.

### Changed
- New private helpers replace the copied blocks: `synthesizeEwhStack`
  (obpChain, oceanChain, gravisRegionChain), `resolveLeakageFilter`
  (leakageCorrect, leakageDataDriven, gridScaling), `resolveBasinFile`,
  `harmonicDesign` (C-016, C-017); `writeSidecar`, `ternary` (12
  copies), `climatologySeries`, `maskGridPoints`, `gridRecords`
  (C-018, C-003); `retryOptions` (9 copies of the retry forwarding,
  C-019); `daysInYear` (gravisL2B, addGADFolder; C-021). Each caller
  still raises its own error identifier and message.
- Long functions are split into named local steps (C-001 ... C-015):
  shReadGFC (McCabe 113 -> 8), regionalKalman (55 -> 13), kalmanChain
  (53 -> 15), kalmanFilter (44 -> 16), regionalBasis (45 -> 9),
  combineCenters (41 -> 10), readSINEX (47 -> 8), fetchICGEM (43 -> 8),
  shSeries' constructor (23 -> 2) and removeGIA (21 -> 7), and the
  others the report names.
- `shClimatology`'s accessors pass their sigma row explicitly; the row
  is no longer found by matching the display labels (C-020).
- `standardChain` drops an unused local.

### Not done (each would change behaviour; a later decision)
- The mirror-verify-swap blocks of the six download lanes differ in
  their messages, warnings and re-verification; they stay separate
  (C-019).
- The two decimal-year conventions of parseGraceFilename and gravisL2B
  stay as they are (C-021); the N/b normalisers of neqCombine,
  neqAddCoefficients and regionalNEQ stay separate (C-018).
- Still above McCabe 15 after the report's cuts: downloadData (37),
  fetchITSG (32), shSynthesis (23), hydroExtremeIndex (20),
  setup_shAnalysis (20).

## [10.4.3] - 2026-12-04 - WP25: internal renames

A PATCH release: WP25 of the readability review of 10.4.0
(`tools/dev/readability_review/REPORT_10.4.0.md`, CLAUDE.md 4.6). It
renames positional arguments, local variables and options of private
functions. No name a caller passes changes, and no numerical result
changes.

### Changed
- Latitudes and longitudes in degrees are `latDeg`/`lonDeg` in
  `shCoefficients.synthesis`, `shCoefficients.analysis`,
  `shClimatology.amplitudeMap`, `shLowLevel.shSynthesis` and
  `shLowLevel.shAnalysisGrid` (they were `latVec`/`lonVec`); the help
  gains Inputs rows with [deg] and the outputs `lat`/`lon` carry [deg]
  (A-013).
- `buildNoiseCov`, `buildSignalCov` and `vceRescale` call the noise
  covariance `noiseCov`; `N` is the normal matrix everywhere else in the
  estimation lane (A-021).
- `legendreALF`'s argument is `latRad`, the only latitude in radians
  (A-023). `eofSeparate`'s residual stack is `resid`; `R` is the
  toolbox's radius (A-024).
- `oceanRMS`'s local helper is `openOceanPoints`; it no longer shares
  its name with the public `shLowLevel.erodeMask` (A-026).
- `shReadGFC`'s bulk parser uses readable names (`recordKeys`,
  `groupValues`, `groupWidths`, `iKey`, `nCols`, `groupText`,
  `lineWidths`, `uniqueWidths`, `firstEpochCol`, `nRec`), and the fast
  and the line parser test ICGEM 2.0 through one local function,
  `isIcgem2Format` (A-030).
- The private `webFetch` takes declared options (`Timeout`, `Proxy`,
  `MaxTries`, `BaseDelay`, `Stream`) instead of a positional timeout and
  proxy followed by `varargin`; its help says that a proxied download
  makes one attempt and uses only `Timeout` (D-019).
- Private download options: `fetchICGEM` `Pause` -> `PauseSec`, `List`
  -> `Catalogue`; `fetchGAX` `Listing` -> `FileList`. `downloadData`'s
  own options are unchanged; they follow in WP27/WP28 (A-019, the
  private part).

## [10.4.2] - 2026-12-04 - WP24: help that was incomplete

A PATCH release: WP24 of the readability review of 10.4.0
(`tools/dev/readability_review/REPORT_10.4.0.md`, CLAUDE.md 4.6). It
changes help text, comments and message strings only. No numerical result
changes.

### Changed
- Missing Inputs sections and units added (E-035, E-037, E-046):
  `shSynthesis`, `shSynthesisGradientTensor` and `synthesisPoints` (GM in
  m^3/s^2, R in m, geocentric latitudes in degrees), `shEvalGFCT` (the
  MODEL fields it reads), the six spectral helpers, `poleTideConvert`,
  `vceRescale`, `threeCorneredHat`, `fitDeterministicModel`,
  `basinDeconvolve` (the fields of `op`). Options that were listed under
  Inputs as `opts.X` now sit in an Options section with their defaults
  (`tvANSFilter`, `mcPropagate`, `writeGFC`, `runAllTests`,
  `synthesisMatrix`, `shSynthesisDeformation`).
- Epochs carry their unit and time scale (E-033): `shClimatology.eval`,
  `shCoefficients.evalAt`, `readSINEX` (NaN with `Only="estimate"`),
  `poleTideConvert`. `parseGraceFilename` states what `epochStart` and
  `epochStop` mean for each file-name convention (E-043).
- `shClimatology` documents its read-only properties, including the row
  layout of `coefSigma`, and `amplitudeMap` has a clean syntax (E-032).
- `shSeries`: `estimateDegree1` states the lane's options, defaults and
  the OceanModel bias, with an example that defines `kn` and `ocean`
  (E-027); `write`'s example writes one epoch (E-028); `applyTN14`,
  `addDegree1` and `applyDDK` document `tn` and `W` (E-029, E-030);
  `regionalBasis`, `basinKernel` and `sensitivityKernel` say they use the
  lane's R of 6378136.3 m, not `ts.R` (D-012).
- One symbol, one meaning inside each help (A-022, A-025): the VAR
  transition is `Phi_1`, the basis map `B.T`; `shIndex`'s field `Lmax`
  is the Nmax of the rest of the toolbox, `minDegree` the `Nmin` option.
  `kalmanFilter`'s output `B` is the (pP x pP) companion transition
  matrix (it was described as a pP x P selection matrix).
- Each synthesis function states its own `Nmin` default and that they
  differ (0, 1 or 2) (D-015). `StoreCov` lists exactly the values each of
  `kalmanFilter`, `kalmanChain` and `regionalKalman` accepts (D-016);
  `kalmanChain`'s `NoiseCov` states the P x M rule (E-038).
- `buildCondFun`: `Psi0Km` is the e-folding distance psi0 of
  exp(-psi/psi0); the half-width is psi0 ln 2 (E-039). `kn` inputs state
  their size and that `kn(1)` is degree 0 (E-040).
- Stale download advice replaced by `shLowLevel.downloadData` calls in
  `readLoveNumbers`, `readDDK` (help and the `notInPool` message) and the
  ICGEM catalogue note (E-041).
- Examples that would not run rewritten (E-042): `readGrid`,
  `seriesFiles`, `seaLevelBudget`, `leakageCorrect` (now the regularised
  call), `obpChain`, `vdkApply`, `synthesisPoints`, `diffSpectrum`,
  `shCoefficients.vdkApply`.
- Meanings stated: `readSHM` returns GM/R as NaN when absent (E-044);
  `writeGrid` and `downloadData` options (E-045); `basinScaling` option
  casing in help and messages (E-046); `oceanChain` `SeparateCirculation`
  and `lamModes`, `seaLevelFingerprint` S in m (E-047); `legendreCached`
  memory per entry, (nmax+1)^2 x numel(lat) x 8 bytes, up to 4 entries
  (E-048); `shAnalysisGrid`'s quantity list, `shSynthesisGradient` DQ
  fields, `vdkApply` `cholOK`, `kernelFactors` Height, `legendreALFDeriv`
  as the closed-form identity (E-036).
- Internal labels in user help (WP numbers, "HANDOVER D1", "A34", plan
  files not in the repo) replaced by what they mean (B-001); References
  sections with full citations; Kurtenbach (2012) is a single-author
  thesis (B-003); the twsChain ring-order comment (B-004); the
  shSynthesis parity comment beside its code (B-005); compareSeries says
  it does not unify GM/R, unlike compareSolutions (D-006).
- Provenance strings printed by `demo_shAnalysis`, written by
  `writeGFC` and returned by `shLowLevel.version` no longer name a stale
  model (B-006).
- README: the opt-in test list carries no count; "What is new" is
  retitled "Selected headlines (v3.0.0 - v5.27.0)" (E-034).

### Moved out of the help (B-002)
Benchmark history, kept here verbatim in substance:
- `shSynthesis` Method: FFT ran 1.40x faster at nmax 60 / 1 degree on A8
  (the reduction alone); on MATTHIASPC the whole call was 0-14 percent
  faster with "direct" across 13 sizes from nmax 30 / 1 degree to
  360 / 0.5 degree (v5.12.2). The row claimed "5-20x" until v5.5.0
  without a measurement.
- `synthesisPoints`: "clenshaw" was faster than "direct" at every point
  count measured - P = 1..2000 at nmax 60 and 120, P = 1..200 at nmax
  360 (benchPointsCrossover; 2.0x at the narrowest margin, 34x at one
  point). The default ClenshawFrom was 150 until v5.1.1, the crossover of
  the numpy prototype (tools/dev/validate_points_clenshaw.py), which does
  not hold in MATLAB. Re-measure with benchPointsCrossover before changing
  the default on a new machine.
- `filterSpec`: before v5.7.0 eight functions parsed the filter
  vocabulary separately and disagreed (twsChain turned "gaussX" into NaN
  results without error; oceanChain and obpChain read any text as a
  Gaussian; four chains accepted a negative radius as no filter).

### Found, not changed here
- `kalmanChain(..., Smoother=false, StoreCov="full")` reads `filt.dPf`,
  which `kalmanFilter` fills only for "diag" and "matfile" (inferred from
  the code, not run). Outside a text-only WP; recorded in CLAUDE.md 4.6.

## [10.4.1] - 2026-12-04 - WP23: help that was wrong for the user

A PATCH release: WP23 of the readability review of 10.4.0
(`tools/dev/readability_review/REPORT_10.4.0.md`, CLAUDE.md 4.6). It
changes help text, comments and error messages. The one executable
change is in `setup_shAnalysis`, whose help promised a behaviour the code
did not have. No numerical result changes.

### Fixed
- README and Contents quick starts (E-001): they failed as typed. They
  now download with `shLowLevel.downloadData` and read with
  `shSeries.fromFolder` from where the downloads land. `B` is defined
  before `basinAverage`, and the model series is marked "by hand".
- `setup_shAnalysis` (E-007): a given `DataPool` now answers the
  summary's pool probes, as the dry run already did. An environment
  variable `DATAPOOL` no longer overrides the pool passed to the call.
  The help says that later calls still resolve the pool themselves.
- Wrong units or meanings in the help:
  - `gravisRegionChain` `rep.trendGrid` is in m/yr, not cm/yr (E-021).
  - `GroundNoise` is a standard deviation, not a variance, in the help
    and in the `missingLoveNumbers` message of `regionalProcessModel`
    (E-009).
  - `basinAverage` `Ridge` is relative (E-003).
  - `diffSpectrum`'s amplitudes are the dimensionless degree RMS, and
    `ncross` starts at degree 2 (E-020).
  - `tvANSFilter` fills `op.Xfres` itself (E-019).
  - `plotBasinSeries` takes `avgHat`, not `out.c` (E-025).
- Silent wrong use made visible:
  - the `fan` radii and six other Inputs lists are now in signature
    order (E-002);
  - `basinAverage` with `Deconvolve` uses the data stored in `Op`, not
    the object's own (E-004);
  - `toGrid` and `map` default to geodetic latitudes, unlike `synthesis`
    (E-005).
- Examples that did not run:
  - `buildCondFun`: `kn` is a field of the Love-number struct (E-010).
  - `regionalBasis`: `vecFromCS` (E-011).
  - `greenlandChain` and `antarcticaChain`: the latitude-band ocean mask
    their own help warns against, and an undefined `kn` (E-023).
- Stale or false statements:
  - `downloadData("gravis")` does not feed the chains on its own (E-014).
  - `info.missing` also holds failed months (E-015).
  - `safeMove` is the swap step of every download lane (E-018).
  - `writeGrid` reads back with `readGrid` (E-017).
  - GAD and GAA land in `series/GAX/<product>` (E-022).
  - `leakageCorrect` takes no weight vector (E-026).
  - `demo_shAnalysis` returns no failure report (E-006).
  - `regionalBasis` `missingRegion` (E-012).
  - README layout: setup downloads nothing (E-008).
- `shReadGFC` has one Outputs list instead of two that disagreed, plus
  Inputs and See also (E-016).
- `rtsSmoother`: the `filt` requirement is back under Inputs (E-013).
  `greenlandChain`: a broken sentence (E-024).
- `kalmanChain` and `bridgeGaps` say that their scale, offset and sigma
  fields map in opposite directions (A-014).

### Tests
- Unchanged (594 runs; fast tier 553).

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.4.0] - 2026-12-04 - dLOD on the IERS nominal day; Q1 and Q5 of the numerics review answered

A MINOR release: a new option `DayLength` on
`shLowLevel.rotationExcitation` and `ts.excitation`, and `Omega` is
deprecated. Q5 of the numerics review of 9.3.1 is answered from the
IERS Conventions (2010), version 1.3.0, supplied by Matthias.

### Changed
- `rotationExcitation` and `ts.excitation`: dLOD = L0 chi3 with
  L0 = 86400 s, the nominal length of day of the IERS Conventions (2010):
  - the Glossary defines the length of day as the difference between
    the duration of a day as measured by UT1 and 86400 SI s;
  - Section 7.1, eq. 7.21, gives m3 = -chi3 as the fractional variation
    in the rotation rate.
- The scale was the sidereal period 2 pi / Omega = 86164.1 s, after
  ESMGFZ's Product Description (Dobslaw & Dill 2019, eq. 2.8). Every
  dLOD and `info.lodScale` grows by 0.274 percent; chi1, chi2 and chi3
  are unchanged.

### Added
- Option `DayLength` (default 86400) [s], the L0 that dLOD scales with.

### Deprecated
- Option `Omega`. Given, it still sets L0 = 2 pi / Omega, the scale
  before this release, and warns
  `shLowLevel:rotationExcitation:omegaDeprecated`. It will be removed
  in the next MAJOR release.

### Tests
- `testRotationExcitationIERS2010AndLengthOfDay` is re-pinned to
  L0 = 86400 s, from `tools/dev/validate_excitation.py` CLAIM 5, which
  now uses the IERS scale. The test also checks `DayLength` and the
  deprecation warning.
- The test count is unchanged (594 runs).

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.3.0] - 2026-12-04 - WP22: measured speed-ups, and the leakage items left by WP21 (numerics review of 9.3.1)

A MINOR release (WP22, approved 2026-12-04): new `Algorithm` options on
gridScaling and leakageDataDriven (the 6.2.0 precedent) and a new `R`
option on oceanRMS. Speed-ups P-002 and P-003 at rounding level, as
approved, measured on the rebased code (one run each, R2026a,
MATTHIASPC): gridScaling 7.2x-12.7x, leakageDataDriven 10.3x-14.3x,
tvANSFilter 2.2x-2.6x per call.

### Changed
- `shLowLevel.gridScaling` and `shLowLevel.leakageDataDriven` build the
  chain analysis -> filter -> synthesis once per call, as the per-order
  operator `shLowLevel.leakageCorrect` has used since 6.2.0, instead of a
  full `shAnalysisGrid` + `shSynthesis` per epoch (P-002). Both take
  `Algorithm = "auto" | "operator" | "chain"` (default `"auto"`) and report
  `info.algorithm`; `"chain"` is the per-epoch path and is `isequaln` to the
  functions before this release (k, fHat and every info field). Measured on
  a 1-degree grid, nmax 89, Gaussian 300 km, R2026a, one run each:
  gridScaling max |dk| 1.8e-15 (max |k| 2.29), the same NaN pattern,
  0.743 -> 0.104 s at T 24 (7.1x), 1.741 -> 0.171 s at T 60 (10.2x),
  3.580 -> 0.297 s at T 120 (12.1x); leakageDataDriven leakageOnce 9.1e-16
  and fHat 1.2e-15 relative, 2.257 -> 0.245 s at T 24 (9.2x),
  5.627 -> 0.412 s at T 60 (13.7x), 11.285 -> 0.825 s at T 120 (13.7x).
  A W struct (DDK, `designFilter`) couples coefficients, so `"auto"` keeps
  the chain for it, and `"operator"` refuses it with the new identifiers
  `shLowLevel:gridScaling:noOperator` and
  `shLowLevel:leakageDataDriven:noOperator`. The default changes the
  rounding, so this is the documented-option-added case (MINOR by the 6.2.0
  precedent; WP22 is recorded as PATCH in CLAUDE.md, see the report).
- The chain helpers moved out of `leakageCorrect` into the private
  `+shLowLevel/private/leakageChain.m`, which all three functions call (one
  copy, A17). `leakageCorrect` is bitwise what it was: field and info
  `isequal`/`isequaln` for `Algorithm` "auto", "operator" and "chain".
- `shLowLevel.tvANSFilter` on the block path applies W_t and forms the
  posterior sigma for all months of a block in one product instead of
  one month at a time (P-003). Rounding level: Xfres 2.4e-16 to 4.7e-16
  of its maximum, sigma 2.5e-16 to 3.3e-16, Xf 0.9e-16 to 1.4e-16, at
  Lmax 60/96/120, T 180/200/250. The loops run 4.9x to 5.8x faster and
  the call 2.1x to 2.6x (0.206 -> 0.079 s, 0.471 -> 0.229 s,
  0.792 -> 0.332 s). The full (`Blocks = "off"`, constrained) path is
  unchanged.

### Fixed
- `shLowLevel.leakageCorrect`: a "discrepancy" stop returns the iterate
  whose residual met Tau * NoiseLevel, not the one after it (Morozov;
  numerics review 9.3.1, Low N, probe N_g5_2). Probe case: 0.205 m -> 0
  from m_0; with 2 % noise (k* = 7) basin-mean error -0.0151 -> -0.0186,
  field RMS error 0.1822 -> 0.1693. The step and maxIter stops are
  bitwise unchanged. On the GravIS Greenland audit cache: headline
  -225.68 -> -225.64 Gt/yr (6371 km area), wrong-noise control
  -201.00 -> -202.55.
- `shLowLevel.leakageDataDriven`: for a W struct (DDK, designFilter) the
  deviation integral filters the deviation field itself instead of the
  Rbar shortcut, which assumes a self-adjoint filter (probe
  C_g5_leakageDataDrivenDeviationRbarForm): DDK3 deviationOnce 2.5e-3
  relative, fHat 1.1e-4 of max; two more chain applications per epoch
  (0.35 -> 0.62 s on the probe case). Isotropic filters bitwise
  unchanged.
- `shLowLevel.oceanRMS` erodes on R = 6378136.3 m (new option `R`, the
  evalMask/erodeMask default) instead of 6371 km; `shLowLevel.bprCompare`
  reports `distanceKm` on 6378.1363 km (x 1.00112). oceanRMS at 1000 km
  on a 1-degree grid: 20904 -> 20920 pixels, RMS -2.6e-4 relative.

### Documentation
- leakageCorrect help and the guide's Greenland chapter: chain Gt figures
  scaled by (R/6371 km)^2 = 1.0022415 (-259.8 -> -260.4, -240.2 ->
  -240.7, -242.5 -> -243.0, -224.6 -> -225.1; percentages to match);
  -201.0 -> -203.0 (scaled, plus the discrepancy fix); the V4c recipe
  integrates on R.

- README: the "independent 2026-08 audit" sentence is history and is
  restored to that audit's own numbers (-225.7 vs -224.6 Gt/yr); 10.2.0
  had rewritten its headline to the new chain value.

### Tests
- testCorrectness +6:
  - `testGridScalingOperatorIsTheChain`;
  - `testLeakageDataDrivenOperatorIsTheChain`;
  - `testTvANSBatchedIsThePerMonthLoop`;
  - `testLeakageCorrectDiscrepancyReturnsTheTestedIterate`;
  - `testLeakageDataDrivenDeviationIsDirectForAWStruct`;
  - `testOceanRMSAndBprCompareUseTheEvalMaskRadius`.
- `testLeakageCorrectChainIsItsCapturedSelf`: the discrepancy case is held
  to the captured code run one update less.
- 588 -> 594 runs.

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.2.0] - 2026-12-04 - WP21: claims and remaining numerics (numerics review of 9.3.1)

A MINOR release (WP21, approved 2026-12-04): new options `NoiseSigma`
(shAnalysisGrid, shCoefficients.analysis) and `R` (erodeMask). Findings
N-009, N-010, N-023, N-024 (Q2 decided), N-025, N-026 and the Low N items
of CLAUDE.md 4.5. README's Greenland headline follows N-026 (-226.2).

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
- testCorrectness +11, each failing on 10.1.2 and passing here.
- Four existing tests changed: the residRMS captured comparison, the
  89.99 deg sum-rule tolerance 8e-10, testSignalVarianceKaula
  (per-coefficient truth), and the destripe tolerance tightened to 1e-14.
- 577 -> 588 runs.

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.1.2] - 2026-12-04 - WP20: refuse what is not finite or not valid (numerics review of 9.3.1)

A PATCH release (WP20, approved 2026-12-04). The new refusals stop only
inputs that returned silent wrong results, which Matthias ruled bug
fixes. restore and removeGIA convert to the series' GM/R, as ruled
("Go for 1"). DDK degrees above the filter's nmax are zeroed (Q4).
Findings R-001..R-008, R-010, R-011, N-012, N-013, N-017, N-018
(CLAUDE.md 4.5).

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
- testContract +16, testCorrectness +7, testRobustness +1 (realdata:
  `testRestoreCSRGADRealData`); `testDDKRoundTripAndIdentity` re-pinned
  to the zeros.
- Each new test fails on 10.1.1 and passes here. 553 -> 577 runs.

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.1.1] - 2026-12-04 - WP19: readers and time (numerics review of 9.3.1)

A PATCH release (WP19, approved 2026-12-04): the new refusals stop only
calls that returned a wrong month, date or layout, ruled bug fixes by
Matthias ("All approved"). Findings N-007, N-020, N-021, R-003, R-007,
P-001 and the readers' Low items (CLAUDE.md 4.5).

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

### Tests
- 12 added, each failing on 10.1.0:
  - testCorrectness +6;
  - testContract +3;
  - testRobustness +2;
  - testPerformance +1 (`benchEvalGFCTPieceSearch`, speed tier).
- `testRealTN14GSFC` is re-pinned to the MJD dates.
- 541 -> 553 runs.

### New identifiers
- `shLowLevel:shReadGFC:notFullyNormalized`, `shLowLevel:shReadGFC:badLayout`,
  `shLowLevel:icgemDate2Year:badDate`, `shLowLevel:hydroExtremeIndex:notMidMonth`
  (all documented in their help and driven by testContract).

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.1.0] - 2026-12-04 - WP18: uncertainty outputs (numerics review of 9.3.1)

A MINOR release (WP18, approved 2026-12-04): three output fields are new -
`info.noRedundancy` (combineCenters), `model.SigmaCompanion`
(estimateVAR), `info.nEff` (estimateDegree1). No documented call stops
working; the series-minus rule for a sigma-free side was ruled by
Matthias ("All approved"). Findings N-005, N-006, N-008, N-011, N-014,
N-015, N-016, N-019, N-022 (CLAUDE.md 4.5).

### Changed
- **`fitDeterministicModel` ARCorrect is the AR(1) sandwich covariance** (N-005).
  - The covariance is s²·Ni·A'RA·Ni with R(i,j) = r^|i−j| for every column: bias, trend, the seasonal terms, Periods and Breaks.
  - s² = rss / tr(M·R) is unbiased under that noise. r is the Kendall-corrected lag-1 autocorrelation as before, so the `ar1` output is unchanged.
  - The single factor sqrt((1+r)/(1−r)) was right only at zero frequency. Monte Carlo, 40000 series, φ 0.6, T 120, scatter / claimed sigma for [bias trend cosA sinA cosSA sinSA]:
    - before: 1.03, 1.01, 0.73, 0.74, 0.48, 0.49;
    - after: 1.01, 1.01, 1.02, 1.02, 0.985, 0.984.
  - On a typical input the annual sigmas fall to about 0.72× and the semi-annual ones to about 0.49× of the old values. Bias and trend move by about 2 % or less. The documented trend ratio is now 1.01; it was 1.028.
  - The lag runs in sample order: a gap in the epochs is treated as adjacent samples. The help says so.
  - Every caller with ARCorrect moves the same way: `shSeries.climatology`, `trendBreaks`, compareSeries, plotBasinSeries and seaLevelBudget. seaLevelBudget's CLAIM 2 (validate_ocean_validation.py, whose `fit` now mirrors the sandwich) reads 93.0 %; it was 92.8 %.
  - Without ARCorrect the results are bitwise the old ones (`isequal`, 4 option sets).
- **`chi2Quantile` is exact: 2·gammaincinv(p, k/2)** (N-011).
  - Wilson-Hilferty was off by 7.1 % (k 1, α 1e-4), 14.9 % (α 1e-6) and −85 % (p 0.01, k 2).
  - kalmanFilter's QC threshold at QCAlpha 1e-3 is lower by 3.7e-4 relative at dof 100, by 4.0e-5 at 500 and by 7.1e-6 at 1677.
- **`estimateDegree1` sigmas are area-normalised** (N-022; decided "area-normalized").
  - nEff = oceanFraction·(Nmax+1)² independent values is the Shannon number (Simons, Dahlen & Wieczorek 2006). sigma² = rms²·diag(inv(A'A))·nPix/(nEff − 4).
  - The 1°, 2° and 4° sigmas agree to 3.8 %. Before, they scaled as 1/sqrt(nPix): 3.73e-13, 7.67e-13 and 1.48e-12.
  - On the reference problem (nmax 12, 2° grid) sigC10 is 7.8e-12, not 7.7e-13. The values are bitwise unchanged. `info.nEff` is new.
- **Series minus series combines the sigmas** (N-014; rule approved 2026-12-04): an operand without sigmas is exact.
  - Both carry sigmas: their RSS, as shCoefficients.minus. Before, the left operand's sigmas were kept (3 where 5 is right).
  - One side only: that side's sigmas, unchanged. Before, a sigma-free left operand gave none.
  - Neither: none.
  - Subtracting a sigma-free model series (kalmanChain, regionalKalman, standardChain, `ts - model` by hand) keeps the observation sigmas bitwise; kalmanChain and regionalKalman are `isequal` to 10.0.0.
  - Series minus a field is unchanged: it keeps the series' sigmas and does not combine the field's.
- **`kalmanFilter` starts a VAR order p > 1 from the stationary companion covariance** (N-019).
  - estimateVAR returns it as the new field `SigmaCompanion`, the block-Toeplitz [Σ(j−i)] its Yule-Walker solve used. It satisfies S = Bc S Bc' + Qc to 1e-16.
  - kron(I, Sigma0) was not the stationary prior (min eig −2.0). With it, filter + RTS missed the joint adjustment by 0.011–0.041 σ; it now matches to 7e-15.
  - Order 1 is bitwise unchanged (`isequal` on model and filter output).
  - A model without the field (user-built, or regionalKalman's StartCov) still starts from kron(I_p, Sigma0); the help says so.

### Fixed
- `fitDeterministicModel`: dof = nnz(w > 0) − ncol (N-006).
  - With zero weights on half the epochs, the sigmas equal those of the subset fit to 2e-16. Before, they were 0.64× too small.
  - The `fewEpochs` warning counts the weighted epochs.
- `combineCenters`: a centre alone in its month has no redundancy. Its s2 there is now that centre's median s2 over its months with redundancy, or its own climatology-residual variance if it has none. These months are flagged in the new `info.noRedundancy` (C x T) (N-008).
  - Before, s2 collapsed to 1e-300 and the month's RSS sigma was 2.4e-23; it is now 1.8e-9 against 1.17e-9 for the covered neighbours.
  - Fully covered series are bitwise unchanged.
- `shCoefficients.fan` scales its sigmas by Wn(n)·Wm(m), as `shSeries.fan` does (N-016). Before, 440 of 441 sigmas differed, by 0.4–100 %.
- The raw-stack `shSeries` constructor sorts its epochs and permutes Cs, Ss, the sigma stacks and Names alike, as its help promised (N-015). Already sorted input is bitwise unchanged.
- `shSeries.climatology` and `trendBreaks` fit in time order, so a `select` in another order gives the same fit (N-015). The AR sigmas differed by 22 % before. The residual series stays in storage order. Sorted input is bitwise unchanged (`isequal` against the old class).

### Documentation
- The guide text (make_guide.py) follows the sandwich and the exact quantile.

### Tests
- testCorrectness +11, each failing on 10.0.0:
  - `testFitDeterministicModelARCorrectSeasonalMonteCarlo`;
  - `testFitDeterministicModelZeroWeightsAreTheSubsetFit`;
  - `testCombineCentersSingleCentreMonthSigma`;
  - `testChi2QuantileExact`;
  - `testSeriesMinusSeriesCombinesSigmas`;
  - `testCoefficientFanScalesSigmasLikeSeriesFan`;
  - `testRawStackConstructorSortsEpochs`;
  - `testClimatologyARSigmaIndependentOfStorageOrder`;
  - `testEstimateVARCompanionIsStationary`;
  - `testKalmanVAR2EqualsJointAdjustment`;
  - `testEstimateDegree1SigmaGridInvariant`.
- Re-pinned: `testFitDeterministicModelARCorrectTrendMonteCarlo`
  1.028 -> 1.01; `testChi2QuantilePinnedValues` tightened.
- 530 -> 541 runs.

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [10.0.0] - 2026-12-04 - WP17: the four silent wrong results of the numerics review

A MAJOR release (WP17, approved 2026-12-04; 17c "D17c approved"):
plus, minus and the series operations now refuse two fields that state
different tide systems, and the pole tide's C21 option is renamed.
Every row fixes a Critical finding of the numerics review of 9.3.1
(N-001..N-004, CLAUDE.md 4.5); each finding's probe is now a test.

### Changed (breaking)
Every documented call below ran before and now raises. Each of them
returned a result that was off by the permanent tide (IERS 2010 eq.
6.13/6.14: C20 differs by -4.2e-9, up to 0.79 m EWH at nmax 60) or, for
the last one, used an option name that no longer exists.
- `g1 + g2`, `g1 - g2` (shCoefficients) when both state a tide system and
  they differ, e.g. an ITSG or CSR month (`zero_tide`) minus EIGEN-6C4 or
  a GFZ month (`tide_free`): `shCoefficients:operands:tideMismatch`.
- `ts - g` and `ts - ts2` (shSeries) under the same condition:
  `shSeries:minus:tideMismatch`.
- `ts.restore(gax)` when both series state different systems:
  `shSeries:restore:tideMismatch` (the GAX files in the pool state none,
  so the usual GSM + GAD restore is unaffected).
- `shSeries(objArray)`, and so `shSeries.read(...)` and
  `shSeries.fromFolder(...)`, when the elements or files state different
  systems: `shSeries:shSeries:tideMismatch`.
- `shLowLevel.combineCenters({...})` and `ts.combineCenters({...})` when
  two centres state different systems - in the pool CSR RL06 is
  `zero_tide` and GFZ RL06 `tide_free`: `shLowLevel:combineCenters:tideMismatch`.
- `ts.write(folder, TideSystem = X)` on a series that now states another
  system Y (one read from files that state Y): it passes TideSystem to
  `g.write`, which raises `shCoefficients:write:tideSystemConflict`.
  Before, a series carried no system, so any X was accepted.
- `shLowLevel.poleTideConvert(..., OceanCoef = v)`, `g.poleTideConvert(OceanCoef = v)`,
  `ts.poleTideConvert(OceanCoef = v)`: the option is now `OceanCoefC`
  (the C21 constant). Keeping `OceanCoef` beside the new `OceanCoefS`
  would make it a prefix of a sibling (every abbreviation ambiguous),
  which `nv_casing_audit` refuses.

There is no tide-system conversion for shCoefficients or shSeries in the
toolbox (only `neqConvert` for SINEX); to combine across systems a caller
must move C20 by eq. 6.13 and relabel. An operand stating none
(`"unknown"` or `""`) always passes.

### Fixed
- `shLowLevel.synthesisPoints` / `g.synthesisPoints` (the default
  Clenshaw path): returned NaN without an error from nmax ~1500 at 89 deg,
  1700 at >= 70 deg and 2000-2190 at >= 60 deg (N-001). The per-order
  degree sums now run on coefficients pre-scaled by 1e-280 (after an
  exact power-of-two normalisation), and the latitude factor u^m/1e-280
  carries the inverse scale, so neither the sum overflows nor Pbar_mm
  underflows; the derivation is in the code. Against Method = "direct"
  at nmax 2190, lat 60/70/89 deg, r = R and R + 450 km: 4.5e-15
  (potential) and 6.6e-14 (disturbance) relative to the field RMS; per
  point at most 3.0e-15 and 2.2e-13. At nmax <= 60 the change is at
  rounding level: at most 2.7e-14 relative to the old code, and the new
  path is closer to "direct" (1.5e-14) than the old one was (3.3e-14).
- `shLowLevel.poleTideConvert` (and the class wrappers): the ocean pole
  tide S21 term is -1.7232e-10 (m2 - 0.03365 m1), IERS 2010 eq. 6.24; it
  used the C21 constant -2.1778e-10 and a plus sign (N-002). dS21
  (IERS2010 -> IERS2018, Mode "both") changes by -5.7e-13 at 2005.0
  (2.6 %), +1.8e-12 at 2015.0 (5.4 %), +3.1e-12 at 2020.0 (4.9 %); C21 is
  unchanged. `testPoleTideConvert` is re-pinned from the IERS chapter 6
  text, not from `validate_poletide.py` (L-003), and both copies of
  `validate_poletide.py` now use the text's formula and reproduce the pins.
- `shLowLevel.mcPropagate` / `g.mcPropagate`: the moments are accumulated
  about y0 = fun(G), so `acc2/N - mean^2` no longer cancels when
  |mean| >> sigma (N-004). For fun = C20 (mean -4.84e-4, true sigma
  1e-11, N = 2000) sigma was 3.04 / 2.87 / 0.00 times the truth (seeds
  3/4/5) and is now 0.998 / 0.991 / 0.986. The mean changes at rounding
  level, at most 2.1e-15 relative (about 19 ulp, below the N*eps bound
  of the old accumulation); with y0 = 0 the result is bit-identical.
- `mcPropagate(..., Seed = s)` restores the caller's global rng state on
  return, also when FUN throws (L-009).
- `shCoefficients` plus/minus compare the tide systems (N-003); see
  Changed (breaking).

### Added
- `shSeries.tideSystem` (read-only property): the tide system the epochs
  state, `"unknown"` when none does. The object-array form takes it from
  the elements (elements stating none pass; the series carries the one
  the others state); the raw-stack form takes `TideSystem =`
  (default `"unknown"`). `ts.at(k)` and `ts.mean()` hand it on;
  `combineCenters` gives its output the common system; `bridgeGaps`
  gives its output REF's (its offset calibration takes up the permanent
  tide, so it does not refuse).
- `poleTideConvert` option `OceanCoefS` (default -1.7232e-10), the
  ocean-tide constant of S21, beside `OceanCoefC` (-2.1778e-10, C21);
  forwarded by `g.poleTideConvert` and `ts.poleTideConvert`.
- New identifiers: `shCoefficients:operands:tideMismatch`,
  `shSeries:shSeries:tideMismatch`, `shSeries:minus:tideMismatch`,
  `shSeries:restore:tideMismatch`, `shLowLevel:combineCenters:tideMismatch`.

### Tests
- testCorrectness +2: `testSynthesisPointsClenshawHighDegree` (N-001)
  and `testMcPropagateSigmaOfALargeMean` (N-004).
- testContract +3: `testMcPropagateSeedRestoresTheCallersRng` (L-009),
  `testOperandsRefuseATideMismatch` and
  `testSeriesCarriesAndChecksTheTideSystem` (N-003).
- `testPoleTideConvert` re-pinned in place from the IERS text (N-002,
  L-003).
- Each new test failed on 9.3.2 and passes here. 525 -> 530 runs.

### Verdict
- Tier A on MATTHIASPC (R2026a); the board row is in CLAUDE.md 6.2.

## [9.3.2] - 2026-12-04 - WP16: tests that can see the defects (numerics review of 9.3.1)

A PATCH release: tests only, no toolbox file changes, no numbers change.
It is the first work package from the numerics review of 9.3.1
(`tools/dev/numerics_review/`, CLAUDE.md 4.5), approved by Matthias on
2026-12-04. Every added test passes on this code. A test that fails on a
known defect lands with that defect's fix, never here.

### Tests
- `gridScaling` against an independent per-pixel regression (L-001):
  `testGridScalingIsThePerPixelRegression`. The suite used to miss 4 of
  6 injected faults in it; this test detects all six.
- Tolerances tightened to about 3x the value measured on R2026a (L-002,
  L-007, L-008, L-010). Each test names its measured value and the claim
  it guards:
  - `testScaledLegendreSumRule`: 1e-14 / 6e-13 / 1.5e-11 at 0 / 45 /
    89 deg. 89.99 deg stays at 1e-9: its 2.57e-10 refutes the help's
    3e-11 (N-010, WP21).
  - `testAnalysisRingRoundTrip`: 1.2e-14.
  - `testFFTSynthesisNonZeroStartLon`: 5e-15 relative.
  - `testTvANSBlocksMatchFull`: 2.1e-16 / 6.5e-15 relative.
  - `testVdkApplyCore`: down to 7e-16.
  - `testCondFunIdentityAtInf`: 1.4e-14 relative.
  - `testLeakageCorrectRecoversAKnownDisc`: the disc mean to the help's
    1e-3.
  - `testKalmanRTSEqualsBatchAdjustment`: the states, and now also the
    smoothed sigmas, at 1e-12.
- Sigma paths (L-004):
  - `testArithmeticAndSigmaRSS` also checks S and sigmaS.
  - New Monte Carlo tests at +-3 sampling sd:
    `testClimatologyWhiteNoiseSigmasMonteCarlo`,
    `testFitDeterministicModelARCorrectTrendMonteCarlo` (the trend and the
    Kendall-corrected ar1) and `testSeriesMeanModelSigmaMonteCarlo`.
  - Also new: `testClimatologyEvalWithExtraPeriods`.
- Kernels pinned to independent oracles (L-005, L-006):
  - `testGaussianWeightsAgainstTheBesselRatio`;
  - `testShDestripeAgainstAnIndependentLeastSquaresFit` (MinOrder and the
    window);
  - `testShEvalGFCTAsinSineAndSemiannual`;
  - `testIcgemDate2YearMinutesWithinAnHour`;
  - `testEstimateDegree1NoiseFreeIsExact` (1e-12).
- Fault injection, on scratch copies: 19 mutations that the review found
  undetected are now detected (0 of 19 before, 19 of 19 after).
- testCorrectness 245 -> 255 methods; 515 -> 525 runs in all.

### Verdict
- Tier A on MATTHIASPC (R2026a): see CLAUDE.md 6.2 for the fast-tier run and the gates.

## [9.3.1] - 2026-12-04 - the data-pool convention amended: ACX2, gracefoReading's download functions

A PATCH release: documentation only, no function changes.

### Documentation
- `docs/DATA_POOL.md` sections 3 and 4 follow the convention as amended on
  2026-12-04 (Matthias; gracefoReading HANDOVER O-20), sections 1-5
  copied verbatim: the GRACE-FO Level-1B row names the sets
  `<noLRI|LRI|ACX|ACX2>`, the Level-1A row `<noLRI|LRI|ACX2>`; section 4
  says four toolboxes have a download function and names
  `gracefoReading.downloadL1b` / `gracefoReading.downloadL1a`. Section 6
  is unchanged; no shAnalysis product is affected.

### Verdict
- Tier B: no MATLAB here; no MATLAB file changed except `Contents.m`'s
  version line. The gates and their self-tests pass.

## [9.3.0] - 2026-12-01 - the data pool as downloaded: series archives read in place

A MINOR release (the data-pool convention revised 2026-12-01, Matthias:
"The code shall be able to deal with the data download as is. No
unzipping or sorting shall be required."). `docs/DATA_POOL.md` sections
1-5 are the revised convention, copied verbatim; section 6 follows it.
New layout only: no reader looks for an unpacked copy elsewhere.

### Added
- `shLowLevel.seriesFiles(FOLDER, Pattern = ..., DataPool = ...)`: the
  files of a series folder, the members of its archives (`.zip`, `.tgz`,
  `.tar.gz`, nested ones too) included, sorted by name; a second output
  names the archive each came from. An archive is extracted on first use
  to `<pool>/cache/shAnalysis/<path of the archive below the pool>/`
  (below `tempdir` where the archive is outside the pool or the pool is
  not writable), reused while its size and date are unchanged (the
  marker `.archive-stamp`), and extracted again when they change.
  Members are found by name anywhere in the extracted tree, so the
  archive's own layout does not matter. Nothing is written into the
  series folder. Identifiers `noFolder` and `badArchive` (an archive that
  cannot be extracted, named in the message), both named by
  `testSeriesFilesReadsArchivesAsDownloaded`.

### Changed
- `downloadData("icgem", ...)` keeps the whole-series archive as
  downloaded: under the name the server gives it (Content-Disposition;
  else the last URL segment with `.zip`), not unpacked. It is kept only
  once one of its members matching `Files` reads with `shReadGFC`; a
  refresh that does not read restores the old archive. For a series
  taken whole, `files` and `info.fetched` name the archive, not the
  members (the members are `shLowLevel.seriesFiles` of the folder); the
  "present" test counts an archive in the folder. The file-by-file path
  is unchanged. `httpFetch`/`webFetch` report the server's file name.
- `shSeries.read(PATTERN)` (and so `shSeries.fromFolder`),
  `standardChain`, `gravisL2B` and the GAD/GAA readers of `oceanChain` and
  `obpChain` list a folder through `seriesFiles`, so a series kept as its
  `.zip` is read in place. A pattern whose folder part holds a wildcard
  is read with `dir` as before. Only the folder itself is listed, not its
  sub-folders: a series unpacked into a sub-folder is not read (no
  fallback to the old layout).
- `dataCatalogue`: the ICGEM series row is present with a `.zip` or a
  `.gfc` (`pattern` may hold several, `;`-separated); every `unpack` is
  `""` (the field stays); the files texts say "as downloaded".
- `docs/DATA_POOL.md` sections 1-5: the revised convention; 6.1 the
  series row, the SINEX row and the cache rule. The GravIS basin replies
  keep their `basins_<name>.json` names: the endpoints serve no file
  name, the convention's exception for products without one.

### Not verified
- The name ICGEM gives a series archive was not observed (no server is
  reachable from the session that made this release); without a
  Content-Disposition header the archive is named after the last segment
  of its URL, e.g. `COST-G_RL02.zip`.
- MATLAB was not run on this release in the session that made it; the
  self-hosted CI runs the suites.

## [9.2.0] - 2026-12-01 - downloadData: GravIS, Love numbers, CSR mascons, and "all"

A MINOR release (Matthias, 2026-12-01: "Why is there no option for GravIS
and mascon or GIA? ... I also need an option to download/update all", and
on the proposal: ICGEM "all" in it, no SINEX, mascons from CSR only).
GravIS, mascons and GIA never had a fetcher - not in v7.0.0 nor before
(the tag's tree and this changelog read for it); the GIA rate the chains
use is a GravIS Level-2B table, so the GravIS lane brings it.

### Added
- `shLowLevel.downloadData("gravis", ITEMS)`: COST-G's GravIS products
  from GFZ's ISDC into `GravIS/`, where `twsChain`, `gravisL2B` and the
  ice chains look. ITEMS any of `"aux"` (low degrees, geocenter, mean
  field, the ICE-6G_D GIA rate), `"basins"` (GIS, AIS, rivbas GeoJSON
  from gravis.gfz.de/basins, saved as `basins_<name>.json`), `"tws"`
  (~0.5 GB), `"obp"` (~0.9 GB), `"ais"`, `"gis"`; default aux, basins,
  tws. Every file but the basins is found by NAME PATTERN in its
  folder's listing, so a new product version is taken as it appears.
  A fresh copy is kept only if it reads: netCDF magic and `ncinfo`,
  gzip magic, GeoJSON with `features`, and no HTML page under a data
  name.
- `shLowLevel.downloadData("loveNumbers", NAMES)`: the nine files of
  the GROOPS loading set (TU Graz), default all, each read by
  `readLoveNumbers(Format = "groops")` before it is kept - the v7.0.0
  `fetchLoveNumbers` as a private lane, its parser the one v8.0.0 moved
  into `readLoveNumbers`.
- `shLowLevel.downloadData("mascon", NAMES)`: CSR's RL06.3 mascon grid,
  default `CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc`, from
  `download.csr.utexas.edu/outgoing/grace/RL0603_mascons` into
  `mascon/`, where `readMascon` is pointed by default; kept only as
  netCDF. JPL and GSFC need an Earthdata login and stay manual. The
  page Matthias named (www2.csr.utexas.edu/grace/RL0603_mascons.html)
  could not be read from the session - CSR's chain ends in "emSign Root
  CA - G1", which its trust store lacks - so the folder and file name
  come from that page and the server index as a web search returned
  them, not from a transfer. Where MATLAB's certificate store lacks the
  same root, the download fails and `info.failed` names MATLAB's error.
- `shLowLevel.downloadData("all", PRODUCTS)`: every product with its
  default selection - ITSG monthly `"all"` at `Nmax`, every ICGEM
  series, TN-13/14, DDK1-8, GAD and GAA, the GravIS defaults, every Love
  number file, the CSR mascon grid - or the subset named. TN-13/14 and the GravIS correction
  tables, which change under the same file name, are always refreshed;
  the rest present is skipped, so the same call later is the update
  (the grids, rewritten monthly too, only with `Update = true`). A
  product that fails is reported in `info.failed` and the others go on;
  `info.parts` holds each call's report. `BaseURL` is a mirror ROOT with
  one folder per product; `Dest`, `List`, `Release`, `Daily`,
  `Catalogue` and `FileList` are refused (`allOption`): every product
  goes to its pool folder.
- Seven identifiers: `badGravISItem`, `noGravISFiles`, `badFile`,
  `badMasconName`, `unknownLoveFile`, `badAllProduct`, `allOption`, each
  named by a test. `badFile` comes from one private check,
  `checkProductFile`, shared by the GravIS and mascon lanes.
- `httpFetch(..., Stream = true)` writes the body to the file as it
  arrives (`FileConsumer`): a 0.9 GB grid is not held in memory, and a
  GeoJSON body is not decoded. Only the GravIS lane passes it; every
  other lane takes the unchanged path.

### Gates
- `network_call_audit`: `fetchGravIS`, `fetchLoveNumbers` and
  `fetchMascon` join LANE; none calls the network itself (all go
  through `webFetch`).

### Tests
- `testRobustness`: `testDownloadGravISFromMirror`,
  `testDownloadLoveNumbersFromMirror`, `testDownloadMasconFromMirror`,
  `testDownloadAllFromMirror`
  (against a temporary pool), offline on mirrors built from `data/gravis`
  and the committed excerpts.
- `testContract/testDownloadDataGuards`: the new refusals, each before
  any request.

### Documentation
- `downloadData`'s help; `docs/DATA_POOL.md` sections 3, 4 and 6;
  README, `Contents.m`, `setup_shAnalysis`, `dataCatalogue`.

## [9.1.0] - 2026-12-01 - downloadData: one function downloads and updates the data

A MINOR release (Matthias, 2026-11-30: "Reinstate downloading but as a
function to download/update data. it is not part of the setup", then
"Also include TN, DDK and GAX" and "A, go ahead" - one public entry point,
the v7.0.0 fetchers as private lanes). 8.0.0's rule that the SETUP
downloads nothing stands; downloading is back as one function you call.

### Added
- `shLowLevel.downloadData(product, selection, ...)`, product one of
  `"itsg"` (monthly at n60/96/120, or `Daily = true`), `"icgem"` (a
  whole time-variable series by name, catalogue rows or a row), `"tn"`
  (TN-13 of GFZ/CSR/JPL and TN-14), `"ddk"` (DDK1-8) and `"gax"`
  (GAA/GAB/GAC/GAD). Every file goes into its folder of
  `docs/DATA_POOL.md` 6.1 below `shLowLevel.dataFolder()`, so
  `dataCatalogue` reports it `[ok]`. A present file is skipped, so the
  same call made later is the update; `Update = true` fetches again and
  replaces a file only after the fresh copy is read back. `List = true`
  returns the ITSG server's or ICGEM's catalogue. One report for every
  product: `info.fetched`, `updated`, `skipped`, `failed` (file,
  identifier, message), `missing` (ITSG months the server lacks),
  `modes` (ICGEM), `dest`, `source`. A `Dest` inside the toolbox is
  refused (`destInToolbox`), as `dataFolder` refuses one.
- 25 identifiers `shLowLevel:downloadData:*`, each documented in its help
  block. The v7.0.0 identifiers they replace (`fetchITSG:badMonth`,
  `fetchICGEM:rateLimited`, `httpFetch:failed`, ...) were renamed per
  raise site, two that collided split (`noGAXFiles`, `noSeriesFiles`).

### Restored, as private lanes (`+shLowLevel/private`)
- `fetchITSG`, `fetchICGEM`, `fetchTN`, `fetchDDK`, `fetchGAX`,
  `listICGEM`, `listITSG`, `httpFetch`, `httpRetryDelay`, `webFetch` and
  `fetchFileSet`, from `fcaf0be^` (v7.0.0), their logic unchanged except
  where listed below. They are not public: `shLowLevel.fetchITSG` and
  the others deleted in 8.0.0 stay deleted.
- Not restored: `fetchITSGSINEX`, `fetchITSGBackground`,
  `fetchLoveNumbers` (outside the request), the ITSG `Catalog` selection
  (`"all"` with `Release` and `Nmax` does the same), ICGEM static models
  as a product, and the pre-v3.16 layout warnings.
- Changed on the way, each for a test that runs offline: `fetchDDK`
  reads a local mirror (`BaseURL`) and reports a file that did not arrive
  in `info.failed` instead of stopping the call; `fetchGAX` takes a file
  list instead of reading the ICGEM pages, and `fetchFileSet` copies a
  url that is a local file; a per-file failure carries its identifier;
  `fetchICGEM` reports which files it fetched and which it refreshed.
- `insideToolbox` and `normPath` moved out of `dataFolder` into
  `+shLowLevel/private`, unchanged, so `downloadData` refuses the same
  folders by the same test.

### Gates
- `network_call_audit` v2.0.0: the LANE rule - the eleven lane files
  exist, and no `.m` file but `downloadData` and the lane calls one of
  them; network calls are allowed in the six lane files that make them
  and nowhere else. Seven new self-tests, each rule fault-injected.
- `error_id_audit`: a public package function documents what the
  private helpers it reaches raise, transitively (the class rule's
  reachability without its one-hop limit). Fault-injected both ways
  (an undocumented raise, a documented identifier nothing raises); four
  new self-tests.
- `class_surface_audit`: `downloadData` is an exception with
  `dataCatalogue`'s reason - it fills the pool and reads no field.
- DRIVEN: 23 of the 25 identifiers are named by the seven new tests; two
  went into `tools/undriven_ids.txt` with their reason, against that
  file's rule that a new raise arrives with its test: `httpStatus` needs
  a server answering 404, `proxyHttpError` a proxy answering other than
  200 - no offline input reaches either.

### Tests
- `testRobustness`: `testDownloadTNSkipVerifyAndUpdate`,
  `testDownloadITSGFromMirror`, `testDownloadICGEMSeriesOffline`,
  `testDownloadICGEMResumesAndStopsWhenRateLimited`,
  `testDownloadDDKFromMirror`, `testDownloadGAXFromAFileList` - all
  offline on local mirrors built from the committed excerpts, ported from
  the v7.0.0 tests where one existed.
- `testContract/testDownloadDataGuards`: every refusal an offline input
  reaches; the only request leaves for 127.0.0.1:1 (refused at once).

### Documentation
- `setup_shAnalysis`, `dataCatalogue`, `dataFolder`, `Contents.m`,
  `README.md` (a `downloadData` column in the data-sources table),
  `docs/DATA_POOL.md` 6, `html/dataManagement.html`, `setup.html`,
  `shAnalysis.html` and the guide say that the setup downloads nothing
  and `downloadData` does. `Contents.m` still described the v7.0.0 setup
  ("every download"); corrected.
- `docs/DATA_POOL.md` sections 3 and 4 follow the convention as amended on
  2026-12-01 (toolboxInstaller D12): section 4 names `shLowLevel.downloadData`
  beside `referenceSystem.downloadData`, and the `GravityField/` row names it.

### Verdict
- Tier B: no MATLAB here. The gates and their self-tests pass; the seven
  MATLAB tests have not run - A8 is the first to run them.
## [9.0.1] - 2026-12-01 - CI keeps the runner's own folders on the job's path

A PATCH release: CI only, no function changes.

### Fixed
- CI: 9.0.0's path cleanup in the MATLAB job dropped every entry below
  the runner's work folder that was not this checkout - including
  `_work\_actions\matlab-actions\run-command\<sha>\dist\plugins`, which
  that action puts on the job's path itself (seen on run 46527778731; the
  run stayed green). Entries below `_work\_*` (`_actions`, `_temp`,
  `_tool`) are now kept; foreign checkouts are still removed, for the job
  only and never saved. The test of the first version, `startsWith` on
  the text after the work folder, failed on path entries shorter than the
  work folder; the shipped form is a plain prefix test, simulated in a
  fake runner folder (one foreign entry removed; `_actions`, `_temp`, the
  own checkout and an entry outside `_work` kept).

## [9.0.0] - 2026-11-30 - the one-release fallbacks of the data pool are gone

A MAJOR release (the cleanup after the user-provides-data rollout,
approved by Matthias on 2026-11-30): the fallbacks v7.0.0 read "for one
release" are removed, as `docs/DATA_POOL.md` section 1 announced. The
pool is resolved only from the `DataPool` argument, `DATAPOOL` and the
preference `astrobayer/dataPool`. Documented calls and identifiers stop
working, so MAJOR by CLAUDE.md 2.

### Removed
- `shLowLevel.dataPool` no longer reads `READING_DATA_POOL`; the source
  `"legacy"` and the warning `shLowLevel:dataPool:legacyVariable` are gone.
- `shLowLevel.dataFolder` no longer reads the preference
  `shAnalysis/dataFolder`; the warning
  `shLowLevel:dataFolder:legacyPreference` is gone. The setter
  `shLowLevel.dataFolder(PATH)` and `shLowLevel.dataFolder("reset")` raise
  the new `shLowLevel:dataFolder:removed`.
- `setup_shAnalysis` options `DataFolder`, `MovePool` (it read the old
  fixture folders `<pool>/Fixtures/shAnalysis` and `<dataFolder>/test_data`)
  and `Permanent` (the old name of `Save`) raise
  `shAnalysis:setup:optionRemoved`; the summary field `moved` and the
  warning `shAnalysis:setup:permanentDeprecated` went with them.
- `tools/ci/` - the install template for vendoring shAnalysis into
  another repository, unused and still describing the fixtures of v2.6.0.

### Changed
- CI: `astrobayer/ci-actions` `matlab-local.yml` v1.5.0 -> v1.6.0 (it
  exports the organisation variable `DATAPOOL`) and `matlab-release`
  v1.3.1 -> v1.6.0 (the action is unchanged between the two tags).
- CI: the MATLAB job removes, for itself only and never saved, every
  path entry below the runner's work folder that is not its own
  checkout, with a warning line naming `pathdef`. A8's saved path held
  `_work\orbitintegration\orbitintegration\shAnalysis` (saved before
  orbitintegration stopped saving the path), so `ver()` saw two
  installations and `testVersionMetadataIsConsistent` failed on this PR's
  first run (46519258568). The test is unchanged.
- `docs/DATA_POOL.md` sections 1-5 copied again from the convention as
  revised on 2026-11-30 (the owner column "documents it",
  `referenceSystem.downloadData` as the one download function); 6.5 lists
  what 9.0.0 removed.
- Help text, `html/setup.html`, `html/dataManagement.html`, the API
  examples, `safeMove`'s help and the tutorial preamble no longer name a
  removed download function or option. `tools/dev/validate_readgrid.py`
  reads only `DATAPOOL`; `tools/dev/make_figs.py` defaults to the
  committed excerpts.

### Tests
- `testDataFolderResolvesThePool` sets `READING_DATA_POOL` and the old
  preference and verifies that neither is read (no pool, no warning), and
  that the removed setter is refused; `testSetupDryRunPlan` refuses the
  three removed options by name; `testSetupPrintsTheDataCatalogue` checks
  that the old fixture folder is left alone. Count unchanged: 489 methods
  / 503 runs, fast tier 464.

## [8.0.0] - 2026-11-29 - the user provides the data; the tests read committed excerpts

A MAJOR release (PLAN_USER_DATA_LEAN_CI, approved by Matthias on
2026-11-29, wave 1): no toolbox fetches data. The user downloads the data
and places them in the pool; the setup says where. Public functions and
setup options are removed, so MAJOR by CLAUDE.md 2.

### Removed
- `shLowLevel.fetchTN`, `fetchDDK`, `fetchITSG`, `fetchITSGBackground`,
  `fetchITSGSINEX`, `fetchGAX`, `fetchICGEM`, `fetchLoveNumbers`,
  `httpFetch`, `httpRetryDelay`, `listICGEM`, `listITSG`, and the private
  `webFetch`, `fetchFileSet` and `normalizeMonthList` (D1). No reader
  took a URL, so none changed for that.
- `setup_shAnalysis` options `Download`, `DDK`, `Providers`, `Months`,
  `Nmax`, `Update`, `Proxy` (the downloads) and `Fixtures`,
  `FixtureFetcher`, `FixtureList`, `TestDataFolder` (the fixture fetch
  with git from the private tag). Passing one raises the new
  `shAnalysis:setup:optionRemoved`, which says why. The summary fields
  `sizeMB`, `fetched`, `skipped`, `failed`, `notDone`, `testDataFolder`
  and `ok` went with them, and the warnings `noDataPool`,
  `testDataSkipped`, `noTestDataFolder` and the identifier `gitFailed`.
- `shLowLevel.dataLocation("TestDataFolder")`, `SHX_TESTDATA_FOLDER` and
  the `TestDataFolder` preference: the excerpts are committed.
- `shLowLevel:readDDK:notFetched` became `shLowLevel:readDDK:notInPool`.
- `html/fetchITSG.html`, `html/icgemSeries.html`; the one-shot
  download script `tools/dev/machine_accept_v3110.m`;
  `tools/fixture_tag_audit.py` and its self-test, whose subject (the
  fixture tag CI checked out) is gone.

### Added
- `shLowLevel.dataCatalogue`: every product of `<pool>/GravityField` -
  the TN notes, DDK filters, ITSG monthly/daily/SINEX/background, ICGEM
  series and static models, GAX, Love numbers, GravIS, mascons - with
  where to download it, which files, the folder, how to unpack it, its
  licence and whether it is there. `setup_shAnalysis` prints it
  (`summary.catalogue`, `summary.data`) in the plan's wording,
  `[ok]`/`[missing]`, and without a pool how to set `DATAPOOL`; missing
  data never fail it. `docs/DATA_POOL.md` 6.1 is the same table, held to
  the code by `testDataCatalogueMatchesDataPoolMd`.
- `tests/data/excerpts` (1.02 MB, 16 files): cut by
  `tests/data/make_excerpts.m` from the tag's blobs, 15 copied whole and
  the DDK3 filter cut to degree 30 in its own BIN format - bitwise what
  `readDDK(full, Nmax = 30)` returns. `tests/data/SOURCES.json` (schema
  2) records source, licence, cut, the original's SHA-256 and the
  excerpt's; every original digest equals the one v7.0.0 recorded,
  checked independently in Python. `.gitattributes` marks the folder
  `-text`: the main clone's CRLF copies had a different digest for every
  text fixture and a broken `.gz`.
- `readLoveNumbers(Format = "auto" | "table" | "groops")`: the GROOPS
  layouts, moved from `fetchLoveNumbers` - the `groops matrix` header with
  one row per degree from 0, k' or h' l', and the bare single-column
  ak135 files; `badGroops` refuses a body that disagrees with its header,
  and a frame conversion that needs k refuses a deformation table
  (`needsDegree1`) instead of returning NaN.
- Test tiers (D5): `tests/shxTestTier.m` (was `extendedTests.m`) names
  the `realdata` (9 tests: read the pool, skip when absent) and `speed`
  (30 runs: `testPerformance`, the 8j studies, the full-size closed loop)
  tiers; everything else is `fast`. `runAllTests(Tier = ...)`; CI's
  manual input `tier` replaces `extended`, the fast job stops at 8 min.
- `tools/network_call_audit.py` (CI gate, 10 self-tests): no `websave`,
  `webread`, `webwrite`, `urlread`, `urlwrite`, `weboptions`, `ftp(` or
  `matlab.net.http` in any `.m` file, no curl/wget or fixture tag in a
  workflow, and the excerpts within 5 MB, 1 MB a file, all recorded. On
  the v7.0.0 tree it reports 45 network calls; on this one none.

### Changed
- `shLowLevel.testDataDir` is `tests/data/excerpts`, nothing else.
- `readDDK("DDK<n>")` resolves in the DDK location only
  (`dataLocation("DDKFolder")`, default `<dataFolder>/DDK`) - never the
  degree-30 excerpt, which would have answered silently.
- `setup_shAnalysis(MovePool = true)` moves the user's SINEX files and
  released DDK filters out of `<pool>/Fixtures/shAnalysis` and
  `<DataFolder>/test_data` into `series/itsg/sinex` and `DDK`.
- The realdata tests read the pool's product folders:
  `testUserSuppliedSINEXFiles` `<DataFolder>/series/itsg/sinex`,
  `testUserSuppliedDDKFiles` and the new `testRealDDKWbdBinaryFullFile`
  (the full-file assertions of the old fixture test, unchanged, plus the
  excerpt's identity) the DDK location. `testRealDDKWbdBinary` runs on
  the excerpt.
- CI checks no fixture tag out. `demo_shAnalysis` looks for a real
  series through `dataLocation("SeriesFolder")`.
- `docs/DATA_POOL.md` sections 4 and 5 are the plan's text; section 6
  documents products instead of fetchers.

### Tests
- Deleted with their code (21): `testFetchITSGInputIDs`,
  `testFetchRetryOptionsReachHttpFetch`, `testDrivenGuardsOfHttpPlumbing`,
  `testDrivenGuardsOfCatalogues`, `testDrivenGuardsOfLegacyLayouts`,
  `testFetchITSGSINEXContract`, `testFetchITSGBackgroundContract`,
  `testFetchGAXContract`, `testHttpRetryDelaySchedule`,
  `testHttpFetchRejectsHardClientError`, `testFetchITSGMonthsArrayOffline`,
  `testFetchTNSkipAndVerify`, `testFetchTNUpdateFromMirror`,
  `testFetchProxyPlumbing`, `testFetchICGEMSeriesOffline`,
  `testFetchICGEMSeriesResumesAndStopsWhenRateLimited`,
  `testFetchLoveNumbersMirror`, `testListITSGAndFetchAllMirror`,
  `testICGEMListFixtureAndResolve`,
  `testFetchITSGBackgroundReportsAMonthOneProductLacks`, and
  `testFetchLoveNumbersHeaderlessColumn`, whose parser assertions moved
  to the new `testReadLoveNumbersReadsTheGroopsLayouts`.
- Rewritten: `testSetupDryRunPlan`, `testSetupPrintsTheDataCatalogue`
  (was `testSetupPutsTheTestDataInThePool`),
  `testStandardChainReadsTheTNFolder`, `testDataFolderAndDDKNames`,
  `testDataLocationsDefaultBelowTheDataFolder`, the four excerpt-record
  tests, `testSetupPathIdempotent`; every setup test now runs in a
  temporary pool, and `testAPIExamplesRun` with the four data locations
  unset as well. The first A8 run (2 min 45 s) found that its four DDK3
  examples had passed on MATTHIASPC only through the `DDKFolder`
  preference: they need the released filter, so they are documentation
  examples now (`run: false`), and the seven examples of deleted
  functions left `docs/apiExamples.json`.
- `testVersionMetadataIsConsistent` names every shAnalysis folder on the
  path when `ver` finds more than one. It failed on A8 with two: a second
  installation on the runner's path, outside this repository (on
  MATTHIASPC a temporary `oiP21\shAnalysis` checkout is on the saved
  path as well).
- Count: 503 runs (Contract 167, Correctness 245, Robustness 55,
  Science 9, Performance 27); fast 464, realdata 9, speed 30. Before:
  521, of which 492 ran on a pull request.

### Measured
- Fast tier on MATTHIASPC (R2026a, Tier A): 464 runs predicted, 464 ran,
  81.5 s wall, 72.0 s test time; the slowest test 7.1 s
  (`testAPIExamplesRun`). On A8 the v7.0.0 MATLAB job took 4.1 min for 492
  runs (182 s of test time), 35 s of it the network tests deleted here.

## [7.0.0] - 2026-11-28 - the data-pool convention: one root, everything by default

A MAJOR release (Matthias, 2026-11-28: toolboxInstaller is deprecated -
each toolbox's own setup does the whole installation - and every toolbox
follows one data-pool convention, `docs/DATA_POOL.md`). Three documented
behaviours change, so MAJOR by the semantic-versioning rule of CLAUDE.md
2: a bare `setup_shAnalysis` now saves the path and downloads; the old
preference `shAnalysis/dataFolder` (and so `shLowLevel.dataFolder(PATH)`
and `setup_shAnalysis(DataFolder = ...)`) no longer wins over a pool;
and a download without a pool is skipped with a warning instead of
refused. A MINOR reading is possible - every old call still runs - and
is Matthias' call in the PR.

### Added
- `shLowLevel.dataPool`: the pool root of every astrobayer toolbox, in
  the convention's order - the `DataPool` argument, the environment
  variable `DATAPOOL`, the preference `astrobayer/dataPool`, then (one
  release, warning `shLowLevel:dataPool:legacyVariable`)
  `READING_DATA_POOL`, else `shLowLevel:dataPool:noDataPool`.
- `setup_shAnalysis(DataPool = ...)`: used for the call and stored as
  `astrobayer/dataPool`, which every toolbox's setup reads and writes; a
  pool inside the toolbox is refused (`shAnalysis:setup:badDataPool`).
- `setup_shAnalysis(Fixtures = true)`, the default: the 19 files of
  `tests/data/SOURCES.json` go to `<pool>/Fixtures/shAnalysis`, each
  checked against its SHA-256 (new `sha256` and `folder` fields in
  SOURCES.json, computed from the tag's blobs). They are read with git
  from the fixture tag's commit - from the toolbox's own clone when it
  holds it, otherwise by a shallow fetch with the user's git credential,
  never a prompt. Without one the step is skipped with
  `shAnalysis:setup:testDataSkipped`, which says how to provide one; the
  install never fails on it. `FixtureFetcher` injects the fetcher (the
  tests never download), `FixtureList` names another SOURCES.json.
- `setup_shAnalysis(MovePool = true)` moves the old fixture folders'
  files into `<pool>/Fixtures/shAnalysis` - never by default.
- `summary.dataPool`, `testDataFolder`, `sizeMB`, `moved`, `notDone`.
- `docs/DATA_POOL.md`: the convention's sections 1-5 verbatim, and
  section 6 - every folder shAnalysis owns, its fetcher, host, default
  extent, size and licence, its test data and the old names it reads.
- `tests/shxTempDataPool`: a temporary pool for a test, restoring the
  variables and preferences it touches.

### Changed
- `setup_shAnalysis` does everything by default (DATA_POOL.md section
  5): `Save = true` (was `Permanent = false`), `Download = "all"` (was
  `"none"`), `Docs = true` (was `false`), `Fixtures = true`. The plan
  states every step's size, and the total, before anything is fetched:
  about 150 MB at most at n96 (TN 0.2, DDK3 9.8, two starter months 0.9,
  the ITSG archive ~128, the fixtures 11), about 140 MB in fact. With no
  pool the downloads and the test data are skipped with
  `shAnalysis:setup:noDataPool` and the rest is done (until now a
  download refused with `shLowLevel:dataFolder:noDataPool`).
- `shLowLevel.dataFolder` is `<pool>/GravityField` with the pool from
  `shLowLevel.dataPool`; the old preference `shAnalysis/dataFolder` is
  read only when no pool is set, for one release, with the warning
  `shLowLevel:dataFolder:legacyPreference` (also raised, once a
  session, when it is stored but overridden). It takes a `DataPool`
  option.
- The fixtures' default is `<pool>/Fixtures/shAnalysis`
  (`shLowLevel.dataLocation("TestDataFolder")`, `shLowLevel.testDataDir`);
  `<pool>/GravityField/test_data` (6.6.0) and `<toolbox>/tests/test_data`
  (where CI checks the tag out, unchanged) are read after it for one
  release.
- The tests that pointed the data folder somewhere with
  `shLowLevel.dataFolder(PATH)` use a temporary pool instead, and every
  test call of `setup_shAnalysis` turns off `Save`, `Docs`, `Download`
  and `Fixtures` explicitly.

### Deprecated (read for one release, with a warning)
- `setup_shAnalysis(Permanent = ...)`: now `Save`
  (`shAnalysis:setup:permanentDeprecated`).
- `shLowLevel.dataFolder(PATH)`, `setup_shAnalysis(DataFolder = ...)`,
  the preference `shAnalysis/dataFolder`, `READING_DATA_POOL`.

### Kept
- The `SHX_*` environment variables and the five location preferences
  override the defaults below the pool, as before.
- CI still checks the fixtures out into `tests/test_data`; moving it to
  the pool folder is a change of `ci.yml` and the shared workflow, left
  for when the one-release fallback ends.

## [6.6.0] - 2026-11-28 - the data locations default below DataFolder

A MINOR release: one new function and one new summary field; no call
stops working (Matthias, 2026-11-28: the toolbox installer shall show
shAnalysis with ONE folder option, DataFolder, and "all other folders
live below it with their default names").

### Added
- `shLowLevel.dataLocation(Name)`: the one resolver of the five opt-in
  data locations - the environment variable, then the preference, then
  a default below `shLowLevel.dataFolder` when it exists, else `""`
  (absent, never an error; nothing is created). The defaults:
  `SeriesFolder` `<DataFolder>/series/itsg/monthly` (what `fetchITSG`
  fills), `DDKFolder` `<DataFolder>/DDK` (what `fetchDDK` fills),
  `GravisFolder` `<DataFolder>/GravIS`, `MasconFile` the first `*.nc` by
  name in `<DataFolder>/mascon`, `TestDataFolder` `<DataFolder>/test_data`
  - the spellings the fetchers and the data pool already use.
  `MustExist = true` skips a set value that does not exist.
- `setup_shAnalysis`'s `summary.locations`: what each location resolves
  to and which step answered, DryRun included.

### Changed
- The opt-in real-data tests (`testGravisChainsRealData`,
  `testMasconReaderOnARealFile`, `testReadGridOnTheGravISGrid`,
  `testPublishedTrendOnARealSeries`, `testExcitationAgainstESMGFZ`,
  `testBridgeGapsAgainstGRACE`) read their locations through
  `dataLocation`, so a filled data folder enables them without any
  option. The trend regression's old rule - "deliberately not wired to
  the persistent data folder" - is withdrawn: no test downloads, and an
  absent default filters as before.
- `shLowLevel.testDataDir`: `<DataFolder>/test_data` comes after the
  environment and the preference and before the toolbox's
  `tests/test_data` fallback. `ci.yml` sets no data pool; the runner
  reads the tag checkout unless its own environment names a pool that
  holds a `test_data` folder.
- The setup options `SeriesFolder`, `MasconFile`, `GravisFolder`,
  `DDKFolder` and `TestDataFolder` stay, with the same order: the option
  > the environment > the preference > the default.

### Tests
- `testDataLocationsDefaultBelowTheDataFolder` (testContract): absent
  without a data folder and without the subfolders (none created), each
  default once present, the first `.nc` by name, preference over
  default and environment over both, `MustExist`, `testDataDir`'s new
  step, `summary.locations`.
- `testGravisChainsRealData` filters when its series folder is the
  default and holds no `GSM-2_*.gfc*` files: the Amazonas anchor was
  measured on the COST-G GSM series twsChain reads, while the default
  `series/itsg/monthly` holds ITSG files. Found on the local runner,
  whose data pool has that folder; a folder set by hand still errors.

## [6.5.0] - 2026-11-27 - the written .gfc states its tide system

A MINOR release: one new option on two methods, no default changes
(Matthias, 2026-11-27: "Fix the tide-system", after the Route B guide's
run found the anomaly of `standardChain(Reference = ...)` written with
`tide_system unknown`, which orbitintegration's force model refuses).

### Added
- `ts.write(folder, ..., TideSystem = "zero_tide")` and
  `g.write(file, ..., TideSystem = ...)`: the tide system the header
  states. An shSeries carries none, so its files said "unknown" whatever
  the data were; omitted, they still do. On a field that states its own
  system, `g.write` refuses another one
  (`shCoefficients:write:tideSystemConflict`): a label is not a
  conversion.

### Tests
- `testWriteStatesTheTideSystem` (testContract): the header read back,
  the files equal but for the tide line, the conflict, a value outside the
  set.

## [6.4.0] - 2026-11-26 - standardChain subtracts a static reference

A MINOR release: one new option, no default changes (Matthias, 2026-11-26:
the Route B guide's `monthlyAnomaly` moves into the toolboxes; its
shAnalysis part is this option).

### Added
- `shLowLevel.standardChain(..., Reference = static)`: a full static field
  (an shCoefficients or a .gfc/.gfct path) is subtracted from every epoch
  after TN-14 and degree 1 and before GIA and the filter, so the series is
  the anomaly filter(month - static). Truncated to the series' nmax and
  rescaled to its GM and R; a .gfct is read at its reference epoch (the
  offset, as `shCoefficients.read` always did), the coefficients
  orbitintegration 0.8.0 and lgdToolbox read from the same file. New
  identifiers `badReference`, `noReference`, `tideSystem` and the warning
  `tideSystemUnknown`: two declared tide systems that differ are refused,
  nothing is converted.

### Oracle
- No new numerics: the step is `toReference` (rescaleGMR, Python-validated)
  and one subtraction. `testStandardChainSubtractsTheReference` holds the
  chain to those two operations bitwise and a field minus itself to 4 eps.

## [6.3.1] - 2026-11-22 - CI on the organisation's shared local workflow

A PATCH release: CI only, no function changes (ci-admin `docs/CI_GUIDE.md`,
stage 2).

### Changed
- `.github/workflows/ci.yml`: the `runAllTests (self-hosted)` job is a call of
  `astrobayer/ci-actions/.github/workflows/matlab-local.yml@v1.5.0`. Its gate
  job, MATLAB probe, checkout and upload replace the job's own; the fixture
  tag `fixtures-2026-08` is its sibling checkout into `tests/test_data`. The
  suite command is unchanged; `SHX_CLOSEDLOOP_NMAX`/`_MONTHS` are set by the
  command. The required check becomes `local / MATLAB local`.
- `tools/fixture_tag_audit.py` reads the pin also as the `"ref"` key of the
  JSON sibling list on a line of its own (new self-test).
- The local job `needs: gates`, so the Python gates run before MATLAB, and
  `testContract/testDocSyncAuditIsWired` takes the shared workflow's `uses:`
  line as the first MATLAB step (it found none and failed on A8).

## [6.3.0] - 2026-11-19 - WP9 9e: two centres' normal equations in one convention

A MINOR release: WP9 row 9e, from the desk to the data (Matthias: "Let's
continue with 9e", then "Go ahead"). New API, and one new refusal that
can stop a call which ran before (see Changed).

### Measured first (real files, Python, Tier B)
- GFZ RL06.3 (`GSM-2_2019091-2019120_GRFO_GFZOP_BB01_0603.snx.gz`, ISDC)
  and ITSG operational n96 (`ITSG-Grace_operational_n96_2019-04.snx.gz`,
  TU Graz), both 2019-04: 9405 parameters each, exactly shIndex(96)
  (degrees 2-96); readSINEX's degree/order rule holds on every line; GFZ
  writes order-major and the lower triangle, ITSG degree-major and the
  upper - both already handled. In both files the estimate solves the
  normal equation: x_est - x_apriori = N \ b_file to 5e-10, so
  kalmanChain's b = N x is the file's own vector to 4e-15.
- The two differ in convention: GM equal, R 6378136.46 against
  6378136.3 m (2.4e-6 relative at n = 96, 2.4e-11 in C20 = 8 GFZ formal
  sigmas), tide_free against zero_tide (C20 apart by -3.79e-9, the
  permanent tide). Their N differ in scale by 61 (diagonal median) and
  their sigmas are 0.280 and 0.865 of sqrt(diag N^-1): neither is unit
  weight, so the combination needs neqCombine's VCE, not equal weights.
- Their difference against the combined formal sigma, per degree: 2.4 at
  n = 2, 12.1 at 3, 4.1 at 5, 1.0-1.7 over 10-60, 3.0 at 80, 3.8 at 96.
  The off-diagonal correlation patterns of the two N agree to 0.35 only.
  Background models are not stated in either header; not checked.
- Each file is 437 / 460 MB packed, 1.17 GB unpacked (14.8 M lines). A
  Python parse took 65 s; readSINEX's time in MATLAB is not measured.

### Added
- `shLowLevel.neqConvert`: a readSINEX solution, normal equation or
  covariance to another GM and R (C2 = s C1, s_n = (GM1/GM2)(R1/R2)^n;
  N2 = D^-1 N1 D^-1, C2 = D C1 D) and between tide_free and zero_tide
  (C20 only, by PermanentTide). PermanentTide has no default: about
  -4.173e-9 follows from the EGM96 C20 pair of the IERS Conventions
  (2003) ch. 6, about -4.20e-9 from A0 H0 k20 with k20 = 0.30190; the
  right value is the providers'.
- `readSINEX` returns `GM`, `R` and `tideSystem` from the +FILE/COMMENT
  block on both read paths (NaN / "unknown" when absent).
- `kalmanChain`: `Conventions = "check" | "convert"` and `PermanentTide`
  for neq mode.

### Changed
- `kalmanChain` neq mode refuses (`shLowLevel:kalmanChain:mixedConventions`)
  files that state different GM, R or tide systems, or a GM or R other
  than ModelSeries', where it combined them silently before. Files
  without the header block are not compared, so no earlier fixture or
  single-centre ITSG folder changes. `Conventions = "convert"` brings
  every file to ModelSeries' GM and R and the first file's tide system.
- `kalmanChain` neq mode labels its output with ModelSeries' GM and R
  (it carried the default constants whatever the files said). Solution
  mode is unchanged; there the output also carries the default constants
  rather than the observations' - recorded, not changed.

### Validated
- `tools/dev/validate_neq_conventions.py` (new oracle, bounds written
  before the run): N2 (D x) = b2 to 2.1e-16 (CLAIM 1; its first form,
  comparing two solves, was refuted at cond 1e6 - two solves differ by
  cond * eps - and is printed as 1R); the potential at 50 points is the
  same in both conventions to 1.4e-15 (CLAIM 2); the tide shift moves
  C20 by exactly dC and nothing else (CLAIM 3); there and back to 0.7 eps
  (CLAIM 4); closed loop over 40 seeds: unconverted, C20 is 1317-2642
  combined sigmas off; converted, chi^2/P pooled 0.971 (CLAIM 5). On the
  real files, ITSG - GFZ in C20 goes from -3.79e-9 to +4.0e-10 after the
  conversion with dC = -4.1736e-9 - the rest is the two solutions'
  difference, printed and not claimed.
- Tests: `testNeqConvertIsTheOracleIdentities`,
  `testReadSINEXReadsTheConventionsHeader`,
  `testKalmanChainChecksAndConvertsConventions` (correctness),
  `testNeqConvertRefusals` (contract, DRIVEN for the four neqConvert
  identifiers). The way back recomputes (R2/R1)^n, so the round trip on N
  is bounded at 16 eps from a numpy run of that path (8.55 eps worst of
  200), x at 4 eps (1.01). 516 runs predicted (Correctness 251, Contract
  166). Tier B: nothing here ran in MATLAB.

## [6.2.0] - 2026-11-18 - leakageCorrect applies its chain as one operator per order

A MINOR release: WP10 step 3, second part (Matthias: "continue as
suggested"), at rounding level. One new option, `Algorithm`, whose
default changes how the result is rounded, not what it is.

### Measured first (6.1.2's profile on A8, run 44250712605)
- 6.1.2 took `leakageCorrect` from 11.885 to 3.005 s (3.96x) and a single
  rings analysis from 0.320 to 0.050 s (6.4x), bitwise. Of the 3.0 s
  left, 50% is the per-order QR solves of 160 analyses and 35% the 160
  syntheses with their Legendre evaluations - work repeated on the same
  grid every iteration, which is what this release removes.

### Changed
- `leakageCorrect` (and through it `ts.leakageCorrect` and
  `gravisRegionChain`'s Greenland and Antarctica chains): for a degree
  filter ("none", "gauss<radiusKm>", a weight vector) the chain analysis
  -> filter -> synthesis separates by order, and each order is one map
  M_m = A_m diag(w) pinv(A_m) of the grid's Fourier columns that does not
  depend on the field. It is built once per call - factored as A_m and
  diag(w) R^-1 Q' from the economy QR of A_m, the size of the Legendre
  array - and applied as two matrix products per order and iteration, in
  place of a full `shAnalysisGrid` (a QR solve per order) and
  `shSynthesis` on every iteration. Same map, rounding reordered:
  4.7e-15 relative per step and 1.3e-15 after 160 iterations in the
  oracle. A DDK or designed W struct couples coefficients and keeps the
  chain, as does a grid `shAnalysisGrid` does not analyse by rings;
  `shAnalysisGrid` itself decides that (a zero field is analysed once).

### Added
- `Algorithm = "auto" | "operator" | "chain"` on `leakageCorrect` and
  `ts.leakageCorrect`. "chain" is the pre-6.2.0 computation, bitwise;
  "auto" (the default) takes the operator where it applies and its
  factors fit 2 GB; "operator" refuses otherwise
  (`shLowLevel:leakageCorrect:noOperator`, new). `info.algorithm` says
  which form ran ("none" for a zero field).

### Validated
- `tools/dev/validate_leakage_operator.py` (new oracle, claims written
  before the run): one chain step against per-order least squares, the
  filter and the direct synthesis sum to 1e-13 (measured 4.7e-15, nmax 24
  and 40, two kernels, Gaussian and no filter); with w = 1 each M_m is
  the orthogonal projector (6.6e-16); 160 masked iterations of the
  update to 1e-12 (measured 1.3e-15). Timing is printed, not claimed.
- `testLeakageCorrectChainIsItsCapturedSelf` (new): the v6.1.2 function
  kept verbatim in `testCorrectness`; "chain" reproduces field and info
  bitwise on the step, discrepancy and identity stops.
- `testLeakageCorrectOperatorIsTheChain` (new): on the same cases and a
  maskless one, the operator stops at the same iteration for the same
  reason and its field is within the oracle's 1e-12 of the chain's;
  "auto" picks the operator, keeps the chain for a W struct, and
  "operator" refuses the struct. 512 runs predicted (Correctness 248).
- A8 at `a5e5d7b` (PR #167): unit suite 483 runs, 475 passed, 0 failed,
  8 filtered; both new tests passed, so "chain" is BITWISE the v6.1.2
  function and the operator holds the oracle's bound and the stopping
  iteration.
- A8 profile run 44297731475: `leakageCorrect` (nmax 60, 159 iterations)
  3.005 -> 0.263 s, 11.4x over 6.1.2 and 45x over 6.1.1's 11.885 s. Of
  the 0.263 s, 52% is now the per-order products themselves. The other
  lanes were not changed; synthesis, points, kalman and regional read
  as in 6.1.2 (0.034, 0.091, 0.670, 0.448 s), and the rings analysis
  read 0.090 s against 0.050 s there - unchanged code, so one run's
  spread until a second run says otherwise.

## [6.1.2] - 2026-11-18 - shAnalysisGrid builds its per-order systems once per grid

A PATCH release: WP10 step 3, first part (Matthias: "continue as
suggested"), bitwise. No call, option or result changes.

### Measured first (6.1.1's profile on A8, run 44210439733)
- `leakageCorrect` at nmax 60, 159 iterations: 11.9 s, 90% of it in 160
  calls to `shAnalysisGrid` on the same grid. Per call and order, `rank`
  and `cond` each ran a full SVD - twice per order for m > 0, the second
  `cond` discarded - 49% of the lane's profiled time; the Legendre
  functions were recomputed every call (1.2 s), and each order matrix was
  assembled with one `squeeze` per column (302,560 calls).
- A single `shAnalysisGrid` at nmax 96: 0.32 s, 42% in `rank` + `cond`.
- `shSynthesis` (0.034 s), `synthesisPoints` (0.096 s), `kalmanChain`
  (0.66 s) and `regionalKalman` (0.43 s) showed no repeated work worth a
  change; their time is dense linear algebra already in BLAS.

### Changed
- `shAnalysisGrid`, method "rings": the per-order design matrices, the
  rank check and the condition number depend on the latitudes, nmax, the
  kernel, Weights and Kaula only. They are built once per such set (one
  Legendre evaluation, the order matrices assembled vectorised, `rank`
  and `cond` once per order) and kept for the next call with the same set;
  two sets are kept, a set over 256 MB is built but not kept. Every solve
  is still `A \ b` (or the Kaula normal equations) on the same matrix, so
  C, S and info are bitwise the pre-6.1.2 results. `leakageCorrect`,
  `leakageDataDriven` and `gridScaling` call it repeatedly on one grid.

### Validated
- `testShAnalysisGridIsItsCapturedSelf` (new): the pre-6.1.2 function is
  kept verbatim in `testCorrectness` (identifiers renamed), and C, S and
  info agree bitwise on the first call, on a second call with other data
  (the kept systems), for a zero-kernel quantity, with coslat weights and
  with Kaula; a rank-deficient grid raises the same message on every call.
  510 runs predicted (Correctness 246). The proof is A8's: no MATLAB here.

## [6.1.1] - 2026-11-18 - where the time goes: a profile of the main lanes

A PATCH release: tooling and CI only, no function changes. WP10 step 1
(Matthias: "Go ahead and profile"): before any lane is made faster, measure
where its time is spent.

### Added
- `tools/dev/profileChains.m`: six lanes on seeded synthetic data, at the
  sizes the chains are used at - grid synthesis (nmax 96, 0.5 deg), grid
  analysis (rings, nmax 96), point synthesis (nmax 96, 5000 points),
  `leakageCorrect` (nmax 60, to convergence), `kalmanChain` (nmax 16, full
  VAR, 360 model and 60 observed months) and `regionalKalman` (nmax 40,
  RBF on a 25 deg cap). Per lane: the wall time of a plain run after a
  warm-up, then the ten functions with the largest self time and the ten
  most expensive lines under the profiler, printed and written to a CSV. A
  failing lane is reported and does not stop the others. Nothing is
  asserted; it is a measurement.
- CI: a manual run with the new input `profile` runs `profileChains`
  instead of the tests on A8 and uploads `tests/profile_log.csv` with the
  run's artifacts (ignored by git).

## [6.1.0] - 2026-11-12 - WP9 9j: ocean mass validated against the sea-level budget and bottom pressure

A MINOR release: two new functions, the last row of WP9 (Matthias: "Fix
all of them in a single PR and proceed as suggested", on a plan that put
9j third, as 6.1.0).

### Added
- `shLowLevel.seaLevelBudget(mass, total, steric)` closes the budget
  between GRACE ocean mass, altimetric total and Argo steric sea level,
  given as means.
  - It works on the common epochs, paired one-to-one.
  - It fits r = total - steric - mass, and the two sides, with bias,
    trend, annual and semi-annual terms (`fitDeterministicModel`,
    `ARCorrect`, `T0 = 2000`).
  - It returns the trends with AR(1)-corrected sigmas, the annual
    amplitudes and the day of each maximum, and `closes` (|trend(r)| <=
    2 sigma).
  - It also returns the residual RMS and the effective correlation of
    the detrended sides.
  - New identifiers: `badInput`, `ambiguousEpochs`, `tooFewEpochs`.
- `shLowLevel.bprCompare(obp, station)` compares a bottom-pressure
  recorder with `obpChain`'s grid at the nearest ocean pixel, across lon
  0/360.
  - `Units = "hPa"` (default) or `"cm"`; hPa is converted with
    100 / (rho_w g) m, 1.019716 cm for 1000 and 9.80665.
  - It returns the anomalies, an AR(1)-corrected correlation, NSE, RMS,
    gain and amplitude ratio.
  - New identifiers: `badInput`, `noOcean`, `ambiguousEpochs`,
    `tooFewEpochs`.
- Neither function has a class route; both are exceptions in
  `class_surface_audit`, because their inputs are means and chain
  outputs, not fields.

### Validated
`tools/dev/validate_ocean_validation.py` (numpy):
- CLAIM 1: trend(r) = trend(total - steric) - trend(mass) to 4.4e-16,
  and a noise-free closed budget gives 1.1e-17 mm/yr.
- CLAIM 2: with AR(1) noise (phi 0.5, 1.5 mm per component, 180
  months), a closed budget is called closed in 92.8% of 400 seeds
  (bound 90%).
- CLAIM 3: a 0.6 mm/yr gap is called open in 100% of the seeds (bound
  80%).
- CLAIM 4: the hPa conversion, the nearest ocean pixel across lon 0/360,
  and the formulas for NSE, correlation, gain and RMS to 1.1e-16.

### Recorded
- No altimetry, Argo or bottom-pressure product is reachable from this
  session. The published budget (WCRP Global Sea Level Budget Group
  2018) is the real-data check for the acceptance machine; no number for
  it is written here.
- Tests: +3 (Correctness 245, Contract 165), 509 runs predicted.

## [6.0.6] - 2026-11-12 - one sea-level equation

A PATCH release, the second step of the plan that 6.0.5 began (Matthias:
"Fix all of them in a single PR and proceed as suggested"). No result
changes. That is proven on A8 against the old code, not argued.

### Changed
- The elastic sea-level equation has one implementation: the private
  `sleSolve`, which solves K land loads at once.
  `shLowLevel.seaLevelFingerprint` calls it with one load, and
  `regionalBasis(..., Ocean = ...)` with every basis column.
- Since v5.30.0 the two had carried their own copies of the loop, which
  was knowingly left as the A17 shape (CLAUDE.md 6.1, 2026-11-06). The
  merge then waited for a Tier-A session to capture a reference.

### Validated
- `testSeaLevelFingerprintIsItsCapturedLoop`: the pre-6.0.6
  `seaLevelFingerprint` body is kept verbatim in the test file (the A33
  pattern), with only its error identifiers renamed.
  - The new function and the captured one must agree **bitwise** on S,
    the grid and info, for a handle load and a polygon load.
  - A CI run on A8 is therefore the proof, without an acceptance-machine
    session.
- `testRegionalBasisOceanIsTheSeaLevelEquation`, which pins a basis
  column against `seaLevelFingerprint`, is unchanged.
- Tests: +1 (Correctness 243), 506 runs predicted.

## [6.0.5] - 2026-11-12 - the 9i review: background-model error, fixed

A PATCH release: ten findings of a code review of 9i (5.31.0), fixed in
one PR (Matthias: "Fix all of them in a single PR and proceed as
suggested"). No API is removed. Two calls were made as recommended:
ambiguous epochs are refused, not paired silently, and only the
`AddNoiseCov` path factorises its noise covariance once.

### Fixed
- `regionalKalman`, a scalar `NoiseCov` with `AddNoiseCov`: the scalar
  was added to every element of C (`diag` of a scalar is that scalar), a
  rank-one all-ones term in place of s I. It is now s I.
- `backgroundErrorCov` with `RemoveMean = false` divided by T - 1
  although no mean was estimated: a T / (T - 1) overestimate, 25% at
  T = 5. The divisor is now T. The default path (`RemoveMean = true`) is
  unchanged.
- `backgroundErrorCov` differenced series whose GM or R differ, so the
  difference carried signal. Refused now, as `bridgeGaps` does, with
  `constantsMismatch`.
- `backgroundErrorCov` let NaN through into all of C. Refused now with
  `nonFinite`, before any difference is formed.
- `backgroundErrorCov` paired epochs many-to-one, so one epoch of TSB
  could enter two differences. Refused now with `ambiguousEpochs`, in
  both directions.

### Changed
- `AddNoiseCov` is checked before the process model and before the
  first pass of `FitClimatology = "filtered"`, not after them.
- `ProcessCov`, `StartCov` and `AddNoiseCov` share one check: P x P,
  finite, symmetric to 1e-12 of the largest element, non-negative
  diagonal. A matrix not symmetric is refused (`badAddNoiseCov`,
  `badPrior`). Before, its lower triangle was ignored by the Cholesky
  factorisation. A noise covariance plus `AddNoiseCov` that is not
  positive definite is now refused as `badAddNoiseCov`, which names the
  option, instead of `regionalNEQ:notPositiveDefinite`.
- With `AddNoiseCov` and a noise covariance that is the same at every
  epoch (scalar, vector or square `NoiseCov`), the sum and its Cholesky
  factor are formed once and only b per epoch. This repeats
  `regionalNEQ`'s weighting in its order, so the records are bitwise
  the per-epoch ones (pinned). With formal sigmas, which change per
  epoch, the factorisation stays per epoch, and the help says so.
- `backgroundErrorCov`'s `info.rank` no longer runs an SVD of the P x P
  covariance (8e11 flops at nmax 96). It is the rank of the P x T
  differences for "full" without Shrink, and otherwise the number of
  positive diagonal elements.
- CI: a fork's pull
  request runs the MATLAB suite on A8 like any other: every astrobayer
  repository is private since 14-Nov-2026, collaborators work from
  forks, and the owner approves each fork run.

### Validated
- `validate_background_error.py` CLAIM 5 (new): with `RemoveMean`
  false, the divisor-T estimate is unbiased. The mean trace ratio is
  1.0016 over 4000 trials of T = 5; the old divisor gives 1.25.
- New tests, 505 runs predicted (Correctness 242, Contract 164):
  - `testRegionalKalmanAddNoiseCovWithEveryNoiseCovShape`: scalar,
    vector and per-epoch `NoiseCov` with `AddNoiseCov`, each bitwise
    equal to `NoiseCov` = (its matrix) + C. The scalar case fails on the
    old code.
  - `testBackgroundErrorCovRefusesBadInput`: the three new identifiers,
    the asymmetric and the indefinite cases.
- `testBackgroundErrorCovIsTheHalfDifferenceCovariance` also pins the
  divisor T and `info.rank`, and the `AddNoiseCov` test has its own
  seed.

## [6.0.4] - 2026-11-09 - every listed fixture is read by the code

A PATCH release (Matthias, 2026-11-09: fix the two fixtures 6.0.3 listed
and no suite named). No toolbox function changes.

### Changed
- `tests/data/SOURCES.json` no longer lists `test_static.gfc.gz`: no
  code reads it (the `.gz` round-trip test gzips its own file). The tag
  `fixtures-2026-08` still carries it; the list names what the code
  needs, 19 of the tag's 20 files.
- `testEveryListedFixtureIsNamedOrCarried` counts the code under
  `tools/` as naming a fixture, beside the suites:
  `gravis_gis_basins.geojson` is read by `tools/audit/audit_gravis.m`.
  Every listed file is now named, so the test passes without a fixture
  folder instead of filtering.

## [6.0.3] - 2026-11-09 - the repository owns its fixture list

A PATCH release (Matthias, 2026-11-09: the repository owns its
test-data list, and the toolbox installer reads it from there). No
toolbox function changes; a data file, four tests and documentation.

### Added
- `tests/data/SOURCES.json`, `{"schema": 1, "sources": [...]}`: the
  third-party files the suites read from the fixture folder, one entry
  per download with `id`, `url`, `files`, `MB`, `licence`, `licenceText`
  and `description`. Today one source, the fixture tag
  `fixtures-2026-08` (20 files, 11 MB). The array is copied verbatim
  from the installer's registry (`tests.data.sources`), where the list
  lived until now and where nothing tied it to the tests.
  It is not in `tests/test_data`: that folder is the fixture checkout
  itself and git ignores it (6.0.1), so a list kept there would be
  untracked and overwritten by the checkout that fills it.
- Four `testContract` tests make the list the authority, reading the
  names from the suites rather than restating them:
  `testFixtureListIsWellFormed` (schema 1, every field present, unique
  ids, unique file names); `testFixtureListCoversEveryFixtureTheSuitesOpen`
  (every literal name joined to the fixture folder is listed;
  `nope.shm`, opened on purpose without existing, is the one exception,
  asserted as an exact set); `testEveryListedFixtureIsNamedOrCarried`
  (every listed file is named by a suite or present in the fixture
  folder; it filters with no fixture folder, naming the two files no
  suite names); and `testFixtureFolderHoldsEveryListedFile` (the
  fixture folder holds every listed file; filters with no folder).
  Each was fault-injected: a wrong schema, a duplicate id, a missing
  field, a dropped name a suite opens, an unread name, no folder and a
  folder missing one file each turn exactly the expected tests red or
  filtered. 499 -> 503 runs (Contract 159 -> 163).

### Recorded, not changed
- Two fixtures are carried by the tag and read by no suite:
  `gravis_gis_basins.geojson` and `test_static.gfc.gz` (a `.gz` round
  trip test gzips its own file). The list keeps them because it is the
  registry's, verbatim; dropping them is Matthias' call.

## [6.0.2] - 2026-11-09 - the docs audit skips what git ignores

A PATCH release. Only the documentation gate changes; no MATLAB file.

### Fixed
- `doc_sync_audit`'s one-location rule ("HTML pages live in html/
  only") walked the whole tree, so with the fixtures present it flagged
  the three fetched pages `tests/test_data/icgem_*_fixture.html`.
  It now skips what git ignores (Matthias, 2026-11-09: "skip files that
  git ignores"), asked through one `git check-ignore -z --stdin` call.
  git never reports a tracked file as ignored, so a tracked second copy
  is still a finding, and so is an untracked page that no rule ignores;
  without git nothing is skipped. Pinned by four tests in
  `tools/tests/test_doc_sync_pdf.py` (`SecondHtmlCopies`); a probe page
  in `docs/` is still caught.

## [6.0.1] - 2026-11-09 - an install leaves `git status` empty

A PATCH release (Matthias, 2026-11-09: "The uncommitted changes are due
to the generation of help text while installing. This shall not
generate uncommitted changes."). Only `.gitignore` changes; no MATLAB
file, no fetch and no folder moves.

### Fixed
- After an install by the toolbox installer, `git status` listed two
  untracked items: `tests/test_data/` and `tests/runAllTests_results.txt`.
  `.gitignore` now ignores everything an install or a test run writes:
  - `tests/test_data/`, where the installer fetches the test fixtures
    (the tag `fixtures-2026-08`) and CI checks them out. The fixtures
    stay there (Matthias' decision); they are only no longer reported.
  - `tests/runAllTests_results.txt`, the log `runAllTests` overwrites on
    every run, and the installer runs the tests after an install.
  - `html/helpsearch-v*/` and `html/custom_toolbox.json`, what
    `builddocsearchdb` writes when `setup_shAnalysis(Docs = true)` builds
    the help-browser search index (R2026a: `helpsearch-v4_en/` and the
    JSON). The setup help already said the index is not committed.
- The rule `!tests/test_data/ITSG-Grace2018_n96_2008-04_head12.snx` is
  gone. It was written on 2026-08-10 (`671d6e8`) to keep that file
  tracked, but v3.26.3 (`dc01482`) took all 20 fixtures out of the
  repository, this one included. Since then the rule said a file was
  shipped that was not. The fixture comes from the fixture tag like the
  other 19.

## [6.0.0] - 2026-11-08 - every download goes to the data pool

A MAJOR release (Matthias, 2026-11-08: "All data go always to the data
pool. Only model code or libraries go to the toolbox."; the contract is
the installer's `docs/DATA_POOL.md`). MAJOR because a documented call
stops working: on a machine with no data folder set, `dataFolder()`,
every fetcher's default `Dest` and `setup_shAnalysis(Download = "core")`
used to fall back to `<toolbox>/data`, and now refuse.

### Changed
- `shLowLevel.dataFolder` resolves the data pool, in this order:
  - the stored preference `getpref('shAnalysis', 'dataFolder')`, set by
    `shLowLevel.dataFolder(PATH)` or `setup_shAnalysis(DataFolder = ...)`;
  - `<DATAPOOL>/GravityField`;
  - `<READING_DATA_POOL>/GravityField`, the older name, still honoured;
  - otherwise `shLowLevel:dataFolder:noDataPool`. The message names
    `DATAPOOL` and the `DataFolder=` option.
  - There is no `<toolbox root>/data` default any more. A folder inside
    the toolbox is refused, given or stored
    (`shLowLevel:dataFolder:insideToolbox`).
- `shLowLevel.dataFolder("reset")` removes the preference and returns
  what the pool resolves to now, `""` when neither variable is set. It
  neither refuses nor creates a folder. Until now it returned
  `<toolbox>/data` and created it.
- New option `Probe = true`: the same lookup with no side effect. It
  creates no folder and returns `""` instead of refusing. `readDDK`'s
  `"DDK<n>"` names, `twsChain`'s DDK search, the demos' series discovery
  and `setup_shAnalysis`' summary use it, so their other candidates
  still serve with no data pool set.
- `setup_shAnalysis` sets the path with no data folder set; then
  `summary.dataFolder` is `""`. A `Download` level above `"none"`
  refuses with `noDataPool` before any fetcher runs. `DryRun` reports
  the folder through the same resolver instead of a copy of it.
- The fetchers are unchanged: their default `Dest` was already a
  `dataFolder()` subfolder (`TN`, `DDK`, `loveNumbers`, `static`,
  `series/itsg/{monthly,daily,sinex,background}`, `series/<icgem>`,
  `series/GAX`), and `Dest =` still wins.
- Committed files stay where they are. `data/gravis` is found through
  `gravisDataFolder` and `readBasin`, and the test fixtures through
  `testDataDir`; neither reads `dataFolder()`.
- `tools/audit/*.m` and `tools/dev/machine_accept_v3110.m` read the pool
  through `dataFolder()` instead of `E:\DATAPOOL\GravityField`;
  `audit_tws` reads the Love numbers from `testDataDir()`.
  `validate_readgrid.py` falls back to `<DATAPOOL>/GravityField/GravIS`.
  The `fetchGAX`, `obpChain` and guide examples use
  `<dataFolder>/series/GAX`, the `fetchGAX` default, not a machine path.

### Fixed
- `standardChain`'s default TN-13 and TN-14 paths read `<dataFolder>/tn`
  while `fetchTN` writes `<dataFolder>/TN`. That is one folder on
  Windows and two on Linux and macOS, where the chain never found a
  fetched file. The chain now reads `TN`.
- `twsChain` looks for the DDK binary only in `<dataFolder>/DDK`, the
  folder `fetchDDK` writes. The lower-case `ddk` it also tried is gone:
  one spelling per folder, the writer's.
- `readDDK:notFetched` names every folder it looked in, not only the
  first.

### Tests
- `testContract/testDataFolderResolvesThePool` (new) drives the
  resolution order, `Probe`, both refusals, `"reset"` and
  `setup_shAnalysis` with no data folder. It restores the preference,
  both variables and the path.
- `testContract/testStandardChainReadsTheTNFolderFetchTNWrites` (new):
  `fetchTN` fills a fresh data folder from a local mirror of the
  fixtures. Then the chain runs on its defaults, and the TN paths it
  records must be the ones `fetchTN` wrote, compared case-exactly.
  Fault-injected: with `'tn'` put back, the test fails on Windows too.
- `testContract/testDataFolderAndDDKNames`: `"reset"` returns `""` with
  no pool set, where it asserted a path ending in `data`.
- `testCorrectness/testTwsChainFindsTheDDKFileOnTheDefaultPath` also
  finds the file in `<dataFolder>/DDK` with no `DDKFolder`.
- `testRobustness/testSetupPathIdempotent` compares `summary.dataFolder`
  with the resolver; `testUserSuppliedDDKFiles` probes the data folder.
- `testContract/testAPIExamplesRun` points the data folder at a
  temporary pool holding the Love-number fixture. The
  `fetchLoveNumbers()` example takes its skip-if-present path offline,
  runs where no pool is set, and no longer writes into the toolbox's
  `data/` folder, as it did on A8 until now.
- `tools/tests/test_count_tests.py`: `EXPECTED_RUNS` 497 -> 499.

### Measured
- Tier A on MATTHIASPC (R2026a), the worktree first on the path, the
  preferences in a copied `prefdir`, fixtures from a copy. Predicted 499
  runs (Contract 159); both runs ran 499.
  - With the owner's preferences (`dataFolder` = the pool): 491 passed,
    6 failed, 2 incomplete (opt-in).
  - With no `dataFolder` preference and neither variable set (A8's
    case): 491 passed, 6 failed, 2 incomplete. One of the six was
    `testAPIExamplesRun` (`fetchLoveNumbers()` refused); fixed above,
    then it passed alone in the same configuration.
  - The other failures are not this change.
    `testVersionMetadataIsConsistent` fails in any worktree (folder
    name). The speed budgets failed under load from other MATLAB
    sessions: a control run of `testPerformance` on `origin/main` failed
    `legendre_n360` and `legendre_n720` the same way.

## [5.31.3] - 2026-11-08 - the GravIS real-data tests survive a newer download

A PATCH release (Matthias: "Fix them both and ensure that the test will
also work with future downloads"). One behaviour change: where the two
GravIS chains look for a basin file.

### Fixed
- `shLowLevel.twsChain` and `shLowLevel.gravisRegionChain` (behind
  `greenlandChain` and `antarcticaChain`) failed with `missingBasins`
  when GRAVISFOLDER held the GravIS tables but not the basin GeoJSON.
  A GravIS aux download has no basin file, and the acceptance machine's
  folder had none.
  - The polygons ship in `data/gravis`, and `readBasin` already found
    them there by name. The chains looked only at a path or in
    GRAVISFOLDER.
  - Both now look at a path, then GRAVISFOLDER, then `data/gravis`. A
    file in GRAVISFOLDER still wins.
  - Unlike the correction tables, the polygons do not trail the
    solutions, so the shipped copy never goes stale.
- `testContract/testGravisChainsRealData` now runs on the span its
  reference numbers belong to: `SpanEnd = 2025.96`, 252 months.
  - Measured with the real series: 259 months moved the Amazonas
    amplitude by 0.02 cm, and a 247-month span moved it by 0.09 cm.
  - The tolerances are unchanged.
- `testRobustness/testReadGridOnTheGravISGrid` failed on the 2026-09-29
  edition of the GravIS TWS grid, which has 260 months.
  - GFZ does more than append a month: it rewrites the whole file. All
    four pinned first-epoch cells moved by 7.45e-7 cm, and scipy
    (`validate_readgrid.py`, CLAIM 3) reads the same new values as
    `readGrid`.
  - The scipy pins now apply to the 256-month edition the oracle read.
  - On any other edition the test checks:
    - the axes, the units and the ocean NaN count;
    - the first epoch, and the oracle's last epoch found by its value;
    - that the epochs increase;
    - each of the four cells at the first, the oracle's last and the
      newest epoch, equal bit for bit to the netCDF library's raw read.
- `testContract/testDrivenGuardsOfChainFolders` pins the fallback in
  both chains, plus `missingBasins` for a name found nowhere.

### Measured
- On MATTHIASPC (Tier A) with real data:
  - COST-G RL02.1, 259 months;
  - the GravIS folder `E:\DATAPOOL\GravityField\GravIS`, which has no
    basin file;
  - the TWS grid, 260 months, date_created 2026-09-29.
- The six GravIS and chain-guard tests in `testContract` and the grid
  test pass. Before the fix, `testGravisChainsRealData` errored and the
  grid test failed.

## [5.31.2] - 2026-11-07 - two real-data tests measure only the months TN-14 covers

A PATCH release, tests only (Matthias: "Go for 1").

### Fixed
- `testScience/testBridgeGapsAgainstGRACE` and
  `testScience/testExcitationAgainstESMGFZ` errored with
  `shCoefficients:applyTN14:epochNotInTable`.
  - The cause: a series folder grows every month, but the pinned TN-14
    table (`fixtures-2026-08`) does not. Its last entry is centred at
    2026.45, and COST-G RL02.1 on the acceptance machine now runs to
    July 2026.
  - Both tests now keep only the months `applyTN14` itself would accept:
    a table entry within its default Tolerance, 0.05 yr. They log how
    many months they left out.
  - The fixture is unchanged.
- Measured on MATTHIASPC (Tier A):
  - COST-G RL02.1, 259 months, of which 1 was left out.
  - HLSST_SLR_COMB2023s kalman, 240 months.
  - ESMGFZ HAM/SLAM v1.2.
  - Both tests pass; before the fix both errored.

## [5.31.1] - 2026-11-07 - fetchICGEM: a partial series resumes, a rate limit stops it

A PATCH release: two fixes to `shLowLevel.fetchICGEM`'s series download
(Matthias: "Fix the two weaknesses"). No option or output changed; one
new warning identifier.

What happened in the field: QuantumFrontiers HLSST_SLR_COMB2023s on the
acceptance machine, 2026-11-07. ICGEM refused the series archive. The
per-file fallback then sent 480 requests into the rate limit, and 114 of
them failed. The next call reported the 168 files left on disk
"present, skipped", and kept doing so: without `Update = true`, which
downloads everything again, the series could never be completed.

### Fixed
- **An interrupted series download is no longer "present".**
  - The per-file path writes a marker `.fetchICGEM-incomplete` into the
    series folder before its first request. It removes the marker only
    once every file has arrived; a completed archive removes it too.
  - A folder that holds the marker is not skipped: the next call
    resumes, and the per-file path fetches only the missing files.
  - `Mode = "files"` now always reads the listing and fetches what is
    missing. That completes a folder an earlier version left partial,
    which carries no marker.
- **A rate limit stops the download instead of feeding it.**
  - In `Mode = "auto"`, a refused series archive (HTTP 429) no longer
    falls back to one request per file. The call stops, marks the
    folder and warns.
  - The per-file loop stops at the first file still refused after its
    `Retries`.
  - `Pause` now also follows a failed file; before, a failure went
    straight on to the next request.
  - New warning `shLowLevel:fetchICGEM:rateLimited`: the same call, made
    later, fetches only what is missing.
- **A 429 is recognised by its status phrase** ("status 429",
  "HTTP 429", "Too Many Requests"), not by the bare digits.
  - The message also carries the URL, and COST-G names such as
    `GSM-2_2004290-...` hold "429": a failure on such a file was retried
    as if rate-limited.
  - This applies to the existing 30/60/120 s backoff as well.

### Not changed
A failure that is not a 429 still lets the per-file loop continue with
the next file. On 2026-11-07, 80 of the 114 HLSST failures were a
transport error ("A low level error has occurred") that could not be
reproduced afterwards. The fix does not guess what it was.

### Tests
- `testRobustness/testFetchICGEMSeriesResumesAndStopsWhenRateLimited`
  runs offline through a local mirror. The refusal is a mirror path
  whose error message carries "HTTP 429", as a refused request's does.
  It covers four cases:
  - the per-file stop, with no request after the refused file;
  - the marker, and the resume of a marked folder;
  - no fallback after a refused archive;
  - `Mode = "files"` completing an unmarked partial folder without
    fetching a present file again.
- Against v5.31.0 the test fails 13 verifications across the first
  three cases; with the fix it passes. `testFetchICGEMSeriesOffline`
  passes on both.

## [5.31.0] - 2026-11-06 - WP9 9i: background-model error as an additive SH covariance

A MINOR release: one new function, one class route and one option of
`regionalKalman` (Matthias: "Merge and go ahead with 9i").

### Added
- `shLowLevel.backgroundErrorCov(tsA, tsB)` estimates the covariance of
  the error of a background model from two releases or two models of it.
  Examples are AOD1B and ocean tide models: products a GRACE solution has
  had removed, whose error is not in its formal covariance.
  - The estimate is taken at the common epochs, with the mean difference
    removed: C = Split * S_d, where S_d is the sample covariance of the
    differences. `Split` defaults to 1/2 for two independent errors of
    equal size; use 1 for a much better reference.
  - `Structure` is "full", "diagonal" or "degree" (isotropic), with
    `Shrink` toward the diagonal.
  - `info` carries the epochs, the rank, the per-degree RMS and the mean
    difference removed.
  - New identifiers: `badSeries`, `tooFewEpochs`.
- `ts.backgroundErrorCov(tsB)`, the class route.
- `regionalKalman(..., AddNoiseCov = C)` (and `ts.regionalKalman`):
  - In solution mode, C is added to every epoch's noise covariance, the
    formal sigmas' or NoiseCov's.
  - It is refused in record mode, where it belongs in the records'
    covariances.
  - New identifier `regionalKalman:badAddNoiseCov`.

### Validated
`tools/dev/validate_background_error.py` (numpy):
- CLAIM 1: with 4000 epochs and P 77, the full estimate is within 0.064
  of the truth (bound 3 sqrt(P/T) = 0.416), the diagonal within 5.0%
  (bound 6.7%), and an offset between the releases is removed.
- CLAIM 2: the degree form is unbiased for an isotropic error.
- CLAIM 3: two releases sharing an error with correlation 0.5 give
  0.501 of it. This is the stated limitation: (1 - rho) C.
- CLAIM 4: a closed loop with Lmax 12, VAR(1), 60 epochs and 20 seeds.
  The background error is four times the formal variance at degrees 2-4.
  - Formal noise only: pooled z-rms 1.378.
  - Formal noise plus C from 60 months of release differences: 0.973,
    with the lower error in 20 of 20 seeds.

### Recorded
- It is L2 only, as the row says. An error both releases make alike is
  invisible to it, and the full answer is an L1B inversion (HB-STAR),
  which is not this toolbox's.
- No real release pair was read: neither AOD1B RL06/RL07 nor two tide
  models are reachable from this session. The real-data size of the
  effect is debt for the acceptance machine.
- `kalmanChain` did not get `AddNoiseCov`. With constant formal sigmas,
  `NoiseCov = diag(sigma^2) + C` does the same there, which is exactly
  the identity the new MATLAB test pins for `regionalKalman`.
- Tests: +3 (Correctness 241, Contract 157), 496 runs predicted.

## [5.30.0] - 2026-11-06 - WP9 9h: land mass and its sea-level fingerprint, solved jointly

A MINOR release: new options on `regionalBasis` and a new output of
`regionalKalman` (Matthias: "Merge and go ahead with 9h").

### Added
- `regionalBasis(..., Ocean = ocean, kn = kn, hn = hn)` (and the
  `ts.`/`g.regionalBasis` routes): every column of T becomes the land
  part of its basis function plus the elastic sea-level response that
  land mass causes.
  - The response uses the equations of `seaLevelFingerprint` (Farrell &
    Clark 1976, elastic, no rotation, fixed coastlines), solved for all K
    columns at once on the OverSample grid.
  - B.Proj is rebuilt from the new T. For "slepian" it is then no longer
    G'.
  - The coefficients are LAND mass, and each column's total mass is zero
    by construction.
  - New field `B.fingerprint` carries the ocean mask, the iterations,
    `converged`, `massResidual` and `coreLandEWH` (1 x K, each column's
    mean land EWH over the region core).
  - New options `SeaLevelTol` (1e-12) and `SeaLevelMaxIter` (200).
  - `kn` is now accepted with any type when `Ocean` is given, and `hn`
    only then. Both must cover degrees 0..Lmax, with 1 + k1 non-zero
    (the CE frame).
  - New identifier `regionalBasis:badOcean`: Ocean with Type "sh", or an
    ocean that covers none or all of the sphere.
- `regionalKalman` output `out.landMean` (mean, sigma): the region's mean
  land EWH the coefficients carry, `coreLandEWH * a`, with its sigma
  from the full smoothed covariance. It is [] for a basis without Ocean,
  and the background is not in it.

### Validated
`tools/dev/validate_sea_level_basis.py` (numpy):
- CLAIM 1: the iterated column solve equals a dense solve of the same
  equation to 7.5e-15.
- CLAIM 2: every column conserves mass to 1.2e-15.
- CLAIM 3: the solve is linear to 8.0e-16.
- CLAIM 4: a closed loop with leakage across the coast. Lmax 30, a
  Greenland-like box whose edge is the coast plus a second continent;
  the truth is -100 kg/m^2 of land loss and its sea-level response, fit
  with an rbf Kaula basis.
  - Without the fingerprint, the ocean response shifts the land mass of
    a coastal-masked basis by +5.7% (300 km buffer) and +6.6% (600 km).
  - With the fingerprint, the estimate is within 0.6% and 0.2% of the
    same basis on a truth without ocean response. That baseline is the
    basis' own representation error, -6.1% and -1.5%.
  - The unmasked rbf basis recovers 0.64 and 0.83 of the loss: the
    leakage across the coast.
- CLAIM 5: with 5% noise at 600 km, the estimate stays within 1.51% of
  the truth over 20 seeds.
- CLAIM 6: the rebuilt projector reproduces the basis to 2.5e-11.

### Recorded
- CLAIM 4 was amended after its first run. It was written as "the
  fingerprint basis within 2% of the TRUTH, the masked basis biased
  >= 3%" for one buffer, with bounds from an exploratory run on a coarser
  node selection.
  - At 300 km that form is refuted: the representation error (-6.1%) is
    larger than the bias and cancels it in the masked basis (-0.36%).
  - The claim is now made against the representation error, at both
    buffers. CLAIM 4R keeps the refuted form and fails if it ever holds.
- The sea-level equation now has two implementations:
  `seaLevelFingerprint` for one load, and `regionalBasis`'s column solve.
  - The second is a vectorised copy of the first. It was not merged
    into it, because that would change `seaLevelFingerprint` without a
    captured reference, and this is a Tier-B session.
  - The two are pinned against each other by
    `testRegionalBasisOceanIsTheSeaLevelEquation`.
- The rbf/mascon projector moved into a local function, `lsProjector`,
  that the Ocean path also calls. The statements are unchanged.
- Tests: +3 (Correctness 239, Contract 156), 493 runs predicted.

## [5.29.0] - 2026-11-06 - WP9 9g: a non-stationary SPDE-Matern prior for the regional Kalman filter

A MINOR release: one new function, two options on `regionalKalman` and
one class route (Matthias: "Go ahead with 9g").

### Added
- `shLowLevel.maternCovariance(idx, PracticalRangeKm = rho, Sigma = s)`:
  the covariance of the SH coefficients of the Gaussian field of the
  stochastic PDE of Lindgren, Rue and Lindstroem (2011), alpha = 2:
  (kappa(x)^2 - Laplace)(tau(x) u) = W, kappa = sqrt(8) / rho. The two
  fields are the LOCAL practical range [km] and the LOCAL pointwise
  standard deviation. Scalars give the stationary Matern field, and
  function handles f(latDeg, lonDeg) give a non-stationary one.
  - It is discretised by Galerkin in the SH of degrees 0..Lmax in place
    of Lindgren's finite elements. The multiplications by kappa^2 and
    1/tau are quadrature Gram matrices on an over-sampled Gauss-Legendre
    grid, built one ring at a time: Cov = M A^-1 A^-1 M / (4 pi). The
    index' degrees are taken as the sub-matrix.
  - tau is set so that a constant Sigma is the pointwise standard
    deviation EXACTLY.
  - With `kn`, Sigma is in metres EWH and C is the covariance of Stokes
    coefficients. Without `kn` the field is the coefficients' own SH
    expansion.
  - `MaxMemGB` (8) refuses beyond the five (Lmax+1)^2 square matrices of
    the solve: 0.55 GB at Lmax 60, 3.5 GB at Lmax 96.
- `ts.maternCovariance(...)`: the route on `shIndex(ts.nmax)` with the
  series' GM and R (the `buildCondFun` precedent).
- `regionalKalman` / `ts.regionalKalman`, new options:
  - `ProcessCov = C` replaces the process noise the model series gives
    with Proj C Proj'. The VAR coefficients still come from the model
    series. QScale, QBlocks and EstimateQScale scale the prior as they
    scale an estimated Q, so 8i's block scales are the coarse form of a
    Sigma that varies in space.
  - `StartCov = C` replaces Sigma0, the filter's start.
  - The new fields `out.processCov` and `out.startCov` say which was
    used, and a matrix of the wrong size or a non-finite one is refused
    as `regionalKalman:badPrior`.
  - Without either option the chain is unchanged.

### Validated
`tools/dev/validate_matern_prior.py` (numpy, mpmath):
- CLAIM 1: the stationary covariance's Legendre series equals the closed
  form d/dlambda [P_nu(-cos psi) / (4 sin(pi nu))], nu (nu + 1) =
  -lambda, to 1.1e-14 of C(0).
- CLAIM 2: constant fields give the diagonal Matern degree variances to
  3.0e-14 and the pointwise std to 5.4e-13.
- CLAIM 3: a pair covariance is the truncated series to 3.0e-16.
- CLAIM 4: a range of 1500 / 3000 km and Sigma 2 / 1 in the two
  hemispheres give, deep in each half, the local Sigma within 0.34% and
  the local correlation distance within 0.47%.
- CLAIM 5: the covariance is symmetric and positive definite.
- CLAIM 6: a VAR(1) closed loop with the true non-stationary prior as Q
  gives z-rms 0.98-1.02 over 20 seeds. A diagonal Q from a 60-epoch
  model series gives 1.14, and the stationary prior of the mean
  parameters 1.08. The true prior has 0.94 of their error in every seed.

The gain is modest, and it is honesty more than accuracy: a model series
cannot estimate the structure, and a prior supplies it.

### Recorded
- HB-STAR's own parameterisation of the two fields was not found (a web
  search returned Lindgren et al., R-INLA and Fuglstad et al., not
  HB-STAR). What is built is the published SPDE with log-range and
  log-sigma fields the caller supplies, the form R-INLA uses. Choosing
  or estimating the fields from data is not part of this release.
- CLAIM 4's bounds (1 and 2 percent) were set after one exploratory run
  at the same configuration (0.2 and 0.7 percent).
- The closed loop runs in the oracle only. The MATLAB tests pin the
  covariance (CLAIMs 2, 4, 5) and the identities of the chain: Q =
  Proj C Proj' bitwise, QScale on top of it, StartCov on Sigma0 alone.
- Tests: +4 (Correctness 237, Contract 155), 490 runs predicted.

## [5.28.1] - 2026-11-06 - WP8 8j: LGD records in a mascon basis, closed loop

A PATCH release: an oracle and two tests, no change to any function.
This is the shAnalysis half of lgdToolbox's decision D141 (its R-049,
Matthias: "Go ahead with all three of them"). lgdToolbox hands a regional
filter its LGD records (`regionalNEQ` kind "lgd", row 8h), not a Route C
state. Its R-048 study had found, with Route C's estimator, that an
isotropic prior cannot give a localised load an honest sigma, and that
mascons at the right mass scale can. The question here is whether this
toolbox's own chain - `regionalBasis(Type = "mascon")`, the process model
from a model series, `regionalKalman` with LGD records - does the same,
and how it fails.

### Added
- **Oracle `tools/dev/validate_regional_lgd_mascon.py`.** A closed loop
  written independently of the MATLAB code, with its claims committed
  before the run (`0d3ccec`).
  - Set-up: nmax 30; a 300 km Gaussian load at 51 N 12 E (AR(1), sd
    0.20 m); a broad global field of about 2 cm; 30 daily epochs of 400
    LGD records; 16 mascons of 403 km over a 1200 km cap plus 600 km.
  - Model series: the right one (A), an isotropic one (B), amplitude / 5
    (C), C with `EstimateQScale` (E), and a 1000 km footprint (D).
  - The filter and smoother equal the dense joint posterior (states
    9.7e-16, covariances 3.1e-15).
- **`testRegionalKalmanLgdMasconNeedsTheBackground`** and
  **`testRegionalKalmanLgdMasconFailureModes`** in `testCorrectness`.
  They run the same loop through the MATLAB chain over four seeds.
  On MATTHIASPC (Tier A), with the 0.8 background:
  - model A: point z-rms 1.15; without the background, basin z-rms
    1.65, falling to 0.99 with it;
  - point z-rms B 1.86, C 2.08, E 1.46, D 5.51;
  - E's alpha median 2.42;
  - D's point error 4.0x A's.
  486 runs predicted.

### Measured (20 seeds, the oracle)
- **CLAIM 2 was refuted: without a background even the right model is
  overconfident.** The basin mean's z-rms is 1.80 and the point value's
  1.41.
  - The basis represents a median 0.67 of the truth's energy over the
    buffered region. The broad field is global, and the part the
    regional basis cannot carry reaches the records as signal that
    neither the state nor the noise model holds.
  - An exploratory run placed the cause. With the field at 0.1 of its
    size the z-rms is 1.02 / 1.06.
  - The claim stays in the oracle as REFUTED. It fails if it ever holds,
    because the record would then be stale.
- **With 80% of the broad field as `Background` (row 8e) the right model
  is calibrated:** z-rms 0.96 basin and 0.97 point, 96% within 2 sigma.
  The basin error falls from 0.198 to 0.109 cm. These claims (7-10) were
  written before their run.
- **The failure modes F175 named hold in this chain**, all at the point
  value. The basin mean stays calibrated for B and C (z-rms 0.99, 1.01).
  - isotropic model (B): z-rms 1.65;
  - amplitude 5x too small (C): z-rms 1.85;
  - `EstimateQScale` (E) sees part of C's scale: alpha median 2.08 where
    the load part's truth is 25, and z-rms 1.31;
  - a 1000 km footprint (D): 4.4x the point error and z-rms 5.23.

### What it means for a user
LGD records into `regionalKalman` need a global background: remove-
compute-restore of what the regional basis cannot hold, as for SH
solutions in 8e. With it, a mascon basis and a model series of the right
footprint and scale give an honest sigma for a localised load. A wrong
scale is only partly repaired by `EstimateQScale`, because Q is scaled
as one block and Sigma(0) is not scaled at all. A wrong footprint is not
repaired by anything here.

## [5.28.0] - 2026-10-29 - WP9 9f: low degrees estimated jointly, not substituted

A MINOR release: one new low-level function, no change to any existing
call.

### Added
- **`shLowLevel.neqAddCoefficients(neq, idx, obs)`** adds independent
  values of single coefficients - C20 and C30 from SLR (`readTN14`),
  degree 1 from `readTN13` - to a normal equation as pseudo-observations
  (value and 1-sigma), so they are estimated jointly with the rest
  instead of substituted into the solution. Where the normal equation
  lacks a coefficient (degree 1 in a GRACE NEQ), the index is extended
  with zero rows and columns, and every coefficient the extension adds
  must be observed. `ltpl` and `nobs` are updated where present, so the
  result still enters `neqCombine`'s VCE. It takes `N`/`b` records or a
  `readSINEX` NEQ.
- **Oracle `tools/dev/validate_neq_low_degree.py`.** The result is the
  stacked least-squares solution (2.2e-15) with a consistent l'Pl
  (3.0e-16). Degree 1 is substitution, exactly: a GRACE NEQ carries no
  degree-1 information, so the padded block is uncoupled.
  - C20/C30 are joint. On a synthetic polar-gapped design the other
    zonals' RMS error is 0.99 of substitution's at a C20 correlation of
    0.12 and 0.75 at 0.77, as an exact covariance ratio, with a 40-seed
    Monte Carlo agreeing.
  - The claim was first written as the Monte Carlo ratio below 1. It
    failed at 1.005 at correlation 0.12, where the expected gain is far
    below what 40 seeds resolve, and moved to the exact ratio.
- Three tests: `testNeqAddCoefficientsIsStackedLeastSquares`,
  `testNeqAddCoefficientsDegreeOneIsSubstitution` and
  `testNeqAddCoefficientsRefusesBadInput`. 484 runs predicted.

### Why not SLR normal equations, as the row said
- No public source of SLR gravity normal equations was found (desk
  check, 2026-10-29). The ILRS weekly SINEX carry station coordinates and
  EOP. The SLR NEQs that exist go to COST-G (AIUB, CNES) or stay inside
  projects.
- SLR solutions with sigmas are public, and they enter a normal equation
  as pseudo-observations. That is what this release builds, by
  Matthias's choice, with degree 1 included.
- TN-13 is itself computed from GRACE, which would count GRACE's
  information twice in a joint estimate. Here it cannot, because nothing
  couples degree 1 to the rest, and for the same reason degree 1 gains
  nothing over substitution.

### Recorded, not measured
- The gain on real normal equations is set by their C20/C30
  correlations, which have not been measured. That needs an ITSG NEQ on
  the acceptance machine.
- The tide system, GM/R and full-value parametrization of the values must
  match the normal equation's. The function cannot check them, and its
  help says so.
- The 5.27.4 board row records its A8 run (green on the third attempt,
  after Windows Update) and its merge (#145).

## [5.27.4] - 2026-10-27 - WP9 9e: who publishes normal equations

A PATCH release: documentation only, no MATLAB file changed. Row 9e
asked a data question first - which analysis centres besides ITSG
publish monthly normal equations that `neqCombine`, and `kalmanChain`'s
multi-center neq mode, could combine. It was answered from the desk;
nothing was built.

### Recorded (CLAUDE.md 9e and 6.1)
- **Found, by web search; no file was opened.** GFZ: monthly RL06
  (GRACE) and RL06.x (GRACE-FO) normal equations in SINEX to d/o 96 at
  ISDC, since 2020. A Zenodo dataset (record 22122647, PyHawk): monthly
  reduced NEQs in SINEX, degrees 2 to 60, 2002-04 to 2026-06. CNES/GRGS
  and AIUB provide unconstrained monthly NEQs to COST-G; no public
  download was found for either.
- **Why nothing was built.** `readSINEX` is verified against ITSG files
  only and asks to be checked against each provider's file. This
  sandbox reaches neither data host, and A8 does not reach
  `isdc-data.gfz.de` or `isdcftp.gfz.de`, measured 2026-10-24. Reading
  one GFZ file, on the acceptance machine, is the next step.
- **What a combination meets first, read from the code.** `neqCombine`
  needs one `shIndex` and one set of background models for every
  contribution. GFZ's d/o 96 matches ITSG's degree-96 index; whether the
  backgrounds agree was not checked. A degree-60 NEQ (PyHawk) would need
  the higher degrees reduced out first, which no public function does
  for a SINEX NEQ yet.
- The 5.27.3 board row records its merge (#144, 2026-10-27).

## [5.27.3] - 2026-10-26 - the DRIVEN backlog, driven

A PATCH release: tests only, no toolbox code changes. Written against
5.24.1 and ported onto 5.27.2; the identifiers WP9 added since were
already named by their own tests.

### Added (tests)
- **Sixteen `testContract` methods drive 98 of the 108 identifiers**
  that no test named. They cover the file readers, the chains and their
  folder plumbing, the fetchers on local mirrors and refused connections,
  the numerical lanes, and the writers, plots and class methods. Each
  call reaches its raise site with an input that passes every guard in
  front of it: 399 of the 409 raised identifiers are now named by a
  test.
- **The 10 left in `tools/undriven_ids.txt` each carry the reason** no
  offline test can reach them. Three need hardware or rendering that CI
  does not have: an MPEG-4-less platform, and geoMap frames for two
  `writeAnimation` checks. Two need a live server: `webFetch:httpError`,
  and `fetchGAX:noFiles`, whose catalogue always comes from the network.
  Two would change the machine they run on (`setup_shAnalysis`'s
  savepath and docsearch failures). One needs an installation
  without its own `data/gravis`, and one a Live Script converter that
  fails: `makeTutorials:noConverter` was driven by a folder at the `.mlx`
  target, and on A8 the converter wrote through it, so the first CI run
  failed that check and the identifier went back on the list. `fetchTN:mirrorMissing` is in the list
  for a different reason: `fetchTN` catches it itself (below).

### Recorded, not changed
- `fetchTN:mirrorMissing` is raised and caught inside `fetchTN`, as its
  help says, so a caller sees only the message in `info.failed`;
  `fetchLoveNumbers:badFormat` is caught the same way inside the fetch
  loop and escapes only on the skip-and-reparse path, which the new test
  drives.
- `buildCondFun:zeroKernel` cannot fire for the reason its message gives:
  `kernelFactors` refuses 1 + kn = 0 first; only R = 0 reaches it.
- `neqCombine`'s `red <= 0` and `vceRescale`'s `max(s, eps)` let a NaN
  through: the first is then reported as `redundancyInvariant`, the
  second becomes eps silently.
- `readDDK`'s big-endian `badBinary` assert and two `fileNotFound`
  asserts after an `isfile` check cannot fire.
- `fetchGAX` takes its catalogue from the network only; a `Source`
  option would make `noFiles` testable.

## [5.27.2] - 2026-10-24 - WP9 9d: the closed loop at full size, as an opt-in measurement

A PATCH release: one opt-in test, a prediction script and two inputs of
the CI workflow's manual run. No function, help block or default changes;
an ordinary CI run filters the new test.

### Added
- **`testRegionalClosedLoopAtFullSize`** (testRobustness), opt-in by
  Matthias's choice ("Make it opt-in"): the data flow of WP8 row 8f at
  full size on synthetic data - per month one SH normal matrix
  N_t = D + V_t V_t' (P x P, formal variances plus a rank-20 stripe
  pattern that changes every month), the month's noise drawn through
  chol(N_t), the normal equation carried into an RBF basis of the Elbe by
  `regionalNEQ(B, "neq")` and released, then `regionalKalman` in records
  mode with the process model from an independent realisation. It logs,
  per degree, P, K, the predicted and the measured memory peak, the
  largest allocatable array, seconds per month and for the filter, and
  the RMS of (estimate - projected truth) / sigma - reported, not
  asserted. It asserts that the loop completes with finite estimates and
  positive sigmas, or fails with the statement that one P x P matrix
  exceeds the largest array the machine can allocate. Switched on by
  `SHX_CLOSEDLOOP_NMAX` (e.g. "60,96") or the preference
  `ClosedLoopNmax`; `SHX_CLOSEDLOOP_MONTHS` sets the months (12).
- **`tools/dev/closed_loop_budget.py`**: the prediction the measurement
  is read against - three P x P matrices at the peak (the stripe update's
  temporary, N_t, its factor), since no stack over months is formed:
  0.31 GB at nmax 60, 1.98 GB at nmax 96, 4.79 GB at nmax 120.
- **CI**: the workflow's manual run (`workflow_dispatch`) takes
  `closed_loop_nmax` and `closed_loop_months` and passes them to the test
  step as `SHX_CLOSEDLOOP_NMAX` / `SHX_CLOSEDLOOP_MONTHS`; pushes and pull
  requests leave them empty. `tests/closedloop_log.csv` is archived with
  `perf_log.csv` and ignored by git.

### Count
- 451 methods / 465 runs (Robustness 62). On A8 8 tests filter in an
  ordinary run, 7 on a manual run that sets `closed_loop_nmax`.

### Measured on A8 (manual run 40062134202, `closed_loop_nmax = 60,96`, 12 months)
| nmax | P | K | peak, predicted | peak, measured | s / month | filter s |
|---|---|---|---|---|---|---|
| 60 | 3717 | 15 | 0.31 GB | 0.21 GB | 0.32 | 0.10 |
| 96 | 9405 | 37 | 1.98 GB | 1.32 GB | 2.22 | 0.26 |
- A8 has 27.8 GB of physical memory and allocates arrays up to 21.2 GB.
  The measured peak is two P x P matrices (0.21 / 0.103, 1.32 / 0.659);
  the prediction's third, the stripe update's temporary, lives between
  two samples and is not seen. So **memory does not stop 8f on A8**:
  even nmax 120 (4.8 GB predicted) is a quarter of the largest array.
- **The closed loop is not honest yet**: RMS((estimate - projected truth)
  / sigma) = 11.7 at nmax 60 and 5.6 at nmax 96. The synthetic truth has
  signal everywhere and the normal equations observe the whole sphere,
  so the part of it outside the basis's span enters the basis
  coefficients, and their sigmas do not know it. That is what 8e's
  remove-compute-restore is for, and this loop runs without a
  background. Recorded, not asserted.

## [5.27.1] - 2026-10-24 - the README brought up to date

A PATCH release: documentation only. No code, test or help block changes.

### Changed
- **README.md**, asked for by Matthias ("the readme of the repo is
  outdated"):
  - the opening run-on paragraph, which had grown release by release, is
    split into "What it covers" (one item per area, now including the
    Kalman chain's second observation group, the climatology from normal
    equations, the regional Kalman filter and the mascon basis) and
    "Validation";
  - "Documentation" says plainly that the guide PDF is not committed, is
    built by CI and attached to every release since v5.24.1, and gives
    the `releases/latest/download` link and the local build command;
  - "Layout" lists `setup_shAnalysis.m`, `Contents.m`, `CHANGELOG.md`,
    `data/gravis/`, `docs/` and `html/ref/`;
  - the quick start defines the `kn` and the basin kernel `B` it uses
    (they were undefined), and adds a Kalman call - all of it
    contract-checked by `doc_sync_audit` (fault-injected: a misspelled
    option in the README fence is reported);
  - "What is new" gains v5.14.0 to v5.27.0 (the regional Kalman filter,
    the help-versus-code review, WP9 9a-9c);
  - the gap-bridging figure is the held-out fill error, 38% of the GRACE
    signal (CHANGELOG 5.12.0); the 41% the README quoted was the overlap
    comparison of the Kalman variant with the scale, a different
    statistic.

## [5.27.0] - 2026-10-23 - WP9 9c: mascons as a regional basis

A MINOR release: a fourth `Type` of `shLowLevel.regionalBasis`, two
options, one output field. Every existing basis is unchanged: the rbf,
Slepian and SH paths are not touched, and their structs gain only
`capRadiusKm = NaN`.

### Added
- **`Type = "mascon"`** in `shLowLevel.regionalBasis`, `ts.regionalBasis`
  and `g.regionalBasis`: spherical caps on the nodes of the rbf grids,
  each a uniform layer of 1 m equivalent water height, so the basis
  coefficients are the caps' EWH in metres - the quantity mascon products
  report (Watkins et al. 2015). The cap's Legendre coefficients are the
  closed form c_0 = (1 - t0)/2, c_n = (P_(n-1)(t0) - P_(n+1)(t0))/2, and
  T(:, k) = c_n / ((2n+1) f_n) .* Ybar(x_k)' with f_n the EWH kernel of
  `kernelFactors`: an rbf with the cap kernel, so node selection and the
  projector are the rbf's, and the regional Kalman chain (8d-8i) takes it
  without a change.
- **`CapRadiusKm`** (default equal-area: cos psi0 = 1 - 2/N for the N
  nodes of the global grid, so the caps have the sphere's area - 201.7 km
  at nmax 60, 403.1 km at nmax 30) and **`kn`** (the load Love numbers,
  required; degrees below the index's first are not read, so a CM-frame
  set with k_1 = -1 works from degree 2). Both are refused for the other
  types.
- **`B.capRadiusKm`**, NaN for the other types.
- Identifiers `shLowLevel:regionalBasis:badLoveNumbers` and
  `shLowLevel:regionalBasis:badCapRadius`; `badAmplitude` also refuses a
  `DegreeAmplitude` given with `Type = "mascon"`.
- Oracle `tools/dev/validate_regional_mascon.py`: c_n against 40-digit
  mpmath values to 4.3e-17 (Gauss-Legendre quadrature agrees to 2.8e-13,
  its own rounding); the telescoping centre value
  sum c_n = 1 - (P_L + P_(L+1))/2 to 2.2e-16; a column of T against
  scipy's Legendre series to 9.4e-14; the cap's area through degree 0 to
  5.7e-15; the projector at a level nmax resolves (Proj T = I to
  1.1e-14); and a uniform layer's projection, measured.
- Tests: `testRegionalBasisMasconIsTheCapSeries`,
  `testRegionalBasisMasconMassAndCentre`,
  `testRegionalBasisMasconProjector` (testCorrectness),
  `testRegionalBasisMasconRouteAndIDs` (testContract).

### What a mascon coefficient is not, stated in the help
- Not the band-limited field's value: the centre of a cap band-limited at
  nmax is 1 - (P_L(t0) + P_(L+1)(t0))/2 - 0.73 for the default cap at
  nmax 60, 1.32 for a 3 deg cap there.
- Not a tile: caps neither cover the sphere exactly nor are orthogonal,
  so a uniform 1 m layer projects to interior caps of median 1.02 m with
  a spread of 0.53 to 1.20 (nmax 30, 5.2 deg caps). A basin's mass is the
  basin mean through T, not a sum of caps.

### Not done
- The comparison with a published mascon product (`readMascon`) the row
  named: no product is reachable from this session. Debt for the
  acceptance machine.

## [5.26.0] - 2026-10-23 - WP9 9b: the climatology from the normal equations

A MINOR release: one new function. Nothing existing changes.

### Added
- **`shLowLevel.neqClimatology`**: the six climatology terms (bias,
  trend, annual and semi-annual cos/sin) of every coefficient, estimated
  from the monthly normal equations - a SINEX folder, several, a file
  list, or records with N, b and epoch - and returned as an
  `shClimatology` with its sigmas in `coefSigma`. Month t observes
  x_t = (d_t' kron I) theta + delta_t, with delta_t ~ N(0, Sigma_d) the
  month's deviation from the climatology (`DeviationCov`). Reducing
  delta_t leaves W_t = (I + N_t Sigma_d)^-1 N_t and r_t = (I + N_t
  Sigma_d)^-1 b_t, which never invert N_t, so a rank-deficient month
  enters as it is; `info.singular` names such months.
- Options `Nmax` (read from the first file when not given), `DeviationCov`,
  `T0`, `GM`, `R`, `Pattern` and `MaxMemGB` (8); seven identifiers, each
  driven by a test.
- `class_surface_audit`: `neqClimatology` is an exception - it reads
  normal equations, which no class object holds (`kalmanChain`'s neq
  mode is on the lane for the same reason).

### Measured (`tools/dev/validate_neq_climatology.py`, new)
- With Sigma_d = 0 it is the generalized least-squares fit of the
  solutions with their full covariances (1.0e-15 relative); with
  Sigma_d it is the Schur reduction of the joint normal equation in the
  terms and every month's deviation (1.8e-14, covariance 1.6e-14); a
  rank-deficient month changes neither (1.2e-14).
- Closed loop, nmax 10, 120 months, a stripe in every order's
  same-parity block whose direction changes from month to month: the
  trend error is 0.44 of an equal-weight fit's and 0.66 for a fit
  weighted by the formal sigmas, better than both in every seed; the
  trend sigma is honest (0.98 pooled) with the true Sigma_d and too small
  by about 1.2 without it.
- **Where the gain comes from**: with a noise covariance of the same
  shape every month the gain is nil (ratio 1.000) - identical regressors
  for every coefficient and a time-invariant correlation make the
  estimate a per-coefficient weighting. The first closed loop of the
  oracle was built that way and showed no gain at all; the month-to-
  month change of the noise pattern is the whole effect, and how large
  it is for GRACE's orbits has not been measured on real normal
  equations.
- Memory: the solve holds three (6P x 6P) matrices, 0.81 GB each at
  nmax 40 and 3.98 GB at 60 (25.5 at 96); `MaxMemGB` refuses beyond it.

### Tests
- `testNeqClimatologyIsTheGLSFitAndTheJointReduction`: both dense
  references, terms and sigmas, bounds 3x the oracle's CLAIM 1-3b.
- `testNeqClimatologyTrendBeatsAnEqualWeightFit`: the closed loop at
  nmax 8, trend error below 0.8 of the equal-weight fit's (CLAIM 4b:
  median 0.486, worst 0.583 over 20 seeds), with one singular month.
- `testNeqClimatologyReadsSINEXLikeRecords`: a SINEX folder equals the
  records `readSINEX` makes of it, bitwise, and `Nmax` is read from the
  file; `noFiles` and `notNEQ`.
- `testNeqClimatologyGuards` (contract): `noNmax`, `badRecord`,
  `badDeviationCov`, `singular`, `tooLarge`.
- 446 methods / 460 runs (Correctness 227, Contract 136).

### Documentation
- `shClimatology.html` gains "From the normal equations"; the guide
  a subsection after the bridging chapter.

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-10-23.

## [5.25.0] - 2026-10-23 - WP9 9a: a second observation group for the Kalman chain

A MINOR release: five options on `shLowLevel.kalmanChain` and its route
`ts.kalman`. A chain without `SecondSeries` is unchanged, bitwise - the
new code runs only when that option is given.

### Added
- **`SecondSeries`** on `kalmanChain` and `ts.kalman` (solution mode): a
  second, noisier series of the same field - an HLSST + SLR combination,
  Swarm - observing every epoch it has. It observes each coefficient of
  degree n as B = s_n x + o + e with an offset o per coefficient, a
  scale s_n and a noise sigma_n per degree, calibrated on the months
  both series have:
  s_n = sum(dB dR) / (sum(dR^2) - sum(sR^2)) (the primary's own noise
  variances sR^2 removed from the denominator - errors in variables),
  o = mean(B) - s_n mean(R), sigma_n^2 = mean((dB - s_n dR)^2) -
  s_n^2 mean(sR^2), floored at s_n^2 mean(sR^2). The second series'
  formal sigmas are not used (too small for the Kalman-filtered HLSST
  series by 3 to 6, measured in 5.12.0). Each of its epochs enters the
  filter as a normal equation, added to the primary's information where
  both observe the epoch, so a month only it has - the 2017-18 gap - is
  bridged by the estimator rather than by a separate fill. The default
  grid is the primary's epochs plus every second-series epoch inside the
  primary's span that the primary lacks.
- `SecondNoise` ("overlap" or per-degree sigmas), `SecondScale` (true;
  false fixes s_n = 1), `SecondTolerance` (0.05 yr) and `MinOverlap`
  (24).
- `rep.observedBy` ("primary" | "second" | "both" | "none" per epoch)
  and `rep.second` (scale, sigma, offsetC, offsetS, overlap), with
  `SecondSeries` only.
- Five identifiers, each driven by a test: `secondInNeqMode`,
  `secondMismatch`, `secondNotFinite`, `noOverlap`, `badSecondNoise`.

### Measured (`tools/dev/validate_kalman_bridge.py`, new)
- With the process model fixed, the chain with both series is their
  joint Gaussian posterior: states 1.4e-15, sigmas 3.3e-14 relative
  against the dense solution (2.1e-15 / 1.2e-14 with an estimated model).
- The calibration is consistent: on 20000 overlap epochs s_n within
  0.8 percent and sigma_n within 0.5; the plain regression without the
  noise correction reaches only 0.41 of s_n at degree 8.
- Closed loop (nmax 12, 156 months, an 11-month gap and 8 scattered
  missing months, a second series damped above degree 6 and 4 times
  noisier), gap months at 750 km over degrees 3-12, median of 20 seeds:
  0.34 of the signal with the second series, 0.46 for `bridgeGaps`'
  calibrated fill, 0.69 for the chain without it - better than both in
  every seed. Outside the gap it changes the error by 0.3 percent, and in
  the gap the error is 0.98-1.13 of the predicted sigma. The scale wins
  in 19 of 20 seeds (0.34 against 0.35), so `SecondScale` defaults to
  true.
- On real data it has not been measured: the comparison against
  `bridgeGaps` on COST-G and HLSST needs the acceptance machine.

### Tests
- `testKalmanChainSecondSeriesIsTheJointPosterior`: the dense posterior,
  bounds 3x the oracle's CLAIM 1b.
- `testKalmanChainSecondSeriesCalibration`: consistency at 6000 epochs,
  bounds 3x CLAIM 2b; the offset with `SecondScale = false` exact.
- `testKalmanChainSecondSeriesBridgesAGap`: the closed loop at nmax 6,
  gap error below 0.9 of the chain's without the second series (CLAIM 4:
  median 0.674, worst 0.794 over 40 seeds).
- `testKalmanSecondSeriesRouteAndGuards` (contract): `ts.kalman`
  forwards bitwise, no second-series fields without the option, and the
  five identifiers.
- 442 methods / 456 runs (Correctness 224, Contract 135).

### Documentation
- `kalman.html` gains "A second observation group"; the guide's
  chapter 32 the Kalman route beside the calibrated fill.
- `CLAUDE.md` §5 records WP9, the rows proposed on 2026-10-22 and
  approved in that order.

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-10-23.

## [5.24.1] - 2026-10-22 - five refinements

A PATCH release: one fix, two new gate rules with the first 56
identifiers they asked for, the guide PDF moved out of the repository,
a CI action on Node 24, and `CLAUDE.md` split in two. No documented
call changes its result.

### Fixed
- **`obpChain`**'s documented `emptyRefPeriod` could never be raised:
  its message passed the 1 x 2 `RefPeriod` to `error`, which takes
  scalar format arguments only, so `error` threw
  `MATLAB:error:nonScalarInput` instead. The third of this shape after
  `vdkApply:badSize` (A27) and `signalVarianceKaula:badRange` (5.24.0).
  `testObpChainRunsToTheEnd` now drives the guard.

### Added (tooling and tests)
- **`error_id_audit` DRIVEN**: every identifier the toolbox raises is
  named by a test, or is listed in `tools/undriven_ids.txt`, a backlog
  that may only shrink. All three defects of the shape above sat in
  guards no test drove. 395 identifiers are raised; 164 were named by
  no test, 108 are after this release. The rule states its reach:
  naming is not driving.
- **`mlint_lite` R8**: an `error`/`warning` format argument declared
  non-scalar in an arguments block, or a bare `size(x)`, is reported.
  It fires on all three historical defects and on nothing in the tree.
- **Four `testContract` methods** drive 56 identifiers of the backlog:
  the input guards of the statistics, spectral, grid and class lanes,
  each with the smallest input that reaches it.

### Changed
- **The workflow guide is no longer committed.** 112 committed builds
  were 43.5 MB of a 72 MB `.git`. The gates job builds it on every run
  (pinned in `tools/dev/guide-requirements.txt`), `doc_sync_audit`
  checks it there and keeps it as an artifact, and `release.yml`
  attaches it to the release of its version. `doc_sync_audit` refuses a
  tracked copy. README, `Contents.m` and `html/kalman.html` link to the
  latest release. The history already committed stays until it is
  rewritten, which is a separate decision.
- **CI**: `actions/upload-artifact` pinned to v6.0.0, which runs on
  Node 24; the Node 20 deprecation warning on every self-hosted run is
  gone.
- **`CLAUDE.md`** went from 2,503 lines to about 900: every decision before
  2026-10-22, the full verification board (now in version order) and
  the lessons in full moved, verbatim, to the append-only
  `tools/dev/RECORD.md`. `CLAUDE.md` keeps the state, the rules, one line
  per lesson and the current decisions.

## [5.24.0] - 2026-10-22 - the class-surface backlog, emptied

A MINOR release: nine class methods, each a thin delegate pinned
bitwise to its lane, and a decision for the six lanes that are not
routed. The backlog in `tools/dev/class_surface_audit.py` is empty:
every public `+shLowLevel` function is now reached from a class or
named as an exception with its reason (94 reached, 40 exceptions, of
134). One lane fix rides along.

### Added
- **`g.basinKernel(region)`, `ts.basinKernel(region)`** -
  `shLowLevel.basinKernel` in `shLowLevel.shIndex(nmax)`, the ordering
  `basinAverage` reads, so the kernel and the average cannot meet in
  two orderings.
- **`g.sensitivityKernel(region)`, `ts.sensitivityKernel(region)`** -
  the Swenson-Wahr kernel, in the same ordering.
- **`g.designFilter()`** - a DDK-class filter from the field's own
  formal sigmas, ready for `g.applyDDK`. With `Noise` the sigmas are not
  read; a field without sigmas passes NaN, which the lane refuses.
- **`g.mcPropagate(fun)`** - Monte-Carlo propagation of any functional
  of the field.
- **`ts.signalVarianceKaula()`** - the VDK signal model of a series,
  the `sigM` that `g.vdkApply` takes.
- **`tsModel.basinScaling(op, b)`** - the scaling factor with the series
  as the model.
- **`tsModel.buildCondFun(kn = kn)`** - the `CondFun` conditioner in
  the series' index, with the series' GM and R.

Every option is declared without a default and forwarded only when
given, so each default stays in its lane alone. All nine are pinned in
`testContract` against the lane, with options and without.

### Decided
- **Six lanes stay off the classes, each with its reason in the gate.**
  `eofSeparate`, `gridScaling`, `hydroExtremeIndex` and `oceanRMS` take
  a grid or a pixel stack, not a field: a method would run `toGrid`
  first and carry both option sets, which is more than a forward.
  `resolutionMap` describes a filter operator; `seaLevelFingerprint`
  solves for a load region. Neither reads a field.
- **`buildCondFun` takes GM and R from the series, the kernels take R
  from their lane.** GM and R are the field's constants in the EWH
  kernel, as in `g.errorMap`; the kernels' R is the radius of a
  great-circle buffer, as in `g.regionalBasis`.
- **The kernels have no `Nmin` option.** `basinAverage` requires
  `shIndex(nmax)`; a kernel in another index is one it refuses.

### Fixed
- **`designFilter`** let a NaN sigma through: its guard was
  `any(sigma <= 0)`, which NaN fails. The block came out NaN with no
  error. It is refused as `badSigma` now
  (`testDesignFilterRefusesANaNSigma`). Found while writing
  `g.designFilter`, whose most natural input - a field filtered by
  `applyDDK`, which sets its sigmas to NaN - would have met it.
- **`signalVarianceKaula`**'s documented `badRange` could never be
  raised: its message passed the 1 x 2 `LRange` to `error`, which takes
  scalar format arguments only, so `error` itself threw
  `MATLAB:error:nonScalarInput` (the A27 shape). Found on A8 by
  `testSeriesLastBacklogRoutesAreTheirLanes`, which drives the guard
  through `ts.signalVarianceKaula`.

## [5.23.4] - 2026-10-21 - code defects of the help-versus-code review

A PATCH release: fifteen defects that 5.23.3 recorded in the help as
the code behaved, now fixed in the code, each with a test written to
fail on the old code. Two new identifiers, both on input that used to
give a wrong result without an error
(`shLowLevel:combineCenters:constantsMismatch`, and `badMethod` of
`shSynthesis` now also covers an unknown value); one new warning
(`shLowLevel:fetchITSG:dailySkipped`). No documented valid call changes
its result, except where the old result was the defect.

### Fixed
- **`twsChain`** joined its DDK candidate paths as char rows with
  `[;]` - a dimension error whenever two paths differ in length, that
  is on every default `Filter = "DDK3"` call. A string column now.
  `testTwsChainFindsTheDDKFileOnTheDefaultPath` runs the chain to the
  lookup on three synthetic GSM months.
- **`standardChain(OnMissing = "drop")`** dropped only epochs outside a
  correction table's overall range; an epoch in an interior gap (TN-13
  has no record for 2017-07..2018-05) stopped the chain with
  `epochNotInTable`. It now applies the rule `applyTN14`/`addDegree1`
  apply - a record within Tolerance - and the step reads "dropped N
  epoch(s) without a TN-13 record". `OnMissing = "error"` raises
  `uncoveredEpochs` for such an epoch too.
- **`obpChain`, `oceanChain`** forward `Quiet` to `gravisL2B`, whose
  own default printed its stages under the chains' `Quiet = true`.
- **`combineCenters`** carries the inputs' GM and R (it took shSeries'
  defaults) and their common ProductType (it was always "GSM";
  "unknown" when they differ), and refuses centres on different
  references (`constantsMismatch`).
- **`estimateDegree1`**'s degree-1 basis uses the series' R; it fixed
  6378136.3 while the observations are synthesised on the series' own,
  so a series on another radius got estimates scaled by the ratio.
  Pinned metamorphically: the same coefficients on R and 1.01 R give
  the same estimate.
- **`fetchICGEM`** raises `notFound` for an unmatched name on a temporal
  catalogue, single or in a list; it read a `name` column only the
  static catalogue has.
- **`fetchITSGBackground`** reports a month ANY selected product lacks in
  `info.missing`, and each product its own months in
  `products(i).missing` (new field); the months were formed over all
  products' files together.
- **`fetchITSG(Catalog = ...)`** skips a daily row with the warning
  `dailySkipped` and fetches the others; the row recursed into the
  daily `months = "all"` refusal and stopped the whole call.
- **`fetchLoveNumbers`** verifies a deformation table as two columns
  (h', l'), in either layout of the loading folder; the one-column check
  refused every deformation file. Inferred from the documented layout
  of the tables (CLAUDE.md 6.3), pinned on synthetic files of both
  layouts; a load file with two columns is still refused.
- **`shSynthesis`** refuses an unknown `Method` with `badMethod`; any
  other value ran the direct path silently.
- **`writeGrid`** writes a 2-D field given one epoch with a time axis of
  length 1 (`readGrid` reads it back); the epoch was dropped.
- **`plotSHSpectrum`** overlays a struct array of spectra, as it does a
  cell array.
- **`demo_shAnalysis(OutDir = "")`** writes into a fresh folder under
  tempdir, not the current folder.
- **`buildNoiseCov`**'s `notBlockDiagonal` message names its own option
  (Assemble) beside tvANSFilter's.
- The opt-in trend-regression and mascon tests read the preference
  `setup_shAnalysis` stores after the environment variable, as the
  other real-data tests and the setup code's own comment say.

### Recorded, not changed
- `readSINEX` reads an estimate line without a std field wrongly (the
  last two numbers are always value and std): a fix needs the column
  layout of such a file, which no file in hand has.
- `gravisRegionChain` has `rep.basins` for Antarctica only, as its help
  now says; adding an empty field for Greenland is a design choice.
- `standardChain`'s `rep.files` is the raw listing, as documented.
- MaxFailures counts failures in total, as documented.
- `synthesisPoints` quotes 2.0x/34x where CLAUDE.md A22 says 2.3x/37x;
  a run has to settle which.

### Verification
Tier B: static gates and Python only. 431 methods / 445 runs predicted
(435 + 10); the A8 run on the pull request is the MATLAB verdict.

## [5.23.3] - 2026-10-21 - help text that says what the code does

A PATCH release: help text in 69 files and one README line. Not one
executable line changed (checked on the diff: every changed `.m` line is
a comment). The help-versus-code review of 5.23.1 listed about 80
places where a help block contradicted its code; each was checked
against the source again before it was corrected, and the code was
taken as the authority.

### Fixed, the ones a user would trip over
- `gravisRegionChain` (and so the Greenland and Antarctica chains):
  `sigTrend` is a scalar and `residRMS` the per-pixel grid - the help
  had the two shapes the wrong way round. `basins` exists for Antarctica
  only.
- `shClimatology.periodic(k)`: k indexes the EXTRA periods, not
  "1 = annual, 2 = semiannual".
- Class help of `shCoefficients` and `shSeries` named the property
  `Nmax`; it is `nmax`.
- `ts.filter("tvANS", ...)`: five option rows contradicted the lane and
  the method's own prose (Constraints and NoiseCov are doubles, [] for
  NoiseCov is the empirical covariance, Shrinkage acts on the NOISE
  covariance with the lane's 0.1, VCEMinDegree's [] is round(2/3 Lmax),
  VCEBands' [] is no banding).
- Inputs the help accepted and the code refuses: `ts.at(decimalYear)`,
  `removeGIA` with a struct or a file, `ts.restore` with a folder,
  `shSeries.read` with a bare folder, `readDDK` with a folder.
- `plotSHCoeffTriangle`: S is on the left, C on the right.
- `seaLevelFingerprint`: `info.kappa` is the mass-conservation constant,
  not a rotational feedback factor.
- `fitDeterministicModel`: the Breaks hinge columns are in `coef`, and
  the syntax line now shows all seven outputs.
- `compareSeries` does not unify GM/R; `estimateDegree1`'s
  `residualRMS` is cos-weighted; the `version` field of `gravisL2B`,
  `gravisRegionChain`, `oceanChain` and `twsChain` is a struct.
- Stale "ships as a test fixture / orphan branch testdata" claims in
  `fetchTN`, `fetchDDK` and `testDataDir` (A32's leftovers); the retry
  cost formula of `fetchTN`/`fetchICGEM` (BaseDelay (2^(MaxTries-1) - 1),
  14 s at the defaults).
- About sixty smaller ones: field types and shapes, units, the doubled
  `%%` printed by `mcPropagate` and `tvANSFilter`, `runAllTests`' suite
  order, a `sensitivityKernel` example that could not run, two Inputs
  sections in `icgemDate2Year`, and similar.

### Found and NOT fixed - code defects, recorded for a decision
Each is described in the help as the code behaves now.
- `twsChain`: the DDK candidate paths are joined with char vertical
  concatenation of rows of different length, a dimension error in
  MATLAB, on the default `Filter = "DDK3"` path (read, not run).
- `standardChain(OnMissing = "drop")` drops only epochs outside the
  table's overall range; an interior gap stops the chain with
  `epochNotInTable`. `rep.files` is not pruned of dropped epochs.
- `obpChain`/`oceanChain` do not forward `Quiet` to `gravisL2B`.
- `gravisRegionChain` assigns `rep.basins` for Antarctica only.
- `combineCenters` drops the inputs' GM/R and fixes ProductType "GSM";
  `estimateDegree1` hardcodes R = 6378136.3 in its basis.
- `fetchICGEM`: an unmatched name on a temporal catalogue raises a
  table error instead of `notFound`; `fetchITSGBackground`'s `missing`
  is blind to a month one of several products lacks; `fetchITSG`
  cannot fetch a daily catalogue row (always `allDaily`);
  `fetchLoveNumbers` verifies deformation files with a one-column
  parser (inferred); MaxFailures counts in total, not consecutively.
- `readSINEX` misreads an estimate line without a std field;
  `shSynthesis` does not validate `Method`; `writeGrid` drops the epoch
  of a 2-D field; `plotSHSpectrum` does not split a struct array.
- `demo_shAnalysis(OutDir = "")` writes into the current folder; two
  opt-in tests read only the environment variable, not the preference
  `setup_shAnalysis` stores; `buildNoiseCov`'s `notBlockDiagonal`
  message names tvANSFilter's options.
- Unsettled: `synthesisPoints` quotes 2.0x/34x where CLAUDE.md A22
  says 2.3x/37x; left as is until a run settles it.

### Verification
Tier B: static gates and Python only; comment-only, so the A8 run on
the pull request confirms an untouched suite (435 runs).

## [5.23.2] - 2026-10-21 - default markers back in their rows

A PATCH release: help text, the help writer and one gate rule. No code
path changes.

### Fixed
- **125 default markers removed from syntax lines and prose, in 32
  files.** `tools/dev/fix_help.py` documented a missing default by writing
  ` (<default>)` after the FIRST mention of the option anywhere in the
  help, not in its Options row. Since v3.0.1 (2026-08-10, the
  "328 findings to zero" sweep) that has left lines a user cannot paste:
  `setup_shAnalysis(Permanent (false) = true)`,
  `g.subtractNormalField(System ("WGS84")="GRS80")`,
  `Quantity ("geoid")=...` in eleven class syntax lines; and prose such
  as `Convert to another (GM (NaN), R (NaN)) reference`, the kernel
  formula `R rho_ave (5517)/(3 rho_w)` and
  `ordAmplitude = R (6378136.3) * ordRMS`. The generated pages copied
  all of it into `html/ref/` (30 pages) and `apiReference.html`; the
  hand-written pages and the guide were clean.
- **41 options had no other record of their default**, so removing the
  marker would have left them undocumented. Each now has a row in its
  Options section, written from its arguments block; where the default
  is a sentinel, the row says what it resolves to (`T0 (NaN)` ... `NaN
  uses mean(tYears)`, `GM (NaN)` ... `NaN keeps obj.GM`). New Options
  sections: `toReference`, `read` (shCoefficients), `fromFolder`,
  `amplitudeMap`; the other rows went into existing sections (among
  them `synthesis`, `subtractNormalField`, `deformation` and the two
  constructors).

### Gate
- `help_audit.py` rejects a `<Opt> (<default>)` marker outside the
  option's row (`misplaced_defaults`): a row of the Options section, or a
  row that starts with the option (the blocks that list options under
  Inputs or as `opts.<name>`). Followed by `=` it is call syntax and is
  rejected everywhere. The old default check could not see the defect:
  it asks only that the default appear on SOME line naming the option,
  and the markers satisfied it. Six self-tests, both directions; and on
  the real tree, re-adding the old `setup_shAnalysis` marker makes the
  gate fail.
- `fix_help.py` writes a default only into the option's own row, and
  appends a row when there is none.

### Verification
Tier B: static gates and Python only. No MATLAB code changed; the A8 run
on this pull request confirms the suite is untouched.

## [5.23.1] - 2026-10-21 - four defects found by a help-versus-code review

A PATCH release. A static review of every help block against its code
(Tier B) found four places where the code itself was wrong; each is
fixed here with a test that fails on the old code. No documented valid
call changes, except `hydroExtremeIndex`'s `category`, which changes
class (see below).

### Fixed
- **`designFilter` filters C again - it never did.** Its blocks stored
  `cs` as the char `'c'`/`'s'`; `applyDDK` branches on `cs == 0` (the
  numeric 0/1 `readDDK` stores), so every block went down the S branch
  and the cosine coefficients passed unfiltered. Present since v3.1.0;
  `g.applyDDK(W)`, `ts.applyDDK(W)` and `standardChain(Filter = W)` with
  a designed W were all affected. `testDesignFilter` checked the degree
  RMS of C and S together, which the S filtering alone damps. The blocks
  now carry 0/1, as the help always promised ("identical layout to
  readDDK"), and `readDDK`'s own help, which also said `'c'|'s'`, is
  corrected. `applyDDK` now refuses a block whose `cs` is neither 0 nor
  1 (`shLowLevel:applyDDK:badBlock`), so a W saved before this release
  fails loudly instead of filtering S twice. Pinned by
  `testDesignFilterFiltersBothCoefficients` (bitwise per block) and
  `testApplyDDKRefusesAnUnknownBlockType`.
- **`obpChain` finishes a run.** Its last line called
  `shLowLevel.shxVersion`, gone since the v3.0.0 rename, so every call
  that passed the guards failed after all the synthesis; the tests only
  reached the guards. `rep.version` is now the string the help
  documents. Pinned by `testObpChainRunsToTheEnd`, which also checks that
  a GAD field equal in every month cancels in the anomalies.
- **`readSINEX(Only = "estimate")`** returned its sigmas as `sigma`,
  not the documented `sig`, and ignored `Index`. Both paths now share
  one reordering; `sig` is added and `sigma` kept as an alias, so no
  caller breaks. Pinned in `testSINEXStreamingEstimateOnly` against the
  full read, with and without `Index`.
- **`hydroExtremeIndex`'s `category` is NaN where Z is NaN.** It was
  `int8`, which turned `discretize`'s NaN into 0 and the category into
  -6 - outside every class and every index into `categoryNames` - in
  each calendar month below `MinYears`. The category is now **double**
  (the values -5..+5 are unchanged); `testCorrectness`'s D4 pin compared
  against `int8(-5)` and now compares against -5. Code comparing with
  `==` is unaffected; code that relied on the class `int8` is not.
  Pinned by `testHydroExtremeIndexCategoryIsNaNWhereZIs`. The help
  example (and the guide's snippet) read `tws.grid` from `twsChain`,
  which returns basin series and no grid; it now synthesizes the stack
  with `ts.toGrid`.

### Verification
Tier B: static gates and Python only; the MATLAB verdict is the A8 run
on this release's pull request.

## [5.23.0] - 2026-10-21 - A36: the offline fetch tests stop sleeping

A MINOR release: two options on `fetchTN` and `fetchICGEM`. No default
changes; a call without them behaves exactly as before.

### Measured (A8, the last four green runs, the runner's own durations)
- 130 s of the suite's 248 s of test time - 53 percent - was three
  offline tests waiting: `testICGEMListFixtureAndResolve` 65.5 s,
  `testFetchICGEMSeriesOffline` 34.0 s, `testFetchProxyPlumbing` 30.3 s,
  the same to 0.03 s on every run. Each URL those tests make fail on
  purpose went through `httpFetch`'s backoff - BaseDelay 2 s, 4 tries,
  so 2 + 4 + 8 s plus up to 25 percent jitter, about 15 s - and the
  fetchers gave a caller no way to shorten it. No numerical lane came
  close: the slowest is the Legendre crossover benchmark at 9.9 s.

### Added
- `MaxTries` and `BaseDelay` on `shLowLevel.fetchTN` and
  `shLowLevel.fetchICGEM` (single, bulk and series paths), forwarded to
  `shLowLevel.httpFetch` through the private `webFetch`. Neither has a
  default of its own: an option not given is not forwarded, so
  `httpFetch`'s default (4 tries, 2 s) stays the only one. The Proxy path
  makes one attempt and ignores both. In `fetchICGEM` they are the
  transport retries inside each download; `Retries` remains the
  rate-limit loop around it (30/60/120 s on 429 or a timeout).

### Tests
- The three offline tests pass `MaxTries = 1` to every call meant to
  fail, and the ICGEM bulk test asserts the option reached `httpFetch`
  ("after 1 attempts" in the failure report).
- `testFetchRetryOptionsReachHttpFetch` (contract): `MaxTries = 2`
  reaches `httpFetch`, an omitted `MaxTries` is `httpFetch`'s 4, and
  `MaxTries = 0` is refused.
- 417 methods / 431 runs (Contract 121).

### Measured after (A8, PR #130)
- The three tests ran 0.86, 0.86 and 7.04 s; the new contract test
  17.96 s. 26.7 s where 130 s were: 103 s off every run. What remains is
  not backoff - a refused connection to 127.0.0.1:1 costs about 3 s per
  attempt on Windows - and most of it is the contract test's 4-attempt
  half, kept because it pins that an omitted `MaxTries` is `httpFetch`'s
  own default.

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-10-21.

## [5.22.0] - 2026-10-21 - A34: the observation climatology fitted to a first filter pass

A MINOR release: one option on `kalmanChain`, `regionalKalman` and
their class routes. The default is unchanged, bitwise.

### Added
- `FitClimatology = "observations" | "filtered"` on
  `shLowLevel.kalmanChain`, `shLowLevel.regionalKalman`, `ts.kalman` and
  `ts.regionalKalman` (solution mode, `Climatology = true`).
  "observations" (default) fits the removed-and-restored climatology to
  the observations, as before; "filtered" runs the chain once with
  `Climatology = false`, fits the climatology (bias, trend, annual,
  semiannual) to that smoothed estimate at the output epochs, removes it
  from the observations, filters the residual and restores it - in
  `regionalKalman` through Proj, after the background is removed and
  before it is restored. Twice the cost. Sigmas are unchanged: the
  restored climatology carries none, as before.

### Measured (tools/dev/validate_climatology_restore.py)
- The 8e closed loop (nmax 30, cap north of 60 N, RBF basis, noise
  rising to 3 cm per coefficient at degree 30), five seeds, grid RMS in
  cm for no / 5 cm / 15 cm annual climatology inside the region:
  "observations" 14.5 / 14.5 / 14.5, Climatology = false 0.90 / 1.09 /
  2.02, "filtered" 0.89 / 1.07 / 1.96; at a third of the noise 4.4,
  0.55 / 0.76 / 1.63 and 0.55 / 0.72 / 1.49. "filtered" beats
  "observations" in every seed and case, and is the better of the other
  two once the climatology is strong.
- A third pass changes the median by at most 5.1 percent and was not
  built; the bar written before the run was 5 percent.
- On the SH basis, nmax 6, noise above the signal from degree 3: the
  "filtered" coefficient RMS error is 0.391 of the default's in the
  median, 0.433 at worst over 40 seeds. With noise below the signal the
  first sizing gave 0.95-1.00 - the two fits differ only where A34's
  noise is.

### Decisions
- Optional, not the default (Matthias, 2026-10-21: "make it optional").
  The default restore is kalmanChain's documented behaviour, and every
  result computed with it stays reproducible.
- Named `FitClimatology`, not `ClimatologyFit`: `Climatology` would
  have been a prefix of the new name, so any abbreviation of it would
  have raised AmbiguousInputName (`nv_casing_audit`'s prefix rule, the
  `RelTol`/`R` lesson of 5.16.0).
- No new output field: the report of a "filtered" run is the second
  pass's, and the first pass is reproducible from the documented
  definition, which the tests check bit for bit.

### Tests
- `testKalmanChainFitClimatologyFiltered`,
  `testRegionalKalmanFitClimatologyFiltered`: "filtered" equals the two
  passes written out by hand, bitwise (on the SH basis for the regional
  chain, where restoring through Proj is exact); the default equals
  "observations" bitwise; the error ratio below 0.6 on the oracle's
  configuration.
- `testFitClimatologyRoutes`: both class routes forward it bitwise; a
  value outside the two is refused.
- 416 methods / 430 runs (Correctness 214, Contract 120).

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-10-21.

## [5.21.0] - 2026-10-21 - A33: one GeoJSON reader for every GravIS chain

A MINOR release: `readBasin` takes several names, or none for the whole
file, and the GravIS chains build their basin masks with it. No
documented call or error identifier changes. One number moves, and it
is a fix: the Antarctic basin 302, whose ring encircles the pole.

### Added
- `shLowLevel.readBasin(names)` with a string array returns a cell of
  region handles and a struct array of their metadata;
  `readBasin(string.empty, File = f)` returns every basin of the file.
  A scalar name returns what it returned in v5.14.0.

### Changed
- `twsChain` and `gravisRegionChain` (and through it `greenlandChain`
  and `antarcticaChain`) no longer parse GeoJSON themselves: their masks
  are `readBasin` regions evaluated on the grid. `jsondecode` now
  appears in `readBasin` only. `twsChain`'s window box is built from the
  same rings.

### Fixed
- Antarctic basin 302 now includes the polar cap south of its ring. Its
  ring winds once around the pole (360 degrees, southernmost point
  -88.54), and the chains' own planar test, recentred at the ring's
  mean longitude, left the cap outside; `readBasin` closes such a ring
  through the pole. Measured on the 1-degree global grid against the old
  rule (`tests/testCorrectness.m` re-implements it): 686 cells differ -
  675 gained, the cap at -89.5 and -88.5 degrees, and 11 lost, in the
  -88.5 row the ring itself crosses - net 137,000 km2
  or 1.2 percent of the Antarctic total (11.72e6 km2 before, 11.86e6
  km2 now). An Antarctic mass series from `antarcticaChain` changes by
  the signal of that cap.
- Elsewhere the two rules agree: no Greenland basin and 98 of the 100
  river basins differ in a single cell; Mekong and Volga differ by one
  cell each, a grid point lying ON a ring edge (distance 1e-14 degrees),
  which the two point-in-polygon tests assign differently.

### Measured, which changed the finding
- A33 said three river basins crossing lon 0 (Loire, Niger, Volta) broke
  the chains' masks. They did not: the chains recentre each polygon at
  its circular-mean longitude before the planar test, which is wrap-safe
  for a basin narrower than 180 degrees. The real defect was the polar
  ring, which no recentring can fix.

### Tests
- `testGravisChainMasksAreReadBasinRegions`: for every basin of the
  three shipped files, the readBasin mask equals the old rule except at
  cells within 1e-6 degrees of a ring edge, and except south of the ring
  of exactly one polar basin, whose cap readBasin includes and the old
  rule did not; `twsChain`'s box rule is checked on the same regions.
- 413 methods / 427 runs (Correctness 212).

Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
2026-10-21.

## [5.20.0] - 2026-10-21 - WP8 8i: process-noise scales from the data, VAR(2) and conditioning in a basis

A MINOR release: options on `regionalKalman`, `kalmanFilter` and
`buildCondFun`, and the seventh row of WP8. No documented call or error
identifier changes; without the new options every result is v5.19.0's,
except a VAR of `Order` >= 2, which was wrong until now (Fixed, below).

### Fixed
- **`estimateVAR` with `Order` >= 2 solved the wrong Yule-Walker
  system** (A35, since the function was written). Block (i, j) of the
  system matrix must be E[x_(t-i) x_(t-j)'] = Sigma(j - i); the code
  held Sigma(i - j), each block transposed. That is exact for `Order = 1`
  and for 1 x 1 blocks (`Structure = "diagonal"`), so every default call
  and every earlier test was unaffected; a multivariate VAR(2) came back
  wrong - from a stationary truth with companion radius 0.76, a model
  with radius 1.45, missing the Yule-Walker equations by 0.30 of |Sigma(0)|
  against 1e-16 now. `kalmanChain(..., Order >= 2)` and
  `regionalKalman(..., Order >= 2)` inherited it. Found by this release's
  VAR(2) test on A8, after its first two fixtures failed for reasons of
  their own (below); pinned by `testEstimateVAROrderTwoSolvesTheYuleWalkerEquations`.

### Added
- `regionalKalman(..., QBlocks = lab, QScale = alpha)`: one process-noise
  factor per block of basis coefficients, Q(alpha) = D Q D,
  D = diag(sqrt(alpha_k)), so the correlations of the estimated Q are
  kept. One block is Kurtenbach's alpha (DGK C-683, Sec. 4.3.5), and one
  fixed factor is v5.19.0's chain, bitwise.
- `regionalKalman(..., EstimateQScale = true)`: the factors as the
  maximum of the innovation likelihood. Kurtenbach notes that for real
  data such a factor cannot be fixed beforehand.
  - The search is fminbnd for one block and fminsearch for several,
    within a factor 1e4 of QScale (the start).
  - `out.qScale`, `out.qBlocks` and `out.qEstimate` (evaluations, exit
    flag, and whether the search ended at the limit) report it.
  - `out.negLogLik` is the -2 log likelihood of every run.
  - New identifier `shLowLevel:regionalKalman:badQBlocks`.
- `kalmanFilter(..., Likelihood = true)`: `filt.negLogLik`, the -2 log
  likelihood term of every epoch given the past, formed through Cholesky
  factors. In normal-equation form it is log|I + P N| + m'N m - 2 m'b -
  u'(P^-1 + N)^-1 u; the omitted log|R| + l'R^-1 l does not depend on
  the model. 0 in a gap or a rejected epoch; `[]` without the option.
  The filter's states and covariances are unchanged.
- `buildCondFun(..., Basis = B)`: Kvas' space-domain conditioner for the
  K x K covariances of a regional basis, Proj f(T S T') Proj'. It is the
  SH conditioner, bitwise, on the SH basis, and the identity to the
  projector's tolerance without a taper. New identifier
  `shLowLevel:buildCondFun:badBasis`.
- VAR(2) through the regional chain is now tested: on the SH basis it is
  kalmanChain at Order 2.
- `tools/dev/validate_regional_adaptive.py`:
  - CLAIM 1: the summed likelihood equals the dense Gaussian -2 log L of
    all observations under the joint prior to 3.9e-15, gaps included;
    the solution-mode term exceeds the neq-mode term by exactly log|R| +
    l'R^-1 l (1.8e-14);
  - CLAIM 2: for one block the likelihood maximum is the EM fixed point
    (Shumway and Stoffer 1982), from the smoother and its lag-one
    covariance, to 1.3e-8;
  - CLAIM 3: with true factors (4, 0.5) on two blocks the estimates
    average (3.95, 0.49) over 30 seeds, relative spread 9 and 20 percent,
    and lower the state error against alpha = 1 in 30 of 30 seeds;
  - CLAIM 4: with a VAR(2) truth Order 2 has the lower -2 log L in 10 of
    10 seeds; information and gain form agree in companion space (states
    6.8e-15, sigmas 7.5e-15); CLAIM 4b repeats it in the MATLAB test's
    configuration (the five degree-2 coefficients, a 3000-epoch model
    series, direct observations, smoothed output, kalmanFilter's and
    regionalNEQ's own formulas): 9.45e-16 in the states, 1.11e-15 in the
    sigmas over 40 seeds. The
    first A8 run of this release failed that test at 8.6e-12: its fixture
    (nmax 6, 240 model epochs) asked 2 x 45^2 VAR parameters of 240
    epochs, the estimate was explosive (companion radius 6.8), and two
    rounding paths through an explosive model grow apart. A test fixture
    defect, not a filter one; the test now also asserts the model it
    compares is stationary;
  - CLAIM 5: the basis conditioner is the identity to 1.1e-10 and stays
    positive semidefinite with a taper.

### Decisions
- Maximum likelihood of the innovations, not a variance-component
  formula. Kurtenbach gives no method for estimating his alpha, and the
  one-block case has two derivable estimators that must agree: the
  likelihood maximum and the EM fixed point. They agree (CLAIM 2), so
  the implementation uses the likelihood, which works for any number of
  blocks.
- Q(alpha) = D Q D rather than a block-diagonal Q: scaling blocks keeps
  the cross-block correlations the Yule-Walker estimate measured.
  Dropping them would change the model in a way no factor reverses.
- Sigma0 is not scaled, as for QScale since v5.15.0; the likelihood is
  that of the model with this start.
- The 8i row's "closed loop of 8f" needs the data 8f was postponed for;
  the closed loops here are synthetic, as in 8b.

## [5.19.0] - 2026-10-21 - WP8 8h: line-of-sight gravity differences as observations

A MINOR release: one new kind of `regionalNEQ` and the sixth row of WP8.
No documented call or error identifier changes.

### Added
- `shLowLevel.regionalNEQ(B, "lgd", ...)`: line-of-sight gravity
  differences of a satellite pair, LGD = e . (gB - gA),
  e = (rB - rA) / |rB - rA|, the definition of lgdToolbox (its HANDOVER
  D1), as a normal equation in the basis.
  - The design comes from the two orbits (`PositionA`, `PositionB`, one
    arc in time order): the potential's gradient design along e at B
    minus that at A. The orbits must be in the Earth-fixed frame of the
    coefficients; lgdToolbox works in an inertial frame and the caller
    rotates both.
  - `Operator` is the along-track filter, a handle or an (M, M) matrix,
    applied ONCE to [Values, A], data first. `lgd.spectralOperator`
    fits its edge predictor on that first column and applies the fitted
    map to every column, so the design is filtered as the data are. So
    `Values` are the unfiltered LGD and `Valid` is the data's own mask.
  - Rows the operator leaves non-finite, and rows outside `Valid`, are
    dropped with their rows and columns of `Cov`, which belongs to the
    filtered data.
  - New identifiers `shLowLevel:regionalNEQ:badOperator` and
    `shLowLevel:regionalNEQ:noObservations`; new fields `info.y` (the
    data as used) and `info.kept` (the epochs used), empty for the other
    kinds.
- `tools/dev/validate_regional_lgd.py`, against lgdToolbox's own forward
  models:
  - CLAIM 1: degrees 0 and 2 with C00 = 1 and C20 = -J2/sqrt(5) reproduce
    `lgdReferenceJ2` (point mass + J2, closed form) to 1.7e-15 |g|, the
    J2 part on its own to 2.4e-16 |g|;
  - CLAIM 2: degree 0 reproduces five rows of lgdToolbox's 50-digit
    Kepler pair (oracle O2) to 5.3e-16 |g|;
  - CLAIM 3: degrees 2..30 agree with Cartesian central differences of
    the potential to 1.8e-8, the difference floor;
  - CLAIM 4: a band-pass on [y, A] keeps noise-free data on the design
    (5.5e-16); an operator fitted on its first column does so only when
    the data are that column.

### Decisions
- The along-track processing stays in lgdToolbox (CLAUDE.md WP8): band
  filter, transfer function and noise PSD. shAnalysis takes the filter as
  a function handle and calls no `lgd.*` function, so the two toolboxes
  stay independent.
- The data go through the operator with the design, rather than arriving
  filtered: the only way the predictor lgdToolbox fits on its first
  column is the one applied to the partials.
- No frame rotation inside shAnalysis. The LGD is a scalar; only the
  orbits must be Earth-fixed, and the rotation (EOP, precession-nutation)
  belongs to the toolbox that reads the orbits.

## [5.18.0] - 2026-10-21 - WP8 8e: remove-compute-restore in the regional Kalman filter

A MINOR release: one additive option on `regionalKalman` and its class
route, and the fifth row of WP8. No documented call or error identifier
changes.

### Added
- `shLowLevel.regionalKalman(..., Background = tsb)` and
  `ts.regionalKalman(..., Background = tsb)`: a global background series
  (a hydrology or ESM model, a global solution's long wavelengths) is
  removed from the observations before they become normal equations in
  the basis and restored in every output:
  - the series is b + T (a + Proj c); `out.a` stays the basis
    coefficients without the background;
  - `out.grid` and `out.basin` carry the background's EWH, from degree
    min(2, Nmin) as the rest of the chain;
  - the background is taken as error-free: no sigma changes;
  - in record mode the records must already be reduced by it; it is only
    restored;
  - a basis on an index with Nmin above 2 leaves the low degrees to the
    background entirely: remove-compute-restore of the low degrees.
  New identifier `shLowLevel:regionalKalman:badBackground` (not an
  shSeries, wrong nmax, or no epoch within Tolerance of an observation or
  output epoch). New output field `out.background`.
- `tools/dev/validate_regional_rcr.py`:
  - CLAIM 1: with the process model fixed the chain is linear, so a
    background c z leaves exactly 1 - c of the leakage of z: 4.8e-14 at
    nmax 30, 5.6e-15 at the MATLAB test's nmax 10 over 20 seeds;
  - CLAIM 2: in a closed loop (nmax 30, cap north of 60 N, a 30 cm
    seasonal neighbour and a degree-2..4 random walk, five seeds) the
    outside signal raises the grid RMS over the region by 28% (median);
    with an 80% background the error is within 3.6% of the error without
    any outside signal;
  - CLAIM 3: the observations' own unfiltered low degrees as background
    are worse than none, 1.57 against 1.20 cm;
  - CLAIM 4: the process model from the full model series is no worse
    (worst ratio 1.011);
  - CLAIM 5: Woehnke's observation area (EWH on the region + 300 km)
    helps without a background (1.04 against 1.20 cm, 4 of 5 seeds) and
    costs in every seed with one (0.97 against 0.93 cm).

### Decisions
- Remove-compute-restore is this toolbox's own design. Woehnke et al.
  (2025) use no background; Steffen et al. (2026) name it as the
  treatment of long wavelengths and outside signal without applying it.
  Neither gives equations, so the oracle checks the scheme on its own
  terms: the algebra exactly, and what it buys in a closed loop.
- Woehnke's observation and computation areas are not a chain option. As
  measured (CLAIM 5), the observation area helps only where a background
  would help more, and costs where one is removed: SH-coefficient
  observations carry more than their synthesis on an area. Who has
  gridded data on an area gets it through `regionalNEQ "points"`
  records. The computation area is the basis' `BufferKm`, as before.
- The background is removed as a series difference, before the
  observation climatology is fitted, so the climatology is the
  climatology of the residual.
- The basin mean adds the background's EWH as a separate term, so the
  chain without a background is bitwise v5.17.0 (plus the new field).

### Found, not changed
- A34: the observation climatology restored by `Climatology = true` is a
  fit to the noisy observations and is restored unfiltered, so its noise
  comes back. With the oracle's noise (3 cm per coefficient at degree 30)
  it dominated the grid error, 14.6 cm against 1.2 cm without it. This is
  `kalmanChain`'s restore, kept bit for bit in v5.17.0; changing it is a
  decision of its own.

## [5.17.0] - 2026-10-21 - WP8 8d: the regional Kalman filter in one call

A MINOR release: one new function, one class method, two additive options
on existing functions, and the fourth row of WP8. No documented call or
error identifier changes.

### Added
- `shLowLevel.regionalKalman(obs, B, ModelSeries = tsm)` is the single
  point of access to the regional Kalman filter. It chains the earlier
  rows and changes none of them:
  - the process model in the basis (`regionalProcessModel`, with QScale
    and GroundNoise);
  - one basis normal equation per epoch: an shSeries with formal sigmas
    or `NoiseCov` (via `regionalNEQ`, kind "solution"), or a struct array
    of basis normal equations with an `epoch` field;
  - `kalmanFilter` in its normal-equation mode and `rtsSmoother`
    (`Lag`: Inf the full pass, 0 the filter), which together are the
    joint least-squares adjustment over all epochs;
  - the output through linear functionals with sigmas from the full
    smoothed covariance: the series T a (sigmas through T), the EWH at
    the region's quadrature points (`out.grid`) and its area-weighted
    basin mean with sigma (`out.basin`). The EWH outputs need `kn`.

  In solution mode the observation climatology is removed first and
  restored in the basis, T (a + Proj c). On the SH basis that is exactly
  kalmanChain's restore.
- `ts.regionalKalman(B, ModelSeries = tsm, ...)` is the lane with the
  series as the observations, pinned bitwise.
- `shLowLevel.rtsSmoother(..., Functionals = F)` returns
  `smo.sigF = sqrt(diag(F Ps F'))` per epoch, formed as
  `sum((F Ps) .* F, 2)` without the m x m product. For F = I it is
  `smo.sig` bit for bit. New identifier
  `shLowLevel:rtsSmoother:badFunctionals`.
- `B.region.core` in `regionalBasis`: the unbuffered region on the
  basis' quadrature grid, which the basin mean is taken over. Every
  other field is unchanged.
- `tools/dev/validate_regional_kalman.py`:
  - on the SH basis the information form equals kalmanChain's gain form,
    states 5.6e-15 and sigmas 8.9e-16 over 40 seeds;
  - on an RBF basis filter + RTS equal the dense joint least-squares
    adjustment over 20 seeds (2.6e-15), gaps included;
  - in a closed loop the basin-mean error is 1.07 predicted sigmas (RMS,
    60 seeds);
  - the functional rule equals diag(F Ps F') to 4.4e-16, and is exactly
    diag(Ps) for F = I.

### Decisions
- The chain takes a basis built by `regionalBasis`, not the basis'
  options. CLAUDE.md sketched `Region = , Basis =`; folding regionalBasis'
  option set into the chain would have given it a second home.
- Solution observations update in the information form, because a
  general basis has H = T, not I, and kalmanFilter's solution mode only
  knows H = I. On the SH basis this is the one place the chain differs
  from kalmanChain, by 5.6e-15.

## [5.16.0] - 2026-10-20 - WP8 8c: every observation level as a normal equation in the basis

A MINOR release: one new function, one class method, and the third row of
WP8. No documented call or error identifier changes.

### Added
- `shLowLevel.regionalNEQ(B, kind, ...)` turns one epoch of gravity
  information into a normal equation in the coefficients of a regional
  basis: N = A' C^-1 A, b = A' C^-1 y, ltpl = y' C^-1 y. These are formed
  through the Cholesky factor of C, or 1/sqrt of a diagonal, never an
  inverse. A non-positive-definite covariance is refused.
  The result is a `neqCombine` contribution (N, b, ltpl, nobs, name), so
  several kinds from one epoch combine with variance components, and its
  N and b update `kalmanFilter` in normal-equation mode. The kinds are:
  - `"solution"`: SH coefficients and their covariance; A = T.
  - `"neq"`: an SH normal equation, struct N/b or a readSINEX NEQ result,
    carried into the basis as T'NT, T'b. ltpl and nobs pass through.
    GNSS and other groups built outside shAnalysis enter this way.
  - `"points"`: point functionals in any `kernelFactors` quantity at any
    height. `Direction` gives the gradient along a direction (the gravity
    vector for the potential). `Combine` forms linear combinations,
    including differences of two points, the LGD shape.
- `g.regionalNEQ(B)` is the field as an observation in the basis, using
  its formal sigmas, or `Cov=`.
- `tools/dev/validate_regional_observations.py`:
  - T'NT, T'b solve to the generating state (1.1e-12).
  - The point design equals the RBF's Legendre series at 0-500 km
    (4.2e-15).
  - The directional design equals the analytic ECEF gradient (4.0e-10,
    the oracle's finite-difference floor).
  - The Cholesky route equals the explicit route (5e-16).
  - ltpl - 2x'b + x'Nx = v'C^-1 v.
  - Combined rows equal row differences.

  The shared RBF builder moved into `regional_oracle_lib.py`.

## [5.15.0] - 2026-10-20 - WP8 8b: Kurtenbach's process model in a regional basis

A MINOR: one new function, one class method and one estimateVAR option,
the second row of WP8. No documented call or error identifier changes;
`estimateVAR` without the new option is bitwise unchanged.

### Added
- `shLowLevel.regionalProcessModel(ts, B)` and `ts.regionalProcessModel(B)`:
  the stochastic process model of Kurtenbach (2012, DGK C-683, Sec. 3.2)
  in the coefficients of a regional basis. The model series' climatology
  is removed, every epoch projected onto the basis, and the VAR model
  estimated by `estimateVAR`. On the SH basis it is, bit for bit, the
  model `kalmanChain` builds. Kurtenbach's two adjustments are options:
  - `QScale`, the alpha of his eq. 4.8, scales Q alone (Phi and Sigma0
    are bitwise unchanged);
  - `GroundNoise`, an isotropic white EWH variance added to Sigma(0), read
    as sigma^2 / (P f_n^2) per Stokes coefficient. That gives pointwise
    variance sigma^2 everywhere and needs `kn`.
  `info.representation` reports the share of the model's regional signal
  energy the basis can carry.
- `shLowLevel.estimateVAR(..., Sigma0Add = G)`: a covariance added to
  Sigma(0) only, after Shrink and before CondFun. Shrink is the special
  case s trace(Sigma0)/P I, which a test pins bitwise.
- `tools/dev/validate_regional_process.py`:
  - climatology removal and projection commute (6e-16);
  - the ground noise's pointwise variance is exact (1.3e-14);
  - a VAR(1) simulated in an RBF basis is recovered through the whole
    pipeline within the sampling error, measured over 60 seeds;
  - a Sigma(0) addition changes B, and Q stays positive definite.

  The basis routines it shares with `validate_regional_basis.py` moved to
  `tools/dev/regional_oracle_lib.py`, so the two oracles check one basis.

## [5.14.0] - 2026-10-20 - WP8 8a: a regional basis for a selectable basin

A MINOR: three new functions and four class methods, the first row of
WP8, the regional Kalman filter on local basis functions (CLAUDE.md 5).
No documented call or error identifier changes.

### Added
- `shLowLevel.readBasin(name)`: a basin of a GravIS GeoJSON file as a
  region handle, by name or a unique part of one ("Elbe" finds "Elbe
  River"). The handle is wrap-safe: rings are unwrapped along their
  longitudes, a ring winding around a pole is closed through it, and a
  query is tried at lon and lon +- 360, so the three rivbas basins that
  cross lon 0 (Loire, Niger, Volta) and the Antarctic basins are inside
  where they should be. Holes and MultiPolygons are read.
- `shLowLevel.regionalBasis(idx, region, Type=...)`: K local basis
  functions as a linear map `T` (P x K) to SH coefficients, and the
  region-weighted least-squares projector `Proj` (K x P) back.
  - `"rbf"`: radial basis functions after Eicker (2008) and Woehnke et
    al. (2025), `T(:,k) = phi_n .* Ybar(x_k)'`, on an icosahedral grid
    of 10 (j+1)^2 + 2 nodes (their eq. 8) or a Reuter grid; shape
    coefficients from the signal's degree amplitudes (their eq. 7),
    Kaula's 1/n^2 (default) or Shannon. The default level makes the
    global grid as large as the SH basis: j = 30 at nmax 96.
  - `"slepian"`: the tapers of `slepianBasis`, by Shannon number, count or
    concentration threshold (Steffen et al. 2026 use 0.5).
  - `"sh"`: the identity - the global filter, and so the oracle of the
    regional one.
  The region is grown by `BufferKm` (600, Woehnke's computation area)
  before nodes are selected, tapers concentrated and the projector
  weighted. Only grid points inside the buffered region are formed, so
  the cost follows the region, not the sphere.
- `shLowLevel.regionalProject(Cs, Ss, B)`: coefficient sets in the basis
  and back; for a Slepian basis it equals `slepianProject`.
- `ts.regionalBasis`, `g.regionalBasis` (the basis at the object's own
  degree, so the index cannot disagree) and `ts.regionalProject`,
  `g.regionalProject` - thin delegates, pinned bitwise.
- `shLowLevel.synthesisMatrix(..., GridOnly = true)`: the weights and the
  grid without the matrix.
- `tools/dev/validate_regional_basis.py`: node counts, the RBF against
  the Legendre series (1.2e-14), the projector's normal equations
  (2e-11) and span reproduction (9e-12), projector = G' for Slepian
  (2.2e-15), the Elbe's area against its exact spherical polygon, the
  Loire and a polar ring.

### Changed
- `shLowLevel.evalMask` asks `synthesisMatrix` for the grid only. It used
  to build the whole synthesis matrix to read the grid off it - 0.9 GB at
  nmax 60 and OverSample 2, 5.6 GB at nmax 96 - and discard it. The mask
  and grid are bitwise unchanged (pinned by
  `testSynthesisMatrixGridOnlyIsTheSameGrid`).
- `slepianBasis` and `evalMask` are now reached from a class (through
  `regionalBasis`): the class-surface backlog is 13, the exceptions 34,
  and 84 of 131 public functions are reachable.

### Measured
- The Elbe polygon of basins_rivbas.json has 140 031 km^2 on a sphere of
  6378.1363 km; the mask quadrature at nmax 60, OverSample 2 is 3.6%
  below it, at nmax 96, OverSample 4 1.2% above. Straight (lon, lat)
  edges and great-circle edges differ by less than 1e-4 of the area for
  every rivbas basin (worst 4.3e-5, Issyk-kul).

### Open
- A33: four chains parse GravIS GeoJSON themselves; moving them onto
  `readBasin` is left for a release with captured references.

## [5.13.1] - 2026-09-11 - Documentation audit: help, html and guide in sync

A PATCH: documentation, one demo fix, and a wider documentation gate. No
documented call or error identifier changes.

### Fixed
- README quick start: `clim.amplitudeMap` was called with five positional
  arguments; the contract takes three, with `Quantity=` and `kn=` as options.
- Guide: ten snippets assigned `Idx=` and then used `idx`; the G9 recipe
  called `shLowLevel.plotSHMap`, removed in v3.32.0; six paragraphs printed a
  literal `%%`; one printed a mangled download path.
- `shSynthesis.html` and `legendreALF.html` called both functions without
  `shLowLevel.`, which v3.0.0 made necessary; `seaLevelFingerprint.html` and
  `slepianBasis.html` had the `Idx=` defect too.
- `demo_shAnalysis`: D05/D06 looked for a fetched ITSG series only in the
  pre-v3.16 folders, so no fetch made since v3.16 was found. The v3.16 folder,
  `<dataFolder>/series/itsg/monthly`, is searched first; on the acceptance
  machine D05 now finds the 257 fetched months.
- Stale statements corrected: the "5-20x" FFT figure, never measured, on the
  shSynthesis and shCoefficients pages; GIA "treated as exact" in the guide
  (v5.2.0 propagates its sigma), and a pointer to that route in
  `shClimatology.removeGIA`'s help; the v3.16 download layout in five pages,
  in the `fetchICGEM`, `dataFolder`, `setup_shAnalysis` and `fromFolder` help
  and in the guide; test fixtures "shipped in tests/test_data" (a plain clone
  has none; NOTICE now says where they are); "four" test suites (five); "six"
  CI gates; `standardChain`'s "DDKn (fetched on demand)" (it reads the data
  folder and never fetches); the guide's error-identifier convention (three
  parts since v5.0.0), its edition, its test count, and the date in its page
  stamp, which is now read from Contents.m.
- Five help blocks named their see-also targets in the old upper-case form
  (`SHSERIES/TOGRID`); they name the qualified entities now.
- Six html pages opened `<body><div class="content">` twice and one closed
  `</head>` twice - invisible in a browser, which forgives both; each page
  opens one head and one body now.

### Added (documentation)
- The seven opt-in real-data tests are documented, each with what it needs and
  where it looks: the setup page, README and the guide said two.
- The class pages name every public method: 17 were missing from
  shCoefficients, 10 from shSeries, 1 from shClimatology.
- Guide chapters 28-32 - the ellipsoid, the data-driven leakage correction,
  model grids, Earth-rotation excitation, bridging the mission gap - and
  guide G14, the lanes behind the classes. References gain the sources those
  chapters cite; the function index of the API reference sorts 123 of 128
  functions into categories (51 had fallen into "Utilities"); a heading no
  longer ends a page without its text.
- README "What is new" covers v4.0.0 to v5.13.0, and its data-source table the
  fetchers added since.

### Gates
- `doc_sync_audit.py` PROSE: the contract check now reaches html `<code>`
  spans, the guide's Courier spans, README code fences and the Contents.m
  quick start; no code block may call a package function without its
  namespace; every public method must be named on its class page; every error
  identifier a narrative page names must be one something raises; and each
  hand-written page must open one head and one body. Each rule is
  fault-injected with the defect found here
  (`tools/tests/test_doc_sync_prose.py`, 18 tests).

### Tests
- 384 runs, unchanged.

## [5.13.0] - 2026-09-10 - WP7 backlog: four more lanes behind the classes

A MINOR: six class methods, each a thin delegate.

### Added
- `g.poleTideConvert` and `ts.poleTideConvert`: C21/S21 moved to another
  mean-pole convention - on a field through `shLowLevel.poleTideConvert`'s
  object form, on a series through its raw form at every epoch, which
  keeps the series' names, sigmas and history.
- `ts.estimateDegree1(ocean, kn = ...)`: the geocentre coefficients of
  every epoch (Swenson, Chambers & Wahr 2008), ready for `ts.addDegree1`.
- `ts.combineCenters({tsB, tsC})`: the VCE combination of this series with
  other centres', on this series' epochs.
- `g.slepianProject(G, idx)` and `ts.slepianProject(G, idx)`: projection
  onto a Slepian basis, and back.
- Each is pinned bitwise to its lane in testContract. The class-surface
  gate's backlog shrinks from 18 to 14, and 79 of the 128 public lanes are
  now reached from a class. The fourteen that remain take grids, load
  regions or function handles, where a method would do more than forward.

### Tests
- 382 -> 384 runs: `testCoefficientsBacklogRoutesAreTheirLanes` and
  `testSeriesBacklogRoutesAreTheirLanes` in testContract.

## [5.12.2] - 2026-09-10 - WP2: two speed candidates measured, neither built

A PATCH: documentation and records only; no code path changes.

### Measured
- **B1, the packed Legendre layout, is not built.** The same recursion
  writing latitude-first, so that every write is contiguous, is 1.67x
  faster at nmax 96 / 181 latitudes and 1.69x at 180 / 361, but only 1.21x
  at 360 / 91 and 1.11x at 720 / 31. Every caller indexes P(n+1, m+1, :),
  so a drop-in has to permute back, and that leaves 0.92-0.99x. The
  results are bitwise identical in all four cases. WP2's own bar was 2x.
- **`shSynthesis`'s `auto` keeps FFT.** Across 13 sizes from nmax 30 /
  1 degree to 360 / 0.5 degree on MATTHIASPC, the whole call is 0 to 14
  percent faster with `direct` - the largest gaps at nmax 30 and 60,
  within 1 percent from nmax 240 up - and the two agree to 8e-14. The
  paths share the Legendre recursion and the reduction, so the gap is the
  longitude step alone, at most 7 ms. On A8 the reduction alone ran 1.40x
  faster with FFT at nmax 60. No path wins on both machines, so `auto` is
  unchanged, and the `Method` help now says so.

## [5.12.1] - 2026-09-10 - A30: no NaN reaches an analysis

A PATCH: three refusals where NaN used to pass silently, or with the
wrong cause.

### Fixed
- **`shLowLevel.shAnalysisGrid` refuses a grid holding NaN or Inf**
  (`nanInGrid`). Measured before the fix, a ring grid with a NaN polar cap
  came back with 153 of 289 C and 136 of 289 S coefficients NaN, and no
  error. `shCoefficients.analysis` has refused NaN since 5.8.0; the lane
  now does too, for every caller.
- **`leakageCorrect` without a Mask refuses NaN anywhere** (`nanInput`).
  Without a Mask the whole grid is the model the chain analyses, so a NaN
  outside the ResidualRegion spread through it and the call failed with
  `diverged` - the misleading cause audit F-20 was written against. With a
  Mask nothing changes: NaN outside both regions is still tolerated.
- **`gridScaling` refuses a model holding NaN** (`nanInput`). A model with
  NaN over the ocean returned no finite factor at all (0 of 1122 pixels),
  silently, and `readGrid` makes such land-only models easy to load. Fill
  the gaps first: 0 over an ocean is a choice to make explicitly.

### Unchanged
- Every call that worked before, bitwise: `leakageCorrect` with a Mask and
  NaN outside both regions, and NaN-free `leakageCorrect`, `gridScaling`
  and `shAnalysisGrid`, captured before the edit and compared after.

### Tests
- 381 -> 382 runs: `testNaNNeverReachesAnAnalysis` in testContract pins
  the three refusals, the lane's in both of its layouts.

## [5.12.0] - 2026-09-10 - WP5 5d: bridging the GRACE gaps

A MINOR: new API - `shLowLevel.bridgeGaps` and `shSeries.bridgeGaps`.

### Added
- `shLowLevel.bridgeGaps(ref, bridge)` fills every month a reference
  series lacks within its span from a second series, calibrated on the
  months both have. Both are truncated to the lower nmax and smoothed with
  a 750 km Gaussian (`RadiusKm`); per coefficient the offset between the
  overlap means is removed; per degree a scale regresses the reference's
  anomalies on the bridge's; a filled month is R0 + s_n (B - B0), and its
  sigma is the overlap residual RMS of that degree. Filled months are
  named "bridge:" plus their name in the bridge series, and
  `info.bridged` marks them.
- `ts.bridgeGaps(tsB)`, a thin delegate.
- `parseGraceFilename` reads QuantumFrontiers-style monthly names,
  `..._YYYY_MM`, so the HLSST+SLR series at ICGEM gets its epochs in
  `shSeries.read`.
- `tools/dev/validate_bridge.py`: the method written out, a small case the
  tests pin, the identity case, and - on a synthetic series with held-out
  months - a scale that halves the fill error and a predicted sigma that
  matches the actual one (0.98).
- `testBridgeGapsAgainstGRACE` in testScience, opt-in, with the new
  `SHX_BRIDGE_FOLDER` (or the `BridgeFolder` preference) and
  `SHX_SERIES_FOLDER`.

### Measured
- **The two variants.** QuantumFrontiers HLSST_SLR_COMB2023s at ICGEM
  (240 Kalman-filtered and 240 unfiltered monthly solutions, 2003-2022,
  degree 60) against COST-G RL02.1 GSM, both at 750 km, over the 208
  months both have: the fill's error over degrees 3-60 is 45 percent of
  the GRACE signal for the Kalman variant (41 with the scale) and 92
  percent for the unfiltered one (62). The unfiltered variant is
  noise-dominated above degree 10 at this radius, so the Kalman variant
  is the one to use.
- **Held out and bridged back.** With TN-14 applied first, 35 of the 209
  GRACE months inside the HLSST span were removed and filled: the error is
  0.381 of the GRACE signal over degrees 3-60, and the actual error 1.03
  times the predicted sigma. The HLSST formal sigmas are 3 to 6 times too
  small at low degrees, which is why the sigma comes from the overlap.
- **32 months are filled** on the full run: June 2003, the 2011-2017
  battery-management months, July 2017 to May 2018, and August and
  September 2018.
- **Tide system.** COST-G's files are tide-free and HLSST's zero-tide; the
  offset step takes up the 4.2e-9 difference in C20.

### Data, outside the repository
- HLSST_SLR_COMB2023s (both variants, 83 MB), fetched with the toolbox's
  own `fetchICGEM` into the data pool's series folder.

### Tests
- 377 -> 381 runs: `testParseGraceFilenameQuantumFrontiersMonthly` and
  `testBridgeGapsCalibration` in testCorrectness, `testBridgeGapsContract`
  in testContract, and `testBridgeGapsAgainstGRACE` in testScience (opt-in,
  so A8 now filters seven tests).

## [5.11.0] - 2026-09-10 - WP5 5a: the length of day, the IERS constants, a real-data check

A MINOR: `Earth` defaults to the IERS Conventions (2010), and
`rotationExcitation` and `ts.excitation` return the change in the length
of day in ms.

### Added
- `dLOD`, the change in the length of day [ms], beside chi3:
  `dLOD = (2 pi / Omega) chi3`, eq. (2.8) of the ESMGFZ Product
  Description Document (Dobslaw & Dill 2019) with its eqs. (2.3) and
  (2.13). `ts.excitation(..., TN14 = ...)` adds it as a column,
  `info.lodScale` gives the ms per unit chi3, and `Omega`
  (7.292115e-5 rad/s, ESMGFZ Table 2.1) is an option.
- `Earth = "IERS2010"`, the default: M, R, C and A from the IERS
  Conventions (2010), Table 1.1. The table gives G, GM, a_E, J2 and the
  dynamical flattening H, so M = GM/G, C - A = J2 M a_E^2,
  C = (C - A)/H and R = a_E. `info.earth` reports the four used; a
  struct of your own still works.
- `testExcitationAgainstESMGFZ` in testScience, opt-in: GRACE's
  excitation against the ESMGFZ hydrology (HAM) plus sea-level (SLAM)
  model series. It reads the new `SHX_EARTHROTATION_FOLDER` (or the
  `EarthRotationFolder` preference) and `SHX_SERIES_FOLDER`.
- `validate_excitation.py` CLAIMs 4-6: the IERS 2010 constants and their
  agreement with ESMGFZ's own table; the dLOD scale and sign; and,
  opt-in, the observed length of day against the ESMGFZ model.

### Changed
- `Earth` is no longer required. Omitting it now means IERS 2010, where
  5.10.0 refused the call with `noEarth`. `noEarth` now means an `Earth`
  that is neither a convention name nor a struct with M, R, C and A; an
  unknown convention name raises `badEarth`. No call that worked in
  5.10.0 changes its result.

### Measured
- **The ESMGFZ document prints eq. (2.8) as 2 pi Omega, which is not a
  time.** Read as 2 pi / Omega it is, and the data agree. The observed
  length of day (EOP 14 C04, 2002-2022, 241 months, a 25-month running
  mean removed) against the ESMGFZ atmosphere, ocean, hydrology and sea
  level converted that way gives correlation 0.943 and slope 1.097; read
  as printed, the slope would be 2e8. The Python oracle and a MATLAB
  probe agree to the digits.
- **GRACE against the model.** COST-G RL02.1 (255 months) with the TN-14
  C20, against ESMGFZ HAM + SLAM, detrended: correlation 0.343 (chi1),
  0.583 (chi2), 0.690 (dLOD) - every sign agrees. The raw series
  correlate negatively (-0.66, -0.63, -0.39), because GRACE holds the
  ice-sheet loss and GIA that the model lacks.
- **IERS 2010 against ESMGFZ's constants:** C and A agree with ESMGFZ's
  Table 2.1 to 0.03 percent.
- **The axial factor.** ESMGFZ's prefactors give 0.844 where Chen &
  Wilson's eq. (1) has 0.753 - 12 percent, close to C / Cm = 1.129 - while
  the polar ones agree to 0.3 percent. `AxialFactor` stays 0.753: the
  model comparison (a dLOD amplitude ratio of 0.94) cannot tell the two
  apart.

### Data, outside the repository
- The ESMGFZ AAM, OAM, HAM and SLAM series for 2002-2026 (27 MB) and the
  Product Description Document (16.7 MB), downloaded to the data pool's
  EarthRotation folder.

### Tests
- 375 -> 377 runs: `testRotationExcitationIERS2010AndLengthOfDay` in
  testCorrectness (the IERS constants, the unit responses and the dLOD
  scale and sign, pinned from the oracle), and `testExcitationAgainstESMGFZ`
  in testScience (opt-in, so A8 now filters six tests).
  `testRotationExcitationContract` moved its `noEarth` pin to a malformed
  `Earth`, and gained the unknown-convention and dLOD checks.

## [5.10.0] - 2026-09-10 - WP5 5a: Earth-rotation excitation

A MINOR: new API - `shLowLevel.rotationExcitation` and `shSeries.excitation`.

### Added
- `shLowLevel.rotationExcitation(C21, S21, Earth = E, kn = kn)`: the
  mass-load excitation of polar motion that the degree-2, order-1
  coefficients carry - Chen & Wilson (2003) eq. (1), solved for the
  excitation. chi1 and chi2 come in mas; with `C20 = ...` it adds chi3,
  the axial excitation. The changes are taken about the series mean
  (`Reference = "mean"`), or the input is taken as changes (`"none"`).
  The factors 1.098 and 0.753 are the paper's (after Eubanks 1993) and
  are options.
- `ts.excitation(Earth = E, kn = kn)`: the lane on the series' C21 and
  S21, as a table of t, chi1 and chi2. With `TN14 = table` it replaces
  C20 from TN-14 first and adds chi3. Without it the axial term is left
  out: GRACE determines C20 worst of all its coefficients, and a series
  cannot tell whether its C20 was already replaced.
- `tools/dev/validate_excitation.py`: eq. (1) as printed and solved,
  written independently of the MATLAB code. The inverse pair closes to
  2.4e-16; the unit responses it prints are what the tests pin.

### Not done, and why
- **The Earth's constants are required inputs, with no defaults.** Chen
  & Wilson give no values for M, R, C and A, and the toolbox hardcodes no
  physical constant, so the caller supplies them - as for the Love
  numbers.
- **No length-of-day change in ms.** The conversion of chi3 into a
  length-of-day change is not in the paper the function is written from,
  so chi3 is returned as eq. (1)'s dimensionless excitation until a
  source for the conversion is at hand.
- **No comparison with a published excitation series.** It needs the
  atmospheric and oceanic angular momentum (ESMGFZ) or a published GRACE
  series, and neither is in the data pool.
- chi1 and chi2 are in the frame of the coefficients, y towards 90 E,
  which eq. (1) fixes; the IERS pole coordinate y points to 90 W. The
  help says so, and there is no `Convention` option.

### Tests
- 373 -> 375 runs: `testRotationExcitationInvertsChenWilson` in
  `testCorrectness` (the oracle's unit responses, the inverse pair against
  eq. (1) as printed, mean removal) and `testRotationExcitationContract`
  in `testContract` (six refusals, the bitwise delegate, and the axial
  term only from a TN-14 C20).

## [5.9.0] - 2026-09-10 - WP5: the method of scale

A MINOR: new API - `Method` on `shLowLevel.leakageDataDriven` and
`shSeries.leakageDataDriven`.

### Added
- `leakageDataDriven(..., Method = "scale")`: Vishwakarma's method of
  scale (thesis eq. 3.28), the second of the two data-driven corrections.
  It removes the same leakage estimate as the method of deviation - phase
  step included - and then scales the remainder up,
  `fHat = s (gbar_c - lhat)`, instead of subtracting a deviation
  integral. The scale factor `s = int R / int R Rbar` (eq. 2.27) depends
  on the catchment and the filter only; `info.scale` reports it whichever
  method ran, and `info.method` names the one that did.
  `ts.leakageDataDriven` forwards `Method`.
- The help states the thesis's two caveats: `s` rests on the
  uniform-layer approximation (eq. 2.26), so it repairs the attenuation
  exactly only for a uniform layer; and `s` grows as the catchment
  shrinks, which amplifies errors in small catchments.
- `validate_leakage_datadriven.py` CLAIM 4: for a uniform layer inside the
  catchment, `s` times the filtered catchment average returns the layer
  (to 1.5e-16). CLAIM 5: the method of scale on the closed loop.

### Unchanged
- The default is still the method of deviation, and it is bitwise
  unchanged. Four configurations (Gaussian 300 and 500 km, a fractional
  mask, DDK3) were captured before the edit and are identical after, apart
  from the two new `info` fields.

### Measured
- On the closed loops the method of scale removes more of the damage than
  the method of deviation: 75.0% against 55.3% on the `testCorrectness`
  fixture, and 78.6% against 62.9% in the oracle. **This ranks nothing.**
  Both fixtures put a uniform layer inside the catchment, which is exactly
  the case the scale factor is exact for. A real catchment's signal is
  not uniform, and the thesis's caveat applies, so the default stays the
  method of deviation.

### Tests
- 371 -> 373 runs: `testLeakageMethodOfScale` in `testCorrectness` (the
  formula bitwise; `s` recomputed through the same chain; `s` holding no
  data; the uniform-layer identity; the closed loop) and
  `testLeakageDataDrivenMethodContract` in `testContract` (the default is
  the method of deviation bit for bit, an unknown method is refused, and
  `ts.leakageDataDriven` forwards `Method`).

## [5.8.0] - 2026-09-10 - WP5 5e: CF grids in, and analysis refuses NaN

A MINOR: new API - `shLowLevel.readGrid`, and `Fill` on
`shCoefficients.analysis`.

### Added
- `shLowLevel.readGrid(file, Var = ...)` reads a latitude-longitude field
  or stack from a CF netCDF file into the toolbox's layout -
  (nlat x nlon [x T]), longitudes 0..360 ascending, epochs as decimal
  years. It is the inverse of `writeGrid` and the way in for grids from
  elsewhere: hydrological models, GravIS Level-3 grids. Dimensions are
  found by name and coordinates by their standard name or units, in any
  order; latitudes keep the file's order; fill values become NaN, as
  `ncread` applies them. The latitude type is reported, never assumed:
  `writeGrid` records `lat_type`, and a grid from elsewhere reports "" -
  by convention those are geodetic, so pass `LatType = "geodetic"` to
  `analysis`.
- `shCoefficients.analysis(..., Fill = value)`. A grid holding NaN - a
  land-only model grid, a masked field - used to reach every coefficient
  without an error. `analysis` now refuses it
  (`shCoefficients:analysis:nanInGrid`) until `Fill` says what the gaps
  mean. With `Fill` it is bitwise the analysis of the filled grid; on a
  grid without NaN it changes nothing.
- `tools/dev/validate_readgrid.py`: an independent CF time decoder
  (Python's datetime) and an independent read of the GravIS grid (scipy),
  pinning the values the tests check.

### Changed
- **One CF time decoder.** `readMascon` had a pattern of its own that read
  `days since YYYY-MM-DD` with two-digit months only, and so refused
  GravIS's `days since 2002-4-18 00:00:00`. Both readers now call one
  private decoder: days, hours, minutes or seconds, one- or two-digit
  fields, an optional clock time. On the real CSR mascon file
  `readMascon`'s output is bitwise unchanged - captured before the edit:
  the epochs, the axes, the units, a sample of the values, their sum and
  their NaN count. A reference time with a non-zero clock was read at
  midnight before; it is read at the stated time now.

### Measured
- **The GravIS TWS grid** `GRAVIS-3_GFZOP_0600_TWS_GRID_GFZ_0006.nc`, this
  row's real file (a GLDAS file needs an Earthdata login): `readGrid` and
  scipy give the same stored doubles at four land cells, 50,090 NaN - the
  ocean - in the first epoch, and 256 epochs from 2002.29 to 2026.29. It
  then enters `analysis` with `Fill = 0`.
- **A MATLAB behaviour the oracle could not see.** `regexp(..., 'tokens',
  'once')` DROPS the tokens of an optional group that did not take part,
  instead of returning them empty, so the decoder's first draft failed on
  the CSR file, whose time units carry no clock. Python's `re` returns
  `None` for such a group; the capture on the real file is what found it.

### Tests
- 365 -> 371 runs: three in `testCorrectness` (the `writeGrid` round trip;
  any dimension order and longitude range; one time decoder for both
  readers), two in `testContract` (`readGrid`'s nine refusals; `Fill`),
  and one real-file test in `testRobustness`. That one is skipped without
  the GravIS folder, so A8 now skips five tests, not four.

## [5.7.1] - 2026-09-10 - A28, A26, and a guide PDF git no longer rewrites

A PATCH: three fixes. One new error identifier per ocean chain, on a path
that used to crash or return an empty result; no valid call changes.

### Fixed
- **A28: `oceanChain` and `obpChain` refuse a missing `OceanMask`**
  (`shLowLevel:oceanChain:noOcean`, `shLowLevel:obpChain:noOcean`). Both
  document the mask as REQUIRED and defaulted it to `[]` without checking.
  `oceanChain` then failed with `MATLAB:badsubscript` in its trend fit,
  whatever the filter - measured with the preferences' data. `obpChain`
  would have returned a grid with its land values intact and an empty
  ocean-mean series, without an error - read from its code, because this
  machine has no GAD folder to run it with. Both now refuse before any
  data is read, as `gravisRegionChain` already did with `noOcean`.
- **A26: `twsChain` looks for DDK files where `fetchDDK` puts them**,
  `<dataFolder>/DDK`. It looked only in the lower-case `ddk` - the same
  folder on Windows, a different one on Linux and macOS. `ddk` stays in the
  list, after `DDK`, for files placed there by hand. This cannot be
  observed on Windows, A8 included, where both spellings name one folder,
  so it is verified by reading.
- **A29: the guide PDF is no longer rewritten by git.** It is pure ASCII
  (reportlab's ASCII85 streams), so git took it for text and
  `core.autocrlf` converted it on a Windows checkout: the pull of #107 on
  the acceptance machine inserted 3589 CR bytes and left `startxref`
  pointing into the middle of a stream. The committed blob was always
  intact. A new `.gitattributes` marks `*.pdf` - and the other binary types
  - `binary`; text files are deliberately not normalized.

### Checked from now on
- `doc_sync_audit.py` fails when `.gitattributes` stops marking the guide
  PDF binary, and when the PDF's `startxref` does not point at its xref
  table. The second check was run on the corrupted working copy before it
  was rebuilt, and it fired; the page-1 stamp check beside it had passed
  that file, because ASCII85 ignores the inserted bytes. 11 self-tests,
  the CRLF rewrite among the injected faults.

### Tests
- 364 -> 365 runs (`testContract` 101 -> 102): both ocean chains refuse a
  missing mask before they touch a folder that does not exist.

## [5.7.0] - 2026-09-10 - A25, and three more class routes

A MINOR: new API - `shLowLevel.filterSpec` and three `shCoefficients`
methods. Every valid filter spec gives bitwise the numbers it gave before;
what changes is that a malformed spec is now refused, loudly, by every lane.

### A25: one reader of the Filter vocabulary
- `shLowLevel.filterSpec(F)` reads a filter specification - `"none"`,
  `"gauss<radiusKm>"` with a radius greater than zero, `"DDK1"` to
  `"DDK8"`, or a W struct - and says what it means. With two outputs it
  never raises: it returns the reason, so each caller keeps raising under
  its own documented identifier. `Allowed` states the kinds a caller admits.
- The eight lanes that parsed it each on their own now call it:
  `leakageCorrect`, `leakageDataDriven` and `gridScaling` (three copies of
  one private `resolveFilter`, identical but for the identifier),
  `standardChain`, `twsChain`, `gravisRegionChain` (and so `greenlandChain`
  and `antarcticaChain`), `oceanChain` and `obpChain`. The chains read the
  spec before any data, so a typo no longer costs a full read first.
- `twsChain` carried its own copy of the eight DDK file names; it now uses
  `shLowLevel.ddkNames`, which calls itself the single source of truth for
  them. The eight names were compared and are identical.

**Measured on the old code, before any edit** - the defects the finding
had only inferred:
- `twsChain(..., Filter = "gaussX")` ran and returned NaN in 255 of its
  507 output numbers, without any error.
- `oceanChain` and `obpChain` read any text as a Gaussian radius, so
  `"DDK3"` became a radius of NaN, and `shGaussianWeights(60, NaN)` makes
  60 of its 61 weights NaN.
- The four chains that never checked the radius accepted a negative one,
  and `shGaussianWeights(60, -5)` gives weights between 0.9992 and 1: no
  filter at all, without a word.
- Text that starts with `"DDK"` but is not `DDK1`..`DDK8` went to `readDDK`
  as a FILE path in four lanes. It is now refused; pass the W struct
  `readDDK(file)` returns instead.

**Proven bitwise, not argued.** Every lane was run on every kind of spec
before the edit and again after it - `leakageCorrect`, `leakageDataDriven`
and `gridScaling` on fixtures (four specs each), `standardChain` on the
shipped monthly file (four), and `twsChain` on the real GravIS data
(three): all 19 outputs identical, and the only entries that differ are
the refusals. `oceanChain` (with a latitude-band ocean mask) and `greenlandChain` (with a numeric `NoiseLevel`), which the first capture could not run for want of inputs, were then run on an extracted copy of the old tree and on the new one: four more outputs, all identical. `obpChain` could not be run here - it needs a GAD
folder this machine does not have - so its valid path is equivalent by
construction and not by measurement.

### Three class routes off the backlog
- `g.synthesisPoints(lat, lon, r, ...)` - `shLowLevel.synthesisPoints` at
  scattered 3-D points.
- `g.gradientTensor(lat, lon, ...)` - the full gradient tensor,
  `shLowLevel.shSynthesisGradientTensor`.
- `g.vdkApply(N, sigM, Index = idx, Alpha = ...)` -
  `shLowLevel.vdkApply`, the coefficients taken in `Index` ordering
  (default `shIndex(nmax, Nmin = 2)`) and put back, the degrees outside it
  unchanged, the sigmas NaN as for `g.applyDDK`.
- As for every WP7 delegate, a lane's options are forwarded only when
  given, and each method is pinned bitwise against its lane with options
  and without. The class-surface backlog shrinks from 21 to 18; reach
  rises to 73 of 125.

### Fixed
- **`shLowLevel.vdkApply`'s documented `badSize` identifier could never be
  raised** (A27). Its message passed `size(N)` - two numbers - to the
  format, so MATLAB threw "Formatted arguments must be scalar" first. The
  test written for `g.vdkApply` found it; it now passes scalars.

### Recorded, not fixed
- **A26**: `twsChain` looks for DDK files in `dataFolder/ddk`, `fetchDDK`
  stores them in `dataFolder/DDK`; the two agree only on a
  case-insensitive filesystem.
- **A28**: `oceanChain` documents `OceanMask` as REQUIRED, defaults it to
  `[]` and does not refuse it: without a mask it fails with
  `MATLAB:badsubscript` at its trend fit. `gravisRegionChain` refuses the
  same omission with `noOcean`.

### Tests
- 357 -> 364 runs (`testContract` 94 -> 101): four for `filterSpec` and
  the lanes' refusals (every chain refuses a malformed spec before it
  touches a folder that does not exist), three for the new routes.

## [5.6.0] - 2026-09-10 - WP7: the classes reach the lanes

A MINOR: new API, and nothing existing changes. Eight methods put lanes
that were reachable only as `shLowLevel.*` calls behind the classes, and
`Surface` now reaches `toGrid` and `map`. Every new method is a thin
delegate, pinned **bitwise** against the call it makes. A new gate
measures what `Contents.m` claims when it calls the classes "the single
point of access": before this release **58 of 124** public `+shLowLevel`
functions were reachable from a class method, now **69**, and each of the
other 55 is a named exception with its reason or sits in a backlog that
may only shrink.

### Added
- `ts.kalman(ModelSeries = tsm, ...)` - `shLowLevel.kalmanChain` with the
  series as the observations (solution mode). The normal-equation mode
  reads a SINEX folder, has no series to be a method of, and stays on the
  function.
- `ts.eof(...)` - `shLowLevel.eofAnalysis`.
- `ts.leakageCorrect(lat, lon, Filter = ..., kn = ...)` - every epoch
  through `g.synthesis` and `shLowLevel.leakageCorrect`, with the series'
  GM and R; the corrected stack and one `info` per epoch.
- `ts.leakageDataDriven(lat, lon, Mask = ..., Filter = ..., kn = ...)` -
  the synthesized stack through `shLowLevel.leakageDataDriven`.
- `ts.gradient(lat, lon, ...)` - `g.gradient` of every epoch, each
  component stacked along the third dimension as `ts.toGrid` stacks its
  fields.
- `ts.write(folder, FileNames = ...)` - one `.gfc` file per epoch
  through `g.write`.
- `g.basinAverage(B)` - the one-epoch `shSeries.basinAverage`.
- `g.errorMap(lat, lon, Covariance = M, Index = idx, ...)` -
  `shLowLevel.errorMap` with the object's GM and R. Without `Covariance`
  it propagates the object's formal sigmas as a diagonal covariance, and
  its help says what that leaves out: every correlation, which for GRACE
  is the stripes.
- `Surface` and `SemiMajorAxis` on `g.toGrid`, `g.map` and `ts.toGrid`,
  forwarded to `g.synthesis`. WP3 had stopped at `g.synthesis` and
  `g.gradient` on purpose.
- `tools/dev/class_surface_audit.py`, in CI: the call graph read from the
  source (comments and string literals blanked by `mlint_lite`'s
  scanner), its closure taken from the three classes. 12 self-tests.

### Design
- **A lane's options are declared without defaults and forwarded only
  when given** (`namedargs2cell`). Each default lives in the lane's
  arguments block and nowhere else, so a method cannot drift from its
  lane; the help rows say "(lane default)". `shSeries.filter`'s help
  already stated this rule for its tuning options; WP7 applies it to
  every option of every new delegate.
- **Both leakage methods REQUIRE `Filter`,** although the functions
  default it to `gauss300`. A series cannot know which filter its data
  saw, and the wrong one makes the correction meaningless without any
  error: `shSeries:leakageCorrect:noFilter`,
  `shSeries:leakageDataDriven:noFilter`.
- **`ts.write` warns when a file name will not bring its epoch back**
  (`shSeries:write:epochNotInName`): a `.gfc` file has no epoch field,
  and `shSeries.read` takes the epoch from the name alone. It refuses a
  missing folder rather than create one (`shSeries:write:noFolder`) and
  names that are not one per epoch (`shSeries:write:badFileNames`).
  `Sidecar` defaults to false here, where `g.write` defaults to true,
  because the default read pattern `*.gfc*` would read every sidecar
  back as data.
- `g.errorMap` raises `shCoefficients:errorMap:noCovariance` when there is
  neither a covariance nor a formal sigma.

### Not built, by decision (Matthias, 2026-09-10)
- **No generic `shCoefficients.filter(method, ...)`.** The four named
  filter methods already are the class surface. Measured on the way: the
  filter-spec strings (`"gauss300"`, `"DDK3"`, `"none"`, a W struct) are
  parsed in **eight** separate places - recorded as A25, not fixed here.
- **No `shSeries.chain(name, ...)`.** The chains take a folder, return
  different products, and are one call each already. They are
  exceptions in the gate, with that reason.
- `shSeries.deformation` and `shSeries.excitation` stay with WP4 and
  WP5 5a; the functions they would call do not exist yet.

### Measured
- Reach from the classes, read by the gate: 58 of 124 before, 69 after.
  The eleven newly reached are the five lanes the delegates call and what
  those call in turn - `estimateVAR`, `kalmanFilter`, `rtsSmoother`,
  `neqCombine`, `readSINEX`, `chi2Quantile`.
- The first count, made before the gate existed, said 62 unreached where
  there are 66. That prototype did not blank string literals, so
  `readDDK`'s error message "Download it once with shLowLevel.fetchDDK"
  counted as a call - and three fetch helpers hung on that one string.
  That is the direction a reach check must not err in; the scanner the
  gate reuses is what caught it.
- Tests: 346 -> 357 runs (`testContract` 83 -> 94). All eleven new tests
  passed locally on their first run.

## [5.5.0] - 2026-09-10 - WP3: synthesis on the ellipsoid

A MINOR: new API. `Surface = "sphere" | "ellipsoid"` in `shSynthesis`,
`shSynthesisGradient`, `g.synthesis` and `g.gradient`, and a new
`shLowLevel.ellipsoidRadius`. The sphere path - the default - is **bitwise
unchanged**: 26 of 26 outputs captured from the pre-WP3 code before any
edit (six quantities, direct, FFT and banded, Height, the gradient on grids
and points) are identical afterwards.

### What finding B3 was about, in numbers

Every synthesis evaluated on a sphere of radius R. The ellipsoid lies
**inside** that sphere at high latitudes - 21.4 km at the poles - and the
radial law (R/r)^(n+2) amplifies high degrees there:

| degree | (R/b)^(n+2) at the poles |
|---|---|
| 60 | 1.23 |
| 96 | 1.39 |
| 180 | 1.84 |

So a degree-60 gravity term evaluated on the sphere at a pole is about 19%
smaller than on the ellipsoid. Low degrees barely move; the effect is a
high-latitude, high-degree one, which is exactly where polar ice and
gravity users look.

### The design

- The ellipsoid is **WGS84**: `SemiMajorAxis` 6378137 and `Flattening`
  1/298.257223563, both overridable. `a` is WGS84's, deliberately not the
  coefficients' reference radius R: R belongs to the series, `a` to the
  surface, and pairing WGS84's flattening with R would describe an
  ellipsoid nobody uses. A test pins that the default `a` is the one
  `normalFieldCS` uses.
- `shLowLevel.ellipsoidRadius(lat)` is the ONE place r(phi) is computed.
- `Height` adds to r(phi), so it means height above the surface either way.
- Gradient components stay in the local **spherical** frame: `up` is
  radial, not the ellipsoid normal, which differs by up to 0.19 deg. Said
  in the help rather than left to be discovered.

### Deviations from the WP, stated rather than smuggled

- **The geoid is refused on the ellipsoid.** The WP said both "surface
  quantities keep erroring" and "geoid on the ellipsoid". A proper
  ellipsoidal geoid also needs the latitude-dependent normal gravity
  gamma(phi), so correcting the radius alone would ship half a correction.
  The error says exactly that and points to evaluating `potential` on the
  ellipsoid and dividing by gamma(phi). Accepted quantities: potential,
  gravity_anomaly, gravity_disturbance, gravity_gradient_rr.
- **`synthesisPoints` has no `Surface` option.** It already takes a radius
  per point; `r = shLowLevel.ellipsoidRadius(lat) + h` does the job without
  overloading that argument's meaning.
- **The class methods forward `Surface`**, one line each, because they
  already forward `Height` and `Flattening` - and the class's one
  `Flattening` now describes both the latitude conversion and the
  evaluation surface, which is the same ellipsoid.
- **The EGM2008 reference was dropped** (Matthias, 2026-09-10: "you can
  drop the EGM2008 reference. Self-consistency is fine"). Acceptance is
  the oracle below.

### Measured

`tools/dev/validate_ellipsoid.py`, every claim against an independent
route inside the file:

| claim | result |
|---|---|
| the point lies on x^2/a^2 + z^2/b^2 = 1 | 4.4e-16 |
| f = 0 is the sphere | exact |
| textbook Legendre vs numpy's Legendre polynomials | 7.8e-14 |
| -dV/dr (finite differences) = gravity_disturbance on the ellipsoid | 3.2e-11 |
| gradient north/east vs finite differences at fixed r | 7.6e-12 |

The MATLAB tests pin synthesis and gradient against the oracle's values
at the WP's 1e-12, tie the gradient to the synthesis through the radial
identity, check grid synthesis against `synthesisPoints` at r(phi), and
prove the ellipsoid DEGENERATES to the sphere: with f = 0 and a = R the
output is bitwise the sphere's, in synthesis, banded synthesis and gradient.

### Fixed on the way

`shSynthesis`'s help said the FFT path is "5-20x faster at 1 degree". It was
never measured: A8 measured 1.40x at nmax 60, and at nmax 180 / 0.5 deg the
FFT path is slower than direct on MATTHIASPC. The row now says that.

### Record

v5.4.1's third A8 run, at `5d4980e`: 335 runs, 331 passed, 0 failed, 4
filtered - only the optional real-data fixtures, with all fourteen speed
budgets asserting on A8 and the worst tight one at 1.030x its baseline.
## [5.4.1] - 2026-09-10 - A9 closed: the noise had a cause, and it was not the timer

A PATCH that closes A9: four speed-budget workloads replaced, five promoted
to a tight tier at the number A9 asks for, and one wasted chain removed
from `leakageCorrect` with bitwise-identical output. No documented call or
identifier changes.

### Why the small budgets were noisy

`leakage_1iter_n24` moved between **23.1 and 30.2 ms** across seven A8
runs of untouched code. It was not the timer - at 23 ms the timer is
irrelevant. Measured on the acceptance machine:

| one `leakageCorrect` iteration, nmax 24 | median | p90/p10 |
|---|---|---|
| 16 threads | 12.4 ms | 1.44 |
| **1 thread** | **9.3 ms** | **1.15** |

Slower **and** noisier with more threads. On a 49 x 50 grid,
multithreaded BLAS spends more on thread scheduling than on arithmetic,
and on a shared runner that scheduling is what moves between runs. The
grid synthesis reduction showed the same signature (nmax 120 / 1 deg:
1.49 at 16 threads, 1.04 at one).

So the fix was not a braver factor. It was a workload large enough for
threading to pay for itself - the same move that made `apply_ddk_n300`
steady in v5.3.0:

| replaced | by | between-run spread, MATTHIASPC |
|---|---|---|
| `leakage_1iter_n24` | `leakage_1iter_n48` | 1.694 within-run -> **1.046** |
| `kalman_step_p40` | `kalman_step_p200` | 3.9 within-run -> **1.035** |
| `synthesis_direct_n60` | `synthesis_direct_n180`, 0.5 deg | 1.689 -> **1.022** |
| `synthesis_fft_n60` | `synthesis_fft_n180`, 0.5 deg | 1.709 -> **1.007** |

Their old baselines are deleted, not carried over: a baseline measured on
a workload that no longer runs is a budget that passes vacuously. The new
ones were baselined on MATTHIASPC first and filtered on A8 until it had
measured them twice (below).

### A sizing mistake, caught by the check it was sized for

The first grid-synthesis replacement was nmax 120 at 1 degree, chosen from
a sweep that called `shSynthesis` cold: 19 ms, steady. The budget arm
primes the Legendre cache and times only the reduction, which at that
size is **4 ms** - and between runs it measured **1.82**, worse than the
workload it replaced. The proxy timed a different code path from the one
the budget measures. Re-sized on the arm's own path: nmax 180 / 0.5 deg.

### `apply_ddk_n300` joins the tight tier

v5.3.0 held it back on one A8 observation. Six A8 runs later its worst
run-to-run ratio is 1.072 there and 1.059 on MATTHIASPC - the criterion,
met on the evidence the criterion asks for. Its A8 baseline is now the
median of those six runs.

### `TightFactor` 1.5 -> 1.3

The worst deviation any run has shown from its tight-tier baseline is
**1.057**, so 1.3 leaves 1.23x of headroom - and 1.3 is the number A9
asks for. For `legendreALF`, `shAnalysisGrid` and `applyDDK`, a 1.3x
regression now fails CI. That margin exists only because every baseline
is a median over runs.

### `leakageCorrect` built its final residual twice

`info.residualRMS` and `info.residualRMSGlobal` each re-ran the full
analysis -> filter -> synthesis chain on the same field: 3.07
chain-equivalents per one-iteration call where 2 suffice. Now built once.
**Bitwise identical** on all 16 outputs checked (four configurations at
nmax 24 and 48, including `ResidualRegion` differing from `Mask`, where
the two residuals genuinely differ). At nmax 48 one iteration went from
69 to 47 ms, as the 3 -> 2 chain count predicts.

### A9 is closed

Two A8 runs of one commit (`2c7b779`: the PR run and a `workflow_dispatch`)
measured the four new workloads:

| workload | A8 run 1 | A8 run 2 | spread |
|---|---|---|---|
| `leakage_1iter_n48` | 81.19 ms | 80.66 ms | 1.007 |
| `kalman_step_p200` | 29.55 ms | 29.80 ms | 1.009 |
| `synthesis_direct_n180` | 38.61 ms | 37.83 ms | 1.021 |
| `synthesis_fft_n180` | 39.64 ms | 39.55 ms | 1.002 |

All four join the tight tier at 1.3, with their A8 baselines as the median
of those runs. Every lane A9 names - `legendreALF`, `shSynthesis`,
`shAnalysisGrid`, `applyDDK`, `leakageCorrect`, the Kalman step - now has a
budget that fails CI on a 1.3x regression. That is the finding's own
wording, and it closes there.

Both runs: **335 runs, 327 passed, 0 failed, 8 filtered** - the four
real-data fixtures and the four workloads A8 had no baseline for yet,
exactly as predicted.

### The criterion needed stating precisely, and why is on record

It read "worst run-to-run ratio <= 1.1 on both machines". A max/min ratio
counts FAST runs too - and on 2026-09-10 a full-suite run on a quiet
desktop came in 0.84x below baselines taken while it was busy. Under that
wording `analysis_rings_n60`, the steadiest budget on A8 (1.007), would
have been demoted for the machine being idle. A fast run cannot fail an
upper bound. The criterion is now: A8 spread <= 1.1 over at least two
runs, and no run on either machine more than 1.1 above its baseline.

That is not free, and the code says so: a baseline taken under load masks
part of a regression on that machine. The 1.3x guarantee holds on A8, the
CI gate; on a workstation the budgets err loose.

### Noticed, deliberately not acted on

At n180 / 0.5 deg the FFT synthesis path is **slower** than direct (31.4
against 29.9 ms), while at n60 on A8 it was 1.40x faster. `auto` may pick
the slower path on large grids, as `synthesisPoints` did before v5.3.0.
One machine, one size: recorded as a candidate to measure, not changed.

### Record

WP5 row 5c was never ticked when v5.2.0 shipped it; corrected.
## [5.4.0] - 2026-09-09 - WP5 5b: leakage correction without a model

`shLowLevel.leakageDataDriven` repairs the catchment average of a filtered
time series using correction terms built from the filtered fields alone.
It is the model-independent counterpart of `leakageCorrect`'s forward
model - Vishwakarma's "method of deviation".

### The row was blocked on equations, and the block was real

WP5 5b sat stopped because the method could not be implemented from a
half-remembered description, and the paper was unreachable. Matthias
supplied the author's PhD thesis, which carries the full derivation
(chapter 3, eqs. 3.19-3.29). That was the whole blocker.

It was a real one. Two details decide whether the method works and
neither is guessable:

- the deviation integral is weighted by the **filtered** catchment
  function, not the mask (eq. 3.19);
- the leakage extrapolation corrects a **phase** difference, not just an
  amplitude - and the deviation integral deliberately gets **no** phase
  correction, because the thesis measured those phase differences and
  found no consistent relation. That asymmetry looks like an omission
  and is a finding.

### Why the correction is exact algebra, not a fit

For a filter that leaves a constant alone (`W(0) = 1`), the filtered
catchment average splits with no approximation:

```
gbar_c = f_c + dF_c + l_c
```

true average, deviation integral (what the filter does to the catchment's
own signal, because it is not a uniform layer), and leakage in from
outside. So `f_c = gbar_c - dF_c - l_c` is a rearrangement. The hard part
is that both corrections need the unfiltered field, which nobody has - so
they are estimated from the once- and twice-filtered fields and
extrapolated one filtering step back.

### Measured, not asserted

`tools/dev/validate_leakage_datadriven.py` checks four claims:

| claim | result |
|---|---|
| the decomposition closes | 4.3e-15 relative |
| the two forms of the deviation integral agree (filter self-adjointness) | 5.0e-16 |
| measuring a phase and applying it are mutual inverses | 7.1e-15 deg |
| a closed loop moves towards the truth | **63%** of the RMS damage removed |

MATLAB removes **55.3%** on the `testCorrectness` fixture; the two differ
because the grids and the basin geometry differ (Gauss-Legendre against
equiangular), not because the method does. Both numbers were measured on
the configuration they are quoted for - an earlier draft of this entry
carried 57%, which was a third configuration's figure.

The phase claim earned its place immediately: it caught a sign error that
left every other claim passing while the correction was applied backwards.
A closed-loop percentage alone would not have found it.

### Deviations from the WP sketch, stated rather than smuggled

- The option is `Filter=` (`"gauss<km>"` | `"DDKn"` | `"none"` | a W
  struct), not `Radius=`, so it matches `leakageCorrect` and accepts the
  filters the data actually saw.
- The input is a grid stack, not an `shSeries`: `shLowLevel` works on
  arrays, and a class method belongs to WP7.
- The `info` layout is NOT `leakageCorrect`'s, because the two return
  different things - a corrected field against a corrected series. It
  carries the method's own pieces instead, each documented.
- The function needs **at least 12 epochs** and refuses NaN. Both steps
  are regressions over the whole series: they cannot skip a gap, and
  below one annual cycle the phase is unidentifiable. Returning a
  confident angle from four months would be worse than refusing.

`hilbert()` is Signal Processing Toolbox, so the analytic signal is built
by FFT here - the base-MATLAB rule again.

### Licence

The authors publish a MATLAB `DataDrivenCorrection` bundle under GPL-3.
shAnalysis is MIT, so nothing here derives from that code: the
implementation is written from the thesis equations, which is what
CLAUDE.md section 2 requires anyway ("reuse is by re-implementation").
Citations are in the function's References block.
## [5.3.0] - 2026-09-09 - MATLAB has no crossover, and the budget factor is finally a measurement

First Tier-A session since the local bridge was lost: MATLAB R2026a runs on
the acceptance machine again, so the two WP2 items that needed a machine
rather than a sandbox are both closed by measurement.

### `synthesisPoints` sent every short station list down the slower path

`ClenshawFrom` defaulted to **150** - the crossover of the numpy prototype,
carried into MATLAB where it does not hold. The new `benchPointsCrossover`
times both summations on the SAME points, and there is no crossover to find:

| nmax | P = 1 | 10 | 50 | 100 | 150 | 200 | 500 | 2000 |
|---|---|---|---|---|---|---|---|---|
| 60  | 5.0x | 2.3x | 3.2x | 3.6x | 3.6x | 3.3x | 4.0x | 4.9x |
| 120 | 19.8x | 3.2x | 4.2x | 5.5x | 6.2x | 6.5x | 5.0x | 6.4x |
| 360 | 37.2x | 2.9x | 3.9x | 4.2x | 4.4x | 4.7x | - | - |

(MATTHIASPC, R2026a; `direct` median over `clenshaw` median, so every entry
above 1.0 means `clenshaw` won.) It wins at **every** count measured, by
2.3x at the narrowest margin. The reason is structural rather than
incidental: `direct` is bounded by `legendreALF`, and `clenshaw` never calls
it - which is also why the margin grows with degree.

So **`ClenshawFrom` now defaults to 1** and `auto` is `clenshaw` everywhere.
A 100-station network was getting 3.6x less than the toolbox could give it.
The option stays, because `direct` is still the bitwise path and a caller
may want it; raising `ClenshawFrom` restores the old routing exactly.

**What changes for a caller**: `auto` below 150 points now returns clenshaw's
numbers instead of direct's. They agree to the documented 5e-14 and neither
is more accurate (both land within a few tens of eps of a 60-digit
reference, `direct` 52.7 eps worst against `clenshaw` 89.0, with clenshaw
closer at three of six points). `Method="direct"` is unchanged and still
bitwise with v3.0.0..v5.1.1.

`testSynthesisPointsAutoPicksTheFasterPath` needed no edit - it pins the
dispatch RULE while driving `ClenshawFrom` by hand, which is exactly what
that design was for. `testSynthesisPointsAutoIsClenshawByDefault` pins the
shipped number alongside it.

### A9: one factor could not do it, so there are now two

Fifteen runs of untouched code - twelve on MATTHIASPC, three on A8 - give
the BETWEEN-run spread that one run cannot. Worst run-to-run ratio per
workload, sorted by how steady it is:

| workload | size | worst run/run |
|---|---|---|
| `legendre_n720` | 171 ms | 1.011 |
| `legendre_n360` | 57 ms | 1.036 |
| `apply_ddk_n300` | 15 ms | 1.059 |
| `analysis_rings_n60` | 40 ms | 1.079 |
| `kalman_step_p40` | 1.2 ms | 1.267 |
| `leakage_1iter_n24` | **23 ms** | **1.306** |
| `legendre_n96` | 8 ms | 1.532 |
| the six point-synthesis budgets | 0.8-11 ms | 1.540 .. 1.685 |
| `synthesis_fft_n60` | 2.1 ms | 1.709 |

Two things follow, pointing opposite ways.

**A9's own 1.3 is refuted, and not by a timer artefact.**
`leakage_1iter_n24` measured 23.1, 23.1 and **30.2 ms** across three A8
runs of code nobody touched. That is 1.306 on a 23 ms workload - it cannot
be engineered away by enlarging anything, and a 1.3x budget would have gone
red on it. A gate that cries wolf is worse than no gate.

**But the four workloads at 15 ms and up never moved past 1.079**, over
fifteen runs on two machines, one of them busy. Holding those at 3x because
ten small benchmarks are noisy lets the worst member set every budget in
the set.

So the factor is now **per benchmark against a stated criterion** - worst
observed ratio <= 1.1 earns `TightFactor = 1.5`, everything else keeps
`BudgetFactor = 3`. Three qualify: `legendre_n360`, `legendre_n720` and
`analysis_rings_n60` - two of the six lanes A9 names (`legendreALF`,
`shAnalysisGrid`).

`apply_ddk_n300` is the obvious fourth and is deliberately held back. It
was in the tight list on MATTHIASPC evidence alone, and A8's first
measurement of it (23.0 ms) argued it out: that is the same size as
`leakage_1iter_n24`, which swings 1.306 on A8, and one run gives no spread
at all. Promote it when A8 has measured it twice. Applying the criterion
only to the data that happens to exist is how a criterion becomes a
rationalisation.

**A9 stays open**, and what it waits for is now specific rather than "more
runs": `leakageCorrect` and the Kalman step are still at 3x, and closing A9
means making *them* steady enough to budget. The small ones cannot simply
be enlarged - the n50/n60 pairs are crossover BRACKETS, and a bracket
measured at a different point count measures nothing.

`apply_ddk_n96` -> **`apply_ddk_n300`**. At 1.8 ms it measured the timer,
not `applyDDK`, and swung 1.519x on A8; at nmax 300 it measures 15 ms and
is now steady enough to be one of the four tight budgets. Its A8 baseline
is deleted rather than carried over: a baseline measured on a workload that
no longer runs is a budget that passes vacuously.

Every baseline is now a **median over runs** rather than a single
`PERFBASE` line (A8 45 samples = 3 runs x 15, MATTHIASPC 60 = 4 x 15). A
single run can land at either end of the spread above, and a baseline that
landed at the fast end would silently turn a 1.5x budget into a 1.1x one.

### The acceptance machine has baselines - WP2's "both machines" at last

WP2's acceptance asks for budgets calibrated on the acceptance machine AND
A8. The bridge has been gone since 2026-09-08 and it is back, so all
fourteen budgets now have a `MATTHIASPC` row - the missing half of that
acceptance, and the first thing this session did that no sandbox could.

`NO_BASELINE` is empty. Two of the entries it held were not actually
unmeasured: A8 timed the `n50` crossover pair at `b65f9a2` and the numbers
sat unread in the job log, which is its own small lesson - a measurement
that nobody reads back is not a measurement. The gate now also says what an
empty backlog does NOT mean: `apply_ddk_n300` is baselined here only, so on
A8 it still filters until that runner measures it.

The `n50` pair also settles the crossover from below on the SECOND machine.
In one A8 run (`b65f9a2`): direct 3.80 ms against clenshaw 1.07 ms at 50
points (3.56x), and 14.94 against 2.14 ms at 200 (6.99x). The run before it
put the 200-point pair at 4.61x - these are 1-15 ms budgets and their
between-run spread is exactly what the A9 section is about, so read the
direction as reproducible and the factor as not. Both machines, and every
run, agree on the direction.

### A23 (new): one machine, two labels, silently unguarded budgets

`machineId()` read `COMPUTERNAME` (`MATTHIASPC`) before falling back to
`hostname` (`MatthiasPC`), so which label a baseline row had to carry
depended on how MATLAB happened to be launched. A row that misses does not
fail its budget - it **filters** it, so the machine would have looked green
while guarding nothing. The label is now upper-cased (upper, so the
committed `A8` rows are untouched) and `perf_baseline_audit.py` rejects any
row that is not, fault-injected both ways.

### A24 (new): mlint_lite could not see a parse error

An edit put a real newline inside an `fprintf` format. `mlint_lite` reported
zero findings; MATLAB refused to parse the whole `testPerformance` class, so
every test in it would have vanished rather than failed. On CI that is a
round-trip a Tier-B session cannot predict. **R7** reports a literal that
runs off its line - read off the scanner that already had to know, not from
a second parser - and is silent on the two legal shapes that look like it
(a transpose after a value, a literal split with `...`). Zero findings
across all 149 `.m` files in the tree.
## [5.2.0] - 2026-09-09 - WP5 5c: the GIA model stops being exact

`shSeries.removeGIA` gains `Sigma=` and a second output `info`. Until now
its own help said the model "is treated as exact (its uncertainty, often
the dominant trend error over Laurentia/Fennoscandia/Antarctica, is NOT
propagated - documented limitation)". That limitation is closed.

`Sigma` is an `shCoefficients` of per-coefficient 1-sigma RATE
uncertainties [1/yr] - an ensemble spread such as Caron et al. 2018. When
it is not given, the model's own `sigmaC`/`sigmaS` are used if it carries
them, so a GIA file read with sigmas propagates without being asked.
**The default call is unchanged**: no sigma anywhere means bitwise the
same coefficients and no sigma stack invented.

### What is added, and what it deliberately is not

Per epoch the model contributes `sigmaRate * (t_k - T0)` in quadrature,
so `sigmaCs`/`sigmaSs` are correct MARGINAL per-epoch sigmas and feed
`shLowLevel.mcPropagate` (through `ts.at(k)`) and every other consumer of
the stacks with no new plumbing.

**They are not enough for a trend, and the help says so.** One rate error
applies to every epoch, so the GIA component is perfectly CORRELATED in
time. A trend fitted from per-epoch sigmas that assumes independence
understates it. `info.rateSigmaC/rateSigmaS` return the rate sigma itself
precisely so a trend consumer can add it directly.

### The oracle failed first, and it was the experiment that was wrong

`tools/dev/validate_gia_sigma.py` checks both claims against a
20000-sample Monte Carlo. The first version tested the correlation claim
on an ensemble where the per-epoch noise (2e-11) swamped the GIA rate
error (4e-12), and it duly reported that the independence assumption was
no worse - because in that regime the GIA component is invisible. The
claim is about the GIA COMPONENT, so the experiment has to isolate it.
On a GIA-only ensemble:

```
MC (truth, one rate error reused) : 4.029e-12
sigmaRate itself                  : 4.000e-12
assuming INDEPENDENCE             : 1.155e-12
understatement                    : 3.49x   (sqrt(T) = 3.46)
```

So "roughly sqrt(nEpochs)" in the help is measured, not asserted. A
badly-posed experiment that fails loudly is worth more than a
well-posed one that was never run.

### The second `info` output exposed a gate defect

`help_audit` appended EVERY local function of a classdef to EVERY
method's source, deliberately, so that `shSeries.mean` could see the
`info` struct built in `meanWindowInfo`. That was harmless while exactly
one method had an `info` output. `removeGIA` is the second, and it
immediately inherited all ten of `meanWindowInfo`'s fields as false
findings.

Same shape as A12's "a class method's source is not the whole class
file", one level out. A method now gets the local functions it actually
REACHES, transitively - the reachability rule A21a already uses for
identifiers. Pinned in both directions: a sibling that never calls the
local does not inherit its fields, the caller still does (so the fix did
not simply narrow the gate), and a local calling a local is followed.

### Also

A series carrying NO sigmas gets stacks holding the GIA term ALONE, and
`history` plus `info.sigmaWasEmpty` say so, so they cannot be mistaken
for full formal errors. `Sigma` must match the model in size -
`shSeries:removeGIA:badSigma` - because a silently zero-padded sigma
field would attach the wrong uncertainty to the wrong degree.

### Carried along: the WP2 crossover, measured and pointing the other way

v5.1.1's matched pair ran on A8, and it corrects a guess of mine. At the
SAME 200 points:

```
direct   0.0155142 s
clenshaw 0.0034370 s     clenshaw is 4.5x FASTER
```

I had speculated MATLAB's crossover was HIGHER than numpy's, reasoning
from direct@200 against clenshaw@2000 - different point counts, which is
precisely the mistake the matched pair was built to prevent. It is
LOWER: clenshaw already wins comfortably at 200, so the crossover sits
under 200 and `ClenshawFrom = 150` is too high, not too low.

`ClenshawFrom` stays at 150 regardless, because 44 is an EXTRAPOLATION
from two points at one size, and this release will not set a default
from a number it did not measure. A second matched pair at 50 points
brackets it from below; the next A8 run resolves it. Note the current
default is conservative, not wrong: for 44 <= P < 150 `auto` returns the
same answers by the slower path.

Test count: 312 methods / **326 runs** (+4 tests, +2 budgets).

## [5.1.1] - 2026-09-09 - the A8 numbers, and a budget pair that can actually bracket the crossover

v5.1.0 is green on A8: **319 runs, 313 passed, 0 failed, 6 filtered**, the
ninth exact count prediction running. The two point budgets it left
unbaselined are measured and committed:

| budget | A8 median | against |
|---|---|---|
| `synthesis_points_n60` (clenshaw, 2000 pts) | **0.0220564 s** | the retired per-point path's 2.2829 s - **103x** |
| `synthesis_points_n60_direct` (direct, 200 pts) | 0.0156066 s | - |

### The budgets as shipped could not do what their help claimed

`ClenshawFrom`'s help says `perf_baseline.csv` "budgets both paths so the
real crossover can replace it". It did not. v5.1.0 budgeted clenshaw at
2000 points and direct at 200 - two different workloads, so neither
measures the other and no crossover can be read off them. A crossover
needs both paths at the SAME point count.

`synthesis_points_n60_clenshaw` fixes it: the same arm, the same `rng`,
the same 200 points as `synthesis_points_n60_direct`, differing only in
`Method`. The pair brackets the crossover; the 2000-point case keeps
guarding the large-scattered regime.

**So `ClenshawFrom = 150` is still the numpy number.** It cannot be
replaced until that pair has run. What the A8 figures already hint at is
that MATLAB's crossover is HIGHER than numpy's - direct at 200 points
(0.0156 s) is faster than clenshaw at 2000 (0.0221 s), and clenshaw is
not flat enough in P for that to be dismissed - but hinting is not
measuring, and the number stays until the matched pair says otherwise.

### The gate found a false finding in itself

Adding the matched pair used `case {'a', 'b'}` - one MATLAB arm serving
two labels. `perf_baseline_audit`'s ARMS rule read only `case 'x'`, so it
reported both budgets as having no arm: a FALSE finding about correct
code, and precisely A2's shape (`nv_casing_audit` was blind to
`inputParser` and so reported nothing about six functions). The rule now
parses cell-array labels, with two self-tests - one that the multi-label
form is accepted, one that an undeclared label inside a cell list still
fires, so the fix cannot have made the rule permissive. 26 self-tests.

### Corrected

`CLAUDE.md` gave clenshaw's speedup as 68-310x. That was the range over
the two configurations quoted; the third (nmax 120, 2000 points, which
finished after the release) is **356x**, and direct there is 59.2x,
bitwise. The range is now 68-356x and names all three configurations.

Test count: 308 methods / **320 runs**.

## [5.1.0] - 2026-09-09 - two summations for synthesisPoints, faster one by default

WP2 step 2, row B2. `shLowLevel.synthesisPoints` gains `Method`,
`ClenshawFrom` and `MaxMemGB`. Nothing existing changes its answer: the
default path at the point counts the old tests use is BITWISE identical.

### What was wrong

`synthesisPoints` aggregated per point, and per point it built the FULL
`(nmax+1)x(nmax+1)` Legendre matrix - calling `legendreALF` with a SCALAR
latitude, though it accepts a vector - then formed three more full
matrices before reducing. Four allocations and four passes over `nmax^2`
per point. v5.0.3 measured the cost: 2.28 s for 2000 points at nmax 60,
1.14 ms per point, 36.65 s of a 4:51 CI job.

### Two paths, and the faster one is the default

| `Method` | what it does | cost in the point count |
|---|---|---|
| `"direct"` | builds `Pbar`, contracts per point; the recursion now runs once per CHUNK of points instead of once per point | linear |
| `"clenshaw"` | reorders the sum by ORDER and evaluates each order's degree sum by Clenshaw summation; `Pbar` is never formed | nearly flat |
| `"auto"` (default) | `"clenshaw"` at or above `ClenshawFrom` points, `"direct"` below | - |

Measured in the committed oracle `tools/dev/validate_points_clenshaw.py`
(numpy, same recursion coefficients as `legendreALF.m`), against the
per-point code it replaces:

```
nmax=60  P=2000    direct  52x faster    clenshaw 310x faster
nmax=60  P=200     direct  61x           clenshaw  68x
```

and the crossover between the two shipped paths:

```
             P:    10     50    100    200    400
nmax=60      direct wins  ---------|  clenshaw wins
nmax=120     direct wins  ---------|  clenshaw wins
```

The crossover sits between 100 and 200 points at BOTH degrees - it barely
moves with `nmax`, which is what makes one scalar `ClenshawFrom` (150)
defensible instead of a rule in `nmax`. **That number is measured in
numpy, not on MATLAB**, and the help says so; `tests/perf_baseline.csv`
now budgets both paths so A8 can replace it.

### `"direct"` is bitwise, `"clenshaw"` cannot be

Batching only moves the `legendreALF` call out of the loop, and the
recursion is elementwise in latitude, so the chunk size cannot change a
bit - pinned by `testSynthesisPointsChunkingIsBitwise`, which drives
`MaxMemGB` to one point per chunk and to all points at once and compares
with `isequal`. That is why the pinned reference values in
`testSynthesisPoints` still hold unchanged.

Clenshaw sums the same terms in a different order, so **bitwise agreement
is arithmetically impossible** and no test asserts it. WP2's "bitwise, or
<= 4 eps" acceptance does not apply to it, and pretending otherwise would
have meant writing an assertion that cannot hold. What is asserted
instead: agreement with `"direct"` to 5e-14 relative (about 2x the worst
case the oracle measures), and - in the oracle - that neither path
dominates the other against a 60-digit `mpmath` reference:

```
lat      direct   clenshaw
 89.5   12.9 eps   89.0 eps
 12.3   52.7 eps   59.5 eps
 62.0    4.4 eps    0.5 eps
```

Both sit within tens of eps, which is what a sum of `nmax^2/2` terms with
cancellation costs. Clenshaw is better at three of six points and worse
at the near-pole one.

### Budgets

`synthesis_points_n60` now forces `"clenshaw"` at 2000 points, and its old
2.2829 s baseline is RETIRED rather than kept: it measured the path that
no longer runs, so it would have passed vacuously. A new
`synthesis_points_n60_direct` budgets `"direct"` at 200 points - a
GNSS-network-sized station list, the regime `"auto"` routes to `"direct"`.
Both sit in `NO_BASELINE` until A8 measures them.

### Not changed, and why

The GRID default was already the faster one: `shSynthesis`'s `"auto"`
picks the FFT path for any uniform full-circle longitude vector, and
v5.0.3 measured that at 1.40x the direct path. Nothing to do.
`shSynthesisDeformation` does NOT share the pathology - it calls
`legendreALFDeriv` once with the whole latitude vector already.

Test count: 308 methods / **319 runs** (305/315 + 3 tests + 1 budget).

## [5.0.3] - 2026-09-09 - WP2 step 1: the budgets go live

v5.0.2 built the harness and measured nothing; A8 has now measured it.
The ten `PERFBASE` lines from the `runAllTests (self-hosted)` run at
`f6d5529` are committed as `tests/perf_baseline.csv` rows and
`NO_BASELINE` is **empty**, so every budget asserts instead of filtering.

| benchmark | median (s) | min (s) |
|---|---|---|
| `synthesis_points_n60` | 2.2829 | 2.26137 |
| `legendre_n720` | 0.284863 | 0.281566 |
| `legendre_n360` | 0.0883628 | 0.0873293 |
| `analysis_rings_n60` | 0.069954 | 0.0687578 |
| `leakage_1iter_n24` | 0.0231963 | 0.0222312 |
| `legendre_n96` | 0.012063 | 0.01194 |
| `synthesis_direct_n60` | 0.0042843 | 0.0039347 |
| `synthesis_fft_n60` | 0.0030666 | 0.0029098 |
| `apply_ddk_n96` | 0.0018487 | 0.0016592 |
| `kalman_step_p40` | 0.0016711 | 0.0016445 |

A8, R2026a, 15 repeats each, median of the samples.

### A9 is only PARTLY closed, and the factor is why

The budgets now guard something, which they did not yesterday. But 3x
catches a workload that blows up - a lost fast path, an accidental
O(n^2) - and it does **not** catch the 1.3x creep A9 actually names. The
finding is downgraded, not closed, and the comment on `BudgetFactor`
says so in the file rather than only here.

Tightening it needs a statistic this release cannot supply. The run
measured the WITHIN-run spread: median/min <= 1.043 over 15 repeats for
every workload above 20 ms, 1.114 for `apply_ddk_n96` at 1.8 ms where
the timer dominates. A budget needs the BETWEEN-run spread, and one run
cannot measure it. Several runs of logged medians can, and then the
factor is a decision with evidence behind it.

### Two things the first measurement contradicted

**`synthesisPoints` is the hot spot, by a wide margin.** 2.28 s against
1.7-88 ms for everything else, and 36.65 s of the job's 4:51 - because
it calls `legendreALF` once PER POINT (1.14 ms per point at n60). That
is B2's premise, now measured rather than inferred, and it is the
strongest candidate for WP2 step 2.

**The FFT path is 1.40x, not "5-20x".** `benchSynthesisFFTvsDirect`
carried the claim "typical gain: 5-20x at nmax=60, 1 deg" - exactly the
configuration measured here, which came out 4.28 ms direct against
3.07 ms fft with the cache primed identically. The old figure was never
measured against the direct path in the same cache state, which is the
only comparison that isolates the FFT. The comment now carries the
measured number and its provenance.

### Verification

`runAllTests (self-hosted)` at `f6d5529`: **315 runs, 301 passed, 0
failed, 14 filtered** - the count prediction matched EXACTLY for the
seventh release running, per class as well as in total (Contract 74,
Correctness 159, Performance 22, Robustness 53, Science 7). Counts
parsed from the 315-row results table, not a log tail. The 14 filtered
were the 4 real-data fixtures plus the 10 budgets, which is what this
release removes: the next run should filter 4.

## [5.0.2] - 2026-09-09 - WP2 step 1: speed becomes measurable

A9 recorded that the toolbox has no speed budget, so a 1.3x regression in
`legendreALF`, `shSynthesis`, `shAnalysisGrid`, `applyDDK`,
`leakageCorrect` or the Kalman step ships unnoticed. WP2 says: make speed
measurable first, and build only what the measurement justifies. This is
the measuring half. **No numerical behaviour changes and no public call
changes** - the release is a PATCH.

### Ten budgets, one harness

`testPerformance` gains `testSpeedBudget`, a parameterised method with one
run per workload:

| benchmark | what it bounds |
|---|---|
| `legendre_n96` / `_n360` / `_n720` | the Holmes-Featherstone recursion at 181 / 91 / 31 rings |
| `synthesis_direct_n60` | the reduction only - the Legendre cache is primed first |
| `synthesis_fft_n60` | the FFT-along-longitude path |
| `synthesis_points_n60` | 2000 scattered points |
| `analysis_rings_n60` | exact per-order ring analysis |
| `apply_ddk_n96` | order-block filter application |
| `leakage_1iter_n24` | one `leakageCorrect` step |
| `kalman_step_p40` | a 12-epoch VAR(1) filter chain |

Each is timed 15 times after one untimed warm-up, and the MEDIAN is
compared against `BudgetFactor` (3) times the baseline for this machine
in the new, committed `tests/perf_baseline.csv`.

### A budget cannot be asserted before it has been measured

So it is not. A machine with no baseline row FILTERS the budget rather
than failing it, and prints a `PERFBASE,...` line that is already a
`perf_baseline.csv` row. That is how a machine is adopted: run once, paste
the lines, and the budgets go live on the next run. All ten sit in the
gate's `NO_BASELINE` backlog today, which is honest debt - a filtered
budget guards nothing.

Baselines are per machine rather than ratios against a calibration
workload. A ratio is machine-independent only when the calibration scales
like the workload, and no one calibration tracks both a BLAS-bound
reduction and a memory-bound recursion.

The factor 3 is WP2's specification, not a measured spread - there was no
baseline to measure a spread against, which is precisely what A9 records.
Every run logs the median AND the min, so the choice can be replaced with
the observed spread rather than inherited.

### The bookkeeping is gated

`tools/dev/perf_baseline_audit.py` (new, in `ci.yml`) checks that the CSV,
the `budgetCase` parameter and the `workload()` switch agree: row shape and
uniqueness, no orphan baselines, field names equal their values, **every
declared case has a case arm**, and the backlog holds neither a stale entry
nor a case that already has a baseline. The arm rule is the one that earns
its place - a case without an arm passes every other static check here and
then fails on the runner with `unknownCase`. 24 self-tests, every rule
fault-injected in both directions; the backlog rule is asserted with a
TEMPORARY entry, per A14.

### Fixed: `count_tests.py` counted a char-valued parameter twice

Adding `budgetCase` made the counter say 19 where the runner runs 10. Its
rule was "count every quoted word followed by a comma", which is right only
while the parameter's VALUES are not themselves quoted. It now counts
struct FIELDS through `help_audit.struct_field_names` - the one authority
in this repository for that question - instead of a second, weaker parser
of the same fact. That is A17's lesson: the failure would otherwise have
surfaced as a red `--executed` check on the runner, a full CI round later.

### Files

- `tests/testPerformance.m` - `testSpeedBudget`, `workload`, the two
  fixtures, `machineId`, `baselineFor`, `appendPerfLog`
- `tests/perf_baseline.csv` - new, committed (the machine-local
  `perf_log.csv` stays git-ignored)
- `tools/dev/perf_baseline_audit.py`,
  `tools/tests/test_perf_baseline_audit.py` - new
- `tools/dev/count_tests.py`, `tools/tests/test_count_tests.py` - the
  cardinality fix and its regression tests
- `.github/workflows/ci.yml` - the new gate step

Test count: 305 methods / **315 runs** (305 + `testSpeedBudget` x 10).

## [5.0.1] - 2026-09-09 - WP6 stage 3: 24 duplicate pages retired

The hand-written page per package function existed because
`doc_sync_audit`'s COVERAGE check demanded a NARRATIVE mention of every
entity, and before WP6 there was nowhere else to put one. There is now:
`html/ref/` carries a generated page per entity. 24 of the 50
hand-written pages were restating theirs.

### Chosen by measurement, not by file name

A17 left a warning: a narrative page can be the only mention of an
entity, so deleting by name drops entities out of COVERAGE silently. So
the set was computed - retire a page only if every entity stays covered
afterwards. That is true of **30**; the other 6 are the last narrative
mention of 11 entities (`fetchITSG.html` for `listITSG`,
`shCoefficients.html` for six of its own methods, ...) and stay.

Of the 30, six read as narrative rather than reference and were kept by
the WP's own rule ("keep narrative pages (chains, theory)"):
`standardChain` is a chain, `shSeries` a class overview, and
`legendreALF`, `seaLevelFingerprint`, `eofAnalysis` and `slepianBasis`
carry theory. **24 were retired.**

COVERAGE therefore keeps its current meaning untouched - the question of
what it should become does not arise, because nothing it guarantees was
given up.

### Retired, not deleted

Every inbound link and every `helptoc.xml` target was REPOINTED at
`html/ref/<entity>.html` before the files were removed, so nothing a
reader could reach became unreachable. Four category headers pointed at
a page in their own group that is now gone
(`Reading and writing` -> `readSINEX`, `Filtering` -> `tvANS`,
`Spectra and diagnostics` -> `comparison`,
`Regional and geophysical analysis` -> `leakage`).

Two link rewrites nearly escaped: the See-also lines of `shSynthesis` and
`legendreALF` use `href='...'` with single quotes, and the first pass
only matched double ones. Checking both quotings found them.

`removeGIA.html` was the one page whose short name matched two entities
(`shSeries.removeGIA` and `shClimatology.removeGIA`) - a `setdefault`
picked one by accident. Reading the page settled it: it documents both
routes with `ts.removeGIA(gia)` first, so it points at
`ref/shSeries_removeGIA.html` by decision now rather than by luck.

50 hand-written pages -> 26. No entity lost coverage; the test count is
unchanged.

## [5.0.0] - 2026-09-09 - Every class identifier names its method (A21b)

**BREAKING.** The 29 two-part identifiers the three classes raised are
now three-part. A caller could not tell which of the 35 methods raised
`shSeries:badInput`; now they can.

### BREAKING - what changes for a caller

Any `catch`, `verifyError` or `warning('off', ...)` naming one of these
must be updated. **One old identifier maps to several new ones** - that
is the point of the change, and it is why a repo-wide replace would have
been wrong (the A15 lesson, applied per raise site rather than per file):

| was | now |
|---|---|
| `shClimatology:badIndex` | `shClimatology:periodic:badIndex` |
| `shClimatology:badInput` | `shClimatology:amplitudeMap:badInput`<br>`shClimatology:fromCoef:badInput` |
| `shCoefficients:badIndex` | `shCoefficients:addDegree1:badIndex`<br>`shCoefficients:setCoefficient:badIndex`<br>`shCoefficients:vec:badIndex` |
| `shCoefficients:badInput` | `shCoefficients:mtimes:badInput`<br>`shCoefficients:operands:badInput`<br>`shCoefficients:shCoefficients:badInput`<br>`shCoefficients:times:badInput` |
| `shCoefficients:badTruncation` | `shCoefficients:truncate:badTruncation` |
| `shCoefficients:constantsMismatch` | `shCoefficients:operands:constantsMismatch` |
| `shCoefficients:epochMismatch` | `shCoefficients:operands:epochMismatch` |
| `shCoefficients:epochNotInTable` | `shCoefficients:addDegree1:epochNotInTable`<br>`shCoefficients:applyTN14:epochNotInTable` |
| `shCoefficients:noC30` | `shCoefficients:applyTN14:noC30` |
| `shCoefficients:noEpoch` | `shCoefficients:addDegree1:noEpoch`<br>`shCoefficients:applyTN14:noEpoch` |
| `shCoefficients:noSigmas` | `shCoefficients:crossover:noSigmas` |
| `shCoefficients:sizeMismatch` | `shCoefficients:operands:sizeMismatch` |
| `shSeries:ambiguousRange` | `shSeries:select:ambiguousRange` |
| `shSeries:badBasis` | `shSeries:basinAverage:badBasis` |
| `shSeries:badIndex` | `shSeries:at:badIndex` |
| `shSeries:badInput` | `shSeries:minus:badInput`<br>`shSeries:select:badInput`<br>`shSeries:shSeries:badInput` |
| `shSeries:badRange` | `shSeries:range:badRange` |
| `shSeries:badTruncation` | `shSeries:truncate:badTruncation` |
| `shSeries:constantsMismatch` | `shSeries:shSeries:constantsMismatch` |
| `shSeries:emptyRange` | `shSeries:mean:emptyRange` |
| `shSeries:epochMismatch` | `shSeries:minus:epochMismatch`<br>`shSeries:restore:epochMismatch` |
| `shSeries:missingOp` | `shSeries:basinAverage:missingOp` |
| `shSeries:nanInSeries` | `shSeries:stack:nanInSeries` |
| `shSeries:noBreaks` | `shSeries:trendBreaks:noBreaks` |
| `shSeries:noEpoch` | `shSeries:climatology:noEpoch`<br>`shSeries:filter:noEpoch`<br>`shSeries:mean:noEpoch` |
| `shSeries:noFiles` | `shSeries:fromFolder:noFiles`<br>`shSeries:read:noFiles` |
| `shSeries:sizeMismatch` | `shSeries:minus:sizeMismatch`<br>`shSeries:restore:sizeMismatch`<br>`shSeries:shSeries:sizeMismatch` |
| `shSeries:sparseWindow` | `shSeries:mean:sparseWindow` |
| `shSeries:tooFewEpochs` | `shSeries:climatology:tooFewEpochs`<br>`shSeries:mean:tooFewEpochs` |

Three identifiers were already three-part and are unchanged:
`shSeries:removeAlias:tooShort`, `shSeries:toGrid:empty`,
`shSeries:toGrid:tooLarge`.

### The middle segment: a method, or a named shared check

Normally it is the raising **public method**, the constructor included
(`shCoefficients:shCoefficients:badInput`) so the rule has no exception
to remember.

The four private helpers are the deliberate exception. `checkPair` and
`checkEpochs` guard the operand pair for the binary operators;
`assertClean` guards the stacks for six methods; `rangeToYears` parses a
`Range=`. Naming *them* in the identifier would make renaming a private
function a breaking change, so they carry a stable CONCEPT segment
instead - `operands`, `stack`, `range` - and the help says so rather
than naming the helper.

The distinction that matters survives it: `plus` reaches
`shCoefficients:operands:epochMismatch`, `minus` does not, because
`minus` calls only `checkPair`. A test pins both halves.

### The gate now proves the middle segment

Three-part alone would be a spelling convention. `error_id_audit.py`
checks that the middle segment names either a method of that class or one
of the three declared shared checks, so `shSeries:att:badIndex` fails.
`TWO_PART_OK` is drained to empty and, per A14, its self-test asserts the
MECHANISM with a temporary entry rather than looping over a set that can
no longer fail.

### Verification

47 raise sites rewritten, scoped to the function each sits in; 58 source
lines and 58 help rows. 47 test pins were remapped **by line**, each to
the method the call under test actually reaches - `ts.mean(Range=...)`
raising a bad range goes to `shSeries:range:badRange` (the shared parser)
while the empty-window case goes to `shSeries:mean:emptyRange`. Three
`html/` references and one line of `make_guide.py` followed.

No numerical behaviour changed; no signature changed; the test count is
unchanged at 304 methods / 305 runs.

**One pin was wrong and CI caught it** (`testGravisChainsContract`, first
run of PR #99). The two chain pins were mapped to
`shSeries:fromFolder:noFiles` by tracing the call graph -
`twsChain` -> `gravisL2B` -> `fromFolder` - but `fromFolder` asserts
`isfolder` and then DELEGATES to `shSeries.read`: the temp folder EXISTS,
so that guard passes and the empty folder is caught by `read`'s pattern
check. Corrected to `shSeries:read:noFiles`. Which guard fires depends on
the input, not only on which function is called.

The other 45 pins were then re-verified against the guard ORDER of every
method they exercise. `noFiles` is the only reason raised by two
functions that a test reaches through a delegation, so this was the one
instance of the shape rather than the first of several.

**A second pin was wrong too, and the enumeration is why.** The grep that
listed the pins to rewrite used `[A-Za-z]*` for the reason segment, and
`shCoefficients:noC30` **has digits in it** - so it was never listed, was
never rewritten, and `testTN14IDs` went red on the next run. The
verification grep repeated the same character class and repeated the same
blind spot.

### Added - `error_id_audit.py` PINS: tests may only name real identifiers

Nothing read `tests/` before. The rule collects every identifier the
toolbox can raise - including the prefixes handed to
`+shLowLevel/private/normalizeMonthList`, and the few identifiers test
helpers raise themselves - and reports any pin outside that set. 184 pins
checked.

Its reach is stated in its own docstring because it is narrower than it
sounds: it catches a pin naming an identifier that exists NOWHERE (the
`noC30` case), and **not** a pin naming a real identifier the call under
test cannot reach (the `fromFolder`/`read` case), which needs per-call
guard analysis. One of the two red rounds is preventable here; the other
is not.

The first version reported three findings, all false - `rmIfFolder`
*raises* its identifier rather than pinning it, and two are built by a
private helper from a prefix its callers pass. Narrowed rather than
"fixing" the tests. Then fault injection found a worse bug: harvesting
prefix literals from `tests/` as well let the bad pin be read as its own
prefix, so the rule went quiet on the very defect it was written for.
Prefix literals now come from the toolbox only, and a prefix covers only
what sits below it (`shSeries:read` does not validate `shSeries:readFoo`).
Six self-tests, one of which pins the stated limit.

## [4.0.3] - 2026-09-09 - The class surface joins the identifier gate (A21a)

A21's documentation half. The three class files raised **32** error
identifiers with no `Error identifiers` section anywhere; 31 public
methods now carry one, and `error_id_audit.py` reads them. The rename
half (A21b) stays open and is now a measured, shrinking backlog rather
than a paragraph.

### Added - per-method `Error identifiers` blocks in the three classes

A class needed a different instrument, not a wider loop. Identifiers
belong to METHODS, and a user catching one calls a PUBLIC method - but
several are raised by PRIVATE helpers (`shCoefficients.checkPair`,
`checkEpochs`, `shSeries.assertClean`, `rangeToYears`), where `help`
cannot reach them. So the rule follows REACHABILITY, one hop: a public
method documents what it raises itself plus what the private helpers it
calls raise. `shSeries.filter` therefore documents `shSeries:nanInSeries`
even though `assertClean` is what raises it.

One hop is **checked, not assumed**: if a private helper ever calls
another private helper the gate says the rule has become too shallow,
rather than quietly under-reporting.

The map is derived from the source, and it caught a real distinction that
prose would have blurred: `shCoefficients.plus` calls `checkEpochs`,
`minus` does **not** - a difference between two months has no single
epoch, so `minus` sets `epoch = NaN` instead of refusing. Both help
blocks now say so, and a new contract test pins the half that was
untested (`plus` raising `shCoefficients:epochMismatch` was pinned;
`minus` *not* raising it was not, so a stray `checkEpochs` call in
`minus` would have passed every test).

### Added - A21b: the two-part identifiers are a named backlog

29 of the 32 are two-part (`shSeries:badInput`), so a caller cannot tell
which of the 35 methods raised; only three
(`shSeries:removeAlias:tooShort`, `shSeries:toGrid:empty`,
`shSeries:toGrid:tooLarge`) name their method. Making the rest
three-part is MAJOR - `testContract` pins the current names - so they sit
in `TWO_PART_OK`, which may only shrink and whose size the gate prints
every run. A two-part identifier **not** in that set is a new defect and
fails the gate.

### Fixed - one constant was answering two different questions

`CLASS_FILES` was both the list of files the CLASS pass reads and the
skip-list `surface()` uses to keep class files out of the root-function
pass. A self-test that emptied it to focus on the package therefore
re-admitted `shSeries.m` as a ROOT function owning
`shAnalysis:shSeries:*`, and the suite went red for a reason that had
nothing to do with what it was testing. The skip-list is now its own
frozen constant. This is A17's shape again: when one name answers two
questions, the answers drift apart silently.

A missing class file is now a finding rather than a traceback.

### Verification

Nine new self-tests fault-inject every class rule in both directions - a
private helper's identifier left undocumented, a documented identifier
the method cannot reach, a missing section, a foreign identifier, a
two-part identifier outside the backlog, and the second-hop depth guard.
30 tests in `test_error_id_audit.py`, all green.

## [4.0.2] - 2026-09-09 - Every raised identifier is documented

A20 closed. The 61 package files that raised error identifiers without
an `Error identifiers` help block now carry one - **208 identifiers**,
each description written against the raise site and its guard, not
against the message string. The backlog in `tools/error_id_audit.py` is
drained to empty and the DOCUMENTED rule holds with no exemption.

### Added - `Error identifiers` blocks in 61 `+shLowLevel` files

The count in `CLAUDE.md` said 165. It was 208; nobody had measured it.
Every block was checked against the code before it was written: the
writer refused any file whose documented set was not exactly the set the
file raises, so a description can be wrong in its wording but not in its
name.

### Added - the root functions, and the identifiers no scan could see

`demo_shAnalysis` and `setup_shAnalysis` gained blocks too, and the gate
now reads them. `setup_shAnalysis` turned out to raise five identifiers
**no static scan of the file can find**:

    warning("shAnalysis:setup:no" + locs(li, 1), ...)

built from the option name. Read as a literal it invents
`shAnalysis:setup:no`, which nothing raises - and that is precisely what
the extended gate reported first. A concatenated literal is now treated
as a PREFIX: the help must document at least one identifier under it,
because the gate cannot enumerate them. All five (`noSeriesFolder`,
`noMasconFile`, `noGravisFolder`, `noDDKFolder`, `noTestDataFolder`) are
named in the help.

### Changed - `demo:*` identifiers get the toolbox namespace

`demo:casesFailed` and `demo:unknownCase` had no namespace at all. They
are now `shAnalysis:demo:casesFailed` and `shAnalysis:demo:unknownCase`,
consistent with `shAnalysis:setup:*`. This is a PATCH, not a break:
neither was documented anywhere (`grep` over help, `html/`, the guide
and the changelog found only the raise site), and the toolbox's rule is
that an undocumented identifier is not part of the contract - the same
reasoning that made `shSynthesisDeformation`'s rename a PATCH in
v3.33.1. The two `testContract` pins were updated with them.

### Changed - the backlog self-test no longer goes vacuous when drained

`test_backlog_only_names_files_without_a_section` iterated over
`UNDOCUMENTED`; emptying it would have left an assertion that cannot
fail. That is exactly how A14's `test_legacy_name_tolerated` sat broken
for a release. The mechanism is now asserted with a TEMPORARY entry, and
two more tests fault-inject the no-section rule on a synthetic tree -
one that must fire, one that must pass once the section is added.

### Fixed - `tvANSFilter`'s stranded `Options` section

Writing the blocks turned up a help block whose `Options` section sat
BELOW a `Claude (...)` credit line, separated from the other sections.
The credit line is reunited with the provenance footer, so `Options`
now sits with `Inputs` and `Outputs` where a reader looks for it.

### Known - A21: the three class files are outside every gate

Measured, not estimated: `shCoefficients`, `shSeries` and
`shClimatology` raise **32 identifiers** between them and carry **no**
`Error identifiers` section. 29 of the 32 are two-part
(`shSeries:badInput`), so a caller cannot tell which of the 35 methods
raised. The gate does not read them, and says so in its own output
rather than implying a reach it does not have: a class needs a
per-method owner rule, which is a different instrument, not a wider
loop. Recorded as A21 in `CLAUDE.md`.

## [4.0.1] - 2026-09-09 - The option-values gate, and a correction to the record

A19 closed, and one decision in `CLAUDE.md` corrected because it was
wrong in a way that blocked work.

### Added - `tools/dev/option_values_audit.py` (A19)

`opApply` documented `mode` values (`'apply' | 'applyT'`) that its
arguments block rejected (`'forward' | 'transp'`). v3.34.1 fixed the row
but left the general check unbuilt: the obvious implementation - grep
help lines for quoted words near an option name - produced 25 hits of
which 24 were false.

The gate reads `api_data.py` instead, where each option already carries
its own `allowed` set and its own help row, so the scoping problem
disappears. The rule is deliberately narrow: only a row's LEADING
ALTERNATIVES RUN - a pipe-separated list of quoted values, the house way
of writing the choices - is compared against `mustBeMember`. A row
without one documents prose and is not checked. 42 of the 61
value-restricted options carry such a run.

Verified against the historical defect rather than asserted: fed
`opApply`'s pre-v3.34.1 row the gate fires; fed the fixed row it is
silent; and it stays silent on the three shapes that made the naive
version lie - another option's value quoted in prose
(`SignalMode='isotropic'` inside `Blocks`' row), a parenthetical inside
the run (`'auto' (default) | 'on'`), and a numeric member list
(`[60, 96]`).

### Fixed - CLAUDE.md said CI could not serve as an oracle. It can.

The 2026-09-08 tier decision recorded that WP3/WP4/WP5 could not
proceed because "the Python oracle can be written but nothing can be
checked against it". That is false, and it blocked four packages for a
day. The oracle is a Python script that runs in any sandbox; the
comparison is a MATLAB test that runs on the self-hosted runner through
CI. Neither half needs a local interpreter - which is exactly the
mechanism §2 has always described. WP3, WP5 and WP7 wait on approval,
not on a bridge. Only WP2's two-machine speed calibration genuinely
needs the acceptance machine.

### Changed - §3.4's invariant is now literally true

It claimed the gate list "must equal what `ci.yml` runs" while omitting
`count_tests.py` and including four local-only tools. It now says
CONTAIN, names the four (`mlint_lite`, `check_api`, `api_audit`,
`attribution_sweep`) as having no CI step by design, and lists
`count_tests`.

All four releases (3.33.1, 3.34.0, 3.34.1, 4.0.0) are merged; the
verification board's Merged column is no longer pending.

## [4.0.0] - 2026-09-09 - Every identifier owned, every option in house casing

WP1. The last six v1-era functions leave `inputParser`, and every error
identifier is owned by the function that raises it. Approved as a hard
break with no deprecation shim.

### BREAKING - what actually changes for a caller

Read this list literally: it is shorter than the diff suggests, and the
reason is measured rather than assumed.

**Error identifiers.** Seventeen raise sites used an identifier
belonging to another function. Any `catch`/`verifyError` on these must
be updated:

| was | now |
|---|---|
| `shSynthesis:badInput` (in shSynthesis) | `shLowLevel:shSynthesis:badInput` |
| `shSynthesis:badP`, `:badMethod` | `shLowLevel:shSynthesis:*` |
| `shSynthesis:missingLoveNumbers`, `:badQuantity`, `:heightInvalid` | `shLowLevel:kernelFactors:*` |
| `shSynthesis:badInput` (in shSynthesisGradient) | `shLowLevel:shSynthesisGradient:badInput` |
| `shSynthesis:missingLoveNumbers` (in seaLevelFingerprint) | `shLowLevel:seaLevelFingerprint:missingLoveNumbers` |
| `shReadGFC:*` (4), `shEvalGFCT:*` (3) | `shLowLevel:<fn>:*` |
| `shSpectralCrossover:missingField` | `shLowLevel:shSpectralCrossover:missingField` |
| `shAnalysis:geoMapRequired` | `shLowLevel:requireGeoMap:geoMapRequired` |
| `shCoefficients:toGrid:fullFieldAsMass` | `shLowLevel:gridHandover:fullFieldAsMass` |
| `shLowLevel:writeAnimation:badExtension`, `:mp4Unsupported` | `shLowLevel:writeFrames:*` |

Two of those were wrong in a way worth naming. `gridHandover` is called
by BOTH `shCoefficients.toGrid` and `shSeries.toGrid`, so the old
warning name misattributed it for every series user. `writeFrames`
raised `shLowLevel:writeAnimation:badExtension` next to its own
`shLowLevel:writeFrames:badSize` - inconsistent inside one function.

**One option rename.** `n0` -> `Nmin` on `shDegreeRMS`, and `N0` ->
`Nmin` on `shOrderRMS`, `shCoefficients.degreeRMS` and
`shCoefficients.crossover`. Three spellings for "lowest degree
included" are now one.

**The other option renames break nothing.** `quantity` -> `Quantity`,
`nmin`/`nmax` -> `Nmin`/`Nmax`, `method` -> `Method`, `minOrder` ->
`MinOrder`, `sigmaC` -> `SigmaC`, `ax` -> `Ax` and the rest are
case-only, and MATLAB matches Name-Value names case-insensitively -
measured against R2026a and documented in `nv_casing_audit.py`. Old
call sites keep working; a contract test pins that the old spelling
returns the identical numbers, not merely that it runs.

### Fixed - the gate that could not see the problem

`nv_casing_audit.py` reads ARGUMENTS BLOCKS, so for these six functions
it had nothing to look at: they parsed with `inputParser`, which is
itself case-insensitive, and lowercase names survived v3.33.0's sweep
unnoticed. It now rejects the construct outright, with the line number
read from the real file.

`plotSHSpectrum` was the one non-mechanical conversion: it used
`p.UsingDefaults` to let a legacy `field` option override `Quantity`,
and an arguments block has no equivalent. `Field` keeps its behaviour
through an empty-string sentinel, documented as such.

### Added - `tools/error_id_audit.py`

Three rules, each fault-injected: ownership (no backlog - the sweep made
it true everywhere), raised implies documented, documented implies
raised. 61 files predate the "Error identifiers" convention and sit in a
named backlog the gate reports every run and that only shrinks.

It found three gaps in files this release never touched: `readSHM`
documented 3 of the 5 identifiers it raises, `hydroExtremeIndex` 2 of 3.

Its first version reported five ownership violations of which four were
false - `tvANSFilter` COMPARES against another function's identifier in
a catch, `fetchITSG*` pass their own name as a prefix to a helper. It
now matches only the identifier argument of error/assert/warning, and
both shapes are pinned in its self-test.

### Fixed - the arguments block that was not first (found by CI)

`plotSHSpectrum` normalises a single spectrum into a cell before doing
anything else. WP1 put its `arguments` block where `inputParser` had
been, which is BELOW that guard - and MATLAB requires the block to be
the first statement. The function no longer parsed, so every call to it
raised, and five tests went red on a green `mlint_lite`.

`mlint_lite.py` gains **R6**: an arguments block must be the first
executable statement of its function. It fires on the exact file CI
rejected, stays silent when the same guard sits below the block, and is
pinned by `tools/tests/test_mlint_lite.py` - the first self-test that
tool has had.

### Unchanged - the numerics

No numerical line moved. Each conversion replaced the parsing preamble
and kept the local variable names, so the body diffs to nothing: for
`shGaussianWeights` and `shDestripe` the body is byte-identical from the
first computed line onward, and for the rest the only body change is the
option access itself. 301 -> 304 tests.

## [3.34.1] - 2026-09-08 - A public function nothing could see, and coverage by name

Two instruments were measuring less than their silence suggested. No
numerical behaviour changes; one help block corrected.

### Fixed - a public function was invisible to the API extractor (A17)

`gridHandover` continues its signature across two lines with `...`.
`api_extract.py` matched the signature on a single raw line, so the file
parsed to nothing and the entity never reached `api_data.py`. It
therefore had no reference page - while `apiReference.html` told the
reader the handover bundle was "as built by shLowLevel.gridHandover,
which documents every field", linking nowhere.

`refpages_audit.py`'s COVER check compares the generated pages against
`api_data.py`, so it reported zero findings: the gate's reach was
defined by the bug it should have caught.

Four parsers of "what is a public entity" live in this repository. Two
were blind the same way - `api_extract.parse_function_file` and
`doc_sync_audit.parse_one` - and they agreed with each other. That is
why the new guard checks the FILESYSTEM, not a second parser's opinion:
MATLAB requires a file to define the function it is named after, so
every `+shLowLevel/X.m` owes exactly one entity `shLowLevel.X`.

- both parsers join `...` continuations and read the help block after
  the LAST continuation line. Both skip comment lines inside a
  continuation, as MATLAB does - joining one let a `(base MATLAB only)`
  in a help line supply the closing paren and parse to nonsense. Found
  while fault-injecting, not by review.
- `api_extract.py` refuses to write `api_data.py` when any public file
  produces no entity.
- `doc_sync_audit.py` gains a SURFACE check, fault-injected both ways.
- `tools/tests/test_api_extract.py`: 5 of its 7 tests fail against the
  pre-fix extractor; the 2 that pass cover shapes never broken.

122 package entities (was 121), 200 reference pages (was 199).

### Fixed - `opApply` documented option values it rejects

Its Inputs row offered `'apply' | 'applyT'`; the arguments block accepts
only `'forward' | 'transp'`, which the same help block's syntax lines
had right. A caller following the row got a validation error. Found
while writing the test that now pins both modes.

### Added - `tools/dev/name_coverage.py`, and the 32 tests that satisfy it (A10)

The audit found thirteen package functions no test file mentioned, by
hand. Nothing measured it, so the set could only grow - and it was
larger than recorded: **22 public class methods** were unnamed too
(A18), among them every operator (`plus`, `minus`, `uminus`, `mtimes`,
`times`) and `disp` on all three classes.

The gate strips comments first, so a name in a `% see also` line does
not count. Its claim is deliberately narrow and it says so in its own
output: naming is not exercise. Operators get no exemption - they are
callable by name, and a test that checks `plus(a, b)` against `a + b`
is stronger than one that checks either alone.

New tests assert a property each function's own help states:

- `icgemDate2Year` hand-computed epochs across a leap and a non-leap
  year, and the documented `< 1.8e7` pass-through
- `pctile` against the documented order statistic, the median identity,
  clamping, non-finite handling and empty input
- `gridHandover` reads FieldKind off the C00 identity - the same grid is
  labelled full, anomaly, unknown or mixed by C00 alone
- `shDestripe` annihilates a polynomial in degree, passes `m < MinOrder`
  through bitwise, and leaves a subset with too few degrees alone
- `shGaussianFilter` is exactly the weights applied by degree
- `shSpectralCrossover` finds the first crossing and returns NaN for none
- `vceRescale` is quadratic in the residuals and inverse in the
  covariance - powers of two, so the identities are bitwise
- `opApply` is the true adjoint of its forward operator, dense and
  block-diagonal
- `buildSignalCov` is scale-equivariant
- `plotBasinSeries`, `plotCovariance`, `spectrum`, `triangle` return
  graphics handles; `disp` prints the identifying facts
- `shClimatology.fromCoef` honours its documented row layout, one
  distinct constant per row so a swapped mapping is visible

268/269 -> 300/301 tests, and the self-hosted runner executed **exactly
301** - the prediction matched. 296 passed, 4 filtered (the optional
real-data fixtures), 1 failed: `testCompareDelegatesToCompareSolutions`
gave `compareSeries` 8 epochs where it requires >= 12 common ones. That
guard is an `error` a hundred lines into the function, not part of its
`arguments` block, so reading the signature was not enough. Fixed by
giving the fixture two full years.

### Fixed - `demos.xml` carries the version stamp, and nothing said so

The first push of this release failed CI on `make_demos.py --check`:
`demos.xml` is generated from the demo registry AND stamped with the
toolbox version, so bumping to 3.34.1 made it stale on its own. It was
regenerated by neither of CLAUDE.md's two lists, because `make_demos`
appeared in neither - eleven local gates were green while `gates` was
red.

- `doc_sync_audit.py`'s VERSION check now covers `demos.xml` too, so the
  gate that owns version agreement owns all four stamped artifacts
  (`apiReference.html`, `html/ref/*`, `demos.xml`, the guide PDF).
  Fault-injected both ways: a stale stamp and a missing one.
- CLAUDE.md §3.4's gate list is now stated to equal `ci.yml` and names
  `make_demos --check` and `name_coverage`; §3.9 names all four
  generators.

## [3.34.0] - 2026-09-08 - Struct fields, a correct test count, and reference pages

Second half of the documentation-rot work, and the check that closes the
class of defect v3.33.1 fixed by hand. No numerical behaviour changes.

### Added - `help_audit.py` now checks struct output FIELDS, both ways

v3.33.1 fixed eight help blocks that named struct fields the code does not
produce (`tn.t`, `info.condest` for `condEst`, `out.q16/q50/q84`, ...). It
fixed them by reading; nothing stopped the next one. Now:

- **documented => assigned.** Every field a help block lists must be
  assigned somewhere in that function. Runs where the help gives a field
  LIST (the house form: the struct row ends with `fields`, one field per
  deeper-indented line - the spelling already dominant in the tree).
- **assigned => documented.** Every field the function writes on a
  documented struct output must appear in its Outputs section. Needs no
  parsing, so it runs on prose rows too - and it found **55** fields the
  code returns and `help` never named.

`help_audit.py` reports its own reach rather than implying full
coverage, and that reach is now total: **96 documented struct outputs -
79 with a field list verified against the source, 17 naming the function
that builds them, 0 prose.** A mechanical prose-to-list rewrite was
written, inspected and **discarded** because it produced confident
nonsense (`'full-blocks'` split at a field name, a nested struct array's
subfields hoisted to the top level), so all 79 were converted by hand
against the source, with the gate verifying every name as it went.

That conversion found **three more** help blocks naming fields that do
not exist, on top of the eight v3.33.1 fixed by reading - eleven in all:

| Function | Documented | Reality |
|---|---|---|
| `shReadGFC` | `model.tide` | the tide system is `model.header.tide_system`, which is where `shCoefficients.read` gets it |
| `readSINEX` | `snx.header` | no such field |
| `gravisL2B` | `rep.files` | no such field |

**Five defects in the checker itself**, each caught by reading its output
against the source before trusting it, each now with a regression test:

- MATLAB's `'` is transpose after a value, so
  `struct('areaFraction', w' * mask, ...)` desynchronised the scan and
  hid three of `basinKernel`'s four fields. Converting that row first
  would have made a **correct** help block look wrong.
- `struct()` alternates name and value: the `"zeroField"` in
  `struct(..., 'stoppedBy', "zeroField", ...)` is a VALUE, and counting
  it invented a field `leakageCorrect` does not have.
- the field-row grammar demanded two spaces before the type, so
  `epochStart, epochStop (T x 1 double)` broke the parse.
- the list marker was case-sensitive, so a preamble ending `Fields` was
  not seen.
- a classdef's local functions were excluded from a method's source,
  hiding the struct `shSeries.mean` builds in `meanWindowInfo`.

The delegation marker was tightened as well: a bare "from" or "see"
appears in ordinary prose ("removed from the file", "from the ocean-fit
residual") and had silently excused five rows that were in fact
documented here and verifiable. It now requires an explicit reference to
the function that builds the struct.

### Fixed - 55 struct fields the code returns and the help did not name

Found by the new direction. Among them:

- `shIndex`: the help named `nmax` and `Nmin`. The FIELDS are `Lmax` and
  `minDegree` - the help had copied the option spellings - and `pos`, the
  reverse map, was undocumented. `shIndex` is the toolbox's canonical
  vector ordering, so this one was in everybody's way.
- `trendBreaks`: 15 of its 17 fields were described only in the prose
  paragraph, and the Outputs section called them `shCoefficients` when
  they are plain `(n1 x n1)` doubles.
- `tvANSFilter`: `op.layout`, `op.blocks`, `op.sBlocks`, `op.detLeverage`,
  `op.detResVar`, `info.vce`, `info.sigmaNote` - including which of the
  two operator layouts is filled, which a caller must know.
- `httpFetch.transport` was documented as if always present; it exists
  only on the websave-fallback path. The correction says so.
- `shReadGFC.variableTerms` (documented as two words, "variable terms"),
  `header`, `modelname`; `shOrderRMS`'s `err*` glob spelled out;
  `eofAnalysis`, `eofSeparate`, `fetchDDK`, `fetchGAX`, `fetchICGEM`,
  `fetchITSG`, `fetchITSGBackground`, `basinScaling`, `oceanChain`,
  `kalmanFilter`, `seaLevelFingerprint`,
  `shSynthesisGradientTensor`.

### Added - `tools/dev/count_tests.py`, and a corrected test count

The predicted test count was **wrong**, on a green run. `grep -c '^function
test' tests/*.m` counts the script-based harness entry point (`function
tests = testCorrectness`) as a test, and misses every `bench*` method and
every parameterised expansion. It said 261, and this release predicted 262;
the runner ran **268**.

`count_tests.py` reports methods and runs per class, expands
`TestParameter` blocks, and with `--executed N` exits non-zero on a
mismatch. It reproduces the self-hosted run exactly. CI prints it beside
the run. The corrected figures: Correctness 135, Contract 61, Robustness
53, Science 7, Performance 11 methods / 12 runs - **267 methods, 268 runs**,
of which 3 filter out when the optional real-data fixtures are absent.

### Fixed - three defects in the new checker, found by reviewing its own output

Recorded because each produced confident, wrong findings before it was
caught, and each is the kind of thing a gate is supposed to prevent:

- an `id(src)`-keyed cache returned another file's field set (CPython
  reuses ids after garbage collection) - 6 invented findings;
- a class method was given the WHOLE class file as its source, so a
  variable named `op` or `info` in a sibling method counted - 57 invented
  findings;
- quoted literals inside a call NESTED in `struct(...)` were read as field
  names, so `struct('created', string(datetime('now', 'Format', ...)))`
  looked like three fields - 4 invented findings.

### Added - WP6 stage 1: a reference page per entity

`doc` integration was a monolith: 196 entities had a dedicated page only
inside the 304 KB `apiReference.html`, the 50 hand-written pages used five
heading vocabularies, and each inlined its own `<style>` (A7, A8).

- **`tools/dev/make_refpages.py`** emits `html/ref/<entity>.html` for all
  198 public entities plus an index - 199 pages - in the MathWorks order:
  Syntax, Description, Examples, Input Arguments, Name-Value Arguments,
  Output Arguments, Error Identifiers, Version History, See Also. Every
  page carries every section; a section with nothing to say says so,
  because a missing section and an empty one are different claims. Nothing
  on a page is hand-written: all of it derives from `api_data.py`, which is
  parsed out of the help blocks, so a page cannot drift from its source.
- **`html/shAnalysis.css`**, one stylesheet for the look: system font
  stack, 14 px body, `#0076a8` links, a grey Syntax panel, bordered
  argument tables, collapsible examples in plain HTML `<details>` (no JS).
- **`api_extract.py`** now also captures `Error identifiers` (14 files) and
  `See also` (15), neither of which is derivable. `See Also` is completed
  from the entities a help block actually names - measured, not asserted.
- **`tools/dev/refpages_audit.py`**, the gate: pages match what the
  generator would write now, every entity has a page and no page outlives
  its entity, every section present and in order, no heading outside the
  skeleton, no inline `<style>`, every relative link resolves. Seven
  fault injections in `tools/tests/test_refpages.py`.
- `helptoc.xml` reaches the new index, so the pages are visible in the
  Help browser.

Two of WP6's own premises did not survive measurement, and are recorded
rather than papered over:

- **Per-entity Version History from the changelog** was to be included
  "only if the match rate is > 80 %". A loose name match reaches 81 % but
  matches `filter` against releases that never mention it; a match
  anchored on the qualified name reaches 74 %. Below the bar either way,
  so every page links `CHANGELOG.md` and says why it does not claim a
  per-entity history.
- **"Functions by the existing tag categories"**: there are no tag
  categories in the data. Deriving them from `helptoc.xml` mapped 163 of
  198 entities and put 75 in one catch-all. The index groups by what IS
  derivable - classes, class methods, package functions, root functions,
  plus an A-Z list - and topic categories wait for an editorial decision.

### Added - WP6 stage 2: one look, one vocabulary, an Examples tab

- **The 50 hand-written pages now link `html/shAnalysis.css`.** They had
  carried an inline `<style>` block each - and only **two were distinct**:
  49 were byte-identical and one more sat in the generated
  `apiReference.html`. One stylesheet copied fifty times is exactly what
  A8 described. `make_apiref.py` emits the link instead of the block, so
  the copy cannot come back with the next regeneration.
- **One spelling per structural heading.** 46 headings were renamed:
  `See also` -> `See Also` (34), `Outputs` -> `Output Arguments` (7),
  `Example` -> `Examples` (6), `Inputs` -> `Input Arguments`,
  `Inputs / Outputs` -> `Arguments` (5, where one table genuinely covers
  both). Narrative pages keep their own page-specific headings; only the
  structural ones are pinned.
- **`demos.xml`** (`tools/dev/make_demos.py`), derived from the case
  registry inside `demo_shAnalysis.m` so a case cannot exist in one and
  not the other. 16 cases, each with a `demo_shAnalysis("Dnn")` callback.
- `doc_sync_audit.py` gates all three: no inline `<style>` anywhere in
  `html/`, every page links the stylesheet, structural headings use the
  house spelling, and `demos.xml` matches the registry both ways. Six
  more fault injections.

`setup_shAnalysis(Docs=true)` already ran `builddocsearchdb` on `html/` -
the audit's A7 missed it, so no second option was added; its help now
says the index covers `html/ref/` too and explains why the binary index
is not committed.

### Fixed - A13: the kilometre conversion was a hidden constant

`resolutionMap` turned its half-widths from degrees into kilometres with
a hardcoded `R = 6371`, against the toolbox's own rule that physical
constants are defaults, not literals. It is now the `RadiusKm` option -
default unchanged, so no number moves - documented as the MEAN Earth
radius, which is the right choice for a great-circle distance and is
deliberately not the coefficients' reference radius (6378.1363 km).

`testResolutionMapRadiusIsAChoice` pins both halves metamorphically, so
no tolerance is involved: the angular half-widths do not depend on the
radius, every kilometre figure scales exactly with it, and `anisotropy`
- a ratio of two of them - is invariant. It also asserts the struct's
field names, and it takes `resolutionMap` off A10's list of functions
never named in a test. Declared test count 268 methods / 269 runs.

### Fixed - ten tests whose temp folder a killed run could poison

`runAllTests (self-hosted)` failed on
`testProvenanceSidecarsDoNotBreakTheRoundTrip` with

```
[Warning: Directory already exists.]
[Warning: ...\shx_sidecar_176639289\plain.gfc: 1502 of 1891 coefficient
 records (degrees 0..54) for the header's max_degree 60 - truncated file?]
Error ID: 'shSeries:sizeMismatch'
All epochs must share nmax (epoch 3 has 54, expected 60)
```

Two CI runs had been **cancelled** mid-suite by the next push. A killed
MATLAB process runs no `onCleanup`, so a half-written `plain.gfc` stayed
behind in the runner's temp folder - and the folder name,
`sprintf('shx_sidecar_%d', randi(1e9))`, is reproducible whenever the rng
state at that point is, so the next run walked straight back into it and
read the truncated file as a third epoch.

Ten tests built their temp path that way. They now use `tempname`, which
is the pattern this repo already documents in `tests/rmIfFolder.m` and
uses in eight other places: it returns a path that does not exist, so no
leftover can be found and no two runs can collide. The test was never
skipped, widened or given a tolerance - it isolates itself now, which is
what it should always have done.

To be exact about what this change did and did not do: the leftover had
already cleared itself by the next run, which was green **before** this
fix existed. It is hardening against recurrence, not the cure for a red
build. The failure was intermittent in practice but not a flake - the
mechanism is deterministic given its precondition.

### Fixed - two gates that were not looking where they claimed

- `attribution_sweep.py` globbed `html/*.html`, so it kept reporting 50
  pages while 199 more existed one directory down. Now recursive: 249.
- `doc_sync_audit.py` and `testHelpBrowserTocIsComplete` both compared
  `helptoc.xml` targets against bare filenames, so any target in a
  subfolder read as a dead link. Both resolve targets against `html/` now.

### Added

- `tools/tests/test_help_audit.py` grows to 17 tests; `test_count_tests.py`
  (7) and `test_refpages.py` (14) are new. Every rule fault-injected and
  paired with a clean-tree assertion. Five self-test suites, 81 tests.

## [3.33.1] - 2026-09-08 - Documentation rot, and the gates that missed it

Hygiene release: no numerical behaviour changes. Every finding below was
green on all nine gates for weeks - the gates checked that a section was
present, never that it appeared once, and never that what it claimed was
what the code returns.

### Fixed - 65 help blocks carried two sections of the same kind

`fix_help.py` appended a generated `Outputs`/`Options`/`Inputs` section
below the hand-written one instead of editing it, in every run since
2026-08-12. `help_audit.py` reads the FIRST such section, so the second
was invisible to it - and the two disagreed. Where they disagreed, the
code was consulted and both were often wrong:

- `readTN14`: the help promised a field `tn.t`. There is none; the
  reader returns `epoch`, `epochStart`, `epochStop`.
- `parseGraceFilename`: `center`, `product`, `release`, `year`, `month`,
  `nmax` and "raw tokens" were documented. The parser returns
  `productType`, `epoch`, `epochStart`, `epochStop` and nothing else.
- `resolutionMap`: documented as returning an `(nlat x nlon)` double of
  half-widths. It returns a struct - `psiHalfDeg`, `azDeg`, `kmMean`,
  `kmMin`, `kmMax`, `anisotropy`.
- `shAnalysisGrid`: every documented `info` field name was wrong -
  `condest` for `condEst` (MATLAB is case-sensitive on fields), `nObs`
  for `nPoints`, and a `kaula` field that does not exist. `method`,
  `unobservedDegrees`, `regularized` and `residRMS` were undocumented.
- `basinDeconvolve`: the two `Ridge` descriptions contradicted each
  other and neither matched the code, which solves
  `(A'A + lam^2 I) \ (A' v)` with `lam = Ridge*||A||_2` - relative to
  the spectral norm, which is the whole point of the v2.1 change.
- `buildSignalCov`: `info` was documented as `mode` and `iterations`,
  neither of which exists; it holds `c` (P x NIter+1, one column per
  iteration) and `varMap`.
- `vceRescale`: documented as returning `(nBands x T)`. It returns
  `(T x 1)`; `tvANSFilter` assembles the band matrix itself.
- `mcPropagate`: `q16/q50/q84` percentiles were documented and are not
  computed; `N` was undocumented; `samples` is conditional on
  `KeepSamples`.
- `shSynthesis`: the fourth output `P` is EMPTY in latitude-banded mode
  (`MaxMemGB` exceeded) - undocumented, and a caller passing it back in
  would have been puzzled.
- `readMascon`, `shSynthesisDeformation`, `errorMap`, `rescaleGMR`,
  `buildNoiseCov`, `shCoefficients.analysis` and 35 class methods:
  corrected against the source in the same sweep. `errorMap`'s
  description had been truncated mid-sentence since its first commit.

### Fixed - error identifiers a caller could not catch by owner

`shSynthesisDeformation` raised `shSynthesis:badInput` and
`shSynthesis:missingLoveNumbers`. It now raises
`shLowLevel:shSynthesisDeformation:badInput` and
`:missingLoveNumbers`, documented in its own `Error identifiers` block
and pinned by `testDeformationIDs` (which also checks the identifier
survives the `shCoefficients.deformation` delegation). Not a breaking
change: these identifiers were never documented.

`kernelFactors`, `shSynthesisGradient` and `seaLevelFingerprint` still
raise `shSynthesis:*`; those identifiers ARE documented and pinned by
tests, so renaming them is a major-version change and stays with the
identifier sweep of the next major release.

### Fixed - documentation that had aged

- The shipped workflow guide PDF was stamped v3.28.0 - five releases
  behind, missing the BREAKING `MinDegree`/`MaxDegree` -> `Nmin`/`Nmax`
  rename. Rebuilt, and `doc_sync_audit.py` now reads the PDF's page-1
  running head and fails when it disagrees with `Contents.m` (standard
  library only: reportlab writes ASCII85 + Flate streams).
- `docs/apiReference.html` was a byte-identical copy of
  `html/apiReference.html`. Nothing wrote it, nothing read it, nothing
  compared them. Deleted; `doc_sync_audit.py` now fails on any HTML page
  outside `html/`.
- `README.md` said CI pulls the orphan branch `testdata`. CI has pinned
  the tag `fixtures-YYYY-MM` since v3.26.1. The README now points at
  `ci.yml` rather than naming a tag it would have to keep in step.
- `Contents.m` was 1149 lines, 74 "New in v..." sections out of
  chronological order, printed in full by `help shAnalysis`. Now 78
  lines: product line, classes, quick start, internals, tests, and a
  pointer to this file. Nothing was lost - v2.1, v2.2, v2.3, v2.4,
  v2.4.1 and v2.4.2 existed only in `Contents.m` and are written up
  below in this release.
- Section headings in help blocks now use one vocabulary:
  `Name/value options:` -> `Options` (5 files), `Errors` -> `Error
  identifiers` (2), `Output`/`Examples` -> `Outputs`/`Example` in
  `setup_shAnalysis`.

### Added - the checks that would have caught all of it

- `help_audit.py` (v3.0.2): a house-vocabulary section may appear at
  most once per help block; no section may appear below the provenance
  footer, where the doc builder stops reading; near-miss spellings are
  named with the spelling to use. Prose sub-headings inside a
  description are explicitly not sections.
- `tools/tests/test_help_audit.py`: nine tests, each rule fault-injected
  (fires on the defect) and paired with a clean-tree assertion.
- `fix_help.py` refuses to create a second section of a kind that
  already exists, and says so instead of writing.
- `api_extract.py`: a row in an `Outputs` section starts at the
  section's own indent; anything deeper is a continuation. Six entities
  (`httpFetch`, `obpChain`, `oceanChain`, `poleTideConvert`,
  `readMascon`, `readTN13`) had their struct sub-fields parsed as
  separate outputs, so the generated reference invented outputs the
  functions do not have.
- CI runs `tools/tests/` at last. The three gate self-tests committed in
  v3.32/v3.33 had never run in CI; one of them
  (`test_legacy_name_tolerated`) had been broken since the v3.33.0
  casing sweep drained `LEGACY` to empty, and nothing said so. It now
  asserts the mechanism instead of a member name.

### Changed

- `CLAUDE.md` records the audit findings this release closes, the ones
  it leaves open, and the four it adds (A12-A15).

## [3.33.0] - 2026-09-05 - Name-Value casing, and one real rename

### BREAKING: `MinDegree` and `MaxDegree` are gone

`shLowLevel.shIndex`, `designFilter`, `synthesisPoints`, `vceRescale`
and `shSeries.filter` took `MinDegree`; `readLoveNumbers` took
`MaxDegree`. Three spellings existed side by side for one concept -
`Nmax`/`nmax`, `nmin`, and `MaxDegree`/`MinDegree` - so they are merged
onto `Nmax` and `Nmin`.

This one IS a breaking change, and unlike the rest of this release it
cannot be papered over: MATLAB's case-insensitive Name-Value matching
rescues `nmax` -> `Nmax`, but `MinDegree` and `Nmin` are different
names. Update calls:

```matlab
idx = shLowLevel.shIndex(96, MinDegree = 2);   % before
idx = shLowLevel.shIndex(96, Nmin = 2);        % after
kn  = shLowLevel.readLoveNumbers(f, MaxDegree = 96);   % before
kn  = shLowLevel.readLoveNumbers(f, Nmax = 96);        % after
```

`VCEMinDegree` in `tvANSFilter` is unchanged - a different option, and
already conformant.

### Name-Value casing standardised (not breaking)

Declarations follow the MATLAB Coding Standards rule for Name-Value
arguments, UpperCamelCase: `quantity`, `gravisFolder`, `idx`,
`sigmaC`, `sigmaS`, `ax`, `minOrder`, `polyOrder`, `windowLength`,
`tYears`, `nmax`, `nmin`, `n0` become `Quantity`, `GravisFolder`,
`Idx`, `SigmaC`, `SigmaS`, `Ax`, `MinOrder`, `PolyOrder`,
`WindowLength`, `TYears`, `Nmax`, `Nmin`, `N0`.

Existing code keeps working: Name-Value matching is case-insensitive,
measured on R2026a rather than assumed.

Domain notation stays lowercase and is now documented as a deliberate
exception: `hn`, `kn`, `ln`, `a`, `f`, `omega`, `rho_ave`,
`rho_water`, `lat`, `lon`. `GM` and `R` were already uppercase.

Struct FIELD names are untouched. `info.nmax`, `info.quantity` and the
`n0` returned by `shCoefficients.crossover` are outputs, not arguments.

### New gate: `tools/nv_casing_audit.py`

Two Name-Value names differing only by case compile and run with no
warning, leaving one unreachable - and a casing sweep is exactly the
operation that creates such a pair. The gate also rejects new
non-conformant names and new prefix relations, which partial matching
turns into `AmbiguousInputName` at call time.

### Fixed: the documentation toolchain could not run outside one sandbox

Nine scripts in `tools/dev` carried absolute paths from their authoring
sessions. `make_apiref.py` wrote the regenerated API reference into a
clone from an earlier session while `doc_sync_audit` reported the
untouched page as stale. All paths now derive from `__file__`, with
`SHX_ROOT`, `SHX_API_DATA`, `SHX_GUIDE_OUT`, `SHX_GUIDE_ASSETS` and
`SHX_PORT` as overrides.

## [3.32.3] - 2026-08-23 - review of v3.29-v3.32.2, with fresh eyes

A model change is a review opportunity: everything since v3.28.0 was
re-read for mathematical, implementation and documentation defects,
with the mathematics re-derived rather than re-tested.

### Verified (container, by derivation)
The kernel table against the standard formulas (Wahr 1998 mass kernels,
free-air `n-1`, disturbance `n+1`, Trr `(n+1)(n+2)`), the radial
exponents n+1/n+2/n+3 and their chained identities, the sinc period-mean
derivation (trend and sine terms vanish for a centred T0; whole years
kill annual and semi-annual exactly), the design-matrix column
alignment of the `u` weights in `shSeries.mean`, the cofactor
u'(A'A)^-1 u, the per-coefficient sigma denominator, `select`'s
index/range disambiguation, `flatten` ordering, the FieldKind identity
and the stack-wide colour extremes. **No defect found.**

### Verified (acceptance machine, real data)
- The deferred whole-year check from the v3.28 handover:
  `mean(Range=[2021 2022], Estimator="model")` on 12 ITSG GRACE-FO n96
  months gives attenuation **exactly 0** for the annual and semi-annual
  terms, and agrees with the arithmetic mean to **2.2e-16** - the
  "round-off" claim in the help, measured true (ITSG epochs sit on
  exact twelfths, which is what makes the two estimators coincide).
- The deferred n96 runtime: synthesis 0.04 s, gradient 0.07 s on a
  180x360 grid. Not a concern.
- The gradient against a 5-point finite difference of `synthesis` on
  the real n96 field: north 1.1e-11, east 5.0e-12 relative; the up
  channel against the closed identity at 1.3e-14.
- Physics, not self-consistency: the deflection of the vertical from
  the n=2..96 field is **5.35 arcsec RMS**, where the published
  truncated value sits - a check against knowledge outside the toolbox.

### Fixed
- `html/shSynthesisGradient.html`: the advection note said "with
  Units='perRadian', dphi/dt is dq.north/r directly". Dimensionally the
  /r belongs to the **perMeter** form (v = mu*dq.north in m/s, dphi/dt
  = v/r); the point of perRadian is that an angular mobility needs no
  metric factor at all. The sentence now says so, and says it was
  wrong.
- `README.md` never mentioned the geoMap relationship: a reader calling
  `g.map` met an error the front page never hinted at. Four sentences
  now state who draws, that a gate keeps it that way, and that the
  dependency is checked rather than required.

### Noted, deliberately not changed
- `gradient` documents that geodetic input is converted and the vector
  resolved in the geocentric local frame (up to 0.19 deg of meridian
  convergence) - present and correct in the help since v3.31.0.
- `gravity_anomaly` keeps its `n-1` kernel down to degree 0, where a
  full field produces a large spurious term; unchanged since long
  before this window, out of scope here.

## [3.32.2] - 2026-08-23 - the acceptance run refuted the fix that installed it

v3.32.1 added `acceptance_geomap` and, in the same release, a fix for
the frame-capture defect. Its first run against the **installed**
v3.32.1 failed: `[401 656; 365 640; 365 640]`. The instrument refuted
the repair it shipped alongside.

### Fixed
- **`writeAnimation` frame capture, third attempt.** Under rapid figure
  churn the layout passes through a transient state - 401x656 against a
  target of 640x365, changing **both** dimensions - and `settleFigure`
  watched only the height, so it declared that state settled after three
  polls. It now watches the full `Position` and requires five stable
  polls, and `captureFrame` validates every capture against the **pin**,
  the size each frame of that video must have, rather than against
  whatever the figure reports at the moment of asking.

  Three hypotheses were measured and **refuted** before this one was
  adopted:

  | hypothesis | measurement | verdict |
  |---|---|---|
  | cold-session warm-up | clear geoMap's cache, redraw | refuted - a warm draw failed, cleared ones did not |
  | a geo.map layout difference | figure `Position` over 20 draws | refuted - never left 640 wide |
  | `set(Position)` not sticking | 12 isolated draws | refuted - stuck 12 of 12 |

  In isolation with a longer settle the fault did not appear at all, 12
  of 12. That is precisely why a timing-based repair could not be
  trusted: more waiting makes the symptom rare, not absent.

- `shLowLevel.requireGeoMap`'s message now mentions `savepath`. An
  `addpath` made by a setup script may last only for that session, and
  someone who has installed geoMap and still meets this error deserves
  the next step rather than a restatement of the problem.

### Notes
- **This is the third attempt at one defect, and the evidence behind the
  first two was too thin.** v3.32.0 shipped on four clean draws, v3.32.1
  on three. The base rate is about **1 in 6 exports**, so three runs
  pass by luck more often than not. This release rests on **32 exports
  across 8 acceptance passes, 96 frames, all byte-identical at
  365x640** - and on three refuted hypotheses rather than one confirmed
  guess.
- The instrument earned its place immediately: without
  `acceptance_geomap`, v3.32.1 would have shipped a defect that no
  static gate and no CI run can see, because CI has no geoMap.
- The geoMap path not surviving a MATLAB restart is **not a defect
  here**: `geoMapSetup` currently adds the path for the session only,
  and that is tracked in the Mapping project. The message change above
  is generic and stays correct once it is fixed.

## [3.32.1] - 2026-08-23 - the acceptance run, installed

### Added
- **`tools/dev/acceptance_geomap.m`** - the checks CI structurally
  cannot run, now repeatable instead of living in one session's
  scrollback. It exercises every path where shAnalysis hands work to
  geoMap, then takes geoMap off the path and runs the mirror half.

  Both halves, because **neither machine runs both**. CI has no geoMap,
  so it only sees the refusals. A developer machine has geoMap, so it
  never reaches them - `testNoMapIsDrawnHere` returns early when geoMap
  is present, and a bad `shSeries` call inside that very test once
  survived a 264-test acceptance run and failed CI.

  The frame-geometry check runs the shipped `writeAnimation` three times
  rather than re-implementing its loop. A check that copies the loop
  tests its own copy and drifts from the real one - which is the same
  mistake, one level up, as the two renderers this toolbox just removed.

### Fixed
- **`writeAnimation` was racing geo.map's resize, and v3.32.0's fix was
  luck.** "One fresh figure per frame" was measured over four draws,
  came back 365 px every time, and shipped. The first acceptance run
  produced **365, 340, 365** - 340 being the unresized starting height,
  i.e. `getframe` capturing before the resize landed. A single `drawnow`
  is not a barrier for it.

  The first repair attempt was a settle loop, and it had a hole worth
  recording: **two equal polls of a figure whose resize has not started
  look exactly like a settled one.** Frames are now captured only after
  the height has been stable across three consecutive polls and at least
  four polls have run, and every later frame is **pinned** to the first
  frame's settled size - equal by construction, not by timing. Nine
  consecutive exports of the same data are now byte-identical at
  165770 B, 365x640; before, one in three differed.

- `shLowLevel.writeFrames` records `frameSize` in the provenance
  sidecar. Two exports of the same data differed by 0.4% in bytes and
  nothing on disk could explain it. That difference turned out to BE the
  defect above; the geometry is now a recorded fact rather than
  something to infer from a file size.

### Notes
- Verified on the acceptance machine (R2026a Update 4, geoMap 2.0.541):
  **10 of 10, three passes in a row**, plus the nine byte-identical
  exports. A race deserves more than one green run.
- CI still cannot see any of this, and that remains permanent rather
  than temporary. The split is now written down in the script itself.

## [3.32.0] - 2026-08-23 - geoMap is the single cartographic authority

Matthias's decision, taken on the open question left at the end of
v3.31.0. This toolbox no longer draws maps.

### Removed
- **`shLowLevel.plotSHMap`.** It had its own coastlines, its own colour
  limits and two projections, beside sixteen certified against PROJC in
  geoMap - one fact with two implementations, and no instrument
  comparing them.

  **The scope was measured before anything was deleted, and it was
  smaller than the handover that raised it said.** That document counted
  "693 lines of plotting-ish files" by NAME. By behaviour:
  `shLowLevel.errorMap` and `shLowLevel.resolutionMap` contain **zero
  graphics calls** - they compute formal-error and resolution fields and
  return arrays. The renderer was 114 lines in one file. Both computing
  functions stay untouched.

### Changed
- `shCoefficients.map` synthesizes through `toGrid` and hands the result
  to `geo.map`. It draws nothing. Its `Units`, `Title`, `Projection`,
  `Colormap`, `CLim` and `Coast` options are gone: **geoMap's option
  table is not restated here.** `CRS` picks the projection, `Basemap`
  configures the raster element, and `GeoArgs` forwards verbatim -
  mirroring another toolbox's options is how two renderers drift apart,
  and `geo.map` applies the same rule to its own elements.
- `shLowLevel.writeAnimation` likewise: shAnalysis assembles the stack
  and writes the container, geoMap draws every frame. It now refuses
  **before** synthesizing - a two-minute stack followed by an
  undefined-function error is the wrong order to discover a missing
  dependency in. The fixed stack-wide colour scale is unchanged, still
  the robust 98th percentile, and now recorded in the sidecar beside the
  data's true range.
- `demo_shAnalysis` routes its fourteen map panels through one local
  helper that draws with geoMap or says the panel was skipped. A demo
  that silently degrades to a lesser picture teaches the wrong thing.

### Added
- `shLowLevel.requireGeoMap` - the ONE place that checks for geoMap, so
  the dependency has one spelling and one error message, and a future
  drawing entry point cannot invent a third way of failing. The message
  shows how to draw the numbers without geoMap. The dependency is
  **checked, not required**: shAnalysis still runs on base MATLAB with
  no toolboxes, and only the two drawing entry points need it.
- `shLowLevel.writeFrames` - a video container written from ready-made
  RGB frames, with no graphics at all. This split is why CI still tests
  codec selection, extension validation, frame rate and the provenance
  sidecar: those are the parts that have bitten before, they never
  needed a renderer, and folding them in with the drawing would have
  taken them out of the suite along with it.
- **`tools/dev/no_map_renderer.py`, wired into CI.** Deleting a renderer
  is a one-line commit; keeping it deleted is a gate. The coastline
  check is universal and has no exemptions - run against the retired
  file it fires three times on the `coastlines`/`coastlat`/`coastlon` it
  loaded. The projection check is a secondary signal and cannot tell
  "names a projection" from "computes one", since both are quoted
  strings, so it is skipped for the short list of files that forward a
  name to geoMap; that list is the mechanism and is stated as such.

- `docs/apiExamples.json` - the committed example registry the suite
  executes - lost its `shLowLevel.plotSHMap` entry, and the `g.map` and
  `writeAnimation` entries are marked `run: false` with examples that
  show the current API. They need geoMap, which the CI machine does not
  have. `writeFrames` is registered as a runnable one in their place.
  This file is a second place documentation lives, and only CI saw that
  it had gone stale: the static gates read help text and HTML, not it.
- `tools/dev/mlint_lite.py` gained rule **R5**: a `name = value`
  argument before a `{:}` expansion in the same call. MATLAB requires
  name-value arguments to come last, so `f(a, Name = v, rest{:})` is a
  **parse** error - and a parse error inside a classdef takes the whole
  class down. Both `geo.map` call sites in this release were written
  that way, `shCoefficients.m` stopped loading, and forty unrelated
  tests failed in CI for one line. `mlint_lite` counts brackets and
  blocks; it does not parse MATLAB grammar, so it could not see this
  until it was told to look.

### Verified on hardware
The MATLAB bridge came back and the gap named below was closed. On the
acceptance machine (R2026a Update 4, geoMap 2.0.541), against a shadow
checkout of this branch: the v3.30 gradient identities, the v3.31 bridge
and latitude fix, `requireGeoMap`, `g.map`, `writeAnimation` and
`writeFrames` - **10 of 10**, with `g.map` returning a real geo.map
handle struct and `writeAnimation` writing a 166 kB video whose frames
geoMap drew.

**It found one defect that no static gate could have.** `writeAnimation`
reused one figure across frames, and `geo.map` fits the figure to the
map it drew while `clf` does not undo that, so the figure RATCHETED:
six successive draws of the same three grids came back 365, 387, 407,
424, 439 and 453 pixels tall, and the second frame failed the
preallocated stack. Pinning `Position` at the top of each iteration does
not help - `geo.map` resizes after it, to a different height each time
(364.6, 340, 386.9, 365). A fresh figure per frame is deterministic: 365
every frame, for different data. There is now also a named
`shLowLevel:writeAnimation:frameSizeChanged` instead of MATLAB's
`subsassigndimmismatch`, because frames of different sizes are not a
video and the reason should say so.

**The two runs cover different halves, and neither is redundant.** A bad
`shSeries` constructor call inside `testNoMapIsDrawnHere` itself passed
the 264-test acceptance run and failed CI: that test returns early when
geoMap is present, so everything past the early return executes only on
a machine WITHOUT geoMap. It was then reproduced here by taking geoMap
off the path deliberately, rather than by pushing and waiting.

### Notes
- **This is API-breaking for anyone drawing maps.** `g.map` now needs
  geoMap on the path and no longer takes the display options above;
  `shLowLevel.plotSHMap` is gone. `g.toGrid` needs no geoMap at all and
  hands over everything a figure needs, which is what the error message
  points at.
- **CI still cannot see the drawing**, and that has not changed: the CI
  machine has no geoMap, so it checks only that the entry points raise
  `shAnalysis:geoMapRequired`, that the animation refuses before writing
  anything, that the container mechanics pass and that the renderer
  stays deleted. The drawing itself is covered by the acceptance run
  above and by geoMap's own suite, and that split is now permanent
  rather than temporary.

## [3.31.0] - 2026-08-23 - the cartographic bridge, and a latitude that lied

### Fixed
- **`shCoefficients.synthesis` returned the CONVERTED latitudes.** With
  `LatType="geodetic"` it converted the input to geocentric, evaluated
  there - correctly - and then handed the *converted* values back as its
  `lat` output. A caller who fed that straight into a map drew a field
  against a coastline it no longer matched, and nothing in either
  toolbox could notice, because both sides were internally consistent.

  The size, computed independently and agreeing with the measurement
  made from the map side: **0.1924 deg = 21.4 km** north-south at +-45,
  0.1240 deg = 13.8 km at 70 N. On a global 17 cm sheet that is under a
  fifth of a millimetre and beneath the spherical approximation already
  in use. On a **regional** map 20 deg tall - Greenland, West
  Antarctica, the Amazon, which is what these fields are made for - it
  is **1.6 mm**, a systematic shift of the whole signal relative to the
  coast, in the direction a reader takes for a real geophysical offset.

  `synthesis` now returns the latitudes in the convention that was
  asked for. **This changes a return value**: code that relied on
  getting geocentric latitudes back from a geodetic call must convert
  explicitly with `shLowLevel.geodetic2geocentric`. The field itself is
  unchanged, and a test pins that.
- `shCoefficients.gradient` had the same defect in `info.lat`, freshly
  introduced in v3.30.0. It now reports the latitudes as given plus
  `info.latType`, so a mismatch can be refused downstream instead of
  drawn.

### Added
- **`shCoefficients.toGrid` and `shSeries.toGrid`** - the synthesized
  field together with what it is: `Units`, `LatType`, `Quantity`,
  `ProductType`, `Name`, `Epoch`, `Source`, `FieldKind`, `C00`, `Zmin`,
  `Zmax`, `Zmean`, `History`. Handover is then one line:

  ```matlab
  b = g.toGrid(lat, lon, quantity = "ewh", kn = kn);
  G = geo.grid(b.lon, b.lat, b.Z, Source = b.Source, Units = b.Units);
  ```

  `LatType` defaults to `"geodetic"` here, unlike `synthesis`, because
  coastlines are geodetic and a map is what this output is for. The
  choice is stated in `b.LatType` rather than assumed.

- **`FieldKind` is read off an identity, not guessed.** `C(1,1)` is the
  degree-0 coefficient: exactly 1 for a field normalised by GM/R that
  carries the total mass, 0 for a residual. So `"full"` and `"anomaly"`
  are facts about the coefficients, and anything in between is reported
  as `"unknown"` rather than decided. A **mass** quantity synthesized
  from a full field warns
  (`shCoefficients:toGrid:fullFieldAsMass`): measured, twelve GSM
  solutions meaned and synthesized to EWH give 1.16e7 m, which is the
  static field expressed as water, not a mass change - and which a
  symmetric colour scale renders as one flat colour. `Units = "m"` is
  true of both and distinguishes nothing.

- `Zmin`/`Zmax`/`Zmean` are carried as measured numbers rather than
  turned into a verdict. For `shSeries.toGrid` they span the **whole
  stack**, which is the fixed colour scale an animation needs: a
  per-frame scale shows the scale changing and the signal not.

- `shLowLevel.gridHandover` - the metadata assembly both bridges share,
  so the two cannot describe the same field differently.

### Changed
- `shLowLevel.kernelFactors` gained a third output, the quantity's
  **units**, set in the same `switch` case that sets its kernel. The
  unit belongs to the quantity; retyped by hand at a toolbox boundary it
  was one more thing a user could get wrong silently.

### Notes
- **Not verified on hardware.** The MATLAB MCP bridge was still
  unavailable; static gates, the independent latitude computation and CI
  only.
- The remaining item from the same measurement is **not** a defect in
  any file and is not decided here: `shLowLevel.plotSHMap`,
  `errorMap` and `resolutionMap` are a second cartographic renderer,
  roughly 690 lines, in two projections. Whether it is routed through
  the map toolbox, kept deliberately as a dependency-free quick-look and
  said so in its help, or kept silently, is Matthias's decision. Only
  the third option is certainly wrong.

## [3.30.0] - 2026-08-22 - north/east/up gradient of any quantity

### Added
- `shLowLevel.shSynthesisGradient` and the class method
  `shCoefficients.gradient`: the spatial gradient of any quantity
  `kernelFactors` knows, resolved in the local north-east-up frame, on a
  grid (`Mode="grid"`) or at scattered points (`Mode="points"`).
  The horizontal components come from the exact `dPbar/dphi` of
  `shLowLevel.legendreALFDeriv`; the up component from the quantity's own
  upward-continuation exponent.

  The motivating gap: the only vector field the toolbox could produce was
  elastic load deformation, and that is a vector because horizontal
  displacement carries `l'_n` - not because gradients were available. Any
  scalar quantity has a gradient; only one quantity had a deformation.

- `Units="perRadian"` returns `r` times the gradient in every component
  (`dQ/dphi`, `sec(phi) dQ/dlambda`, `dQ/d(ln r)`), which is what a
  lat/lon advection step consumes without a further metric factor.

### Changed
- `shLowLevel.kernelFactors` gained a second output, the radial exponent
  `p_n` in `f_n(r) = kernel_n (R/r)^p_n`, and its `Height` branch now
  uses it. The exponent was previously written down inside that branch;
  the gradient needs the same number for `d/dr = -(p_n/r) f_n`, and a
  second copy would be the same fact decided in two places.

### Notes
- **`up` is empty, not zero, for surface quantities.** `ewh`, `geoid`,
  `surface_density`, `bottom_pressure`, `deformation_up` and `none` have
  no radial law - an equivalent water height one kilometre up is not a
  smaller equivalent water height, it is nothing. `g.up` is `[]` and
  `info.hasUp` is `false`. Empty fails at the first use; a NaN field
  would be plotted. `Height` is refused for the same quantities and for
  the same reason, by the same test.
- **The declared contract is "exact derivative of `shSynthesis` under
  identical options"**, so the defaults match `shSynthesis` (`quantity`
  `"geoid"`, `nmin` 0) and `testCorrectness` differentiates
  `shSynthesis` itself rather than a second model of it. Arrows drawn
  over a map that was truncated differently are arrows over the wrong
  picture, and no other test would see it.
- `east` is `NaN` at `|lat| = 90`. Without the guard the `cos(phi)`
  division returns a finite, meaningless number - confirmed in the
  Python pre-validation, which printed exactly that.
- Python-validated before implementation
  (`tools/dev/validate_gradient.py`): all three components against
  5-point finite differences of an independent scalar synthesis at
  1e-12, the identities `d(potential)/dr = -gravity_disturbance` and
  `d(gravity_disturbance)/dr = -gravity_gradient_rr` at 4e-16, and
  single-coefficient closed forms at 2e-16. The first run failed at
  2.9e-1 on `north` only - a doubled `sqrt(2)` in the Python model's own
  normalisation, visible only through the m/m+-1 mixing of the
  derivative stencil.
### Fixed (tooling)
- `tools/dev/make_apiref.py` wrote the regenerated API reference to
  `/tmp/shx_git/html/apiReference.html` - a clone location from an
  earlier session, i.e. outside the tree being built. It now derives the
  path from `SRC`, like every other path in that file. Nothing in the
  repository was wrong; the next person to regenerate the reference
  would simply have found it unchanged and not known why.

### Notes (continued)
- **Not verified on hardware.** The MATLAB MCP bridge was unavailable
  this session; everything here rests on the static gates, the Python
  pre-validation and CI.

## [3.29.0] - 2026-08-20 - mean over a user-given period; two sigma/selection fixes

`shSeries.mean` gains `Range=` (decimal years or datetime) and a second
estimator. `Estimator="model"` fits bias/trend/annual/semi-annual
(+`Periods`) inside the window with the reference epoch at the window
centre and returns the exact time integral of that fit, which collapses
to `bias + sum_k s(P_k)*cos_k` with `s(P) = sin(pi*D/P)/(pi*D/P)` - for
a whole number of years `s = 0` and the period mean is the trend line at
the centre. The second output reports coverage, largest gap, centroid
offset and the applied attenuation. Voronoi time-weighting was tested
and rejected (never won; 4x worse across the 2017-2018 gap) -
tools/dev/validate_meanperiod.py holds the measured table.

Two fixes found while reading the code for this:

- `mean` divided the temporal scatter by `nEpochs` instead of by the
  number of VALID epochs per coefficient, understating the sigmas of
  every series holding NaN months (4.3% for 3 of 36). Coefficients with
  fewer than two valid epochs now return NaN rather than the `std` of a
  single sample, which is 0.
- `select([t1 t2])` is resolved as INDICES whenever both values are
  valid indices - true for `[2004 2010]` on any daily series longer than
  2010 samples, i.e. under six years, and silent. `select(Range=[t1 t2])`
  is now the unambiguous form, and the positional shorthand warns
  (`shSeries:ambiguousRange`) when it resolves an index pair that would
  also have been a plausible window.

The old help promised "sigmas RSS/T when present", which was never
implemented; it now describes what the code does.

## [3.28.0] - 2026-08-18 - guide chapter 27 (Kalman/VAR); kalmanChain Structure

Guide gains the self-contained Kalman/VAR chapter with two computed
figures: the measured VAR order/structure holdout table, and a live
run on the acceptance machine (degree-RMS attenuation 0.95->0.52 over
n=2..40, data contribution 0.93->0.63) - plus the honest note that an
11-deg basin average changes 2% RMS only on monthly data (daily is
the target regime). kalmanChain passes Structure= to estimateVAR and
builds the orderblock partition itself. README/kalman.html updated;
references renumbered (28).

## [3.27.1] - 2026-08-18 - fetchITSG accepts Months arrays again

The no-selection gate crashed on 1 x K string Months (array logical in
&&), hit live by the starter level of setup(Download="all"). Two sites carried the pattern (no-selection gate and the
"all"-detection); the first fix missed the second and the machine
rerun caught it before CI ever saw the branch. Both fixed; offline
regression test with a local BaseURL covers the
array path and both loud empty-selection forms. Diagnosed from the
failure label and skip counts of the user's summary struct.

## [3.27.0] - 2026-08-18 - Download="all" (BREAKING: FetchITSG removed)

setup_shAnalysis gains the fifth cumulative download level "all":
starter + the complete ITSG monthly archive at Nmax, resumable. The
misunderstood v3.0.0 FetchITSG option is removed - it was an earlier
request for exactly this, delivered as a bolt-on instead of a level.
Callers using FetchITSG= now get MATLAB:TooManyInputs (measured on
R2026a). DryRun plan, help, setup.html and the contract test updated;
cumulative plan and the error ID verified on the acceptance machine
before commit.

## [3.26.3] - 2026-08-18 - fixtures leave the repository

tests/test_data removed from main; CI consumes the orphan branch
'testdata' (step live since #71), machines use SHX_TESTDATA_FOLDER.
Current-state doc claims updated; historical release notes untouched.

## [3.26.2] - 2026-08-18 - packaged sample-data resolver

The acceptance run with fixtures only on the data drive exposed the
gap in v3.25.0: readDDK's "DDK3" name form and two demo loaders
resolve the shipped samples from toolbox code, which cannot depend on
tests/. New shLowLevel.testDataDir carries the env/pref/fallback
order; readDDK, demo_shAnalysis and tests/shxTestDataDir (now a thin
delegate) share it. One acceptance failure -> zero.

## [3.26.1] - 2026-08-18 - CI fixtures from the orphan branch

Fixtures now live on the orphan branch 'testdata' (20 files, 11 MB,
no history); CI checks it out into tests/test_data before the suite.
The step is idempotent against main still carrying the folder, so the
in-repo copy can be deleted in a later commit without coordination.
Tooling only.

## [3.26.0] - 2026-08-18 - structured VAR estimation

estimateVAR gains Structure="diagonal"|"orderblock" (block-wise
Yule-Walker, structure-consistent Q and Sigma0, loud Blocks
validation). Driven by the first live VAR-order table (ITSG monthly,
36-month holdout): the dense estimate overfits at monthly sample
sizes while order-block (best, 3.268e-12, stationary) and diagonal beat
climatology-only by 21-23%; p >= 2 explodes. Numbers re-measured
through the shipped estimator on the acceptance machine (a first
run through the API also caught a column-vector bug in the Blocks
partition check that the synthetic row-block test had missed). Order=1 and Structure="full" defaults confirmed/kept
for the daily target regime; monthly guidance documented in the help.
Python S1-S3 checks + one MATLAB test covering shape, values, loud
errors, and the short-sample ranking.

## [3.25.0] - 2026-08-18 - relocatable test fixtures

New tests/shxTestDataDir: SHX_TESTDATA_FOLDER env var, then the
TestDataFolder preference, then the in-repo tests/test_data fallback.
All direct fixture paths in the suites route through it; new
setup_shAnalysis option TestDataFolder (env + setpref, like
SeriesFolder). Removing the fixtures from the repository itself
remains a separate decision: CI consumes the in-repo copy until a CI
data source (e.g. a release-asset download step) exists.

## [3.24.1] - 2026-08-18 - gate hardening: mlint_lite R5

New static rule R5 in tools/dev/mlint_lite.py: name-value structs of
arguments blocks must be the last input on the function line
(MismatchBetweenBlockAndLine otherwise). Motivated by the one defect
that escaped this session's gates; the broken v3.24.0 rtsSmoother now
trips the rule (regression-checked against that exact commit). Repo
sweep of all 143 .m files: clean. Tooling only.

## [3.24.0] - 2026-08-18 - fixed-lag smoother

rtsSmoother gains Lag=L: bounded-latency smoothing for NRT-style daily
production (definition-true windowed backward recursion, O(T*L)).
Lag=0 == filter, Lag >= T-1 == full RTS to rounding; identical through
memory and matfile stores (all unit-tested); error-vs-lag decay
Python-measured. Completes this session's Kalman-module program:
QC (3.21), Joseph update (3.22), multi-center (3.23), fixed lag (3.24).

## [3.23.0] - 2026-08-18 - multi-center Kalman chain

kalmanChain neq mode accepts several SINEX folders (one per center),
clusters files into epoch groups and combines each group with
neqCombine (per-epoch VCE, or fixed NeqWeights) before the Kalman
update; rep.sigma2 reports the per-epoch variance factors. New test
with two synthetic centers (identical files -> equal factors) plus a
single-folder run pinning the v3.20 snx.epoch wiring end to end.

## [3.22.0] - 2026-08-18 - Joseph-stabilized solution update

kalmanFilter's solution-mode covariance update moves to the Joseph
form: exact-arithmetic identical (all equivalence tests unchanged),
six orders of magnitude more accurate when R is small against the
prior (measured against a 50-digit mpmath reference; the decision was
made on that A/B, not on textbook habit). New discriminating MATLAB
test: wide-spectrum prior vs harsh R must match the NEQ information
form to 1e-9 - the old update fails at ~1e-6.

## [3.21.0] - 2026-08-18 - innovation-based quality control (Kvas 3.3)

kalmanFilter/kalmanChain gain QC="flag"|"reject": per-epoch chi-square
innovation test (solution and NEQ form, algebraically identical when
N = R^-1); rejected epochs become prediction-only so blunders never
enter the recursive state. New base-MATLAB shLowLevel.chi2Quantile
(Wilson-Hilferty) with measured accuracy map. Python pre-validation
tools/dev/validate_kalman_qc.py Q1-Q4 (statistic calibration E[T]=dof,
NEQ==solution identity, blunder detection); three MATLAB tests with
scipy-pinned quantile references.

## [3.20.0] - 2026-08-17 - neqCombine (NEQ-level VCE combination)

shLowLevel.neqCombine combines normal equations before solving
(COST-G style) with Foerstner variance components and asserted
redundancy invariant; accepts readSINEX NEQ structs directly.
readSINEX gains the +SOLUTION/STATISTICS parse (snx.stats) and finally
delivers the long-promised snx.epoch (decimal year from REF_EPOCH) -
closing a latent kalmanChain NEQ-mode crash. Python pre-validation in
tools/dev/validate_neqcombine.py (5 checks); four new MATLAB tests
including a synthetic-SINEX end-to-end run through neqCombine.

## [3.19.0] - 2026-08-17 - matfile covariance store

kalmanFilter/rtsSmoother/kalmanChain gain StoreCov="matfile": full
covariances stream through a v7.3 MAT with partial I/O instead of RAM,
making long daily Kalman runs (n40, a year: ~16 GB) feasible on
ordinary machines. Bit-identical to the in-RAM path (unit-tested
through filter and smoother, including a gap); explicit file-ownership
contract (filter's caller deletes; the smoother only reads; the chain
cleans up its internal temp in both branches).

## [3.18.0] - 2026-08-17 - buildCondFun (Kvas covariance conditioning)

shLowLevel.buildCondFun builds the estimateVAR CondFun after Kvas
(2019) Sec. 2.4: exact spectral<->EWH round trip on the Gauss-Legendre
grid (identity at psi0=Inf, unit-tested to 1e-10), land/ocean-style
region-block masking (eq. 2.117) and the exp(-psi/psi0) distance taper
(eq. 2.120). PSD preserved by the Schur product theorem; a
rank-deficient empirical Sigma(0) becomes strictly PD (the Yule-Walker
stabilization of his Fig. 2.5). Python pre-validation in
tools/dev/validate_condfun.py (4 checks). Three new MATLAB tests.

## [3.17.0] - 2026-08-17 - Kalman/VAR module (Kurtenbach/Kvas)

Temporal smoothing of SH series after Kurtenbach (DGK C-683, 2012) and
Kvas (TU Graz, 2019): estimateVAR (Yule-Walker VAR(p); p=1 == Kurtenbach
closed form), kalmanFilter (solution and SINEX-NEQ information-form
updates, gap handling, data-contribution diagnostics), rtsSmoother
(exactly the joint least-squares adjustment under the stationary
initialization - unit-tested to machine precision), and the single point
of access kalmanChain. Python pre-validation in
tools/dev/validate_kalman.py (8 tests). New doc page html/kalman.html.

## [3.16.2] - 2026-08-13 - final documentation audit

Guide Part IV input tables gain a description column (881 arguments,
100% coverage after completing demo_shAnalysis).

## [3.16.1] - 2026-08-13 - CoastBufferKm default 300

Author decision on the live 6e table: the 300 km Chambers-style
coastal buffer becomes the oceanChain default (baseline +1.557 mm/yr,
in the published band); CoastBufferKm=0 reproduces the old numbers.

## [3.16.0] - 2026-08-13 - uniform fetch layout (BREAKING)

fetchSINEX -> fetchITSGSINEX; uniform on-disk layout: temporal
products under series/ (series/itsg/*, series/icgem/*, series/GAX/*),
static models under static/. fetchGAX dest now optional. Fetchers
warn once on pre-v3.16 data locations instead of re-downloading
silently - move old folders (itsg_series, itsg_daily, itsg_sinex,
itsg_background, icgem/) into the new layout. run_vdk_series fixed
(fetch rename + a latent version-helper typo caught by the first
bridge run).

## [3.15.1] - 2026-08-13 - guide: complete theory edition

Part I now starts from zero (chapter 0: mission, products, vocabulary)
and covers everything through v3.15 (chapters 21-26: VDK theory,
SINEX/normal equations, ocean chains, coastal leakage incl. the
one-step warning, hydro indices, daily NRT), plus a full reference
list and four computed theory figures from the validated experiments.

## [3.15.0] - 2026-08-13 - coastal-leakage controls

oceanChain gains CoastBufferKm (great-circle mask erosion; 300 km
cuts 54% of the gauss445 coastal leak, measured) and
RemoveLandLeakage (one-step forward modelling of all outside-mask
sources before the filter; >60% leak-bias reduction with 5%
ocean-mean fidelity in the CI experiment). Defaults off until the
machine acceptance re-baselines the published barystatic trend.

## [3.14.0] - 2026-08-13 - flood/drought indices

hydroExtremeIndex: GRACE-DSI with USDM-style categories, WSDI, and
the causal Reager storage deficit (full FPI with a precipitation
grid) - per grid cell or basin. Detrend policy and robust-sigma
behaviour quantified by pre-validation, not assumed.

## [3.13.0] - 2026-08-12 - VDK/VADER decorrelation

vdkApply implements Horvath et al. (2018) on the ITSG monthly SINEX
normals (fetchSINEX/readSINEX), signalVarianceKaula estimates the
cyclostationary signal model with an exact log-chi-square bias
correction, and run_vdk_series.m is the resumable batch driver for
the full-series run on another machine. tvANS relation documented:
same Wiener family, different inputs - formal monthly N vs empirical
stationary structure.

## [3.12.0] - 2026-08-12 - fetch family: SINEX and ITSG background

fetchSINEX (ITSG monthly normals, the only public per-month SINEX;
months required, one month ~460 MB) and fetchITSGBackground (monthly
background-model means, era-dependent palettes verified live; not the
AOD1B GAX split). Consistent naming across the family; one shared
robust download loop (fetchFileSet) and shared month validation.

## [3.11.0] - 2026-08-12 - obpChain, residual circulation separation, fetch fallback

obpChain delivers GravIS-style bottom-pressure fields (GSM + GAD,
GravIS filter order and reference window, land NaN) - one GAA step
apart from the barystatic oceanChain. eofSeparate splits residual
ocean circulation from noise (weighted EOF + North rule,
Python-prevalidated with the Marchenko-Pastur separability limit
stated); oceanChain gains SeparateCirculation=. httpFetch falls back
to websave on transport-level failures only. GAD filter-order note
documented; machine acceptance script shipped for the next bridge
session.

## [3.10.1] - 2026-08-12 - fetch robustness (ICGEM 429)

fetchGAX hardening: consecutive-failure cap, polite inter-download
pause, single capped retry on HTTP 429. Root cause of the bridge
hangs identified: ICGEM rate-limits bursts and httpFetch honoured the
server's Retry-After so faithfully that calls outgrew the tool window.

## [3.10.0] - 2026-08-12 - fetchGAX, full ocean restoration, API completeness

fetchGAX downloads the AOD1B GAA/GAB/GAC/GAD monthly means from the
GFZ ICGEM pages (2002 on, centre-independent). oceanChain gains the
GAAFolder ocean-mean subtraction completing the Chambers & Willis
(2010) restoration, with epoch coverage reported. API tables: blank
argument descriptions 616 -> 0 (convention lexicon as final pass +
26 functions with new help lines); chains_flow now shows all four
lanes including the fetchGAX feed.

## [3.9.0] - 2026-08-12 - oceanChain, Slepian application, gfc dot terms

oceanChain delivers the barystatic ocean-mean series (+1.49 +/- 0.02
mm/yr, +312 Gt/yr on COST-G RL02.1 with the ICE-6G_D ocean-floor GIA
lever of +0.89 mm/yr measured); the ocean mean is filter-invariant to
0.01 mm/yr and sigMon 0.0121 m is the honest post-separation noise
proxy. slepianProject adds the application half of slepianBasis
(cross-validated against an independent Python quadrature). ICGEM
'dot' secular lines are read as 'trnd' synonyms via the line parser.

## [3.8.10] - 2026-08-12 - NV convention, quantity "none", setup preferences

Name-value casing convention codified (Capitalized canonical for
arguments-block options, lowercase for legacy inputParser names and
quantity strings) with a regression test pinning the case-insensitive
tolerance of both mechanisms. quantity "none" gives a dimensionless
passthrough (kernel 1, no GM/R/kn), retiring the GM=R=1 workaround.
setup_shAnalysis now persists SeriesFolder/MasconFile/GravisFolder/
DDKFolder via setpref('shAnalysis', ...) alongside the session SHX_*
env vars.

## [3.8.9] - 2026-08-12 - Retry-After fetchers, API tables, V9 additions

httpFetch/httpRetryDelay give every toolbox download Retry-After-aware
retries with capped exponential backoff (the GravIS 503 case); listing
reads retry with backoff. Opt-in tests accept setpref("shAnalysis",...)
preferences besides SHX_* env vars. Guide V9 gains the standardChain
flow diagram; API reference tables now always carry sizes (n x 1 /
n x m fallback) and merge descriptions from help Inputs/Options
sections (missing descriptions cut from 775 to ~120, rest on the
roadmap).

## [3.8.8] - 2026-08-12 - validated chains as methods

gravisL2B (shared GravIS Level-2B correction core) plus one-call
greenlandChain (-225.6 Gt/yr, 32 s), antarcticaChain (-125.7 + per-basin
table) and twsChain (amplitude ratio 1.001, trend RMS 0.032 cm/yr vs
GravIS) - the executed guide V1-V8 validations with exchangeable inputs,
provenance reports, TrendGrid= re-use for sensitivity studies, and a
user-supplied OceanMask for the sigma_trend policy (must be false over
land: a bare latitude band verifiably shifts the answer by 5 Gt/yr).

## [3.8.7] - 2026-08-12 - Antarctica + TWS validation

Guide chapters V7/V8: the GravIS chain validated against Antarctica
(-125.7 vs AWI -146.9; the 14% is the map-estimator-vs-joint-inversion
method distance, proven by a 0.905 difference-pattern correlation with
the official TUD kernel grid) and terrestrial water storage (eleven
river basins, amplitude ratio 1.001, trend RMS 0.032 cm/yr after GIA -
documenting that the GravIS TWS product carries a GIA correction its
Technical Note omits). evalMask rejects |lat| > 90 polygon vertices
(catches [lon lat] GeoJSON handed to the [lat lon] toolbox convention,
which used to build silent phantom basins).

## [3.8.6] - 2026-08-12 - audit fixes

Twenty findings from an independent adversarial audit, fixed with
regression tests. Highlights: readMascon no longer returns raw days as
decimal years on CSR files (case-insensitive attributes, loud time-unit
errors, name-based grid orientation); 22 shipped-fixture assumes are
verifies; the real-series science test now fails a sign-flipped trend;
shReadGFC warns on truncation/corruption; kernelFactors validates Love
numbers; leakageCorrect names NaN input instead of 'diverged';
fetchLoveNumbers reads headerless GROOPS columns; series names populate
for headers without modelname; sensitivityKernel's 2-16% claim is scoped
to its 1-D validation (2-D: 1-42%, ordering reversed; full-covariance
path confirmed and pinned); doc gate checks HTML structure; the GravIS
span (2002-04..2023-02, n=217) is pinned beside every 2.8%.

All notable changes to shAnalysis. The version line in `Contents.m`
(read by `shLowLevel.version` and MATLAB's `ver`) is the single source of truth.

## [3.8.5] - 2026-08-11

### Fixed
- `html/shAnalysis.html`, the page a user reaches from `doc shAnalysis`,
  announced **v3.0.0** - eight releases stale. Nothing caught it because
  the version gate only compared pages that already carried a version,
  and this one carried an old one in prose. It now has an explicit
  version stamp and `doc_sync_audit` checks it; a negative test confirms
  the gate fires when the two disagree.
- `NOTICE` listed the GFZ TN-13 fixture as `TN-13_GEOC_GFZ_RL06.3.txt`.
  It ships as `RL06_3.txt` - the same underscore/dot confusion that kept
  `testStandardChain` filtered out for four releases.

### Audited, no change needed
- Every `shLowLevel.*` function named in the README exists; every path
  it names exists or is documented as generated output.
- Every fixture listed in NOTICE is present (after the correction
  above).
- No dangling cross-references in the in-file help of the 84 package
  functions and 3 classes.
- Version strings agree across Contents.m, CITATION.cff, CHANGELOG.md,
  apiReference.html, the guide cover and the overview page.

## [3.8.4] - 2026-08-11

### Fixed
- `testStandardChain` had been silently SKIPPING since v3.1.0. It asked
  for `TN-13_GEOC_GFZ_RL06.3.txt`; the shipped GFZ fixture spells the
  release with an underscore (`RL06_3`), unlike the CSR and JPL ones.
  The `assumeTrue` guard turned that typo into a filtered test, which in
  the summary looks exactly like a passing one - so the canonical
  pipeline entry point went unverified through four releases and every
  CI run. The fixture checks are `verifyTrue` now: a missing fixture is
  a failure, not a shrug. An audit of every fixture filename referenced
  in the suite found no other case.
- With the test running for the first time, CI immediately found an
  assertion inside it that had never been exercised: the GIA epoch check
  demanded `RelTol 1e-10` on a value that survives a gfc write/read
  round trip. Epochs are stored as decimal years in text, so the
  observed agreement is 5.3e-10 - the format's precision, not MATLAB's.
  Relaxed to 1e-8, which still catches any real error in the GIA
  scaling (those are of order 1 in relative terms). Nothing wrong with
  `standardChain` itself.

### Checked, not changed
- The workflow guide's demo-gallery figures were carried on the roadmap
  as "Edition-2 placeholders". They are not: all ten are real rendered
  figures from real data (the ITSG month, the DDK3 Wbd binary, the
  GRACE-FO minus GRACE difference), and all ten are present in
  `tools/dev/guide_assets/`. The roadmap entry was stale, like the
  COST-G SINEX fetcher removed in 3.8.1. Removed.

## [3.8.3] - 2026-08-11

### Added
- `setup_shAnalysis` gained `SeriesFolder=` and `MasconFile=`, which
  export `SHX_SERIES_FOLDER` and `SHX_MASCON_FILE` for the session and
  report them in `summary.testData`. Until now those variables were
  mentioned only inside the test files that read them, so nobody would
  have found them.
- The workflow guide gained an **Installation and data** chapter
  covering setup, the download levels, the persistent data folder, and
  both opt-in variables with a table of where the data comes from. Also
  documented on the setup page and in the README.
- `DryRun` reports what it *would* set without calling `setenv`, and a
  path that does not exist warns rather than failing silently.

### Notes
- Both variables are optional. Without them the suite runs complete and
  the two tests report as FILTERED, not as passing - the distinction
  matters, because a silently skipped test looks like a green one.
- `SHX_SERIES_FOLDER` is deliberately NOT wired to the persistent data
  folder: a routine acceptance run must never reach for a network or
  archive drive, so pointing at that data stays an explicit decision.
- MATLAB was unavailable for this change, so it is verified by the
  static gates and CI only.

## [3.8.2] - 2026-08-11

### Added
- Opt-in test of `readMascon` against a REAL mascon product, via
  `SHX_MASCON_FILE`. Verified on the JPL RL06.3Mv04 CRI file (0.5 deg,
  257 months, 46 MB), which reads correctly in 0.8 s.
- The test checks GEOGRAPHY, not dimensions. The synthetic fixture
  writes `lwe_thickness(lon, lat, time)` while the real JPL file writes
  `(time, lat, lon)` - a size check passes either way, and a transposed
  grid would sail through it. Greenland must LOSE mass over the GRACE
  era: measured -124 cm between 2003 and 2024, with the largest change
  at 76 N / 291 E (northwest Greenland), which is the right place.

### Documented
- The verified JPL layout, and that the reader permutes whatever order
  it finds to (lat, lon, time).
- Mascon latitudes are conventionally GEODETIC while this toolbox
  synthesises on GEOCENTRIC ones. The difference peaks near 45 deg at
  0.19 deg - about 21 km, or 0.4 of a 0.5-degree mascon cell. The help
  said "typically geodetic" before; it now says what that costs and
  where to convert.

## [3.8.1] - 2026-08-11

### Changed
- README rewritten. It still described `compat/` and `tests/legacy/`,
  both removed in v3.0.0, and its newest feature section was "New in
  v2.5" - nine releases behind. It now describes the current toolbox,
  the six documentation gates, the GravIS validation result, and a
  table of where each data source actually comes from. Cut from 404 to
  ~175 lines: the per-release history belongs in the CHANGELOG, which
  has it.

### Removed from the roadmap
- **COST-G SINEX fetcher.** There is no such source to fetch from.
  COST-G combines on the normal-equation level internally and publishes
  the combined SOLUTIONS through ICGEM, but does not distribute
  per-month SINEX normal equations or covariance matrices as a public
  product; Dahle et al. (2025) state that the variance-covariance
  information is not available for the combined solutions. The roadmap
  item traced back to a v2.5 note recording an AIUB 503 during a
  download attempt - a retry reminder that had hardened into a planned
  feature. For a full covariance use ITSG, which does publish monthly
  SINEX normal equations, or the GravIS VDK-filtered Level-2B products
  when the filtered result is what is wanted. Documented on the
  readSINEX page.

## [3.8.0] - 2026-08-11

### Added
- `shLowLevel.makeTutorials` (roadmap item 10): writes one Live Script
  per demonstration case into `tutorials/` - set up the path, run the
  case with figures visible, and point at the topic page and workflow
  guide. Open, press Run, change something.
- They are GENERATED from the demo registry, not hand-written.
  `demo_shAnalysis` is the single source of truth for what the toolbox
  demonstrates; a parallel set of curated tutorials would drift from it
  within a release, and `.mlx` is a binary zip, so the drift would not
  even show in a diff. Each tutorial says so in its own footer.
- Conversion to `.mlx` uses `matlab.internal.livecode.FileModel`, an
  internal API that is not in every release. When it is missing the `.m`
  files are still written - they are the useful artefact either way -
  and a warning explains the manual Save As route.
- New topic page `tutorials.html`, reachable from the Help browser.

### Fixed
- CI now sets `timeout-minutes` on the job (20) and on the MATLAB setup
  step (8). That step hung four times in one session, taking 5-10
  minutes against its usual 1.2 and each time needing a manual cancel.
  It now fails fast and visibly instead of sitting pending.

### Note
- Two bugs the acceptance machine caught in the generator:
  `repmat("x", 1, 40)` builds a 1x40 STRING ARRAY rather than a
  40-character string, so the padding trick that works for char produced
  a non-scalar file name; and `demo_shAnalysis("list")` PRINTS the case
  table as well as returning it, which would have spammed every
  generator run and every test.

## [3.7.0] - 2026-08-11

### Added
- `shLowLevel.sensitivityKernel`: a basin kernel that trades leakage
  against propagated GRACE noise explicitly (Swenson & Wahr 2002 - the
  construction behind the ESA CCI and GravIS gridded ice products),
  rather than by choosing a filter radius and hoping. Minimises
  leakage + Alpha * noise SUBJECT TO unit response over the basin,
  closed form via one Lagrange multiplier. No iteration and no stopping
  criterion, which is exactly its advantage over `leakageCorrect`:
  nothing about the answer depends on where you stop.
- Sweep `Alpha`, plot `info.leakage` against `info.noise`, take the
  L-curve corner. `Noise` accepts a full covariance, a sigma vector, or
  falls back to a degree-dependent default; a real covariance is what
  makes the kernel *tailored* rather than merely smoothed.

### Notes on getting it right
- The UNIT-RESPONSE CONSTRAINT is what makes the result an average.
  Without it the cheapest way to cut noise is to shrink the kernel
  towards zero: during development `info.gain` fell to 0.28 at
  Alpha = 0.1 and 0.001 at Alpha = 100, i.e. the "optimal" kernel
  measured almost none of the basin it was averaging - and the
  comparison against a Gaussian came out backwards for that reason.
- Measured benefit over a Gaussian at matched noise AND matched gain:
  **2% to 16%** less leakage across plausible far-field weightings.
  The largest margin comes with a high-degree weighting, which is not
  the intuitive ordering. The help says so rather than quoting a
  headline number.

## [3.6.0] - 2026-08-11

### Added
- `shLowLevel.estimateDegree1`: geocentre coefficients (C10, C11, S11)
  estimated from GRACE itself plus an ocean model, following Swenson,
  Chambers & Wahr (2008) - the method both GravIS and geogravL3 use.
  This removes the dependency on somebody having published a TN-13
  series for your exact Level-2 product and release, and guarantees the
  degree-1 terms are consistent with the solutions actually processed.
  The output struct matches `readTN13` exactly, sigmas included, so it
  drops into `addDegree1` unchanged. `kn` is required: degree-1 load
  Love numbers are frame dependent and are never assumed.
- Python-validated (`tools/dev/validate_degree1.py`): exact recovery of
  a known geocentre from a synthetic land/ocean world, 1.5-4% error at
  2 mm noise, a demonstrable bias when the ocean model is omitted, and
  a rising condition number on a degenerate ocean domain.

### Notes on three things the acceptance machine caught
- A CONSTANT nuisance column is carried beside the three patterns. The
  ocean residual generally has a degree-0 component (the observed field
  is degrees 2+, and any mass imbalance between data and ocean model is
  an offset), and without a constant to absorb it that offset lands on
  C10, which has a large ocean mean: a **153% error** before the fix.
- The design matrix is column-equilibrated before `cond` is reported.
  The constant column has a completely different scale from the basis
  patterns, so an unscaled condition number reports the units rather
  than the geometry - 3.8e7 on a problem whose geometry is fine. After
  equilibration: 1.3 for a global ocean, 58 for a polar-only one.
- `addDegree1` REQUIRES sigma fields, so the first version was not the
  drop-in its own help text claimed. Formal sigmas now come from the
  ocean-fit residual propagated through the least-squares solution.

## [3.5.2] - 2026-08-11

### Fixed
- `leakageCorrect` gained `ResidualRegion=` (default: the `Mask`). The
  discrepancy principle added in 3.5.0 measured the residual GLOBALLY,
  and with a regional mask that can never reach the noise level: the
  model describes one region while the data contains Antarctica,
  Alaska and global hydrology. On the GravIS Greenland case the
  residual was 0.0085 globally against 0.0008 near the mask, with a
  noise level of 0.0024 - so the principle silently never fired and
  every run stopped at `MaxIter`. `info.residualRMSGlobal` now exposes
  the gap; a large one means unmodelled signal elsewhere.

### Measured
- The GravIS Greenland comparison, rerun with a real stopping criterion:
  **-224.6 Gt/yr** against a published -231.1, i.e. **2.8%**. This
  replaces -227.4 (1.6%), which came from stopping at an arbitrary
  iteration count. The closer number was a coincidence of where the
  iteration happened to be; a result that depends on an arbitrary
  choice is not a result.
- The noise level must match the quantity being inverted. The
  open-ocean RMS of a TREND field is 0.0024 m/yr, but most of that is
  real barystatic sea-level rise, not error - using it stops after 4
  iterations and gives -201.0 Gt/yr, 13% low. The trend's noise is the
  monthly noise propagated through the fit, sigma_monthly / sqrt(Sxx) =
  0.0115 / sqrt(8353) = 0.000125 m/yr, nineteen times smaller. That
  stops at 82 iterations and gives the -224.6 above.

## [3.5.1] - 2026-08-11

### Added
- `shLowLevel.oceanRMS`: area-weighted RMS of a field over the OPEN
  ocean - ocean points more than `MinDistanceKm` (default 1000) from the
  nearest non-ocean point. Far from land a GRACE field should contain
  almost no real signal, so what remains is error; this is the standard
  noise metric processing centres quote, and the value `leakageCorrect`
  needs for `NoiseLevel`. Without it, v3.5.0's discrepancy principle had
  no natural input.
- The ocean mask is USER-SUPPLIED, deliberately. Base MATLAB's
  `coastlines` data set is not present in every installation (it is
  absent on the acceptance machine, which is why `plotSHMap` carries a
  fallback), and a wrong mask silently changes the number.
- Area weighting is on by default: an unweighted RMS over a lat/lon grid
  over-counts the polar rows. On white noise the weighted and unweighted
  values agree, which is exactly why the difference goes unnoticed until
  the field has structure - the test pins both cases.
- Python-validated (`tools/dev/validate_oceanrms.py`): the erosion moves
  the boundary by exactly d/R against an analytic spherical cap, and the
  weighted mean of cos^2 over the sphere comes out 0.6666 against 2/3.

## [3.5.0] - 2026-08-11

### Fixed (correctness of a shipped result)
- `leakageCorrect` solves an ill-posed inverse problem and therefore
  SEMICONVERGES: the error against the truth falls, reaches a minimum,
  then rises as the iteration begins to fit noise - while the residual
  keeps shrinking. The previous stopping rule chased a small solution
  step, which is exactly wrong. Measured on the reference problem
  (`tools/dev/validate_stopping.py`): the final solution is **361x**
  worse than the best one, `Tol = 1e-3` stops **89x** past the optimum,
  and the shipped default `Tol = 1e-4` never triggers at all.
- `NoiseLevel=` enables the discrepancy principle (Morozov): stop once
  the residual reaches the noise level of the data, since fitting more
  closely than the noise is fitting noise. It lands within 2% of the
  optimum. `Tau=` (1.2) is the safety factor; 1.2-1.5 is best, 1.0
  slightly overfits. The natural estimate for `NoiseLevel` is the
  open-ocean RMS of the field, which is what processing centres use.
- On a noisy version of the reference disc, verified on the acceptance
  machine: the discrepancy principle stopped after 2 iterations and was
  **4.3x closer to the truth** than the unregularised run, which took
  239.
- `info.stoppedBy` ("discrepancy" | "step" | "maxIter" | "zeroField")
  plus `residualRMS` and `noiseLevel` make the regularisation state
  inspectable. Without `NoiseLevel` a warning states that the result
  depends on `MaxIter`.

## [3.4.1] - 2026-08-11

### Documented
- The GravIS Greenland comparison closes to **1.6%** once the filter is
  declared correctly. Dahle et al. (2025, Sect. 2.2.1) specify the
  basin-average method: spectral masking, then a Wiener optimal filter
  approximately equivalent to a Gaussian of 4 deg latitude half-width,
  then conversion to surface mass, then least-squares adjustment. The
  forward model is filtered IDENTICALLY to the observations. The inputs
  are genuinely unfiltered Level-2B coefficients, so `Filter="none"`
  looked right and was not: declaring `Filter="gauss445"` moved the
  trend from -234.9 to -227.4 Gt/yr against a published -231.1, turning
  a 1.6% overshoot into a 1.6% undershoot. It also drifts less with
  continued iteration (2.0 Gt/yr over 300->900 steps against 2.5),
  because the filter regularises the inverse problem.
- The same paper specifies the mask: 1 until 200 km outside the
  grounding line, tapering to 0 by 600 km - `basinKernel(BufferKm=200,
  TaperKm=400)`, not a hard outline.
- **VDK**: it is DDK with the filter matrix rebuilt from each MONTH's
  formal error covariance, i.e. a per-epoch usage of `designFilter` with
  `Noise=`. What the toolbox lacks is the data, not the method - monthly
  full covariances are not distributed with Level-2 products, and for
  COST-G they are not available at all. Documented on the designFilter
  page with the two practical routes (GravIS VDK-filtered Level-2B
  products, or a SINEX normal-equation covariance). Note the GravIS ice
  basin averages do not use VDK at all.

## [3.4.0] - 2026-08-11

### Added
- `shSeries.removeAlias`: fits a tidal-alias harmonic (S2, 161 days by
  default) jointly with bias, trend, annual and semi-annual and
  subtracts only that harmonic - the correction GravIS applies to its
  Level-2B products. Across the GRACE/GRACE-FO boundary the nodal
  planes are not aligned, so a FIXED 100 degree phase offset applies to
  the later mission (Landerer et al. 2020). The offset adds no free
  parameters and ignoring it mis-estimates the amplitude badly
  (validated in `tools/dev/validate_alias.py`).
- Guide chapter "Validation against GravIS": the complete worked
  comparison against the published Greenland basin averages - the
  reference and why it must be recomputed over the span actually used,
  all four Level-2B corrections, the basin average, the results table,
  and what each step is worth.

### Measured
- Removing the S2 alias moves a twenty-year Greenland trend by
  **0.2 Gt/yr**, i.e. nothing: a 161-day harmonic is very nearly
  orthogonal to a linear trend over two decades. It remains a real
  correction for the monthly series. Recorded because it was expected to
  explain part of the residual gap and did not.

## [3.3.1] - 2026-08-11

### Fixed (documentation)
- `leakageCorrect`: the mask must cover EVERY region that can hold mass,
  not only the one being measured. A target-only mask tells the
  iteration that mass exists nowhere else, so neighbouring signal is
  forced into the target and the result is biased high. Validated
  against the published GravIS Greenland basin-average series (COST-G
  RL02, -231.1 Gt/yr over the matching span, all four GravIS
  corrections applied to the same Level-2 input):

  | mask | Gt/yr | vs published |
  |---|---|---|
  | none (naive grid integral) | -170.3 | -26% |
  | Greenland only | -259.8 | +12% |
  | union with Canadian Arctic, Iceland, Svalbard | -242.5 | +5% |

  The neighbours absorb -112 Gt/yr in the union solution, and it
  converges faster. No API change: `Mask=` already accepts any union -
  the error was in how it was used, which is exactly why it needed
  saying in the help rather than fixing in code.

## [3.3.0] - 2026-08-11

### Added
- `shLowLevel.readSHM`: the GRAVIS/GRACE SHM format - a YAML header
  followed by `GRCOF2` (a field) or `GRDOTA` (a rate in 1/yr) records,
  gzip transparent, GM and the reference radius taken from the header.
  GravIS Level-2B products - monthly solutions, mean fields, the
  ICE-6G_D (VM5a) GIA model - are a major public data source the
  toolbox could not read at all. A `GRDOTA` result feeds
  `standardChain(GIA=)` directly, which is what it always wanted.
  Python-validated first (`tools/dev/validate_shm.py`).
- Fixtures for both record types, and the GravIS Greenland drainage
  basin geometries, under CC-BY-4.0 with attribution in NOTICE.

## [3.2.2] - 2026-08-11

### Fixed
- `standardChain` stopped with "No TN-13 entry within 0.050 yr" whenever
  the correction tables trailed the solutions - which they always do,
  since TN-13/TN-14 are published weeks after the monthly fields. On a
  current 257-month ITSG series the two newest epochs were uncovered and
  the whole chain failed. Uncovered epochs are now dropped and the fact
  recorded in `rep.steps`; `OnMissing="error"` restores the old
  behaviour and `Tolerance=` is settable. Dropping beats the
  alternative of keeping them, which would splice UNCORRECTED months
  onto corrected ones - a step in the series exactly where people look
  for the newest signal.
- `shSeries.read` / `fromFolder` treated `writeGFC`'s
  `<file>.gfc.provenance.json` sidecars as solutions: the read pattern
  has to be loose enough for `.gfc.gz`, so `*.gfc*` matched them and a
  folder written BY the toolbox could not be read back BY the toolbox.
- `shCoefficients.write` gained `Sidecar=`, which only the low-level
  `writeGFC` had, so class-API users could not turn the sidecar off.

### Notes
- All three were found by running the toolbox against a full 24-year
  ITSG series (257 monthly n96 solutions, 2002-2026) rather than against
  fixtures. The suite is fixture-bound by necessity; the failures it
  cannot see are the ones that need real data of real length.

## [3.2.1] - 2026-08-11

### Added
- `tests/testScience.m`: regression against values published OUTSIDE the
  toolbox - WGS84 and GRS80 J2 from the defining constants, the Gegout97
  (PREM) load Love numbers including the CM-frame `k'_1 = 0`, the
  closed-form EWH kernel of Wahr et al. (1998) evaluated with the
  shipped Love numbers, the GRACE-minus-SLR C20 discrepancy, TN-13
  geocenter amplitudes for all three providers, and the Gaussian
  half-weight relation. The existing suites check that the code does
  what the code intends, and stay green if a formula is consistently
  wrong; these have somewhere to fail. Verified that the kernel test
  catches both a missing `rho_water` (factor 1000) and a `k_n` sign
  error.
- The trend regression is opt-in via `SHX_SERIES_FOLDER`, because a
  trend needs a monthly series that is far too large to ship. It
  deliberately does NOT read the persistent data folder, so a routine
  acceptance run never touches a network or archive drive.

### Fixed
- Test cleanups no longer throw from `onCleanup` destructors. `d =
  tempname` invents a NAME, so a test whose code path did not reach the
  `mkdir` left `rmdir` with nothing to remove: every CI log carried a
  destructor warning that MATLAB cannot attach to any test, and which
  can mask the real failure that ended the test early. All 30 sites now
  use `tests/rmIfFolder.m`, and one genuinely dead variable in
  `testRobustness` (a `tempname` that was never used for anything) is
  gone.

## [3.2.0] - 2026-08-11

### Added
- `shLowLevel.leakageCorrect`: iterative forward modelling of filter
  leakage and attenuation. Finds the mass field whose filtered image
  matches the observation, using only the filter - no external signal
  model. `Mask=` confines the solution to where mass can exist, which is
  both better conditioned and the variant that removes leakage rather
  than redistributing it: on a synthetic disc with an exact mask it
  recovers 0.9998 of the truth and leaves exactly zero outside.
- `shLowLevel.gridScaling`: per-pixel scaling factors from a model
  series pushed through the same chain. Amplitude-invariant to 1e-15 -
  the factors describe the model's PATTERN, not its scale.
- Both implemented and validated in Python
  (`tools/dev/validate_leakage.py`, a compact numpy SH port whose
  analysis/synthesis round trip is exact to 4e-16 and whose Gaussian
  weights match `shGaussianWeights` to 2.7e-11) BEFORE the MATLAB port.
  The validation caught two design errors before any MATLAB was written:
  a scaling test that was exact by construction and therefore validated
  nothing, and a test cap so large the filter barely touched it.

### Two contracts that are easy to get wrong
- Convergence is judged on the CHANGE OF THE SOLUTION, not the residual.
  A masked problem is inconsistent - no field confined to the region
  reproduces an observation with energy outside it - so the residual
  plateaus at a nonzero floor while the solution is converged. The first
  implementation stopped on the residual and reported failure on exactly
  the case the mask exists for.
- `gridScaling` returns NaN where the model carries no signal instead of
  a ratio of two numerical zeros, and `info.kMedian` summarises the
  pixels the model gives mass to. Over all finite pixels the median is
  dominated by pure-leakage pixels, whose `k = 0` is correct but is not
  the basin scaling factor anyone is looking for.

## [3.1.4] - 2026-08-11

### Added
- `shLowLevel.safeMove`: the `.part` -> target swap every fetcher ends
  with, now with verification and exponential-backoff retries
  (0.25/0.5/1/2/4 s). Windows antivirus and cloud-sync clients open a
  just-written file to scan it and hold it briefly; a plain `movefile`
  hits that window and reports a download failure for a file that
  downloaded perfectly. Each attempt checks that the destination exists
  and the source is gone rather than trusting the status flag, because
  synced and network volumes have been observed reporting success early.
  All six call sites in fetchICGEM (2), fetchITSG, fetchTN,
  fetchLoveNumbers and fetchDDK go through it.
- `shLowLevel:safeMove:locked` names the usual cause and the two fixes
  (exclude the data folder from on-access scanning, or move it off the
  synced drive) instead of surfacing a bare OS message.

## [3.1.3] - 2026-08-11

### Added
- `tools/doc_sync_audit.py`, a sixth quality gate, wired into CI before
  the MATLAB setup step. The five existing gates were all green while
  the API reference listed 5 of 12 `fetchICGEM` options, eleven help
  pages were unreachable from the Help browser, the v3.1.1 tag reported
  3.1.0 and the guide advertised a call that threw - none of that was
  detectable automatically. The gate checks doc snippets against the
  parsed contracts (including option VALUE types, which is the class a
  name-only check misses), API-reference freshness, `helptoc.xml`
  reachability, version consistency, help placeholders and defaults, and
  a narrative-coverage floor. Every check is verified by deliberately
  breaking the repository and confirming it fires.
- `tools/dev/README.md`: gate order, regeneration order, the SIGPIPE
  trap, and the guide-asset recovery note.

### Fixed
- `fetchITSG` help claimed `Nmax (96)` unconditionally. The default is
  NaN, which resolves to 96 for monthly and 40 for daily solutions, and
  120 is also accepted for monthly - the help listed neither.
- `seaLevelFingerprint` documented `Tol` as `1e-8 * |eustatic|`, mixing
  the option's value with its effect; the default is 1e-8 and the
  tolerance is relative.
- `vceRescale` help wrote `round(2/3*Lmax)` where the arguments block
  says `round(2/3 * idx.Lmax)`.
- `shCoefficients.mtimes`/`uminus` and `shClimatology.withNote`/
  `fromCoef` were documented only in the generated API reference.

## [3.1.2] - 2026-08-11

### Added
- Narrative documentation for the v3.x features that existed only in the
  generated API reference: new help pages `standardChain.html`,
  `designFilter.html` and `icgemSeries.html`, plus sections for
  `poleTideConvert` (referenceSystems), `synthesisPoints` (shSynthesis),
  `listITSG` (fetchITSG) and `fetchLoveNumbers` (readLoveNumbers). All
  reachable from `helptoc.xml` (46/46 pages).
- Workflow guide Edition 5: the ICGEM time-series workflow and why
  `Mode="auto"` fetches one archive rather than 300 files, the standard
  chain and why its order is not negotiable, custom filter design, and a
  section on what real provider files actually contain (FORTRAN
  D-exponents, the ICGEM 2.0 column order, ragged record groups).

### Fixed
- The guide's figures were read from a container path that does not
  survive a session, so the PDF was not reproducible and `make_figs.py`
  could only regenerate 3 of the 10. The assets were recovered from the
  shipped PDF and now live in `tools/dev/guide_assets/` in the repo.
- 58 name-value options across 23 entities were "documented" as `see
  arguments block`: `help` showed nothing while the generated API
  reference showed size, type and default. All replaced with real
  descriptions; pinned to zero by `testHelpHasNoPlaceholders`.
- Four help defaults disagreed textually with their arguments blocks
  (`synthesisMatrix.NLat/NLon`, `tvANSFilter.VCEMinDegree`,
  `vceRescale.MinDegree`).
- `fetchICGEM` Outputs help never mentioned `info.mode`, added in the
  series work, nor that bulk selections concatenate their file lists.

## [3.1.1] - 2026-08-11

### Added
- `fetchICGEM` fetches TIME SERIES: temporal-catalogue rows (from
  `listICGEM(Type="temporal")`) download a whole monthly series into
  `<dataFolder>/icgem/series/<group>_<center>_<series>/` - per file
  (resumable, throttled, each file verified before swap; `Files=`
  filter, `FileList=` injection for subsets/mirrors). DEFAULT is the
  server's whole-series ZIP in ONE request (`Mode="auto"`; the rate
  limiter punishes hundreds of per-file requests), with automatic
  per-file fallback; `Mode="archive"|"files"` force either. `Type=`
  mirrors listICGEM so numeric/name selection works on either
  catalogue; the result folder feeds `shSeries.fromFolder` and
  `standardChain` directly.

### Fixed
- `fetchICGEM` bulk selection of temporal series: the multi-selection
  loop assumed one file per row and crashed assigning a 283-file
  series into `strings(1,K)` - AFTER the download had succeeded. File
  outputs are now collected per selection and concatenated; `info`
  carries a uniform `mode` field ("model"|"archive"|"files") across
  all paths; the summary reports selections and files separately.
- `shSeries.filter("tvANS", ...)` accepts and forwards `Shrinkage`,
  `VCEMinDegree` and `VCEBands`. The workflow guide has advertised
  `ts.filter("tvANS", Blocks="auto", VCEBands=[0 16 33 61])` since
  Edition 2; the class method rejected it (`MATLAB:TooManyInputs`), so
  banded VCE was reachable only through the low-level entry point. The
  defaults stay in `shLowLevel.tvANSFilter` - `[]` means "do not
  override" - so there is exactly one home for each default.
- Documentation metadata brought back in sync with the code: `Contents.m`
  is at 3.1.1 (the v3.1.1 tag shipped a 3.1.0 version line, so
  `ver('shAnalysis')` under-reported), `CITATION.cff` follows, and the
  `[3.1.0]`/`[3.0.1]`/`[2.7.0]` sections are dated instead of
  "Unreleased". `Contents.m` no longer advertises the `compat/` folder
  and the legacy v1 suite, both removed in v3.0.0, and its first line is
  now a short product name (MATLAB's `ver` printed a truncated sentence).
- `apiReference.html` regenerated: it predated the series work and listed
  5 of the 12 `fetchICGEM` options. `make_apiref.py` now parses the
  version from `Contents.m` instead of carrying a hardcoded string.
- `helptoc.xml` reaches all 43 help pages (11 were unreachable from the
  Help browser) and its labels no longer name superseded versions;
  `shAnalysis.html` is a v3 page again instead of describing `compat/`.
- `shCoefficients.disp`, `shSeries.disp` and `shClimatology.disp` have
  help text; `help_audit.py` no longer exempts `disp`.
- `shReadGFC` bulk parser survives ragged record groups: EIGEN-5S/5C
  carry a single gfc line with a trailing epoch among thousands of
  uniform ones, which silently misaligned the rectangular sscanf and
  requested a (date x date) coefficient matrix. Groups are now checked
  for rectangularity (rows out == lines in), split by numeric width
  when ragged, and guarded by an n/m integer/bound sanity net; dirty
  groups still fall back to the line parser.

## [3.1.0] - 2026-08-10

### Fixed
- `shReadGFC` ICGEM 2.0 acos/asin column order corrected to the
  real-world layout `... sigC sigS t0 t1 period` (verified against
  CNES_GRGS.RL05MF). The previous parser assumed period-first and
  MIS-PARSED such files (period = a date code, t1 = 1.0) - a
  correctness bug independent of, and older than, the speed problem.
- `shReadGFC` parses variable-term files (GRGS mean fields, ICGEM 2.0)
  in bulk too: group-wise sscanf per record key, vectorized epoch
  conversion, vectorized variableTerms assembly (the per-element
  struct growth was O(N^2)). `icgemDate2Year` is pure arithmetic now -
  the datetime/calendarDuration construction cost ~1 ms per call and
  was invoked per record. A 73 MB CNES_GRGS mean field verification
  went from tens of minutes (the second reported "stall") to seconds;
  dirty records still fall back to the authoritative line parser,
  which itself now assembles variableTerms vectorized.
- `shReadGFC` fast path accepts FORTRAN D-exponents (EIGEN-6C4 switches
  from e to D serialization at degree 371): normalized to E after the
  key strip, matching str2double semantics. Previously such files fell
  back to the legacy line parser - minutes for a 178 MB model, which
  presented as fetchICGEM "stalling" during download verification.
  CI exposed the deeper bug: str2double returns NaN for D-exponents,
  so the legacy parser had silently corrupted such files to NaN above
  the switch degree - both paths now normalize and agree.
- `fetchICGEM` bulk mode ("all", index vectors) no longer stalls after
  the first file: the ICGEM server rate-limits rapid requests (HTTP
  429 / tarpit). Bulk fetching now throttles between models (`Pause=`,
  3 s), retries 429/timeouts with 30/60/120 s backoff (`Retries=`),
  prints a [k/K] counter with per-file size and timing, continues past
  failed models with a summary instead of aborting, and honours
  `Quiet=`. Interrupted runs resume (present files are skipped).

### Changed
- `shReadGFC` is ~100x faster on large static files: bulk parsing
  replaces the per-line fgetl/str2double loop (28.6 s -> 0.21 s at
  n720 measured on PCWIN64; EGM2008-class n2190 in 1.7 s instead of
  minutes). Variable-term files (gfct/trnd/dot/acos/asin) keep the
  proven line parser; both paths verified struct-identical on all
  fixtures and guarded by an equivalence test.

### Added
- `shLowLevel.standardChain`: the canonical GRACE post-processing chain
  (read folder -> TN-14 C20/C30 -> degree-1 -> optional GIA trend ->
  Gaussian/DDK/custom-W filter) as one correctly ordered call with a
  step-by-step provenance report; explicit-file overrides for
  reproducible pipelines.
- `shLowLevel.designFilter`: DDK-class anisotropic filter
  W = (N + Alpha*inv(S))^-1 N per order block, from formal sigmas +
  Kaula rule or full covariances (buildNoiseCov/buildSignalCov);
  output in the readDDK block format (drops into applyDDK and the
  class methods unchanged). Python-validated with pinned references.
- Workflow guide version stamp is generated from Contents.m (the PDF
  title claimed v2.5 since the beginning).

## [3.0.1] - 2026-08-10

### Added
- `tools/help_audit.py`: documentation completeness gate, run in CI
  before the test suite. Every public function and method must document
  every positional input, every option WITH its default, and every
  output with size/type annotations, plus an example. 328 findings
  fixed across the tree to reach zero; the gate keeps it there.

## [3.0.0] - 2026-08-10 - DOI: 10.5281/zenodo.21876348

### BREAKING
- Namespace renamed `+shx` -> `+shLowLevel`: every call site changes
  from `shx.fun` to `shLowLevel.fun`; error identifiers from `shx:*`
  to `shLowLevel:*`. Mechanical migration: replace `shx.` and `shx:`.
- `compat/` (v1 wrappers) and the legacy v1 suite are removed for good.

### Added
- `shLowLevel.listITSG`: numbered catalogue of the TU Graz server
  (releases x monthly n60/n96/n120 x daily), local-mirror mode.
- `fetchITSG`: `Release=` override (no more silent 2018/operational
  mixing), `months = "all"`, `Catalog=` selection by catalogue row,
  `BaseURL=` mirror, n120.
- `listICGEM` numbered; `fetchICGEM` accepts row indices, name vectors,
  and `"all"`.
- `setup_shAnalysis`: `DataFolder=` (applied before any fetcher) and
  `FetchITSG = "all"`.
- `shLowLevel.fetchLoveNumbers`: load/deformation Love numbers from the
  GROOPS collection (TU Graz), safe-swap + parser.
- `shLowLevel.synthesisPoints`: pointwise potential/disturbance/anomaly
  at arbitrary (lat, lon, r) incl. upward continuation; Python-pinned.
- Generated API reference page `html/apiReference.html` (inputs,
  options with defaults, outputs for every public function/method).

## [2.7.0] - 2026-08-10

### Added
- `shLowLevel.poleTideConvert`: C21/S21 conversion between the IERS2010 and
  IERS2018 (secular pole) mean-pole conventions, solid + ocean pole
  tide, overridable coefficients; raw (C, S, epoch) and object forms.
  Python-validated (identities exact, dS21 trend to < 1% of the
  dominant term).
- `Proxy=` option in all four fetchers and `setup_shAnalysis`:
  per-call proxy via matlab.net.http (base MATLAB) for institutional
  networks; websave path continues to honour MATLAB Web Preferences.
- Provenance JSON sidecars (`<file>.provenance.json`: tool version,
  MATLAB release, metadata) on `writeGFC`, `writeGrid`,
  `writeAnimation`; `Sidecar = false` disables.
- `writeGrid` netCDF output is CF-1.8 complete (standard_name, axis,
  coordinates, long_name, Conventions/title/source/history globals);
  the source stamp is dynamic (was hardcoded "v2.4").

## [2.6.0] - 2026-08-10 - DOI: 10.5281/zenodo.21871299

### Added
- Comparison suite: `shLowLevel.compareSolutions` / `shLowLevel.compareSeries`
  aggregators (also `g.compare` / `ts.compare`) over new standalone
  metrics `diffSpectrum`, `spatialStats`, `nashSutcliffe`,
  `effectiveCorr` (AR(1)-corrected significance), `threeCorneredHat`
  (N >= 3), and `shLowLevel.taylorDiagram`. All numerics Python-validated.
- GitHub Actions CI (`ci/shanalysis-ci.yml`); full suite green on
  Linux and Windows.

### Fixed
- `writeAnimation`: platform-aware VideoWriter profile (.avi portable;
  MPEG-4 unavailable on Linux now errors clearly).
- `shDegreeRMS` help documented fields that did not exist
  (`n`/`amp` -> `degree`/`degAmplitude`/...).
- Demo provenance line now generated from `shLowLevel.version`.

## [2.5.1] - 2026-08-08

### Added
- `Update=` option in all four fetchers (safe, parse-verified swap;
  TN-13/TN-14 grow monthly upstream); `BaseURL=` mirror-folder mode in
  `fetchTN`; forwarded through `setup_shAnalysis(Update=true)`.
- `shLowLevel.version`: toolbox metadata parsed from `Contents.m`.

### Fixed
- `applyDDK` truncates Lmax-120 filter blocks to the field nmax
  (standard n60/n96 use; previously errored).
- `shLowLevel.pctile` accepts vector percentiles.
- `setCoefficient` initializes both sigma stacks (pairing invariant);
  a lone sigmaC used to break shSeries stacking.

## [2.5.0] - 2026-08-07

### Added
- Exact constrained tvANS posterior sigmas (the pre-2.5 formula
  UNDERESTIMATED; documented); basin sigmas include the deterministic
  model contribution.
- Kendall AR(1) correction in `fitDeterministicModel`.
- `shLowLevel.readLoveNumbers` (layouts, frames CE/CF/CM, pchip in log(1+n)).
- `setup_shAnalysis` one-call setup; `shLowLevel.fetchTN`.
- Generated 69-page API reference (Part IV) with executable examples
  (`docs/apiExamples.json`, `testAPIExamplesRun`).
- Real-file validation: CSR/JPL/GFZ TN-13, GSFC TN-14, DDK Wbd
  binaries, ITSG monthly/daily, 460 MB operational SINEX streaming.

## [2.4.2] - 2026-08-07

- MIT LICENSE file (Matthias Weigelt); every help text and doc page
  closes with the attribution statement.
- `plotSHCoeffTriangle` difference mode: sine sectorals S_nn no longer
  blanked (the S wing was one column narrow).
- `shLowLevel.listICGEM(Type="temporal")`: full ~70-series catalogue
  (was 3 release-note rows) + `Series=` listing single downloadable
  files.
- Full-sine-wing triangle difference plots; robust cache-speedup test;
  DDK reader; ICGEM catalogue; persistent data folder.

## [2.4.1] - 2026-08-07

### Added
- Triangle plots without the centre line; spectrum plots on a LINEAR
  degree axis (log y kept).
- `plotSHSpectrum` `Quantity=` amplitude | rms | variance |
  cumamplitude | cumrms | cumvariance; order-domain plots via
  `shLowLevel.shOrderRMS` (the striping axis; marginals tested against
  `shDegreeRMS`); cumulative variance/RMS fields added to
  `shDegreeRMS`.
- `shLowLevel.version` - toolbox metadata (name, version, date, root)
  parsed from `Contents.m`.
- `shLowLevel.fetch*` take `Update=true` for a safe, parse-verified
  refresh of existing files (TN-13/TN-14 grow monthly upstream).

## [2.4] - 2026-08-07

### Added
- Visualization: `shLowLevel.plotSHMap` / `g.map` (divergent map,
  coastlines, Hammer projection; `plotSHMap` was REMOVED again in
  3.32.0), `shLowLevel.plotBasinSeries` (sigma band, gaps, trend),
  triangle difference mode (`RefC`/`RefS`), `shLowLevel.plotCovariance`
  (block boundaries), `plotSHSpectrum` Kaula + crossover overlays,
  `shLowLevel.writeAnimation` (MP4, fixed robust scale).
- `shLowLevel.errorMap` - analytic sigma maps from full covariances
  (Cholesky, cross-checked against `mcPropagate`).
- `shLowLevel.eofAnalysis` - EOF/PCA modes as shCoefficients + unit PCs.
- `shLowLevel.basinScaling` - forward-modelled gain factors
  (struct | matrix | handle operators).
- `shSeries.trendBreaks` - hinge breakpoints with F-test (betainc-based
  p-values, no toolbox; null calibrated at 5.1%/5%).
- `shLowLevel.shFanFilter` / `g.fan` / `ts.fan` - Han degree x order
  Gaussian.
- `shLowLevel.combineCenters` - per-(center, month) VCE combination with
  partial redundancies, robust block-median option, inter-center
  correlation diagnostic, posterior sigmas.
- `shLowLevel.seaLevelFingerprint` - elastic sea-level equation (mass
  exactly conserved; near-field fall / far-field excess validated).
- `shLowLevel.writeGrid` - CF-style netCDF export (roundtrip-tested).
- Reference systems: `shLowLevel.normalFieldCS` (even zonals COMPUTED
  from WGS84/GRS80 defining constants, matching NIMA TR8350.2 to all
  published digits), `g.subtractNormalField` (auto-rescaled),
  `shLowLevel.rescaleGMR` / `g.toReference` (exact (GM, R) conversion;
  field invariance verified); arithmetic guards GM/R mismatches.
- `demo_shAnalysis` - selectable case registry (D01..D16,
  "list"/"core"/"all"/subset, `Visible=` for headless runs); rendered
  gallery with explanations in the workflow guide PDF.
- `shLowLevel.fetchITSG` / `shSeries.fromFolder` - on-demand ITSG
  download (websave, release routing, gap-aware) + folder loading;
  demos D01-D06 use real data when present, D12-D14 stay synthetic by
  design (known-truth recovery).
- `shLowLevel.pctile` - percentile without the Statistics Toolbox (an
  audit found `prctile` had slipped into two plot functions; fixed).

## [2.3] - 2026-08-07

### Added
- New synthesis/analysis quantities in `shLowLevel.kernelFactors`:
  `surface_density` [kg/m^2] R rho_ave/3 (2n+1)/(1+kn),
  `bottom_pressure` [Pa] g0 * surface density (OBP),
  `deformation_up` [m] R hn/(1+kn) elastic vertical,
  `gravity_gradient_rr` [1/s^2] (GM/R^3)(n+1)(n+2) (T_rr).
- `Height` option: upward continuation (R/r)^p to satellite altitude.
- `shLowLevel.shSynthesisDeformation` / `g.deformation` - up/north/east
  elastic load deformation (the GNSS comparison); grid and station-list
  modes; exact dPbar/dphi via `shLowLevel.legendreALFDeriv` (frozen
  validated identity, ~5e-10 against numerical gradients).

## [2.2] - 2026-08-07

All rows Python-validated before the MATLAB implementation.

### Added
- `shLowLevel.basinKernel` - basin kernels from polygons/masks/functions
  (buffering + spectral taper).
- `shLowLevel.slepianBasis` - Slepian localization (regional analysis).
- `shLowLevel.readDDK`, `shLowLevel.applyDDK`, `g.applyDDK`,
  `ts.applyDDK` - DDK anisotropic decorrelation filters (native binary
  Wbd support + Nmax truncation in 2.2.1).
- `ts.removeGIA`, `clim.removeGIA` - GIA correction (user-supplied rate
  models).
- `ts.climatology(ARCorrect=true)` - AR(1)-corrected trend/coefficient
  sigmas.
- `shLowLevel.mcPropagate` - Monte-Carlo sigma propagation (independent
  or full SINEX covariance).
- `shLowLevel.readMascon` - JPL/CSR mascon netCDF reader.
- `shLowLevel.geodetic2geocentric`, `shLowLevel.geocentric2geodetic`,
  and `LatType="geodetic"` in the synthesis/analysis entry points.
- `shLowLevel.shSynthesis(..., MaxMemGB=4)` - latitude-banded streaming
  makes nmax 2190 real on ordinary RAM.
- `shLowLevel.tvANSFilter(..., VCEBands=[0 16 33 61])` - per-order-band
  VCE.
- `shLowLevel.readSINEX(..., Only="estimate")` - streaming estimate
  block of multi-100-MB SINEX in seconds.

## [2.1] - 2026-08-07

### Added
- `shCoefficients.analysis` - SH ANALYSIS: gridded or scattered data ->
  Stokes coefficients (rings: exact fast per-order solver; scattered:
  least squares + Kaula).
- `addDegree1` - TN-13 geocenter insertion (with
  `shLowLevel.readTN13`), completing the GSM + TN-14 + TN-13 chain.
- `filter(..., Blocks="auto")` - block-diagonal tvANS (identical
  results, Lmax ~ 120 tractable) + posterior sigma stacks
  (`tsF.sigmaCs`/`Ss`) and basin-average sigmas.
- `climatology(Periods=[161/365.25, 3.66, 7.48])` - S2/K2/K1 tidal
  alias terms; per-coefficient significance on components.
- `synthesis(..., Method="fft")` - FFT-along-longitude + latitude
  parity trick; Legendre recursion stable to degree 2190.
- `dropNaN` / `select` - GRACE <-> GRACE-FO gap handling.
- ICGEM 2.0 piecewise gfct files; `shLowLevel.readSINEX` covariances /
  normal equations.
