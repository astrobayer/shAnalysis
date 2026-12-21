function info = webFetch(url, dest, opts)
%WEBFETCH Download URL to DEST, through a per-call proxy when one is given.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   Options (each forwarded to httpFetch only when given, so httpFetch's
%   defaults are the only ones)
%     Timeout    (1,1) double [s]  connect and response timeout
%     Proxy      ("")  string      proxy URI; "" means none
%     MaxTries   (1,1) double      attempts, httpFetch's MaxTries
%     BaseDelay  (1,1) double [s]  first backoff, httpFetch's BaseDelay
%     Stream     (1,1) logical     httpFetch's Stream
%     Head       (false) logical   send HEAD, write nothing; info.bytes
%                is the Content-Length, info.modified the Last-Modified
%                time (v12.3.0, for downloadData's Check)
%
%   No proxy: httpFetch with the options above. A proxy: matlab.net.http
%   with an explicit ProxyURI and one attempt; there only Timeout and
%   Head are used, MaxTries, BaseDelay and Stream are not.
%   info.filename: the name the server gives the file, "" if none
%   (v9.3.0).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v2.7.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0); Head 2026-12-10 (v12.3.0).
arguments
    url
    dest
    opts.Timeout (1,1) double
    opts.Proxy (1,1) string = ""
    opts.MaxTries
    opts.BaseDelay
    opts.Stream
    opts.Head (1,1) logical = false
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
if strlength(opts.Proxy) == 0
    % Retry-After-aware path (v3.8.9): matlab.net.http exposes the
    % response headers websave discards, so 429/5xx bursts (the GravIS
    % portal case, guide V7/V8) back off politely instead of failing.
    fwd = namedargs2cell(rmfield(opts, ["Timeout", "Proxy"]));
    info = httpFetch(url, dest, fwd{:}, Timeout = opts.Timeout);
    return
end
httpOpts = matlab.net.http.HTTPOptions( ...
    'UseProxy', true, ...
    'ProxyURI', matlab.net.URI(opts.Proxy), ...
    'ConnectTimeout', opts.Timeout, ...
    'ResponseTimeout', opts.Timeout);
if opts.Head
    % v12.3.0: what the server holds, nothing written
    resp = matlab.net.http.RequestMessage('HEAD').send( ...
        matlab.net.URI(url), httpOpts);
    if resp.StatusCode ~= matlab.net.http.StatusCode.OK
        error('shLowLevel:downloadData:proxyHttpError', 'HTTP %s for %s', ...
            char(resp.StatusCode), url);
    end
    n = NaN; t = NaT('TimeZone', 'UTC');
    h = resp.getFields('Content-Length');
    if ~isempty(h), n = str2double(string(h(1).Value)); end
    h = resp.getFields('Last-Modified');
    if ~isempty(h)
        try
            t = datetime(string(h(1).Value), InputFormat = ...
                'eee, dd MMM yyyy HH:mm:ss zzz', TimeZone = 'UTC', Locale = 'en_US');
        catch
        end
    end
    info = struct('status', 200, 'tries', 1, 'waited', 0, 'bytes', n, ...
        'filename', "", 'modified', t);
    return
end
req = matlab.net.http.RequestMessage('GET');
consumer = matlab.net.http.io.FileConsumer(char(dest));
resp = req.send(matlab.net.URI(url), httpOpts, consumer);
if resp.StatusCode ~= matlab.net.http.StatusCode.OK
    if isfile(dest), delete(dest); end
    error('shLowLevel:downloadData:proxyHttpError', 'HTTP %s for %s', ...
        char(resp.StatusCode), url);
end
info = struct('status', 200, 'tries', 1, 'waited', 0, 'bytes', NaN, ...
    'filename', "");
h = resp.getFields('Content-Disposition');
if ~isempty(h)
    t = regexp(char(string(h(1).Value)), ...
        'filename\*?=(?:UTF-8'''')?"?([^";]+)"?', 'tokens', 'once');
    if ~isempty(t), info.filename = strip(string(t{1})); end
end
end
