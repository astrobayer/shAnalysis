function summary = setup_shAnalysis(opts)
%SETUP_SHANALYSIS One-call setup: path, saved path, docs, test data and data downloads.
%
%   setup_shAnalysis                        EVERYTHING, by default
%                                           (v7.0.0, the data-pool
%                                           convention, docs/DATA_POOL.md
%                                           section 5): the path, saved
%                                           (savepath); the help-browser
%                                           search index; the test
%                                           fixtures into
%                                           <pool>/Fixtures/shAnalysis;
%                                           and every data level up to
%                                           "all". The sizes are printed
%                                           before anything is fetched.
%   setup_shAnalysis(DataPool = "E:/DATAPOOL")  the same, and stores the
%                                           pool root for every toolbox
%                                           (preference astrobayer/dataPool)
%   setup_shAnalysis(Save = false, Download = "none", Docs = false, ...
%       Fixtures = false)                   the path for this session only
%   setup_shAnalysis(Download = "core")     + TN-14 and TN-13 files only
%   setup_shAnalysis(DryRun = true, ...)    print/return the plan, do
%                                           NOTHING (no path change, no
%                                           folders, no network)
%
%   Download levels are CUMULATIVE ("several levels"):
%     "none"     no data download.
%     "core"     shLowLevel.fetchTN: GSFC TN-14 (C20/C30) + TN-13 geocenter
%                files (GFZ/CSR/JPL, ~0.2 MB total) - the low-degree
%                completion chain. Every file is verified by parse.
%     "filters"  core + shLowLevel.fetchDDK(DDK): anisotropic DDK
%                decorrelation matrices (9.8 MB each).
%     "starter"  filters + shLowLevel.fetchITSG(Months, Nmax=Nmax): a small
%                monthly-solution starter set - by default the n96
%                companions of the two shipped n60 fixture months
%                (2008-04 GRACE, 2025-12 GRACE-FO).
%     "all"      starter + shLowLevel.fetchITSG("all", Nmax=Nmax): the
%                complete monthly archive (2002 -> present, both
%                releases; ~0.45 MB a month at n96, ~0.18 MB at n60 -
%                about 120 MB at n96 in 2026). The default (v7.0.0).
%   Downloads land in shLowLevel.dataFolder() subfolders (TN/, DDK/,
%   series/itsg/monthly/) of the pool's product folder
%   <pool>/GravityField; never in the toolbox folder. The pool is the
%   DataPool option, then the environment variable DATAPOOL, then the
%   preference astrobayer/dataPool (shLowLevel.dataPool). Existing files
%   are skipped, so re-running is cheap and idempotent. Failures are
%   collected per file and reported. With no pool at all, every
%   download and the test data are SKIPPED with the warning
%   shAnalysis:setup:noDataPool, and the rest of the setup is done.
%
%   Test data (Fixtures = true, the default, v7.0.0): the files of
%   tests/data/SOURCES.json are put into <pool>/Fixtures/shAnalysis,
%   each checked against its recorded SHA-256; a file already there
%   with that digest is skipped. They come from the commit of the
%   fixture tag (fixtures-2026-08) of this toolbox's own repository,
%   read with git: from the toolbox's own clone when it holds that
%   commit, otherwise by a shallow fetch with the git credential the
%   user already has (credential helper, gh auth). Without one the step
%   is skipped with the warning shAnalysis:setup:testDataSkipped, which
%   says how to provide it; it never fails the install. Until v6.6.0 the
%   fixtures lived in <toolbox>/tests/test_data (where CI still checks
%   them out) or <DataFolder>/test_data; both are read for one more
%   release (shLowLevel.testDataDir), and MovePool = true moves their
%   files into <pool>/Fixtures/shAnalysis (never by default).
%
%   The five data locations (SeriesFolder, MasconFile, GravisFolder,
%   DDKFolder, TestDataFolder) need not be given (v6.6.0): left empty,
%   and with neither their environment variable nor their preference
%   set, each defaults to a place in the pool, when that place exists:
%     SeriesFolder    <DataFolder>/series/itsg/monthly  (fetchITSG fills it)
%     DDKFolder       <DataFolder>/DDK                  (fetchDDK fills it)
%     GravisFolder    <DataFolder>/GravIS
%     MasconFile      the first *.nc, by name, in <DataFolder>/mascon
%     TestDataFolder  <pool>/Fixtures/shAnalysis       (this setup fills it)
%   Order: the option here > the environment variable > the preference >
%   that default. A default that does not exist is absent - the opt-in
%   tests that need it filter themselves out - and never an error. The
%   one resolver is shLowLevel.dataLocation; summary.locations reports
%   what each resolves to.
%
%   Options
%     Save (true)         addpath + savepath (v7.0.0; until then the
%                         option Permanent, default false); if savepath
%                         fails (no write permission on pathdef.m) a
%                         warning explains the startup.m alternative
%     Permanent (logical.empty)  DEPRECATED alias of Save, read for one release
%                         with the warning shAnalysis:setup:permanentDeprecated
%     Download ("all")    "none" | "core" | "filters" | "starter" | "all"
%                         "all" extends "starter" to the FULL ITSG
%                         monthly archive at Nmax (resumable: existing
%                         files are skipped). Default "none" until v6.6.0
%     DDK (3)             subset of 1..8 for the "filters" level
%     Providers (["GFZ","CSR","JPL"])  TN-13 providers for "core"
%     Months (["2008-04","2025-12"])   months for "starter"
%     Nmax (96)           degree of the ITSG files (60 or 96)
%     Docs (true)         builddocsearchdb on html/ so the toolbox
%                         pages appear in the MATLAB help-browser search
%                         (default false until v6.6.0). Covers the
%                         narrative pages and the generated html/ref/
%                         reference pages. The index is a binary
%                         helpsearch-v* folder and is deliberately NOT
%                         committed (git ignores it): build it here, on
%                         the machine that will search it
%     Fixtures (true)     the test fixtures into <pool>/Fixtures/shAnalysis
%                         (see above); false skips the step
%     FixtureFetcher ([])  the function that delivers the fixtures,
%                         called as FETCHER(SOURCE, STAGEDIR) with one
%                         decoded tests/data/SOURCES.json source; it must
%                         write the source's files into STAGEDIR, and
%                         each is checked against its SHA-256 before it
%                         moves. Empty: git, as above. For tests, which
%                         must never download, and for a mirror
%     FixtureList ("")  the SOURCES.json to read (schema 1: id, url,
%                         files, sha256, MB, licence per source); empty:
%                         the toolbox's tests/data/SOURCES.json. For a
%                         mirror, and for tests
%     MovePool (false)    move the files of the old fixture folders into
%                         <pool>/Fixtures/shAnalysis: from
%                         <DataFolder>/test_data every file (user-supplied
%                         SINEX archives included), from
%                         <toolbox>/tests/test_data (the CI checkout) the
%                         listed files only; a listed file moves only with
%                         its recorded digest, and nothing TARGET holds
%                         already is replaced
%     DataPool ("")       the pool root; given, it is used for this call
%                         AND stored as the preference astrobayer/dataPool,
%                         which every toolbox reads. Empty: DATAPOOL, then
%                         the stored preference (shLowLevel.dataPool)
%     DataFolder ("")     DEPRECATED (v7.0.0): stored as the old
%                         preference shAnalysis/dataFolder, which is read
%                         only while no pool is set; a warning says so
%                         (shLowLevel.dataFolder(PATH)). Use DataPool
%     DryRun (false)      report the plan only - zero side effects
%     Update (false)     forward to the fetchers: refresh existing files
%                       with a safe, parse-verified swap (temporal files
%                       like TN-13/TN-14 grow monthly)
%     SeriesFolder ("")   folder of monthly .gfc files, exported as the
%                         SHX_SERIES_FOLDER environment variable AND
%                         persisted via setpref('shAnalysis',
%                         'SeriesFolder', ...). The opt-in trend
%                         regression in testScience reads the
%                         environment variable, then the preference
%                         (since v5.23.4), so it stays enabled after a
%                         restart; the real-data chain, excitation and
%                         gap-bridging tests read both too. A trend
%                         needs a real monthly series, which is far too
%                         large to ship as a
%                         fixture, and the fixture suite cannot see the
%                         class of failure that only appears on a real
%                         series of real length. Empty: the default
%                         <DataFolder>/series/itsg/monthly, if it exists
%                         (no test downloads anything)
%     MasconFile ("")     a mascon .nc, exported as SHX_MASCON_FILE and
%                         stored as preference 'MasconFile'. The opt-in
%                         readMascon check reads the environment
%                         variable, then the preference (since v5.23.4);
%                         it checks readMascon against a
%                         REAL product: the synthetic fixture writes
%                         (lon, lat, time) while the JPL file writes
%                         (time, lat, lon), and a size check passes
%                         either way. Sources: CSR (no login), GSFC, or
%                         JPL PO.DAAC (free Earthdata login). Empty: the
%                         first *.nc in <DataFolder>/mascon, if any
%     GravisFolder ("")   GravIS aux folder for the validated chains,
%                         exported as SHX_GRAVIS_FOLDER + preference
%                         'GravisFolder' (opt-in real-data tests).
%                         Empty: <DataFolder>/GravIS, if it exists
%     DDKFolder ("")      DDK filter binaries folder, exported as
%                         SHX_DDK_FOLDER + preference 'DDKFolder'.
%                         Empty: <DataFolder>/DDK, if it exists
%     TestDataFolder ("")  folder holding the test fixtures when they
%                         live elsewhere (exported as SHX_TESTDATA_FOLDER
%                         + preference; the test suites resolve it via
%                         tests/shxTestDataDir, then
%                         <pool>/Fixtures/shAnalysis if it exists, then
%                         the two old folders for one release)
%     Quiet (false)       suppress progress output (the warnings stay)
%     Proxy ("")  per-call proxy URL, e.g. "http://proxy:8080" (empty: MATLAB Web Preferences)
%
%   Outputs
%     summary struct:
%       root        (1,1) string   toolbox root folder
%       pathAction  (1,1) string   "already-on-path" | "added-temporarily"
%                                  | "added-permanently" | "planned"
%       dataPool    (1,1) string   the pool root; "" when none is set
%       dataFolder  (1,1) string   download target root; "" when no data
%                                  folder is set
%       testDataFolder (1,1) string  where the fixtures went
%                                  (<pool>/Fixtures/shAnalysis); "" when
%                                  Fixtures is false or no pool is set
%       sizeMB      (1,1) double   the planned download, at most, in MB
%                                  (files already present are skipped)
%       plan        (1,:) string   human-readable action list, sizes included
%       fetched     (1,:) string   files newly downloaded (verified)
%       skipped     (1,:) string   files already present (re-verified)
%       failed      (1,:) string   files that failed (download, parse or digest)
%       moved       (1,:) string   files MovePool moved into the fixture folder
%       notDone     (1,:) string   steps skipped, each with its reason
%                                  (no pool, no git credential, ...);
%                                  a fixture fetch that failed names the
%                                  fetcher's error identifier and message
%       testData    (1,:) string   data locations that were set, if any,
%                                  one line per option given among
%                                  SeriesFolder, MasconFile, GravisFolder,
%                                  DDKFolder and TestDataFolder; each is
%                                  set with setenv (this session only)
%                                  AND setpref (kept across restarts).
%                                  DryRun lists SeriesFolder and
%                                  MasconFile only
%       locations   (1,:) string   what each of the five data locations
%                                  resolves to, one line
%                                  "<Name> = <path>   (<source>)" each,
%                                  source environment | preference |
%                                  default, or "<Name> = (absent)"
%                                  (shLowLevel.dataLocation; DryRun too)
%       ok          (1,1) logical  isempty(failed)
%
%   Example
%     setup_shAnalysis(DataPool = "E:/DATAPOOL")   % everything, once
%     setup_shAnalysis(Download = "filters", DDK = [2 3 5])
%     s = setup_shAnalysis(DryRun = true)          % the plan and its size
%     setup_shAnalysis(Save = false, Download = "none", Docs = false, ...
%         Fixtures = false)                        % path only, this session
%
%   Error identifiers
%     shAnalysis:setup:badDataPool
%         DataPool lies inside the toolbox folder; downloads belong to
%         the data pool, outside it
%     shAnalysis:setup:docsFailed
%         warning - builddocsearchdb could not build the help-browser search
%         index; the pages themselves are still installed
%     shAnalysis:setup:gitFailed
%         raised by the default fixture fetcher when git is missing or
%         cannot read the fixture commit; setup catches it and reports
%         shAnalysis:setup:testDataSkipped instead
%     shAnalysis:setup:noDataPool
%         warning - no pool is set: the downloads and the test data are
%         skipped, the rest of the setup is done
%     shAnalysis:setup:noDDKFolder
%         warning - DDKFolder does not exist
%     shAnalysis:setup:noGravisFolder
%         warning - GravisFolder does not exist
%     shAnalysis:setup:noMasconFile
%         warning - MasconFile is not a file
%     shAnalysis:setup:noSeriesFolder
%         warning - SeriesFolder does not exist. This identifier and
%         noDDKFolder, noGravisFolder, noMasconFile and noTestDataFolder
%         are BUILT from the option name ("shAnalysis:setup:no" + name),
%         so no static scan of this file can find them - they are listed
%         here because a caller cannot otherwise learn what to catch
%     shAnalysis:setup:noTestDataFolder
%         warning - TestDataFolder does not exist
%     shAnalysis:setup:permanentDeprecated
%         warning - Permanent was given; it is Save since v7.0.0
%     shAnalysis:setup:savepathFailed
%         warning - Save=true could not write pathdef.m (no write
%         permission on the MATLAB installation is the usual cause)
%     shAnalysis:setup:testDataSkipped
%         warning - the fixtures could not be fetched (no git, no
%         credential for the private repository, offline); the message
%         says how to provide them. The install goes on
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.5); everything by default, the pool and the fixtures
%   by Claude (Opus 5.5), 2026-11-28 (v7.0.0).
arguments
    opts.Save (1,1) logical = true
    opts.Permanent (1,:) logical {mustBeScalarOrEmpty} = logical.empty
    opts.Download (1,1) string {mustBeMember(opts.Download, ...
        ["none", "core", "filters", "starter", "all"])} = "all"
    opts.DDK (1,:) double {mustBeInteger, mustBeInRange(opts.DDK, 1, 8)} = 3
    opts.Providers (1,:) string ...
        {mustBeMember(opts.Providers, ["GFZ", "CSR", "JPL"])} = ...
        ["GFZ", "CSR", "JPL"]
    opts.Months (1,:) string = ["2008-04", "2025-12"]
    opts.Nmax (1,1) double {mustBeMember(opts.Nmax, [60, 96])} = 96
    opts.Docs (1,1) logical = true
    opts.Fixtures (1,1) logical = true
    opts.FixtureFetcher {mustBeA(opts.FixtureFetcher, ...
        ["function_handle", "double"])} = []
    opts.FixtureList (1,1) string = ""
    opts.MovePool (1,1) logical = false
    opts.DataPool (1,1) string = ""
    opts.DryRun (1,1) logical = false
    opts.DataFolder (1,1) string = ""
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.SeriesFolder (1,1) string = ""
    opts.MasconFile (1,1) string = ""
    opts.GravisFolder (1,1) string = ""
    opts.DDKFolder (1,1) string = ""
    opts.TestDataFolder (1,1) string = ""
    opts.Quiet (1,1) logical = false
