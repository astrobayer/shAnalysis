function [S, grid, info] = seaLevelFingerprint(loadRegion, ocean, idx, opts)
%SEALEVELFINGERPRINT Elastic sea-level fingerprint (sea-level equation).
%
%   [S, GRID, INFO] = shLowLevel.seaLevelFingerprint(LOADREGION, OCEAN, IDX,
%       kn=kn, hn=hn) solves the elastic sea-level equation for a land
%   load: the ocean does NOT rise uniformly - it follows the perturbed
%   geoid minus the deformed crust under global mass conservation
%   (Farrell & Clark 1976, elastic limit):
%
%       S = O * ( N - U + kappa ),
%       N, U from the TOTAL load (land + ocean) via load Love numbers,
%       kappa from  integral( rho_w S ) = -integral( sigma_land )
%
%   iterated to convergence on the toolbox quadrature grid (exact
%   Gauss-Legendre analysis/synthesis pair, roundtrip 1.5e-13).
%   Python-validated: mass conserved to machine precision, ~11
%   iterations, and the classic pattern - sea level FALLS in the near
%   field of a melting mass (lost self-attraction + crustal rebound)
%   and rises above eustatic in the far field.
%
%   Inputs
%     loadRegion  handle f(latDeg,lonDeg) -> surface density CHANGE
%                 [kg/m^2] (negative = mass loss), polygon (Kx2 with
%                 opts.LoadValue (1)), or Ngrid x 1 values on the solver grid
%     ocean       ocean region: handle | polygon | mask (shLowLevel.evalMask
%                 forms). The load is restricted to land (1 - ocean).
%     idx         shLowLevel.shIndex(Lmax, Nmin = 0)  - Nmin MUST be
%                 0 (mass conservation lives in degree 0/1)
%   Options
%     kn, hn (REQUIRED)    load Love numbers k'_n, h'_n (user-supplied)
%     LoadValue (1)        kg/m^2 for polygon loads
%     RhoWater (1000)      water density [kg/m^3]
%     RhoEarth (5517)      mean Earth density [kg/m^3]
%     R (6378136.3)        sphere radius [m]
%     rho_water (unset)  DEPRECATED since 10.5.0: use RhoWater; removed in 11.0.0.
%     rho_ave (unset)  DEPRECATED since 10.5.0: use RhoEarth; removed in 11.0.0.
%     OverSample (2)       quadrature refinement (mask fidelity)
%     MaxIter (50)  maximum sea-level-equation iterations
%     Tol (1e-8)  convergence threshold on max|dS|, RELATIVE to
%             |eustatic| (the absolute bound is Tol * |eustatic|)
%   Outputs
%     S     (Ngrid,1) double  relative sea-level change over the ocean
%                             [m] for the load given (linear in it, to
%                             Tol: twice the load gives twice S), 0 on
%                             land
%     grid  (1,1) struct  the solver grid, as returned by
%           shLowLevel.synthesisMatrix (latDeg/lonDeg rings)
%     info  (1,1) struct  fields
%           iterations        (1,1) double   sweeps of the sea-level
%                             equation actually run
%           dS                (1,1) double   last change in the solution
%           converged         (1,1) logical  dS fell below the tolerance
%           massResidual      (1,1) double   [kg/m^2 sphere mean] - the
%                             conservation check
%           eustatic          (1,1) double   uniform equivalent rise [m]
%           kappa             (1,1) double   [m] the uniform constant
%                             of the last iteration that enforces mass
%                             conservation (no rotational feedback)
%           areaFractionOcean (1,1) double   ocean area / sphere area
%           S2D               (nlat x nlon) double  the sea-level change
%                             field
%
%   Limitations (documented): elastic only (no viscous GIA response),
%   no rotational feedback, fixed coastlines, band-limited load/ocean
%   masks (Gibbs at coasts - OverSample and Lmax control it).
%
%   Error identifiers
%     shLowLevel:seaLevelFingerprint:badIndex
%         IDX must use Nmin = 0 - mass conservation needs degrees 0 and 1
%     shLowLevel:seaLevelFingerprint:badLoveNumbers
%         1+kn is zero or not finite at some degree 0..Lmax - the load
%         and the geoid-minus-uplift factors divide by it (a CM-frame set
%         with k1 = -1 cannot be used)
%     shLowLevel:seaLevelFingerprint:badLoad
%         LOADREGION is not a function handle, polygon or Ngrid x 1 vector
%     shLowLevel:seaLevelFingerprint:missingLoveNumbers
%         kn or hn is not given, or the supplied Love numbers do not
%         cover degrees 0..nmax
%     shLowLevel:seaLevelFingerprint:deprecatedName
%         warning - rho_water or rho_ave was given; its value is used as
%         RhoWater or RhoEarth, which replace them
%
%   Claude (Fable 5), 2026-08-07 (v2.4).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    loadRegion
    ocean
    idx (1,1) struct
    opts.kn double
    opts.hn double
    opts.LoadValue (1,1) double = 1
    opts.RhoWater (1,1) double = 1000
    opts.RhoEarth (1,1) double = 5517
    opts.R (1,1) double = 6378136.3
    opts.OverSample (1,1) double {mustBeInteger, mustBePositive} = 2
    opts.MaxIter (1,1) double {mustBeInteger, mustBePositive} = 50
    opts.Tol (1,1) double = 1e-8
    opts.rho_water (1,1) double
    opts.rho_ave (1,1) double
