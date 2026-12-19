function [model, Xres, coef, A, coefSigma, resVar, ar1] = fitDeterministicModel(X, tYears, varargin)
%FITDETERMINISTICMODEL Bias/trend/(semi-)annual (+extra periods) per SH coefficient.
%
%   [MODEL, XRES, COEF, A, COEFSIGMA, RESVAR, AR1] =
%       shLowLevel.fitDeterministicModel(X, TYEARS, ...) fits, for each
%   coefficient time series (rows of X, P x T), the model
%       x(t) = a + b*tc + c*cos(2*pi*tc) + d*sin(2*pi*tc)
%                + e*cos(4*pi*tc) + f*sin(4*pi*tc)
%                + sum_k [ g_k*cos(2*pi*tc/p_k) + h_k*sin(2*pi*tc/p_k) ]
%   with tc = t - T0 and optional extra periods p_k [years] - e.g. the
%   GRACE tidal alias periods S2 = 161/365.25, K2 = 3.66, K1 = 7.48.
%
%   Inputs
%     X       (P x T) double  one coefficient time series per row
%     tYears  (T x 1) double  epochs [decimal years]
%
%   Options
%     T0 (NaN)      (1 x 1) double  reference epoch [decimal years]; NaN
%                   uses mean(tYears)
%     Periods (double.empty(1,0))  (1 x K) double  extra periods p_k
%                   [years], positive
%     Weights ([])  (T x 1) double  non-negative per-epoch weights (e.g.
%                   1./s from VCE): weighted LS with sqrt(w)-scaled rows;
%                   [] weighs every epoch 1
%     Robust (false)  (1 x 1) logical  Huber IRLS per coefficient
%     HuberK (1.5)  (1 x 1) double  Huber tuning constant (Robust only)
%     MaxIter (10)  (1 x 1) double  IRLS iterations (Robust only)
%     ARCorrect (false)  (1 x 1) logical  coefSigma for AR(1) residual
%              noise. r is the lag-1 autocorrelation of each residual series with the
%              Kendall/Marriott-Pope bias correction r + (1+3r)/T, clamped to
%              [0, 0.99] (output ar1). The covariance is the sandwich
%              s2*Ni*G*Ni, Ni = inv(Aw'*Aw), G = Aw'*R*Aw, R(i,j) = r^|i-j|,
%              for every column (bias, trend, the periodic terms, Periods and
%              Breaks), with Aw the sqrt(w)-scaled design. s2 = rss/tr(M*R),
%              M = I - Aw*Ni*Aw' over the epochs with w > 0, is unbiased when
%              the noise is AR(1) with that r; with r = 0 it is resVar. The
%              lag is in SAMPLE order, |i-j| counts rows, not years: at a gap
%              in the epochs the two samples either side are treated as
%              neighbours, so the correlation across a gap is overstated, and
%              a zero-weight epoch still counts as a lag.
%              Monte Carlo (40000 AR(1) series, monthly, sample scatter /
%              rms claimed sigma, [bias trend cosA sinA cosSA sinSA]):
%                phi 0.6 T 120: 1.01 1.01 1.02 1.02 0.985 0.984
%                phi 0.3 T 120: 1.02 1.03 1.03 1.03 1.01  1.00
%                phi 0.6 T  60: 1.03 1.02 1.04 1.04 0.979 0.982
%                phi 0.8 T 180: 0.986 0.989 1.00 1.00 0.983 0.987
%              (white-noise sigmas understate the phi 0.6 trend scatter
%              2.0x). The remaining few percent come from the sample r.
%     Breaks (double.empty(1,0))  (1 x B) double  epochs [decimal
%         years] of continuous piecewise-linear trend hinges; each adds a
%         max(0, t - tb) column to the design matrix
%
%   Outputs
%     model      P x T          fitted deterministic part
%     Xres       P x T          X - model
%     coef       ncol x P       [bias; trend; cosA; sinA; cosSA; sinSA;
%                                cosP1; sinP1; ...; hinge1; ...],
%                                ncol = 6 + 2*numel(Periods) + numel(Breaks)
%     A          T x ncol       design matrix (unweighted)
%     coefSigma  ncol x P       1-sigma per coefficient: sqrt(resVar_p *
%                               diag(inv(A'WA))); OLS formula, validated by
%                               Monte Carlo (ratios 0.99-1.02); the AR(1)
%                               sandwich under ARCorrect. For
%                               Robust=true the final IRLS weights enter W
%                               (approximation, documented).
%     resVar     1 x P          residual variance rss/(nnz(w > 0) - ncol),
%                               rss the weighted residual sum of squares;
%                               zero-weight epochs do not count (with w = 0
%                               on some epochs the sigmas equal those of
%                               the fit to the others)
%     ar1        1 x P          bias-corrected lag-1 residual auto-
%                               correlation actually applied (clamped to
%                               [0, 0.99]; 0 when ARCorrect=false or
%                               T <= ncol + 2)
%
%   Error identifiers
%     shLowLevel:fitDeterministicModel:sizeMismatch
%         X does not have numel(TYEARS) columns
%     shLowLevel:fitDeterministicModel:badWeights
%         Weights is not T x 1 (T = numel(TYEARS)) or holds a negative
%         value
%     shLowLevel:fitDeterministicModel:fewEpochs
%         warning - fewer epochs with w > 0 than model parameters, so the fit has no
%         redundancy and the sigmas come back NaN
%
%   References
%     Kendall, M. G. (1954), Note on bias in the estimation of
%       autocorrelation.
%     Marriott, F. H. C., Pope, J. A. (1954), Bias in the estimation of
%       autocorrelations.
%
%   Claude (Fable 5), 2026-08-07 (extends the 2026-08-07 6-parameter fit).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    X double
    tYears (:,1) double
                                     % appends max(0, t - tb) columns -
                                     % continuous piecewise-linear trend.
                                     % NOT passed through climatology
                                     % (fixed schema); use
                                     % shSeries.trendBreaks.
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "fitDeterministicModel", ["Weights"], varargin);
data = dataArguments_fitDeterministicModel(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
T = numel(tYears);
assert(size(X,2) == T, 'shLowLevel:fitDeterministicModel:sizeMismatch', ...
    'X must be P x T with T = numel(tYears).');

t0 = opts.T0;
if isnan(t0), t0 = mean(tYears); end
tc = tYears - t0;
A = [ones(T,1), tc, cos(2*pi*tc), sin(2*pi*tc), cos(4*pi*tc), sin(4*pi*tc)];
for p_ = opts.Periods
    A = [A, cos(2*pi*tc/p_), sin(2*pi*tc/p_)]; %#ok<AGROW>
end
for tb = opts.Breaks
    A = [A, max(tYears(:) - tb, 0)]; %#ok<AGROW>   % hinge (v2.4)
end
ncol = size(A, 2);

w = opts.Weights;
if isempty(w), w = ones(T,1); end
assert(numel(w) == T && all(w >= 0), 'shLowLevel:fitDeterministicModel:badWeights', ...
    'Weights must be T x 1, nonnegative.');
if nnz(w > 0) <= ncol
    warning('shLowLevel:fitDeterministicModel:fewEpochs', ...
        'Only %d weighted epochs for %d parameters; sigmas will be NaN.', ...
        nnz(w > 0), ncol);
end
sw = sqrt(w);
Aw = A .* sw;

Wfin = [];
if ~opts.Robust
    coef = Aw \ (sw .* X');                     % ncol x P
else
    [coef, Wfin] = huberFit(X, A, Aw, sw, w, opts);
end

model = (A * coef)';                            % P x T
Xres  = X - model;

if nargout >= 5
    [coefSigma, resVar, ar1] = coefficientSigmas(Xres, A, Aw, sw, w, Wfin, opts);
end
end

function [coef, Wfin] = huberFit(X, A, Aw, sw, w, opts)
%HUBERFIT Huber IRLS per coefficient: the coefficients and the final IRLS weights.
[T, ncol] = size(A);
P = size(X,1);
coef = zeros(ncol, P);
Wfin = ones(T, P);
for p = 1:P
    y = X(p,:)';
    c = Aw \ (sw .* y);
    wr = w;
    for it = 1:opts.MaxIter
        r = y - A*c;
        s = 1.4826 * median(abs(r - median(r)));
        if s <= 0, break; end
        hub = min(1, opts.HuberK ./ max(abs(r)/s, eps));
        wr = w .* hub;
        swr = sqrt(wr);
        cNew = (A .* swr) \ (y .* swr);
        if norm(cNew - c) <= 1e-12 * max(norm(c), 1), c = cNew; break; end
        c = cNew;
    end
    coef(:,p) = c;
    Wfin(:,p) = wr;
end
end

function [coefSigma, resVar, ar1] = coefficientSigmas(Xres, A, Aw, sw, w, Wfin, opts)
%COEFFICIENTSIGMAS the 1-sigma of every coefficient, the residual variances and the
%   AR(1) correlations applied; WFIN holds the final IRLS weights under Robust.
[T, ncol] = size(A);
P = size(Xres, 1);
ar1 = zeros(1, P);
nPos = nnz(w > 0);                          % zero-weight epochs carry no
dof = max(nPos - ncol, 1);                  % information (N-006)
coefSigma = nan(ncol, P);
resVar = nan(1, P);
if nPos > ncol
    if ~opts.Robust
        Nw = Aw' * Aw;
        Ni = inv(Nw);
        dN = diag(Ni);                      % shared across coefficients
        rw = Xres .* (sw');                 % weighted residuals, P x T
        resVar = sum(rw.^2, 2)' / dof;
        coefSigma = sqrt(dN * resVar);      % ncol x P
    else
        for p = 1:P
            swr = sqrt(Wfin(:,p));
            Awp = A .* swr;
            rw = swr .* Xres(p,:)';
            resVar(p) = sum(rw.^2) / dof;
            coefSigma(:,p) = sqrt(diag(inv(Awp'*Awp)) * resVar(p));
        end
    end
    if opts.ARCorrect && T > ncol + 2
        for p = 1:P
            r = Xres(p, :)';
            den = sum(r.^2);
            if den > 0
                ar1(p) = min(max(sum(r(1:end-1) .* r(2:end)) / den, 0), 0.99);
            end
        end
        % Kendall/Marriott-Pope first-order bias correction (v2.5):
        % the sample r1 is biased low by ~(1+3r1)/T.
        ar1 = min(max(ar1 + (1 + 3 * ar1) / T, 0), 0.99);
        % Sandwich covariance under AR(1) noise (N-005): the weighted
        % noise sqrt(w_i)*e_i has covariance s2 * r^|i-j|, lag in
        % sample order, so Cov = s2 * Ni * G * Ni with
        % G = Aw' * R(r) * Aw and Ni = inv(Aw' * Aw). s2 is the
        % unbiased estimate under that model, rss / tr(M R) with
        % M = I - Aw*Ni*Aw' over the nPos weighted epochs, so
        % tr(M R) = nPos - tr(Ni * G). With r = 0 both reduce to the
        % white-noise sigma above.
        if ~opts.Robust
            rss = sum(rw.^2, 2)';               % 1 x P
            G = arLagSum(Aw, ar1);              % ncol^2 x P, vec(G)
            coefSigma = arSandwichSigma(Ni, G, rss, nPos);
        else
            for p = 1:P
                swr = sqrt(Wfin(:,p));
                Awp = A .* swr;
                rss = sum((swr .* Xres(p,:)').^2);
                Nip = inv(Awp' * Awp);
                G = arLagSum(Awp, ar1(p));
                coefSigma(:,p) = arSandwichSigma(Nip, G, rss, ...
                    nnz(Wfin(:,p) > 0));
            end
        end
    end
end
end

function G = arLagSum(Aw, r)
%ARLAGSUM vec(Aw' * R * Aw) for R(i,j) = r^|i-j|, one column per r.
%   Sum over the lags l of r^l * (C_l + C_l'), C_l = Aw(1:T-l,:)' *
%   Aw(1+l:T,:), so the T x T matrix R is never formed.
[T, ncol] = size(Aw);
S = zeros(ncol * ncol, T);
for l = 0:T-1
    Cl = Aw(1:T-l, :)' * Aw(1+l:T, :);
    if l > 0
        Cl = Cl + Cl';
    end
    S(:, l+1) = Cl(:);
end
G = S * (r(:) .^ (0:T-1))';
end

function sig = arSandwichSigma(Ni, G, rss, nPos)
%ARSANDWICHSIGMA sqrt(diag(s2 * Ni * G * Ni)), s2 = rss / (nPos - tr(Ni*G)).
ncol = size(Ni, 1);
K = zeros(ncol, ncol * ncol);
for k = 1:ncol
    K(k, :) = kron(Ni(:, k), Ni(:, k))';
end
s2 = rss ./ (nPos - Ni(:)' * G);
sig = sqrt((K * G) .* s2);
end

function data = dataArguments_fitDeterministicModel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Weights (:,1) double = []
end
end
