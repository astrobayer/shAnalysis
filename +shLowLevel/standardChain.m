function [ts, rep] = standardChain(folder, varargin)
%STANDARDCHAIN Canonical GRACE/GRACE-FO post-processing in one call.
%
%   [TS, REP] = shLowLevel.standardChain(FOLDER) encodes the standard
%   chain as a single, correctly ordered entry point:
%     1. read all monthly solutions from FOLDER (shSeries.fromFolder)
%     2. replace C20/C30 with the SLR values (TN-14)
%     3. add the degree-1 (geocenter) coefficients (TN-13)
%     4. optionally subtract a static reference field (Reference, v6.4.0)
%        and a GIA trend field
%     5. filter (Gaussian radius, a DDK, or a shLowLevel.designFilter W)
%   The order matters (TN corrections BEFORE filtering, GIA on the
%   corrected series) and getting it wrong is the classic beginner
%   error this function exists to prevent. Every step is recorded in
%   REP and in the series history; steps are skippable for
%   sensitivity studies. Data files come from the persistent data
%   folder by default (setup_shAnalysis fetches them) and can be
%   overridden with explicit paths for reproducible pipelines.
%
%   Inputs
%     folder  (1,K) string  folder of monthly .gfc(.gz) files, or of
%             the series' .zip as downloaded (shLowLevel.seriesFiles
%             reads its members, v9.3.0); or several folders read as one
%             series (v12.0.0), e.g. shLowLevel.dataLocation("SeriesFolder")
%             - an epoch two folders hold comes from the first
%             (shSeries.fromFolder)
%
%   Options
%     Pattern ("*.gfc*")   file pattern for shSeries.fromFolder
%     Truncate (NaN)       truncate to this nmax after reading
%     TN14 (true)          apply SLR C20/C30
%     TN14File ("")        the TN-14 file, an ABSOLUTE path; required
%                          while TN14 is true (v13.0.0: no default is
%                          looked up). In a data pool it is
%                          <pool>/GravityField/TN/TN-14_C30_C20_SLR_GSFC.txt
%     Degree1 ("GFZ")      TN-13 provider "GFZ" | "CSR" | "JPL" | "none";
%                          it labels the step, the file is Degree1File
%     Degree1File ("")     the TN-13 file, an ABSOLUTE path; required
%                          unless Degree1 is "none" (v13.0.0). In a data
%                          pool: <pool>/GravityField/TN/
%                          TN-13_GEOC_<Degree1>_RL06.3.txt
%     Reference ([])       a full static field subtracted from every epoch
%                          after the corrections and before the filter, so
%                          the series becomes the anomaly filter(month -
%                          static): an shCoefficients or a .gfc/.gfct path,
%                          read by shCoefficients.read - a .gfct at its
%                          reference epoch, the offset as the file lists it
%                          (trend and periodic terms not applied), which is
%                          what orbitintegration (timeTerms "referenceEpoch")
%                          and lgdToolbox read from the same file. Truncated
%                          to the series' nmax and rescaled to its GM and R
%                          (shCoefficients.toReference). The tide systems of
%                          the field and of the first solution file must
%                          agree; nothing is converted (v6.4.0)
%     GIA ([])             shLowLevel trend field (shCoefficients, [1/yr])
%                          subtracted as (t - GIAEpoch) * GIA
%     GIAEpoch (NaN)       reference epoch of the GIA trend (NaN: mean
%                          epoch of the series)
%     Filter ("gauss300")  "none" | "gaussN" (N = radius [km]) | "DDKn"
%                          (n = 1..8, the released file read from
%                          DDKFolder) | a W struct
%                          from shLowLevel.readDDK / designFilter
%     DDKFolder ("")       the absolute folder of the released DDK files;
%                          required for Filter = "DDKn" (v13.0.0), in a
%                          data pool <pool>/GravityField/DDK
%     Tolerance (0.05)     maximum |epoch difference| [yr] accepted when
%                          matching a TN-13/TN-14 record to a solution
%     OnMissing ("drop")   what to do with solution epochs the correction
%                          tables do not reach. The tables ALWAYS trail
%                          the solutions - a provider publishes TN-13
%                          weeks after the monthly field - so the newest
%                          months of a fresh series are routinely
%                          uncovered and the old behaviour was to stop
%                          with an error. "drop" removes them and records
%                          it in REP; "error" restores the old behaviour.
%                          Dropping is the default because the only other
%                          option that keeps them would splice
%                          UNCORRECTED months onto corrected ones, which
%                          puts a step in the series exactly where people
%                          look for the newest signal. An epoch counts
%                          as reached when a record lies within
%                          Tolerance of it - the rule applyTN14 and
%                          addDegree1 apply - so an epoch in an interior
%                          gap of a table (TN-13 has none for
%                          2017-07..2018-05) is dropped too (v5.23.4)
%     FileID (-1)  file identifier from fopen the messages also go to (-1: none);
%         they go through shLowLevel.internal.logbook (R8)
%     ShowOnScreen (true)  print the messages on screen
%     Quiet (false)        suppress progress output
%
%   Outputs
%     ts         (1,1) shSeries  the processed series (full history)
%     rep  (1,1) struct  fields
%          files    (1,F) string  the file names
%                   shLowLevel.seriesFiles lists in FOLDER for Pattern
%                   (archive members included, sorted by name), as read -
%                   epochs dropped later are NOT removed from it
%          steps    (1,K) string  the stages applied, with parameters
%                   - a row, as in gravisRegionChain, obpChain,
%                   oceanChain and twsChain
%          nmax     (1,1) double  the degree the chain ran at
%          epochs   (T,1) double  the epoch grid [decimal years]
%          version  (1,1) struct  shLowLevel.version() at run time
%                   (Name, Version, Date, Root, Provenance) - a struct,
%                   as in gravisRegionChain, obpChain, oceanChain and
%                   twsChain. Changed in 11.0.0: before, the string
%                   "<Name> <Version>"
%          created  (1,1) string  when the run happened
%
%   Example
%     gf = "E:/DATAPOOL/GravityField";       % or shLowLevel.dataFolder()
%     [ts, rep] = shLowLevel.standardChain(gf + "/series/01_GRACE_COST-G_RL02", ...
%         TN14File = gf + "/TN/TN-14_C30_C20_SLR_GSFC.txt", ...
%         Degree1File = gf + "/TN/TN-13_GEOC_GFZ_RL06.3.txt", ...
%         Filter = "DDK3", DDKFolder = gf + "/DDK");
%     disp(rep.steps')
%
%   Error identifiers
%     shLowLevel:standardChain:badFilter
%         Filter is refused by shLowLevel.filterSpec: it is not a W
%         struct, "none", "gauss<radiusKm>" or "DDK1" to "DDK8"
%     shLowLevel:standardChain:badGIA
%         GIA is not an shCoefficients trend field [1/yr]
%     shLowLevel:standardChain:badReference
%         Reference is neither an shCoefficients nor a file name, or its
%         degree is below the series' (degrees it lacks cannot be removed)
%     shLowLevel:standardChain:noReference
%         the Reference file does not exist
%     shLowLevel:standardChain:tideSystem
%         the tide systems of Reference and of the first solution file are
%         both declared and differ
%     shLowLevel:standardChain:tideSystemUnknown  (warning)
%         one of the two declares no tide system: the subtraction proceeds,
%         assuming they agree
%     shLowLevel:standardChain:noCoveredEpochs
%         no solution epoch falls inside a correction table at all, so
%         OnMissing="drop" would leave nothing
%     shLowLevel:standardChain:noDDKFolder
%         Filter names a DDK ("DDKn") and DDKFolder is empty
%     shLowLevel:standardChain:noTN13
%         Degree1 is not "none" and Degree1File is empty, or the file
%         does not exist
%     shLowLevel:standardChain:noTN14
%         TN14 is true and TN14File is empty, or the file does not exist
%     shLowLevel:standardChain:uncoveredEpochs
%         solution epochs have no correction-table record within
%         Tolerance and OnMissing="error"
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.1.0). Reference added 2026-11-26 (v6.4.0) with the
%   help of Claude (Opus 5.5). Folder lists 2026-12-09 (v12.0.0).
%   Absolute paths, no defaults looked up, DDKFolder: Claude (Fable 5.2),
%   2026-12-11 14:40 UTC (v13.0.0).
arguments
    folder (1,:) string {mustBeNonempty}
