function [kernel, radialExp, units] = kernelFactors(quantity, nmax, GM, R, varargin)
%KERNELFACTORS Degree-dependent spectral factors for SH synthesis/analysis.
%
%   KERNEL = shLowLevel.kernelFactors(QUANTITY, NMAX, GM, R, kn=..., ...) returns
%   the (NMAX+1)x1 factor f_n such that a field of QUANTITY is
%       q(lat,lon) = sum_n f_n * sum_m Pbar_nm (C_nm cos + S_nm sin).
%   Shared by shLowLevel.shSynthesis (multiply) and shLowLevel.shAnalysisGrid (divide);
%   the single source of truth for the quantity definitions.
%
%   Quantities (v2.3 additions marked *):
%     'geoid'                 [m]        R
%     'potential'             [m^2/s^2]  GM/R
%     'gravity_anomaly'       [m/s^2]    (GM/R^2)(n-1)
%     'gravity_disturbance'   [m/s^2]    (GM/R^2)(n+1)
%     'gravity_gradient_rr' * [1/s^2]    (GM/R^3)(n+1)(n+2)   (T_rr;
%                             1 Eotvos = 1e-9 1/s^2)
%     'none'                  [-]        1 (dimensionless passthrough; no
%                                        GM, R or kn enter - synthesize the
%                                        raw coefficient field, e.g. kernels
%                                        or masks)
%     'ewh'                   [m]        R RhoEarth/(3 RhoWater) (2n+1)/(1+kn)
%     'surface_density'     * [kg/m^2]   R RhoEarth/3 (2n+1)/(1+kn)
%                             (= RhoWater * ewh kernel; requires kn)
%     'bottom_pressure'     * [Pa]       g0 * surface_density kernel,
%                             g0 = GM/R^2 (ocean-bottom / surface
%                             pressure equivalent; requires kn)
%     'deformation_up'      * [m]        R hn/(1+kn): elastic vertical
%                             load deformation (Wahr et al. 1998; the
%                             GRACE <-> GNSS uplift comparison quantity;
%                             requires kn AND hn). Horizontal components
%                             need the gradient synthesis - see
%                             shLowLevel.shSynthesisDeformation.
%
%   Inputs
%     quantity  char/string  see above
%     nmax      (1,1) double
%     GM, R     (1,1) double [m^3/s^2], [m]
%     opts.kn ([])   (>=nmax+1,1) double  load Love numbers k'_n
%                    (NEVER hardcoded - user-supplied)
%     opts.hn ([])   (>=nmax+1,1) double  load Love numbers h'_n
%                    (deformation_up only; user-supplied)
%     opts.RhoEarth  (1,1) double = 5517   mean Earth density [kg/m^3]
%     opts.RhoWater  (1,1) double = 1000   water density [kg/m^3]
%     opts.Height    (1,1) double = 0      [m] evaluation height above R:
%                    multiplies the potential-type kernels by the upward-
%                    continuation attenuation (R/r)^p with r = R+Height
%                    (p = n+1 for potential, n+2 for gravity_anomaly and
%                    gravity_disturbance, n+3 for gravity_gradient_rr -
%                    the exponents returned as RADIALEXP).
%                    Python-validated against -d/dr and d2/dr2 of the
%                    continued potential (2e-10 / 7e-7 = check's own
%                    truncation). Surface quantities (ewh,
%                    surface_density, bottom_pressure, deformation_up,
%                    geoid) and the passthrough 'none' reject Height
%                    (shLowLevel:kernelFactors:heightInvalid) - they
%                    have no radial law.
%   Outputs
%     kernel    (nmax+1,1) double  (zeros where the quantity carries no
%               information, e.g. n=1 for gravity_anomaly)
%     radialExp (nmax+1,1) double  the upward-continuation exponent p_n in
%               f_n(r) = kernel_n (R/r)^p_n, or EMPTY for a quantity that
%               has no radial law (a surface concept). This is the same
%               p_n the Height branch below applies, returned rather than
%               restated: shLowLevel.shSynthesisGradient needs it for
%               d/dr = -(p_n/r) f_n, and a second copy of these exponents
%               would be a fact written twice.
%     units     (1,1) string  the SI unit of the quantity ("" for the
%               dimensionless passthrough). Same reason as radialExp: the
%               unit belongs to the quantity, so it is returned from
%               where the quantity is defined rather than restated in
%               every bridge, plot label and export header. Consumed by
%               shCoefficients.toGrid.
%
%   Error identifiers
%     shLowLevel:kernelFactors:badQuantity
%         QUANTITY is not one of the supported functionals
%     shLowLevel:kernelFactors:heightInvalid
%         Height was given for a quantity that has no radial law
%     shLowLevel:kernelFactors:missingLoveNumbers
%         a mass quantity was asked for without kn (or without hn for
%         deformation_up); the toolbox never invents them
%     shLowLevel:kernelFactors:knTooShort
%         kn does not cover degrees 0..nmax
%     shLowLevel:kernelFactors:hnTooShort
%         hn does not cover degrees 0..nmax
%     shLowLevel:kernelFactors:badLoveNumbers
%         1+kn vanishes at some degree - the load kernel divides by it
%
%   Claude (Fable 5), 2026-08-07 (v2.3 same day); radialExp output
%   Claude (Opus 5), 2026-08-22 (v3.30.0).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    quantity {mustBeTextScalar}
    nmax (1,1) double {mustBeInteger, mustBeNonnegative}
    GM (1,1) double
    R (1,1) double
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("kernelFactors", ["kn" "hn"], varargin);
data = dataArguments_kernelFactors(dataPairs{:});
if ~isempty(data.kn)
    assert(numel(data.kn) >= nmax + 1, 'shLowLevel:kernelFactors:knTooShort', ...
        'kn has %d entries but degrees 0..%d need %d (kn(1) is degree 0).', ...
        numel(data.kn), nmax, nmax + 1);
    den = 1 + data.kn(1:nmax+1);
    kb = find(~isfinite(den) | den == 0, 1);
    assert(isempty(kb), 'shLowLevel:kernelFactors:badLoveNumbers', ...
        ['1+kn = %g at degree %d - the load kernel divides by it. ' ...
         '(A CM-frame set with k1 = -1 cannot be used below degree 2.)'], ...
        den(max(kb,1)), kb - 1);
