function n = daysInYear(y)
%DAYSINYEAR The number of days of the Gregorian year Y, 365 or 366.
%
%   Package-private: called by shLowLevel.gravisL2B and the private
%   addGADFolder, which turn a GRACE file name's year and day of year into
%   a decimal year, year + (day - 1) / daysInYear(year).
%
%   N = daysInYear(Y) is 366 for a leap year Y and 365 otherwise,
%   elementwise for a numeric array Y.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.4.4).
n = 365 + double(mod(y,4)==0 & (mod(y,100)~=0 | mod(y,400)==0));
end