end
arguments (Repeating)
    varargin
end
[opts, dataPairs] = shLowLevel.internal.optionsEntry( ...
    "standardChain", ["Reference" "GIA"], varargin);
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
data = dataArguments_standardChain(dataPairs{:});
for dataName = string(fieldnames(data))'
    opts.(dataName) = data.(dataName);
end
[fspec, msg] = shLowLevel.filterSpec(opts.Filter);
if msg ~= ""
    error('shLowLevel:standardChain:badFilter', '%s', msg);
end
% what the corrections and the filter read is named by the caller; nothing
% is looked up (v13.0.0), and a missing name fails before any data is read
if opts.TN14 && strlength(opts.TN14File) == 0
    error('shLowLevel:standardChain:noTN14', ...
        ['TN14 is true and TN14File is empty: give the absolute path of ' ...
         'TN-14_C30_C20_SLR_GSFC.txt (in a data pool: ' ...
         '<pool>/GravityField/TN), or TN14 = false.']);
end
if opts.Degree1 ~= "none" && strlength(opts.Degree1File) == 0
    error('shLowLevel:standardChain:noTN13', ...
        ['Degree1 is "%s" and Degree1File is empty: give the absolute ' ...
         'path of TN-13_GEOC_%s_RL06.3.txt (in a data pool: ' ...
         '<pool>/GravityField/TN), or Degree1 = "none".'], ...
        opts.Degree1, opts.Degree1);
