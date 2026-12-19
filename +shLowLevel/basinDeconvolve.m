function [avgHat, out] = basinDeconvolve(B, op, varargin)
%BASINDECONVOLVE Unbiased basin averages by exact operator deconvolution.
%   [avgHat, out] = shLowLevel.basinDeconvolve(B, op) removes filter attenuation
%   and inter-basin leakage from basin averages, exploiting that W_t is a
%   KNOWN linear operator (no hydrology-model scale factors).
%
%   B (P x K): SH vectors of the basin kernels (band-limited indicator
%   functions in idx ordering). Model: the residual field within the basin
%   set is x = B*c. Then
%       B' * xf_res = (B' * W_t * B) * c   =>   c = A_t \ (B' * xf_res)
%   which is exact in the noise-free case and unbiased under noise
%   (validated to machine precision / MC in the tests and the Python
%   prototype). The deterministic part is added back via B'*model (it was
%   never filtered).
%
%   Inputs
%     B   (P x K) double  the basin kernels as SH vectors, one column per
%         basin, in the ordering of op.idx (shLowLevel.basinKernel, or
%         ts.basinKernel)
%     op  (1,1) struct  the filter operator, the second output of
%         shLowLevel.tvANSFilter (or of ts.filter("tvANS")), which
%         documents every field. The fields read here:
%           tYears   (T x 1) double  the epochs; T is numel(tYears)
%           layout   'full' | 'blocks', and with it Ut, V (P x P) for
%                    'full' or blocks and sBlocks (nBlocks x T) for
%                    'blocks'
%           lam      (P x 1) double  generalized eigenvalues
%           s        (T x 1) double  per-month variance factors
%           Ac       the constraint operator ([] when unconstrained;
%                    otherwise shLowLevel.opApply also reads SA and M)
%           model    (P x T) double  the deterministic part, added back
%           Xfres    (P x T) double  the filtered residuals
%           detLeverage, detResVar  the deterministic fit's leverage
%                    and residual variance (optional; without them
%                    out.sigma omits the deterministic term)
%
%   Options
%     Ridge (0)  (1,1) double  Tikhonov parameter for ill-conditioned
%                basin sets, RELATIVE to the spectral norm of A (v2.1):
%                c = (A'A + lam^2 I) \ (A' v)  with  lam = Ridge*||A||_2.
%                An absolute ridge is silently absorbed by floating-point
%                addition whenever ||A'A|| >> ridge^2, leaving the system
%                exactly singular; the relative form is scale-invariant.
%                0 disables. The posterior covariance uses the same
%                regularized inverse.
%
%   v2.5: out.sigma includes the OLS parameter uncertainty of the restored
%   deterministic part (leverage x residual variance; MC-validated), and
%   the constrained-operator noise covariance is exact.
%
%   Outputs
%     avgHat  (K x T) double  deconvolved basin averages,
%             ((B'B)*c + B'model) ./ diag(B'B)
%     out     (1,1) struct  fields
%             c         (K x T) double  span coefficients
%             sigma     (K x T) double  1-sigma of avgHat, deterministic
%                       term included (v2.5)
%             avgNaive  (K x T) double  naive averages of the filtered
%                       field (attenuated and leaky) for comparison
%             attn      (K x T) double  diag(A_t) ./ diag(B'B)
%                       attenuation factors
%             condA     (T x 1) double  cond(A_t) per month
%
%   Error identifiers
%     shLowLevel:basinDeconvolve:nonFiniteA
%         B'W_t B is non-finite at one month - the damping s(t) or the
%         gain g went non-finite
%     shLowLevel:basinDeconvolve:nonFiniteOperator
%         a field of the filter operator holds non-finite entries; the
%         operator is corrupt and would poison every epoch
%     shLowLevel:basinDeconvolve:zeroA
%         B'W_t B vanished at one month: the filter removed the whole
%         basin signal, so there is nothing left to deconvolve
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    B double
    op (1,1) struct
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("basinDeconvolve", string.empty, varargin);
K = size(B, 2);
T = numel(op.tYears);
BtB  = B' * B;
dBtB = diag(BtB);

% Gv = V'B and Hu = Ut*B give A_t = Gv' diag(g) Hu and the deconvolved-
% average noise covariance  cov(c) = s_t * A^-1 (Gv' diag(g.^2) Gv) A^-T
% (derived from W N W' = V diag(g^2) V', N = V V'; Monte-Carlo validated,
% 0.7% at 4e4 samples). Block layout assembles the same quantities per block.
if isfield(op, 'layout') && strcmp(op.layout, 'blocks')
    Gv = zeros(size(B)); Hu = zeros(size(B));
    for k = 1:numel(op.blocks)
        b = op.blocks(k);
        Gv(b.rows, :) = b.V'  * B(b.rows, :);
        Hu(b.rows, :) = b.Ut  * B(b.rows, :);
    end
    lamAll = op.lam;
else
    Gv = op.V'  * B;
    Hu = op.Ut  * B;
    lamAll = op.lam;
end

% diagnose non-finite operator content precisely rather than letting NaN
% propagate silently into the solves (v2.1)
chk = struct('Gv', Gv, 'Hu', Hu, 'lam', lamAll, 's', op.s, ...
    'Xfres', op.Xfres, 'model', op.model);
fn = fieldnames(chk);
for q = 1:numel(fn)
    val = chk.(fn{q});
    if ~all(isfinite(val(:)))
        error('shLowLevel:basinDeconvolve:nonFiniteOperator', ...
            'Non-finite entries in %s (%d of %d): the filter operator is corrupt.', ...
            fn{q}, nnz(~isfinite(val(:))), numel(val));
    end
end

constrained = isfield(op, 'Ac') && ~isempty(op.Ac);
c = zeros(K, T); attn = zeros(K, T); condA = zeros(T, 1);
sigmaAvg = zeros(K, T);
isBlocks = isfield(op, 'layout') && strcmp(op.layout, 'blocks');
for t = 1:T
    if isBlocks && isfield(op, 'sBlocks')
        % per-row gain and noise factor honoring per-order-band VCE (v2.2)
        g = zeros(numel(lamAll), 1); sVec = zeros(numel(lamAll), 1);
        for kB = 1:numel(op.blocks)
            rB = op.blocks(kB).rows;
            g(rB) = op.blocks(kB).lam ./ (op.blocks(kB).lam + op.sBlocks(kB, t));
            sVec(rB) = op.sBlocks(kB, t);
        end
    else
        g = lamAll ./ (lamAll + op.s(t));
        sVec = repmat(op.s(t), numel(lamAll), 1);
    end
    if constrained
        % constraint correction alters W: A and (below, v2.5) the noise
        % covariance Q are built via the exact stored operator
        A = B' * shLowLevel.opApply(op, B, t);
    else
        A = Gv' * (g .* Hu);                     % == B' W_t B
    end
    if ~all(isfinite(A(:)))
        error('shLowLevel:basinDeconvolve:nonFiniteA', ...
            'Non-finite A at month %d (s(t)=%.6g, g range [%.3g, %.3g]).', ...
            t, op.s(t), min(g), max(g));
    end
    if norm(A) == 0
        error('shLowLevel:basinDeconvolve:zeroA', ...
            ['B''W_t B vanished at month %d (total damping: s(t)=%.6g, ' ...
             'max g=%.3g) - the deconvolution is undefined there.'], ...
            t, op.s(t), max(g));
    end
    v  = B' * op.Xfres(:, t);
    if constrained
        % EXACT noise covariance for the constrained W (v2.5):
        % Q = B' W (s_t N) W' B with W' B from the stored operator and
        % N = V V' (full layout; constraints never use the block path)
        WtB = shLowLevel.opApply(op, B, t, 'transp');
        Yv  = op.V' * WtB;
        Q = op.s(t) * (Yv' * Yv);
    else
        Q = Gv' * ((sVec .* g.^2) .* Gv);        % B' W N_t W' B (banded-aware)
    end
    if opts.Ridge > 0
        % Ridge is RELATIVE to the spectral norm of A (v2.1): an absolute
        % ridge is silently absorbed by floating-point addition whenever
        % ||A'A|| >> ridge^2 (eps(1e4) = 1.8e-12), leaving the system
        % exactly singular. lamR = Ridge*||A||_2 is scale-invariant; the
        % covariance uses the same regularized inverse.
        lamR = opts.Ridge * norm(A);
        Ai = (A'*A + lamR^2 * eye(K)) \ A';
        c(:, t) = Ai * v;
        covC = Ai * Q * Ai';
    else
        c(:, t) = A \ v;
        covC = (A \ Q) / A';
    end
    covAvg = (BtB * covC * BtB') ./ (dBtB * dBtB');
    sigmaAvg(:, t) = sqrt(max(diag(covAvg), 0));
    attn(:, t) = diag(A) ./ dBtB;
    condA(t)   = cond(A);
end

detPart = B' * op.model;                       % K x T, unfiltered
avgHat  = (BtB * c + detPart) ./ dBtB;

% deterministic-part uncertainty (v2.5): the restored model carries the
% OLS parameter error of the per-coefficient fit. With independent
% coefficient fits, Var(B'model(:,t)) = h_t * (B.^2)' * resVar where
% h_t = a_t'(A'A)^-1 a_t is the design leverage carried on the operator.
% Monte-Carlo validated (3000 runs, K=2, T=48): emp/pred 1.184 without
% the term (1.26 at seasonal leverage peaks), 1.003 with it (max 1.08).
% Pointwise per-epoch sigma; the det-part errors are correlated across
% epochs through the shared fit (documented).
if isfield(op, 'detLeverage') && ~isempty(op.detLeverage)
    varDetBase = (B.^2)' * op.detResVar;             % K x 1
    sigmaDet = sqrt(max(varDetBase * op.detLeverage, 0)) ./ dBtB;
    sigmaAvg = sqrt(sigmaAvg.^2 + sigmaDet.^2);
end

out.avgNaive = (B' * (op.Xfres + op.model)) ./ dBtB;
out.c = c; out.attn = attn; out.condA = condA;
% 1-sigma uncertainty of avgHat: noise cov(c) propagated through the
% basin-average map (BtB * c)./dBtB, PLUS the deterministic-fit term
% (v2.5). With constraints the noise covariance uses the exact
% constrained operator (v2.5).
out.sigma = sigmaAvg;
end
