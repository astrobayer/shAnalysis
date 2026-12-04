function x = chi2Quantile(p, k)
%CHI2QUANTILE Chi-square quantile without toolboxes (exact).
%
%   X = shLowLevel.chi2Quantile(P, K) is the chi-square quantile
%   chi2inv(P, K), computed as
%       x = 2 * gammaincinv(p, k/2)
%   since the chi-square CDF with k degrees of freedom is the regularised
%   lower incomplete gamma function P(k/2, x/2). gammaincinv is base
%   MATLAB; chi2inv is Statistics Toolbox (the same reason shLowLevel.pctile
%   exists instead of prctile).
%
%   Accuracy, MEASURED against the closed forms 2*erfinv(p)^2 (k = 1)
%   and -2*log1p(-p) (k = 2): relative error <= 1.1e-14 for p from 0.01
%   to 1 - 1e-6; 5.8e-11 at p = 1e-6, k = 1 (gammaincinv's own accuracy
%   deep in the lower tail). Published table values (chi2 0.95 quantiles
%   3.841, 5.991, 18.307 for k = 1, 2, 10) agree to their 3 decimals.
%
%   Inputs
%     p  (any size) double  probability level(s) in (0, 1)
%     k  (1 x 1) double     degrees of freedom, k >= 1
%
%   Outputs
%     x  (size of p) double  chi-square quantile(s)
%
%   Example
%     thr = shLowLevel.chi2Quantile(1 - 1e-3, 1677);   % QC threshold
%
%   Reference: Abramowitz & Stegun (1964), section 26.4 (the chi-square
%   CDF as an incomplete gamma function).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-17, 23:55 UTC.

arguments
    p double {mustBeInRange(p, 0, 1, "exclusive")}
    k (1,1) double {mustBeInteger, mustBePositive}
end

x = 2 * gammaincinv(p, k / 2);
end
