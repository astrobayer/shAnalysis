function info = webFetch(url, dest, timeoutSec, proxy, varargin)
%WEBFETCH Download URL to DEST, through a per-call proxy when one is given.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   No proxy: httpFetch (further name-value pairs forwarded). A proxy:
%   matlab.net.http with an explicit ProxyURI, one attempt.
%   info.filename: the name the server gives the file, "" if none
%   (v9.3.0).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v2.7.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
if strlength(proxy) == 0
    % Retry-After-aware path (v3.8.9): matlab.net.http exposes the
    % response headers websave discards, so 429/5xx bursts (the GravIS
    % portal case, guide V7/V8) back off politely instead of failing.
    info = httpFetch(url, dest, varargin{:}, Timeout = timeoutSec);
    return
end
httpOpts = matlab.net.http.HTTPOptions( ...
    'UseProxy', true, ...
    'ProxyURI', matlab.net.URI(proxy), ...
    'ConnectTimeout', timeoutSec, ...
    'ResponseTimeout', timeoutSec);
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