end
if ~isempty(data.hn)
    assert(numel(data.hn) >= nmax + 1, 'shLowLevel:kernelFactors:hnTooShort', ...
        'hn has %d entries but degrees 0..%d need %d.', numel(data.hn), nmax, nmax + 1);
end

n = (0:nmax)';
needKn = @(q) assert(~isempty(data.kn), 'shLowLevel:kernelFactors:missingLoveNumbers', ...
    ['%s requires degree-dependent load Love numbers k''_n.\n' ...
     'Pass them explicitly via ''kn'', e.g. from a validated ' ...
     'PREM/Wahr(1998) table.'], q);
switch lower(char(quantity))
    case 'none'
        kernel = ones(nmax+1, 1);          % dimensionless passthrough
        units = "";
    case 'geoid'
        kernel = R * ones(nmax+1, 1);
        units = "m";
    case 'potential'
        kernel = (GM/R) * ones(nmax+1, 1);
        units = "m^2/s^2";
    case 'gravity_anomaly'
        kernel = (GM/R^2) * (n - 1);
        units = "m/s^2";
    case 'gravity_disturbance'
        kernel = (GM/R^2) * (n + 1);
        units = "m/s^2";
    case 'gravity_gradient_rr'
        kernel = (GM/R^3) * (n + 1) .* (n + 2);
        units = "1/s^2";
    case 'ewh'
        needKn('EWH');
        kernel = (R * opts.RhoEarth) / (3 * opts.RhoWater) ...
            * (2*n + 1) ./ (1 + data.kn(1:nmax+1));
        units = "m";
    case 'surface_density'
        needKn('surface_density');
        kernel = (R * opts.RhoEarth) / 3 ...
            * (2*n + 1) ./ (1 + data.kn(1:nmax+1));
        units = "kg/m^2";
    case 'bottom_pressure'
        needKn('bottom_pressure');
        kernel = (GM/R^2) * (R * opts.RhoEarth) / 3 ...
            * (2*n + 1) ./ (1 + data.kn(1:nmax+1));
        units = "Pa";
    case 'deformation_up'
        needKn('deformation_up');
        assert(~isempty(data.hn), 'shLowLevel:kernelFactors:missingLoveNumbers', ...
            ['deformation_up requires load Love numbers h''_n in ' ...
             'addition to k''_n. Pass them explicitly via ''hn''.']);
        kernel = R * data.hn(1:nmax+1) ./ (1 + data.kn(1:nmax+1));
        units = "m";
    otherwise
        error('shLowLevel:kernelFactors:badQuantity', 'Unknown quantity: %s', quantity);
end

% The radial law, stated ONCE. p_n is the exponent in
% f_n(r) = kernel_n (R/r)^p_n; empty marks a quantity that has no radial
% law at all, and for those Height and d/dr are undefined together - the
% same fact, so it must not be decided in two places (v3.30.0).
switch lower(char(quantity))
    case 'potential'
        radialExp = n + 1;
    case {'gravity_anomaly', 'gravity_disturbance'}
        radialExp = n + 2;
    case 'gravity_gradient_rr'
        radialExp = n + 3;
    otherwise
        radialExp = [];
end

if opts.Height > 0
    q = lower(char(quantity));
    if isempty(radialExp)
        error('shLowLevel:kernelFactors:heightInvalid', ...
            ['Height applies to potential-type quantities only ' ...
             '(potential, gravity_anomaly, gravity_disturbance, ' ...
             'gravity_gradient_rr); ''%s'' is a surface concept.'], q);
    end
    kernel = kernel .* (R/(R + opts.Height)).^radialExp;
end
end

function data = dataArguments_kernelFactors(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
end
end
