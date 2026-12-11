function [LN, info] = readLoveNumbers(filename, opts)
%READLOVENUMBERS Read load Love numbers from a user-supplied table file.
%
%   LN = shLowLevel.readLoveNumbers(FILE) parses a plain-text load-Love-number
%   table (comment lines starting with %, #, ! or // are skipped; an
%   optional header line naming the columns is recognized). The toolbox
%   never hardcodes Love numbers - this reader turns YOUR loading-model
%   table (PREM, Gutenberg-Bullen, ak135, ...) into the kn/hn/ln vectors
%   the synthesis and deformation routines expect.
%
%   Recognized layouts
%     2 columns:            n  kn            (assumed; documented)
%     3+ columns w/ header: mapped by the header tokens n, k(n)('), 
%                           h(n)('), l(n)(')
%     3+ columns w/o header: AMBIGUOUS (classic Farrell tables order
%                           h l k, others k h l) - pass Columns=
%                           explicitly, e.g. Columns="n h l k".
%     GROOPS matrix files:  the GROOPS data collection's own layout,
%                           as shLowLevel.downloadData("loveNumbers", DataPool = POOL)
%                           fetches it into <dataFolder>/loveNumbers:
%                           a 'groops matrix' header
%                           and 'Matrix( N x C )', then N rows, one per
%                           degree from 0; C = 1 is k' (the
%                           loadLoveNumbers_* files), C = 2 is h' l'
%                           (the deformationLoveNumbers_* files, kn
%                           NaN). Recognised by the header; the bare
%                           variants without it (GROOPS' ak135 files) are
%                           read as GROOPS too when they hold ONE column,
%                           and with Format="groops" when they hold two.
%
%
%   Inputs
%     filename  char/string  path of the plain-text table to read
%   Options
%     Format ("auto")    "auto" | "table" | "groops": "table" is the
%                        column table above, "groops" the GROOPS matrix
%                        layout; "auto" takes GROOPS for a file whose
%                        first line is a 'groops matrix' header or that
%                        holds one numeric column, else the table
%     Columns ("auto")   explicit column meaning, tokens from {n,k,h,l},
%                        e.g. "n k h l" (overrides header detection)
%     Nmax ([])     verify coverage of degrees 0..Nmax and
%                        truncate ([] or NaN: no check, no truncation);
%                        with sparse tables combine with Interp ("none")
%     Interp ("none")    "none" | "pchip": fill degree gaps by shape-
%                        preserving pchip in log(1+n) - Farrell-style
%                        sparse tables (n = ...,32,56,100,...) become
%                        dense. Python-validated: max abs error 1.3e-4
%                        (0.05% of curve range) reconstructing a smooth
%                        kn' curve from 15 Farrell-spaced samples.
%                        Interpolation stays inside the table span;
%                        extrapolation errors out.
%     InFrame ("")       degree-1 reference frame of the FILE, and
%     OutFrame ("")      requested output frame: "CE" | "CF" | "CM".
%                        Both or neither. Only degree 1 changes (Blewitt
%                        2003 isomorphic frames): all of h1,l1,k1 shift
%                        by the same constant d:
%                          CE->CF  d = (h1+2*l1)/3
%                          CE->CM  d = 1 + k1
%                          CF->CM  d = 1 + k1          (k1 in CF values)
%                          CM->CF  d = (h1+2*l1)/3     (in CM values)
%                        Conversions TO "CE" from CF/CM are not
%                        recoverable from the table alone and error.
%                        Validated against the published PREM values:
%                        CE (-0.290, 0.113, 0.021) -> CF (-0.269, 0.134)
%                        and the exact identity k1(CM) = -1; the
%                        CF->CM->CF roundtrip is exact.
%
%   Outputs
%     LN  (1,1) struct  fields
%           n     (D x 1) degrees, ascending
%                   kn    (D x 1) potential load Love numbers k'_n
%                   hn    (D x 1) vertical    (NaN if absent from file)
%                   ln    (D x 1) horizontal  (NaN if absent from file)
%     info  (1,1) struct  fields
%           columns       (1,:) char     the columns actually used,
%                         space-separated
%           frame         (1,1) string   "as-in-file", or the conversion
%                         applied, e.g. "CE>CF (degree-1 shift ...)"
%           interpolated  (D x 1) logical  which degrees were filled in
%                         rather than read
%           file          (1,1) string   the file it was read from
%   Removed in 11.0.0: info.source (use info.file).
%
%   Example (G7 GNSS chain)
%     LN = shLowLevel.readLoveNumbers(fullfile(dataDir, "prem_load.txt"), Columns="n h l k", ...
%              Nmax=96, Interp="pchip", InFrame="CE", OutFrame="CF");
%     [up, no, ea] = g.deformation(latPts, lonPts, kn=LN.kn, hn=LN.hn, ...
%              ln=LN.ln, Mode="points");
%
%   Error identifiers
%     shLowLevel:readLoveNumbers:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:readLoveNumbers:badGroops
%         a GROOPS matrix file whose 'Matrix( N x C )' line is missing or
%         whose body does not hold N rows of C finite values, or C is
%         neither 1 (k') nor 2 (h' l')
%     shLowLevel:readLoveNumbers:ambiguousColumns
%         the file has no recognizable header and no default ordering
%         applies - pass Columns= explicitly
%     shLowLevel:readLoveNumbers:badColumns
%         the Columns= mapping does not fit the file: it omits n or k, has
%         the wrong number of entries, or makes the degree column
%         non-integer
%     shLowLevel:readLoveNumbers:badFrame
%         InFrame and OutFrame must be given together, or neither
%     shLowLevel:readLoveNumbers:degreeGap
%         the table does not cover 0..Nmax, or a degree is missing and
%         Interp="none"; interpolation never extrapolates
%     shLowLevel:readLoveNumbers:fileNotFound
%         the file does not exist
%     shLowLevel:readLoveNumbers:frameNotRecoverable
%         CE values cannot be recovered from CF or CM; only the
%         conversions the load Love numbers determine are offered
%     shLowLevel:readLoveNumbers:needsDegree1
%         the frame conversion needs degree 1, or the h, l or k columns it
%         uses, and the table lacks them
%     shLowLevel:readLoveNumbers:noData
%         no numeric row was found, or the rows disagree on the column
%         count
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07 (v2.5); the GROOPS layout by Claude (Opus 5.5),
%   2026-11-29 (v8.0.0).
%   Absolute paths, or a bare name on the MATLAB path: Claude (Fable 5.2,
%   Opus 5.5), 2026-12-11 (v13.0.0).
arguments
    filename {mustBeTextScalar}
    opts.Format (1,1) string {mustBeMember(opts.Format, ...
        ["auto", "table", "groops"])} = "auto"
    opts.Columns (1,1) string = "auto"
    opts.Nmax double {mustBeScalarOrEmpty} = []
    opts.Interp (1,1) string {mustBeMember(opts.Interp, ...
        ["none", "pchip"])} = "none"
    opts.InFrame (1,1) string {mustBeMember(opts.InFrame, ...
        ["", "CE", "CF", "CM"])} = ""
    opts.OutFrame (1,1) string {mustBeMember(opts.OutFrame, ...
        ["", "CE", "CF", "CM"])} = ""
end
[filename, isOk] = resolveDataFile(filename);
if ~isOk
    error('shLowLevel:readLoveNumbers:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end
filename = char(filename);
if ~isfile(filename)
    error('shLowLevel:readLoveNumbers:fileNotFound', 'File not found: %s', ...
        filename);
end
if xor(strlength(opts.InFrame) > 0, strlength(opts.OutFrame) > 0)
    error('shLowLevel:readLoveNumbers:badFrame', ...
        'InFrame and OutFrame must be given together (or neither).');
end

lines = readlines(filename);
[isGroops, G] = groopsMatrix(lines, opts.Format, filename);
if isGroops
    [M, map] = groopsColumns(G);
else
    [M, header] = parseLoveTable(lines, filename);
    map = resolveColumns(opts.Columns, header, size(M, 2), filename);
end
[n, kn, hn, ln] = loveColumns(M, map);

interpolated = false(size(n));
if ~isempty(opts.Nmax) && ~isnan(opts.Nmax)       % [] or NaN: no truncation
    [n, kn, hn, ln, interpolated] = applyDegreeCoverage(n, kn, hn, ln, map, ...
        opts.Nmax, opts.Interp);
end

frameNote = "as-in-file";
if strlength(opts.OutFrame) > 0 && opts.InFrame ~= opts.OutFrame
    [kn, hn, ln, frameNote] = shiftDegree1Frame(n, kn, hn, ln, map, ...
        opts.InFrame, opts.OutFrame);
end

LN = struct('n', n, 'kn', kn, 'hn', hn, 'ln', ln);
info = struct('columns', strjoin(map.names, ' '), ...
    'frame', frameNote, 'interpolated', interpolated, ...
    'file', string(filename));
end

function [M, map] = groopsColumns(G)
%GROOPSCOLUMNS The table [n ...] and column map of a GROOPS matrix.
%   One row per degree from 0; k' alone, or h' l' (deformation).
nG = (0:size(G, 1) - 1)';
if size(G, 2) == 1
    M = [nG, G];
    map = struct('n', 1, 'k', 2, 'h', 0, 'l', 0, 'names', {{'n', 'k'}});
else
    M = [nG, nan(size(nG)), G];
    map = struct('n', 1, 'k', 0, 'h', 3, 'l', 4, ...
        'names', {{'n', 'h', 'l'}});
end
end

function [M, header] = parseLoveTable(lines, filename)
%PARSELOVETABLE The numeric rows of a column table, and its header line ("" if none).
vals = {}; header = "";
for k = 1:numel(lines)
    L = strtrim(lines(k));
    if L == "", continue; end
    isComment = startsWith(L, ["%", "#", "!", "//"]);
    if isComment
        % commented lines are never data, but the LAST one before the
        % first data row may carry the column header ("# n h' l' k'")
        if isempty(vals)
            header = strtrim(erase(L, ["%", "#", "!", "//"]));
        end
        continue;
    end
    toksL = split(L, whitespacePattern | "," | ";");
    toksL = toksL(strlength(toksL) > 0);
    q = str2double(toksL);
    if any(isnan(q))
        if isempty(vals), header = L; end           % bare header line
        continue;
    end
    vals{end+1} = q(:)'; %#ok<AGROW>
end
if isempty(vals)
    error('shLowLevel:readLoveNumbers:noData', ...
        'No numeric rows found in %s.', filename);
end
ncol = numel(vals{1});
if any(cellfun(@numel, vals) ~= ncol)
    error('shLowLevel:readLoveNumbers:noData', ...
        'Inconsistent column count in %s.', filename);
end
M = vertcat(vals{:});
end

function [n, kn, hn, ln] = loveColumns(M, map)
%LOVECOLUMNS Unique ascending degrees and their k, h, l columns (NaN where absent).
n = M(:, map.n);
if any(n < 0 | n ~= round(n))
    error('shLowLevel:readLoveNumbers:badColumns', ...
        ['Degree column contains non-integers - check the Columns= ' ...
         'mapping (got "%s").'], strjoin(map.names, ' '));
end
[n, iu] = unique(n, 'sorted');
kn = nan(size(n)); hn = nan(size(n)); ln = nan(size(n));
if map.k > 0, kn = M(iu, map.k); end
if map.h > 0, hn = M(iu, map.h); end
if map.l > 0, ln = M(iu, map.l); end
end

function [n, kn, hn, ln, interpolated] = applyDegreeCoverage(n, kn, hn, ln, map, N, interp)
%APPLYDEGREECOVERAGE Check 0..N is covered, fill gaps by pchip if asked, cut at N.
if n(1) > 0 || n(end) < N
    error('shLowLevel:readLoveNumbers:degreeGap', ...
        ['Table spans degrees %d..%d but 0..%d requested - ' ...
         'interpolation cannot extrapolate.'], n(1), n(end), N);
end
want = (0:N)';
miss = ~ismember(want, n);
if any(miss) && interp == "none"
    error('shLowLevel:readLoveNumbers:degreeGap', ...
        ['Degrees missing from the table (first gap at n=%d). ' ...
         'Sparse Farrell-style tables need Interp="pchip".'], ...
        want(find(miss, 1)));
end
if any(miss)
    x = log1p(n);  xi = log1p(want);
    knI = interp1(x, kn, xi, 'pchip');
    hnI = nan(size(want)); lnI = hnI;
    if map.h > 0, hnI = interp1(x, hn, xi, 'pchip'); end
    if map.l > 0, lnI = interp1(x, ln, xi, 'pchip'); end
    interpolated = miss;
    n = want; kn = knI; hn = hnI; ln = lnI;
else
    keep = ismember(n, want);
    n = n(keep); kn = kn(keep); hn = hn(keep); ln = ln(keep);
    interpolated = false(size(n));
end
end

function [kn, hn, ln, frameNote] = shiftDegree1Frame(n, kn, hn, ln, map, inFrame, outFrame)
%SHIFTDEGREE1FRAME Shift the degree-1 numbers from INFRAME to OUTFRAME (Blewitt 2003).
i1 = find(n == 1, 1);
if isempty(i1)
    error('shLowLevel:readLoveNumbers:needsDegree1', ...
        'Frame conversion needs degree 1 in the table.');
end
pairKey = inFrame + ">" + outFrame;
switch pairKey
    case "CE>CF"
        needHL(map, pairKey);
        d = (hn(i1) + 2 * ln(i1)) / 3;
    case "CE>CM"
        needK(map, pairKey);
        d = 1 + kn(i1);
    case "CF>CM"
        needK(map, pairKey);
        d = 1 + kn(i1);
    case "CM>CF"
        needHL(map, pairKey);
        d = (hn(i1) + 2 * ln(i1)) / 3;
    otherwise   % "CF>CE", "CM>CE"
        error('shLowLevel:readLoveNumbers:frameNotRecoverable', ...
            ['%s: the CE-frame values are not recoverable from ' ...
             '%s-frame numbers alone (the defining shift is ' ...
             'expressed in CE values; Blewitt 2003).'], ...
            pairKey, inFrame);
end
if map.k > 0, kn(i1) = kn(i1) - d; end
if map.h > 0, hn(i1) = hn(i1) - d; end
if map.l > 0, ln(i1) = ln(i1) - d; end
frameNote = pairKey + sprintf(" (degree-1 shift %+.6g)", d);
end

function needHL(map, key)
if map.h <= 0 || map.l <= 0
    error('shLowLevel:readLoveNumbers:needsDegree1', ...
        '%s needs h and l columns in the table.', key);
end
end

function needK(map, key)
if map.k <= 0
    error('shLowLevel:readLoveNumbers:needsDegree1', ...
        '%s needs the k column, which a deformation table lacks.', key);
end
end

function [tf, G] = groopsMatrix(lines, format, filename)
% GROOPS matrix layout (moved in v8.0.0 from fetchLoveNumbers, now the
% private "loveNumbers" lane of downloadData): a
% 'groops matrix' header and 'Matrix( N x C )', then N rows; or the bare
% numeric body of GROOPS' ak135 files. TF false: read as a table.
G = [];
L = strtrim(lines);
L = L(strlength(L) > 0);
hasHeader = ~isempty(L) && contains(lower(L(1)), "groops matrix");
if format == "table" || (format == "auto" && ~hasHeader)
    tf = false;
    if format == "auto" && ~isempty(L)
        % a bare single numeric column cannot be an n-k table
        q = str2double(L);
        tf = all(isfinite(q)) && numel(L) >= 2;
        if tf, G = q(:); end
    end
    return
end
tf = true;
if hasHeader
    tok = regexp(char(L(min(2, end))), ...
        'Matrix\(\s*(\d+)\s*x\s*(\d+)\s*\)', 'tokens', 'once');
    if numel(L) < 2 || isempty(tok)
        error('shLowLevel:readLoveNumbers:badGroops', ...
            'No ''Matrix( N x C )'' line after the GROOPS header in %s.', ...
            filename);
    end
    N = str2double(tok{1}); C = str2double(tok{2});
    body = L(3:end);
else
    body = L;
    C = numel(strsplit(char(body(1))));
    N = numel(body);
end
v = sscanf(char(strjoin(body, " ")), '%f');
if ~ismember(C, [1, 2]) || numel(body) ~= N || numel(v) ~= N * C || ...
        ~all(isfinite(v))
    error('shLowLevel:readLoveNumbers:badGroops', ...
        ['%s is not an N x 1 (k'') or N x 2 (h'' l'') GROOPS matrix ' ...
         '(%d rows, %d values, %d columns declared).'], ...
        filename, numel(body), numel(v), C);
end
G = reshape(v, C, N).';
end

function map = resolveColumns(colsOpt, header, ncol, filename)
%RESOLVECOLUMNS Map column indices for n/k/h/l from option or header.
map = struct('n', 0, 'k', 0, 'h', 0, 'l', 0, 'names', {{}});
toks = string.empty; src = "";
if colsOpt ~= "auto"
    toks = lower(strtrim(split(colsOpt, whitespacePattern | ",")));
    toks = toks(strlength(toks) > 0);
    src = "Columns option";
elseif strlength(header) > 0
    % a header is only trusted if every token cleans to n/k/h/l and the
    % count matches the data columns - prose comments are ignored
    ht = lower(regexprep(split(strtrim(header), whitespacePattern), ...
        "[_'()\d]", ""));
    ht = ht(strlength(ht) > 0);
    ok = numel(ht) == ncol && all(ismember(extractBefore(ht + "x", 2), ...
        ["n", "d", "k", "h", "l"]));      % d = "degree"
    if ok
        toks = ht; src = "header line";
    end
end
if isempty(toks)
    if ncol == 2
        toks = ["n"; "k"];
        src = "2-column default [n kn]";
    else
        error('shLowLevel:readLoveNumbers:ambiguousColumns', ...
            ['%d columns without a recognizable header: the ordering ' ...
             'is ambiguous (Farrell tables use n h l k, others ' ...
             'n k h l). Pass Columns= explicitly, e.g. ' ...
             'Columns="n h l k".'], ncol);
    end
end
if numel(toks) ~= ncol
    error('shLowLevel:readLoveNumbers:badColumns', ...
        ['Column mapping (%s: %s) does not match the %d data ' ...
         'columns of %s.'], src, strjoin(toks, ' '), ncol, filename);
end
names = cell(1, ncol);
for c = 1:ncol
    t = char(toks(c));
    switch t(1)
        case {'n', 'd'}, map.n = c; names{c} = 'n';   % n or "degree"
        case 'k', map.k = c; names{c} = 'k';
        case 'h', map.h = c; names{c} = 'h';
        case 'l', map.l = c; names{c} = 'l';
        otherwise
            names{c} = '?';                    % ignored column
    end
end
map.names = names;
if map.n == 0 || map.k == 0
    error('shLowLevel:readLoveNumbers:badColumns', ...
        'Column mapping must include n and k (got: %s).', ...
        strjoin(names, ' '));
end
end
