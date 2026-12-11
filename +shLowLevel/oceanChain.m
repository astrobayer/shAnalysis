function [out, rep] = oceanChain(folder, opts)
%OCEANCHAIN Global-ocean mass chain: barystatic series from GSM + GravIS.
%
%   [OUT, REP] = shLowLevel.oceanChain(FOLDER, kn = KN, OceanMask = OC)
%   runs the ocean sibling of the validated chains (twsChain, obpChain):
%   gravisL2B corrections (C20/C30/C21/S21, degree 1, minus NFIL mean,
%   GIA rate ON by default - the ocean-floor GIA correction matters for
%   barystatic trends) -> global EWH synthesis on a GridStep graticule
%   -> area-weighted ocean-mean series [cm] -> trend + annual fit. The
%   residual after the per-pixel trend+seasonal fit is what remains for
%   the noise proxy: this chain SEPARATES the real open-ocean signal
%   (barystatic rise + seasonal circulation) from the residual that
%   oceanRMS should see - the guide-V6 finding ("the trend's open-ocean
%   RMS is mostly real barystatic signal, not error") as an API.
%
%   Full restoration (Chambers & Willis 2010) is opt-in: GADFolder=
%   adds the model ocean signal back on the coefficient level and
%   GAAFolder= subtracts the ocean mean of the atmospheric product per
%   epoch; shLowLevel.downloadData("gax", DataPool = POOL) puts them, 2002 on, in
%   <dataFolder>/series/GAX/<series tag>/GAD and .../GAA, one folder
%   per release series (v12.2.0); each option takes several. Without
%   them the TREND stays interpretable (AOD1B carries no secular trend
%   by construction) while sub-annual ocean variability is incomplete.
%
%   Filter note: GAD is added BEFORE the filter, so model and
%   observation see the same smoothing (the GravIS Level-3 order). The
%   ocean MEAN is filter-invariant to 0.01 mm/yr (measured); pixel
%   FIELDS are not - declare the filter when comparing gridded output
%   (see shLowLevel.obpChain for the field product).
%
%   Inputs
%     folder  (1 x 1) string  monthly .gfc folder (GSM-2_*, any centre)
%
%   Options
%     kn ([])            (N x 2 | N x 1) REQUIRED load Love numbers
%     OceanMask ([])     (fn handle | nLat x nLon logical) REQUIRED ocean
%                        decision @(lat, lon) -> logical, MUST be false
%                        over land (oceanRMS contract; the chains'
%                        documented 5 Gt/yr latitude-band lesson)
%     GravisFolder ("")  GravIS aux folder; "" = shipped data/gravis
%                        (shLowLevel.shippedGravisFolder)
%     GIAFile ("GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz")
%                        "" disables the GIA rate; the default
%                        ocean-floor correction raises the barystatic
%                        trend by about +1 mm/yr (the guide-V10 lever)
%     GIAEpoch (2011)    (1 x 1) GIA reference epoch
%     Filter ("gauss445") "none" | "gaussN" [km]; the ocean MEAN is
%                        nearly filter-invariant, but sigMon describes
%                        the filtered world - unfiltered, the pixel
%                        residuals are stripe-dominated (1.6 m measured)
%     GridStep (1)       (1 x 1) synthesis graticule [deg]
%     SpanEnd ([])       (1 x 1) keep epochs <= SpanEnd [decimal years]
%                        (+ 0.05 yr slack, as gravisL2B applies it);
%                        [] = no cut (Inf)
%     GADFolder ("")     (1 x K) string  folder of GAD-2_*.gfc, or several
%                        read as one (v12.2.0); when set, epochs with a
%                        begin-matched GAD file get it added back on the
%                        coefficient level and REP records covered and
%                        uncovered epochs (<dataFolder>/series/GAX/
%                        <series tag>/GAD after shLowLevel.downloadData("gax", DataPool = POOL))
%     GAAFolder ("")     (1 x K) string  folder of GAA-2_*.gfc, or several
%                        (v12.2.0); when set, the ocean MEAN
%                        of GAA is subtracted per epoch (Chambers &
%                        Willis 2010) - removes the atmospheric
%                        land-ocean mass term that GRACE sees but that
%                        is not water
%     CoastBufferKm (300) erode the ocean mask by this great-circle
%                        distance from every coast [km]. Quantified
%                        (Python, gauss445 point-source experiment):
%                        300 km removes 54% of the coastal filter
%                        leakage, 500 km 82% - 300 km is the
%                        Chambers-style standard and the DEFAULT
%                        since v3.16.1: the machine re-baseline moved
%                        the barystatic trend +1.407 -> +1.557 mm/yr
%                        (500 km: +1.647), INTO the published
%                        ~1.6-2.2 band. Pass 0 for pre-v3.16.1
%                        numbers. The same quantity as oceanRMS's
%                        MinDistanceKm, erodeMask's BUFFERKM (which this
%                        is passed to) and the negative of evalMask's and
%                        basinKernel's BufferKm: positive SHRINKS the
%                        ocean mask
%     RemoveLandLeakage (false) iterative support separation of ALL
%                        sources outside the ocean mask (two-sided
%                        alternating projections, Papoulis-Gerchberg
%                        style): land and ocean components are
%                        band-limited-projected onto their supports in
%                        turn, and the converged land component is
%                        subtracted BEFORE the filter. Quantified in
%                        the 1D pre-validation: a naive ONE-step
%                        subtraction makes the leak WORSE (interior
%                        ringing of the outside-field reconstruction);
%                        the two-sided iteration cuts an
%                        adjacent-source leak of 47% of the ocean
%                        mean by 94%. Costs 2 syntheses + 2 analyses
%                        per iteration per epoch
%     LandLeakIter (1)   (1 x 1) separation sweeps. Machine-measured
%                        trend ladder with the 300 km buffer: 0
%                        sweeps +1.557, 1 sweep +1.524, 5 sweeps
%                        +1.321 mm/yr - deeper iteration attributes
%                        coast-ringing OCEAN signal to land (support
%                        ambiguity at the band-limited edge, larger
%                        on the real globe than in the 1D
%                        reference). Default 1 = the validated
%                        point; treat deeper sweeps as aggressive
%     SeparateCirculation (false) split the per-pixel residuals of
%                        the trend + seasonal fit into coherent residual
%                        circulation and noise with shLowLevel.eofSeparate:
%                        the North rule with its multiplet extension,
%                        above the Marchenko-Pastur bulk edge, chooses
%                        the modes, at most 3 (the edge assumes i.i.d.
%                        noise and keeps too many modes under the
%                        spatial correlation of real GRACE residuals).
%                        sigMon is then the area-weighted RMS of the
%                        noise, and circulationRMS, nModes and lamModes
%                        are filled; read lamModes before trusting more
%                        than the leading modes
%     GM (3.986004415e14) (1 x 1) [m^3/s^2] and
%     R (6378136.3)      (1 x 1) [m]  the synthesis constants, as in
%                        the sibling chains; R is also the radius of the
%                        pixel areas of oceanArea and trendGt (v10.6.0;
%                        the defaults are the values used before)
%     Quiet (false)      (1 x 1) suppress progress output: gravisL2B's
%                        stages, then this chain's own, one per line.
%                        Changed in 11.0.0: before, the default was true
%                        (here and in obpChain only), and Quiet = false
%                        printed gravisL2B's stages twice
%
%   Outputs
%     out  (1 x 1) struct with fields
%       epochs    (T x 1) decimal years
%       oceanMean (T x 1) area-weighted ocean-mean EWH [cm]
%       trend     (1 x 1) barystatic trend [mm/yr]
%       trendGt   (1 x 1) the same as mass rate [Gt/yr] over the mask
%       trendSigma (1 x 1) OLS 1-sigma of the trend [mm/yr] (no AR
%                 correction - stated, not hidden)
%       sigMon    (1 x 1) open-ocean residual RMS after the per-pixel
%                 trend+seasonal fit [m] (the honest noise proxy)
%       oceanArea (1 x 1) mask area [m^2]
%       circulationRMS (1 x 1) area-weighted RMS of the separated
%                 residual circulation [m] (NaN unless
%                 SeparateCirculation)
%       nModes    (1 x 1) EOF modes the North rule kept (0 unless
%                 SeparateCirculation)
%       lamModes  (M x 1) variance of every EOF mode, decreasing,
%                 M = min(ocean pixels, epochs) ([] unless
%                 SeparateCirculation)
%       annualAmp (1 x 1) annual amplitude of the ocean mean [mm] (the
%                 name twsChain and seaLevelBudget use; no annual phase
%                 is returned). Removed in 11.0.0: ampAnnual (use
%                 annualAmp)
%     rep  (1,1) struct  fields
%          steps         (1,K) string  the stages applied, with
%                        parameters, including any dropped or uncovered
%                        epochs - a row, as in gravisRegionChain,
%                        obpChain, standardChain and twsChain. Changed in
%                        11.0.0: before, a column (K,1)
%          version       (1,1) struct  shLowLevel.version() at run time
%                        (Name, Version, Date, Root, Provenance) - a
%                        struct, as in gravisRegionChain, obpChain,
%                        standardChain and twsChain
%          nEpochs       (1,1) double  epochs processed
%          nGadRestored  (1,1) double  months the GAD restore reached
%          nGaaApplied   (1,1) double  months the GAA correction reached
%
%   Example
%     kn = readmatrix("loadLoveNumbers_Gegout97.txt", FileType = "text", ...
%         NumHeaderLines = 2);
%     oc = @(la, lo) abs(la) <= 66 & ~yourLandFcn(la, lo);
%     [out, rep] = shLowLevel.oceanChain("E:/series/COSTG", kn = kn, ...
%         OceanMask = oc);
%     plot(out.epochs, out.oceanMean)   % barystatic curve [cm]
%
%   Error identifiers
%     shLowLevel:oceanChain:noKn       kn not supplied (the identifier
%         was shLowLevel:oceanChain:missingKn before 10.6.0)
%     shLowLevel:oceanChain:noOcean    OceanMask not supplied; it is
%         REQUIRED, and before v5.7.1 its absence failed with
%         MATLAB:badsubscript in the trend fit instead
%     shLowLevel:oceanChain:badFilter  Filter is not "none" or a valid
%         "gauss<radiusKm>" (read by shLowLevel.filterSpec; before
%         v5.7.0 any other text became a NaN radius)
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.9.0); GADFolder and GAAFolder folder lists by Claude
%   (Opus 5.5), 2026-12-10 (v12.2.0).
arguments
    folder (1,1) string
    opts.kn double = []
    opts.OceanMask = []
    opts.GravisFolder (1,1) string = ""
    opts.GIAFile (1,1) string = "GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz"
    opts.GIAEpoch (1,1) double = 2011
    opts.Filter (1,1) string = "gauss445"
    opts.GridStep (1,1) double {mustBePositive} = 1
    opts.SpanEnd double {mustBeScalarOrEmpty} = []
    opts.GADFolder (1,:) string = ""
    opts.GAAFolder (1,:) string = ""
    opts.SeparateCirculation (1,1) logical = false
    opts.CoastBufferKm (1,1) double {mustBeNonnegative} = 300
    opts.RemoveLandLeakage (1,1) logical = false
    opts.LandLeakIter (1,1) double {mustBePositive} = 1
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.Quiet (1,1) logical = false
end
% the Filter spec is read FIRST, by the one parser of the vocabulary,
% so a malformed spec fails before any data is touched (A25)
[fspec, msg] = shLowLevel.filterSpec(opts.Filter, Allowed = ["none", "gauss"]);
if msg ~= ""
    error('shLowLevel:oceanChain:badFilter', '%s', msg);
