function snx = readSINEX(filename, varargin)
%READSINEX Read gravity-field SINEX files (solutions, covariances, NEQs).
%
%   SNX = shLowLevel.readSINEX(FILENAME) parses the SINEX blocks used by
%   gravity-field solution providers (ITSG, COST-G, ...):
%     +SOLUTION/ESTIMATE                parameter list: type CN/SN,
%                                       degree, order, value, std
%     +SOLUTION/MATRIX_ESTIMATE L|U COVA   covariance (lower/upper,
%                                       up to 3 values per line)
%     +SOLUTION/NORMAL_EQUATION_MATRIX L|U  normal-equation matrix
%   .gz files are gunzipped transparently.
%
%   opts.Only = "estimate" (v2.2) streams the SOLUTION/ESTIMATE block
%   line-by-line (gz via Java GZIPInputStream) and skips all matrix
%   blocks - reads the estimates of a 460-MB n96 NEQ SINEX in seconds
%   with negligible memory. Returns kind='estimate', M=[], epoch=NaN and
%   a note; Idx reorders it as below (v5.23.1 - it was ignored),
%   Output has nothing to act on. The sigmas are in sig, like the full
%   read. Removed in 11.0.0: sigma (use sig).
%
%   SNX = shLowLevel.readSINEX(..., Idx=IDX) additionally reorders the result
%   into the shLowLevel.shIndex ordering IDX: SNX.M and SNX.x then match IDX row
%   for row, ready for tvANSFilter's opts.NoiseCov (after inverting an
%   NEQ; see Output='covariance'). Coefficients present in IDX but absent
%   from the file raise shLowLevel:readSINEX:missingParam.
%
%   Options
%     Idx     (struct([])) shLowLevel.shIndex struct for reordering
%     Output  ("raw") raw returns the parsed blocks; covariance assembles it from a NEQ solution
%     Only    ("all") estimate streams only the SOLUTION/ESTIMATE block of large files
%   Removed in 11.0.0: Index (use Idx).
%
%   Outputs
%     snx  (1,1) struct  the parsed solution, fields
%          n, m, cs  (Q x 1) double  the parameter list; cs is 0 for C,
%                    1 for S, in file order or in IDX order when Idx
%                    was given
%          x, sig    (Q x 1) double  estimates and formal sigmas: the
%                    last two numeric fields of each estimate line
%          M         (Q x Q) double  covariance or normal-equation
%                    matrix, per Output=; [] when absent
%          kind      (1,:) char  'COVA' | 'NEQ' | '' ('estimate' on
%                    the Only="estimate" path)
%          epoch     (1,1) double  the reference epoch (YY:DDD:SSSSS or
%                    YYYY:DDD:SSSSS) of the first SOLUTION/ESTIMATE line,
%                    as a decimal year (day of year and seconds over the
%                    days of that year), in the file's own time scale;
%                    NaN when no line carries one, and always NaN on the
%                    Only="estimate" path
%          GM        (1,1) double  earth_gravity_constant of the
%                    +FILE/COMMENT block; NaN when the file states none
%                    (v6.3.0, both read paths)
%          R         (1,1) double  its radius [m]; NaN when absent
%          tideSystem  (1,1) string  its tide_system ("tide_free",
%                    "zero_tide", ...); "unknown" when absent.
%                    shLowLevel.neqConvert brings two files to one GM, R
%                    and tide system before they are combined
%          stats     (1,1) struct  the parsed +SOLUTION/STATISTICS block
%                    (v3.20): keys and values verbatim, plus nobs, nunk,
%                    dof, wsos (l'Pl, also matched from "SQUARE SUM OF
%                    RESIDUALS") and vfactor where present.
%                    struct([]) when the block is absent, and ALWAYS
%                    struct([]) on the streaming Only="estimate" path,
%                    which stops before it - shLowLevel.neqCombine's VCE
%                    feeds on nobs and wsos, so that path cannot supply
%                    it
%
%   Format handling (VERIFIED against a real ITSG-Grace2018 n96 SINEX from
%   TU Graz): parameter type tokens are CN/SN; the degree is the first
%   integer-valued token after the type and the order the next integer
%   token <= degree - this covers both the ITSG layout
%   "CN  2 --  0  08:107:00000 ---- 2  value  std" (CODE=degree,
%   SOLN=order, PT='--') and plain "CN n m ... value std" layouts. The
%   last two numeric fields are value and std. Matrix lines are "i j v1 [v2 v3]" with column index j
%   incrementing across the up-to-3 values. Verify once against your
%   provider's file; the parser errors loudly rather than guessing. It
%   reads the whole file into memory - fine for monthly solution SINEX
%   up to Lmax ~ 120, not tuned for multi-GB normal-equation archives.
%
%   Error identifiers
%     shLowLevel:readSINEX:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:readSINEX:badEstimateLine
%         a SOLUTION/ESTIMATE line carries no CN/SN parameter or does not
%         parse
%     shLowLevel:readSINEX:badMatrixIndex
%         the matrix references a parameter beyond the estimate block
%     shLowLevel:readSINEX:badMatrixLine
%         a matrix line has fewer than three numbers
%     shLowLevel:readSINEX:badMatrixType
%         the matrix block is not a COVA estimate
%     shLowLevel:readSINEX:fileNotFound
%         the file does not exist or cannot be opened
%     shLowLevel:readSINEX:missingParam
%         a coefficient of the supplied Idx is not in the file
%     shLowLevel:readSINEX:neqNotPD
%         Output="covariance" was asked of a normal-equation matrix that
%         is not positive definite
%     shLowLevel:readSINEX:noData
%         the file holds no SOLUTION/ESTIMATE block
%     shLowLevel:readSINEX:noEstimates
%         streaming mode found no SOLUTION/ESTIMATE CN/SN line
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07.
%   Absolute paths, or a bare name on the MATLAB path: Claude (Fable 5.2,
%   Opus 5.5), 2026-12-11 (v13.0.0).

arguments
    filename {mustBeTextScalar}
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("readSINEX", "Idx", varargin);
data = dataArguments_readSINEX(dataPairs{:});
[filename, isOk] = resolveDataFile(filename);
if ~isOk
    error('shLowLevel:readSINEX:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end
if opts.Only == "estimate"
    snx = readEstimateStreaming(filename);       % v2.2: no full-file load
    % v5.23.1: Idx reorders this path too (it was silently ignored)
    snx = reorderToIndex(snx, data.Idx);
    return
end
filename = char(filename);
if ~isfile(filename)
    error('shLowLevel:readSINEX:fileNotFound', 'File not found: %s', filename);
end
if endsWith(filename, '.gz')
    tmp = tempname; mkdir(tmp);
    cleanup = onCleanup(@() rmdir(tmp, 's')); %#ok<NASGU>  the unpacked file goes with the call
    files = gunzip(filename, tmp);
    filename = files{1};
end
lines = readlines(filename);

[est, ijvC, kind, hdr, statKeys, statVals] = scanSinexBlocks(lines);
Q = numel(est.n);
if Q == 0
    error('shLowLevel:readSINEX:noData', 'No SOLUTION/ESTIMATE block found in %s.', filename);
end
M = assembleMatrix(ijvC, Q);

snx = struct('n', est.n, 'm', est.m, 'cs', est.cs, 'x', est.x, 'sig', est.sig, 'M', M, ...
    'kind', kind, 'epoch', est.epoch);
snx.GM = hdr.GM; snx.R = hdr.R; snx.tideSystem = hdr.tideSystem;
snx.stats = parseStatistics(statKeys, statVals);

% ---- optional inversion NEQ -> covariance
if opts.Output == "covariance" && strcmp(kind, 'NEQ') && ~isempty(M)
    snx = neqToCovariance(snx, M);
end

% ---- optional reordering to a shIndex ordering
snx = reorderToIndex(snx, data.Idx);
end

% ---------------------------------------------------------------- local
function [est, ijvC, kind, hdr, statKeys, statVals] = scanSinexBlocks(lines)
%SCANSINEXBLOCKS One pass over the lines: estimates, matrix chunks, header, statistics.
%   EST holds the parameter list n, m, cs, x, sig (columns) and epoch;
%   IJVC the matrix lines as [i j v] chunks, to be stacked once; KIND
%   'COVA', 'NEQ' or ''.
inEst = false; inMat = false; inStat = false; inCom = false;
hdr = struct('GM', NaN, 'R', NaN, 'tideSystem', "unknown");
statKeys = strings(0, 1); statVals = zeros(0, 1);
refEpoch = NaN;
n = []; m = []; cs = []; x = []; sig = [];
ijvC = {};                                    % chunks, vertcat once
kind = '';
for k = 1:numel(lines)
    L = strtrim(lines(k));
    if L == "" || startsWith(L, "*"), continue; end
    if startsWith(L, "+FILE/COMMENT")
        inCom = true; inEst = false; inMat = false; inStat = false; continue;
    elseif startsWith(L, "+SOLUTION/ESTIMATE")
        inEst = true; inMat = false; inStat = false; inCom = false; continue;
    elseif startsWith(L, "+SOLUTION/MATRIX_ESTIMATE")
        inMat = true; inEst = false;
        if ~contains(L, "COVA")
            error('shLowLevel:readSINEX:badMatrixType', ...
                'Only COVA matrix estimates are supported (line: %s).', L);
        end
        kind = 'COVA'; continue;
    elseif startsWith(L, "+SOLUTION/NORMAL_EQUATION_MATRIX")
        inMat = true; inEst = false; inStat = false; kind = 'NEQ'; continue;
    elseif startsWith(L, "+SOLUTION/STATISTICS")
        inStat = true; inEst = false; inMat = false; continue;
    elseif startsWith(L, "+")
        inEst = false; inMat = false; inStat = false; inCom = false; continue;
    elseif startsWith(L, "-")
        inEst = false; inMat = false; inStat = false; inCom = false; continue;
    end
    if inCom
        hdr = headerField(hdr, L);
        continue
    end
    if inStat
        tok = split(L);
        v = str2double(tok(end));
        if ~isnan(v) && numel(tok) >= 2
            statKeys(end+1, 1) = upper(strtrim(join(tok(1:end-1), " "))); %#ok<AGROW>
            statVals(end+1, 1) = v; %#ok<AGROW>
        end
        continue
    end
    if inEst
        [nn, mm, csValue, xv, sv, et] = parseEstimateLine(L);
        if ~isempty(et) && isnan(refEpoch)
            refEpoch = sinexEpoch2Year(et(1));
        end
        n(end+1,1)  = nn; %#ok<AGROW>
        m(end+1,1)  = mm; %#ok<AGROW>
        cs(end+1,1) = csValue; %#ok<AGROW>
        x(end+1,1)   = xv; %#ok<AGROW>
        sig(end+1,1) = sv;   %#ok<AGROW>
    elseif inMat
        ijvC{end+1} = matrixLineTriplets(L); %#ok<AGROW>
    end
end
est = struct('n', n, 'm', m, 'cs', cs, 'x', x, 'sig', sig, 'epoch', refEpoch);
end

function [nn, mm, csValue, xv, sv, et] = parseEstimateLine(L)
%PARSEESTIMATELINE Degree, order, C/S, value, sigma and epoch tokens of one estimate line.
%   CSVALUE is 1 for an SN parameter, 0 for CN; ET the YY(YY):DDD:SSSSS
%   tokens of the line (possibly none).
tok = split(L);
it = find(tok == "CN" | tok == "SN", 1);
if isempty(it) || numel(tok) < it + 2
    error('shLowLevel:readSINEX:badEstimateLine', ...
        'No CN/SN parameter on SOLUTION/ESTIMATE line: %s', L);
end
nums = str2double(tok);
% Degree/order extraction robust to real-world column layouts:
% ITSG/COST-G write "CN  2 --    0 08:107:00000 ---- 2 val sig"
% (CODE = degree, PT = '--', SOLN = order; verified against a real
% ITSG-Grace2018 n96 SINEX). Other producers put the order directly
% after the degree. Rule: degree = first integer-valued token after
% the type; order = next integer-valued token <= degree.
isInt = ~isnan(nums) & nums == round(nums) & nums >= 0;
cand = find(isInt);
cand = cand(cand > it);
nn = NaN; mm = NaN;
if ~isempty(cand)
    nn = nums(cand(1));
    for r = cand(2:end)'
        if nums(r) <= nn, mm = nums(r); break; end
    end
end
vi = find(~isnan(nums));
if numel(vi) < 2 || isnan(nn) || isnan(mm)
    error('shLowLevel:readSINEX:badEstimateLine', ...
        'Unparseable SOLUTION/ESTIMATE line: %s', L);
end
et = tok(~cellfun('isempty', regexp(cellstr(tok), ...
    '^(\d{2}|\d{4}):\d{3}:\d{5}$', 'once')));
csValue = double(tok(it) == "SN");
xv = nums(vi(end-1));
sv = nums(vi(end));
end

function ijv = matrixLineTriplets(L)
%MATRIXLINETRIPLETS One matrix line "i j v1 [v2 v3]" as rows [i j+c vc].
v = str2double(split(L));
v = v(~isnan(v));
if numel(v) < 3
    error('shLowLevel:readSINEX:badMatrixLine', ...
        'Unparseable matrix line: %s', L);
end
nv = numel(v) - 2;
ijv = [repmat(v(1), nv, 1), v(2) + (0:nv-1)', v(3:end)];
end

function M = assembleMatrix(ijvC, Q)
%ASSEMBLEMATRIX The symmetric Q x Q matrix from the L/U triplet chunks; [] for none.
M = [];
if isempty(ijvC)
    return
end
ijv = vertcat(ijvC{:});
bad = max(max(ijv(:,1)), max(ijv(:,2)));
if bad > Q
    error('shLowLevel:readSINEX:badMatrixIndex', ...
        ['Matrix references parameter %d but SOLUTION/ESTIMATE holds ' ...
         'only %d parameters - truncated or inconsistent file.'], bad, Q);
end
M = zeros(Q);
li = sub2ind([Q Q], ijv(:,1), ijv(:,2));
M(li) = ijv(:,3);
M = M + M' - diag(diag(M));                 % symmetrize L/U storage
end

function st = parseStatistics(statKeys, statVals)
%PARSESTATISTICS The STATISTICS struct with nobs, nunk, dof, wsos, vfactor; struct([]) for none.
st = struct([]);
if isempty(statKeys)
    return
end
st = struct('keys', statKeys, 'values', statVals);
pick = @(pat) statVals(find(contains(statKeys, pat), 1));
v = pick("NUMBER OF OBSERVATIONS");        if ~isempty(v), st.nobs = v; end
v = pick("NUMBER OF UNKNOWNS");            if ~isempty(v), st.nunk = v; end
v = pick("NUMBER OF DEGREES OF FREEDOM");  if ~isempty(v), st.dof = v; end
v = pick("WEIGHTED SQUARE SUM OF O-C");    if ~isempty(v), st.wsos = v; end
if ~isfield(st, 'wsos')
    v = pick("SQUARE SUM OF RESIDUALS");   if ~isempty(v), st.wsos = v; end
end
v = pick("VARIANCE FACTOR");               if ~isempty(v), st.vfactor = v; end
end

function snx = neqToCovariance(snx, M)
%NEQTOCOVARIANCE Replace the normal-equation matrix M by its inverse, kind 'COVA'.
[R, flag] = chol((M + M')/2);
if flag ~= 0
    error('shLowLevel:readSINEX:neqNotPD', ...
        'Normal-equation matrix is not positive definite; cannot invert.');
end
Ri = inv(R);
snx.M = Ri * Ri';
snx.kind = 'COVA';
end

function snx = reorderToIndex(snx, idx)
%REORDERTOINDEX Reorder a parsed solution into a shIndex ordering.
%   One home for both read paths; a no-op for an empty Idx.
if isempty(fieldnames(idx)), return, end
perm = zeros(idx.P, 1);
for r = 1:idx.P
    hit = find(snx.n == idx.n(r) & snx.m == idx.m(r) & snx.cs == idx.cs(r), 1);
    if isempty(hit)
        error('shLowLevel:readSINEX:missingParam', ...
            'Coefficient (n=%d, m=%d, %s) not in the SINEX file.', ...
            idx.n(r), idx.m(r), char('C' + 16*idx.cs(r)));
    end
    perm(r) = hit;
end
snx.n = snx.n(perm); snx.m = snx.m(perm); snx.cs = snx.cs(perm);
snx.x = snx.x(perm); snx.sig = snx.sig(perm);
if ~isempty(snx.M), snx.M = snx.M(perm, perm); end
end

function hdr = headerField(hdr, L)
%HEADERFIELD One +FILE/COMMENT line: GM, radius and tide system (v6.3.0).
%   GFZ and ITSG both write "key value" pairs there; other comment lines
%   (citations, command lines) are left alone.
tok = split(strtrim(string(L)));
if numel(tok) ~= 2, return, end
switch lower(tok(1))
    case "earth_gravity_constant"
        v = str2double(tok(2)); if isfinite(v), hdr.GM = v; end
    case "radius"
        v = str2double(tok(2)); if isfinite(v), hdr.R = v; end
    case "tide_system"
        hdr.tideSystem = lower(tok(2));
end
end

function y = sinexEpoch2Year(tok)
%SINEXEPOCH2YEAR yy:doy:sssss or yyyy:doy:sssss -> decimal year (leap-year exact).
p = double(split(string(tok), ":"));
yy = p(1); doy = p(2); sec = p(3);
if strlength(extractBefore(string(tok), ":")) == 4
    yr = yy;                                    % SINEX 2.02 4-digit year
elseif yy < 80
    yr = 2000 + yy;
else
    yr = 1900 + yy;
end
y = dayOfYearToYear(yr, doy, sec / 86400);
end


function snx = readEstimateStreaming(filename)
%READESTIMATESTREAMING SOLUTION/ESTIMATE-only streaming parse (v2.2).
%   Reads plain or .gz SINEX line-by-line and stops after the estimate
%   block - the multi-GB NEQ matrices of full n96 monthly SINEX never
%   touch memory (~seconds instead of gigabytes). .gz streams through
%   java.util.zip.GZIPInputStream (base MATLAB ships Java); if Java is
%   unavailable (-nojvm) the file is gunzipped to a temp dir instead.
filename = char(filename);
if ~isfile(filename)
    error('shLowLevel:readSINEX:fileNotFound', 'File not found: %s', filename);
end
useJava = endsWith(filename, '.gz') && usejava('jvm');
if endsWith(filename, '.gz') && ~useJava
    tmp = tempname; mkdir(tmp);
    cleanup = onCleanup(@() rmdir(tmp, 's')); %#ok<NASGU>
    files = gunzip(filename, tmp);
    filename = files{1};
end
if useJava
    fis = java.io.FileInputStream(filename);
    gzs = java.util.zip.GZIPInputStream(fis, 2^16);
    rd  = java.io.BufferedReader(java.io.InputStreamReader(gzs), 2^16);
    getl = @() rd.readLine();
    closer = onCleanup(@() rd.close()); %#ok<NASGU>
else
    fid = fopen(filename, 'r');
    assert(fid > 0, 'shLowLevel:readSINEX:fileNotFound', 'Cannot open %s', filename);
    closer = onCleanup(@() fclose(fid)); %#ok<NASGU>
    getl = @() fgetl(fid);
end
inEst = false; inCom = false;
hdr = struct('GM', NaN, 'R', NaN, 'tideSystem', "unknown");
nEst = 0;
nA = zeros(20000, 1); mA = nA; csA = nA; xA = nA; sigA = nA;
while true
    L = getl();
    if useJava
        if isempty(L), break; end                % readLine null = EOF
        L = char(L);                             % empty java string -> ''
    else
        if ~ischar(L), break; end                % fgetl -1 = EOF
    end
    Ls = strtrim(L);
    if startsWith(Ls, '+FILE/COMMENT'), inCom = true; continue; end
    if startsWith(Ls, '-FILE/COMMENT'), inCom = false; continue; end
    if inCom, hdr = headerField(hdr, string(Ls)); continue; end
    if startsWith(Ls, '+SOLUTION/ESTIMATE'), inEst = true; continue; end
    if startsWith(Ls, '-SOLUTION/ESTIMATE'), break; end
    if ~inEst || isempty(Ls) || Ls(1) == '*', continue; end
    tp = split(string(Ls));
    if numel(tp) < 6, continue; end
    typ = tp(2);
    if typ ~= "CN" && typ ~= "SN", continue; end
    vals = str2double(tp);
    ints = find(vals == floor(vals) & ~isnan(vals) & vals >= 0, 4);
    ints = ints(ints > 2);
    if numel(ints) < 2, continue; end
    dg = vals(ints(1));
    kOrd = find(vals(ints(2:end)) <= dg, 1);
    if isempty(kOrd), continue; end
    orr = vals(ints(1 + kOrd));
    % estimate value: the last two numeric tokens are value and sigma in
    % both the ITSG and the generic SINEX estimate layouts
    numsAll = vals(~isnan(vals));
    est = numsAll(end-1); sg = numsAll(end);
    nEst = nEst + 1;
    if nEst > numel(nA)
        nA(2*end) = 0; mA(2*end) = 0; csA(2*end) = 0; xA(2*end) = 0; sigA(2*end) = 0;
    end
    nA(nEst) = dg; mA(nEst) = orr;
    csA(nEst) = double(typ == "SN"); xA(nEst) = est; sigA(nEst) = sg;
end
assert(nEst > 0, 'shLowLevel:readSINEX:noEstimates', ...
    'No SOLUTION/ESTIMATE CN/SN lines found (streaming mode).');
snx = struct('n', nA(1:nEst), 'm', mA(1:nEst), 'cs', csA(1:nEst), ...
    'x', xA(1:nEst), 'sig', sigA(1:nEst), ...
    'M', [], 'kind', 'estimate', ...
    'epoch', NaN, ...
    'note', 'streaming Only="estimate": matrix blocks and STATISTICS skipped');
snx.GM = hdr.GM; snx.R = hdr.R; snx.tideSystem = hdr.tideSystem;
snx.stats = struct([]);
end

function data = dataArguments_readSINEX(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Idx struct = struct([])
end
end
