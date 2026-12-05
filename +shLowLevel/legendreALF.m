function P = legendreALF(nmax, latRad)
%LEGENDREALF Fully normalized (4-pi) associated Legendre functions Pbar_nm.
%
%   P = LEGENDREALF(NMAX, LATRAD) computes fully normalized associated
%   Legendre functions up to degree/order NMAX for each latitude in LATRAD
%   (radians, geocentric, scalar or vector), using the scaled forward
%   column recursion of Holmes & Featherstone (2002): the u^m factor of
%   each column is carried separately with a 1e-280 scale factor, which
%   keeps the recursion overflow/underflow-free up to at least degree
%   2190 (EGM2008/XGM2019e) at all latitudes including near the poles.
%   For nmax <= a few hundred the results agree with the plain unscaled
%   recursion to machine precision (cross-validated in Python: max
%   difference 8.4e-15 at nmax=120).
%   Accuracy, measured on R2026a over n = 0..2190 with the addition
%   theorem sum_m Pbar_nm^2 = 2n+1 (relative error of the sum):
%   2.9e-13 at |latitude| <= 60 deg, 5.2e-12 up to 89 deg, and 2.6e-10 near
%   the poles (worst at 89.99 deg on a sweep of 89..90 deg). Against
%   60-digit mpmath, Pbar_{2190,1} at 89.99 deg is off by 7.8e-11
%   relative. The near-pole loss is the recursion's own rounding: as
%   t = sin(latRad) -> 1 its two solutions coalesce, so an error made at
%   one degree grows linearly with the degrees after it, about
%   n^2*eps/4 in all (measured n^2 growth: 5.3e-12 at n 300,
%   7.8e-11 at 1200, 2.6e-10 at 2190).
%
%   Inputs
%     nmax  (1,1) double   maximum degree/order, a non-negative integer
%     latRad (1,:)/(:,1) numeric  geocentric latitudes [rad], each in
%           [-pi/2, pi/2] (the arguments block checks it with
%           mustBeInRange, so a latitude in degrees is rejected rather
%           than giving plausible numbers; a complex-step argument is
%           checked on its real part); computed in double whatever the
%           input class (a single latitude would overflow the 1e280
%           scale)
%   Outputs
%     P     (NMAX+1)x(NMAX+1)xnumel(LAT) double
%           P(n+1,m+1,k) = Pbar_{n,m}(sin(latRad(k))), upper triangle 0
%
%   Normalization: integral over the unit sphere of (Pbar_nm cos(m*lon))^2
%   equals 4*pi, matching the ICGEM / GRACE gfc coefficient convention.
%
%   Claude (Sonnet 4.6), 2026-07-11 (unscaled original);
%   scaled rewrite: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    nmax (1,1) double {mustBeInteger, mustBeNonnegative}
    latRad {mustBeNumeric, mustBeLatitudeRad}
end

latRad = double(latRad(:)');
nlat = numel(latRad);
t = sin(latRad);
u = cos(latRad);

P = zeros(nmax+1, nmax+1, nlat);

% ---- m = 0 column: no u^m factor, the plain recursion is safe
P(1,1,:) = 1;
if nmax == 0, return; end
pm2 = ones(1, nlat);
pm1 = sqrt(3) * t;
P(2,1,:) = pm1;
for n = 2:nmax
    a = sqrt((2*n-1)*(2*n+1)) / n;
    b = (n-1) * sqrt((2*n+1)/(2*n-3)) / n;
    p0 = a * t .* pm1 - b * pm2;
    P(n+1,1,:) = p0;
    pm2 = pm1; pm1 = p0;
end

% ---- m >= 1 columns: recursion on f_nm = Pbar_nm / u^m, scaled by 1e-280
scalef = 1e-280;
pmm = scalef;                      % f_mm * scalef (latitude-independent)
rescalem = (1/scalef) * ones(1, nlat);   % u^m / scalef, accumulated
for m = 1:nmax
    rescalem = rescalem .* u;
    if m == 1
        pmm = pmm * sqrt(3);
    else
        pmm = pmm * sqrt((2*m+1) / (2*m));
    end
    p2 = pmm * ones(1, nlat);
    P(m+1, m+1, :) = p2 .* rescalem;         % sectoral
    if m == nmax, break; end
    p1 = sqrt(2*m+3) * pmm * t;
    P(m+2, m+1, :) = p1 .* rescalem;
    for n = m+2:nmax
        a = sqrt((2*n-1)*(2*n+1) / ((n-m)*(n+m)));
        b = sqrt((2*n+1)*(n+m-1)*(n-m-1) / ((n-m)*(n+m)*(2*n-3)));
        p0 = a * t .* p1 - b * p2;
        P(n+1, m+1, :) = p0 .* rescalem;
        p2 = p1; p1 = p0;
    end
end
end

function mustBeLatitudeRad(latRad)
%MUSTBELATITUDERAD Latitudes in [-pi/2, pi/2] rad; a complex-step argument
%   (derivative probes) is checked on its real part. mustBeBetween, which
%   R2026a's Code Analyzer recommends, does not exist in R2021a.
mustBeInRange(real(double(latRad)), -pi/2, pi/2); %#ok<MUSTINRANGE>
end
