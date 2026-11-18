function [mCorr, info] = leakageCorrect(grid, latDeg, lonDeg, opts)
%LEAKAGECORRECT Iterative forward modelling of filter leakage/attenuation.
%
%   [MCORR, INFO] = shLowLevel.leakageCorrect(GRID, LATDEG, LONDEG,
%   Filter = ...) recovers the mass field that, pushed through the SAME
%   processing chain the data saw, reproduces the observed filtered
%   GRID. The chain F is analysis -> filter -> synthesis, and the
%   correction is the fixed-point iteration
%
%       m_(k+1) = m_k + Gain * (GRID - F(m_k)),      m_0 = GRID
%
%   which converges to a field whose filtered image matches the
%   observation. Filtering a GRACE solution removes real signal and
%   spreads it across basin boundaries; forward modelling puts it back
%   without needing an external model of the signal itself - only the
%   filter has to be known. That is its advantage over scaling factors
%   (shLowLevel.gridScaling), which need a model whose spatial pattern
%   you must trust.
%
%   Mask = LOGICAL confines the solution to pixels where mass is known
%   to live (a basin, a land mask, an ice sheet). This is the standard
%   and much better conditioned variant: the iteration then only has to
%   explain the observation with mass inside the region, so leakage into
%   the surroundings is removed rather than redistributed.
%
%   THE MASK MUST COVER EVERY REGION THAT CAN HOLD MASS, NOT ONLY THE
%   ONE YOU ARE MEASURING. This is the mistake that costs most: a mask
%   drawn around the target alone tells the iteration that mass exists
%   nowhere else, so signal from neighbouring sources is forced into the
%   target and the result is biased HIGH. Include the neighbours in the
%   mask and integrate the corrected field over the target afterwards.
%   Measured against the published GravIS Greenland series (COST-G RL02,
%   -231.1 Gt/yr over the matching span): a Greenland-only mask gives
%   -259.8 Gt/yr (+12%), while a mask that also admits the Canadian
%   Arctic, Iceland and Svalbard gives -242.5 Gt/yr (+5%) - with the
%   neighbours absorbing -112 Gt/yr that the first mask had nowhere to
%   put. The union mask also converges faster.
%
%   Inputs
%     grid       (nLat x nLon) double   observed FILTERED field, in the
%                units you want back (EWH [m], mass, ...)
%     latDeg     (1 x nLat | nLat x 1) double  geocentric latitudes [deg]
%     lonDeg     (1 x nLon | nLon x 1) double  longitudes [deg]
%
%   STOPPING IS REGULARISATION. This is an ill-posed inverse problem and
%   the iteration SEMICONVERGES: the error against the truth falls,
%   reaches a minimum, and then RISES again as the iteration begins to
%   fit noise. Meanwhile the residual keeps shrinking, so "iterate until
%   nothing changes" is precisely the wrong instruction - on the
%   reference problem in tools/dev/validate_stopping.py the final
%   solution is 361x worse than the best one, and a step-size tolerance
%   of 1e-3 stops 89x past the optimum (1e-4 never triggers at all).
%
%   Give NOISELEVEL and the run stops on the discrepancy principle
%   (Morozov): as soon as the residual reaches the noise level of the
%   data, because fitting the data more closely than its own noise is
%   fitting noise. On the reference problem that lands within 2% of the
%   best attainable solution. Without NoiseLevel the iteration is
%   UNREGULARISED, the answer depends on MaxIter, and a warning says so.
%
%   Options
%     NoiseLevel (0)  RMS noise of GRID, in GRID's units. The standard
%             estimate is the RMS of the field over the open ocean far
%             from any signal (> 1000 km from the coast), which is what
%             GRACE processing centres use as a noise metric. 0 disables
%             the discrepancy principle and falls back to Tol
%     ResidualRegion ([])  where the discrepancy principle measures the
%             residual. [] uses MASK when one is given, and the whole
%             grid otherwise. This matters: with a mask the model
%             describes ONE region while the data contains every other
%             mass signal on the globe, so a global residual never falls
%             to the noise level and the principle never fires. On the
%             GravIS Greenland case the residual was 0.0085 globally
%             against 0.0008 near the mask, with a noise level of 0.0024
%     Tau (1.2)  safety factor in the discrepancy principle; stop when
%             rms(residual) <= Tau * NoiseLevel. Values of 1.2 to 1.5
%             land nearest the optimum, 1.0 slightly overfits
%     Filter ("gauss300")  the chain the DATA saw: "none" |
%             "gauss<radiusKm>" | "DDKn" | a W struct from
%             shLowLevel.readDDK / shLowLevel.designFilter. Getting this
%             wrong is the one way to make the correction meaningless -
%             it must be the filter actually applied to the data
%     Mask ([])  (nLat x nLon) logical  confine the solution to these
%             pixels ([]: unconstrained, global)
%     Nmax (NaN)  expansion degree of the intermediate analysis
%             (NaN: floor((nLat - 1) / 2), the highest degree the grid
%             supports)
%     Gain (1)  relaxation factor. Values up to about 3 accelerate
%             convergence; large values DIVERGE (validated: 5 diverges
%             on the reference problem), which is detected rather than
%             returned
%     MaxIter (200)  iteration cap. Small regions under a strong
%             filter converge slowly - a 6-degree disc under a 500 km
%             Gaussian needs about 260 iterations at Gain = 1 and about
%             170 at Gain = 2. The FIELD is already accurate long before
%             the step criterion is met (0.997 of the truth after 80 of
%             those 260), so a run that stops at MaxIter is usually
%             usable; check info.step to see how close it got
%     Tol (1e-4)  fallback stopping rule, used ONLY when NoiseLevel is 0.
%             Stop when the relative CHANGE OF THE SOLUTION between
%             two iterations falls below this. Not the residual: with a
%             mask the problem is inconsistent (no field confined to the
%             region reproduces an observation that has energy outside
%             it), so the residual plateaus at a nonzero floor while the
%             solution is converged
%     GM (3.986004415e14)  reference constants used to convert the grid
%             to coefficients and back. They CANCEL in the chain, so the
%             result does not depend on them; they exist so an unusual
%             pair can be matched to the data
%     R (6378136.3)  reference radius [m], see GM
%     Quiet (false)  suppress the per-run summary
%     Algorithm ("auto")  how the chain is applied: "auto" | "operator" |
%             "chain". "chain" runs shAnalysisGrid -> filter ->
%             shSynthesis on every iteration, bitwise the function before
%             v6.2.0. "operator" builds that map once, per order, and
%             applies it as two matrix products per order and iteration -
%             the same map, its rounding reordered (4.7e-15 relative per
%             step, 1.3e-15 after 160 iterations,
%             tools/dev/validate_leakage_operator.py); it needs a ring
%             grid and a degree filter ("none", "gauss<radiusKm>" or a
%             weight vector). "auto" takes the operator where it applies
%             and its factors fit 2 GB (about nmax 500 on 1001 rings), and
%             the chain otherwise - a DDK or designed W struct always
%             keeps the chain. The default changed in v6.2.0; "chain"
%             keeps the earlier result
%
%   Outputs
%     mCorr      (nLat x nLon) double   leakage-corrected field, same
%                units and grid as GRID
%     info  (1,1) struct  fields
%           iterations   (1,1) double  iterations actually run
%           residual     (1,1) double  history(end): max|r| / max|GRID|
%                        of the residual r of the iterate BEFORE the last
%                        update (residualRMS is on the returned field);
%                        with a mask this floors above Tol, and that is
%                        correct
%           history      (1,K) double  that relative max-abs residual per
%                        iteration - plot
%                        it, a rising curve means Gain is too large
%           step         (1,K) double  the relative change of the
%                        solution per iteration; this is what Tol tests
%           stoppedBy    (1,1) string  "discrepancy" | "step" |
%                        "maxIter" | "zeroField". ALWAYS check this: it
%                        says whether the result was regularised
%           residualRMS  (1,1) double  RMS over ResidualRegion of the
%                        residual of the returned field mCorr
%           residualRMSGlobal  (1,1) double  the same over the whole
%                        grid; a large
%                        gap between the two means unmodelled signal
%                        elsewhere
%           noiseLevel   (1,1) double  as given
%           converged    (1,1) logical  whether the criterion was met
%           nmax         (1,1) double  the degree it worked at
%           filter       (1,1) string  the filter it inverted
%           masked       (1,1) logical  whether a mask was in play
%           algorithm    (1,1) string  "operator" | "chain" - the form
%                        the chain was applied in; "none" for a zero field
%
%   The correction is only as good as the filter description and the
%   mask. With an exact mask on a synthetic disc it recovers the truth
%   to better than 1e-3; with no mask it converges more slowly and
%   overshoots at the edges. Python-validated in
%   tools/dev/validate_leakage.py (fixed point, zero-in/zero-out,
%   monotone residual, divergence bound).
%
%   Example
%     ewh = g.synthesis(-89:89, 0:359, Quantity = "ewh", kn = kn);
%     [m, info] = shLowLevel.leakageCorrect(ewh, -89:89, 0:359, ...
%         Filter = "gauss300", Mask = basinMask);
%     fprintf("%d iterations, residual %.2e\n", info.iterations, info.residual);
%
%   See also shLowLevel.gridScaling, shLowLevel.basinDeconvolve,
%   shLowLevel.basinScaling.
%
%   Error identifiers
%     shLowLevel:leakageCorrect:badFilter
%         Filter is refused by shLowLevel.filterSpec: it is not a W
%         struct, "none", "gauss<radiusKm>" or "DDK1" to "DDK8"
%     shLowLevel:leakageCorrect:badMask
%         Mask does not have the size of grid
%     shLowLevel:leakageCorrect:badNmax
%         the grid supports nmax < 2; give at least 3 latitudes
%     shLowLevel:leakageCorrect:badResidualRegion
%         ResidualRegion does not have the size of grid
%     shLowLevel:leakageCorrect:badSize
%         grid is not nLat x nLon for the given latDeg and lonDeg
%     shLowLevel:leakageCorrect:diverged
%         the iteration diverged - Gain is past the stability bound. The
%         function refuses rather than return a field that looks like a
%         result
%     shLowLevel:leakageCorrect:emptyMask
%         Mask selects no pixel - there is nothing to solve for
%     shLowLevel:leakageCorrect:emptyResidualRegion
%         ResidualRegion selects no pixel
%     shLowLevel:leakageCorrect:noOperator
%         Algorithm = "operator" was given for a grid shAnalysisGrid does
%         not analyse by rings, or for a filter that is not a degree
%         filter (a DDK or designed W struct)
%     shLowLevel:leakageCorrect:nanInput
%         a non-finite pixel lies inside Mask or ResidualRegion, or
%         anywhere when no Mask is given (the whole grid is then
%         analysed); with a Mask, NaN outside both regions is tolerated
%     shLowLevel:leakageCorrect:unregularised
%         warning - NoiseLevel=0, so the iteration is unregularised and
%         the answer depends on where it happens to stop
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5),
%   2026-08-11 (v3.2.0).
arguments
    grid double
    latDeg double
    lonDeg double
    opts.Filter = "gauss300"
    opts.Mask = []
    opts.Nmax (1,1) double = NaN
    opts.Gain (1,1) double {mustBePositive} = 1
    opts.NoiseLevel (1,1) double {mustBeNonnegative} = 0
    opts.ResidualRegion = []
    opts.Tau (1,1) double {mustBePositive} = 1.2
    opts.MaxIter (1,1) double {mustBeInteger, mustBePositive} = 200
    opts.Tol (1,1) double {mustBePositive} = 1e-4
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.Quiet (1,1) logical = false
    opts.Algorithm (1,1) string ...
        {mustBeMember(opts.Algorithm, ["auto","operator","chain"])} = "auto"