end
if isempty(opts.kn)
    error('shLowLevel:oceanChain:noKn', ...
        'oceanChain requires load Love numbers: pass kn = ... explicitly.');
end
if isempty(opts.OceanMask)
    % documented as REQUIRED, and until v5.7.1 not refused: the empty mask
    % reached the trend fit and failed there with MATLAB:badsubscript (A28)
    error('shLowLevel:oceanChain:noOcean', ...
        ['OceanMask is required: the ocean mean and the barystatic trend ' ...
         'are integrals over it, and the toolbox assumes no land-ocean ' ...
         'boundary of its own. Give a ' ...
         'logical grid or an @(lat, lon) handle that is false over land ' ...
         '(see shLowLevel.oceanRMS).']);
end
R = opts.R; GM = opts.GM;           % the literals before v10.6.0
% ---- corrected series (shared core)
% Quiet reaches gravisL2B too (v5.23.4), which prints its own stages
l2bArgs = {'GIAEpoch', opts.GIAEpoch, 'GIAFile', opts.GIAFile, ...
    'Quiet', opts.Quiet};
if ~isempty(opts.SpanEnd), l2bArgs = [l2bArgs, {'SpanEnd', opts.SpanEnd}]; end
[ts, repL] = shLowLevel.gravisL2B(folder, opts.GravisFolder, l2bArgs{:});
ep = ts.epochs(:); T = numel(ep);
steps = repL.steps;
nL2B = numel(steps);                % gravisL2B has printed these already
nGad = 0;

