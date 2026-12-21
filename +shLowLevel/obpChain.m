function [out, rep] = obpChain(folder, varargin)
%OBPCHAIN Ocean-bottom-pressure fields (GravIS Level-3 OBP recipe).
%
%   [OUT, REP] = shLowLevel.obpChain(FOLDER, kn = KN, OceanMask = OC,
%   GADFolder = GAD) produces gridded ocean-bottom-pressure anomalies
%   in EWH following the GravIS/GFZ Level-3 OBP definition: gravisL2B
%   corrections (C20/C30/C21/S21, degree 1, minus NFIL mean, GIA) ->
%   GAD added back on the coefficient level -> filter (AFTER the GAD
%   addition - the GravIS order) -> EWH synthesis -> anomalies against
%   the mean over RefPeriod, land set to NaN.
%
%   OBP versus the barystatic oceanChain - the distinction is the
%   atmosphere: bottom pressure is the weight of the FULL column
%   (water + air), so GAD is restored and NOTHING is subtracted; the
%   ocean mean of OBP therefore contains the mean atmospheric mass
%   over the oceans. oceanChain removes that term (ocean mean of GAA,
%   Chambers & Willis 2010) to isolate water mass. Same core, one
%   step apart.
%
%   Filter note (applies to oceanChain too): GAD is added BEFORE the
%   filter, so model and observation see the same smoothing - the
%   GravIS Level-3 order. The ocean MEAN is filter-invariant to
%   0.01 mm/yr (measured); pixel FIELDS are not, so declare the
%   filter when comparing OBP grids.
%
%   Inputs
%     folder  (1 x 1) string  monthly .gfc folder (GSM-2_*, any centre)
%
%   Options
%     kn ([])            (N x 2 | N x 1) REQUIRED load Love numbers
%     OceanMask ([])     (fn handle | nLat x nLon logical) REQUIRED
%                        ocean decision, false over land
%     GADFolder ("")     (1 x K) string  REQUIRED folder of GAD-2_*.gfc,
%                        or several read as one (v12.2.0), e.g. the GAD
%                        folders of a GRACE and a GRACE-FO release:
%                        <dataFolder>/series/GAX/<series tag>/GAD, where
%                        shLowLevel.downloadData("gax", DataPool = POOL) puts them (an
%                        archive there is read in place; a folder is not
%                        searched recursively) - OBP without GAD is
%                        not OBP, so the empty default errors
%     GravisFolder ("")  GravIS aux folder; "" = shipped data/gravis
%                        (shLowLevel.shippedGravisFolder)
%     GIAFile ("GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz")
%                        "" disables the GIA rate (see gravisL2B)
%     GIAEpoch (2011)    (1 x 1) GIA reference epoch
%     GridStep (1)       (1 x 1) synthesis graticule [deg]
%     SpanEnd ([])       (1 x 1) keep epochs <= SpanEnd [decimal yr]
%                        (+ 0.05 yr slack, as gravisL2B applies it);
%                        [] = no cut (Inf)
%     Filter ("gauss445") "none" | "gaussN" [km], applied after GAD
%     RefPeriod ([2002.25, 2020.25])  (1 x 2) anomaly reference window
%                        [decimal years], half-open [start, end), the
%                        GravIS 2002/04-2020/03 convention
%     GM (3.986004415e14) (1 x 1) [m^3/s^2] and
%     R (6378136.3)      (1 x 1) [m]  the synthesis constants, as in
%                        the sibling chains; R is also the radius of the
%                        pixel areas of oceanMeanOBP (v10.6.0; the
%                        defaults are the values used before)
%     FileID (-1)  file identifier from fopen the messages also go to (-1: none);
%         they go through shLowLevel.internal.logbook (R8)
%     ShowOnScreen (true)  print the messages on screen
%     Quiet (false)      (1 x 1) suppress progress output: gravisL2B's
%                        stages, then this chain's own, one per line.
%                        Changed in 11.0.0: before, the default was true
%                        (here and in oceanChain only), and Quiet = false
%                        printed gravisL2B's stages twice
%
%   Outputs
%     out  (1 x 1) struct with fields
%       grid      (nLat x nLon x T) OBP anomaly [cm EWH], land NaN
%       lat, lon  (nLat x 1), (nLon x 1) grid vectors [deg]
%       epochs    (T x 1) decimal years
%       refMean   (nLat x nLon) subtracted reference-period mean [cm]
%       oceanMeanOBP (T x 1) area-weighted ocean mean of the anomaly
%                 [cm] - contains the atmospheric term by definition
%     rep  (1,1) struct  fields
%          steps         (1,K) string  the stages applied, with parameters
%                        - a row, as in gravisRegionChain, oceanChain,
%                        standardChain and twsChain. Changed in 11.0.0:
%                        before, a column (K,1)
%          version       (1,1) struct  shLowLevel.version() at run time
%                        (Name, Version, Date, Root, Provenance) - a
%                        struct, as in gravisRegionChain, oceanChain,
%                        standardChain and twsChain. Changed in 11.0.0:
%                        before, the string "<Name> <Version>"
%          nEpochs       (1,1) double  epochs processed
%          nGadRestored  (1,1) double  months the GAD restore reached
%          nRefEpochs    (1,1) double  epochs inside RefPeriod
%
%   Example
%     pool = "E:/DATAPOOL";                    % your data pool
%     shLowLevel.downloadData("gax", "GAD", DataPool = pool);   % series/GAX/<tag>/GAD
%     shLowLevel.downloadData("loveNumbers", DataPool = pool);
%     a = shLowLevel.downloadData("icgem", "COST-G_RL02", DataPool = pool);  % GSM-2_*
%     f = shLowLevel.downloadData("gravis", "tws", DataPool = pool);
%     LN = shLowLevel.readLoveNumbers(fullfile(pool, "GravityField", ...
%         "loveNumbers", "loadLoveNumbers_Gegout97.txt"));
%     % ocean: no TWS value (the GravIS land grid runs north to south, the
%     % chain's 1-degree grid south to north), within 66 deg of the equator
%     [tws, latT] = shLowLevel.readGrid(f(1), Var = "tws");
%     oc = flipud(isnan(tws(:, :, 1))) & abs(flipud(latT)) <= 66;
%     [out, rep] = shLowLevel.obpChain(fileparts(a(1)), kn = LN.kn, ...
%         OceanMask = oc, GADFolder = fullfile(shLowLevel.dataFolder(), ...
%         "series", "GAX", ["01_GRACE_GFZ_GFZ_Release_06", ...
%         "01_GRACE_GFZ_GFZ_Release_06.3__GFO_"], "GAD"));
%     imagesc(out.lon, out.lat, out.grid(:, :, end)); axis xy
%
%   Error identifiers
%     shLowLevel:obpChain:noKn             kn not supplied (the identifier
%         was shLowLevel:obpChain:missingKn before 10.6.0)
%     shLowLevel:obpChain:badFilter        Filter is not "none" or a valid
%         "gauss<radiusKm>" (read by shLowLevel.filterSpec; before
%         v5.7.0 any other text became a NaN radius)
%     shLowLevel:obpChain:missingGAD       GADFolder empty (every entry)
%     shLowLevel:obpChain:noOcean          OceanMask not supplied; it is
%         REQUIRED, and before v5.7.1 its absence was not refused
%     shLowLevel:obpChain:emptyRefPeriod   no epochs inside RefPeriod
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-12 (v3.11.0); GADFolder a folder list by Claude (Opus 5.5),
%   2026-12-10 (v12.2.0).
arguments
    folder (1,1) string
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("obpChain", ["kn" "OceanMask"], varargin);
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
data = dataArguments_obpChain(dataPairs{:});
[fspec, msg] = shLowLevel.filterSpec(opts.Filter, Allowed = ["none", "gauss"]);
if msg ~= ""
    error('shLowLevel:obpChain:badFilter', '%s', msg);
end
if isempty(data.kn)
    error('shLowLevel:obpChain:noKn', ...
        'obpChain requires load Love numbers: pass kn = ... explicitly.');
end
if all(strlength(opts.GADFolder) == 0)
    error('shLowLevel:obpChain:missingGAD', ...
        ['OBP is GSM plus GAD by definition - pass GADFolder= ' ...
         '(shLowLevel.downloadData("gax", DataPool = POOL) puts GAD in ' ...
         '<dataFolder>/series/GAX/<series tag>/GAD).']);
end
if isempty(data.OceanMask)
    % documented as REQUIRED, and until v5.7.1 not refused: an empty mask
    % masked nothing, so the grid kept its land values and the ocean mean
    % came back empty - read from the code, not run (no GAD data; A28)
    error('shLowLevel:obpChain:noOcean', ...
        ['OceanMask is required: the anomalies are set to NaN over land ' ...
         'and the ocean mean is an integral over the ocean; the toolbox ' ...
         'assumes no land-ocean boundary of its own. Give a logical ' ...
         'grid or an @(lat, lon) ' ...
         'handle that is false over land (see shLowLevel.oceanRMS).']);
end
R = opts.R; GM = opts.GM;           % the literals before v10.6.0
% ---- corrected series (shared core)
% Quiet reaches gravisL2B too (v5.23.4), which prints its own stages
l2bArgs = {'GIAEpoch', opts.GIAEpoch, 'GIAFile', opts.GIAFile, ...
    'Quiet', opts.Quiet, 'FileID', opts.FileID, 'ShowOnScreen', opts.ShowOnScreen};
if ~isempty(opts.SpanEnd), l2bArgs = [l2bArgs, {'SpanEnd', opts.SpanEnd}]; end
[ts, repL] = shLowLevel.gravisL2B(folder, opts.GravisFolder, l2bArgs{:});
ep = ts.epochs(:); T = numel(ep);
steps = repL.steps;
nL2B = numel(steps);                % gravisL2B has printed these already
Cs = ts.Cs; Ss = ts.Ss;
% ---- GAD BEFORE the filter (GravIS Level-3 order)
[Cs, Ss, nGad] = addGADFolder(Cs, Ss, ep, opts.GADFolder);
steps(end+1) = sprintf("GAD restored for %d/%d epochs (folder %s)", ...
    nGad, T, strjoin(opts.GADFolder, ", "));
if fspec.kind == "gauss"
    rkm = fspec.radiusKm;
    nmaxS = size(Cs, 1) - 1;
    wf = shLowLevel.shGaussianWeights(nmaxS, rkm); wf = wf(:);
    for k = 1:T
        Cs(:,:,k) = Cs(:,:,k) .* wf;
        Ss(:,:,k) = Ss(:,:,k) .* wf;
    end
    steps(end+1) = "filter " + opts.Filter + " applied after GAD";
end
% ---- synthesis
st = opts.GridStep;
lat = (-90+st/2 : st : 90-st/2)'; lon = (st/2 : st : 360-st/2)';
if isa(data.OceanMask, 'function_handle')
    [LO, LA] = meshgrid(lon, lat);
    mk = logical(data.OceanMask(LA, LO));
else
    mk = logical(data.OceanMask);
end
kn = data.kn; if size(kn, 2) > 1, kn = kn(:, 2); end
E = synthesizeEwhStack(Cs, Ss, GM, R, lat, lon, kn);
E = E * 100;                                             % m -> cm
steps(end+1) = sprintf("EWH synthesis %d epochs, %g-deg grid", T, st);
% ---- anomalies against the RefPeriod mean, land NaN
inRef = ep >= opts.RefPeriod(1) & ep < opts.RefPeriod(2);
if ~any(inRef)
    error('shLowLevel:obpChain:emptyRefPeriod', ...
        'no epochs inside RefPeriod [%.3f, %.3f).', ...
        opts.RefPeriod(1), opts.RefPeriod(2));   % error takes scalars only
end
refMean = mean(E(:, :, inRef), 3);
G = E - refMean;
G(repmat(~mk, 1, 1, T)) = NaN;
refMean(~mk) = NaN;
steps(end+1) = sprintf("anomalies vs mean of %d ref epochs; land NaN", ...
    nnz(inRef));
% ---- diagnostic ocean mean (contains the atmospheric term!)
dphi = deg2rad(st); dlam = deg2rad(st);
[~, LA2] = meshgrid(lon, lat);
Apix = (R^2) * cosd(LA2) * dphi * dlam;          % EWH radius (N-026)
wA = Apix(mk);
X = reshape(G, [], T);
omOBP = (wA' * X(mk(:), :))' / sum(wA);
out = struct('grid', G, 'lat', lat, 'lon', lon, 'epochs', ep, ...
    'refMean', refMean, 'oceanMeanOBP', omOBP);
rep = struct('steps', steps, 'version', shLowLevel.version(), ...
    'nEpochs', T, 'nGadRestored', nGad, 'nRefEpochs', nnz(inRef));
if ~opts.Quiet, say('  %s\n', steps(nL2B+1:end)); end
end

function data = dataArguments_obpChain(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.OceanMask = []
end
end
