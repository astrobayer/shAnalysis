function [mCorr, info] = leakageCorrect(grid, latDeg, lonDeg, varargin)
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
%   -260.4 Gt/yr (+13%), while a mask that also admits the Canadian
%   Arctic, Iceland and Svalbard gives -243.0 Gt/yr (+5%) - with the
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
%   reference problem in tests/oracles/validate_stopping.py the final
%   solution is 361x worse than the best one, and a step-size tolerance
%   of 1e-3 stops 89x past the optimum (1e-4 never triggers at all).
%
%   Give NOISELEVEL and the run stops on the discrepancy principle
%   (Morozov): as soon as the residual reaches the noise level of the
%   data, because fitting the data more closely than its own noise is
%   fitting noise. The field returned is the iterate whose residual met
%   the criterion, not the one after it. On the reference problem that
%   lands within 2% of the best attainable solution. Without NoiseLevel
%   the iteration is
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
%             "gauss<radiusKm>" | a W struct from
%             shLowLevel.readDDK / shLowLevel.designFilter (a DDK as its W
%             struct, readDDK("DDK3", DDKFolder = F): a DDK name is
%             not taken since v13.0.0, no folder is looked up). Getting this
%             wrong is the one way to make the correction meaningless -
%             it must be the filter actually applied to the data
%     Mask ([])  (nLat x nLon) logical  confine the solution to these
%             pixels ([]: unconstrained, global). A numeric mask is
%             converted with logical(): every non-zero value counts as
%             inside, so a fractional catchment function (as
%             leakageDataDriven takes) is binarised, not weighted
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
%     FileID (-1)  file identifier from fopen the messages also go to (-1: none);
%         they go through shLowLevel.internal.logbook (R8)
%     ShowOnScreen (true)  print the messages on screen
%     Quiet (false)  suppress the per-run summary
%     Algorithm ("auto")  how the chain is applied: "auto" | "operator" |
%             "chain". "chain" runs shAnalysisGrid -> filter ->
%             shSynthesis on every iteration, bitwise the function before
%             v6.2.0. "operator" builds that map once, per order, and
%             applies it as two matrix products per order and iteration -
%             the same map, its rounding reordered (4.7e-15 relative per
%             step, 1.3e-15 after 160 iterations,
%             tests/oracles/validate_leakage_operator.py); it needs a ring
%             grid and a degree filter ("none" or "gauss<radiusKm>").
%             "auto" takes the operator where it applies
%             and its factors fit 2 GB (about nmax 500 on 1001 rings), and
%             the chain otherwise - a DDK or designed W struct always
%             keeps the chain. The default changed in v6.2.0; "chain"
%             keeps the earlier result
%
%   Outputs
%     mCorr      (nLat x nLon) double   leakage-corrected field, same
%                units and grid as GRID
%     info  (1,1) struct  fields
%           iterations   (1,1) double  iterations actually run, i.e.
%                        residuals evaluated. A "discrepancy" stop returns
%                        the iterate that met the criterion, after
%                        iterations - 1 updates (the masked GRID itself
%                        when it is 1); the other stops return the field
%                        after the last update
%           residual     (1,1) double  history(end): max|r| / max|GRID|
%                        of the residual r of the last iterate tested -
%                        the returned field on a "discrepancy" stop, the
%                        one before the last update otherwise
%                        (residualRMS is on the returned field);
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
%   tests/oracles/validate_leakage.py (fixed point, zero-in/zero-out,
%   monotone residual, divergence bound).
%
%   Example
%     % a 0.5 m disc of 6 deg radius, seen through a 300 km Gaussian,
%     % with 1 cm white noise; the mask admits mass up to 8 deg out
%     lat = -89.5:89.5; lon = 0.5:359.5;
%     [LO, LA] = meshgrid(lon, lat);
%     d = acosd(min(1, sind(LA) * sind(65) + cosd(LA) * cosd(65) .* cosd(LO - 315)));
%     g = shCoefficients.analysis(0.5 * (d <= 6), lat, lon, 89);
%     obs = g.gaussian(300).synthesis(lat, lon);
%     noise = 0.01;
%     obs = obs + noise * randn(size(obs));
%     [m, info] = shLowLevel.leakageCorrect(obs, lat, lon, ...
%         Filter = "gauss300", Mask = (d <= 8), NoiseLevel = noise);
%     fprintf("stopped by %s after %d iterations\n", info.stoppedBy, info.iterations);
%
%   See also shLowLevel.gridScaling, shLowLevel.basinDeconvolve,
%   shLowLevel.basinScaling.
%
%   Error identifiers
%     shLowLevel:leakageCorrect:badFilter
%         Filter is refused by shLowLevel.filterSpec: it is not a W
%         struct, "none" or "gauss<radiusKm>" (a DDK name is refused
%         since v13.0.0: pass the W struct shLowLevel.readDDK returns)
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
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "leakageCorrect", ["Mask" "ResidualRegion"], varargin);
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
data = dataArguments_leakageCorrect(dataPairs{:});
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
mask = data.Mask;
useMask = ~isempty(mask);
if useMask
    assert(isequal(size(mask), size(grid)), ...
        'shLowLevel:leakageCorrect:badMask', ...
        'Mask must have the same size as grid.');
    mask = logical(mask);
    assert(any(mask(:)), 'shLowLevel:leakageCorrect:emptyMask', ...
        'Mask selects no pixels - nothing to solve for.');