% ---- global synthesis + masks
st = opts.GridStep;
lat = (-90+st/2 : st : 90-st/2)'; lon = (st/2 : st : 360-st/2)';
if isa(opts.OceanMask, 'function_handle')
    [LO, LA] = meshgrid(lon, lat);
    mk = logical(opts.OceanMask(LA, LO));
else
    mk = logical(opts.OceanMask);
end
kn = opts.kn; if size(kn, 2) > 1, kn = kn(:, 2); end
Cs = ts.Cs; Ss = ts.Ss;                     % value class: local working copy
nmaxS = size(Cs, 1) - 1;
if any(strlength(opts.GADFolder) > 0)       % optional GAD restore
    [Cs, Ss, nGad] = addGADFolder(Cs, Ss, ep, opts.GADFolder);
    steps(end+1) = sprintf("GAD restored for %d/%d epochs (folder %s)", ...
        nGad, T, strjoin(opts.GADFolder, ", "));
end
if opts.RemoveLandLeakage
    [Cs, Ss] = local_separateLandLeakage(Cs, Ss, opts.kn, mk, lat, lon, GM, R, ...
        opts.LandLeakIter);
    steps(end+1) = sprintf(...
        "iterative land-leakage separation (%d sweeps) for %d epochs", ...
        opts.LandLeakIter, T);
