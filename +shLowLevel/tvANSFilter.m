function [Xf, op, info] = tvANSFilter(X, tYears, idx, opts)
%TVANSFILTER Time-variable anisotropic Wiener filtering of a SH series.
%
%   [XF, OP, INFO] = shLowLevel.tvANSFilter(X, TYEARS, IDX) runs the tvANS chain
%   on the coefficient series X (P x T, IDX ordering, shLowLevel.shIndex):
%
%     1. deterministic model fit (bias/trend/annual/semi-annual); the
%        stochastic filter only ever sees the residuals
%     2. noise covariance shape N (empirical per-order/parity blocks, or
%        a released full covariance via the NoiseCov option)
%     3. per-month VCE factors s(t):  N_t = s(t) * N
%     4. iterative data-driven signal covariance S
%     5. one generalized eigendecomposition  S*U = N*U*diag(lam),
%        U'*N*U = I, giving EXACTLY
%            W_t = S (S + s_t N)^(-1) = V * diag(lam./(lam+s_t)) * U'
%        with V = inv(U'): one O(P^3) factorization for the whole series,
%        O(P^2) per month (equivalence unit-tested)
%     6. optional hard linear constraints (the Constraints option, e.g.
%        an ocean-mass kernel): Ac'*xf = Ac'*x to machine precision
%     7. deterministic model added back unfiltered
%
%   Relation to the VDK/VADER filter (shLowLevel.vdkApply): with
%   S = M^-1 the tvANS Wiener form equals the VADER form
%   (N + alpha M)^-1 N exactly - same family. The difference is the
%   input: VDK uses the FORMAL monthly normal-equation matrix (ITSG
%   SINEX, structure changes month to month), tvANS estimates ONE
%   empirical structure from the series and scales it per month (VCE).
%   Where monthly covariances exist, prefer VDK (Horvath et al. 2018:
%   15 percent median error reduction, outlier months an order of
%   magnitude); tvANS covers every series without them - and its
%   one-eigendecomposition efficiency requires exactly that
%   stationary structure.
%
%   Inputs
%     X       (P,T) double   coefficient vectors per epoch, IDX ordering
%     tYears  (T,1) double   epochs in decimal years (monthly epochs are
%             mid-month)
%     idx     (1,1) struct   from shLowLevel.shIndex; its field Lmax is the
%             maximum degree (called Nmax elsewhere in the toolbox) and its
%             field minDegree is the Nmin option of shLowLevel.shIndex
%
%   Outputs
%     Xf     (P,T) double   filtered series (deterministic part restored)
%     op  (1,1) struct  the filter operator, for shLowLevel.opApply,
%         shLowLevel.basinDeconvolve and shLowLevel.resolutionMap. Fields
%         layout   (1,:) char  'full' | 'blocks' - which of the two forms
%                  below is filled
%         Ut, V    (P x P) double  the eigenbasis; layout 'full'
%         blocks   (1,K) struct    per-block eigenbases; layout 'blocks'
%         sBlocks  (K x T) double  per-block variance factors; 'blocks'
%         lam      (P x 1) double  generalized eigenvalues
%         s        (T x 1) double  per-month variance factors
%         Ac, SA   double          the constraint operator and its
%                  covariance action; empty when unconstrained
%         M        double          the constraint normal matrix
%         idx      (1,1) struct    the shIndex ordering everything uses
%         tYears   (T x 1) double  the epochs
%         model    (P x T) double  the deterministic part removed
%         Xres     (P x T) double  the residuals filtered
%         Xfres    (P x T) double  the filtered residuals, Xf - model
%         detLeverage, detResVar  double  the deterministic fit's
%                  leverage and residual variance, carried so
%                  shLowLevel.basinDeconvolve can form the exact basin
%                  sigma
%     info  (1,1) struct  noise, signal and VCE diagnostics, fields
%           noise      (1,1) struct  the buildNoiseCov info
%           signal     (1,1) struct  the buildSignalCov info
%           vce        (T x 1) double  the per-month variance factors s
%           lam        (P x 1) double  the generalized eigenvalues
%           sigmaNote  (1,:) char  which posterior-sigma formula was
%                      used; empty when the filter is unconstrained
%           sigmaXfres (P x T) double  1-sigma posterior uncertainty of
%                      the filtered residual per coefficient and month,
%                      diag((I-W_t)S) = (V.^2)*(s_t*lam./(lam+s_t)),
%                      validated to 3.5e-16 against the direct matrix
%                      product. With constraints this is the
%                      EXACT diagonal of (W-I)S(W-I)' + s*W*N*W'; the
%                      earlier unconstrained formula underestimated
%                      along constrained directions
%
%   Options
%     NoiseCov ([]) (P,P) double  a released full noise covariance; [] =
%         the empirical per-order/parity covariance of the residuals
%     Constraints ([]) (P,q) double  hard linear constraint kernels Ac
%         (e.g. an ocean-mass kernel): Ac'*xf = Ac'*x
%     SignalMode ('isotropic') char  'isotropic' | 'inhomogeneous', the
%         shLowLevel.buildSignalCov mode
%     NIterSignal (3) (1,1) double  signal-covariance iterations
%     Robust (false) (1,1) logical  Huber IRLS deterministic fit
%         (shLowLevel.fitDeterministicModel)
%     Shrinkage (0.1) (1,1) double  shrinkage of the empirical noise
%         covariance towards its diagonal, in [0, 1]
%     VCEMinDegree (round(2/3 * idx.Lmax)) (1,1) double  lowest degree of
%         the noise-dominated band the monthly VCE factors are estimated on
%     Blocks ('auto') char  'auto' | 'on' | 'off'. Block-diagonal fast
%         path: with SignalMode='isotropic', no constraints and a noise
%         covariance that is block-diagonal in this partition (the
%         empirical one, or an external NoiseCov that buildNoiseCov
%         verifies to be), both S and N are block-diagonal per (order,
%         C/S, degree parity), so the generalized eigendecomposition
%         decouples into O(Lmax^2) small blocks. This removes the O(P^3)
%         wall and the dense P x P memory footprint, making Lmax = 96-120
%         tractable. 'auto' engages it exactly when the conditions hold,
%         falling back quietly to the full path for an external NoiseCov
%         that is not block-diagonal; results are IDENTICAL to the full
%         path (validated: 1.8e-15). 'on' errors if conditions are
%         violated; 'off' always takes the full path.
%     VCEBands ([]) (1,:) double  order-band edges, e.g. [0 16 33 61]:
%         one monthly VCE factor per order band instead of a single
%         s(t) for the whole field. Requires the block path
%         (Blocks="on"/"auto"); the edges are sorted, the first must be
%         <= 0 and the last > idx.Lmax. [] = one factor per month.
%
%   Error identifiers
%     shLowLevel:tvANSFilter:badBands
%         VCEBands are not ascending order-edges covering 0..idx.Lmax
%     shLowLevel:tvANSFilter:badSize
%         X is not P x T in idx ordering
%     shLowLevel:tvANSFilter:bandsNeedBlocks
%         VCEBands requires the block path: band-wise noise scaling breaks
%         the single global eigendecomposition
%     shLowLevel:tvANSFilter:blocksUnavailable
%         Blocks="on" was asked for with an anisotropic signal mode or with
%         constraints, which the block partition does not survive
%     shLowLevel:tvANSFilter:nonFiniteEig
%         a block eigendecomposition produced non-finite factors
%     shLowLevel:tvANSFilter:nonFiniteVCE
%         a monthly or band VCE factor came back non-finite
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    X double
    tYears (:,1) double
    idx (1,1) struct
    opts.NoiseCov double = []
    opts.Constraints double = []
    opts.SignalMode {mustBeMember(opts.SignalMode, ...
        {'isotropic','inhomogeneous'})} = 'isotropic'
    opts.NIterSignal (1,1) double = 3
    opts.Robust (1,1) logical = false
    opts.Shrinkage (1,1) double = 0.1
    opts.VCEMinDegree (1,1) double = round(2/3 * idx.Lmax)
    opts.VCEBands (1,:) double = []  % order-band edges, e.g. [0 16 33 61]:
                                     % per-band monthly VCE factors
                                     % (block path only, v2.2)
    opts.Blocks {mustBeMember(opts.Blocks, {'auto','on','off'})} = 'auto'
end

P = idx.P; T = numel(tYears);
assert(isequal(size(X), [P T]), 'shLowLevel:tvANSFilter:badSize', ...
    'X must be P x T in idx ordering.');

% 1. deterministic separation
[model, Xres, ~, Afit, ~, detResVar] = shLowLevel.fitDeterministicModel( ...
    X, tYears, Robust = opts.Robust);
% leverage of the deterministic fit, h_t = a_t'(A'A)^-1 a_t: carried on
% the operator so basinDeconvolve can propagate the parameter
% uncertainty of the restored deterministic part (v2.5)
detLev = sum((Afit / (Afit' * Afit)) .* Afit, 2)';        % 1 x T

% block path eligibility (v2.2.2: an EXTERNAL NoiseCov is allowed when
% it is block-diagonal in the (order, C/S, parity) partition - verified
% by buildNoiseCov below; Blocks='auto' falls back to the full path for
% non-block-diagonal covariances, Blocks='on' errors loudly)
canBlock = strcmp(opts.SignalMode, 'isotropic') ...
    && isempty(opts.Constraints);
switch opts.Blocks
    case 'on'
        assert(canBlock, 'shLowLevel:tvANSFilter:blocksUnavailable', ...
            ['Blocks=''on'' requires SignalMode=''isotropic'' ' ...
             'and no constraints.']);
        useBlocks = true;
    case 'off'
        useBlocks = false;
    otherwise
        useBlocks = canBlock;
end

% 2. noise covariance shape
[N, infoN, useBlocks] = noiseShape(Xres, idx, opts, useBlocks);

% 3. monthly VCE factors
s = shLowLevel.vceRescale(N, Xres, idx, Nmin = opts.VCEMinDegree);
assert(all(isfinite(s)), 'shLowLevel:tvANSFilter:nonFiniteVCE', ...
    'Non-finite VCE factors at months: %s', mat2str(find(~isfinite(s))'));
banded = ~isempty(opts.VCEBands);
if banded
    [sBand, edges] = bandFactors(N, Xres, idx, opts, s, useBlocks);
end

% 4. signal covariance
[S, infoS] = shLowLevel.buildSignalCov(Xres, N, idx, ...
    Mode = opts.SignalMode, NIter = opts.NIterSignal);

% 5. generalized eigendecomposition (one-time cost)
if useBlocks
    % per-(order, C/S, parity) blocks: identical to the full path
    % (Python-validated 1.8e-15), O(sum p_b^3) instead of O(P^3)
    [blocks, lam] = blockEigen(S, N, idx, P);
    Ac = []; SA = []; M = [];
    % per-block monthly factors: the band factor of the block's order when
    % banded, else the global factor - downstream consumers (opApply,
    % posterior sigmas, basinDeconvolve) use sBlocks uniformly (v2.2)
    nb2 = numel(blocks);
    sBlocks = repmat(s(:)', nb2, 1);
    if banded
        for k2 = 1:nb2
            mB = idx.m(blocks(k2).rows(1));
            qB = find(mB >= edges(1:end-1) & mB < edges(2:end), 1);
            sBlocks(k2, :) = sBand(qB, :);
        end
    end
    op = struct('layout', 'blocks', 'blocks', blocks, 'Ut', [], 'V', [], ...
        'lam', lam, 's', s, 'sBlocks', sBlocks, 'Ac', Ac, 'SA', SA, ...
        'M', M, 'idx', idx, ...
        'tYears', tYears, 'model', model, 'Xres', Xres, 'Xfres', [], ...
        'detLeverage', detLev, 'detResVar', detResVar(:));
else
    [U, D] = eig(S, N, 'chol');
    lam = max(real(diag(D)), 0);
    Ut  = U';
    V   = inv(Ut);                          %#ok<MINV> reused every month

    % 6. constraints (precompute)
    Ac = opts.Constraints;
    if ~isempty(Ac)
        SA = S * Ac;
        M  = Ac' * SA;
    else
        SA = []; M = [];
    end
    op = struct('layout', 'full', 'blocks', [], 'Ut', Ut, 'V', V, ...
        'lam', lam, 's', s, 'Ac', Ac, 'SA', SA, 'M', M, 'idx', idx, ...
        'tYears', tYears, 'model', model, 'Xres', Xres, 'Xfres', [], ...
        'detLeverage', detLev, 'detResVar', detResVar(:));
end

% 7. filter each month and add the model back. The posterior 1-sigma of
% the filtered residuals is diag((I-W_t)S)
%   = (V.^2) * (s_t*lam./(lam+s_t))   (Python-validated, 3.5e-16)
[Xfres, sigmaXfres] = filterMonths(op, Xres, P, T);
op.Xfres = Xfres;
Xf = Xfres + model;

if ~strcmp(op.layout, 'blocks')
    V2 = op.V.^2;
    if isempty(Ac)
        for t = 1:T
            sigmaXfres(:, t) = V2 * (s(t) * lam ./ (lam + s(t)));
        end
    else
        % EXACT posterior for the CONSTRAINED filter (v2.5). With
        %   W_t = W0 + S*Ac*M^-1*Ac'*(I - W0),  M = Ac'*S*Ac,
        % the error covariance is
        %   Cov = (W-I) S (W-I)' + s_t W N W'
        % which collapses to (I-W0)S only for the UNCONSTRAINED optimum.
        % In the eig basis (S = V diag(lam) V', N = V V', W0 = V diag(g) U',
        % g = lam/(lam+s)) the diagonal costs O(P^2 q) per month.
        % Python-validated against the brute-force covariance (2e-15);
        % the constrained-direction identity Ac'*Cov*Ac = s_t*Ac'*N*Ac
        % holds exactly. NOTE the honest correction: the previous
        % unconstrained formula UNDERESTIMATED the constrained-filter
        % error (validation ratios down to ~0.72 along constrained
        % directions), not "upper bound" as documented in v2.2-v2.4.
        sigmaXfres = constrainedSigma(sigmaXfres, Ac, op.V, op.M, lam, s, V2);
    end
end
sigmaXfres = sqrt(max(sigmaXfres, 0));
if ~isempty(Ac)
    infoConstr = ['posterior sigma exact for the constrained filter ' ...
        '(v2.5: (W-I)S(W-I)'' + s*WNW'' diagonal)'];
else
    infoConstr = '';
end

info.noise = infoN; info.signal = infoS; info.vce = s;
info.lam = lam;
info.sigmaXfres = sigmaXfres;
info.sigmaNote = infoConstr;
end

function [N, infoN, useBlocks] = noiseShape(Xres, idx, opts, useBlocks)
%NOISESHAPE The noise covariance shape, in blocks when USEBLOCKS; Blocks =
%   'auto' falls back to the full path for a non-block-diagonal NoiseCov.
if isempty(opts.NoiseCov)
    if useBlocks
        [N, infoN] = shLowLevel.buildNoiseCov(Xres, idx, ...
            Shrinkage = opts.Shrinkage, Assemble = 'blocks');
    else
        [N, infoN] = shLowLevel.buildNoiseCov(Xres, idx, Shrinkage = opts.Shrinkage);
    end
else
    if useBlocks
        try
            [N, infoN] = shLowLevel.buildNoiseCov(Xres, idx, Mode = 'full', ...
                FullCov = opts.NoiseCov, Assemble = 'blocks');
        catch ME
            if strcmp(ME.identifier, 'shLowLevel:buildNoiseCov:notBlockDiagonal') ...
                    && strcmp(opts.Blocks, 'auto')
                useBlocks = false;               % quiet fallback for 'auto'
                [N, infoN] = shLowLevel.buildNoiseCov(Xres, idx, Mode = 'full', ...
                    FullCov = opts.NoiseCov);
            else
                rethrow(ME);
            end
        end
    else
        [N, infoN] = shLowLevel.buildNoiseCov(Xres, idx, Mode = 'full', ...
            FullCov = opts.NoiseCov);
    end
end
end

function [sBand, edges] = bandFactors(N, Xres, idx, opts, s, useBlocks)
%BANDFACTORS The monthly VCE factors of each order band of VCEBands; a band
%   with no row above VCEMinDegree takes the global factors S.
assert(useBlocks, 'shLowLevel:tvANSFilter:bandsNeedBlocks', ...
    ['VCEBands requires the block path (Blocks="on"/"auto"): band-wise ' ...
     'noise scaling breaks the single global eigendecomposition.']);
edges = sort(opts.VCEBands(:)');
assert(numel(edges) >= 2 && edges(1) <= 0 && edges(end) > idx.Lmax, ...
    'shLowLevel:tvANSFilter:badBands', ...
    'VCEBands must be ascending order-edges covering 0..%d (e.g. [0 %d %d]).', ...
    idx.Lmax, ceil(idx.Lmax/2), idx.Lmax + 1);
nBand = numel(edges) - 1;
sBand = zeros(nBand, numel(s));
for q = 1:nBand
    inB = idx.m >= edges(q) & idx.m < edges(q+1);
    if any(inB & (idx.n >= opts.VCEMinDegree))
        sBand(q, :) = shLowLevel.vceRescale(N, Xres, idx, ...
            Nmin = opts.VCEMinDegree, Rows = inB);
    else
        sBand(q, :) = s;                    % band empty above Nmin
    end
end
assert(all(isfinite(sBand(:))), 'shLowLevel:tvANSFilter:nonFiniteVCE', ...
    'Non-finite band VCE factors.');
end

function [blocks, lam] = blockEigen(S, N, idx, P)
%BLOCKEIGEN The generalized eigendecomposition of S against N, block by
%   block of N, and the eigenvalues gathered into idx order.
nb = numel(N.blocks);
blocks = struct('rows', cell(1, nb), 'Ut', [], 'V', [], 'lam', []);
for k = 1:nb
    r  = N.blocks{k};
    Sb = full(S(r, r));
    [Ub, Db] = eig(Sb, N.mats{k}, 'chol');
    blocks(k).rows = r;
    blocks(k).lam  = max(real(diag(Db)), 0);
    blocks(k).Ut   = Ub';
    blocks(k).V    = inv(Ub'); %#ok<MINV>
    if ~all(isfinite(blocks(k).lam)) || ~all(isfinite(Ub(:))) ...
            || ~all(isfinite(blocks(k).V(:)))
        error('shLowLevel:tvANSFilter:nonFiniteEig', ...
            ['Non-finite eigenfactors in block %d (rows %d..%d, ' ...
             'n=%d..%d, m=%d, cs=%d): lam range [%.3g, %.3g], ' ...
             'diag(N) range [%.3g, %.3g], diag(S) range [%.3g, %.3g].'], ...
            k, r(1), r(end), min(idx.n(r)), max(idx.n(r)), ...
            idx.m(r(1)), idx.cs(r(1)), ...
            min(blocks(k).lam), max(blocks(k).lam), ...
            min(diag(N.mats{k})), max(diag(N.mats{k})), ...
            min(diag(Sb)), max(diag(Sb)));
    end
end
lam = zeros(P, 1);
for k = 1:nb, lam(blocks(k).rows) = blocks(k).lam; end
end

function [Xfres, sigmaXfres] = filterMonths(op, Xres, P, T)
%FILTERMONTHS The filtered residuals of every month; on the block layout
%   also their posterior variances (zero on the full layout, filled later).
Xfres = zeros(P, T);
sigmaXfres = zeros(P, T);
if strcmp(op.layout, 'blocks')
    % all months of a block in one product: the gains lam./(lam+s_t) form
    % a p_b x T matrix, so W_t x_t for every t is V * (G .* (Ut * Xres)),
    % and the sigma is (V.^2) * (s_t*lam./(lam+s_t)) for every t at once.
    % The per-month loop through opApply computed the same products one
    % column at a time; batched, the rounding of the matrix products is
    % reordered (3.7e-16 of max |Xfres| and 4.3e-16 of max sigma at
    % Lmax 96, T 200) and the loops run about 6x faster, the call 2.2x to
    % 2.6x at Lmax 60 to 120.
    for k = 1:numel(op.blocks)
        b = op.blocks(k);
        sk = op.sBlocks(k, :);                   % = s' unless banded
        Xfres(b.rows, :) = b.V * ((b.lam ./ (b.lam + sk)) ...
            .* (b.Ut * Xres(b.rows, :)));
        sigmaXfres(b.rows, :) = (b.V.^2) * (sk .* b.lam ./ (b.lam + sk));
    end
else
    for t = 1:T
        Xfres(:, t) = shLowLevel.opApply(op, Xres(:, t), t);
    end
end
end

function sigmaXfres = constrainedSigma(sigmaXfres, Ac, V, M, lam, s, V2)
%CONSTRAINEDSIGMA The exact posterior variance of the constrained filter,
%   month by month, in the eig basis (V, LAM) with M = Ac'*S*Ac.
Cq  = Ac' * V;                         % q x P
CqT = Cq';                             % P x q
Fq  = (lam .* CqT) / M;                % P x q (t-independent)
VF  = V * Fq;                          % P x q (t-independent)
for t = 1:size(sigmaXfres, 2)
    st = s(t);
    g  = lam ./ (lam + st);
    w1 = (1 - g).^2 .* lam;            % D*Lam*D diagonal
    w2 = g .* (1 - g);                 % G*E' row scale
    A2 = Cq * (w1 .* CqT);             % q x q
    A4 = Cq * ((1 - g).^2 .* CqT);     % q x q
    d  = V2 * (w1 + st * g.^2) ...
       - 2 * sum((V * (w1 .* CqT)) .* VF, 2) ...
       + sum((VF * A2) .* VF, 2) ...
       + 2 * st * sum((V * (w2 .* CqT)) .* VF, 2) ...
       + st * sum((VF * A4) .* VF, 2);
    sigmaXfres(:, t) = d;
end
end
