function p = normPath(f)
%NORMPATH One spelling of a folder for comparisons.
%
%   Package-private: forward slashes, no trailing one, and case-folded
%   where the file system ignores case. Shared by shLowLevel.dataFolder
%   and insideToolbox; moved out of dataFolder unchanged in v8.1.0.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-08 (v6.0.0); shared 2026-11-30 (v8.1.0).
p = strip(replace(string(f), "\", "/"), "right", "/");
if ispc, p = lower(p); end
end
