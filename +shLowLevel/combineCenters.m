function [tsComb, info] = combineCenters(tsCell, opts)
%COMBINECENTERS VCE-weighted combination of multi-center monthly series.
%
%   [TSCOMB, INFO] = shLowLevel.combineCenters({tsITSG, tsCSR, tsGFZ}) combines
%   monthly solutions from several processing centers into one series
%   with one variance factor per (center, month), estimated by Foerstner
%   variance-component iteration with PARTIAL REDUNDANCIES:
%
%       x^(t)      = ( sum_c w_c Nc^-1 )^-1 sum_c w_c Nc^-1 x_c(t)
%       s2_c(t)    = v_c' Nc^-1 v_c / r_c(t),  v_c = x_c - x^
%       r_c(t)     = P - tr( H * w_c Nc^-1 ),  H = (sum w Nc^-1)^-1
%
%   The redundancy term is essential: v_c is correlated with x^ and the
%   factors would otherwise be biased low (Python-validated: recovery of
%   known time-varying factors within statistical scatter; combined
%   field beats every single center). Per-center noise SHAPES Nc are the
%   empirical (order, C/S, parity) block covariances of each center's
%   own climatology residuals (shLowLevel.buildNoiseCov), TRACE-NORMALIZED to
%   mean unit variance so that s2_c(t) carries each center's absolute
%   noise power (comparable across centers; the combination weights are
%   invariant under the normalization) - all algebra runs block-wise,
%   O(sum p_b^3) per month.
%
%   Inputs
%     tsCell  1 x C cell of shSeries, equal nmax, >= 2 centers
%   Options
%     Tolerance (0.05)  [yr] epoch matching (centers date mid-months
%                       slightly differently)
%     AllowMissing (true)  months missing at some centers are combined
%                       from the available ones (weights renormalize);
%                       false: only fully-covered months are kept
%     Robust (false)    per-month factor = median over blocks of the
%                       unbiased block estimates q_b/r_b instead of the
%                       global ratio (outlier-month protection;
%                       Python-validated design)
%     MaxIter (6), Tol (1e-3)  VCE iteration control: Tol is the
%                       convergence tolerance (largest relative change of
%                       a variance factor). The rule of the toolbox: Tol
%                       is a convergence tolerance, Tolerance an epoch
%                       matching tolerance [yr]
%   Outputs
%     tsComb  shSeries  combined stacks on the reference epochs (first
%             center), sigmaCs/Ss = posterior sqrt(diag(H)) per month,
%             provenance in history; GM and R of the inputs (which must
%             agree), and their common ProductType ("unknown" when they
%             differ). Before v5.23.4 GM/R were shSeries' defaults and
%             ProductType was always "GSM"
%     info  (1,1) struct  fields
%           sigma2     (C x T) double   variance factors per centre and
%                      month, NaN where that centre has no solution (the
%                      name neqCombine and kalmanChain use)
%           w          (C x T) double   normalized 1/sigma2
%           s2         DEPRECATED since 10.6.0: use sigma2 (the same
%                      value); removed in 11.0.0
%           weights    DEPRECATED since 10.6.0: use w (the same value);
%                      removed in 11.0.0
%           redundancy (C x T) double   partial redundancy per centre
%           noRedundancy (C x T) logical  true where that centre had no
%                      redundancy in that month (it was the only centre,
%                      redundancy <= sqrt(eps)*P): its s2 there is not
%                      estimated but taken as its median s2 over the
%                      months with redundancy, so the month's sigma is at
%                      the neighbouring months' scale, not 0
%           interCenterCorr  (C x C) double  empirical residual
%                      correlation - the honesty diagnostic: VCE assumes
%                      independence, and GRACE centres share data and
%                      background models
%           nIter      (1,1) double   VCE iterations used
%           epochs     (T x 1) double   the combined epoch grid
%           centers    (1 x C) string   each input series' productType,
%                      in the row order of sigma2/w/redundancy
%           note       (1,:) char     what the combination actually did
%
%   Combine on GSM level BEFORE TN-14/TN-13 replacements (identical for
%   all centers - apply once afterwards). Common-mode errors (shared
%   K-band data, AOD1B, tides) are invisible to inter-center VCE: the
%   posterior sigmas are a lower bound (documented).
%
%   Error identifiers
%     shLowLevel:combineCenters:constantsMismatch
%         the series do not share GM and R - rescale them to one
%         reference first (shCoefficients.toReference, epoch by epoch)
%     shLowLevel:combineCenters:nmaxMismatch
%         the series do not all share the same nmax
%     shLowLevel:combineCenters:noCommonEpochs
%         no epochs matched across the centers within Tolerance
%     shLowLevel:combineCenters:tideMismatch
%         two centers state different tide systems (IERS 2010 eq. 6.13:
%         their C20 differ by the permanent tide, 4.2e-9). A center
%         stating none ("unknown" or "") passes; TSCOMB carries the one
%         system the others state
%     shLowLevel:combineCenters:tooFewCenters
%         fewer than 2 series were given
%
%   Claude (Fable 5), 2026-08-07 (v2.4).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    tsCell (1,:) cell
    opts.Tolerance (1,1) double = 0.05
    opts.AllowMissing (1,1) logical = true
    opts.Robust (1,1) logical = false
    opts.MaxIter (1,1) double {mustBeInteger, mustBePositive} = 6
    opts.Tol (1,1) double = 1e-3
