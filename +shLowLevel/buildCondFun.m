function [f, info] = buildCondFun(idx, varargin)
%BUILDCONDFUN Covariance conditioner in the EWH domain (Kvas 2019, 2.4).
%
%   [F, INFO] = shLowLevel.buildCondFun(IDX, kn=KN) builds the CondFun
%   handle for shLowLevel.estimateVAR that implements the covariance
%   conditioning of Kvas (2019), Sec. 2.4: the spectral covariance is
%   propagated to equivalent-water-height values on an exact
%   Gauss-Legendre grid, conditioned there, and propagated back:
%       Sigma~ = Fq * ( Z .* T .* (G Sigma G') ) * Fq'
%   with
%     G  = Y * D          spectral -> EWH grid (D the per-degree EWH
%                         kernel from shLowLevel.kernelFactors)
%     Fq = D^-1 * A       the EXACT inverse quadrature (A*Y = I is the
%                         synthesisMatrix contract), so Fq*G = I and
%                         with Z = 1, T = 1 the conditioner is the
%                         identity to machine precision (unit-tested)
%     Z  = region-block indicator, Z_ij = 1 iff points i, j share a
%                         region (his eq. 2.117: e.g. land/ocean -
%                         ocean-model errors are not correlated with
%                         continental hydrology)
%     T  = exp(-psi/psi0) distance-dependent correlation taper (his
%                         eq. 2.120), psi the spherical distance
%   Both Z (a Gram matrix of indicators) and T (an exponential kernel,
%   positive definite on the sphere) are PSD, so by the Schur product
%   theorem the conditioned covariance stays PSD; a singular empirical
%   Sigma(0) from a short series even becomes strictly positive
%   definite (the Hadamard product with a PD kernel is PD when the
%   diagonal is positive) - this is exactly why Kvas conditions: the
%   Yule-Walker solve stabilizes by orders of magnitude (his Fig. 2.5).
%
%   Physics: converting to EWH before windowing is deliberate - the
%   potential is global, but the GENERATING MASSES localize, so masking
%   and tapering are legitimate there (Kvas' argument). The EWH kernel
%   needs load Love numbers: kn is REQUIRED and user-supplied, never
%   hardcoded (readLoveNumbers reads a published set).
%
%   Inputs
%     idx  (1 x 1) struct  from shLowLevel.shIndex - fixes Lmax and the
%          coefficient ordering the conditioner acts on
%
%   Options
%     kn (required)  (>= Lmax+1 x 1) double  load Love numbers k'_n,
%          kn(1) is degree 0 (kernelFactors contract)
%     Psi0Km (Inf)   (1 x 1) double  the e-folding distance psi0 [km]
%          of the taper exp(-psi/psi0), used as given: the correlation
%          falls to 1/e at psi0 and to 1/2 at the half-width psi0 ln 2
%          (0.69 psi0). Inf disables the taper. Kvas (2019, p. 34,
%          below eq. 2.120) chose psi0 for a half-width of about
%          1100 km, i.e. Psi0Km = 1100/log(2) = 1587 km, as in the
%          example; Psi0Km = 1100 would be a half-width of 762 km
%     Regions ([])   region assignment for the block mask: a function
%          handle id = fun(latDeg, lonDeg) (array-valued, numeric ids;
%          e.g. @(la, lo) la >= 0) or an (M x 1) numeric vector on the
%          internal grid (INFO.grid, latitude-major rows as in
%          synthesisMatrix); [] disables masking
%     GM (3.986004415e14)  (1 x 1) double  [m^3/s^2] (overridable)
%     R (6378136.3)  (1 x 1) double  [m] reference radius; also
%          converts Psi0Km to spherical distance (geocentric sphere)
%     Basis ([])  (1 x 1) struct  a regional basis from
%          shLowLevel.regionalBasis on IDX: f then conditions the K x K
%          covariances of its coefficients,
%            Sigma~ = Basis.Proj f_SH(Basis.T Sigma Basis.T') Basis.Proj'
%          - the coefficients to SH, Kvas' conditioning there, and back
%          with the basis projector. Basis.Proj Basis.T = I, so with
%          Z = 1 and no taper it is the identity (to 1.1e-10, the
%          projector's own tolerance), and congruence keeps it positive
%          semidefinite (tests/oracles/validate_regional_adaptive.py
%          CLAIM 5). Pass it as
%          regionalKalman(..., CondFun = f) or as regionalProcessModel's
%          CondFun
%     NLat ([])      (1 x 1) double  Gauss-Legendre rings (default
%          Lmax+1, the exactness minimum; fewer are refused)
%     NLon ([])      (1 x 1) double  longitudes (default 2*Lmax+2; fewer
%          than 2*Lmax+1 are refused)
%
%   Outputs
%     f     function handle  Sigma~ = f(Sigma) for (P x P) covariances
%           in IDX ordering - pass as estimateVAR(..., CondFun=f); with
%           Basis, for (K x K) covariances of the basis coefficients
%     info  (1,1) struct  fields
%           grid    (1,1) struct   the synthesisMatrix grid struct
%           M       (1,1) double   number of grid points
%           region  (M x 1) double or []  the region weight, empty when
%                   none was given
%           W       (M x M) double  the elementwise spatial weight Z .* T
%           memGB   (1,1) double   storage of the precomputed operators
%
%   Example
%     LN  = shLowLevel.readLoveNumbers(lovePath);
%     kn  = LN.kn;
%     idx = shLowLevel.shIndex(40);
%     land = @(la, lo) double(landMaskFun(la, lo));   % your land/ocean rule
%     cf  = shLowLevel.buildCondFun(idx, kn=kn, Psi0Km=1100/log(2), ...
%         Regions=land);                       % Kvas' 1100 km half-width
%     model = shLowLevel.estimateVAR(X, Order=1, CondFun=cf);
%
%   Memory/cost: precomputes G, Fq (M x P each) and W (M x M); Lmax 40
%   gives M = 3362, ~180 MB total; every f(Sigma) costs two M x P x P
%   products. Numerics pre-validated in Python
%   (tests/oracles/validate_condfun.py).
%
%   Error identifiers
%     shLowLevel:buildCondFun:badGrid
%         NLat < Lmax+1 or NLon < 2*Lmax+1: the quadrature is no longer
%         exact, so Fq*G = I fails and Z = 1, T = 1 is not the identity
%     shLowLevel:buildCondFun:badRegions
%         the Regions vector does not have one entry per grid point
%     shLowLevel:buildCondFun:zeroKernel
%         the EWH kernel vanishes at some index entry (1 + kn = 0), so the
%         conditioning function would divide by zero
%     shLowLevel:buildCondFun:badBasis
%         Basis is not a regional basis on IDX
%
%   References
%     Kvas, A. (2019), Estimation of high-frequency mass variations from
%       satellite data in near real-time, PhD thesis, TU Graz
%       (Verlag der TU Graz 2020, doi:10.3217/978-3-85125-771-7), Sec. 2.4, eqs.
%       (2.117)-(2.120).
%     Horn, R. A., Johnson, C. R. (1985), Matrix analysis, Cambridge
%       University Press (the Schur product theorem).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-17, 21:30 UTC.
%   Basis: Claude (Opus 5.5), 2026-10-21 (WP8 8i).

arguments
    idx (1,1) struct
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "buildCondFun", ["kn" "Regions" "Basis"], varargin);
data = dataArguments_buildCondFun(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
hasBasis = ~(isnumeric(opts.Basis) && isempty(opts.Basis));
if hasBasis
    Bs = opts.Basis;
    if ~(isstruct(Bs) && isscalar(Bs) && all(isfield(Bs, {'T', 'Proj', 'idx'}))) ...
            || Bs.idx.P ~= idx.P || Bs.idx.Lmax ~= idx.Lmax ...
            || Bs.idx.minDegree ~= idx.minDegree
        error('shLowLevel:buildCondFun:badBasis', ...
            'Basis must be a basis from shLowLevel.regionalBasis on this index.');
    end
end

% ---- exact synthesis/analysis pair on the Gauss-Legendre grid
[Y, w, grd] = quadratureGrid(idx, opts);
M = size(Y, 1);

% ---- per-degree EWH kernel (Love numbers user-supplied, never hardcoded)
kern = shLowLevel.kernelFactors('ewh', idx.Lmax, opts.GM, opts.R, kn = opts.kn);
d = kern(idx.n + 1);
if any(d == 0)
    error('shLowLevel:buildCondFun:zeroKernel', ...
        ['The EWH kernel vanishes for %d index entries (1 + kn = 0?): ' ...
         'the inverse quadrature is undefined there.'], nnz(d == 0));
end
G  = Y .* d.';                                 % spectral -> EWH grid
Fq = (Y .* (1 ./ d).').' .* w.';               % exact inverse: Fq * G = I

% ---- elementwise spatial weight W = Z .* T
[W, region] = spatialWeight(grd, M, Y, opts);

f = @(C) applyCond(C, G, Fq, W);
if hasBasis
    T = full(Bs.T);
    Pj = full(Bs.Proj);
    fSH = f;
    f = @(C) symm(Pj * fSH(T * C * T.') * Pj.');
end
info = struct('grid', grd, 'M', M, 'region', region, 'W', W, ...
    'memGB', 8 * (2 * M * idx.P + M^2) / 1e9);
end

% ---------------------------------------------------------------- local
function C = symm(C)
C = (C + C.') / 2;
end

function Ct = applyCond(C, G, Fq, W)
S  = W .* (G * C * G.');
Ct = Fq * S * Fq.';
Ct = (Ct + Ct.') / 2;
end

function [Y, w, grd] = quadratureGrid(idx, opts)
%QUADRATUREGRID The synthesis matrix, weights and grid of the Gauss-Legendre
%   quadrature, NLat and NLon checked to keep it exact.
if (~isempty(opts.NLat) && opts.NLat < idx.Lmax + 1) || ...
        (~isempty(opts.NLon) && opts.NLon < 2 * idx.Lmax + 1)
    error('shLowLevel:buildCondFun:badGrid', ...
        ['NLat must be >= Lmax+1 = %d and NLon >= 2*Lmax+1 = %d for the ' ...
         'exact inverse quadrature.'], idx.Lmax + 1, 2 * idx.Lmax + 1);
end
nvY = {};
if ~isempty(opts.NLat), nvY = [nvY, {'NLat', opts.NLat}]; end
if ~isempty(opts.NLon), nvY = [nvY, {'NLon', opts.NLon}]; end
[Y, w, grd] = shLowLevel.synthesisMatrix(idx, nvY{:});
end

function [W, region] = spatialWeight(grd, M, Y, opts)
%SPATIALWEIGHT The elementwise spatial weight W = Z .* T on the M grid
%   points: the region indicator Gram Z and the distance kernel T.
% grid point coordinates (geocentric latitudes, toolbox convention;
% latitude-major rows: row = (i-1)*NLon + j, as in synthesisMatrix)
la = reshape(deg2rad(repelem(grd.latDeg(:), numel(grd.lonDeg))), 1, []);
lo = reshape(deg2rad(repmat(grd.lonDeg(:), numel(grd.latDeg), 1)), 1, []);
W = ones(M, 'like', Y);
if ~isempty(opts.Regions)
    if isa(opts.Regions, 'function_handle')
        region = double(opts.Regions(rad2deg(la(:)), rad2deg(lo(:))));
    else
        region = double(opts.Regions(:));
        if numel(region) ~= M
            error('shLowLevel:buildCondFun:badRegions', ...
                'Regions vector has %d entries, the grid has %d points.', ...
                numel(region), M);
        end
    end
    W = W .* double(region == region.');       % Gram of indicators: PSD
else
    region = [];
end
if isfinite(opts.Psi0Km)
    cosPsi = sin(la.') .* sin(la) + cos(la.') .* cos(la) .* cos(lo.' - lo);
    psiKm = acos(min(max(cosPsi, -1), 1)) * opts.R / 1000;
    W = W .* exp(-psiKm / opts.Psi0Km);        % PD kernel on the sphere
end
end

function data = dataArguments_buildCondFun(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double {mustBeNonempty}
    data.Regions = []
    data.Basis = []
end
end
