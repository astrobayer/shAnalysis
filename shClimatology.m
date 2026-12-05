classdef shClimatology
%SHCLIMATOLOGY Deterministic climatology of an SH series.
%
%   Bias + trend + annual + semi-annual model per Stokes coefficient,
%   as fitted by shSeries.climatology (least squares or Huber-robust):
%     x(t) = bias + trend*(t-t0) + cosA*cos(2*pi*(t-t0)) + sinA*sin(...)
%                 + cosSA*cos(4*pi*(t-t0)) + sinSA*sin(4*pi*(t-t0))
%                 + sum_k extra cos/sin terms of period p_k  (v2.1)
%   All phases and the bias refer to the reference epoch t0. Extra
%   periods (Periods= option) typically hold the GRACE tidal alias terms
%   S2 (161 d), K2 (3.66 yr), K1 (7.48 yr); access them via periodic(k).
%   Per-coefficient 1-sigma significance from the fit is stored in
%   coefSigma and attached to every component accessor's output, so
%   trend().sigmaC etc. enable significance-masked maps.
%
%   Usage
%     [clim, resid] = ts.climatology(Robust=true);
%     g   = clim.evalAt(2024.5);        % full model field at an epoch
%     tr  = clim.trend;                 % shCoefficients, per year
%     b0  = clim.bias;                  % field at t0
%     [A, lat, lon] = clim.amplitudeMap("annual", -90:90, 0:359, ...
%                        Quantity="ewh", kn=kn);   % pointwise amplitude
%
%   Component accessors return shCoefficients (so the whole toolbox -
%   synthesis, spectra, filtering - applies to them directly).
%
%   Properties (read-only)
%     t0            (1,1) double   reference epoch [decimal years]
%     GM, R, nmax   template constants (nmax dependent, from size(biasC))
%     biasC, biasS  (nmax+1 x nmax+1) double  the field at t0, C(n+1, m+1)
%                   layout like every component below
%     trendC, trendS  (nmax+1 x nmax+1) double  trend [1/yr]
%     cosAnnC, cosAnnS, sinAnnC, sinAnnS  (nmax+1 x nmax+1) double  annual
%                   cos/sin terms, phase relative to t0
%     cosSemiC, cosSemiS, sinSemiC, sinSemiS  (nmax+1 x nmax+1) double
%                   semi-annual cos/sin terms, phase relative to t0
%     periods       (1 x K) double  the extra periods [yr]; empty without
%                   Periods=
%     extraCosC, extraCosS, extraSinC, extraSinS  (nmax+1 x nmax+1 x K)
%                   double  cos/sin terms of the extra periods, page k
%                   for periods(k); [] when K = 0
%     coefSigma     ((6+2K) x 2*Nc) double  1-sigma of every fitted
%                   coefficient, Nc = (nmax+1)^2; [] when the fit gave
%                   none. Rows: 1 bias, 2 trend, 3 annual cos, 4 annual
%                   sin, 5 semi-annual cos, 6 semi-annual sin, then 5+2k
%                   cos and 6+2k sin of periods(k). Columns: C(:) in 1:Nc,
%                   S(:) in Nc+1:2*Nc
%     history       string column
%
%   See also shSeries, shCoefficients.
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

properties (SetAccess = private)
    t0 (1,1) double = NaN
    GM (1,1) double = 3.986004415e14
    R (1,1) double = 6378136.3
    biasC double
    biasS double
    trendC double
    trendS double
    cosAnnC double
    cosAnnS double
    sinAnnC double
    sinAnnS double
    cosSemiC double
    cosSemiS double
    sinSemiC double
    sinSemiS double
    periods (1,:) double = double.empty(1,0)   % extra periods [yr] (v2.1)
    extraCosC double = []    % n1 x n1 x K stacks for the extra periods
    extraCosS double = []
    extraSinC double = []
    extraSinS double = []
    coefSigma double = []    % (6+2K) x 2*Nc per-coefficient 1-sigma (v2.1)
    history string = string.empty(0,1)
end

properties (Dependent)
    nmax
end