end
C = numel(tsCell);
[nmax, tide, GM, R] = checkCenters(tsCell);
idx = shLowLevel.shIndex(nmax, Nmin = 0);
n1 = nmax + 1;

% ---- per-center noise shapes from own climatology residuals (static)
[Ni, rows, s2own] = noiseShapes(tsCell, idx);

% ---- epoch matching against the reference (center 1)
[epochs, J, have] = matchEpochs(tsCell, opts.Tolerance, opts.AllowMissing);
T = numel(epochs);

% ---- coefficient stacks in idx order
Xc = coefficientStacks(tsCell, J, have, idx);

% ---- VCE iteration, block-wise
s2 = ones(C, T); s2(~have) = NaN;
xh = zeros(idx.P, T);
Hd = zeros(idx.P, T);                                % posterior diag
red = nan(C, T);
% a centre alone in its month has no redundancy (r = 0, v = 0): its s2
% is not estimable there, and q/max(r,1) = 0 would collapse its sigma.
% It takes that centre's median s2 over its months WITH redundancy
% instead (its own climatology-residual variance if it has none).
noRed = false(C, T);
for it = 1:opts.MaxIter
    s2old = s2;
    for t = 1:T
        [s2(:, t), xh(:, t), Hd(:, t), red(:, t), noRed(:, t)] = vceMonth( ...
            Ni, rows, Xc, t, have(:, t), s2(:, t), idx.P, opts.Robust);
    end
    for c = 1:C
        if any(noRed(c, :))
            est = have(c, :) & ~noRed(c, :);
            if any(est)
                s2(c, noRed(c, :)) = median(s2(c, est));
            else
                s2(c, noRed(c, :)) = s2own(c);
            end
        end
    end
    dmax = max(abs(s2(:) ./ s2old(:) - 1), [], 'omitnan');
    if dmax < opts.Tol, break; end
end

% ---- inter-center residual correlation (honesty diagnostic)
icc = interCenterCorr(Xc, xh, have);

% ---- assemble combined series with posterior sigmas
Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
sCs = zeros(n1, n1, T); sSs = zeros(n1, n1, T);
for t = 1:T
    [Cs(:, :, t), Ss(:, :, t)] = shLowLevel.csFromVec(xh(:, t), idx);
    [sCs(:, :, t), sSs(:, :, t)] = shLowLevel.csFromVec(sqrt(max(Hd(:, t), 0)), idx);
end
names = strings(1, C);
for c = 1:C, names(c) = tsCell{c}.productType; end
pt = "unknown";
if all(names == names(1)), pt = names(1); end
tsComb = shSeries(Cs, Ss = Ss, Epochs = epochs, ProductType = pt, ...
    GM = GM, R = R, TideSystem = tide, ...
    SigmaCs = sCs, SigmaSs = sSs, History = sprintf( ...
    "combined from %d centers, per-(center,month) VCE (robust=%d, %d iters)", ...
    C, opts.Robust, it));