end
root = string(fileparts(mfilename('fullpath')));
level = find(opts.Download == ["none", "core", "filters", "starter", "all"]);
if ~isempty(opts.Permanent)
    warning('shAnalysis:setup:permanentDeprecated', ...
        ['Permanent is Save since v7.0.0 (default true) and is read for ' ...
         'one more release only: write Save = %s.'], ...
        ternary(opts.Permanent, "true", "false"));
    opts.Save = opts.Permanent;
end
fetcher = opts.FixtureFetcher;
if isempty(fetcher)
    fetcher = @gitFixtures;
end
if strlength(opts.DataPool) > 0 && ...
        strlength(shLowLevel.dataFolder(DataPool = opts.DataPool, ...
        Probe = true)) == 0
    error('shAnalysis:setup:badDataPool', ...
        ['DataPool %s lies inside the toolbox folder %s; the data pool ' ...
         'belongs outside it.'], opts.DataPool, root);
end

% ------------------------------------------------------------- the plan
plan = strings(1, 0);
entries = split(string(path), pathsep);
if ispc
    onPath = any(strcmpi(entries, root));
else
    onPath = any(strcmp(entries, root));
end
if onPath && opts.Save
    plan(end+1) = "path: already on the MATLAB path, savepath: " + root;
elseif onPath
    plan(end+1) = "path: already on the MATLAB path (" + root + ")";