end
latDeg = latDeg(:).';
lonDeg = lonDeg(:).';
assert(isequal(size(grid), [numel(latDeg), numel(lonDeg)]), ...
    'shLowLevel:leakageCorrect:badSize', ...
    'grid must be nLat x nLon (%d x %d), got %d x %d.', ...
    numel(latDeg), numel(lonDeg), size(grid, 1), size(grid, 2));
nmax = opts.Nmax;
if ~isfinite(nmax)
    nmax = floor((numel(latDeg) - 1) / 2);
end
assert(nmax >= 2, 'shLowLevel:leakageCorrect:badNmax', ...
    'The grid supports nmax = %d; give at least 3 latitudes.', nmax);
mask = opts.Mask;
useMask = ~isempty(mask);
if useMask
    assert(isequal(size(mask), size(grid)), ...
        'shLowLevel:leakageCorrect:badMask', ...
        'Mask must have the same size as grid.');
    mask = logical(mask);
    assert(any(mask(:)), 'shLowLevel:leakageCorrect:emptyMask', ...
        'Mask selects no pixels - nothing to solve for.');
end
[wFilt, fname] = resolveFilter(opts.Filter, nmax);
% Where the discrepancy principle looks. The residual must be measured
% WHERE THE MODEL IS RESPONSIBLE. With a mask the model describes one
% region while the data contains every other mass signal on the globe -
% Antarctica, Alaska, land hydrology - so a GLOBAL residual can never
% fall to the noise level however long the iteration runs, and the
% principle silently never fires. Measured on the GravIS Greenland case:
% residual 0.0085 globally against 0.0008 near the mask and a noise
% level of 0.0024.
resReg = opts.ResidualRegion;
if isempty(resReg)
    resReg = mask;                     % [] when unmasked -> global
