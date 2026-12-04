function [Cf, Sf] = shDestripe(C, S, opts)
%SHDESTRIPE Remove correlated (north-south striping) noise from Stokes
%   coefficients, following Swenson & Wahr (2006).
%
%   [CF, SF] = SHDESTRIPE(C, S) removes the smoothly-varying-with-degree
%   component of C(n,m), S(n,m) at each fixed order m (separately for
%   even and odd n, since correlated GRACE errors alias into that
%   parity split), for all orders m >= MinOrder. Coefficients at
%   m < MinOrder are passed through unchanged.
%
%   Inputs
%     C, S  (nmax+1 x nmax+1) double  coefficients, C(n+1,m+1)
%
%   Options
%     MinOrder (6)   non-negative integer: lowest order to filter
%                    (below this, real signal
%                    dominates and destriping mostly removes signal; the
%                    value is model/application dependent -- verify
%                    against your own signal-to-noise spectrum, cf.
%                    plotSHSpectrum's degree-amplitude vs. error-amplitude)
%     PolyOrder (3)  non-negative integer: polynomial order fit and
%                    removed per order/parity (the classic Swenson &
%                    Wahr cubic fit)
%     WindowLength ([])  if empty, fit a single polynomial over the
%                    full available degree range per order/parity (the
%                    original Swenson & Wahr formulation). If set, use
%                    a centered moving window instead (Duan et al. 2009
%                    / "P3M6"-style windowed variant): each fit spans
%                    2*floor(WindowLength/2)+1 same-parity coefficients
%                    (so 6 and 7 both give 7), shrunk at the ends of the
%                    degree range and widened to at least PolyOrder+1.
%                    It must be a positive integer. WindowLength=6 with
%                    PolyOrder=3 is the commonly used "P3M6" filter.
%
%   Each polynomial is fitted in the centred and scaled degree
%   (polyfit's [p, S, mu] form), so high PolyOrder stays well
%   conditioned: against a least-squares fit with a centred, scaled
%   Vandermonde and backslash, 1.4e-13 absolute at PolyOrder 8, n 180,
%   on unit-variance coefficients (0.06 to 0.18 with the raw degree).
%
%   Outputs
%     Cf         (nmax+1 x nmax+1) double   destriped cosine coefficients
%     Sf         (nmax+1 x nmax+1) double   destriped sine coefficients
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    C double
    S double
    opts.MinOrder (1,1) double {mustBeInteger, mustBeNonnegative} = 6
    opts.PolyOrder (1,1) double {mustBeInteger, mustBeNonnegative} = 3
    opts.WindowLength double {mustBeScalarOrEmpty, mustBeInteger, ...
        mustBePositive} = []
end
minOrder = opts.MinOrder;
polyOrder = opts.PolyOrder;
windowLength = opts.WindowLength;

nmax = size(C,1) - 1;
Cf = C;
Sf = S;

for m = minOrder:nmax
    n = (m:nmax)';
    idxEven = n(mod(n,2)==0);
    idxOdd  = n(mod(n,2)==1);

    Cf = filterParity(Cf, idxEven, m, polyOrder, windowLength);
    Cf = filterParity(Cf, idxOdd,  m, polyOrder, windowLength);
    if m > 0
        Sf = filterParity(Sf, idxEven, m, polyOrder, windowLength);
        Sf = filterParity(Sf, idxOdd,  m, polyOrder, windowLength);
    end
end

end

% ------------------------------------------------------------------
function Mat = filterParity(Mat, nIdx, m, polyOrder, windowLength)
%FILTERPARITY Remove polynomial-in-degree trend for one order/parity subset.
if numel(nIdx) <= polyOrder + 1
    return; % not enough points to fit meaningfully, leave unchanged
end
y = Mat(nIdx+1, m+1);

if isempty(windowLength)
    trend = fitTrend(nIdx, y, polyOrder, nIdx);
else
    trend = localMovingPolyfit(nIdx, y, polyOrder, windowLength);
end

Mat(nIdx+1, m+1) = y - trend;
end

% ------------------------------------------------------------------
function trend = localMovingPolyfit(x, y, polyOrder, windowLength)
%LOCALMOVINGPOLYFIT Centered moving-window polynomial fit, shrinking window
%   near the edges of the series (still >= polyOrder+1 points required).
N = numel(x);
half = floor(windowLength/2);
trend = zeros(N,1);
for k = 1:N
    lo = max(1, k-half);
    hi = min(N, k+half);
    while (hi-lo+1) < polyOrder+1 && (lo > 1 || hi < N)
        if lo > 1, lo = lo - 1; end
        if hi < N, hi = hi + 1; end
    end
    trend(k) = fitTrend(x(lo:hi), y(lo:hi), polyOrder, x(k));
end
end

% ------------------------------------------------------------------
function t = fitTrend(x, y, polyOrder, xe)
%FITTREND Least-squares polynomial of degree POLYORDER through (X, Y),
%   evaluated at XE, in the centred and scaled abscissa (x - mu1)/mu2:
%   on the raw degree the Vandermonde is ill-conditioned for PolyOrder
%   >= 6 (N-028, numerics review 9.3.1). A single point (only PolyOrder
%   0 allows one) has mu2 = 0 and is its own fit.
if numel(x) == 1
    t = y * ones(size(xe));
    return
end
[coeff, ~, mu] = polyfit(x, y, polyOrder);
t = polyval(coeff, xe, [], mu);
end
