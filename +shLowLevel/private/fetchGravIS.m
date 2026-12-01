function [files, info] = fetchGravIS(items, opts)
%FETCHGRAVIS GravIS products from GFZ's ISDC and the GravIS portal (downloadData's lane).
%
%   Package-private: called only through shLowLevel.downloadData, which
%   documents the behaviour, the options and the error identifiers.
%
%   ITEMS any of "aux" (the four Level-2B correction tables: low degrees,
%   geocenter, mean field, GIA ICE-6G_D), "basins" (the GIS, AIS and rivbas
%   GeoJSON, saved as basins_<name>.json), "tws", "obp" (the Level-3
%   grids), "ais", "gis" (the Level-3 ice products). Every file but the
%   basins is found by NAME PATTERN in its folder's listing, so a new
%   product version (_0002) is taken without a code change. All land flat
%   in Dest, where shLowLevel.dataLocation("GravisFolder") looks.
%
%   BaseURL may be a local mirror folder laid out like the server:
%   <mirror>/Level-2B/aux_data, <mirror>/Level-3/TWS, .../OBP,
%   .../ICE/AIS, .../ICE/GIS and <mirror>/basins/{GIS,AIS,rivbas}.
%
%   info  fetched, updated, skipped (paths), failed ("item or file
%   (identifier): message"), dest, source.
%
%   Folder layout and file names read from isdc-data.gfz.de/grace/GravIS/
%   COST-G and gravis.gfz.de/basins on 2026-12-01.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-01 (v9.2.0).
arguments
    items (1,:) string
    opts.Dest (1,1) string = ""
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 300
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
end
hopt = {'Stream', true};
for nm = ["MaxTries", "BaseDelay"]
    if isfield(opts, nm), hopt = [hopt, {char(nm), opts.(nm)}]; end %#ok<AGROW>
end
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(shLowLevel.dataFolder(), 'GravIS'));
end
if ~isfolder(dest), mkdir(dest); end
mirror = strlength(opts.BaseURL) > 0 && isfolder(opts.BaseURL);
if strlength(opts.BaseURL) == 0
    base = "https://isdc-data.gfz.de/grace/GravIS/COST-G";
    basinBase = "https://gravis.gfz.de/basins";
else
    base = opts.BaseURL;
    basinBase = joinUrl(base, "basins", mirror);
end
% item -> folder below the base, and the pattern its files must match
spec = struct( ...
    'aux', {"Level-2B/aux_data", '^GRAVIS-2B_COSTG_\d+_.+\.(dat|gz)$'}, ...
    'tws', {"Level-3/TWS", '^GRAVIS-3_COSTG_\d+_TWS_GRID_.+\.nc$'}, ...
    'obp', {"Level-3/OBP", '^GRAVIS-3_COSTG_\d+_OBP_GRID_.+\.nc$'}, ...
    'ais', {"Level-3/ICE/AIS", '^GRAVIS-3_COSTG_\d+_AIS_.+\.(nc|asc)$'}, ...
    'gis', {"Level-3/ICE/GIS", '^GRAVIS-3_COSTG_\d+_GIS_.+\.(nc|asc)$'});
basins = ["GIS", "AIS", "rivbas"];