end
if ~any(fspec.kind == ["W", "none", "gauss"]) && strlength(opts.DDKFolder) == 0
    error('shLowLevel:standardChain:noDDKFolder', ...
        ['Filter = "%s" needs DDKFolder, the absolute folder of the ' ...
         'released DDK files (in a data pool: <pool>/GravityField/DDK).'], ...
        fspec.name);
end
steps = strings(1, 0);
% ---- 1. read
ts = shSeries.fromFolder(folder, Pattern = opts.Pattern);
if isfinite(opts.Truncate), ts = ts.truncate(opts.Truncate); end
files = strings(1, 0);
% the folder's files and its archives' members (a series as downloaded)
f = shLowLevel.seriesFiles(folder, Pattern = opts.Pattern);
if ~isempty(f), files = reshape(regexprep(f, '^.*[\\/]', ''), 1, []); end
steps(end+1) = sprintf("read %d epochs (nmax %d)", ts.nEpochs, ts.nmax);
if ~opts.Quiet, say('  %s\n', steps(end)); end
% ---- 2. TN-14
if opts.TN14
    [ts, steps] = applyCorrectionTable(ts, steps, "TN-14", opts.TN14File, ...
        'TN-14_C30_C20_SLR_GSFC.txt', opts);
end
% ---- 3. degree 1
if opts.Degree1 ~= "none"
    [ts, steps] = applyCorrectionTable(ts, steps, "TN-13", opts.Degree1File, ...
        sprintf('TN-13_GEOC_%s_RL06.3.txt', opts.Degree1), opts);
end
% ---- 4. the static reference (v6.4.0), then GIA
if ~isempty(opts.Reference)
    [ts, steps(end+1)] = subtractReference(ts, opts.Reference, f);
    if ~opts.Quiet, say('  %s\n', steps(end)); end
