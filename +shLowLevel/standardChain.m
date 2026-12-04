function [ts, rep] = standardChain(folder, opts)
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
%     folder  (1,1) string  folder of monthly .gfc(.gz) files, or of
%             the series' .zip as downloaded (shLowLevel.seriesFiles
%             reads its members, v9.3.0)
%
%   Options
%     Pattern ("*.gfc*")   file pattern for shSeries.fromFolder
%     Truncate (NaN)       truncate to this nmax after reading
%     TN14 (true)          apply SLR C20/C30
%     TN14File ("")        explicit TN-14 path (default: the copy
%                          the data pool names, <dataFolder>/TN -
%                          'tn' before v6.0.0, which Linux did not find).
%                          A default path with no data folder set
%                          refuses: shLowLevel.dataFolder raises its
%                          noDataPool (shLowLevel:dataFolder:noDataPool)
%     Degree1 ("GFZ")      TN-13 provider "GFZ" | "CSR" | "JPL" | "none"
%     Degree1File ("")     explicit TN-13 path (default: <dataFolder>/TN
%                          copy, TN-13_GEOC_<Degree1>_RL06.3.txt)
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
%                          (n = 1..8, read from the data folder;
%                          download it once, see setup_shAnalysis) | a W struct
%                          from shLowLevel.readDDK / designFilter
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
%          nmax     (1,1) double  the degree the chain ran at
%          epochs   (T,1) double  the epoch grid [decimal years]
%          version  (1,1) string  "<Name> <Version>" of
%                   shLowLevel.version() at run time
%          created  (1,1) string  when the run happened
%
%   Example
%     [ts, rep] = shLowLevel.standardChain("D:/grace/monthly", ...
%         Filter = "DDK3", Degree1 = "GFZ");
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
%     shLowLevel:standardChain:noTN13
%         the TN-13 file was not found - run setup_shAnalysis or name it
%     shLowLevel:standardChain:noTN14
%         the TN-14 file was not found - run setup_shAnalysis or name it
%     shLowLevel:standardChain:uncoveredEpochs
%         solution epochs have no correction-table record within
%         Tolerance and OnMissing="error"
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-10 (v3.1.0). Reference added 2026-11-26 (v6.4.0) with the
%   help of Claude (Opus 5.5).
arguments
    folder (1,1) string
    opts.Pattern (1,1) string = "*.gfc*"
    opts.Truncate (1,1) double = NaN
    opts.TN14 (1,1) logical = true
    opts.TN14File (1,1) string = ""
    opts.Degree1 (1,1) string {mustBeMember(opts.Degree1, ...
        ["GFZ", "CSR", "JPL", "none"])} = "GFZ"
    opts.Degree1File (1,1) string = ""
    opts.Reference = []
    opts.GIA = []
    opts.GIAEpoch (1,1) double = NaN
    opts.Filter = "gauss300"
    opts.Tolerance (1,1) double {mustBePositive} = 0.05
    opts.OnMissing (1,1) string {mustBeMember(opts.OnMissing, ...
        ["drop", "error"])} = "drop"
    opts.Quiet (1,1) logical = false
end
% the Filter spec is read FIRST, by the one parser of the vocabulary,
% so a malformed spec fails before any data is touched (A25)
[fspec, msg] = shLowLevel.filterSpec(opts.Filter);
if msg ~= ""
    error('shLowLevel:standardChain:badFilter', '%s', msg);
end
steps = strings(1, 0);
say = @(s) fprintf('  %s\n', s);
if opts.Quiet, say = @(s) []; end %#ok<NASGU>
% ---- 1. read
ts = shSeries.fromFolder(folder, Pattern = opts.Pattern);
if isfinite(opts.Truncate), ts = ts.truncate(opts.Truncate); end
files = strings(1, 0);
% the folder's files and its archives' members (a series as downloaded)
f = shLowLevel.seriesFiles(folder, Pattern = opts.Pattern);
if ~isempty(f), files = reshape(regexprep(f, '^.*[\\/]', ''), 1, []); end
steps(end+1) = sprintf("read %d epochs (nmax %d)", ts.nEpochs, ts.nmax);
if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
% ---- 2. TN-14
if opts.TN14
    tnf = opts.TN14File;
    if strlength(tnf) == 0
        tnf = fullfile(shLowLevel.dataFolder(), 'TN', ...
            'TN-14_C30_C20_SLR_GSFC.txt');
    end
    if ~isfile(tnf)
        error('shLowLevel:standardChain:noTN14', ...
            ['TN-14 file not found (%s). Run setup_shAnalysis or give ' ...
             'TN14File= explicitly.'], tnf);
    end
    tn = shLowLevel.readTN14(tnf);
    [ts, nDrop] = dropUncovered(ts, tn.epoch, opts.Tolerance, ...
        opts.OnMissing, "TN-14");
    if nDrop > 0
        steps(end+1) = sprintf("dropped %d epoch(s) without a TN-14 record (table %.3f..%.3f)", nDrop, min(tn.epoch), max(tn.epoch));
        if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
    end
    ts = ts.applyTN14(tn, Tolerance = opts.Tolerance);
    steps(end+1) = "TN-14 C20/C30 (" + string(tnf) + ")";
    if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
