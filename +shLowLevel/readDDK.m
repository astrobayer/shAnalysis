function W = readDDK(source, opts)
%READDDK Load a DDK (Kusche) anisotropic decorrelation filter.
%
%   W = shLowLevel.readDDK(SOURCE) loads a DDK filter into the toolbox's
%   order-block container, ready for shLowLevel.applyDDK / g.applyDDK /
%   ts.applyDDK. The DDK filters (Kusche 2007; Kusche et al. 2009,
%   DDK1..DDK8) are the standard published anisotropic alternative to
%   Gaussian smoothing and the usual benchmark against tvANS.
%
%   Accepted SOURCE forms:
%     "DDK1".."DDK8"       the filter's name, with DDKFolder = the
%                          absolute folder holding the released Wbd
%                          files: the file of that name is read from
%                          it. Nothing is looked up (v13.0.0): without
%                          DDKFolder a name is refused. In a data pool
%                          the folder is <pool>/GravityField/DDK
%                          (shLowLevel.dataLocation("DDKFolder")), filled
%                          by shLowLevel.downloadData("ddk", n,
%                          DataPool = POOL)
%     binary Wbd file      the released filter files (Rietbroek/Kusche
%                          'BIN' format, type BDFULLV0), e.g.
%                          Wbd_2-120.a_1d12p_4 from
%                          github.com/strawpants/GRACE-filter (MIT).
%                          Parsed natively (v2.2.1): little/big endian
%                          autodetect, versions 2.1 and >= 2.4; verified
%                          against the repository-documented pack values
%                          of Wbd_2-120.a_1d12p_4 to 4.4e-16.
%                          DDK number -> file:  DDK1=a_1d14p_4,
%                          DDK2=1d13, DDK3=1d12, DDK4=5d11, DDK5=1d11,
%                          DDK6=5d10, DDK7=1d10, DDK8=5d9.
%                          A file is named by its ABSOLUTE path, or
%                          by a bare name which() finds on the MATLAB
%                          path (v13.0.0); so are the .mat and ASCII
%                          forms.
%     .mat file / struct   container layout below (converted once via
%                          W = shLowLevel.readDDK('Wbd_...'); save ddk3.mat W)
%     ASCII file           the documented plain-text exchange layout:
%                            # header lines (ignored)
%                            block m cs n1 n2      (order, 0=C/1=S,
%                                                   degree range)
%                            <(n2-n1+1) rows of (n2-n1+1) values>
%                          repeated per block.
%
%   Options
%     Nmax ([]) non-negative integer: truncate the filter to degrees
%               <= Nmax ([] or NaN: no truncation) (leading
%               submatrix per block - identical to the reference
%               filterSH behavior for inputs with nmax below the
%               filter's Lmax). Required to apply an Lmax-120 DDK to
%               n96 series without an nmaxMismatch error.
%     DDKFolder ("")  (1,1) string  the absolute folder of the released
%               Wbd files; required for, and used only by, the name
%               form "DDK1".."DDK8"
%
%   Container layout (returned / expected in .mat):
%     W.nmax    (1,1) double
%     W.blocks  struct array: m, cs, n (row vector of degrees), M
%               (square filter matrix over those degrees, applied as
%               cFiltered(n) = M * c(n) within the order/cs block)
%     W.name    string
%
%   Degrees below the filter's Lmin (typically 2) are not stored and pass
%   through unfiltered - consistent with the reference implementation.
%
%   Claude (Fable 5), 2026-08-07 (binary support v2.2.1, same day).
%   Inputs
%     source          a DDK name ("DDK3"), a filter file (binary, .mat
%                     or ASCII) or a W struct; a folder is not accepted
%
%   Outputs
%     W  (1,1) struct  fields
%        nmax    (1,1) double  maximum degree the filter covers
%        name    (1,1) string  the path of the file read (for a name
%                form, the file it resolved to); a W struct keeps its
%                own
%        blocks  (1 x K) struct array  one per (order, cs) block (241
%                for the Lmax-120 binary files), each
%                with m (1,1 double), cs (1,1 double, 0 for C and 1
%                for S), n (1,B double, the degrees) and M (B x B
%                double, the square block matrix)
%
%   Error identifiers
%     shLowLevel:readDDK:badBinary
%         the GROOPS binary is not a readable block-diagonal matrix: the
%         endian marker, the matrix type, the Lmax metadata, a block size
%         or the pack-vector length disagrees with the header
%     shLowLevel:readDDK:badContainer
%         the W struct lacks nmax or blocks(m, cs, n, M)
%     shLowLevel:readDDK:badLine
%         an ASCII block header is not "block m cs n1 n2" with integer
%         m, cs, n1, n2 and n1 <= n2
%     shLowLevel:readDDK:badMatrixRow
%         an ASCII block row does not have the block's number of values
%     shLowLevel:readDDK:badSource
%         SOURCE is neither a W struct, a .mat file nor an ASCII file, or
%         it is a DDK name outside DDK1..DDK8 (e.g. "DDK9") that is not
%         a file
%     shLowLevel:readDDK:emptyMat
%         the .mat file holds no variable
%     shLowLevel:readDDK:fileNotFound
%         the file does not exist or cannot be opened
%     shLowLevel:readDDK:noData
%         the ASCII file holds no block
%     shLowLevel:readDDK:noDDKFolder
%         a DDK name was given without DDKFolder: nothing looks the
%         folder up, give DDKFolder = <absolute folder> or the file itself
%     shLowLevel:readDDK:notInPool
%         the named DDK file is not in DDKFolder; fetch it with
%         shLowLevel.downloadData("ddk", n, DataPool = POOL) (v8.0.0,
%         was notFetched)
%     shLowLevel:readDDK:pathNotAbsolute
%         SOURCE (a file) is neither an absolute path nor a bare name
%         on the MATLAB path, or DDKFolder (a folder) is not absolute
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5);
%   absolute paths and DDKFolder by Claude (Fable 5.2), 2026-12-11
%   14:40 UTC (v13.0.0).
arguments
    source
    opts.Nmax double {mustBeScalarOrEmpty, mustBeNmaxOrNone} = []
    opts.DDKFolder (1,1) string = ""
