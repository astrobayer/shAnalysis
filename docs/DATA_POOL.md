# The data pool: how and where every toolbox stores its data

Approved by Matthias Weigelt on 2026-11-28. Sections 1-5 are the same in
every toolbox repository, copied verbatim; section 6 is this toolbox's own.

## 1. One root

All data of all toolboxes live below one folder, the **pool**. Each product is stored
once, in one folder, whichever toolbox fetched it or reads it.

Every toolbox resolves the pool the same way, in this order:

1. the `DataPool` argument of the call or setup, if given;
2. the environment variable **`DATAPOOL`**;
3. the MATLAB preference **`astrobayer/dataPool`**, which every setup writes when it is
   given `DataPool`;
4. otherwise an error with an identifier, saying how to set it.

`READING_DATA_POOL`, `ORBITINTEGRATION_DATAPOOL`, the hard-coded `E:\DATAPOOL` and the
per-toolbox preferences (`referenceSystem/dataFolder`, `shAnalysis/dataFolder`,
`geoMap/DataFolder`) are read for one release as fallbacks, with a warning naming the
replacement, and then removed.

Set the pool once, either with a system environment variable (Windows:
`setx DATAPOOL E:\DATAPOOL`) or by passing `DataPool=...` to any one setup.

## 2. One folder per product

A product folder is named after the **product**, never after a toolbox. Inside it, a
time series is split by release, then year, then day or month where it has them:

    <pool>/<Mission or source>/<Product>/<Release>/<yyyy>/[<yyyy-mm-dd> | <yyyy-mm>]/

Upstream file names are kept unchanged. Compressed files stay compressed when the
readers can read them (`.gz`); archives (`.tgz`, `.zip`) are unpacked into the folder
of their day or product, and the archive is not kept.

## 3. The product folders

