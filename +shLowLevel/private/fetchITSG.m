function [files, info] = fetchITSG(months, opts)
%FETCHITSG ITSG monthly or daily solutions from TU Graz (downloadData's lane).
%
%   Package-private: called by shLowLevel.downloadData("itsg", ...), which
%   documents the behaviour, the options and the error identifiers.
%   Restored from shLowLevel.fetchITSG of v7.0.0 (deleted in v8.0.0); the
%   Catalog selection and the pre-v3.16 layout warning were not restored.
%
%   months  numeric years, "YYYY-MM" strings, or "all" (monthly only)
%   files   (1,:) string  present files (new + updated + kept)
%   info    (1,1) struct  fetched, updated, skipped (paths), missing
%           (months or days not obtained: not offered, or failed to
%           download or parse; ITSG books them here, not as failures,
%           because a gap in the series is expected), dest (Dest, or
%           without it the root series/itsg below which the files lie in
%           the server's folders, v12.0.0), base
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4); restored as a private lane by Claude (Opus 5.5),
%   2026-11-30 (v9.1.0); the server's folder layout 2026-12-09 (v12.0.0).
arguments
    months = ""
    opts.Dest (1,1) string = ""
    opts.Nmax (1,1) double = NaN
    opts.Sampling (1,1) string = "monthly"
    opts.Timeout (1,1) double = 60
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.Release (1,1) string = ""
    opts.BaseURL (1,1) string = "https://ftp.tugraz.at/pub/ITSG/GRACE"
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
end
daily = opts.Sampling == "daily";
if isnan(opts.Nmax)
    if daily, opts.Nmax = 40; else, opts.Nmax = 96; end
end
if daily
    assert(opts.Nmax == 40, 'shLowLevel:downloadData:badNmax', ...
        'Daily Kalman solutions are released at n40 only.');
else
    assert(any(opts.Nmax == [60, 96, 120]), 'shLowLevel:downloadData:badNmax', ...
        'Monthly solutions: Nmax must be 60, 96, or 120.');
end
% array-safe emptiness check: months can be a 1 x K string array
if (isstring(months) || ischar(months)) && all(strlength(string(months)) == 0)
    error('shLowLevel:downloadData:noSelection', ...
        'Give months, years or "all" for the ITSG product.');
end
hopt = retryOptions(opts);
base = opts.BaseURL;
localBase = isfolder(base);
mm = resolveMonths(months, opts, daily, base, localBase);
% v12.0.0: without Dest every file lands below series/itsg in the
% server's own folders (<release>/monthly/monthly_n<N>/,
% <release>/daily_kalman/daily_n40/<yyyy>/), so the pool folder is itself
% a mirror of ftp.tugraz.at/pub/ITSG/GRACE; a given Dest stays flat
dest = opts.Dest;
serverLayout = strlength(dest) == 0;
if serverLayout
    dest = string(fullfile(shLowLevel.dataFolder(), 'series', 'itsg'));
end
if ~isfolder(dest), mkdir(dest); end

files = strings(1, 0); fetched = files; skipped = files; missing = files;
updated = files;
if daily && ~opts.Quiet
    nd = 0;
    for m = mm
        nd = nd + eomday(str2double(extractBefore(m, 5)), ...
            str2double(extractAfter(m, 5)));
    end
    fprintf('  daily product: up to %d files (~%.0f MB)\n', nd, nd*0.083);
