function Wn = shGaussianWeights(nmax, radius_km, varargin)
%SHGAUSSIANWEIGHTS Degree-domain weights for isotropic Gaussian smoothing.
%
%   WN = SHGAUSSIANWEIGHTS(NMAX, RADIUS_KM) computes the Jekeli (1981)
%   Gaussian averaging function weights Wn, n = 0..NMAX, for an averaging
%   radius RADIUS_KM [km] (half-width at which the spatial weighting
%   function drops to 1/2). Standard GRACE/GRACE-FO mass-change smoothing.
%
%   WN = SHGAUSSIANWEIGHTS(..., RadiusKm=R_km) sets the sphere radius R
%   used in b = ln(2)/(1-cos(radius/R)), default R = 6378.1363 km.
%
%   Inputs
%     nmax       (1,1) double  maximum degree of the weights
%     radius_km  (1,1) double  averaging radius [km]
%
%   Options
%     RadiusKm (6378.1363)  (1,1) double  sphere radius [km] in the b
%                    formula
%
%   Recursion (Jekeli 1981 / Wahr et al. 1998):
%     b   = ln(2) / (1 - cos(radius/R))
%     W0  = 1
%     W1  = (1+exp(-2b))/(1-exp(-2b)) - 1/b
%     W_{n+1} = -(2n+1)/b * Wn + W_{n-1}
%
%   Validated (see validate_filters.py) against direct numerical expansion
%   of the spatial-domain Gaussian kernel in Legendre polynomials:
%   max abs difference 2.4e-14 over n=0..60, radius=300 km.
%
%   High degrees: the forward recursion is unstable for these decaying
%   weights and loses relative accuracy long before they are negligible
%   (relative error > 1e-6 from n = 120 at 300 km). From the first degree
%   where it disagrees with the closed form
%     W_n = I_{n+1/2}(b) / I_{1/2}(b),  b = ln(2) / (2*sin(x/2)^2),
%   x = radius/R (besseli scaled; the sin form avoids the cancellation
%   of 1 - cos x) by more than 1e-12 relative, the closed form is used.
%   Below that degree the weights are the recursion's; the switch sits at
%   n = 195, 76, 49, 23 and 13 for 50, 300, 500, 1000 and 2000 km.
%   Accuracy, measured against 60-digit mpmath for 50..2000 km, n <= 240:
%   relative error <= 1e-12 wherever W_n > 1e-300.
%
%   Usage: [Cf, Sf] = shGaussianFilter(C, S, radius_km) applies these
%   weights to coefficient matrices directly.
%
%   Outputs
%     Wn         (nmax+1 x 1) double   Jekeli (1981) weights, W(1) = 1, monotone non-increasing
%
%   Error identifiers
%     shLowLevel:shGaussianWeights:removedName
%         R was given; it was removed in 11.0.0 (use RadiusKm, the same
%         value in km). Declared only to raise this, as a prefix of
%         RadiusKm would otherwise match
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    nmax (1,1) double
    radius_km (1,1) double
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("shGaussianWeights", ["R"], varargin);
data = dataArguments_shGaussianWeights(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
if isfield(opts, 'R')
    error('shLowLevel:shGaussianWeights:removedName', 'R was removed in 11.0.0; use RadiusKm.');
end
R = opts.RadiusKm;

b = log(2) / (1 - cos(radius_km / R));

Wn = zeros(nmax+1, 1);
Wn(1) = 1;
if nmax >= 1
    Wn(2) = (1+exp(-2*b))/(1-exp(-2*b)) - 1/b;
end
for n = 1:nmax-1
    Wn(n+2) = -(2*n+1)/b * Wn(n+1) + Wn(n);
    % The forward three-term recursion is unstable for the decaying
    % weights: it loses relative accuracy as they decay and then
    % oscillates with growing amplitude. The true kernel is positive and
    % monotonically non-increasing, so the first violation marks the
    % breakdown; the closed form below replaces everything from there.
    if Wn(n+2) < 0 || Wn(n+2) > Wn(n+1)
        Wn(n+2:end) = NaN;
        break
    end
end
% the closed form (N-027, numerics review 9.3.1) from the first degree
% where the recursion has lost relative accuracy: there the two disagree
% by more than 1e-12 relative (the Bessel ratio is good to 2.2e-13 on
% n <= 240, measured against mpmath); below it the recursion's values
% are kept as they are
if nmax >= 1
    bB = log(2) / (2 * sin(radius_km / R / 2)^2);
    WB = besseli((0:nmax)' + 0.5, bB, 1) ./ besseli(0.5, bB, 1);
    k = find(~(abs(Wn - WB) <= 1e-12 * WB), 1);
    Wn(k:end) = WB(k:end);
end

end

function data = dataArguments_shGaussianWeights(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.R
end
end
