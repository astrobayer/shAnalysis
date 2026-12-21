function [files, info] = fetchLoveNumbers(names, opts)
%FETCHLOVENUMBERS Load/deformation Love number files of the GROOPS set (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   NAMES are file names of the GROOPS loading folder at TU Graz, or "all".
%   Every fresh copy is read by shLowLevel.readLoveNumbers(Format =
%   "groops") before it replaces anything: one column (k') for the
%   loadLoveNumbers_* files, two (h', l') for the deformationLoveNumbers_*
%   ones. BaseURL may be a local mirror folder holding the files.
%
%   info  fetched, updated, skipped (paths), failed ("name (identifier):
%   message"), dest, source.
%
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.0.0; the file names server-verified that day).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-12-01 (v9.2.0); the check is readLoveNumbers', where
%   v8.0.0 moved the GROOPS parser.
arguments
    names (1,:) string
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 60
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
hopt = retryOptions(opts);
known = loveNumberFiles();
if isscalar(names) && names == "all"
    names = known;
end
bad = setdiff(names, known);
if ~isempty(bad)
    error('shLowLevel:downloadData:unknownLoveFile', ...
        'Unknown Love number file "%s"; known: %s.', bad(1), strjoin(known, ', '));
end
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'loveNumbers'));
end
if ~isfolder(dest) && ~opts.Check, mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://ftp.tugraz.at/pub/ITSG/groops/data/loading";
end
mirror = isfolder(base);
files = strings(1, 0); fetched = files; updated = files; skipped = files;
failed = files;
checks = {};
for nm = unique(names, 'stable')
    fp = string(fullfile(dest, nm));
    src = ternary(mirror, string(fullfile(base, nm)), base + "/" + nm);
    verify = @(f) shLowLevel.readLoveNumbers(f, Format = "groops");
    r = fetchVerifySwap(src, fp, nm, verify, mirror, hopt, opts);
    if r.status == "check"            % v12.3.0: nothing downloaded
        r.check.set = "loveNumbers"; checks{end+1} = r.check; %#ok<AGROW>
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

function k = loveNumberFiles()
k = ["loadLoveNumbers_Gegout97.txt", "loadLoveNumbers_ak135.txt", ...
    "loadLoveNumbers_CF_ak135.txt", "loadLoveNumbers_CM_ak135.txt", ...
    "deformationLoveNumbers_CE_Gegout97.txt", ...
    "deformationLoveNumbers_CE_ak135.txt", ...
    "deformationLoveNumbers_CF_ak135.txt", ...
    "deformationLoveNumbers_CM_Gegout97.txt", ...
    "deformationLoveNumbers_CM_ak135.txt"];
end
