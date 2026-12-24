function [T, info] = degreeToRanging(n, r, separation, GM, R)
%DEGREETORANGING Size of one degree of the field in the ranging of a satellite pair.
%
%   T = shLowLevel.degreeToRanging(N, RSAT, SEPARATION, GM, R) returns, per
%   degree, the factors that turn a geoid height amplitude [m] (per degree,
%   as in the degAmplitude of shLowLevel.shDegreeRMS) into the RMS it causes
%   along the orbit of two satellites following each other: in the range, the
%   range-rate and the range acceleration. It answers whether a difference
%   between two fields, or a formal error, is above the noise of the ranging.
%
%   Derivation. The energy integral of the pair, linearised for a small
%   disturbing potential V and near-equal velocities of size v, is
%       v drho/dt = V(leading) - V(trailing).
%   A field of degree n with the geoid amplitude d_n has at the radius RSAT
%   the RMS potential (GM/R^2) (R/RSAT)^(n+1) d_n over the sphere; the RMS of
%   its difference between two points an angle psi apart is that times
%   sqrt(2 (1 - P_n(cos psi))), by the addition theorem. Hence
%       rangeRate(n) = (GM/R^2)/v (R/RSAT)^(n+1) sqrt(2 (1 - P_n(cos psi))),
%   v = sqrt(GM/RSAT), psi = 2 asin(SEPARATION/(2 RSAT)), P_n the Legendre
%   polynomial. Degree n reaches up to n cycles per revolution, f_n = n/T_rev;
%   the range and the range acceleration are taken at that frequency,
%       range = rangeRate/(2 pi f_n),   rangeAcceleration = rangeRate 2 pi f_n.
%
%   Inputs
%     n           (:,1) double  degrees, integers >= 1
%     r           (1,1) double  orbit radius RSAT [m], > R
%     separation  (1,1) double  distance of the satellites [m]
%     GM, R       (1,1) double  [m^3/s^2], [m]
%
%   Outputs
%     T     (numel(n),4) table  degree, range [m/m], rangeRate [(m/s)/m],
%           rangeAcceleration [(m/s^2)/m]
%     info  (1,1) struct  velocity [m/s], period [s] (the revolution),
%           angle [rad] (psi), frequency (numel(n),1) [Hz], n/period
%
%   Accuracy. The factor of the potential difference is exact (the addition
%   theorem). The energy integral is an approximation: against the partials
%   of the variational equations for GRACE-FO (2020-01-05, r = 6873.7 km,
%   183 km apart, a monthly solution's corrections, initial states and
%   accelerometer calibration estimated) the range-rate RMS above 3 cycles per
%   revolution is 0.95 of T's, median over the degrees 10 to 96. Below that
%   the orbit's own response adds up to several times more, mostly at the
%   resonant orders. The range and the acceleration use one frequency for the
%   whole degree: its upper end, where the degrees up to about 30 have most of
%   their power; higher degrees spread over 0..n cycles per revolution, so
%   their range is larger and their acceleration smaller than T says.
%
%   Error identifiers
%     shLowLevel:degreeToRanging:badDegree
%         a degree is not an integer >= 1
%     shLowLevel:degreeToRanging:badGeometry
%         RSAT is not above R, or SEPARATION is not in (0, 2 RSAT)
%
%   The derivation step by step and a worked example: doc degreeToRanging.
%
%   See also shLowLevel.shDegreeRMS, shLowLevel.kernelFactors.
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.6), 2026-12-24.

arguments
    n (:,1) double
    r (1,1) double {mustBeFinite}
    separation (1,1) double {mustBeFinite}
    GM (1,1) double {mustBePositive, mustBeFinite}
    R (1,1) double {mustBePositive, mustBeFinite}
end
if any(~isfinite(n) | n < 1 | n ~= round(n))
    error('shLowLevel:degreeToRanging:badDegree', 'The degrees must be integers >= 1.');
end
if r <= R || separation <= 0 || separation >= 2 * r
    error('shLowLevel:degreeToRanging:badGeometry', ...
        'The orbit radius must exceed R and the separation lie between 0 and 2 r.');
end
velocity = sqrt(GM / r);
period = 2 * pi * sqrt(r^3 / GM);
psi = 2 * asin(separation / (2 * r));

% 1 - P_n(cos psi) by the recursion of the difference itself, D_n = 1 - P_n: the terms of
% order one are gone, so nothing cancels for a small angle
nmax = max([n; 1]);
D = zeros(nmax + 1, 1);
c = 2 * sin(psi / 2)^2;                                  % 1 - cos psi
D(2) = c;
for k = 2:nmax
    D(k + 1) = ((2 * k - 1) * (D(k) + c - c * D(k)) - (k - 1) * D(k - 1)) / k;
end
rangeRate = (GM / R^2) / velocity * (R / r).^(n + 1) .* sqrt(2 * D(n + 1));
frequency = n / period;
omega = 2 * pi * frequency;
T = table(n, rangeRate ./ omega, rangeRate, rangeRate .* omega, ...
    'VariableNames', {'degree', 'range', 'rangeRate', 'rangeAcceleration'});
info = struct('velocity', velocity, 'period', period, 'angle', psi, 'frequency', frequency);
end
