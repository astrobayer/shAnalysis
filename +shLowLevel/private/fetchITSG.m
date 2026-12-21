function [files, info] = fetchITSG(months, opts)
%FETCHITSG ITSG solutions, normal equations or background models from TU Graz (downloadData's lane).
%
%   Package-private: called by shLowLevel.downloadData("itsg", ...), which
%   documents the behaviour, the options and the error identifiers.
%   Restored from shLowLevel.fetchITSG of v7.0.0 (deleted in v8.0.0); the
%   Catalog selection and the pre-v3.16 layout warning were not restored.
%
%   months  numeric years, "YYYY-MM" strings, or "all" (not daily)
%   Sampling  "monthly" | "daily" (one file per month or day, its name
%           built here) | "sinex" | "background" (v12.1.0: every file of
%           <release>/monthly/normals_SINEX/monthly_n<Nmax> (v12.1.1; Nmax
%           96 or 120) or <release>/monthly/monthly_background whose name
%           carries the month, found in the folder's listing - their
%           names are not built, so no guessed name can miss)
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
%   2026-11-30 (v9.1.0); the server's folder layout 2026-12-09 (v12.0.0);
%   the SINEX normal equations and the background models 2026-12-09
%   (v12.1.0); the SINEX folder per degree, read from the server's
%   listing, 2026-12-09 (v12.1.1); Check, 2026-12-10 (v12.3.0).
%
%   Check = true (v12.3.0) downloads nothing: checkFolders lists each
%   folder the product's months route to and compares file names with
%   the pool's copy of that folder; info.check holds the rows. ITSG
%   files are not rewritten after release, so a name match is "present"
%   and no HEAD request is sent.
arguments
    months = ""
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.Nmax (1,1) double = NaN
    opts.Sampling (1,1) string {mustBeMember(opts.Sampling, ...
        ["monthly", "daily", "sinex", "background"])} = "monthly"
    opts.Timeout (1,1) double = 60
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.Release (1,1) string = ""
    opts.BaseURL (1,1) string = "https://ftp.tugraz.at/pub/ITSG/GRACE"
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
daily = opts.Sampling == "daily";
listed = any(opts.Sampling == ["sinex", "background"]);
if isnan(opts.Nmax)
    if daily, opts.Nmax = 40; else, opts.Nmax = 96; end
end
if daily
    assert(opts.Nmax == 40, 'shLowLevel:downloadData:badNmax', ...
        'Daily Kalman solutions are released at n40 only.');
elseif opts.Sampling == "sinex"
    % normals_SINEX holds monthly_n96 and monthly_n120 (the server's
    % listing, 2026-12-09); there is no n60 normal equation
    assert(any(opts.Nmax == [96, 120]), 'shLowLevel:downloadData:badNmax', ...
        'The SINEX normal equations are released at n96 and n120 only.');
elseif ~listed                % the background models take what is listed
    assert(any(opts.Nmax == [60, 96, 120]), 'shLowLevel:downloadData:badNmax', ...
        'Monthly solutions: Nmax must be 60, 96, or 120.');
end
if opts.Check
    % v12.3.0: compare the pool with the server's listings, download nothing
    [files, info] = checkFolders(months, opts);
    return
end
% array-safe emptiness check: months can be a 1 x K string array
if (isstring(months) || ischar(months)) && all(strlength(string(months)) == 0)
    error('shLowLevel:downloadData:noSelection', ...
        'Give months, years or "all" for the ITSG product.');
end
hopt = retryOptions(opts);
base = opts.BaseURL;
localBase = isfolder(base);
% v12.0.0: without Dest every file lands below series/itsg in the
% server's own folders (<release>/monthly/monthly_n<N>/,
% <release>/daily_kalman/daily_n40/<yyyy>/), so the pool folder is itself
% a mirror of ftp.tugraz.at/pub/ITSG/GRACE; a given Dest stays flat
dest = opts.Dest;
serverLayout = strlength(dest) == 0;
if serverLayout
    dest = string(fullfile(opts.DataFolder, 'series', 'itsg'));
end
if ~isfolder(dest), mkdir(dest); end
if listed
    [files, info] = fetchListed(months, opts, hopt, base, localBase, ...
        dest, serverLayout);
    return
end
mm = resolveMonths(months, opts, daily, base, localBase);

files = strings(1, 0); fetched = files; skipped = files; missing = files;
updated = files;
if daily && ~opts.Quiet
    nd = 0;
    for m = mm
        nd = nd + eomday(str2double(extractBefore(m, 5)), ...
            str2double(extractAfter(m, 5)));
    end
    say('  daily product: up to %d files (~%.0f MB)\n', nd, nd*0.083);
