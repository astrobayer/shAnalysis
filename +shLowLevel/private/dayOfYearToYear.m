function t = dayOfYearToYear(y, doy, dayFraction)
%DAYOFYEARTOYEAR Decimal year of a point in day DOY of the year Y.
%
%   Package-private: called by shLowLevel.parseGraceFilename,
%   shLowLevel.gravisL2B, shLowLevel.oceanChain, shLowLevel.readSINEX and
%   the private addGADFolder: the toolbox's one day-of-year convention
%   (10.7.0, C-021).
%
%   T = dayOfYearToYear(Y, DOY, DAYFRACTION) is the decimal year of the
%   point DAYFRACTION of the way through day DOY of the Gregorian year Y,
%       T = Y + (DOY - 1 + DAYFRACTION) / D,
%   with D = 365 or 366 the days in the year Y. Day DOY spans
%   [Y + (DOY - 1)/D, Y + DOY/D]: DAYFRACTION 0 is the start of the day,
%   1 its end and 0.5 its middle. Elementwise for numeric arrays of
%   compatible sizes.
%
%   A YYYYDDD-YYYYDDD span runs from the start of its first day to the
%   end of its last day, and its mid-epoch is written in every caller as
%       (dayOfYearToYear(Y1, D1, 0) + dayOfYearToYear(Y2, D2, 1)) / 2,
%   so that the epochs of one span agree to the bit (a GSM file's and
%   GravIS's).
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-05 (v10.7.0).
t = y + (doy - 1 + dayFraction) ./ daysInYear(y);
end

function n = daysInYear(y)
%DAYSINYEAR The days of the Gregorian year Y, 365 or 366, elementwise.
n = 365 + double(mod(y,4)==0 & (mod(y,100)~=0 | mod(y,400)==0));
end