methods
    function obj = set.history(obj, h)
        % normalize to a string column: scalar-seeded (end+1) growth
        % otherwise produces rows and breaks vertcat chains (v2.2 fix)
        h = string(h);                       % chars -> scalar string first
        obj.history = h(:);
    end

    function n = get.nmax(obj), n = size(obj.biasC, 1) - 1; end

    function obj = withNote(obj, txt)
        %WITHNOTE Append a provenance note to the history (v2.2).
        %   OBJ = clim.withNote(TXT) - the only supported way to annotate
        %   from outside the class (history is SetAccess=private).
        %   Inputs
        %     txt  free-text provenance note appended to the history
        %
        %   Outputs
        %     obj        (1 x 1) shClimatology   copy with the note appended to its history
        %
        arguments
            obj
            txt {mustBeTextScalar}
        end
        obj.history(end+1) = string(txt);
    end

    function out = removeGIA(obj, gia)
        %REMOVEGIA Subtract a GIA rate model from the fitted trend.
        %   OUT = clim.removeGIA(GIA): GIA is an shCoefficients holding
        %   RATE coefficients [1/yr] (user-supplied model file via
        %   shCoefficients.read). Only trendC/trendS change; trend sigmas
        %   are kept - the model is treated as exact here. To carry a GIA
        %   model's own sigma, correct the series before the fit with
        %   ts.removeGIA(GIA, Sigma = SIG) (v5.2.0), or add its rate sigma
        %   to the trend sigma. GIA model spread often dominates regional
        %   trend error budgets - compare several models.
        %   Inputs
        %     gia  (1,1) shCoefficients GIA rate field [1/yr] removed from
        %          the trend component (read a model file with
        %          shCoefficients.read first)
        %
        %   Outputs
        %     out  (1,1) shClimatology  copy with the GIA trend removed from the
        %          trend component; history appended
        %
        %   A GIA model with other GM or R than the climatology is first
        %   converted to its GM and R with gia.toReference, exactly, and
        %   the history records it (the GravIS ICE-6G_D file carries
        %   R = 6378136.46).
        %
        arguments
            obj
            gia (1,1) shCoefficients
        end
        note = strings(0, 1);
        if gia.GM ~= obj.GM || gia.R ~= obj.R
            note = sprintf(['GIA model rescaled from GM=%.10e, R=%.4f to ' ...
                'GM=%.10e, R=%.4f'], gia.GM, gia.R, obj.GM, obj.R);
            gia = gia.toReference(GM = obj.GM, R = obj.R);
        end
        n1 = obj.nmax + 1;
        nc = min(n1, size(gia.C, 1));
        out = obj;
        if ~isempty(note), out.history(end+1) = note; end
        out.trendC(1:nc, 1:nc) = obj.trendC(1:nc, 1:nc) - gia.C(1:nc, 1:nc);
        out.trendS(1:nc, 1:nc) = obj.trendS(1:nc, 1:nc) - gia.S(1:nc, 1:nc);
        out.history(end+1) = sprintf( ...
            "GIA removed from trend (model nmax=%d, treated exact)", nc - 1);
    end

    function g = evalAt(obj, epoch)
        %EVALAT Evaluate the full climatology at an epoch -> shCoefficients.
        %   G = clim.evalAt(EPOCH) sums every fitted component at EPOCH. The
        %   name is shCoefficients.evalAt's; it replaces eval (10.6.0), which
        %   shadowed MATLAB's built-in.
        %
        %   Inputs
        %     epoch  (1,1) double  decimal year, on the scale of t0 (a
        %            monthly epoch is mid-month); any instant may be given
        %   Outputs
        %     g          (1 x 1) shCoefficients   model field evaluated at the epoch
        %
        %   Example
        %     clim = ts.climatology();
        %     g = clim.evalAt(2024.5);      % the model field in mid-2024
        %
        arguments
            obj
            epoch (1,1) double
        end
        dt = epoch - obj.t0;
        ca = cos(2*pi*dt); sa = sin(2*pi*dt);
        cs = cos(4*pi*dt); ss = sin(4*pi*dt);
        C = obj.biasC + obj.trendC*dt + obj.cosAnnC*ca + obj.sinAnnC*sa ...
            + obj.cosSemiC*cs + obj.sinSemiC*ss;
        S = obj.biasS + obj.trendS*dt + obj.cosAnnS*ca + obj.sinAnnS*sa ...
            + obj.cosSemiS*cs + obj.sinSemiS*ss;
        for k = 1:numel(obj.periods)
            cp = cos(2*pi*dt/obj.periods(k));
            sp = sin(2*pi*dt/obj.periods(k));
            C = C + obj.extraCosC(:,:,k)*cp + obj.extraSinC(:,:,k)*sp;
            S = S + obj.extraCosS(:,:,k)*cp + obj.extraSinS(:,:,k)*sp;
        end
        g = shCoefficients(C, S, GM = obj.GM, R = obj.R, Epoch = epoch, ...
            ProductType = "climatology", Name = "climatology", ...
            History = [obj.history; sprintf("evaluated at %.4f", epoch)]);
    end

    function g = eval(obj, epoch)
        %EVAL DEPRECATED since 10.6.0: use evalAt; removed in 11.0.0.
        %   G = clim.eval(EPOCH) warns and returns clim.evalAt(EPOCH), the
        %   identical field.
        %
        %   Inputs
        %     epoch  (1,1) double  decimal year, as for evalAt
        %   Outputs
        %     g          (1 x 1) shCoefficients   model field evaluated at the epoch
        %
        %   Error identifiers
        %     shClimatology:eval:deprecatedName
        %         warning - eval was called; it returns evalAt's result,
        %         and evalAt replaces it
        %
        arguments
            obj
            epoch (1,1) double
        end
        warning('shClimatology:eval:deprecatedName', ...
            ['eval is deprecated since 10.6.0 and will be removed in ' ...
             '11.0.0; call evalAt instead.']);
        g = obj.evalAt(epoch);
    end

    function g = bias(obj)
        %BIAS Field at the reference epoch t0.
        %   Outputs
        %     g          (1 x 1) shCoefficients   bias component with sigmas
        %
        g = obj.component(obj.biasC, obj.biasS, "climatology bias (at t0)", 1);
    end

    function g = trend(obj)
        %TREND Linear trend field, units of the coefficients per year.
        %   Outputs
        %     g          (1 x 1) shCoefficients   trend component [units/yr] with sigmas
        %
        g = obj.component(obj.trendC, obj.trendS, "climatology trend [1/yr]", 2);
    end

    function g = cosAnnual(obj)
        %COSANNUAL Cosine annual component (sigmas attached).
        %   Outputs
        %     g          (1 x 1) shCoefficients   cosine annual component
        %
        g = obj.component(obj.cosAnnC, obj.cosAnnS, "annual cos component", 3);
    end
    function g = sinAnnual(obj)
        %SINANNUAL Sine annual component (sigmas attached).
        %   Outputs
        %     g          (1 x 1) shCoefficients   sine annual component
        %
        g = obj.component(obj.sinAnnC, obj.sinAnnS, "annual sin component", 4);
    end
    function g = cosSemiannual(obj)
        %COSSEMIANNUAL Cosine semiannual component (sigmas attached).
        %   Outputs
        %     g          (1 x 1) shCoefficients   cosine semiannual component
        %
        g = obj.component(obj.cosSemiC, obj.cosSemiS, ...
            "semi-annual cos component", 5);
    end
    function g = sinSemiannual(obj)
        %SINSEMIANNUAL Sine semiannual component (sigmas attached).
        %   Outputs
        %     g          (1 x 1) shCoefficients   sine semiannual component
        %
        g = obj.component(obj.sinSemiC, obj.sinSemiS, ...
            "semi-annual sin component", 6);
    end

    function [gc, gs] = periodic(obj, k)
        %PERIODIC Cos/sin components of the k-th extra period (v2.1).
        %   [GC, GS] = clim.periodic(K) returns shCoefficients for the
        %   cos and sin terms of period obj.periods(K) [yr] - e.g. the
        %   S2/K2/K1 tidal alias terms when fitted via
        %   ts.climatology(Periods=[161/365.25, 3.66, 7.48]).
        %   Inputs
        %     k  index into obj.periods, the EXTRA periods only (1 = the
        %        first entry of Periods=); annual and semi-annual have
        %        their own accessors (cosAnnual, sinSemiannual, ...)
        %
        %   Outputs
        %     gc         (1 x 1) shCoefficients   cosine component of the k-th extra period
        %     gs         (1 x 1) shCoefficients   sine component
        %
        %   Error identifiers
        %     shClimatology:periodic:badIndex
        %         k exceeds the number of stored extra periods
        %
        arguments
            obj
            k (1,1) double {mustBeInteger, mustBePositive}
        end
        if k > numel(obj.periods)
            error('shClimatology:periodic:badIndex', ...
                'Only %d extra periods are stored.', numel(obj.periods));
        end
        lbl = sprintf("period %.6g yr", obj.periods(k));
        gc = obj.component(obj.extraCosC(:,:,k), obj.extraCosS(:,:,k), ...
            lbl + " cos", 5 + 2*k);
        gs = obj.component(obj.extraSinC(:,:,k), obj.extraSinS(:,:,k), ...
            lbl + " sin", 6 + 2*k);
    end

    function [A, lat, lon, phase] = amplitudeMap(obj, which, latDeg, lonDeg, opts)
        %AMPLITUDEMAP Pointwise seasonal amplitude (and phase) map.
        %   [A, LAT, LON, PHASE] = clim.amplitudeMap(WHICH, LATDEG, LONDEG)
        %   [A, LAT, LON, PHASE] = clim.amplitudeMap(..., Quantity = Q, kn = KN)
        %   synthesizes the cos and sin component fields of the harmonic
        %   WHICH and combines them pointwise:
        %       A     = sqrt(fc.^2 + fs.^2)
        %       PHASE = atan2(fs, fc)   [rad, relative to t0]
        %   (amplitude of a harmonic is NOT a linear functional of the
        %   coefficients, so it must be formed in the space domain).
        %
        %   Inputs
        %     which   (1,1) string | double  "annual" | "semiannual" | k, an
        %             index into clim.periods (the extra periods only)
        %     latDeg  (1 x nlat) double  geocentric latitudes [deg]
        %     lonDeg  (1 x nlon) double  longitudes [deg]
        %   Outputs
        %     A          (nlat x nlon) double   amplitude of the harmonic in the requested quantity
        %     lat        (1 x nlat) double   latitudes [deg], geocentric
        %     lon        (1 x nlon) double   longitudes [deg]
        %     phase      (nlat x nlon) double   phase [rad] of the harmonic
        %
        %   Options
        %     Quantity ("geoid")  the quantity synthesized, as in
        %         shCoefficients.synthesis
        %     kn ([])  load Love numbers (user-supplied; required by the
        %         mass quantities)
        %
        %   Error identifiers
        %     shClimatology:amplitudeMap:badInput
        %         WHICH is not "annual", "semiannual" or an extra-period index
        %
        arguments
            obj
            which (1,1)   % "annual" | "semiannual" | integer k (extra period)
            latDeg (1,:) double
            lonDeg (1,:) double
            opts.Quantity (1,1) string = "geoid"
            opts.kn double = []
        end
        if isnumeric(which)
            [gc, gs] = obj.periodic(which);
        elseif string(which) == "annual"
            gc = obj.cosAnnual; gs = obj.sinAnnual;
        elseif string(which) == "semiannual"
            gc = obj.cosSemiannual; gs = obj.sinSemiannual;
        else
            error('shClimatology:amplitudeMap:badInput', ...
                'which must be "annual", "semiannual" or an extra-period index.');
        end
        args = {latDeg, lonDeg, 'Quantity', opts.Quantity};
        if ~isempty(opts.kn), args = [args, {'kn', opts.kn}]; end
        [fc, lat, lon] = gc.synthesis(args{:});
        fs = gs.synthesis(args{:});
        A = sqrt(fc.^2 + fs.^2);
        phase = atan2(fs, fc);
    end

    function disp(obj)
        %DISP Compact display: fitted components, reference epoch, note.
        %   disp(CLIM) prints the maximum degree and the reference epoch
        %   t0, the list of fitted components (bias, trend, annual and
        %   semi-annual cosine/sine - a fixed line; extra Periods are
        %   not listed, read obj.periods for them) and the processing
        %   history including the GIA note. Called
        %   automatically when an shClimatology object is shown without
        %   a semicolon.
        %
        %   Inputs
        %     obj  (1,1) shClimatology  the fitted model to display
        %   Outputs
        %     none - the summary is written to the command window
        %
        %   Example
        %     clim = ts.climatology();
        %     disp(clim)
        %
        %   Developed by Matthias Weigelt with the help of Claude (Fable 5).
        fprintf('  shClimatology: nmax=%d | t0=%.4f\n', obj.nmax, obj.t0);
        fprintf('    components: bias, trend, annual (cos/sin), semi-annual (cos/sin)\n');
        fprintf('    history:\n');
        fprintf('      %s\n', obj.history);
    end
