function [dq, info] = shSynthesisGradient(C, S, GM, R, latDeg, lonDeg, opts)
%SHSYNTHESISGRADIENT North/east/up gradient of any synthesized quantity.
%
%   [DQ, INFO] = shLowLevel.shSynthesisGradient(C, S, GM, R, LAT, LON,
%       Quantity=..., Units=..., Mode=...)
%   returns the spatial gradient of the field that
%   shLowLevel.shSynthesis would produce from the SAME coefficients and
%   the SAME options, resolved in the local north-east-up frame:
%
%     DQ.north = (1/r) dQ/dphi        =  (1/r) sum f_n sum dPbar_nm/dphi (...)
%     DQ.east  = (1/(r cos phi)) dQ/dlambda
%                                    =  (1/(r cos phi)) sum f_n sum m Pbar_nm (...)
%     DQ.up    = dQ/dr                = -(1/r) sum p_n f_n sum Pbar_nm (...)
%
%   with (...) = C_nm cos(m lambda) + S_nm sin(m lambda), f_n the degree
%   factor from shLowLevel.kernelFactors and p_n its radial exponent.
%
%   THE CONTRACT IS "exact derivative of shSynthesis under identical
%   options". Nothing else would be safe: a gradient that quietly used a
%   different nmin, a different kernel or a different mean field than the
%   scalar map it is drawn over is a vector field pointing at a picture
%   nobody is looking at. The defaults therefore MATCH shSynthesis
%   (quantity "geoid", nmin 0), and testCorrectness pins the identity by
%   finite differences of shSynthesis itself.
%
%   WHICH QUANTITIES HAVE AN UP COMPONENT. dQ/dr exists exactly for the
%   quantities that carry an upward-continuation law, i.e. exactly those
%   that accept Height in shLowLevel.kernelFactors:
%
%     potential, gravity_anomaly, gravity_disturbance,
%     gravity_gradient_rr                          -> DQ.up is a field
%     geoid, ewh, surface_density, bottom_pressure,
%     deformation_up, none                         -> DQ.up is [] (EMPTY)
%
%   The second group are SURFACE concepts - an equivalent water height
%   one kilometre up is not a smaller equivalent water height, it is
%   nothing - so the up component is returned EMPTY rather than as a
%   field of zeros or NaN. Empty fails loudly at the first use; a NaN
%   field would be plotted. INFO.hasUp is the programmatic form of the
%   same fact.
%
%   NOT THE SAME AS DEFORMATION. shLowLevel.shSynthesisDeformation's
%   horizontal components are NOT this gradient: elastic horizontal
%   displacement carries the load Love number l'_n and the vertical one
%   carries h'_n, so the two fields differ by a degree-dependent factor,
%   not by a constant. Use this function for "which way does the field
%   fall", use that one for "which way does the crust move".
%
%   Inputs
%     C, S    (n1,n1) double        Stokes coefficients, C(n+1,m+1);
%                                   use RESIDUAL fields for time-variable
%                                   work (the gradient of a static field
%                                   is dominated by the flattening)
%     GM      (1,1) double [m^3/s^2]
%     R       (1,1) double [m]      reference radius
%     latDeg  (1,nlat) double [deg] GEOCENTRIC latitude
%     lonDeg  (1,nlon) double [deg] longitude
%
%   Options
%     Quantity ("geoid")  any quantity of shLowLevel.kernelFactors:
%         "none", "geoid", "potential", "gravity_anomaly",
%         "gravity_disturbance", "gravity_gradient_rr", "ewh",
%         "surface_density", "bottom_pressure", "deformation_up"
%     kn ([])       load Love numbers k'_n, degrees 0..nmax; REQUIRED by
%                   the mass quantities, never hardcoded
%     hn ([])       load Love numbers h'_n (deformation_up only)
%     Nmin (0)      degrees below nmin are zeroed. Degree 0 and 1 have no
%                   horizontal gradient beyond the degree-1 tilt, but
%                   they DO contribute to DQ.up - so this is not a free
%                   choice; keep it equal to the scalar map's. The default
%                   matches shSynthesis (0); shSynthesisDeformation
%                   defaults to 1, shSynthesisGradientTensor and
%                   synthesisPoints to 2 - pass Nmin when comparing
%     Nmax (NaN)    truncation degree; NaN uses all supplied degrees
%     Height (0)    evaluation height [m] above the evaluation surface; r
%                   enters both the kernel attenuation and the metric
%                   factors. Rejected for surface quantities, by
%                   kernelFactors
%     Surface ("sphere")  "sphere" | "ellipsoid", as in
%                   shLowLevel.shSynthesis: "ellipsoid" evaluates at
%                   r(phi) + Height with r(phi) from
%                   shLowLevel.ellipsoidRadius, and needs a quantity with a
%                   radial law. The components stay in the local SPHERICAL
%                   frame at the point: "up" is radial, not the ellipsoid
%                   normal, which differs from it by the geodetic-
%                   geocentric latitude difference (up to 0.19 deg)
%     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84; used
%                   only with Surface = "ellipsoid"
%     Flattening (1/298.257223563)  ellipsoid flattening, WGS84; used only
%                   with Surface = "ellipsoid"
%     RhoEarth (5517)   mean Earth density [kg/m^3] (mass kernels)
%     RhoWater (1000)   water density [kg/m^3] (ewh kernel)
%     rho_ave (unset)  DEPRECATED since 10.5.0: use RhoEarth; removed in 11.0.0.
%     rho_water (unset)  DEPRECATED since 10.5.0: use RhoWater; removed in 11.0.0.
%     Mode ("grid")   "grid" evaluates the nlat x nlon outer product;
%         "points" takes equal-length LAT/LON and evaluates pairwise -
%         the mode a particle advection needs when it steps tracers at
%         their own positions. NOTE the cost: "points" pays a Legendre
%         recursion per point, so a per-frame call for 10^4 tracers is
%         far slower than one grid call plus interpolation. Grid-and-
%         interpolate is the right pattern for animation; "points" is
%         for when the exact value at a station matters
%     Units ("perMeter")  "perMeter" is the true gradient [Q]/m.
%         "perRadian" multiplies every component by r, giving dQ/dphi,
%         (1/cos phi) dQ/dlambda and dQ/d(ln r) - the form a lat/lon
%         advection step wants, since dphi/dt is then DQ.north/r directly
%     MaxMemGB (4)  memory budget [GB] for the Legendre stack; latitudes
%         are processed in bands so nmax is not limited by it
%
%   Outputs
%     dq  (1,1) struct  each field is (nlat x nlon) double for
%         Mode="grid" or (npts x 1) double for "points". Fields
%         north  the north component of the gradient
%         east   the east component. NaN where |lat| = 90 - the east
%                direction does not exist at a pole, and the cos(phi)
%                division there returns a finite, meaningless number if
%                it is not caught
%         up     the radial component; [] for surface quantities (see
%                above)
%     info  (1,1) struct  fields
%           quantity  (1,1) string   what was differentiated
%           units     (1,1) string   the units of dq
%           r         (1,nr) double  evaluation radius [m]: nr = 1 on the
%                     sphere; on the ellipsoid one radius per latitude
%                     (Mode="grid") or per point (Mode="points")
%           surface   (1,1) string   "sphere" | "ellipsoid", as used
%           nmin, nmax  (1,1) double  the degree range used
%           hasUp     (1,1) logical  whether dq.up is filled
%           lat       (1 x nlat) double  latitudes actually used
%           lon       (1 x nlon) double  longitudes actually used
%           latType   (1,1) string   always "geocentric" here: the
%                     latitudes this function takes are geocentric, and
%                     Surface moves the radius, not the latitude.
%                     shCoefficients.gradient
%                     overwrites lat and latType when it was handed
%                     geodetic input, so the convention travels with the
%                     numbers instead of being remembered by the caller
%
%   Example
%     % a zonal degree-2 pattern: the east gradient must vanish exactly
%     C = zeros(3); S = zeros(3); C(3,1) = 1;              % C_20
%     lat = -80:10:80; lon = 0:20:340;
%     dq = shLowLevel.shSynthesisGradient(C, S, 3.986004415e14, ...
%             6378136.3, lat, lon, Quantity = "none", Units = "perRadian");
%     max(abs(dq.east(:)))            % 0
%     quiver(lon, lat, dq.east, dq.north)
%
%   References
%     Wahr, Molenaar & Bryan (1998), JGR 103(B12) - the degree factors.
%     Holmes & Featherstone (2002), J Geod 76 - the Legendre recursion
%     whose exact latitude derivative shLowLevel.legendreALFDeriv carries.
%
%   Python-validated before implementation (tools/dev/validate_gradient.py):
%   all three components against 5-point finite differences of an
%   independent scalar synthesis at 1e-12 (the difference floor), the
%   radial identities d(potential)/dr = -gravity_disturbance and
%   d(gravity_disturbance)/dr = -gravity_gradient_rr at 4e-16, and
%   single-coefficient closed forms at 2e-16.
%
%   See also shLowLevel.shSynthesis, shLowLevel.shSynthesisDeformation,
%   shLowLevel.shSynthesisGradientTensor, shLowLevel.kernelFactors,
%   shLowLevel.legendreALFDeriv.
%
%   Error identifiers
%     shLowLevel:shSynthesisGradient:badInput
%         C and S are not equally sized square matrices, Nmax exceeds the
%         coefficients supplied, or Mode="points" got LAT and LON of
%         unequal length
%     shLowLevel:shSynthesisGradient:noRadialLaw
%         Surface="ellipsoid" for a quantity with no radial law - a
%         surface quantity cannot be moved off the sphere; see
%         shLowLevel.shSynthesis
%     shLowLevel:shSynthesisGradient:deprecatedName
%         warning - rho_ave or rho_water was given; its value is used as
%         RhoEarth or RhoWater, which replace them
%
%   Claude (Opus 5), 2026-08-22 (v3.30.0); ellipsoidal surface 2026-09-10
%   (v5.5.0).
%   Developed by Matthias Weigelt with the help of Claude (Opus 5).
arguments
    C double
    S double
    GM (1,1) double
    R (1,1) double {mustBePositive}
    latDeg (1,:) double {mustBeInRange(latDeg, -90, 90)}
    lonDeg (1,:) double
    opts.Quantity (1,1) string = "geoid"
    opts.kn double = []
    opts.hn double = []
    opts.Nmin (1,1) double {mustBeInteger, mustBeNonnegative} = 0
    opts.Nmax (1,1) double = NaN
    opts.Height (1,1) double {mustBeNonnegative} = 0
    opts.Surface (1,1) string {mustBeMember(opts.Surface, ["sphere", "ellipsoid"])} = "sphere"
    opts.SemiMajorAxis (1,1) double {mustBePositive} = 6378137
    opts.Flattening (1,1) double {mustBeNonnegative, mustBeLessThan(opts.Flattening, 1)} = 1/298.257223563
    opts.RhoEarth (1,1) double = 5517
    opts.RhoWater (1,1) double = 1000
    opts.Mode (1,1) string {mustBeMember(opts.Mode, ["grid", "points"])} = "grid"
    opts.Units (1,1) string ...
        {mustBeMember(opts.Units, ["perMeter", "perRadian"])} = "perMeter"
    opts.MaxMemGB (1,1) double {mustBePositive} = 4
    opts.rho_ave (1,1) double
    opts.rho_water (1,1) double
