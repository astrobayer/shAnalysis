function tf = isAbsPath(p)
%ISABSPATH True where a path is absolute on this or the other platform.
%
%   Package-private: the one test of the rule that every function of
%   shAnalysis that reads data takes an ABSOLUTE path and nothing is
%   looked up relative to the current folder or to a data pool
%   (docs/DATA_POOL.md section 1; v13.0.0). Each reader raises its own
%   pathNotAbsolute identifier on a false answer.
%
%   TF = isAbsPath(P) is true for "/..." (POSIX), "X:\..." and "X:/..."
%   (a Windows drive with its separator) and "\\server\..." (UNC);
%   false for "", a bare name, "./x", "..\x", "~/x" and a drive-relative
%   "X:name". The file system is not touched: the path need not exist.
%
%   Inputs
%     p   (N x M) string | char   paths; a char row is one path
%   Outputs
%     tf  (N x M) logical         true where P(k) is absolute
%
%   Example
%     isAbsPath(["E:\DATAPOOL", "/data/pool", "pool", ""])   % 1 1 0 0
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5.2),
%   2026-12-11 14:40 UTC (v13.0.0).
p = string(p);
tf = startsWith(p, "/") | startsWith(p, "\\") | ...
    ~cellfun('isempty', regexp(cellstr(p), '^[A-Za-z]:[\\/]', 'once'));
tf = reshape(tf, size(p));
end
