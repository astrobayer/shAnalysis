function h = plotSHSpectrum(specs, varargin)
%PLOTSHSPECTRUM Degree-amplitude spectrum plot (linear x, log y).
%
%   PLOTSHSPECTRUM(SPEC) plots SPEC.degree vs SPEC.degAmplitude (from
%   SHDEGREERMS) on a log y-axis over a linear degree axis, in mm
%   geoid-height-equivalent.
%
%   PLOTSHSPECTRUM({SPEC1, SPEC2, ...}, 'names', {'name1','name2',...})
%   overlays multiple spectra for comparison (e.g. successive GRACE months,
%   or signal vs formal error).
%
%   Options
%     Names ({})     cell array of legend labels
%     Units ('mm')   'mm' or 'm' (any case) for the y-axis of the
%               amplitude quantities, which are scaled from metres; any
%               other value is refused (badUnits)
%     Field ('')     LEGACY override: plot this spec field directly and
%               ignore Quantity. Empty means "not supplied" - the
%               sentinel that replaces inputParser's UsingDefaults.
%               (also accepts 'errAmplitude' to overlay error spectra)
%     Ax ([])        axes handle to plot into; empty uses the current axes
%     Quantity ('amplitude')  "amplitude" ([m]) | "rms" | "variance"
%               | "cumamplitude" | "cumrms" | "cumvariance" - which
%               spectral quantity to draw; error overlays ride along
%               when the spec carries the matching err* field
%     Domain is inferred from spec.domain: pass shLowLevel.shOrderRMS output
%               for order-domain plots (striping axis); mixing domains
%               in one call errors. X-axis is LINEAR since v2.4.1.
%     Kaula ([])     scalar K: overlay the Kaula-rule reference degree
%               amplitude R*sqrt(2n+1)*K/n^2 (typical K ~ 1e-5) as a
%               dotted grey line - the sanity yardstick for signal decay
%     MarkCrossover (false)  with exactly TWO spectra, mark the
%               signal/error crossover degree found by
%               shLowLevel.shSpectralCrossover with a vertical line
%
%   Claude (Sonnet 4.6), 2026-07-11; merged into +shLowLevel: Claude (Fable 5),
%   2026-08-07 (Kaula + crossover overlays v2.4).
%
%   Inputs
%     specs  struct, struct array or cell array of structs  spectrum
%            struct(s) from shLowLevel.shDegreeRMS; several are overlaid
%   Outputs
%     h          (1 x 1) graphics handle   spectrum axes (log y)
%
%   Error identifiers
%     shLowLevel:plotSHSpectrum:badQuantity
%         Quantity is not one of the supported spectrum quantities
%     shLowLevel:plotSHSpectrum:badUnits
%         Units is not 'mm' or 'm': before 10.6.0 any other value
%         labelled the metre values with it
%     shLowLevel:plotSHSpectrum:kaulaDomain
%         Kaula= was given for something other than a degree-domain
%         amplitude plot, where the rule has no meaning
%     shLowLevel:plotSHSpectrum:missingField
%         a spectrum has no field for the chosen Quantity - it probably
%         came from the other domain
%     shLowLevel:plotSHSpectrum:mixedDomains
%         the spectra do not all share one domain (degree or order)
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