else
    assert(isequal(size(resReg), size(grid)), ...
        'shLowLevel:leakageCorrect:badResidualRegion', ...
        'ResidualRegion must have the same size as grid.');
    resReg = logical(resReg);
    assert(any(resReg(:)), 'shLowLevel:leakageCorrect:emptyResidualRegion', ...
        'ResidualRegion selects no pixels.');
end
if isempty(resReg)
    resSel = true(size(grid));
else
    resSel = resReg;
end
% non-finite data where the model or the stopping rule looks is fatal:
% the iteration diverges and reports 'diverged', which points the user
% at the wrong cause (audit F-20). With a Mask the model is zero outside
% it, so NaN OUTSIDE both regions is tolerated (masked oceans and land
% gaps are common in real grids). Without one the whole grid is the
% model the chain analyses, and a NaN anywhere reaches every
% coefficient - that case reported 'diverged' until v5.12.1 (A30).
if useMask
    sel = resSel | mask;
else
    sel = true(size(grid));
end
badPix = ~isfinite(grid) & sel;
assert(~any(badPix(:)), 'shLowLevel:leakageCorrect:nanInput', ...
    ['%d non-finite pixel(s) where the inversion reads them - inside ' ...
     'Mask or ResidualRegion, or anywhere without a Mask, since then the ' ...
     'whole grid is analysed. NaN outside both regions is allowed with a ' ...
     'Mask.'], nnz(badPix));