elseif opts.Save
    plan(end+1) = "path: addpath + savepath (permanent): " + root;
else
    plan(end+1) = "path: addpath (this session only): " + root;
end
perMonth = ternary(opts.Nmax == 96, 0.45, 0.18);   % MB, an ITSG .gfc
sizes = zeros(1, 0);
if level >= 2
    sizes(end+1) = 0.2;
    plan(end+1) = "core: shLowLevel.fetchTN -> TN-14 (GSFC) + TN-13 (" + ...
        strjoin(opts.Providers, "/") + "), verified by parse, ~0.2 MB" + ...
        ternary(opts.Update, " (update existing)", "");
end
if level >= 3
    nD = numel(unique(opts.DDK));
    sizes(end+1) = 9.8 * nD;
    plan(end+1) = "filters: shLowLevel.fetchDDK -> DDK" + ...
        strjoin(string(unique(opts.DDK)), ", DDK") + " (9.8 MB each, " + ...
        mb(9.8 * nD) + ")" + ternary(opts.Update, " (update existing)", "");
end
if level >= 4
    sizes(end+1) = perMonth * numel(opts.Months);
    plan(end+1) = "starter: shLowLevel.fetchITSG -> ITSG n" + opts.Nmax + ...
        " months " + strjoin(opts.Months, ", ") + ", " + ...
        mb(perMonth * numel(opts.Months)) + ...
        ternary(opts.Update, " (update existing)", "");
