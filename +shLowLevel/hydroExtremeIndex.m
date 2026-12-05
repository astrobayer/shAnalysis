function [Z, info] = hydroExtremeIndex(X, epochs, opts)
%HYDROEXTREMEINDEX Flood/drought indices per grid cell or basin.
%
%   [Z, INFO] = shLowLevel.hydroExtremeIndex(X, EPOCHS) turns a TWS
%   anomaly stack (grid cells, basin series, or a single series) into
%   a standardized hydrological-extreme index. Three published methods
%   (Method=):
%
%   "DSI" (default) - GRACE Drought Severity Index (Zhao et al. 2017):
%       Z_{i,j} = (TWSA_{i,j} - mean_j) / sigma_j per CALENDAR month j
%       - dimensionless, detects drought AND abnormally wet states;
%       validated in the literature against USDM, PDSI, SPEI, NDVI,
%       soil moisture and in-situ groundwater. INFO.category returns
%       the 11-class USDM-style labels (D4..W4).
%   "WSDI" - standardized water storage deficit (Sinha et al. 2017):
%       the climatology-deviation series standardized as one
%       population (not per month).
%   "StorageDeficit" - the Reager & Famiglietti (2009) flood
%       PREDISPOSITION: Sdef(t) = max(X(1..t-1)) - X(t-1), the water
%       the store can still take before reaching its historical
%       maximum - CAUSAL (uses only the past), >= 0, exactly 0 at a
%       running maximum. Small Sdef = saturated basin = flood-prone.
%       With PrecipGrid= the full Flood Potential Index is formed:
%       FPA = P - Sdef, FPI = FPA / max(FPA) per cell (Reager &
%       Famiglietti 2009); without precipitation this function
%       deliberately does NOT call the result FPI.
%
%   Detrend policy, quantified by the Python pre-validation: with a
%   0.5 cm/yr trend (GIA, anthropogenic depletion) a planted
%   exceptional-drought month weakens from -2.41 to -1.44 - OUT of
%   its category - and 45% of the late decade turns spuriously "wet".
%   Detrend = "linear" is therefore the default for DSI/WSDI. For
%   StorageDeficit the Reager original uses NO detrending (the
%   capacity notion is physical); default "none" there, overridable.
%
%   EPOCHS. The monthly climatology of DSI and WSDI bins by calendar
%   month, taken from the decimal year under the toolbox convention
%   (year + days since 1 January / days in the year). Monthly epochs
%   must be mid-month decimal years: in a monthly series (median spacing
%   >= 20 days) an epoch within 0.01 d (14.4 min) of a month boundary -
%   a month start such as 1 March 00:00 - is refused (notMidMonth), as
%   it does not say which month it stands for. The rule is no tighter
%   because real monthly epochs are not: the 309 distinct GRACE/GRACE-FO
%   GSM file-name epochs of the data pool (parseGraceFilename) lie up to
%   15.0 d from their calendar mid-month and 0.5 d from a month
%   boundary, the 768 TN-13 epochs up to 15.48 d and 0.0205 d (29.5 min).
%   All of them are accepted, the closest with a margin of 2.05x.
%   Daily data on Climatology = "monthly" are binned the same way and
%   not refused; StorageDeficit does not bin by month.
%
%   GAPS. A NaN or Inf value is a gap, and Z is NaN there. A cell with
%   gaps is detrended on its finite epochs (a cell with fewer than 2
%   stays NaN), and its climatology and sigma use its finite epochs:
%   per calendar month, where fewer than MinYears finite epochs make
%   that month NaN for the cell, or per DOY. One gap epoch blanks only
%   itself. Cells without gaps take the plain path.
%
%   Inputs
%     X       (nLat x nLon x T | K x T | T x 1) double  TWS anomalies
%             [any unit]; grids as from twsChain, basins from
%             shSeries.basinAverage
%     epochs  (T x 1) double  decimal years, mid-month for monthly data
%
%   Options
%     Method ("DSI")      "DSI" | "WSDI" | "StorageDeficit"
%     Mode (unset)        DEPRECATED since 10.6.0: use Method; removed in 11.0.0.
%     Detrend ("default") "linear" | "none" | "default"; "default"
%                         resolves to "linear" for DSI/WSDI and to
%                         "none" for StorageDeficit (the physical
%                         Reager convention)
%     Sigma ("std")       "std" | "robust" (1.4826 * MAD - one bad
%                         month corrupts std by 6x, MAD by nothing:
%                         measured in the pre-validation)
%     MinYears (5)        (1 x 1) calendar months sampled by fewer
%                         years get NaN and a warning, never a
%                         quietly unstable sigma
%     PrecipGrid ([])     same shape as X [same unit]: enables the
%                         full FPI in StorageDeficit mode
%     Climatology ("auto") "monthly" | "doy" | "auto" (daily data -
%                         median epoch spacing < 20 days - selects
%                         "doy"). The DOY mode is stage 2: daily
%                         Kalman solutions (<dataFolder>/series/itsg/daily)
%                         track short-lived floods that monthly
%                         solutions miss (Gouweleeuw et al. 2018,
%                         Ganges-Brahmaputra). Two-stage construction,
%                         Python-prevalidated: climatology per EXACT
%                         day-of-year, sigma from the RESIDUALS in a
%                         circular +-WindowDays/2 window (wraps
%                         Dec-Jan) with the sqrt(n/(n-1)) correction
%                         for the estimated-mean variance loss -
%                         window sigma on raw values leaks seasonality
%                         (measured: 1.99 instead of 1.5 at W=31)
%     WindowDays (31)     (1 x 1) circular DOY window width [days]
%
%   Outputs
%     Z    same shape as X  the index (DSI/WSDI z-scores; Sdef in the
%          unit of X; FPI dimensionless in [-inf, 1] when PrecipGrid)
%     info (1 x 1) struct  mode, detrended, clim (cells x 12, or
%          cells x 365 in DOY mode; DSI/WSDI), sigma (same shape as
%          clim), trendPerYr, category (same shape as Z, double
%          -5..+5, NaN where Z is NaN; DSI and WSDI, from their own Z;
%          edges [-2 -1.6 -1.3 -0.8 -0.5 .5 .8 1.3 1.6 2]),
%          categoryNames (11 x 1 string, "D4".."W4"), nPerMonth
%          (12 x 1, or 365 x 1 in DOY mode). StorageDeficit returns
%          mode ("StorageDeficit" or "FPI"), detrended, trendPerYr
%          and note only
%
%   Example
%     B = ts.toGrid(-89.5:89.5, 0.5:359.5, Quantity = "ewh", kn = kn);
%     [Z, inf1] = shLowLevel.hydroExtremeIndex(B.Z, ts.epochs);
%     imagesc(inf1.category(:, :, end))    % current drought map
%
%   Error identifiers
%     shLowLevel:hydroExtremeIndex:badSize     epochs vs X mismatch
%     shLowLevel:hydroExtremeIndex:badPrecip   PrecipGrid shape/mode
%     shLowLevel:hydroExtremeIndex:shortMonths warning: a calendar month
%                                              has too few epochs
%     shLowLevel:hydroExtremeIndex:notMidMonth a monthly epoch lies on a
%                                              month boundary
%     shLowLevel:hydroExtremeIndex:deprecatedName
%                                              warning: Mode was given;
%                                              its value is used as
%                                              Method, which replaces it
%
%   References: Zhao, A, Velicogna, Kimball (2017) J Hydrometeorol 18;
%   Reager & Famiglietti (2009) GRL 36, L23402; Reager, Thomas,
%   Famiglietti (2014) Nature Geosci 7; Sinha et al. (2017).
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-13 (v3.14.0).
arguments
    X double
    epochs (:,1) double
    opts.Method (1,1) string ...
        {mustBeMember(opts.Method, ["DSI", "WSDI", "StorageDeficit"])} = "DSI"
    opts.Detrend (1,1) string ...
        {mustBeMember(opts.Detrend, ["linear", "none", "default"])} = "default"
    opts.Sigma (1,1) string ...
        {mustBeMember(opts.Sigma, ["std", "robust"])} = "std"
    opts.MinYears (1,1) double {mustBePositive} = 5
    opts.PrecipGrid double = []
    opts.Climatology (1,1) string ...
        {mustBeMember(opts.Climatology, ["auto", "monthly", "doy"])} = "auto"
    opts.WindowDays (1,1) double {mustBePositive} = 31
    opts.Mode (1,1) string ...
        {mustBeMember(opts.Mode, ["DSI", "WSDI", "StorageDeficit"])}
