function writeSINEX(filename, neq, GM, R, varargin)
%WRITESINEX Write the normal equations of a gravity-field solution as SINEX.
%
%   shLowLevel.writeSINEX(FILENAME, NEQ, GM, R) writes a SINEX 2.02 file with
%   the blocks FILE/REFERENCE, FILE/COMMENT, SOLUTION/STATISTICS,
%   SOLUTION/ESTIMATE, SOLUTION/APRIORI, SOLUTION/NORMAL_EQUATION_VECTOR and
%   SOLUTION/NORMAL_EQUATION_MATRIX U, in the layout of the ITSG-Grace
%   normal equations (TU Graz): parameters CN and SN, the degree under CODE,
%   the order under SOLN, the conventions (GM, R, tide system) as key and
%   value in FILE/COMMENT. shLowLevel.readSINEX reads it back.
%
%   With the parameters x, their a priori values x0 and the reduced
%   observations l = observed - computed(x0) of weight P the file holds
%       N = A'PA,   n = A'Pl,   l'Pl,
%   and x = x0 + inv(N) n wherever nothing else constrains the solution. N
%   and n are written with 15 digits, x and x0 with 15, the sigmas with 5.
%
%   The matrix takes Q (Q + 1) / 2 numbers: at degree 96 (Q = 9405) 1.2 GB
%   of text, 0.5 GB as .gz. A FILENAME ending in .gz is compressed; the text
%   is written to a temporary folder first.
%
%   Inputs
%     filename  char/string  absolute path of the file, *.snx or *.snx.gz;
%               its folder must exist, a file there is overwritten
%     neq       (1,1) struct  the normal equations, in one order of the
%               parameters:
%               n, m, cs   (Q x 1) double  degree, order, 0 for C, 1 for S
%                          (as shLowLevel.readSINEX returns them)
%               x, sig     (Q x 1) double  estimate and formal sigma
%               x0         (Q x 1) double  a priori values
%               N          (Q x Q) double  normal matrix, symmetric
%               rhs        (Q x 1) double  right-hand side n for x - x0
%               lPl        (1,1) double  weighted square sum of O - C
%               nobs       (1,1) double  number of observations; the degrees
%                          of freedom are written as nobs - Q
%     GM        (1,1) double  [m^3/s^2]
%     R         (1,1) double  [m]
%
%   Outputs
%     none - the file on disk
%
%   Options
%     Span (NaT(1, 0)) (1,2) datetime  begin and end of the data; it also
%         gives the reference epoch, its middle. The default, empty, writes
%         00:000:00000, which means "unknown"
%     ModelName ("shAnalysis_export") string  modelname, and DESCRIPTION
%     TideSystem ("unknown") string  tide_system ("zero_tide", ...)
%     Agency ("---") string  the header's agency code, three characters
%     Contact ("") string  CONTACT in FILE/REFERENCE; "" writes none
%     Software ("shAnalysis") string  SOFTWARE in FILE/REFERENCE
%     Comment ("") (1,:) string  lines written first in FILE/COMMENT, up to
%         79 characters each (longer ones are broken at blanks)
%
%   Example
%     neq = struct('n', [2; 2; 2], 'm', [0; 1; 1], 'cs', [0; 0; 1], ...
%         'x', [-4.8e-4; 1e-10; 2e-10], 'sig', [1; 1; 1] * 1e-12, ...
%         'x0', [-4.8e-4; 0; 0], 'N', eye(3) * 1e24, ...
%         'rhs', [0; 1e14; 2e14], 'lPl', 6e4, 'nobs', 1000);
%     f = fullfile(tempdir, "small.snx");
%     shLowLevel.writeSINEX(f, neq, 3.986004415e14, 6378136.3, ...
%         TideSystem = "zero_tide");
%     back = shLowLevel.readSINEX(f);
%
%   Error identifiers
%     shLowLevel:writeSINEX:badInput
%         a field of NEQ is missing, of another size or not finite, or a
%         degree and order do not belong together
%     shLowLevel:writeSINEX:notSymmetric
%         N differs from its transpose by more than rounding
%     shLowLevel:writeSINEX:badOption
%         Span is not two ascending times, or Agency not three characters
%     shLowLevel:writeSINEX:cannotOpen
%         the file cannot be opened for writing (is the folder there?)
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.6),
%   2026-12-30 (v14.3.0).
%
%   See also shLowLevel.readSINEX, shLowLevel.neqCombine, shLowLevel.writeGFC.

