function [L, lines] = downloadList(opts)
%DOWNLOADLIST The files to download by hand, where each goes, and which are missing.
%
%   L = shLowLevel.downloadList() returns the toolbox's download list,
%   docs/downloadList.csv, one row per file to download: its URL, the
%   folder of the data pool it belongs in, the full path that folder has
%   on this machine, and whether the pool holds it already. The list is
%   written from the servers' own listings by
%   tools/dev/make_download_list.py and shipped with each release; it is
%   how the data are got when a server refuses automated downloads,
%   ICGEM above all (v12.4.0). Nothing is downloaded here, and no server
%   is asked: the list says what the servers held when it was written.
%   [L, LINES] = shLowLevel.downloadList() also returns, per missing
%   row, one line "<url> -> <full target folder>[/<file>]", the form to
%   work through by hand.
%   shLowLevel.downloadList(..., Write = FILE) writes the missing rows to
%   FILE, one per line, tab-separated: URL, target folder, file name (""
%   for an archive or a folder). A download manager or a short script
%   can read it, e.g. on Linux or Git Bash
%     while IFS=$'\t' read -r u d f; do mkdir -p "$d"; ...; done < FILE
%
%   What a row is, by its kind:
%     "file"     save the file at url as <target>/<file>
%     "archive"  an ICGEM series archive (.zip): save it into <target>
%                under the name the server gives it and leave it packed -
%                the readers open it themselves (docs/DATA_POOL.md
%                section 2)
%     "folder"   every file of the server folder at url into <target>
%                (the ITSG daily solutions, one row per year)
%   Where a row goes follows the downloadData lanes and dataCatalogue:
%   GravityField/TN, DDK, loveNumbers, GravIS, mascon;
%   GravityField/series/itsg/<release>/... as on the ITSG server;
%   GravityField/series/<tag> for an ICGEM series, whose variants that
%   share its file names (other degrees, DDK-filtered) go to
%   series/<tag>/<variant>, where the readers look only when pointed at;
%   GravityField/series/GAX/<series tag>/<product> for GAX.
%
%   A row counts as present when its target holds what the row brings:
%   the file of a "file" row; for an "archive" row any archive (*.zip,
%   *.tgz, *.tar.gz) or any *.gfc* file directly in the target, since
%   the server's archive name is not known before the download; for a
%   "folder" row any file in the target. An "archive" or "folder" row
%   that is present can still miss months the server added since: the
%   list was written on one day. Without a pool nothing is present and
%   the targets are written <pool>/<folder>.
%
%   Options
%     Product (strings(1,0))  (1,:) string  only these products, by the
%                     dataCatalogue id: "tn", "ddk", "loveNumbers",
%                     "itsgMonthly", "itsgDaily", "itsgSinex",
%                     "itsgBackground", "icgemSeries", "gax", "gravis",
%                     "mascon"; empty: every product
%     Set ("")        (1,1) string  only rows whose set contains this
%                     text, e.g. "ITSG-Grace2018" or "CSR Release 06"
%                     (case ignored); empty: every set
%     Missing (false) (1,1) logical  only the rows the pool lacks
%     Write ("")      (1,1) string  file to write the missing rows to;
%                     empty: none written
%     DataPool ("")   (1,1) string  the pool root; empty:
%                     shLowLevel.dataPool(Probe = true)
%     List ("")       (1,1) string  the list to read; empty: the
%                     toolbox's docs/downloadList.csv
%
%   Outputs
%     L      (R,9) table  one row per download, variables
%              product  (string)   the dataCatalogue id
%              set      (string)   release, series or variant
%              kind     (string)   "file", "archive" or "folder"
%              url      (string)   the address to download
%              folder   (string)   the folder below the pool, "/"-separated
%              file     (string)   the name to save as; "" for an archive
%                                  or a folder
%              note     (string)   what else to know
%              target   (string)   the full target folder on this
%                                  machine; "<pool>/<folder>" with no pool
%              present  (logical)  the pool holds it, as above
%     lines  (1,M) string  the missing rows, "<url> -> <target>"
%
%   Example
%     L = shLowLevel.downloadList(Product = "icgemSeries", Missing = true);
%     L(:, ["set" "url" "target"])
%     shLowLevel.downloadList(Product = ["tn" "ddk"], Missing = true, ...
%         Write = fullfile(tempdir, "todo.tsv"));
%
%   Error identifiers
%     shLowLevel:downloadList:noList
%         the list file does not exist
%     shLowLevel:downloadList:badList
%         the list file lacks a column the list must have
%
%   See also shLowLevel.dataCatalogue, shLowLevel.downloadData,
%   shLowLevel.dataPool, shLowLevel.seriesFiles
%
%   Developed by Matthias Weigelt with the help of Claude, 2026-12-11
%   (v12.4.0).
arguments
    opts.Product (1,:) string {mustBeMember(opts.Product, ["tn", "ddk", ...
        "loveNumbers", "itsgMonthly", "itsgDaily", "itsgSinex", ...
        "itsgBackground", "icgemSeries", "gax", "gravis", "mascon"])} ...
        = strings(1, 0)
    opts.Set (1,1) string = ""
    opts.Missing (1,1) logical = false
    opts.Write (1,1) string = ""
    opts.DataPool (1,1) string = ""
    opts.List (1,1) string = ""
