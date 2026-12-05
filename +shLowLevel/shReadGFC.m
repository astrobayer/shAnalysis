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

header = struct();
nmax = 0;
rows = [];  % n m Cnm Snm sigC sigS  (gfc/gfct constant term)
varRows = {}; % {type, n, m, C, S, t0, t1, period}
gfctT0 = zeros(0, 3);  % ICGEM 1.0: [n m t0] reference epochs from gfct lines

% ---- v3.1.1 fast path: static files (the overwhelming majority, and
% the only ones that get LARGE - EGM2008-class bodies have millions of
% lines) are parsed in bulk. The per-line fgetl/str2double loop below
% costs ~30 s at n720 and minutes at n2190; the bulk path is ~100x
% faster and produces the identical rows matrix. Files with variable
% terms (gfct/trnd/dot/acos/asin) keep the proven line-by-line parser.
txtAll = fread(fid, inf, '*char')';
frewind(fid);
eoh = regexp(txtAll, 'end_of_head[^\n]*\n', 'end', 'once');
fastPath = ~isempty(eoh);
if fastPath                                     %#ok<ALIGN>
    % header: identical key/value semantics to the loop below
    hLines = strsplit(txtAll(1:eoh), '\n');
    for hk = 1:numel(hLines)
        tokH = strtrim(hLines{hk});
        if isempty(tokH) || startsWith(tokH, '#') || ...
                startsWith(tokH, 'end_of_head')
            continue
        end
        partsH = strsplit(tokH);
        if numel(partsH) >= 2
            keyH = matlab.lang.makeValidName(partsH{1});
            numvalH = str2double(partsH{2});
            if ~isnan(numvalH)
                header.(keyH) = numvalH;
            else
                header.(keyH) = partsH{2};
            end
        end
    end
    % body (v3.1.1): GROUP-WISE bulk parse. Lines are extracted per
    % record key (gfc/gfct/trnd/acos/asin; 'dot' is skipped exactly as
    % the line parser skips unknown keys) and each uniform group goes
    % through one sscanf - this covers variable-term files too (GRGS
    % mean fields, ~10^5..10^6 records; the per-line loop with per-line
    % calendarDuration dates took tens of minutes). Column bookkeeping:
    % V is KEY-STRIPPED, so legacy parts{k} maps to V(:, k-1). Any
    % group failing the consumed-everything check drops the whole file
    % to the legacy line parser (its skip/NaN semantics stay
    % authoritative for dirty records).
    checkNorm(header, filename);
    nSig = sigmaColumns(header);
    body = txtAll(eoh+1:end);
    body = regexprep(body, '^\s*#[^\n]*\n', '', 'lineanchors');
    isIcgem2 = isIcgem2Format(header);
    recordKeys = {'gfc', 'gfct', 'trnd', 'acos', 'asin'};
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
        % ragged group (e.g. EIGEN-5S carries ONE gfc line with a
        % trailing epoch among 11k uniform ones): split by numeric
        % width and bulk-parse each subgroup separately
        lineWidths = cellfun(@(s) nnz(diff([false, ...
            ~isspace(strrep(s, recordKeys{iKey}, ''))]) == 1), L);
        uniqueWidths = unique(lineWidths);
        Vs = cell(1, numel(uniqueWidths)); ok2 = true;
        for wi = 1:numel(uniqueWidths)
            Ls = L(lineWidths == uniqueWidths(wi));
            Js = sprintf('%s\n', Ls{:});
            Js = strrep(Js, recordKeys{iKey}, '');
            Js = strrep(strrep(Js, 'D', 'E'), 'd', 'e');
            [V2, ~, em2, ni2] = sscanf(Js, '%f', [uniqueWidths(wi), Inf]);
            V2 = V2';
            if ~isempty(em2) || size(V2, 1) ~= numel(Ls) || ...
                    ~all(isstrprop(Js(min(ni2, end):end), 'wspace'))
                ok2 = false; break
            end
            Vs{wi} = V2;
        end
        if ~ok2
            okBulk = false;                     % genuinely dirty
            break
        end
        groupValues{iKey} = Vs; groupWidths{iKey} = uniqueWidths;
    end
    if okBulk && isempty(groupValues{1}) && isempty(groupValues{2})
        error('shLowLevel:shReadGFC:noData', ...
            'No gfc/gfct data records found in %s', filename);
    end
    varNum = zeros(0, 7);                       % n m C S t0 t1 period
    varT = cell(0, 1);
    if okBulk
        for iKey = 1:5
            if isempty(groupValues{iKey}) || ~okBulk, continue, end
            for si = 1:numel(groupValues{iKey})
                V = groupValues{iKey}{si}; nCols = groupWidths{iKey}(si); nRec = size(V, 1);
                % sanity net: n, m integer, 0 <= m <= n, n bounded -
                % catches any aligned-but-shifted parse before it can
                % request a (date x date) coefficient matrix
                if ~all(V(:, 1) == round(V(:, 1))) || ...
                        ~all(V(:, 2) == round(V(:, 2))) || ...
                        any(V(:, 2) < 0 | V(:, 2) > V(:, 1)) || ...
                        max(V(:, 1)) > 1e5
                    okBulk = false; break
                end
                nmax = max(nmax, max(V(:, 1)));
                % columns after the sigmas sit at V(:, 4 + nSig + k)
                firstEpochCol = 5 + nSig;
                if iKey <= 2 && ~(iKey == 2 && isIcgem2)
                    % gfc, and gfct under ICGEM 1.0: the constant part.
                    % gfc keeps columns 5-6 as sigmas under every layout
                    % (files with "errors no" that carry them anyway);
                    % a gfct line without sigmas has its epoch there
                    r = nan(nRec, 6);
                    nk = min(nCols, 6);
                    if iKey == 2 && nSig == 0, nk = min(nCols, 4); end
                    r(:, 1:nk) = V(:, 1:nk);
                    rows = [rows; r]; %#ok<AGROW>
                    if iKey == 2 && nCols >= firstEpochCol  % the gfct epoch
                        gfctT0 = [gfctT0; V(:, 1:2), ...
                            shLowLevel.icgemDate2Year(V(:, firstEpochCol))]; %#ok<AGROW>
                    end
                    continue
                end
                t0 = nan(nRec, 1); t1 = t0; per = t0;
                if iKey == 2  % gfct, ICGEM 2.0 piece
                    if nCols < firstEpochCol + 1, okBulk = false; break, end
                    t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
                    t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
                elseif isIcgem2
                    % 2.0 layout: ... t0 t1 [period last]
                    if iKey == 3
                        if nCols < firstEpochCol + 1, okBulk = false; break, end
                        t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
                        t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
                    else
                        if nCols < firstEpochCol + 2, okBulk = false; break, end
                        t0 = shLowLevel.icgemDate2Year(V(:, firstEpochCol));
                        t1 = shLowLevel.icgemDate2Year(V(:, firstEpochCol + 1));
                        per = V(:, firstEpochCol + 2);
                    end
                elseif nSig ~= 2
                    % 1.0 under "errors no" / "calibrated_and_formal":
                    % the spec layout; trnd has no epoch (taken from the
                    % gfct line), acos/asin carry the period
                    if iKey > 3
                        if nCols < firstEpochCol, okBulk = false; break, end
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
                varNum = [varNum; V(:, 1:2), V(:, 3:4), t0, t1, per]; %#ok<AGROW>
                varT = [varT; repmat(recordKeys(iKey), nRec, 1)]; %#ok<AGROW>
            end
        end
    end
    if okBulk
        if ~isempty(varNum)
            varRows = [varT, num2cell(varNum)];
        end
    else
        fastPath = false;                       % dirty -> line parser
        header = struct(); rows = []; nmax = 0;
        varRows = {}; gfctT0 = zeros(0, 3);
        varNum = zeros(0, 7); varT = cell(0, 1); %#ok<NASGU>
    end