arguments
    filename {mustBeTextScalar}
    neq (1,1) struct
    GM (1,1) double {mustBePositive}
    R (1,1) double {mustBePositive}
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("writeSINEX", "Span", varargin);
data = dataArguments_writeSINEX(dataPairs{:});
checkEquations(neq);
if ~isempty(data.Span) && ~(numel(data.Span) == 2 && data.Span(1) < data.Span(2))
    error('shLowLevel:writeSINEX:badOption', 'Span must be [begin end], ascending.');
end
if strlength(opts.Agency) ~= 3
    error('shLowLevel:writeSINEX:badOption', ...
        'Agency must have three characters, not "%s".', opts.Agency);
end

target = string(filename);
file = target;
if endsWith(target, ".gz")
    tmp = tempname; mkdir(tmp);
    clTmp = onCleanup(@() rmdir(tmp, 's'));
    [~, name] = fileparts(target);
    file = fullfile(tmp, name);
end
fid = fopen(file, 'w');
if fid < 0
    error('shLowLevel:writeSINEX:cannotOpen', 'Cannot open %s for writing.', file);
end
cl = onCleanup(@() fclose(fid));
writeHead(fid, neq, GM, R, opts, data.Span);
writeParameters(fid, neq, data.Span);
writeMatrix(fid, neq.N);
fprintf(fid, '%%ENDSNX\n');
clear cl                                       % closes the file

if file ~= target
    made = gzip(file, tmp);
    [ok, why] = movefile(made{1}, target, 'f');
    if ~ok
        error('shLowLevel:writeSINEX:cannotOpen', 'Cannot write %s: %s', target, why);
    end
end
end

function data = dataArguments_writeSINEX(data)
arguments
    data.Span datetime = NaT(1, 0)
end
end

function checkEquations(neq)
%CHECKEQUATIONS  Refuse equations with a field missing, of another size or not finite.
need = ["n" "m" "cs" "x" "sig" "x0" "rhs" "N" "lPl" "nobs"];
absent = need(~isfield(neq, need));
if ~isempty(absent)
    error('shLowLevel:writeSINEX:badInput', 'NEQ lacks %s.', strjoin(absent, ', '));
end
Q = numel(neq.n);
for f = need
    v = neq.(f);
    want = [Q 1];
    if f == "N", want = [Q Q]; elseif ismember(f, ["lPl" "nobs"]), want = [1 1]; end
    if Q == 0 || ~isnumeric(v) || ~isequal(size(v), want) || ~all(isfinite(v), 'all')
        error('shLowLevel:writeSINEX:badInput', ...
            'NEQ.%s must be a finite %d x %d array.', f, want(1), want(2));
    end
end
isInt = @(v) all(v == round(v) & v >= 0);
if ~isInt(neq.n) || ~isInt(neq.m) || any(neq.m > neq.n) || ...
        ~all(ismember(neq.cs, [0 1])) || any(neq.cs == 1 & neq.m == 0)
    error('shLowLevel:writeSINEX:badInput', ...
        'Degrees, orders and cs must be those of coefficients C(n,m), S(n,m).');
