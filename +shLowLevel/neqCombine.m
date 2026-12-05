function [x, out] = neqCombine(neqs, opts)
%NEQCOMBINE VCE-weighted combination on the normal-equation level.
%
%   [X, OUT] = shLowLevel.neqCombine(NEQS) combines K normal equations
%   into one solution the COST-G way - on the normal-equation level,
%   BEFORE solving - with one variance component per contribution,
%   estimated by Foerstner/Koch iteration with partial redundancies:
%       N     = sum_i (1/s_i^2) N_i,  b = sum_i (1/s_i^2) b_i
%       x     = N^-1 b
%       Om_i  = ltpl_i - 2 x' b_i + x' N_i x     (= v_i' P_i v_i)
%       r_i   = nobs_i - (1/s_i^2) tr(N^-1 N_i)  (partial redundancy)
%       s_i^2 = Om_i / r_i
%   The redundancy invariant sum(r_i) = sum(nobs_i) - P holds at every
%   iteration and is asserted. This is the rigorous sibling of
%   shLowLevel.combineCenters, which combines on the SOLUTION level
%   with approximate noise shapes; here the full information content
%   of each contribution enters (Kvas 2019, Sec. 2.1-2.2 formalism).
%
%   CONSISTENT BACKGROUNDS REQUIRED, stated loudly: every N_i, b_i and
%   ltpl_i must refer to the SAME background models and parametrization
%   (same shLowLevel.shIndex ordering). Mixing backgrounds combines
%   apples with oranges and no algebra will warn you - align first.
%
%   Inputs
%     neqs  (1 x K) struct  one contribution each, in EITHER form:
%           N (P x P double), b (P x 1 double), and for VCE also
%           ltpl (1 x 1 double, l'Pl of the contribution) and
%           nobs (1 x 1 double, its observation count); OR directly a
%           shLowLevel.readSINEX result with kind = 'NEQ' (fields M, x,
%           stats): then N = M, b = M*x, ltpl/nobs from stats (the
%           +SOLUTION/STATISTICS block; v3.20 readSINEX parses it).
%           A readSINEX NEQ with a non-empty M wins over N and b; N and
%           b are used only when both are non-empty. ltpl and nobs are
%           each NaN when absent or empty. An M without kind 'NEQ' (a
%           covariance) is never read as a normal matrix. Changed in
%           10.7.0: before, N/b won over M when both were present, and an
%           empty wsos or nobs in stats was not read as missing.
%           An optional field name labels the contribution.
%
%   Options
%     Weights ([])      (K x 1) double  FIXED weights w_i = 1/s_i^2:
%           skips the VCE iteration entirely (then ltpl/nobs are not
%           needed); [] runs VCE, which REQUIRES ltpl and nobs on every
%           contribution and errors loudly otherwise - no silent noise
%           assumptions
%     MaxIter (20)      (1 x 1) VCE iteration cap
%     Tol (1e-6)        (1 x 1) relative change of all s_i^2 to stop
%     ReturnCov (false) also return Cx = N^-1 (P x P inverse - costly
%           for large P, off by default)
%     Covariance (unset)  DEPRECATED since 10.5.0: use ReturnCov; removed in 11.0.0.
%
%   Outputs
%     x    (P x 1) double  combined solution
%     out  (1,1) struct  fields
%          sigma2      (K x 1) double  final variance factors; the fixed
%                      1./Weights when those were given
%          w           (K x 1) double  = 1./sigma2
%          redundancy  (K x 1) double  partial redundancies; NaN in fixed
%                      mode, where nothing was estimated
%          nIter       (1,1) double   VCE iterations used
%          converged   (1,1) logical  whether it converged
%          N           (P x P) double  the combined normal matrix
%          Cx          (P x P) double  its inverse; ReturnCov=true only
%          names       (K x 1) string  the contributor labels
%
%   Example  % two centers, same month, same background
%     a = shLowLevel.readSINEX(fileA, Idx = idx);
%     b = shLowLevel.readSINEX(fileB, Idx = idx);
%     [x, out] = shLowLevel.neqCombine([a, b]);
%     disp(out.sigma2')          % who carries how much noise power
%
%   Numerics pre-validated in Python (tools/dev/validate_neqcombine.py,
%   5 checks: fixed == stacked GLS, factor recovery, redundancy
%   invariant, combined beats singles, equal-noise symmetry).
%
%   Error identifiers
%     shLowLevel:neqCombine:badInput
%         a contribution carries neither non-empty N and b nor a readSINEX
%         M and x
%     shLowLevel:neqCombine:badWeights
%         Weights does not have one entry per contribution
%     shLowLevel:neqCombine:empty
%         no contribution was given
%     shLowLevel:neqCombine:needStats
%         VCE needs ltpl and nobs on every contribution; supply them or
%         pass fixed Weights
%     shLowLevel:neqCombine:noConvergence
%         warning - VCE did not converge within MaxIter
%     shLowLevel:neqCombine:nonpositiveRedundancy
%         a contribution's partial redundancy is <= 0, so its variance
%         factor is undefined - fix nobs or pass fixed Weights
%     shLowLevel:neqCombine:notNEQ
%         a contribution carries a non-empty M without kind 'NEQ' (e.g. a
%         covariance) and no non-empty N and b
%     shLowLevel:neqCombine:redundancyInvariant
%         sum(redundancy) ~= sum(nobs) - P: a numerical breakdown inside
%         the VCE iteration, checked because it is cheap
%     shLowLevel:neqCombine:sizeMismatch
%         a contribution's N or b does not have the dimension of the first
%     shLowLevel:neqCombine:deprecatedName
%         warning - Covariance was given; its value is used as ReturnCov,
%         which replaces it
%
%   References
%     Foerstner, W. (1979), Ein Verfahren zur Schaetzung von Varianz- und
%       Kovarianzkomponenten.
%     Koch, K.-R. (1999), Parameter estimation and hypothesis testing in
%       linear models, 2nd ed., Springer (variance component estimation).
%     Kvas, A. (2019), Estimation of high-frequency mass variations from
%       satellite data in near real-time, PhD thesis, TU Graz
%       (Verlag der TU Graz 2020, doi:10.3217/978-3-85125-771-7), Secs. 2.1-2.2.
%     Jaeggi, A., Meyer, U., Lasser, M., et al. (2020), International
%       Combination Service for Time-Variable Gravity Fields (COST-G):
%       start of operational phase and future perspectives (the COST-G
%       combination concept).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-17, 22:40 UTC.

arguments
    neqs (1,:) struct
    opts.Weights (:,1) double = []
    opts.MaxIter (1,1) double {mustBeInteger, mustBePositive} = 20
    opts.Tol (1,1) double {mustBePositive} = 1e-6
    opts.ReturnCov (1,1) logical = false
    opts.Covariance (1,1) logical
end
if isfield(opts, 'Covariance')
    warning('shLowLevel:neqCombine:deprecatedName', ...
        ['Covariance is deprecated since 10.5.0 and will be removed in 11.0.0; ' ...
         'pass ReturnCov instead.']);
    opts.ReturnCov = opts.Covariance;
end

K = numel(neqs);
if K < 1
    error('shLowLevel:neqCombine:empty', 'Need at least one contribution.');
end
fixed = ~isempty(opts.Weights);
if fixed && numel(opts.Weights) ~= K
    error('shLowLevel:neqCombine:badWeights', ...
        'Weights has %d entries for %d contributions.', numel(opts.Weights), K);
end

% ---- normalize contributions to N, b (, ltpl, nobs)
[Nc, bc, ltpl, nobs, names] = normaliseContributions(neqs);
P = checkSizes(Nc, bc);
if ~fixed && (any(isnan(ltpl)) || any(isnan(nobs)))
    error('shLowLevel:neqCombine:needStats', ...
        ['VCE needs ltpl and nobs on every contribution (missing on %d ' ...
         'of %d). Provide them (SINEX +SOLUTION/STATISTICS; readSINEX ' ...
         'parses it since v3.20) or pass fixed Weights.'], ...
        nnz(isnan(ltpl) | isnan(nobs)), K);
end

% ---- iterate
if fixed
    s2 = 1 ./ opts.Weights;
    nIter = 1; converged = true;
    red = NaN(K, 1);
else
    [s2, red, nIter, converged] = vceIterate(Nc, bc, ltpl, nobs, P, opts.MaxIter, opts.Tol);
end
[N, b] = accumulate(Nc, bc, s2);
x = N \ b;

out = struct('sigma2', s2, 'w', 1 ./ s2, 'redundancy', red, ...
    'nIter', nIter, 'converged', converged, 'N', N, 'names', names);
if opts.ReturnCov
    out.Cx = inv(N);
end
if ~fixed && ~converged
    warning('shLowLevel:neqCombine:noConvergence', ...
        'VCE not converged after %d iterations (last rel. change of s^2 above %.1e).', ...
        opts.MaxIter, opts.Tol);
end
end

% ---------------------------------------------------------------- local
function [N, b] = accumulate(Nc, bc, s2)
%ACCUMULATE the weighted sums N = sum_i N_i / s2_i and b = sum_i b_i / s2_i.
N = Nc{1} / s2(1); b = bc{1} / s2(1);
for i = 2:numel(Nc)
    N = N + Nc{i} / s2(i);
    b = b + bc{i} / s2(i);
end
end

function [Nc, bc, ltpl, nobs, names] = normaliseContributions(neqs)
%NORMALISECONTRIBUTIONS each contribution's N, b, ltpl, nobs (NaN where absent) and
%   name, from either form.
K = numel(neqs);
Nc = cell(1, K); bc = cell(1, K);
ltpl = NaN(K, 1); nobs = NaN(K, 1);
names = strings(K, 1);
for i = 1:K
    e = neqs(i);
    [Nc{i}, bc{i}, ltpl(i), nobs(i), form] = normalEquation(e);
    if form == "notNEQ"
        error('shLowLevel:neqCombine:notNEQ', ...
            'Contribution %d: readSINEX struct without kind=''NEQ''.', i);
    elseif form == "none"
        error('shLowLevel:neqCombine:badInput', ...
            'Contribution %d carries neither N/b nor a readSINEX M/x.', i);
    end
    if isfield(e, 'name') && ~isempty(e.name), names(i) = string(e.name); end
end
end

function P = checkSizes(Nc, bc)
%CHECKSIZES the first contribution's dimension P; refuses any N or b not of it.
P = size(Nc{1}, 1);
for i = 1:numel(Nc)
    if ~isequal(size(Nc{i}), [P P]) || numel(bc{i}) ~= P
        error('shLowLevel:neqCombine:sizeMismatch', ...
            'Contribution %d: N must be %d x %d and b %d x 1.', i, P, P, P);
    end
end
end

function [s2, red, nIter, converged] = vceIterate(Nc, bc, ltpl, nobs, P, maxIter, tol)
%VCEITERATE Foerstner/Koch variance components s2 with the partial redundancies red,
%   iterated until the relative change of every s2 is below tol or maxIter is reached.
K = numel(Nc);
s2 = ones(K, 1);
converged = false;
red = NaN(K, 1);
for nIter = 1:maxIter
    [N, b] = accumulate(Nc, bc, s2);
    x = N \ b;
    Ninv = inv(N);
    s2new = zeros(K, 1);
    for i = 1:K
        Om = ltpl(i) - 2 * (x.' * bc{i}) + x.' * (Nc{i} * x);
        red(i) = nobs(i) - trace(Ninv * Nc{i}) / s2(i); %#ok<MINV>
        if red(i) <= 0
            error('shLowLevel:neqCombine:nonpositiveRedundancy', ...
                ['Contribution %d has partial redundancy %.3g <= 0 - ' ...
                 'fewer observations than effective parameters. VCE is ' ...
                 'undefined; fix nobs or pass fixed Weights.'], i, red(i));
        end
        s2new(i) = Om / red(i);
    end
    % invariant: sum(red) == sum(nobs) - P (asserted, cheap insurance)
    assert(abs(sum(red) - (sum(nobs) - P)) < 1e-6 * max(1, sum(nobs)), ...
        'shLowLevel:neqCombine:redundancyInvariant', ...
        'Redundancy invariant violated: numerical breakdown.');
    if max(abs(s2new - s2) ./ s2) < tol
        s2 = s2new; converged = true; break
    end
    s2 = s2new;
end
end