end
if opts.CoastBufferKm > 0
    a0 = nnz(mk);
    mk = shLowLevel.erodeMask(mk, lat, lon, opts.CoastBufferKm);
    steps(end+1) = sprintf(...
        "coast buffer %g km: mask %d -> %d pixels", ...
        opts.CoastBufferKm, a0, nnz(mk));
end
if fspec.kind == "gauss"
    rkm = fspec.radiusKm;
    wf = shLowLevel.shGaussianWeights(nmaxS, rkm); wf = wf(:);
    for k = 1:T
        Cs(:,:,k) = Cs(:,:,k) .* wf;
        Ss(:,:,k) = Ss(:,:,k) .* wf;
    end
    steps(end+1) = "filter " + opts.Filter + " applied before synthesis";
end
E = synthesizeEwhStack(Cs, Ss, GM, R, lat, lon, kn);
steps(end+1) = sprintf("EWH synthesis %d epochs, %g-deg grid, nmax %d", ...
    T, st, nmaxS);
% ---- ocean-mean series + fits
dphi = deg2rad(st); dlam = deg2rad(st);
[~, LA2] = meshgrid(lon, lat);
% the pixel areas on the sphere the EWH layer is defined on, radius R
% (N-026: 6371 km made every Gt figure 0.224 % low)
Apix = (R^2) * cosd(LA2) * dphi * dlam;
wA = Apix(mk); oceanArea = sum(wA);
X = reshape(E, [], T);
om = (wA' * X(mk(:), :))' / oceanArea * 100;              % cm
A6 = harmonicDesign(ep, T);
nGaa = 0;
if any(strlength(opts.GAAFolder) > 0)
    [gaaM, nGaa] = local_gaaOceanMean(opts.GAAFolder, ep, GM, R, lat, lon, ...
        kn, mk, wA, oceanArea);
    om = om - gaaM;                       % Chambers & Willis 2010
    steps(end+1) = sprintf("subtracted GAA ocean mean for %d/%d epochs", ...
        nGaa, T);
end
x = A6 \ om;
r = om - A6*x;
sig = sqrt(sum(r.^2) / (T - 6));
Sxx = sum((ep-mean(ep)).^2);
trend = x(2) * 10;                                        % cm/yr -> mm/yr
trendSigma = sig / sqrt(Sxx) * 10;
ampAnnual = hypot(x(3), x(4)) * 10;                       % mm
trendGt = (x(2)/100) * oceanArea * 1000 / 1e12;           % m/yr*m^2*rho/1e12
% ---- per-pixel residual RMS (the honest noise proxy after separation)
coef = A6 \ X(mk(:), :)';
residRMS = sqrt(mean((X(mk(:), :)' - A6*coef).^2, 1));
sigMon = sqrt(median(residRMS.^2));                       % robust vs coasts
if opts.SeparateCirculation
    Rpx = X(mk(:), :)' - A6 * coef;                       % T x Q residuals
    % MaxModes=3 is a deliberate conservative cap: the Marchenko-Pastur
    % edge assumes i.i.d. noise, but GRACE pixel residuals are spatially
    % correlated, which makes the edge liberal (the uncapped chain kept
    % 10 modes on the real 252-month residuals). Inspect out.lamModes
    % before trusting more than the leading modes (infE.bulkEdge, the MP
    % edge, stays internal - out does not carry it).
    [circ, nz, infE] = shLowLevel.eofSeparate(Rpx', wA, MaxModes = 3);
    sigMon = infE.rmsNoise;                               % noise, de-circulated
    circulationRMS = sqrt(sum(wA .* mean(circ.^2, 2)) / sum(wA));
    steps(end+1) = sprintf(...
        "EOF separation: %d modes (North), circ RMS %.4f m, noise %.4f m", ...
        infE.nKeep, circulationRMS, sigMon);
else
    circulationRMS = NaN; infE = struct('nKeep', 0, 'lam', []); nz = []; %#ok<NASGU>
end
steps(end+1) = sprintf(...
    "ocean mean: trend %+.2f mm/yr (%+.1f Gt/yr), amp %.1f mm, sigMon %.4f m", ...
    trend, trendGt, ampAnnual, sigMon);
out = struct('epochs', ep, 'oceanMean', om, 'trend', trend, ...
    'trendGt', trendGt, 'trendSigma', trendSigma, 'annualAmp', ampAnnual, ...
    'sigMon', sigMon, 'oceanArea', oceanArea, ...
    'circulationRMS', circulationRMS, 'nModes', infE.nKeep, ...
    'lamModes', infE.lam);
rep = struct('steps', steps, 'version', shLowLevel.version(), ...
    'nEpochs', T, 'nGadRestored', nGad, 'nGaaApplied', nGaa);
if ~opts.Quiet, fprintf('  %s\n', steps(nL2B+1:end)); end
end


function [gaaM, nGaa] = local_gaaOceanMean(gaaFolder, ep, GM, R, lat, lon, ...
    kn, mk, wA, oceanArea)
% per-epoch ocean mean of GAA [cm], begin-matched like GAD; epochs
% without a file keep 0 (recorded by the caller)
% the folder's files and its archives' members (a series as downloaded)
df = strings(0, 1);
gaaFolder = gaaFolder(isfolder(gaaFolder));  % the folders that exist
if ~isempty(gaaFolder)
    df = shLowLevel.seriesFiles(gaaFolder, Pattern = "GAA-2_*.gfc");
end
tok = regexp(cellstr(regexprep(df, '^.*[\\/]', ''))', 'GAA-2_(\d{4})(\d{3})-', 'tokens', 'once');
begG = nan(numel(tok), 1);
for k = 1:numel(tok)
    y = str2double(tok{k}{1}); d = str2double(tok{k}{2});
    begG(k) = dayOfYearToYear(y, d, 0);     % the start of the first day
end
T = numel(ep); gaaM = zeros(T, 1); nGaa = 0; Pl = [];
for k = 1:T
    [dmin, j] = min(abs(begG - (ep(k) - 15/365)));
    if isempty(dmin) || dmin > 0.05, continue; end
    g = shCoefficients.read(df(j));
    if isempty(Pl)
        [E, ~, ~, Pl] = shLowLevel.shSynthesis(g.C, g.S, GM, R, lat, lon, ...
            'Quantity', 'ewh', 'kn', kn(1:size(g.C,1)), 'Nmin', 0);
    else
        E = shLowLevel.shSynthesis(g.C, g.S, GM, R, lat, lon, ...
            'Quantity', 'ewh', 'kn', kn(1:size(g.C,1)), 'Nmin', 0, 'P', Pl);
    end
    gaaM(k) = (wA' * E(mk)) / oceanArea * 100;
    nGaa = nGaa + 1;
end
end

function [Cs, Ss] = local_separateLandLeakage(Cs, Ss, kn1, mk, lat, lon, GM, R, nIter)
%LOCAL_SEPARATELANDLEAKAGE Per epoch, split the field into its land part (outside
%   the ocean mask MK) and ocean part in NITER sweeps, and remove the land part.
if size(kn1, 2) > 1, kn1 = kn1(:, 2); end
nmaxC = size(Cs, 1) - 1;
for k = 1:size(Cs, 3)
    Lc = zeros(size(Cs, 1)); Ls = Lc; Oc = Lc; Os = Lc;
    for it = 1:nIter
        EL = shLowLevel.shSynthesis(Cs(:,:,k) - Oc, Ss(:,:,k) - Os, ...
            GM, R, lat, lon, 'Quantity','ewh', 'kn',kn1, 'Nmin',0);
        EL(mk) = 0;
        gL = shCoefficients.analysis(EL, lat, lon, nmaxC, ...
            kn = kn1, Quantity = "ewh");
        Lc = gL.C; Ls = gL.S;
        EO = shLowLevel.shSynthesis(Cs(:,:,k) - Lc, Ss(:,:,k) - Ls, ...
            GM, R, lat, lon, 'Quantity','ewh', 'kn',kn1, 'Nmin',0);
        EO(~mk) = 0;
        gO = shCoefficients.analysis(EO, lat, lon, nmaxC, ...
            kn = kn1, Quantity = "ewh");
        Oc = gO.C; Os = gO.S;
    end
    Cs(:,:,k) = Cs(:,:,k) - Lc;
    Ss(:,:,k) = Ss(:,:,k) - Ls;
end
end
