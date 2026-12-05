function [Cf, Sf, Wn] = shGaussianFilter(C, S, radius_km, opts)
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
%     R (unset)  DEPRECATED since 10.5.0: use RadiusKm; removed in 11.0.0.
%                    It was in km, unlike every other R of the toolbox [m]
%
%   Outputs
%     Cf         (nmax+1 x nmax+1) double   smoothed cosine coefficients
%     Sf         (nmax+1 x nmax+1) double   smoothed sine coefficients
%     Wn         (nmax+1 x 1) double   Jekeli degree weights applied
%
%   Error identifiers
%     shLowLevel:shGaussianFilter:deprecatedName
%         warning - R was given; its value [km] is used as RadiusKm, which
%         replaces it
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    C
    S
    radius_km
    opts.RadiusKm (1,1) double      % no default: shGaussianWeights holds it
    opts.R (1,1) double
end
if isfield(opts, 'R')
    warning('shLowLevel:shGaussianFilter:deprecatedName', ...
        ['R is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RadiusKm instead (the same value, in km).']);
    opts.RadiusKm = opts.R;
    opts = rmfield(opts, 'R');
end
nmax = size(C,1) - 1;
args = namedargs2cell(opts);
Wn = shLowLevel.shGaussianWeights(nmax, radius_km, args{:});

Cf = C .* Wn;   % broadcast over rows (degree), same weight across all orders in a row
Sf = S .* Wn;

end
