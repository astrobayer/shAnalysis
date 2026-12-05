function [C, S, info] = shAnalysisGrid(grid, latDeg, lonDeg, nmax, opts)
%SHANALYSISGRID Spherical harmonic analysis: estimate Stokes coefficients
%   from gridded or scattered data (the inverse of shLowLevel.shSynthesis).
%
%   [C, S, INFO] = shLowLevel.shAnalysisGrid(GRID, LATDEG, LONDEG, NMAX, ...)
%
%   Two data layouts, auto-detected:
%     * ring grid:  GRID is numel(LATDEG) x numel(LONDEG), LONDEG uniform
%       covering the full circle. Longitude is diagonalized by FFT and one
%       small least-squares problem is solved per order over the latitude
%       rings ("rings" method) - fast and, for band-limited data with
%       enough rings (> NMAX-m per order) and nlon > 2*NMAX, EXACT
%       (round-trip validated to 8.7e-15 in Python). Any ring spacing
%       works: equiangular, Gauss-Legendre, irregular.
%     * scattered points: GRID, LATDEG, LONDEG equal-length vectors of
%       point values/positions - full least squares on (NMAX+1)^2
%       unknowns ("ls" method), normal equations accumulated in chunks.
%
%   Inputs
%     GRID    (nlat x nlon) or (P x 1) double  values of Quantity
%     LATDEG  (1 x nlat) or (P x 1) double  latitudes [deg], geocentric
%             unless LatType = "geodetic"
%     LONDEG  (1 x nlon) or (P x 1) double  longitudes [deg]
%     NMAX    (1,1) double  maximum degree to estimate
%
%   Options
%     Method    "auto" (default) | "rings" | "ls"
%     Quantity  'geoid' (default) - the grid's physical quantity, any
%               of shLowLevel.kernelFactors: 'geoid', 'potential',
%               'gravity_anomaly', 'gravity_disturbance',
%               'gravity_gradient_rr', 'none' (dimensionless, kernel 1),
%               and the mass quantities 'ewh', 'surface_density',
%               'bottom_pressure' (need kn) and 'deformation_up' (needs kn
%               and hn). The degree-dependent kernel is divided out so
%               C,S are Stokes coefficients. Degrees with zero kernel
%               (n=1 for gravity_anomaly) are unobservable and returned
%               as 0 (listed in INFO).
%     GM, R     defaults 3.986004415e14, 6378136.3 (only used via kernel)
%     kn ([])        load Love numbers k'_n, degrees 0..nmax; required for
%                    the mass quantities
%     RhoEarth (5517)  mean Earth density [kg/m^3] (mass quantities)
%     RhoWater (1000)  water density [kg/m^3] (ewh)
%     rho_ave (unset)  DEPRECATED since 10.5.0: use RhoEarth; removed in 11.0.0.
%     rho_water (unset)  DEPRECATED since 10.5.0: use RhoWater; removed in 11.0.0.
%     Weights   "none" (default) | "coslat" - area weighting of rings/
%               points (recommended for equiangular ring grids: rows are
%               scaled by sqrt(cos lat), a diagonal approximation of the
%               area weight; for complete ring systems the LS solution is
%               weight-independent, weighting matters when redundant/noisy)
%     Kaula     0 (default: off). If > 0, Tikhonov regularization toward 0
%               with per-degree standard deviation Kaula*1e-5/n^2 (Kaula's
%               rule; Kaula=1 is the classic value). REQUIRED when the
%               sampling underdetermines the coefficients; without it,
%               rank deficiency raises shLowLevel:shAnalysisGrid:rankDeficient.
%               The prior is weighed against data of sigma NoiseSigma.
%     NoiseSigma ([])  (1,1) positive double, the data sigma in the units
%               of GRID, used with Kaula > 0: the normal equations are
%               A'A/NoiseSigma^2 + diag(1/sigma_K^2). With it the estimate
%               does not depend on the grid's unit (m or mm, with R and
%               NoiseSigma in the same unit). [], the default, implies a
%               sigma of 1 grid unit, so the weight of the prior depends
%               on the unit of GRID. No effect when Kaula is 0.
%     ChunkSize (2000) points per accumulation chunk for "ls", a
%               positive integer
%     hn ([])   vertical-deformation Love numbers, degrees 0..nmax
%               (user-supplied; only reached through kernelFactors)
%     LatType   "geocentric" (default) | "geodetic": how LATDEG is
%               interpreted; geodetic values are converted with Flattening
%               before evaluation
%     Flattening (1/298.257223563)  flattening of the reference ellipsoid
%               for that conversion (WGS84; overridable, never silently
%               assumed)
%
%   Outputs
%     C     (nmax+1 x nmax+1) double  estimated cosine coefficients
%     S     (nmax+1 x nmax+1) double  estimated sine coefficients
%     info  (1,1) struct  fields
%           method    (1,:) char  operator actually used, 'rings' or 'ls'
%           nPoints   (1,1) double  observations entering the estimate
%           unobservedDegrees (1,:) double  degrees with a zero kernel,
%                     returned as 0 in C and S
%           regularized (1,1) logical  whether Kaula > 0 was applied
%           condEst   (1,1) double  condition estimate of the system
%                     (worst per-order value for 'rings')
%           residRMS  (1,1) double  RMS of the post-fit residuals, GRID
%                     minus the synthesis of C, S, unweighted, over all
%                     points, in the units of the input grid. On a ring
%                     grid it counts the orders above NMAX in full
%                     (Parseval over the whole longitude spectrum)
%
%   Notes: analysis of an incomplete/regional grid is an ill-posed
%   problem; expect leakage across degrees unless Kaula (or restricting
%   NMAX to what the sampling supports) is used. S_n0 does not exist
%   (sin 0 = 0) and is always returned 0.
%   Speed (v6.1.2): the "rings" per-order systems - design matrices, rank
%   checks, condition numbers - depend on the latitudes, NMAX, the
%   kernel, Weights and Kaula, never on GRID. They are built on the first
%   call for such a set and kept for the next two sets (a set over 256 MB,
%   e.g. far beyond nmax 180 on 361 rings, is built but not kept), so a
%   repeated analysis on one grid only does the FFT and the solves. The
%   result is bitwise the per-call build's.
%
%   Error identifiers
%     shLowLevel:shAnalysisGrid:badGrid
%         the rings method needs a uniform full-circle longitude vector
%         with nlon > 2*nmax, or the orders alias
%     shLowLevel:shAnalysisGrid:nanInGrid
%         GRID holds NaN or Inf, which would reach every coefficient
%     shLowLevel:shAnalysisGrid:badInput
%         GRID is neither numel(lat) x numel(lon) nor a vector matching the
%         lat/lon point lists; Method="rings" got a scattered set; or
%         Method="ls" got nmax = 0
%     shLowLevel:shAnalysisGrid:rankDeficient
%         the sampling does not determine all coefficients: the normal
%         equations are singular or numerically so. Reduce nmax or set
%         Kaula > 0
%     shLowLevel:shAnalysisGrid:deprecatedName
%         warning - rho_ave or rho_water was given; its value is used as
%         RhoEarth or RhoWater, which replace them
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    grid double
    latDeg double
    lonDeg double
    nmax (1,1) double {mustBeInteger, mustBeNonnegative}
    opts.Method (1,1) string {mustBeMember(opts.Method, ["auto","rings","ls"])} = "auto"
    opts.Quantity {mustBeTextScalar} = 'geoid'
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.kn double = []
    opts.hn double = []
    opts.RhoEarth (1,1) double = 5517
    opts.RhoWater (1,1) double = 1000
    opts.Weights (1,1) string {mustBeMember(opts.Weights, ["none","coslat"])} = "none"
    opts.Kaula (1,1) double {mustBeNonnegative} = 0
    opts.NoiseSigma double {mustBeScalarOrEmpty, mustBePositive, mustBeFinite} = []
    opts.ChunkSize (1,1) double {mustBeInteger, mustBePositive} = 2000
    opts.LatType (1,1) string ...
        {mustBeMember(opts.LatType, ["geocentric","geodetic"])} = "geocentric"
    opts.Flattening (1,1) double = 1/298.257223563
    opts.rho_ave (1,1) double
    opts.rho_water (1,1) double
