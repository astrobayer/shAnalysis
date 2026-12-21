function [file, info] = fetchICGEM(model, opts)
%FETCHICGEM ICGEM time-variable series, whole (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   info  per selection: url, skipped, updated, failed, mode ("archive" |
%   "files" | "present" | "model"), fetched (paths downloaded now).
%
%   New = true brings a series folder that holds the series up to date
%   from one listing request (v12.2.0); MaxFailures stops the per-file
%   path after that many failures (the GAX lane's 5; Inf otherwise).
%
%   Check = true (v12.3.0) downloads nothing: checkSelections compares
%   each selected series' listing with the names its folder holds, loose
%   or in an archive; info is one struct whose field check holds the
%   rows. With no selection it checks the series the pool holds.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.4.1); incomplete marker and rate-limit stop
%   2026-11-07 (v5.31.1); update from the listing, MaxFailures and the
%   GAX row filter by Claude (Opus 5.5), 2026-12-10 (v12.2.0); Check
%   2026-12-10 (v12.3.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0).
arguments
    model
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.Timeout (1,1) double = 300
    opts.Catalogue table = table()
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.New (1,1) logical = false
    opts.MaxFailures (1,1) double {mustBePositive} = Inf
    opts.Check (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.PauseSec (1,1) double {mustBeNonnegative} = 3
    opts.Retries (1,1) double {mustBeInteger, mustBeNonnegative} = 3
    opts.Type (1,1) string {mustBeMember(opts.Type, ...
        ["static", "temporal"])} = "static"
    opts.Files (1,1) string = "*.gfc*"
    opts.Mode (1,1) string {mustBeMember(opts.Mode, ...
        ["auto", "archive", "files"])} = "auto"
    opts.FileList table = table()
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive}
    opts.BaseDelay (1,1) double {mustBePositive}
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
if opts.Check
    % v12.3.0: compare series folders with their listings, download nothing
    [file, info] = checkSelections(model, opts);
    return
end
% ---- v3.0.0: numeric idx vector (rows of the ICGEM catalogue), "all", or a
% list of names fetch multiple models in one call
if isnumeric(model) || ...
        (isstring(model) && (numel(model) > 1 || model == "all"))
    [file, info] = fetchSelections(model, opts);
    return
end
if istable(model)
    assert(height(model) == 1 && ismember('url', model.Properties.VariableNames), ...
        'shLowLevel:downloadData:badRow', 'Table input must be ONE listICGEM row.');
    row = model;
    if ismember('zip', row.Properties.VariableNames)
        [file, info] = fetchSeries(row, opts);  % temporal catalogue row
        return
    end
else
    row = resolveCatalogueRow(model, opts);
    if ismember('zip', row.Properties.VariableNames)
        % a series named by its label is a temporal catalogue row too:
        % before v12.2.1 it went to fetchModel, which stored the series'
        % web page in <pool>/static instead of the series
        [file, info] = fetchSeries(row, opts);
        return
    end
end
[file, info] = fetchModel(row, opts);
end

function [file, info] = checkSelections(model, opts)
%CHECKSELECTIONS Check mode (v12.3.0): per selected series, the server's
%   listing (one request, or FileList, or the row's mirror) against the
%   names its folder holds, loose or as archive members (heldNames).
%   Rows: "present", "missing", "extra" (held, not listed), "notOffered"
%   (the series lists no file matching Files), "unchecked" (the listing
%   failed; after a rate limit, every later series too). No selection:
%   every catalogue series - those whose pool folder exists file by
%   file, every other one as ONE "missing" row (its files are not
%   listed: one request per series would run into the rate limit) - and
%   each folder under series/ that no catalogue series names, as "extra"
%   (v12.3.1; 12.3.0 reported the held series only).
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
absent = table(); T = table();
if istable(model) && ismember('zip', model.Properties.VariableNames)
    rows = model;
else
    if isempty(opts.Catalogue), T = listICGEM(Type = "temporal"); else, T = opts.Catalogue; end
    if isempty(model) || ((isstring(model) || ischar(model)) ...
            && all(strlength(string(model)) == 0))
        has = false(height(T), 1);
        for k = 1:height(T)
            has(k) = isfolder(seriesDest(T(k, :), opts));
        end
        rows = T(has, :);
        absent = T(~has, :);
    elseif isnumeric(model) || (isstring(model) && ...
            (numel(model) > 1 || model == "all"))
        rows = selectRows(model, T);
    else
        rows = resolveCatalogueRow(model, setfield(opts, 'Catalogue', T)); %#ok<SFLD>
    end
end
chk = {}; limited = false;
for k = 1:height(absent)
    label = string(absent.series(k));
    chk{end+1} = checkEntry(label, "", seriesDest(absent(k, :), opts), ...
        "missing", "series not in the pool; downloadData(""icgem"", """ + ...
        label + """) fetches it"); %#ok<AGROW>
end
if height(absent) > 0 && strlength(opts.Dest) == 0
    chk = [chk, foreignFolders(T, opts)];
end
for k = 1:height(rows)
    row = rows(k, :);
    dest = seriesDest(row, opts);
    label = string(row.series);
    if limited
        chk{end+1} = checkEntry(label, "", dest, "unchecked", ...
            "not asked after the rate limit"); %#ok<AGROW>
        continue
    end
    if ~opts.Quiet, say('  checking %s ...\n', label); end
    try
        F = seriesListing(row, opts);
    catch err
        if err.identifier == "shLowLevel:downloadData:emptySeries"
            chk{end+1} = checkEntry(label, "", dest, "notOffered", ...
                "no file matching " + opts.Files); %#ok<AGROW>
        else
            limited = isRateLimited(err);
            chk{end+1} = checkEntry(label, "", dest, "unchecked", ...
                string(err.identifier) + ": " + string(err.message)); %#ok<AGROW>
        end
        continue
    end
    listed = unique(string(F.name), 'stable');
    held = heldNames(dest, opts.Files);
    for f = reshape(listed, 1, [])
        st = "missing";
        if ismember(f, held), st = "present"; end
        chk{end+1} = checkEntry(label, f, string(fullfile(dest, f)), st); %#ok<AGROW>
    end
    for f = reshape(setdiff(held, listed, 'stable'), 1, [])
        chk{end+1} = checkEntry(label, f, string(fullfile(dest, f)), ...
            "extra", "not in the server's listing"); %#ok<AGROW>
    end
    if k < height(rows) && opts.PauseSec > 0 && isempty(opts.FileList)
        pause(opts.PauseSec);                  % ICGEM rate limit
    end
end
file = strings(1, 0);
info = struct('url', "", 'skipped', false, 'updated', false, ...
    'failed', false, 'mode', "check", 'fetched', strings(1, 0), ...
    'refreshed', strings(1, 0), 'limited', limited, 'check', {[chk{:}]});
end

function chk = foreignFolders(T, opts)
%FOREIGNFOLDERS The folders under <pool>/GravityField/series that no
%   catalogue series names (ITSG and GAX have lanes of their own), each
%   as one "extra" row, so a series placed under another name is seen.
root = string(fullfile(opts.DataFolder, 'series'));
chk = {};
if ~isfolder(root), return; end
d = dir(root);
d = d([d.isdir] & ~startsWith({d.name}, '.'));
known = strings(height(T), 1);
for k = 1:height(T)
    [~, n, e] = fileparts(seriesDest(T(k, :), opts));
    known(k) = n + e;
end
for n = reshape(string({d.name}), 1, [])
    if any(n == ["itsg", "GAX"]) || any(n == known), continue; end
    chk{end+1} = checkEntry(n, "", string(fullfile(root, n)), "extra", ...
        "no ICGEM catalogue series has this folder name"); %#ok<AGROW>
end
end

function dest = seriesDest(row, opts)
%SERIESDEST The folder of a series: Dest, else
%   <pool>/GravityField/series/<group>_<center>_<series>.
dest = opts.Dest;
if strlength(dest) == 0
    tag = regexprep(char(row.group + "_" + row.center + "_" + row.series), ...
        '[^\w\-.]', '_');
    dest = string(fullfile(opts.DataFolder, 'series', tag));
end
end

function [file, info] = fetchSelections(model, opts)
%FETCHSELECTIONS Several models in one call (catalogue rows, "all", or a list
%   of names): each through fetchICGEM, a failure reported and skipped.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
if isempty(opts.Catalogue), T = listICGEM(Type = opts.Type); else, T = opts.Catalogue; end
rows = selectRows(model, T);
K = height(rows);
hopt = retryOptions(opts);
if ~opts.Quiet
    say(['fetching %d ICGEM models (large fields exceed 100 MB ' ...
        'each;\npresent files are skipped, so an interrupted run ' ...
        'simply resumes)\n'], K);
end
fileC = repmat({strings(1, 0)}, 1, K);
infos = cell(1, K); failed = strings(1, 0);
for k = 1:K
    if ~opts.Quiet, say('[%d/%d] ', k, K); end
    try
        [fk, infos{k}] = fetchICGEM(rows(k, :), hopt{:}, ...
            Dest = opts.Dest, DataFolder = opts.DataFolder, ...
            Timeout = opts.Timeout, ...
            Proxy = opts.Proxy, Update = opts.Update, ...
            New = opts.New, MaxFailures = opts.MaxFailures, ...
            Quiet = opts.Quiet, Retries = opts.Retries, ...
            Type = opts.Type, Files = opts.Files, ...
            Mode = opts.Mode, Catalogue = T);
        fileC{k} = reshape(fk, 1, []);      % series return many files
        if infos{k}.limited
            % every further request only keeps the limit up (v12.2.0)
            for j = k+1:K
                infos{j} = struct('url', rows.url(j), 'skipped', false, ...
                    'updated', false, 'failed', true, 'mode', "", ...
                    'fetched', strings(1, 0), 'refreshed', strings(1, 0), ...
                    'limited', true);
            end
            failed(end+1) = sprintf("%d selections not requested after the rate limit", ...
                K - k); %#ok<AGROW>
            break
        end
        if k < K && ~infos{k}.skipped
            pause(opts.PauseSec);              % ICGEM rate limit
        end
    catch err
        if ismember('name', rows.Properties.VariableNames)
            nm = rows.name(k);
        elseif ismember('series', rows.Properties.VariableNames)
            nm = rows.series(k);
        else
            nm = rows.url(k);
        end
        failed(end+1) = nm + ": " + err.message; %#ok<AGROW>
        infos{k} = struct('url', rows.url(k), 'skipped', false, ...
            'updated', false, 'failed', true, 'mode', "", ...
            'fetched', strings(1, 0), 'refreshed', strings(1, 0), 'limited', false);
        if ~opts.Quiet
            say('  FAILED %s (%s)\n', nm, err.message);
        end
    end
end
info = [infos{:}];
file = [fileC{:}];
if ~opts.Quiet
    say('done: %d of %d selections ok (%d files), %d failed.\n', ...
        K - numel(failed), K, numel(file), numel(failed));
    if ~isempty(failed), say('  %s\n', failed); end
end
end

function rows = selectRows(model, T)
%SELECTROWS The catalogue rows a multiple selection names: row numbers,
%   "all", or a list of names (each matched to a label, ignoring case).
if isnumeric(model)
    sel = model(:)';
    assert(all(sel >= 1 & sel <= height(T) & sel == round(sel)), ...
        'shLowLevel:downloadData:badIdx', ...
        'Numeric selection must be catalogue rows 1..%d (see shLowLevel.downloadData("icgem", List = true)).', ...
        height(T));
    rows = T(sel, :);
elseif isscalar(model) && model == "all"
    rows = T;
else
    rows = T(1, []); %#ok<NASGU>
    % a temporal catalogue names its rows in `series`, not `name`
    % (v5.23.4: T.name raised a table error there)
    lab = catalogueLabels(T);
    idxs = zeros(1, numel(model));
    for k = 1:numel(model)
        h = find(strcmpi(lab, model(k)), 1);
        assert(~isempty(h), 'shLowLevel:downloadData:notFound', ...
            'Model "%s" not found (see shLowLevel.downloadData("icgem", List = true)).', model(k));
        idxs(k) = h;
    end
    rows = T(idxs, :);
end
end

function row = resolveCatalogueRow(model, opts)
%RESOLVECATALOGUEROW The one catalogue row a model or series name selects:
%   exact, then (temporal) a unique substring, then (static) a prefix.
name = string(model);
if isempty(opts.Catalogue)
    T = listICGEM(Type = opts.Type);
else
    T = opts.Catalogue;
end
if ismember('name', T.Properties.VariableNames)
    hit = find(strcmpi(T.name, name));
else
    hit = find(strcmpi(T.series, name));
    if isempty(hit)
        hit = find(contains(T.series, name, 'IgnoreCase', true));
        if numel(hit) > 1
            error('shLowLevel:downloadData:ambiguous', ...
                '"%s" matches %d series - be more specific.', ...
                name, numel(hit));
        end
    end
end
% the prefix rule is the static catalogue's; a temporal one has no
% `name` column, and reading it there raised a table error instead
% of notFound (v5.23.4)
if isempty(hit) && ismember('name', T.Properties.VariableNames)
    hit = find(startsWith(lower(T.name), lower(name)));
end
assert(~isempty(hit), 'shLowLevel:downloadData:notFound', ...
    'Model "%s" not found at ICGEM (see shLowLevel.downloadData("icgem", List = true)).', name);
lab = catalogueLabels(T);
assert(isscalar(hit), 'shLowLevel:downloadData:ambiguous', ...
    '"%s" matches %d models: %s', name, numel(hit), ...
    strjoin(lab(hit(1:min(5, end))), ', '));
row = T(hit, :);
end

function [file, info] = fetchModel(row, opts)
%FETCHMODEL One static-catalogue model into Dest (or the pool's static
%   folder): skipped when present, verified before the swap.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'static'));
end
if ~isfolder(dest), mkdir(dest); end
[~, base, ext] = fileparts(char(row.url));
file = string(fullfile(dest, [base, ext]));
present = isfile(file);
info = struct('url', row.url, 'skipped', present && ~opts.Update, ...
    'updated', false, 'failed', false, 'mode', "model", ...
    'fetched', strings(1, 0), 'refreshed', strings(1, 0), 'limited', false);
if present && ~opts.Update
    return
end
if ~opts.Quiet
    say('  %s %s from ICGEM (large models can take minutes)...\n', ...
        ternary(present, 'updating', 'fetching'), string([base, ext]));
end
tDl = tic;
tmpf = file + ".part";
try
    fetchWithBackoff(row.url, tmpf, opts);
    if endsWith(lower(file), [".gfc", ".gfc.gz"])
        shLowLevel.shReadGFC(tmpf);                    % verify BEFORE swap
    else
        d = dir(tmpf);
        assert(~isempty(d) && d.bytes > 0, 'shLowLevel:downloadData:badFile', ...
            'empty download');
    end
catch err
    if isfile(tmpf), delete(tmpf); end
    if present
        % failed refresh: the existing file stays authoritative
        warning('shLowLevel:downloadData:updateFailed', '%s', err.message);
        info.skipped = true;
        return
    end
    rethrow(err);
end
shLowLevel.safeMove(tmpf, file);
if present, info.refreshed = file; else, info.fetched = file; end
info.updated = present;
info.failed = false;
if ~opts.Quiet
    d = dir(char(file));
    say('  done: %.1f MB in %.0f s\n', d.bytes / 1e6, toc(tDl));
end
end

function name = fetchWithBackoff(url, tmpf, opts)
% download with 429/timeout backoff; local paths copy (mirror/testing).
% NAME: the file's upstream name - the server's (Content-Disposition) or
% the local file's - "" when the server gives none
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
if isfile(url)
    copyfile(char(url), char(tmpf));
    [~, b, e] = fileparts(char(url));
    name = string([b, e]);
    return
end
hopt = retryOptions(opts);
backoff = [30, 60, 120];
attempt = 0;
while true
    try
        r = webFetch(url, tmpf, hopt{:}, ...
            Timeout = opts.Timeout, Proxy = opts.Proxy);
        name = r.filename;
        break
    catch errDl
        attempt = attempt + 1;
        retryable = isRateLimited(errDl) || ...
            contains(lower(errDl.message), 'timed out');
        if ~retryable || attempt > opts.Retries
            rethrow(errDl);
        end
        wsec = backoff(min(attempt, numel(backoff)));
        if ~opts.Quiet
            say(['  rate-limited by ICGEM - waiting %d s, ' ...
                'then retry %d/%d\n'], wsec, attempt, opts.Retries);
        end
        pause(wsec);
    end
end
end

function [files, info] = fetchSeries(row, opts)
% one temporal-catalogue row: fetch a whole monthly series into its own
% folder. Mode = "auto" (default) downloads the server's whole-series
% ZIP in ONE request - the ICGEM rate limiter punishes hundreds of
% sequential per-file requests ("too many connections" stalls observed
% in the field) - and falls back to file-by-file (resumable, each file
% verified before swap) when the archive path fails. "archive"/"files"
% force either.
% v9.3.0: the archive is KEPT as downloaded, under its upstream name,
% and not unpacked (docs/DATA_POOL.md section 2); the readers open it
% through shLowLevel.seriesFiles, which extracts it to the pool's cache.
% FILES is what the folder holds as downloaded: the archives and the
% single .gfc files.
% v12.2.0: a folder that holds the series already is brought up to date
% (New = true, or an incomplete marker) from ONE listing request: the
% files the server lists that the folder lacks - loose or as a member of
% its archive - are fetched one by one; more than half missing takes
% the archive instead (one request beats many). A row may carry
% `filter`, a url segment (GAX: "GAX_products/GAD/") that selects the
% row's files on the page of row.path.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
dest = seriesDest(row, opts);
if ~isfolder(dest), mkdir(dest); end
info = struct('url', row.url, 'skipped', false, 'updated', false, ...
    'failed', false, 'mode', "", 'fetched', strings(1, 0), 'refreshed', strings(1, 0), 'limited', false);
listF = @() onDisk(dest, opts.Files);
have = listF();
% a folder is complete only once its download finished: the marker is
% written before the first per-file request and removed after the last
marker = fullfile(char(dest), '.fetchICGEM-incomplete');
incomplete = isfile(marker);
if ~isempty(have) && ~opts.Update && ~incomplete && ~opts.New && opts.Mode ~= "files"
    files = reshape(have, 1, []); info.skipped = true;
    info.mode = "present";
    if ~opts.Quiet
        say('  %s: %d files present, skipped\n', row.series, numel(have));
    end
    return
end
% ---- an existing folder: compare the listing with what it holds
F = table(); held = strings(0, 1); missing = false(0, 1);
incremental = ~isempty(have) && ~opts.Update && opts.Mode ~= "archive";
if incremental || opts.Mode == "files"
    F = seriesListing(row, opts);
    held = heldNames(dest, opts.Files);
end
if incremental
    missing = ~ismember(F.name, held);
    if ~any(missing)
        if incomplete, delete(marker); end
        files = reshape(listF(), 1, []); info.skipped = true;
        info.mode = "present";
        if ~opts.Quiet
            say('  %s: up to date, %d files listed\n', row.series, height(F));
        end
        return
    end
    if ~opts.Quiet
        say('  %s: %d of %d listed files missing\n', row.series, ...
            nnz(missing), height(F));
    end
end
% ---- archive first: ONE request per series
useArchive = opts.Mode == "archive" || (opts.Mode == "auto" && ...
    (~incremental || nnz(missing) > height(F) / 2));
if useArchive
    [ok, files, info, errA] = archivePath(row, dest, opts, info, listF, marker, have);
    if ok
        return
    end
    if opts.Mode == "archive"
        rethrow(errA);
    end
    if isRateLimited(errA)
        % falling back would send one request per file into the
        % limit that refused the one archive request
        info.mode = "archive";
        [files, info] = stopRateLimited(row, listF, marker, info, ...
            "the series archive was refused, and the call did not fall " + ...
            "back to one request per file");
        return
    end
    if ~opts.Quiet
        say(['  archive failed (%s) - falling back to ' ...
            'file-by-file\n'], errA.message);
    end
end
% ---- per-file: resumable, each file verified before swap
info.mode = "files";
if isempty(F)
    F = seriesListing(row, opts);
    held = heldNames(dest, opts.Files);
end
files = strings(1, 0); nFetched = 0; nSkip = 0; nFail = 0;
wasThere = ismember(F.name, held);
todo = opts.Update | ~wasThere;
if any(todo) && ~isfile(marker)
    fclose(fopen(marker, 'w'));                 % incomplete until the last file
end
requested = false;
for j = 1:height(F)
    fp = fullfile(char(dest), char(F.name(j)));
    if ~todo(j)
        files(1, end+1) = string(fp); %#ok<AGROW>
        nSkip = nSkip + 1;
        continue
    end
    if requested
        pause(opts.PauseSec);                      % ICGEM rate limit, after a failure too
    end
    requested = true;
    if ~opts.Quiet
        say('  [%d/%d] %s\n', j, height(F), F.name(j));
    end
    tmpf = [fp '.part'];
    try
        fetchWithBackoff(F.url(j), tmpf, opts);
        shLowLevel.shReadGFC(tmpf);             % verify BEFORE swap
        shLowLevel.safeMove(tmpf, fp);
        files(1, end+1) = string(fp); %#ok<AGROW>
        if wasThere(j)
            info.refreshed(1, end+1) = string(fp);
        else
            info.fetched(1, end+1) = string(fp);
        end
        nFetched = nFetched + 1;
    catch err
        if isfile(tmpf), delete(tmpf), end
        info.failed = true;
        nFail = nFail + 1;
        if ~opts.Quiet
            say('  FAILED %s (%s)\n', F.name(j), err.message);
        end
        if isRateLimited(err)
            % still refused after its Retries: every further request
            % only keeps the limit up
            [files, info] = stopRateLimited(row, listF, marker, info, ...
                sprintf("stopped at %s, %d of %d missing files fetched", ...
                F.name(j), nFetched, nnz(todo)));
            return
        end
        if nFail >= opts.MaxFailures
            files = reshape(listF(), 1, []);
            warning('shLowLevel:downloadData:tooManyFailures', ...
                ['%s: %d failures, stopped after %s (MaxFailures); %d of ' ...
                '%d missing files fetched. The folder stays marked ' ...
                'incomplete: call again to fetch the rest.'], row.series, ...
                nFail, F.name(j), nFetched, nnz(todo));
            return
        end
    end
end
if ~info.failed && isfile(marker), delete(marker); end
info.skipped = nFetched == 0 && ~info.failed;
if ~opts.Quiet
    say('  series %s: %d fetched, %d present, failed: %d\n', ...
        row.series, nFetched, nSkip, info.failed);
end
end

function [ok, files, info, errA] = archivePath(row, dest, opts, info, listF, marker, have)
%ARCHIVEPATH The whole series (or GAX product) in ONE request, kept as
%   downloaded; a single file the new archive holds is then removed, so
%   no epoch is read twice. OK false: ERRA says why, the folder is as it
%   was.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
ok = false; files = strings(1, 0); errA = [];
tmpf = fullfile(char(dest), 'series.zip.part');
zf = ""; old = "";
% the single files fetched before (an update): hidden while the new
% archive is read, since seriesFiles lets a single file win over a
% member of its name and would hide exactly the members asked about
loose = have(~endsWith(lower(have), [".zip", ".tgz", ".tar.gz"]));
hid = strings(size(loose));
for k = 1:numel(loose)
    [fo, b, e] = fileparts(char(loose(k)));
    hid(k) = string(fullfile(fo, ['.' b e]));
end
try
    if ~opts.Quiet
        say(['  fetching series archive %s in one request ' ...
            '(can be hundreds of MB)...\n'], row.series);
    end
    tDl = tic;
    srv = fetchWithBackoff(row.zip, tmpf, opts);
    nm = archiveName(srv, row.zip);
    zf = string(fullfile(char(dest), char(nm)));
    had = isfile(zf);
    if had
        old = zf + ".old";                  % kept until the new one reads
        shLowLevel.safeMove(zf, old);
    end
    shLowLevel.safeMove(tmpf, zf);          % as downloaded, not unpacked
    for k = 1:numel(loose)
        movefile(char(loose(k)), char(hid(k)));
    end
    [m, from] = shLowLevel.seriesFiles(dest, Pattern = opts.Files);
    % this archive's members (compared by name: dest may be relative)
    m = m(regexprep(from, '^.*[\\/]', '') == nm);
    assert(~isempty(m), 'shLowLevel:downloadData:emptySeries', ...
        'Archive of "%s" contained no files matching %s.', ...
        row.series, opts.Files);
    shLowLevel.shReadGFC(char(m(1)));       % sanity: archive intact
    if strlength(old) > 0, delete(old); end
    % a single file the new archive holds goes; the others come back
    mem = regexprep(m, '^.*[\\/]', '');
    for k = 1:numel(loose)
        if ismember(regexprep(loose(k), '^.*[\\/]', ''), mem)
            delete(char(hid(k)));
        else
            movefile(char(hid(k)), char(loose(k)));
        end
    end
    files = reshape(listF(), 1, []);
    if had
        info.refreshed = zf;
    else
        info.fetched = zf;
    end
    if isfile(marker), delete(marker); end
    info.mode = "archive";
    if ~opts.Quiet
        say('  done: %d members in %.0f s\n', numel(m), toc(tDl));
    end
    ok = true;
catch errA
    for k = 1:numel(loose)
        if isfile(hid(k)), movefile(char(hid(k)), char(loose(k))); end
    end
    if isfile(tmpf), delete(tmpf), end
    if strlength(zf) > 0 && strlength(old) > 0 && isfile(old)
        shLowLevel.safeMove(old, zf);       % the old archive stays
    elseif strlength(zf) > 0 && strlength(old) == 0 && isfile(zf) ...
            && ~ismember(zf, have)
        delete(zf);                         % a new archive that does not read
    end
end
end

function F = seriesListing(row, opts)
%SERIESLISTING The files the server lists for a row, matching Files: the
%   page of row.path, FileList, or - for a row with a `mirror` folder -
%   that folder's files (dir, recursive); narrowed to the urls holding
%   row.filter where the row carries one (spaces as "%20" or " ").
vars = row.Properties.VariableNames;
if ~isempty(opts.FileList)
    F = opts.FileList;
elseif ismember('mirror', vars) && strlength(row.mirror) > 0
    d = dir(fullfile(char(row.mirror), '**', '*'));
    d = d(~[d.isdir]);
    name = string({d.name})';
    url = string(fullfile({d.folder}, {d.name}))';
    if isempty(d), name = strings(0, 1); url = strings(0, 1); end
    F = table(name, url);
else
    F = listICGEM(Type = "temporal", Series = row.path, ...
        Timeout = opts.Timeout);
end
if ismember('filter', vars) && strlength(row.filter) > 0
    u = replace(replace(string(F.url), "%20", " "), "\", "/");
    F = F(contains(u, row.filter), :);
end
pat = regexptranslate('wildcard', char(opts.Files));
keep = ~cellfun('isempty', regexp(cellstr(F.name), ['^' pat '$'], 'once'));
F = F(keep, :);
assert(height(F) > 0, 'shLowLevel:downloadData:emptySeries', ...
    'Series "%s" has no files matching %s.', row.series, opts.Files);
end

function n = heldNames(dest, pat)
%HELDNAMES The file names a series folder holds, single or as a member
%   of its archives (read through shLowLevel.seriesFiles).
n = strings(0, 1);
if isempty(dir(fullfile(char(dest), '*'))), return; end
n = regexprep(shLowLevel.seriesFiles(dest, Pattern = pat), '^.*[\\/]', '');
end

function f = onDisk(dest, pat)
%ONDISK What a series folder holds as downloaded: the files matching PAT
%   and the archives, as a column (not the members, not partial files).
d = [dir(fullfile(char(dest), char(pat))); dir(fullfile(char(dest), '*.zip'))];
d = d(~[d.isdir]);
f = strings(0, 1);
for k = 1:numel(d)
    f(end+1, 1) = string(fullfile(d(k).folder, d(k).name)); %#ok<AGROW>
end
f = unique(f(~endsWith(f, [".part", ".old"])), 'stable');
end

function nm = archiveName(srv, url)
%ARCHIVENAME The name a series archive is kept under: the server's own
%   (Content-Disposition, or a mirror file's name), else the last segment
%   of its URL with ".zip"; never a path.
nm = string(srv);
if strlength(nm) == 0 || contains(nm, ["/", "\"]) || any(nm == [".", ".."])
    nm = extractBefore(string(url) + "?", "?");
    nm = regexprep(nm, '^.*[\\/]', '');
    if strlength(nm) == 0, nm = "series"; end
end
if ~endsWith(lower(nm), ".zip"), nm = nm + ".zip"; end
end

function tf = isRateLimited(err)
%ISRATELIMITED The download was refused by the server's rate limit
%   (HTTP 429), as httpFetch ("last status 429") and websave ("status 429
%   ... Too Many Requests") report it.
%   Anchored to the status phrase: the message also carries the URL, and
%   a file name such as GSM-2_2004290-... holds the digits 429.
tf = ~isempty(regexp(err.message, ...
    'status 429|HTTP 429|Too ?Many ?Requests', 'once'));
end

function [files, info] = stopRateLimited(row, listF, marker, info, what)
%STOPRATELIMITED End a series download that ICGEM rate-limited: keep the
%   incomplete marker, report what is on disk, warn once. WHAT says
%   where the call stopped.
if ~isfile(marker), fclose(fopen(marker, 'w')); end
files = reshape(listF(), 1, []);
info.failed = true; info.skipped = false; info.limited = true;
warning('shLowLevel:downloadData:rateLimited', ...
    ['ICGEM rate-limited series %s (HTTP 429): %s; %d files on disk. ' ...
    'Call shLowLevel.downloadData again later: it fetches only what is missing.'], ...
    row.series, what, numel(files));
end

function lab = catalogueLabels(T)
%CATALOGUELABELS The column a catalogue names its rows by: `name` for the
%   static list, `series` for the temporal one.
if ismember('name', T.Properties.VariableNames)
    lab = string(T.name);
else
    lab = string(T.series);
end
end