end
if isfield(opts, 'Mode')
    warning('shLowLevel:hydroExtremeIndex:deprecatedName', ...
        ['Mode is deprecated since 10.6.0 and will be removed in 11.0.0; ' ...
         'pass Method instead.']);
    opts.Method = opts.Mode;
end
T = numel(epochs);
sz = size(X);
if sz(end) ~= T && ~(isvector(X) && numel(X) == T)
    error('shLowLevel:hydroExtremeIndex:badSize', ...
        'last dimension of X (%d) must match epochs (%d).', sz(end), T);
end
if isvector(X), X = reshape(X, 1, T); sz = size(X); end
Q = prod(sz(1:end-1));
Xm = reshape(X, Q, T);                       % cells x time
if opts.Detrend == "default"
    if opts.Method == "StorageDeficit", opts.Detrend = "none";
    else, opts.Detrend = "linear"; end
end
% gaps: a non-finite value is a gap (NaN); cells holding one take the
% gap-aware path below, all other cells the plain one
fin = isfinite(Xm);
gapRow = ~all(fin, 2);
Xm(~fin) = NaN;
% ---- detrend
trendPerYr = zeros(Q, 1);
Xa = Xm;
if opts.Detrend == "linear"
    [Xa, trendPerYr] = linearDetrend(Xm, fin, gapRow, epochs);
