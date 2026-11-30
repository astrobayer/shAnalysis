function [pool, source] = dataPool(opts)
%DATAPOOL The root of the data pool every astrobayer toolbox shares.
%
%   P = shLowLevel.dataPool() returns the pool root, resolved in the
%   order of the data-pool convention (docs/DATA_POOL.md section 1):
%     1. the DataPool option of this call, if given
%     2. the environment variable DATAPOOL
%     3. the MATLAB preference getpref('astrobayer', 'dataPool'), which
%        setup_shAnalysis(DataPool = PATH) writes (as every toolbox's
%        setup does)
%     4. otherwise it REFUSES with shLowLevel:dataPool:noDataPool,
%        saying how to set it.
%   Nothing else is read: READING_DATA_POOL, the one-release fallback
%   of v7.0.0, was removed in v9.0.0.
%   shAnalysis owns the product folder <pool>/GravityField
%   (shLowLevel.dataFolder); its test excerpts are committed in the
%   toolbox (v8.0.0, shLowLevel.testDataDir). Nothing is created here.
%   [P, SOURCE] = shLowLevel.dataPool() also says which step answered:
%   "argument" | "environment" | "preference" | "".
%   P = shLowLevel.dataPool(Probe = true) returns "" instead of refusing.
%
%   Options
%     DataPool ("")  the pool root to use; empty: steps 2-4
%     Probe (false)  true: return "" instead of refusing
%   Outputs
%     pool    (1,1) string  the pool root; "" only with Probe
%     source  (1,1) string  "argument" | "environment" | "preference" | ""
%
%   Example
%     setenv("DATAPOOL", "E:/DATAPOOL");
%     p = shLowLevel.dataPool()          % -> "E:/DATAPOOL"
%
%   Error identifiers
%     shLowLevel:dataPool:noDataPool
%         no DataPool argument, no DATAPOOL, no astrobayer/dataPool
%         preference: set DATAPOOL, or run
%         setup_shAnalysis(DataPool = PATH)
%
%   See also shLowLevel.dataFolder, shLowLevel.dataLocation,
%   shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v7.0.0); the old variable removed 2026-11-30 (v9.0.0).
arguments
    opts.DataPool (1,1) string = ""
    opts.Probe (1,1) logical = false
end
pool = ""; source = "";
if strlength(opts.DataPool) > 0
    pool = opts.DataPool; source = "argument";
elseif strlength(getenv('DATAPOOL')) > 0
    pool = string(getenv('DATAPOOL')); source = "environment";
elseif ispref('astrobayer', 'dataPool') && ...
        strlength(string(getpref('astrobayer', 'dataPool'))) > 0
    pool = string(getpref('astrobayer', 'dataPool')); source = "preference";
end
if strlength(pool) == 0 && ~opts.Probe
    error('shLowLevel:dataPool:noDataPool', ...
        ['No data pool. Set the environment variable DATAPOOL to the ' ...
         'pool root (Windows: setx DATAPOOL E:\DATAPOOL), or run ' ...
         'setup_shAnalysis(DataPool = PATH) once, which stores it as ' ...
         'the preference astrobayer/dataPool for every toolbox.']);
end
end