scale = max(abs(grid(:)));
if scale == 0                            % nothing to correct
    mCorr = grid;
    info = struct('iterations', 0, 'residual', 0, 'history', [], ...
        'step', [], 'converged', true, 'stoppedBy', "zeroField", ...
        'residualRMS', 0, 'residualRMSGlobal', 0, ...
        'noiseLevel', opts.NoiseLevel, 'nmax', nmax, ...
        'filter', fname, 'masked', useMask, 'algorithm', "none");
    return
end

% The chain F the iteration inverts. "chain" runs analysis -> filter ->
% synthesis on every call, as before v6.2.0. "operator" builds F once, per
% order (leakageOperator), and applies it as two products per order: the
% same map, its floating-point operations in another order. Measured in
% tools/dev/validate_leakage_operator.py: 4.7e-15 relative per step,
% 1.3e-15 after 160 iterations.
[F, algorithm] = chooseChain(opts.Algorithm, size(grid), latDeg, ...
    lonDeg, nmax, wFilt, opts.GM, opts.R);

m = grid;
if useMask, m(~mask) = 0; end
stoppedBy = "maxIter";
hist = zeros(1, opts.MaxIter);
step = zeros(1, opts.MaxIter);
converged = false;
for k = 1:opts.MaxIter
    r = grid - F(m);
    prev = m;
    m = m + opts.Gain * r;
    if useMask, m(~mask) = 0; end
    hist(k) = max(abs(r(:))) / scale;
    rmsR = sqrt(mean(r(resSel).^2));
    % DISCREPANCY PRINCIPLE (Morozov): once the residual has reached the
    % noise level of the data, further iterations fit noise. This is the
    % regularisation; see the note on semiconvergence in the help.
    if opts.NoiseLevel > 0 && rmsR <= opts.Tau * opts.NoiseLevel
        stoppedBy = "discrepancy";
        converged = true;
        break
    end
    % Convergence is judged on the CHANGE IN THE SOLUTION, not on the
    % residual. With a mask the problem is inconsistent - no field
    % confined to the region reproduces an observation that has energy
    % outside it - so the residual plateaus at a nonzero floor while the
    % solution is perfectly converged. Stopping on the residual would
    % report failure on exactly the case the mask exists for.
    step(k) = max(abs(m(:) - prev(:))) / max(max(abs(m(:))), eps);
    % a growing residual means Gain is past the stability bound; say so
    % instead of returning a field that looks like a result
    if ~isfinite(hist(k)) || (k > 2 && hist(k) > 10 * hist(1))
        error('shLowLevel:leakageCorrect:diverged', ...
            ['The iteration diverged at step %d (relative residual ' ...
             '%.3g, started at %.3g). Gain = %g is too large for this ' ...
             'filter; 1 is safe and values above ~3 are not.'], ...
            k, hist(k), hist(1), opts.Gain);
    end
    if opts.NoiseLevel == 0 && step(k) < opts.Tol
        stoppedBy = "step";
        converged = true;
        break
    end
