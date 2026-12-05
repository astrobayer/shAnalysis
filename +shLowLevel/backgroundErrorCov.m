function [C, info] = backgroundErrorCov(tsA, tsB, opts)
%BACKGROUNDERRORCOV Background-model error covariance from two releases.
%
%   C = shLowLevel.backgroundErrorCov(TSA, TSB) estimates the covariance
%   of the error of a background model - AOD1B, an ocean tide model, any
%   product a GRACE solution has had removed and whose error is not in the
%   solution's formal covariance - from two releases or two models of it,
%   TSA and TSB, at their common epochs. The difference d_t = a_t - b_t
%   holds the two errors and none of the signal; with the mean removed
%   and the two errors independent and of equal size,
%       E[d d'] = 2 C,   so   C = Split * S_d,   Split = 1/2,
%   S_d the sample covariance of the differences (divisor T - 1; T with
%   RemoveMean = false, where no mean is estimated). The two series must
%   share GM and R, hold only finite coefficients, and pair one-to-one: an
%   epoch of either within Tolerance of two of the other is refused. Add C
%   to the observations' noise covariance - shLowLevel.regionalKalman's
%   AddNoiseCov does that at every epoch.
%
%   What it is and is not: an L2 estimate from release
%   differences. Two releases that share part of their error see only
%   the part they do not share - with correlation rho the estimate is
%   (1 - rho) C (validated) - and an error both releases make alike is
%   invisible to it; the full answer is an inversion of the L1B
%   instrument data together with the background models (the approach
%   of the HB-STAR project), which is not this toolbox's. Split = 1 when TSB is a reference much
%   better than TSA.
%
%   Validated in tools/dev/validate_background_error.py: with 4000 epochs
%   the full estimate is within 0.064 (relative Frobenius) of the true
%   covariance and its diagonal within 5.0% (CLAIM 1, bounds 3 sqrt(P/T)
%   and 3 sqrt(2/T)); the degree form is unbiased for an isotropic error
%   (CLAIM 2); a shared error of correlation 0.5 gives 0.501 of the truth
%   (CLAIM 3); and in a closed loop (Lmax 12, VAR(1), 60 epochs, a
%   background error four times the formal variance at degrees 2-4, 20
%   seeds) a filter that knows only the formal noise is overconfident,
%   pooled z-rms 1.378, while formal + C from 60 months of release
%   differences gives 0.973 and the lower error in 20 of 20 seeds
%   (CLAIM 4).
%
%   Inputs
%     tsA  (1,1) shSeries  one release or model of the background product
%     tsB  (1,1) shSeries  the other, same nmax
%
%   Options
%     Structure ("full")  "full" | "diagonal" | "degree"   the estimate:
%                    S_d itself; its diagonal; or per degree the mean of
%                    the diagonal over all orders, C and S (isotropic)
%     Split (0.5)    (1,1) double  the share of the difference variance
%                    given to one product: 1/2 for two equally good
%                    independent ones, 1 for TSB a much better reference
%     Shrinkage (0)  (1,1) double in [0, 1]  (1 - Shrinkage) C +
%                    Shrinkage diag(C), for a full estimate from few
%                    epochs (the convex blend, as in buildNoiseCov)
%     Shrink (unset)  DEPRECATED since 10.5.0: use Shrinkage; removed in 11.0.0.
%     RemoveMean (true)  (1,1) logical  remove the mean difference (a
%                    systematic offset is not an error covariance)
%     Nmin (2)       (1,1) double  the first degree of the index
%     Tolerance (0.5/365.25)  (1,1) double  max |epoch difference| [yr]
%                    for two epochs to be one
%
%   Outputs
%     C     (P,P) double  the covariance in shLowLevel.shIndex(nmax, Nmin =
%           Nmin) order, symmetric
%     info  (1,1) struct  fields
%           nEpochs    (1,1) double  common epochs used
%           epochs     (T,1) double  their epochs (TSA's) [decimal years]
%           structure  (1,1) string  the Structure option
%           rank       (1,1) double  rank of C: of the T differences for
%                      "full" without Shrinkage (at most T - 1 with the mean
%                      removed), else the number of positive diagonal
%                      elements
%           degreeRMS  (nmax+1,1) double  per degree the RMS of the
%                      estimated error over the degree's coefficients,
%                      sqrt(mean diag C); NaN below Nmin
%           meanDiff   (P,1) double  the mean difference removed (zeros
%                      with RemoveMean = false)
%
%   Example
%     % two AOD1B releases' monthly means, as shSeries, same months
%     C = shLowLevel.backgroundErrorCov(tsAODrl06, tsAODrl07, Shrinkage = 0.1);
%     [tsK, out] = ts.regionalKalman(B, ModelSeries = tsm, AddNoiseCov = C);
%
%   Error identifiers
%     shLowLevel:backgroundErrorCov:badSeries
%         TSA or TSB is not an shSeries, or their nmax differ
%     shLowLevel:backgroundErrorCov:tooFewEpochs
%         fewer than 3 epochs are common to the two series
%     shLowLevel:backgroundErrorCov:constantsMismatch
%         the two series' GM or R differ (relative 1e-9)
%     shLowLevel:backgroundErrorCov:nonFinite
%         a series holds NaN or Inf coefficients
%     shLowLevel:backgroundErrorCov:ambiguousEpochs
%         an epoch of one series lies within Tolerance of two of the other
%     shLowLevel:backgroundErrorCov:deprecatedName
%         warning - Shrink was given; its value is used as Shrinkage,
%         which replaces it
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-06 (WP9 9i; input checks, divisor and rank 2026-11-12).
arguments
    tsA
    tsB
    opts.Structure (1,1) string {mustBeMember(opts.Structure, ["full", "diagonal", "degree"])} = "full"
    opts.Split (1,1) double {mustBePositive} = 0.5
    opts.Shrinkage (1,1) double {mustBeInRange(opts.Shrinkage, 0, 1)} = 0
    opts.RemoveMean (1,1) logical = true
    opts.Nmin (1,1) double {mustBeInteger, mustBeNonnegative} = 2
    opts.Tolerance (1,1) double {mustBePositive} = 0.5/365.25
    opts.Shrink (1,1) double {mustBeInRange(opts.Shrink, 0, 1)}
end
if isfield(opts, 'Shrink')
    warning('shLowLevel:backgroundErrorCov:deprecatedName', ...
        ['Shrink is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass Shrinkage instead.']);
    opts.Shrinkage = opts.Shrink;
end
checkSeries(tsA, tsB);
L = tsA.nmax;
idx = shLowLevel.shIndex(L, Nmin = opts.Nmin);
ea = tsA.epochs(:);
eb = tsB.epochs(:);
[ka, kb] = matchEpochs(ea, eb, opts.Tolerance);
T = numel(ka);
if T < 3
    error('shLowLevel:backgroundErrorCov:tooFewEpochs', ...
        'The two series share %d epochs within Tolerance; at least 3 are needed.', T);
end
D = zeros(idx.P, T);
for t = 1:T
    D(:, t) = shLowLevel.vecFromCS(tsA.Cs(:, :, ka(t)), tsA.Ss(:, :, ka(t)), idx) ...
        - shLowLevel.vecFromCS(tsB.Cs(:, :, kb(t)), tsB.Ss(:, :, kb(t)), idx);
end
mu = zeros(idx.P, 1);
dof = T;                                        % no mean estimated
if opts.RemoveMean
    mu = mean(D, 2);
    D = D - mu;
    dof = T - 1;
end
C = opts.Split * (D * D.') / dof;
switch opts.Structure
    case "diagonal"
        C = diag(diag(C));
    case "degree"
        v = diag(C);
        for n = opts.Nmin:L
            sel = idx.n == n;
            v(sel) = mean(v(sel));
        end
        C = diag(v);
end
if opts.Shrinkage > 0
    C = (1 - opts.Shrinkage) * C + opts.Shrinkage * diag(diag(C));
end
C = (C + C.') / 2;
dr = NaN(L + 1, 1);
v = diag(C);
for n = opts.Nmin:L
    dr(n + 1) = sqrt(mean(v(idx.n == n)));
end
if opts.Structure == "full" && opts.Shrinkage == 0
    rk = rank(D);                               % P x T, no P x P SVD
else
    rk = nnz(diag(C) > 0);                      % diagonal or shrunk: the diagonal decides
end
info = struct('nEpochs', T, 'epochs', ea(ka), 'structure', opts.Structure, ...
    'rank', rk, 'degreeRMS', dr, 'meanDiff', mu);
end

% ---------------------------------------------------------------- local
function checkSeries(tsA, tsB)
%CHECKSERIES refuse two series that are not one shSeries each, of one nmax, GM and R,
%   with finite coefficients.
if ~(isa(tsA, 'shSeries') && isscalar(tsA) && isa(tsB, 'shSeries') && isscalar(tsB))
    error('shLowLevel:backgroundErrorCov:badSeries', ...
        'TSA and TSB must each be one shSeries.');
end
if tsA.nmax ~= tsB.nmax
    error('shLowLevel:backgroundErrorCov:badSeries', ...
        'The two series reach degree %d and %d; truncate to one nmax first.', ...
        tsA.nmax, tsB.nmax);
end
if abs(tsA.GM - tsB.GM) > 1e-9 * tsA.GM || abs(tsA.R - tsB.R) > 1e-9 * tsA.R
    error('shLowLevel:backgroundErrorCov:constantsMismatch', ...
        ['GM and R differ (%.10g, %.10g against %.10g, %.10g): rescale one ' ...
         'series to the other first, or the difference carries signal.'], ...
        tsA.GM, tsA.R, tsB.GM, tsB.R);
end
if ~all(isfinite(tsA.Cs(:))) || ~all(isfinite(tsA.Ss(:))) || ...
        ~all(isfinite(tsB.Cs(:))) || ~all(isfinite(tsB.Ss(:)))
    error('shLowLevel:backgroundErrorCov:nonFinite', ...
        'A series holds NaN or Inf coefficients; drop or fill those epochs first.');
end
end

function [ka, kb] = matchEpochs(ea, eb, tolerance)
%MATCHEPOCHS the one-to-one pairs (ka, kb) of epochs within tolerance; refuses an
%   epoch of either series near two of the other.
ka = [];
kb = [];
for k = 1:numel(ea)
    near = find(abs(eb - ea(k)) <= tolerance);
    if numel(near) > 1
        error('shLowLevel:backgroundErrorCov:ambiguousEpochs', ...
            '%d epochs of TSB lie within Tolerance of TSA''s epoch %.4f.', ...
            numel(near), ea(k));
    end
    if isscalar(near)
        ka(end + 1, 1) = k; %#ok<AGROW>
        kb(end + 1, 1) = near; %#ok<AGROW>
    end
end
if numel(unique(kb)) < numel(kb)
    error('shLowLevel:backgroundErrorCov:ambiguousEpochs', ...
        'An epoch of TSB lies within Tolerance of two epochs of TSA.');
end
end