end
if isfield(opts, 'rho_ave')
    warning('shLowLevel:shAnalysisGrid:deprecatedName', ...
        ['rho_ave is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoEarth instead.']);
    opts.RhoEarth = opts.rho_ave;
end
if isfield(opts, 'rho_water')
    warning('shLowLevel:shAnalysisGrid:deprecatedName', ...
        ['rho_water is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoWater instead.']);
    opts.RhoWater = opts.rho_water;
end
if opts.LatType == "geodetic"
    % user grids (maps, mascons) are typically geodetic; the estimation
    % operates in geocentric latitude like all SH math here (v2.2)
    latDeg = shLowLevel.geodetic2geocentric(latDeg, Flattening = opts.Flattening);
end


lat = latDeg(:); lon = lonDeg(:);
kernel = shLowLevel.kernelFactors(opts.Quantity, nmax, opts.GM, opts.R, ...
    kn = opts.kn, hn = opts.hn, RhoEarth = opts.RhoEarth, ...
    RhoWater = opts.RhoWater);
unobs = find(kernel == 0) - 1;                 % degrees carrying no signal

% ---- layout detection
isRing = ismatrix(grid) && isequal(size(grid), [numel(lat), numel(lon)]);
isScat = ~isRing && isvector(grid) && numel(grid) == numel(lat) ...
    && numel(lat) == numel(lon);