end
if ~isempty(opts.GIA)
    [ts, steps(end+1)] = subtractGiaTrend(ts, opts.GIA, opts.GIAEpoch);
    if ~opts.Quiet, say('  %s\n', steps(end)); end
end
% ---- 5. filter (the spec was read before step 1)
[ts, steps(end+1)] = applyFilterSpec(ts, fspec, opts.DDKFolder);
if ~opts.Quiet, say('  %s\n', steps(end)); end
rep = struct('files', files, 'steps', steps, 'nmax', ts.nmax, ...
    'epochs', ts.epochs, 'version', shLowLevel.version(), ...
    'created', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
end

% ------------------------------------------------------------- helpers
function [ts, step] = subtractReference(ts, ref, f)
%SUBTRACTREFERENCE ts minus a full static field, on the series' nmax, GM and R.
if (ischar(ref) || isstring(ref)) && isscalar(string(ref))
    if ~isfile(ref)
        error('shLowLevel:standardChain:noReference', ...
            'The Reference file does not exist: %s', string(ref));
    end
    ref = shCoefficients.read(string(ref));      % a .gfct: its offset
elseif ~isa(ref, 'shCoefficients')
    error('shLowLevel:standardChain:badReference', ...
        'Reference must be an shCoefficients or the name of a .gfc/.gfct file.');
end
if ref.nmax < ts.nmax
    error('shLowLevel:standardChain:badReference', ...
        ['Reference has degree %d, below the series'' %d: degrees it lacks ' ...
         'cannot be removed.'], ref.nmax, ts.nmax);
end
own = "unknown";
if ~isempty(f)
    % the first file as listed, by its full path: a member of an archive
    % or of the second of several folders is read where it lies (v12.0.0)
    own = shCoefficients.read(f(1)).tideSystem;
end
if own ~= "unknown" && ref.tideSystem ~= "unknown" && own ~= ref.tideSystem
    error('shLowLevel:standardChain:tideSystem', ...
        ['The solutions are "%s" and Reference is "%s": a difference between two ' ...
         'tide systems would carry the permanent tide. Nothing is converted.'], ...
        own, ref.tideSystem);
elseif own == "unknown" || ref.tideSystem == "unknown"
    warning('shLowLevel:standardChain:tideSystemUnknown', ...
        ['The solutions ("%s") or Reference ("%s") declare no tide system; ' ...
         'they are assumed to agree.'], own, ref.tideSystem);
end
r = ref.truncate(ts.nmax).toReference(GM = ts.GM, R = ts.R);
ts = ts - r;
step = "reference subtracted: " + r.name + sprintf(" (nmax %d, %s)", ts.nmax, ...
    ref.tideSystem);
end

function [ts, steps] = applyCorrectionTable(ts, steps, kind, file, defaultName, opts)
%APPLYCORRECTIONTABLE Read the TN-14 (C20/C30) or TN-13 (degree 1) table, drop
%   the epochs it does not reach, apply it, and record both in STEPS.
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), ...
    opts.FileID, opts.ShowOnScreen);                 % R8
if ~isfile(file)
    if kind == "TN-14"
        error('shLowLevel:standardChain:noTN14', ...
            'TN-14 file not found: %s (TN14File; expected name %s).', ...
            file, defaultName);
    else
        error('shLowLevel:standardChain:noTN13', ...
            'TN-13 file not found: %s (Degree1File; expected name %s).', ...
            file, defaultName);
    end
end
if kind == "TN-14"
    tab = shLowLevel.readTN14(file);
else
    tab = shLowLevel.readTN13(file);
end
[ts, nDrop] = dropUncovered(ts, tab.epochs, opts.Tolerance, ...
    opts.OnMissing, kind);
if nDrop > 0
    steps(end+1) = sprintf("dropped %d epoch(s) without a %s record (table %.3f..%.3f)", ...
        nDrop, kind, min(tab.epochs), max(tab.epochs));
    if ~opts.Quiet, say('  %s\n', steps(end)); end
