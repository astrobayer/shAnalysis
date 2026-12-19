function [C, lines] = dataCatalogue(varargin)
%DATACATALOGUE Every product shAnalysis reads: where to get it and where it goes.
%
%   C = shLowLevel.dataCatalogue() returns one row per product of
%   <pool>/GravityField (docs/DATA_POOL.md section 6.1, the same table):
%   what it is, the page or folder to download it from, which files, the
%   folder below the pool, its licence, and whether it is already there.
%   Every file stays as it was downloaded (docs/DATA_POOL.md section 2,
%   v9.3.0): nothing is unpacked or renamed, an ICGEM series may be its
%   .zip archive, which the readers open themselves. The setup downloads nothing (v8.0.0): you
%   download the files and place them, by hand or with
%   shLowLevel.downloadData (v9.1.0, which writes into these folders;
%   GravIS, the Love numbers and CSR's mascons since v9.2.0);
%   setup_shAnalysis prints this catalogue so you know where.
%   [C, LINES] = shLowLevel.dataCatalogue() also returns the printed
%   form, one string per line: a head line naming the pool, a line on
%   the format (every file as downloaded) and on shLowLevel.downloadData,
%   then per product "[ok]" with its folder, or "[missing]" with "from",
%   "file" and "to" lines. Without DataPool no folder is inspected
%   (v13.0.0: no pool is looked up): every product is listed as
%   "[product]" with the same three lines, its folder written <pool>/...
%
%   A product counts as there when its folder holds at least one file
%   matching one of the product's patterns (searched below the folder
%   too). A folder with placeholders (<release>, <a|b>, v12.0.0: the
%   ITSG products in the server's layout) counts a file only in a folder
%   of that shape: <a|b> is one of the names, <word> any one folder. An
%   optional product that is missing is no fault: nothing ever fails
%   because data are absent.
%
%   Options
%     DataPool ("")  (1,1) string  the pool root to inspect, an
%                    absolute path of an existing folder; empty: nothing
%                    is inspected, every product is listed with present
%                    false and its folder written <pool>/...
%
%   Outputs
%     C    (P,1) struct  one per product, fields
%            id       (1,1) string  short key, e.g. "tn", "ddk"
%            name     (1,1) string  the product
%            folder   (1,1) string  the folder below the pool, "/"-separated
%            from     (1,1) string  the landing page or server folder
%            files    (1,1) string  which files, as named upstream
%            pattern  (1,1) string  the dir() pattern(s) that mark it
%                                   present, ";"-separated
%            unpack   (1,1) string  what to do after the download; ""
%                                   for every product since v9.3.0 (kept
%                                   as downloaded), the field stays
%            licence  (1,1) string  the producer's terms
%            path     (1,1) string  the full folder (for a folder with
%                                   placeholders the one above the
%                                   first); "" with no pool
%            present  (1,1) logical true when a matching file is there
%     lines  (1,:) string  the printed catalogue
%
%   Error identifiers
%     shLowLevel:dataCatalogue:pathNotAbsolute
%         DataPool is not an absolute path
%     shLowLevel:dataCatalogue:poolNotFolder
%         DataPool is not an existing folder (nothing is created)
%
%   Example
%     [C, lines] = shLowLevel.dataCatalogue(DataPool = "E:/DATAPOOL");
%     fprintf('%s\n', lines);
%     C([C.present]).name
%
%   See also setup_shAnalysis, shLowLevel.dataPool, shLowLevel.dataFolder,
%   shLowLevel.dataLocation
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-29 (v8.0.0); files as downloaded 2026-12-01 (v9.3.0); the
%   ITSG server layout 2026-12-09 (v12.0.0); the SINEX folder per degree
%   2026-12-09 (v12.1.1); GAX per release series 2026-12-10 (v12.2.0);
%   no pool looked up, by Claude (Fable 5.2), 2026-12-11 14:40 UTC
%   (v13.0.0).
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("dataCatalogue", string.empty, varargin);
pool = opts.DataPool;
if strlength(pool) > 0 && ~isAbsPath(pool)
    error('shLowLevel:dataCatalogue:pathNotAbsolute', ...
        'DataPool "%s" is not an absolute path.', pool);
end
if strlength(pool) > 0 && ~isfolder(pool)
    error('shLowLevel:dataCatalogue:poolNotFolder', ...
        ['DataPool "%s" is not an existing folder. Nothing is created: ' ...
         'make the folder, or name the pool you have.'], pool);
end
P = products();
C = repmat(struct('id', "", 'name', "", 'folder', "", 'from', "", ...
    'files', "", 'pattern', "", 'unpack', "", 'licence', "", ...
    'path', "", 'present', false), size(P, 1), 1);
for k = 1:size(P, 1)
    r = C(k);
    v = num2cell(P(k, :));               % string scalars, not char
    [r.id, r.name, r.folder, r.from, r.files, r.pattern, r.unpack, ...
        r.licence] = v{:};
    C(k) = r;
end
for k = 1:numel(C)
    if strlength(pool) == 0, continue; end
    folder = C(k).folder;
    others = strings(1, 0); shape = "";
    if contains(folder, "<")
        % a folder with placeholders: a file counts only in a folder of
        % that shape below the part before the first one (v12.0.0)
        shape = "^" + templateRegex("<" + extractAfter(folder, "/<")) + "$";
        folder = extractBefore(folder, "/<");
        if C(k).id == "icgemSeries"
            % one folder per series: any series folder but the ones the
            % other rows own counts
            others = ["itsg", "GAX"];
            shape = "";
        end
    end
    parts = split(folder, "/");
    r = C(k);
    r.path = string(fullfile(char(pool), parts{:}));
    if isfolder(r.path)
        d = [];
        for pat = split(r.pattern, ";")'
            d = [d; dir(fullfile(char(r.path), '**', char(strip(pat))))]; %#ok<AGROW>
        end
        d = d(~[d.isdir]);
        if ~isempty(others) && ~isempty(d)
            rel = extractAfter(string({d.folder}), strlength(r.path) + 1);
            top = extractBefore(rel + filesep, filesep);
            d = d(~ismember(top, others) & strlength(rel) > 0);
        end
        if strlength(shape) > 0 && ~isempty(d)
            rel = replace(extractAfter(string({d.folder}), ...
                strlength(r.path) + 1), filesep, "/");
            d = d(~cellfun('isempty', regexp(cellstr(rel), char(shape), 'once')));
        end
        r.present = ~isempty(d);
    end
    C(k) = r;
end
if nargout > 1
    lines = render(C, pool);
end
end

function c = products()
% one row per product: id, name, folder, from, files, pattern, unpack,
% licence
% the catalogue: docs/DATA_POOL.md section 6.1 says the same, and
% testContract/testDataCatalogueMatchesDataPoolMd keeps the two in step
itsg = "https://ftp.tugraz.at/pub/ITSG/GRACE/";
c = row("tn", "TN-13 geocenter and TN-14 C20/C30", "GravityField/TN", ...
    "https://isdc-data.gfz.de/grace-fo/DOCUMENTS/TECHNICAL_NOTES/", ...
    "TN-13_GEOC_<CSR|GFZ|JPL>_RL06.3.txt, TN-14_C30_C20_SLR_GSFC.txt", ...
    "TN-1*.txt", "", "public technical notes of GFZ, CSR, JPL, NASA GSFC");
c(end+1, :) = row("ddk", "DDK1-DDK8 decorrelation filters", "GravityField/DDK", ...
    "https://github.com/strawpants/GRACE-filter/tree/master/data/DDK", ...
    "Wbd_2-120.a_<1d14|1d13|1d12|5d11|1d11|5d10|1d10|5d9>p_4 (DDK1..DDK8, 9.8 MB each)", ...
    "Wbd_2-120.a_*", "", "MIT (R. Rietbroek)");
c(end+1, :) = row("itsgMonthly", "ITSG-Grace2018 and ITSG-Grace_operational monthly", ...
    "GravityField/series/itsg/<ITSG-Grace2018|ITSG-Grace_operational>/monthly/monthly_n<60|96|120>", ...
    itsg + "<ITSG-Grace2018|ITSG-Grace_operational>/monthly/monthly_n<60|96|120>/", ...
    "ITSG-Grace*_n<nmax>_<yyyy-mm>.gfc (~0.45 MB a month at n96)", ...
    "*.gfc", "", "TU Graz; cite ITSG-Grace2018 / ITSG-Grace_operational");
c(end+1, :) = row("itsgDaily", "ITSG daily Kalman solutions", ...
    "GravityField/series/itsg/<release>/daily_kalman/daily_n40/<yyyy>", ...
    itsg + "<release>/daily_kalman/daily_n40/<yyyy>/", ...
    "<release>_Kalman_n40_<yyyy-mm-dd>.gfc", "*.gfc", "", "TU Graz");
c(end+1, :) = row("itsgSinex", "ITSG monthly normal equations (SINEX)", ...
    "GravityField/series/itsg/<release>/monthly/normals_SINEX/monthly_n<96|120>", ...
    itsg + "<release>/monthly/normals_SINEX/monthly_n<96|120>/", ...
    "<release>_n<96|120>_<yyyy-mm>.snx.gz (0.46 GB a month at n96, 1.1 GB at n120; readSINEX reads the .gz)", ...
    "*.snx*", "", "TU Graz");
c(end+1, :) = row("itsgBackground", "ITSG monthly-mean background models", ...
    "GravityField/series/itsg/<release>/monthly/monthly_background", ...
    itsg + "<release>/monthly/monthly_background/", ...
    "model_<name>_<yyyy-mm>.gfc (12 models a month, up to 0.9 MB each)", "*.gfc", "", "TU Graz");
c(end+1, :) = row("icgemSeries", "ICGEM time-variable series (COST-G, CSR, GFZ, JPL, HLSST, Swarm, ...)", ...
    "GravityField/series/<group_center_series>", "https://icgem.gfz.de/series", ...
    "the series' .zip archive as downloaded, or its monthly .gfc files; one folder per series", ...
    "*.gfc;*.zip", "", "the producing centre's (ICGEM lists it)");
c(end+1, :) = row("gax", "AOD1B GAA/GAB/GAC/GAD monthly means of each release series", ...
    "GravityField/series/GAX/<series tag>/<GAA|GAB|GAC|GAD>", ...
    "https://icgem.gfz.de/getseries/<series path>/GAX_products/<GAA|GAB|GAC|GAD>", ...
    "the product's .zip archive as downloaded (e.g. CSR_CSR-Release-06_GAX_products_GAD.zip), or its GA?-2_*.gfc files; one folder per release series and product (CSR's carry GAC and GAD only)", ...
    "*.gfc;*.zip", "", "GFZ (AOD1B), as each centre's release carries it");
c(end+1, :) = row("static", "ICGEM static models", "GravityField/static", ...
    "https://icgem.gfz.de/tom_longtime", "<model>.gfc", "*.gfc", "", ...
    "the producing centre's (ICGEM lists it)");
c(end+1, :) = row("loveNumbers", "load and deformation Love numbers (GROOPS set)", ...
    "GravityField/loveNumbers", "https://ftp.tugraz.at/pub/ITSG/groops/data/loading/", ...
    "loadLoveNumbers_*.txt, deformationLoveNumbers_*.txt (readLoveNumbers reads both)", ...
    "*LoveNumbers*.txt", "", "GROOPS / TU Graz");
c(end+1, :) = row("gravis", "GravIS auxiliary products, basins, TWS grid", ...
    "GravityField/GravIS", "https://gravis.gfz.de (and isdc-data.gfz.de/grace/GravIS/)", ...
    "the Level-2B aux files, basin GeoJSON, TWS netCDF", "*", "", ...
    "CC BY 4.0 (GFZ)");
c(end+1, :) = row("mascon", "mascon products", "GravityField/mascon", ...
    "CSR (no login), GSFC, JPL PO.DAAC (Earthdata login)", ...
    "the product's .nc; readMascon reads the first by name", "*.nc", "", ...
    "the producing centre's");
end

function rx = templateRegex(t)
% a folder template as a regular expression: <a|b> one of the names,
% <word> any one folder name, everything else literal
parts = regexp(char(t), '<[^>]*>', 'split');
ph = regexp(char(t), '<([^>]*)>', 'tokens');
rx = string(regexptranslate('escape', parts{1}));
for j = 1:numel(ph)
    p = string(ph{j}{1});
    if contains(p, "|")
        alt = split(p, "|");
        rx = rx + "(" + strjoin(string(regexptranslate('escape', cellstr(alt))), "|") + ")";
    else
        rx = rx + "[^/]+";
    end
    rx = rx + string(regexptranslate('escape', parts{j + 1}));
end
end

function r = row(varargin)
r = string(varargin);
end

function L = render(C, pool)
% a head line naming the pool, two lines on format and download, then per
% product "[ok] name path", or "[missing]" ("[product]" when no pool was
% given, so nothing was inspected) with the from / file / to lines
inspected = strlength(pool) > 0;
if inspected
    L = "Data (pool " + pool + ")";
    root = pool;
else
    L = "Data (no folder inspected; setup_shAnalysis(DataPool = <absolute folder>) marks what is there)";
    root = "<pool>";
end
L(end+1) = "  format: keep every file as downloaded, under its own name - nothing is unpacked or renamed";
L(end+1) = "  or let shLowLevel.downloadData(<product>, DataPool = <folder>) fetch and place them";
mark = "[missing]";
if ~inspected, mark = "[product]"; end
for k = 1:numel(C)
    parts = split(C(k).folder, "/");
    to = string(fullfile(char(root), parts{:})) + filesep;
    if C(k).present
        L(end+1) = sprintf("  [ok]      %s   %s", C(k).name, C(k).path); %#ok<AGROW>
        continue
    end
    L(end+1) = sprintf("  %s %s", mark, C(k).name); %#ok<AGROW>
    L(end+1) = sprintf("            from  %s", C(k).from); %#ok<AGROW>
    f = C(k).files;
    if strlength(C(k).unpack) > 0, f = f + " (" + C(k).unpack + ")"; end
    L(end+1) = sprintf("            file  %s", f); %#ok<AGROW>
    L(end+1) = sprintf("            to    %s", to); %#ok<AGROW>
end
end
