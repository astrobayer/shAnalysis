function [F, algorithm, method] = leakageChain(choice, sz, latDeg, lonDeg, ...
    nmax, wFilt, GM, R)
%LEAKAGECHAIN The chain analysis -> filter -> synthesis as a function handle.
%   [F, ALGORITHM, METHOD] = leakageChain(CHOICE, SZ, LATDEG, LONDEG, NMAX,
%   WFILT, GM, R) returns F, the map a field of size SZ goes through when
%   the data were filtered: shLowLevel.shAnalysisGrid at NMAX, the filter
%   WFILT, shLowLevel.shSynthesis back onto the same grid. It is the one
%   place the toolbox builds that map: shLowLevel.leakageCorrect,
%   shLowLevel.gridScaling and shLowLevel.leakageDataDriven all call it
%   (HANDOVER.md, A17: one fact, one place).
%
%   CHOICE is the callers' Algorithm option:
%     "chain"     F runs analysis -> filter -> synthesis on every call,
%                 bitwise the form the three callers had before.
%     "operator"  F applies the same map as two matrix products per order,
%                 built once (leakageOperator below): its rounding is
%                 reordered, 4.7e-15 relative per application
%                 (tests/oracles/validate_leakage_operator.py). It needs a
%                 ring grid and a degree filter ([] or a weight vector of
%                 NMAX+1 values); otherwise F is [] and the CALLER raises
%                 its own noOperator identifier, naming METHOD.
%     "auto"      the operator where it applies and its factors fit 2 GB
%                 (about nmax 500 on 1001 rings), the chain otherwise. A
%                 W struct (DDK, designFilter) couples coefficients across
%                 degree and order, so it always keeps the chain.
%
%   Inputs
%     choice  (1,1) string  "auto" | "operator" | "chain"
%     sz      (1,2) double  [nLat nLon] of the fields F will take
%     latDeg  (1,nLat) double  geocentric latitudes [deg]
%     lonDeg  (1,nLon) double  longitudes [deg]
%     nmax    (1,1) double  degree of the intermediate analysis
%     wFilt   [] | (nmax+1,1) double | struct  the filter: none, degree
%             weights, or a W struct for shLowLevel.applyDDK
%     GM, R   (1,1) double  constants used identically on both sides, so
%             they cancel
%
%   Outputs
%     F          function handle | []  out = F(field), nLat x nLon; [] when
%                "operator" was asked for and cannot be built
%     algorithm  (1,1) string  "operator" | "chain" - the form F takes
%     method     (1,1) string  the method shAnalysisGrid chose for this
%                grid ("rings", ...), "" when it was not asked
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-12-04 (WP22, from leakageCorrect's v6.2.0 helpers).
method = "";
chain = @(field) applyChain(field, latDeg, lonDeg, nmax, wFilt, GM, R);
if choice == "chain"
    F = chain; algorithm = "chain";
    return
end
isVecFilter = isempty(wFilt) || (isnumeric(wFilt) && isvector(wFilt) ...
    && numel(wFilt) == nmax + 1);
if choice == "auto" && ~isVecFilter      % a W struct: no probe needed
    F = chain; algorithm = "chain";
    return
end
% shAnalysisGrid decides whether the grid is a ring grid - one authority
% for that, not a second test here (A17): analysing a zero field of the
% grid's size costs one call, raises the errors the chain would raise on
% its first application, and reports the method.
[~, ~, ai] = shLowLevel.shAnalysisGrid(zeros(sz), latDeg, lonDeg, nmax, ...
    GM = GM, R = R);
method = string(ai.method);
nlat = sz(1);
% the factors hold 2 * nlat * (nmax+1)(nmax+2)/2 doubles - the size of
% the Legendre array; beyond 2 GB (about nmax 500 on 1001 rings) "auto"
% keeps the chain
bytes = 8 * nlat * (nmax + 1) * (nmax + 2);
ok = method == "rings" && isVecFilter;
if choice == "operator" && ~ok
    F = []; algorithm = "operator";
    return
end
if ~ok || (choice == "auto" && bytes > 2e9)
    F = chain; algorithm = "chain";
    return
end
op = leakageOperator(latDeg, lonDeg, nmax, wFilt, GM, R);
F = @(field) applyOperator(op, field);
algorithm = "operator";
end

function out = applyChain(field, latDeg, lonDeg, nmax, wFilt, GM, R)
%APPLYCHAIN analysis -> filter -> synthesis, the operator the data saw.
%   GM and R must be the SAME on both sides: shAnalysisGrid converts a
%   quantity into Stokes coefficients using them, and shSynthesis
%   converts back. They therefore cancel exactly and the result does not
%   depend on their values - but mismatching them (or leaving synthesis
%   at GM = R = 1) scales the field by ~1e-7 and silently ruins the
%   iteration.
[C, S] = shLowLevel.shAnalysisGrid(field, latDeg, lonDeg, nmax, ...
    GM = GM, R = R);
if ~isempty(wFilt)
    if isstruct(wFilt)
        [C, S] = shLowLevel.applyDDK(C, S, wFilt);
    else
        C = C .* wFilt(:);
        S = S .* wFilt(:);
    end
end
out = shLowLevel.shSynthesis(C, S, GM, R, latDeg, lonDeg);
end

function op = leakageOperator(latDeg, lonDeg, nmax, wFilt, GM, R)
%LEAKAGEOPERATOR The chain analysis -> degree filter -> synthesis per order.
%   For a degree filter w_n the chain separates by order m: the Fourier
%   columns a_m, b_m of the grid along longitude go to
%       M_m = A_m diag(w) pinv(A_m),   A_m = P_m(lat) diag(kernel)
%   the least-squares analysis of shAnalysisGrid's rings method, the
%   filter, and shSynthesis' sum over degree, in one map that does not
%   depend on the field. Kept factored as A_m and
%   B_m = diag(w) R^-1 Q' (economy QR of A_m), the size of the Legendre
%   array, rather than the nlat x nlat product. Both sides use the
%   geoid kernel at GM and R, as applyChain does, so the constants
%   cancel exactly as there.
latRad = deg2rad(latDeg(:));
lonRad = deg2rad(lonDeg(:)).';
nlat = numel(latRad);
kernel = shLowLevel.kernelFactors('geoid', nmax, GM, R);
kernel = kernel(:);
if isempty(wFilt)
    w = ones(nmax + 1, 1);
else
    w = wFilt(:);
end
P = shLowLevel.legendreALF(nmax, latRad);
op.A = cell(nmax + 1, 1);
op.B = cell(nmax + 1, 1);
for m = 0:nmax
    nn = (m:nmax).';
    A = reshape(P(nn+1, m+1, :), numel(nn), nlat).' .* kernel(nn+1).';
    est = kernel(nn+1) ~= 0;               % degrees the analysis solves
    Ae = A(:, est);
    if isempty(Ae)
        op.A{m+1} = zeros(nlat, 0);
        op.B{m+1} = zeros(0, nlat);
        continue
    end
    [Q, Rq] = qr(Ae, 0);
    op.A{m+1} = Ae;
    op.B{m+1} = w(nn(est)+1) .* (Rq \ Q.');
end
op.nmax = nmax;
op.phase = exp(-1i * (0:nmax) * lonRad(1));
op.cosM = cos((0:nmax).' * lonRad);
op.sinM = sin((0:nmax).' * lonRad);
end

function out = applyOperator(op, field)
%APPLYOPERATOR F(field) through the per-order factors of leakageOperator.
%   The Fourier columns follow shAnalysisGrid's rings method exactly
%   (fft / nlon, phase to the first longitude, a_0 = Re, a_m = 2 Re,
%   b_m = -2 Im); the synthesis is the trigonometric sum shSynthesis
%   evaluates.
nlon = size(field, 2);
G = fft(field, [], 2) / nlon;
Gm = G(:, 1:op.nmax+1) .* op.phase;
a = 2 * real(Gm);
a(:, 1) = real(Gm(:, 1));
b = -2 * imag(Gm);
b(:, 1) = 0;
for m = 0:op.nmax
    X = op.A{m+1} * (op.B{m+1} * [a(:, m+1), b(:, m+1)]);
    if isempty(X)
        X = zeros(size(field, 1), 2);
    end
    a(:, m+1) = X(:, 1);
    b(:, m+1) = X(:, 2);
end
out = a * op.cosM + b * op.sinM;
end
