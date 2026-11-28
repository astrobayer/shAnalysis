function summary = setup_shAnalysis(opts)
%SETUP_SHANALYSIS One-call setup: path + staged data downloads.
%
%   setup_shAnalysis                        adds the toolbox to the path
%                                           for THIS session only
%   setup_shAnalysis(Permanent = true)      also persists it (savepath)
%   setup_shAnalysis(Download = "core")     + TN-14 and TN-13 files
%   setup_shAnalysis(Download = "filters")  + DDK filter matrices
%   setup_shAnalysis(Download = "starter")  + ITSG starter months
%   setup_shAnalysis(Download = "all")      + EVERY monthly ITSG solution
%   setup_shAnalysis(DryRun = true, ...)    print/return the plan, do
%                                           NOTHING (no path change, no
%                                           folders, no network)
%
%   Download levels are CUMULATIVE ("several levels"):
%     "none"     path only (default).
%     "core"     shLowLevel.fetchTN: GSFC TN-14 (C20/C30) + TN-13 geocenter
%                files (GFZ/CSR/JPL, ~250 KB total) - the low-degree
%                completion chain. Every file is verified by parse.
%     "filters"  core + shLowLevel.fetchDDK(DDK): anisotropic DDK
%                decorrelation matrices (~10 MB each).
%     "all"      starter + shLowLevel.fetchITSG("all", Nmax=Nmax): the
%                complete monthly archive - the extension of "starter"
%                for machines that shall hold the full series
%     "starter"  filters + shLowLevel.fetchITSG(Months, Nmax=Nmax): a small
%                monthly-solution starter set - by default the n96
%                companions of the two shipped n60 fixture months
%                (2008-04 GRACE, 2025-12 GRACE-FO).
%   Downloads land in shLowLevel.dataFolder() subfolders (TN/, DDK/,
%   series/itsg/monthly/) - in the data pool, <DATAPOOL>/GravityField,
%   unless DataFolder= or the stored preference names another folder;
%   never in the toolbox folder (v6.0.0). Existing files are skipped, so
%   re-running is cheap and idempotent. Failures are collected per file and reported - an
%   offline machine still gets a working path setup plus the shipped
%   fixtures.
%
%   The five data locations (SeriesFolder, MasconFile, GravisFolder,
%   DDKFolder, TestDataFolder) need not be given (v6.6.0): left empty,
%   and with neither their environment variable nor their preference
%   set, each defaults to a place below DataFolder (the resolved
%   shLowLevel.dataFolder), when that place exists:
%     SeriesFolder    <DataFolder>/series/itsg/monthly  (fetchITSG fills it)
%     DDKFolder       <DataFolder>/DDK                  (fetchDDK fills it)
%     GravisFolder    <DataFolder>/GravIS
%     MasconFile      the first *.nc, by name, in <DataFolder>/mascon
%     TestDataFolder  <DataFolder>/test_data
%   Order: the option here > the environment variable > the preference >
%   that default. A default that does not exist is absent - the opt-in
%   tests that need it filter themselves out - and never an error. The
%   one resolver is shLowLevel.dataLocation; summary.locations reports
%   what each resolves to.
%
%   Options
%     Permanent (false)   addpath + savepath; if savepath fails (no
%                         write permission on pathdef.m) a warning
%                         explains the startup.m alternative
%     Download ("none")   "none" | "core" | "filters" | "starter" | "all"
%                         "all" (v3.27) extends "starter" to the FULL
%                         ITSG monthly archive (2002 -> present, both
%                         releases, at Nmax; several GB, resumable:
%                         existing files are skipped)
%     DDK (3)             subset of 1..8 for the "filters" level
%     Providers (["GFZ","CSR","JPL"])  TN-13 providers for "core"
%     Months (["2008-04","2025-12"])   months for "starter"
%     Nmax (96)           degree of the ITSG starter files (60 or 96)
%     Docs (false)        builddocsearchdb on html/ so the toolbox
%                         pages appear in the MATLAB help-browser search.
%                         Covers the narrative pages and the generated
%                         html/ref/ reference pages. The index is a
%                         binary helpsearch-v* folder and is deliberately
%                         NOT committed: build it here, on the machine
%                         that will search it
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
%                         live outside the repository (exported as
%                         SHX_TESTDATA_FOLDER + preference; the test
%                         suites resolve it via tests/shxTestDataDir,
%                         then <DataFolder>/test_data if it exists,
%                         falling back to tests/test_data)
%     Quiet (false)       suppress progress output
%     DataFolder ("")  persistent data folder, applied BEFORE any fetcher
%                      runs (stored as the preference shLowLevel.dataFolder
%                      reads first); left empty, the data pool decides:
%                      <DATAPOOL>/GravityField, then
%                      <READING_DATA_POOL>/GravityField. A Download level
%                      above "none" with none of them refuses before
%                      anything is fetched: shLowLevel.dataFolder raises
%                      its noDataPool (shLowLevel:dataFolder:noDataPool)
%     Proxy ("")  per-call proxy URL, e.g. "http://proxy:8080" (empty: MATLAB Web Preferences)
%
%   Outputs
%     summary struct:
%       root        (1,1) string   toolbox root folder
%       pathAction  (1,1) string   "already-on-path" | "added-temporarily"
%                                  | "added-permanently" | "planned"
%       dataFolder  (1,1) string   download target root; "" when no data
%                                  folder is set and nothing is downloaded
%       plan        (1,:) string   human-readable action list
%       fetched     (1,:) string   files newly downloaded (verified)
%       skipped     (1,:) string   files already present (re-verified)
%       failed      (1,:) string   files that failed (download or parse)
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
%     setup_shAnalysis(Permanent = true, Download = "core")
%     setup_shAnalysis(Download = "filters", DDK = [2 3 5])
%     s = setup_shAnalysis(DryRun = true, Download = "starter")
%     setup_shAnalysis(SeriesFolder = "D:/grace/itsg", ...
%         MasconFile = "D:/grace/GRCTellus_JPL.nc")   % opt-in test data
%
%   Error identifiers
%     shAnalysis:setup:docsFailed
%         warning - builddocsearchdb could not build the help-browser search
%         index; the pages themselves are still installed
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
%     shAnalysis:setup:savepathFailed
%         warning - Permanent=true could not write pathdef.m (no write
%         permission on the MATLAB installation is the usual cause)
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.5).
arguments
    opts.Permanent (1,1) logical = false
    opts.Download (1,1) string {mustBeMember(opts.Download, ...
        ["none", "core", "filters", "starter", "all"])} = "none"
    opts.DDK (1,:) double {mustBeInteger, mustBeInRange(opts.DDK, 1, 8)} = 3
    opts.Providers (1,:) string ...
        {mustBeMember(opts.Providers, ["GFZ", "CSR", "JPL"])} = ...
        ["GFZ", "CSR", "JPL"]
    opts.Months (1,:) string = ["2008-04", "2025-12"]
    opts.Nmax (1,1) double {mustBeMember(opts.Nmax, [60, 96])} = 96
    opts.Docs (1,1) logical = false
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