end
useDoy = opts.Climatology == "doy" || (opts.Climatology == "auto" ...
    && median(diff(sort(epochs))) < 20 / 365.25);
[mo, dBound] = calendarMonth(epochs);
if opts.Method ~= "StorageDeficit" && ~useDoy && ...
        median(diff(sort(epochs))) >= 20 / 365.25 && any(dBound < 0.01)
    kb = find(dBound < 0.01, 1);
    error('shLowLevel:hydroExtremeIndex:notMidMonth', ...
        ['Epoch %.6f lies %.3g d from a month boundary: monthly epochs ' ...
         'must be mid-month decimal years, not month starts.'], ...
        epochs(kb), dBound(kb));
end
switch opts.Method
    case {"DSI", "WSDI"}
        if useDoy
            % stage 2: per-DOY climatology, window sigma on RESIDUALS
            [clim, sig, nPerMonth, Za] = doyClimatology(Xa, gapRow, epochs, opts);
        else
            [clim, sig, nPerMonth, Za] = monthlyClimatology(Xa, gapRow, mo, opts);
        end
        if any(nPerMonth < opts.MinYears)
            warning('shLowLevel:hydroExtremeIndex:shortMonths', ...
                '%d climatology group(s) sampled by fewer than %d years - NaN there.', ...
                nnz(nPerMonth < opts.MinYears), opts.MinYears);
        end
        if opts.Method == "WSDI"
            % Sinha: standardize the deficit series as one population
            if useDoy
                D = Xa - clim(:, min(365, 1 + floor(mod(epochs, 1) * 365.25)));
            else
                D = Xa - clim(:, mo);
            end
            Za = (D - mean(D, 2, 'omitnan')) ./ std(D, 0, 2, 'omitnan');
        end
        Z = reshape(Za, sz);
        edges = [-inf -2 -1.6 -1.3 -0.8 -0.5 0.5 0.8 1.3 1.6 2 inf];
        % -5..+5, NaN where Z is NaN (a calendar month below MinYears):
        % before v5.23.1 this was int8, which turned discretize's NaN
        % into 0 and the category into -6, outside every class
        cat = discretize(Za, edges) - 6;
        info = struct('mode', opts.Method, 'detrended', opts.Detrend, ...
            'clim', clim, 'sigma', sig, 'trendPerYr', trendPerYr, ...
            'category', reshape(cat, sz), ...
            'categoryNames', ["D4";"D3";"D2";"D1";"D0";"normal"; ...
                "W0";"W1";"W2";"W3";"W4"], ...
            'nPerMonth', nPerMonth);
    case "StorageDeficit"
        [Z, what] = storageDeficit(Xa, opts.PrecipGrid, sz);
        info = struct('mode', what, 'detrended', opts.Detrend, ...
            'trendPerYr', trendPerYr, 'note', ...
            "Sdef is causal (past-only), >= 0, exactly 0 at a running maximum");
end
end

function [Xa, trendPerYr] = linearDetrend(Xm, fin, gapRow, epochs)
%LINEARDETREND Remove a per-cell linear trend from XM (cells x time); a cell
%   with gaps is fitted on its finite epochs (>= 2), else it stays NaN.
T = numel(epochs);
A = [ones(T, 1), epochs - mean(epochs)];
co = A \ Xm';                            % 2 x Q
Xa = Xm - (A * co)';
trendPerYr = co(2, :)';
% a cell with gaps is fitted on its finite epochs (>= 2), one solve
% per gap pattern; with fewer it stays NaN
gr = find(gapRow & sum(fin, 2) >= 2);
if ~isempty(gr)
    [pat, ~, gid] = unique(fin(gr, :), 'rows');
    for k = 1:size(pat, 1)
        rk = gr(gid == k); f = pat(k, :)';
        ck = A(f, :) \ Xm(rk, f)';
        Xa(rk, :) = Xm(rk, :) - (A * ck)';
        trendPerYr(rk) = ck(2, :)';
    end
end
end

