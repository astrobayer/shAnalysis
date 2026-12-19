function [noiseCov, info] = buildNoiseCov(Xres, idx, varargin)
%BUILDNOISECOV Monthly-solution noise covariance (shape matrix).
%   [noiseCov, info] = shLowLevel.buildNoiseCov(Xres, idx) estimates the noise
%   covariance from the residual coefficient series Xres (P x T, residuals
%   about the deterministic model). Two modes:
%
%   'empirical' (default): per-order, per-parity empirical covariance
%       across time, assembled block-diagonal. This reproduces the GRACE
%       error structure responsible for striping (correlations between
%       same-parity degrees of the same order) without any prior model.
%       Cross-order and cross-parity terms are exactly zero. Shrinkage
%       toward the diagonal regularizes small-sample blocks.
%       Caveat: at low degrees the residual variability is signal-
%       dominated, so noiseCov is conservative there (the Wiener weight errs
%       toward less filtering of strong signal - acceptable). For the
%       rigorous path use mode 'full'.
%
%   'full': pass a released full covariance (e.g. ITSG / COST-G) via
%       opts.FullCov ([]), already reordered to idx ordering. Returned as-is
%       (symmetrized). Combine with shLowLevel.vceRescale for monthly scaling.
%
%   Inputs
%     Xres (P x T) double  residual coefficient vectors (shIndex ordering)
%     idx  (1,1) struct    shLowLevel.shIndex matching Xres
%   Options
%     Mode ('empirical')  'empirical' | 'full'  estimate from Xres, or
%         wrap the user-supplied dense covariance in FullCov
%     FullCov ([])     (P x P) double  dense covariance for Mode='full'
%     Shrinkage (0.1)  (1 x 1) double  gamma in
%         C <- (1-gamma)*C + gamma*diag(diag(C)); Mode='empirical' only
%     Assemble ('full')  'full' | 'blocks'  container layout of noiseCov
%
%   Outputs
%     noiseCov  (P x P) double for Assemble='full'; for Assemble='blocks'
%           a (1,1) struct with fields layout ('blocks'), blocks (cell of
%           row index vectors), mats (cell of the dense blocks), diagN
%           (P x 1 double) and P (1,1 double)
%     info  (1,1) struct  which fields are present depends on the path
%           taken, fields
%           mode       (1,:) char  'empirical' | 'full' | 'full-blocks'
%           nBlocks    (1,1) double  number of (order, C/S, parity)
%                      blocks; absent for mode 'full'
%           T          (1,1) double  epochs used; mode 'empirical' only
%           shrinkage  (1,1) double  the gamma applied; 'empirical' only
%
%   Error identifiers
%     shLowLevel:buildNoiseCov:badFullCov
%         Mode = 'full' and FullCov is empty or not P x P (P = IDX.P)
%     shLowLevel:buildNoiseCov:allZeroVariance
%         every coefficient residual series is exactly constant - there is
%         no noise to estimate
%     shLowLevel:buildNoiseCov:notBlockDiagonal
%         Mode = 'full' with Assemble = 'blocks': FullCov is not
%         block-diagonal in the (order, C/S, parity) partition the fast
%         path assumes (the message names tvANSFilter's NoiseCov and
%         Blocks="off"; here, use Assemble = 'full')
%     shLowLevel:buildNoiseCov:notFinite
%         Mode = 'empirical' and XRES holds a NaN or Inf; gap months are
%         not handled here, drop them first
%     shLowLevel:buildNoiseCov:sizeMismatch
%         Mode = 'empirical' and XRES does not have IDX.P rows
%     shLowLevel:buildNoiseCov:tooFewEpochs
%         Mode = 'empirical' with fewer than 2 epochs: one epoch has no
%         covariance across time
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    Xres double
    idx (1,1) struct
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("buildNoiseCov", ["FullCov"], varargin);
data = dataArguments_buildNoiseCov(dataPairs{:});
if strcmp(opts.Mode, 'full')
    assert(~isempty(data.FullCov) && isequal(size(data.FullCov), [idx.P idx.P]), ...
        'shLowLevel:buildNoiseCov:badFullCov', ...
        'data.FullCov must be P x P in idx ordering.');
    Nf = (data.FullCov + data.FullCov') / 2;
    if strcmp(opts.Assemble, 'full')
        noiseCov = Nf;
        info.mode = 'full';
        return
    end
    % Assemble='blocks' (v2.2.2): slice a user-supplied covariance into
    % the (order, C/S, parity) block container - enables the fast block
    % path of tvANSFilter with EXTERNAL noise models (diagonal noiseCov,
    % DDK-style block covariances, blockwise SINEX approximations). The
    % matrix must actually BE block-diagonal in this partition; anything
    % else errors loudly instead of silently discarding correlations.
    noiseCov = sliceBlocks(Nf, idx);
    info.mode = 'full-blocks';
    info.nBlocks = numel(noiseCov.blocks);
    return
end

T = size(Xres, 2);
assert(size(Xres,1) == idx.P, 'shLowLevel:buildNoiseCov:sizeMismatch', ...
    'Xres must be P x T.');
if ~all(isfinite(Xres), 'all')
    error('shLowLevel:buildNoiseCov:notFinite', ...
        'Xres holds NaN or Inf in month(s) %s - drop gap months first.', ...
        mat2str(find(any(~isfinite(Xres), 1))));
end
if T < 2
    error('shLowLevel:buildNoiseCov:tooFewEpochs', ...
        'Mode = ''empirical'' needs at least 2 epochs (got %d).', T);
end

rowsC = orderParityBlocks(idx);
matsC = {};
for k = 1:numel(rowsC)
    rows = rowsC{k};
    C = cov(Xres(rows, :)');                    % time as samples
    if isscalar(C), C = var(Xres(rows, :)); end
    C = (1 - opts.Shrinkage)*C + opts.Shrinkage*diag(diag(C));
    C = (C + C') / 2;
    matsC{end+1} = C;       %#ok<AGROW>
end
nBlocks = numel(rowsC);
dAll = zeros(idx.P, 1);
for k = 1:nBlocks, dAll(rowsC{k}) = diag(matsC{k}); end
% PD guard (v2.1 fix): the floor must reference the smallest POSITIVE
% variance. Coefficient rows with EXACTLY constant residuals (variance 0)
% are legitimate - e.g. identically-zero sectoral S in synthetic data, or
% coefficients fixed by convention - and min(dAll) = 0 would collapse the
% old 1e-10*min guard to zero, leaving noiseCov singular and
% eig(S, noiseCov, 'chol') returning Inf eigenvalues (diagnosed via shLowLevel:tvANSFilter:nonFiniteEig
% on real MATLAB runs; reproduced and fix validated in the Python port).
% With the floor, zero-variance rows get lam = S/floor >> 1, i.e. gain
% ~ 1: they pass through the filter unchanged - the correct
% no-noise-information behavior for rows whose data is exactly constant.
dpos = dAll(dAll > 0);
if isempty(dpos)
    error('shLowLevel:buildNoiseCov:allZeroVariance', ...
        'Every coefficient residual series is exactly constant - no noise to estimate.');
end
floorVal = 1e-10 * min(dpos);
for k = 1:nBlocks
    matsC{k} = matsC{k} + floorVal * eye(numel(rowsC{k}));
end
dAll = dAll + floorVal;

if strcmp(opts.Assemble, 'blocks')
    % block form: struct instead of a dense P x P matrix (memory-safe for
    % high Lmax; consumed by tvANSFilter/vceRescale/buildSignalCov)
    noiseCov = struct('layout', 'blocks', 'blocks', {rowsC}, 'mats', {matsC}, ...
        'diagN', dAll, 'P', idx.P);
else
    noiseCov = zeros(idx.P);
    for k = 1:nBlocks
        noiseCov(rowsC{k}, rowsC{k}) = matsC{k};
    end
    noiseCov = (noiseCov + noiseCov') / 2;
end

info.mode = 'empirical';
info.nBlocks = nBlocks;
info.T = T;
info.shrinkage = opts.Shrinkage;
end

function rowsC = orderParityBlocks(idx)
%ORDERPARITYBLOCKS The rows of each (order, C/S, parity) block of IDX, as
%   column vectors, in the order the block container stores them.
rowsC = {};
for m = 0:idx.Lmax
    for cs = 0:double(m > 0)
        for par = 0:1
            nn = max(m, idx.minDegree):idx.Lmax;
            nn = nn(mod(nn, 2) == par);
            if isempty(nn), continue; end
            rows = squeeze(idx.pos(nn+1, m+1, cs+1));
            rows = rows(rows > 0);
            if isempty(rows), continue; end
            rowsC{end+1} = rows(:); %#ok<AGROW>
        end
    end
end
end

function noiseCov = sliceBlocks(Nf, idx)
%SLICEBLOCKS The block container of the full covariance NF, after checking
%   that NF holds no Frobenius mass outside the (order, C/S, parity) blocks.
rowsC = orderParityBlocks(idx);
matsC = {};
for k = 1:numel(rowsC)
    matsC{end+1} = Nf(rowsC{k}, rowsC{k}); %#ok<AGROW>
end
onMass = 0;
for k = 1:numel(rowsC)
    onMass = onMass + sum(matsC{k}(:).^2);
end
offMass = sum(Nf(:).^2) - onMass;
assert(offMass <= 1e-24 * max(sum(Nf(:).^2), realmin), ...
    'shLowLevel:buildNoiseCov:notBlockDiagonal', ...
    ['The supplied covariance (FullCov here, NoiseCov in ' ...
     'tvANSFilter) is not block-diagonal in the (order, C/S, ' ...
     'parity) partition (off-block share %.2e of the Frobenius ' ...
     'mass). Use Assemble = ''full'' here, or Blocks = "off" in ' ...
     'tvANSFilter.'], ...
    offMass / max(sum(Nf(:).^2), realmin));
dAll = zeros(idx.P, 1);
for k = 1:numel(rowsC), dAll(rowsC{k}) = diag(matsC{k}); end
noiseCov = struct('layout', 'blocks', 'blocks', {rowsC}, 'mats', {matsC}, ...
    'diagN', dAll, 'P', idx.P);
end

function data = dataArguments_buildNoiseCov(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.FullCov double = []
end
end