end
file = opts.List;
if strlength(file) == 0
    root = fileparts(fileparts(mfilename('fullpath')));
    file = string(fullfile(root, 'docs', 'downloadList.csv'));
end
if ~isfile(file)
    error('shLowLevel:downloadList:noList', ...
        'No download list at %s.', file);
end
L = readList(file);
if ~isempty(opts.Product)
    L = L(ismember(L.product, opts.Product), :);
end
if strlength(opts.Set) > 0
    L = L(contains(L.set, opts.Set, 'IgnoreCase', true), :);
end
pool = opts.DataPool;
if strlength(pool) == 0
    pool = shLowLevel.dataPool(Probe = true);
end
n = height(L);
target = strings(n, 1);
present = false(n, 1);
for k = 1:n
    parts = split(L.folder(k), "/");
    if strlength(pool) == 0
        target(k) = "<pool>/" + L.folder(k);
        continue;
    end
    target(k) = string(fullfile(char(pool), parts{:}));
    present(k) = isPresent(L.kind(k), target(k), L.file(k));
end
L.target = target;
L.present = present;
if opts.Missing
    L = L(~L.present, :);
end
miss = L(~L.present, :);
lines = strings(1, height(miss));
for k = 1:height(miss)
    to = miss.target(k);
    if strlength(miss.file(k)) > 0
        to = to + "/" + miss.file(k);
    end
    lines(k) = miss.url(k) + " -> " + to;
end
if strlength(opts.Write) > 0
    txt = miss.url + sprintf('\t') + miss.target + sprintf('\t') + miss.file;
    fid = fopen(opts.Write, 'w', 'n', 'UTF-8');
    closer = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', txt);
    clear closer
end
end

function L = readList(file)
%READLIST The CSV as a table of strings, "" where a field is empty.
need = ["product", "set", "kind", "url", "folder", "file", "note"];
o = detectImportOptions(file, 'FileType', 'text', 'Delimiter', ',', ...
    'TextType', 'string');
if ~all(ismember(need, string(o.VariableNames)))
    error('shLowLevel:downloadList:badList', ...
        'The download list %s lacks a column of: %s.', file, ...
        strjoin(need, ', '));
end
o = setvartype(o, o.VariableNames, 'string');
o.SelectedVariableNames = cellstr(need);
L = readtable(file, o);
for v = need
    x = L.(v);
    x(ismissing(x)) = "";
    L.(v) = x;
end
end

function tf = isPresent(kind, target, name)
%ISPRESENT Whether TARGET holds what a row of KIND brings.
tf = false;
if ~isfolder(target), return; end
switch kind
    case "file"
        tf = isfile(fullfile(char(target), char(name)));
    case "archive"
        for pat = ["*.zip", "*.tgz", "*.tar.gz", "*.gfc*"]
            d = dir(fullfile(char(target), char(pat)));
            if any(~[d.isdir]), tf = true; return; end
        end
    otherwise
        d = dir(char(target));
        tf = any(~[d.isdir]);
end
end
