function [files, info] = fetchTN(opts)
%FETCHTN TN-13/TN-14 technical notes from ISDC (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  fetched, updated, skipped (file names; downloadData prefixes
%   Dest), failed ("name (identifier): message"), urls, dest. Every fresh
%   copy is parsed (readTN13, readTN14) before it replaces one. When
%   anything failed and Quiet is false, shLowLevel:downloadData:tnFailed
%   lists the failures once more.
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-08 (v2.5.1).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    opts.Providers (1,:) string ...
        {mustBeMember(opts.Providers, ["GFZ", "CSR", "JPL"])} = ...
        ["GFZ", "CSR", "JPL"]
    opts.TN14 (1,1) logical = true
    opts.Release (1,1) string = "RL06.3"
    opts.Update (1,1) logical = false
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.BaseURL (1,1) string = ""
    opts.Proxy (1,1) string = ""
    opts.Timeout (1,1) double = 60
    opts.Quiet (1,1) logical = false
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive}
    opts.BaseDelay (1,1) double {mustBePositive}
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
hopt = retryOptions(opts);
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'TN'));
end
if ~isfolder(dest) && ~opts.Check, mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://isdc-data.gfz.de/grace-fo/DOCUMENTS/TECHNICAL_NOTES";
end
mirror = isfolder(base);                    % local mirror folder mode

names = strings(1, 0); parsers = {};
for p = unique(opts.Providers)
    names(end+1) = sprintf("TN-13_GEOC_%s_%s.txt", p, opts.Release); %#ok<AGROW>
    parsers{end+1} = @shLowLevel.readTN13; %#ok<AGROW>
end
if opts.TN14
    names(end+1) = "TN-14_C30_C20_SLR_GSFC.txt";
    parsers{end+1} = @shLowLevel.readTN14;
end

files = strings(1, 0); fetched = files; updated = files;
skipped = files; failed = files; urls = strings(1, 0);
checks = {};
for k = 1:numel(names)
    fp = string(fullfile(dest, names(k)));
    url = base + "/" + names(k);
    urls(end+1) = url; %#ok<AGROW>
    src = ternary(mirror, string(fullfile(base, names(k))), url);
    r = fetchVerifySwap(src, fp, names(k), parsers{k}, mirror, hopt, opts);
    if r.status == "check"            % v12.3.0: nothing downloaded
        r.check.set = "TN"; checks{end+1} = r.check; %#ok<AGROW>
        continue
    end
    if r.refreshFailed
        warning('shLowLevel:downloadData:updateFailed', '%s', r.warning);
    elseif r.mirrorMissing
        warning('shLowLevel:downloadData:mirrorMissing', '%s', r.warning);
    end
    % the report books file names; downloadData prefixes Dest
    switch r.status
        case "fetched", fetched(end+1) = names(k); files(end+1) = fp; %#ok<AGROW>
        case "updated", updated(end+1) = names(k); files(end+1) = fp; %#ok<AGROW>
        case {"skipped", "kept"}, skipped(end+1) = names(k); files(end+1) = fp; %#ok<AGROW>
        otherwise, failed(end+1) = r.entry; %#ok<AGROW>
    end
end
if ~opts.Quiet && ~isempty(failed)
    warning('shLowLevel:downloadData:tnFailed', '%d file(s) failed:\n  %s', ...
        numel(failed), strjoin(failed, newline + "  "));
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'urls', urls, 'dest', dest, ...
    'check', {[checks{:}]});
end
