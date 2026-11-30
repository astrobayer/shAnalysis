function folder = dataFolder(removedArg, opts)
%DATAFOLDER The toolbox's product folder in the data pool, <pool>/GravityField.
%
%   F = shLowLevel.dataFolder()          returns the current data folder
%                                 (created on demand), resolved in this
%                                 order (the data-pool convention,
%                                 docs/DATA_POOL.md section 1):
%                                   1. <DataPool option>/GravityField
%                                   2. <getenv("DATAPOOL")>/GravityField
%                                   3. <getpref('astrobayer','dataPool')>/GravityField
%                                      (written by setup_shAnalysis(DataPool = PATH))
%                                      (steps 1-3 are shLowLevel.dataPool)
%                                   4. otherwise it REFUSES with
%                                      shLowLevel:dataFolder:noDataPool.
%                                 Nothing else is read: the old
%                                 preference shAnalysis/dataFolder, a
%                                 one-release fallback since v7.0.0, was
%                                 removed in v9.0.0. There is no
%                                 <toolbox root>/data default.
%   F = shLowLevel.dataFolder(Probe = true)  the same lookup with no side
%                                 effect: no folder is created, and ""
%                                 is returned instead of either refusal.
%                                 For lookups that have a fallback
%                                 (readDDK's "DDK<n>", twsChain, the
%                                 demos, setup_shAnalysis' summary).
%   shLowLevel.dataFolder(PATH) and shLowLevel.dataFolder("reset"), the
%                                 setter of the old preference, were
%                                 removed in v9.0.0 and raise
%                                 shLowLevel:dataFolder:removed. Set the
%                                 pool instead: setup_shAnalysis(DataPool = POOL).
%
%   Layout since v3.16: series/itsg/{monthly,daily,sinex,background},
%   series/<icgem-name>, series/GAX/<product> for temporal products;
%   static/ for static models; DDK/, TN/ and loveNumbers/ for
%   auxiliaries. Folder names are case-exact, as docs/DATA_POOL.md
%   section 6.1 and shLowLevel.dataCatalogue (what setup_shAnalysis
%   prints) spell them; shAnalysis downloads nothing since v8.0.0.
%   Consumers: shLowLevel.readDDK("DDK<n>") name resolution,
%   standardChain's TN defaults, shLowLevel.dataLocation,
%   shLowLevel.dataCatalogue, and the demo's real-data discovery.
%
%   The opt-in data locations default below this folder (v6.6.0), when
%   neither their setup_shAnalysis option, their environment variable
%   nor their preference is set and the place exists:
%     SeriesFolder    series/itsg/monthly
%     DDKFolder       DDK
%     GravisFolder    GravIS
%     MasconFile      the first *.nc, by name, in mascon
%   The test excerpts are not below it: they are committed in
%   tests/data/excerpts (v8.0.0; shLowLevel.testDataDir). One
%   resolver reads the locations: shLowLevel.dataLocation. Files
%   committed to the repository (data/gravis,
%   shLowLevel.gravisDataFolder) are not looked up here.
%
%   Claude (Fable 5), 2026-08-07 (v2.4.1); the data-pool resolution by
%   Claude (Opus 5.5), 2026-11-08 (v6.0.0), the shared pool root
%   (shLowLevel.dataPool) 2026-11-28 (v7.0.0), the old preference
%   removed 2026-11-30 (v9.0.0).
%
%   Inputs
%     removedArg  char/string  REMOVED (v9.0.0): any value raises shLowLevel:dataFolder:removed
%   Options
%     Probe (false)  true: look up only - create nothing, return "" instead of refusing
%     DataPool ("")  the pool root for this call (step 1); empty: steps 2-4
%   Outputs
%     folder     (1 x 1) string   current data folder (created on demand unless Probe)
%
%   Example
%     setenv("DATAPOOL", "D:/DATAPOOL");      % or once: setx DATAPOOL D:\DATAPOOL
%     f = shLowLevel.dataFolder()             % -> D:/DATAPOOL/GravityField
%
%   Error identifiers
%     shLowLevel:dataFolder:noDataPool
%         no pool (no DataPool option, no DATAPOOL, no
%         astrobayer/dataPool preference): set DATAPOOL, or run
%         setup_shAnalysis(DataPool = PATH)
%     shLowLevel:dataFolder:insideToolbox
%         the pool's GravityField folder lies inside the toolbox
%         folder; data belong to the data pool
%     shLowLevel:dataFolder:removed
%         a folder or "reset" was given - the setter of the old
%         preference shAnalysis/dataFolder was removed in v9.0.0
%
%   See also shLowLevel.dataPool, shLowLevel.dataLocation,
%   shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    removedArg (1,1) string = ""
    opts.Probe (1,1) logical = false
    opts.DataPool (1,1) string = ""
end
if strlength(removedArg) > 0
    error('shLowLevel:dataFolder:removed', ...
        ['shLowLevel.dataFolder(%s) was removed in shAnalysis 9.0.0: the ' ...
         'old preference shAnalysis/dataFolder is no longer read or ' ...
         'written. Set the pool instead: set DATAPOOL, or run ' ...
         'setup_shAnalysis(DataPool = POOL), which uses POOL/GravityField.'], ...
        removedArg);
end
pool = shLowLevel.dataPool(DataPool = opts.DataPool, Probe = true);
folder = "";
if strlength(pool) > 0
    folder = string(fullfile(char(pool), 'GravityField'));
end
if strlength(folder) == 0
    if opts.Probe, return; end
    error('shLowLevel:dataFolder:noDataPool', ...
        ['No data folder. Set the DATAPOOL environment variable to the ' ...
         'data pool (shAnalysis uses <DATAPOOL>/GravityField), or run ' ...
         'setup_shAnalysis(DataPool = PATH) once, which stores the pool ' ...
         'for every toolbox. Nothing is written into the toolbox folder.']);
end
if opts.Probe
    if insideToolbox(folder), folder = ""; end   % a lookup does not refuse
    return
end
refuseInsideToolbox(folder);
if ~isfolder(folder), mkdir(folder); end
end

function refuseInsideToolbox(f)
% downloads never land in the toolbox: refuse its root and anything below
if insideToolbox(f)
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    error('shLowLevel:dataFolder:insideToolbox', ...
        ['The data folder %s lies inside the toolbox folder %s. ' ...
         'Downloads belong to the data pool: set DATAPOOL or give a ' ...
         'folder outside the toolbox.'], char(f), rootDir);
end
end

function tf = insideToolbox(f)
rootDir = fileparts(fileparts(mfilename('fullpath')));   % .../+shLowLevel -> root
r = normPath(rootDir);
p = normPath(f);
tf = p == r || startsWith(p, r + "/");
end

function p = normPath(f)
% one spelling for the comparison: forward slashes, no trailing one, and
% case-folded where the file system ignores case
p = strip(replace(string(f), "\", "/"), "right", "/");
if ispc, p = lower(p); end
end
