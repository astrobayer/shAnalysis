function model = shReadGFC(filename)
%SHREADGFC Read an ICGEM ASCII .gfc gravity field model file.
%
%   MODEL = SHREADGFC(FILENAME) parses header key:value pairs and the
%   gfc/gfct data block of a standard ICGEM-format file (GRACE/GRACE-FO
%   monthly solutions, static models, GOCE, EGM2008, etc.). Gzip-
%   compressed files (.gfc.gz) are transparently decompressed.
%
%   COLUMN LAYOUT: the header's "errors" keyword sets the number of sigma
%   columns in every record (ICGEM format 2023, pp. 3-4): "no" 0,
%   "formal" or "calibrated" 2, "calibrated_and_formal" 4. The epochs
%   t0/t1 and the period follow the sigmas, in icgem1.0 and icgem2.0
%   files alike. A file without the keyword (or with another value) is
%   read with 2 sigma columns, as before. Under 2 sigma columns the
%   icgem1.0 time-variable lines keep the reader's established rules: an
%   8-column acos/asin line gives the period, a line of 9 or more
%   columns gives t0/t1 with a period of 1 yr. A gfc line keeps columns
%   5-6 as sigmas under every layout (several "errors no" models carry
%   them). A time-variable record shorter than its layout is refused.
%   Only fully normalised coefficients are read: a header "norm" other
%   than fully_normalized (the spec's default) is refused.
%
%   shLowLevel.shEvalGFCT evaluates C(t), S(t) of a gfct-type MODEL at
%   an epoch, assuming the common annual-trend + annual-periodic
%   convention (verify against your specific model's documentation --
%   ICGEM time-variable formats are not perfectly uniform across models).
%
%   Inputs
%     filename  (1,1) string | char  path of the .gfc or .gfc.gz file
%
%   Outputs
%     model  (1,1) struct  fields
%            C, S    (nmax+1 x nmax+1) double  coefficients, C(n+1,m+1)
%                    (ICGEM 1.0 gfct files: the constant/reference part;
%                    ICGEM 2.0: the gfct piece with the latest t0 for
%                    each n, m)
%            sigmaC, sigmaS  (nmax+1 x nmax+1) double  the first sigma
%                    pair of each record: formal or calibrated (the
%                    calibrated pair under "errors calibrated_and_formal");
%                    NaN where the file gives none
%            GM, R   (1,1) double  the file's reference constants
%                    [m^3/s^2, m]; without them in the header, silently
%                    3.986004415e14 and 6378136.3
%            nmax    (1,1) double  maximum degree read
%            modelname  the header's modelname as parsed (char, or a
%                    number when the value is numeric); '' when absent
%            header  (1,1) struct  the parsed file header, verbatim -
%                    this is where the TIDE SYSTEM lives, as
%                    header.tide_system when the file declares one.
%                    There is no model.tide field; shCoefficients.read
%                    lifts it out of the header
%            variableTerms  (1,:) struct array  the time-variable terms
%                    (gfct pieces of ICGEM 2.0, trnd/acos/asin lines; 'dot'
%                    lines are read as 'trnd', an ICGEM synonym), fields
%                    type ('gfct'/'trnd'/'acos'/'asin'), n, m, C, S,
%                    t0, t1 (validity/reference epochs in decimal years,
%                    shLowLevel.icgemDate2Year; NaN when absent) and
%                    period ([yr] for acos/asin; NaN when the file gives
%                    none, 1 for the ICGEM 1.0 >= 9-column layout of the
%                    2-sigma files); empty for a plain (static) gfc model
%
%   Error identifiers
%     shLowLevel:shReadGFC:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:shReadGFC:fileNotFound
%         the file cannot be opened
%     shLowLevel:shReadGFC:noData
%         no gfc/gfct coefficient records were found in the file
%     shLowLevel:shReadGFC:notFullyNormalized
%         the header's norm is not fully_normalized (e.g. unnormalized)
%     shLowLevel:shReadGFC:badLayout
%         a gfct/trnd/acos/asin record has fewer parameters than the
%         header's errors layout needs for its epochs or period
%     shLowLevel:shReadGFC:incomplete
%         warning: fewer coefficient records than the header's degree
%         range implies
%     shLowLevel:shReadGFC:badRecord
%         warning: unparseable C/S values, stored as NaN
%
%   See also shLowLevel.shEvalGFCT, shCoefficients.read
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
%   Absolute paths, or a bare name on the MATLAB path: Claude (Fable 5.2,
%   Opus 5.5), 2026-12-11 (v13.0.0).