end
if level >= 5
    % 2002-04 to now, less the 11-month GRACE / GRACE-FO gap: an upper
    % bound on the months the archive holds
    nMonths = 12 * (year(datetime('now')) - 2002) + ...
        month(datetime('now')) - 4 - 11;
    sizes(end+1) = perMonth * nMonths;
    plan(end+1) = "all: shLowLevel.fetchITSG -> COMPLETE ITSG monthly archive n" + ...
        opts.Nmax + " (2002 -> present, at most " + nMonths + ...
        " months, ~" + mb(perMonth * nMonths) + "; existing files skipped)" + ...
        ternary(opts.Update, " (update existing)", "");
end
sources = {};
if opts.Fixtures
    sources = readSources(root, opts.FixtureList);
    tdMB = sum(cellfun(@(s) s.MB, sources));
    sizes(end+1) = tdMB;
    plan(end+1) = "test data: tests/data/SOURCES.json -> <pool>/Fixtures/" + ...
        "shAnalysis (" + sum(cellfun(@(s) numel(s.files), sources)) + ...
        " files, " + mb(tdMB) + ", SHA-256 checked)" + ...
        ternary(opts.MovePool, ", old fixture folders moved first", "");
end
if opts.Docs
    plan(end+1) = "docs: builddocsearchdb(html/) for help-browser search";