w = 1 ./ s2; w = w ./ sum(w, 1, 'omitnan');
info = struct('s2', s2, 'weights', w, 'redundancy', red, ...
    'noRedundancy', noRed, 'interCenterCorr', icc, 'nIter', it, 'epochs', epochs, ...
    'centers', names, 'note', ...
    ['common-mode errors (shared K-band, AOD1B, tides) are invisible ' ...
     'to inter-center VCE: posterior sigmas are a lower bound'], ...
    'sigma2', s2, 'w', w);
end

% ---------------------------------------------------------------- local
function [nmax, tide, GM, R] = checkCenters(tsCell)
%CHECKCENTERS refuse series that are not one field: count, nmax, tide system, GM and R.
C = numel(tsCell);
assert(C >= 2, 'shLowLevel:combineCenters:tooFewCenters', ...
    'Need at least 2 series (got %d).', C);
nmax = tsCell{1}.nmax;
for c = 2:C
    assert(tsCell{c}.nmax == nmax, 'shLowLevel:combineCenters:nmaxMismatch', ...
        'All series must share nmax (center 1: %d, center %d: %d).', ...
        nmax, c, tsCell{c}.nmax);
end
% two stated tide systems that differ are not the same field either:
% their C20 differ by the permanent tide (IERS 2010 eq. 6.13)
tide = "unknown"; tideFrom = 0;
for c = 1:C
    tc = lower(strtrim(tsCell{c}.tideSystem));
    if any(tc == ["", "unknown"]), continue, end
    if tideFrom == 0
        tide = tsCell{c}.tideSystem; tideFrom = c;
    elseif tc ~= lower(strtrim(tide))
        error('shLowLevel:combineCenters:tideMismatch', ...
            ['Center %d is "%s" and center %d is "%s": their C20 differ by ' ...
             'the permanent tide (IERS 2010 eq. 6.13). Convert one first.'], ...
            tideFrom, tide, c, tsCell{c}.tideSystem);
    end
end
% coefficients on different (GM, R) references are not the same field,
% so they cannot be averaged coefficient by coefficient
GM = tsCell{1}.GM; R = tsCell{1}.R;
for c = 2:C
    if tsCell{c}.GM ~= GM || tsCell{c}.R ~= R
        error('shLowLevel:combineCenters:constantsMismatch', ...
            ['Center %d has GM = %.10g, R = %.10g; center 1 has GM = ' ...
             '%.10g, R = %.10g. Rescale to one reference first.'], ...
            c, tsCell{c}.GM, tsCell{c}.R, GM, R);
    end
end
end

function [Ni, rows, s2own] = noiseShapes(tsCell, idx)
%NOISESHAPES each centre's inverted, trace-normalized noise blocks and its mean
%   residual variance, from its own climatology residuals.
C = numel(tsCell);
Ni = cell(C, 1); rows = []; nb = 0; s2own = zeros(C, 1);
for c = 1:C
    ts = tsCell{c};
    X = zeros(idx.P, ts.nEpochs);
    for t = 1:ts.nEpochs
        X(:, t) = shLowLevel.vecFromCS(ts.Cs(:, :, t), ts.Ss(:, :, t), idx);
    end
    if ts.nEpochs > 8
        [~, Xres] = shLowLevel.fitDeterministicModel(X, ts.epochs);
    else
        % too few epochs for the 6-parameter deterministic model: mean
        % removal only (avoids meaningless fits and the fewEpochs
        % warning; noise shapes from < 9 months are crude anyway)
        Xres = X - mean(X, 2);
    end
    Nc = shLowLevel.buildNoiseCov(Xres, idx, Assemble = 'blocks');
    if c == 1
        rows = Nc.blocks; nb = numel(rows);
    end
    % trace-normalize the shape (mean unit variance): the center's
    % ABSOLUTE noise power then lives in s2_c(t), making the factors
    % comparable across centers (weights w_c Nc^-1 are invariant under
    % this rescaling; v2.4.1, exposed by the recovery test).
    tr = 0;
    for b = 1:nb, tr = tr + trace(Nc.mats{b}); end
    scl = idx.P / tr;
    Ni{c} = cell(nb, 1);
    for b = 1:nb
        Ni{c}{b} = inv(Nc.mats{b} * scl);
    end
    s2own(c) = 1 / scl;                     % its mean residual variance
end
end

