function s = vceRescale(noiseCov, Xres, idx, varargin)
%VCERESCALE Per-month variance factors for the noise covariance shape.
%   s = shLowLevel.vceRescale(noiseCov, Xres, idx) estimates one variance
%   factor per month such that the month's noise covariance is
%   s(t) * noiseCov. The factor is the robust (median-based,
%   chi-square(1) corrected) ratio between the observed squared residuals
%   and the formal variances, evaluated over noise-dominated coefficients
%   (n >= Nmin, default round(2/3 * idx.Lmax)). This is the single-component
%   Helmert VCE specialization; it absorbs the month-to-month noise level
%   changes (orbit geometry, beta-prime angle, instrument state) that a
%   stationary filter ignores.
%
%   Inputs
%     noiseCov  (P x P) double, or (1,1) struct  the formal noise covariance
%           of one month in idx ordering, or the block container of
%           shLowLevel.buildNoiseCov(Assemble = "blocks"); only its
%           diagonal is read
%     Xres  (P x T) double  residual coefficient vectors, one month per
%           column, idx ordering; finite
%     idx   (1,1) struct  shLowLevel.shIndex of the coefficients
%
%   Options
%     Nmin (round(2/3 * idx.Lmax))  (1 x 1) double  lower bound of the
%             noise-dominated degree band
%     Rows (true(0,1))  (P x 1) logical  row mask restricting the
%             variance-component estimation to a subset of the
%             coefficient vector. Empty: no restriction. This is how
%             tvANSFilter's VCEBands gets one factor per order band - it
%             calls this function once per band and assembles the rows
%             itself.
%
%   Outputs
%     s          (T x 1) double   one noise variance factor per month
%
%   A NaN or Inf residual is refused, not scaled: a median of NaN has no
%   meaningful factor, and the eps floor below must not turn it into
%   near-infinite weight. Drop gap months before the fit.
%
%   Error identifiers
%     shLowLevel:vceRescale:noRows
%         no coefficient is left at degree >= Nmin (and in Rows, when
%         given) - lower Nmin
%     shLowLevel:vceRescale:notFinite
%         XRES holds a NaN or Inf
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    noiseCov   % (P,P) double, or block struct from buildNoiseCov(Assemble='blocks')
    Xres double
    idx (1,1) struct
end
arguments (Repeating)
    varargin
end
opts = shLowLevel.internal.optionsEntry("vceRescale", string.empty, varargin);
if isempty(opts.Nmin), opts.Nmin = round(2/3 * idx.Lmax); end   % derived from idx
if ~all(isfinite(Xres), 'all')
    bad = find(any(~isfinite(Xres), 1));
    error('shLowLevel:vceRescale:notFinite', ...
        'Xres holds NaN or Inf in month(s) %s - drop gap months first.', ...
        mat2str(bad));
end
hi = idx.n >= opts.Nmin;
if ~isempty(opts.Rows)
    hi = hi & opts.Rows(:);
end
assert(any(hi), 'shLowLevel:vceRescale:noRows', ...
    'No coefficients above Nmin - lower it.');
if isstruct(noiseCov), d = noiseCov.diagN; else, d = diag(noiseCov); end
T  = size(Xres, 2);
s  = zeros(T, 1);
chi2med = 0.454936423119573;                 % median of chi-square(1)
for t = 1:T
    s(t) = median(Xres(hi, t).^2 ./ d(hi)) / chi2med;
end
s = max(s, eps);
end