end
if isscalar(opts.Nmax) && isnan(opts.Nmax)
    opts.Nmax = [];                    % NaN: no truncation, like []
end
rejectUnknownDDKName(source);
if (ischar(source) || isstring(source)) && ...
        ~isempty(regexp(char(source), '^[Dd][Dd][Kk][1-8]$', 'once'))
    W = readDDKByName(char(source), opts.Nmax, opts.DDKFolder);
    return
end
if (ischar(source) || isstring(source)) && isscalar(string(source))
    [source, isOk] = resolveDataFile(source);
    if ~isOk
        error('shLowLevel:readDDK:pathNotAbsolute', ...
            ['"%s" is neither an absolute path nor a file name found on ' ...
             'the MATLAB path. A filter file is named by its full path or ' ...
             'by a bare name which() finds; a name with a folder part is ' ...
             'not resolved against the current folder.'], string(source));
    end
end
if isstruct(source)
    W = source;
elseif (ischar(source) || isstring(source)) && endsWith(source, '.mat')
    assert(isfile(source), 'shLowLevel:readDDK:fileNotFound', 'File not found: %s', source);
    S = load(source);
    fn = fieldnames(S);
    assert(numel(fn) >= 1, 'shLowLevel:readDDK:emptyMat', 'MAT file holds no variables.');
    W = S.(fn{1});
elseif (ischar(source) || isstring(source)) && isWbdBinary(source)
    W = readWbdBinary(char(source));
elseif ischar(source) || isstring(source)
    % the container layout of the help, filled block by block
    W = struct('nmax', 0, 'blocks', struct('m', {}, 'cs', {}, 'n', {}, 'M', {}), ...
        'name', string(source));
    W = readDDKAscii(source, W);
else
    error('shLowLevel:readDDK:badSource', 'SOURCE must be a struct, .mat file, or ASCII file.');
end
assert(isfield(W, 'blocks') && isfield(W, 'nmax'), 'shLowLevel:readDDK:badContainer', ...
    'W must carry fields nmax and blocks(m, cs, n, M).');
if ~isempty(opts.Nmax)
    W = truncateFilter(W, opts.Nmax);
end
end

function rejectUnknownDDKName(source)
%REJECTUNKNOWNDDKNAME Refuse a "DDK<n>" name outside DDK1..DDK8 that is not a file.
if (ischar(source) || isstring(source)) && isscalar(string(source)) && ...
        ~isempty(regexp(char(source), '^[Dd][Dd][Kk]\d+$', 'once')) && ...
        isempty(regexp(char(source), '^[Dd][Dd][Kk][1-8]$', 'once')) && ...
        ~isfile(source)
    error('shLowLevel:readDDK:badSource', ...
        'There is no filter "%s": the DDK names are DDK1 to DDK8.', char(source));
end
end