end
if isfield(opts, 'rho_ave')
    warning('shLowLevel:shSynthesisGradient:deprecatedName', ...
        ['rho_ave is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoEarth instead.']);
    opts.RhoEarth = opts.rho_ave;
end
if isfield(opts, 'rho_water')
    warning('shLowLevel:shSynthesisGradient:deprecatedName', ...
        ['rho_water is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass RhoWater instead.']);
    opts.RhoWater = opts.rho_water;
end

assert(isequal(size(C), size(S)) && size(C, 1) == size(C, 2), ...
    'shLowLevel:shSynthesisGradient:badInput', 'C and S must be equally sized square matrices.');
nmax = opts.Nmax;
if isnan(nmax), nmax = size(C, 1) - 1; end
assert(nmax <= size(C, 1) - 1, 'shLowLevel:shSynthesisGradient:badInput', ...
    'Requested nmax (%d) exceeds available coefficients (max %d).', ...
    nmax, size(C, 1) - 1);
N1 = nmax + 1;
pts = opts.Mode == "points";
if pts
    assert(numel(latDeg) == numel(lonDeg), 'shLowLevel:shSynthesisGradient:badInput', ...
        'Mode="points" needs equal-length LAT and LON.');
end

% --- degree factors and the radial law, from the ONE place that owns them
onEllipsoid = opts.Surface == "ellipsoid";
% On the ellipsoid the radius varies with latitude, so the (R/r)^p_n law
% is applied per latitude in the loop rather than folded into f - which is
% why kernelFactors is asked for the kernel at r = R in that case.
if onEllipsoid
    hK = 0;
