function summary = setup_shAnalysis(opts)
%SETUP_SHANALYSIS One-call setup: path, saved path, docs, and where the data go.
%
%   setup_shAnalysis                        everything, by default
%                                           (docs/DATA_POOL.md section 5):
%                                           the path, saved (savepath);
%                                           the help-browser search index;
%                                           and the data catalogue - for
%                                           every product shAnalysis
%                                           reads, whether it is in the
%                                           pool, and for each missing one
%                                           where to download it, which
%                                           files and the folder it goes to
%   setup_shAnalysis(DataPool = "E:/DATAPOOL")  the same, and stores the
%                                           pool root for every toolbox
%                                           (preference astrobayer/dataPool)
%   setup_shAnalysis(Save = false, Docs = false)  the path for this
%                                           session only, and the catalogue
%   setup_shAnalysis(DryRun = true, ...)    print/return the plan and the
%                                           catalogue, do NOTHING (no path
%                                           change, no folders)
%
%   The setup downloads nothing (v8.0.0). You place the data in the
%   pool, by hand or with shLowLevel.downloadData (v8.1.0: ITSG, ICGEM
%   series, TN, DDK, GAX), and this setup tells you where, from
%   shLowLevel.dataCatalogue. Missing data never make it fail: it marks
%   each product [ok] or [missing], and without a pool it says how to set
%   DATAPOOL. The pool is the DataPool option, then the environment
%   variable DATAPOOL, then the preference astrobayer/dataPool
%   (shLowLevel.dataPool); the products live in <pool>/GravityField
%   (shLowLevel.dataFolder). The tests that run on every change read
%   only the excerpts committed in tests/data/excerpts.
%
%   Until v7.0.0 this setup also downloaded the data (Download, DDK,
%   Providers, Months, Nmax, Update, Proxy) and put the test fixtures
%   into <pool>/Fixtures/shAnalysis (Fixtures, FixtureFetcher,
%   FixtureList, TestDataFolder). Those options are gone: passing one
%   raises shAnalysis:setup:optionRemoved, which names the change.
%
%   The four data locations (SeriesFolder, MasconFile, GravisFolder,
%   DDKFolder) need not be given: left empty, and with neither their
%   environment variable nor their preference set, each defaults to a
%   place in the pool, when that place exists:
%     SeriesFolder    <DataFolder>/series/itsg/monthly
%     DDKFolder       <DataFolder>/DDK
%     GravisFolder    <DataFolder>/GravIS
%     MasconFile      the first *.nc, by name, in <DataFolder>/mascon
%   Order: the option here > the environment variable > the preference >
%   that default. A default that does not exist is absent - the realdata
%   tests that need it skip - and never an error. The one resolver is
%   shLowLevel.dataLocation; summary.locations reports what each
%   resolves to.
%
%   Options
%     Save (true)         addpath + savepath; if savepath fails (no write
%                         permission on pathdef.m) a warning explains the
%                         startup.m alternative
%     Permanent (logical.empty)  DEPRECATED alias of Save, read for one release
%                         with the warning shAnalysis:setup:permanentDeprecated
%     Docs (true)         builddocsearchdb on html/ so the toolbox
%                         pages appear in the MATLAB help-browser search.
%                         Covers the narrative pages and the generated
%                         html/ref/ reference pages. The index is a binary
%                         helpsearch-v* folder and is deliberately NOT
%                         committed (git ignores it): build it here, on
%                         the machine that will search it
%     MovePool (false)    move your own data out of the old fixture
%                         folders <pool>/Fixtures/shAnalysis and
%                         <DataFolder>/test_data into the product folders
%                         the realdata tests read: SINEX files
%                         (*.snx, *.snx.gz) into
%                         <DataFolder>/series/itsg/sinex, released DDK
%                         filters (Wbd_2-120.a_*, Lmax 120) into
%                         <DataFolder>/DDK. Nothing else moves, nothing
%                         the target holds is replaced, never by default
%     DataPool ("")       the pool root; given, it is used for this call
%                         AND stored as the preference astrobayer/dataPool,
%                         which every toolbox reads. Empty: DATAPOOL, then
%                         the stored preference (shLowLevel.dataPool)
%     DataFolder ("")     DEPRECATED (v7.0.0): stored as the old
%                         preference shAnalysis/dataFolder, which is read
%                         only while no pool is set; a warning says so
%                         (shLowLevel.dataFolder(PATH)). Use DataPool
%     DryRun (false)      report the plan and the catalogue only - zero
%                         side effects
%     SeriesFolder ("")   folder of monthly .gfc files, exported as the
%                         SHX_SERIES_FOLDER environment variable AND
%                         persisted via setpref('shAnalysis',
%                         'SeriesFolder', ...); the realdata trend,
%                         chain, excitation and gap-bridging tests read
%                         it. Empty: the default
%                         <DataFolder>/series/itsg/monthly, if it exists
%     MasconFile ("")     a mascon .nc, exported as SHX_MASCON_FILE and
%                         stored as preference 'MasconFile'. The realdata
%                         readMascon check reads it: the synthetic fixture
%                         writes (lon, lat, time) while the JPL file writes
%                         (time, lat, lon), and a size check passes
%                         either way. Empty: the first *.nc in
%                         <DataFolder>/mascon, if any
%     GravisFolder ("")   GravIS aux folder for the validated chains,
%                         exported as SHX_GRAVIS_FOLDER + preference
%                         'GravisFolder'. Empty: <DataFolder>/GravIS, if
%                         it exists
%     DDKFolder ("")      DDK filter binaries folder, exported as
%                         SHX_DDK_FOLDER + preference 'DDKFolder'.
%                         Empty: <DataFolder>/DDK, if it exists
%     Quiet (false)       suppress progress output and the catalogue (the
%                         warnings stay)
%     Download ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     DDK ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Providers ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Months ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Nmax ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Update ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Proxy ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     Fixtures ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     FixtureFetcher ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     FixtureList ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%     TestDataFolder ([])  REMOVED (v8.0.0): raises shAnalysis:setup:optionRemoved
%
%   Outputs
%     summary struct:
%       root        (1,1) string   toolbox root folder
%       pathAction  (1,1) string   "already-on-path" | "added-temporarily"
%                                  | "added-permanently" | "planned"
%       dataPool    (1,1) string   the pool root; "" when none is set
%       dataFolder  (1,1) string   <pool>/GravityField; "" when no data
%                                  folder is set
%       plan        (1,:) string   human-readable action list
%       catalogue   (P,1) struct   shLowLevel.dataCatalogue: one row per
%                                  product, with present true/false
%       data        (1,:) string   the printed catalogue, one line each
%       moved       (1,:) string   files MovePool moved
%       testData    (1,:) string   data locations that were set, if any,
%                                  one line per option given among
%                                  SeriesFolder, MasconFile, GravisFolder
%                                  and DDKFolder; each is set with setenv
%                                  (this session only) AND setpref (kept
%                                  across restarts). DryRun lists
%                                  SeriesFolder and MasconFile only
%       locations   (1,:) string   what each of the four data locations
%                                  resolves to, one line
%                                  "<Name> = <path>   (<source>)" each,
%                                  source environment | preference |
%                                  default, or "<Name> = (absent)"
%                                  (shLowLevel.dataLocation; DryRun too)
%
%   Example
%     setup_shAnalysis(DataPool = "E:/DATAPOOL")   % everything, once
%     s = setup_shAnalysis(DryRun = true)          % the plan and the data
%     setup_shAnalysis(Save = false, Docs = false) % path for this session
%
%   Error identifiers
%     shAnalysis:setup:badDataPool
%         DataPool lies inside the toolbox folder; data belong to the
%         data pool, outside it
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
%         noDDKFolder, noGravisFolder and noMasconFile are BUILT from the
%         option name ("shAnalysis:setup:no" + name), so no static scan
%         of this file can find them - they are listed here because a
%         caller cannot otherwise learn what to catch
%     shAnalysis:setup:optionRemoved
%         a download or fixture option was given; shAnalysis downloads
%         nothing since v8.0.0 - the catalogue says where to get the data
%     shAnalysis:setup:permanentDeprecated
%         warning - Permanent was given; it is Save since v7.0.0
%     shAnalysis:setup:savepathFailed
%         warning - Save=true could not write pathdef.m (no write
%         permission on the MATLAB installation is the usual cause)
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.5); the pool by Claude (Opus 5.5), 2026-11-28
%   (v7.0.0); no downloads, the catalogue 2026-11-29 (v8.0.0).
arguments
    opts.Save (1,1) logical = true
    opts.Permanent (1,:) logical {mustBeScalarOrEmpty} = logical.empty
    opts.Docs (1,1) logical = true
    opts.MovePool (1,1) logical = false
    opts.DataPool (1,1) string = ""
    opts.DryRun (1,1) logical = false
    opts.DataFolder (1,1) string = ""
    opts.SeriesFolder (1,1) string = ""
    opts.MasconFile (1,1) string = ""
    opts.GravisFolder (1,1) string = ""
    opts.DDKFolder (1,1) string = ""
    opts.Quiet (1,1) logical = false
    % removed in v8.0.0; declared only so that a call naming one gets an
    % error that says why, not an unknown-option error
    opts.Download = []
    opts.DDK = []
    opts.Providers = []
    opts.Months = []
    opts.Nmax = []
    opts.Update = []
    opts.Proxy = []
    opts.Fixtures = []
    opts.FixtureFetcher = []
    opts.FixtureList = []
    opts.TestDataFolder = []