function W = readDDKByName(sc, nmax, ddkFolder)
%READDDKBYNAME Read the named filter "DDK<n>" (n = 1..8) from DDKFOLDER.
%   The folder is the caller's (v13.0.0): no pool, variable or preference
%   is read. The committed test excerpt is cut to degree 30 and is never
%   a fallback: a named filter is the released one or an error.
k = str2double(sc(4));
fn = shLowLevel.ddkNames(); fn = fn(k);
if strlength(ddkFolder) == 0
    error('shLowLevel:readDDK:noDDKFolder', ...
        ['%s names a filter, not a file: give DDKFolder = <the absolute ' ...
         'folder holding %s>, or the file''s absolute path. In a data ' ...
         'pool the folder is <pool>/GravityField/DDK ' ...
         '(shLowLevel.dataLocation("DDKFolder")).'], upper(sc), char(fn));
end
if ~isAbsPath(ddkFolder)
    error('shLowLevel:readDDK:pathNotAbsolute', ...
        'DDKFolder "%s" is not an absolute path.', ddkFolder);
end
f = string(fullfile(char(ddkFolder), char(fn)));
if ~isfile(f)
    error('shLowLevel:readDDK:notInPool', ...
        ['%s (%s) is not in the DDK folder (%s).\nFetch it with ' ...
         'shLowLevel.downloadData("ddk", %d, DataPool = POOL) (source: ' ...
         'github.com/strawpants/GRACE-filter, data/DDK).'], ...
        upper(sc), char(fn), char(ddkFolder), k);
end
W = shLowLevel.readDDK(f, Nmax = nmax);
end

function W = readDDKAscii(source, W)
%READDDKASCII Parse the plain-text "block m cs n1 n2" exchange layout into W.
%   W is the empty container; its blocks and nmax are filled from the file.
assert(isfile(source), 'shLowLevel:readDDK:fileNotFound', 'File not found: %s', source);
lines = readlines(source);
k = 1;
while k <= numel(lines)
    L = strtrim(lines(k)); k = k + 1;
    if L == "" || startsWith(L, "#"), continue; end
    p = split(L);
    if p(1) ~= "block" || numel(p) < 5
        error('shLowLevel:readDDK:badLine', 'Expected "block m cs n1 n2", got: %s', L);
    end
    m = str2double(p(2)); cs = str2double(p(3));
    n1 = str2double(p(4)); n2 = str2double(p(5));
    hv = [m, cs, n1, n2];
    if ~all(isfinite(hv)) || any(hv ~= round(hv)) || n1 > n2
        error('shLowLevel:readDDK:badLine', ...
            'Block header needs integers with n1 <= n2, got: %s', L);
    end
    nd = n2 - n1 + 1;
    M = zeros(nd);
    for r = 1:nd
        v = str2double(split(strtrim(lines(k)))); k = k + 1;
        v = v(~isnan(v));
        assert(numel(v) == nd, 'shLowLevel:readDDK:badMatrixRow', ...
            'Block (m=%d,cs=%d): row %d has %d of %d values.', m, cs, r, numel(v), nd);
        M(r, :) = v;
    end
    W.blocks(end+1) = struct('m', m, 'cs', cs, 'n', n1:n2, 'M', M); %#ok<AGROW>
    W.nmax = max(W.nmax, n2);
end
assert(~isempty(W.blocks), 'shLowLevel:readDDK:noData', 'No blocks found in %s.', source);
end

function W = truncateFilter(W, nmax)
%TRUNCATEFILTER Cut every block to degrees <= NMAX (leading submatrix); drop empty blocks.
keepB = true(1, numel(W.blocks));
for k = 1:numel(W.blocks)
    keep = W.blocks(k).n <= nmax;
    if ~any(keep)
        keepB(k) = false;
        continue;
    end
    W.blocks(k).n = W.blocks(k).n(keep);
    W.blocks(k).M = W.blocks(k).M(keep, keep);   % leading submatrix
end
W.blocks = W.blocks(keepB);
W.nmax = min(W.nmax, nmax);
end

function tf = isWbdBinary(filename)
%ISWBDBINARY True if the file starts with the BIN endian marker 18754.
tf = false;
if ~isfile(filename), return; end
fid = fopen(filename, 'r', 'ieee-le');
if fid < 0, return; end
marker = fread(fid, 1, 'uint16');
fclose(fid);
tf = isequal(marker, 18754) || isequal(marker, 16969); % LE or byte-swapped
end

