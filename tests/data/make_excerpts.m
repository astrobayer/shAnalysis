function make_excerpts(sourceFolder, outFolder)
%MAKE_EXCERPTS Cut the committed test excerpts from the real products.
%
%   make_excerpts(SOURCEFOLDER) writes tests/data/excerpts/ from the files
%   in SOURCEFOLDER (the fixture set of the tag fixtures-2026-08, or the
%   same files from the products' own sources) and records each one in
%   tests/data/SOURCES.json and tests/data/excerpts/README.md: the source,
%   the original's SHA-256, the excerpt's SHA-256, the cut and the licence.
%   make_excerpts(SOURCEFOLDER, OUTFOLDER) writes somewhere else (the
%   record files still go next to OUTFOLDER's parent's SOURCES.json only
%   when OUTFOLDER is the default).
%
%   Every file keeps its upstream format and name, so the readers are
%   tested as they are. Sixteen files are copied whole; the DDK3 filter
%   (9.8 MB, degree 120) is cut to degree 30 in its own BIN format: each
%   block's leading submatrix, which is what readDDK(file, Nmax = 30)
%   returns for the full file - the realdata test
%   testRealDDKWbdBinaryFullFile pins that identity.
%
%   This script is a development tool; the tests never run it. Rerun it
%   only to change the excerpt set, and commit what it writes.
%
%   Inputs
%     sourceFolder  char/string  folder holding the original files
%     outFolder     char/string  ("") excerpt folder; default the
%                                committed tests/data/excerpts

% Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
% 2026-11-29 (v8.0.0).

arguments
    sourceFolder (1,1) string
    outFolder (1,1) string = ""
end
here = fileparts(mfilename('fullpath'));
isDefault = outFolder == "";
if isDefault, outFolder = string(fullfile(here, 'excerpts')); end
if ~isfolder(outFolder), mkdir(outFolder); end

L = list();
rec = struct('file', {}, 'source', {}, 'licence', {}, 'cut', {}, ...
    'originalSha256', {}, 'sha256', {}, 'bytes', {});
for k = 1:numel(L)
    src = fullfile(sourceFolder, L(k).file);
    assert(isfile(src), 'make_excerpts:missing', 'Not found: %s', src);
    dst = fullfile(outFolder, L(k).file);
    if L(k).cutNmax > 0
        cutWbd(src, dst, L(k).cutNmax);
        cut = sprintf('degree 2..%d of 2..120: each block''s leading submatrix, same BIN format', ...
            L(k).cutNmax);
    else
        copyfile(src, dst, 'f');
        cut = 'whole file';
    end
    d = dir(dst);
    rec(end+1) = struct('file', L(k).file, 'source', L(k).source, ... %#ok<AGROW>
        'licence', L(k).licence, 'cut', cut, ...
        'originalSha256', sha256File(src), 'sha256', sha256File(dst), ...
        'bytes', d.bytes);
end
if isDefault
    writeRecord(rec, fullfile(here, 'SOURCES.json'), fullfile(outFolder, 'README.md'));
end
fprintf('make_excerpts: %d files, %.2f MB in %s\n', numel(rec), ...
    sum([rec.bytes]) / 1e6, outFolder);
end

function L = list()
% the excerpt set: file, its source, its licence, the degree it is cut to
% (0 = copied whole)
itsg = "TU Graz (data remain the property of TU Graz; committed as test excerpts by the owner''s decision of 2026-11-29)";
tn = "GRACE/GRACE-FO Technical Notes, GFZ ISDC (public, cite the providers)";
grv = "GravIS COST-G RL02 Level-2B, GFZ Data Services (CC BY 4.0, doi:10.5880/COST-G.GRAVIS_02_L2B)";
L = struct('file', {}, 'source', {}, 'licence', {}, 'cutNmax', {});
add = @(L, f, s, l, n) [L, struct('file', f, 'source', s, 'licence', l, 'cutNmax', n)];
L = add(L, "GRAVIS-2B_GIA_ICE-6G_D_VM5a_n10_trimmed.shm", "gravis.gfz.de, trimmed to n10", grv, 0);
L = add(L, "GRAVIS-2B_GIA_ICE-6G_D_VM5a_n10_trimmed.shm.gz", "gravis.gfz.de, trimmed to n10", grv, 0);
L = add(L, "GRAVIS-2B_MEAN_n10_trimmed.shm", "gravis.gfz.de, trimmed to n10", grv, 0);
L = add(L, "ITSG-Grace2018_Kalman_n40_2008-04-15.gfc", "ftp.tugraz.at, ITSG-Grace2018 daily Kalman", itsg, 0);
L = add(L, "ITSG-Grace2018_n60_2008-04.gfc", "ftp.tugraz.at, ITSG-Grace2018 monthly", itsg, 0);
L = add(L, "ITSG-Grace2018_n96_2008-04_head12.snx", "ftp.tugraz.at, ITSG-Grace2018 SINEX, first 12 estimates", itsg, 0);
L = add(L, "ITSG-Grace_operational_n60_2025-12.gfc", "ftp.tugraz.at, ITSG-Grace_operational monthly", itsg, 0);
L = add(L, "TN-13_GEOC_CSR_RL06.3.txt", "isdc-data.gfz.de, TN-13 (CSR)", tn, 0);
L = add(L, "TN-13_GEOC_GFZ_RL06_3.txt", "isdc-data.gfz.de, TN-13 (GFZ)", tn, 0);
L = add(L, "TN-13_GEOC_JPL_RL06.3.txt", "isdc-data.gfz.de, TN-13 (JPL)", tn, 0);
L = add(L, "TN-14_C30_C20_SLR_GSFC.txt", "isdc-data.gfz.de, TN-14 (NASA GSFC)", tn, 0);
L = add(L, "Wbd_2-120.a_1d12p_4", "github.com/strawpants/GRACE-filter, DDK3", ...
    "MIT (R. Rietbroek)", 30);
L = add(L, "gravis_gis_basins.geojson", "gravis.gfz.de/basins/GIS", grv, 0);
L = add(L, "loadLoveNumbers_Gegout97.txt", "ftp.tugraz.at/pub/ITSG/groops/data/loading", ...
    "GROOPS data collection, TU Graz (committed as a test excerpt by the owner''s decision of 2026-11-29)", 0);
L = add(L, "test_static.gfc", "generated for this toolbox", "MIT (this toolbox)", 0);
L = add(L, "test_variable.gfct", "generated for this toolbox", "MIT (this toolbox)", 0);
end

function cutWbd(src, dst, nmax)
% Rewrite a v2.1 BIN BDFULLV0 file (layout as readDDK's readWbdBinary)
% with degrees Lmin..nmax: header copied, counts, Lmax, side names, block
% index and pack rewritten. Little-endian, as the released files.
fid = fopen(src, 'r', 'ieee-le'); c = onCleanup(@() fclose(fid));
head = fread(fid, 96, 'uint8=>uint8');               % marker, version, type, descr
assert(isequal(char(head(3:8)'), 'NV2.1 '), 'make_excerpts:version', ...
    'Only BIN version 2.1 is cut here.');
mi = fread(fid, 4, 'uint32'); nints = mi(1); ndbls = mi(2); nval1 = mi(3);
pval1 = fread(fid, 2, 'uint32'); pval1 = pval1(1);
nblocks = fread(fid, 1, 'int32');
intsD = fread(fid, 24 * nints, 'uint8=>uint8');
ints = fread(fid, nints, 'int32');
dblD = fread(fid, 24 * ndbls, 'uint8=>uint8');
dbls = fread(fid, ndbls, 'double');
side1 = reshape(fread(fid, 24 * nval1, 'uint8=>uint8'), 24, nval1);
blockind = fread(fid, nblocks, 'int32');
pack = fread(fid, pval1, 'double');
names = string(cellstr(reshape(char(intsD), 24, nints)'));
Lmax = ints(startsWith(names, "Lmax")); Lmin = ints(startsWith(names, "Lmin"));
assert(nmax < Lmax, 'make_excerpts:degree', 'Cut degree must be below %d.', Lmax);

keepSide = false(1, nval1); newPack = []; newInd = []; last = 0; idx0 = 0; p = 0;
for iblk = 1:nblocks
    m = floor(iblk / 2);
    sz = blockind(iblk) - last;
    M = reshape(pack(idx0 + 1:idx0 + sz^2), sz, sz);
    if m <= nmax
        k = nmax - max(Lmin, m) + 1;
        keepSide(last + (1:k)) = true;
        newPack = [newPack; reshape(M(1:k, 1:k), [], 1)]; %#ok<AGROW>
        p = p + k;
        newInd(end+1, 1) = p; %#ok<AGROW>
    end
    last = blockind(iblk); idx0 = idx0 + sz^2;
end
ints(startsWith(names, "Lmax")) = nmax;
ints(startsWith(names, "Nunknows")) = p;
ints(startsWith(names, "Nblocks")) = numel(newInd);

out = fopen(dst, 'w', 'ieee-le'); co = onCleanup(@() fclose(out));
fwrite(out, head, 'uint8');
fwrite(out, [nints; ndbls; p; 0], 'uint32');
fwrite(out, [numel(newPack); 0], 'uint32');
fwrite(out, numel(newInd), 'int32');
fwrite(out, intsD, 'uint8');
fwrite(out, ints, 'int32');
fwrite(out, dblD, 'uint8');
fwrite(out, dbls, 'double');
fwrite(out, side1(:, keepSide), 'uint8');
fwrite(out, newInd, 'int32');
fwrite(out, newPack, 'double');
end

function writeRecord(rec, jsonFile, readmeFile)
% SOURCES.json (machine-readable, read by testContract) and README.md
s = struct('schema', 2, 'folder', "tests/data/excerpts", ...
    'description', "Committed test excerpts (v8.0.0), cut by tests/data/make_excerpts.m " + ...
    "from the fixture set of the tag fixtures-2026-08. Nothing is downloaded.", ...
    'files', rec);
fid = fopen(jsonFile, 'w'); c = onCleanup(@() fclose(fid));
fprintf(fid, '%s\n', jsonencode(s, PrettyPrint = true));
clear c
fid = fopen(readmeFile, 'w'); c2 = onCleanup(@() fclose(fid));
fprintf(fid, '# shAnalysis test excerpts\n\n');
fprintf(fid, ['Cut by `tests/data/make_excerpts.m` from the fixture set of the tag ' ...
    '`fixtures-2026-08`; the machine-readable record is `tests/data/SOURCES.json`. ' ...
    'Upstream names and formats are kept. The pull-request tests read only these ' ...
    'files; nothing is downloaded. Attribution in `THIRD_PARTY_NOTICES.md`.\n\n']);
fprintf(fid, '| File | Bytes | Source | Licence | Cut | Original SHA-256 |\n');
fprintf(fid, '|---|---|---|---|---|---|\n');
for k = 1:numel(rec)
    fprintf(fid, '| `%s` | %d | %s | %s | %s | `%s` |\n', rec(k).file, rec(k).bytes, ...
        rec(k).source, rec(k).licence, rec(k).cut, rec(k).originalSha256);
end
fprintf(fid, '\nTotal: %d files, %d bytes.\n', numel(rec), sum([rec.bytes]));
end

function h = sha256File(f)
% the SHA-256 of a file, lower-case hex (base MATLAB's Java)
fid = fopen(f, 'r'); c = onCleanup(@() fclose(fid));
b = fread(fid, Inf, '*uint8');
md = java.security.MessageDigest.getInstance('SHA-256');
if ~isempty(b), md.update(typecast(b(:), 'int8')); end   % reinterpret, never saturate
d = typecast(md.digest(), 'uint8');
h = string(lower(reshape(dec2hex(d, 2)', 1, [])));
end
