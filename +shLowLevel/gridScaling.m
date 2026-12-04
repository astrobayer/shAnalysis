function [k, info] = gridScaling(model, latDeg, lonDeg, opts)
%GRIDSCALING Per-pixel leakage/attenuation scaling factors from a model.
%
%   [K, INFO] = shLowLevel.gridScaling(MODEL, LATDEG, LONDEG, Filter = ...)
%   computes the classic gridded scaling factors: push a MODEL field
%   series through the SAME processing chain the data saw and regress,
%   per pixel, the true value on the filtered one,
%
%       k(i,j) = sum_t( true(i,j,t) * filt(i,j,t) )
%                / sum_t( filt(i,j,t)^2 )
%
%   Apply as CORRECTED = K .* FILTEREDDATA. This is the least-squares
%   gain per pixel, so it restores amplitude in the least-squares sense
%   over the model's time behaviour, not pointwise at any single epoch.
%
%   The factors depend on the model's SPATIAL PATTERN - that is the
%   method's standing caveat, not an implementation detail. A model with
%   a different pattern gives different factors, and where the model
%   carries no signal the ratio is two numerical zeros. Those pixels are
%   returned as NaN rather than as a large number that would silently
%   multiply your data; INFO reports how many were dropped, so a model
%   that does not cover your region of interest is visible instead of
%   quietly producing nonsense.
%
%   Inputs
%     model      (nLat x nLon x T) double  UNFILTERED model fields, one
%                slice per epoch, in the same quantity as the data
%     latDeg     (1 x nLat | nLat x 1) double  geocentric latitudes [deg]
%     lonDeg     (1 x nLon | nLon x 1) double  longitudes [deg]
%
%   Options
%     Filter ("gauss300")  the chain the DATA saw: "none" |
%             "gauss<radiusKm>" | "DDKn" | a W struct from
%             shLowLevel.readDDK / shLowLevel.designFilter
%     Nmax (NaN)  expansion degree (NaN: floor((nLat - 1) / 2))
%     MinSignal (1e-3)  threshold as a fraction of the strongest pixel's
%             summed POWER (so 1e-3 is about 3% in amplitude). Pixels
%             below it in filtered power get k = NaN; the same threshold
%             on the MODEL's own power selects the pixels INFO summarises
%     Clip ([])  (1 x 2) double  clamp k to [lo hi] ([]: no clamping).
%             Factors far from 1 usually mean the model does not
%             describe that pixel, not that the signal is huge
%     GM (3.986004415e14)  reference constants used to convert the grid
%             to coefficients and back. They CANCEL in the chain, so the
%             result does not depend on them; they exist so an unusual
%             pair can be matched to the data
%     R (6378136.3)  reference radius [m], see GM
%     Quiet (false)  suppress the coverage summary
%     Algorithm ("auto")  how the chain is applied to each epoch: "auto" |
%             "operator" | "chain". "chain" runs shAnalysisGrid -> filter
%             -> shSynthesis on every epoch. "operator" builds that map
%             once, per order, as shLowLevel.leakageCorrect does, and
%             applies it as two matrix products per order and epoch - the
%             same map, its rounding reordered: against "chain", max |dk|
%             2.2e-15 and the same NaN pattern on a 1-degree grid at
%             nmax 89, and 7x faster at 24 epochs, 13x at 120 (one run
%             each, R2026a). It needs a ring grid and a degree filter
%             ("none" or "gauss<radiusKm>"). "auto" takes the
%             operator where it applies and its factors fit 2 GB, and the
%             chain otherwise - a DDK or designed W struct always keeps
%             the chain
%
%   Outputs
%     k          (nLat x nLon) double  scaling factors; NaN where the
%                model carries too little signal to define one
%     info  (1,1) struct  fields
%           covered   (1,1) double  fraction of the grid with a finite k
%           kMedian, kMin, kMax  (1,1) double  over the pixels the MODEL
%                     gives mass to - deliberately NOT over all finite
%                     pixels, where pure-leakage k = 0 would dominate
%           onSignal  (1,1) double  how many pixels those are
%           clipped   (1,1) double  pixels whose k was clamped
%           nmax      (1,1) double  degree the scaling was built at
%           filter    (1,1) string  the filter it was built for
%           epochs    (1,1) double  epochs that entered the regression
%           algorithm (1,1) string  "operator" | "chain" - the form the
%                     chain was applied in
%
%   Python-validated in tools/dev/validate_leakage.py: amplitude
%   invariance (k depends on the pattern, not the model's scale, to
%   1e-15), error reduction on a field whose mixture differs from the
%   model's, and NaN coverage where the model is silent.
%
%   Example
%     k = shLowLevel.gridScaling(modelEWH, -89:89, 0:359, ...
%             Filter = "gauss300");
%     corrected = k .* filteredEWH;      % NaN outside the model's reach
%
%   See also shLowLevel.leakageCorrect, shLowLevel.basinScaling.
%
%   Error identifiers
%     shLowLevel:gridScaling:badClip
%         Clip is not [lo hi] with lo < hi
%     shLowLevel:gridScaling:badFilter
%         Filter is refused by shLowLevel.filterSpec: it is not a W
%         struct, "none", "gauss<radiusKm>" or "DDK1" to "DDK8"
%     shLowLevel:gridScaling:nanInput
%         the model holds NaN or Inf - fill its gaps first
%     shLowLevel:gridScaling:badNmax
%         the grid supports nmax < 2; give at least 3 latitudes
%     shLowLevel:gridScaling:badSize
%         model is not nLat x nLon x T for the given latDeg and lonDeg
%     shLowLevel:gridScaling:noOperator
%         Algorithm = "operator" was given for a grid shAnalysisGrid does
%         not analyse by rings, or for a filter that is not a degree
%         filter (a DDK or designed W struct)
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5),
%   2026-08-11 (v3.2.0).
arguments
    model double
    latDeg double
    lonDeg double
    opts.Filter = "gauss300"
    opts.Nmax (1,1) double = NaN
    opts.MinSignal (1,1) double {mustBeNonnegative} = 1e-3
    opts.Clip double = []
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.Quiet (1,1) logical = false
    opts.Algorithm (1,1) string ...
        {mustBeMember(opts.Algorithm, ["auto","operator","chain"])} = "auto"
