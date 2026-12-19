function [up, north, east] = shSynthesisDeformation(C, S, R, latDeg, lonDeg, varargin)
%SHSYNTHESISDEFORMATION Elastic load deformation: up / north / east.
%
%   [UP, NORTH, EAST] = shLowLevel.shSynthesisDeformation(C, S, R, LAT, LON,
%       kn=..., hn=..., ln=...) synthesizes the three components of the
%   elastic surface deformation caused by the load expressed in the
%   (residual) Stokes coefficients C, S (Wahr et al. 1998; Kusche &
%   Schrama 2005 - the GRACE <-> GNSS loading comparison):
%
%     up    = R * sum  hn/(1+kn) * dC * Ybar
%     north = R * sum  ln/(1+kn) * dC * dYbar/dphi / R * R  (= tangential)
%     east  = R * sum  ln/(1+kn) * dC * (1/cos phi) * dYbar/dlambda
%
%   Vertical needs only a degree factor (also available as
%   Quantity="deformation_up" in shSynthesis); the horizontal components
%   need the exact spherical-harmonic gradient - dPbar/dphi comes from
%   shLowLevel.legendreALFDeriv (frozen validated identity), the longitude
%   derivative swaps and m-scales the trigonometric parts. Python-
%   validated point-wise against numerical gradients of the scalar
%   synthesis: north/east relative errors ~5e-10 (finite-difference
%   floor).
%
%   Inputs
%     C, S    (n1,n1) double        RESIDUAL Stokes coefficients (mean
%                                   field removed - deformation from the
%                                   static field is not meaningful)
%     R       (1,1) double [m]
%     latDeg  (1,nlat) double [deg] geocentric latitude
%     lonDeg  (1,nlon) double [deg] longitude
%
%   Options
%     kn (required) (>=n1,1) double  load Love numbers k'_n, degree 0 first
%     hn (required) (>=n1,1) double  load Love numbers h'_n, degree 0 first
%     ln (required) (>=n1,1) double  load Love numbers l'_n, degree 0 first
%     Nmin (1) (1,1) double  degrees below Nmin are zeroed (degree 0
%                  carries no deformation; include degree 1 ONLY if your
%                  coefficients carry geocenter motion in the CF frame
%                  consistently). shSynthesis defaults to 0; pass Nmin
%                  when comparing
%     Mode ("grid") string  "grid": nlat x nlon outer product; "points":
%                  equal-length LAT/LON vectors evaluated pairwise (GNSS
%                  stations)
%
%   Outputs
%     up, north, east  (nlat,nlon) double for Mode="grid", (np,1) for
%                      Mode="points"; vertical, north and east elastic
%                      deformation [m]. EAST is NaN at |lat| = 90, where
%                      the direction is undefined.
%
%   All Love numbers are user-supplied - never hardcoded. Ensure kn, hn,
%   ln come from the SAME loading model (e.g. one PREM table) and the
%   same (CE/CF) frame convention for degree 1.
%
%   Error identifiers
%     shLowLevel:shSynthesisDeformation:badInput
%         C and S differ in size, or Mode="points" got LAT and LON of
%         unequal length
%     shLowLevel:shSynthesisDeformation:badLoveNumbers
%         1+kn is zero or not finite at a degree >= Nmin - the factors
%         divide by it (a CM-frame set with k1 = -1 needs Nmin = 2)
%     shLowLevel:shSynthesisDeformation:missingLoveNumbers
%         kn, hn or ln is not given, or does not cover degrees 0..nmax
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    C double
    S double
    R (1,1) double {mustBePositive}
    latDeg (1,:) double
    lonDeg (1,:) double
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "shSynthesisDeformation", ["kn" "hn" "ln"], varargin);
data = dataArguments_shSynthesisDeformation(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
n1 = size(C, 1);
nmax = n1 - 1;
assert(isequal(size(C), size(S)), ...
    'shLowLevel:shSynthesisDeformation:badInput', ...
    'C and S must be equally sized square matrices.');
for fld = ["kn", "hn", "ln"]
    if ~isfield(opts, fld)
        error('shLowLevel:shSynthesisDeformation:missingLoveNumbers', ...
            ['Love numbers %s are required (kn, hn and ln, degrees ' ...
             '0..%d); none are assumed.'], fld, nmax);
    end
    v = opts.(fld);
    assert(numel(v) >= n1, ...
        'shLowLevel:shSynthesisDeformation:missingLoveNumbers', ...
        'Love numbers %s must cover degrees 0..%d (got %d values).', ...
        fld, nmax, numel(v));
end
pts = opts.Mode == "points";
if pts
    assert(numel(latDeg) == numel(lonDeg), ...
        'shLowLevel:shSynthesisDeformation:badInput', ...
        'Mode="points" needs equal-length LAT and LON.');
end

den = 1 + opts.kn(1:n1);
kb = find(~isfinite(den(:)) | den(:) == 0);
kb = kb(kb - 1 >= opts.Nmin);                    % degrees below Nmin are zeroed
if ~isempty(kb)
    error('shLowLevel:shSynthesisDeformation:badLoveNumbers', ...
        ['1+kn = %g at degree %d - the deformation factors divide by it. ' ...
         '(A CM-frame set with k1 = -1 needs Nmin = 2.)'], den(kb(1)), kb(1) - 1);
end
nn = (0:nmax)';
fU = R * opts.hn(1:n1) ./ (1 + opts.kn(1:n1));
fH = R * opts.ln(1:n1) ./ (1 + opts.kn(1:n1));
fU(1:min(opts.Nmin, n1)) = 0;
fH(1:min(opts.Nmin, n1)) = 0;
fU = fU(:); fH = fH(:);

KCu = fU .* C; KSu = fU .* S;
KCh = fH .* C; KSh = fH .* S;

latRad = deg2rad(latDeg(:)');
lonRad = deg2rad(lonDeg(:)');
nlat = numel(latRad); nlon = numel(lonRad);
[P, D] = shLowLevel.legendreALFDeriv(nmax, latRad);

m = (0:nmax)';
if pts
    up = zeros(nlat, 1); north = up; east = up;
    for k = 1:nlat
        Pk = P(:, :, k); Dk = D(:, :, k);
        cM = cos(m * lonRad(k)); sM = sin(m * lonRad(k));
        up(k)    = (sum(KCu .* Pk, 1) * cM) + (sum(KSu .* Pk, 1) * sM);
        north(k) = (sum(KCh .* Dk, 1) * cM) + (sum(KSh .* Dk, 1) * sM);
        cl = cos(latRad(k));
        if abs(cl) < 1e-12
            east(k) = NaN;
        else
            east(k) = ((sum(KCh .* Pk, 1) * (-m .* sM)) ...
                     + (sum(KSh .* Pk, 1) * ( m .* cM))) / cl;
        end
    end
else
    cosML = cos(m * lonRad);                        % (nmax+1) x nlon
    sinML = sin(m * lonRad);
    up = zeros(nlat, nlon); north = up; east = up;
    for k = 1:nlat
        Pk = P(:, :, k); Dk = D(:, :, k);
        Au = sum(KCu .* Pk, 1); Bu = sum(KSu .* Pk, 1);
        An = sum(KCh .* Dk, 1); Bn = sum(KSh .* Dk, 1);
        Ae = sum(KCh .* Pk, 1); Be = sum(KSh .* Pk, 1);
        up(k, :)    = Au * cosML + Bu * sinML;
        north(k, :) = An * cosML + Bn * sinML;
        cl = cos(latRad(k));
        if abs(cl) < 1e-12
            east(k, :) = NaN;
        else
            east(k, :) = (Ae * (-(m .* sinML)) + Be * (m .* cosML)) / cl;
        end
    end
end
end

function data = dataArguments_shSynthesisDeformation(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double
    data.hn double
    data.ln double
end
end
