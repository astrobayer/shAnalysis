function [files, info] = fetchGAX(dest, opts)
%FETCHGAX AOD1B GAA/GAB/GAC/GAD of each ICGEM release series (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   Every centre's release carries its own GAX products (ICGEM serves
%   them under <series path>/GAX_products/<product>; CSR's hold GAC and
%   GAD only). Each product of each series is fetched as a series of its
%   own by fetchICGEM: the product's archive in ONE request, kept as
%   downloaded, else its files from the release's page one by one; New
%   brings a present folder up to date from one listing request.
%   Folder: <dest>/<series tag>/<product>, the tag the series folder of
%   the same release has (group_center_series, characters other than
%   letters, digits, "_", "-", "." as "_"); dest "" is <pool>/series/GAX.
%
%   info  parts (one struct per series and product: series, product,
%   dest, mode, fetched, refreshed, files, failed, limited), series.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.10.0).
%   Restored from v7.0.0 (deleted in v8.0.0) as a private lane by Claude
%   (Opus 5.5), 2026-11-30 (v9.1.0). One folder per release series, its
%   products through fetchICGEM's series path, by Claude (Opus 5.5),
%   2026-12-10 (v12.2.0).
arguments
    dest (1,1) string = ""
    opts.Products (1,:) string = ["GAD", "GAA"]
    opts.Series (1,:) string = ["01_GRACE/GFZ/GFZ Release 06", ...
        "01_GRACE/GFZ/GFZ Release 06.3 (GFO)"]
    opts.Update (1,1) logical = false
    opts.New (1,1) logical = false
    opts.Mode (1,1) string {mustBeMember(opts.Mode, ...
        ["auto", "archive", "files"])} = "auto"
    opts.MaxFailures (1,1) double {mustBePositive} = 5
    opts.PauseSec (1,1) double {mustBeNonnegative} = 1.5
    opts.Retries (1,1) double {mustBeInteger, mustBeNonnegative} = 3
    opts.Timeout (1,1) double = 300
    opts.BaseURL (1,1) string = ""
    opts.Proxy (1,1) string = ""
    opts.Quiet (1,1) logical = false
    opts.FileList table = table()
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double {mustBeInteger, mustBePositive}
    opts.BaseDelay (1,1) double {mustBePositive}
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
bad = setdiff(upper(opts.Products), ["GAA","GAB","GAC","GAD"]);
if ~isempty(bad)
    error('shLowLevel:downloadData:badProduct', ...
        'unknown product(s): %s (use GAA/GAB/GAC/GAD).', strjoin(bad, ', '));
end
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'series', 'GAX'));
end
prods = upper(opts.Products);
mirror = strlength(opts.BaseURL) > 0 && isfolder(opts.BaseURL);
base = "https://icgem.gfz.de";
if strlength(opts.BaseURL) > 0 && ~mirror
    base = strip(opts.BaseURL, "right", "/");
end
% a given FileList is the listing: no archive request beside it
mode = opts.Mode;
if ~isempty(opts.FileList) && mode == "auto", mode = "files"; end
hopt = {};
for n = ["MaxTries", "BaseDelay", "FileID", "ShowOnScreen"]
    if isfield(opts, n), hopt = [hopt, {char(n), opts.(n)}]; end %#ok<AGROW>
end
if opts.Check
    % v12.3.0: each series' product listing against its folder, no download
    files = strings(1, 0); chk = {}; asked = false;
    for s = opts.Series
        tag = string(regexprep(char(strrep(s, "/", "_")), '[^\w\-.]', '_'));
        for p = prods
            if asked && isempty(opts.FileList), pause(opts.PauseSec); end
            sub = string(fullfile(char(dest), char(tag), char(p)));
            [~, r] = fetchICGEM(gaxRow(s, p, base, mirror, opts.BaseURL), ...
                hopt{:}, Dest = sub, Timeout = opts.Timeout, Proxy = opts.Proxy, ...
                Quiet = true, Type = "temporal", Files = p + "-2_*.gfc*", ...
                FileList = opts.FileList, Check = true);
            asked = true;
            c = r.check;
            for k = 1:numel(c), c(k).set = s + " " + p; end
            chk = [chk, num2cell(c)]; %#ok<AGROW>
            if ~opts.Quiet
                say('%s %s: checked\n', s, p);
            end
            if r.limited, break; end
        end
    end
    info = struct('parts', [], 'series', opts.Series, 'check', {[chk{:}]});
    return