end
sizeMB = sum(sizes);
plan(end+1) = "download: at most ~" + mb(sizeMB) + ...
    " in all (files already present are skipped)";

summary = struct('root', root, 'pathAction', "planned", ...
    'dataPool', "", 'dataFolder', "", 'testDataFolder', "", ...
    'sizeMB', sizeMB, 'plan', plan, 'fetched', strings(1, 0), ...
    'skipped', strings(1, 0), 'failed', strings(1, 0), ...
    'moved', strings(1, 0), 'notDone', strings(1, 0), ...
    'testData', strings(1, 0), 'locations', strings(1, 0), 'ok', true);

% ---- the pool and the data folder BEFORE any fetcher runs
if opts.DryRun
    % read-only lookups: no folder created, "" when no pool is set
    summary.dataPool = shLowLevel.dataPool(DataPool = opts.DataPool, ...
        Probe = true);
    if strlength(opts.DataFolder) > 0 && strlength(summary.dataPool) == 0
        summary.dataFolder = opts.DataFolder;
    else
        summary.dataFolder = shLowLevel.dataFolder( ...
            DataPool = opts.DataPool, Probe = true);
    end
    if strlength(opts.SeriesFolder) > 0
        summary.testData(end+1) = "SHX_SERIES_FOLDER = " + opts.SeriesFolder;
    end
    if strlength(opts.MasconFile) > 0
        summary.testData(end+1) = "SHX_MASCON_FILE = " + opts.MasconFile;
    end
    summary.locations = describeLocations();   % a probe: no side effect
    if ~opts.Quiet
        fprintf('setup_shAnalysis DRY RUN - planned actions:\n');
        fprintf('  %s\n', plan);
        if ~isempty(summary.testData)
            fprintf('  would set: %s\n', summary.testData);
        end
    end
    return
end
if strlength(opts.DataPool) > 0
    setpref('astrobayer', 'dataPool', char(opts.DataPool));
end
if strlength(opts.DataFolder) > 0
    shLowLevel.dataFolder(char(opts.DataFolder));   % deprecated: warns
end
summary.dataPool = shLowLevel.dataPool(Probe = true);
summary.dataFolder = shLowLevel.dataFolder(Probe = true);
if ~opts.Quiet
    fprintf('setup_shAnalysis - planned actions:\n');
    fprintf('  %s\n', plan);
end

% ---------------------------------------------------------------- path
if onPath
    summary.pathAction = "already-on-path";
else
    addpath(char(root));
    summary.pathAction = "added-temporarily";
end
if opts.Save
    st = savepath;
    if st == 0
        summary.pathAction = "added-permanently";
    else
        warning('shAnalysis:setup:savepathFailed', ...
            ['savepath failed (no write permission on pathdef.m?). ' ...
             'The path is set for this session; to persist it, add\n' ...
             '    addpath(''%s'')\nto your startup.m ' ...
             '(see "doc startup").'], root);
    end
end
if ~opts.Quiet
    fprintf('shAnalysis %s\n', summary.pathAction);
end