end
% ---- 3. degree 1
if opts.Degree1 ~= "none"
    d1f = opts.Degree1File;
    if strlength(d1f) == 0
        d1f = fullfile(shLowLevel.dataFolder(), 'TN', ...
            sprintf('TN-13_GEOC_%s_RL06.3.txt', opts.Degree1));
    end
    if ~isfile(d1f)
        error('shLowLevel:standardChain:noTN13', ...
            ['TN-13 file not found (%s). Run setup_shAnalysis or give ' ...
             'Degree1File= explicitly.'], d1f);
    end
    tn13 = shLowLevel.readTN13(d1f);
    [ts, nDrop] = dropUncovered(ts, tn13.epoch, opts.Tolerance, ...
        opts.OnMissing, "TN-13");
    if nDrop > 0
        steps(end+1) = sprintf("dropped %d epoch(s) without a TN-13 record (table %.3f..%.3f)", nDrop, min(tn13.epoch), max(tn13.epoch));
        if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
    end
    ts = ts.addDegree1(tn13, Tolerance = opts.Tolerance);
    steps(end+1) = "degree-1 " + opts.Degree1 + " (" + string(d1f) + ")";
    if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
end
% ---- 4. the static reference (v6.4.0), then GIA
if ~isempty(opts.Reference)
    [ts, steps(end+1)] = subtractReference(ts, opts.Reference, folder, files);
    if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
end
if ~isempty(opts.GIA)
    if ~isa(opts.GIA, 'shCoefficients')
        error('shLowLevel:standardChain:badGIA', ...
            'GIA must be an shCoefficients trend field [1/yr].');
    end
    t0 = opts.GIAEpoch;
    if ~isfinite(t0), t0 = mean(ts.epochs); end
    gT = opts.GIA;
    if gT.nmax > ts.nmax, gT = gT.truncate(ts.nmax); end
    n1 = ts.nmax + 1; T = ts.nEpochs;
    Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
    for k = 1:T
        dt = ts.epochs(k) - t0;
        Cs(:, :, k) = dt * gT.C; Ss(:, :, k) = dt * gT.S;
    end
    % the GIA model is taken as exact: zero sigmas keep the series' own
    % (series minus series takes their RSS, and [] if one side has none)
    zC = []; zS = [];
    if ~isempty(ts.sigmaCs), zC = zeros(size(Cs)); end
    if ~isempty(ts.sigmaSs), zS = zeros(size(Ss)); end
    ts = ts - shSeries(Cs, Ss = Ss, Epochs = ts.epochs, SigmaCs = zC, SigmaSs = zS);
    steps(end+1) = sprintf("GIA trend removed (t0 = %.2f)", t0);
    if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
end
% ---- 5. filter (the spec was read before step 1)
switch fspec.kind
    case "W"
        ts = ts.applyDDK(fspec.W);
        steps(end+1) = "filter: custom W (" + fspec.name + ")";
    case "none"
        steps(end+1) = "filter: none";
    case "gauss"
        ts = ts.gaussian(fspec.radiusKm);
        steps(end+1) = sprintf("filter: Gaussian %g km", fspec.radiusKm);
    otherwise
        Wf = shLowLevel.readDDK(char(fspec.name));
        ts = ts.applyDDK(Wf);
        steps(end+1) = "filter: " + fspec.name;
end
if ~opts.Quiet, fprintf('  %s\n', steps(end)); end
v = shLowLevel.version();
rep = struct('files', files, 'steps', steps, 'nmax', ts.nmax, ...
    'epochs', ts.epochs, 'version', string(v.Name + " " + v.Version), ...
    'created', string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
end

% ------------------------------------------------------------- helpers
function [ts, step] = subtractReference(ts, ref, folder, files)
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
if ~isempty(files)
    own = shCoefficients.read(fullfile(char(folder), char(files(1)))).tideSystem;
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
