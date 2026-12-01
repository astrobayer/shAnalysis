function [files, st] = fetchFileSet(urls, names, destFolder, opts)
%FETCHFILESET Download a set of files: skip present, pause, cap failures.
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   st  nListed, nDownloaded, nSkipped, nFailed, nRemaining, and the names
%   fetched, skipped, failed ("name (identifier)").
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.12.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    urls (:,1) string
    names (:,1) string
    destFolder (1,1) string
    opts.Update (1,1) logical = false
    opts.MaxFiles (1,1) double = Inf
    opts.BudgetSec (1,1) double {mustBePositive} = Inf
    opts.MaxFailures (1,1) double {mustBePositive} = 5
    opts.PauseSec (1,1) double {mustBeNonnegative} = 1.5
    opts.RetryAfterCap (1,1) double {mustBePositive} = 30
    opts.Downloader (1,1) string ...
        {mustBeMember(opts.Downloader, ["websave", "httpFetch"])} = "websave"
    opts.Quiet (1,1) logical = false
end
if ~isfolder(destFolder), mkdir(destFolder); end
t0 = tic;
files = strings(0, 1);
nD = 0; nS = 0; nF = 0; nRem = 0;
fetchedN = strings(1, 0); skippedN = fetchedN; failedN = fetchedN;
for k = 1:numel(urls)
    out = fullfile(char(destFolder), char(names(k)));
    if isfile(out) && ~opts.Update
        nS = nS + 1; files(end+1, 1) = string(out); %#ok<AGROW>
        skippedN(end+1) = names(k); %#ok<AGROW>
        continue
    end
    if nD >= opts.MaxFiles || toc(t0) > opts.BudgetSec
        nRem = nRem + numel(urls) - k + 1;
        break
    end
    try
        if isfile(urls(k))
            copyfile(char(urls(k)), out);     % local mirror (offline use, tests)
        elseif opts.Downloader == "websave"
            try
                websave(out, urls(k), weboptions('Timeout', 60));
            catch MEi
                if strcmp(MEi.identifier, ...
                        'MATLAB:webservices:HTTP429StatusCodeError')
                    pause(opts.RetryAfterCap);          % once, capped
                    websave(out, urls(k), weboptions('Timeout', 60));
                else
                    rethrow(MEi);
                end
            end
        else
            httpFetch(urls(k), out);
        end
        nD = nD + 1; files(end+1, 1) = string(out); %#ok<AGROW>
        fetchedN(end+1) = names(k); %#ok<AGROW>
        if ~opts.Quiet && mod(nD, 25) == 0
            fprintf('  %d files\n', nD);
        end
        if opts.PauseSec > 0, pause(opts.PauseSec); end
    catch ME
        nF = nF + 1;
        failedN(end+1) = names(k) + " (" + string(ME.identifier) + ")"; %#ok<AGROW>
        if ~opts.Quiet
            fprintf('  [fail] %s: %s\n', names(k), ME.identifier);
        end
        if nF >= opts.MaxFailures
            warning('shLowLevel:downloadData:tooManyFailures', ...
                'stopping after %d failures (last: %s); %d files not attempted.', ...
                nF, ME.identifier, numel(urls) - k);
            nRem = nRem + numel(urls) - k;
            break
        end
    end
end
st = struct('nListed', numel(urls), 'nDownloaded', nD, 'nSkipped', nS, ...
    'nFailed', nF, 'nRemaining', nRem, 'fetched', fetchedN, ...
    'skipped', skippedN, 'failed', failedN);
end
