function [f, ok] = resolveDataFile(p)
%RESOLVEDATAFILE The full path of a data FILE: absolute, or a bare name on the MATLAB path.
%
%   Package-private: the one rule for how a reader of shAnalysis is told
%   which file to read (docs/DATA_POOL.md section 1; v13.0.0, amended by
%   Matthias on 2026-12-11: "A filename on the Matlab path shall be fine").
%
%   [F, OK] = resolveDataFile(P) accepts
%     - an absolute path ("E:\...", "E:/...", "/...", "\\server\..."),
%       returned as given, whether or not the file exists (the reader
%       then says it is missing in its own words);
%     - a BARE file name (no folder part) that which() finds: on the
%       MATLAB path, the current folder included (MATLAB searches it
%       first). It is returned as the full path which() names, so the
%       reader works on that one file from then on.
%   Everything else is refused (OK false, F as given): a name with a
%   folder part ("sub/x.txt", "..\x.txt", "./x.txt"), a drive-relative
%   name ("C:x.txt"), "~/...", "", and a bare name which() does not
%   find. The caller raises its own pathNotAbsolute. FOLDERS are not
%   covered: a folder is always given by its absolute path (isAbsPath).
%
%   Inputs
%     p   (1,1) string | (1,:) char   the name the caller was given
%   Outputs
%     f   same type as P              the full path, or P when refused
%     ok  (1,1) logical               true when F names one file
%
%   Example
%     [f, ok] = resolveDataFile("TN-14_C30_C20_SLR_GSFC.txt")  % on the path
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-11 (v13.0.0).
f = p; ok = false;
s = string(p);
if ~isscalar(s) || ismissing(s) || strlength(s) == 0
    return
end
if isAbsPath(s)
    ok = true;
    return
end
bare = ~contains(s, ["/", "\", ":", "~"]) && ~any(s == [".", ".."]) ...
    && ~contains(s, ["*", "?"]);
if ~bare
    return
end
w = which(char(s));
if isempty(w) || ~isfile(w)
    return
end
ok = true;
f = string(w);
if ischar(p), f = char(f); end
end
