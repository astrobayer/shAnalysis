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
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.0.0; the file names server-verified that day).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-12-01 (v9.2.0); the check is readLoveNumbers', where
%   v8.0.0 moved the GROOPS parser.
arguments
    names (1,:) string
    opts.Dest (1,1) string = ""
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 60
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
end
hopt = {};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm), hopt = [hopt, {char(nm), opts.(nm)}]; end %#ok<AGROW>
end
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
    dest = string(fullfile(shLowLevel.dataFolder(), 'loveNumbers'));
end
if ~isfolder(dest), mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://ftp.tugraz.at/pub/ITSG/groops/data/loading";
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
        shLowLevel.readLoveNumbers(tmpf, Format = "groops");   % verify BEFORE swap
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
    if ~opts.Quiet, fprintf('  fetched %s\n', nm); end
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'dest', dest, 'source', base);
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