function [epochs, J, have] = matchEpochs(tsCell, tolerance, allowMissing)
%MATCHEPOCHS each centre's epoch index per reference epoch (centre 1), NaN where it has none.
C = numel(tsCell);
epochs = tsCell{1}.epochs;
T = numel(epochs);
J = nan(C, T);
J(1, :) = 1:T;
for c = 2:C
    for t = 1:T
        [dt, j] = min(abs(tsCell{c}.epochs - epochs(t)));
        if dt <= tolerance, J(c, t) = j; end
    end
end
have = ~isnan(J);
if ~allowMissing
    keep = all(have, 1);
    epochs = epochs(keep); J = J(:, keep); have = have(:, keep);
    T = numel(epochs);
end
assert(T >= 1, 'shLowLevel:combineCenters:noCommonEpochs', ...
    'No epochs matched across centers within %.3f yr.', tolerance);
end

function Xc = coefficientStacks(tsCell, J, have, idx)
%COEFFICIENTSTACKS each centre's coefficient vectors on the matched epochs, NaN where missing.
[C, T] = size(have);
Xc = cell(C, 1);
for c = 1:C
    Xc{c} = nan(idx.P, T);
    for t = 1:T
        if have(c, t)
            j = J(c, t);
            Xc{c}(:, t) = shLowLevel.vecFromCS(tsCell{c}.Cs(:, :, j), ...
                tsCell{c}.Ss(:, :, j), idx);
        end
    end
end
end

function [s2t, xt, Ht, redt, noRedt] = vceMonth(Ni, rows, Xc, t, haveT, s2t, P, robust)
%VCEMONTH one VCE step for month t: the block-wise combination, its posterior
%   diagonal, and each present centre's new factor and partial redundancy.
C = numel(haveT);
nb = numel(rows);
xt = zeros(P, 1);
Ht = zeros(P, 1);
redt = nan(C, 1);
noRedt = false(C, 1);
cs = find(haveT)';
qAll = zeros(C, 1); rAll = zeros(C, 1);
qB = nan(C, nb); rB = nan(C, nb);
for b = 1:nb
    rb = rows{b};
    Sw = zeros(numel(rb));
    for c = cs
        Sw = Sw + Ni{c}{b} / s2t(c);
    end
    Hb = inv(Sw);
    v = zeros(numel(rb), 1);
    for c = cs
        v = v + (Ni{c}{b} / s2t(c)) * Xc{c}(rb, t);
    end
    xb = Hb * v;
    xt(rb) = xb;
    Ht(rb) = diag(Hb);
    for c = cs
        vc = Xc{c}(rb, t) - xb;
        qB(c, b) = vc' * Ni{c}{b} * vc;
        rB(c, b) = numel(rb) - trace(Hb * Ni{c}{b}) / s2t(c);
    end
end
for c = cs
    qAll(c) = sum(qB(c, :));
    rAll(c) = sum(rB(c, :));
    if robust
        s2t(c) = median(qB(c, :) ./ max(rB(c, :), 1), 'omitnan');
    else
        s2t(c) = qAll(c) / max(rAll(c), 1);
    end
    % guard against exact zero ONLY - any absolute floor here
    % is a bug: with trace-normalized shapes the factors live at
    % the DATA variance scale (~1e-20 for Stokes residuals); a
    % 1e-12 floor clamped all centers to the same value and
    % returned exact 1:1:1 ratios (diagnosed via the recovery
    % test + Python reproduction, v2.4.1)
    s2t(c) = max(s2t(c), 1e-300);
    redt(c) = rAll(c);
    noRedt(c) = rAll(c) <= sqrt(eps) * P;
end
end

function icc = interCenterCorr(Xc, xh, have)
%INTERCENTERCORR empirical correlation of the centres' residuals to the combination.
C = numel(Xc);
[P, T] = size(xh);
V = nan(C, P * T);
for c = 1:C
    v = Xc{c} - xh; v(:, ~have(c, :)) = NaN;
    V(c, :) = v(:)';
end
icc = eye(C);
for a = 1:C
    for b2 = a+1:C
        ok = ~isnan(V(a, :)) & ~isnan(V(b2, :));
        if nnz(ok) > 10
            r = corrcoef(V(a, ok)', V(b2, ok)');
            icc(a, b2) = r(1, 2); icc(b2, a) = r(1, 2);
        end
    end
end
end
