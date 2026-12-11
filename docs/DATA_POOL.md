# Setup, tests and data: the same in every toolbox

Approved 2026-11-28; sections 3 to 5 revised 2026-11-30 after the rollout of
`PLAN_USER_DATA_LEAN_CI.md` (no toolbox setup downloads; the user provides the data);
sections 2 to 5 revised 2026-12-01 (every file stays as it was downloaded: no
unpacking, no renaming, no sorting); sections 1, 4 and 5 revised 2026-12-11 (one
`setup_<reponame>.m`, one `runTest_<reponame>.m`, and every function takes the absolute
path of its data: nothing looks a data folder up). This text is `docs/DATA_POOL.md` in
every toolbox repository, the same in each, followed by that toolbox's own product
table (section 6).

## 1. One root, named by the caller

All data of all toolboxes can live below one folder, the **pool**: each product is
stored once, in one folder, whichever toolbox documents it or reads it (sections 2
and 3). The pool is a layout, not a place the code knows:

- **Every function takes absolute paths.** A function that reads, lists, verifies or
  downloads data is given the absolute path of the folder it works on, and for a file
  either its absolute path or a bare file name that MATLAB finds on its path (`which`,
  the current folder included). Anything else - a name with a folder part, a folder
  named relative - is refused with an error (`<toolbox>:path:notAbsolute`), not
  resolved against the current folder.
- **No function looks a data folder up.** No environment variable and no preference is
  read by a function that works on data, and no setup stores a data location. A
  function that needs the pool root (one that composes file names from the layout of
  section 3, or a download function) takes it as `DataPool`, which is required.
- **One optional helper per toolbox**, `<toolbox>.dataPool()`, returns the absolute
  pool root for those who keep one: the `DataPool` argument if given, otherwise the
  environment variable **`DATAPOOL`**, otherwise an error that says how to set it. You
  call it yourself and pass the result on:
  `f = gracefoReading.poolFiles(product, day, DataPool=gracefoReading.dataPool())`.
- **Tests and CI** are the only other reader of `DATAPOOL`: `runTest_<reponame>` hands
  the folder of its `DataPool` option (or the variable) to the tests, which build
  absolute paths from it (section 5).

The preference `astrobayer/dataPool`, which setups wrote through 2026-12-10, is neither
written nor read. `READING_DATA_POOL`, `ORBITINTEGRATION_DATAPOOL`, `REF_DATA_POOL`,
`GEOMAP_DATA_POOL`, the hard-coded `E:\DATAPOOL` and the per-toolbox preferences
(`referenceSystem/dataFolder`, `shAnalysis/dataFolder`, `geoMap/DataFolder`) are not
read either.

To keep one pool on a machine, set a system environment variable once (Windows:
`setx DATAPOOL E:\DATAPOOL`, then restart MATLAB) and use the helper.

## 2. One folder per product, files as downloaded