end
removed = ["Download", "DDK", "Providers", "Months", "Nmax", "Update", ...
    "Proxy", "Fixtures", "FixtureFetcher", "FixtureList", "TestDataFolder"];
given = removed(arrayfun(@(r) ~isempty(opts.(r)), removed));
if ~isempty(given)
    error('shAnalysis:setup:optionRemoved', ...
        ['%s: removed in shAnalysis 8.0.0. The setup downloads nothing: ' ...
         'download with shLowLevel.downloadData, or by hand, into the ' ...
         'pool, and setup_shAnalysis prints where ' ...
         '(shLowLevel.dataCatalogue). The tests read the excerpts ' ...
         'committed in tests/data/excerpts.'], ...
        strjoin(given, ", "));
end
root = string(fileparts(mfilename('fullpath')));
if ~isempty(opts.Permanent)
    warning('shAnalysis:setup:permanentDeprecated', ...
        ['Permanent is Save since v7.0.0 (default true) and is read for ' ...
         'one more release only: write Save = %s.'], ...
        ternary(opts.Permanent, "true", "false"));
    opts.Save = opts.Permanent;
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
if opts.MovePool
    plan(end+1) = "data: move SINEX and DDK files out of the old fixture folders";
end
if opts.Docs
    plan(end+1) = "docs: builddocsearchdb(html/) for help-browser search";