end
hist = hist(1:k);
step = step(1:k);
mCorr = m;
% The final residual is reported twice - over ResidualRegion and over the
% whole grid - but it is ONE field. Until v5.4.1 it was built twice, each
% time with a full analysis -> filter -> synthesis chain: a third of the
% cost of a one-iteration call, spent recomputing an identical value.
% Measured at 3.07 chain-equivalents per MaxIter = 1 call where 2 suffice
% (A9 diagnosis, 2026-09-10). The output is bitwise unchanged.
rEnd = grid - F(m);
info = struct('iterations', k, 'residual', hist(end), 'history', hist, ...
    'step', step, 'converged', converged, 'stoppedBy', stoppedBy, ...
    'residualRMS', rmsOver(rEnd, resSel), ...
    'residualRMSGlobal', rmsOver(rEnd, true(size(grid))), ...
    'noiseLevel', opts.NoiseLevel, 'nmax', nmax, ...
    'filter', fname, 'masked', useMask, 'algorithm', algorithm);
if opts.NoiseLevel == 0
    warning('shLowLevel:leakageCorrect:unregularised', ...
        ['No NoiseLevel given, so the iteration is UNREGULARISED and ' ...
         'the result depends on where it stops (%d iterations here). ' ...
         'This is an ill-posed problem: the residual keeps falling ' ...
         'long after the solution has begun to degrade. Pass ' ...
         'NoiseLevel= (e.g. the open-ocean RMS of your field) to stop ' ...
         'on the discrepancy principle instead.'], k);