end
latDeg = latDeg(:).';
lonDeg = lonDeg(:).';
nLat = numel(latDeg);
nLon = numel(lonDeg);
assert(size(model, 1) == nLat && size(model, 2) == nLon, ...
    'shLowLevel:gridScaling:badSize', ...
    'model must be nLat x nLon x T (%d x %d x T), got %d x %d.', ...
    nLat, nLon, size(model, 1), size(model, 2));
if ~isempty(opts.Clip)
    assert(numel(opts.Clip) == 2 && opts.Clip(1) < opts.Clip(2), ...
        'shLowLevel:gridScaling:badClip', 'Clip must be [lo hi].');
end
T = size(model, 3);
nmax = opts.Nmax;
if ~isfinite(nmax)
    nmax = floor((nLat - 1) / 2);
end
assert(nmax >= 2, 'shLowLevel:gridScaling:badNmax', ...
    'The grid supports nmax = %d; give at least 3 latitudes.', nmax);
% every epoch goes through the analysis, where one NaN reaches every
% coefficient and every k comes back NaN - silently, until v5.12.1 (A30)
nBad = nnz(~isfinite(model));
if nBad > 0
    error('shLowLevel:gridScaling:nanInput', ...
        ['The model holds %d non-finite value(s). Every epoch goes ' ...
         'through the analysis, where one NaN reaches every coefficient: ' ...
         'fill the gaps first. A land-only model has no ocean, and 0 ' ...
         'there is a choice to make explicitly.'], nBad);
end
[wFilt, fname] = resolveFilter(opts.Filter, nmax);
% the chain the data saw, built once for all epochs (the private
% leakageChain, shared with leakageCorrect and leakageDataDriven)
[F, algorithm, method] = leakageChain(opts.Algorithm, [nLat, nLon], ...
    latDeg, lonDeg, nmax, wFilt, opts.GM, opts.R);
if isempty(F)
    error('shLowLevel:gridScaling:noOperator', ...
        ['Algorithm = "operator" needs a ring grid (shAnalysisGrid ' ...
         'chose "%s") and a degree filter ("none" or "gauss<radiusKm>"); ' ...
         'a DDK or designed W struct couples coefficients and keeps the ' ...
         'chain.'], method);
end

num = zeros(nLat, nLon);
den = zeros(nLat, nLon);
sig = zeros(nLat, nLon);                 % the MODEL's own power per pixel
for t = 1:T
    tru = model(:, :, t);
    flt = F(tru);
    num = num + tru .* flt;
    den = den + flt .* flt;
    sig = sig + tru .* tru;
end
k = nan(nLat, nLon);
dmax = max(den(:));
if dmax > 0
    strong = den >= opts.MinSignal * dmax;
    k(strong) = num(strong) ./ den(strong);
end
nClip = 0;
if ~isempty(opts.Clip)
    lo = opts.Clip(1); hi = opts.Clip(2);
    bad = isfinite(k) & (k < lo | k > hi);
    nClip = nnz(bad);
    k(k < lo) = lo;
    k(k > hi) = hi;
end
fin = isfinite(k);
% Summarise k where the MODEL CARRIES MASS. Over all finite pixels the
% median is dominated by pure-leakage pixels, where the model says there
% is no mass, so num = 0 and k = 0. That k is correct - it scales leaked
% signal away - but it is not the "basin scaling factor" a user is after,
% and reporting it as the median makes a working result look broken.
onSignal = fin & (sig >= opts.MinSignal * max(sig(:)));
info = struct('covered', nnz(fin) / numel(k), ...
    'kMedian', medianOr(k(onSignal)), ...
    'kMin', minOr(k(onSignal)), 'kMax', maxOr(k(onSignal)), ...
    'onSignal', nnz(onSignal), ...
    'clipped', nClip, 'nmax', nmax, ...
    'filter', fname, 'epochs', T, 'algorithm', algorithm);
if ~opts.Quiet
    fprintf(['gridScaling: k median %.3f (range %.3f..%.3f) over the ' ...
             '%d pixels the model gives mass to; %.1f%% of the grid has ' ...
             'a finite k, %d epochs\n'], info.kMedian, info.kMin, ...
            info.kMax, info.onSignal, 100 * info.covered, T);
end
end

% ------------------------------------------------------------- helpers
function v = medianOr(x)
if isempty(x), v = NaN; else, v = median(x, 'omitnan'); end
end

function v = minOr(x)
if isempty(x), v = NaN; else, v = min(x); end
end

function v = maxOr(x)
if isempty(x), v = NaN; else, v = max(x); end
end

function [w, name] = resolveFilter(F, nmax)
%RESOLVEFILTER Build the filter a spec names - shLowLevel.filterSpec
%   reads the spec, so the vocabulary has one parser (A25).
[spec, msg] = shLowLevel.filterSpec(F);
if msg ~= ""
    error('shLowLevel:gridScaling:badFilter', '%s', msg);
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
