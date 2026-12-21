function r = fetchVerifySwap(src, fp, name, verify, mirror, hopt, opts)
%FETCHVERIFYSWAP Fetch one file to "<FP>.part", verify it, swap it into place.
%
%   Package-private: called by fetchDDK, fetchGravIS, fetchITSG,
%   fetchLoveNumbers, fetchMascon and fetchTN, the lanes of
%   shLowLevel.downloadData; the one copy of their per-file step (C-019,
%   10.7.0).
%
%   R = fetchVerifySwap(SRC, FP, NAME, VERIFY, MIRROR, HOPT, OPTS) takes
%   one file of a lane, in the same way in every lane:
%     - a file FP on disk is skipped unless OPTS.Update; it is not read;
%     - otherwise "  fetching NAME ..." (or "  updating NAME ...") is
%       printed unless OPTS.Quiet, and SRC is copied (MIRROR true: SRC is
%       a file of a local mirror folder) or downloaded (webFetch with HOPT,
%       OPTS.Timeout and OPTS.Proxy) to FP + ".part";
%     - VERIFY(<.part>), the lane's own check, must return without error;
%       then safeMove swaps the fresh copy into place;
%     - on any failure the .part file is deleted. A file that was on disk
%       stays there and is verified again: kept when it passes, failed
%       when it does not (the entry then carries the re-check's error).
%   Nothing is raised here: R says what happened and the lane raises its
%   own warnings, so each identifier stays a literal in the file that
%   raises it.
%
%   Inputs
%     src     (1,1) string  the mirror file (MIRROR true) or the URL
%     fp      (1,1) string  the target path
%     name    (1,1) string  the file's name in progress lines and reports
%     verify  function_handle  VERIFY(F) errors when F is not the product
%     mirror  (1,1) logical  SRC is a local file
%     hopt    cell  the retry options for webFetch (retryOptions)
%     opts    struct  the lane's options: Update, Quiet, Timeout, Proxy
%
%   Outputs
%     r  (1,1) struct
%        status         "fetched" | "updated" | "skipped" (on disk, not
%                       re-read) | "kept" (a refresh failed, the file on
%                       disk passed the check again) | "failed"
%        entry          "NAME (<identifier>): <message>" when failed, else ""
%        refreshFailed  (1,1) logical  a fresh copy for a file on disk
%                       failed; the lane warns
%                       shLowLevel:downloadData:updateFailed
%        mirrorMissing  (1,1) logical  the mirror holds no SRC; unless
%                       refreshFailed, the lane warns
%                       shLowLevel:downloadData:mirrorMissing
%        warning        "NAME: <message>", the text of that one warning
%
%   Check mode (v12.3.0, OPTS.Check true): nothing is downloaded or
%   written. The server is asked what it holds (a HEAD request; a mirror
%   file is read with dir) and R.check is a checkEntry row of set "" for
%   the lane to fill in: "present", "missing" (not held, offered),
%   "stale" (held, but the server's size differs, or its time is later
%   than the copy's), "notOffered" (HTTP 404, or not in the mirror),
%   "extra" (held, but not offered) or
%   "unchecked" (the server could not be asked; the note says why).
%   R.status is "check".
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.7.0); check mode 2026-12-10 (v12.3.0).
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
fp = string(fp); name = string(name);
r = struct('status', "", 'entry', "", 'mirrorMissing', false, ...
    'refreshFailed', false, 'warning', "", 'check', []);
if isfield(opts, 'Check') && opts.Check
    r.status = "check";
    r.check = checkOne(src, fp, name, mirror, hopt, opts);
    return
end
present = isfile(fp);
if present && ~opts.Update
    r.status = "skipped";
    return
end
if ~opts.Quiet
    say('  %s %s ...\n', ternary(present, 'updating', 'fetching'), name);
end
tmpf = fp + ".part";
ok = false; failId = ""; failMsg = "";
if mirror && ~isfile(src)
    failId = "shLowLevel:downloadData:mirrorMissing";
    failMsg = "not in mirror: " + src;
    r.mirrorMissing = true;
else
    try
        if mirror
            copyfile(src, tmpf);
        else
            webFetch(src, tmpf, hopt{:}, Timeout = opts.Timeout, Proxy = opts.Proxy);
        end
        verify(tmpf);                               % verify BEFORE the swap
        ok = true;
    catch err
        failId = string(err.identifier); failMsg = string(err.message);
    end
end
if ok
    shLowLevel.safeMove(tmpf, fp);
    r.status = ternary(present, "updated", "fetched");
    return
end
if isfile(tmpf), delete(tmpf); end
r.warning = name + ": " + failMsg;
if ~present
    r.status = "failed";
    r.entry = name + " (" + failId + "): " + failMsg;
    return
end
% failed refresh: the file on disk stays, and is checked again
r.refreshFailed = true;
try
    verify(fp);
    r.status = "kept";
catch err
    r.status = "failed";
    r.entry = name + " (" + string(err.identifier) + "): " + string(err.message);
end
end

function e = checkOne(src, fp, name, mirror, hopt, opts)
%CHECKONE The check-mode row of one file: its size and time on the server
%   (HEAD, or dir of the mirror file) against the copy at FP.
held = isfile(fp);
nb = NaN; nd = NaT('TimeZone', 'UTC'); note = "";
offered = true; asked = true;
if mirror
    if isfile(src)
        d = dir(char(src));
        nb = d.bytes;
        nd = datetime(d.datenum, 'ConvertFrom', 'datenum', 'TimeZone', 'local');
        nd.TimeZone = 'UTC';
    else
        offered = false; note = "not in mirror: " + string(src);
    end
else
    try
        h = webFetch(src, "", hopt{:}, Timeout = opts.Timeout, ...
            Proxy = opts.Proxy, Head = true);
        nb = h.bytes; nd = h.modified;
    catch err
        if ~isempty(regexp(err.message, "HTTP (404|NotFound)", "once"))
            offered = false; note = "HTTP 404";
        else
            asked = false;
            note = string(err.identifier) + ": " + string(err.message);
        end
    end
end
if ~asked
    st = "unchecked";
elseif ~offered && held
    st = "extra";                     % held, the server no longer has it
elseif ~offered
    st = "notOffered";
elseif ~held
    st = "missing";
else
    st = "present";
    d = dir(char(fp));
    ld = datetime(d.datenum, 'ConvertFrom', 'datenum', 'TimeZone', 'local');
    ld.TimeZone = 'UTC';
    if isfinite(nb) && nb ~= d.bytes
        st = "stale"; note = sprintf("server %d bytes, pool %d", nb, d.bytes);
    elseif ~isnat(nd) && nd > ld
        st = "stale"; note = "server copy newer than the pool's";
    end
end
e = checkEntry("", name, fp, st, note, nb, nd);
end
