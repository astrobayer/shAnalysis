function [p, source] = dataLocation(name, varargin)
%DATALOCATION Where a product is in a data pool, by its name in the pool layout.
%
%   P = shLowLevel.dataLocation(NAME) is an OPTIONAL helper
%   (docs/DATA_POOL.md section 1): it returns the absolute path of one of
%   four products below <pool>/GravityField, when it is there, so that a
%   script need not spell the pool layout itself:
%     "SeriesFolder"   the ITSG monthly n96 folders that exist, in this
%                      order: series/itsg/ITSG-Grace2018/monthly/monthly_n96
%                      and series/itsg/ITSG-Grace_operational/monthly/
%                      monthly_n96 (the server's layout)
%     "DDKFolder"      DDK
%     "GravisFolder"   GravIS (the pool's, not the frozen copies
%                      shLowLevel.shippedGravisFolder returns)
%     "MasconFile"     the first *.nc, by name, in mascon
%   The pool is the DataPool option, else the environment variable
%   DATAPOOL (shLowLevel.dataPool). A product that is not there, and any
%   product when no pool is set, is "": absent is never an error, and
%   nothing is created.
%   Nothing else is read (v13.0.0): the SHX_SERIES_FOLDER,
%   SHX_MASCON_FILE, SHX_GRAVIS_FOLDER and SHX_DDK_FOLDER variables and
%   the preferences shAnalysis/<NAME> are gone, and with them the
%   MustExist option. No function of shAnalysis calls this helper to find
%   its data; you pass what it returns:
%     ts = shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"));
%     W  = shLowLevel.readDDK("DDK3", DDKFolder = shLowLevel.dataLocation("DDKFolder"));
%   "SeriesFolder" can be several folders: P is then a 1 x K string, which
%   shSeries.fromFolder, shLowLevel.seriesFiles and
%   shLowLevel.standardChain take as it is (one series across both
%   releases). Every other location is one path.
%   [P, SOURCE] = shLowLevel.dataLocation(NAME) also returns "default"
%   when the product was found and "" when it is absent.
%
%   Inputs
%     name  (1,1) string  "SeriesFolder" | "MasconFile" | "GravisFolder" | "DDKFolder"
%   Options
%     DataPool ("")  (1,1) string  the pool root, an absolute path;
%                    empty: the variable DATAPOOL
%   Outputs
%     p       (1,K) string  the folder or file, absolute; "" when absent;
%                           K > 1 only for "SeriesFolder"
%     source  (1,1) string  "default" | ""
%
%   Example
%     sf = shLowLevel.dataLocation("SeriesFolder", DataPool = "E:/DATAPOOL")
%     % -> ["E:/DATAPOOL/GravityField/series/itsg/ITSG-Grace2018/monthly/monthly_n96", ...
%     %     "E:/DATAPOOL/GravityField/series/itsg/ITSG-Grace_operational/monthly/monthly_n96"]
%     ts = shSeries.fromFolder(sf);          % one series, both releases
%
%   Error identifiers
%     shLowLevel:dataPool:pathNotAbsolute
%         raised by shLowLevel.dataPool: the pool root (DataPool or
%         DATAPOOL) is not an absolute path
%
%   See also shLowLevel.dataPool, shLowLevel.dataFolder,
%   shLowLevel.dataCatalogue, shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v6.6.0); TestDataFolder retired 2026-11-29 (v8.0.0);
%   the ITSG server layout and folder lists 2026-12-09 (v12.0.0); the
%   pool layout only, no variables and no preferences, by Claude
%   (Fable 5.2), 2026-12-11 14:40 UTC (v13.0.0).
arguments
    name (1,1) string {mustBeMember(name, ["SeriesFolder", "MasconFile", ...
        "GravisFolder", "DDKFolder"])}
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("dataLocation", string.empty, varargin);
switch name
    case "SeriesFolder", sub = ["series", "itsg"];
    case "MasconFile",   sub = "mascon";
    case "GravisFolder", sub = "GravIS";
    otherwise,           sub = "DDK";            % "DDKFolder"
end
p = ""; source = "";
root = shLowLevel.dataFolder(DataPool = opts.DataPool, Probe = true);
if strlength(root) == 0, return; end
d = string(fullfile(char(root), sub{:}));
if name == "MasconFile"
    if ~isfolder(d), return; end
    nc = dir(fullfile(char(d), '*.nc'));
    nc = nc(~[nc.isdir]);
    if isempty(nc), return; end
    names = sort(string({nc.name}));
    d = string(fullfile(char(d), char(names(1))));
elseif name == "SeriesFolder"
    rel = ["ITSG-Grace2018", "ITSG-Grace_operational"];
    d = string(fullfile(char(d), cellstr(rel), 'monthly', 'monthly_n96'));
    d = reshape(d(arrayfun(@isfolder, d)), 1, []);
    if isempty(d), return; end
elseif ~isfolder(d)
    return
end
p = d; source = "default";
end
