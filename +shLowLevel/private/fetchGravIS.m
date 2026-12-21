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
%   Each file goes through fetchVerifySwap, the per-file step every lane
%   shares (10.7.0, C-019): skip a file on disk unless Update, fetch to
%   .part, verify, swap; a failed refresh keeps and re-checks the file.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-01 (v9.2.0).
arguments
    items (1,:) string
    opts.Dest (1,1) string = ""
    opts.DataFolder (1,1) string = ""   % <pool>/GravityField, from downloadData (v13.0.0)
    opts.BaseURL (1,1) string = ""
    opts.Timeout (1,1) double = 300
    opts.Proxy (1,1) string = ""
    opts.Update (1,1) logical = false
    opts.Quiet (1,1) logical = false
    opts.Check (1,1) logical = false
    opts.MaxTries (1,1) double
    opts.BaseDelay (1,1) double
    opts.FileID (1,1) double = -1
    opts.ShowOnScreen (1,1) logical = true
end
hopt = [{'Stream', true}, retryOptions(opts)];
dest = opts.Dest;
if strlength(dest) == 0
    dest = string(fullfile(opts.DataFolder, 'GravIS'));
end
if ~isfolder(dest) && ~opts.Check, mkdir(dest); end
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
failed = files; checks = {};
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
            if opts.Check            % v12.3.0: the item could not be listed
                checks{end+1} = checkEntry(it, "", "", ...
                    "unchecked", string(err.identifier) + ": " + ...
                    string(err.message)); %#ok<AGROW>
            end
            continue
        end
        if opts.Check
            % held files of the item's pattern the server no longer lists
            % (an older version of a product, _0001 beside _0002)
            for x = heldExtra(dest, spec(2).(char(it)), names)
                checks{end+1} = checkEntry(it, x, ...
                    string(fullfile(dest, x)), "extra", ...
                    "not in the server's listing"); %#ok<AGROW>
            end
        end
        if mirror
            urls = string(fullfile(folder, names));
        else
            urls = folder + "/" + names;
        end
    end
    for k = 1:numel(names)
        fp = string(fullfile(dest, names(k)));
        r = fetchVerifySwap(urls(k), fp, names(k), ...
            @(f) checkProductFile(f, names(k)), mirror, hopt, opts);
        if r.status == "check"            % v12.3.0: nothing downloaded
            r.check.set = it; checks{end+1} = r.check; %#ok<AGROW>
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
end
info = struct('fetched', fetched, 'updated', updated, 'skipped', skipped, ...
    'failed', failed, 'dest', dest, 'source', base, ...
    'check', {[checks{:}]});
end

function x = heldExtra(dest, pattern, listed)
% the files in DEST matching PATTERN that are not in LISTED
x = strings(1, 0);
if ~isfolder(dest), return; end
d = dir(char(dest));
h = string({d(~[d.isdir]).name});
h = h(~cellfun(@isempty, regexp(cellstr(h), pattern, 'once')));
x = reshape(setdiff(h, listed), 1, []);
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
    webFetch(folder + "/", tmp, hopt{:}, ...
        Timeout = opts.Timeout, Proxy = opts.Proxy);
    tok = regexp(fileread(tmp), 'href="([^"?/][^"/]*)"', 'tokens');
    cand = string(cellfun(@(t) t{1}, tok, 'UniformOutput', false));
end
cand = cand(~cellfun(@isempty, regexp(cellstr(cand), pattern, 'once')));
names = reshape(sort(unique(cand)), 1, []);
end

function deleteIf(f)
if isfile(f), delete(f); end
end
