function tf = insideToolbox(f)
%INSIDETOOLBOX True when folder F is the toolbox folder or lies below it.
%
%   Package-private: the one test of the rule that nothing downloaded is
%   written into the toolbox folder (docs/DATA_POOL.md section 6), shared
%   by shLowLevel.dataFolder and shLowLevel.downloadData. Moved out of
%   dataFolder unchanged in v8.1.0.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-08 (v6.0.0); shared 2026-11-30 (v8.1.0).
rootDir = fileparts(fileparts(fileparts(mfilename('fullpath'))));  % .../+shLowLevel/private -> root
r = normPath(rootDir);
p = normPath(f);
tf = p == r || startsWith(p, r + "/");
end