A product folder is named after the **product**, never after a toolbox. Below it, the
folders are those of the upstream server, so that a download (by hand, `wget -r`, or a
toolbox's `downloadData`) lands where the readers look:

    <pool>/<Mission or source>/<Product>/<Release>/<yyyy>/

**Every file stays exactly as it was downloaded.** Nothing is unpacked, renamed or
sorted into sub-folders:

- upstream file names are kept unchanged;
- compressed files (`.gz`) stay compressed;
- archives (`.tgz`, `.tar.gz`, `.zip`) are kept as they are, in the folder they were
  downloaded to.

The readers open `.gz` files and archives themselves. What they extract from an archive
goes to `<pool>/cache/<toolbox>/<path of the archive below the pool>/` when the caller
named the pool (`DataPool`), is reused while the archive is unchanged, and is safe to
delete; without `DataPool`, or where the pool is not writable, it goes below `tempdir`
instead. Nothing a reader extracts is ever written into a product folder.

## 3. The product folders

| Folder below the pool | Content, as downloaded | Owner (documents it) | Also read by |
|---|---|---|---|
| `EOP/` | IERS `eopc04.1962-now` (EOP 20 C04), `finals2000A.all` | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SPICE/` | NAIF kernels: de440s, de440, pck, moon, sb441, **gm_de440.tpc, de421.bsp** | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SpaceWeather/` | SW-All.csv, `Dst/`, `F30/` | NonGravForces | orbitintegration |
| `IGRF/` | IGRF-14 coefficients | NonGravForces | |
| `CERES/EBAF/` | CERES EBAF fluxes | NonGravForces | |
| `EarthRadiationPressure/` | GROOPS Earth-radiation grids | NonGravForces | |
| `ModelSources/<model>/` | model source code (NRLMSISE-00, `nrlmsis2.1.tar.gz`, HWM14, DTM2020) | NonGravForces | |
| `GRACEFO/L1B/RL04/<yyyy>/` | GRACE-FO Level-1B, `gracefo_1B_<yyyy-mm-dd>_RL04.ascii.<noLRI\|LRI\|ACX\|ACX2>.tgz` | gracefoReading | timeSeriesPreparation, lgdToolbox, NonGravForces, orbitintegration, lsqvce |
| `GRACEFO/L1A/RL04/<yyyy>/` | GRACE-FO Level-1A, `gracefo_1A_<yyyy-mm-dd>_RL04.ascii.<noLRI\|LRI\|ACX2>.tgz` | gracefoReading | timeSeriesPreparation, lgdToolbox |
| `GRACEFO/LRI1B/AEI_v54/<yyyy>/` | AEI LRI1B v54, `<yyyy>-month<mm>_RL54_Level1B.tgz` | gracefoReading | orbitintegration |
| `GRACE/L1B/JPL/RL02/<yyyy>/` | GRACE Level-1B, `grace_1B_<yyyy-mm-dd>_02.tar.gz` | gracefoReading | timeSeriesPreparation |
| `AOD1B/<RL06\|RL07>/<yyyy>/` and `AOD1B/RL06/tides/` | 6-hourly AOD1B (`.asc.gz`) and its tide set | orbitintegration | |
| `ITSG/operational/<sat>/<product>/<yyyy>/` | TU Graz kinematic and reduced-dynamic orbits, attitude, non-conservative forces (`.txt.gz`) | NonGravForces | timeSeriesPreparation, gracefoReading, orbitintegration |
| `Swarm/DNSxPOD/<yyyy>/`, `TOLEOS/<dataset>/<yyyy>/` | thermospheric densities | NonGravForces | orbitintegration |
| `GravityField/` | everything gravity-field: `TN/`, `DDK/`, `static/` (all ICGEM static models), `series/<name>/` (ICGEM and ITSG series, `.gfc` files or the series archive as downloaded), `series/GAX/`, `loveNumbers/`, `mascon/`, `GravIS/` | shAnalysis | lgdToolbox, orbitintegration |
| `Tides/<model>/` | ocean and atmospheric tide models (`graz/<MODEL>.zip`, `desai/`, FES2014b, EOT11a) | orbitintegration | lgdToolbox |
| `ESAESM/` | ESA Earth System Model | by hand (no server) | lgdToolbox, orbitintegration |
| `COSTG/softwareComparison/` | the COST-G benchmark | orbitintegration | |
| `DEM/CopernicusGLO90/` | Copernicus GLO-90 tiles | lgdToolbox | |
| `ETOPO/2022/`, `NaturalEarth/` (`ne_10m_coastline.zip`), `GSHHG/2.3.7/` (`gshhg-bin-2.3.7.zip`) | relief and coastlines | geoMap | |
| `Fixtures/<toolbox>/` | test files that are not a public product (excerpts, a private repository's fixture tag) | that toolbox | |
| `cache/<toolbox>/` | derived and extracted files, safe to delete | that toolbox | |

Changes the revision of 2026-12-01 makes to today's folders (no fallback: an unpacked
copy is not read; download the product again or put the archive back):
- `GRACEFO/L1B/RL04/<yyyy>/<yyyy-mm-dd>/` (unpacked day folders) becomes the `.tgz`
  archives in `GRACEFO/L1B/RL04/<yyyy>/`; the same for `GRACEFO/L1A/RL04/` and
  `GRACE/L1B/JPL/RL02/` (`.tar.gz`). The checksum file is no longer renamed.
- AEI LRI1B release v52 (`GRACEFO/LRI1B/AEI_v52/`) is no longer read; release v54
  replaces it: `GRACEFO/LRI1B/AEI_v54/<yyyy>/`, one `<yyyy>-month<mm>_RL54_Level1B.tgz`
  per month, as AEI serves it.
- `Tides/graz/<MODEL>/` becomes `Tides/graz/<MODEL>.zip`.
- `NaturalEarth/ne_10m_coastline.*` and `GSHHG/2.3.7/gshhs_*.b` become the downloaded
  `.zip` archives in the same folders.
- `EOP/eopc04_20.1962-now` becomes `EOP/eopc04.1962-now`, the name the IERS serves.
- Every other file that had to be renamed or moved after the download keeps its
  upstream name and place (section 6 of the owner lists them).

No toolbox reads the folders the revision of 2026-11-30 replaced (`Ephemeris/spice/`,
`AOD/`, ...), and no setup moves files (the option `MovePool` is gone): move a product
to its folder yourself, or download it again.

## 4. One documenting toolbox per product

Each product is documented by exactly one toolbox, its owner: section 6 of that toolbox
names the source, the files, their format and the folder. A toolbox that reads
another's product points to the owner's section 6. No setup downloads anything. Four
toolboxes have a download function. It runs only when you call it, takes the absolute
path of the folder to fill as `DataPool` (required), and writes the files exactly as a
download by hand would (section 2): `referenceSystem.downloadData` (EOP, SPICE),
`shLowLevel.downloadData` (shAnalysis: the ITSG and ICGEM series, TN, DDK, GAX, GravIS,
the Love numbers and CSR's mascons into `GravityField/`), `NonGravForces.downloadData`
(NonGravForces' products) and `gracefoReading.downloadL1b` / `gracefoReading.downloadL1a` /
`gracefoReading.downloadItsg` (the GRACE-FO Level-1B and Level-1A archives from ISDC into
`GRACEFO/L1B/RL04/` and `GRACEFO/L1A/RL04/`, and TU Graz's daily orbit products into
`ITSG/operational/<sat>/<product>/<yyyy>/`).

## 5. One setup and one test entry point

Every repository has exactly two entry points in its root, named after the repository:

**`setup_<reponame>.m`** is the only setup. With no arguments it

1. checks the MATLAB release and the toolboxes this one needs (on the path, with a
   minimum version). A missing one is **never fetched or set up from here**: the setup
   stops with an error that names the repository to clone and the `setup_<reponame>.m`
   to run first;
2. puts the toolbox on the path and saves the path (`savepath`), so it is there in
   every later session. `Save=false` writes nothing to disk and lasts for the session;
   CI and the test entry point pass it;
3. builds everything it compiles (MEX gateways) and registers its documentation;
4. prints, for every product the toolbox reads, where to download it, which files, in
   which format, and the folder below a data folder of your choice where they are
   expected, as they are. Given `DataPool=<absolute folder>` it also prints whether
   each product is there. The folder is inspected only: it is not created and not
   stored.

A setup downloads nothing, creates no data folder and stores no data location. Missing
data never make it fail.

**`runTest_<reponame>.m`** is the only test entry point; a developer, `buildtool` and
the CI job call it. `runTest_<reponame>(tier)` runs one of two tiers:

- **`"fast"`** (the default), the development tier: the tests that secure correctness
  on small excerpts committed to the repository. It reads no data folder and no
  network, runs on every pull request, and the whole CI job stays within 5 to 8 minutes.
- **`"deep"`**: the fast tier plus the tests that read the full data (tag `realdata`)
  and the speed tests (tag `speed`). It runs only when you start it. The data folder is
  given as `DataPool=<absolute folder>` or, without it, by `DATAPOOL`. A test whose data
  are absent is filtered as Incomplete, with a message that says which file is missing
  and where it comes from; missing data never fail a test.

It calls `setup_<reponame>('Save', false)`, restores the path it found, and with
`Exit=true` ends a batch MATLAB with the status of the run.

## 6. This toolbox's products

shAnalysis documents `GravityField/` and everything below it.

**How sections 1, 4 and 5 read in shAnalysis (13.0.0).**

- **Section 1, absolute paths.** Every function that reads data takes the
  absolute path of its folder, and of a file its absolute path or a bare
  file name `which` finds on the MATLAB path (the current folder
  included); the reader then works on that full path. A name with a
  folder part (`sub/x.gfc`, `./x.gfc`) and a relative folder are refused.
  The identifiers are
  `shLowLevel:<function>:pathNotAbsolute` (`shReadGFC`, `readSHM`,
  `readSINEX`, `readTN13`, `readTN14`, `readDDK`, `readLoveNumbers`,
  `readMascon`, `readGrid`, `seriesFiles`, `downloadData`,
  `dataCatalogue`, `dataPool`) and `shSeries:read:pathNotAbsolute` for a
  wildcard pattern; `shCoefficients.read`, `shSeries.fromFolder` and the
  chains pass their paths to these readers. A wildcard pattern
  (`shSeries.read`) names a folder and stays absolute.
  `shLowLevel.readBasin` takes an absolute path, the NAME of one of the
  files the toolbox ships in `data/gravis`, or else a bare name on the
  MATLAB path.
- **Section 1, nothing is looked up.** No function finds its data by
  itself. What was a default below the pool until 12.3.2 is now named by
  the caller: `standardChain` takes `TN14File`, `Degree1File` and, for
  `Filter = "DDKn"`, `DDKFolder`; `readDDK("DDK3")` takes `DDKFolder`;
  `twsChain` searches `DDKFolder` and its GravIS folder only;
  `leakageCorrect`, `leakageDataDriven`, `gridScaling` and the classes'
  `applyDDK` take a DDK as the W struct `readDDK` returns. The table in
  6.5 lists every change.
- **Section 1, the helpers.** `shLowLevel.dataPool`, `shLowLevel.dataFolder`
  (`<pool>/GravityField`) and `shLowLevel.dataLocation` (four places of
  the layout below) are optional: they return paths, from `DataPool = ...`
  or else from `DATAPOOL`, create nothing, and no function of the toolbox
  calls them to find its data. No preference is read or written
  (`astrobayer/dataPool`, `shAnalysis/<name>`), and the `SHX_*_FOLDER`
  variables are gone.
- **Section 2, the cache.** `shLowLevel.seriesFiles(folder, DataPool = pool)`
  extracts an archive into the pool's cache; without `DataPool` it extracts
  below `tempdir`.
- **Section 4.** `shLowLevel.downloadData(product, ..., DataPool = pool)` is
  the one function that downloads, and only when you call it. `DataPool`
  is required (or `Dest`, one absolute folder); the pool root must exist
  and is not created, the product folders below `GravityField/` are.
  `"all"` takes every product, and calling it again is the update;
  `Update = "new"` fetches only what a series folder lacks; `Check = true`
  compares the pool with the servers and downloads nothing. JPL and GSFC
  mascons need an Earthdata login and are placed by hand. Nothing is ever
  written into the toolbox folder.
- **Section 5, `setup_shAnalysis`.** It saves the path unless `Save = false`
  and builds the help-browser index unless `Docs = false`. shAnalysis needs
  MATLAB R2021a and no toolbox; geoMap is optional (maps only), and the
  setup reports whether it found it. The data block is the table of 6.1;
  `DataPool = <absolute folder>` adds `[ok]` or `[missing]` and is not
  stored. `DryRun = true` prints the plan and changes nothing.
- **Section 5, `runTest_shAnalysis`.** `"fast"` (the default, every pull
  request) reads only `tests/data/excerpts`, with `DATAPOOL` cleared for
  the run. `"deep"` adds the 10 realdata tests, which read the pool of
  `DataPool = ...` (else `DATAPOOL`) and are filtered where a product is
  absent, and the speed tier. The path and `DATAPOOL` are restored.

### 6.1 Products it documents

`setup_shAnalysis` prints this table, from `shLowLevel.dataCatalogue`:
every product with where to get it, which files and where they go, and,
with `DataPool`, `[ok]` or `[missing]`; `testContract/
testDataCatalogueMatchesDataPoolMd` keeps the two in step (folder and
source of every row). **Format:** every file stays as it was downloaded
(section 2, v9.3.0): upstream names, `.gz` compressed, an ICGEM series'
`.zip` kept whole. The readers of a series folder (`shSeries.read`,
`shSeries.fromFolder`, `standardChain`, `gravisL2B`, the GAD/GAA readers)
list it through `shLowLevel.seriesFiles`, which extracts the members of
its archives to a cache (below `tempdir`, or with `DataPool = pool` to
`<pool>/cache/shAnalysis/<path of the archive below the pool>/`), reuses
them while the archive is unchanged, and refuses an archive that cannot
be opened with `shLowLevel:seriesFiles:badArchive`. Nothing is extracted
into a product folder.

Below `series/itsg/` the folders are those of the server
(`https://ftp.tugraz.at/pub/ITSG/GRACE/`, v12.0.0): `<release>` is
`ITSG-Grace2018` or `ITSG-Grace_operational`, and each product keeps the
server's folder - `monthly/monthly_n<60|96|120>/`,
`monthly/normals_SINEX/monthly_n<96|120>/`, `monthly/monthly_background/`,
`daily_kalman/daily_n40/<yyyy>/`. A recursive download of the server
lands in the layout, and `series/itsg/` is itself a mirror
`downloadData` accepts as `BaseURL`.
`shLowLevel.dataLocation("SeriesFolder", DataPool = pool)` returns the
`monthly_n96` folders of both releases that exist, and
`shSeries.fromFolder`, `shLowLevel.seriesFiles` and `standardChain` read
such a list as one series; where both hold a month, the first folder of
the list (ITSG-Grace2018) wins. The flat folders of before v12.0.0 are
not read (6.6). `downloadData("itsg", ..., Product = ...)` fills all four
(v12.1.0); the SINEX and background files are taken by month from the
folder's listing, under the server's names.

| Folder below the pool | Content | Download from | Files | Licence |
|---|---|---|---|---|
| `GravityField/TN/` | TN-13 geocenter and TN-14 C20/C30 | https://isdc-data.gfz.de/grace-fo/DOCUMENTS/TECHNICAL_NOTES/ | `TN-13_GEOC_<CSR\|GFZ\|JPL>_RL06.3.txt`, `TN-14_C30_C20_SLR_GSFC.txt` (~0.2 MB) | public technical notes of GFZ, CSR, JPL, NASA GSFC |
| `GravityField/DDK/` | DDK1-DDK8 decorrelation filters | https://github.com/strawpants/GRACE-filter/tree/master/data/DDK | `Wbd_2-120.a_<1d14\|1d13\|1d12\|5d11\|1d11\|5d10\|1d10\|5d9>p_4` (DDK1..DDK8, 9.8 MB each) | MIT (R. Rietbroek) |
| `GravityField/series/itsg/<ITSG-Grace2018\|ITSG-Grace_operational>/monthly/monthly_n<60\|96\|120>/` | ITSG-Grace2018 and ITSG-Grace_operational monthly | https://ftp.tugraz.at/pub/ITSG/GRACE/<ITSG-Grace2018\|ITSG-Grace_operational>/monthly/monthly_n<60\|96\|120>/ | `ITSG-Grace*_n<nmax>_<yyyy-mm>.gfc` (~0.45 MB a month at n96) | TU Graz; cite ITSG-Grace2018 / ITSG-Grace_operational |
| `GravityField/series/itsg/<release>/daily_kalman/daily_n40/<yyyy>/` | ITSG daily Kalman solutions | https://ftp.tugraz.at/pub/ITSG/GRACE/<release>/daily_kalman/daily_n40/<yyyy>/ | `<release>_Kalman_n40_<yyyy-mm-dd>.gfc` | TU Graz |
| `GravityField/series/itsg/<release>/monthly/normals_SINEX/monthly_n<96\|120>/` | ITSG monthly normal equations (SINEX) | https://ftp.tugraz.at/pub/ITSG/GRACE/<release>/monthly/normals_SINEX/monthly_n<96\|120>/ | `<release>_n<96\|120>_<yyyy-mm>.snx.gz` (0.46 GB a month at n96, 1.1 GB at n120; readSINEX reads the .gz) | TU Graz |
| `GravityField/series/itsg/<release>/monthly/monthly_background/` | ITSG monthly-mean background models | https://ftp.tugraz.at/pub/ITSG/GRACE/<release>/monthly/monthly_background/ | `model_<name>_<yyyy-mm>.gfc` (12 models a month, up to 0.9 MB each) | TU Graz |
| `GravityField/series/<group_center_series>/` | ICGEM time-variable series (COST-G, CSR, GFZ, JPL, HLSST, Swarm, ...) | https://icgem.gfz.de/series | the series' `.zip` archive as downloaded (the server's name), or its monthly `.gfc` files; one folder per series | the producing centre's (ICGEM lists it) |
| `GravityField/series/GAX/<series tag>/<GAA\|GAB\|GAC\|GAD>/` | AOD1B GAA/GAB/GAC/GAD monthly means of each release series | https://icgem.gfz.de/getseries/<series path>/GAX_products/<GAA\|GAB\|GAC\|GAD> | the product's `.zip` archive as downloaded (the server's name, e.g. `CSR_CSR-Release-06_GAX_products_GAD.zip`), or its `GA?-2_*.gfc` files; one folder per release series and product, the tag the release's own series folder has (e.g. `01_GRACE_CSR_CSR_Release_06`); CSR's releases carry GAC and GAD only. Before v12.2.0 every release went into one `GAX/<product>`, which is no longer listed as present | GFZ (AOD1B), as each centre's release carries it |
| `GravityField/static/` | ICGEM static models | https://icgem.gfz.de/tom_longtime | `<model>.gfc` | the producing centre's (ICGEM lists it) |
| `GravityField/loveNumbers/` | load and deformation Love numbers (GROOPS set) | https://ftp.tugraz.at/pub/ITSG/groops/data/loading/ | `loadLoveNumbers_*.txt`, `deformationLoveNumbers_*.txt` (readLoveNumbers reads both) | GROOPS / TU Graz |
| `GravityField/GravIS/` | GravIS auxiliary products, basins, TWS grid | https://gravis.gfz.de (and isdc-data.gfz.de/grace/GravIS/) | the Level-2B aux files, basin GeoJSON, TWS netCDF (~1.1 GB as found on the acceptance machine); the basin endpoints `gravis.gfz.de/basins/<GIS\|AIS\|rivbas>` serve no file name, so their replies are stored as `basins_<name>.json` | CC BY 4.0 (GFZ) |
| `GravityField/mascon/` | mascon products | CSR (no login), GSFC, JPL PO.DAAC (Earthdata login) | the product's `.nc`; readMascon reads the first by name (~0.2 GB per product) | the producing centre's |

The data committed to the repository (`data/gravis`, the frozen GravIS
correction tables) are model code, not pool data, and stay in the
toolbox.

### 6.2 What setup does by default

`setup_shAnalysis` with no arguments saves the path, reports the optional
geoMap, builds the help-browser search index and prints the table of 6.1
with the note that every file is kept as downloaded. It downloads
nothing, creates no folder, sets no variable, writes no preference and
fails on nothing missing. `Save`, `Docs` and `Quiet` turn the steps off;
`DataPool` is inspected in that call only. The data-location options
(`SeriesFolder`, `MasconFile`, `GravisFolder`, `DDKFolder`, removed in
13.0.0), the download and fixture options of v7.0.0 (`Download`, `DDK`,
`Providers`, `Months`, `Nmax`, `Update`, `Proxy`, `Fixtures`,
`FixtureFetcher`, `FixtureList`, `TestDataFolder`) and, since v9.0.0,
`DataFolder`, `MovePool` and `Permanent` raise
`shAnalysis:setup:optionRemoved`.

### 6.3 Products it reads from other toolboxes

None. shAnalysis has no dependency on another toolbox (base MATLAB
only); lgdToolbox and orbitintegration read its `GravityField/`.

### 6.4 Its test data

| Folder | Files | Source | Size | Licence |
|---|---|---|---|---|
| `tests/data/excerpts/` in the repository | 16 excerpts, each recorded in `tests/data/SOURCES.json` with its source, licence, cut, original SHA-256 and its own | cut by `tests/data/make_excerpts.m` from the fixture set of the tag `fixtures-2026-08`: 15 files whole, the DDK3 filter cut to degree 30 in its own BIN format | 1.02 MB (limits: 5 MB in all, 1 MB a file) | per file in `tests/data/excerpts/README.md`; attribution in `NOTICE` |

The fast tests read only these. Nothing goes to `<pool>/Fixtures/shAnalysis`
any more, and neither that folder nor `<dataFolder>/test_data` is read
(v9.0.0). The realdata tests of `runTest_shAnalysis("deep", DataPool = pool)`
read the pool of that run and nothing else: the SINEX files in
`series/itsg/<release>/monthly/normals_SINEX/monthly_n<96|120>/`, the
released DDK filters in `DDK/`, `GravIS/`, the first `.nc` in `mascon/`,
the ITSG monthly series, the COST-G RL02.1 series
`series/02_COST-G__COST-G_Grace-Grace-FO_RL02.1`, CSR RL06.3 GSM and GAD files in
`series/01_GRACE_CSR_CSR_Release_06.3__GFO_/`, the HLSST series
`series/03_other_QuantumFrontiers_HLSST_SLR_COMB2023s/`, and
`<pool>/EarthRotation/ESMGFZ/HAM` and `SLAM`. A test whose
product is absent is filtered and says what it needs.

### 6.5 What changed in 13.0.0, and the names removed before

| Before 13.0.0 | Since 13.0.0 |
|---|---|
| `runAllTests`, `runAllTests(Tier = "fast" \| "realdata" \| "speed" \| "all")`, `SkipPerformance` | `runTest_shAnalysis`, `runTest_shAnalysis("fast" \| "deep")`; `"deep"` runs fast, realdata and speed |
| log `tests/runAllTests_results.txt` | `tests/runTest_shAnalysis_results.txt` |
| `setup_shAnalysis(DataPool = p)` stored the preference `astrobayer/dataPool` | `DataPool` is inspected in that call and not stored |
| `setup_shAnalysis(SeriesFolder \| MasconFile \| GravisFolder \| DDKFolder = ...)` set `SHX_*` variables and `shAnalysis/<name>` preferences | error `shAnalysis:setup:optionRemoved`; pass the path to the function that reads it |
| `shLowLevel.dataPool`: argument, `DATAPOOL`, preference `astrobayer/dataPool` | argument, else `DATAPOOL`; a relative pool is refused |
| `shLowLevel.dataFolder()` created `<pool>/GravityField` | names it, creates nothing |
| `shLowLevel.dataLocation(name)`: `SHX_*` variable, preference, pool default; `MustExist` | `dataLocation(name, DataPool = p)`: the place in the pool, or `""`; no `MustExist` |
| `shLowLevel.readDDK("DDK3")` looked in `<pool>/GravityField/DDK` | `readDDK("DDK3", DDKFolder = folder)`; without it `shLowLevel:readDDK:noDDKFolder` |
| `ts.applyDDK("DDK3")`, `g.applyDDK("DDK3")` | `ts.applyDDK(shLowLevel.readDDK("DDK3", DDKFolder = folder))` |
| `standardChain(folder)` read TN-13/TN-14 from `<pool>/GravityField/TN` | `TN14File = ...`, `Degree1File = ...` required (or `TN14 = false`, `Degree1 = "none"`); `noTN14`, `noTN13` |
| `standardChain(..., Filter = "DDK3")` | adds `DDKFolder = folder`; without it `shLowLevel:standardChain:noDDKFolder` |
| `leakageCorrect`, `leakageDataDriven`, `gridScaling` with `Filter = "DDK3"` | `Filter = shLowLevel.readDDK("DDK3", DDKFolder = folder)`; a name is `badFilter` |
| `twsChain` also searched `<pool>/GravityField/DDK` and the current folder | `DDKFolder`, then the GravIS folder |
| `shLowLevel.downloadData(product)` wrote below the pool it looked up | `downloadData(product, DataPool = p)`; without `DataPool` or `Dest`: `shLowLevel:downloadData:noDataPool` |
| `shLowLevel.dataCatalogue()` inspected the pool it looked up | `dataCatalogue(DataPool = p)`; without it the products are listed, none inspected |
| `shLowLevel.seriesFiles` cached in the pool it looked up | below `tempdir`, or in the pool given as `DataPool` |
| a relative file or folder was read from the current folder | a folder: absolute only; a file: absolute, or a bare name `which` finds on the MATLAB path; else `...:pathNotAbsolute` |
| `demo_shAnalysis` used a series and DDK3 of the pool it looked up | `demo_shAnalysis(..., DataPool = p)` |
| test variables `SHX_SERIES_FOLDER`, `SHX_MASCON_FILE`, `SHX_GRAVIS_FOLDER`, `SHX_DDK_FOLDER`, `SHX_EARTHROTATION_FOLDER`, `SHX_BRIDGE_FOLDER` and their preferences | `runTest_shAnalysis("deep", DataPool = p)`; the realdata tests read the layout of 6.4 |

Removed earlier: `READING_DATA_POOL` and the preference
`shAnalysis/dataFolder` (not read since 9.0.0);
`shLowLevel.dataFolder(PATH)` and `("reset")` (error
`shLowLevel:dataFolder:removed`); `setup_shAnalysis(DataFolder | MovePool
| Permanent = ...)` (error `shAnalysis:setup:optionRemoved`);
`SHX_TESTDATA_FOLDER` and the `TestDataFolder` preference (8.0.0). The
switch `SHX_CLOSEDLOOP_NMAX` of the opt-in closed-loop study stays: it
names no data.

### 6.6 The ITSG folders of before 12.0.0

v12.0.0 lays `series/itsg/` out like the server (6.1). The flat folders
of v3.16 to v11 are not read any more, with no fallback; move their
files once, by name, without renaming them:

| Before 12.0.0 | Since 12.0.0 |
|---|---|
| `series/itsg/monthly/ITSG-Grace2018_n<N>_<yyyy-mm>.gfc` | `series/itsg/ITSG-Grace2018/monthly/monthly_n<N>/` |
| `series/itsg/monthly/ITSG-Grace_operational_n<N>_<yyyy-mm>.gfc` | `series/itsg/ITSG-Grace_operational/monthly/monthly_n<N>/` |
| `series/itsg/daily/<release>_Kalman_n40_<yyyy>-<mm>-<dd>.gfc` | `series/itsg/<release>/daily_kalman/daily_n40/<yyyy>/` |
| `series/itsg/sinex/<release>_n96_<yyyy-mm>.snx.gz` | `series/itsg/<release>/monthly/normals_SINEX/monthly_n96/` |
| `series/itsg/background/` (one release's background models) | `series/itsg/<release>/monthly/monthly_background/` |

The release and the degree are in every file name, so the target of a
file follows from its name.
