function [files, info] = fetchGAX(dest, opts)
%FETCHGAX AOD1B GAA/GAB/GAC/GAD monthly means from ICGEM (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  products (one struct per product: product, nListed, nDownloaded,
%   nSkipped, nFailed, nRemaining, fetched, skipped, failed), series.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.10.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    dest (1,1) string = ""
    opts.Products (1,:) string = ["GAD", "GAA"]
    opts.Series (1,:) string = ["01_GRACE/GFZ/GFZ Release 06", ...
        "01_GRACE/GFZ/GFZ Release 06.3 (GFO)"]
    opts.Update (1,1) logical = false
    opts.MaxFiles (1,1) double = Inf
    opts.Downloader (1,1) string ...
        {mustBeMember(opts.Downloader, ["websave", "httpFetch"])} = "websave"
    opts.BudgetSec (1,1) double {mustBePositive} = Inf
    opts.MaxFailures (1,1) double {mustBePositive} = 5
    opts.PauseSec (1,1) double {mustBeNonnegative} = 1.5
    opts.RetryAfterCap (1,1) double {mustBePositive} = 30
    opts.Quiet (1,1) logical = false
    opts.FileList table = table()
end
if strlength(dest) == 0
    dest = string(fullfile(shLowLevel.dataFolder(), 'series', 'GAX'));
end
bad = setdiff(upper(opts.Products), ["GAA","GAB","GAC","GAD"]);
if ~isempty(bad)
    error('shLowLevel:downloadData:badProduct', ...
        'unknown product(s): %s (use GAA/GAB/GAC/GAD).', strjoin(bad, ', '));
end
prods = upper(opts.Products);
files = strings(0, 1);
pinfo = struct('product', {}, 'nListed', {}, 'nDownloaded', {}, ...
    'nSkipped', {}, 'nFailed', {}, 'nRemaining', {}, 'fetched', {}, ...
    'skipped', {}, 'failed', {});
% one listing per series page, reused for every product
L = cell(1, numel(opts.Series));
if isempty(opts.FileList)
    for si = 1:numel(opts.Series)
        L{si} = listICGEM(Type = "temporal", Series = opts.Series(si));
    end
else
    L = {opts.FileList};                     % a given file list (name, url)
end
for pi = 1:numel(prods)
    p = prods(pi);
    sub = fullfile(char(dest), char(p));
    if ~isfolder(sub), mkdir(sub); end
    Uall = strings(0,1); Nall = strings(0,1);
    for si = 1:numel(L)
        T = L{si};
        keep = contains(T.url, "GAX_products/" + p + "/");
        Uall = [Uall; T.url(keep)]; Nall = [Nall; T.name(keep)]; %#ok<AGROW>
    end
    nL = numel(Uall);
    [fs, st] = fetchFileSet(Uall, Nall, string(sub), ...
        Update = opts.Update, MaxFiles = opts.MaxFiles, ...
        BudgetSec = opts.BudgetSec, MaxFailures = opts.MaxFailures, ...
        PauseSec = opts.PauseSec, RetryAfterCap = opts.RetryAfterCap, ...
        Downloader = opts.Downloader, Quiet = opts.Quiet);
    files = [files; fs];
    nD = st.nDownloaded; nS = st.nSkipped; nF = st.nFailed; nRem = st.nRemaining;
    if nL == 0
        error('shLowLevel:downloadData:noGAXFiles', ...
            '%s: zero files listed on every series page.', p);
    end
    pinfo(end+1) = struct('product', p, 'nListed', nL, 'nDownloaded', nD, ...
        'nSkipped', nS, 'nFailed', nF, 'nRemaining', nRem, ...
        'fetched', string(sub) + filesep + st.fetched, ...
        'skipped', string(sub) + filesep + st.skipped, ...
        'failed', st.failed); %#ok<AGROW>
    if ~opts.Quiet
        fprintf('%s: %d listed, %d downloaded, %d present, %d failed\n', ...
            p, nL, nD, nS, nF);
    end
end
info = struct('products', pinfo, 'series', opts.Series);
end
