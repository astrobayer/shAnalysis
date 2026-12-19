classdef shSeries
%SHSERIES Time series of spherical harmonic coefficient sets.
%
%   Wraps a stack of shCoefficients over epochs and provides everything
%   with a time dimension: the mean field, the climatology (bias / trend /
%   annual / semi-annual), GAX background restoration, the classic
%   destripe+Gaussian chain applied per epoch, and the tvANS
%   time-variable anisotropic Wiener filter with exact basin
%   deconvolution. Immutable value class with provenance in .history.
%
%   Construction
%     ts = shSeries.read("GSM-2_*.gfc");        % pattern, sorted by epoch
%     ts = shSeries.read(fileList);              % string array of paths
%     ts = shSeries(objArray);                   % from shCoefficients array
%
%   Typical use
%     ts   = ts.restore(shSeries.read("GAD-2_*.gfc"));   % add background
%     m    = ts.mean;                                    % mean field
%     dts  = ts - m;                                     % anomalies
%     [clim, resid] = dts.climatology(Robust=true);      % + shClimatology
%     tsA  = dts.destripe(MinOrder=6).gaussian(300);     % classic chain
%     [tsF, op] = dts.filter("tvANS", Constraints=ocean);% optimal chain
%     avg  = tsF.basinAverage(B, Deconvolve=true, Op=op);
%
%   Properties (read-only)
%     Cs, Ss        (nmax+1)x(nmax+1)xT double   coefficient stacks
%     sigmaCs/Ss    same or []                    formal error stacks
%     epochs        (T,1) double  decimal years
%     GM, R         (1,1) double
%     nmax, nEpochs (dependent)
%     productType   (1,1) string
%     tideSystem    (1,1) string  the tide system its epochs state
%                   ("tide_free" | "zero_tide" | "mean_tide"), "unknown"
%                   when none does; operations that combine it with
%                   another field or series refuse a different stated one
%     names         (T,1) string
%     history       string column
%
%   See also shCoefficients, shClimatology.
%
%   Claude (Fable 5), 2026-08-07.
%   v3.29.0, 2026-08-20: mean(Range=, Estimator=) and select(Range=)
%   added; the standard error of the mean now divides by the valid
%   epoch count per coefficient - Claude (Opus 5).
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

properties (SetAccess = private)
    Cs double
    Ss double
    sigmaCs double = []
    sigmaSs double = []
    epochs (:,1) double
    GM (1,1) double = 3.986004415e14
    R (1,1) double = 6378136.3
    productType (1,1) string = "unknown"
    tideSystem (1,1) string = "unknown"
    names (:,1) string = string.empty(0,1)
    history string = string.empty(0,1)
end

properties (Dependent)
    nmax
    nEpochs
end