if ~isRing && ~isScat
    error('shLowLevel:shAnalysisGrid:badInput', ...
        ['GRID must be numel(lat) x numel(lon) (ring grid) or a vector ' ...
         'matching lat/lon point lists.']);
end
method = opts.Method;
if method == "auto"
    if isRing, method = "rings"; else, method = "ls"; end
end
if method == "rings" && ~isRing
    error('shLowLevel:shAnalysisGrid:badInput', 'Method="rings" needs a ring grid.');
end
if method == "ls" && isRing                    % flatten the ring grid
    [LO, LA] = meshgrid(lon, lat);
    lat = LA(:); lon = LO(:); grid = grid(:);
    isScat = true; %#ok<NASGU>
end

% one NaN in the grid reaches every coefficient: each is a sum over all
% of it (A30)
if ~all(isfinite(grid(:)))
    error('shLowLevel:shAnalysisGrid:nanInGrid', ...
        ['GRID holds %d non-finite value(s). Every coefficient is a sum ' ...
         'over all of it, so one NaN reaches them all: fill or drop ' ...
         'them first (shCoefficients.analysis takes Fill =).'], ...
        nnz(~isfinite(grid)));
end

latRad = deg2rad(lat); lonRad = deg2rad(lon);
info = struct('method', char(method), 'nPoints', numel(grid), ...
    'unobservedDegrees', unobs(:)', 'regularized', opts.Kaula > 0);

% rings and ls have always appended condEst and residRMS to info in
% opposite orders; the field order is kept
if method == "rings"
    [C, S, condEst, residRMS] = analyseRings(grid, latRad, lonRad, nmax, kernel, opts);
    info.condEst = condEst;
    info.residRMS = residRMS;
else
    [C, S, condEst, residRMS] = analyseScattered(grid, latRad, lonRad, nmax, ...
        kernel, opts);
    info.residRMS = residRMS;
    info.condEst = condEst;
end
end

function [C, S, condEst, residRMS] = analyseRings(grid, latRad, lonRad, nmax, kernel, opts)
%ANALYSERINGS The rings method: FFT along each latitude ring, then one
%   least-squares solve per order over the latitudes.
C = zeros(nmax+1); S = zeros(nmax+1);
nlat = numel(latRad); nlon = numel(lonRad);
dl = diff(lonRad);
if nlon < 2 || any(abs(dl - dl(1)) > 1e-9) || dl(1) <= 0 ...
        || abs(nlon*dl(1) - 2*pi) > 1e-6
    error('shLowLevel:shAnalysisGrid:badGrid', ...
        'rings method requires a uniform full-circle longitude vector.');
end
if nlon <= 2*nmax
    error('shLowLevel:shAnalysisGrid:badGrid', ...
        'nlon=%d aliases orders for nmax=%d; need nlon > 2*nmax (or Method="ls").', ...
        nlon, nmax);
end
w = ones(nlat, 1);
if opts.Weights == "coslat", w = sqrt(max(cos(latRad), 0)); end
% The per-order design matrices, their rank checks and condition
% numbers depend on the latitudes, nmax, the kernel, the weights and
% Kaula only - never on GRID. They are built once per such set and
% kept (ringOrders); a call with the same set only does the FFT and
% the solves. Every solve is still A \ b on the same A, so C, S and
% info are bitwise those of the per-call build (v6.1.2, WP10).
ord = ringOrders(nmax, latRad, kernel, w, opts.Weights, opts.Kaula, ...
    opts.NoiseSigma);
% FFT across longitude; account for the grid's first longitude
G = fft(grid, [], 2) / nlon;               % nlat x nlon complex
condMax = 0; res0 = 0; resM = 0;
for m = 0:nmax
    ph = exp(-1i * m * lonRad(1));
    gm = G(:, m+1) * ph;
    if m == 0
        am = real(gm); bm = [];
    else
        am = 2*real(gm); bm = -2*imag(gm);
    end
    o = ord(m+1);
    xc = solveOrder(o, w .* am, opts.Kaula);
    C(o.idx, m+1) = xc;
    condMax = max(condMax, o.cnd);
    if m == 0
        res0 = sum((am - o.A * xc).^2);
    else
        resM = resM + sum((am - o.A * xc).^2);
        xs = solveOrder(o, w .* bm, opts.Kaula);
        S(o.idx, m+1) = xs;
        resM = resM + sum((bm - o.A * xs).^2);
    end
end
condEst = condMax;
% Parseval: sum_j f_j^2 = nlon*sum_k |G_k|^2, where the fitted orders
% give nlon*(a0^2 + sum_{0<m<=nmax}(am^2+bm^2)/2). The orders the
% model cannot represent, m = nmax+1 .. nlon-1-nmax (both halves of
% the spectrum, the Nyquist bin of an even nlon once), are residual
% in full (N-009, numerics review 9.3.1)
resH = sum(abs(G(:, nmax+2:nlon-nmax)).^2, 'all');
residRMS = sqrt((nlon*(res0 + resM/2 + resH)) / max(nlat*nlon, 1));
end

function [C, S, condEst, residRMS] = analyseScattered(grid, latRad, lonRad, nmax, ...
    kernel, opts)
%ANALYSESCATTERED Scattered least squares through chunked normal equations,
%   optionally Kaula-regularised.
% ---- scattered least squares via chunked normal equations
if nmax < 1
    error('shLowLevel:shAnalysisGrid:badInput', ...
        'Method="ls" requires nmax >= 1 (use "rings" for nmax=0).');
end
idx = shLowLevel.shIndex(nmax, Nmin = 0);
est = kernel(idx.n + 1) ~= 0;
Pn = nnz(est);
ATA = zeros(Pn); ATb = zeros(Pn, 1);
w2 = ones(numel(grid), 1);
if opts.Weights == "coslat", w2 = max(cos(latRad), 0); end
npts = numel(grid);
for i0 = 1:opts.ChunkSize:npts
    ii = i0:min(i0 + opts.ChunkSize - 1, npts);
    Y = shLowLevel.ylm(latRad(ii), lonRad(ii), idx);       % npts_chunk x P
    Y = Y .* kernel(idx.n + 1)';
    Y = Y(:, est);
    ATA = ATA + Y' * (w2(ii) .* Y);
    ATb = ATb + Y' * (w2(ii) .* grid(ii));
end
if opts.Kaula > 0
    sigK = opts.Kaula * 1e-5 ./ max(idx.n(est), 1).^2;
    % the prior relative to the data sigma: A'A/s^2 + 1/sigK^2 times
    % s^2 (N-023); [] keeps the implied s = 1 grid unit, bitwise
    if ~isempty(opts.NoiseSigma), sigK = sigK / opts.NoiseSigma; end
    ATA = ATA + diag(1 ./ sigK.^2);
end
[R_, flag] = chol(ATA);
if flag ~= 0
    error('shLowLevel:shAnalysisGrid:rankDeficient', ...
        ['Normal equations are singular: the sampling does not ' ...
         'determine all %d coefficients. Reduce nmax or set Kaula>0.'], Pn);
end
rc = rcond(ATA);
if rc < 1e-13 && opts.Kaula == 0
    error('shLowLevel:shAnalysisGrid:rankDeficient', ...
        ['Normal equations numerically singular (rcond=%.1e). ' ...
         'Reduce nmax or set Kaula>0.'], rc);
end
x = R_ \ (R_' \ ATb);
xf = zeros(idx.P, 1); xf(est) = x;
[C, S] = shLowLevel.csFromVec(xf, idx);
% residual RMS (second pass, chunked)
residSS = 0;
for i0 = 1:opts.ChunkSize:npts
    ii = i0:min(i0 + opts.ChunkSize - 1, npts);
    Y = shLowLevel.ylm(latRad(ii), lonRad(ii), idx) .* kernel(idx.n + 1)';
    residSS = residSS + sum((grid(ii) - Y * xf).^2);
end
residRMS = sqrt(residSS / npts);
condEst = 1 / rc;
end

function ord = ringOrders(nmax, latRad, kernel, w, weights, kaula, noiseSigma)
% The per-order systems of the rings method for one set of (nmax,
% latitudes, kernel, weights, Kaula, NoiseSigma), built as the pre-6.1.2 loop built
% them and kept for the next call with the same set. A hit is decided by
% an EXACT isequal on every input the systems depend on, so a hit returns
% the very matrices a fresh build would. At most two sets are kept, and a
% set over CacheBytes is built but not kept (nmax 96 on 361 latitudes is
% about 27 MB).
persistent keys vals
CacheBytes = 256e6;
key = {nmax, latRad(:), kernel(:), char(weights), kaula, noiseSigma};
for k = 1:numel(keys)
    if isequal(keys{k}, key)
        ord = vals{k};
        return
    end
end
nlat = numel(latRad);
P = shLowLevel.legendreALF(nmax, latRad);         % (n+1)x(m+1)xnlat
ord = repmat(struct('idx', [], 'A', [], 'Ae', [], 'Nq', [], 'cnd', 0), ...
    nmax + 1, 1);
bytes = 0;
for m = 0:nmax
    nn = m:nmax;
    % column jj is P(nn(jj)+1, m+1, :) times kernel(nn(jj)+1), element
    % by element, as the former squeeze loop formed it
    A = reshape(P(nn+1, m+1, :), numel(nn), nlat).' .* ...
        reshape(kernel(nn+1), 1, []);
    est = kernel(nn+1) ~= 0;
    Ae = A(:, est) .* w;
    degs = nn(est);
    o = ord(m+1);
    o.idx = degs + 1;
    o.A = A(:, est);
    o.Ae = Ae;
    if isempty(Ae)
        o.cnd = 0;
    elseif kaula > 0
        sigK = kaula * 1e-5 ./ max(degs(:), 1).^2;
        if ~isempty(noiseSigma), sigK = sigK / noiseSigma; end   % N-023
        o.Nq = Ae'*Ae + diag(1 ./ sigK.^2);
        o.cnd = cond(o.Nq);
    else
        if rank(Ae) < size(Ae, 2)
            error('shLowLevel:shAnalysisGrid:rankDeficient', ...
                ['Rank-deficient per-order system (order block %d..%d): too few ' ...
                 'latitude rings. Reduce nmax or set Kaula>0.'], degs(1), degs(end));
        end
        o.cnd = cond(Ae);
    end
    ord(m+1) = o;
    bytes = bytes + 8 * (numel(o.A) + numel(o.Ae) + numel(o.Nq));
end
if bytes <= CacheBytes
    keys = [{key}, keys(1:min(end, 1))];
    vals = [{ord}, vals(1:min(end, 1))];
end
end

function x = solveOrder(o, b, kaula)
% one per-order solve: plain least squares, or the Kaula-regularised
% normal equations (the expressions of the pre-6.1.2 solveLS)
if isempty(o.Ae), x = zeros(0, 1); return; end
if kaula > 0
    x = o.Nq \ (o.Ae' * b);
else
    x = o.Ae \ b;
end
end
