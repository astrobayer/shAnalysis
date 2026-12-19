function out = mcPropagate(fun, g, varargin)
%MCPROPAGATE Monte-Carlo uncertainty propagation through arbitrary chains.
%
%   OUT = shLowLevel.mcPropagate(FUN, G) draws coefficient samples consistent
%   with the formal errors of the shCoefficients G, pushes each through
%   FUN, and returns empirical statistics - uncertainty propagation for
%   ANY functional (filtered grids, basin averages, amplitude maps, ...)
%   without deriving analytic formulas, and the standard cross-check for
%   every analytic sigma in this toolbox.
%
%   Sampling models:
%     default        independent Gaussian per coefficient from
%                    G.sigmaC / G.sigmaS (NaN sigmas -> not perturbed)
%     Cov=M, Idx=idx correlated sampling from a full P x P covariance
%                    (e.g. shLowLevel.readSINEX(..., Output="covariance").M
%                    reordered via Index=idx) - Cholesky factorization
%
%   Inputs
%     fun   (1,1) function handle  y = fun(gs), gs an shCoefficients
%           sample; y numeric (any fixed size, column-ized)
%     g     (1,1) shCoefficients   with sigmas (or Cov supplied)
%
%   Options
%     N (500)            (1,1) double  number of samples, a positive
%                        integer
%     Cov ([])           (P x P) double  full covariance in Idx ordering;
%                        [] samples from the sigmas of G
%     Idx (struct([]))   (1,1) struct  the shLowLevel.shIndex of Cov;
%                        required with Cov
%     Seed ([])          (1,1) double  rng seed for reproducibility; the
%                        caller's global rng state is restored on return.
%                        [] draws from the current rng state
%     KeepSamples (false)  (1,1) logical  also return the draws in
%                        OUT.samples
%
%   Outputs
%     out  (1,1) struct  Monte-Carlo moments of the functional, fields
%          mean   size(fun(g)) double  sample mean
%          sigma  size(fun(g)) double  sample 1-sigma (N-1 normalization),
%                 accumulated about fun(G), so a mean far larger than
%                 sigma does not cancel it (a C20 functional, mean
%                 -4.8e-4 and sigma 1e-11: 0.986-0.998 of the true sigma
%                 at N = 2000 over three seeds, within the MC error)
%          N      (1,1) double         number of samples drawn
%          samples (K x N) double      only when KeepSamples=true;
%                 K = numel(fun(g)), one column-ized draw per column
%
%   MC error of sigma itself ~ sigma/sqrt(2N) (~3 percent at N=500).
%
%   An entry the functional returns as NaN or Inf - at fun(G) or in any
%   draw - has a NaN or Inf mean and a NaN sigma, never sigma 0. The
%   other entries are unaffected.
%
%   Error identifiers
%     shLowLevel:mcPropagate:badCov
%         Cov is not P x P for the supplied Idx
%     shLowLevel:mcPropagate:covNotPD
%         Cov is not positive definite, so it has no Cholesky factor
%     shLowLevel:mcPropagate:needIdx
%         Cov= was given without the matching Idx= (shLowLevel.shIndex),
%         so the sample ordering is unknown
%     shLowLevel:mcPropagate:noSigmas
%         G carries no formal errors and no Cov/Idx was given
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).
arguments
    fun (1,1) function_handle
    g (1,1) shCoefficients
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("mcPropagate", ["Cov" "Idx"], varargin);
data = dataArguments_mcPropagate(dataPairs{:});
if ~isempty(opts.Seed)
    rngCaller = rng;
    restoreRng = onCleanup(@() rng(rngCaller)); %#ok<NASGU> restored on return
    rng(opts.Seed);
end

useCov = ~isempty(data.Cov);
if useCov
    assert(~isempty(fieldnames(data.Idx)), 'shLowLevel:mcPropagate:needIdx', ...
        'Cov sampling requires Idx = shLowLevel.shIndex(...) matching Cov ordering.');
    idx = data.Idx;
    assert(isequal(size(data.Cov), [idx.P idx.P]), 'shLowLevel:mcPropagate:badCov', ...
        'Cov must be P x P for the supplied Idx (P = %d).', idx.P);
    [L, flag] = chol((data.Cov + data.Cov')/2, 'lower');
    assert(flag == 0, 'shLowLevel:mcPropagate:covNotPD', ...
        'Cov is not positive definite.');
else
    sC = g.sigmaC; sS = g.sigmaS;
    if isempty(sC) || all(isnan(sC(:)))
        error('shLowLevel:mcPropagate:noSigmas', ...
            'G carries no formal errors; supply Cov/Idx instead.');
    end
    sC(~isfinite(sC)) = 0;
    if isempty(sS), sS = zeros(size(sC)); end
    sS(~isfinite(sS)) = 0;
end

y0 = fun(g); y0 = y0(:);
M = numel(y0);
% moments of d = y - y0, not of y: a one-pass acc2/N - mu^2 on y cancels
% catastrophically when |mean| >> sigma; about y0 the two terms are of
% the size of sigma^2
acc = zeros(M, 1); acc2 = zeros(M, 1);
if opts.KeepSamples, smp = zeros(M, opts.N); end
for k = 1:opts.N
    gs = g;
    if useCov
        dx = L * randn(idx.P, 1);
        [dC, dS] = shLowLevel.csFromVec(dx, idx);
        n1 = size(g.C, 1);
        gs = shCoefficients(g.C + dC(1:n1, 1:n1), g.S + dS(1:n1, 1:n1), ...
            GM = g.GM, R = g.R, Epoch = g.epoch);
    else
        gs = shCoefficients(g.C + sC .* randn(size(sC)), ...
            g.S + sS .* randn(size(sS)), GM = g.GM, R = g.R, Epoch = g.epoch);
    end
    y = fun(gs); y = y(:);
    d = y - y0;
    acc = acc + d; acc2 = acc2 + d.^2;
    if opts.KeepSamples, smp(:, k) = y; end
end
dm = acc / opts.N;                         % mean of y - y0
mu = y0 + dm;
v = acc2 / opts.N - dm.^2;
v(v < 0) = 0;                              % rounding; NaN stays NaN
sg = sqrt(v * opts.N / max(opts.N - 1, 1));
out = struct('mean', reshape(mu, size(fun(g))), ...
    'sigma', reshape(sg, size(fun(g))), 'N', opts.N);
if opts.KeepSamples, out.samples = smp; end
end

function data = dataArguments_mcPropagate(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Cov double = []
    data.Idx struct = struct([])
end
end