else
    hK = opts.Height;
end
[f, radialExp] = shLowLevel.kernelFactors(char(opts.Quantity), nmax, GM, R, ...
    kn = opts.kn, hn = opts.hn, Height = hK, ...
    RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater);
if opts.Nmin > 0
    f(1:min(opts.Nmin, N1)) = 0;
end
hasUp = ~isempty(radialExp);
if onEllipsoid
    if ~hasUp
        error('shLowLevel:shSynthesisGradient:noRadialLaw', ...
            ['Surface="ellipsoid" needs a quantity with a radial law ' ...
             '(potential, gravity_anomaly, gravity_disturbance, ' ...
             'gravity_gradient_rr); ''%s'' is a surface quantity - see ' ...
             'shLowLevel.shSynthesis.'], opts.Quantity);
    end
    % one radius per latitude (grid) or per point (points): index k below
    r = shLowLevel.ellipsoidRadius(latDeg(:)', ...
        SemiMajorAxis = opts.SemiMajorAxis, ...
        Flattening = opts.Flattening) + opts.Height;
else
    r = R + opts.Height;
end

Cq = C(1:N1, 1:N1);
Sq = S(1:N1, 1:N1);
KC = f .* Cq;                       % horizontal, and the east operand
KS = f .* Sq;
if hasUp
    KCu = (radialExp .* f) .* Cq;   % d/dr = -(p_n/r) f_n
    KSu = (radialExp .* f) .* Sq;