% ------------------------------------------------------------- the plan
plan = strings(1, 0);
entries = split(string(path), pathsep);
if ispc
    onPath = any(strcmpi(entries, root));
else
    onPath = any(strcmp(entries, root));
end
if onPath
    plan(end+1) = "path: already on the MATLAB path (" + root + ")";
elseif opts.Permanent
    plan(end+1) = "path: addpath + savepath (permanent): " + root;
else
    plan(end+1) = "path: addpath (this session only): " + root;
end
if level >= 2
    plan(end+1) = "core: shLowLevel.fetchTN -> TN-14 (GSFC) + TN-13 (" + ...
        strjoin(opts.Providers, "/") + "), verified by parse" + ...
        ternary(opts.Update, " (update existing)", "");
end
if level >= 3
    plan(end+1) = "filters: shLowLevel.fetchDDK -> DDK" + ...
        strjoin(string(unique(opts.DDK)), ", DDK") + " (~10 MB each)" + ...
        ternary(opts.Update, " (update existing)", "");
end
if level >= 4
    plan(end+1) = "starter: shLowLevel.fetchITSG -> ITSG n" + opts.Nmax + ...
        " months " + strjoin(opts.Months, ", ") + ...
        ternary(opts.Update, " (update existing)", "");
end
if level >= 5
    plan(end+1) = "all: shLowLevel.fetchITSG -> COMPLETE ITSG monthly archive n" + ...
        opts.Nmax + " (2002 -> present, several GB; existing files skipped)" + ...
        ternary(opts.Update, " (update existing)", "");
end
if opts.Docs
    plan(end+1) = "docs: builddocsearchdb(html/) for help-browser search";
end

summary = struct('root', root, 'pathAction', "planned", ...
    'dataFolder', "", 'plan', plan, 'fetched', strings(1, 0), ...
    'skipped', strings(1, 0), 'failed', strings(1, 0), ...
    'testData', strings(1, 0), 'locations', strings(1, 0), 'ok', true);

% ---- data folder override BEFORE any fetcher runs (v3.0.0): the
% pre-v3 chicken-and-egg (dataFolder had to be set via a function that
% is only on the path after setup) is gone
if strlength(opts.DataFolder) > 0 && ~opts.DryRun
    shLowLevel.dataFolder(char(opts.DataFolder));
end
if opts.DryRun
    % read-only lookup: the one resolver, probed (no folder created, ""
    % when no data pool is set); a DataFolder= given is what would be used
    if strlength(opts.DataFolder) > 0
        summary.dataFolder = opts.DataFolder;
    else
        summary.dataFolder = shLowLevel.dataFolder(Probe = true);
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

% ---------------------------------------------------------------- path
if onPath
    summary.pathAction = "already-on-path";
else
    addpath(char(root));
    summary.pathAction = "added-temporarily";
end
if opts.Permanent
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
% the path alone needs no data folder; a download does, and refuses
% (shLowLevel:dataFolder:noDataPool) before any fetcher runs when none
% is set - it never falls back to the toolbox folder (v6.0.0)
if level >= 2
    summary.dataFolder = string(shLowLevel.dataFolder());
else
    summary.dataFolder = shLowLevel.dataFolder(Probe = true);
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
    if ~opts.DryRun
        setenv(locs(li, 2), char(val));
        setpref('shAnalysis', char(locs(li, 1)), char(val));
    end
    summary.testData(end+1) = locs(li, 1) + " = " + val + ...
        "   (env " + locs(li, 2) + " + setpref)"; %#ok<AGROW>
end
if ~isempty(summary.testData) && ~opts.Quiet
    fprintf('data locations (session env + persistent preference):\n');
    fprintf('  %s\n', summary.testData);
end
% what each location resolves to now, defaults below DataFolder included
% (v6.6.0)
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
end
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

function s = ternary(tf, a, b)
if tf, s = a; else, s = b; end
end
