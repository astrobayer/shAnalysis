function [files, archive] = seriesFiles(folder, varargin)
%SERIESFILES The files of a series folder, the members of its archives included.
%
%   FILES = shLowLevel.seriesFiles(FOLDER) returns the full paths of the
%   files in FOLDER whose names match "*.gfc*", and of the files matching
%   it inside every archive in FOLDER (*.zip, *.tgz, *.tar.gz), as one
%   column sorted by file name. A series is kept as it was downloaded
%   (docs/DATA_POOL.md section 2): its single .gfc files, the series'
%   .zip archive that ICGEM serves, or both. Nothing has to be unpacked,
%   renamed or sorted; shSeries.read, shSeries.fromFolder and the chains
%   that read a series folder list it through this function.
%   FILES = shLowLevel.seriesFiles([FOLDER1, FOLDER2, ...]) lists several
%   folders as one (v12.0.0), e.g. the two ITSG release folders
%   shLowLevel.dataLocation("SeriesFolder") returns: each is listed as
%   above, and the files of all of them are sorted by name together.
%   Nothing is dropped here; shSeries.fromFolder decides about an epoch
%   two folders both hold.
%   A file that lies in FOLDER itself wins over an archive member of
%   the same name in that folder (v12.2.0): shLowLevel.downloadData
%   (..., Update = "new") adds the months a series gained since its
%   archive as single files, and a name both hold is listed once.
%   [FILES, ARCHIVE] = shLowLevel.seriesFiles(FOLDER) also says where
%   each file came from: the archive's path, or "" for a file that lies
%   in FOLDER itself.
%
%   An archive is extracted on first use and reused while it is
%   unchanged: its size and date are kept in the file .archive-stamp in
%   the cache folder, and a changed archive is extracted again. Archives
%   inside an archive are extracted where they lie, until none is left.
%   The cache is fullfile(tempdir, "astrobayer-cache", "shAnalysis",
%   <the archive's path>) unless DataPool names the pool the archive
%   lies in: then it is <pool>/cache/shAnalysis/<path of the archive
%   below the pool>/ (and tempdir again where that is not writable or
%   the archive is not below the pool). No pool is looked up (v13.0.0).
%   Nothing is ever written into FOLDER. Members are found by name,
%   anywhere in the extracted tree, so the archive's own folder layout
%   does not matter. Only FOLDER itself is listed, not its sub-folders;
%   an archive is never returned as a file, and neither are hidden files
%   (a name starting with ".") or provenance sidecars
%   (*.provenance.json).
%
%   Inputs
%     folder  (1,K) string  the series folder, or several (v12.0.0);
%                           ABSOLUTE paths (v13.0.0)
%
%   Options
%     Pattern ("*.gfc*")  (1,1) string  dir() pattern for the file names,
%                         in FOLDER and inside its archives
%     DataPool ("")       (1,1) string  the pool the cache lies in, an
%                         absolute path; empty: the cache is below tempdir
%
%   Outputs
%     files    (F,1) string  full paths, sorted by file name; strings(0,1)
%                            when nothing matches
%     archive  (F,1) string  per file the archive it was extracted from,
%                            "" for a file in FOLDER itself
%
%   Example
%     a = shLowLevel.downloadData("icgem", "COST-G_RL02", ...
%         DataPool = "E:/DATAPOOL");                   % the series' archive
%     f = shLowLevel.seriesFiles(fileparts(a(1)));     % its folder below series/
%     ts = shSeries.read(f);
%
%   Error identifiers
%     shLowLevel:seriesFiles:noFolder
%         FOLDER (or one of the folders) is not a folder
%     shLowLevel:seriesFiles:pathNotAbsolute
%         FOLDER (or one of the folders) or DataPool is not an absolute
%         path
%     shLowLevel:seriesFiles:badArchive
%         an archive in FOLDER cannot be extracted: corrupt or truncated
%         (download it again), or neither the pool's cache nor tempdir
%         can be written; the message names the archive and the cause
%
%   See also shSeries.read, shSeries.fromFolder, shLowLevel.downloadData,
%   shLowLevel.dataCatalogue
%
%   Developed by Matthias Weigelt with the help of Claude, 2026-12-01
%   (v9.3.0); folder lists 2026-12-09 (v12.0.0); a single file wins over
%   an archive member of its name 2026-12-10 (v12.2.0); absolute paths,
%   no pool looked up, by Claude (Fable 5.2), 2026-12-11 14:40 UTC
%   (v13.0.0).
arguments
    folder (1,:) string {mustBeNonempty}
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("seriesFiles", string.empty, varargin);
for fo = [folder, opts.DataPool(strlength(opts.DataPool) > 0)]
    if ~isAbsPath(fo)
        error('shLowLevel:seriesFiles:pathNotAbsolute', ...
            ['"%s" is not an absolute path. A series folder (and DataPool) ' ...
             'is named by its full path; nothing is looked up.'], fo);
    end
end
for fo = folder
    if ~isfolder(fo)
        error('shLowLevel:seriesFiles:noFolder', 'Not a folder: %s', fo);
    end
end
pool = opts.DataPool;           % "": the cache is below tempdir
files = strings(0, 1); archive = strings(0, 1);
for fo = folder
    [f, a] = oneFolder(fo, opts.Pattern, pool);
    files = [files; f]; %#ok<AGROW>
    archive = [archive; a]; %#ok<AGROW>
end
names = regexprep(files, '^.*[\\/]', '');
keep = ~startsWith(names, ".") & ~endsWith(names, ".provenance.json");
files = files(keep); archive = archive(keep); names = names(keep);
[~, ord] = sort(names);
files = files(ord); archive = archive(ord);
end

function [files, archive] = oneFolder(folder, pattern, pool)
% the files of one folder and of its archives, unsorted
files = listed(dir(fullfile(char(folder), char(pattern))));
files = files(~isArchive(files));
archive = strings(numel(files), 1);
loose = regexprep(files, '^.*[\\/]', '');
inDir = listed(dir(char(folder)));
arch = inDir(isArchive(inDir));
for k = 1:numel(arch)
    c = extractArchive(arch(k), pool);
    m = listed(dir(fullfile(char(c), '**', char(pattern))));
    m = m(~isArchive(m));
    % a single file of the folder wins over a member of its name
    m = m(~ismember(regexprep(m, '^.*[\\/]', ''), loose));
    files = [files; m]; %#ok<AGROW>
    archive = [archive; repmat(arch(k), numel(m), 1)]; %#ok<AGROW>
end
end

function p = listed(d)
% the files of a dir() listing as a column of full paths
d = d(~[d.isdir]);
p = strings(numel(d), 1);
for k = 1:numel(d)
    p(k) = string(fullfile(d(k).folder, d(k).name));
end
end

function tf = isArchive(p)
tf = endsWith(lower(p), [".zip", ".tgz", ".tar.gz"]);
end

function c = extractArchive(arch, pool)
% the cache folder holding ARCH's members, extracted now if needed
s = dir(char(arch));
stamp = sprintf('%d %.10f', s(1).bytes, s(1).datenum);
rel = belowPool(arch, pool);
cands = strings(1, 0);
if strlength(rel) > 0
    cands(end+1) = string(fullfile(char(pool), 'cache', 'shAnalysis', char(rel)));
else
    rel = absoluteRel(arch);
end
cands(end+1) = string(fullfile(tempdir, 'astrobayer-cache', 'shAnalysis', char(rel)));
for j = 1:numel(cands)
    c = cands(j);
    mk = fullfile(char(c), '.archive-stamp');
    if isfile(mk) && strtrim(string(fileread(mk))) == string(stamp)
        return                                  % unchanged: reuse
    end
    if ~writable(c), continue; end
    rmdir(char(c), 's');                        % a stale or partial extraction
    mkdir(char(c));
    try
        unpack(arch, c);
        nested(c);
    catch err
        if isfolder(c), rmdir(char(c), 's'); end
        error('shLowLevel:seriesFiles:badArchive', ...
            'Cannot open the archive %s (%s). Download it again.', ...
            arch, err.message);
    end
    fid = fopen(mk, 'w');
    fprintf(fid, '%s\n', stamp);
    fclose(fid);                                % written last: complete
    return
end
error('shLowLevel:seriesFiles:badArchive', ...
    'Cannot extract the archive %s: no writable cache (tried %s).', ...
    arch, strjoin(cands, ', '));
end

function rel = belowPool(arch, pool)
% ARCH's path below POOL, "/"-separated; "" when it is not below it
rel = "";
if strlength(pool) == 0, return; end
a = replace(arch, "\", "/");
p = strip(replace(pool, "\", "/"), "right", "/");
if startsWith(normPath(a), normPath(p) + "/")
    rel = extractAfter(a, strlength(p) + 1);
end
end

function rel = absoluteRel(arch)
% an absolute path as a relative one: no drive colon, no leading "/"
rel = replace(arch, "\", "/");
rel = regexprep(rel, '^([A-Za-z]):', '$1');
rel = strip(rel, "left", "/");
end

function tf = writable(c)
% C can be created and written (a probe file, removed again)
tf = false;
[ok, ~] = mkdir(char(c));
if ~ok, return; end
fid = fopen(fullfile(char(c), '.write-probe'), 'w');
if fid < 0, return; end
fclose(fid);
delete(fullfile(char(c), '.write-probe'));
tf = true;
end

function unpack(arch, dest)
if endsWith(lower(arch), ".zip")
    unzip(char(arch), char(dest));
else
    untar(char(arch), char(dest));             % .tgz, .tar.gz
end
end

function nested(c)
% extract the archives an archive held, where they lie, until none is left
done = strings(0, 1);
while true
    p = [listed(dir(fullfile(char(c), '**', '*.zip'))); ...
         listed(dir(fullfile(char(c), '**', '*.tgz'))); ...
         listed(dir(fullfile(char(c), '**', '*.tar.gz')))];
    p = p(~ismember(p, done));
    if isempty(p), return; end
    for k = 1:numel(p)
        unpack(p(k), fileparts(p(k)));
        done(end+1, 1) = p(k); %#ok<AGROW>
    end
end
end
