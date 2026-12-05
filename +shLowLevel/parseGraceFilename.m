function meta = parseGraceFilename(filename)
%PARSEGRACEFILENAME Product type and mid-epoch from a GRACE L2 filename.
%
%   META = shLowLevel.parseGraceFilename(FILENAME) parses the standard GRACE /
%   GRACE-FO Level-2 naming convention
%       PPP-2_YYYYDDD-YYYYDDD_*.gfc[.gz]
%   e.g. GSM-2_2024032-2024060_GRFO_UTCSR_BA01_0600.gfc, where PPP is one
%   of GSM, GAA, GAB, GAC, GAD and YYYYDDD are year + day-of-year of the
%   coverage span. Best-effort: fields are NaN/"unknown" when the pattern
%   does not match (static models, renamed files); callers can always
%   override via explicit options.
%   Monthly and daily names outside that convention are read as well:
%   ITSG's ..._YYYY-MM and ..._YYYY-MM-DD, and QuantumFrontiers'
%   ..._YYYY_MM (the HLSST+SLR series at ICGEM, v5.12.0).
%
%   Inputs
%     filename  char/string   path or bare filename
%   Outputs
%     meta  (1,1) struct  fields
%           productType (1,1) string  "GSM"|"GAA"|"GAB"|"GAC"|"GAD" from
%                       the PPP prefix (also of a renamed file that keeps
%                       it); "GSM" for an ITSG monthly or daily name (one
%                       starting with "ITSG"); "unknown" otherwise, the
%                       QuantumFrontiers names included
%           epochStart, epochStop (1,1) double  coverage span
%                       [decimal years], NaN when no date pattern matches.
%                       Day d of the year y spans [y + (d - 1)/D, y + d/D],
%                       D = 365 or 366 the days in that year (the toolbox's
%                       one day-of-year convention). By name convention:
%                         PPP-2_YYYYDDD-YYYYDDD  the start of the first day
%                           and the end of the last day
%                         ITSG ..._YYYY-MM-DD    the start and the end of
%                           the day
%                         ..._YYYY-MM, ..._YYYY_MM  the month boundaries
%                           as twelfths of the year, year + (month - 1)/12
%                           and year + month/12
%           epoch       (1,1) double  span mid-point [decimal years],
%                       (epochStart + epochStop)/2 for the day-of-year
%                       names (the same expression as shLowLevel.gravisL2B,
%                       so both give one span the same epoch to the bit);
%                       for monthly names year + (month - 0.5)/12; NaN
%                       with the span
%
%   Changed in 10.7.0 (C-021): before, epochStart and epochStop of a
%   PPP-2_YYYYDDD-YYYYDDD name were the MIDDLES of the first and the last
%   day, year + (doy - 0.5)/D (half a day later and half a day earlier
%   than now), and an ITSG daily name's span was its middle -/+
%   0.5/365.25. The mid-epochs differ from the old ones by rounding only
%   (a few ulp), except for a span from a 365-day into a 366-day year or
%   back: 0.25*(1/D2 - 1/D1) yr, -/+1.87e-6 yr (59 s).
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    filename {mustBeTextScalar}
end

[~, base, ext] = fileparts(char(filename));
if strcmpi(ext, '.gz'), [~, base] = fileparts(base); end

meta.productType = "unknown";
meta.epoch = NaN; meta.epochStart = NaN; meta.epochStop = NaN;

tok = regexp(base, '^(G[SA][MABCD])-2_(\d{4})(\d{3})-(\d{4})(\d{3})', ...
    'tokens', 'once');
if isempty(tok)
    % product prefix alone (e.g. renamed monthly file keeping the PPP tag)
    tok2 = regexp(base, '^(GSM|GAA|GAB|GAC|GAD)\>', 'tokens', 'once');
    if ~isempty(tok2), meta.productType = string(tok2{1}); end
    % ITSG daily Kalman names: ..._YYYY-MM-DD (v2.4.1)
    tokD = regexp(base, '_(\d{4})-(\d{2})-(\d{2})$', 'tokens', 'once');
    if ~isempty(tokD)
        y = str2double(tokD{1}); mo = str2double(tokD{2});
        dd = str2double(tokD{3});
        if mo >= 1 && mo <= 12 && dd >= 1 && dd <= 31
            doy = datenum(y, mo, dd) - datenum(y, 1, 1) + 1; %#ok<DATNM>
            meta.epochStart = dayOfYearToYear(y, doy, 0);
            meta.epochStop  = dayOfYearToYear(y, doy, 1);
            meta.epoch      = (meta.epochStart + meta.epochStop) / 2;
            if startsWith(base, "ITSG"), meta.productType = "GSM"; end
            return
        end
    end
    % ITSG-style monthly names: ..._YYYY-MM (v2.4.1; covers
    % ITSG-Grace2018 and ITSG-Grace_operational). GSM-equivalent level.
    tok3 = regexp(base, '_(\d{4})-(\d{2})$', 'tokens', 'once');
    if ~isempty(tok3)
        y = str2double(tok3{1}); mo = str2double(tok3{2});
        if mo >= 1 && mo <= 12
            meta.epochStart = y + (mo - 1) / 12;
            meta.epochStop  = y + mo / 12;
            meta.epoch      = y + (mo - 0.5) / 12;
            if startsWith(base, "ITSG"), meta.productType = "GSM"; end
        end
    end
    % QuantumFrontiers-style monthly names: ..._YYYY_MM (v5.12.0), the
    % HLSST+SLR series at ICGEM, e.g. ..._COMB2023s_unfiltered_2017_08
    tok4 = regexp(base, '_(\d{4})_(\d{2})$', 'tokens', 'once');
    if isempty(tok3) && ~isempty(tok4)
        y = str2double(tok4{1}); mo = str2double(tok4{2});
        if mo >= 1 && mo <= 12
            meta.epochStart = y + (mo - 1) / 12;
            meta.epochStop  = y + mo / 12;
            meta.epoch      = y + (mo - 0.5) / 12;
        end
    end
    return
end

meta.productType = string(tok{1});
y1 = str2double(tok{2}); d1 = str2double(tok{3});
y2 = str2double(tok{4}); d2 = str2double(tok{5});
% the start of the first day and the end of the last (C-021, v10.7.0);
% the mid-epoch is gravisL2B's expression
meta.epochStart = dayOfYearToYear(y1, d1, 0);
meta.epochStop  = dayOfYearToYear(y2, d2, 1);
meta.epoch = (meta.epochStart + meta.epochStop) / 2;
end
