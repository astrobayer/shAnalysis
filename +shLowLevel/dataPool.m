function [pool, source] = dataPool(opts)
%DATAPOOL The root of the data pool every astrobayer toolbox shares.
%
%   P = shLowLevel.dataPool() returns the pool root, resolved in the
%   order of the data-pool convention (docs/DATA_POOL.md section 1,
%   v7.0.0):
%     1. the DataPool option of this call, if given
%     2. the environment variable DATAPOOL
%     3. the MATLAB preference getpref('astrobayer', 'dataPool'), which
%        setup_shAnalysis(DataPool = PATH) writes (as every toolbox's
%        setup does)
%     4. the environment variable READING_DATA_POOL, read for one
%        release only and with a warning naming DATAPOOL
%     5. otherwise it REFUSES with shLowLevel:dataPool:noDataPool,
%        saying how to set it.
%   shAnalysis owns the product folder <pool>/GravityField
%   (shLowLevel.dataFolder); its test excerpts are committed in the
%   toolbox (v8.0.0, shLowLevel.testDataDir). Nothing is created here.
%   [P, SOURCE] = shLowLevel.dataPool() also says which step answered:
%   "argument" | "environment" | "preference" | "legacy" | "".
%   P = shLowLevel.dataPool(Probe = true) returns "" instead of refusing.
%
%   Options
%     DataPool ("")  the pool root to use; empty: steps 2-5
%     Probe (false)  true: return "" instead of refusing
%   Outputs
%     pool    (1,1) string  the pool root; "" only with Probe
%     source  (1,1) string  "argument" | "environment" | "preference" | "legacy" | ""
%
%   Example
%     setenv("DATAPOOL", "E:/DATAPOOL");
%     p = shLowLevel.dataPool()          % -> "E:/DATAPOOL"
%
%   Error identifiers
%     shLowLevel:dataPool:noDataPool
%         no DataPool argument, neither DATAPOOL nor READING_DATA_POOL
%         set, no astrobayer/dataPool preference: set DATAPOOL, or run
%         setup_shAnalysis(DataPool = PATH)
%     shLowLevel:dataPool:legacyVariable
%         warning, once per session - the pool came from
%         READING_DATA_POOL, which is read for one release only
%
%   See also shLowLevel.dataFolder, shLowLevel.dataLocation,
%   shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v7.0.0).
arguments
    opts.DataPool (1,1) string = ""
    opts.Probe (1,1) logical = false
end
persistent warned
pool = ""; source = "";
if strlength(opts.DataPool) > 0
    pool = opts.DataPool; source = "argument";
elseif strlength(getenv('DATAPOOL')) > 0
    pool = string(getenv('DATAPOOL')); source = "environment";
elseif ispref('astrobayer', 'dataPool') && ...
        strlength(string(getpref('astrobayer', 'dataPool'))) > 0
    pool = string(getpref('astrobayer', 'dataPool')); source = "preference";
elseif strlength(getenv('READING_DATA_POOL')) > 0
    pool = string(getenv('READING_DATA_POOL')); source = "legacy";
    if isempty(warned)
        warned = true;
        warning('shLowLevel:dataPool:legacyVariable', ...
            ['The data pool came from READING_DATA_POOL, which is read ' ...
             'for one more release only. Set DATAPOOL instead ' ...
             '(Windows: setx DATAPOOL %s), or run ' ...
             'setup_shAnalysis(DataPool = "%s").'], pool, pool);
    end
end
if strlength(pool) == 0 && ~opts.Probe
    error('shLowLevel:dataPool:noDataPool', ...
        ['No data pool. Set the environment variable DATAPOOL to the ' ...
         'pool root (Windows: setx DATAPOOL E:\\DATAPOOL), or run ' ...
         'setup_shAnalysis(DataPool = PATH) once, which stores it as ' ...
         'the preference astrobayer/dataPool for every toolbox.']);
end
end
