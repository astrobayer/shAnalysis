function summary = setup_shAnalysis(opts)
%SETUP_SHANALYSIS One-call setup: the path, saved; the help index; what data to get.
%
%   setup_shAnalysis                        the whole setup
%                                           (docs/DATA_POOL.md section 5):
%                                           the toolbox on the MATLAB
%                                           path and the path SAVED
%                                           (savepath); the optional
%                                           geoMap checked and reported;
%                                           the help-browser search
%                                           index; and the data
%                                           instructions - for every
%                                           product shAnalysis reads,
%                                           where to download it, which
%                                           files, in which format, and
%                                           the folder it goes to
%   setup_shAnalysis(DataPool = "E:/DATAPOOL")  the same, and that folder
%                                           is INSPECTED: each product is
%                                           marked [ok] or [missing]
%   setup_shAnalysis(Save = false)          the path for this session
%                                           only (CI, the test entry
%                                           point runTest_shAnalysis)
%   setup_shAnalysis(DryRun = true, ...)    print/return the plan and the
%                                           instructions, do NOTHING
%
%   What the setup never does (v13.0.0, the convention of
%   docs/DATA_POOL.md section 5): it downloads nothing, creates no
%   folder, sets no environment variable and reads or writes no
%   preference. A given DataPool is only looked at, during this call; it
%   is not stored, and no function finds its data through it afterwards.
%   Every function that reads data takes the ABSOLUTE path of its
%   folder, and of a file its absolute path or a bare file name which()
%   finds on the MATLAB path. You place the data, by hand or with
%   shLowLevel.downloadData(PRODUCT, DataPool = POOL), in the folders
%   the instructions name (shLowLevel.dataCatalogue, the table of
%   docs/DATA_POOL.md section 6.1), keep every file as downloaded, and
%   pass the paths; shLowLevel.dataPool, shLowLevel.dataFolder and
%   shLowLevel.dataLocation are optional helpers that build them from
%   DataPool = POOL or the environment variable DATAPOOL.
%
%   Requirements: MATLAB R2021a or newer and no toolbox. shAnalysis has
%   no required dependency; geoMap (github.com/astrobayer/geoMap, its
%   setup: setup_geoMap) is OPTIONAL and needed only to draw maps
%   (g.map, ts.map, shLowLevel.writeAnimation). The setup checks it and
%   says what it found; it installs nothing.
%
%   The tests are run by runTest_shAnalysis (the fast tier reads only
%   the excerpts committed in tests/data/excerpts).
%
%   Options
%     Save (true)         (1,1) logical  addpath + savepath; if savepath
%                         fails (no write permission on pathdef.m) a
%                         warning explains the startup.m alternative.
%                         false: the path for this session only
%     Docs (true)         (1,1) logical  builddocsearchdb on html/ so the
%                         toolbox pages appear in the MATLAB help-browser
%                         search. Covers the narrative pages and the
%                         generated html/ref/ reference pages. The index
%                         is a binary helpsearch-v* folder and is
%                         deliberately NOT committed (git ignores it):
%                         build it here, on the machine that will search it
%     DataPool ("")       (1,1) string  the data pool's root to inspect:
%                         an absolute path of an existing folder. Used in
%                         this call only - nothing is stored. Empty: no
%                         folder is inspected and every product is listed
%                         with where to get it
%     DryRun (false)      (1,1) logical  report the plan and the
%                         instructions only - zero side effects
%     Quiet (false)       (1,1) logical  suppress the printed output (the
%                         warnings stay)
%     FileID (-1)         (1,1) double   file identifier from fopen the
%                         messages also go to (-1: none; R8, logbook)
%     ShowOnScreen (true) (1,1) logical  print the messages on screen
%     SeriesFolder ([])  REMOVED (v13.0.0): raises shAnalysis:setup:optionRemoved
%     MasconFile ([])  REMOVED (v13.0.0): raises shAnalysis:setup:optionRemoved
%     GravisFolder ([])  REMOVED (v13.0.0): raises shAnalysis:setup:optionRemoved
%     DDKFolder ([])  REMOVED (v13.0.0): raises shAnalysis:setup:optionRemoved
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
%     DataFolder ([])  REMOVED (v9.0.0): raises shAnalysis:setup:optionRemoved
%     MovePool ([])  REMOVED (v9.0.0): raises shAnalysis:setup:optionRemoved
%     Permanent ([])  REMOVED (v9.0.0): raises shAnalysis:setup:optionRemoved
%
%   Outputs
%     summary struct:
%       root        (1,1) string   toolbox root folder
%       pathAction  (1,1) string   "already-on-path" | "added-temporarily"
%                                  | "added-permanently" | "planned"
%       dataPool    (1,1) string   the DataPool given; "" when none
%       dataFolder  (1,1) string   <DataPool>/GravityField; "" when no
%                                  DataPool was given
%       plan        (1,:) string   human-readable action list
%       optional    (1,:) string   one line per optional dependency
%                                  (geoMap): found and where, or not
%                                  found and how to get it
%       catalogue   (P,1) struct   shLowLevel.dataCatalogue: one row per
%                                  product, present true/false (false
%                                  throughout when no DataPool was given)
%       data        (1,:) string   the printed data instructions, one
%                                  line each
%       locations   (1,:) string   with a DataPool: what each of
%                                  shLowLevel.dataLocation's four names
%                                  resolves to in it, one line
%                                  "<Name> = <path>" or "<Name> =
%                                  (absent)" each; empty without one
%
%   Example
%     setup_shAnalysis                             % everything, once
%     setup_shAnalysis(DataPool = "E:/DATAPOOL")   % and what the pool holds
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
%     shAnalysis:setup:optionRemoved
%         a removed option was given: a data location (SeriesFolder,
%         MasconFile, GravisFolder, DDKFolder - removed in v13.0.0, the
%         setup stores nothing; pass the paths to the functions), a
%         download or fixture option (removed in v8.0.0), or DataFolder,
%         MovePool or Permanent (removed in v9.0.0; use DataPool and Save)
%     shAnalysis:setup:pathNotAbsolute
%         DataPool is not an absolute path
%     shAnalysis:setup:poolNotFolder
%         DataPool is not an existing folder (the setup creates nothing)
%     shAnalysis:setup:savepathFailed
%         warning - Save=true could not write pathdef.m (no write
%         permission on the MATLAB installation is the usual cause)
%
%   See also runTest_shAnalysis, shLowLevel.dataCatalogue,
%   shLowLevel.downloadData, shLowLevel.dataPool, shLowLevel.dataLocation
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.5); the pool by Claude (Opus 5.5), 2026-11-28
%   (v7.0.0); no downloads, the catalogue 2026-11-29 (v8.0.0); the
%   one-release options removed 2026-11-30 (v9.0.0); SeriesFolder as a
%   list of folders 2026-12-09 (v12.0.0); the unified setup - nothing
%   stored, no variable, no preference, DataPool inspected only, the
%   optional dependency reported - by Claude (Fable 5.2), 2026-12-11
%   14:40 UTC (v13.0.0).
arguments
    opts.Save (1,1) logical = true
    opts.Docs (1,1) logical = true
    opts.DataPool (1,1) string = ""
    opts.DryRun (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.FileID (1,1) double {mustBeInteger} = -1   % R8: the messages' sink
    opts.ShowOnScreen (1,1) logical = true
    % removed in v13.0.0: the setup stores no data location
    opts.SeriesFolder = []
    opts.MasconFile = []
    opts.GravisFolder = []
    opts.DDKFolder = []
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
    % removed in v9.0.0, the one-release options of v7.0.0
    opts.DataFolder = []
    opts.MovePool = []
    opts.Permanent = []
end
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
rejectRemovedOptions(opts);
root = string(fileparts(mfilename('fullpath')));
checkDataPool(opts.DataPool, root);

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
plan(end+1) = "dependencies: none required; geoMap (optional, for maps) is checked";
if opts.Docs
    plan(end+1) = "docs: builddocsearchdb(html/) for help-browser search";
end
if strlength(opts.DataPool) > 0
    plan(end+1) = "data: inspect " + opts.DataPool + " for every product (nothing is downloaded or created)";
else
    plan(end+1) = "data: list every product and where to get it (nothing is downloaded; no folder is inspected)";
end

summary = struct('root', root, 'pathAction', "planned", ...
    'dataPool', opts.DataPool, 'dataFolder', "", 'plan', plan, ...
    'optional', strings(1, 0), 'catalogue', [], 'data', strings(1, 0), ...
    'locations', strings(1, 0));
if strlength(opts.DataPool) > 0
    summary.dataFolder = string(fullfile(char(opts.DataPool), 'GravityField'));
end
if ~opts.Quiet
    head = "setup_shAnalysis";
    if opts.DryRun, head = head + " DRY RUN"; end
    say('%s - planned actions (MATLAB R2021a or newer, no toolbox; this is %s):\n', ...
        head, version('-release'));
    say('  %s\n', plan);
end

% ---------------------------------------------------------------- path
if ~opts.DryRun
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
        say('shAnalysis %s\n', summary.pathAction);
    end
end

% -------------------------------------------- the optional dependency
summary.optional = describeOptional();
if ~opts.Quiet
    say('%s\n', summary.optional);
end

% ---------------------------------------------------------------- docs
if opts.Docs && ~opts.DryRun
    try
        builddocsearchdb(char(fullfile(root, 'html')));
        if ~opts.Quiet, say('help-browser search index built.\n'); end
    catch err
        warning('shAnalysis:setup:docsFailed', ...
            'builddocsearchdb failed: %s', err.message);
    end
end

% ------------------------------------------- the data instructions
% read-only in every mode: a pool is looked at, nothing is created, and
% nothing of it is kept beyond this call. The catalogue function is
% called through its file's folder, so a dry run needs no path change
here = cd(char(root));
back = onCleanup(@() cd(here));
[summary.catalogue, summary.data] = shLowLevel.dataCatalogue( ...
    DataPool = opts.DataPool);
if strlength(opts.DataPool) > 0
    summary.locations = describeLocations(opts.DataPool);
end
clear back
if ~opts.Quiet
    say('%s\n', summary.data);
    if ~isempty(summary.locations)
        say('In this pool (shLowLevel.dataLocation(NAME, DataPool = POOL)):\n');
        say('  %s\n', summary.locations);
    end
    say(['Every reader takes an absolute folder, and a file by its absolute path or a bare name on the MATLAB path; ' ...
        'run the tests with runTest_shAnalysis.\n']);
end
end

function checkDataPool(pool, root)
%CHECKDATAPOOL Refuse a DataPool that is not an absolute, existing folder
%   outside the toolbox; an empty one is no pool and passes.
if strlength(pool) == 0, return; end
isAbs = startsWith(pool, "/") || startsWith(pool, "\\") || ...
    ~isempty(regexp(char(pool), '^[A-Za-z]:[\\/]', 'once'));
if ~isAbs
    error('shAnalysis:setup:pathNotAbsolute', ...
        ['DataPool "%s" is not an absolute path. Give the full path, ' ...
         'e.g. E:\\DATAPOOL or /data/DATAPOOL.'], pool);
end
if ~isfolder(pool)
    error('shAnalysis:setup:poolNotFolder', ...
        ['DataPool "%s" is not an existing folder. The setup creates ' ...
         'nothing: make the folder, or name the pool you have.'], pool);
end
norm = @(q) lower(strip(replace(string(q), "\", "/"), "right", "/"));
p = norm(pool); r = norm(root);
if p == r || startsWith(p, r + "/")
    error('shAnalysis:setup:badDataPool', ...
        ['DataPool %s lies inside the toolbox folder %s; the data pool ' ...
         'belongs outside it.'], pool, root);
end
end

function lines = describeOptional()
%DESCRIBEOPTIONAL One line per optional dependency: found and where, or not
%   found and how to get it. Nothing is installed, and nothing is required.
% name, probe, repository, its setup, what needs it
rows = ["geoMap", "geo.map", "https://github.com/astrobayer/geoMap", ...
    "setup_geoMap", "maps: g.map, ts.map, shLowLevel.writeAnimation"];
lines = strings(1, size(rows, 1));
for k = 1:size(rows, 1)
    loc = which(char(rows(k, 2)));
    if isempty(loc)
        lines(k) = "optional: " + rows(k, 1) + " not found - needed only for " + ...
            rows(k, 5) + ". Get it from " + rows(k, 3) + " and run " + ...
            rows(k, 4) + "; shAnalysis installs nothing.";
    else
        lines(k) = "optional: " + rows(k, 1) + " found (" + string(loc) + ")";
    end
end
end

function rejectRemovedOptions(opts)
%REJECTREMOVEDOPTIONS Error shAnalysis:setup:optionRemoved when a call names
%   an option removed in 8.0.0 (downloads, fixtures) or in 9.0.0.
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
removed13 = ["SeriesFolder", "MasconFile", "GravisFolder", "DDKFolder"];
given = removed13(arrayfun(@(r) ~isempty(opts.(r)), removed13));
if ~isempty(given)
    error('shAnalysis:setup:optionRemoved', ...
        ['%s: removed in shAnalysis 13.0.0. The setup stores no data ' ...
         'location (no environment variable, no preference): pass the ' ...
         'absolute path to the function that reads it, e.g. ' ...
         'shSeries.fromFolder(FOLDER), shLowLevel.readDDK("DDK3", ' ...
         'DDKFolder = FOLDER), twsChain(..., GravisFolder = FOLDER). ' ...
         'shLowLevel.dataLocation(NAME, DataPool = POOL) names the ' ...
         'four places in a pool.'], strjoin(given, ", "));
end
removed9 = ["DataFolder", "MovePool", "Permanent"];
given = removed9(arrayfun(@(r) ~isempty(opts.(r)), removed9));
if ~isempty(given)
    error('shAnalysis:setup:optionRemoved', ...
        ['%s: removed in shAnalysis 9.0.0. Give the pool with DataPool ' ...
         '(shAnalysis uses <pool>/GravityField) and the saved path with ' ...
         'Save; files in the old fixture folders are not moved any more ' ...
         '- place them in the product folders setup_shAnalysis prints.'], ...
        strjoin(given, ", "));
end
end

function lines = describeLocations(pool)
% one line per name of shLowLevel.dataLocation: what it resolves to in
% POOL; nothing is created
names = ["SeriesFolder", "MasconFile", "GravisFolder", "DDKFolder"];
lines = strings(1, numel(names));
for k = 1:numel(names)
    p = shLowLevel.dataLocation(names(k), DataPool = pool);
    if all(strlength(p) == 0)
        lines(k) = names(k) + " = (absent)";
    else
        lines(k) = names(k) + " = " + strjoin(p, pathsep);
    end
end
end
