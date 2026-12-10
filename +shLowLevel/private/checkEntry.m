function e = checkEntry(set, name, path, status, note, remoteBytes, remoteDate)
%CHECKENTRY One file of downloadData(..., Check = true): what the pool holds against what the server offers.
%
%   Package-private: called by fetchVerifySwap and the lanes of
%   shLowLevel.downloadData in check mode, which documents the report.
%
%   E = checkEntry(SET, NAME, PATH, STATUS, NOTE) is one row of the report:
%   SET the folder or series the file belongs to, NAME its file name,
%   PATH where the pool holds it (or would), STATUS one of "present",
%   "missing", "stale", "extra", "notOffered", "unchecked", and NOTE a
%   reason ("" when none). The local size and time are read from PATH.
%   E = checkEntry(..., REMOTEBYTES, REMOTEDATE) adds the server's size
%   [bytes] and time (UTC); NaN and NaT when not known.
%
%   Outputs
%     e  (1,1) struct  set, name, path, status, note, localBytes,
%        localDate (UTC; NaT when not held), remoteBytes, remoteDate
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-10 (v12.3.0).
arguments
    set (1,1) string
    name (1,1) string
    path (1,1) string
    status (1,1) string {mustBeMember(status, ["present", "missing", ...
        "stale", "extra", "notOffered", "unchecked"])}
    note (1,1) string = ""
    remoteBytes (1,1) double = NaN
    remoteDate (1,1) datetime = NaT('TimeZone', 'UTC')
end
localBytes = NaN;
localDate = NaT('TimeZone', 'UTC');
if strlength(path) > 0 && isfile(path)
    d = dir(char(path));
    localBytes = d.bytes;
    localDate = datetime(d.datenum, 'ConvertFrom', 'datenum', ...
        'TimeZone', 'local');
    localDate.TimeZone = 'UTC';
end
if isempty(remoteDate.TimeZone), remoteDate.TimeZone = 'UTC'; end
e = struct('set', set, 'name', name, 'path', path, 'status', status, ...
    'note', note, 'localBytes', localBytes, 'localDate', localDate, ...
    'remoteBytes', remoteBytes, 'remoteDate', remoteDate);
end