end
for m = mm
    y = str2double(extractBefore(m, 5));
    mo = str2double(extractAfter(m, 5));
    rel = releaseOf(m, opts);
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
                    say('  missing %s (gap or dropout)\n', m);
                end
        end
    end
end
if daily && ~opts.Quiet && ~isempty(missing)
    say('  %d days missing on the server (gaps/dropouts)\n', ...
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

function rel = releaseOf(m, opts)
%RELEASEOF The release a month "YYYY-MM" comes from: opts.Release when
%   given (no mixing), else ITSG-Grace2018 before 2017-07 and
%   ITSG-Grace_operational from then on.
y = str2double(extractBefore(m, 5));
mo = str2double(extractAfter(m, 5));
frac = y + (mo - 0.5) / 12;
if strlength(opts.Release) > 0
    rel = opts.Release;                          % explicit: no mixing
elseif frac < 2017.5
    rel = "ITSG-Grace2018";
else
    rel = "ITSG-Grace_operational";
end
end

function [files, info] = fetchListed(months, opts, hopt, base, localBase, ...
        dest, serverLayout)
%FETCHLISTED The SINEX normal equations or the background models of the
%   months (v12.1.0): every file of <release>/monthly/normals_SINEX/
%   monthly_n<Nmax> (*.snx, *.snx.gz; v12.1.1: the folder holds one
%   subfolder per degree, not the files) or <release>/monthly/
%   monthly_background (*.gfc, *.gfc.gz) whose name carries the month as
%   YYYY-MM, found in the
%   folder's listing, read once per release. A month routes to its
%   release as the monthly solutions do. A month with no such file, or
%   with a file that did not arrive or pass its check, is in
%   info.missing; a release folder that cannot be listed leaves its
%   months there too. "all" takes every month the listings carry and
%   refuses (emptyFolder) when they carry none. SINEX files are checked
%   for gzip magic (or, unpacked, not to be an HTML page), not read: one
%   is ~0.46 GB, and readSINEX reads it where it is used; a background
%   file is read with shReadGFC.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
if opts.Sampling == "sinex"
    leaf = {'normals_SINEX', sprintf('monthly_n%d', opts.Nmax)};
    keep = '\.snx(\.gz)?$';
else
    leaf = {'monthly_background'};
    keep = '\.gfc(\.gz)?$';
end
leafURL = strjoin(leaf, '/');
isAll = (isstring(months) || ischar(months)) && isscalar(string(months)) ...
    && string(months) == "all";
if isAll
    mm = strings(1, 0);
else
    mm = resolveMonths(months, opts, false, base, localBase);
end
if strlength(opts.Release) > 0
    rels = opts.Release;
elseif isAll
    rels = ["ITSG-Grace2018", "ITSG-Grace_operational"];
else
    rels = unique(string(arrayfun(@(m) char(releaseOf(m, opts)), mm, ...
        'UniformOutput', false)), 'stable');
end
names = strings(1, 0); nmonth = names; nrel = names; unlisted = names;
for rr = rels
    folder = sprintf("%s/%s/monthly/%s", base, rr, leafURL);
    try
        nm = folderNames(folder, localBase, opts.Timeout);
    catch err
        unlisted(end+1) = rr + " (" + string(err.identifier) + "): " ...
            + string(err.message); %#ok<AGROW>
        continue
    end
    nm = nm(~cellfun('isempty', regexp(cellstr(nm), keep, 'once')));
    mo = reshape(string(regexp(cellstr(nm), '(?<!\d)\d{4}-\d{2}(?!\d)', ...
        'match', 'once')), 1, []);
    ok = strlength(mo) > 0;
    names = [names, nm(ok)]; nmonth = [nmonth, mo(ok)]; %#ok<AGROW>
    nrel = [nrel, repmat(rr, 1, nnz(ok))]; %#ok<AGROW>
end
if ~opts.Quiet
    for u = unlisted
        say('  %s not listed: %s\n', leafURL, u);
    end
end
if isAll
    mm = sort(unique(nmonth));
    if isempty(mm)
        why = "";
        if ~isempty(unlisted), why = newline + strjoin(unlisted, newline); end
        error('shLowLevel:downloadData:emptyFolder', ...
            'No %s file listed in %s/<release>/monthly/%s.%s', ...
            opts.Sampling, base, leafURL, why);
    end
end
s = struct('files', strings(1, 0), 'fetched', strings(1, 0), ...
    'updated', strings(1, 0), 'skipped', strings(1, 0));
missing = strings(1, 0);
for m = mm
    rel = releaseOf(m, opts);
    sel = names(nrel == rel & nmonth == m);
    if isempty(sel)
        missing(end+1) = m; %#ok<AGROW>
        if ~opts.Quiet
            say('  missing %s %s (not listed)\n', opts.Sampling, m);
        end
        continue
    end
    sub = [{char(rel), 'monthly'}, leaf];
    for fn = sel
        url = sprintf("%s/%s/%s", base, strjoin(sub, '/'), fn);
        if serverLayout
            fd = fullfile(char(dest), sub{:});
            if ~isfolder(fd), mkdir(fd); end
            fp = string(fullfile(fd, fn));
        else
            fp = string(fullfile(dest, fn));
        end
        if opts.Sampling == "sinex"
            check = @(f) checkProductFile(f, fn);
        else
            check = @(f) shLowLevel.shReadGFC(f);
        end
        r = fetchVerifySwap(url, fp, fn, check, localBase, hopt, opts);
        if r.refreshFailed
            warning('shLowLevel:downloadData:updateFailed', '%s', r.warning);
        elseif r.mirrorMissing
            warning('shLowLevel:downloadData:mirrorMissing', '%s', r.warning);
        end
        switch r.status
            case "fetched", s.fetched(end+1) = fp; s.files(end+1) = fp;
            case "updated", s.updated(end+1) = fp; s.files(end+1) = fp;
            case {"skipped", "kept"}, s.skipped(end+1) = fp; s.files(end+1) = fp;
            otherwise
                missing(end+1) = m; %#ok<AGROW>
                if ~opts.Quiet
                    say('  missing %s %s (%s)\n', opts.Sampling, m, r.entry);
                end
        end
    end
end
files = s.files;
info = struct('fetched', s.fetched, 'updated', s.updated, ...
    'skipped', s.skipped, 'missing', unique(missing, 'stable'), ...
    'dest', dest, 'base', base);
end

function names = folderNames(folder, local, timeout)
%FOLDERNAMES The file names in FOLDER: a local folder's files, or the
%   last path segment of every link of the server's listing that does not
%   end in "/" (a subfolder). Errors when the folder cannot be read.
if local
    d = dir(char(folder));
    if isempty(d) && ~isfolder(folder)
        error('shLowLevel:downloadData:mirrorMissing', ...
            'not in mirror: %s', folder);
    end
    names = reshape(string({d(~[d.isdir]).name}), 1, []);
    return
end
html = "";
for wfTry = 1:4
    try
        html = webread(folder + "/", weboptions('Timeout', timeout));
        break
    catch wfME
        if wfTry == 4, rethrow(wfME); end
        pause(httpRetryDelay(wfTry, NaN));
    end
end
tok = regexp(char(html), 'href="([^"?#]+)"', 'tokens');
h = string(cellfun(@(t) t{1}, tok, 'UniformOutput', false));
h = h(~endsWith(h, "/"));
names = reshape(unique(string(regexprep(cellstr(h), '^.*/', '')), 'stable'), 1, []);
end

function [files, info] = checkFolders(months, opts)
%CHECKFOLDERS Check mode (v12.3.0): for every release folder the
%   product's months route to - <release>/monthly/monthly_n<N>,
%   .../normals_SINEX/monthly_n<N>, .../monthly_background, or
%   <release>/daily_kalman/daily_n40/<yyyy> for each year selected - the
%   server's listing against the pool's folder. Rows: "present" (listed
%   and held), "missing" (listed, not held), "extra" (held, of the
%   product's kind, not listed), "notOffered" (a month selected by name
%   or year that no listing of its release carries; not for "all"),
%   "unchecked" (the folder could not be listed). Without Release a month
%   counts only in the release it routes to (releaseOf), as a download
%   takes it.
s = opts.Sampling;
base = opts.BaseURL;
localBase = isfolder(base);
dest = opts.Dest;
serverLayout = strlength(dest) == 0;
if serverLayout
    dest = string(fullfile(opts.DataFolder, 'series', 'itsg'));
end
if (isstring(months) || ischar(months)) && all(strlength(string(months)) == 0)
    months = "all";                       % a check takes everything listed
end
isAll = (isstring(months) || ischar(months)) && isscalar(string(months)) ...
    && string(months) == "all";
if isAll && s == "daily"
    error('shLowLevel:downloadData:allDaily', ...
        'A check of the daily product needs years: one folder a year.');
end
mm = strings(1, 0);
if ~isAll
    mm = resolveMonths(months, opts, s == "daily", base, localBase);
end
switch s
    case "monthly"
        leaves = {{'monthly', sprintf('monthly_n%d', opts.Nmax)}};
        keep = '\.gfc(\.gz)?$';
    case "sinex"
        leaves = {{'monthly', 'normals_SINEX', sprintf('monthly_n%d', opts.Nmax)}};
        keep = '\.snx(\.gz)?$';
    case "background"
        leaves = {{'monthly', 'monthly_background'}};
        keep = '\.gfc(\.gz)?$';
    case "daily"
        yrs = unique(extractBefore(mm, 5));
        leaves = cellfun(@(y) {'daily_kalman', 'daily_n40', char(y)}, ...
            cellstr(yrs), 'UniformOutput', false);
        keep = '\.gfc(\.gz)?$';
end
if strlength(opts.Release) > 0
    rels = opts.Release;
else
    rels = ["ITSG-Grace2018", "ITSG-Grace_operational"];
end
rows = {}; seen = strings(1, 0);
% the folders listed, kept for the extras: with a flat Dest the releases
% share one local folder, so a held file is extra only when no listing
% of that folder carries it
fl = struct('label', {}, 'local', {}, 'listed', {});
for rr = rels
    for li = 1:numel(leaves)
        sub = [{char(rr)}, leaves{li}];
        label = strjoin(string(sub), "/");
        folder = sprintf("%s/%s", base, strjoin(sub, '/'));
        if serverLayout
            local = string(fullfile(char(dest), sub{:}));
        else
            local = dest;
        end
        try
            listed = folderNames(folder, localBase, opts.Timeout);
        catch err
            rows{end+1} = checkEntry(label, "", local, "unchecked", ...
                string(err.identifier) + ": " + string(err.message)); %#ok<AGROW>
            continue
        end
        listed = listed(~cellfun('isempty', regexp(cellstr(listed), keep, 'once')));
        fl(end+1) = struct('label', label, 'local', local, 'listed', listed); %#ok<AGROW>
        lmon = monthOf(listed);
        sel = true(size(listed));
        if strlength(opts.Release) == 0
            sel = arrayfun(@(m) strlength(m) > 0 && releaseOf(m, opts) == rr, lmon);
        end
        if ~isAll, sel = sel & ismember(lmon, mm); end
        want = listed(sel);
        seen = [seen, lmon(sel)]; %#ok<AGROW>
        held = heldOfKind(local, keep);
        for f = want
            st = "missing";
            if ismember(f, held), st = "present"; end
            rows{end+1} = checkEntry(label, f, string(fullfile(local, f)), st); %#ok<AGROW>
        end
    end
end
for loc = unique([fl.local], 'stable')
    k = find([fl.local] == loc);
    held = heldOfKind(loc, keep);
    hmon = monthOf(held);
    xs = held(~ismember(held, [fl(k).listed]) & (isAll | ismember(hmon, mm)));
    for f = xs
        rows{end+1} = checkEntry(fl(k(1)).label, f, string(fullfile(loc, f)), ...
            "extra", "not in the server's listing"); %#ok<AGROW>
    end
end
if ~isAll
    if s == "daily"
        tags = strings(1, 0);
        for m = mm
            y = str2double(extractBefore(m, 5)); mo = str2double(extractAfter(m, 5));
            tags = [tags, compose("%s-%02d", m, 1:eomday(y, mo))]; %#ok<AGROW>
        end
        got = strings(1, 0);
        for r = [rows{:}]
            t = regexp(r.name, '\d{4}-\d{2}-\d{2}', 'match', 'once');
            if ~isempty(t) && r.status ~= "extra", got(end+1) = string(t); end %#ok<AGROW>
        end
    else
        tags = mm; got = seen;
    end
    for t = setdiff(tags, got, 'stable')
        rows{end+1} = checkEntry(s, t, "", "notOffered", ...
            "no file of this month in the listing of its release"); %#ok<AGROW>
    end
end
files = strings(1, 0);
info = struct('fetched', files, 'updated', files, 'skipped', files, ...
    'missing', files, 'dest', dest, 'base', base, 'check', {[rows{:}]});
end

function held = heldOfKind(local, keep)
%HELDOFKIND The files of the product's kind (KEEP, a pattern) in LOCAL.
held = strings(1, 0);
if isfolder(local)
    d = dir(char(local));
    held = string({d(~[d.isdir]).name});
    held = held(~cellfun('isempty', regexp(cellstr(held), keep, 'once')));
end
end

function m = monthOf(names)
%MONTHOF The YYYY-MM a file name carries, "" when none.
m = strings(size(names));
for k = 1:numel(names)
    t = regexp(char(names(k)), '(?<!\d)\d{4}-\d{2}(?!\d)', 'match', 'once');
    if ~isempty(t), m(k) = string(t); end
end
end