end
off = max(abs(neq.N - neq.N.'), [], 'all');    % one triangle is written
if off > 1e-9 * max(abs(diag(neq.N)))
    error('shLowLevel:writeSINEX:notSymmetric', ...
        'N differs from its transpose by up to %.3g.', off);
end
end

function writeHead(fid, neq, GM, R, opts, span)
%WRITEHEAD  Header line and the blocks FILE/REFERENCE, FILE/COMMENT and STATISTICS.
[first, last] = deal("00:000:00000");
if ~isempty(span), first = sinexTime(span(1)); last = sinexTime(span(2)); end
Q = numel(neq.n);
fprintf(fid, '%%=SNX 2.02 %s %s %s %s %s C %05d 2\n', opts.Agency, ...
    sinexTime(datetime('now', TimeZone = 'UTC')), opts.Agency, first, last, Q);
rule(fid);
fprintf(fid, '+FILE/REFERENCE\n');
fprintf(fid, '*INFO_TYPE_________ INFO%s\n', repmat('_', 1, 56));
fprintf(fid, ' %-18s %s\n', 'DESCRIPTION', opts.ModelName);
if opts.Contact ~= "", fprintf(fid, ' %-18s %s\n', 'CONTACT', opts.Contact); end
fprintf(fid, ' %-18s %s\n', 'SOFTWARE', opts.Software);
fprintf(fid, '-FILE/REFERENCE\n');
rule(fid);
fprintf(fid, '+FILE/COMMENT\n');
for line = opts.Comment(:).'
    if line == "", continue, end
    fprintf(fid, ' %s\n', wrapped(line, 79));
end
fprintf(fid, ' %-22s %s\n', 'modelname', opts.ModelName);
fprintf(fid, ' %-22s %s\n', 'product_type', 'gravity_field');
fprintf(fid, ' %-22s %.16e\n', 'earth_gravity_constant', GM);
fprintf(fid, ' %-22s %.16e\n', 'radius', R);
fprintf(fid, ' %-22s %d\n', 'max_degree', max(neq.n));
fprintf(fid, ' %-22s %s\n', 'norm', 'fully_normalized');
fprintf(fid, ' %-22s %s\n', 'tide_system', opts.TideSystem);
fprintf(fid, ' %-22s %s\n', 'errors', 'formal');
fprintf(fid, '-FILE/COMMENT\n');
rule(fid);
fprintf(fid, '+SOLUTION/STATISTICS\n');
fprintf(fid, '*____STATISTICAL_PARAMETER_____ _______VALUE(S)_______\n');
fprintf(fid, ' %-30s %22d\n', 'NUMBER OF DEGREES OF FREEDOM', neq.nobs - Q);
fprintf(fid, ' %-30s %22d\n', 'NUMBER OF OBSERVATIONS', neq.nobs);
fprintf(fid, ' %-30s %22d\n', 'NUMBER OF UNKNOWNS', Q);
fprintf(fid, ' %-30s %22.15e\n', 'WEIGHTED SQUARE SUM OF O-C', neq.lPl);
fprintf(fid, '-SOLUTION/STATISTICS\n');
rule(fid);
end

function writeParameters(fid, neq, span)
%WRITEPARAMETERS  The blocks with one line per parameter: ESTIMATE, APRIORI, VECTOR.
epoch = "00:000:00000";
if ~isempty(span), epoch = sinexTime(span(1) + diff(span) / 2); end
Q = numel(neq.n);
type = ["CN"; "SN"];
part = compose(" %5d %-6s %4d -- %4d ", (1:Q).', type(neq.cs + 1), neq.n, neq.m) + ...
    epoch + " ---- 2 ";
head = '*INDEX _TYPE_ CODE PT SOLN _REF_EPOCH__ UNIT S ';
block = @(name, title, lines) fprintf(fid, '+%s\n%s%s\n%s\n-%s\n', name, head, title, ...
    strjoin(part + lines, newline), name);
block('SOLUTION/ESTIMATE', '___ESTIMATED_VALUE___ __STD_DEV__', ...
    compose("%21.14e %11.4e", neq.x, neq.sig));
rule(fid);
block('SOLUTION/APRIORI', '____APRIORI_VALUE____ __STD_DEV__', ...
    compose("%21.14e %11.4e", neq.x0, zeros(Q, 1)));
rule(fid);
block('SOLUTION/NORMAL_EQUATION_VECTOR', '___RIGHT_HAND_SIDE___', ...
    compose("%21.14e", neq.rhs));
rule(fid);
end

function writeMatrix(fid, N)
%WRITEMATRIX  The upper triangle, three elements of a row per line.
fprintf(fid, '+SOLUTION/NORMAL_EQUATION_MATRIX U\n');
fprintf(fid, '*PARA1 PARA2 _______PARA2+0_______ _______PARA2+1_______ _______PARA2+2_______\n');
Q = size(N, 1);
N = (N + N.') / 2;
for i = 1:Q
    row = N(i:Q, i).';                         % a column is contiguous: N is symmetric
    k = 3 * floor(numel(row) / 3);
    j = i:3:(i + k - 1);
    fprintf(fid, ' %5d %5d %21.14e %21.14e %21.14e\n', ...
        [repmat(i, 1, numel(j)); j; reshape(row(1:k), 3, [])]);
    if k < numel(row)
        fprintf(fid, ' %5d %5d%s\n', i, i + k, sprintf(' %21.14e', row(k+1:end)));
    end
end
fprintf(fid, '-SOLUTION/NORMAL_EQUATION_MATRIX U\n');
end

function rule(fid)
%RULE  The comment line between two blocks.
fprintf(fid, '*%s\n', repmat('-', 1, 79));
end

function t = sinexTime(when)
%SINEXTIME  YY:DDD:SSSSS of a datetime.
t = compose("%02d:%03d:%05d", mod(year(when), 100), day(when, 'dayofyear'), ...
    floor(seconds(timeofday(when))));
end

function lines = wrapped(text, width)
%WRAPPED  The text in lines of at most width characters, broken at blanks.
lines = strings(0, 1);
now = "";
for word = split(text).'
    if now ~= "" && strlength(now) + 1 + strlength(word) > width
        lines(end+1, 1) = now; %#ok<AGROW>
        now = "";
    end
    now = strtrim(now + " " + word);
end
lines(end+1, 1) = now;
end