end
[wFilt, fname, msg] = resolveLeakageFilter(opts.Filter, nmax);
if msg ~= ""
    error('shLowLevel:leakageCorrect:badFilter', '%s', msg);
end
% Where the discrepancy principle looks. The residual must be measured
% WHERE THE MODEL IS RESPONSIBLE. With a mask the model describes one
% region while the data contains every other mass signal on the globe -
% Antarctica, Alaska, land hydrology - so a GLOBAL residual can never
% fall to the noise level however long the iteration runs, and the
% principle silently never fires. Measured on the GravIS Greenland case:
% residual 0.0085 globally against 0.0008 near the mask and a noise
% level of 0.0024.
resReg = data.ResidualRegion;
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
% order, and applies it as two products per order: the same map, its
% floating-point operations in another order. Measured in
% tests/oracles/validate_leakage_operator.py: 4.7e-15 relative per step,
% 1.3e-15 after 160 iterations. The private leakageChain builds it, for
% gridScaling and leakageDataDriven as well.
[F, algorithm, method] = leakageChain(opts.Algorithm, size(grid), latDeg, ...
    lonDeg, nmax, wFilt, opts.GM, opts.R);
if isempty(F)
    error('shLowLevel:leakageCorrect:noOperator', ...
        ['Algorithm = "operator" needs a ring grid (shAnalysisGrid ' ...
         'chose "%s") and a degree filter ("none" or "gauss<radiusKm>"); ' ...
         'a DDK or designed W struct couples coefficients and keeps the ' ...
         'chain.'], method);
end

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
    % The iterate that met the criterion is the one r belongs to, prev:
    % returning the updated m would be one Landweber step past it (a Low
    % N finding of the numerics review of 9.3.1, probe N_g5_2).
    if opts.NoiseLevel > 0 && rmsR <= opts.Tau * opts.NoiseLevel
        m = prev;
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
        say(['leakageCorrect: converged in %d iterations ' ...
                 '(step %.2e, residual %.2e)\n'], k, step(end), hist(end));
    else
        say(['leakageCorrect: STOPPED at MaxIter = %d with step ' ...
                 '%.2e > Tol = %.1e - raise MaxIter or Gain\n'], ...
                k, step(end), opts.Tol);
    end
end
end

% ------------------------------------------------------------- helpers
function v = rmsOver(F, sel)
v = sqrt(mean(F(sel).^2));
end

function data = dataArguments_leakageCorrect(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Mask = []
    data.ResidualRegion = []
end
end