function W = readWbdBinary(filename)
%READWBDBINARY Native parser for the Rietbroek/Kusche BIN BDFULLV0 files.
%   Layout learned from the MIT-licensed reference reader (read_BIN.m,
%   github.com/strawpants/GRACE-filter); implementation original.
%   Python-validated on the real Wbd_2-120.a_1d12p_4 against the
%   repository-documented first pack values (4.4e-16) with all 241
%   blocks structurally consistent and the pack vector fully consumed.
fid = fopen(filename, 'r', 'ieee-le');
assert(fid > 0, 'shLowLevel:readDDK:fileNotFound', 'Cannot open %s', filename);
closer = onCleanup(@() fclose(fid));
marker = fread(fid, 1, 'uint16');
if marker ~= 18754
    clear closer;                                 % reopen big-endian
    fid = fopen(filename, 'r', 'ieee-be');
    closer = onCleanup(@() fclose(fid)); %#ok<NASGU>
    marker = fread(fid, 1, 'uint16');
    assert(isequal(marker, 18754), 'shLowLevel:readDDK:badBinary', ...
        'Endian marker mismatch in %s.', filename);
end
version = ['BI', fread(fid, 6, 'uint8=>char')'];
ver = str2double(version(5:8));
mtype = fread(fid, 8, 'uint8=>char')';
fread(fid, 80, 'uint8');                          % descr
mi = fread(fid, 4, 'uint32');
nints = mi(1); ndbls = mi(2); nval1 = mi(3); nval2 = mi(4);
if ver < 2.4
    mi = fread(fid, 2, 'uint32');
else
    mi = fread(fid, 2, 'uint64');
end
pval1 = mi(1);
if ver <= 2.1
    nvec = 0; nread = 0;
    nval2 = nval1; %#ok<NASGU>
else
    nvec = fread(fid, 1, 'int32');
    nread = fread(fid, 1, 'int32');
end
assert(strncmp(mtype, 'BD', 2), 'shLowLevel:readDDK:badBinary', ...
    'Expected a block-diagonal (BD*) matrix, got type "%s".', mtype);
nblocks = fread(fid, 1, 'int32');
if nread > 0, fread(fid, 80 * nread, 'uint8'); end
Lmin = 2; Lmax = [];
if nints > 0
    intsD = reshape(fread(fid, 24 * nints, 'uint8=>char'), 24, nints)';
    if ver <= 2.4
        ints = fread(fid, nints, 'int32');
    else
        ints = fread(fid, nints, 'int64');
    end
    for i = 1:nints
        if strncmp(intsD(i, :), 'Lmax', 4), Lmax = ints(i); end
        if strncmp(intsD(i, :), 'Lmin', 4), Lmin = ints(i); end
    end
end
assert(~isempty(Lmax), 'shLowLevel:readDDK:badBinary', 'No Lmax metadata found.');
if ndbls > 0
    fread(fid, 24 * ndbls, 'uint8');
    fread(fid, ndbls, 'double');
end
fread(fid, 24 * nval1, 'uint8');                  % side1_d
blockind = fread(fid, nblocks, 'int32');
if any(strcmp(mtype, {'BDFULLV0', 'BDFULLVN'})) && ver > 2.2
    fread(fid, 24 * nval2, 'uint8');              % side2_d
end
for i = 1:nvec, fread(fid, nval1, 'double'); end
pack = fread(fid, pval1, 'double');
assert(numel(pack) == pval1, 'shLowLevel:readDDK:badBinary', ...
    'Truncated pack section (%d of %d doubles).', numel(pack), pval1);

W = struct('nmax', Lmax, ...
    'blocks', struct('m', {}, 'cs', {}, 'n', {}, 'M', {}), ...
    'name', string(filename));
last = 0; idx0 = 0;
for iblk = 1:nblocks
    m = floor(iblk / 2);
    if iblk == 1
        cs = 0;                                   % C, m = 0
    elseif mod(iblk, 2) == 0
        cs = 0;                                   % C
    else
        cs = 1;                                   % S
    end
    sz = blockind(iblk) - last;
    nmin = max(Lmin, m);
    assert(sz == Lmax - nmin + 1, 'shLowLevel:readDDK:badBinary', ...
        'Block %d size %d inconsistent with degrees %d..%d.', iblk, sz, nmin, Lmax);
    M = reshape(pack(idx0 + 1: idx0 + sz^2), sz, sz);  % column-major = fread order
    W.blocks(end+1) = struct('m', m, 'cs', cs, 'n', nmin:Lmax, 'M', M); %#ok<AGROW>
    last = blockind(iblk); idx0 = idx0 + sz^2;
end
assert(idx0 == pval1, 'shLowLevel:readDDK:badBinary', ...
    'Pack vector not fully consumed (%d of %d).', idx0, pval1);
end

function mustBeNmaxOrNone(nmax)
%MUSTBENMAXORNONE [] or NaN (no truncation), else a non-negative integer.
if isempty(nmax) || isnan(nmax), return; end
mustBeInteger(nmax);
mustBeNonnegative(nmax);
end