end

methods (Static)
    function obj = fromCoef(coef, t0, series, opts)
        %FROMCOEF Build from shLowLevel.fitDeterministicModel output (internal).
        %   OBJ = shClimatology.fromCoef(COEF, T0, SERIES, Periods=[],
        %   CoefSigma=[]) with COEF (6+2K) x (2*Nc) over the flattened
        %   [C(:); S(:)] stack of SERIES; rows 7:end are the cos/sin
        %   pairs of the K extra Periods [yr].
        %   Inputs
    %     coef   ((6+2K) x 2*Nc) fitted component coefficients over the
    %            flattened [C(:); S(:)] stack, Nc = (nmax+1)^2
    %     t0     (1 x 1) reference epoch of the fit [decimal years]
    %     series (1 x 1) shSeries the fit came from (history carrier)
    %   Options
    %     Periods (double.empty(1,0))  (1 x K2) extra harmonic periods [yr]
    %     CoefSigma ([])    1-sigma uncertainties of coef, same layout
    %
    %   Outputs
        %     obj        (1 x 1) shClimatology   rebuilt from a coefficient table with the
        %                series' layout
        %
        %   Error identifiers
        %     shClimatology:fromCoef:badInput
        %         coef does not have 6 + 2*numel(Periods) rows
        %
        arguments
            coef double
            t0 (1,1) double
            series (1,1) shSeries
            opts.Periods (1,:) double = double.empty(1,0)
            opts.CoefSigma double = []
        end
        K = numel(opts.Periods);
        assert(size(coef,1) == 6 + 2*K, 'shClimatology:fromCoef:badInput', ...
            'coef must have %d rows for %d extra periods.', 6+2*K, K);
        n1 = series.nmax + 1;
        Nc = n1^2;
        obj = shClimatology();
        obj.t0 = t0; obj.GM = series.GM; obj.R = series.R;
        names = {'bias','trend','cosAnn','sinAnn','cosSemi','sinSemi'};
        for r = 1:6
            obj.([names{r} 'C']) = reshape(coef(r, 1:Nc),      n1, n1);
            obj.([names{r} 'S']) = reshape(coef(r, Nc+1:end),  n1, n1);
        end
        obj.periods = opts.Periods;
        if K > 0
            obj.extraCosC = zeros(n1, n1, K); obj.extraCosS = zeros(n1, n1, K);
            obj.extraSinC = zeros(n1, n1, K); obj.extraSinS = zeros(n1, n1, K);
            for k = 1:K
                rc = 5 + 2*k; rs = 6 + 2*k;
                obj.extraCosC(:,:,k) = reshape(coef(rc, 1:Nc),     n1, n1);
                obj.extraCosS(:,:,k) = reshape(coef(rc, Nc+1:end), n1, n1);
                obj.extraSinC(:,:,k) = reshape(coef(rs, 1:Nc),     n1, n1);
                obj.extraSinS(:,:,k) = reshape(coef(rs, Nc+1:end), n1, n1);
            end
        end
        obj.coefSigma = opts.CoefSigma;
        obj.history = [series.history; ...
            sprintf("climatology fitted (t0=%.4f, T=%d epochs, %d extra periods)", ...
                t0, series.nEpochs, K)];
    end
end

methods (Access = private)
    function g = component(obj, C, S, label, row)
        %COMPONENT One fitted component as an shCoefficients, its 1-sigma taken
        %   from row ROW of coefSigma (the row layout of the class help).
        args = {'GM', obj.GM, 'R', obj.R, 'Epoch', obj.t0, ...
            'ProductType', "climatology", 'Name', label, ...
            'History', [obj.history; label]};
        if ~isempty(obj.coefSigma)
            n1 = obj.nmax + 1; Nc = n1^2;
            sC = reshape(obj.coefSigma(row, 1:Nc),     n1, n1);
            sS = reshape(obj.coefSigma(row, Nc+1:end), n1, n1);
            args = [args, {'SigmaC', sC, 'SigmaS', sS}];
        end
        g = shCoefficients(C, S, args{:});
    end
end
end