end
if kind == "TN-14"
    ts = ts.applyTN14(tab, Tolerance = opts.Tolerance);
    steps(end+1) = "TN-14 C20/C30 (" + string(file) + ")";
else
    ts = ts.addDegree1(tab, Tolerance = opts.Tolerance);
    steps(end+1) = "degree-1 " + opts.Degree1 + " (" + string(file) + ")";
end
if ~opts.Quiet, say('  %s\n', steps(end)); end
end

function [ts, step] = subtractGiaTrend(ts, gia, t0)
%SUBTRACTGIATREND ts minus the GIA trend field times (t - T0); T0 = NaN: the
%   series' mean epoch.
if ~isa(gia, 'shCoefficients')
    error('shLowLevel:standardChain:badGIA', ...
        'GIA must be an shCoefficients trend field [1/yr].');
end
if ~isfinite(t0), t0 = mean(ts.epochs); end
gT = gia;
if gT.nmax > ts.nmax, gT = gT.truncate(ts.nmax); end
n1 = ts.nmax + 1; T = ts.nEpochs;
Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
for k = 1:T
    dt = ts.epochs(k) - t0;
    Cs(:, :, k) = dt * gT.C; Ss(:, :, k) = dt * gT.S;
end
ts = ts - shSeries(Cs, Ss = Ss, Epochs = ts.epochs);
step = sprintf("GIA trend removed (t0 = %.2f)", t0);
end

function [ts, step] = applyFilterSpec(ts, fspec, ddkFolder)
%APPLYFILTERSPEC Apply the filter shLowLevel.filterSpec read: a W struct, none,
%   a Gaussian or a named DDK.
switch fspec.kind
    case "W"
        ts = ts.applyDDK(fspec.W);
        step = "filter: custom W (" + fspec.name + ")";
    case "none"
        step = "filter: none";
    case "gauss"
        ts = ts.gaussian(fspec.radiusKm);
        step = sprintf("filter: Gaussian %g km", fspec.radiusKm);
    otherwise
        Wf = shLowLevel.readDDK(char(fspec.name), DDKFolder = ddkFolder);
        ts = ts.applyDDK(Wf);
        step = "filter: " + fspec.name;
end
end

function [ts, nDropped] = dropUncovered(ts, tableEpochs, tol, mode, what)
%DROPUNCOVERED Remove solution epochs no correction record can reach.
% the rule applyTN14 / addDegree1 apply: a record within tol of the epoch.
% Until v5.23.4 this kept every epoch inside the table's overall range, so
% an epoch in an interior gap (TN-13 has none for 2017-07..2018-05) was
% not dropped and stopped the chain with epochNotInTable
ep = ts.epochs(:);
keep = false(size(ep));
for k = 1:numel(ep)
    keep(k) = min(abs(tableEpochs(:) - ep(k))) <= tol;
end
nDropped = nnz(~keep);
if nDropped == 0
    return
end
if mode == "error"
    error('shLowLevel:standardChain:uncoveredEpochs', ...
        ['%d solution epoch(s) have no %s record within Tolerance ' ...
         '(table %.3f..%.3f). ' ...
         'The correction tables trail the solutions, so this is normal ' ...
         'for a fresh series: OnMissing="drop" (the default) excludes ' ...
         'them, or supply an updated table.'], ...
        nDropped, what, min(tableEpochs), max(tableEpochs));
end
if ~any(keep)
    error('shLowLevel:standardChain:noCoveredEpochs', ...
        ['No solution epoch falls inside the %s table (%.3f..%.3f) - ' ...
         'the table and the series do not overlap at all.'], ...
        what, min(tableEpochs), max(tableEpochs));
end
ts = ts.select(keep);
end

function data = dataArguments_standardChain(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Reference = []
    data.GIA = []
end
end
