function [files, info] = fetchDDK(which, opts)
%FETCHDDK DDK1-DDK8 filter files from strawpants/GRACE-filter (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  fetched, updated, skipped (paths), names, url, dest. BaseURL may
%   be a local mirror folder (offline use and tests).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4.1).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    which (1,:) double {mustBeInteger, mustBeInRange(which, 1, 8)}
    opts.Dest (1,1) string = ""
    opts.Timeout (1,1) double = 120
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.BaseURL (1,1) string = ""
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
end
hopt = {};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm), hopt = [hopt, {char(nm), opts.(nm)}]; end %#ok<AGROW>
end
names = shLowLevel.ddkNames();
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(shLowLevel.dataFolder(), 'DDK'));
end
if ~isfolder(dest), mkdir(dest); end
base = opts.BaseURL;
if strlength(base) == 0
    base = "https://raw.githubusercontent.com/strawpants/GRACE-filter/master/data/DDK";
end
mirror = isfolder(base);                    % local mirror folder mode
files = strings(1, 0); fetched = files; skipped = files; updated = files;
failed = files;
for k = unique(which(:)')
    fn = names(k);
    fp = fullfile(dest, fn);
    present = isfile(fp);
    if present && ~opts.Update
        skipped(end+1) = string(fp); files(end+1) = string(fp); %#ok<AGROW>
        continue
    end
    if ~opts.Quiet
        fprintf('  %s DDK%d (%s, ~10 MB)...\n', ...
            ternary(present, 'updating', 'fetching'), k, fn);
    end
    tmpf = fp + ".part";
    try
        if mirror
            src = fullfile(base, fn);
            if ~isfile(src)
                error('shLowLevel:downloadData:mirrorMissing', ...
                    'not in mirror: %s', fn);
            end
            copyfile(src, tmpf);
        else
            webFetch(base + "/" + fn, tmpf, hopt{:}, ...
                Timeout = opts.Timeout, Proxy = opts.Proxy);
        end
        shLowLevel.readDDK(tmpf);                      % verify BEFORE swap
    catch err
        if isfile(tmpf), delete(tmpf); end
        if present
            % failed refresh: the existing file stays authoritative
            warning('shLowLevel:downloadData:updateFailed', 'DDK%d: %s', k, err.message);
            skipped(end+1) = string(fp); files(end+1) = string(fp); %#ok<AGROW>
            continue
        end
        failed(end+1) = fn + " (" + string(err.identifier) + ": " ...
            + err.message + ")"; %#ok<AGROW>
        continue
    end
    shLowLevel.safeMove(tmpf, fp);
    files(end+1) = string(fp); %#ok<AGROW>
    if present
        updated(end+1) = string(fp); %#ok<AGROW>
    else
        fetched(end+1) = string(fp); %#ok<AGROW>
    end
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'names', names(unique(which(:)')), 'url', base, 'dest', dest);
end

function s = ternary(tf, a, b)
if tf, s = a; else, s = b; end
end