end
for m = mm
    y = str2double(extractBefore(m, 5));
    mo = str2double(extractAfter(m, 5));
    frac = y + (mo - 0.5) / 12;
    if strlength(opts.Release) > 0
        rel = opts.Release;                      % explicit: no mixing
    elseif frac < 2017.5
        rel = "ITSG-Grace2018";
    else
        rel = "ITSG-Grace_operational";
    end
    if daily
        days = 1:eomday(y, mo);
    else
        days = 0;                               % sentinel: monthly file
    end
    for dd = days
        if daily
            tag = sprintf("%s-%02d", m, dd);
            fn = sprintf("%s_Kalman_n40_%s.gfc", rel, tag);
            sub = {char(rel), 'daily_kalman', 'daily_n40', sprintf('%04d', y)};
        else
            tag = m;
            fn = sprintf("%s_n%d_%s.gfc", rel, opts.Nmax, m);
            sub = {char(rel), 'monthly', sprintf('monthly_n%d', opts.Nmax)};
        end
        url = sprintf("%s/%s/%s", base, strjoin(sub, '/'), fn);
        if serverLayout
            fd = fullfile(char(dest), sub{:});
            if ~isfolder(fd), mkdir(fd); end
            fp = string(fullfile(fd, fn));
        else
            fp = string(fullfile(dest, fn));
        end
        r = fetchVerifySwap(url, fp, fn, @(f) shLowLevel.shReadGFC(f), localBase, ...
            hopt, opts);
        if r.refreshFailed
            warning('shLowLevel:downloadData:updateFailed', '%s', r.warning);
        elseif r.mirrorMissing
            warning('shLowLevel:downloadData:mirrorMissing', '%s', r.warning);
        end
        switch r.status
            case "fetched", fetched(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
            case "updated", updated(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
            case {"skipped", "kept"}, skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
            otherwise
                % ITSG books the month (day) in info.missing, not in failed:
                % a server gap is expected and is not a failure
                missing(end+1) = tag; %#ok<AGROW>
                if ~opts.Quiet && ~daily
                    fprintf('  missing %s (gap or dropout)\n', m);
                end
        end
    end
end
if daily && ~opts.Quiet && ~isempty(missing)
    fprintf('  %d days missing on the server (gaps/dropouts)\n', ...
        numel(missing));
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'missing', missing, 'dest', dest, 'base', base);
end

function mm = resolveMonths(months, opts, daily, base, localBase)
%RESOLVEMONTHS The requested months as "YYYY-MM" strings: every .gfc of the
%   release folder(s) for "all", twelve per numeric year, or the strings given.
if (isstring(months) || ischar(months)) && isscalar(string(months)) ...
        && string(months) == "all"
    if daily
        error('shLowLevel:downloadData:allDaily', ...
            'months = "all" with the daily product would fetch tens of GB; give explicit months/years.');
    end
    rels = opts.Release;
    if strlength(rels) == 0
        rels = ["ITSG-Grace2018", "ITSG-Grace_operational"];
    end
    names = strings(1, 0);
    for rr = rels
        folder = sprintf("%s/%s/monthly/monthly_n%d", base, rr, opts.Nmax);
        if localBase
            dd = dir(fullfile(char(folder), '*.gfc'));
            names = [names, string({dd.name})]; %#ok<AGROW>
        else
            html = "";
            for wfTry = 1:4
                try
                    html = webread(folder + "/", weboptions('Timeout', opts.Timeout));
                    break
                catch wfME
                    if wfTry == 4, rethrow(wfME); end
                    pause(httpRetryDelay(wfTry, NaN));
                end
            end
            tok = regexp(html, 'href="([^"]+\.gfc)"', 'tokens');
            names = [names, string(cellfun(@(t) t{1}, tok, ...
                'UniformOutput', false))]; %#ok<AGROW>
        end
    end
    names = unique(names, 'stable');
    assert(~isempty(names), 'shLowLevel:downloadData:emptyFolder', ...
        'No .gfc files found (release/nmax combination present on server?).');
    mm = extractBetween(names, "_n" + string(opts.Nmax) + "_", ".gfc");
    mm = unique(mm(:)', 'stable');
elseif isnumeric(months)
    mm = strings(1, 0);
    for y = months(:)'
        assert(y >= 2002 && y <= 2100, 'shLowLevel:downloadData:badMonth', ...
            'Year %g outside 2002..2100.', y);
        mm = [mm, compose("%04d-%02d", y, (1:12)')']; %#ok<AGROW>
    end
else
    mm = string(months(:)');
    ok = ~cellfun('isempty', regexp(cellstr(mm), '^\d{4}-\d{2}$', 'once'));
    assert(all(ok), 'shLowLevel:downloadData:badMonth', ...
        'Months must be numeric years or "YYYY-MM" strings.');
end
end
