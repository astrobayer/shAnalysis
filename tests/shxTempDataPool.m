function [df, cleanup] = shxTempDataPool()
%SHXTEMPDATAPOOL A temporary data pool for one test: DATAPOOL points at it.
%
%   [DF, CLEANUP] = shxTempDataPool() makes shLowLevel.dataFolder resolve
%   to DF = <tempname>/GravityField for as long as CLEANUP lives: it sets
%   DATAPOOL to the temporary pool and clears the shared preference
%   astrobayer/dataPool. CLEANUP restores both as found and removes the
%   temporary pool (v9.0.0: nothing else is read, so nothing else is
%   cleared). DF is not created (dataFolder creates it on
%   demand, mkdir of a subfolder creates it too).
%   Since v7.0.0 the pool wins over the old preference, so the tests that
%   pointed the data folder somewhere with shLowLevel.dataFolder(PATH)
%   use this instead; it writes nothing into the user's own pool.
%
%   Outputs
%     df       (1,:) char       the data folder, <pool>/GravityField
%     cleanup  onCleanup        restores the variables and preferences
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-28 (v7.0.0).
pool = tempname;
df = fullfile(pool, 'GravityField');
e1 = getenv('DATAPOOL');
[h1, v1] = takePref('astrobayer', 'dataPool');
setenv('DATAPOOL', pool);
cleanup = onCleanup(@() restore(pool, e1, h1, v1));
end

function [had, val] = takePref(g, n)
had = ispref(g, n); val = [];
if had
    val = getpref(g, n);
    rmpref(g, n);
end
end

function restore(pool, e1, h1, v1)
setenv('DATAPOOL', e1);
putPref('astrobayer', 'dataPool', h1, v1);
if isfolder(pool), rmdir(pool, 's'); end
end

function putPref(g, n, had, val)
if had
    setpref(g, n, val);
elseif ispref(g, n)
    rmpref(g, n);
end
end
