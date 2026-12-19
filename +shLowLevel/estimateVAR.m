function model = estimateVAR(X, varargin)
%ESTIMATEVAR Empirical VAR(p) process model from an SH state series.
%
%   MODEL = shLowLevel.estimateVAR(X) estimates the stochastic process
%   model of Kurtenbach (2012) from a centred state realization:
%   the vector autoregressive model
%       x_t = Phi_1 x_{t-1} + ... + Phi_p x_{t-p} + w,  w ~ N(0, Q)
%   determined by the Yule-Walker equations from the empirical
%   (cross-)covariances Sigma(h) = 1/(T-h) sum x_i x_{i-h}' of the
%   series (Kvas 2019, Sec. 2.4). For Order = 1 this is EXACTLY the
%   closed form of Kurtenbach (2012), eqs. (3.84)-(3.85):
%       Phi_1 = Sigma(1) Sigma(0)^-1,  Q = Sigma(0) - Phi_1 Sigma(0) Phi_1'
%   (unit-tested against it; Kurtenbach writes B for Phi_1). The realization X is typically a
%   geophysical model series (AOD1B/GAX, ESA ESM, hydrology) reduced
%   by mean, trend and (semi-)annual cycle - shSeries.climatology does
%   that reduction; the state ordering is shLowLevel.shIndex.
%
%   The model drives shLowLevel.kalmanFilter / rtsSmoother: with the
%   stationary initialization used there, filtering + smoothing is
%   identical to the joint least-squares adjustment over all epochs
%   (Kvas 2019, Sec. 2.3).
%
%   Inputs
%     X  (P x T) double  centred state realization, one shIndex-ordered
%        coefficient vector per column; T epochs at the target sampling
%        (daily model output for daily solutions)
%
%   Options
%     Order (1)     (1 x 1) VAR order p >= 1. Kurtenbach: 1. Higher
%                   orders capture longer temporal correlation (Kvas)
%                   at p-fold state dimension in the filter.
%     Shrink (0)    (1 x 1) diagonal loading factor: Sigma(0) +
%                   Shrink * trace(Sigma(0))/P * I. Stabilizes the
%                   Yule-Walker solve when T is not >> P.
%     Sigma0Add ([])  (P x P) or (P x 1) double  a covariance added to
%                   Sigma(0) only, after Shrink and before CondFun: a
%                   temporally uncorrelated part of the process - the
%                   isotropic ground noise of Kurtenbach (2012, Sec. 4.3.5
%                   and 5.2), which changes the dynamics Phi_k as well as Q
%                   because Sigma(0) changes. A vector is a diagonal.
%                   Shrink is the special case s*trace(Sigma(0))/P * I
%                   (bitwise: testEstimateVARSigma0AddGeneralisesShrink).
%     Structure ("full")  coupling structure of the estimate:
%            "full"       dense Yule-Walker solve (Kurtenbach/Kvas) -
%                         needs T >> P; the right choice for daily
%                         sampling with conditioned covariances
%            "diagonal"   independent per-coefficient AR(p): Phi_k and
%                         Q diagonal - no tuning, immune to short
%                         samples
%            "orderblock" block-diagonal per (order m, C/S) block:
%                         couples coefficients within an order, none
%                         across - the structured middle ground;
%                         requires Blocks
%            MEASURED on the live ITSG monthly series through THIS
%            estimator (n40, T = 257, 36-month holdout, one-step RMS,
%            2026-08-18): climatology-only 4.245e-12; "full" at weak
%            shrink WORSE (4.613e-12 - overfit at T ~ 0.13 P);
%            "diagonal" 3.348e-12 (radius 0.93); "orderblock" with
%            Shrink=1e-2 best at 3.268e-12 (radius 0.96). For monthly
%            series prefer "orderblock" (blocks per (m, C/S) from
%            shIndex) or "diagonal"; "full" remains the default for
%            the daily regime the Kalman module targets.
%     Blocks ({})  cell of index vectors partitioning 1:P, required
%            for Structure="orderblock" - e.g. from shIndex:
%            one block per (m, C/S) pair
%     CondFun ([])  function handle C -> C applied to every Sigma(h)
%                   before the solve, for covariance conditioning a la
%                   Kvas Sec. 2.4: land/ocean block masking and the
%                   distance-dependent correlation taper exp(-psi/psi0)
%                   (his eq. 2.120), built by the caller in the spatial
%                   domain. [] leaves the covariances untouched.
%
%   Outputs
%     model  (1,1) struct  the process model, fields
%            Phi     (1 x p) cell of (P x P) double  coefficient matrices
%            Q       (P x P) double  symmetric PSD process-noise
%                    covariance
%            Sigma0  (P x P) double  empirical auto-covariance Sigma(0):
%                    the stationary state covariance, and the filter's
%                    initial covariance for Order 1
%            SigmaCompanion  (pP x pP) double  stationary covariance of
%                    the companion state [x_t; ...; x_(t-p+1)]: the
%                    block-Toeplitz matrix with block (i, j) = Sigma(j-i)
%                    (masked to the Structure's blocks), which a
%                    Yule-Walker fit reproduces, so S = Bc S Bc' + Qc
%                    holds (measured residual 1e-16 relative, VAR(2)),
%                    Bc = [Phi_1 ... Phi_p; I 0] the companion matrix and
%                    Qc = blkdiag(Q, 0).
%                    The filter's initial covariance for Order > 1;
%                    equal to Sigma0 for Order 1
%            order   (1,1) double   the VAR order p
%            P       (1,1) double   state dimension
%            specRadius (1,1) double  spectral radius of the companion
%                    matrix; < 1 is stable, and anything else raises a
%                    warning because filtering an unstable model diverges
%                    over long gaps
%
%   Example
%     [~, resid] = tsModel.climatology;              % reduce long-term parts
%     idx = shLowLevel.shIndex(tsModel.nmax);
%     X = zeros(idx.P, resid.nEpochs);
%     for k = 1:resid.nEpochs
%         g = resid.at(k);
%         X(:, k) = shLowLevel.vecFromCS(g.C, g.S, idx);
%     end
%     model = shLowLevel.estimateVAR(X, Order=1);
%
%   Error identifiers
%     shLowLevel:estimateVAR:badBlocks
%         Blocks do not partition 1:P exactly
%     shLowLevel:estimateVAR:badSigma0Add
%         Sigma0Add is neither P x P nor a P-vector
%     shLowLevel:estimateVAR:needBlocks
%         Structure="orderblock" without Blocks
%     shLowLevel:estimateVAR:notFinite
%         X holds a NaN or Inf (gap epochs are not handled here)
%     shLowLevel:estimateVAR:shortSeries
%         warning - T < 3P with Structure="full" and no shrinkage: the
%         empirical covariance is rank deficient
%     shLowLevel:estimateVAR:tooShort
%         fewer than Order + 2 epochs
%     shLowLevel:estimateVAR:unstable
%         warning - the companion spectral radius is >= 1, so the
%         estimated process does not decay
%     shLowLevel:estimateVAR:zeroVariance
%         a state has zero variance in Sigma(0) after Shrink, Sigma0Add
%         and CondFun - an all-zero row of X, which makes the Yule-Walker
%         solve singular; drop that coefficient from the state or use
%         Shrink > 0
%
%   References
%     Kurtenbach, E. (2012), Entwicklung eines Kalman-Filters zur
%       Bestimmung kurzzeitiger Variationen des Erdschwerefeldes aus Daten
%       der Satellitenmission GRACE, DGK C-683, Sec. 3.2.
%     Kvas, A. (2019), Estimation of high-frequency mass variations from
%       satellite data in near real-time, PhD thesis, TU Graz
%       (Verlag der TU Graz 2020, doi:10.3217/978-3-85125-771-7), Secs. 2.3-2.4.
%     Luetkepohl, H. (2005), New introduction to multiple time series
%       analysis, Springer.
%
%   Numerics pre-validated in Python (tests/oracles/validate_kalman.py);
%   Order > 1 against tests/oracles/validate_regional_adaptive.py CLAIM 4.
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-17, 20:10 UTC.
%   Yule-Walker block order corrected: Claude (Opus 5.5), 2026-10-21 (A35).

arguments
    X (:,:) double {mustBeNonempty}
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "estimateVAR", ["CondFun" "Blocks" "Sigma0Add"], varargin);
data = dataArguments_estimateVAR(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
if ~all(isfinite(X), 'all')
    error('shLowLevel:estimateVAR:notFinite', ...
        'X holds NaN or Inf (state rows %s) - drop or fill gap epochs first.', ...
        mat2str(find(any(~isfinite(X), 2))'));
end
[P, T] = size(X);
p = opts.Order;
if T <= p + 1
    error('shLowLevel:estimateVAR:tooShort', ...
        'Need T > Order + 1 epochs (got T = %d, Order = %d).', T, p);
end
if T < 3 * P && opts.Shrink == 0 && opts.Structure == "full"
    warning('shLowLevel:estimateVAR:shortSeries', ...
        ['T = %d epochs for P = %d parameters: the empirical covariance ' ...
         'is poorly conditioned. Consider Shrink > 0 or CondFun.'], T, P);
end

% ---- empirical (cross-)covariances Sigma(0..p) (Kurtenbach 3.82/3.83)
Sig = empiricalCovariances(X, p, opts);

% ---- Yule-Walker solve, per structure. "full" is the dense original;
%      "diagonal"/"orderblock" run the SAME solve on 1 x 1 / block
%      submatrices of the Sigma(h), which is exact when the true
%      process is (block-)decoupled and a strong regularizer when it
%      is not (measured on the live monthly series - see help).
blocks = solveBlocks(opts.Structure, opts.Blocks, P);
[Phi, Q] = yuleWalker(Sig, blocks, p, P);
PhiAll = [Phi{:}];

% ---- stability diagnostic on the companion matrix
B = zeros(p * P);
B(1:P, :) = PhiAll;
if p > 1
    B(P+1:end, 1:(p-1)*P) = eye((p-1)*P);
end
specRadius = max(abs(eig(B)));
if specRadius >= 1
    warning('shLowLevel:estimateVAR:unstable', ...
        ['Companion spectral radius %.4f >= 1: the estimated process is ' ...
         'not stationary. Filtering will diverge over long gaps - reduce ' ...
         'the state dimension, increase Shrink, or condition with CondFun.'], ...
        specRadius);
end

Sig0 = (Sig{1} + Sig{1}.') / 2;
M = [];
if opts.Structure ~= "full"
    M = zeros(P);
    for b = 1:numel(blocks), M(blocks{b}, blocks{b}) = 1; end
    Sig0 = Sig0 .* M;    % structure-consistent: B Sig0 B' + Q ~ Sig0
end

% ---- stationary covariance of the companion state [x_t; ...; x_(t-p+1)]
Sc = companionCovariance(Sig, Sig0, M, p, P);
model = struct('Phi', {Phi}, 'Q', Q, 'Sigma0', Sig0, ...
    'SigmaCompanion', Sc, 'order', p, 'P', P, 'specRadius', specRadius);
end

% ---------------------------------------------------------------- local
function Sig = empiricalCovariances(X, p, opts)
%EMPIRICALCOVARIANCES Sigma(0..p) of X with Shrink, Sigma0Add and CondFun applied;
%   refuses a state of zero variance.
[P, T] = size(X);
Sig = cell(1, p + 1);
Sig{1} = (X * X.') / T;
for h = 1:p
    Sig{h+1} = (X(:, 1+h:end) * X(:, 1:end-h).') / (T - h);
end
if opts.Shrink > 0
    Sig{1} = Sig{1} + opts.Shrink * trace(Sig{1}) / P * eye(P);
end
if ~isempty(opts.Sigma0Add)
    G = opts.Sigma0Add;
    if isvector(G) && numel(G) == P
        G = diag(G(:));
    end
    if ~isequal(size(G), [P P])
        error('shLowLevel:estimateVAR:badSigma0Add', ...
            'Sigma0Add must be %d x %d or %d x 1; it is %s.', P, P, P, ...
            mat2str(size(opts.Sigma0Add)));
    end
    Sig{1} = Sig{1} + G;
end
if ~isempty(opts.CondFun)
    for h = 1:p + 1
        Sig{h} = opts.CondFun(Sig{h});
    end
end

zv = find(~(diag(Sig{1}) > 0));
if ~isempty(zv)
    error('shLowLevel:estimateVAR:zeroVariance', ...
        ['State(s) %s have zero variance in Sigma(0) (an all-zero row of ' ...
         'X): the Yule-Walker solve is singular. Drop them from the ' ...
         'state or use Shrink > 0.'], mat2str(zv(:)'));
end
end

function blocks = solveBlocks(structure, userBlocks, P)
%SOLVEBLOCKS the index blocks the Yule-Walker solve runs on, for Structure.
switch structure
    case "full"
        blocks = {1:P};
    case "diagonal"
        blocks = num2cell(1:P);
    case "orderblock"
        if isempty(userBlocks)
            error('shLowLevel:estimateVAR:needBlocks', ...
                'Structure="orderblock" requires Blocks (e.g. one index vector per (m, C/S) pair from shIndex).');
        end
        cover = sort(cell2mat(cellfun(@(b) b(:).', userBlocks, ...
            'UniformOutput', false)));
        if ~isequal(cover, 1:P)
            error('shLowLevel:estimateVAR:badBlocks', ...
                'Blocks must partition 1:%d exactly.', P);
        end
        blocks = userBlocks;
end
end

function [Phi, Q] = yuleWalker(Sig, blocks, p, P)
%YULEWALKER Phi_1..Phi_p and the symmetrized Q from the Yule-Walker equations,
%   solved block by block.
Phi = cell(1, p);
for k = 1:p, Phi{k} = zeros(P); end
Q = zeros(P);
for b = 1:numel(blocks)
    ib = blocks{b}(:).';
    nb = numel(ib);
    S = zeros(p * nb);
    for i = 1:p
        for j = 1:p
            % block (i, j) is E[x_(t-i) x_(t-j)'] = Sigma(j - i); before
            % v5.20.0 this read Sigma(i - j), the blocks transposed, which
            % is exact for Order 1 and for 1 x 1 blocks only (A35)
            h = j - i;
            if h >= 0
                blk = Sig{h+1}(ib, ib);
            else
                blk = Sig{-h+1}(ib, ib).';
            end
            S((i-1)*nb+1:i*nb, (j-1)*nb+1:j*nb) = blk;
        end
    end
    G = zeros(nb, p * nb);
    for k = 1:p
        G(:, (k-1)*nb+1:k*nb) = Sig{k+1}(ib, ib);
    end
    PhiB = (S.' \ G.').';
    Qb = Sig{1}(ib, ib);
    for k = 1:p
        Phi{k}(ib, ib) = PhiB(:, (k-1)*nb+1:k*nb);
        Qb = Qb - PhiB(:, (k-1)*nb+1:k*nb) * Sig{k+1}(ib, ib).';
    end
    Q(ib, ib) = Qb;
end
Q = (Q + Q.') / 2;
end

function Sc = companionCovariance(Sig, Sig0, M, p, P)
%COMPANIONCOVARIANCE the stationary covariance of the companion state [x_t; ...;
%   x_(t-p+1)]: the block-Toeplitz matrix of the Sigma(h) the solve used, block
%   (i, j) = Sigma(j - i). A Yule-Walker fit reproduces Sigma(0..p) as its own
%   autocovariances, so this solves S = Bc S Bc' + Qc (with the structure's
%   mask M on every lag).
Sc = zeros(p * P);
for i = 1:p
    for j = 1:p
        h = j - i;
        if h == 0
            blk = Sig0;
        else
            if h > 0, blk = Sig{h+1}; else, blk = Sig{-h+1}.'; end
            if ~isempty(M), blk = blk .* M; end
        end
        Sc((i-1)*P+1:i*P, (j-1)*P+1:j*P) = blk;
    end
end
Sc = (Sc + Sc.') / 2;
end

function data = dataArguments_estimateVAR(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.CondFun = []
    data.Blocks cell = {}
    data.Sigma0Add double = []
end
end
