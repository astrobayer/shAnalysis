function [Cf, Sf, Wn] = shGaussianFilter(C, S, radius_km, varargin)
%SHGAUSSIANFILTER Apply isotropic Gaussian smoothing to Stokes coefficients.
%
%   [CF, SF] = SHGAUSSIANFILTER(C, S, RADIUS_KM) multiplies each degree n
%   row of C, S by the Jekeli (1981) weight Wn(n), see SHGAUSSIANWEIGHTS.
%   Standard pre-processing step for GRACE/GRACE-FO mass-change maps
%   before spatial synthesis, used to suppress high-degree noise.
%
%   [CF, SF, WN] = ... also returns the weight vector used.
%
%   Inputs
%     C, S       (nmax+1 x nmax+1) double  coefficients, C(n+1,m+1)
%     radius_km  (1,1) double  Gaussian averaging radius [km]
%
%   Options
%     RadiusKm (6378.1363)  (1,1) double  sphere radius [km], passed
%                    through to shLowLevel.shGaussianWeights (whose
%                    arguments block holds the default)
%
%   Outputs
%     Cf         (nmax+1 x nmax+1) double   smoothed cosine coefficients
%     Sf         (nmax+1 x nmax+1) double   smoothed sine coefficients
%     Wn         (nmax+1 x 1) double   Jekeli degree weights applied
%
%   Error identifiers
%     shLowLevel:shGaussianFilter:removedName
%         R was given; it was removed in 11.0.0 (use RadiusKm, the same
%         value in km). Declared only to raise this, as a prefix of
%         RadiusKm would otherwise match
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    C
    S
    radius_km
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("shGaussianFilter", ["R"], varargin);
data = dataArguments_shGaussianFilter(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
if isfield(opts, 'R')
    error('shLowLevel:shGaussianFilter:removedName', 'R was removed in 11.0.0; use RadiusKm.');
end
nmax = size(C,1) - 1;
args = namedargs2cell(rmfield(opts, ["meta", intersect(opts.meta.assumed, ...
        ["RadiusKm"])]));
Wn = shLowLevel.shGaussianWeights(nmax, radius_km, args{:});

Cf = C .* Wn;   % broadcast over rows (degree), same weight across all orders in a row
Sf = S .* Wn;

end

function data = dataArguments_shGaussianFilter(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.R
end
end
