function [modes, pcs, varExplained, info] = eofAnalysis(ts, varargin)
%EOFANALYSIS Empirical orthogonal functions of a coefficient series.
%
%   [MODES, PCS, VAREXPLAINED, INFO] = shLowLevel.eofAnalysis(TS) decomposes
%   the (typically residual) series into spatial modes and principal
%   components via SVD of the flattened, time-centered coefficient
%   stack: X = U S V'; MODES{k} carries U(:,k)*S(k,k)/sqrt(T-1) as an
%   shCoefficients (synthesize for the spatial pattern), PCS(:,k) =
%   sqrt(T-1)*V(:,k) is the unit-variance temporal amplitude, so
%   mode-k field * pc reconstructs the mode's contribution exactly.
%
%   Standard use: identify leading interannual patterns (ENSO-like
%   hydrology, ice-sheet acceleration) after removing the climatology:
%       [~, resid] = ts.climatology();
%       [modes, pcs, ve] = shLowLevel.eofAnalysis(resid);
%
%   Inputs
%     ts   (1,1) shSeries (NaN-free; use dropNaN across the gap)
%   Options
%     NModes (6)         modes returned
%     Center (true)      remove the temporal mean first
%   Outputs
%     modes         1 x K cell of shCoefficients (spatial patterns)
%     pcs           (T,K) double, unit variance columns
%     varExplained  (K,1) double, fraction in [0,1]
%     info  (1,1) struct  fields
%           singularValues  (min(2(nmax+1)^2, T) x 1) double  ALL
%                           singular values of the (centred) data
%                           matrix, not only the K returned modes
%           totalVariance   (1,1) double    sum(singularValues.^2), the
%                           sum of squares before truncation (not
%                           divided by T-1); varExplained is relative
%                           to it
%           T               (1,1) double    epochs used
%           centered        (1,1) logical   whether the temporal mean was
%                           removed (= the Center option)
%
%   Error identifiers
%     shLowLevel:eofAnalysis:nanInSeries
%         the series carries NaN - bridge the gap with shSeries.dropNaN
%         first, the SVD has no meaning otherwise
%     shLowLevel:eofAnalysis:tooFewEpochs
%         fewer than 3 epochs
%
%   Claude (Fable 5), 2026-08-07 (v2.4).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    ts (1,1) shSeries
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("eofAnalysis", string.empty, varargin);
assert(~any(isnan(ts.Cs(:))) && ~any(isnan(ts.Ss(:))), ...
    'shLowLevel:eofAnalysis:nanInSeries', ...
    'EOF analysis needs a NaN-free series - bridge the gap with dropNaN.');
n1 = ts.nmax + 1; Nc = n1^2; T = ts.nEpochs;
X = [reshape(ts.Cs, Nc, T); reshape(ts.Ss, Nc, T)];  % (2Nc) x T
assert(T >= 3, 'shLowLevel:eofAnalysis:tooFewEpochs', ...
    'EOF analysis needs >= 3 epochs (got %d).', T);
if opts.Center
    X = X - mean(X, 2);
end
[U, Sv, V] = svd(X, 'econ');
sv = diag(Sv);
K = min(opts.NModes, numel(sv));
totVar = sum(sv.^2);
varExplained = sv(1:K).^2 / max(totVar, realmin);
modes = cell(1, K);
for k = 1:K
    u = U(:, k) * sv(k) / sqrt(max(T - 1, 1));
    Ck = reshape(u(1:Nc), n1, n1);
    Sk = reshape(u(Nc+1:end), n1, n1);
    modes{k} = shCoefficients(Ck, Sk, GM = ts.GM, R = ts.R, ...
        Name = sprintf("EOF mode %d (%.1f%%)", k, 100*varExplained(k)));
end
pcs = sqrt(max(T - 1, 1)) * V(:, 1:K);
info = struct('singularValues', sv, 'totalVariance', totVar, 'T', T, ...
    'centered', opts.Center);
end
