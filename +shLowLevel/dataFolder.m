function folder = dataFolder(newFolder, opts)
%DATAFOLDER The toolbox's product folder in the data pool, <pool>/GravityField.
%
%   F = shLowLevel.dataFolder()          returns the current data folder
%                                 (created on demand), resolved in this
%                                 order (the data-pool convention,
%                                 docs/DATA_POOL.md, v7.0.0):
%                                   1. <DataPool option>/GravityField
%                                   2. <getenv("DATAPOOL")>/GravityField
%                                   3. <getpref('astrobayer','dataPool')>/GravityField
%                                      (written by setup_shAnalysis(DataPool = PATH))
%                                   4. <getenv("READING_DATA_POOL")>/GravityField,
%                                      for one release, with a warning
%                                      (steps 1-4 are shLowLevel.dataPool)
%                                   5. the old preference
%                                      getpref('shAnalysis','dataFolder'),
%                                      for one release, with a warning
%                                   6. otherwise it REFUSES with
%                                      shLowLevel:dataFolder:noDataPool.
%                                 Until v6.6.0 the old preference came
%                                 FIRST; a pool now wins over it, and a
%                                 stored one that is not used is named
%                                 in a warning once per session.
%                                 There is no <toolbox root>/data default:
%                                 nothing downloaded lands in the toolbox
%                                 folder.
%   F = shLowLevel.dataFolder(PATH)      DEPRECATED (v7.0.0): stores PATH
%                                 as the old preference, which is read
%                                 only while no pool is set (step 5),
%                                 and warns. Set the pool instead:
%                                 setup_shAnalysis(DataPool = POOL).
%   F = shLowLevel.dataFolder("reset")   removes the old preference and
%                                 returns what the pool resolves to now
%                                 ("" when none is set); it neither
%                                 refuses nor creates a folder.
%   F = shLowLevel.dataFolder(Probe = true)  the same lookup with no side
%                                 effect: no folder is created, and ""
%                                 is returned instead of either refusal.
%                                 For lookups that have a fallback
%                                 (readDDK's "DDK<n>", twsChain, the
%                                 demos, setup_shAnalysis' summary).
%
%   Layout since v3.16: series/itsg/{monthly,daily,sinex,background},
%   series/<icgem-name>, series/GAX/<product> for temporal products;
%   static/ for static models; DDK/, TN/ and loveNumbers/ for
%   auxiliaries. Folder names are case-exact: readers use the spelling
%   the fetchers write. The fetchers warn once when they find data in a
%   pre-v3.16 location. Consumers: shLowLevel.fetchITSG (series/itsg/),
%   shLowLevel.fetchDDK (DDK/), shLowLevel.fetchTN (TN/),
%   shLowLevel.fetchICGEM (static/ and series/), shLowLevel.readDDK("DDK<n>")
%   name resolution, standardChain's TN defaults, and the demo's
%   real-data discovery.
%
%   The opt-in data locations default below this folder (v6.6.0), when
%   neither their setup_shAnalysis option, their environment variable
%   nor their preference is set and the place exists:
%     SeriesFolder    series/itsg/monthly   (what fetchITSG fills)
%     DDKFolder       DDK                   (what fetchDDK fills)
%     GravisFolder    GravIS
%     MasconFile      the first *.nc, by name, in mascon
%   The test fixtures are not below it: they live in
%   <pool>/Fixtures/shAnalysis (v7.0.0; shLowLevel.testDataDir). One
%   resolver reads the locations: shLowLevel.dataLocation. Files
%   committed to the repository (data/gravis,
%   shLowLevel.gravisDataFolder) are not looked up here.
%
%   Claude (Fable 5), 2026-08-07 (v2.4.1); the data-pool resolution by
%   Claude (Opus 5.5), 2026-11-08 (v6.0.0), the shared pool root
%   (shLowLevel.dataPool) 2026-11-28 (v7.0.0).
%
%   Inputs
%     newFolder  char/string  DEPRECATED: a folder stored as the old preference, or "reset" (omit to query)
%   Options
%     Probe (false)  true: look up only - create nothing, return "" instead of refusing
%     DataPool ("")  the pool root for this call (step 1); empty: steps 2-6
%   Outputs
%     folder     (1 x 1) string   current data folder (created on demand unless Probe)
%
%   Example
%     setenv("DATAPOOL", "D:/DATAPOOL");      % or once: setx DATAPOOL D:\DATAPOOL
%     f = shLowLevel.dataFolder()             % -> D:/DATAPOOL/GravityField
%
%   Error identifiers
%     shLowLevel:dataFolder:noDataPool
%         no pool (no DataPool option, neither DATAPOOL nor
%         READING_DATA_POOL, no astrobayer/dataPool preference) and no
%         old preference: set DATAPOOL, or run
%         setup_shAnalysis(DataPool = PATH)
%     shLowLevel:dataFolder:insideToolbox
%         the folder given or stored lies inside the toolbox folder;
%         downloads belong to the data pool
%     shLowLevel:dataFolder:legacyPreference
%         warning, once per session - the old preference
%         shAnalysis/dataFolder was used (no pool set), was stored by the
%         deprecated setter, or is stored but overridden by the pool
%
%   See also shLowLevel.dataPool, shLowLevel.dataLocation,
%   shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    newFolder (1,1) string = ""
    opts.Probe (1,1) logical = false
    opts.DataPool (1,1) string = ""
end
persistent warned
group = 'shAnalysis'; prefName = 'dataFolder';
if newFolder == "reset"
    if ispref(group, prefName), rmpref(group, prefName); end
    newFolder = "";
    opts.Probe = true;      % reset reports the fallback; it requires none
end
if strlength(newFolder) > 0
    refuseInsideToolbox(newFolder);
    setpref(group, prefName, char(newFolder));
    warning('shLowLevel:dataFolder:legacyPreference', ...
        ['shLowLevel.dataFolder(PATH) is deprecated (v7.0.0): %s is ' ...
         'stored as the old preference shAnalysis/dataFolder, which is ' ...
         'read only while no data pool is set. Set the pool instead: ' ...
         'setup_shAnalysis(DataPool = POOL) uses POOL/GravityField.'], ...
        newFolder);
    warned = true;
end
% steps 1-4: the shared pool root, shAnalysis' product folder below it
pool = shLowLevel.dataPool(DataPool = opts.DataPool, Probe = true);
old = "";
if ispref(group, prefName)
    old = string(getpref(group, prefName));
end
folder = "";
if strlength(pool) > 0
    folder = string(fullfile(char(pool), 'GravityField'));
    if strlength(old) > 0 && isempty(warned) && ~sameFolder(old, folder)
        warned = true;
        warning('shLowLevel:dataFolder:legacyPreference', ...
            ['The old preference shAnalysis/dataFolder (%s) is no ' ...
             'longer read while a data pool is set; %s is used. Remove ' ...
             'it with shLowLevel.dataFolder("reset").'], old, folder);
    end
elseif strlength(old) > 0
    % step 5: the old preference, for one release
    folder = old;
    if isempty(warned)
        warned = true;
        warning('shLowLevel:dataFolder:legacyPreference', ...
            ['The data folder came from the old preference ' ...
             'shAnalysis/dataFolder (%s), read for one more release ' ...
             'only. Set the pool instead: set DATAPOOL, or run ' ...
             'setup_shAnalysis(DataPool = POOL).'], old);
    end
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

function tf = sameFolder(a, b)
tf = normPath(a) == normPath(b);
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
