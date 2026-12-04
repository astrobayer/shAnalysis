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
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-01 (v9.2.0).
arguments
    names (1,:) string
    opts.Dest (1,1) string = ""
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 600
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
end
bad = names(~endsWith(names, ".nc") | contains(names, ["/", "\"]));
if ~isempty(bad)
    error('shLowLevel:downloadData:badMasconName', ...
        ['"%s" is not a file name of the CSR mascon folder: give names ' ...
         'ending in .nc, without a path.'], bad(1));
end
hopt = {'Stream', true};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm), hopt = [hopt, {char(nm), opts.(nm)}]; end %#ok<AGROW>
end
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(shLowLevel.dataFolder(), 'mascon'));
end
if ~isfolder(dest), mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://download.csr.utexas.edu/outgoing/grace/RL0603_mascons";
end
mirror = isfolder(base);
files = strings(1, 0); fetched = files; updated = files; skipped = files;
failed = files;
for nm = unique(names, 'stable')
    fp = string(fullfile(dest, nm));
    present = isfile(fp);
    if present && ~opts.Update
        skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
        continue
    end
    if ~opts.Quiet
        fprintf('  %s CSR mascons %s ...\n', ternary(present, 'updating', ...
            'fetching'), nm);
    end
    tmpf = fp + ".part";
    try
        if mirror
            src = fullfile(base, nm);
            if ~isfile(src)
                error('shLowLevel:downloadData:mirrorMissing', ...
                    'not in mirror: %s', nm);
            end
            copyfile(src, tmpf);
        else
            webFetch(base + "/" + nm, tmpf, hopt{:}, ...
                Timeout = opts.Timeout, Proxy = opts.Proxy);
        end
        checkProductFile(tmpf, nm);                      % verify BEFORE swap
    catch err
        if isfile(tmpf), delete(tmpf); end
        if present
            warning('shLowLevel:downloadData:updateFailed', '%s: %s', ...
                nm, err.message);
            skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
        else
            failed(end+1) = nm + " (" + string(err.identifier) + "): " ...
                + err.message; %#ok<AGROW>
        end
        continue
    end
    shLowLevel.safeMove(tmpf, fp);
    files(end+1) = fp; %#ok<AGROW>
    if present
        updated(end+1) = fp; %#ok<AGROW>
    else
        fetched(end+1) = fp; %#ok<AGROW>
    end
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'dest', dest, 'source', base);
end

function s = ternary(tf, a, b)
if tf, s = a; else, s = b; end
end
