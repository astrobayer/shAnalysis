function folder = dataFolder(varargin)
%DATAFOLDER The gravity-field product folder of a data pool, <pool>/GravityField.
%
%   F = shLowLevel.dataFolder() is an OPTIONAL helper (docs/DATA_POOL.md
%   section 1): it returns <pool>/GravityField, the pool being the
%   DataPool option, else the environment variable DATAPOOL
%   (shLowLevel.dataPool). With neither it REFUSES with
%   shLowLevel:dataFolder:noDataPool. Nothing is created and nothing
%   else is read (v13.0.0: no preference, and the folder is no longer
%   made on demand).
%   No function of shAnalysis calls this helper to find its data: every
%   reader takes the absolute path of its folder, and its file by
%   absolute path or bare name on the MATLAB path. You call it
%   and build the paths you pass:
%     gf = shLowLevel.dataFolder();
%     W  = shLowLevel.readDDK("DDK3", DDKFolder = fullfile(gf, "DDK"));
%   F = shLowLevel.dataFolder(Probe = true) returns "" instead of
%   refusing: with no pool set, and for a pool inside the toolbox folder.
%   shLowLevel.dataFolder(PATH) and shLowLevel.dataFolder("reset"), the
%   setter of an old preference, were removed in v9.0.0 and raise
%   shLowLevel:dataFolder:removed.
%
%   Layout below the folder (docs/DATA_POOL.md section 6.1, the table
%   shLowLevel.dataCatalogue returns and setup_shAnalysis prints):
%   series/itsg/ laid out like ftp.tugraz.at/pub/ITSG/GRACE
%   (<release>/monthly/{monthly_n<N>,normals_SINEX/monthly_n<N>,
%   monthly_background}, <release>/daily_kalman/daily_n40/<yyyy>),
%   series/<icgem-name>, series/GAX/<series tag>/<product>, static/,
%   DDK/, TN/, loveNumbers/, GravIS/, mascon/. Folder names are
%   case-exact. shLowLevel.downloadData(..., DataPool = POOL) writes
%   into them; shLowLevel.dataLocation names four of them.
%
%   Inputs
%     removedArg  char/string  REMOVED (v9.0.0): any value raises shLowLevel:dataFolder:removed
%   Options
%     Probe (false)  (1,1) logical  true: return "" instead of refusing
%     DataPool ("")  (1,1) string  the pool root, an absolute path;
%                    empty: the variable DATAPOOL
%   Outputs
%     folder     (1 x 1) string   <pool>/GravityField; "" only with Probe
%
%   Example
%     setenv("DATAPOOL", "D:/DATAPOOL");      % or once: setx DATAPOOL D:\DATAPOOL
%     f = shLowLevel.dataFolder()             % -> D:/DATAPOOL/GravityField
%     f = shLowLevel.dataFolder(DataPool = "E:/DATAPOOL")
%
%   Error identifiers
%     shLowLevel:dataFolder:noDataPool
%         no pool (no DataPool option, no DATAPOOL): give
%         DataPool = PATH or set the variable
%     shLowLevel:dataFolder:insideToolbox
%         the pool's GravityField folder lies inside the toolbox
%         folder; data belong to the data pool
%     shLowLevel:dataFolder:removed
%         a folder or "reset" was given - the setter of the old
%         preference shAnalysis/dataFolder was removed in v9.0.0
%
%   See also shLowLevel.dataPool, shLowLevel.dataLocation,
%   shLowLevel.dataCatalogue, shLowLevel.testDataDir, setup_shAnalysis
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4.1); the data-pool resolution by Claude (Opus 5.5),
%   2026-11-08 (v6.0.0), the shared pool root 2026-11-28 (v7.0.0), the
%   old preference removed 2026-11-30 (v9.0.0); a helper only, nothing
%   created, no preference, by Claude (Fable 5.2), 2026-12-11 14:40 UTC
%   (v13.0.0).
arguments (Repeating)
    varargin
end
[opts, ~, leading] = shLowLevel.internal.optionsEntry("dataFolder", string.empty, varargin, 1);
removedArg = leadingArguments_dataFolder(leading{:});
if strlength(removedArg) > 0
    error('shLowLevel:dataFolder:removed', ...
        ['shLowLevel.dataFolder(%s) was removed in shAnalysis 9.0.0: the ' ...
         'old preference shAnalysis/dataFolder is no longer read or ' ...
         'written. Name the pool instead: shLowLevel.dataFolder(DataPool ' ...
         '= POOL) is POOL/GravityField.'], removedArg);
end
pool = shLowLevel.dataPool(DataPool = opts.DataPool, Probe = true);
if strlength(pool) == 0
    folder = "";
    if opts.Probe, return; end
    error('shLowLevel:dataFolder:noDataPool', ...
        ['No data pool. Give DataPool = PATH (an absolute path), or set ' ...
         'the environment variable DATAPOOL; shAnalysis'' products are ' ...
         'in <pool>/GravityField.']);
end
folder = string(fullfile(char(pool), 'GravityField'));
if insideToolbox(folder)
    if opts.Probe, folder = ""; return; end
    rootDir = fileparts(fileparts(mfilename('fullpath')));
    error('shLowLevel:dataFolder:insideToolbox', ...
        ['The data folder %s lies inside the toolbox folder %s. Data ' ...
         'belong to the data pool: name a folder outside the toolbox.'], ...
        char(folder), rootDir);
end
end

function removedArg = leadingArguments_dataFolder(removedArg)
% The optional positional arguments, as the arguments block declared them.
arguments
    removedArg (1,1) string = ""
end
end