| Folder below the pool | Content | Owner (fetches it) | Also read by |
|---|---|---|---|
| `EOP/` | IERS EOP 20 C04, finals2000A | referenceSystem (`downloadEop`) | NonGravForces, orbitintegration |
| `SPICE/` | NAIF kernels: de440s, de440, pck, moon, sb441, **gm_de440.tpc, de421.bsp** | referenceSystem (`downloadKernels`) | NonGravForces, orbitintegration |
| `SpaceWeather/` | SW-All.csv, `Dst/`, `F30/` | NonGravForces | orbitintegration |
| `IGRF/` | IGRF-14 coefficients | NonGravForces | |
| `CERES/EBAF/` | CERES EBAF fluxes | NonGravForces | |
| `EarthRadiationPressure/` | GROOPS Earth-radiation grids | NonGravForces | |
| `GRACEFO/L1B/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1B, one folder per day | gracefoReading (`fetchL1b`, new) | timeSeriesPreparation, lgdToolbox, NonGravForces, orbitintegration |
| `GRACEFO/L1A/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1A | gracefoReading | timeSeriesPreparation |
| `GRACEFO/LRI1B/AEI_v52/<yyyy-mm>/` | AEI LRI1B | gracefoReading | orbitintegration |
| `GRACE/L1B/JPL/RL02/<yyyy>/<yyyy-mm-dd>/` | GRACE Level-1B (gets a day folder) | gracefoReading | timeSeriesPreparation |
| `AOD1B/<RL06\|RL07>/<yyyy>/` and `AOD1B/RL06/tides/` | 6-hourly AOD1B and its tide set | orbitintegration | |
| `ITSG/operational/<sat>/<product>/<yyyy>/` | TU Graz kinematic and reduced-dynamic orbits, attitude, non-conservative forces | NonGravForces | timeSeriesPreparation, gracefoReading, orbitintegration |
| `Swarm/DNSxPOD/<yyyy>/`, `TOLEOS/<dataset>/<yyyy>/` | thermospheric densities | NonGravForces | orbitintegration |
| `GravityField/` | everything gravity-field: `TN/`, `DDK/`, `static/` (all ICGEM static models), `series/<name>/` (ICGEM and ITSG series), `series/GAX/`, `loveNumbers/`, `mascon/`, `GravIS/` | shAnalysis (`fetch*`) | lgdToolbox, orbitintegration |
| `Tides/<model>/` | ocean and atmospheric tide models (`graz/<MODEL>`, `desai/`, FES2014b, EOT11a) | orbitintegration | lgdToolbox |
| `ESAESM/` | ESA Earth System Model | by hand (no server) | lgdToolbox, orbitintegration |
| `COSTG/softwareComparison/` | the COST-G benchmark | orbitintegration | |
| `DEM/CopernicusGLO90/` | Copernicus GLO-90 tiles | lgdToolbox | |
| `ETOPO/2022/`, `NaturalEarth/`, `GSHHG/2.3.7/` | relief and coastlines | geoMap (new fetch) | |
| `Fixtures/<toolbox>/` | test files that are not a public product (excerpts, a private repository's fixture tag) | that toolbox | |
| `cache/<toolbox>/` | derived files, safe to delete | that toolbox | |

Changes this makes to today's folders:
- `Ephemeris/spice/` becomes `SPICE/`.
- `GravityStatic/icgem/` and `GravityTimeVariable/icgem/` become `GravityField/static/` and `GravityField/series/`.
- `AOD/` becomes `AOD1B/`.
- `<sat>/<product>/<yyyy>/` at the pool root becomes `ITSG/operational/<sat>/<product>/<yyyy>/`.
- `RawData/tests/realdata/` is dissolved: each file moves into its product folder (Level-1B days, ITSG files).
- geoMap's `<pool>/geoMap/` becomes `ETOPO/`, `NaturalEarth/` and `GSHHG/`.
- shAnalysis' `tests/test_data/` in the repository becomes `Fixtures/shAnalysis/`.

Each toolbox reads the old folder for one release as a fallback, and a setup offers to
move the files (`MovePool=true`, never by default).

## 4. One owner per product

Each product has exactly one owner, the toolbox whose function fetches it. A toolbox
that needs another toolbox's product calls the owner's fetch function, and only when it
already depends on the owner. It never has a second download of its own. NonGravForces'
own finals2000A download (from datacenter.iers.org) goes, for example, and it calls
`referenceSystem.downloadEop`.

## 5. What a setup does by default

With no arguments, every setup:

1. puts the toolbox on the path and saves it (`Save=true`);
2. builds everything it compiles (MEX gateways) and registers its documentation;
3. fetches every model source it compiles;
4. downloads its **test data** into the product folders, from its
   `tests/data/SOURCES.json` (URL, files, size, SHA-256, licence), skipping files
   already there with the recorded digest;
5. downloads its **bulk data**: every product it owns, at the extent its catalogue
   declares as its default (for an open-ended series, the reference days or months the
   catalogue names, not the whole mission);
6. prints what it did and what it skipped.

Every step has an option to turn it off (`Fetch="none"`, `Fixtures=false`,
`Build="never"`, ...). A step that downloads asks nothing, but it states the size
before it starts and refuses when the pool is not set.

## 6. This toolbox's products

shAnalysis owns `GravityField/` and everything below it, and its own
fixtures in `Fixtures/shAnalysis/`. It resolves the pool with
`shLowLevel.dataPool` (section 1), its product folder with
`shLowLevel.dataFolder` (`<pool>/GravityField`) and the folders below it
with `shLowLevel.dataLocation`. Nothing is ever written into the toolbox
folder; a data folder inside it is refused.

### 6.1 Products it owns

All ICGEM models, static and time-variable, go to `GravityField/static/`
and `GravityField/series/<name>/`. Upstream file names are kept.

| Folder below the pool | Content | Fetch function | Host | Default extent and size | Licence |
|---|---|---|---|---|---|
| `GravityField/TN/` | TN-13 geocenter (GFZ, CSR, JPL) and TN-14 C20/C30 (GSFC) | `shLowLevel.fetchTN` | isdc-data.gfz.de (GRACE-FO technical notes) | all four files, ~0.2 MB (setup level `"core"`) | public technical notes of GFZ, CSR, JPL, NASA GSFC |
| `GravityField/DDK/` | DDK1-DDK8 decorrelation matrices (`Wbd_2-120.a_*`) | `shLowLevel.fetchDDK` | raw.githubusercontent.com (strawpants/GRACE-filter) | DDK3, 9.8 MB (level `"filters"`; each further filter 9.8 MB, all eight 78 MB) | MIT (R. Rietbroek) |
| `GravityField/series/itsg/monthly/` | ITSG-Grace2018 and ITSG-Grace_operational monthly GSM solutions | `shLowLevel.fetchITSG` | ftp.tugraz.at (TU Graz) | the complete archive at n96, 2002-04 to the present, ~0.45 MB a month, ~120 MB in 2026 (level `"all"`, the default; `"starter"` is two months, 0.9 MB) | TU Graz; cite ITSG-Grace2018 / ITSG-Grace_operational |
| `GravityField/series/itsg/daily/` | ITSG daily Kalman solutions | `shLowLevel.fetchITSG(..., Product = "daily")` | ftp.tugraz.at | on request only, not fetched by setup | TU Graz |
| `GravityField/series/itsg/sinex/` | ITSG monthly normal equations (SINEX) | `shLowLevel.fetchITSGSINEX` | ftp.tugraz.at | on request only; ~0.46 GB a month at n96 (gzip) | TU Graz |
| `GravityField/series/itsg/background/` | ITSG monthly-mean background models | `shLowLevel.fetchITSGBackground` | ftp.tugraz.at | on request only | TU Graz |
| `GravityField/series/<group_center_series>/` | any ICGEM time-variable series (COST-G, CSR, GFZ, JPL, HLSST, Swarm, ...) | `shLowLevel.fetchICGEM` | icgem.gfz.de | on request only | the producing centre's (ICGEM lists it) |
| `GravityField/series/GAX/<GAA\|GAB\|GAC\|GAD>/` | AOD1B monthly means | `shLowLevel.fetchGAX` | icgem.gfz.de | on request only; ~1.3 GB for the four products | GFZ (AOD1B) |
| `GravityField/static/` | ICGEM static models (`.gfc`) | `shLowLevel.fetchICGEM` | icgem.gfz.de | on request only | the producing centre's (ICGEM lists it) |
| `GravityField/loveNumbers/` | load and deformation Love numbers (GROOPS set) | `shLowLevel.fetchLoveNumbers` | ftp.tugraz.at (GROOPS data) | on request only; ~7 MB | GROOPS / TU Graz |
| `GravityField/GravIS/` | GravIS auxiliary products, basins, TWS grid | by hand (no fetch) | gravis.gfz.de, isdc-data.gfz.de | ~1.1 GB as found on the acceptance machine | CC-BY-4.0 (GFZ) |
| `GravityField/mascon/` | mascon products (`.nc`); `readMascon` reads the first by name | by hand (no fetch) | CSR, GSFC, JPL PO.DAAC (Earthdata login) | ~0.2 GB per product | the producing centre's |

The data committed to the repository (`data/gravis`, the frozen GravIS
correction tables) are model code, not pool data, and stay in the
toolbox.

### 6.2 What setup fetches by default

`setup_shAnalysis` with no arguments (v7.0.0) saves the path, builds the
help-browser search index, puts the test data into `Fixtures/shAnalysis/`
and runs every download level up to `"all"`: TN (~0.2 MB), DDK3 (9.8 MB),
the two starter months (0.9 MB) and the ITSG monthly archive at n96
(~120 MB), with the fixtures (11 MB) about **140 MB**; the plan prints an
upper bound (~150 MB) before anything is fetched, and files already
present are skipped. `Download`, `Fixtures`, `Docs` and `Save` turn the
steps off. With no pool the downloads and the test data are skipped with
the warning `shAnalysis:setup:noDataPool`; the rest is done.

### 6.3 Products it reads from other toolboxes

None. shAnalysis has no dependency on another toolbox (base MATLAB
only); lgdToolbox and orbitintegration read its `GravityField/`.

### 6.4 Its test data

| Folder below the pool | Files | Source | Size | Licence |
|---|---|---|---|---|
| `Fixtures/shAnalysis/` | the 19 files of `tests/data/SOURCES.json`, each with its SHA-256 | the commit of the tag `fixtures-2026-08` of this (private) repository, read with git: from the toolbox's own clone when it holds the commit, otherwise a shallow fetch with the user's git credential | 11 MB | CC-BY-4.0 for the set; per-product attribution in `NOTICE` |

`setup_shAnalysis(Fixtures = true)` (the default) fetches them. Without a
git credential that can read the repository the step is skipped with the
warning `shAnalysis:setup:testDataSkipped`, which says how to provide
one (`gh auth login`, or a credential helper with a read token); the
install does not fail. `shLowLevel.testDataDir` reads, in order,
`SHX_TESTDATA_FOLDER`, the `TestDataFolder` preference,
`<pool>/Fixtures/shAnalysis`, and for one release the old folders
`<pool>/GravityField/test_data` (v6.6.0) and `<toolbox>/tests/test_data`
(where CI still checks the tag out). `MovePool = true` moves the old
folders' files into `Fixtures/shAnalysis/`: every file of
`GravityField/test_data`, the listed files of `tests/test_data`, a listed
file only with its recorded digest.

### 6.5 Old names, read for one release

| Old | New | Read how |
|---|---|---|
| `READING_DATA_POOL` | `DATAPOOL` | after `DATAPOOL` and `astrobayer/dataPool`, warning `shLowLevel:dataPool:legacyVariable` |
| preference `shAnalysis/dataFolder`, `shLowLevel.dataFolder(PATH)`, `setup_shAnalysis(DataFolder = ...)` | the pool, `setup_shAnalysis(DataPool = ...)` | only while no pool is set, warning `shLowLevel:dataFolder:legacyPreference` |
| `setup_shAnalysis(Permanent = ...)` | `Save` | as `Save`, warning `shAnalysis:setup:permanentDeprecated` |
| `<pool>/GravityField/test_data`, `<toolbox>/tests/test_data` | `<pool>/Fixtures/shAnalysis` | after the new folder; `MovePool = true` moves them |

The `SHX_*` environment variables and the location preferences
(`SeriesFolder`, `MasconFile`, `GravisFolder`, `DDKFolder`,
`TestDataFolder`) stay: they override the defaults below the pool.
