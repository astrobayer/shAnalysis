function [p, source] = dataLocation(name, opts)
%DATALOCATION Where an opt-in data location is, with its default below the data folder.
%
%   P = shLowLevel.dataLocation(NAME) returns the folder (or, for
%   "MasconFile", the file) that the opt-in real-data tests and
%   setup_shAnalysis call NAME, resolved in this order (v6.6.0):
%     1. the environment variable    getenv(<SHX_ variable below>)
%     2. the stored preference       getpref('shAnalysis', NAME)
%        (1 and 2 are what setup_shAnalysis(NAME = PATH) sets)
%     3. the default below shLowLevel.dataFolder, if it exists:
%          "SeriesFolder"    SHX_SERIES_FOLDER    <dataFolder>/series/itsg/monthly
%          "DDKFolder"       SHX_DDK_FOLDER       <dataFolder>/DDK
%          "GravisFolder"    SHX_GRAVIS_FOLDER    <dataFolder>/GravIS
%          "MasconFile"      SHX_MASCON_FILE      the first *.nc, by name,
%                                                 in <dataFolder>/mascon
%          "TestDataFolder"  SHX_TESTDATA_FOLDER  <pool>/Fixtures/shAnalysis
%                                                 (v7.0.0: the data-pool
%                                                 convention's fixture
%                                                 folder, NOT below the
%                                                 data folder; for one
%                                                 release the 6.6.0
%                                                 default <dataFolder>/
%                                                 test_data is read when
%                                                 the new one is absent)
%        The names are the ones the fetchers write (fetchITSG: series/
%        itsg/monthly, fetchDDK: DDK/, setup_shAnalysis(Fixtures = true):
%        Fixtures/shAnalysis) and the data pool's own for the rest. The
%        pool and the data folder are looked up with Probe = true, so no
%        folder is created and nothing refuses.
%     4. otherwise "": the location is absent, and the tests that need
%        it filter themselves out. Absent is never an error.
%   [P, SOURCE] = shLowLevel.dataLocation(NAME) also says which step
%   answered: "environment" | "preference" | "default" | "".
%   P = shLowLevel.dataLocation(NAME, MustExist = true) skips a step 1
%   or 2 value that is not an existing folder (file) and goes on to the
%   next step, as shLowLevel.testDataDir does. By default a value set in
%   steps 1 or 2 is returned as given, so a test can say that it does
%   not exist.
%
%   Inputs
%     name  (1,1) string  "SeriesFolder" | "MasconFile" | "GravisFolder" | "DDKFolder" | "TestDataFolder"
%   Options
%     MustExist (false)  true: skip an environment or preference value that does not exist
%   Outputs
%     p       (1,1) string  the folder or file; "" when absent
%     source  (1,1) string  "environment" | "preference" | "default" | ""
%
%   Example
%     sf = shLowLevel.dataLocation("SeriesFolder")
%     % -> <DATAPOOL>/GravityField/series/itsg/monthly, when it exists
%     td = shLowLevel.dataLocation("TestDataFolder")
%     % -> <DATAPOOL>/Fixtures/shAnalysis, when it exists
%     [f, src] = shLowLevel.dataLocation("MasconFile")
%
%   See also shLowLevel.dataPool, shLowLevel.dataFolder, shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v6.6.0; the fixture folder in the pool, v7.0.0).
arguments
    name (1,1) string {mustBeMember(name, ["SeriesFolder", "MasconFile", ...
        "GravisFolder", "DDKFolder", "TestDataFolder"])}
    opts.MustExist (1,1) logical = false
end
switch name
    case "SeriesFolder"
        var = "SHX_SERIES_FOLDER";   sub = ["series", "itsg", "monthly"];
    case "MasconFile"
        var = "SHX_MASCON_FILE";     sub = "mascon";
    case "GravisFolder"
        var = "SHX_GRAVIS_FOLDER";   sub = "GravIS";
    case "DDKFolder"
        var = "SHX_DDK_FOLDER";      sub = "DDK";
    otherwise   % "TestDataFolder"
        var = "SHX_TESTDATA_FOLDER"; sub = "test_data";
end
isFile = name == "MasconFile";

% 1. the environment, 2. the preference
cands = [string(getenv(var)), ""];
if ispref('shAnalysis', char(name))
    cands(2) = string(getpref('shAnalysis', char(name)));
end
srcs = ["environment", "preference"];
for k = 1:2
    c = cands(k);
    if strlength(c) == 0, continue; end
    if ~opts.MustExist || exists(c, isFile)
        p = c; source = srcs(k);
        return
    end
end

% 3. the default, only when it is there
p = ""; source = "";
if name == "TestDataFolder"
    % the convention's fixture folder, then (one release) the 6.6.0 one
    pool = shLowLevel.dataPool(Probe = true);
    if strlength(pool) > 0
        d = string(fullfile(char(pool), 'Fixtures', 'shAnalysis'));
        if isfolder(d)
            p = d; source = "default";
            return
        end
    end
end
root = shLowLevel.dataFolder(Probe = true);
if strlength(root) == 0, return; end
d = string(fullfile(char(root), sub{:}));
if isFile
    if ~isfolder(d), return; end
    nc = dir(fullfile(char(d), '*.nc'));
    nc = nc(~[nc.isdir]);
    if isempty(nc), return; end
    names = sort(string({nc.name}));
    d = string(fullfile(char(d), char(names(1))));
elseif ~isfolder(d)
    return
end
p = d; source = "default";
end

function tf = exists(c, isFile)
if isFile, tf = isfile(c); else, tf = isfolder(c); end
end