% ----------------------------------------------------------- downloads
% the path needs no data folder; a download does. With none, every
% download is skipped with a warning and the setup goes on (v7.0.0;
% until then it refused)
needPool = level >= 2 || opts.Fixtures;
if needPool && (strlength(summary.dataFolder) == 0 || ...
        (opts.Fixtures && strlength(summary.dataPool) == 0))
    warning('shAnalysis:setup:noDataPool', ...
        ['No data pool is set, so the steps that need it (the downloads, ' ...
         'the test data) are skipped. Set the environment variable DATAPOOL (Windows: setx ' ...
         'DATAPOOL E:\\DATAPOOL) or run setup_shAnalysis(DataPool = ' ...
         'PATH) once; then run setup_shAnalysis again.']);
end
if level >= 2 && strlength(summary.dataFolder) == 0
    summary.notDone(end+1) = "downloads (" + opts.Download + "): no data pool";
    level = 1;
end
if level >= 2
    try
        [~, iTN] = shLowLevel.fetchTN(Providers = opts.Providers, ...
            Update = opts.Update, Proxy = opts.Proxy, Quiet = opts.Quiet);
        summary.fetched = [summary.fetched, iTN.fetched, iTN.updated];
        summary.skipped = [summary.skipped, iTN.skipped];
        summary.failed  = [summary.failed,  iTN.failed];
    catch err
        summary.failed(end+1) = "fetchTN: " + err.message;
    end
end
if level >= 3
    try
        [~, iD] = shLowLevel.fetchDDK(unique(opts.DDK), ...
            Update = opts.Update, Proxy = opts.Proxy, Quiet = opts.Quiet);
        summary.fetched = [summary.fetched, iD.fetched, iD.updated];
        summary.skipped = [summary.skipped, iD.skipped];
    catch err
        summary.failed(end+1) = "fetchDDK: " + err.message;
    end
end
if level >= 4
    try
        [~, iI] = shLowLevel.fetchITSG(opts.Months, Nmax = opts.Nmax, ...
            Update = opts.Update, Proxy = opts.Proxy, Quiet = opts.Quiet);
        summary.fetched = [summary.fetched, string(iI.fetched), ...
            string(iI.updated)];
        summary.skipped = [summary.skipped, string(iI.skipped)];
        if isfield(iI, 'missing') && ~isempty(iI.missing)
            summary.failed = [summary.failed, ...
                "fetchITSG missing: " + strjoin(string(iI.missing), ", ")];
        end
    catch err
        summary.failed(end+1) = "fetchITSG: " + err.message;
    end
end
% ---- level 5 (v3.27): the full monthly archive, cumulative on starter
if level >= 5
    try
        [~, iA] = shLowLevel.fetchITSG("all", Nmax = opts.Nmax, ...
            Update = opts.Update, Proxy = opts.Proxy, Quiet = opts.Quiet);
        summary.fetched = [summary.fetched, string(iA.fetched), ...
            string(iA.updated)];
        summary.skipped = [summary.skipped, string(iA.skipped)];
        if isfield(iA, 'missing') && ~isempty(iA.missing)
            summary.failed = [summary.failed, ...
                "fetchITSG missing: " + strjoin(string(iA.missing), ", ")];
        end
    catch err
        summary.failed(end+1) = "fetchITSG all: " + err.message;
    end
end

% ---------------------------------------------------------- test data
if opts.Fixtures && strlength(summary.dataPool) == 0
    summary.notDone(end+1) = "test data: no data pool";
elseif opts.Fixtures
    target = string(fullfile(char(summary.dataPool), 'Fixtures', 'shAnalysis'));
    summary.testDataFolder = target;
    if ~isfolder(target), mkdir(target); end
    if opts.MovePool
        summary.moved = movePool(string(fullfile(char(root), 'tests', ...
            'test_data')), target, sources, true);
        if strlength(summary.dataFolder) > 0
            summary.moved = [summary.moved, movePool(string(fullfile( ...
                char(summary.dataFolder), 'test_data')), target, ...
                sources, false)];
        end
    end
    for k = 1:numel(sources)
        r = putFixtures(sources{k}, target, fetcher, opts.Quiet);
        summary.fetched = [summary.fetched, r.fetched];
        summary.skipped = [summary.skipped, r.skipped];
        summary.failed  = [summary.failed,  r.failed];
        summary.notDone = [summary.notDone, r.notDone];
    end
end