end
if ~opts.Quiet
    if converged
        fprintf(['leakageCorrect: converged in %d iterations ' ...
                 '(step %.2e, residual %.2e)\n'], k, step(end), hist(end));
    else
        fprintf(['leakageCorrect: STOPPED at MaxIter = %d with step ' ...
                 '%.2e > Tol = %.1e - raise MaxIter or Gain\n'], ...
                k, step(end), opts.Tol);
    end
end
end

% ------------------------------------------------------------- helpers
function v = rmsOver(F, sel)
v = sqrt(mean(F(sel).^2));
end

function out = applyChain(field, latDeg, lonDeg, nmax, wFilt, GM, R)
%APPLYCHAIN analysis -> filter -> synthesis, the operator the data saw.
%   GM and R must be the SAME on both sides: shAnalysisGrid converts a
%   quantity into Stokes coefficients using them, and shSynthesis
%   converts back. They therefore cancel exactly and the result does not
%   depend on their values - but mismatching them (or leaving synthesis
%   at GM = R = 1) scales the field by ~1e-7 and silently ruins the
%   iteration.
[C, S] = shLowLevel.shAnalysisGrid(field, latDeg, lonDeg, nmax, ...
    GM = GM, R = R);
if ~isempty(wFilt)
    if isstruct(wFilt)
        [C, S] = shLowLevel.applyDDK(C, S, wFilt);
    else
        C = C .* wFilt(:);
        S = S .* wFilt(:);
    end
end
out = shLowLevel.shSynthesis(C, S, GM, R, latDeg, lonDeg);
end

function [F, algorithm] = chooseChain(choice, sz, latDeg, lonDeg, nmax, ...
    wFilt, GM, R)
%CHOOSECHAIN The chain as a function handle, and which form it is.
%   shAnalysisGrid decides whether the grid is a ring grid - one
%   authority for that, not a second test here (A17): analysing a zero
%   field of the grid's size costs one call, raises the errors the chain
%   would raise on its first iteration, and reports the method.
chain = @(field) applyChain(field, latDeg, lonDeg, nmax, wFilt, GM, R);
if choice == "chain"
    F = chain; algorithm = "chain";
    return
end
isVecFilter = isempty(wFilt) || (isnumeric(wFilt) && isvector(wFilt) ...
    && numel(wFilt) == nmax + 1);
if choice == "auto" && ~isVecFilter      % a W struct: no probe needed
    F = chain; algorithm = "chain";
    return
end
[~, ~, ai] = shLowLevel.shAnalysisGrid(zeros(sz), latDeg, lonDeg, nmax, ...
    GM = GM, R = R);
nlat = sz(1);
% the factors hold 2 * nlat * (nmax+1)(nmax+2)/2 doubles - the size of
% the Legendre array; beyond 2 GB (about nmax 500 on 1001 rings) "auto"
% keeps the chain
bytes = 8 * nlat * (nmax + 1) * (nmax + 2);
ok = string(ai.method) == "rings" && isVecFilter;
if choice == "operator" && ~ok
    error('shLowLevel:leakageCorrect:noOperator', ...
        ['Algorithm = "operator" needs a ring grid (shAnalysisGrid ' ...
         'chose "%s") and a degree filter ("none", "gauss<radiusKm>" ' ...
         'or a weight vector of nmax+1 = %d values); a DDK or designed ' ...
         'W struct couples coefficients and keeps the chain.'], ...
        ai.method, nmax + 1);
end
if ~ok || (choice == "auto" && bytes > 2e9)
    F = chain; algorithm = "chain";
    return
end
op = leakageOperator(latDeg, lonDeg, nmax, wFilt, GM, R);
F = @(field) applyOperator(op, field);
algorithm = "operator";
end