end
plan(end+1) = "data: check the pool for every product (nothing is downloaded)";

summary = struct('root', root, 'pathAction', "planned", ...
    'dataPool', "", 'dataFolder', "", 'plan', plan, ...
    'catalogue', [], 'data', strings(1, 0), 'moved', strings(1, 0), ...
    'testData', strings(1, 0), 'locations', strings(1, 0));

% ---- the pool and the data folder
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
    [summary.catalogue, summary.data] = shLowLevel.dataCatalogue( ...
        DataPool = summary.dataPool);
    if ~opts.Quiet
        fprintf('setup_shAnalysis DRY RUN - planned actions:\n');
        fprintf('  %s\n', plan);
        if ~isempty(summary.testData)
            fprintf('  would set: %s\n', summary.testData);
        end
        fprintf('%s\n', summary.data);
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

% ------------------------------------------- MovePool: the user's files
if opts.MovePool && strlength(summary.dataFolder) > 0
    old = string(fullfile(char(summary.dataFolder), 'test_data'));
    if strlength(summary.dataPool) > 0
        old = [string(fullfile(char(summary.dataPool), 'Fixtures', ...
            'shAnalysis')), old];
    end
    summary.moved = movePool(old, summary.dataFolder);
end

% ----------------------------------------------------- data locations
% setenv for this session AND setpref('shAnalysis', ...) for persistence
% across sessions - the realdata tests and chains read both (env first)
locs = ["SeriesFolder",   "SHX_SERIES_FOLDER",   "folder"
        "MasconFile",     "SHX_MASCON_FILE",     "file"
        "GravisFolder",   "SHX_GRAVIS_FOLDER",   "folder"
        "DDKFolder",      "SHX_DDK_FOLDER",      "folder"];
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

% ------------------------------------------------------ the catalogue
[summary.catalogue, summary.data] = shLowLevel.dataCatalogue( ...
    DataPool = summary.dataPool);
if ~opts.Quiet
    fprintf('%s\n', summary.data);
end
end

function moved = movePool(old, dataFolder)
% MovePool: the user's SINEX and released DDK files out of the old
% fixture folders into the product folders; nothing the target holds
moved = strings(1, 0);
rules = {["*.snx", "*.snx.gz"], ["series", "itsg", "sinex"]
         "Wbd_2-120.a_*",        "DDK"};
for o = old
    if ~isfolder(o), continue; end
    for r = 1:size(rules, 1)
        to = string(fullfile(char(dataFolder), rules{r, 2}{:}));
        for pat = rules{r, 1}
            L = dir(fullfile(char(o), char(pat)));
            L = L(~[L.isdir]);
            for k = 1:numel(L)
                s = fullfile(L(k).folder, L(k).name);
                d = fullfile(char(to), L(k).name);
                if isfile(d) || isfolder(d), continue; end
                if startsWith(pat, "Wbd") && ~isReleasedDDK(s), continue; end
                if ~isfolder(to), mkdir(to); end
                movefile(s, d);
                moved(end+1) = string(d); %#ok<AGROW>
            end
        end
    end
end
end

function tf = isReleasedDDK(f)
% only a released filter (Lmax 120) belongs in the DDK folder; a cut
% excerpt does not
try
    W = shLowLevel.readDDK(f);
    tf = W.nmax == 120;
catch
    tf = false;
end
end

function lines = describeLocations()
% one line per data location: the path shLowLevel.dataLocation resolves
% and the step that answered; nothing is created
names = ["SeriesFolder", "MasconFile", "GravisFolder", "DDKFolder"];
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
