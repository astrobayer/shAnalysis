function [df, cleanup] = shxTempDataPool()
%SHXTEMPDATAPOOL A temporary data pool for one test: DATAPOOL points at it.
%
%   [DF, CLEANUP] = shxTempDataPool() makes a new, empty pool folder,
%   sets the environment variable DATAPOOL to it for as long as CLEANUP
%   lives and returns DF = <pool>/GravityField. CLEANUP restores DATAPOOL
%   as found and removes the temporary pool. The pool root exists (a pool
%   root is never created by the toolbox, v13.0.0); DF does not - a test
%   makes the product folders it needs, or shLowLevel.downloadData(...,
%   DataPool = fileparts(DF)) does. Nothing is written into the user's
%   own pool, and no preference is read or written (v13.0.0: none exists).
%   The functions take the pool by argument: pass fileparts(DF) as
%   DataPool. The variable is set for the helpers
%   (shLowLevel.dataPool, dataFolder, dataLocation), which read it.
%
%   Outputs
%     df       (1,:) char       the data folder, <pool>/GravityField
%     cleanup  onCleanup        restores DATAPOOL, removes the pool
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v7.0.0); no preference, the pool root made, by Claude
%   (Fable 5.2), 2026-12-11 14:40 UTC (v13.0.0).
pool = tempname;
mkdir(pool);
df = fullfile(pool, 'GravityField');
e1 = getenv('DATAPOOL');
setenv('DATAPOOL', pool);
cleanup = onCleanup(@() restore(pool, e1));
end

function restore(pool, e1)
setenv('DATAPOOL', e1);
if isfolder(pool), rmdir(pool, 's'); end
end