methods
    function obj = set.history(obj, h)
        % normalize to a string column: scalar-seeded (end+1) growth
        % otherwise produces rows and breaks vertcat chains (v2.2 fix)
        h = string(h);                       % chars -> scalar string first
        obj.history = h(:);
    end

    function obj = shSeries(in, varargin)
        %SHSERIES Construct from an shCoefficients array or raw stacks.
        %   ts = shSeries(objArray)
        %   ts = shSeries(Cs, Epochs=..., Ss=...)  (raw-stack form via opts)
        %
        %   Inputs
        %     in  (nmax+1 x nmax+1 x T) double or (1,T) shCoefficients  coefficient stacks or object array
        %   Outputs
        %     obj        (1 x 1) shSeries   epoch-sorted monthly stack with sigmas and history
        %
        %   Options
        %     Ss ([])  sine stack of the raw-stack form, same size as Cs
        %     Epochs ([])  (T x 1) decimal years of the raw-stack form, one
        %         per layer; the stacks, sigma stacks and Names are sorted
        %         into ascending epoch order with them
        %     GM (3.986004415e14)  gravitational constant times mass
        %         [m^3/s^2] of the series (overridable default)
        %     R (6378136.3)  reference radius [m] of the series
        %     ProductType ("unknown")  provider product code shared by all
        %         epochs, e.g. "GSM"
        %     TideSystem ("unknown")  tide system of the raw-stack form:
        %         "tide_free" | "zero_tide" | "mean_tide" | "unknown". The
        %         object-array form takes it from the elements instead
        %     Names (string.empty(0,1))  display labels, one per solution/series
        %     SigmaCs ([])  formal 1-sigma stack for Cs, same size
        %     SigmaSs ([])  formal 1-sigma stack for Ss, same size
        %     History (string.empty(0,1))  initial processing history; every
        %         operation appends one line
        %
        %   The options apply to the raw-stack form only. The object-array
        %   form refuses them (shSeries:shSeries:badInput): it takes the
        %   constants, tide system, names, sigmas and epochs from the
        %   shCoefficients elements. Changed in 11.0.0: before, the
        %   object-array form ignored them.
        %
        %   Error identifiers
        %     shSeries:shSeries:badInput
        %         the raw-stack form needs a square Cs, a matching Ss=, and one
        %         Epochs= entry per layer; the object-array form was given a
        %         name-value option
        %     shSeries:shSeries:badNames
        %         Names= is neither empty nor one name per layer of Cs
        %     shSeries:shSeries:badSigma
        %         SigmaCs= or SigmaSs= is not the size of Cs, or only one of
        %         the two is given
        %     shSeries:shSeries:constantsMismatch
        %         GM differs between epochs of the series by more than 1e-12
        %         or R by more than 1e-9, relative
        %     shSeries:shSeries:sizeMismatch
        %         the epochs do not all share nmax - truncate first
        %     shSeries:shSeries:tideMismatch
        %         the elements state different tide systems (IERS 2010
        %         eq. 6.13: their C20 differ by the permanent tide).
        %         Elements stating none ("unknown" or "") pass; the series
        %         carries the one system the others state
        % The options carry no default here, so that a field of OPTS means
        % the caller gave it; stackDefaults declares the defaults.
        arguments
            in
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries", ["Ss" "Epochs" "Names" "SigmaCs" "SigmaSs" "History"], varargin);
        data = dataArguments_shSeries(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isa(in, 'shCoefficients')
            stated = setdiff(string(fieldnames(opts)), ["meta", opts.meta.assumed]);
            if ~isempty(stated)
                error('shSeries:shSeries:badInput', ...
                    ['The object-array form takes no name-value options; ' ...
                     'they apply to the raw-stack form only.']);
            end
            obj = fromCoefficientArray(obj, in(:));
        else
            given = namedargs2cell(rmfield(opts, ["meta", intersect(opts.meta.assumed, ...
                ["GM" "R" "ProductType" "TideSystem"])]));
            obj = fromStacks(obj, in, stackDefaults(given{:}));
        end
    end

    function n = get.nmax(obj), n = size(obj.Cs, 1) - 1; end
    function T = get.nEpochs(obj), T = size(obj.Cs, 3); end

    function g = at(obj, k)
        %AT Extract epoch k as an shCoefficients.
        %   Inputs
        %     k  (1 x 1) positive integer   epoch index, 1-based
        %
        %   Outputs
        %     g          (1 x 1) shCoefficients   month k with epoch and sigmas
        %
        %   Error identifiers
        %     shSeries:at:badIndex
        %         k exceeds nEpochs
        %
        arguments
            obj
            k (1,1) double {mustBeInteger, mustBePositive}
        end
        if k > obj.nEpochs
            error('shSeries:at:badIndex', 'k=%d exceeds nEpochs=%d.', k, obj.nEpochs);
        end
        sc = []; ss = [];
        if ~isempty(obj.sigmaCs), sc = obj.sigmaCs(:,:,k); ss = obj.sigmaSs(:,:,k); end
        nm = "";
        if numel(obj.names) >= k, nm = obj.names(k); end
        g = shCoefficients(obj.Cs(:,:,k), obj.Ss(:,:,k), SigmaC = sc, ...
            SigmaS = ss, GM = obj.GM, R = obj.R, Epoch = obj.epochs(k), ...
            ProductType = obj.productType, TideSystem = obj.tideSystem, ...
            Name = nm, History = [obj.history; sprintf("extracted epoch %d", k)]);
    end

    % --------------------------------------------------- series statistics
    function [g, info] = mean(obj, varargin)
        %MEAN Mean field, over the whole series or a user-given window.
        %   G = ts.mean() averages every epoch and returns an
        %   shCoefficients whose sigmas are the standard error of the
        %   temporal scatter, divided by the number of VALID epochs per
        %   coefficient (before v3.29.0 it divided by nEpochs, which
        %   understated the sigmas of any series holding NaN months).
        %
        %   G = ts.mean(Range = [t1 t2]) averages only the epochs with
        %   t1 <= t <= t2, given as decimal years or as a 1 x 2 datetime.
        %   Identical to ts.select(Range = [t1 t2]).mean(), in one call.
        %
        %   [G, INFO] = ts.mean(Range = [t1 t2], Estimator = "model")
        %   instead fits bias / trend / annual / semi-annual (+Periods) to
        %   the epochs inside the window, with the reference epoch AT the
        %   window centre, and returns the exact time integral of that
        %   model over [t1 t2]. Because the reference epoch is the centre,
        %   the integral collapses to
        %
        %       mean = bias + sum_k s(P_k) * cos_k,
        %       s(P) = sin(pi*D/P) / (pi*D/P),   D = t2 - t1,
        %
        %   the model at the window centre with every harmonic damped by a
        %   sinc factor (returned in INFO.attenuation). For a whole number
        %   of years s = 0 exactly, so the period mean is the trend line at
        %   the centre - whatever the phase of the annual signal, and
        %   wherever the gaps sit.
        %
        %   Which estimator: on a completely sampled window the two agree
        %   to round-off, and "arithmetic" is the cheaper and more robust
        %   choice. On an unevenly covered window the arithmetic mean
        %   carries the trend and annual signal of whichever epochs
        %   survived - 0.069 of a 1.2 annual amplitude for a single
        %   6-month block missing out of six years, and INFO.centroidOffset
        %   times the trend for the trend part. Voronoi time-weighting was
        %   tested as a third option and rejected: it never won and lost by
        %   4x across the 2017-2018 mission gap, because the two epochs
        %   bracketing a gap each collect half a year of weight
        %   (tests/oracles/validate_meanperiod.py holds the measured table).
        %
        %   The epoch attached to G is the epoch centroid of the averaged
        %   months for "arithmetic" - which is the epoch that estimator
        %   actually refers to once a trend is present - and the window
        %   centre for "model".
        %
        %   Options
        %     Range ([])         (1 x 2) double decimal years [t1 t2], or a
        %         1 x 2 datetime; [] uses the full series
        %     Estimator ("arithmetic")  (1 x 1) string, "arithmetic" (equal
        %         weights) or "model" (fit and integrate, see above)
        %     Periods (double.empty(1,0))  (1 x K) double extra harmonic
        %         periods [yr] for Estimator = "model", beyond the built-in
        %         annual and semi-annual - e.g. 161/365.25 for the S2 alias
        %     Omitnan (true)     (1 x 1) logical, ignore NaN coefficients
        %         ("arithmetic") or drop NaN epochs ("model"); false makes
        %         a NaN month poison the result / raise shSeries:stack:nanInSeries
        %     MinEpochs (1)      (1 x 1) double, minimum number of epochs
        %         inside the window; below it the call errors
        %
        %   Outputs
        %     g          (1 x 1) shCoefficients   mean field over the window,
        %         with sigmas (scatter-based for "arithmetic", propagated
        %         through the fit for "model"; NaN for "model" when the
        %         window holds exactly as many epochs as the model has
        %         parameters, so no residual variance exists)
        %     info       (1,1) struct   fields
        %         estimator       (1,1) string   which estimator ran
        %         range           (1,2) double   the window requested
        %         nUsed           (1,1) double   epochs that contributed
        %         nTotal          (1,1) double   epochs in the series
        %         nDropped        (1,1) double   epochs dropped as empty
        %         span            (1,2) double   first and last epoch used
        %         coverage        (1,1) double   used*dt / window length,
        %                         capped at 1; NaN below two epochs
        %         maxGapYears     (1,1) double   largest gap between two
        %                         used epochs; NaN below two epochs
        %         centroidOffset  (1,1) double   mean(used) minus the
        %                         window centre - how lopsided the sample
        %                         is
        %         epoch           (1,1) double   the epoch stamped on the
        %                         returned field
        %         attenuation     (K+2 x 2) double  [period factor];
        %                         Estimator="model" only
        %
        %   Example
        %     gBase = ts.mean(Range = [2004 2010]);
        %     [gGap, info] = ts.mean(Range = [2015 2021], Estimator = "model");
        %
        %   Error identifiers
        %     shSeries:range:badRange
        %         Range= is not [t1 t2] with t2 > t1 (decimal years or datetime)
        %     shSeries:mean:emptyRange
        %         no epoch falls inside Range=
        %     shSeries:stack:nanInSeries
        %         Estimator="model" on stacks that carry NaN or Inf - fill or
        %         drop the gap epochs first. The `stack` segment marks a check shared by
%         several methods, so it stays stable if the private helper
%         behind it is renamed
        %     shSeries:mean:noEpoch
        %         Estimator="model" needs a finite epoch on every entry
        %     shSeries:mean:sparseWindow
        %         warning - Estimator="model" and the window is less than half
        %         covered by epochs
        %     shSeries:mean:tooFewEpochs
        %         the window holds fewer than MinEpochs epochs, or fewer than the
        %         deterministic model has parameters
        %
        %   See also select, climatology, at
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_mean", string.empty, varargin);
        hasRange = ~isempty(opts.Range);
        if hasRange
            rg = rangeToYears(opts.Range);
            keep = find(obj.epochs(:)' >= rg(1) & obj.epochs(:)' <= rg(2));
            if isempty(keep)
                error('shSeries:mean:emptyRange', ...
                    ['No epoch falls in [%.4f %.4f]; the series spans ' ...
                     '%.4f to %.4f.'], rg(1), rg(2), ...
                    min(obj.epochs), max(obj.epochs));
            end
            sub = obj.select(keep);
        else
            sub = obj;
            rg = [min(obj.epochs), max(obj.epochs)];
        end

        nDropped = 0;
        if opts.Estimator == "model"
            if isempty(sub.epochs) || any(~isfinite(sub.epochs))
                error('shSeries:mean:noEpoch', ...
                    'Estimator="model" requires a finite epoch for every entry.');
            end
            if opts.Omitnan
                before = sub.nEpochs;
                sub = sub.dropNaN();
                nDropped = before - sub.nEpochs;
            else
                sub.assertClean('mean(Estimator="model")');
            end
        end
        if sub.nEpochs < opts.MinEpochs
            error('shSeries:mean:tooFewEpochs', ...
                'The window holds %d epoch(s), MinEpochs = %d.', ...
                sub.nEpochs, opts.MinEpochs);
        end

        atten = double.empty(0, 2);
        if opts.Estimator == "arithmetic"
            if opts.Omitnan, flag = 'omitnan'; else, flag = 'includenan'; end
            Cm = mean(sub.Cs, 3, flag);
            Sm = mean(sub.Ss, 3, flag);
            if opts.Omitnan
                nC = sum(~isnan(sub.Cs), 3);
                nS = sum(~isnan(sub.Ss), 3);
            else
                nC = repmat(sub.nEpochs, size(Cm));
                nS = repmat(sub.nEpochs, size(Sm));
            end
            % the standard error of the mean divides by the number of
            % values that actually entered it, per coefficient
            sc = std(sub.Cs, 0, 3, flag) ./ sqrt(max(nC, 1));
            ss = std(sub.Ss, 0, 3, flag) ./ sqrt(max(nS, 1));
            sc(nC < 2) = NaN;      % std of one sample is 0, not a sigma
            ss(nS < 2) = NaN;
            ep = mean(sub.epochs, 'omitnan');
        else
            [Cm, Sm, sc, ss, ep, atten] = modelWindowMean(sub, rg, opts.Periods);
        end

        info = meanWindowInfo(sub, rg, obj.nEpochs, nDropped, ...
            opts.Estimator, ep, atten);
        if opts.Estimator == "model" && info.coverage < 0.5
            warning('shSeries:mean:sparseWindow', ...
                ['Estimator="model": the window is %.0f%% covered ' ...
                 '(largest gap %.2f yr) - the model is extrapolating.'], ...
                100 * info.coverage, info.maxGapYears);
        end

        if hasRange || opts.Estimator ~= "arithmetic"
            nameStr = sprintf("mean(%s, %.3f-%.3f)", obj.productType, ...
                rg(1), rg(2));
            note = sprintf("%s mean over [%.4f %.4f] from %d epochs", ...
                opts.Estimator, rg(1), rg(2), sub.nEpochs);
        else
            nameStr = "mean(" + obj.productType + ")";
            note = sprintf("mean of %d epochs", sub.nEpochs);
        end
        g = shCoefficients(Cm, Sm, SigmaC = sc, SigmaS = ss, GM = obj.GM, ...
            R = obj.R, Epoch = ep, ProductType = obj.productType, ...
            TideSystem = obj.tideSystem, Name = nameStr, ...
            History = [obj.history; note]);
    end

    function [clim, resid] = climatology(obj, varargin)
        %CLIMATOLOGY Bias/trend/annual/semi-annual (+extra periods) fit.
        %   [CLIM, RESID] = ts.climatology(Robust=false, T0=mean(epochs),
        %       Periods=[], Weights=[])
        %   CLIM is an shClimatology; RESID the residual shSeries.
        %   Periods: extra periodic terms [years] - e.g. the GRACE tidal
        %   alias periods [161/365.25, 3.66, 7.48] (S2, K2, K1); without
        %   them, trend and semi-annual estimates absorb tidal aliasing.
        %   Weights: T x 1 per-epoch weights (e.g. 1./info.vce from the
        %   tvANS filter). CLIM carries per-coefficient 1-sigma
        %   significance (OLS formula, Monte-Carlo validated); component
        %   accessors return shCoefficients WITH sigmas, enabling
        %   significance-masked trend maps. Requires >= 6+2K epochs and
        %   NaN-free stacks (use dropNaN/select across the 2017-2018 gap).
        %   Options
        %     Robust (false)    (1 x 1) logical Huber re-weighting
        %     T0 (NaN)          (1 x 1) reference epoch; NaN uses the mean
        %     Periods (double.empty(1,0))  (1 x K) extra harmonic periods
        %         [yr] beyond the built-in annual + semiannual
        %     Weights ([])      (T x 1) epoch weights
        %     ARCorrect (false) (1 x 1) AR(1) correction of the sigmas
        %     HuberK (lane default)  (1 x 1) Huber tuning constant, Robust
        %         only; shLowLevel.fitDeterministicModel's default
        %     MaxIter (lane default)  (1 x 1) IRLS iterations, Robust only;
        %         shLowLevel.fitDeterministicModel's default
        %
        %   Outputs
        %     clim       (1 x 1) shClimatology   fitted bias/trend/annual/semiannual (+Periods=) with coefficient sigmas
        %     resid      (1 x 1) shSeries   residual series about the fit
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs first (raised
        %         by the shared stack check)
        %     shSeries:climatology:noEpoch
        %         climatology needs a finite epoch on every entry
        %     shSeries:climatology:tooFewEpochs
        %         fewer epochs than the climatology model has parameters
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_climatology", "Weights", varargin);
        data = dataArguments_shSeries_climatology(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        lane = struct();
        if ~isempty(opts.HuberK), lane.HuberK = opts.HuberK; end
        if ~isempty(opts.MaxIter), lane.MaxIter = opts.MaxIter; end
        laneArgs = namedargs2cell(lane);
        obj.assertClean('climatology');
        if any(~isfinite(obj.epochs))
            error('shSeries:climatology:noEpoch', ...
                'climatology requires finite epochs for every entry.');
        end
        nPar = 6 + 2*numel(opts.Periods);
        if obj.nEpochs < nPar
            error('shSeries:climatology:tooFewEpochs', ...
                'climatology needs >= %d epochs for %d parameters (got %d).', ...
                nPar, nPar, obj.nEpochs);
        end
        t0 = opts.T0;
        if isnan(t0), t0 = mean(sort(obj.epochs)); end
        X = obj.flatten();                             % (2*Nc) x T
        % the fit sees the epochs in time order (a select can leave them
        % in any order): ARCorrect's lag-1 product runs in sample order
        [tFit, ord] = sort(obj.epochs);
        sorted = isequal(ord(:), (1:obj.nEpochs)');
        w = opts.Weights;
        if ~sorted
            X = X(:, ord);
            if numel(w) == obj.nEpochs, w = w(ord); end
        end
        [~, XresX, coef, ~, coefSigma] = shLowLevel.fitDeterministicModel( ...
            X, tFit, laneArgs{:}, Robust = opts.Robust, T0 = t0, ...
            Periods = opts.Periods, Weights = w, ...
            ARCorrect = opts.ARCorrect);
        if ~sorted
            XresX(:, ord) = XresX;                     % back to storage order
        end
        clim = shClimatology.fromCoef(coef, t0, obj, ...
            Periods = opts.Periods, CoefSigma = coefSigma);
        resid = obj;
        [resid.Cs, resid.Ss] = obj.unflatten(XresX);
        if opts.ARCorrect
            clim = clim.withNote( ...
                "coefficient sigmas AR(1)-corrected (sandwich covariance)");
        end
        if isempty(opts.Periods)
            resid.history(end+1) = "climatology removed (bias/trend/annual/semi-annual)";
        else
            resid.history(end+1) = sprintf( ...
                "climatology removed (+%d extra periods)", numel(opts.Periods));
        end
    end

    function out = trendBreaks(obj, varargin)
        %TRENDBREAKS Piecewise-linear trends with break significance.
        %   OUT = ts.trendBreaks(Breaks=[2016.0], Periods=[], T0=,
        %       ARCorrect=false) fits the standard climatology design
        %   PLUS hinge terms max(0, t - tb) per break epoch (continuous
        %   piecewise-linear trend) to every coefficient, and tests the
        %   break's significance with an F-test against the no-break
        %   model (p-values via betainc - base MATLAB, no toolbox).
        %   Python-validated: 5.1% null rejection at the 5% level;
        %   F = 23 for a 0.02/yr break in 0.05-sigma noise (T = 120).
        %
        %   Returns a plain struct, not an shClimatology - the
        %   climatology schema stays fixed. See Outputs for the fields.
        %   Options
        %     Breaks (required) (1 x B) trend break epochs [decimal years];
        %         omitting it is MATLAB's own missing-argument error, an
        %         empty one raises noBreaks
        %     Periods (double.empty(1,0))  (1 x K) extra harmonic periods [yr]
        %     T0 (NaN)          (1 x 1) reference epoch; NaN uses the mean
        %     ARCorrect (false) (1 x 1) AR(1) correction of the sigmas
        %
        %   Outputs
        %     out  (1,1) struct  NOT an shCoefficients - the coefficient
        %          matrices are plain (n1 x n1) doubles - fields
        %          breaks              (1 x B) double  the break epochs, as
        %                              given [decimal years]
        %          t0                  (1,1) double  reference epoch used
        %          trend1C, trend1S    (n1 x n1) double  pre-break rate
        %                              [units/yr], cosine and sine
        %          sigmaTrend1C, sigmaTrend1S  (n1 x n1) double  their
        %                              1-sigma
        %          hingeC, hingeS      (n1 x n1 x B) double  rate CHANGE at
        %                              each break; the post-break rate is
        %                              trend1 + cumsum over the hinges
        %          sigmaHingeC, sigmaHingeS  (n1 x n1 x B) double  1-sigma
        %                              of the rate changes
        %          trendNoBreakC       (n1 x n1) double  rate of the
        %                              no-break model, the F-test's null
        %          sigmaTrendNoBreakC  (n1 x n1) double  its 1-sigma
        %          FS, pValueS         (n1 x n1) double  F statistic and
        %                              p-value per sine coefficient
        %          FC, pValueC         (n1 x n1) double  the same for the
        %                              cosine coefficients
        %
        %   Removed in 11.0.0: the fields F, pValue (use FC, pValueC).
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs
        %         first (raised by the shared stack check)
        %     shSeries:trendBreaks:noBreaks
        %         Breaks= is empty; trendBreaks needs at least one break epoch
        %     shSeries:trendBreaks:noEpoch
        %         an epoch is NaN or Inf
        %     shSeries:trendBreaks:tooFewEpochs
        %         the break model leaves no residual degree of freedom
        %         (nEpochs <= 6 + 2*numel(Periods) + numel(Breaks)), so the
        %         F-test is undefined
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_trendBreaks", string.empty, varargin);
        assert(~isempty(opts.Breaks), 'shSeries:trendBreaks:noBreaks', ...
            'trendBreaks needs at least one break epoch.');
        obj.assertClean('trendBreaks');
        if ~all(isfinite(obj.epochs))
            error('shSeries:trendBreaks:noEpoch', ...
                'trendBreaks requires a finite epoch for every entry.');
        end
        nParB = 6 + 2 * numel(opts.Periods) + numel(opts.Breaks);
        if obj.nEpochs <= nParB
            error('shSeries:trendBreaks:tooFewEpochs', ...
                ['The break model has %d parameters and the series %d ' ...
                 'epochs: no residual degree of freedom is left for the ' ...
                 'F-test.'], nParB, obj.nEpochs);
        end
        t0 = opts.T0;
        if isnan(t0), t0 = mean(sort(obj.epochs)); end
        n1 = obj.nmax + 1; Nc = n1^2; T = obj.nEpochs;
        X = [reshape(obj.Cs, Nc, T); reshape(obj.Ss, Nc, T)];
        % time order for ARCorrect's lag-1 product (see climatology)
        [tFit, ord] = sort(obj.epochs);
        if ~isequal(ord(:), (1:T)'), X = X(:, ord); end
        K = numel(opts.Breaks);
        nP = numel(opts.Periods);
        [~, Xr1, c1, ~, cs1] = shLowLevel.fitDeterministicModel(X, tFit, ...
            T0 = t0, Periods = opts.Periods, ARCorrect = opts.ARCorrect);
        [~, XrB, cB, ~, csB] = shLowLevel.fitDeterministicModel(X, tFit, ...
            T0 = t0, Periods = opts.Periods, Breaks = opts.Breaks, ...
            ARCorrect = opts.ARCorrect);
        ss0 = sum(Xr1.^2, 2); ss1 = sum(XrB.^2, 2);
        d2 = T - (6 + 2*nP + K);
        F = max((ss0 - ss1) / K, 0) ./ max(ss1 / max(d2, 1), realmin);
        % p = 1 - Fcdf(F; K, d2) via the regularized incomplete beta
        pv = betainc(d2 ./ (d2 + K * F), d2/2, K/2);
        rowH = 6 + 2*nP + (1:K);
        out = struct('breaks', opts.Breaks, 't0', t0, ...
            'trend1C', reshape(cB(2, 1:Nc), n1, n1), ...
            'trend1S', reshape(cB(2, Nc+1:end), n1, n1), ...
            'sigmaTrend1C', reshape(csB(2, 1:Nc), n1, n1), ...
            'sigmaTrend1S', reshape(csB(2, Nc+1:end), n1, n1), ...
            'trendNoBreakC', reshape(c1(2, 1:Nc), n1, n1), ...
            'sigmaTrendNoBreakC', reshape(cs1(2, 1:Nc), n1, n1), ...
            'hingeC', zeros(n1, n1, K), 'hingeS', zeros(n1, n1, K), ...
            'sigmaHingeC', zeros(n1, n1, K), 'sigmaHingeS', zeros(n1, n1, K));
        for k = 1:K
            out.hingeC(:, :, k) = reshape(cB(rowH(k), 1:Nc), n1, n1);
            out.hingeS(:, :, k) = reshape(cB(rowH(k), Nc+1:end), n1, n1);
            out.sigmaHingeC(:, :, k) = reshape(csB(rowH(k), 1:Nc), n1, n1);
            out.sigmaHingeS(:, :, k) = reshape(csB(rowH(k), Nc+1:end), n1, n1);
        end
        out.FS = reshape(F(Nc+1:end), n1, n1);
        out.pValueS = reshape(pv(Nc+1:end), n1, n1);
        out.FC = reshape(F(1:Nc), n1, n1);
        out.pValueC = reshape(pv(1:Nc), n1, n1);
    end

    function out = fan(obj, rDegKm, rOrdKm)
        %FAN Han fan filter on every epoch (degree x order Gaussian).
        %   OUT = ts.fan(RDEGKM, RORDKM)  - see shLowLevel.shFanFilter.
        %
        %   Inputs
        %     rDegKm  (1,1) double  fan filter degree-direction radius [km]
        %     rOrdKm  (1,1) double  fan filter order-direction radius [km]
        %   Outputs
        %     out        (1 x 1) shSeries   fan-filtered per month
        %
        arguments
            obj
            rDegKm (1,1) double {mustBePositive}
            rOrdKm (1,1) double {mustBePositive}
        end
        out = obj;
        for k = 1:obj.nEpochs
            [out.Cs(:,:,k), out.Ss(:,:,k)] = shLowLevel.shFanFilter( ...
                obj.Cs(:,:,k), obj.Ss(:,:,k), rDegKm, rOrdKm, R = obj.R);
        end
        if ~isempty(out.sigmaCs)
            Wn = shLowLevel.shGaussianWeights(obj.nmax, rDegKm, RadiusKm = obj.R/1e3);
            Wm = shLowLevel.shGaussianWeights(obj.nmax, rOrdKm, RadiusKm = obj.R/1e3);
            Wmat = Wn(:) .* Wm(:)';
            for k = 1:obj.nEpochs
                out.sigmaCs(:,:,k) = obj.sigmaCs(:,:,k) .* Wmat;
                out.sigmaSs(:,:,k) = obj.sigmaSs(:,:,k) .* Wmat;
            end
        end
        out.history(end+1) = sprintf( ...
            "fan filtered (deg %g km, ord %g km)", rDegKm, rOrdKm);
    end

    function out = applyTN14(obj, tn, varargin)
        %APPLYTN14 Replace C20 (and flagged C30) per month from TN-14.
        %   OUT = ts.applyTN14("TN-14.txt") - series-level convenience
        %   around shCoefficients.applyTN14 (v2.4.1; the per-month epoch
        %   selects the TN entry). All options pass through.
        %
        %   Inputs
        %     tn  (1,1) struct | string  the TN-14 table as returned by
        %         shLowLevel.readTN14, or the name of a TN-14 file (read once
        %         per epoch)
        %   Outputs
        %     out        (1 x 1) shSeries   C20/C30 replaced epoch-matched
        %
        %   Options
        %     Tolerance (0.05) double  maximum |epoch difference| [yr] accepted
        %         when matching a table entry to this epoch
        %     ReplaceC30 ("auto") string  "auto" (replace when the table has a
        %         non-NaN C30 for that month) | "never" | "always"
        %
        arguments
            obj
            tn
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_applyTN14", string.empty, varargin);
        arr = shCoefficients.empty(0, 1);
        for k = 1:obj.nEpochs
            g = obj.at(k);
            arr(k, 1) = g.applyTN14(tn, Tolerance = opts.Tolerance, ...
                ReplaceC30 = opts.ReplaceC30);
        end
        out = shSeries(arr);
    end

    function out = addDegree1(obj, tn, varargin)
        %ADDDEGREE1 Insert TN-13 geocenter degree-1 per month.
        %   OUT = ts.addDegree1("TN-13.txt") - series-level convenience
        %   around shCoefficients.addDegree1 (v2.4.1).
        %
        %   Inputs
        %     tn  (1,1) struct | string  the TN-13 table as returned by
        %         shLowLevel.readTN13, or the name of a TN-13 file (read once
        %         per epoch)
        %   Outputs
        %     out        (1 x 1) shSeries   degree 1 completed epoch-matched
        %
        %   Options
        %     Tolerance (0.05) double  maximum |epoch difference| [yr] accepted
        %         when matching a table entry to this epoch
        %
        arguments
            obj
            tn
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_addDegree1", string.empty, varargin);
        arr = shCoefficients.empty(0, 1);
        for k = 1:obj.nEpochs
            g = obj.at(k);
            arr(k, 1) = g.addDegree1(tn, Tolerance = opts.Tolerance);
        end
        out = shSeries(arr);
    end

    function out = removeAlias(obj, varargin)
        %REMOVEALIAS Remove a tidal alias harmonic from every epoch.
        %   TS2 = ts.removeAlias() fits, per coefficient, a harmonic at
        %   the S2 tidal alias period (161 days) TOGETHER WITH bias,
        %   trend, annual and semi-annual, and subtracts only that
        %   harmonic. This is the correction GravIS applies to its
        %   Level-2B products (https://gravis.gfz.de/corrections):
        %   errors in the ocean-tide background model alias into the
        %   monthly fields at this period, and leaving them in puts a
        %   spurious ~161-day signal into every derived series.
        %
        %   Fitting the alias jointly with the deterministic terms
        %   matters: fitted alone it absorbs part of the trend and the
        %   annual cycle, and subtracting that would damage both.
        %
        %   PHASE OFFSET. Across the GRACE / GRACE-FO boundary the nodal
        %   planes are not aligned, so one harmonic cannot describe both
        %   missions. Landerer et al. (2020) prescribe a fixed 100 degree
        %   offset for the later mission; PhaseOffset/SplitEpoch apply
        %   it. The offset is FIXED, so the model gains no free
        %   parameters - it only gains the ability to fit both spans.
        %   Ignoring it mis-estimates the amplitude badly (validated in
        %   tests/oracles/validate_alias.py: 0.41 error on a unit-scale
        %   synthetic). On a series that lies entirely on one side of
        %   SplitEpoch the offset has no effect.
        %
        %   Inputs
        %     (none beyond the object)
        %
        %   Options
        %     Period (161/365.25)  alias period [years]. The default is
        %             the S2 alias; the K2 and K1 aliases (3.66 and 7.48
        %             years) are longer than most records and are better
        %             handled as climatology Periods
        %     PhaseOffset (100)  phase offset [degrees] applied to epochs
        %             at or after SplitEpoch
        %     SplitEpoch (2018.0)  mission boundary [decimal year]; the
        %             GRACE-FO record starts mid-2018
        %     T0 (NaN)  reference epoch of the fit (NaN: the mean epoch)
        %
        %   Outputs
        %     out        (1,1) shSeries  copy with the alias harmonic
        %                removed from every epoch; the operation is
        %                appended to the history
        %
        %   Example
        %     ts = ts.removeAlias();                   % S2, 100 deg offset
        %     ts = ts.removeAlias(SplitEpoch = 2018.4);
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs first (raised
        %         by the shared stack check)
        %     shSeries:removeAlias:noEpoch
        %         removeAlias needs a finite epoch on every entry
        %     shSeries:removeAlias:tooShort
        %         the series is too short, too sparse or rank deficient to separate
        %         the alias period from the seasonal terms
        %
        %   See also shSeries.climatology, shLowLevel.standardChain.
        %
        %   Developed by Matthias Weigelt with the help of Claude
        %   (Opus 5), 2026-08-11 (v3.4.0).
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_removeAlias", string.empty, varargin);
        obj.assertClean('removeAlias');
        t = obj.epochs(:);
        if any(~isfinite(t))
            error('shSeries:removeAlias:noEpoch', ...
                'removeAlias requires finite epochs for every entry.');
        end
        t0 = opts.T0;
        if ~isfinite(t0), t0 = mean(t); end
        w = 2 * pi;
        a = w * t / opts.Period + deg2rad(opts.PhaseOffset) * ...
            (t >= opts.SplitEpoch);
        A = [ones(numel(t), 1), t - t0, cos(w*t), sin(w*t), ...
             cos(2*w*t), sin(2*w*t), cos(a), sin(a)];
        % A short record does NOT show up as rank deficiency or bad
        % conditioning - a one-year span gives a full-rank design with a
        % condition number of 38, and a fit that means nothing. The real
        % requirements are degrees of freedom and enough alias cycles to
        % separate the harmonic from the seasonal terms.
        nPar = size(A, 2);
        span = max(t) - min(t);
        if numel(t) < 2 * nPar || span < 2 * opts.Period || rank(A) < nPar
            error('shSeries:removeAlias:tooShort', ...
                ['%d epochs spanning %.2f yr cannot support the ' ...
                 '%d-term fit (bias, trend, annual, semi-annual, ' ...
                 'alias). At least %d epochs and %.2f yr (two alias ' ...
                 'periods) are required, and in practice several years ' ...
                 'are needed before the estimate is stable.'], ...
                numel(t), span, nPar, 2 * nPar, 2 * opts.Period);
        end
        n1 = obj.nmax + 1;
        Y = [reshape(obj.Cs, [], obj.nEpochs); ...
             reshape(obj.Ss, [], obj.nEpochs)].';      % T x 2*n1^2
        coef = A \ Y;
        alias = A(:, 7:8) * coef(7:8, :);              % ONLY the harmonic
        Z = (Y - alias).';
        out = obj;
        out.Cs = reshape(Z(1:n1^2, :), n1, n1, obj.nEpochs);
        out.Ss = reshape(Z(n1^2+1:end, :), n1, n1, obj.nEpochs);
        out.history(end+1) = sprintf( ...
            "alias removed (%.1f d, %.0f deg offset from %.2f)", ...
            opts.Period * 365.25, opts.PhaseOffset, opts.SplitEpoch);
    end

    function [out, info] = removeGIA(obj, gia, varargin)
        %REMOVEGIA Subtract a glacial isostatic adjustment model.
        %   OUT = ts.removeGIA(GIA, T0=mean(epochs)) subtracts the linear
        %   GIA signal  giaRate * (t - T0)  from every epoch. GIA is an
        %   shCoefficients object holding RATE coefficients [1/yr] - read
        %   your model (ICE-6G_D, Caron et al., ...) from its gfc file
        %   with shCoefficients.read; models are ALWAYS user-supplied,
        %   never embedded. Trends computed after this are GIA-corrected.
        %   The GIA model is truncated to the series nmax; a model with
        %   smaller nmax is zero-padded with a note in history. A model
        %   (and a Sigma) with other GM or R than the series is first
        %   converted to the series' GM and R with toReference, exactly,
        %   and the history records it (the GravIS ICE-6G_D file carries
        %   R = 6378136.46).
        %
        %   [OUT, INFO] = ts.removeGIA(GIA, Sigma=SIG) also PROPAGATES the
        %   model's own uncertainty (v5.2.0). Until v5.1.1 the model was
        %   treated as exact, which understated the trend error wherever
        %   GIA dominates it - Laurentia, Fennoscandia, Antarctica. SIG is
        %   an shCoefficients holding the per-coefficient 1-sigma of the
        %   RATE [1/yr] (an ensemble spread, e.g. Caron et al. 2018); when
        %   Sigma is not given, GIA.sigmaC/sigmaS are used if it carries
        %   them, and nothing is propagated if it does not.
        %
        %   WHAT IS ADDED, AND WHAT IT IS NOT
        %     Per epoch the model contributes  sigmaRate * (t_k - T0)  in
        %     quadrature to the coefficient sigmas, so OUT.sigmaCs/sigmaSs
        %     are correct MARGINAL per-epoch sigmas and feed
        %     shLowLevel.mcPropagate (via ts.at(k)) and every consumer of
        %     the sigma stacks unchanged.
        %     They are NOT enough for a trend. One rate error applies to
        %     EVERY epoch, so the GIA component is perfectly CORRELATED in
        %     time, and a trend fitted from per-epoch sigmas that assumes
        %     independence understates it - by roughly sqrt(nEpochs). The
        %     GIA contribution to a RATE is simply sigmaRate itself, which
        %     is why INFO returns it: add INFO.rateSigmaC/rateSigmaS to a
        %     fitted trend's sigma rather than deriving it from OUT.
        %     A series that carried NO sigmas gets stacks holding the GIA
        %     term ALONE; history says so, so they are not mistaken for
        %     full formal errors.
        %
        %   Inputs
        %     gia  (1 x 1) shCoefficients  GIA rate field [1/yr], subtracted
        %          as rate times (t - T0); its own epoch is not used
        %
        %   Options
        %     T0 (NaN)      reference epoch of the linear model; the series
        %          mean epoch when not given
        %     Sigma ([])    shCoefficients of per-coefficient 1-sigma RATE
        %          uncertainties [1/yr]; defaults to gia's own sigmaC/sigmaS
        %
        %   Outputs
        %     out        (1 x 1) shSeries   GIA trend removed about T0 (the
        %                series mean epoch unless T0 is given)
        %     info       (1 x 1) struct   what was propagated, fields
        %                t0            (1,1) double  reference epoch used
        %                rateSigmaC    (n1 x n1) double  rate 1-sigma, cosine
        %                rateSigmaS    (n1 x n1) double  rate 1-sigma, sine
        %                propagated    (1,1) logical  false when no sigma
        %                              was available and none was added
        %                sigmaWasEmpty (1,1) logical  the series carried no
        %                              sigmas, so the stacks hold the GIA
        %                              term alone
        %                correlated    (1,1) logical  always true - the GIA
        %                              term is fully correlated across
        %                              epochs; see the note above
        %
        %   Error identifiers
        %     shSeries:removeGIA:badSigma
        %         Sigma is not square or does not match gia in size
        %     shSeries:removeGIA:noEpoch
        %         an epoch is NaN or Inf; the model is a rate times
        %         (t - T0), which needs every t
        %
        arguments
            obj
            gia (1,1) shCoefficients
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_removeGIA", "Sigma", varargin);
        data = dataArguments_shSeries_removeGIA(dataPairs{:});
        if ~all(isfinite(obj.epochs))
            error('shSeries:removeGIA:noEpoch', ...
                ['removeGIA requires a finite epoch for every entry - ' ...
                 'drop the epochs without one first.']);
        end
        % a model with other GM/R (GravIS ICE-6G_D: R = 6378136.46) is
        % converted to the series' constants first, as toReference does
        [gia, data.Sigma, giaNote] = giaToSeriesConstants(obj, gia, data.Sigma);
        t0 = opts.T0;
        if isnan(t0), t0 = mean(obj.epochs); end
        n1 = obj.nmax + 1;
        gC = zeros(n1); gS = zeros(n1);
        nc = min(n1, size(gia.C, 1));
        gC(1:nc, 1:nc) = gia.C(1:nc, 1:nc);
        gS(1:nc, 1:nc) = gia.S(1:nc, 1:nc);

        % rate sigmas: explicit Sigma wins, else the model's own
        [sC, sS] = giaRateSigma(data.Sigma, gia);

        out = obj;
        for k = 1:obj.nEpochs
            dt = obj.epochs(k) - t0;
            out.Cs(:, :, k) = obj.Cs(:, :, k) - gC * dt;
            out.Ss(:, :, k) = obj.Ss(:, :, k) - gS * dt;
        end
        for q = 1:numel(giaNote)
            out.history(end+1) = giaNote(q);
        end
        out.history(end+1) = sprintf( ...
            "GIA removed (model nmax=%d, T0=%.4f)", ...
            min(size(gia.C, 1) - 1, obj.nmax), t0);
        if nc < n1
            out.history(end+1) = sprintf( ...
                "GIA model zero-padded above degree %d", nc - 1);
        end

        emptyBefore = isempty(obj.sigmaCs);
        [out, rC, rS] = addGiaRateSigma(out, sC, sS, t0, emptyBefore);
        info = struct('t0', t0, 'rateSigmaC', rC, 'rateSigmaS', rS, ...
            'propagated', ~isempty(sC), ...
            'sigmaWasEmpty', emptyBefore && ~isempty(sC), ...
            'correlated', true);
    end

    function out = applyDDK(obj, W)
        %APPLYDDK Apply a DDK decorrelation filter to every epoch.
        %   OUT = ts.applyDDK(W) reads W once with shLowLevel.readDDK and
        %   filters every epoch with it. Degrees above the filter's nmax
        %   are set to zero in every epoch, as the reference filterSH does
        %   (shLowLevel.applyDDK); degrees below the filter's lowest degree
        %   (typically 2) pass through unchanged. Sigma stacks are dropped ([]) -
        %   the filter correlates coefficients.
        %
        %   Inputs
        %     W  string | char | (1,1) struct  anything shLowLevel.readDDK
        %        accepts without a folder: a W struct (a named filter as
        %        shLowLevel.readDDK("DDK3", DDKFolder = F) returns it), or
        %        the absolute path of a released binary Wbd file, a .mat
        %        file or an ASCII file in the documented exchange layout
        %   Outputs
        %     out        (1 x 1) shSeries   DDK-decorrelated per month
        %
        arguments
            obj
            W
        end
        W = shLowLevel.readDDK(W);
        out = obj;
        for k = 1:obj.nEpochs
            [out.Cs(:, :, k), out.Ss(:, :, k)] = ...
                shLowLevel.applyDDK(obj.Cs(:, :, k), obj.Ss(:, :, k), W);
        end
        out.sigmaCs = []; out.sigmaSs = [];
        out.history(end+1) = sprintf("DDK filter applied (%s)", W.name);
    end

    % --------------------------------------------------------- GAX restore
    function [rep, h] = compare(obj, others, varargin)
        %COMPARE Temporal comparison against other series (v2.6.0).
        %   REP = ts.compare(TS2) or ts.compare({TS2, TS3, ...})
        %   delegates to shLowLevel.compareSeries with OBJ as the reference.
        %   Every option goes to shLowLevel.compareSeries only when you pass
        %   it, so its default lives in that function's arguments block:
        %   "(lane default)" below means exactly that.
        %
        %   Inputs
        %     others  shSeries or cell of shSeries  series to compare; OBJ is the reference
        %   Outputs
        %     rep        (1,1) struct   as returned by
        %                shLowLevel.compareSeries, which documents every
        %                field
        %     h          (1 x 1) graphics handle   figure (Plot = true)
        %
        %   Options
        %     Names (lane default)  one name per series, OBJ first
        %     Tolerance (lane default)  epoch matching tolerance [yr]
        %     Removed in 11.0.0: MatchTolerance (use Tolerance).
        %     Basin (lane default)  basin vector of the comparison series
        %     Idx (lane default)  the shLowLevel.shIndex struct of Basin
        %     LatDeg, LonDeg (lane default)  synthesis grid without Basin
        %     Quantity (lane default)  synthesized quantity without Basin
        %     kn (lane default)  load Love numbers for the mass quantities
        %     Mask (lane default)  grid mask without Basin
        %     Plot (lane default)  true opens a new figure
        %
        %   See also shLowLevel.compareSolutions (rescales GM/R instead).
        arguments
            obj
            others
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_compare", ...
            ["Names", "Tolerance", "Basin", "Idx", "LatDeg", "LonDeg", "Quantity", "kn", "Mask", ...
             "Plot"], varargin);
        data = dataArguments_shSeries_compare(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        if ~iscell(others), others = {others}; end
        args = namedargs2cell(rmfield(opts, "meta"));
        [rep, h] = shLowLevel.compareSeries([{obj}, others], args{:});
    end

    function out = restore(obj, gax, varargin)
        %RESTORE Add a background (GAA/GAB/GAC/GAD) series, epoch-matched.
        %   OUT = ts.restore(GAXSERIES, Tolerance=0.05, AllowMissing=false)
        %   Each epoch of OBJ is matched to the nearest GAX epoch within
        %   Tolerance [yr]. Missing matches error (or, with
        %   AllowMissing=true, leave those epochs unchanged with a note).
        %
        %   A GAX series with other GM or R than the series (CSR's GAC/GAD
        %   carry 3.986004418e14 / 6378136.6 against the GSM's
        %   3.986004415e14 / 6378136.3) is first converted to the series'
        %   GM and R exactly as shCoefficients.toReference does
        %   (shLowLevel.rescaleGMR, epoch by epoch), and the history
        %   records the conversion. Equal constants are added unchanged.
        %   Inputs
        %     gax  (1 x 1) shSeries  GAX product to add back, epoch-matched;
        %          read a folder or file list with shSeries.read first
        %
        %   Outputs
        %     out        (1 x 1) shSeries   background model added back epoch-matched (e.g. GSM + GAD)
        %
        %   Error identifiers
        %     shSeries:restore:epochMismatch
        %         no GAX epoch lies within Tolerance of a series epoch and
        %         AllowMissing is false
        %     shSeries:restore:sizeMismatch
        %         nmax differs from the GAX field - truncate first
        %     shSeries:restore:tideMismatch
        %         the series and the GAX series state different tide
        %         systems; "unknown" on either side passes
        %
        arguments
            obj
            gax (1,1) shSeries
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_restore", string.empty, varargin);
        if obj.nmax ~= gax.nmax
            error('shSeries:restore:sizeMismatch', ...
                'nmax differs (%d vs %d) - truncate first.', obj.nmax, gax.nmax);
        end
        rescale = gax.GM ~= obj.GM || gax.R ~= obj.R;   % toReference's rule
        [~, clash] = mergeTideSystem(obj.tideSystem, gax.tideSystem);
        if clash
            error('shSeries:restore:tideMismatch', '%s', tideMismatchText( ...
                obj.tideSystem, gax.tideSystem, 'the GAX series'));
        end
        out = obj;
        nMissing = 0;
        for k = 1:obj.nEpochs
            [d, j] = min(abs(gax.epochs - obj.epochs(k)));
            if isfinite(d) && d <= opts.Tolerance
                gC = gax.Cs(:,:,j); gS = gax.Ss(:,:,j);
                if rescale
                    [gC, gS] = shLowLevel.rescaleGMR(gC, gS, gax.GM, gax.R, ...
                        obj.GM, obj.R);
                end
                out.Cs(:,:,k) = obj.Cs(:,:,k) + gC;
                out.Ss(:,:,k) = obj.Ss(:,:,k) + gS;
            elseif opts.AllowMissing
                nMissing = nMissing + 1;
            else
                error('shSeries:restore:epochMismatch', ...
                    'No %s epoch within %.3f yr of %.4f (epoch %d).', ...
                    gax.productType, opts.Tolerance, obj.epochs(k), k);
            end
        end
        out.productType = obj.productType + "+" + gax.productType;
        if rescale
            out.history(end+1) = sprintf(['%s rescaled from GM=%.10e, ' ...
                'R=%.4f to GM=%.10e, R=%.4f'], gax.productType, gax.GM, ...
                gax.R, obj.GM, obj.R);
        end
        out.history(end+1) = sprintf("restored %s (%d/%d epochs matched)", ...
            gax.productType, obj.nEpochs - nMissing, obj.nEpochs);
    end

    % ----------------------------------------------------------- arithmetic
    function out = minus(a, b)
        %MINUS Subtract a field (shCoefficients) or an epoch-matched series.
        %
        %   Inputs
        %     b  (1,1) shSeries or shCoefficients  subtrahend (epoch-wise for series)
        %   Outputs
        %     out        (1 x 1) shSeries   per-month difference (series or single field).
        %                Series minus series: an operand without sigmas
        %                is taken as exact, so the sigmas are the RSS of
        %                both operands' sigmas when both carry them, the
        %                one side's when only one does, and [] when
        %                neither does. Minus a field keeps the series'
        %                sigmas (a field's own sigmas are not combined)
        %
        %   Error identifiers
        %     shSeries:minus:badInput
        %         the right operand is neither an shCoefficients nor an shSeries
        %     shSeries:minus:constantsMismatch
        %         the operands differ in GM or R (the rule of
        %         shCoefficients' arithmetic) - convert a field first with
        %         toReference(GM = ts.GM, R = ts.R)
        %     shSeries:minus:epochMismatch
        %         series minus series needs matching epoch sets: the same
        %         number of epochs, each within 0.05 yr of its partner (a
        %         fixed value, not an option)
        %     shSeries:minus:sizeMismatch
        %         the operands differ in nmax
        %     shSeries:minus:tideMismatch
        %         both operands state a tide system and they differ (IERS
        %         2010 eq. 6.13: their C20 differ by the permanent tide).
        %         "unknown" or "" on either side passes; the result keeps
        %         the series' tideSystem
        %
        if isa(b, 'shCoefficients')
            if a.nmax ~= b.nmax
                error('shSeries:minus:sizeMismatch', ...
                    'nmax differs (%d vs %d).', a.nmax, b.nmax);
            end
            [~, clash] = mergeTideSystem(a.tideSystem, b.tideSystem);
            if clash
                error('shSeries:minus:tideMismatch', '%s', tideMismatchText( ...
                    a.tideSystem, b.tideSystem, 'the field'));
            end
            if constantsDiffer(a.GM, a.R, b.GM, b.R)
                error('shSeries:minus:constantsMismatch', '%s', ...
                    constantsMismatchText(a, b.GM, b.R, 'the field', ...
                    'g.toReference(GM = ts.GM, R = ts.R)'));
            end
            out = a;
            out.Cs = a.Cs - b.C;
            out.Ss = a.Ss - b.S;
            out.history(end+1) = "subtracted field: " + b.name;
        elseif isa(b, 'shSeries')
            if a.nmax ~= b.nmax
                error('shSeries:minus:sizeMismatch', ...
                    'nmax differs (%d vs %d).', a.nmax, b.nmax);
            end
            if a.nEpochs ~= b.nEpochs || any(abs(a.epochs - b.epochs) > 0.05)
                error('shSeries:minus:epochMismatch', ...
                    ['Series minus requires matching epoch sets: the same ' ...
                     'number of epochs, each within 0.05 yr of its partner ' ...
                     '(fixed).']);
            end
            [~, clash] = mergeTideSystem(a.tideSystem, b.tideSystem);
            if clash
                error('shSeries:minus:tideMismatch', '%s', tideMismatchText( ...
                    a.tideSystem, b.tideSystem, 'the other series'));
            end
            if constantsDiffer(a.GM, a.R, b.GM, b.R)
                error('shSeries:minus:constantsMismatch', '%s', ...
                    constantsMismatchText(a, b.GM, b.R, 'the other series', ...
                    'toReference epoch by epoch'));
            end
            out = a;
            out.Cs = a.Cs - b.Cs; out.Ss = a.Ss - b.Ss;
            % independent errors of a difference add in quadrature, as in
            % shCoefficients.minus; an operand without sigmas is exact,
            % so the other's carry through unchanged
            out.sigmaCs = differenceSigma(a.sigmaCs, b.sigmaCs);
            out.sigmaSs = differenceSigma(a.sigmaSs, b.sigmaSs);
            out.history(end+1) = "subtracted series (" + b.productType + ")";
        else
            error('shSeries:minus:badInput', 'Unsupported operand for minus.');
        end
    end

    % ------------------------------------------------------- classic chain
    function out = destripe(obj, varargin)
        %DESTRIPE Swenson & Wahr / P3M6, applied per epoch.
        %   Outputs
        %     out        (1 x 1) shSeries   destriped per month
        %
        %   Options
        %     MinOrder (6)  lowest order to destripe; coefficients at
        %         m < minOrder pass through unchanged (below it the signal
        %         is real, not stripes)
        %     PolyOrder (3)  order of the polynomial fitted and removed
        %         per order/parity sequence
        %     WindowLength ([])  [] fits ONE polynomial over the whole
        %         sequence; a number L uses a centered moving window of
        %         2*floor(L/2)+1 degrees instead (so 6 and 7 both span 7),
        %         widened near the ends to at least PolyOrder+1 points; L is
        %         not validated (WindowLength=6 with PolyOrder=3 is the
        %         common "P3M6" variant)
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs first (raised
        %         by the shared stack check)
        %
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_destripe", string.empty, varargin);
        obj.assertClean('destripe');
        out = obj;
        for k = 1:obj.nEpochs
            [out.Cs(:,:,k), out.Ss(:,:,k)] = shLowLevel.shDestripe( ...
                obj.Cs(:,:,k), obj.Ss(:,:,k), 'MinOrder', opts.MinOrder, ...
                'PolyOrder', opts.PolyOrder, 'WindowLength', opts.WindowLength);
        end
        out.history(end+1) = sprintf("destriped all epochs (MinOrder=%d, PolyOrder=%d)", ...
            opts.MinOrder, opts.PolyOrder);
    end

    function out = gaussian(obj, radiusKm)
        %GAUSSIAN Jekeli smoothing per epoch (vectorized over the stack).
        %   The sphere radius of the weights is the series' R (in km).
        %
        %   Inputs
        %     radiusKm  (1,1) double  Gaussian filter half-response radius [km]
        %   Outputs
        %     out        (1 x 1) shSeries   Gaussian-smoothed per month
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs first (raised
        %         by the shared stack check)
        %
        arguments
            obj
            radiusKm (1,1) double {mustBePositive}
        end
        obj.assertClean('gaussian');
        Wn = shLowLevel.shGaussianWeights(obj.nmax, radiusKm, RadiusKm = obj.R / 1e3);
        out = obj;
        out.Cs = obj.Cs .* Wn(:);
        out.Ss = obj.Ss .* Wn(:);
        if ~isempty(obj.sigmaCs)
            out.sigmaCs = obj.sigmaCs .* Wn(:);
            out.sigmaSs = obj.sigmaSs .* Wn(:);
        end
        out.history(end+1) = sprintf("Gaussian smoothed all epochs (%g km)", radiusKm);
    end

    function out = truncate(obj, nmaxNew)
        %TRUNCATE Reduce the maximum degree of the whole series.
        %
        %   Inputs
        %     nmaxNew  (1,1) double  new maximum degree (must not exceed the current nmax)
        %   Outputs
        %     out        (1 x 1) shSeries   truncated per month
        %
        %   Error identifiers
        %     shSeries:truncate:badTruncation
        %         the requested nmax exceeds the series' own
        %
        arguments
            obj
            nmaxNew (1,1) double {mustBeInteger, mustBeNonnegative}
        end
        if nmaxNew > obj.nmax
            error('shSeries:truncate:badTruncation', ...
                'Requested nmax %d exceeds available %d.', nmaxNew, obj.nmax);
        end
        out = obj; k = nmaxNew + 1;
        out.Cs = obj.Cs(1:k, 1:k, :); out.Ss = obj.Ss(1:k, 1:k, :);
        if ~isempty(obj.sigmaCs)
            out.sigmaCs = obj.sigmaCs(1:k,1:k,:);
            out.sigmaSs = obj.sigmaSs(1:k,1:k,:);
        end
        out.history(end+1) = sprintf("truncated to nmax=%d", nmaxNew);
    end

    % --------------------------------------------------- gap handling (v2.1)
    function out = dropNaN(obj)
        %DROPNAN Remove epochs containing any non-finite coefficient.
        %   OUT = ts.dropNaN() drops every epoch whose C or S stack has a
        %   NaN/Inf anywhere - typically placeholder months across the
        %   GRACE / GRACE-FO gap (2017.5-2018.5) or corrupt reads. The
        %   remaining series is irregularly sampled, which climatology and
        %   the tvANS filter handle natively (least-squares fit on the
        %   actual epochs; per-month VCE).
        %
        %   Outputs
        %     out        (1 x 1) shSeries   gap months removed; all epochs kept
        %                when none is bad (the history still records the call)
        %
        bad = false(1, obj.nEpochs);
        for k = 1:obj.nEpochs
            bad(k) = any(~isfinite(obj.Cs(:,:,k)), 'all') ...
                  || any(~isfinite(obj.Ss(:,:,k)), 'all');
        end
        out = obj.select(~bad);
        out.history(end) = sprintf("dropNaN removed %d of %d epochs", ...
            nnz(bad), obj.nEpochs);
    end

    function out = select(obj, varargin)
        %SELECT Subset the series by index, mask, or time range.
        %   OUT = ts.select(WHICH) with WHICH one of
        %     logical (1,T)   keep masked epochs
        %     indices         keep listed epochs (in the given order)
        %     [tMin tMax]     keep epochs with tMin <= t <= tMax
        %
        %   The two-element form is ambiguous by construction: [2004 2010]
        %   is a time range for a monthly series and a valid pair of
        %   INDICES for a daily one (T > 2010 samples is under six years).
        %   It is resolved as indices whenever both values are integers in
        %   1..T, and a warning (shSeries:select:ambiguousRange) fires when they
        %   would also have been a plausible window. Say what you mean:
        %
        %   OUT = ts.select(Range = [tMin tMax]) is always a time window,
        %   in decimal years or as a 1 x 2 datetime, never an index pair.
        %
        %   Inputs
        %     which  logical | double  mask, index list, or [tMin tMax];
        %            omit it when passing Range
        %
        %   Options
        %     Range ([])  (1 x 2) double decimal years, or a 1 x 2
        %         datetime; mutually exclusive with WHICH
        %
        %   Outputs
        %     out        (1 x 1) shSeries   the selected epochs, in the
        %         order given; the operation is appended to the history
        %         (immutable value-class pattern)
        %
        %   Example
        %     tsFO = ts.select(ts.epochs > 2018.5);
        %     tsB  = ts.select(Range = [2004 2010]);
        %
        %   Error identifiers
        %     shSeries:select:ambiguousRange
        %         warning - a two-element WHICH was read as INDICES although both
        %         values also fall inside the epoch span; pass Range= to mean years
        %     shSeries:select:badInput
        %         WHICH and Range= were both given, a logical mask has the wrong
        %         length, indices are not integers in 1..nEpochs, or neither was given
        %     shSeries:range:badRange
        %         Range= is not [t1 t2] with t2 > t1 (decimal years or datetime)
        %
        %   See also mean, dropNaN
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, ~, leading] = shLowLevel.internal.optionsEntry( ...
            "shSeries_select", string.empty, varargin, 1);
        which = leadingArguments_shSeries_select(leading{:});
        T = obj.nEpochs;
        if ~isempty(opts.Range)
            assert(isempty(which), 'shSeries:select:badInput', ...
                'Pass either WHICH or Range=, not both.');
            rg = rangeToYears(opts.Range);
            keep = find(obj.epochs(:)' >= rg(1) & obj.epochs(:)' <= rg(2));
        elseif islogical(which)
            assert(numel(which) == T, 'shSeries:select:badInput', ...
                'Logical mask must have %d elements.', T);
            keep = find(which(:)');
        elseif numel(which) == 2 && ~all(which == round(which) & which >= 1 & which <= T)
            keep = find(obj.epochs(:)' >= which(1) & obj.epochs(:)' <= which(2));
        else
            assert(~isempty(which), 'shSeries:select:badInput', ...
                'Give WHICH (mask, indices or [tMin tMax]) or Range=.');
            assert(all(which == round(which)) && all(which >= 1) && all(which <= T), ...
                'shSeries:select:badInput', 'Indices must be integers in 1..%d.', T);
            keep = which(:)';
            if numel(which) == 2 && all(isfinite(obj.epochs)) && ...
                    all(which >= min(obj.epochs)) && all(which <= max(obj.epochs))
                warning('shSeries:select:ambiguousRange', ...
                    ['select([%g %g]) was read as INDICES, but both values ' ...
                     'also fall inside the epoch span - use Range= for a ' ...
                     'time window.'], which(1), which(2));
            end
        end
        out = obj;
        out.Cs = obj.Cs(:,:,keep);
        out.Ss = obj.Ss(:,:,keep);
        if ~isempty(obj.sigmaCs), out.sigmaCs = obj.sigmaCs(:,:,keep); end
        if ~isempty(obj.sigmaSs), out.sigmaSs = obj.sigmaSs(:,:,keep); end
        out.epochs = obj.epochs(keep);
        if ~isempty(obj.names) && numel(obj.names) == T
            out.names = obj.names(keep);
        end
        out.history(end+1) = sprintf("select kept %d of %d epochs", ...
            numel(keep), T);
    end

    % ---------------------------------------------------------- tvANS chain
    function [out, op, info] = filter(obj, method, varargin)
        %FILTER Optimal time-variable filtering of the series.
        %   [TSF, OP, INFO] = ts.filter("tvANS", Constraints=..., NoiseCov=...,
        %   SignalMode="isotropic"|"inhomogeneous", NIterSignal=3,
        %   Robust=false, Nmin=2)
        %   runs the tvANS chain (see shLowLevel.tvANSFilter): deterministic-model
        %   separation, empirical or supplied noise covariance, monthly VCE
        %   scaling, data-driven signal covariance, per-month anisotropic
        %   Wiener filter, optional hard constraints. OP is the stored
        %   linear operator - required for basinAverage(...,
        %   Deconvolve=true) and shLowLevel.resolutionMap.
        %   v2.1: Blocks="auto"|"on"|"off" engages the block-diagonal
        %   fast path (isotropic + empirical N + no constraints; identical
        %   results, tractable to Lmax ~ 120). The filtered series carries
        %   per-coefficient posterior 1-sigma stacks in OUT.sigmaCs/Ss
        %   (from info.sigmaXfres; degrees below Nmin are NaN).
        %   v3.1.1: the three noise-covariance tuning options of
        %   shLowLevel.tvANSFilter are forwarded, so the class method is the
        %   full single point of access: Shrinkage=empirical noise-
        %   covariance shrinkage, VCEMinDegree=first degree entering
        %   the variance-component estimation, VCEBands=order-band
        %   edges for per-band monthly VCE factors (block path only).
        %   [] means "leave the shLowLevel.tvANSFilter default in place"
        %   (0.1, round(2/3*Lmax) and no banding respectively) - the
        %   defaults are NOT duplicated here, they have exactly one home.
        %
        %   Inputs
        %     method  (1,1) string  filter chain to run; currently "tvANS"
        %             (the simple filters are their own methods:
        %             gaussian / fan / destripe / applyDDK)
        %   Options
        %     Constraints ([])   (P x q) double  hard linear constraint
        %         kernels, one column per constraint; [] none
        %     NoiseCov ([])      (P x P) double  full noise covariance (e.g.
        %         a released one); [] uses the empirical per-order/parity
        %         covariance
        %     SignalMode ("isotropic")  "isotropic" | "inhomogeneous" signal
        %         covariance model (see shLowLevel.buildSignalCov)
        %     NIterSignal (3)    (1 x 1) signal-covariance re-estimation
        %         iterations
        %     Robust (false)     (1 x 1) logical, Huber re-weighting of
        %         epoch residuals
        %     Nmin (2)      (1 x 1) lowest degree entering the filter
        %     Blocks ("auto")    ("auto" | "on" | "off") order-block usage in
        %         the normal matrix
        %     Shrinkage ([])     (1 x 1) shrinkage of the empirical NOISE
        %         covariance; [] keeps the tvANSFilter default, 0.1
        %     VCEMinDegree ([])  (1 x 1) first degree entering the VCE;
        %         [] keeps the tvANSFilter default, round(2/3*Lmax)
        %     VCEBands ([])      (1 x B) order-band edges for per-band
        %         monthly VCE factors (block path only); [] no banding
        %
        %   Outputs
        %     out        (1 x 1) shSeries   tvANS-filtered series with sigmaCs/Ss posterior stacks (exact incl. constraints, v2.5)
        %     op         (1,1) struct   the stored linear operator, as
        %                returned by shLowLevel.tvANSFilter, for
        %                shLowLevel.basinDeconvolve and
        %                shLowLevel.resolutionMap
        %     info       (1,1) struct   the noise, signal and VCE
        %                diagnostics, as returned by
        %                shLowLevel.tvANSFilter
        %
        %   Error identifiers
        %     shSeries:stack:nanInSeries
        %         the stacks carry NaN or Inf - fill or drop the gap epochs first (raised
        %         by the shared stack check)
        %     shSeries:filter:noEpoch
        %         filter needs a finite epoch on every entry
        %
        arguments
            obj
            method (1,1) string {mustBeMember(method, "tvANS")} %#ok<INUSA>
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_filter", ["NoiseCov" "Constraints"], varargin);
        data = dataArguments_shSeries_filter(dataPairs{:});
        obj.assertClean('filter');
        if any(~isfinite(obj.epochs))
            error('shSeries:filter:noEpoch', ...
                'filter requires finite epochs for every entry.');
        end
        idx = shLowLevel.shIndex(obj.nmax, Nmin = opts.Nmin);
        X = zeros(idx.P, obj.nEpochs);
        for k = 1:obj.nEpochs
            X(:,k) = shLowLevel.vecFromCS(obj.Cs(:,:,k), obj.Ss(:,:,k), idx);
        end
        % forward the tuning options only when the caller set them, so the
        % single home of their defaults stays shLowLevel.tvANSFilter.
        % NOTE: everything goes through ONE 'Name', value cell - MATLAB
        % forbids following name=value syntax with a cell expansion.
        fwd = {'NoiseCov', data.NoiseCov, ...
               'Constraints', data.Constraints, ...
               'SignalMode', char(opts.SignalMode), ...
               'NIterSignal', opts.NIterSignal, ...
               'Robust', opts.Robust, ...
               'Blocks', char(opts.Blocks)};
        if ~isempty(opts.Shrinkage)
            fwd = [fwd, {'Shrinkage', opts.Shrinkage}];
        end
        if ~isempty(opts.VCEMinDegree)
            fwd = [fwd, {'VCEMinDegree', opts.VCEMinDegree}];
        end
        if ~isempty(opts.VCEBands)
            fwd = [fwd, {'VCEBands', opts.VCEBands}];
        end
        [Xf, op, info] = shLowLevel.tvANSFilter(X, obj.epochs, idx, fwd{:});
        out = obj;
        out.sigmaCs = nan(size(obj.Cs));
        out.sigmaSs = nan(size(obj.Ss));
        for k = 1:obj.nEpochs
            [cf, sf] = shLowLevel.csFromVec(Xf(:,k), idx);
            [sc, ss] = shLowLevel.csFromVec(info.sigmaXfres(:,k), idx);
            % degrees below Nmin pass through unfiltered
            out.Cs(:,:,k) = obj.Cs(:,:,k);
            out.Ss(:,:,k) = obj.Ss(:,:,k);
            nz = idx.minDegree + 1;
            out.Cs(nz:end, :, k) = cf(nz:end, :);
            out.Ss(nz:end, :, k) = sf(nz:end, :);
            out.sigmaCs(nz:end, :, k) = sc(nz:end, :);
            out.sigmaSs(nz:end, :, k) = ss(nz:end, :);
        end
        out.history(end+1) = sprintf(...
            "tvANS filtered (SignalMode=%s, constraints=%d)", ...
            opts.SignalMode, size(data.Constraints, 2));
    end

    function [avg, info] = basinAverage(obj, B, varargin)
        %BASINAVERAGE Basin averages, naive or exactly deconvolved.
        %   AVG = ts.basinAverage(B) - naive averages B'*x ./ diag(B'*B),
        %   K x T, with B (P x K) basin kernels in shLowLevel.shIndex ordering
        %   (build from a grid mask via shLowLevel.synthesisMatrix:
        %   b = Y' * (w .* mask)).
        %   [AVG, INFO] = ts.basinAverage(B, Deconvolve=true, Op=op) removes
        %   filter attenuation and inter-basin leakage exactly using the
        %   stored operator from ts.filter (see shLowLevel.basinDeconvolve).
        %   INFO.sigma (K x T) is the 1-sigma noise uncertainty of AVG
        %   propagated through the deconvolution (v2.1).
        %   On the deconvolution path the averages come from the filtered
        %   data stored in OP, not from this object's coefficients: call it
        %   on the series ts.filter returned together with OP. Another
        %   series with the same OP gets the basins of the filtered one.
        %
        %   Inputs
        %     B   (P x K) double  basin kernels, one column per basin, in
        %         shLowLevel.shIndex(ts.nmax) ordering
        %
        %   Outputs
        %     avg        (K x T) double   basin averages (deconvolved when Deconvolve=true)
        %     info       (1,1) struct   on the deconvolution path, as
        %                returned by shLowLevel.basinDeconvolve (sigma,
        %                c, attn, condA, avgNaive); otherwise struct(),
        %                a 1 x 1 struct with no fields
        %
        %   Options
        %     Deconvolve (false)  apply shLowLevel.basinDeconvolve to the
        %         basin series (undo kernel attenuation and leakage)
        %     Op (struct())  the filter operator from ts.filter("tvANS",
        %         ...), required by Deconvolve = true
        %     Ridge (0)  RELATIVE Tikhonov parameter: lam = Ridge*norm(A,2)
        %         is added as lam^2 to the deconvolution normal matrix (see
        %         shLowLevel.basinDeconvolve); raise it when the kernel
        %         matrix is ill-conditioned (info.condA reports the
        %         condition number)
        %
        %   Error identifiers
        %     shSeries:basinAverage:badBasis
        %         B is not P x K in shLowLevel.shIndex ordering for this nmax
        %     shSeries:basinAverage:missingOp
        %         Deconvolve=true without Op= from ts.filter("tvANS", ...)
        arguments
            obj
            B double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_basinAverage", "Op", varargin);
        data = dataArguments_shSeries_basinAverage(dataPairs{:});
        if opts.Deconvolve
            if isempty(fieldnames(data.Op))
                error('shSeries:basinAverage:missingOp', ...
                    'Deconvolve=true requires Op=op from ts.filter("tvANS", ...).');
            end
            [avg, info] = shLowLevel.basinDeconvolve(B, data.Op, Ridge = opts.Ridge);
        else
            idx = shLowLevel.shIndex(obj.nmax);
            if size(B,1) ~= idx.P
                error('shSeries:basinAverage:badBasis', ...
                    'B must be P x K in shLowLevel.shIndex(Nmax=%d) ordering (P=%d).', ...
                    obj.nmax, idx.P);
            end
            X = zeros(idx.P, obj.nEpochs);
            for k = 1:obj.nEpochs
                X(:,k) = shLowLevel.vecFromCS(obj.Cs(:,:,k), obj.Ss(:,:,k), idx);
            end
            avg = (B' * X) ./ diag(B' * B);
            info = struct();
        end
    end

    function b = toGrid(obj, latDeg, lonDeg, varargin)
        %TOGRID Synthesize every epoch into one stack, with its metadata.
        %   B = ts.toGrid(LAT, LON, Quantity=..., kn=...,
        %       LatType=...) is shCoefficients.toGrid over a
        %   whole series: B.Z is (nlat x nlon x nEpochs) and B.Epoch
        %   carries the decimal years, so an animation can label its own
        %   frames from the data rather than from a filename.
        %
        %   ZMIN/ZMAX ARE TAKEN OVER THE WHOLE STACK, not per frame. That
        %   is the point of building the stack here: an animation drawn
        %   with a per-frame colour scale shows the scale changing and
        %   the signal not, which is the one way to make 240 honest maps
        %   into a misleading film.
        %
        %   The Legendre recursion is cached across epochs (the grid does
        %   not change), so the cost is one recursion plus nEpochs
        %   coefficient sums, not nEpochs recursions.
        %
        %   LATTYPE DEFAULTS TO "geodetic" HERE, as in shCoefficients.toGrid
        %   and unlike g.synthesis, ts.gradient and the leakage methods,
        %   which take geocentric latitudes: coastlines are geodetic, so a
        %   map wants geodetic. The convention travels in B.LatType.
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg], GEODETIC unless
        %             LatType = "geocentric"
        %     lonDeg  (1,:) double  longitudes [deg]
        %   Outputs
        %     b          (1,1) struct   as built by
        %                shLowLevel.gridHandover, the same bundle
        %                shCoefficients.toGrid returns, with Z
        %                (nlat x nlon x nEpochs) double, Epoch and C00
        %                (nEpochs x 1) double, and FieldKind "mixed" when
        %                the epochs disagree
        %
        %   Options
        %     Quantity ("ewh")  any kernelFactors quantity
        %     kn ([])  load Love numbers k'_n (mass quantities; never hardcoded)
        %     hn ([])  load Love numbers h'_n (deformation_up only)
        %     Nmin (0)  degrees below nmin are zeroed
        %     Nmax (NaN)  truncation degree; NaN uses the series nmax
        %     Height (0)  evaluation height [m] above the evaluation surface
        %     Surface ("sphere")  "sphere" | "ellipsoid", as g.synthesis
        %     SemiMajorAxis (6378137)  ellipsoid semi-major axis [m], WGS84
        %     RhoEarth (5517)  mean Earth density [kg/m^3]
        %     RhoWater (1000)  water density [kg/m^3]
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %     LatType ("geodetic")  "geodetic" | "geocentric"
        %     Flattening (1/298.257223563)  ellipsoid flattening (WGS84),
        %         for LatType and for Surface = "ellipsoid"
        %     MaxMemGB (4)  budget for the STACK itself; exceeding it is an
        %         error naming the size, not a silent swap-thrash
        %
        %   Example
        %     b = ts.toGrid(-89.5:89.5, 0.5:359.5, Quantity = "ewh", kn = kn);
        %     size(b.Z)        % [180 360 nEpochs]
        %
        %   Error identifiers
        %     shSeries:toGrid:empty
        %         the series has no epochs
        %     shSeries:toGrid:tooLarge
        %         the grid stack would exceed MaxMemGB; raise it or grid fewer
        %         epochs
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_toGrid", ["kn" "hn"], varargin);
        data = dataArguments_shSeries_toGrid(dataPairs{:});
        T = obj.nEpochs;
        assert(T > 0, 'shSeries:toGrid:empty', 'The series has no epochs.');
        nlat = numel(latDeg); nlon = numel(lonDeg);
        needGB = nlat * nlon * T * 8 / 2^30;
        assert(needGB <= opts.MaxMemGB, 'shSeries:toGrid:tooLarge', ...
            ['The stack would be %d x %d x %d = %.2f GB, over MaxMemGB ' ...
             '(%.2f). Coarsen the grid, select fewer epochs, or raise ' ...
             'the budget deliberately.'], nlat, nlon, T, needGB, opts.MaxMemGB);
        nmaxEff = opts.Nmax;
        if isnan(nmaxEff), nmaxEff = obj.nmax; end
        Z = zeros(nlat, nlon, T);
        c00 = zeros(T, 1);
        lat = []; lon = [];
        for k = 1:T
            g = obj.at(k);
            [Zk, lat, lon] = g.synthesis(latDeg, lonDeg, ...
                Quantity = opts.Quantity, kn = data.kn, hn = data.hn, ...
                Nmin = opts.Nmin, Nmax = nmaxEff, Height = opts.Height, ...
                RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater, ...
                LatType = opts.LatType, Flattening = opts.Flattening, ...
                Surface = opts.Surface, SemiMajorAxis = opts.SemiMajorAxis);
            Z(:, :, k) = Zk;
            c00(k) = obj.Cs(1, 1, k);
        end
        [~, ~, units] = shLowLevel.kernelFactors(char(opts.Quantity), ...
            nmaxEff, obj.GM, obj.R, kn = data.kn, hn = data.hn, ...
            RhoEarth = opts.RhoEarth, RhoWater = opts.RhoWater);
        nm = "";
        if ~isempty(obj.names), nm = obj.names(1); end
        meta = struct('units', units, 'latType', opts.LatType, ...
            'quantity', opts.Quantity, 'productType', obj.productType, ...
            'name', nm, 'epoch', obj.epochs, 'c00', c00, ...
            'history', obj.history, 'nmax', nmaxEff, 'nmin', opts.Nmin);
        b = shLowLevel.gridHandover(Z, lat, lon, meta);
    end

    % ------------------------------------------- lanes behind the class (WP7)
    % Each method below reaches one lane and adds no numerics of its own;
    % testContract pins every one of them bitwise against the lane it
    % calls. A lane's options are declared WITHOUT defaults and forwarded
    % only when the caller gives them, so a default lives in one place.
    function [out, info] = kalman(obj, varargin)
        %KALMAN Kalman-smoothed series (Kurtenbach/Kvas), solution mode.
        %   [TSK, INFO] = ts.kalman(ModelSeries = TSM) runs
        %   shLowLevel.kalmanChain with TS as the observations: the VAR
        %   process model is estimated from TSM, every epoch of TS is one
        %   observation weighted by its formal sigmas (or NoiseCov), and a
        %   forward Kalman filter plus an RTS smoother return the smoothed
        %   series. shLowLevel.kalmanChain documents the chain, its
        %   references and its memory cost.
        %
        %   Every option goes to shLowLevel.kalmanChain only when you pass
        %   it, so its default lives in that function's arguments block and
        %   nowhere else: "(lane default)" below means exactly that. The
        %   normal-equation mode, which reads a SINEX folder instead of a
        %   series, has no series to be a method of and stays on
        %   shLowLevel.kalmanChain.
        %
        %   Outputs
        %     out  (1 x 1) shSeries  smoothed series on the epoch grid, with
        %          formal 1-sigma stacks
        %     info (1,1) struct  as returned by shLowLevel.kalmanChain (its
        %          REP), which documents every field
        %
        %   Options
        %     ModelSeries (required)  (1 x 1) shSeries  process realization
        %         at this series' nmax, e.g. GAX/AOD1B or a hydrology model
        %     Order (lane default)  VAR order p
        %     Structure (lane default)  coupling structure of the VAR model
        %     Shrink (lane default)  diagonal loading of the VAR estimate
        %     CondFun (lane default)  covariance conditioning
        %     Epochs (lane default)  target epoch grid [decimal years]
        %     Tolerance (lane default)  epoch matching tolerance [yr]
        %     NoiseCov (lane default)  covariance (variances) of the
        %         observation noise
        %     Climatology (lane default)  reduce the series by its own
        %         climatology around the filter, and restore it after
        %     FitClimatology (lane default)  "observations" | "filtered":
        %         fit that climatology to the series or to a first filter
        %         pass, so that its noise is not restored unfiltered
        %     Smoother (lane default)  run the RTS pass
        %     QC (lane default)  innovation-based quality control
        %     QCAlpha (lane default)  false-alarm level of that test
        %     StoreCov (lane default)  where the smoother's covariances live
        %     SecondSeries  (1 x 1) shSeries  a second, noisier series of
        %         the same field (an HLSST + SLR combination, Swarm) as a
        %         second observation group, calibrated on the overlap;
        %         not given, nothing changes
        %     SecondSigma (lane default)  sigmas of the second series' noise:
        %         "overlap" (calibrated) | one per degree
        %     Removed in 11.0.0: SecondNoise (use SecondSigma).
        %     SecondScale (lane default)  calibrate the per-degree scale
        %     SecondTolerance (lane default)  epoch matching of the second
        %         series [yr]
        %     MinOverlap (lane default)  fewest matched months
        %
        %   Example
        %     [tsk, info] = ts.kalman(ModelSeries = tsm, Order = 1);
        %     % bridge the 2017-18 gap with an HLSST series
        %     [tsb, info] = ts.kalman(ModelSeries = tsm, SecondSeries = hl);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_kalman", ...
            ["ModelSeries", "Order", "Structure", "Shrink", "CondFun", "Epochs", "Tolerance", ...
             "NoiseCov", "Climatology", "FitClimatology", "Smoother", "QC", "QCAlpha", ...
             "StoreCov", "SecondSeries", "SecondSigma", "SecondScale", "SecondTolerance", ...
             "MinOverlap"], varargin);
        data = dataArguments_shSeries_kalman(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        fwd = namedargs2cell(rmfield(opts, "meta"));
        [out, info] = shLowLevel.kalmanChain(obj, fwd{:});
    end

    function [modes, pcs, varExplained, info] = eof(obj, varargin)
        %EOF Empirical orthogonal functions of the series.
        %   [MODES, PCS, VE, INFO] = ts.eof() decomposes the series into
        %   spatial modes and unit-variance principal components by an SVD
        %   of the time-centred coefficient stack - shLowLevel.eofAnalysis,
        %   which documents the scaling: MODES{k} times PCS(:,k)
        %   reconstructs mode k's contribution exactly. It is usually run
        %   on a residual, after ts.climatology. The options go to
        %   shLowLevel.eofAnalysis only when given; "(lane default)" is
        %   that function's.
        %
        %   Outputs
        %     modes         (1 x K) cell  shCoefficients, the spatial patterns
        %     pcs           (T x K) double  principal components, unit variance
        %     varExplained  (K x 1) double  fraction of the variance per mode
        %     info          (1,1) struct  as returned by
        %                   shLowLevel.eofAnalysis, which documents every
        %                   field
        %
        %   Options
        %     NModes (lane default)  number of modes returned
        %     Center (lane default)  remove the temporal mean first
        %
        %   Example
        %     [~, resid] = ts.climatology();
        %     [modes, pcs, ve] = resid.eof(NModes = 3);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_eof", ["NModes" "Center"], varargin);
        data = dataArguments_shSeries_eof(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        fwd = namedargs2cell(rmfield(opts, "meta"));
        [modes, pcs, varExplained, info] = shLowLevel.eofAnalysis(obj, fwd{:});
    end

    function write(obj, folder, varargin)
        %WRITE Export every epoch to its own ICGEM .gfc file.
        %   ts.write(FOLDER) writes epoch k with g.write, through ts.at(k),
        %   so each file is what g.write writes for that epoch. The files
        %   are named after the series' names: NAMES(k) + ".gfc", unless
        %   FileNames says otherwise.
        %
        %   A .gfc file has no epoch field. shSeries.read takes the epoch
        %   back from the file NAME, through shLowLevel.parseGraceFilename
        %   (the GRACE form PPP-2_YYYYDDD-YYYYDDD_*, or a name ending in
        %   _YYYY-MM, _YYYY-MM-DD or _YYYY_MM). So write checks every name
        %   BEFORE it writes anything, and warns once, naming the first
        %   epoch whose file name would not bring it back. Pass FileNames
        %   in one of those forms when the folder must read back as this
        %   series.
        %
        %   Inputs
        %     folder  (1,1) string  existing folder to write into
        %
        %   Options
        %     FileNames (string.empty(0,1))  (T x 1) string  one file name
        %         per epoch, relative to FOLDER; empty uses NAMES + ".gfc"
        %     Comment ("")  forwarded to g.write
        %     Sidecar (false)  forwarded to g.write. Deliberately false
        %         here, where g.write defaults to true: a folder of epochs
        %         is meant to be read back as a series, and the default
        %         read pattern "*.gfc*" would pick up every
        %         "<file>.gfc.provenance.json" as well
        %     TideSystem ("")  forwarded to g.write: the tide system
        %         every file's header states. Omitted, each header states
        %         the series' tideSystem ("unknown" for a series that
        %         carries none; a reader that needs it, an orbit's force
        %         model, refuses such a file). Given, it labels a series
        %         that states none; for one that states a system it must
        %         name the same (shCoefficients:write:tideSystemConflict)
        %
        %   Error identifiers
        %     shSeries:write:noFolder
        %         FOLDER does not exist - write does not create it
        %     shSeries:write:badFileNames
        %         there is not one non-empty, unique file name per epoch
        %         (by default: the series carries no such names)
        %     shSeries:write:epochNotInName
        %         a WARNING, not an error: at least one file name will not
        %         bring its epoch back when the folder is read
        %
        %   Example
        %     ts = shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"));
        %     outFolder = tempname; mkdir(outFolder);
        %     ts.write(outFolder);              % NAMES + ".gfc"; reads back
        %     one = ts.select(1);               % FileNames: one name per epoch
        %     one.write(outFolder, FileNames = "copy_" + one.names + ".gfc");
        arguments
            obj
            folder (1,1) string
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_write", "FileNames", varargin);
        data = dataArguments_shSeries_write(dataPairs{:});
        if ~isfolder(folder)
            error('shSeries:write:noFolder', ...
                'Folder "%s" does not exist; write does not create it.', ...
                folder);
        end
        T = obj.nEpochs;
        names = data.FileNames;
        if isempty(names)
            names = obj.names + ".gfc";
        end
        if numel(names) ~= T || any(strlength(names) == 0) ...
                || numel(unique(names)) ~= T
            error('shSeries:write:badFileNames', ...
                ['write needs one non-empty, unique file name per epoch ' ...
                 '(%d epochs, %d names); pass FileNames=.'], T, numel(names));
        end
        % 1e-6 yr (32 s) is far below the coarsest epoch a name can carry
        % (a day, 2.7e-3 yr) and far above the rounding of a decimal-year
        % epoch (~1e-13 yr): it separates "the same epoch" from "another"
        lost = false(T, 1);
        for k = 1:T
            meta = shLowLevel.parseGraceFilename(names(k));
            lost(k) = isfinite(obj.epochs(k)) && ...
                ~(abs(meta.epoch - obj.epochs(k)) <= 1e-6);
        end
        if any(lost)
            k1 = find(lost, 1);
            warning('shSeries:write:epochNotInName', ...
                ['%d of %d file names will not bring their epoch back ' ...
                 '(first: "%s" for epoch %.6f) - shSeries.read would ' ...
                 'give them another epoch or NaN. Pass FileNames= in a ' ...
                 'form shLowLevel.parseGraceFilename reads.'], ...
                nnz(lost), T, names(k1), obj.epochs(k1));
        end
        for k = 1:T
            g = obj.at(k);
            g.write(fullfile(folder, names(k)), Comment = opts.Comment, ...
                Sidecar = opts.Sidecar, TideSystem = opts.TideSystem);
        end
    end

    function [dq, info] = gradient(obj, latDeg, lonDeg, varargin)
        %GRADIENT North/east/up gradient of every epoch, stacked.
        %   [DQ, INFO] = ts.gradient(LAT, LON, ...) is g.gradient of each
        %   epoch g = ts.at(k), with DQ.north, DQ.east and DQ.up stacked
        %   along the THIRD dimension, page k for epoch k, as ts.toGrid
        %   stacks its fields: (nlat x nlon x T) on a grid and
        %   (npts x 1 x T) for Mode = "points". DQ.up stays [] for the
        %   surface quantities, which have no radial law. INFO is the first
        %   epoch's; it depends only on the options, which every epoch
        %   shares. The options go to g.gradient only when given, so
        %   "(method default)" below is shCoefficients.gradient's.
        %
        %   Inputs
        %     latDeg  (1,:) double  latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %
        %   Outputs
        %     dq    (1,1) struct  as returned by shCoefficients.gradient,
        %           which documents every field, each component stacked
        %           along the third dimension
        %     info  (1,1) struct  as returned by shCoefficients.gradient
        %           for the first epoch, which documents every field
        %
        %   Options
        %     Quantity (method default)  any kernelFactors quantity
        %     kn (method default)  load Love numbers k'_n
        %     hn (method default)  load Love numbers h'_n
        %     Nmin (method default)  degrees below Nmin are zeroed
        %     Nmax (method default)  truncation degree
        %     Height (method default)  evaluation height [m]
        %     Surface (method default)  "sphere" or "ellipsoid"
        %     SemiMajorAxis (method default)  ellipsoid semi-major axis [m]
        %     RhoEarth (method default)  mean Earth density [kg/m^3]
        %     RhoWater (method default)  water density [kg/m^3]
        %     Mode (method default)  a grid, or pairwise points
        %     Units (method default)  per metre or per radian
        %     MaxMemGB (method default)  Legendre memory budget [GB]
        %     LatType (method default)  how the latitudes are read
        %     Flattening (method default)  ellipsoid flattening
        %     Removed in 11.0.0: rho_ave, rho_water (use RhoEarth, RhoWater).
        %
        %   Example
        %     [dq, info] = ts.gradient(-89:2:89, 0:2:358, Quantity = "ewh", kn = kn);
        %     size(dq.north)        % 90 x 180 x T
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_gradient", ...
            ["Quantity", "kn", "hn", "Nmin", "Nmax", "Height", "Surface", "SemiMajorAxis", ...
             "RhoEarth", "RhoWater", "Mode", "Units", "MaxMemGB", "LatType", ...
             "Flattening"], varargin);
        data = dataArguments_shSeries_gradient(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        fwd = namedargs2cell(rmfield(opts, "meta"));
        T = obj.nEpochs;
        g = obj.at(1);
        [d, info] = g.gradient(latDeg, lonDeg, fwd{:});
        dq = d;
        comps = ["north", "east", "up"];
        for c = comps
            if ~isempty(d.(c))
                dq.(c) = zeros(size(d.(c), 1), size(d.(c), 2), T);
                dq.(c)(:, :, 1) = d.(c);
            end
        end
        for k = 2:T
            g = obj.at(k);
            d = g.gradient(latDeg, lonDeg, fwd{:});
            for c = comps
                if ~isempty(d.(c))
                    dq.(c)(:, :, k) = d.(c);
                end
            end
        end
    end

    function [mCorr, info] = leakageCorrect(obj, latDeg, lonDeg, varargin)
        %LEAKAGECORRECT Forward-model leakage correction of every epoch.
        %   [M, INFO] = ts.leakageCorrect(LAT, LON, Filter = F, kn = KN)
        %   synthesizes each epoch on the grid (g.synthesis, geocentric,
        %   Quantity "ewh" unless told otherwise) and runs
        %   shLowLevel.leakageCorrect on it with the series' GM and R: the
        %   iterative forward model that finds the field which, pushed
        %   through the chain the data saw, reproduces the filtered field.
        %   M is the corrected stack, page k for epoch k.
        %   shLowLevel.leakageCorrect documents the method, its stopping
        %   rule, and why the MASK MUST COVER EVERY REGION THAT CAN HOLD
        %   MASS, not only the one you measure.
        %
        %   Filter is REQUIRED here, although the function defaults it: a
        %   series does not know which filter its data saw, and the wrong
        %   one makes the correction meaningless without any error. The
        %   other lane options go to shLowLevel.leakageCorrect only when
        %   given; "(lane default)" below is that function's.
        %
        %   Inputs
        %     latDeg  (1,:) double  geocentric latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %
        %   Outputs
        %     mCorr  (nLat x nLon x T) double  corrected fields, in the unit
        %            of Quantity
        %     info   (1 x T) struct  one per epoch, as returned by
        %            shLowLevel.leakageCorrect, which documents every field
        %
        %   Options
        %     Filter (required)  the filter the DATA saw: "none",
        %         "gauss<radiusKm>" or a W struct (a DDK as
        %         shLowLevel.readDDK("DDK3", DDKFolder = F))
        %     Quantity ("ewh")  the synthesized quantity; its unit is M's
        %     kn ([])  load Love numbers for the mass quantities (never
        %         hardcoded)
        %     Mask (lane default)  pixels allowed to hold mass
        %     Nmax (lane default)  degree of the intermediate analysis
        %     Gain (lane default)  relaxation factor
        %     NoiseLevel (lane default)  sigma (noise RMS) of the field
        %     ResidualRegion (lane default)  where the residual is measured
        %     Tau (lane default)  discrepancy-principle safety factor
        %     MaxIter (lane default)  iteration cap
        %     Tol (lane default)  fallback step criterion
        %     Quiet (lane default)  suppress the per-epoch summary
        %     Algorithm (lane default)  "auto" | "operator" | "chain",
        %         how the chain is applied
        %
        %   Error identifiers
        %     shSeries:leakageCorrect:noFilter
        %         Filter was not given
        %
        %   Example
        %     [m, info] = ts.leakageCorrect(-89:89, 0:359, Filter = "gauss300", ...
        %         kn = kn, Mask = unionMask, Quiet = true);
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_leakageCorrect", ...
            ["Filter", "kn", "Mask", "Nmax", "Gain", "NoiseLevel", "ResidualRegion", "Tau", ...
             "MaxIter", "Tol", "Quiet", "Algorithm"], varargin);
        data = dataArguments_shSeries_leakageCorrect(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if ~isfield(opts, 'Filter')
            error('shSeries:leakageCorrect:noFilter', ...
                ['Filter is required: pass the filter the data actually ' ...
                 'saw ("none", "gauss<radiusKm>", "DDKn" or a W struct).']);
        end
        fwd = [namedargs2cell(rmfield(opts, ["Quantity", "kn", "meta"])), ...
            {'GM', obj.GM, 'R', obj.R}];
        T = obj.nEpochs;
        infos = cell(1, T);
        for k = 1:T
            g = obj.at(k);
            Z = g.synthesis(latDeg, lonDeg, Quantity = opts.Quantity, ...
                kn = opts.kn);
            [mk, infos{k}] = shLowLevel.leakageCorrect(Z, latDeg, lonDeg, ...
                fwd{:});
            if k == 1
                mCorr = zeros(size(mk, 1), size(mk, 2), T);
            end
            mCorr(:, :, k) = mk;
        end
        info = [infos{:}];
    end

    function [fHat, info] = leakageDataDriven(obj, latDeg, lonDeg, varargin)
        %LEAKAGEDATADRIVEN Model-free leakage correction of a catchment mean.
        %   [FHAT, INFO] = ts.leakageDataDriven(LAT, LON, Mask = R,
        %   Filter = F, kn = KN) synthesizes every epoch on the grid
        %   (g.synthesis, geocentric, Quantity "ewh" unless told otherwise)
        %   and runs shLowLevel.leakageDataDriven on the stack with the
        %   series' GM and R - Vishwakarma's method of deviation, or with
        %   Variant = "scale" the method of scale; both repair the
        %   catchment average from the filtered fields alone.
        %   FHAT is the corrected catchment mean, one value per epoch.
        %   shLowLevel.leakageDataDriven documents the method, the
        %   catchment size it is designed for (about 65000 km^2 and up),
        %   and why it needs at least 12 epochs and no NaN.
        %
        %   Filter is REQUIRED here, although the function defaults it: a
        %   series does not know which filter its data saw, and the wrong
        %   one mis-estimates both corrections without any error. Mask,
        %   Nmax, Variant and Algorithm go to shLowLevel.leakageDataDriven
        %   only when given; "(lane default)" below is that function's.
        %
        %   Inputs
        %     latDeg  (1,:) double  geocentric latitudes [deg]
        %     lonDeg  (1,:) double  longitudes [deg]
        %
        %   Outputs
        %     fHat  (T x 1) double  corrected catchment average, in the
        %           unit of Quantity
        %     info  (1,1) struct  as returned by
        %           shLowLevel.leakageDataDriven, which documents every field
        %
        %   Options
        %     Filter (required)  the filter the DATA saw: "none",
        %         "gauss<radiusKm>" or a W struct (a DDK as
        %         shLowLevel.readDDK("DDK3", DDKFolder = F))
        %     Quantity ("ewh")  the synthesized quantity; its unit is FHAT's
        %     kn ([])  load Love numbers for the mass quantities (never
        %         hardcoded)
        %     Mask (lane default)  the catchment function, 1 inside and
        %         0 outside; required in practice
        %     Nmax (lane default)  degree of the analysis/synthesis chain
        %     Variant (lane default)  "deviation" | "scale": the method of
        %         deviation, or of scale
        %     Removed in 11.0.0: Method (use Variant).
        %     Algorithm (lane default)  "auto" | "operator" | "chain", how
        %         the chain is applied
        %
        %   Error identifiers
        %     shSeries:leakageDataDriven:noFilter
        %         Filter was not given
        %
        %   Example
        %     [f, info] = ts.leakageDataDriven(lat, lon, Mask = basin, ...
        %         Filter = "gauss300", kn = kn);
        arguments
            obj
            latDeg (1,:) double
            lonDeg (1,:) double
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_leakageDataDriven", ...
            ["Filter" "kn" "Mask" "Nmax" "Variant" "Algorithm"], varargin);
        data = dataArguments_shSeries_leakageDataDriven(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if ~isfield(opts, 'Filter')
            error('shSeries:leakageDataDriven:noFilter', ...
                ['Filter is required: pass the filter the data actually ' ...
                 'saw ("none", "gauss<radiusKm>", "DDKn" or a W struct).']);
        end
        T = obj.nEpochs;
        for k = 1:T
            g = obj.at(k);
            Z = g.synthesis(latDeg, lonDeg, Quantity = opts.Quantity, ...
                kn = opts.kn);
            if k == 1
                stack = zeros(size(Z, 1), size(Z, 2), T);
            end
            stack(:, :, k) = Z;
        end
        fwd = [namedargs2cell(rmfield(opts, ["Quantity", "kn", "meta"])), ...
            {'GM', obj.GM, 'R', obj.R}];
        [fHat, info] = shLowLevel.leakageDataDriven(stack, latDeg, lonDeg, ...
            fwd{:});
    end

    function out = poleTideConvert(obj, varargin)
        %POLETIDECONVERT Move every epoch's C21/S21 to another mean pole.
        %   OUT = ts.poleTideConvert(From = "IERS2010", To = "IERS2018")
        %   applies shLowLevel.poleTideConvert to each epoch at its own
        %   epoch, in the raw (C, S, EPOCH) form, so the series keeps its
        %   names, its sigmas and its history. That function documents the
        %   two models and the adjustment.
        %
        %   Outputs
        %     out  (1,1) shSeries  the converted series, history appended
        %
        %   Options
        %     From (lane default)  the convention of this series
        %     To (lane default)  the convention to move to
        %     Mode (lane default)  the solid tide, the ocean tide, or both
        %     SolidCoef (lane default)  the solid-tide coefficient
        %     OceanCoefC (lane default)  the ocean-tide coefficient of C21
        %     OceanCoefS (lane default)  the ocean-tide coefficient of S21
        %
        %   Example
        %     ts18 = ts.poleTideConvert(From = "IERS2010", To = "IERS2018");
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_poleTideConvert", ...
            ["From" "To" "Mode" "SolidCoef" "OceanCoefC" "OceanCoefS"], varargin);
        data = dataArguments_shSeries_poleTideConvert(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        out = obj;
        for k = 1:obj.nEpochs
            [C2, S2] = shLowLevel.poleTideConvert(obj.Cs(:, :, k), ...
                obj.Ss(:, :, k), obj.epochs(k), args{:});
            out.Cs(:, :, k) = C2;
            out.Ss(:, :, k) = S2;
        end
        out.history(end+1) = "poleTideConvert: C21/S21 of every epoch moved to another mean pole";
    end

    function [d1, info] = estimateDegree1(obj, ocean, varargin)
        %ESTIMATEDEGREE1 Geocentre coefficients of every epoch, from the series.
        %   [D1, INFO] = ts.estimateDegree1(OCEAN, kn = KN) is
        %   shLowLevel.estimateDegree1(ts, OCEAN, ...): C10, C11 and S11 for
        %   every epoch by the method of Swenson, Chambers & Wahr (2008).
        %   That function documents the method, its grid and its outputs;
        %   D1 drops straight into ts.addDegree1.
        %
        %   The options are passed on only when given, so their defaults are
        %   shLowLevel.estimateDegree1's; the values below are those.
        %
        %   Inputs
        %     ocean  (nLat x nLon) logical, or a function handle
        %            f(latDeg, lonDeg) -> logical, true = ocean, on the
        %            LatDeg x LonDeg grid. User-supplied, like Love numbers:
        %            a wrong ocean domain changes the answer silently
        %
        %   Outputs
        %     d1    (1,1) struct  as returned by shLowLevel.estimateDegree1,
        %           which documents every field
        %     info  (1,1) struct  as returned by shLowLevel.estimateDegree1,
        %           which documents every field
        %
        %   Options
        %     kn ([]) double  load Love numbers, degrees 0..nmax. REQUIRED:
        %         the degree-1 value is frame dependent and is never assumed
        %         (shLowLevel:estimateDegree1:noLoveNumbers without it)
        %     OceanModel ([]) double  expected ocean mass in EWH [m],
        %         (nLat x nLon x T) per epoch or (nLat x nLon) static, or []
        %         for none. OMITTING IT BIASES THE RESULT: the ocean signal
        %         the model would have explained is attributed to the
        %         geocentre instead (a warning says so)
        %     LatDeg (-89:2:89) double  latitudes of the evaluation grid [deg]
        %     LonDeg (0:2:358) double  longitudes of the evaluation grid [deg]
        %     Nmax (NaN) double  truncate the observed field before
        %         evaluation; NaN uses the series' own nmax
        %
        %   Example
        %     LN = shLowLevel.readLoveNumbers(fullfile(shLowLevel.dataFolder(), ...
        %         "loveNumbers", "loadLoveNumbers_Gegout97.txt"));
        %     kn = LN.kn(1:ts.nmax + 1);                 % degrees 0..nmax
        %     ocean = @(latDeg, lonDeg) abs(latDeg) <= 66 & ~yourLandFcn(latDeg, lonDeg);
        %     d1 = ts.estimateDegree1(ocean, kn = kn);
        %     ts = ts.addDegree1(d1);
        arguments
            obj
            ocean
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_estimateDegree1", ["kn" "OceanModel" "LatDeg" "LonDeg" "Nmax"], varargin);
        data = dataArguments_shSeries_estimateDegree1(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [d1, info] = shLowLevel.estimateDegree1(obj, ocean, args{:});
    end

    function [tsComb, info] = combineCenters(obj, others, varargin)
        %COMBINECENTERS Combine this series with other centres' by VCE.
        %   [TSCOMB, INFO] = ts.combineCenters({TSB, TSC}) is
        %   shLowLevel.combineCenters({ts, TSB, TSC}): one variance factor
        %   per centre and month, by variance-component estimation, on the
        %   epochs of this series. That function documents the method and
        %   what its posterior sigmas can and cannot claim.
        %
        %   Inputs
        %     others  (1,:) cell  the other centres' series, same nmax
        %
        %   Outputs
        %     tsComb  (1,1) shSeries  the combined series
        %     info    (1,1) struct  as returned by shLowLevel.combineCenters,
        %             which documents every field
        %
        %   Options
        %     Tolerance (lane default)  epoch matching [yr]
        %     AllowMissing (lane default)  combine months some centres lack
        %     Robust (lane default)  the median variance factor per month
        %     MaxIter (lane default)  the most VCE iterations
        %     Tol (lane default)  the VCE convergence tolerance
        %
        %   Both tolerances are passed in one call, so the toolbox's rule
        %   decides which is which: Tol is a convergence tolerance,
        %   Tolerance an epoch matching tolerance [yr].
        %
        %   Example
        %     [ts, info] = tsITSG.combineCenters({tsCSR, tsGFZ});
        arguments
            obj
            others (1,:) cell
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_combineCenters", ...
            ["Tolerance" "AllowMissing" "Robust" "MaxIter" "Tol"], varargin);
        data = dataArguments_shSeries_combineCenters(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [tsComb, info] = shLowLevel.combineCenters([{obj}, others], args{:});
    end

    function [a, rec] = slepianProject(obj, G, idx)
        %SLEPIANPROJECT Project every epoch onto a Slepian basis, and back.
        %   [A, REC] = ts.slepianProject(G, IDX) is
        %   shLowLevel.slepianProject(ts.Cs, ts.Ss, G, IDX), with the tapers
        %   G and the index IDX of shLowLevel.slepianBasis: A holds one
        %   column of Slepian coefficients per epoch, the regional modes in
        %   time, and REC a struct whose Cs/Ss stacks hold the series
        %   rebuilt from them.
        %
        %   Inputs
        %     G    (P,K) double  Slepian tapers, from shLowLevel.slepianBasis
        %     idx  (1,1) struct  the coefficient index they are ordered by
        %
        %   Outputs
        %     a    (K,T) double  the Slepian coefficients per epoch
        %     rec  (1,1) struct  as returned by shLowLevel.slepianProject,
        %          which documents every field
        %
        %   Example
        %     G = shLowLevel.slepianBasis(idx, @(la, lo) double(la > 60));
        %     a = ts.slepianProject(G, idx);
        arguments
            obj
            G
            idx
        end
        [a, rec] = shLowLevel.slepianProject(obj.Cs, obj.Ss, G, idx);
    end

    function B = regionalBasis(obj, varargin)
        %REGIONALBASIS A local basis for a region, at this series's degree.
        %   B = ts.regionalBasis(REGION) is
        %   shLowLevel.regionalBasis(shLowLevel.shIndex(ts.nmax), REGION):
        %   radial basis functions, Slepian tapers or the SH basis for a
        %   basin or region, built for the degree this series carries, so
        %   that ts.regionalProject(B) cannot meet an index of another
        %   size. That function documents the bases and the projector.
        %
        %   Inputs
        %     region  basin name, handle, polygon or mask, as
        %             shLowLevel.regionalBasis takes it ([] for Type "sh")
        %
        %   Outputs
        %     B  (1,1) struct  the basis, as returned by
        %        shLowLevel.regionalBasis, which documents every field
        %
        %   Options
        %     Nmin (shIndex default)  first degree of the index
        %     Type (lane default)  "rbf" | "slepian" | "mascon" | "sh"
        %     BufferKm (lane default)  growth of the region [km]
        %     Grid (lane default)  "icosahedral" | "reuter"
        %     Level (lane default)  rbf grid level
        %     Kernel (lane default)  "kaula" | "shannon" | "amplitude"
        %     DegreeAmplitude (lane default)  sigma_n for Kernel "amplitude"
        %     Threshold (lane default)  slepian concentration cut
        %     NKeep (lane default)  slepian taper count
        %     CapRadiusKm (lane default)  mascon cap radius [km]
        %     Ocean (lane default)  ocean region: every column becomes land
        %         mass with its sea-level fingerprint (refused for Type "sh")
        %     hn (lane default)  load Love numbers h'_n, with Ocean
        %     SeaLevelTol (lane default)  sea-level equation convergence
        %     SeaLevelMaxIter (lane default)  its iteration limit
        %     kn (lane default)  load Love numbers, required by "mascon" and Ocean
        %     EigTol (lane default)  rbf projector eigenvalue cut
        %     R (lane default)  sphere radius [m]; the lane's 6378136.3 m,
        %         NOT ts.R, unless given
        %     OverSample (lane default)  mask quadrature refinement
        %     BasinFile (lane default)  GeoJSON for a basin name
        %
        %   Example
        %     B = ts.regionalBasis("Elbe", Type = "slepian");
        %     a = ts.regionalProject(B);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs, leading] = shLowLevel.internal.optionsEntry( ...
            "shSeries_regionalBasis", ...
            ["Nmin", "Type", "BufferKm", "Grid", "Level", "Kernel", "DegreeAmplitude", ...
             "Threshold", "NKeep", "CapRadiusKm", "kn", "Ocean", "hn", "SeaLevelTol", ...
             "SeaLevelMaxIter", "EigTol", "R", "OverSample", "BasinFile"], varargin, 1);
        region = leadingArguments_shSeries_regionalBasis(leading{:});
        data = dataArguments_shSeries_regionalBasis(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isfield(opts, 'Nmin')
            idx = shLowLevel.shIndex(obj.nmax, Nmin = opts.Nmin);
            opts = rmfield(opts, 'Nmin');
        else
            idx = shLowLevel.shIndex(obj.nmax);
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        B = shLowLevel.regionalBasis(idx, region, args{:});
    end

    function [a, rec] = regionalProject(obj, B)
        %REGIONALPROJECT Every epoch in a regional basis, and back.
        %   [A, REC] = ts.regionalProject(B) is
        %   shLowLevel.regionalProject(ts.Cs, ts.Ss, B): A holds the
        %   coefficients in the basis B of ts.regionalBasis per epoch,
        %   REC a struct whose Cs/Ss stacks hold the series rebuilt from
        %   them (B.T * a).
        %
        %   Inputs
        %     B  (1,1) struct  a basis from regionalBasis
        %
        %   Outputs
        %     a    (K,T) double  basis coefficients
        %     rec  (1,1) struct  as returned by shLowLevel.regionalProject,
        %          which documents every field
        %
        %   Example
        %     B = ts.regionalBasis("Elbe");
        %     [a, rec] = ts.regionalProject(B);
        arguments
            obj
            B (1,1) struct
        end
        [a, rec] = shLowLevel.regionalProject(obj.Cs, obj.Ss, B);
    end

    function [model, info] = regionalProcessModel(obj, B, varargin)
        %REGIONALPROCESSMODEL Kurtenbach's process model of this series in a basis.
        %   [MODEL, INFO] = ts.regionalProcessModel(B) is
        %   shLowLevel.regionalProcessModel(ts, B): the climatology of this
        %   model series is removed, every epoch projected onto the basis B
        %   of ts.regionalBasis, and the VAR process model of Kurtenbach
        %   (2012) estimated from the basis coefficients. That function
        %   documents the method and its two adjustments (QScale, the alpha
        %   of his eq. 4.8, and GroundNoise).
        %
        %   Inputs
        %     B  (1,1) struct  a basis from regionalBasis
        %
        %   Outputs
        %     model  (1,1) struct  as returned by
        %            shLowLevel.regionalProcessModel, which documents every
        %            field
        %     info   (1,1) struct  as returned by
        %            shLowLevel.regionalProcessModel, which documents every
        %            field
        %
        %   Options
        %     Order (lane default)  VAR order
        %     Shrink (lane default)  diagonal loading
        %     Structure (lane default)  "full" | "diagonal"
        %     CondFun (lane default)  covariance conditioning
        %     Climatology (lane default)  remove the climatology first
        %     QScale (lane default)  Kurtenbach's alpha
        %     GroundNoise (lane default)  sigma of the isotropic ground noise
        %         [m EWH]
        %     kn (lane default)  load Love numbers, for GroundNoise
        %
        %   Example
        %     B = tsModel.regionalBasis("Elbe");
        %     [model, info] = tsModel.regionalProcessModel(B, QScale = 10);
        arguments
            obj
            B (1,1) struct
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_regionalProcessModel", ...
            ["Order", "Shrink", "Structure", "CondFun", "Climatology", "QScale", "GroundNoise", ...
             "kn"], varargin);
        data = dataArguments_shSeries_regionalProcessModel(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [model, info] = shLowLevel.regionalProcessModel(obj, B, args{:});
    end

    function [tsK, info] = regionalKalman(obj, B, varargin)
        %REGIONALKALMAN The regional Kalman filter on this series, in a basis.
        %   [TSK, INFO] = ts.regionalKalman(B, ModelSeries = TSM) is
        %   shLowLevel.regionalKalman(ts, B, ModelSeries = TSM): this
        %   series' coefficients and sigmas are the observations, the
        %   process model is estimated from TSM in the basis B of
        %   ts.regionalBasis, and the filter and RTS smoother run on the
        %   basis coefficients. TSK is the smoothed series B.T*a with sigmas
        %   through B.T; INFO carries the basis coefficients and, with kn, the
        %   EWH grid of the region and its basin mean with sigma.
        %   shLowLevel.regionalKalman documents the chain and its oracle.
        %
        %   Inputs
        %     B  (1,1) struct  a basis from regionalBasis
        %
        %   Outputs
        %     tsK  (1,1) shSeries  the smoothed series B.T*a
        %     info (1,1) struct  as returned by shLowLevel.regionalKalman
        %          (its OUT), which documents every field
        %
        %   Options
        %     ModelSeries (required)  the model series of the process
        %     Order (lane default)  VAR order
        %     Shrink (lane default)  diagonal loading
        %     Structure (lane default)  "full" | "diagonal"
        %     CondFun (lane default)  covariance conditioning
        %     QScale (lane default)  Kurtenbach's alpha, one per block
        %     QBlocks (lane default)  block label of every basis coefficient
        %     EstimateQScale (lane default)  estimate the alphas by maximum
        %         likelihood of the innovations
        %     GroundNoise (lane default)  sigma of the isotropic ground noise
        %         [m EWH]
        %     kn (lane default)  load Love numbers, for the EWH outputs
        %     Epochs (lane default)  target epoch grid
        %     Tolerance (lane default)  epoch matching tolerance [yr]
        %     NoiseCov (lane default)  covariance (variances) of the
        %         series' noise
        %     Climatology (lane default)  remove and restore it
        %     FitClimatology (lane default)  "observations" | "filtered":
        %         fit it to the series or to a first filter pass, so that
        %         its noise is not restored unfiltered
        %     Lag (lane default)  smoothing lag in epochs
        %     QC (lane default)  innovation quality control
        %     QCAlpha (lane default)  its false-alarm level
        %     StoreCov (lane default)  "full" | "matfile"
        %     Background (lane default)  global background series, removed
        %         from the observations and restored (remove-compute-restore)
        %     ProcessCov (lane default)  covariance (SH) replacing the process
        %         noise, e.g. from ts.maternCovariance
        %     StartCov (lane default)  covariance (SH) replacing the start
        %     AddNoiseCov (lane default)  covariance (SH) added to every epoch's
        %         noise, e.g. from ts.backgroundErrorCov
        %
        %   Example
        %     B = ts.regionalBasis("Elbe", Type = "slepian", Threshold = 0.5);
        %     [tsK, info] = ts.regionalKalman(B, ModelSeries = tsm, kn = kn);
        %     [tsK, info] = ts.regionalKalman(B, ModelSeries = tsm, kn = kn, ...
        %         Background = tsHydrologyModel);
        %     [tsK, info] = ts.regionalKalman(B, ModelSeries = tsm, ...
        %         EstimateQScale = true);           % alpha from the data
        arguments
            obj
            B (1,1) struct
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_regionalKalman", ...
            ["ModelSeries", "Order", "Shrink", "Structure", "CondFun", "QScale", "QBlocks", ...
             "EstimateQScale", "GroundNoise", "kn", "Epochs", "Tolerance", "NoiseCov", ...
             "Climatology", "FitClimatology", "Lag", "QC", "QCAlpha", "StoreCov", "Background", ...
             "ProcessCov", "StartCov", "AddNoiseCov"], varargin);
        data = dataArguments_shSeries_regionalKalman(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [tsK, info] = shLowLevel.regionalKalman(obj, B, args{:});
    end

    function [C, info] = backgroundErrorCov(obj, other, varargin)
        %BACKGROUNDERRORCOV Background-model error covariance from two releases.
        %   [C, INFO] = tsA.backgroundErrorCov(TSB) is
        %   shLowLevel.backgroundErrorCov(tsA, TSB): the error covariance
        %   of a background product (AOD1B, an ocean tide model) estimated
        %   from the differences of two of its releases at their common
        %   epochs, in shLowLevel.shIndex(nmax, Nmin = Nmin) order. Pass it
        %   to ts.regionalKalman as AddNoiseCov. That function documents
        %   the estimator, its limits and INFO.
        %
        %   Inputs
        %     other  (1,1) shSeries  the other release, same nmax
        %
        %   Outputs
        %     C     (P,P) double  the covariance
        %     info  (1,1) struct  as returned by
        %           shLowLevel.backgroundErrorCov, which documents every field
        %
        %   Options
        %     Structure (lane default)  "full" | "diagonal" | "degree"
        %     Split (lane default)  the share of the difference variance
        %     Shrinkage (lane default)  shrinkage toward the diagonal
        %     RemoveMean (lane default)  remove the mean difference
        %     Nmin (lane default)  first degree of the index
        %     Tolerance (lane default)  epoch matching tolerance [yr]
        %     Removed in 11.0.0: Shrink (use Shrinkage). It stays declared
        %         only to raise removedName: MATLAB would take it as a
        %         prefix of Shrinkage
        %
        %   Error identifiers
        %     shSeries:backgroundErrorCov:removedName
        %         Shrink was given; it was removed in 11.0.0 (use Shrinkage)
        %
        %   Example
        %     C = tsAOD06.backgroundErrorCov(tsAOD07, Shrinkage = 0.1);
        arguments
            obj
            other
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_backgroundErrorCov", ...
            ["Structure" "Split" "Shrinkage" "RemoveMean" "Nmin" "Tolerance" "Shrink"], varargin);
        data = dataArguments_shSeries_backgroundErrorCov(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        if isfield(opts, 'Shrink')
            error('shSeries:backgroundErrorCov:removedName', ...
                'Shrink was removed in 11.0.0; use Shrinkage.');
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [C, info] = shLowLevel.backgroundErrorCov(obj, other, args{:});
    end

    function [C, info] = maternCovariance(obj, varargin)
        %MATERNCOVARIANCE An SPDE-Matern prior covariance for this index.
        %   [C, INFO] = ts.maternCovariance(PracticalRangeKm = RHO) is
        %   shLowLevel.maternCovariance(shLowLevel.shIndex(ts.nmax),
        %   PracticalRangeKm = RHO, GM = ts.GM, R = ts.R): the covariance
        %   of the coefficients of a (non-)stationary Matern field in the
        %   index ts.regionalKalman takes as ProcessCov or StartCov. That
        %   function documents the SPDE, its discretisation and INFO.
        %
        %   Inputs
        %     none beyond the object
        %
        %   Outputs
        %     C     (P,P) double  the covariance in shLowLevel.shIndex(ts.nmax)
        %           order
        %     info  (1,1) struct  as returned by shLowLevel.maternCovariance,
        %           which documents every field
        %
        %   Options
        %     PracticalRangeKm (required by the lane)  local practical range
        %         [km], a scalar or a handle f(latDeg, lonDeg)
        %     Sigma (lane default)  local pointwise standard deviation
        %     kn (lane default)  load Love numbers: Sigma in metres EWH
        %     OverSample (lane default)  grid over-sampling
        %     MaxMemGB (lane default)  memory limit of the solve
        %
        %   Example
        %     C = tsModel.maternCovariance(PracticalRangeKm = 500, ...
        %         Sigma = 0.02, kn = kn);
        %     tsK = ts.regionalKalman(B, ModelSeries = tsModel, ProcessCov = C);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_maternCovariance", ...
            ["PracticalRangeKm" "Sigma" "kn" "OverSample" "MaxMemGB"], varargin);
        data = dataArguments_shSeries_maternCovariance(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [C, info] = shLowLevel.maternCovariance(shLowLevel.shIndex(obj.nmax), ...
            "GM", obj.GM, "R", obj.R, args{:});
    end

    function [b, info] = basinKernel(obj, region, varargin)
        %BASINKERNEL A basin kernel in the index basinAverage reads.
        %   [B, INFO] = ts.basinKernel(REGION) is
        %   shLowLevel.basinKernel(shLowLevel.shIndex(ts.nmax), REGION): the
        %   band-limited indicator of REGION in the ordering ts.basinAverage
        %   and g.basinAverage require, so a kernel built here cannot meet
        %   them in another. That function documents the quadrature, the
        %   buffer and the taper.
        %
        %   Inputs
        %     region  handle f(latDeg, lonDeg), K x 2 polygon [lat lon] or
        %             mask, as shLowLevel.basinKernel takes it
        %
        %   Outputs
        %     b     (P,1) double  the kernel in shLowLevel.shIndex(ts.nmax)
        %           ordering
        %     info  (1,1) struct  as returned by shLowLevel.basinKernel,
        %           which documents every field
        %
        %   Options
        %     BufferKm (lane default)  growth (> 0) or shrinkage of the
        %         region [km]
        %     TaperKm (lane default)  Gaussian taper radius [km]
        %     R (lane default)  sphere radius for the km conversions [m];
        %         the lane's 6378136.3 m, NOT ts.R, unless given
        %     OverSample (lane default)  quadrature refinement factor
        %
        %   Example
        %     b = ts.basinKernel([-10 100; -10 140; 25 140; 25 100]);
        %     avg = ts.basinAverage(b);
        arguments
            obj
            region
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_basinKernel", ["BufferKm" "TaperKm" "R" "OverSample"], varargin);
        data = dataArguments_shSeries_basinKernel(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [b, info] = shLowLevel.basinKernel(shLowLevel.shIndex(obj.nmax), ...
            region, args{:});
    end

    function [k, info] = sensitivityKernel(obj, region, varargin)
        %SENSITIVITYKERNEL A tailored basin kernel in basinAverage's index.
        %   [K, INFO] = ts.sensitivityKernel(REGION) is
        %   shLowLevel.sensitivityKernel(shLowLevel.shIndex(ts.nmax), REGION):
        %   the Swenson-Wahr kernel that trades leakage against noise, in
        %   the ordering ts.basinAverage and g.basinAverage require. That
        %   function documents the trade-off, Alpha and INFO. Noise and
        %   FarField, when given, are in the same shLowLevel.shIndex(ts.nmax)
        %   ordering.
        %
        %   Inputs
        %     region  handle f(latDeg, lonDeg), K x 2 polygon [lat lon] or
        %             mask, as shLowLevel.sensitivityKernel takes it
        %
        %   Outputs
        %     k     (P,1) double  the kernel in shLowLevel.shIndex(ts.nmax)
        %           ordering
        %     info  (1,1) struct  as returned by shLowLevel.sensitivityKernel,
        %           which documents every field
        %
        %   Options
        %     Alpha (lane default)  weight of the noise against the leakage
        %     Noise (lane default)  covariance or sigmas of the errors, in
        %         index ordering
        %     FarField (lane default)  per-coefficient far-field weight
        %     BufferKm (lane default)  growth of the region [km]
        %     TaperKm (lane default)  Gaussian taper radius [km]
        %     R (lane default)  sphere radius for the km conversions [m];
        %         the lane's 6378136.3 m, NOT ts.R, unless given
        %     OverSample (lane default)  quadrature refinement factor
        %
        %   Example
        %     k = ts.sensitivityKernel([-10 100; -10 140; 25 140; 25 100], ...
        %         Alpha = 1);
        %     avg = ts.basinAverage(k);
        arguments
            obj
            region
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_sensitivityKernel", ...
            ["Alpha" "Noise" "FarField" "BufferKm" "TaperKm" "R" "OverSample"], varargin);
        data = dataArguments_shSeries_sensitivityKernel(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [k, info] = shLowLevel.sensitivityKernel( ...
            shLowLevel.shIndex(obj.nmax), region, args{:});
    end

    function [ab, info] = signalVarianceKaula(obj, varargin)
        %SIGNALVARIANCEKAULA The VDK signal model of this series.
        %   [AB, INFO] = ts.signalVarianceKaula() is
        %   shLowLevel.signalVarianceKaula(ts.Cs, ts.Ss, ts.epochs): the
        %   Kaula-type signal sigma a * l^b per calendar month, the input
        %   g.vdkApply takes as SIGM. Feed a pre-filtered series; that
        %   function documents why, and the bias correction.
        %
        %   Inputs
        %     none beyond the object
        %
        %   Outputs
        %     ab    (12 x 2) double  [a, b] per calendar month, January first
        %     info  (1,1) struct  as returned by
        %           shLowLevel.signalVarianceKaula, which documents every
        %           field
        %
        %   Options
        %     LRange (lane default)  (1 x 2) degree range of the fit
        %
        %   Example
        %     ab = ts.applyDDK(W4).signalVarianceKaula();
        %     gf = ts.at(k).vdkApply(N, ab(mo, :), Idx = idx);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_signalVarianceKaula", "LRange", varargin);
        data = dataArguments_shSeries_signalVarianceKaula(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [ab, info] = shLowLevel.signalVarianceKaula(obj.Cs, obj.Ss, ...
            obj.epochs, args{:});
    end

    function [k, info] = basinScaling(obj, op, b, varargin)
        %BASINSCALING Basin scaling factor, with this series as the model.
        %   [K, INFO] = tsModel.basinScaling(OP, B) is
        %   shLowLevel.basinScaling(OP, B, tsModel): the series is pushed
        %   through the operator OP that filtered the data, and the true
        %   basin average is regressed on the filtered one. That function
        %   documents the operator forms, the epoch matching and INFO.
        %
        %   Inputs
        %     op  tvANS struct, (P x P) matrix in Idx ordering or handle
        %         @(x, t), as shLowLevel.basinScaling takes it
        %     b   (P,1) double  basin kernel in the operator's ordering
        %
        %   Outputs
        %     k     (1,1) double  the scaling factor
        %     info  (1,1) struct  as returned by shLowLevel.basinScaling,
        %           which documents every field
        %
        %   Options
        %     Idx (lane default)  shLowLevel.shIndex struct of a matrix or
        %         handle operator
        %     TYears (lane default)  data epochs of a matrix or handle
        %         operator
        %     PerMonth (lane default)  also return monthly factors
        %
        %   Example
        %     [k, info] = tsModel.basinScaling(W, b, Idx = idx, TYears = ep);
        arguments
            obj
            op
            b
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_basinScaling", ["Idx" "TYears" "PerMonth"], varargin);
        data = dataArguments_shSeries_basinScaling(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [k, info] = shLowLevel.basinScaling(op, b, obj, args{:});
    end

    function [f, info] = buildCondFun(obj, varargin)
        %BUILDCONDFUN The CondFun conditioner for this series' index.
        %   [F, INFO] = tsModel.buildCondFun(kn = KN) is
        %   shLowLevel.buildCondFun(shLowLevel.shIndex(tsModel.nmax),
        %   kn = KN, GM = tsModel.GM, R = tsModel.R): Kvas' covariance
        %   conditioning in the EWH domain, in the index ts.kalman and
        %   ts.regionalKalman build their process model on. Call it on the
        %   MODEL series and pass F as CondFun. That function documents the
        %   conditioner and INFO.
        %
        %   Inputs
        %     none beyond the object
        %
        %   Outputs
        %     f     function handle  the conditioner, C -> conditioned C
        %     info  (1,1) struct  as returned by shLowLevel.buildCondFun,
        %           which documents every field
        %
        %   Options
        %     kn (required by the lane)  load Love numbers, degrees 0..nmax
        %     Psi0Km (lane default)  correlation length of the taper [km]
        %     Regions (lane default)  region assignment for the block mask
        %     NLat (lane default)  Gauss-Legendre rings of the grid
        %     NLon (lane default)  longitudes of the grid
        %     Basis (lane default)  a regional basis, for basis covariances
        %
        %   Example
        %     cf = tsModel.buildCondFun(kn = kn, Psi0Km = 2000);
        %     tsK = tsObs.kalman(ModelSeries = tsModel, CondFun = cf);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_buildCondFun", ["kn" "Psi0Km" "Regions" "NLat" "NLon" "Basis"], varargin);
        data = dataArguments_shSeries_buildCondFun(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [f, info] = shLowLevel.buildCondFun(shLowLevel.shIndex(obj.nmax), ...
            "GM", obj.GM, "R", obj.R, args{:});
    end

    function [out, info] = bridgeGaps(obj, bridge, varargin)
        %BRIDGEGAPS Fill the months this series lacks from a second series.
        %   [OUT, INFO] = ts.bridgeGaps(TSB) is shLowLevel.bridgeGaps(ts,
        %   TSB): it fills every month ts lacks within its span from the
        %   series TSB, calibrated on the months both have - an offset, a
        %   per-degree scale and a per-degree sigma - and names each filled
        %   month "bridge:" plus its name in TSB. Both series are truncated
        %   to the lower nmax and smoothed with a 750 km Gaussian unless
        %   told otherwise; shLowLevel.bridgeGaps documents the method, what
        %   it was measured to do on GRACE and HLSST, and why TN-14 comes
        %   first.
        %
        %   Inputs
        %     bridge  (1,1) shSeries  the series that fills the gaps
        %
        %   Outputs
        %     out   (1,1) shSeries  this series' months and the filled ones
        %     info  (1,1) struct  as returned by shLowLevel.bridgeGaps, which
        %           documents every field
        %
        %   Options
        %     RadiusKm (lane default)  Gaussian radius [km]; 0 for none
        %     Tolerance (lane default)  month matching [yr]
        %     MinOverlap (lane default)  the fewest matched months accepted
        %
        %   Example
        %     ts = ts.applyTN14(tnFile);
        %     [tsF, info] = ts.bridgeGaps(hlsst);
        arguments
            obj
            bridge
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_bridgeGaps", ["RadiusKm" "Tolerance" "MinOverlap"], varargin);
        data = dataArguments_shSeries_bridgeGaps(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);   % handed on with the options
        end
        args = namedargs2cell(rmfield(opts, "meta"));
        [out, info] = shLowLevel.bridgeGaps(obj, bridge, args{:});
    end

    function [tbl, info] = excitation(obj, varargin)
        %EXCITATION Earth-rotation excitation of the series' degree-2 terms.
        %   [TBL, INFO] = ts.excitation(Earth = E, kn = KN) runs
        %   shLowLevel.rotationExcitation on the series' C21 and S21 -
        %   Chen & Wilson (2003) eq. (1) solved for the excitation - and
        %   returns one row per epoch: t [yr], chi1 and chi2 [mas].
        %   shLowLevel.rotationExcitation documents the equation, the
        %   frame of chi2 (towards 90 E, not the IERS pole's 90 W) and the
        %   Earth's constants (IERS 2010 unless given).
        %
        %   [TBL, INFO] = ts.excitation(..., TN14 = TN) replaces C20 from
        %   the TN-14 table first (ts.applyTN14) and adds chi3, the axial
        %   excitation, and dLOD, the change in the length of day [ms].
        %   Without TN14 the axial term is refused - left out
        %   of the table - because GRACE determines C20 worst of all its
        %   coefficients, and a series cannot tell whether its C20 was
        %   replaced already. Passing TN14 makes it so either way.
        %
        %   Outputs
        %     tbl   table  one row per epoch: t [yr], chi1 and chi2 [mas],
        %           and chi3 (dimensionless) and dLOD [ms] when TN14 is
        %           given
        %     info  (1,1) struct  as returned by
        %           shLowLevel.rotationExcitation, which documents every field
        %
        %   Options
        %     Earth (lane default)  "IERS2010", or a struct with the Earth's
        %         M, R, C and A; see shLowLevel.rotationExcitation
        %     kn (required)  load Love numbers; kn(3) is k2'
        %     TN14 ([])  a TN-14 file name or a shLowLevel.readTN14 struct;
        %         gives chi3
        %     Tolerance (applyTN14 default)  epoch matching for TN14 [yr]
        %     Reference (lane default)  remove the series mean, or not
        %     PolarFactor (lane default)  the 1.098 of eq. (1)
        %     AxialFactor (lane default)  the 0.753 of eq. (1)
        %     DayLength (lane default)  L0 [s], the nominal length of day
        %         dLOD scales with (86400)
        %     Removed in 11.0.0: Omega (use DayLength).
        %
        %   Example
        %     tbl = ts.excitation(kn = kn, TN14 = tnFile);
        arguments
            obj
        end
        arguments (Repeating)
            varargin
        end
        [opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
            "shSeries_excitation", ...
            ["Earth", "kn", "TN14", "Tolerance", "Reference", "PolarFactor", "AxialFactor", ...
             "DayLength"], varargin);
        data = dataArguments_shSeries_excitation(dataPairs{:});
        for dataName = string(fieldnames(data))'
            opts.(dataName) = data.(dataName);
        end
        src = obj;
        fwd = rmfield(opts, intersect(fieldnames(opts), {'TN14', 'Tolerance', 'meta'}));
        if ~isempty(opts.TN14)
            tnArgs = {};
            if isfield(opts, 'Tolerance')
                tnArgs = {'Tolerance', opts.Tolerance};
            end
            src = obj.applyTN14(opts.TN14, tnArgs{:});
            fwd.C20 = squeeze(src.Cs(3, 1, :));
        end
        args = namedargs2cell(fwd);
        [chi, info] = shLowLevel.rotationExcitation(squeeze(src.Cs(3, 2, :)), ...
            squeeze(src.Ss(3, 2, :)), args{:});
        tbl = table(obj.epochs, chi.chi1, chi.chi2, ...
            'VariableNames', {'t', 'chi1', 'chi2'});
        tbl.Properties.VariableUnits = {'yr', 'mas', 'mas'};
        if ~isempty(chi.chi3)
            tbl.chi3 = chi.chi3;
            tbl.dLOD = chi.dLOD;
            tbl.Properties.VariableUnits(end-1:end) = {'1', 'ms'};
        end
    end

    function disp(obj)
        %DISP Compact display: product, epochs, nmax, span, history.
        %   disp(TS) prints the product type, the number of epochs, the
        %   maximum degree and the covered epoch range, followed by the
        %   processing history. Called automatically when an shSeries
        %   object is shown without a semicolon.
        %
        %   Inputs
        %     obj  (1,1) shSeries  the series to display
        %   Outputs
        %     none - the summary is written to the command window
        %
        %   Example
        %     ts = shSeries.read("ITSG-Grace2018_n60_*.gfc");
        %     disp(ts)
        %
        %   Developed by Matthias Weigelt with the help of Claude (Fable 5).
        fprintf('  shSeries: %s | T=%d epochs | nmax=%d | %.4f..%.4f\n', ...
            obj.productType, obj.nEpochs, obj.nmax, ...
            min(obj.epochs), max(obj.epochs));
        fprintf('    history:\n');
        fprintf('      %s\n', obj.history);
    end
end

methods (Static)
    function obj = read(files, varargin)
        %READ Read a series of gfc files (pattern or list), sorted by epoch.
        %   TS = shSeries.read("GSM-2_*.gfc") or shSeries.read(fileList).
        %   A pattern whose folder part holds no wildcard also reads the
        %   matching members of the archives (.zip, .tgz, .tar.gz) in that
        %   folder - a series kept as downloaded, e.g. the .zip of an
        %   ICGEM series - through shLowLevel.seriesFiles, which extracts
        %   them to the pool's cache (and raises its own identifiers for
        %   an archive that cannot be opened).
        %   Inputs
        %     files  glob pattern (containing * or ?) or string array of
        %            .gfc file paths; for a folder use shSeries.fromFolder
        %
        %   Outputs
        %     obj        (1 x 1) shSeries   wildcard-read, epoch-sorted stack
        %
        %   Options
        %     Truncate (NaN)  truncate every field to this nmax while
        %         reading (NaN: keep the file resolution)
        %
        %   Error identifiers
        %     shSeries:read:pathNotAbsolute
        %         a wildcard pattern is not an absolute path (v13.0.0: the
        %         current folder is not searched; listed files are
        %         refused by shLowLevel.shReadGFC in the same way)
        %     shSeries:read:noFiles
        %         the pattern matched no file, or matched only provenance sidecars
        arguments
            files
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_read", string.empty, varargin);
        if (ischar(files) || (isstring(files) && isscalar(files))) ...
                && contains(string(files), ["*", "?"])
            if ~(startsWith(string(files), ["/", "\\"]) || ...
                    ~isempty(regexp(char(files), '^[A-Za-z]:[\\/]', 'once')))
                error('shSeries:read:pathNotAbsolute', ...
                    ['The pattern "%s" is not an absolute path. Name the ' ...
                     'folder in full; the current folder is not searched.'], ...
                    char(files));
            end
            [fd, nm, ex] = fileparts(string(files));
            if ~contains(fd, ["*", "?"])
                % one folder: its files and the members of its archives
                % (a series kept as downloaded, docs/DATA_POOL.md 2)
                list = strings(0, 1);
                if isfolder(fd)
                    list = shLowLevel.seriesFiles(fd, Pattern = nm + ex);
                end
            else
                d = dir(char(files));
                d = d(~[d.isdir]);
                list = reshape(string(fullfile({d.folder}, {d.name})), [], 1);
            end
            if isempty(list)
                error('shSeries:read:noFiles', 'Pattern matched no files: %s', ...
                    char(files));
            end
            % writeGFC drops "<file>.gfc.provenance.json" next to each
            % export, and the natural pattern "*.gfc*" (which has to be
            % loose enough for ".gfc.gz") matches those too - so a folder
            % written BY the toolbox could not be read back BY the
            % toolbox. Sidecars are metadata, never solutions.
            list = list(~endsWith(list, ".provenance.json"));
            if isempty(list)
                error('shSeries:read:noFiles', ...
                    'Pattern matched only provenance sidecars: %s', ...
                    char(files));
            end
        else
            list = string(files); list = list(:);
        end
        arr = shCoefficients.empty(0, 1);
        for k = 1:numel(list)
            g = shCoefficients.read(list(k));
            if ~isnan(opts.Truncate), g = g.truncate(opts.Truncate); end
            arr(k, 1) = g;
        end
        obj = shSeries(arr);
    end

    function obj = fromFolder(folders, varargin)
        %FROMFOLDER Read every matching gfc file in a folder as a series.
        %   TS = shSeries.fromFolder(FOLDER)
        %   TS = shSeries.fromFolder(dest, Pattern="*n96*.gfc*", Truncate=60)
        %   Convenience wrapper around shSeries.read (sorted by epoch);
        %   reads, e.g., the ITSG monthly solutions in
        %   <dataFolder>/series/itsg/<release>/monthly/monthly_n96
        %   (setup_shAnalysis says where to download them), or an ICGEM
        %   series folder that holds the series' .zip as downloaded: the
        %   members of the archives in FOLDER are read too
        %   (shLowLevel.seriesFiles), nothing has to be unpacked.
        %   TS = shSeries.fromFolder([FOLDER1, FOLDER2, ...]) reads one
        %   series from several folders (v12.0.0), e.g. the two ITSG
        %   releases shLowLevel.dataLocation("SeriesFolder") returns:
        %     ts = shSeries.fromFolder(shLowLevel.dataLocation("SeriesFolder"));
        %   An epoch that more than one folder holds is taken from the
        %   FIRST folder of the list and dropped from the others, so the
        %   order of the list says which release wins where they overlap.
        %   Within one folder nothing is dropped, as before.
        %   Outputs
        %     obj        (1 x 1) shSeries   all gfc(.gz) files of the folder(s), epoch-sorted
        %
        %   Options
        %     Pattern ("*.gfc*")  file pattern inside FOLDER
        %     Truncate (NaN)  truncate every field to this degree; NaN
        %         keeps the files' degree
        %
        %   Error identifiers
        %     shSeries:fromFolder:noFiles
        %         FOLDER (or one of the folders) is not a folder, or a
        %         list of folders holds no matching file
        %
        arguments
            folders (1,:) string {mustBeNonempty}
        end
        arguments (Repeating)
            varargin
        end
        opts = shLowLevel.internal.optionsEntry("shSeries_fromFolder", string.empty, varargin);
        for fo = folders
            assert(isfolder(fo), 'shSeries:fromFolder:noFiles', ...
                'Not a folder: %s', fo);
        end
        if isscalar(folders)
            obj = shSeries.read(string(fullfile(char(folders), ...
                char(opts.Pattern))), Truncate = opts.Truncate);
            return
        end
        % several folders (v12.0.0): read each, the first folder wins an epoch
        arr = shCoefficients.empty(0, 1);
        seen = zeros(0, 1);
        for fo = folders
            list = shLowLevel.seriesFiles(fo, Pattern = opts.Pattern);
            list = list(~endsWith(list, ".provenance.json"));
            here = zeros(0, 1);
            for k = 1:numel(list)
                g = shCoefficients.read(list(k));
                if any(seen == g.epoch), continue; end
                if ~isnan(opts.Truncate), g = g.truncate(opts.Truncate); end
                arr(end+1, 1) = g; %#ok<AGROW>
                here(end+1, 1) = g.epoch; %#ok<AGROW>
            end
            seen = [seen; here]; %#ok<AGROW>
        end
        if isempty(arr)
            error('shSeries:fromFolder:noFiles', ...
                'No file matching %s in %s.', opts.Pattern, strjoin(folders, ", "));
        end
        obj = shSeries(arr);
    end
end

methods (Access = private)
    function assertClean(obj, opname)
        if ~all(isfinite(obj.Cs), 'all') || ~all(isfinite(obj.Ss), 'all')
            error('shSeries:stack:nanInSeries', ...
                ['%s requires finite stacks (no NaN or Inf) - fill or drop ' ...
                 'gap epochs first.'], opname);
        end
    end

    function X = flatten(obj)
        Nc = (obj.nmax + 1)^2;
        X = [reshape(obj.Cs, Nc, obj.nEpochs);
             reshape(obj.Ss, Nc, obj.nEpochs)];
    end

    function [Cs, Ss] = unflatten(obj, X)
        Nc = (obj.nmax + 1)^2;
        Cs = reshape(X(1:Nc, :), obj.nmax+1, obj.nmax+1, obj.nEpochs);
        Ss = reshape(X(Nc+1:end, :), obj.nmax+1, obj.nmax+1, obj.nEpochs);
    end
end
end

function obj = fromCoefficientArray(obj, arr)
%FROMCOEFFICIENTARRAY The shSeries constructor's object-array form: stack the
%   epochs of an shCoefficients array, sort them by epoch, merge the tide systems.
T = numel(arr);
nm = arr(1).nmax;
for k = 2:T
    if arr(k).nmax ~= nm
        error('shSeries:shSeries:sizeMismatch', ...
            'All epochs must share nmax (epoch %d has %d, expected %d) - truncate first.', ...
            k, arr(k).nmax, nm);
    end
    if constantsDiffer(arr(1).GM, arr(1).R, arr(k).GM, arr(k).R)
        error('shSeries:shSeries:constantsMismatch', ...
            'GM/R differ within the series (epoch %d).', k);
    end
end
obj.Cs = zeros(nm+1, nm+1, T);
obj.Ss = zeros(nm+1, nm+1, T);
hasSig = all(arrayfun(@(g) ~isempty(g.sigmaC), arr));
if hasSig
    obj.sigmaCs = zeros(nm+1, nm+1, T);
    obj.sigmaSs = zeros(nm+1, nm+1, T);
end
ep = zeros(T,1); nmv = strings(T,1);
for k = 1:T
    obj.Cs(:,:,k) = arr(k).C;
    obj.Ss(:,:,k) = arr(k).S;
    if hasSig
        obj.sigmaCs(:,:,k) = arr(k).sigmaC;
        obj.sigmaSs(:,:,k) = arr(k).sigmaS;
    end
    ep(k) = arr(k).epoch;
    nmv(k) = arr(k).name;
end
[ep, ord] = sortWithNaN(ep);
obj.Cs = obj.Cs(:,:,ord); obj.Ss = obj.Ss(:,:,ord);
if hasSig
    obj.sigmaCs = obj.sigmaCs(:,:,ord);
    obj.sigmaSs = obj.sigmaSs(:,:,ord);
end
obj.epochs = ep;
obj.names = nmv(ord);
obj.GM = arr(1).GM; obj.R = arr(1).R;
obj.productType = arr(1).productType;
obj.tideSystem = "unknown";
for k = 1:T
    [obj.tideSystem, clash] = mergeTideSystem(obj.tideSystem, ...
        arr(k).tideSystem);
    if clash
        error('shSeries:shSeries:tideMismatch', '%s', ...
            tideMismatchText(obj.tideSystem, arr(k).tideSystem, ...
            sprintf('epoch %d', k)));
    end
end
obj.history = sprintf("series from %d shCoefficients (Nmax=%d)", T, nm);
end

function opts = stackDefaults(opts)
%STACKDEFAULTS The shSeries constructor's raw-stack options, with the
%   defaults filled in for those the caller did not give.
arguments
    opts.Ss double = []
    opts.Epochs (:,1) double = []
    opts.GM (1,1) double = 3.986004415e14
    opts.R (1,1) double = 6378136.3
    opts.ProductType (1,1) string = "unknown"
    opts.TideSystem (1,1) string = "unknown"
    opts.Names (:,1) string = string.empty(0,1)
    opts.SigmaCs double = []
    opts.SigmaSs double = []
    opts.History string = string.empty(0,1)
end
end

function obj = fromStacks(obj, in, opts)
%FROMSTACKS The shSeries constructor's raw-stack form: Cs, Ss= and Epochs=,
%   checked, then sorted into ascending epoch order with every stack and name.
obj.Cs = in;
obj.Ss = opts.Ss;
if isempty(obj.Ss) || ~isequal(size(obj.Cs), size(obj.Ss)) ...
        || size(in,1) ~= size(in,2)
    error('shSeries:shSeries:badInput', ...
        'Raw-stack form requires square Cs and matching Ss=... stacks.');
end
T = size(in, 3);
if isempty(opts.Epochs)
    error('shSeries:shSeries:badInput', 'Raw-stack form requires Epochs=...');
end
if numel(opts.Epochs) ~= T
    error('shSeries:shSeries:badInput', 'numel(Epochs) must equal size(Cs,3).');
end
% D-010: sigma stacks and names of another size would be attached to the
% wrong epochs (or, for one sigma stack alone, fail later in at)
if isempty(opts.SigmaCs) ~= isempty(opts.SigmaSs) || (~isempty(opts.SigmaCs) ...
        && (~isequal(size(opts.SigmaCs), size(in)) || ~isequal(size(opts.SigmaSs), size(in))))
    error('shSeries:shSeries:badSigma', ...
        ['SigmaCs and SigmaSs must both be empty or both have the size of Cs ' ...
         '(%s); got %s and %s.'], mat2str(size(in)), mat2str(size(opts.SigmaCs)), ...
        mat2str(size(opts.SigmaSs)));
end
if ~isempty(opts.Names) && numel(opts.Names) ~= T
    error('shSeries:shSeries:badNames', ...
        'Names must be empty or hold one name per layer of Cs (%d); got %d.', ...
        T, numel(opts.Names));
end
obj.GM = opts.GM; obj.R = opts.R;
obj.productType = opts.ProductType;
obj.tideSystem = opts.TideSystem;
obj.names = opts.Names;
obj.sigmaCs = opts.SigmaCs; obj.sigmaSs = opts.SigmaSs;
% epoch-sorted, as the object-array form: every stack with one
% layer per epoch and the names follow the same permutation
% (left untouched when the epochs are already in order)
[ep, ord] = sortWithNaN(opts.Epochs);
obj.epochs = ep;
if ~isequal(ord(:), (1:T)')
    obj.Cs = obj.Cs(:,:,ord); obj.Ss = obj.Ss(:,:,ord);
    if size(obj.sigmaCs, 3) == T && ~isempty(obj.sigmaCs)
        obj.sigmaCs = obj.sigmaCs(:,:,ord);
    end
    if size(obj.sigmaSs, 3) == T && ~isempty(obj.sigmaSs)
        obj.sigmaSs = obj.sigmaSs(:,:,ord);
    end
    if numel(obj.names) == T
        obj.names = obj.names(ord);
    end
end
if isempty(opts.History)
    obj.history = sprintf("series from raw stacks (T=%d)", T);
else
    obj.history = opts.History;
end
end

function y = sincPi(x)
% sin(pi*x)./(pi*x), 1 at x = 0. Base MATLAB: sinc is Signal Processing.
y = ones(size(x));
nz = x ~= 0;
y(nz) = sin(pi * x(nz)) ./ (pi * x(nz));
end

function [Cm, Sm, sc, ss, ep, atten] = modelWindowMean(sub, rg, periods)
%MODELWINDOWMEAN shSeries.mean's Estimator="model": fit the deterministic model
%   about the window centre and integrate it exactly over the window RG.
nPar = 6 + 2 * numel(periods);
if sub.nEpochs < nPar
    error('shSeries:mean:tooFewEpochs', ...
        ['Estimator="model" needs >= %d epochs inside the ' ...
         'window for %d parameters (got %d).'], ...
        nPar, nPar, sub.nEpochs);
end
tm = 0.5 * (rg(1) + rg(2));
D = rg(2) - rg(1);
X = sub.flatten();                          % (2*Nc) x T
[~, ~, coef, A, ~, resVar] = shLowLevel.fitDeterministicModel( ...
    X, sub.epochs, T0 = tm, Periods = periods);
pers = [1, 0.5, periods];
sFac = sincPi(D ./ pers);
u = zeros(1, nPar);                         % integral weights
u(1) = 1;                                   % bias
u(3:2:end) = sFac;                          % cosine terms
Xm = u * coef;                              % 1 x (2*Nc)
q = u / (A.' * A) * u.';                    % cofactor of the mean
rv = resVar;
rv(rv < 0) = 0;                     % NaN (no dof) stays NaN
Xs = sqrt(rv * max(q, 0));
Nc = (sub.nmax + 1)^2; n1 = sub.nmax + 1;
Cm = reshape(Xm(1:Nc), n1, n1);
Sm = reshape(Xm(Nc+1:end), n1, n1);
sc = reshape(Xs(1:Nc), n1, n1);
ss = reshape(Xs(Nc+1:end), n1, n1);
ep = tm;
atten = [pers(:), sFac(:)];
end

function [gia, sigma, giaNote] = giaToSeriesConstants(ts, gia, sigma)
%GIATOSERIESCONSTANTS shSeries.removeGIA: convert the GIA model and its Sigma
%   to the series' GM and R (toReference), with one history note each.
giaNote = strings(0, 1);
if gia.GM ~= ts.GM || gia.R ~= ts.R
    giaNote(end+1) = sprintf(['GIA model rescaled from GM=%.10e, ' ...
        'R=%.4f to GM=%.10e, R=%.4f'], gia.GM, gia.R, ts.GM, ts.R);
    gia = gia.toReference(GM = ts.GM, R = ts.R);
end
if isa(sigma, 'shCoefficients') && ...
        (sigma.GM ~= ts.GM || sigma.R ~= ts.R)
    giaNote(end+1) = sprintf(['GIA Sigma rescaled from GM=%.10e, ' ...
        'R=%.4f to GM=%.10e, R=%.4f'], sigma.GM, sigma.R, ...
        ts.GM, ts.R);
    sigma = sigma.toReference(GM = ts.GM, R = ts.R);
end
end

function [sC, sS] = giaRateSigma(sigma, gia)
%GIARATESIGMA shSeries.removeGIA: the GIA rate 1-sigma, from Sigma= when given
%   (checked against the model's size), else the model's own; [] when neither.
sC = []; sS = [];
if ~isempty(sigma)
    sig = sigma;
    if ~isa(sig, 'shCoefficients')
        error('shSeries:removeGIA:badSigma', ...
            'Sigma must be an shCoefficients of rate uncertainties.');
    end
    if size(sig.C, 1) ~= size(sig.C, 2) || ...
            size(sig.C, 1) ~= size(gia.C, 1)
        error('shSeries:removeGIA:badSigma', ...
            ['Sigma is %dx%d but the GIA model is %dx%d; they must ' ...
             'match.'], size(sig.C, 1), size(sig.C, 2), ...
            size(gia.C, 1), size(gia.C, 2));
    end
    sC = sig.C; sS = sig.S;
elseif ~isempty(gia.sigmaC)
    sC = gia.sigmaC; sS = gia.sigmaS;
end
end

function [out, rC, rS] = addGiaRateSigma(out, sC, sS, t0, emptyBefore)
%ADDGIARATESIGMA shSeries.removeGIA: add sigmaRate * (t - t0) in quadrature to
%   the sigma stacks and record it; RC/RS are the rate sigmas on the series' nmax.
n1 = out.nmax + 1;
rC = zeros(n1); rS = zeros(n1);
if isempty(sC)
    out.history(end+1) = ...
        "GIA rate applied as EXACT - no model sigma was supplied";
else
    ns = min(n1, size(sC, 1));
    rC(1:ns, 1:ns) = sC(1:ns, 1:ns);
    rS(1:ns, 1:ns) = sS(1:ns, 1:ns);
    if emptyBefore
        out.sigmaCs = zeros(n1, n1, out.nEpochs);
        out.sigmaSs = zeros(n1, n1, out.nEpochs);
    end
    for k = 1:out.nEpochs
        dt = out.epochs(k) - t0;
        out.sigmaCs(:, :, k) = sqrt(out.sigmaCs(:, :, k).^2 ...
            + (rC * dt).^2);
        out.sigmaSs(:, :, k) = sqrt(out.sigmaSs(:, :, k).^2 ...
            + (rS * dt).^2);
    end
    if emptyBefore
        out.history(end+1) = ...
            "sigma stacks hold the GIA term ALONE (series had none)";
    else
        out.history(end+1) = ...
            "GIA rate sigma added in quadrature per epoch";
    end
    out.history(end+1) = ...
        "GIA sigma is FULLY CORRELATED across epochs - use " + ...
        "info.rateSigmaC/S for a trend, not the per-epoch stacks";
end
end

function rg = rangeToYears(rg)
% Accept [t1 t2] in decimal years or a 1 x 2 datetime; return 1 x 2 double.
if isdatetime(rg)
    yr = rg.Year;
    j0 = datetime(yr, 1, 1);
    j1 = datetime(yr + 1, 1, 1);
    rg = double(yr) + days(rg - j0) ./ days(j1 - j0);
end
rg = double(rg(:))';
assert(numel(rg) == 2 && all(isfinite(rg)) && rg(2) > rg(1), ...
    'shSeries:range:badRange', ...
    'Range must be [t1 t2] with t2 > t1 (decimal years or datetime).');
end

function info = meanWindowInfo(sub, rg, nTotal, nDropped, estimator, ep, atten)
% Coverage diagnostics for shSeries.mean.
contrib = false(1, sub.nEpochs);
for k = 1:sub.nEpochs
    contrib(k) = any(isfinite(sub.Cs(:,:,k)), 'all') ...
              || any(isfinite(sub.Ss(:,:,k)), 'all');
end
used = sort(sub.epochs(contrib(:) & isfinite(sub.epochs(:))));
info = struct('estimator', estimator, 'range', rg, ...
    'nUsed', numel(used), 'nTotal', nTotal, 'nDropped', nDropped, ...
    'span', [NaN NaN], 'coverage', NaN, 'maxGapYears', NaN, ...
    'centroidOffset', NaN, 'epoch', ep, 'attenuation', atten);
if isempty(used), return, end
info.span = [used(1), used(end)];
info.centroidOffset = mean(used) - 0.5 * (rg(1) + rg(2));
if numel(used) > 1
    dt = median(diff(used));
    info.coverage = min(1, numel(used) * dt / max(rg(2) - rg(1), eps));
    info.maxGapYears = max(diff(used));
end
end

function [t, clash] = mergeTideSystem(ta, tb)
%MERGETIDESYSTEM The common tide system of two operands.
%   CLASH is true when both state a system ("tide_free", "zero_tide",
%   "mean_tide") and they differ: the two C20 differ by the permanent tide
%   (IERS 2010 eq. 6.13, 4.2e-9). "unknown" or "" is compatible with any
%   system; T is the stated one, or "unknown" when neither states one.
na = lower(strtrim(ta)); nb = lower(strtrim(tb));
unknownA = any(na == ["", "unknown"]); unknownB = any(nb == ["", "unknown"]);
clash = ~unknownA && ~unknownB && na ~= nb;
if ~unknownA
    t = ta;
elseif ~unknownB
    t = tb;
else
    t = "unknown";
end
end

function msg = tideMismatchText(ta, tb, what)
%TIDEMISMATCHTEXT The message of every shSeries tideMismatch error.
msg = sprintf(['The tide systems differ: "%s" here, "%s" in %s. Their C20 ' ...
    'differ by the permanent tide (IERS 2010 eq. 6.13); nothing is ' ...
    'converted silently.'], ta, tb, what);
end

function tf = constantsDiffer(GMa, Ra, GMb, Rb)
%CONSTANTSDIFFER The GM/R rule of shCoefficients.checkPair: GM to 1e-12
%   relative (a 7.5e-10 GM difference moves C00 by 7.5e-10, 4.8 mm of
%   geoid, under the exact rescale), R to 1e-9 relative.
tf = abs(GMa - GMb) > 1e-12 * GMa || abs(Ra - Rb) > 1e-9 * Ra;
end

function msg = constantsMismatchText(ts, GMb, Rb, what, fix)
%CONSTANTSMISMATCHTEXT The message of every shSeries constantsMismatch.
msg = sprintf(['GM/R differ: %.10e / %.4f here, %.10e / %.4f in %s. ' ...
    'Nothing is rescaled silently; convert first: %s.'], ts.GM, ts.R, ...
    GMb, Rb, what, fix);
end

function s = differenceSigma(sa, sb)
% sigma of a difference of independent operands; [] means exact
if isempty(sa)
    s = sb;
elseif isempty(sb)
    s = sa;
else
    s = sqrt(sa.^2 + sb.^2);
end
end

function [ep, ord] = sortWithNaN(ep)
% sort by epoch, NaNs kept at the end in original order
[~, ord] = sort(ep);
ep = ep(ord);
end

function data = dataArguments_shSeries(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ss double
    data.Epochs (:,1) double
    data.Names (:,1) string
    data.SigmaCs double
    data.SigmaSs double
    data.History string
end
end

function data = dataArguments_shSeries_climatology(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Weights (:,1) double = []
end
end

function data = dataArguments_shSeries_removeGIA(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Sigma = []
end
end

function data = dataArguments_shSeries_compare(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Names
    data.Tolerance
    data.Basin
    data.Idx
    data.LatDeg
    data.LonDeg
    data.Quantity
    data.kn
    data.Mask
    data.Plot
end
end

function which = leadingArguments_shSeries_select(which)
% The optional positional arguments, as the arguments block declared them.
arguments
    which {mustBeVector(which, "allow-all-empties")} = []
end
end

function data = dataArguments_shSeries_filter(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.NoiseCov double = []
    data.Constraints double = []
end
end

function data = dataArguments_shSeries_basinAverage(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Op struct = struct()
end
end

function data = dataArguments_shSeries_toGrid(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn double = []
    data.hn double = []
end
end

function data = dataArguments_shSeries_kalman(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.ModelSeries
    data.Order
    data.Structure
    data.Shrink
    data.CondFun
    data.Epochs
    data.Tolerance
    data.NoiseCov
    data.Climatology
    data.FitClimatology
    data.Smoother
    data.QC
    data.QCAlpha
    data.StoreCov
    data.SecondSeries
    data.SecondSigma
    data.SecondScale
    data.SecondTolerance
    data.MinOverlap
end
end

function data = dataArguments_shSeries_eof(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.NModes
    data.Center
end
end

function data = dataArguments_shSeries_write(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.FileNames (:,1) string = string.empty(0,1)
end
end

function data = dataArguments_shSeries_gradient(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Quantity
    data.kn
    data.hn
    data.Nmin
    data.Nmax
    data.Height
    data.Surface
    data.SemiMajorAxis
    data.RhoEarth
    data.RhoWater
    data.Mode
    data.Units
    data.MaxMemGB
    data.LatType
    data.Flattening
end
end

function data = dataArguments_shSeries_leakageCorrect(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Filter
    data.kn double = []
    data.Mask
    data.Nmax
    data.Gain
    data.NoiseLevel
    data.ResidualRegion
    data.Tau
    data.MaxIter
    data.Tol
    data.Quiet
    data.Algorithm
end
end

function data = dataArguments_shSeries_leakageDataDriven(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Filter
    data.kn double = []
    data.Mask
    data.Nmax
    data.Variant
    data.Algorithm
end
end

function data = dataArguments_shSeries_poleTideConvert(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.From
    data.To
    data.Mode
    data.SolidCoef
    data.OceanCoefC
    data.OceanCoefS
end
end

function data = dataArguments_shSeries_estimateDegree1(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn
    data.OceanModel
    data.LatDeg
    data.LonDeg
    data.Nmax
end
end

function data = dataArguments_shSeries_combineCenters(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Tolerance
    data.AllowMissing
    data.Robust
    data.MaxIter
    data.Tol
end
end

function region = leadingArguments_shSeries_regionalBasis(region)
% The optional positional arguments, as the arguments block declared them.
arguments
    region = []
end
end

function data = dataArguments_shSeries_regionalBasis(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Nmin
    data.Type
    data.BufferKm
    data.Grid
    data.Level
    data.Kernel
    data.DegreeAmplitude
    data.Threshold
    data.NKeep
    data.CapRadiusKm
    data.kn
    data.Ocean
    data.hn
    data.SeaLevelTol
    data.SeaLevelMaxIter
    data.EigTol
    data.R
    data.OverSample
    data.BasinFile
end
end

function data = dataArguments_shSeries_regionalProcessModel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Order
    data.Shrink
    data.Structure
    data.CondFun
    data.Climatology
    data.QScale
    data.GroundNoise
    data.kn
end
end

function data = dataArguments_shSeries_regionalKalman(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.ModelSeries
    data.Order
    data.Shrink
    data.Structure
    data.CondFun
    data.QScale
    data.QBlocks
    data.EstimateQScale
    data.GroundNoise
    data.kn
    data.Epochs
    data.Tolerance
    data.NoiseCov
    data.Climatology
    data.FitClimatology
    data.Lag
    data.QC
    data.QCAlpha
    data.StoreCov
    data.Background
    data.ProcessCov
    data.StartCov
    data.AddNoiseCov
end
end

function data = dataArguments_shSeries_backgroundErrorCov(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Structure
    data.Split
    data.Shrinkage
    data.RemoveMean
    data.Nmin
    data.Tolerance
    data.Shrink
end
end

function data = dataArguments_shSeries_maternCovariance(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.PracticalRangeKm
    data.Sigma
    data.kn
    data.OverSample
    data.MaxMemGB
end
end

function data = dataArguments_shSeries_basinKernel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.BufferKm
    data.TaperKm
    data.R
    data.OverSample
end
end

function data = dataArguments_shSeries_sensitivityKernel(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Alpha
    data.Noise
    data.FarField
    data.BufferKm
    data.TaperKm
    data.R
    data.OverSample
end
end

function data = dataArguments_shSeries_signalVarianceKaula(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.LRange
end
end

function data = dataArguments_shSeries_basinScaling(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Idx
    data.TYears
    data.PerMonth
end
end

function data = dataArguments_shSeries_buildCondFun(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.kn
    data.Psi0Km
    data.Regions
    data.NLat
    data.NLon
    data.Basis
end
end

function data = dataArguments_shSeries_bridgeGaps(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.RadiusKm
    data.Tolerance
    data.MinOverlap
end
end

function data = dataArguments_shSeries_excitation(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Earth
    data.kn
    data.TN14 = []
    data.Tolerance
    data.Reference
    data.PolarFactor
    data.AxialFactor
    data.DayLength
end
end
