function tn = readTN13(filename)
%READTN13 Read a GRACE/GRACE-FO TN-13 geocenter (degree-1) file.
%
%   TN = shLowLevel.readTN13(FILENAME) parses the official TN-13 product
%   (JPL/CSR/GFZ, e.g. TN-13_GEOC_CSR_RL06.txt): data lines
%       GRCOF2  n  m  Clm  Slm  Clm_sig  Slm_sig  begin  end
%   with n=1, m=0/1 and begin/end epochs yyyymmdd.hhmm. Line pairs
%   (m=0, m=1) sharing the same interval are combined into one monthly
%   record with the interval mid-point as epoch.
%
%   Inputs
%     filename  char/string  path (.txt, or .gz which is gunzipped)
%   Outputs
%     tn  (1,1) struct  fields
%       C10, C11, S11        (K,1) double  degree-1 Stokes coefficients
%       epochStart, epochStop (K,1) double  interval bounds [decimal
%                            years] (readTN14's names)
%       epochs (K,1) double  interval mid-points [decimal years]
%       sigmaC10, sigmaC11, sigmaS11 (K,1) double  1-sigma
%   Removed in 11.0.0: t0, t1, epoch, sigC10, sigC11, sigS11 (use
%   epochStart, epochStop, epochs, sigmaC10, sigmaC11, sigmaS11).
%
%   Format assumption (documented): columns are whitespace-separated in
%   the order above; header lines (anything not starting with GRCOF2)
%   are skipped. Verify against your file's yaml header on first use.
%
%   Error identifiers
%     shLowLevel:readTN13:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:readTN13:badDegree
%         a record is not degree 1 - TN-13 carries the geocentre only
%     shLowLevel:readTN13:badLine
%         a GRCOF2 line does not parse into its nine numeric fields
%     shLowLevel:readTN13:fileNotFound
%         the file does not exist
%     shLowLevel:readTN13:noData
%         no GRCOF2 record was found
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
%   Absolute paths, or a bare name on the MATLAB path: Claude (Fable 5.2,
%   Opus 5.5), 2026-12-11 (v13.0.0).

arguments
    filename {mustBeTextScalar}
end
[filename, isOk] = resolveDataFile(filename);
if ~isOk
    error('shLowLevel:readTN13:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end
filename = char(filename);
if ~isfile(filename)
    error('shLowLevel:readTN13:fileNotFound', 'File not found: %s', filename);
end
if endsWith(filename, '.gz')
    tmp = tempname; mkdir(tmp);
    cleanup = onCleanup(@() rmdir(tmp, 's')); %#ok<NASGU>  the unpacked file goes with the call
    files = gunzip(filename, tmp);
    filename = files{1};
end
lines = readlines(filename);
rec = struct('t0', {}, 't1', {}, 'n', {}, 'm', {}, 'C', {}, 'S', {}, ...
    'sC', {}, 'sS', {});
for k = 1:numel(lines)
    L = strtrim(lines(k));
    if ~startsWith(L, "GRCOF2"), continue; end
    p = str2double(split(L));
    if numel(p) < 9 || any(isnan(p(2:9)))
        error('shLowLevel:readTN13:badLine', 'Unparseable GRCOF2 line: %s', L);
    end
    rec(end+1) = struct('t0', p(8), 't1', p(9), 'n', p(2), 'm', p(3), ...
        'C', p(4), 'S', p(5), 'sC', p(6), 'sS', p(7)); %#ok<AGROW>
end
if isempty(rec)
    error('shLowLevel:readTN13:noData', 'No GRCOF2 records found in %s.', filename);
end
key = [[rec.t0]', [rec.t1]'];
[uk, ~, iu] = unique(key, 'rows', 'stable');
K = size(uk, 1);
tn.epochStart = shLowLevel.icgemDate2Year(uk(:,1));
tn.epochStop = shLowLevel.icgemDate2Year(uk(:,2));
tn.epochs = (tn.epochStart + tn.epochStop) / 2;
z = nan(K, 1);
tn.C10 = z; tn.C11 = z; tn.S11 = z;
tn.sigmaC10 = z; tn.sigmaC11 = z; tn.sigmaS11 = z;
for j = 1:numel(rec)
    i = iu(j);
    if rec(j).n ~= 1
        error('shLowLevel:readTN13:badDegree', ...
            'TN-13 must contain only degree-1 lines (got n=%d).', rec(j).n);
    end
    if rec(j).m == 0
        tn.C10(i) = rec(j).C;    tn.sigmaC10(i) = rec(j).sC;
    else
        tn.C11(i) = rec(j).C;    tn.sigmaC11(i) = rec(j).sC;
        tn.S11(i) = rec(j).S;    tn.sigmaS11(i) = rec(j).sS;
    end
end
end