[filename, isOk] = resolveDataFile(filename);
if ~isOk
    error('shLowLevel:shReadGFC:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end
readFilename = filename;
tmpDir = '';
if endsWith(filename, '.gz')
    tmpDir = tempname;
    mkdir(tmpDir);
    try
        unzipped = gunzip(filename, tmpDir);
    catch me
        rmdir(tmpDir, 's');
        rethrow(me);
    end
    readFilename = unzipped{1};
end

fid = fopen(readFilename, 'r');
% one cleanup closes the file and then removes the gunzip folder, on
% every exit path, error or not (R-007): two onCleanup objects would be
% destroyed in no guaranteed order, and Windows cannot remove a folder
% that holds an open file
cleanupFile = onCleanup(@() releaseFile(fid, tmpDir)); %#ok<NASGU>
if fid < 0
    error('shLowLevel:shReadGFC:fileNotFound', 'Cannot open file: %s', filename);
end

% ---- v3.1.1 fast path: static files (the overwhelming majority, and
% the only ones that get LARGE - EGM2008-class bodies have millions of
% lines) are parsed in bulk. The per-line fgetl/str2double loop costs
% ~30 s at n720 and minutes at n2190; the bulk path is ~100x faster and
% produces the identical rows matrix. A file the bulk parser cannot take
% cleanly falls back to the proven line-by-line parser, which re-reads
% the whole file.
txtAll = fread(fid, inf, '*char')';
frewind(fid);
eoh = regexp(txtAll, 'end_of_head[^\n]*\n', 'end', 'once');
fastPath = ~isempty(eoh);
if fastPath
    header = parseGfcHeader(txtAll(1:eoh));
    checkNorm(header, filename);
    [rows, varRows, gfctT0, nmax, fastPath] = ...
        parseGfcBulk(txtAll(eoh+1:end), header, filename);
end
if ~fastPath                                    % no header end, or dirty
    [header, rows, varRows, gfctT0, nmax] = parseGfcByLine(fid, filename);
end

if isempty(rows) && isempty(varRows)
    error('shLowLevel:shReadGFC:noData', 'No gfc/gfct data records found in %s', filename);
end

[C, S, sigmaC, sigmaS] = assembleStatic(rows, nmax);
warnIfTruncated(header, rows, varRows, filename);
warnBadRecords(rows, filename);
[variableTerms, C, S] = assembleVariableTerms(varRows, gfctT0, C, S);
[GM, R, modelname] = referenceConstants(header);

model.header = header;
model.nmax = nmax;
model.C = C;
model.S = S;
model.sigmaC = sigmaC;
model.sigmaS = sigmaS;
model.variableTerms = variableTerms;
model.GM = GM;
model.R = R;
model.modelname = modelname;

end

function header = parseGfcHeader(headText)
%PARSEGFCHEADER The header key/value pairs of the text up to end_of_head.
header = struct();
hLines = strsplit(headText, '\n');
for hk = 1:numel(hLines)
    tokH = strtrim(hLines{hk});
    if isempty(tokH) || startsWith(tokH, '#') || ...
            startsWith(tokH, 'end_of_head')
        continue
    end
    header = addHeaderLine(header, tokH);
end
end

function header = addHeaderLine(header, tok)
%ADDHEADERLINE Store one "key value" header line: a number when it parses as one.
%   Shared by the bulk and the line parser, so their header semantics agree.
parts = strsplit(tok);
if numel(parts) >= 2
    key = matlab.lang.makeValidName(parts{1});
    val = parts{2};
    numval = str2double(val);
    if ~isnan(numval)
        header.(key) = numval;
    else
        header.(key) = val;
    end
end
end

function [rows, varRows, gfctT0, nmax, okBulk] = parseGfcBulk(body, header, filename)
%PARSEGFCBULK The record body parsed group-wise, one sscanf per record key.
%   Lines are extracted per record key (gfc/gfct/trnd/acos/asin; 'dot' is
%   skipped exactly as the line parser skips unknown keys) and each
%   uniform group goes through one sscanf - this covers variable-term
%   files too (GRGS mean fields, ~10^5..10^6 records; the per-line loop
%   with per-line calendarDuration dates took tens of minutes). Column
%   bookkeeping: V is KEY-STRIPPED, so the line parser's parts{k} maps to
%   V(:, k-1). OKBULK false (any group failing the consumed-everything or
%   the sanity check) sends the whole file to the line parser, whose
%   skip/NaN semantics stay authoritative for dirty records; the other
%   outputs are then meaningless.
nSig = sigmaColumns(header);
body = regexprep(body, '^\s*#[^\n]*\n', '', 'lineanchors');
isIcgem2 = isIcgem2Format(header);
recordKeys = {'gfc', 'gfct', 'trnd', 'acos', 'asin'};
% gfc, and gfct under ICGEM 1.0, are the constant part
isConstantKey = [true, ~isIcgem2, false, false, false];
[groupValues, groupWidths, okBulk] = bulkGroups(body, recordKeys);
if okBulk && isempty(groupValues{1}) && isempty(groupValues{2})
    error('shLowLevel:shReadGFC:noData', ...
        'No gfc/gfct data records found in %s', filename);
end
rows = [];  % n m Cnm Snm sigC sigS  (gfc/gfct constant term)
varRows = {}; % {type, n, m, C, S, t0, t1, period}
gfctT0 = zeros(0, 3);  % ICGEM 1.0: [n m t0] reference epochs from gfct lines
nmax = 0;
varNum = zeros(0, 7);                       % n m C S t0 t1 period
varT = cell(0, 1);
if ~okBulk
    return
end
for iKey = 1:5
    if isempty(groupValues{iKey}) || ~okBulk, continue, end
    for si = 1:numel(groupValues{iKey})
        V = groupValues{iKey}{si}; nCols = groupWidths{iKey}(si); nRec = size(V, 1);
        if ~isSaneDegreeOrder(V)
            okBulk = false; break
        end
        nmax = max(nmax, max(V(:, 1)));
        if isConstantKey(iKey)
            [r, epochRows] = bulkConstantPart(V, nCols, iKey == 2, nSig);
            rows = [rows; r]; %#ok<AGROW>
            gfctT0 = [gfctT0; epochRows]; %#ok<AGROW>
            continue
        end
        [t0, t1, per, okBulk] = bulkEpochColumns(V, nCols, iKey, nSig, isIcgem2);
        if ~okBulk, break, end
        varNum = [varNum; V(:, 1:2), V(:, 3:4), t0, t1, per]; %#ok<AGROW>
        varT = [varT; repmat(recordKeys(iKey), nRec, 1)]; %#ok<AGROW>
    end
end
if okBulk && ~isempty(varNum)
    varRows = [varT, num2cell(varNum)];
end
end

function [groupValues, groupWidths, okBulk] = bulkGroups(body, recordKeys)
%BULKGROUPS Each record key's lines as numeric blocks, one per line width.
%   GROUPVALUES{iKey} is a cell of key-stripped value matrices and
%   GROUPWIDTHS{iKey} their column counts; OKBULK false for a 'dot' line
%   or a group that does not parse cleanly.
groupValues = cell(1, 5); groupWidths = cell(1, 5);  % per width-subgroup
okBulk = true;
if ~isempty(regexp(body, '^[ \t]*dot[ \t]', 'once', 'lineanchors'))
    % ICGEM 'dot' secular lines: handled by the line parser (which
    % maps them to 'trnd'); the bulk groups' iKey semantics stay
    % untouched. Static models with dot terms are small enough.
    okBulk = false;
end
for iKey = 1:5
    % [ \t]+ after the key cannot match the 't' of gfct, so the
    % 'gfc' pattern already excludes gfct lines - no filter needed
    L = regexp(body, ['^[ \t]*' recordKeys{iKey} '[ \t]+[^\n]*'], ...
        'match', 'lineanchors');
    if isempty(L), continue, end
    fl = strrep(strrep(strrep(L{1}, recordKeys{iKey}, ''), 'D', 'E'), 'd', 'e');
    nCols = numel(sscanf(fl, '%f'));
    groupText = sprintf('%s\n', L{:});  % strjoin: O(minutes) here
    groupText = strrep(groupText, recordKeys{iKey}, '');  % key token only
    groupText = strrep(strrep(groupText, 'D', 'E'), 'd', 'e');
    [V, ~, em, ni] = sscanf(groupText, '%f', [nCols, Inf]);
    V = V';
    clean = isempty(em) && ~isempty(V) && ...
        all(isstrprop(groupText(min(ni, end):end), 'wspace'));
    if clean && size(V, 1) == numel(L)
        % rectangular group (the overwhelming common case)
        groupValues{iKey} = {V}; groupWidths{iKey} = nCols;
        continue
    end
    [Vs, uniqueWidths, okRagged] = parseRaggedGroup(L, recordKeys{iKey});
    if ~okRagged
        okBulk = false;                     % genuinely dirty
        break
    end
    groupValues{iKey} = Vs; groupWidths{iKey} = uniqueWidths;
end
end

function [Vs, uniqueWidths, ok] = parseRaggedGroup(L, recordKey)
%PARSERAGGEDGROUP Bulk-parse a group of mixed line widths, one subgroup per width.
%   E.g. EIGEN-5S carries ONE gfc line with a trailing epoch among 11k
%   uniform ones. OK false when a subgroup does not parse cleanly.
lineWidths = cellfun(@(s) nnz(diff([false, ...
    ~isspace(strrep(s, recordKey, ''))]) == 1), L);
uniqueWidths = unique(lineWidths);
Vs = cell(1, numel(uniqueWidths)); ok = true;
for wi = 1:numel(uniqueWidths)
    Ls = L(lineWidths == uniqueWidths(wi));
    Js = sprintf('%s\n', Ls{:});
    Js = strrep(Js, recordKey, '');
    Js = strrep(strrep(Js, 'D', 'E'), 'd', 'e');
    [V2, ~, em2, ni2] = sscanf(Js, '%f', [uniqueWidths(wi), Inf]);
    V2 = V2';
    if ~isempty(em2) || size(V2, 1) ~= numel(Ls) || ...
            ~all(isstrprop(Js(min(ni2, end):end), 'wspace'))
        ok = false; break
    end
    Vs{wi} = V2;
end
end

function tf = isSaneDegreeOrder(V)
%ISSANEDEGREEORDER True for integer n, m with 0 <= m <= n and n bounded.
%   A sanity net: catches any aligned-but-shifted parse before it can
%   request a (date x date) coefficient matrix.
tf = ~(~all(V(:, 1) == round(V(:, 1))) || ...
        ~all(V(:, 2) == round(V(:, 2))) || ...
        any(V(:, 2) < 0 | V(:, 2) > V(:, 1)) || ...
        max(V(:, 1)) > 1e5);
end

function [r, epochRows] = bulkConstantPart(V, nCols, isGfct, nSig)
%BULKCONSTANTPART Rows [n m C S sigC sigS] of a gfc or ICGEM 1.0 gfct group.
%   A gfc line keeps columns 5-6 as sigmas under every layout (files with
%   "errors no" that carry them anyway); a gfct line without sigmas has
%   its epoch there. EPOCHROWS holds [n m t0] of the gfct epochs.
nRec = size(V, 1);
firstEpochCol = 5 + nSig;                   % columns after the sigmas
r = nan(nRec, 6);
nk = min(nCols, 6);
if isGfct && nSig == 0, nk = min(nCols, 4); end
r(:, 1:nk) = V(:, 1:nk);
epochRows = zeros(0, 3);
if isGfct && nCols >= firstEpochCol  % the gfct epoch
    epochRows = [V(:, 1:2), shLowLevel.icgemDate2Year(V(:, firstEpochCol))];
end
end

function [t0, t1, per, ok] = bulkEpochColumns(V, nCols, iKey, nSig, isIcgem2)
%BULKEPOCHCOLUMNS Epochs and period of a variable-term group (iKey 2..5).
%   iKey 2 is an ICGEM 2.0 gfct piece, 3 trnd, 4 acos, 5 asin. OK false
%   when the group is narrower than its layout needs.
nRec = size(V, 1);
firstEpochCol = 5 + nSig;                   % columns after the sigmas
t0 = nan(nRec, 1); t1 = t0; per = t0; ok = true;
if iKey == 2  % gfct, ICGEM 2.0 piece
    if nCols < firstEpochCol + 1, ok = false; return, end
    t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
    t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
elseif isIcgem2
    % 2.0 layout: ... t0 t1 [period last]
    if iKey == 3
        if nCols < firstEpochCol + 1, ok = false; return, end
        t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
        t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
    else
        if nCols < firstEpochCol + 2, ok = false; return, end
        t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
        t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
        per = V(:, firstEpochCol + 2);
    end
elseif nSig ~= 2
    % 1.0 under "errors no" / "calibrated_and_formal":
    % the spec layout; trnd has no epoch (taken from the
    % gfct line), acos/asin carry the period
    if iKey > 3
        if nCols < firstEpochCol, ok = false; return, end
        per = V(:, firstEpochCol);
    end
else
    % 1.0 disambiguation (per subgroup width, matching
    % the line parser's per-line rules exactly)
    if nCols >= 8
        t0 = shLowLevel.icgemDate2Year(V(:, 7));
        t1 = shLowLevel.icgemDate2Year(V(:, 8));
        if iKey > 3, per = ones(nRec, 1); end
    elseif nCols == 7 && iKey > 3
        per = V(:, 7);
    end
end
end

function [header, rows, varRows, gfctT0, nmax] = parseGfcByLine(fid, filename)
%PARSEGFCBYLINE The legacy line-by-line parser: header and records, from the top.
%   Skips what it cannot read (unknown keys) and stores unparseable
%   numbers as NaN; authoritative for files the bulk parser refuses.
header = struct();
nmax = 0;
rows = [];  % n m Cnm Snm sigC sigS  (gfc/gfct constant term)
varRows = {}; % {type, n, m, C, S, t0, t1, period}
gfctT0 = zeros(0, 3);  % ICGEM 1.0: [n m t0] reference epochs from gfct lines
line = fgetl(fid);
inHeader = true;
while ischar(line)
    tok = strtrim(line);
    if inHeader
        if startsWith(tok, 'end_of_head')
            inHeader = false;
            checkNorm(header, filename);
            nSig = sigmaColumns(header);
        elseif ~isempty(tok) && ~startsWith(tok, '#')
            header = addHeaderLine(header, tok);
        end
    elseif ~isempty(tok) && ~startsWith(tok, '#')
        parts = strsplit(tok);
        key = lower(parts{1});
        % FORTRAN D-exponents: str2double returns NaN for them (CI-
        % verified), which silently corrupted D-files to NaN above
        % the switch degree. Normalize numeric parts only (the key
        % 'dot' must survive).
        parts(2:end) = strrep(strrep(parts(2:end), 'D', 'E'), 'd', 'e');
        isIcgem2 = isIcgem2Format(header);
        % parts{k0} is the first column after the sigmas
        k0 = 6 + nSig;
        if strcmp(key, 'gfc') || (strcmp(key, 'gfct') && ~isIcgem2)
            n = str2double(parts{2});
            m = str2double(parts{3});
            Cnm = str2double(parts{4});
            Snm = str2double(parts{5});
            isT = strcmp(key, 'gfct');
            if numel(parts) >= 7 && ~(isT && nSig == 0)
                sC = str2double(parts{6});
                sS = str2double(parts{7});
            else
                sC = NaN; sS = NaN;
            end
            rows(end+1, :) = [n m Cnm Snm sC sS]; %#ok<AGROW>
            nmax = max(nmax, n);
            if isT && numel(parts) >= k0
                % ICGEM 1.0: reference epoch of this coefficient
                gfctT0(end+1, :) = ...
                    [n m shLowLevel.icgemDate2Year(str2double(parts{k0}))]; %#ok<AGROW>
            end
        elseif strcmp(key, 'gfct')                     % ICGEM 2.0 piece
            needColumns(parts, k0 + 1, filename);
            n = str2double(parts{2});
            m = str2double(parts{3});
            t0 = shLowLevel.icgemDate2Year(str2double(parts{k0}));
            t1 = shLowLevel.icgemDate2Year(str2double(parts{k0 + 1}));
            varRows(end+1,:) = {'gfct', n, m, str2double(parts{4}), ...
                str2double(parts{5}), t0, t1, NaN}; %#ok<AGROW>
            nmax = max(nmax, n);
        elseif any(strcmp(key, {'trnd', 'dot', 'acos', 'asin'}))
            varRows(end+1,:) = variableTermRecord(parts, key, k0, nSig, ...
                isIcgem2, filename); %#ok<AGROW>
            nmax = max(nmax, varRows{end, 2});
        end
    end
    line = fgetl(fid);
end
end

function rec = variableTermRecord(parts, key, k0, nSig, isIcgem2, filename)
%VARIABLETERMRECORD One trnd/dot/acos/asin line as {type, n, m, C, S, t0, t1, period}.
%   PARTS{K0} is the first column after the sigmas.
if strcmp(key, 'dot'), key = 'trnd'; end   % ICGEM synonym
n = str2double(parts{2});
m = str2double(parts{3});
Cval = str2double(parts{4});
Sval = str2double(parts{5});
t0 = NaN; t1 = NaN; period = NaN;
if isIcgem2
    % 2.0: trnd -> ... [sigmas] t0 t1
    %      acos/asin -> ... [sigmas] t0 t1 period[yr]
    if strcmp(key, 'trnd')
        needColumns(parts, k0 + 1, filename);
        t0 = shLowLevel.icgemDate2Year(str2double(parts{k0}));
        t1 = shLowLevel.icgemDate2Year(str2double(parts{k0 + 1}));
    else
        % 2.0 layout (GRGS RL05, spec):
        % ... [sigmas] t0 t1 period
        needColumns(parts, k0 + 2, filename);
        t0 = shLowLevel.icgemDate2Year(str2double(parts{k0}));
        t1 = shLowLevel.icgemDate2Year(str2double(parts{k0 + 1}));
        period = str2double(parts{k0 + 2});
    end
elseif nSig ~= 2
    % 1.0 under "errors no" / "calibrated_and_formal":
    % the spec layout; trnd has no epoch (the gfct line
    % gives it), acos/asin carry the period
    if ~strcmp(key, 'trnd')
        needColumns(parts, k0, filename);
        period = str2double(parts{k0});
    end
else
    % 1.0 conventions vary; disambiguation (documented):
    %  - 8 columns on acos/asin: col 8 is the PERIOD [yr],
    %    reference epoch comes from the gfct line (EIGEN
    %    style)
    %  - >= 9 columns: cols 8/9 are t0/t1 (period = 1 yr),
    %    preserving pre-v2.1 behavior for existing files
    if numel(parts) >= 9
        t0 = shLowLevel.icgemDate2Year(str2double(parts{8}));
        t1 = shLowLevel.icgemDate2Year(str2double(parts{9}));
        if ~strcmp(key, 'trnd'), period = 1.0; end
    elseif numel(parts) == 8 && ~strcmp(key, 'trnd')
        period = str2double(parts{8});
    end
end
rec = {key, n, m, Cval, Sval, t0, t1, period};
end

function [C, S, sigmaC, sigmaS] = assembleStatic(rows, nmax)
%ASSEMBLESTATIC Coefficient and sigma matrices, C(n+1,m+1), from the record rows.
C = zeros(nmax+1, nmax+1);
S = zeros(nmax+1, nmax+1);
sigmaC = nan(nmax+1, nmax+1);
sigmaS = nan(nmax+1, nmax+1);
for k = 1:size(rows,1)
    n = rows(k,1); m = rows(k,2);
    C(n+1,m+1) = rows(k,3);
    S(n+1,m+1) = rows(k,4);
    sigmaC(n+1,m+1) = rows(k,5);
    sigmaS(n+1,m+1) = rows(k,6);
end
end

function warnIfTruncated(header, rows, varRows, filename)
%WARNIFTRUNCATED Warn when the records fall short of the header's max_degree.
%   Completeness against the header's own announcement (audit F-16): a
%   truncated download parses cleanly and looks plausible on a map, so
%   the record count is checked against the (max_degree+1)(max_degree+2)/2
%   triangle the header promises.
if isempty(rows)
    nmSeen = zeros(0, 2);                       % gfct-only files
else
    nmSeen = rows(:, 1:2);
end
if ~isempty(varRows)
    isP = strcmp(varRows(:, 1), 'gfct');
    nmSeen = [nmSeen; cell2mat(varRows(isP, 2:3))];
end
nmSeen = unique(nmSeen, 'rows');
if isfield(header, 'max_degree') && isnumeric(header.max_degree) && ...
        isfinite(header.max_degree) && ~isempty(nmSeen)
    % legitimate files start above degree 0 (many GRACE products carry
    % no n = 0..1), so the expected triangle is counted from the lowest
    % degree the file itself provides. Two truncation signatures:
    %   (a) the file never reaches the max_degree the header announces
    %   (b) it reaches it, but a large fraction of the triangle between
    %       min and max is missing (a cut lands mid-triangle) - gated at
    %       >= 50% present so sparse single-record fixtures stay quiet
    hd = header.max_degree;
    minSeen = min(nmSeen(:, 1));
    expectRec = (hd + 1) * (hd + 2) / 2 - minSeen * (minSeen + 1) / 2;
    got = size(nmSeen, 1);
    nmaxSeen = max(nmSeen(:, 1));
    % dirty files lose ISOLATED lines (a fraction of a percent); a
    % truncation cut removes a tail. Cap (b) at 95% so the former
    % stays quiet while a mid-triangle cut still warns.
    frac = got / expectRec;
    % (b) additionally requires a real-model-sized triangle: single-
    % record teaching fixtures (expect < 50) cannot be 'truncated'
    if nmaxSeen < hd || (expectRec >= 50 && frac >= 0.5 && frac <= 0.95)
        warning('shLowLevel:shReadGFC:incomplete', ...
            ['%s: %d of %d coefficient records (degrees %d..%d) for ' ...
             'the header''s max_degree %d - truncated file?'], filename, ...
            got, expectRec, minSeen, nmaxSeen, hd);
    end
end
end

function warnBadRecords(rows, filename)
%WARNBADRECORDS Warn about C/S values that did not parse (stored as NaN).
%   Corrupt numeric fields parse to NaN and would otherwise propagate
%   silently through every synthesis (audit F-17).
badRec = false(0, 1);
if ~isempty(rows)
    badRec = isnan(rows(:, 3)) | isnan(rows(:, 4));
end
if any(badRec)
    kb = find(badRec, 1);
    warning('shLowLevel:shReadGFC:badRecord', ...
        '%s: %d unparseable C/S value(s), first at n=%d m=%d (stored as NaN).', ...
        filename, nnz(badRec), rows(kb, 1), rows(kb, 2));
end
end

function [vt, C, S] = assembleVariableTerms(varRows, gfctT0, C, S)
%ASSEMBLEVARIABLETERMS The variableTerms struct array; C, S take the latest gfct piece.
%   ICGEM 2.0: gfct pieces live in variableTerms; the most recent piece
%   is exposed in C/S so static use of the model remains meaningful. C
%   and S come back unchanged when there is no piece.
if isempty(varRows)
    vt = struct('type',{},'n',{},'m',{},'C',{},'S',{}, ...
        't0',{},'t1',{},'period',{});
    return
end
% vectorized assembly (v3.1.1): the per-element struct growth was
% O(N^2) at GRGS scale. Patch missing t0 from the 1.0 gfct epochs
% first, then build the struct array in one call.
vN = cell2mat(varRows(:, 2:8));
if ~isempty(gfctT0)
    miss = isnan(vN(:, 5));
    if any(miss)
        [tf, loc] = ismember(vN(miss, 1:2), gfctT0(:, 1:2), 'rows');
        idxm = find(miss);
        vN(idxm(tf), 5) = gfctT0(loc(tf), 3);
    end
end
vt = struct('type', varRows(:, 1)', ...
    'n', num2cell(vN(:, 1))', 'm', num2cell(vN(:, 2))', ...
    'C', num2cell(vN(:, 3))', 'S', num2cell(vN(:, 4))', ...
    't0', num2cell(vN(:, 5))', 't1', num2cell(vN(:, 6))', ...
    'period', num2cell(vN(:, 7))');

isPiece = strcmp({vt.type}, 'gfct');
if any(isPiece)
    pcs = vt(isPiece);
    [~, ord] = sort([pcs.t0]);
    for q = ord(:)'
        C(pcs(q).n+1, pcs(q).m+1) = pcs(q).C;
        S(pcs(q).n+1, pcs(q).m+1) = pcs(q).S;
    end
end
end

function [GM, R, modelname] = referenceConstants(header)
%REFERENCECONSTANTS GM, R and the model name from the header, with the fallbacks.
if isfield(header, 'earth_gravity_constant')
    GM = header.earth_gravity_constant;
elseif isfield(header, 'GM')
    GM = header.GM;
else
    GM = 3.986004415e14; % fallback, GRACE-era convention
end

if isfield(header, 'radius')
    R = header.radius;
elseif isfield(header, 'R')
    R = header.R;
else
    R = 6378136.3; % fallback, GRACE-era convention
end

if isfield(header, 'x_modelname') || isfield(header, 'modelname')
    if isfield(header,'modelname'), modelname = header.modelname;
    else, modelname = header.x_modelname; end
else
    modelname = '';
end
end

function releaseFile(fid, tmpDir)
%RELEASEFILE Close the file (when it was opened), then drop the gunzip folder.
if fid >= 0 && ~isempty(fopen(fid))
    fclose(fid);
end
if ~isempty(tmpDir) && isfolder(tmpDir)
    rmdir(tmpDir, 's');
end
end

function checkNorm(header, filename)
%CHECKNORM Refuse coefficients that are not fully normalised (ICGEM 2023 p. 2).
if ~isfield(header, 'norm')
    return                                      % the spec's default
end
nv = lower(strtrim(char(string(header.norm))));
if ~strcmp(nv, 'fully_normalized')
    error('shLowLevel:shReadGFC:notFullyNormalized', ...
        ['%s: header "norm %s" - only fully normalised coefficients are ' ...
         'read; every function of the toolbox assumes them.'], filename, nv);
end
end

function nSig = sigmaColumns(header)
%SIGMACOLUMNS Sigma columns per record from the header's errors keyword.
%   ICGEM format 2023 pp. 3-4: "no" 0, "formal" or "calibrated" 2,
%   "calibrated_and_formal" 4. A file without the keyword, or with
%   another value, keeps the 2-column layout the reader always used.
nSig = 2;
if ~isfield(header, 'errors')
    return
end
switch lower(strtrim(char(string(header.errors))))
    case 'no'
        nSig = 0;
    case 'calibrated_and_formal'
        nSig = 4;
end
end

function tf = isIcgem2Format(header)
%ISICGEM2FORMAT True when the header's format keyword names ICGEM 2.0.
%   Header values are char or numeric; a numeric format is never 2.0.
tf = isfield(header, 'format') && ...
    contains(lower(char(string(header.format))), 'icgem2.0');
end

function needColumns(parts, k, filename)
%NEEDCOLUMNS Refuse a record shorter than the header's errors layout demands.
if numel(parts) < k
    error('shLowLevel:shReadGFC:badLayout', ...
        ['%s: a "%s" record has %d parameters where the header''s errors ' ...
         'layout needs %d (ICGEM format 2023 pp. 3-4): %s'], filename, ...
        parts{1}, numel(parts) - 1, k - 1, strjoin(parts, ' '));
end
end
