function [files, info] = fetchMascon(names, opts)
%FETCHMASCON CSR GRACE/GRACE-FO RL06.3 mascon netCDF files (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   NAMES are file names of CSR's RL0603_mascons folder; default the grid
%   with every correction applied,
%   CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc, the file
%   shLowLevel.readMascon was verified on. Each fresh copy must read as
%   netCDF (checkProductFile) before it is kept. BaseURL may be a local
%   mirror folder holding the files.
%
%   The folder and the file name come from CSR's RL06.3 mascon page and
%   the server's index, as found by a web search on 2026-12-01: CSR's
%   certificate chain (to "emSign Root CA - G1") could not be verified
%   from the session that wrote this lane, so neither was read directly.
%   A transfer refused for that reason reaches info.failed with MATLAB's
%   own identifier.
%
%   info  fetched, updated, skipped (paths), failed ("name (identifier):
%   message"), dest, source.
%
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-01 (v9.2.0).
arguments
    names (1,:) string
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 600
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
bad = names(~endsWith(names, ".nc") | contains(names, ["/", "\"]));
if ~isempty(bad)
    error('shLowLevel:downloadData:badMasconName', ...
        ['"%s" is not a file name of the CSR mascon folder: give names ' ...
         'ending in .nc, without a path.'], bad(1));
end
hopt = [{'Stream', true}, retryOptions(opts)];
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'mascon'));
end
if ~isfolder(dest) && ~opts.Check, mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://download.csr.utexas.edu/outgoing/grace/RL0603_mascons";
end
mirror = isfolder(base);
files = strings(1, 0); fetched = files; updated = files; skipped = files;
failed = files;
checks = {};
for nm = unique(names, 'stable')
    fp = string(fullfile(dest, nm));
    src = ternary(mirror, string(fullfile(base, nm)), base + "/" + nm);
    r = fetchVerifySwap(src, fp, nm, @(f) checkProductFile(f, nm), mirror, hopt, opts);
    if r.status == "check"            % v12.3.0: nothing downloaded
        r.check.set = "mascon"; checks{end+1} = r.check; %#ok<AGROW>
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
    'failed', failed, 'dest', dest, 'source', base, ...
    'check', {[checks{:}]});
end