end
if isfield(opts, 'rho_water')
    warning('shLowLevel:seaLevelFingerprint:deprecatedName', ...
        ['rho_water is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoWater instead.']);
    opts.RhoWater = opts.rho_water;
end
if isfield(opts, 'rho_ave')
    warning('shLowLevel:seaLevelFingerprint:deprecatedName', ...
        ['rho_ave is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoEarth instead.']);
    opts.RhoEarth = opts.rho_ave;
end
assert(idx.minDegree == 0, 'shLowLevel:seaLevelFingerprint:badIndex', ...
    'idx must use Nmin = 0 (mass conservation needs degrees 0-1).');
n1 = idx.Lmax + 1;
for fld = ["kn", "hn"]
    if ~isfield(opts, fld)
        error('shLowLevel:seaLevelFingerprint:missingLoveNumbers', ...
            ['Love numbers %s are required (kn and hn, degrees 0..%d); ' ...
             'none are assumed.'], fld, idx.Lmax);
    end
    assert(numel(opts.(fld)) >= n1, 'shLowLevel:seaLevelFingerprint:missingLoveNumbers', ...
        'Love numbers %s must cover degrees 0..%d.', fld, idx.Lmax);
end
den = 1 + opts.kn(1:n1);
kb = find(~isfinite(den(:)) | den(:) == 0, 1);
if ~isempty(kb)
    error('shLowLevel:seaLevelFingerprint:badLoveNumbers', ...
        ['1+kn = %g at degree %d - the sea-level equation divides by it. ' ...
         '(A CM-frame set with k1 = -1 cannot be used.)'], den(kb), kb - 1);
end
[Y, w, grid] = shLowLevel.synthesisMatrix(idx, ...
    NLat = opts.OverSample * n1, NLon = opts.OverSample * (2 * idx.Lmax + 2));
[O, ~] = shLowLevel.evalMask(idx, ocean, OverSample = opts.OverSample);

latRow = repelem(grid.latDeg(:), numel(grid.lonDeg));
lonRow = repmat(grid.lonDeg(:), numel(grid.latDeg), 1);
if isa(loadRegion, 'function_handle')
    sigL = double(loadRegion(latRow, lonRow));
elseif isnumeric(loadRegion) && size(loadRegion, 2) == 2 && size(loadRegion, 1) >= 3
    sigL = opts.LoadValue * ...
        double(inpolygon(lonRow, latRow, loadRegion(:, 2), loadRegion(:, 1)));
elseif isnumeric(loadRegion) && numel(loadRegion) == numel(O)
    sigL = double(loadRegion(:));
else
    error('shLowLevel:seaLevelFingerprint:badLoad', ...
        'LOADREGION must be a function handle, polygon, or Ngrid x 1 values.');
end
sigL = sigL .* (1 - O);                            % land only

nn = (0:idx.Lmax)';
fSD = opts.R * opts.RhoEarth / 3 * (2*nn + 1) ./ (1 + opts.kn(1:n1));
fN  = opts.R * ones(n1, 1);
fU  = opts.R * opts.hn(1:n1) ./ (1 + opts.kn(1:n1));
fSDr = fSD(idx.n + 1); fNr = fN(idx.n + 1); fUr = fU(idx.n + 1);

Aoc = w' * O;
Mland = w' * sigL;                                 % sphere-mean kg/m^2
eust = -Mland / (opts.RhoWater * Aoc);
% the one solver of the sea-level equation (private sleSolve, v6.0.6)
[S, it, dS, kap, conv] = sleSolve(sigL, O, Y, w, fSDr, fNr - fUr, ...
    opts.RhoWater, opts.Tol, opts.MaxIter);
massRes = w' * (sigL + opts.RhoWater * S);
S2D = reshape(S, numel(grid.lonDeg), numel(grid.latDeg))';
info = struct('iterations', it, 'dS', dS, 'massResidual', massRes, ...
    'eustatic', eust, 'kappa', kap, 'areaFractionOcean', Aoc, ...
    'S2D', S2D, 'converged', conv);
end