end
files = strings(1, 0);
parts = struct('series', {}, 'product', {}, 'dest', {}, 'mode', {}, ...
    'fetched', {}, 'refreshed', {}, 'files', {}, 'failed', {}, 'limited', {});
offered = false(1, numel(prods));
requested = false; stop = false;
for s = opts.Series
    tag = string(regexprep(char(strrep(s, "/", "_")), '[^\w\-.]', '_'));
    for pi = 1:numel(prods)
        p = prods(pi);
        row = gaxRow(s, p, base, mirror, opts.BaseURL);
        rmode = mode;
        if mirror && rmode == "auto" && ~isfile(row.zip)
            rmode = "files";                         % a mirror without the archive
        end
        sub = string(fullfile(char(dest), char(tag), char(p)));
        part = struct('series', s, 'product', p, 'dest', sub, 'mode', "", ...
            'fetched', strings(1, 0), 'refreshed', strings(1, 0), ...
            'files', strings(1, 0), 'failed', "", 'limited', false);
        if stop
            part.failed = "not requested after the rate limit";
            part.limited = true;
            parts(end+1) = part; %#ok<AGROW>
            continue
        end
        if requested, pause(opts.PauseSec); end    % ICGEM rate limit
        try
            [f, r] = fetchICGEM(row, hopt{:}, Dest = sub, Timeout = opts.Timeout, Proxy = opts.Proxy, ...
                Update = opts.Update, New = opts.New, Quiet = opts.Quiet, ...
                PauseSec = opts.PauseSec, Retries = opts.Retries, ...
                Type = "temporal", Files = p + "-2_*.gfc*", Mode = rmode, ...
                FileList = opts.FileList, MaxFailures = opts.MaxFailures);
            offered(pi) = true;
            part.mode = r.mode;
            part.fetched = reshape(r.fetched, 1, []);
            part.refreshed = reshape(r.refreshed, 1, []);
            part.files = reshape(f, 1, []);
            part.limited = r.limited;
            if r.failed, part.failed = "incomplete"; end
            requested = r.mode ~= "present";
            stop = r.limited;
            files = [files, part.files]; %#ok<AGROW>
        catch err
            requested = true;
            if err.identifier == "shLowLevel:downloadData:emptySeries"
                part.failed = "not offered";         % e.g. GAA of a CSR release
            else
                offered(pi) = true;
                part.failed = "(" + string(err.identifier) + "): " + err.message;
            end
            if isfolder(sub) && numel(dir(char(sub))) <= 2
                rmdir(char(sub));                    % no empty product folder
            end
        end
        parts(end+1) = part; %#ok<AGROW>
        if ~opts.Quiet
            say('%s %s: %s\n', s, p, ternary(part.failed == "", ...
                part.mode, part.failed));
        end
    end
end
if ~any(offered) && ~stop
    error('shLowLevel:downloadData:noGAXFiles', ...
        '%s: offered by none of the series %s.', strjoin(prods, ", "), ...
        strjoin(opts.Series, ", "));
end
info = struct('parts', parts, 'series', opts.Series);
end

function row = gaxRow(s, p, base, mirror, mirrorRoot)
%GAXROW The fetchICGEM row of product P of series S: its page's files
%   under GAX_products/<P>/, and the product's archive.
row = table(s + " " + p, s, p, "", "", "", ...
    'VariableNames', {'series', 'path', 'product', 'zip', 'filter', 'mirror'});
row.url = base + "/sp/" + strrep(s, " ", "%20");
row.filter = s + "/GAX_products/" + p + "/";
if mirror
    row.zip = string(fullfile(char(mirrorRoot), char(s), ...
        'GAX_products', char(p + ".zip")));
    row.mirror = string(fullfile(char(mirrorRoot), char(s)));
    row.filter = "/GAX_products/" + p + "/";
else
    row.zip = base + "/getseries/" + strrep(s + "/GAX_products/" + p, " ", "%20");
end
end
