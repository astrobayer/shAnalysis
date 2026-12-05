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
%          "GravisFolder"    SHX_GRAVIS_FOLDER    <dataFolder>/GravIS (the
%                                                 pool's, not the frozen copies
%                                                 shippedGravisFolder returns)
%          "MasconFile"      SHX_MASCON_FILE      the first *.nc, by name,
%                                                 in <dataFolder>/mascon
%        The names are the data pool's (docs/DATA_POOL.md section 6.1),
%        which setup_shAnalysis prints with where to download each
%        product. The pool and the data folder are looked up with
%        Probe = true, so no folder is created and nothing refuses.
%        "TestDataFolder" is gone (v8.0.0): the test excerpts are
%        committed, shLowLevel.testDataDir.
%     4. otherwise "": the location is absent, and the tests that need
%        it filter themselves out. Absent is never an error.
%   [P, SOURCE] = shLowLevel.dataLocation(NAME) also says which step
%   answered: "environment" | "preference" | "default" | "".
%   P = shLowLevel.dataLocation(NAME, MustExist = true) skips a step 1
%   or 2 value that is not an existing folder (file) and goes on to the
%   next step. By default a value set in
%   steps 1 or 2 is returned as given, so a test can say that it does
%   not exist.
%
%   Inputs
%     name  (1,1) string  "SeriesFolder" | "MasconFile" | "GravisFolder" | "DDKFolder"
%   Options
%     MustExist (false)  true: skip an environment or preference value that does not exist
%   Outputs
%     p       (1,1) string  the folder or file; "" when absent
%     source  (1,1) string  "environment" | "preference" | "default" | ""
%
%   Example
%     sf = shLowLevel.dataLocation("SeriesFolder")
%     % -> <DATAPOOL>/GravityField/series/itsg/monthly, when it exists
%     [f, src] = shLowLevel.dataLocation("MasconFile")
%
%   See also shLowLevel.dataPool, shLowLevel.dataFolder, shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v6.6.0); TestDataFolder retired 2026-11-29 (v8.0.0).
arguments
    name (1,1) string {mustBeMember(name, ["SeriesFolder", "MasconFile", ...
        "GravisFolder", "DDKFolder"])}
    opts.MustExist (1,1) logical = false
end
switch name
    case "SeriesFolder"
        var = "SHX_SERIES_FOLDER";   sub = ["series", "itsg", "monthly"];
    case "MasconFile"
        var = "SHX_MASCON_FILE";     sub = "mascon";
    case "GravisFolder"
        var = "SHX_GRAVIS_FOLDER";   sub = "GravIS";
    otherwise   % "DDKFolder"
        var = "SHX_DDK_FOLDER";      sub = "DDK";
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