% ----------------------------------------------- opt-in test data paths
% Two test suites need data far too large to ship as fixtures: the trend
% regression in testScience needs a monthly series, and the mascon
% reader check needs a real .nc. Both read an environment variable and
% filter themselves out when it is empty, so setting them here is the
% one place a user has to think about it.
%
% Data locations: setenv for this session AND setpref('shAnalysis', ...)
% for persistence across sessions - the opt-in tests and chains read
% both (env first). getpref survives restarts; no startup.m needed.
locs = ["SeriesFolder",   "SHX_SERIES_FOLDER",   "folder"
        "MasconFile",     "SHX_MASCON_FILE",     "file"
        "GravisFolder",   "SHX_GRAVIS_FOLDER",   "folder"
        "DDKFolder",      "SHX_DDK_FOLDER",      "folder"
        "TestDataFolder", "SHX_TESTDATA_FOLDER", "folder"];
for li = 1:size(locs, 1)
    val = opts.(locs(li, 1));
    if strlength(val) == 0, continue; end
    isOk = (locs(li, 3) == "folder" && isfolder(val)) || ...
           (locs(li, 3) == "file" && isfile(val));
    if ~isOk
        warning("shAnalysis:setup:no" + locs(li, 1), ...
            '%s is not a %s: %s', locs(li, 1), locs(li, 3), val);
    end
    setenv(locs(li, 2), char(val));
    setpref('shAnalysis', char(locs(li, 1)), char(val));
    summary.testData(end+1) = locs(li, 1) + " = " + val + ...
        "   (env " + locs(li, 2) + " + setpref)"; %#ok<AGROW>
end
if ~isempty(summary.testData) && ~opts.Quiet
    fprintf('data locations (session env + persistent preference):\n');
    fprintf('  %s\n', summary.testData);
end
% what each location resolves to now, defaults included (v6.6.0)
summary.locations = describeLocations();

% ---------------------------------------------------------------- docs
if opts.Docs
    try
        builddocsearchdb(char(fullfile(root, 'html')));
        if ~opts.Quiet, fprintf('help-browser search index built.\n'); end
    catch err
        warning('shAnalysis:setup:docsFailed', ...
            'builddocsearchdb failed: %s', err.message);
    end
end

summary.ok = isempty(summary.failed);
if ~opts.Quiet
    fprintf(['setup done: %d fetched, %d already present, %d failed. ' ...
             'Data folder: %s\n'], numel(summary.fetched), ...
        numel(summary.skipped), numel(summary.failed), summary.dataFolder);
    if ~summary.ok
        fprintf('  failures:\n');
        fprintf('    %s\n', summary.failed);
    end
    if ~isempty(summary.notDone)
        fprintf('  not done:\n');
        fprintf('    %s\n', summary.notDone);
    end
end
end

function src = readSources(root, p)
% tests/data/SOURCES.json (or the file given), decoded; one cell per source
if strlength(p) == 0
    p = fullfile(char(root), 'tests', 'data', 'SOURCES.json');