end
if ~fastPath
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
    else
        if ~isempty(tok) && ~startsWith(tok, '#')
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
                varRows(end+1,:) = {key, n, m, Cval, Sval, t0, t1, period}; %#ok<AGROW>
                nmax = max(nmax, n);
            end
        end
    end
    line = fgetl(fid);
end
end                                             % fastPath / legacy

if isempty(rows) && isempty(varRows)
    error('shLowLevel:shReadGFC:noData', 'No gfc/gfct data records found in %s', filename);
end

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

% completeness against the header's own announcement (audit F-16): a
% truncated download parses cleanly and looks plausible on a map, so the
% record count is checked against the (max_degree+1)(max_degree+2)/2
% triangle the header promises.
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
% corrupt numeric fields parse to NaN and would otherwise propagate
% silently through every synthesis (audit F-17)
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

model.header = header;
model.nmax = nmax;
model.C = C;
model.S = S;
model.sigmaC = sigmaC;
model.sigmaS = sigmaS;

if isempty(varRows)
    model.variableTerms = struct('type',{},'n',{},'m',{},'C',{},'S',{}, ...
        't0',{},'t1',{},'period',{});
else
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
    model.variableTerms = vt;

    % ICGEM 2.0: gfct pieces live in variableTerms; expose the most recent
    % piece in C/S so static use of the model remains meaningful
    isPiece = strcmp({vt.type}, 'gfct');
    if any(isPiece)
        pcs = vt(isPiece);
        [~, ord] = sort([pcs.t0]);
        for q = ord(:)'
            C(pcs(q).n+1, pcs(q).m+1) = pcs(q).C;
            S(pcs(q).n+1, pcs(q).m+1) = pcs(q).S;
        end
        model.C = C; model.S = S;
    end
end

if isfield(header, 'earth_gravity_constant')
    model.GM = header.earth_gravity_constant;
elseif isfield(header, 'GM')
    model.GM = header.GM;
else
    model.GM = 3.986004415e14; % fallback, GRACE-era convention
end

if isfield(header, 'radius')
    model.R = header.radius;
elseif isfield(header, 'R')
    model.R = header.R;
else
    model.R = 6378136.3; % fallback, GRACE-era convention
end

if isfield(header, 'x_modelname') || isfield(header, 'modelname')
    if isfield(header,'modelname'), model.modelname = header.modelname;
    else, model.modelname = header.x_modelname; end
else
    model.modelname = '';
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