files = strings(1, 0); fetched = files; updated = files; skipped = files;
failed = files;
for it = unique(items, 'stable')
    if it == "basins"
        urls = basinBase + "/" + basins;
        if mirror, urls = string(fullfile(basinBase, basins)); end
        names = "basins_" + basins + ".json";
    else
        folder = joinUrl(base, spec(1).(char(it)), mirror);
        try
            names = listFolder(folder, spec(2).(char(it)), mirror, opts, hopt);
            if isempty(names)
                error('shLowLevel:downloadData:noGravISFiles', ...
                    'no file matching %s in %s', spec(2).(char(it)), folder);
            end
        catch err
            failed(end+1) = it + " (" + string(err.identifier) + "): " ...
                + err.message; %#ok<AGROW>
            continue
        end
        if mirror
            urls = string(fullfile(folder, names));
        else
            urls = folder + "/" + names;
        end
    end
    for k = 1:numel(names)
        fp = string(fullfile(dest, names(k)));
        present = isfile(fp);
        if present && ~opts.Update
            skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
            continue
        end
        if ~opts.Quiet
            fprintf('  %s GravIS %s ...\n', ternary(present, 'updating', ...
                'fetching'), names(k));
        end
        tmpf = fp + ".part";
        try
            if mirror
                if ~isfile(urls(k))
                    error('shLowLevel:downloadData:mirrorMissing', ...
                        'not in mirror: %s', urls(k));
                end
                copyfile(urls(k), tmpf);
            else
                webFetch(urls(k), tmpf, opts.Timeout, opts.Proxy, hopt{:});
            end
            verifyProduct(tmpf, names(k));          % verify BEFORE swap
        catch err
            if isfile(tmpf), delete(tmpf); end
            if present
                warning('shLowLevel:downloadData:updateFailed', '%s: %s', ...
                    names(k), err.message);
                skipped(end+1) = fp; files(end+1) = fp; %#ok<AGROW>
            else
                failed(end+1) = names(k) + " (" + string(err.identifier) ...
                    + "): " + err.message; %#ok<AGROW>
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
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'dest', dest, 'source', base);
end

function u = joinUrl(base, sub, mirror)
if mirror
    u = string(fullfile(base, sub));
else
    u = base + "/" + sub;
end
end

function names = listFolder(folder, pattern, mirror, opts, hopt)
%LISTFOLDER The file names in FOLDER that match PATTERN, sorted.
if mirror
    if ~isfolder(folder)
        error('shLowLevel:downloadData:mirrorMissing', 'not in mirror: %s', folder);
    end
    d = dir(folder);
    cand = string({d(~[d.isdir]).name});
else
    tmp = string(tempname) + ".html";
    c = onCleanup(@() deleteIf(tmp));
    webFetch(folder + "/", tmp, opts.Timeout, opts.Proxy, hopt{:});
    tok = regexp(fileread(tmp), 'href="([^"?/][^"/]*)"', 'tokens');
    cand = string(cellfun(@(t) t{1}, tok, 'UniformOutput', false));
end
cand = cand(~cellfun(@isempty, regexp(cellstr(cand), pattern, 'once')));
names = reshape(sort(unique(cand)), 1, []);
end

function verifyProduct(f, name)
%VERIFYPRODUCT Refuse what is not the product: an empty file, an HTML error
%   page under a data name, an unreadable netCDF, GeoJSON or gzip.
d = dir(f);
if isempty(d) || d.bytes == 0
    error('shLowLevel:downloadData:badGravISFile', '%s arrived empty.', name);
end
% raw bytes: a char read would pass them through the file encoding
fid = fopen(f, 'r'); head = double(fread(fid, 512, '*uint8')'); fclose(fid);
starts = @(m) numel(head) >= numel(m) && isequal(head(1:numel(m)), m);
if endsWith(name, [".nc", ".gz"])
    % binary products: netCDF magic ("CDF" classic, 0x89 "HDF" netCDF-4),
    % gzip 1f 8b - all three read from the GravIS files on 2026-12-01
    ok = (endsWith(name, ".nc") && (starts(double('CDF')) || ...
        starts([137 72 68 70]))) || (endsWith(name, ".gz") && starts([31 139]));
    if endsWith(name, ".nc") && ok
        ncinfo(char(f));                      % the header must parse
    end
else
    ok = ~startsWith(strtrim(char(head)), '<');   % not an HTML page
    if ok && endsWith(name, ".json")
        try
            g = jsondecode(fileread(f));
            ok = isstruct(g) && isfield(g, 'features');
        catch
            ok = false;
        end
    end
end
if ~ok
    error('shLowLevel:downloadData:badGravISFile', ...
        '%s is not a valid %s file (an error page or a truncated transfer).', ...
        name, extOf(name));
end
end

function e = extOf(name)
[~, ~, e] = fileparts(char(name));
end

function deleteIf(f)
if isfile(f), delete(f); end
end

function s = ternary(tf, a, b)
if tf, s = a; else, s = b; end
end