function [Z, what] = storageDeficit(Xa, precip, sz)
%STORAGEDEFICIT The causal storage deficit of XA (cells x time) below its
%   running maximum, or with PRECIP the flood potential index (Reager 2009).
[Q, T] = size(Xa);
runMax = cummax(Xa, 2);
Sdef = [nan(Q, 1), runMax(:, 1:end-1) - Xa(:, 1:end-1)];
if ~isempty(precip)
    P = reshape(precip, [], T);
    if size(P, 1) ~= Q
        error('shLowLevel:hydroExtremeIndex:badPrecip', ...
            'PrecipGrid must match X in shape.');
    end
    FPA = P - Sdef;
    Z = reshape(FPA ./ max(FPA, [], 2), sz);   % Reager 2009
    what = "FPI";
else
    Z = reshape(Sdef, sz);
    what = "StorageDeficit";
end
end

function [clim, sig, nPerDoy, Za] = doyClimatology(Xa, gapRow, epochs, opts)
%DOYCLIMATOLOGY Per-day-of-year climatology of the detrended XA (cells x time)
%   and the circular-window sigma of its residuals; ZA the standardized anomaly.
Q = size(Xa, 1);
doy = min(365, 1 + floor(mod(epochs, 1) * 365.25));
clim = nan(Q, 365); sig = nan(Q, 365);
nPerDoy = zeros(365, 1);
for d = 1:365
    sD = doy == d;
    nPerDoy(d) = nnz(sD);
    if any(sD)
        clim(:, d) = mean(Xa(:, sD), 2);
        clim(gapRow, d) = mean(Xa(gapRow, sD), 2, 'omitnan');
    end
end
resid = Xa - clim(:, doy);
half = floor(opts.WindowDays / 2);
for d = 1:365
    dist = min(abs(doy - d), 365 - abs(doy - d));
    sW = dist <= half;
    n = max(2, nPerDoy(d));
    corr = sqrt(n / (n - 1));       % estimated-mean loss
    if nPerDoy(d) < opts.MinYears, continue, end
    V = resid(:, sW);
    if opts.Sigma == "robust"
        sig(:, d) = corr * 1.4826 * ...
            median(abs(V - median(V, 2)), 2);
    else
        sig(:, d) = corr * std(V, 0, 2);
    end
    if any(gapRow)
        sig(gapRow, d) = corr * gapSigma(V(gapRow, :), opts.Sigma);
    end
end
Za = resid ./ sig(:, doy);
end

function [clim, sig, nPerMonth, Za] = monthlyClimatology(Xa, gapRow, mo, opts)
%MONTHLYCLIMATOLOGY Per-calendar-month climatology and sigma of the detrended XA
%   (cells x time), NaN below MinYears; ZA the standardized anomaly.
[Q, T] = size(Xa);
clim = nan(Q, 12); sig = nan(Q, 12); nPerMonth = zeros(12, 1);
Za = nan(Q, T);
for j = 1:12
    s = mo == j;
    nPerMonth(j) = nnz(s);
    if nnz(s) < opts.MinYears, continue, end
    V = Xa(:, s);
    clim(:, j) = mean(V, 2);
    if opts.Sigma == "robust"
        sig(:, j) = 1.4826 * median(abs(V - median(V, 2)), 2);
    else
        sig(:, j) = std(V, 0, 2);
    end
    if any(gapRow)
        % gap cells: statistics over their finite epochs,
        % NaN where fewer than MinYears remain
        Vg = V(gapRow, :);
        cg = mean(Vg, 2, 'omitnan');
        sg = gapSigma(Vg, opts.Sigma);
        few = sum(~isnan(Vg), 2) < opts.MinYears;
        cg(few) = NaN; sg(few) = NaN;
        clim(gapRow, j) = cg; sig(gapRow, j) = sg;
    end
    Za(:, s) = (V - clim(:, j)) ./ sig(:, j);
end
end

function [mo, dBound] = calendarMonth(ep)
%CALENDARMONTH Calendar month of decimal-year epochs, and the distance [d]
%   to the nearest month boundary. Toolbox convention: year + days since
%   1 January 00:00 / days in the year.
Y = floor(ep);
leap = (mod(Y, 4) == 0 & mod(Y, 100) ~= 0) | mod(Y, 400) == 0;
D = (ep - Y) .* (365 + leap);                  % days since 1 January
cum = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365];
mo = ones(size(ep));
for m = 2:12
    mo = mo + (D >= cum(m) + (m > 2) * leap);
end
st = reshape(cum(mo), size(ep)) + (mo > 2) .* leap;
en = reshape(cum(mo + 1), size(ep)) + (mo >= 2) .* leap;
dBound = min(D - st, en - D);
end

function sg = gapSigma(V, how)
%GAPSIGMA Per-row sigma over the finite entries (std or 1.4826 * MAD).
if how == "robust"
    sg = 1.4826 * median(abs(V - median(V, 2, 'omitnan')), 2, 'omitnan');
else
    sg = std(V, 0, 2, 'omitnan');
end
end
