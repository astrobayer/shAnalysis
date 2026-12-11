function tn = readTN14(filename)
%READTN14 Parse a TN-14 style SLR C20/C30 replacement table.
%
%   TN = shLowLevel.readTN14(FILENAME) reads the CSR/GFZ "TN-14" technical-note
%   text format: an arbitrary text header followed by data lines with 10
%   whitespace-separated numeric columns
%       MJD_begin  yearfrac_begin  C20  C20-mean*1e10  sigC20*1e10 ...
%       C30  C30-mean*1e10  sigC30*1e10  MJD_end  yearfrac_end
%   C30 columns contain 'NaN' for months where no SLR C30 is provided
%   (pre GRACE-FO accelerometer degradation).
%
%   ASSUMPTION: the 10-column layout above. The parser skips any line
%   that does not yield exactly 10 numeric tokens (NaN accepted), so
%   headers of any length are tolerated; verify tn.epochs range against
%   the file's own documentation after reading unfamiliar versions.
%
%   The epochs come from the MJD columns (1 and 9), converted to decimal
%   years with the toolbox convention year + (days since 1 January) /
%   (days in the year); the file's own 4-decimal year columns (2, 10)
%   are rounded to 5e-5 yr (0.44 h) and are not used.
%
%   Inputs
%     filename  char/string
%   Outputs
%     tn  (1,1) struct  one row per table line (T rows), fields
%         epochStart, epochStop (T x 1 double)  span bounds [decimal years]
%         epochs     (T x 1 double)  span mid-point [decimal years]
%         C20, C30   (T x 1 double)  SLR replacement coefficients; C30 is
%                    NaN for months the file leaves blank
%         sigmaC20, sigmaC30 (T x 1 double)  1-sigma, scaled out of the
%                    file's 1e-10 units
%   Removed in 11.0.0: epoch (use epochs).
%
%   Error identifiers
%     shLowLevel:readTN14:pathNotAbsolute
%         FILENAME is neither an absolute path nor a bare file name
%         that which() finds on the MATLAB path (v13.0.0)
%     shLowLevel:readTN14:fileNotFound
%         the file cannot be opened
%     shLowLevel:readTN14:noData
%         no 10-column numeric data line was found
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
    error('shLowLevel:readTN14:pathNotAbsolute', ...
        ['"%s" is neither an absolute path nor a file name found on the ' ...
         'MATLAB path. Give the full path, or a bare file name that ' ...
         'which() finds; a name with a folder part is not resolved ' ...
         'against the current folder.'], string(filename));
end

fid = fopen(filename, 'r');
assert(fid > 0, 'shLowLevel:readTN14:fileNotFound', 'Cannot open %s.', char(filename));
cl = onCleanup(@() fclose(fid));

rows = [];
line = fgetl(fid);
while ischar(line)
    v = sscanf(strrep(line, 'NaN', 'nan'), '%f');
    if numel(v) == 10
        rows(end+1, :) = v'; %#ok<AGROW>
    end
    line = fgetl(fid);
end
assert(~isempty(rows), 'shLowLevel:readTN14:noData', ...
    'No 10-column numeric data lines found in %s.', char(filename));

tn.epochStart = mjd2year(rows(:, 1));
tn.epochStop  = mjd2year(rows(:, 9));
tn.epochs     = (tn.epochStart + tn.epochStop) / 2;
tn.C20        = rows(:, 3);
tn.sigmaC20   = rows(:, 5)  * 1e-10;
tn.C30        = rows(:, 6);
tn.sigmaC30   = rows(:, 8)  * 1e-10;
end

function y = mjd2year(mjd)
%MJD2YEAR Modified Julian Date -> decimal year (leap-year exact).
t = datetime(1858, 11, 17) + days(mjd);
j0 = datetime(year(t), 1, 1);
y = year(t) + days(t - j0) ./ days(datetime(year(t) + 1, 1, 1) - j0);
end
