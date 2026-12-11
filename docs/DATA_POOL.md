# The data pool: how and where every toolbox stores its data

Approved 2026-11-28; sections 3 to 5 revised 2026-11-30 after the rollout of
`PLAN_USER_DATA_LEAN_CI.md` (no toolbox setup downloads; the user provides the data);
sections 2 to 5 revised 2026-12-01 (every file stays as it was downloaded: no
unpacking, no renaming, no sorting). This text is `docs/DATA_POOL.md` in every toolbox
repository, the same in each, followed by that toolbox's own product table (section 6).

## 1. One root

All data of all toolboxes live below one folder, the **pool**. Each product is stored
once, in one folder, whichever toolbox documents it or reads it.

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
goes to `<pool>/cache/<toolbox>/<path of the archive below the pool>/`, is reused while
the archive is unchanged, and is safe to delete; where the pool is not writable it goes
below `tempdir` instead. Nothing a reader extracts is ever written into a product folder.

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

Each toolbox still reads the folders the revision of 2026-11-30 replaced (`Ephemeris/spice/`,
`AOD/`, ...) for one release as a fallback, and a setup offers to move the files
(`MovePool=true`, never by default).

## 4. One documenting toolbox per product

Each product is documented by exactly one toolbox, its owner: section 6 of that toolbox
names the source, the files and the folder. A toolbox that reads another's product
points to the owner's section 6. No setup downloads anything. Four toolboxes have a
download function, which you call yourself, and each writes the files exactly as a
download by hand would (section 2): `referenceSystem.downloadData` (EOP, SPICE),
`shLowLevel.downloadData` (shAnalysis: the ITSG and ICGEM series, TN, DDK, GAX, GravIS,
the Love numbers and CSR's mascons into `GravityField/`), `NonGravForces.downloadData`
(NonGravForces' products) and `gracefoReading.downloadL1b` / `gracefoReading.downloadL1a` /
`gracefoReading.downloadItsg` (the GRACE-FO Level-1B and Level-1A archives from ISDC into
`GRACEFO/L1B/RL04/` and `GRACEFO/L1A/RL04/`, and TU Graz's daily orbit products into
`ITSG/operational/<sat>/<product>/<yyyy>/`).

## 5. What a setup does

With no arguments, every setup:

1. puts the toolbox on the path and saves it (`Save=true`; CI passes `Save=false`);
2. builds everything it compiles (MEX gateways) and registers its documentation;
3. checks the pool. For every product the toolbox reads, it prints whether it is there,
   and for each missing one where to download it, which files, and the folder below the
   pool where they go, as they are. Without a pool it prints how to set `DATAPOOL`.
   Missing data never make the setup fail.

The tests that run on every change use only small excerpts committed to the
repository. The tests that read the full data in the pool (tag `realdata`) and the
speed tests (tag `speed`) run only when you start them, and a realdata test skips
when its data are absent.

## 6. This toolbox's products

shAnalysis documents `GravityField/` and everything below it. Its setup
downloads nothing (v8.0.0); `shLowLevel.downloadData` (v9.1.0) downloads
the ITSG and ICGEM series, TN, DDK and GAX, and since v9.2.0 GravIS,
the Love numbers and CSR's RL06.3 mascon grid, into the folders of 6.1,
when you call it; `downloadData("all")` takes every one of them, and
calling it again is the update. An ICGEM series or GAX folder that
holds anything is skipped whole unless `Update = "new"` (v12.2.0): one
request lists the series' page, and only the files the folder lacks
(single or inside its archive) are fetched, one by one, stopping at the
server's rate limit. `Check = true` (v12.3.0) downloads nothing and
compares the pool with the servers instead: one row per file, present,
missing, stale (the server's copy has another size or a later time),
extra (held, no longer offered), not offered or unchecked;
`downloadData("all", Check = true)` covers every product and every
ICGEM series: a series the pool lacks is one "missing" row (v12.3.1). JPL and GSFC mascons need an Earthdata
login and are placed by hand. It resolves the pool with `shLowLevel.dataPool`
(section 1), its product folder with `shLowLevel.dataFolder`
(`<pool>/GravityField`) and the folders below it with
`shLowLevel.dataLocation`. Nothing is ever written into the toolbox
folder; a data folder inside it is refused.

Where a server refuses automated downloads, ICGEM above all, the data
are got by hand from `docs/downloadList.csv` (v12.4.0): one row per
file to download - or per ICGEM series archive, or per ITSG daily
year-folder - with its URL and the folder below the pool it goes in,
written from the servers' listings by `tools/dev/make_download_list.py`.
`shLowLevel.downloadList` reads it on your machine and says which rows
the pool still lacks (`Missing = true`), and writes them to a file
(`Write = ...`). An ICGEM series page lists several variants whose files
share their names (60x60, 96x96, unfiltered, DDK1..8): the series' own
files, else its unfiltered variant of the highest degree, go to
`series/<group_center_series>`, every other variant to
`series/<group_center_series>/<variant>`, which the readers take only
when pointed at, so no month is read twice.

### 6.1 Products it documents

`setup_shAnalysis` prints this table, from `shLowLevel.dataCatalogue`,
with `[ok]` or `[missing]` per product; `testContract/
testDataCatalogueMatchesDataPoolMd` keeps the two in step (folder and
source of every row). Every file stays as it was downloaded (section 2,
v9.3.0): upstream names, `.gz` compressed, an ICGEM series' `.zip` kept
whole. The readers of a series folder (`shSeries.read`,
`shSeries.fromFolder`, `standardChain`, `gravisL2B`, the GAD/GAA readers)
list it through `shLowLevel.seriesFiles`, which extracts the members of
its archives to `<pool>/cache/shAnalysis/<path of the archive below the
pool>/` (below `tempdir` where the pool is not writable), reuses them
while the archive is unchanged, and refuses an archive that cannot be
opened with `shLowLevel:seriesFiles:badArchive`. Nothing is extracted
into a product folder.

Below `series/itsg/` the folders are those of the server
(`https://ftp.tugraz.at/pub/ITSG/GRACE/`, v12.0.0): `<release>` is
`ITSG-Grace2018` or `ITSG-Grace_operational`, and each product keeps the
server's folder - `monthly/monthly_n<60|96|120>/`,
`monthly/normals_SINEX/monthly_n<96|120>/`, `monthly/monthly_background/`,
`daily_kalman/daily_n40/<yyyy>/`. A recursive download of the server
lands where the readers look, and `series/itsg/` is itself a mirror
`downloadData` accepts as `BaseURL`. `shLowLevel.dataLocation("SeriesFolder")`
returns the `monthly_n96` folders of both releases that exist, and
`shSeries.fromFolder`, `shLowLevel.seriesFiles` and `standardChain` read
them as one series; where both hold a month, the first folder of the
list (ITSG-Grace2018) wins. The flat folders of before v12.0.0 are not
read (6.6). `downloadData("itsg", ..., Product = ...)` fills all four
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

`setup_shAnalysis` with no arguments (v8.0.0) saves the path, builds the
help-browser search index and prints the catalogue of 6.1. It downloads
nothing and fails on nothing missing; without a pool it says how to set
`DATAPOOL`. `Save`, `Docs` and `Quiet` turn the steps off. The download
and fixture options of v7.0.0 (`Download`, `DDK`, `Providers`, `Months`,
`Nmax`, `Update`, `Proxy`, `Fixtures`, `FixtureFetcher`, `FixtureList`,
`TestDataFolder`) and, since v9.0.0, `DataFolder`, `MovePool` and
`Permanent` raise `shAnalysis:setup:optionRemoved`.

### 6.3 Products it reads from other toolboxes

None. shAnalysis has no dependency on another toolbox (base MATLAB
only); lgdToolbox and orbitintegration read its `GravityField/`.

### 6.4 Its test data

| Folder | Files | Source | Size | Licence |
|---|---|---|---|---|
| `tests/data/excerpts/` in the repository | 16 excerpts, each recorded in `tests/data/SOURCES.json` with its source, licence, cut, original SHA-256 and its own | cut by `tests/data/make_excerpts.m` from the fixture set of the tag `fixtures-2026-08`: 15 files whole, the DDK3 filter cut to degree 30 in its own BIN format | 1.02 MB (limits: 5 MB in all, 1 MB a file) | per file in `tests/data/excerpts/README.md`; attribution in `NOTICE` |

The fast tests read only these. Nothing goes to `<pool>/Fixtures/shAnalysis`
any more, and neither that folder nor `<dataFolder>/test_data` is read
(v9.0.0): place your own SINEX files and released DDK filters in
`series/itsg/<release>/monthly/normals_SINEX/monthly_n<96|120>/` and `DDK/`, where the
realdata tests read them.

### 6.5 Old names, removed in 9.0.0

v7.0.0 read these for one release, with a warning; v9.0.0 removed them.

| Old | New | Since 9.0.0 |
|---|---|---|
| `READING_DATA_POOL` | `DATAPOOL` | not read |
| preference `shAnalysis/dataFolder` | the pool, `setup_shAnalysis(DataPool = ...)` | not read |
| `shLowLevel.dataFolder(PATH)`, `shLowLevel.dataFolder("reset")` | `setup_shAnalysis(DataPool = ...)` | error `shLowLevel:dataFolder:removed` |
| `setup_shAnalysis(DataFolder = ...)` | `DataPool` | error `shAnalysis:setup:optionRemoved` |
| `setup_shAnalysis(MovePool = ...)` | place the files yourself (6.1) | error `shAnalysis:setup:optionRemoved` |
| `setup_shAnalysis(Permanent = ...)` | `Save` | error `shAnalysis:setup:optionRemoved` |

The `SHX_*` environment variables and the location preferences
(`SeriesFolder`, `MasconFile`, `GravisFolder`, `DDKFolder`) stay: they
override the defaults below the pool. `SHX_TESTDATA_FOLDER` and the
`TestDataFolder` preference are no longer read (v8.0.0).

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
file follows from its name. A value set with `setup_shAnalysis(SeriesFolder = ...)`,
`SHX_SERIES_FOLDER` or the `SeriesFolder` preference still wins over the
default, and may now list several folders separated by `pathsep`.