end
fid = fopen(p, 'r', 'n', 'UTF-8');
txt = fread(fid, '*char')';
fclose(fid);
S = jsondecode(txt);
src = S.sources;
if isstruct(src), src = num2cell(src); end
for k = 1:numel(src)
    src{k}.files = string(src{k}.files(:)');
    src{k}.sha256 = string(src{k}.sha256(:)');
end
end

function r = putFixtures(src, target, fetcher, quiet)
% the files of one source into TARGET, each checked against its digest
r = struct('fetched', strings(1, 0), 'skipped', strings(1, 0), ...
    'failed', strings(1, 0), 'notDone', strings(1, 0));
need = false(size(src.files));
for k = 1:numel(src.files)
    f = fullfile(char(target), char(src.files(k)));
    need(k) = ~(isfile(f) && sha256File(f) == src.sha256(k));
end
for k = find(~need)
    r.skipped(end+1) = string(fullfile(char(target), char(src.files(k))));
end
if ~any(need), return; end
stage = tempname;
mkdir(stage);
cl = onCleanup(@() rmdir(stage, 's'));
want = src; want.files = src.files(need); want.sha256 = src.sha256(need);
if ~quiet
    fprintf('test data: %d file(s) of %s -> %s\n', nnz(need), src.id, target);
end
try
    fetcher(want, stage);
catch err
    warning('shAnalysis:setup:testDataSkipped', ...
        ['The test data (%s) could not be fetched: %s\n' ...
         'They come from the private repository %s. Give git a ' ...
         'credential that can read it - "gh auth login", or a git ' ...
         'credential helper holding a GitHub token with read access - ' ...
         'and run setup_shAnalysis again; or put the files into %s by ' ...
         'hand (or name their folder with setup_shAnalysis(' ...
         'TestDataFolder = PATH)). The install is otherwise complete.'], ...
        src.id, err.message, src.url, target);
    r.notDone(end+1) = "test data " + src.id + ": " + ...
        string(err.identifier) + ": " + err.message;
    return
end
for k = find(need)
    s = fullfile(stage, char(src.files(k)));
    d = fullfile(char(target), char(src.files(k)));
    if isfile(s) && sha256File(s) == src.sha256(k)
        movefile(s, d, 'f');
        r.fetched(end+1) = string(d);
    else
        r.failed(end+1) = "test data " + src.files(k) + ...
            ": missing or not the recorded SHA-256";
    end
end
end

function moved = movePool(old, target, sources, listedOnly)
% MovePool: an old fixture folder's files into TARGET; a listed file
% only with its recorded digest (a re-encoded copy is fetched instead),
% the others only when not LISTEDONLY, and nothing TARGET already holds
moved = strings(1, 0);
files = strings(1, 0); digests = strings(1, 0);
for k = 1:numel(sources)
    files = [files, sources{k}.files]; %#ok<AGROW>
    digests = [digests, sources{k}.sha256]; %#ok<AGROW>
end
for o = old
    if ~isfolder(o) || strcmpi(o, target), continue; end
    L = dir(char(o));
    L = L(~ismember({L.name}, {'.', '..'}));
    for k = 1:numel(L)
        s = fullfile(char(o), L(k).name);
        d = fullfile(char(target), L(k).name);
        if isfile(d) || isfolder(d), continue; end
        i = find(files == string(L(k).name), 1);
        if isempty(i) && listedOnly
            continue
        end
        if ~isempty(i) && ~(isfile(s) && sha256File(s) == digests(i))
            continue
        end
        movefile(s, d);
        moved(end+1) = string(d); %#ok<AGROW>
    end
end
end

function gitFixtures(src, stage)
% the default fetcher: the files of SOURCE's commit, read with git from
% the toolbox's own clone when it holds the commit, otherwise by a
% shallow fetch that uses the user's git credential (never a prompt)
u = string(src.url);
if ~startsWith(u, "git+") || ~contains(u, "#")
    error('shAnalysis:setup:gitFailed', 'not a git+URL#commit source: %s', src.url);
end
spec = extractAfter(u, "git+");
url = extractBefore(spec, "#");
sha = extractAfter(spec, "#");
[st, ~] = system('git --version');
if st ~= 0
    error('shAnalysis:setup:gitFailed', 'git is not on the system path');
end
p0 = getenv('GIT_TERMINAL_PROMPT');
setenv('GIT_TERMINAL_PROMPT', '0');
cl = onCleanup(@() setenv('GIT_TERMINAL_PROMPT', p0));
repo = string(fileparts(mfilename('fullpath')));
[st, ~] = system(sprintf('git -C "%s" cat-file -e %s', repo, sha));
if st ~= 0
    repo = string(fullfile(stage, '.fetch'));
    mkdir(repo);
    system(sprintf('git -C "%s" init -q', repo));
    [st, out] = system(sprintf(['git -C "%s" -c credential.interactive=never ' ...
        'fetch -q --depth 1 "%s" %s'], repo, url, sha));
    if st ~= 0
        error('shAnalysis:setup:gitFailed', 'git fetch of %s from %s failed: %s', ...
            sha, url, strtrim(out));
    end
end
for f = src.files
    [st, out] = system(sprintf('git -C "%s" cat-file blob %s:%s > "%s"', ...
        repo, sha, f, fullfile(stage, char(f))));
    if st ~= 0
        error('shAnalysis:setup:gitFailed', 'git could not read %s: %s', ...
            f, strtrim(out));
    end
end
end

function h = sha256File(f)
% the SHA-256 of a file, lower-case hex (base MATLAB's Java)
fid = fopen(f, 'r');
b = fread(fid, Inf, '*uint8');
fclose(fid);
md = java.security.MessageDigest.getInstance('SHA-256');
if ~isempty(b), md.update(typecast(b(:), 'int8')); end
d = typecast(md.digest(), 'uint8');
h = string(lower(reshape(dec2hex(d, 2)', 1, [])));
end

function lines = describeLocations()
% one line per data location: the path shLowLevel.dataLocation resolves
% and the step that answered; nothing is created
names = ["SeriesFolder", "MasconFile", "GravisFolder", "DDKFolder", ...
         "TestDataFolder"];
lines = strings(1, numel(names));
for k = 1:numel(names)
    [p, src] = shLowLevel.dataLocation(names(k));
    if strlength(p) == 0
        lines(k) = names(k) + " = (absent)";
    else
        lines(k) = names(k) + " = " + p + "   (" + src + ")";
    end
end
end

function s = mb(x)
s = sprintf("%.1f MB", x);
end

function s = ternary(tf, a, b)
if tf, s = a; else, s = b; end
end
