function [files, info] = fetchTN(opts)
%FETCHTN TN-13/TN-14 technical notes from ISDC (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  fetched, updated, skipped (file names), failed ("name (message)"),
%   urls, dest. Every file is parse-verified before it replaces one.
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
    opts.BaseURL (1,1) string = ""
    opts.Proxy (1,1) string = ""
    opts.Timeout (1,1) double = 60
    opts.Quiet (1,1) logical = false
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive}
    opts.BaseDelay (1,1) double {mustBePositive}
end
hopt = retryOptions(opts);
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(shLowLevel.dataFolder(), 'TN'));
end
if ~isfolder(dest), mkdir(dest); end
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
for k = 1:numel(names)
    fp = fullfile(dest, names(k));
    url = base + "/" + names(k);
    urls(end+1) = url; %#ok<AGROW>
    present = isfile(fp);
    if present && ~opts.Update
        % skip path: keep and re-verify the existing file
        try
            parsers{k}(fp);
            files(end+1) = string(fp); skipped(end+1) = names(k); %#ok<AGROW>
        catch err
            failed(end+1) = names(k) + " (parse: " + err.message + ")"; %#ok<AGROW>
        end
        continue
    end
    % new download or refresh: fetch to a temp name, verify BEFORE swap
    if ~opts.Quiet
        if present
            fprintf('  updating %s ...\n', names(k));
        else
            fprintf('  fetching %s ...\n', names(k));
        end
    end
    tmpf = fp + ".part";
    ok = false;
    try
        if mirror
            src = fullfile(base, names(k));
            if ~isfile(src)
                error('shLowLevel:downloadData:mirrorMissing', ...
                    'not in mirror: %s', names(k));
            end
            copyfile(src, tmpf);
        else
            webFetch(url, tmpf, hopt{:}, ...
                Timeout = opts.Timeout, Proxy = opts.Proxy);
        end
        parsers{k}(tmpf);                   % verify the FRESH copy
        ok = true;
    catch err
        if isfile(tmpf), delete(tmpf); end
        failed(end+1) = names(k) + " (" + string(err.identifier) + ": " ...
            + err.message + ")"; %#ok<AGROW>
    end
    if ok
        shLowLevel.safeMove(tmpf, fp);
        files(end+1) = string(fp); %#ok<AGROW>
        if present
            updated(end+1) = names(k); %#ok<AGROW>
        else
            fetched(end+1) = names(k); %#ok<AGROW>
        end
    elseif present
        % failed refresh: the existing file stays authoritative
        try
            parsers{k}(fp);
            files(end+1) = string(fp); skipped(end+1) = names(k); %#ok<AGROW>
        catch err
            failed(end+1) = names(k) + " (parse: " + err.message + ")"; %#ok<AGROW>
        end
    end
end
if ~opts.Quiet && ~isempty(failed)
    warning('shLowLevel:downloadData:tnFailed', '%d file(s) failed:\n  %s', ...
        numel(failed), strjoin(failed, newline + "  "));
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'urls', urls, 'dest', dest);
end

function c = retryOptions(opts)
%RETRYOPTIONS The retry options the caller gave, as name-value pairs for
%   httpFetch; an option not given is not forwarded, so
%   httpFetch's own default is the only one.
c = {};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm)
        c = [c, {char(nm), opts.(nm)}]; %#ok<AGROW>
    end
end
end
