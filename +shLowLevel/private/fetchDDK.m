function [files, info] = fetchDDK(which, opts)
%FETCHDDK DDK1-DDK8 filter files from strawpants/GRACE-filter (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  fetched, updated, skipped (paths), failed ("name (identifier):
%   message"), names, url, dest. BaseURL may be a local mirror folder
%   (offline use and tests).
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4.1).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    which (1,:) double {mustBeInteger, mustBeInRange(which, 1, 8)}
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.Timeout (1,1) double = 120
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.BaseURL (1,1) string = ""
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
hopt = retryOptions(opts);
names = shLowLevel.ddkNames();
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'DDK'));
end
if ~isfolder(dest) && ~opts.Check, mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://raw.githubusercontent.com/strawpants/GRACE-filter/master/data/DDK";
end
mirror = isfolder(base);                    % local mirror folder mode
files = strings(1, 0); fetched = files; skipped = files; updated = files;
failed = files;
checks = {};
for k = unique(which(:)')
    fn = names(k);
    fp = string(fullfile(dest, fn));
    src = ternary(mirror, string(fullfile(base, fn)), base + "/" + fn);
    r = fetchVerifySwap(src, fp, fn, @(f) shLowLevel.readDDK(f), mirror, hopt, opts);
    if r.status == "check"            % v12.3.0: nothing downloaded
        r.check.set = "DDK"; checks{end+1} = r.check; %#ok<AGROW>
        continue
    end
    if r.refreshFailed
        warning('shLowLevel:downloadData:updateFailed', '%s', r.warning);
    elseif r.mirrorMissing
        warning('shLowLevel:downloadData:mirrorMissing', '%s', r.warning);
    end
    switch r.status
        case "fetched", fetched(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
        case "updated", updated(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
        case {"skipped", "kept"}, skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
        otherwise, failed(end+1) = r.entry; %#ok<AGROW>
    end
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'names', names(unique(which(:)')), 'url', base, 'dest', dest, ...
    'check', {[checks{:}]});
end