arguments
    specs
    % '' is the sentinel for "not supplied": an arguments block has no
    % equivalent of inputParser's UsingDefaults, and Field is a legacy
    % override that only applies when the caller names it explicitly.
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry("plotSHSpectrum", ["Names" "Ax"], varargin);
data = dataArguments_plotSHSpectrum(dataPairs{:});
if isstruct(specs)
    % a struct array is several spectra, as a cell array is (v5.23.4:
    % it was wrapped as ONE cell and failed on s.(field) * scale)
    specs = num2cell(specs(:)');
elseif ~iscell(specs)
    specs = {specs};
end
names = data.Names;
units = opts.Units;
if ~((ischar(units) && isrow(units)) || (isstring(units) && isscalar(units))) ...
        || ~any(strcmpi(units, ["mm", "m"]))
    error('shLowLevel:plotSHSpectrum:badUnits', ...
        'Units must be ''mm'' or ''m''; the amplitudes are scaled from metres.');
end
field = char(opts.Field);   % 14.0.0: the engine gives a string; '' as before

if isempty(data.Ax)
    % MATLAB convention (like plot/imagesc): render into the CURRENT axes,
    % creating a figure only if none exists. Unconditional 'figure' broke
    % subplot workflows: demo figure 2 prepared subplot(1,2,1), triangle
    % opened a fresh window, and the prepared axes stayed empty (v2.2.2).
    ax = gca;
else
    ax = data.Ax;
end

% ---- quantity/domain resolution (v2.4.1)
% back-compat: an explicit legacy 'field' wins over Quantity
fieldExplicit = strlength(string(opts.Field)) > 0;
qty = lower(char(opts.Quantity));
dom = 'degree';
if isfield(specs{1}, 'domain'), dom = specs{1}.domain; end
for k = 2:numel(specs)
    dk = 'degree';
    if isfield(specs{k}, 'domain'), dk = specs{k}.domain; end
    assert(strcmp(dk, dom), 'shLowLevel:plotSHSpectrum:mixedDomains', ...
        'All spectra must share one domain (degree or order).');
end
if strcmp(dom, 'order'), pre = 'ord'; xf = 'order';
else, pre = 'deg'; xf = 'degree'; end
switch qty
    case 'amplitude',    field = [pre 'Amplitude']; ef = 'errAmplitude';
        ylab = sprintf('%s amplitude [%%s]', dom); isAmp = true;
    case 'rms',          field = [pre 'RMS'];       ef = 'errRMS';
        ylab = sprintf('%s RMS [-]', dom); isAmp = false;
    case 'variance',     field = [pre 'Variance'];  ef = 'errVariance';
        ylab = sprintf('%s variance [-]', dom); isAmp = false;
    case 'cumamplitude', field = 'cumAmplitude';    ef = '';
        ylab = sprintf('cumulative %s amplitude [%%s]', dom); isAmp = true;
    case 'cumrms',       field = 'cumRMS';          ef = '';
        ylab = sprintf('cumulative %s RMS [-]', dom); isAmp = false;
    case 'cumvariance',  field = 'cumVariance';     ef = '';
        ylab = sprintf('cumulative %s variance [-]', dom); isAmp = false;
    otherwise
        error('shLowLevel:plotSHSpectrum:badQuantity', 'Unknown Quantity: %s', qty);
end
if fieldExplicit
    field = opts.Field;                      % legacy override
    ef = ''; isAmp = contains(lower(field), 'amplitude');
    ylab = [field ' [%s]'];
end
scale = 1;
if isAmp && strcmpi(units, 'mm'), scale = 1000; end

% error curves ride along when present and matching (one per spec)
plotSpecs = {}; plotNames = {};
for k = 1:numel(specs)
    plotSpecs{end+1} = specs{k}; %#ok<AGROW>
    if k <= numel(names), plotNames{end+1} = names{k}; else, plotNames{end+1} = ''; end %#ok<AGROW>
end

colors = lines(numel(plotSpecs));
hold(ax, 'on');
h = gobjects(0, 1);
hn = {};
for k = 1:numel(plotSpecs)
    s = plotSpecs{k};
    assert(isfield(s, field), 'shLowLevel:plotSHSpectrum:missingField', ...
        'Spectrum %d has no field %s (wrong Quantity/Domain?).', k, field);
    y = s.(field) * scale;
    n = s.(xf);
    valid = y > 0;            % log y-scale needs y > 0
    if strcmp(dom, 'degree')
        valid = valid & n >= 1;   % degree 0 (total mass) stays off the
    end                           % spectrum, as in v2.x; order m=0 plots
    h(end+1, 1) = plot(ax, n(valid), y(valid), '-o', 'Color', colors(k,:), ...
        'MarkerSize', 3, 'LineWidth', 1.2); %#ok<AGROW>
    if ~isempty(plotNames{k}), hn{end+1} = plotNames{k}; ...
    else, hn{end+1} = sprintf('spectrum %d', k); end %#ok<AGROW>
    if ~isempty(ef) && isfield(s, ef)
        ye = s.(ef) * scale;
        ve = ye > 0;
        h(end+1, 1) = plot(ax, n(ve), ye(ve), '--', 'Color', colors(k,:), ...
            'LineWidth', 1.0); %#ok<AGROW>
        hn{end+1} = [hn{end}, ' (error)']; %#ok<AGROW>
    end
end
names = hn;
set(ax, 'XScale', 'linear', 'YScale', 'log');   % linear x (v2.4.1)
grid(ax, 'on');
xlabel(ax, sprintf('Spherical harmonic %s', xf));
ylabel(ax, sprintf(ylab, units));
if ~isempty(opts.Kaula)
    assert(strcmp(dom, 'degree') && isAmp && ~startsWith(field, 'cum'), ...
        'shLowLevel:plotSHSpectrum:kaulaDomain', ...
        'Kaula overlay applies to degree-domain amplitude plots only.');
    s1 = specs{1};
    nk = s1.degree(s1.degree >= 2);
    R = s1.R;
    yk = R .* sqrt(2*nk + 1) .* opts.Kaula ./ nk.^2 * scale;
    hk = plot(ax, nk, yk, ':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1);
    h(end+1) = hk;
    names{end+1} = sprintf('Kaula K=%.0e', opts.Kaula);
end
if opts.MarkCrossover
    % shSpectralCrossover takes ONE spec carrying degAmplitude AND
    % errAmplitude (shDegreeRMS with sigmaC/sigmaS); with two separate
    % spectra, fuse them (first = signal, second = error)
    try
        sc = specs{1};
        if numel(specs) == 2 && ~isfield(sc, 'errAmplitude')
            sc.errAmplitude = specs{2}.(field);
        end
        [~, nc] = shLowLevel.shSpectralCrossover(sc);
        if isfinite(nc)
            xline(ax, nc, ':', sprintf('crossover n=%.1f', nc), ...
                'Color', [0.3 0.3 0.3]);
        end
    catch
        % no crossover / incompatible specs: overlay silently omitted
    end
end
if ~isempty(names)
    legend(ax, h, names, 'Location', 'northeast');
end
title(ax, 'Spectral (degree-domain) analysis');
hold(ax, 'off');

end

function data = dataArguments_plotSHSpectrum(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Names = {}
    data.Ax = []
end
end