end

latRad = deg2rad(latDeg(:)');
lonRad = deg2rad(lonDeg(:)');
nlat = numel(latRad);
nlon = numel(lonRad);
m = (0:nmax)';
if pts
    nOut = nlat;
    sz = [nlat, 1];
else
    nOut = nlat;
    sz = [nlat, nlon];
    cosML = cos(m * lonRad);        % N1 x nlon
    sinML = sin(m * lonRad);
end

% w folds the metric AND the unit choice into one factor: perRadian is
% exactly r times perMeter in every component, up included (r dQ/dr is
% dQ/d(ln r)), so there is one multiplication, not three conventions.
if opts.Units == "perMeter"
    w = 1 ./ r;                     % a row of radii on the ellipsoid
else
    w = 1;
end

gN = zeros(sz);
gE = zeros(sz);
if hasUp, gU = zeros(sz); else, gU = []; end

% Legendre in latitude bands: P and D are each N1^2 x nBand doubles, and
% the recursion needs a third of that as headroom
bytesPerLat = 3 * N1^2 * 8;
nBand = max(1, floor(opts.MaxMemGB * 2^30 / bytesPerLat));
for b0 = 1:nBand:nOut
    b = b0:min(b0 + nBand - 1, nOut);
    [P, D] = shLowLevel.legendreALFDeriv(nmax, latRad(b));
    for j = 1:numel(b)
        k = b(j);
        Pk = P(:, :, j);
        Dk = D(:, :, j);
        if pts
            cM = cos(m * lonRad(k));
            sM = sin(m * lonRad(k));
        else
            cM = cosML;
            sM = sinML;
        end
        if onEllipsoid
            % this point's radius: attenuate every degree row by
            % (R/r_k)^p_n, and the metric factor is 1/r_k
            qk = (R / r(k)) .^ radialExp;
            KCk = qk .* KC;
            KSk = qk .* KS;
            KCuk = qk .* KCu;
            KSuk = qk .* KSu;
            wk = w(min(k, numel(w)));
        else
            % the pre-v5.5.0 operands, unchanged - the bitwise path
            KCk = KC;
            KSk = KS;
            if hasUp, KCuk = KCu; KSuk = KSu; end
            wk = w;
        end
        vN = (sum(KCk .* Dk, 1) * cM + sum(KSk .* Dk, 1) * sM) * wk;
        cl = cos(latRad(k));
        if abs(cl) < 1e-12
            vE = NaN(1, size(cM, 2));
        else
            vE = (sum(KCk .* Pk, 1) * (-(m .* sM)) ...
                + sum(KSk .* Pk, 1) * (m .* cM)) * (wk / cl);
        end
        if pts
            gN(k) = vN;
            gE(k) = vE;
        else
            gN(k, :) = vN;
            gE(k, :) = vE;
        end
        if hasUp
            vU = -(sum(KCuk .* Pk, 1) * cM + sum(KSuk .* Pk, 1) * sM) * wk;
            if pts, gU(k) = vU; else, gU(k, :) = vU; end
        end
    end
end

dq = struct('north', gN, 'east', gE, 'up', gU);
info = struct('quantity', opts.Quantity, 'units', opts.Units, 'r', r, ...
    'surface', opts.Surface, ...
    'nmin', opts.Nmin, 'nmax', nmax, 'hasUp', hasUp, ...
    'lat', latDeg(:)', 'latType', "geocentric", 'lon', lonDeg(:)');
end