function op = leakageOperator(latDeg, lonDeg, nmax, wFilt, GM, R)
%LEAKAGEOPERATOR The chain analysis -> degree filter -> synthesis per order.
%   For a degree filter w_n the chain separates by order m: the Fourier
%   columns a_m, b_m of the grid along longitude go to
%       M_m = A_m diag(w) pinv(A_m),   A_m = P_m(lat) diag(kernel)
%   the least-squares analysis of shAnalysisGrid's rings method, the
%   filter, and shSynthesis' sum over degree, in one map that does not
%   depend on the field. Kept factored as A_m and
%   B_m = diag(w) R^-1 Q' (economy QR of A_m), the size of the Legendre
%   array, rather than the nlat x nlat product. Both sides use the
%   geoid kernel at GM and R, as applyChain does, so the constants
%   cancel exactly as there.
latRad = deg2rad(latDeg(:));
lonRad = deg2rad(lonDeg(:)).';
nlat = numel(latRad);
kernel = shLowLevel.kernelFactors('geoid', nmax, GM, R);
kernel = kernel(:);
if isempty(wFilt)
    w = ones(nmax + 1, 1);
else
    w = wFilt(:);
end
P = shLowLevel.legendreALF(nmax, latRad);
op.A = cell(nmax + 1, 1);
op.B = cell(nmax + 1, 1);
for m = 0:nmax
    nn = (m:nmax).';
    A = reshape(P(nn+1, m+1, :), numel(nn), nlat).' .* kernel(nn+1).';
    est = kernel(nn+1) ~= 0;               % degrees the analysis solves
    Ae = A(:, est);
    if isempty(Ae)
        op.A{m+1} = zeros(nlat, 0);
        op.B{m+1} = zeros(0, nlat);
        continue
    end
    [Q, Rq] = qr(Ae, 0);
    op.A{m+1} = Ae;
    op.B{m+1} = w(nn(est)+1) .* (Rq \ Q.');
end
op.nmax = nmax;
op.phase = exp(-1i * (0:nmax) * lonRad(1));
op.cosM = cos((0:nmax).' * lonRad);
op.sinM = sin((0:nmax).' * lonRad);
end

function out = applyOperator(op, field)
%APPLYOPERATOR F(field) through the per-order factors of leakageOperator.
%   The Fourier columns follow shAnalysisGrid's rings method exactly
%   (fft / nlon, phase to the first longitude, a_0 = Re, a_m = 2 Re,
%   b_m = -2 Im); the synthesis is the trigonometric sum shSynthesis
%   evaluates.
nlon = size(field, 2);
G = fft(field, [], 2) / nlon;
Gm = G(:, 1:op.nmax+1) .* op.phase;
a = 2 * real(Gm);
a(:, 1) = real(Gm(:, 1));
b = -2 * imag(Gm);
b(:, 1) = 0;
for m = 0:op.nmax
    X = op.A{m+1} * (op.B{m+1} * [a(:, m+1), b(:, m+1)]);
    if isempty(X)
        X = zeros(size(field, 1), 2);
    end
    a(:, m+1) = X(:, 1);
    b(:, m+1) = X(:, 2);
end
out = a * op.cosM + b * op.sinM;
end

function [w, name] = resolveFilter(F, nmax)
%RESOLVEFILTER Build the filter a spec names - shLowLevel.filterSpec
%   reads the spec, so the vocabulary has one parser (A25).
[spec, msg] = shLowLevel.filterSpec(F);
if msg ~= ""
    error('shLowLevel:leakageCorrect:badFilter', '%s', msg);
end
name = spec.name;
switch spec.kind
    case "W"
        w = spec.W;
    case "none"
        w = [];
    case "gauss"
        w = shLowLevel.shGaussianWeights(nmax, spec.radiusKm);
    otherwise
        w = shLowLevel.readDDK(char(spec.name), Nmax = nmax);
end
end
