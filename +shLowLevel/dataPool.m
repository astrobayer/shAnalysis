function [pool, source] = dataPool(varargin)
%DATAPOOL The data-pool root: the DataPool argument, else the variable DATAPOOL.
%
%   P = shLowLevel.dataPool() is an OPTIONAL helper for scripts and for
%   the test entry point (docs/DATA_POOL.md section 1). It returns the
%   pool root from
%     1. the DataPool option of this call, if given
%     2. the environment variable DATAPOOL
%     3. otherwise it REFUSES with shLowLevel:dataPool:noDataPool.
%   Nothing else is read: the preference astrobayer/dataPool is no
%   longer read or written (v13.0.0), READING_DATA_POOL went in v9.0.0.
%   No function of shAnalysis calls this helper to find its data: every
%   reader takes the absolute path of its folder (a file also by a
%   bare name on the MATLAB path), and
%   shLowLevel.downloadData takes the pool as its DataPool option. You
%   call it, and build the paths you pass:
%     pool = shLowLevel.dataPool();
%     ts = shSeries.fromFolder(fullfile(pool, "GravityField", "series", ...));
%   The root must be an absolute path; it is not created and not checked
%   for existence here.
%   [P, SOURCE] = shLowLevel.dataPool() also says which step answered:
%   "argument" | "environment" | "".
%   P = shLowLevel.dataPool(Probe = true) returns "" instead of refusing
%   when neither is set.
%
%   Options
%     DataPool ("")  (1,1) string  the pool root, an absolute path;
%                    empty: the variable DATAPOOL
%     Probe (false)  (1,1) logical  true: return "" instead of refusing
%                    when no pool is set
%   Outputs
%     pool    (1,1) string  the pool root; "" only with Probe
%     source  (1,1) string  "argument" | "environment" | ""
%
%   Example
%     setenv("DATAPOOL", "E:/DATAPOOL");
%     p = shLowLevel.dataPool()          % -> "E:/DATAPOOL"
%
%   Error identifiers
%     shLowLevel:dataPool:noDataPool
%         no DataPool argument and no DATAPOOL: give DataPool = PATH or
%         set the variable
%     shLowLevel:dataPool:pathNotAbsolute
%         the pool root (the argument or DATAPOOL) is not an absolute
%         path
%
%   See also shLowLevel.dataFolder, shLowLevel.dataLocation,
%   shLowLevel.testDataDir, setup_shAnalysis, runTest_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v7.0.0); the old variable removed 2026-11-30 (v9.0.0);
%   the preference removed, absolute paths only, by Claude (Fable 5.2),
%   2026-12-11 14:40 UTC (v13.0.0).
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("dataPool", string.empty, varargin);
pool = ""; source = "";
if strlength(opts.DataPool) > 0
    pool = opts.DataPool; source = "argument";
elseif strlength(getenv('DATAPOOL')) > 0
    pool = string(getenv('DATAPOOL')); source = "environment";
end
if strlength(pool) == 0
    if opts.Probe, return; end
    error('shLowLevel:dataPool:noDataPool', ...
        ['No data pool. Give DataPool = PATH (an absolute path), or set ' ...
         'the environment variable DATAPOOL to the pool root (Windows: ' ...
         'setx DATAPOOL E:\\DATAPOOL, then restart MATLAB).']);
end
if ~isAbsPath(pool)
    error('shLowLevel:dataPool:pathNotAbsolute', ...
        ['The data pool "%s" (from the %s) is not an absolute path. ' ...
         'Give the full path, e.g. E:\\DATAPOOL or /data/DATAPOOL.'], ...
        pool, source);
end
end
