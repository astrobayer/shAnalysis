function [files, info] = downloadData(product, selection, opts)
%DOWNLOADDATA Download or update GRACE/GRACE-FO data in the data pool.
%
%   The one function of shAnalysis that touches the network (v9.1.0).
%   setup_shAnalysis never calls it; you call it when you want data, and
%   again when you want the months published since. You say where the
%   files go (v13.0.0: no pool is looked up): DataPool = POOL, the
%   absolute path of your data pool, which must exist - every file then
%   lands in the folder docs/DATA_POOL.md section 6.1 names for it, below
%   POOL/GravityField, and shLowLevel.dataCatalogue(DataPool = POOL)
%   reports it "[ok]" afterwards - or Dest = FOLDER, one absolute folder
%   of your choice. Without either the call is refused (noDataPool);
%   only List = true, which writes nothing, needs neither. The call
%   forms below leave DataPool out for brevity: every one of them takes
%   it. The readers are given the paths: nothing finds the files by
%   itself. Nothing is ever written into the toolbox folder.
%
%   FILES = shLowLevel.downloadData("itsg", MONTHS) downloads ITSG monthly
%   solutions from TU Graz into series/itsg/<release>/monthly/
%   monthly_n<Nmax>, the server's own folders (v12.0.0; before, one flat
%   series/itsg/monthly, which is no longer read): MONTHS is a vector
%   of years (each expands to twelve months), a string array "YYYY-MM",
%   or "all" - every month the release folders list at Nmax. Months
%   before 2017-07 come from ITSG-Grace2018, later ones from
%   ITSG-Grace_operational, unless Release names one. Months not
%   obtained are reported in info.missing, not raised: those the server
%   does not offer (the 2017-07..2018-05 gap, dropouts) and those whose
%   download or check failed alike. Daily = true takes the daily Kalman
%   solutions (n40) into series/itsg/<release>/daily_kalman/daily_n40/
%   <yyyy> instead. Product chooses what of a month is fetched (v12.1.0):
%   "monthly" (the default), "daily", "sinex" (the monthly normal
%   equations, <release>/monthly/normals_SINEX/monthly_n<96|120>, 0.46 GB
%   a month at n96, 1.1 GB at n120), "background" (<release>/monthly/
%   monthly_background, 12 models a month), several of them,
%   or "all" for the four. SINEX and background files are not named
%   here: every file of the release's folder whose name carries the
%   month (YYYY-MM) is taken, as the server's listing shows it. MONTHS =
%   "all" is refused when Product includes "daily" (allDaily): give years,
%   e.g. downloadData("itsg", 2002:2026, Product = "all"). Nmax applies to
%   the monthly solutions and to the SINEX normal equations (96 or 120:
%   there is no n60 one); the daily ones are n40, and the background
%   files are taken at whatever degree the folder holds.
%   Below series/itsg the pool is then itself a mirror of
%   ftp.tugraz.at/pub/ITSG/GRACE, usable as BaseURL; the monthly folders
%   of both releases are read as one series by
%   shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder")).
%   FILES = shLowLevel.downloadData("icgem", SERIES) downloads a whole
%   ICGEM time-variable series (COST-G, CSR, GFZ, JPL, HLSST, Swarm, ...)
%   into series/<group_center_series>: SERIES is a series name (exact,
%   else a unique substring of the catalogue's series column), row
%   numbers of the catalogue, one catalogue row (a table), or "all". The
%   whole-series archive is fetched in one request and kept as
%   downloaded, under the name the server gives it (else the last
%   segment of its URL with ".zip"), NOT unpacked (v9.3.0): the readers
%   open it through shLowLevel.seriesFiles. If that request fails, the
%   series is fetched file by file; a rate-limited download stops and
%   leaves the folder marked incomplete, and the next call fetches only
%   what is missing. A series folder that holds the series already is
%   skipped without a request; Update = "new" (v12.2.0) brings it up to
%   date instead: ONE request lists the series' page, and only the files
%   it lists that the folder lacks - as single files or inside its
%   archive - are fetched, one by one with PauseSec between them, kept
%   beside the archive (shLowLevel.seriesFiles reads both, a single
%   file winning over an archive member of its name). More than half of
%   the listed files missing takes the archive again instead (one
%   request). A file the server replaced under its old name is not seen
%   this way: Update = true fetches everything again.
%   FILES = shLowLevel.downloadData("tn") downloads the TN-13 geocenter
%   files of GFZ, CSR and JPL and the GSFC TN-14 C20/C30 file into TN;
%   shLowLevel.downloadData("tn", PROVIDERS) takes a subset of
%   ["GFZ", "CSR", "JPL"].
%   FILES = shLowLevel.downloadData("ddk", LEVELS) downloads the DDK
%   filters DDK<LEVELS> (default 1:8, about 9.8 MB each) from
%   strawpants/GRACE-filter into DDK.
%   FILES = shLowLevel.downloadData("gax", PRODUCTS) downloads the AOD1B
%   monthly means (default ["GAD", "GAA"], any of GAA/GAB/GAC/GAD) of
%   each ICGEM release series in GAXSeries - every centre's release
%   carries its own (CSR's hold GAC and GAD only) - into
%   series/GAX/<series tag>/<product> (v12.2.0; before, every series
%   into one series/GAX/<product>, which mixed releases). The tag is the
%   folder name the release's own series gets: its catalogue path with
%   every character other than a letter, a digit, "_", "-" or "." as
%   "_", e.g. series/GAX/01_GRACE_CSR_CSR_Release_06/GAD. Each product
%   is fetched as ICGEM serves it, its archive in ONE request
%   (<server name>.zip, e.g. CSR_CSR-Release-06_GAX_products_GAD.zip,
%   kept as downloaded), else its files from the release's page one by
%   one; Update = "new" updates it as an ICGEM series. A product a
%   release does not carry is in info.missing as "<series> <product>".
%   Pass a product folder (or several, e.g. a GRACE and a GRACE-FO
%   release) as GADFolder/GAAFolder to obpChain and oceanChain.
%   FILES = shLowLevel.downloadData("gravis", ITEMS) downloads GravIS
%   products of COST-G from GFZ into GravIS, the folder
%   shLowLevel.dataLocation("GravisFolder") names. The chains do not
%   look there on their own: pass that folder as GRAVISFOLDER to
%   gravisL2B, twsChain, greenlandChain and antarcticaChain (the
%   GravisFolder option of obpChain and oceanChain); without it they use
%   the frozen copies of shLowLevel.shippedGravisFolder. ITEMS any of "aux" (the four
%   Level-2B correction tables, the ICE-6G_D GIA rate among them),
%   "basins" (the GIS, AIS and rivbas GeoJSON, as basins_<name>.json),
%   "tws" (the Level-3 TWS grid, ~0.5 GB), "obp" (the OBP grid, ~0.9 GB),
%   "ais", "gis" (the Level-3 ice products); default ["aux", "basins",
%   "tws"]. The files are found by name pattern in the server's folder,
%   so a new product version is taken as it appears.
%   FILES = shLowLevel.downloadData("loveNumbers", NAMES) downloads load
%   and deformation Love numbers of the GROOPS set (TU Graz) into
%   loveNumbers: NAMES file names such as "loadLoveNumbers_Gegout97.txt",
%   default "all" (nine files, a few kB each).
%   FILES = shLowLevel.downloadData("mascon", NAMES) downloads CSR's
%   GRACE/GRACE-FO RL06.3 mascon grid from download.csr.utexas.edu into
%   mascon, where shLowLevel.readMascon is pointed by default: NAMES file
%   names of CSR's RL0603_mascons folder, default
%   "CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc" (every
%   correction applied). No login. CSR's certificate chain ends in
%   "emSign Root CA - G1"; where MATLAB's certificate store lacks it, the
%   transfer fails and info.failed says so. JPL and GSFC mascons need an
%   Earthdata login and are not downloaded.
%   FILES = shLowLevel.downloadData("all") downloads or updates every
%   product above into the pool with its default selection: ITSG monthly
%   "all" at Nmax (the monthly solutions only - the SINEX normal
%   equations alone are ~0.46 GB a month; fetch the other ITSG products
%   with "itsg" and Product), every ICGEM series, TN-13/14, DDK1-8, GAD and GAA, the
%   GravIS default items, every Love number file, the CSR mascon grid.
%   TN-13/14 and the GravIS correction tables, which change under the
%   same file name, are always refreshed; everything else present is
%   skipped, so calling it again fetches only what is new - for the
%   ICGEM series and the GAX products only with Update = "new", without
%   which a folder that holds one is skipped whole. The grids
%   (GravIS TWS, the mascons) are also rewritten monthly under one name,
%   but at 0.2-0.9 GB each they are refreshed only with Update = true.
%   shLowLevel.downloadData("all", PRODUCTS) takes a subset, e.g.
%   ["itsg", "tn", "gravis"]. A product that fails does not stop the
%   others; it is reported in info.failed.
%   T = shLowLevel.downloadData("itsg", List = true) returns what the
%   TU Graz server offers: one row per release and product folder.
%   T = shLowLevel.downloadData("icgem", List = true) returns the ICGEM
%   temporal catalogue (group, center, series, path, url, zip);
%   shLowLevel.downloadData("icgem", PATH, List = true) lists the single
%   files of the series at that catalogue path.
%   [FILES, INFO] = shLowLevel.downloadData(...) also returns the report.
%
%   REPORT = shLowLevel.downloadData(PRODUCT, SELECTION, Check = true)
%   downloads nothing (v12.3.0): it compares the files the pool holds
%   with those the server offers and returns one table row per file,
%   status "present", "missing" (offered, not held), "stale" (held, but
%   the server's copy differs: another size, or a later time than the
%   pool's copy), "extra" (held, no longer offered), "notOffered" (asked
%   for, not on the server) or "unchecked" (the server could not be
%   asked; the note says why). How each product is asked:
%     "itsg"    one listing per release folder the months route to (by
%               name; ITSG files are not rewritten after release, so no
%               "stale"); SELECTION defaults to "all"; the daily product
%               needs years
%     "icgem"   one listing per series, compared with the names its
%               folder holds loose or in its archive; no SELECTION:
%               every catalogue series, the held ones file by file, each
%               other one as one "missing" row named by its series (not
%               listed, to spare the rate limit), and a folder under
%               series/ no catalogue series names as "extra" (v12.3.1)
%     "gax"     one listing per series and product
%     "gravis"  one listing per item, then a HEAD request per file;
%               older versions the listing dropped are "extra"
%     "tn", "ddk", "loveNumbers", "mascon"  a HEAD request per file:
%               TN-13/14 and the mascon grid are rewritten under the same
%               name, so "stale" is what tells a refresh is due
%     "all"     every product with its default selection ("icgem": as
%               with no SELECTION), the reports stacked
%   A summary per folder or series is printed unless Quiet and returned
%   in info.check. A local mirror (BaseURL) is read with dir instead.
%   Follow it with the download: Update = "new" for a series with
%   missing files, Update = true for a stale one.
%
%   Updating: a file already on disk is skipped, so calling again with the
%   same selection ("all" for ITSG) fetches only what is new upstream. An
%   ICGEM series or GAX product folder is skipped whole while it holds
%   anything: Update = "new" compares it with the server's listing and
%   fetches only the files it lacks (one listing request, then one
%   request per new file). For the other products "new" is the same as
%   false. Update = true downloads every selected file
%   again; a fresh copy replaces the one on disk only after it has been
%   read back successfully (shReadGFC, readTN13/readTN14, readDDK,
%   readLoveNumbers, a netCDF/gzip/GeoJSON check for GravIS and the
%   mascons), so a failed or corrupt download never destroys a working
%   file. TN-13 and TN-14 grow every month under the same file name:
%   refresh them with Update = true.
%   The "itsg", "tn", "ddk", "gravis", "loveNumbers" and "mascon" lanes
%   take each file the same way: a file on disk is skipped and not read
%   again; otherwise "  fetching NAME ..." (or "  updating NAME ...") is
%   printed unless Quiet; a file that does not arrive or does not pass the
%   check is in info.failed as "NAME (identifier): message" ("itsg": in
%   info.missing), and warns mirrorMissing ("NAME: not in mirror: PATH")
%   when a local mirror lacks it; a failed refresh warns updateFailed
%   ("NAME: message") instead, keeps the file on disk and checks it again:
%   kept (info.skipped) when it passes, in info.failed ("itsg":
%   info.missing) when it does not. Changed in 10.7.0 (C-019): before, the
%   lanes differed - "tn" read a skipped file again and booked a failed
%   refresh in info.failed without warning updateFailed, "itsg" warned
%   nothing and kept a file whose refresh failed without checking it,
%   "ddk" and "tn" wrote failures as "NAME (identifier: message)" and "tn"
%   a failed re-read as "NAME (parse: message)", "ddk" warned "DDKk:
%   message", a missing mirror file warned only in "tn" (tnFailed), and
%   each lane printed its own progress lines.
%
%   Inputs
%     product    (1,1) string  "itsg" | "icgem" | "tn" | "ddk" | "gax" |
%                "gravis" | "loveNumbers" | "mascon" | "all"
%     selection  what to download, per product (see above); optional for
%                "tn" (all providers), "ddk" (1:8), "gax" (GAD, GAA),
%                "gravis" (aux, basins, tws), "loveNumbers" ("all"),
%                "mascon" (the all-corrections grid) and "all" (every
%                product), required for "itsg" and "icgem"
%                unless List = true or Check = true
%
%   Options
%     List (false)     (1,1) logical  return the catalogue instead of
%                      downloading ("itsg" and "icgem" only)
%     Check (false)    (1,1) logical  compare the pool with the server,
%                      download nothing; FILES is then the report table
%                      (v12.3.0, see above). Not with List
%     DataPool ("")    (1,1) string  the data pool's root, an absolute
%                      path of an EXISTING folder (it is not created;
%                      the product folders below POOL/GravityField are).
%                      Required unless Dest is given or List is true
%     Dest ("")        (1,1) string  target folder, an absolute path; ""
%                      is the pool folder of docs/DATA_POOL.md 6.1 for
%                      the product, below DataPool. A folder
%                      inside the toolbox is refused. For "icgem" a given
%                      Dest receives the series' files directly, without
%                      the per-series subfolder; for "itsg" a given Dest
%                      receives the files flat, without the server's
%                      release and product folders. Not taken by "all", which
%                      writes every product to its pool folder
%     Update (false)   (1,1) logical | "new"  true: download present
%                      files again (safe swap: verified before it
%                      replaces the old file); "new" (v12.2.0): "icgem"
%                      and "gax" fetch the files the server lists that
%                      the folder lacks, and leave the rest (the other
%                      products: as false)
%     Quiet (false)    (1,1) logical  no progress output and no summary
%     Timeout (NaN)    (1,1) double  [s] per request; NaN is the product's
%                      own: 60 for "itsg", "tn" and "loveNumbers", 120 for
%                      "ddk", 300 for "icgem" and "gravis", 600 for
%                      "mascon" (the GAX lane uses 60 throughout); with
%                      List = true, 30 for "itsg" and 60 for "icgem"
%     Proxy ("")       (1,1) string  per-call proxy, e.g.
%                      "http://proxy.uni.de:8080"; "" uses MATLAB's Web
%                      Preferences. A request through it is tried once
%                      (MaxTries and BaseDelay do not apply). Not used by
%                      List = true, by the page listings of "icgem" and
%                      "gax", or by the folder listings of "itsg" with
%                      MONTHS = "all"
%     BaseURL ("")     (1,1) string  another source: for "itsg", "tn",
%                      "ddk", "gravis", "loveNumbers" and "mascon" a
%                      server base URL
%                      or a LOCAL MIRROR FOLDER laid out like the server
%                      ("gravis": the COST-G folder, with the basins in
%                      <mirror>/basins); for "icgem" with List = true a
%                      saved catalogue page (local HTML file) read instead
%                      of the live one; for "all" a mirror ROOT holding
%                      one such folder per product, named after it
%                      (<root>/itsg, <root>/tn, ...; "icgem" reads its
%                      server); for "gax" (v12.2.0) a server base URL or
%                      a local mirror folder holding <series path>/
%                      GAX_products/<product>.zip and/or the files in
%                      <series path>/GAX_products/<product>/. "" is the
%                      producer's server
%     MaxTries (4)     (1,1) double  attempts per request on a transient
%                      failure (HTTP 429, 5xx, a network error), with
%                      exponential backoff between them; not forwarded
%                      when omitted, so the transport's default 4 applies.
%                      Not used by List = true or with a Proxy
%     BaseDelay (2)    (1,1) double  [s] first backoff wait, doubled after
%                      every failed attempt; not forwarded when omitted.
%                      Not used by List = true or with a Proxy
%     Nmax (NaN)       (1,1) double  "itsg": 60 | 96 | 120 for the monthly
%                      solutions, 96 | 120 for "sinex" (v12.1.1), NaN = 96;
%                      the daily ones are n40 only (Nmax reaches them only
%                      when Product is "daily" alone), and "background"
%                      ignores it
%     Daily (false)    (1,1) logical  "itsg": the daily Kalman solutions;
%                      MONTHS = "all" is refused for them (tens of GB).
%                      The same as Product = "daily"; with any other
%                      Product but the default it is refused (badProduct)
%     Product ("monthly")  (1,:) string  "itsg": "monthly" | "daily" |
%                      "sinex" | "background" | "all" - the ITSG products
%                      to fetch for each month, several allowed; "all" is
%                      the four. Not taken by "all" (v12.1.0)
%     Release ("")     (1,1) string  not taken by "all"; "itsg": "ITSG-Grace2018" |
%                      "ITSG-Grace_operational" pins every month to that
%                      release ("" routes by epoch); "tn": the TN-13
%                      release tag in the file name ("" = "RL06.3")
%     TN14 (true)      (1,1) logical  "tn": also the GSFC TN-14 file
%     Mode ("auto")    (1,1) string  "icgem", "gax": "auto" | "archive" |
%                      "files" - the whole-series (product) archive
%                      first, falling back to file by file; or one of the
%                      two only. "files" compares the server listing with
%                      the folder (its single files and its archives'
%                      members) and fetches what is missing. "gax" with a
%                      FileList, or a mirror without the archive, takes
%                      "files"
%     Files ("*.gfc*") (1,1) string  "icgem": the file names to keep;
%                      the series archive is kept whole and must hold at
%                      least one member matching it
%     Catalogue (table())  table  "icgem": a catalogue from
%                      downloadData("icgem", List = true), to resolve
%                      SERIES without reading the page again
%     FileList (table())  table  "icgem": the series' files (name, url),
%                      from downloadData("icgem", PATH, List = true), used
%                      instead of the server listing in per-file mode;
%                      "gax": the files of the GAXSeries pages, used
%                      instead of reading them (a url holding
%                      "<series path>/GAX_products/<product>/", spaces as
%                      " " or "%20", belongs to that series' product).
%                      A url that is a local file is copied
%     PauseSec (NaN)   (1,1) double  [s] wait between downloads, which the
%                      ICGEM rate limit needs; NaN = 3 for "icgem", 1.5
%                      for "gax"
%     RateLimitRetries (3)  (1,1) double  "icgem": retries (not attempts)
%                      after a rate limit or a timeout, waiting 30, 60,
%                      120 s; unlike MaxTries, which counts attempts
%     MaxFailures (5)  (1,1) double  "gax": failures after which a
%                      product's file-by-file download stops, with a
%                      warning; the folder stays marked incomplete
%     GAXSeries (["01_GRACE/GFZ/GFZ Release 06", "01_GRACE/GFZ/GFZ Release 06.3 (GFO)"])
%                      (1,:) string  "gax": the ICGEM catalogue paths of
%                      the release series whose GAX products are fetched,
%                      each into its own folder, e.g. "01_GRACE/CSR/CSR
%                      Release 06" and "01_GRACE/CSR/CSR Release 06.3
%                      (GFO)" for CSR's
%   Removed in 11.0.0: Pause, Retries (use PauseSec, RateLimitRetries).
%
%   Outputs
%     files  (1,:) string  every selected file now on disk: downloaded,
%            updated, or present before; for an ICGEM series the
%            archive itself where it was taken whole (v9.3.0), its
%            members are read with shLowLevel.seriesFiles. With
%            List = true, the catalogue
%            table instead (itsg: idx, release, product ("monthly" |
%            "daily" | "static" | "sinex" | "background"), nmax, url;
%            icgem: idx, group, center, series, path, url, zip; a series
%            path: idx, name, url). With Check = true, the report
%            table instead: product, set (the folder or series), name,
%            status, path (where the pool holds the file or would),
%            localBytes, remoteBytes [bytes; NaN when not known],
%            localDate, remoteDate (UTC; NaT when not known), note
%     info   (1,1) struct  fields
%            product  (1,1) string  the product
%            dest     (1,1) string  the target folder ("icgem" without
%                     Dest: the series' own folder below the series
%                     root, <pool>/GravityField/series/<group>_<center>_
%                     <series>; the root itself when several series are
%                     selected; "itsg" without Dest: series/itsg,
%                     the files in the server's folders below it;
%                     List = true: "")
%            fetched  (1,:) string  files downloaded by this call
%            updated  (1,:) string  files replaced by a fresh copy
%            skipped  (1,:) string  files left as they were (present, or
%                     kept after a failed refresh)
%            failed   (1,:) string  what did not arrive, with the reason
%                     ("NAME (identifier): message")
%            missing  (1,:) string  "gax": "<series> <product>" a
%                     release does not carry (v12.2.0);
%                     "itsg": months (days) not obtained,
%                     whether not offered or failed to download or parse;
%                     "itsg" reports these here, not in failed. With
%                     several Products each entry is "<product> <month>",
%                     e.g. "sinex 2010-01"
%            modes    (1,:) string  "icgem": per selected series, the path
%                     taken - "archive" | "files" | "present" | "model";
%                     "gax": the same per series and product fetched
%            source   (1,1) string  the server or mirror read
%            parts    (1,:) struct  "all": one report of this layout per
%                     product call (GravIS twice: the tables, then the
%                     rest); [] for a single product
%            check    table  Check = true: per product and set, the
%                     number of files of each status (product, set,
%                     present, missing, stale, extra, notOffered,
%                     unchecked); [] otherwise (v12.3.0)
%
%   Example
%     pool = "E:/DATAPOOL";                    % your pool, an existing folder
%     shLowLevel.downloadData("itsg", "all", DataPool = pool);     % all months, n96
%     shLowLevel.downloadData("itsg", "all", Product = ["sinex", "background"], ...
%         DataPool = pool);
%     shLowLevel.downloadData("itsg", 2002:2026, Product = "all", DataPool = pool);
%     shLowLevel.downloadData("tn", Update = true, DataPool = pool);   % refresh TN-13/14
%     shLowLevel.downloadData("ddk", 3, DataPool = pool);
%     shLowLevel.downloadData("gravis", DataPool = pool);          % aux, basins, TWS grid
%     [f, info] = shLowLevel.downloadData("all", DataPool = pool);  % everything, or update it
%     shLowLevel.downloadData("all", ["itsg", "tn", "gravis"], DataPool = pool);
%     T = shLowLevel.downloadData("icgem", List = true);
%     T(T.center == "COST-G", ["idx", "series"])
%     [f, info] = shLowLevel.downloadData("icgem", "COST-G_RL02", DataPool = pool);
%     shLowLevel.downloadData("icgem", "COST-G_RL02", Update = "new", ...
%         DataPool = pool);                                        % new months
%     R = shLowLevel.downloadData("all", Check = true, DataPool = pool);  % what is out of date
%     R(R.status ~= "present", ["product", "set", "name", "status"])
%     shLowLevel.downloadData("tn", Check = true, DataPool = pool);    % stale TN-13/14?
%     shLowLevel.downloadData("gax", ["GAC", "GAD"], DataPool = pool, GAXSeries = ...
%         ["01_GRACE/CSR/CSR Release 06", "01_GRACE/CSR/CSR Release 06.3 (GFO)"]);
%     ts = shSeries.fromFolder(fileparts(f(1)), Pattern = "*.gfc*");
%
%   Cite the producer (ITSG-Grace2018/ITSG-Grace_operational, the ICGEM
%   series' centre, Kusche et al. for DDK, the TN authors, GravIS:
%   Dahle et al. 2025, the GROOPS Love numbers' authors, CSR mascons:
%   Save 2020, doi:10.15781/cgq9-nh24) when you
%   publish; docs/DATA_POOL.md 6.1 lists each licence.
%
%   Error identifiers
%     shLowLevel:downloadData:checkOption
%         Check and List were both given
%     shLowLevel:downloadData:listNotOffered
%         List = true for "tn", "ddk" or "gax", which have no catalogue
%     shLowLevel:downloadData:destInToolbox
%         Dest lies inside the toolbox folder
%     shLowLevel:downloadData:noDataPool
%         neither DataPool nor Dest was given (and List is false): no
%         pool is looked up, say where the files go
%     shLowLevel:downloadData:pathNotAbsolute
%         DataPool or Dest is not an absolute path
%     shLowLevel:downloadData:poolNotFolder
%         DataPool is not an existing folder (the pool root is not created)
%     shLowLevel:downloadData:noSelection
%         "itsg" or "icgem" without a selection
%     shLowLevel:downloadData:badMonth
%         "itsg": a year outside 2002..2100, or a month not "YYYY-MM"
%     shLowLevel:downloadData:badNmax
%         "itsg": Nmax not one the product is released at (Nmax = 60
%         with a Product that includes "sinex" is refused before any
%         product is fetched)
%     shLowLevel:downloadData:allDaily
%         "itsg": MONTHS = "all" with Daily = true, or with a Product
%         that includes "daily"
%     shLowLevel:downloadData:emptyFolder
%         "itsg": MONTHS = "all" and the release folder lists no .gfc;
%         "sinex", "background": no release folder lists a file of the
%         product
%     shLowLevel:downloadData:noITSGRelease
%         "itsg", List = true: no ITSG release under the base URL
%     shLowLevel:downloadData:notFound
%         "icgem": no series of that name
%     shLowLevel:downloadData:ambiguous
%         "icgem": the name matches more than one series
%     shLowLevel:downloadData:badIdx
%         "icgem": row numbers outside the catalogue
%     shLowLevel:downloadData:badRow
%         "icgem": a table that is not one catalogue row with a url
%     shLowLevel:downloadData:emptySeries
%         "icgem": the archive or listing holds no file matching Files
%     shLowLevel:downloadData:parseFailed
%         "icgem": no series parsed from the catalogue page (its layout
%         may have changed)
%     shLowLevel:downloadData:noSeriesFiles
%         "icgem": no file parsed from a series page
%     shLowLevel:downloadData:rateLimited
%         warning - ICGEM refused requests (HTTP 429) and the download
%         stopped; the series (products) not reached yet are not
%         requested either (v12.2.0). Call again later, with Update =
%         "new": it fetches only what is missing
%     shLowLevel:downloadData:updateFailed
%         warning - a refresh failed ("NAME: message"); the file on disk
%         stays and is checked again
%     shLowLevel:downloadData:tnFailed
%         warning - "tn" with Quiet = false: the entries of info.failed,
%         listed once more
%     shLowLevel:downloadData:badProduct
%         "gax": a product other than GAA/GAB/GAC/GAD; "itsg": Daily =
%         true with a Product other than "monthly" or "daily"
%     shLowLevel:downloadData:noGAXFiles
%         "gax": no product offered by any of the GAXSeries (before
%         v12.2.0: listed on none of their pages)
%     shLowLevel:downloadData:tooManyFailures
%         warning - "gax": MaxFailures reached, the product stopped
%     shLowLevel:downloadData:badUpdate
%         Update is not false, true or "new"
%     shLowLevel:downloadData:badGravISItem
%         "gravis": an item other than aux, basins, tws, obp, ais, gis
%     shLowLevel:downloadData:noGravISFiles
%         "gravis": the item's folder lists no file of its pattern;
%         caught per item, so it reaches you in info.failed
%     shLowLevel:downloadData:badFile
%         "gravis", "mascon": a file arrived empty, as an error page, or
%         does not read as netCDF, gzip or GeoJSON; caught per file
%     shLowLevel:downloadData:badMasconName
%         "mascon": a name that is not a .nc file name without a path
%     shLowLevel:downloadData:unknownLoveFile
%         "loveNumbers": a name that is not a file of the GROOPS set
%     shLowLevel:downloadData:badAllProduct
%         "all": a product that is not one of the eight
%     shLowLevel:downloadData:allOption
%         "all" with Dest, List, Release, Daily, Product, Catalogue or FileList,
%         or with a BaseURL that is not a local folder
%     shLowLevel:downloadData:mirrorMissing
%         warning - a local mirror lacks a requested file ("NAME: not in
%         mirror: PATH"); the file is in info.failed under this
%         identifier (on Update the file on disk is kept and updateFailed
%         warns instead). "gravis": an item whose mirror folder is
%         missing is in info.failed under it (caught per item)
%     shLowLevel:downloadData:httpStatus
%         a request answered with a status that is not retried (404, ...);
%         caught per file, so it reaches you in info.failed
%     shLowLevel:downloadData:httpFailed
%         a request still failed after MaxTries; caught per file
%     shLowLevel:downloadData:proxyHttpError
%         a request through Proxy answered other than 200; caught per file
%     shLowLevel:downloadData:removedName
%         Pause was given; it was removed in 11.0.0 (use PauseSec). It
%         stays declared only for this error, as MATLAB would otherwise
%         take it as a prefix of PauseSec
%
%   See also shLowLevel.dataCatalogue, shLowLevel.dataFolder,
%   setup_shAnalysis, shSeries.fromFolder, shLowLevel.seriesFiles,
%   shLowLevel.standardChain
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-30 (v9.1.0); "gravis", "loveNumbers", "mascon" and "all" 2026-12-01
%   (v9.2.0); the ICGEM series archive kept as downloaded 2026-12-01
%   (v9.3.0); the ITSG server layout 2026-12-09 (v12.0.0); the ITSG
%   Product option 2026-12-09 (v12.1.0); the SINEX folder per degree
%   2026-12-09 (v12.1.1); GAX per release series and Update = "new"
%   2026-12-10 (v12.2.0); Check 2026-12-10 (v12.3.0); DataPool required,
%   absolute paths, by Claude (Fable 5.2), 2026-12-11 14:40 UTC
%   (v13.0.0). The lanes are the v7.0.0 fetchers (fetchITSG,
%   fetchICGEM, fetchTN, fetchDDK, fetchGAX, httpFetch, Claude Fable 5
%   and Opus 5.5, 2026-08-07..2026-11-07), restored as private helpers.
arguments
    product (1,1) string {mustBeMember(product, ...
        ["itsg", "icgem", "tn", "ddk", "gax", "gravis", "loveNumbers", ...
        "mascon", "all"])}
    selection = []
    opts.List (1,1) logical = false
    opts.Check (1,1) logical = false
    opts.Dest (1,1) string = ""
    opts.DataPool (1,1) string = ""
    opts.Update (1,1) {mustBeUpdate} = false
    opts.Quiet (1,1) logical = false
    opts.Timeout (1,1) double = NaN
    opts.Proxy (1,1) string = ""
    opts.BaseURL (1,1) string = ""
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive}
    opts.BaseDelay (1,1) double {mustBePositive}
    opts.Nmax (1,1) double = NaN
    opts.Daily (1,1) logical = false
    opts.Product (1,:) string {mustBeNonempty, mustBeMember(opts.Product, ...
        ["monthly", "daily", "sinex", "background", "all"])} = "monthly"
    opts.Release (1,1) string = ""
    opts.TN14 (1,1) logical = true
    opts.Mode (1,1) string {mustBeMember(opts.Mode, ...
        ["auto", "archive", "files"])} = "auto"
    opts.Files (1,1) string = "*.gfc*"
    opts.Catalogue table = table()
    opts.FileList table = table()
    opts.PauseSec (1,1) double = NaN
    opts.RateLimitRetries (1,1) double {mustBeInteger, mustBeNonnegative} = 3
    opts.MaxFailures (1,1) double {mustBePositive} = 5
    opts.GAXSeries (1,:) string = ["01_GRACE/GFZ/GFZ Release 06", ...
        "01_GRACE/GFZ/GFZ Release 06.3 (GFO)"]
    opts.Pause
end
if isfield(opts, 'Pause')
    error('shLowLevel:downloadData:removedName', ...
        'Pause was removed in 11.0.0; use PauseSec.');
end
for q = [opts.Dest, opts.DataPool]
    if strlength(q) > 0 && ~isAbsPath(q)
        error('shLowLevel:downloadData:pathNotAbsolute', ...
            ['"%s" is not an absolute path. DataPool and Dest are named ' ...
             'by their full path; nothing is looked up.'], q);
    end
end
if strlength(opts.Dest) > 0 && insideToolbox(opts.Dest)
    error('shLowLevel:downloadData:destInToolbox', ...
        ['Dest %s lies inside the toolbox folder. Downloads belong to ' ...
         'the data pool: give DataPool, or a Dest outside the toolbox.'], ...
        opts.Dest);
end
% where the files go is the caller's to say (v13.0.0): the pool, whose
% root must exist - the product folders below it are made here - or Dest.
% Only the catalogue listing (List = true) writes nothing and needs neither
gf = "";                       % <pool>/GravityField
if strlength(opts.DataPool) > 0
    if ~isfolder(opts.DataPool)
        error('shLowLevel:downloadData:poolNotFolder', ...
            ['DataPool "%s" is not an existing folder. The pool root is ' ...
             'not created: make it, or name the pool you have.'], opts.DataPool);
    end
    gf = shLowLevel.dataFolder(DataPool = opts.DataPool);
elseif strlength(opts.Dest) == 0 && ~opts.List
    error('shLowLevel:downloadData:noDataPool', ...
        ['Say where the files go: DataPool = <the pool''s absolute ' ...
         'folder> (each product then lands in its folder below ' ...
         '<pool>/GravityField, docs/DATA_POOL.md section 6.1), or Dest = ' ...
         '<one absolute folder>. No pool is looked up.']);
end
hopt = retryOptions(opts);
none = strings(1, 0);
info = struct('product', product, 'dest', "", 'fetched', none, ...
    'updated', none, 'skipped', none, 'failed', none, 'missing', none, ...
    'modes', none, 'source', opts.BaseURL, 'parts', [], 'check', []);

if opts.Check && opts.List
    error('shLowLevel:downloadData:checkOption', ...
        ['Check and List are two questions: List = true shows the ' ...
         'server''s catalogue, Check = true compares it with the pool.']);
end
if product == "all"
    [files, info] = downloadAll(selection, opts, info);
    return
end
chk = [];                % the check rows of the lanes (v12.3.0)
% Update: false | true | "new" (v12.2.0); the lanes take a logical, and
% "new" reaches the ICGEM series and GAX lanes as New
newOnly = isstring(opts.Update) || ischar(opts.Update);
opts.Update = ~newOnly && logical(opts.Update);

if opts.List
    files = listCatalogue(product, selection, opts);
    return
end

switch product
    case "itsg"
        prods = itsgProducts(opts);
        o = {'Release', opts.Release, ...
            'Timeout', timeoutOr(opts, 60), 'Proxy', opts.Proxy, ...
            'Update', opts.Update, 'Quiet', opts.Quiet, 'Dest', opts.Dest, ...
            'DataFolder', gf};
        if strlength(opts.BaseURL) > 0, o = [o, {'BaseURL', opts.BaseURL}]; end
        if isempty(selection), selection = ""; end
        several = numel(prods) > 1;
        if several && any(prods == "daily") && isscalar(string(selection)) ...
                && string(selection) == "all"
            error('shLowLevel:downloadData:allDaily', ...
                ['MONTHS = "all" with a Product that includes "daily" ' ...
                 'would fetch tens of GB; give years, e.g. 2002:2026.']);
        end
        if any(prods == "sinex") && opts.Nmax == 60
            error('shLowLevel:downloadData:badNmax', ...
                ['The SINEX normal equations are released at n96 and n120 ' ...
                 'only; give Nmax = 96 or 120, or fetch "sinex" separately.']);
        end
        files = strings(1, 0);
        for p = prods
            nm = opts.Nmax;
            if p == "daily" && several, nm = NaN; end   % n40, whatever Nmax
            [f, r] = fetchITSG(selection, o{:}, 'Nmax', nm, 'Sampling', p, ...
                'Check', opts.Check, hopt{:});
            if opts.Check, chk = [chk, r.check]; end %#ok<AGROW>
            files = [files, reshape(string(f), 1, [])]; %#ok<AGROW>
            info.dest = r.dest; info.source = r.base;
            info.fetched = [info.fetched, r.fetched];
            info.updated = [info.updated, r.updated];
            info.skipped = [info.skipped, r.skipped];
            if several
                info.missing = [info.missing, p + " " + r.missing];
            else
                info.missing = r.missing;
            end
        end

    case "icgem"
        if ~opts.Check && (isempty(selection) || ((isstring(selection) || ischar(selection)) ...
                && all(strlength(string(selection)) == 0)))
            error('shLowLevel:downloadData:noSelection', ...
                ['Name the ICGEM series to download (a name, catalogue ' ...
                 'rows, or one catalogue row); see ' ...
                 'shLowLevel.downloadData("icgem", List = true).']);
        end
        if ischar(selection), selection = string(selection); end
        pause0 = opts.PauseSec;
        if isnan(pause0), pause0 = 3; end
        o = {'Dest', opts.Dest, 'DataFolder', gf, ...
            'Timeout', timeoutOr(opts, 300), ...
            'Proxy', opts.Proxy, 'Update', opts.Update, ...
            'Quiet', opts.Quiet, 'PauseSec', pause0, 'Retries', opts.RateLimitRetries, ...
            'Type', "temporal", 'Files', opts.Files, 'Mode', opts.Mode, ...
            'Catalogue', opts.Catalogue, 'FileList', opts.FileList, ...
            'New', newOnly, 'Check', opts.Check};
        [files, r] = fetchICGEM(selection, o{:}, hopt{:});
        if opts.Check, chk = r.check; end
        info.dest = opts.Dest;
        if strlength(info.dest) == 0
            info.dest = string(fullfile(gf, 'series'));
            % one series: its own folder, <pool>/series/<group>_<center>_<series>
            fld = unique(regexprep(reshape(string(files), [], 1), '[\\/][^\\/]*$', ''));
            if isscalar(r) && isscalar(fld) && strlength(fld) > 0
                info.dest = fld;
            end
        end
        info.source = "https://icgem.gfz.de";
        for k = 1:numel(r)
            info.fetched = [info.fetched, reshape(r(k).fetched, 1, [])];
            info.updated = [info.updated, reshape(r(k).refreshed, 1, [])];
            info.modes(end+1) = r(k).mode;
            if r(k).failed
                info.failed(end+1) = r(k).url + " (incomplete)";
            end
        end
        info.skipped = setdiff(reshape(string(files), 1, []), ...
            [info.fetched, info.updated], 'stable');

    case "tn"
        prov = ["GFZ", "CSR", "JPL"];
        if ~isempty(selection), prov = string(selection); end
        rel = opts.Release;
        if strlength(rel) == 0, rel = "RL06.3"; end
        o = {'Providers', prov, 'TN14', opts.TN14, 'Release', rel, ...
            'Update', opts.Update, 'Dest', opts.Dest, 'DataFolder', gf, ...
            'BaseURL', opts.BaseURL, 'Proxy', opts.Proxy, ...
            'Timeout', timeoutOr(opts, 60), 'Quiet', opts.Quiet, ...
            'Check', opts.Check};
        [files, r] = fetchTN(o{:}, hopt{:});
        chk = r.check;
        info.dest = r.dest;
        info.source = fileparts(r.urls(1));
        info.fetched = r.dest + filesep + r.fetched;
        info.updated = r.dest + filesep + r.updated;
        info.skipped = r.dest + filesep + r.skipped;
        info.failed = r.failed;

    case "ddk"
        lev = 1:8;
        if ~isempty(selection), lev = double(selection); end
        o = laneOptions(opts, 120, gf);
        [files, r] = fetchDDK(lev, o{:}, hopt{:});
        chk = r.check;
        info = mergeLaneReport(info, r, r.url);

    case "gax"
        prods = ["GAD", "GAA"];
        if ~isempty(selection), prods = string(selection); end
        pause0 = opts.PauseSec;
        if isnan(pause0), pause0 = 1.5; end
        [files, r] = fetchGAX(opts.Dest, hopt{:}, Products = prods, ...
            Series = opts.GAXSeries, Update = opts.Update, New = newOnly, ...
            Mode = opts.Mode, MaxFailures = opts.MaxFailures, ...
            PauseSec = pause0, Retries = opts.RateLimitRetries, ...
            Timeout = timeoutOr(opts, 300), BaseURL = opts.BaseURL, Proxy = opts.Proxy, ...
            Quiet = opts.Quiet, FileList = opts.FileList, Check = opts.Check, ...
            DataFolder = gf);
        if opts.Check, chk = r.check; end
        info.dest = opts.Dest;
        if strlength(info.dest) == 0
            info.dest = string(fullfile(gf, 'series', 'GAX'));
        end
        info.source = "https://icgem.gfz.de";
        if strlength(opts.BaseURL) > 0, info.source = opts.BaseURL; end
        for k = 1:numel(r.parts)
            q = r.parts(k);
            info.fetched = [info.fetched, q.fetched];
            info.updated = [info.updated, q.refreshed];
            if q.mode ~= "", info.modes(end+1) = q.mode; end
            if q.failed == "not offered"
                info.missing(end+1) = q.series + " " + q.product;
            elseif q.failed ~= ""
                info.failed(end+1) = q.series + " " + q.product + " " + q.failed;
            end
        end
        info.skipped = setdiff(reshape(string(files), 1, []), ...
            [info.fetched, info.updated], 'stable');

    case "gravis"
        items = ["aux", "basins", "tws"];
        if ~isempty(selection), items = reshape(string(selection), 1, []); end
        known = ["aux", "basins", "tws", "obp", "ais", "gis"];
        bad = setdiff(items, known);
        if ~isempty(bad)
            error('shLowLevel:downloadData:badGravISItem', ...
                'Unknown GravIS item "%s"; the items are %s.', bad(1), ...
                strjoin(known, ', '));
        end
        o = laneOptions(opts, 300, gf);
        [files, r] = fetchGravIS(items, o{:}, hopt{:});
        chk = r.check;
        info = mergeLaneReport(info, r, r.source);

    case "loveNumbers"
        names = "all";
        if ~isempty(selection), names = reshape(string(selection), 1, []); end
        o = laneOptions(opts, 60, gf);
        [files, r] = fetchLoveNumbers(names, o{:}, hopt{:});
        chk = r.check;
        info = mergeLaneReport(info, r, r.source);

    case "mascon"
        names = "CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc";
        if ~isempty(selection), names = reshape(string(selection), 1, []); end
        o = laneOptions(opts, 600, gf);
        [files, r] = fetchMascon(names, o{:}, hopt{:});
        chk = r.check;
        info = mergeLaneReport(info, r, r.source);
end
if opts.Check
    [files, info] = checkReport(product, chk, info, opts.Quiet);
    return
end
files = reshape(string(files), 1, []);
if ~opts.Quiet
    fprintf(['downloadData %s: %d fetched, %d updated, %d present, ' ...
        '%d failed, %d not offered -> %s\n'], product, ...
        numel(info.fetched), numel(info.updated), numel(info.skipped), ...
        numel(info.failed), numel(info.missing), info.dest);
end
end

function t = timeoutOr(opts, dflt)
t = opts.Timeout;
if isnan(t), t = dflt; end
end

function o = laneOptions(opts, timeoutDefault, gf)
%LANEOPTIONS The name-value options the ddk, gravis, loveNumbers and mascon
%   lanes share: Dest, BaseURL, Timeout (TIMEOUTDEFAULT when NaN), Proxy, ...
o = {'Dest', opts.Dest, 'DataFolder', gf, 'BaseURL', opts.BaseURL, ...
    'Timeout', timeoutOr(opts, timeoutDefault), 'Proxy', opts.Proxy, ...
    'Update', opts.Update, 'Quiet', opts.Quiet, 'Check', opts.Check};
end

function info = mergeLaneReport(info, r, source)
%MERGELANEREPORT Copy a lane's report R into INFO: dest, the fetched,
%   updated, skipped and failed lists, and SOURCE as info.source.
info.dest = r.dest; info.source = source;
info.fetched = r.fetched; info.updated = r.updated;
info.skipped = r.skipped; info.failed = r.failed;
end

function T = listCatalogue(product, selection, opts)
%LISTCATALOGUE The server's catalogue for "itsg" and "icgem".
switch product
    case "itsg"
        o = {'Timeout', timeoutOr(opts, 30)};
        if strlength(opts.BaseURL) > 0, o = [o, {'BaseURL', opts.BaseURL}]; end
        T = listITSG(o{:});
    case "icgem"
        o = {'Type', "temporal", 'Timeout', timeoutOr(opts, 60)};
        if strlength(opts.BaseURL) > 0, o = [o, {'Source', opts.BaseURL}]; end
        if ~isempty(selection) && strlength(string(selection)) > 0
            o = [o, {'Series', string(selection)}];
        end
        T = listICGEM(o{:});
    otherwise
        error('shLowLevel:downloadData:listNotOffered', ...
            ['"%s" has no catalogue: its files are fixed (see ' ...
             'docs/DATA_POOL.md 6.1). List = true is for "itsg" and ' ...
             '"icgem".'], product);
end
end

function [files, info] = downloadAll(selection, opts, info)
%DOWNLOADALL Every product with its default selection, into the pool.
%   One product failing does not stop the others: its error is caught and
%   reported in info.failed as "<product> (<identifier>): <message>".
allP = ["itsg", "icgem", "tn", "ddk", "gax", "gravis", "loveNumbers", "mascon"];
prods = allP;
if ~isempty(selection), prods = reshape(string(selection), 1, []); end
bad = setdiff(prods, allP);
if ~isempty(bad)
    error('shLowLevel:downloadData:badAllProduct', ...
        'Unknown product "%s" for "all"; the products are %s.', bad(1), ...
        strjoin(allP, ', '));
end
prods = allP(ismember(allP, prods));            % the fixed order
taken = ["Dest", "List", "Release", "Daily", "Catalogue", "FileList"];
given = taken(arrayfun(@(n) isfield(opts, n) && ~isDefault(opts.(n)), taken));
if ~isequal(opts.Product, "monthly")
    given = [given, "Product"];
end
if ~isempty(given)
    error('shLowLevel:downloadData:allOption', ...
        ['%s is not taken by "all": every product goes to its pool ' ...
         'folder with its default selection. Call the product itself ' ...
         'for that.'], given(1));
end
if strlength(opts.BaseURL) > 0 && ~isfolder(opts.BaseURL)
    error('shLowLevel:downloadData:allOption', ...
        ['BaseURL for "all" is a local mirror root holding one folder per ' ...
         'product (itsg, tn, ddk, gax, gravis, loveNumbers, mascon); %s is ' ...
         'not a folder.'], ...
        opts.BaseURL);
end
info.dest = shLowLevel.dataFolder(DataPool = opts.DataPool);
if ~opts.Quiet
    fprintf(['downloadData all -> %s\n  %s\n  Files already present are ' ...
        'skipped; TN-13/14 and the GravIS correction tables are refreshed.\n'], ...
        info.dest, strjoin(prods, ", "));
    if any(prods == "icgem")
        fprintf(['  "icgem" takes every series of the ICGEM catalogue, by ' ...
            'far the largest part; see downloadData("icgem", List = true).\n']);
    end
end
% the options every lane takes, and those of a lane, as the user gave them
common = [{'Quiet', opts.Quiet, 'Timeout', opts.Timeout, 'Proxy', opts.Proxy, ...
    'Check', opts.Check, 'DataPool', opts.DataPool}, retryOptions(opts)];
calls = struct('product', {}, 'selection', {}, 'extra', {});
for p = prods
    mir = {};
    if strlength(opts.BaseURL) > 0
        mir = {'BaseURL', string(fullfile(opts.BaseURL, p))};
    end
    switch p
        case "itsg"
            calls(end+1) = struct('product', p, 'selection', "all", ...
                'extra', {[{'Nmax', opts.Nmax, 'Update', opts.Update}, mir]}); %#ok<AGROW>
        case "icgem"         % a check: the series the pool holds
            calls(end+1) = struct('product', p, 'selection', ...
                ternary(opts.Check, "", "all"), ...
                'extra', {{'Mode', opts.Mode, 'Files', opts.Files, ...
                'PauseSec', opts.PauseSec, 'RateLimitRetries', opts.RateLimitRetries, ...
                'Update', opts.Update}}); %#ok<AGROW>
        case "tn"       % grows every month under the same file name
            calls(end+1) = struct('product', p, 'selection', [], ...
                'extra', {[{'TN14', opts.TN14, 'Update', true}, mir]}); %#ok<AGROW>
        case "gax"
            calls(end+1) = struct('product', p, 'selection', [], ...
                'extra', {[{'PauseSec', opts.PauseSec, 'Update', opts.Update, ...
                'MaxFailures', opts.MaxFailures, 'GAXSeries', opts.GAXSeries, ...
                'Mode', opts.Mode, 'RateLimitRetries', opts.RateLimitRetries}, mir]}); %#ok<AGROW>
        case "gravis"   % the correction tables trail the solutions
            calls(end+1) = struct('product', p, 'selection', "aux", ...
                'extra', {[{'Update', true}, mir]}); %#ok<AGROW>
            calls(end+1) = struct('product', p, 'selection', ["basins", "tws"], ...
                'extra', {[{'Update', opts.Update}, mir]}); %#ok<AGROW>
        otherwise       % ddk, loveNumbers, mascon
            calls(end+1) = struct('product', p, 'selection', [], ...
                'extra', {[{'Update', opts.Update}, mir]}); %#ok<AGROW>
    end
end
files = strings(1, 0);
if opts.Check, files = emptyReport(); end
parts = info([]);
for c = calls
    try
        [f, r] = shLowLevel.downloadData(c.product, c.selection, common{:}, ...
            c.extra{:});
    catch err
        info.failed(end+1) = c.product + " (" + string(err.identifier) + "): " ...
            + err.message;
        if ~opts.Quiet
            fprintf('  [fail] %s: %s\n', c.product, err.identifier);
        end
        continue
    end
    if opts.Check
        files = [files; f]; %#ok<AGROW>
    else
        files = [files, f]; %#ok<AGROW>
    end
    parts(end+1) = r; %#ok<AGROW>
    for fn = ["fetched", "updated", "skipped", "failed", "missing", "modes"]
        info.(fn) = [info.(fn), r.(fn)];
    end
end
info.parts = parts;
info.source = opts.BaseURL;
if opts.Check
    info.check = checkSummary(files);
    if ~opts.Quiet, printSummary("all", info.check); end
    return
end
if ~opts.Quiet
    fprintf(['downloadData all: %d fetched, %d updated, %d present, ' ...
        '%d failed, %d not offered -> %s\n'], numel(info.fetched), ...
        numel(info.updated), numel(info.skipped), numel(info.failed), ...
        numel(info.missing), info.dest);
end
end

function [T, info] = checkReport(product, chk, info, quiet)
%CHECKREPORT The Check = true answer (v12.3.0): one row per file, the
%   product in front, and the summary per set in info.check.
T = emptyReport();
if ~isempty(chk)
    R = struct2table(chk(:), 'AsArray', true);
    R.product = repmat(product, height(R), 1);
    T = [T; R(:, T.Properties.VariableNames)];
end
info.check = checkSummary(T);
if ~quiet, printSummary(product, info.check); end
end

function T = emptyReport()
%EMPTYREPORT The Check report with no row: its columns and their types.
s0 = strings(0, 1); n0 = zeros(0, 1); t0 = NaT(0, 1, 'TimeZone', 'UTC');
T = table(s0, s0, s0, s0, s0, n0, n0, t0, t0, s0, 'VariableNames', ...
    {'product', 'set', 'name', 'status', 'path', 'localBytes', ...
    'remoteBytes', 'localDate', 'remoteDate', 'note'});
end

function S = checkSummary(T)
%CHECKSUMMARY Per product and set: the files of each status.
st = ["present", "missing", "stale", "extra", "notOffered", "unchecked"];
[g, prod, set] = findgroups(T.product, T.set);
S = table(prod, set, 'VariableNames', {'product', 'set'});
if isempty(g), S = table(strings(0, 1), strings(0, 1), ...
        'VariableNames', {'product', 'set'}); end
for k = 1:numel(st)
    if isempty(g)
        S.(st(k)) = zeros(0, 1);
    else
        S.(st(k)) = accumarray(g, double(T.status == st(k)), [height(S), 1]);
    end
end
end

function printSummary(product, S)
%PRINTSUMMARY One line per set and a total.
for k = 1:height(S)
    fprintf(['  %-40s %4d present, %4d missing, %3d stale, %3d extra, ' ...
        '%3d not offered, %3d unchecked\n'], S.product(k) + " " + S.set(k), ...
        S.present(k), S.missing(k), S.stale(k), S.extra(k), ...
        S.notOffered(k), S.unchecked(k));
end
fprintf(['downloadData %s, Check: %d present, %d missing, %d stale, ' ...
    '%d extra, %d not offered, %d unchecked (nothing downloaded)\n'], ...
    product, sum(S.present), sum(S.missing), sum(S.stale), sum(S.extra), ...
    sum(S.notOffered), sum(S.unchecked));
end

function prods = itsgProducts(opts)
%ITSGPRODUCTS The ITSG products Product and Daily select, in the fixed
%   order monthly, daily, sinex, background; Daily = true is Product =
%   "daily" and is refused beside any other Product but the default.
order = ["monthly", "daily", "sinex", "background"];
want = opts.Product;
if any(want == "all"), want = order; end
if opts.Daily
    if ~all(want == "monthly" | want == "daily")
        error('shLowLevel:downloadData:badProduct', ...
            ['Daily = true is Product = "daily"; it cannot be combined ' ...
             'with Product = "%s". Give Product alone.'], ...
            strjoin(opts.Product, '", "'));
    end
    want = "daily";
end
prods = order(ismember(order, want));
end

function tf = isDefault(v)
%ISDEFAULT True for the default of the options "all" refuses.
tf = (isstring(v) && all(strlength(v) == 0)) || (islogical(v) && ~any(v)) ...
    || (istable(v) && isempty(v));
end

function mustBeUpdate(v)
%MUSTBEUPDATE Update is false, true or "new".
ok = (islogical(v) || isnumeric(v)) && isscalar(v) && any(v == [0 1]);
ok = ok || ((isstring(v) && isscalar(v)) || (ischar(v) && isrow(v))) ...
    && strcmpi(string(v), "new");
if ~ok
    error('shLowLevel:downloadData:badUpdate', ...
        'Update is false, true or "new".');
end
end
