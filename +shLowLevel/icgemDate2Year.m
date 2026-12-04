function y = icgemDate2Year(d)
%ICGEMDATE2YEAR Convert ICGEM/GRACE yyyymmdd(.hhmm) epochs to decimal years.
%
%   Y = shLowLevel.icgemDate2Year(D) converts date codes of the form yyyymmdd or
%   yyyymmdd.hhmm (as used in ICGEM gfct files, TN-13/TN-14) to decimal
%   years, using day-of-year / (days in year) with proper leap years.
%   Values that do not look like date codes (< 1.8e7, e.g. already-decimal
%   years in legacy synthetic files) are returned UNCHANGED - this rule
%   keeps pre-v2.1 files evaluating identically.
%
%   Inputs
%     d          double array  dates as yyyymmdd(.hhmm) numbers or
%                decimal years (passed through)
%
%   The .hhmm part is read as one integer, hm = round(frac*1e4), so a
%   code such as yyyymmdd.1300, stored just below its decimal value,
%   still gives 13:00. Month, day (against the month's length), hour
%   (0-23) and minute are checked. Minute 60 is accepted as the full
%   next hour, because ICGEM 2.0 models use it: EIGEN-6S4 (v2) and the
%   GRGS mean fields carry the piece boundary 20041226.0060
%   (01:00); a minute above 60 is refused. Every one of the 1440 hhmm
%   codes of a day agrees with datetime to 1e-10 s.
%
%   Outputs
%     y          (same size as input) double   decimal years
%
%   Error identifiers
%     shLowLevel:icgemDate2Year:badDate
%         a date code has a month, day, hour or minute out of range
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    d double
end
y = d;
isDate = d >= 1.8e7;
if ~any(isDate(:)), return; end
dd = d(isDate);
di = floor(dd);
yyyy = floor(di / 1e4);
mm   = floor(mod(di, 1e4) / 1e2);
day  = mod(di, 1e2);
frac = dd - di;                                % .hhmm
hm   = round(frac * 1e4);                      % hhmm as one integer
hh   = floor(hm / 1e2);
mins = mod(hm, 1e2);
cumdays = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
leap = (mod(yyyy, 4) == 0 & mod(yyyy, 100) ~= 0) | mod(yyyy, 400) == 0;
mlen = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
okM = mm >= 1 & mm <= 12;
okD = okM & day >= 1;
okD(okM) = okD(okM) & day(okM) <= ...
    reshape(mlen(mm(okM)), size(mm(okM))) + (mm(okM) == 2) .* leap(okM);
bad = ~okD | hh > 23 | mins > 60;              % hh:60 = the next hour
if any(bad)
    kb = find(bad, 1);
    error('shLowLevel:icgemDate2Year:badDate', ...
        ['Date code %.4f is not a valid yyyymmdd.hhmm (month 1-12, day ' ...
         'within the month, hour 0-23, minute 0-60).'], dd(kb));
end
% pure arithmetic (v3.1.1): the previous datetime/calendarDuration
% construction cost ~1 ms per call - fatal inside shReadGFC's line
% parser, where variable-term files (GRGS mean fields) call this for
% every record (tens of minutes for a 73 MB model). Same values.
doy = reshape(cumdays(mm), size(mm)) + day - 1 + (mm > 2) .* leap ...
    + (hh + mins / 60) / 24;
y(isDate) = yyyy + doy ./ (365 + leap);
end
