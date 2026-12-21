function info = httpFetch(url, dest, opts)
%HTTPFETCH Download a URL to a file with Retry-After-aware retries.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   Retries 429/500/502/503/504 and network errors with exponential backoff
%   (httpRetryDelay); a server Retry-After wins. Falls back to websave once
%   when no HTTP status ever arrived. info: status, tries, waited, bytes.
%   Stream = true writes the body to DEST as it arrives
%   (matlab.net.http.io.FileConsumer): no copy in memory, and no content
%   conversion, so a JSON body stays the server's bytes (v9.2.0, for the
%   GravIS lane's grids of up to 0.9 GB). Default false, the path every
%   other lane has taken since v3.8.9.
%   info.filename is the name the server gives the file
%   (Content-Disposition), "" when it gives none - a download keeps the
%   upstream name (docs/DATA_POOL.md section 2; v9.3.0).
%   Head = true sends HEAD instead of GET and writes nothing: info.bytes
%   is the Content-Length (NaN without one) and info.modified the
%   Last-Modified time (UTC; NaT without one) - what the server holds,
%   for downloadData(..., Check = true) (v12.3.0). The websave fallback
%   is not taken for a HEAD.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.8.9).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0); Head 2026-12-10 (v12.3.0).
arguments
    url (1,1) string
    dest (1,1) string
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive} = 4
    opts.BaseDelay (1,1) double {mustBePositive} = 2
    opts.MaxDelay (1,1) double {mustBePositive} = 60
    opts.Timeout (1,1) double {mustBePositive} = 60
    opts.WebsaveFallback (1,1) logical = true
    opts.Quiet (1,1) logical = true
    opts.Stream (1,1) logical = false
    opts.Head (1,1) logical = false
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
if opts.Head, opts.WebsaveFallback = false; end
import matlab.net.http.RequestMessage
import matlab.net.http.HTTPOptions
waited = 0; lastStatus = NaN; lastErr = "";
for attempt = 1:opts.MaxTries
    try
        req = RequestMessage(ternStr(opts.Head, 'HEAD', 'GET'));
        ho = HTTPOptions(ConnectTimeout = opts.Timeout, ...
            ResponseTimeout = opts.Timeout);
        if opts.Head
            resp = req.send(matlab.net.URI(url), ho);
        elseif opts.Stream
            resp = req.send(matlab.net.URI(url), ho, ...
                matlab.net.http.io.FileConsumer(char(dest)));
        else
            resp = req.send(matlab.net.URI(url), ho);
        end
        code = double(resp.StatusCode);
        lastStatus = code;
        if code ~= 200 && opts.Stream && isfile(dest)
            delete(dest);                 % an error page is not the file
        end
        if code == 200 && opts.Head
            info = struct('status', code, 'tries', attempt, ...
                'waited', waited, 'bytes', getLength(resp), ...
                'filename', getFilename(resp), 'modified', getModified(resp));
            return
        elseif code == 200
            if ~opts.Stream
                body = resp.Body.Data;
                if ischar(body) || isstring(body)
                    fid = fopen(dest, 'w'); fwrite(fid, char(body)); fclose(fid);
                else
                    fid = fopen(dest, 'wb'); fwrite(fid, body, 'uint8'); fclose(fid);
                end
            end
            d = dir(dest);
            info = struct('status', code, 'tries', attempt, ...
                'waited', waited, 'bytes', d.bytes, ...
                'filename', getFilename(resp));
            return
        elseif any(code == [429 500 502 503 504])
            ra = getRetryAfter(resp);
            w = httpRetryDelay(attempt, ra, ...
                BaseDelay = opts.BaseDelay, MaxDelay = opts.MaxDelay);
            if attempt < opts.MaxTries
                if ~opts.Quiet
                    say('  httpFetch: HTTP %d, retry %d/%d in %.1f s\n', ...
                        code, attempt, opts.MaxTries, w);
                end
                pause(w); waited = waited + w;
            end
        else
            error('shLowLevel:downloadData:httpStatus', ...
                'HTTP %d for %s (not retryable).', code, url);
        end
    catch ME
        if ME.identifier == "shLowLevel:downloadData:httpStatus", rethrow(ME); end
        lastErr = string(ME.message);
        w = httpRetryDelay(attempt, NaN, ...
            BaseDelay = opts.BaseDelay, MaxDelay = opts.MaxDelay);
        if attempt < opts.MaxTries, pause(w); waited = waited + w; end
    end
end
if opts.WebsaveFallback && isnan(lastStatus)
    % transport-level failure only: no HTTP status ever arrived
    try
        websave(dest, url, weboptions('Timeout', opts.Timeout));
        d = dir(dest);
        info = struct('status', NaN, 'tries', opts.MaxTries + 1, ...
            'waited', waited, 'bytes', d.bytes, 'filename', "", ...
            'transport', "websave-fallback");
        return
    catch
        % fall through to the original loud error
    end
end
error('shLowLevel:downloadData:httpFailed', ...
    'giving up on %s after %d attempts (last status %g%s).', ...
    url, opts.MaxTries, lastStatus, ...
    ternStr(strlength(lastErr) > 0, "; " + lastErr, ""));
end

function ra = getRetryAfter(resp)
ra = NaN;
h = resp.getFields('Retry-After');
if ~isempty(h)
    v = string(h(1).Value);
    n = str2double(v);
    if isfinite(n)
        ra = n;
    else
        try
            ra = max(0, seconds(datetime(v, InputFormat = ...
                'eee, dd MMM yyyy HH:mm:ss zzz', TimeZone = 'UTC') ...
                - datetime('now', TimeZone = 'UTC')));
        catch
        end
    end
end
end

function n = getLength(resp)
% the Content-Length of a response, NaN without one
n = NaN;
try
    h = resp.getFields('Content-Length');
    if ~isempty(h), n = str2double(string(h(1).Value)); end
catch
    n = NaN;
end
end

function t = getModified(resp)
% the Last-Modified time of a response (UTC), NaT without one
t = NaT('TimeZone', 'UTC');
try
    h = resp.getFields('Last-Modified');
    if ~isempty(h)
        t = datetime(string(h(1).Value), InputFormat = ...
            'eee, dd MMM yyyy HH:mm:ss zzz', TimeZone = 'UTC', Locale = 'en_US');
    end
catch
    t = NaT('TimeZone', 'UTC');
end
end

function nm = getFilename(resp)
% the file name of a Content-Disposition header, "" without one
nm = "";
try
    h = resp.getFields('Content-Disposition');
    if isempty(h), return; end
    t = regexp(char(string(h(1).Value)), ...
        'filename\*?=(?:UTF-8'''')?"?([^";]+)"?', 'tokens', 'once');
    if ~isempty(t), nm = strip(string(t{1})); end
catch
    nm = "";
end
end

function s = ternStr(c, a, b)
if c, s = a; else, s = b; end
end
