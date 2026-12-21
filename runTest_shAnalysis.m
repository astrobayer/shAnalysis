function results = runTest_shAnalysis(tier, opts)
%RUNTEST_SHANALYSIS Run the shAnalysis tests: the one test entry point.
%
%   runTest_shAnalysis             runs the FAST tier: what every pull
%                                  request runs. It reads only the
%                                  excerpts committed in
%                                  tests/data/excerpts - no data pool, no
%                                  network - and DATAPOOL is cleared for
%                                  the run, so no test can read one
%   runTest_shAnalysis("deep")     the fast tier, then the realdata tests
%                                  (they read your data pool and are
%                                  filtered, with the reason, where a
%                                  product is absent) and the speed tier
%                                  (budgets, benchmarks, the opt-in study)
%   runTest_shAnalysis("deep", DataPool = "E:/DATAPOOL")
%                                  the pool for the realdata tests, for
%                                  this run only; without it they use the
%                                  environment variable DATAPOOL, and
%                                  with neither they are filtered
%   RESULTS = runTest_shAnalysis(...)  also returns the result array
%   runTest_shAnalysis(..., Exit = true)  leaves MATLAB afterwards with
%                                  exit code 0 (no failure) or 1, for
%                                  matlab -batch
%
%   The entry point prepares its own session and leaves it as found: it
%   remembers the MATLAB path and DATAPOOL, calls
%   setup_shAnalysis(Save = false, Docs = false, Quiet = true) - so
%   nothing is saved, indexed, downloaded or created - adds tests/, runs,
%   and restores both. The suites, in order: tests/testCorrectness.m
%   (numerics against golden, legacy and analytic values),
%   tests/testContract.m (error identifiers, immutability, dimensions),
%   tests/testRobustness.m (edge cases, degenerate inputs, file I/O),
%   tests/testScience.m (regression against PUBLISHED values) and
%   tests/testPerformance.m (speed tier only). Which test is in which
%   tier is tests/shxTestTier.m, the one list (CI_GUIDE D-27: a test's
%   tier follows from what it protects, not from its time).
%
%   The fast tier, and the fast and realdata tests of "deep", run on a
%   pool of worker processes when the Parallel Computing Toolbox is
%   usable (Parallel = "auto"; tests/shxRunOnPool.m): chunks by the
%   durations of the last run on this machine, the tests that write
%   shared state (tests/shxWritesSharedState.m) serially after the pool.
%   The speed tier always runs serially, after the pool is closed:
%   contention would distort its timings.
%
%   The full console output and a per-test table are written to
%   tests/runTest_shAnalysis_results.txt (overwritten each run) - read or
%   upload that file instead of console text, which gets cut off.
%
%   Inputs
%     tier  (1,1) string  "fast" (default) | "deep"
%   Options
%     DataPool ("")     (1,1) string  the data pool the realdata tests
%                       read: an absolute path of an existing folder,
%                       set as DATAPOOL for this run only. Tier "deep"
%                       only; empty: DATAPOOL as it is
%     Exit (false)      (1,1) logical  true: exit MATLAB with code 0 or
%                       1 when the run is over
%     LogFile ("")      text  the log file; "" is
%                       tests/runTest_shAnalysis_results.txt
%     FileID (-1)       (1,1) double  file identifier from fopen the messages
%                       also go to (-1: none; R8, shLowLevel.internal.logbook)
%     ShowOnScreen (true) (1,1) logical  print the messages on screen (the
%                       log of LogFile is a diary: it holds what is shown)
%     Parallel ("auto") (1,1) string  "auto" | "off": "auto" uses a pool
%                       where the Parallel Computing Toolbox is installed
%                       and licensed, and runs serially otherwise; "off"
%                       never
%
%   Outputs
%     results  (1,N) matlab.unittest.TestResult  one per test run
%              (Passed, Failed, Incomplete, Duration); the log is in
%              LogFile
%
%   Example
%     runTest_shAnalysis                               % the fast tier
%     r = runTest_shAnalysis("deep", DataPool = "E:/DATAPOOL");
%     % from a shell: matlab -batch "runTest_shAnalysis(Exit = true)"
%
%   Error identifiers
%     shAnalysis:runTest:badTier
%         TIER is neither "fast" nor "deep" (the tiers "all", "realdata"
%         and "speed" of runAllTests are gone: "deep" runs them)
%     shAnalysis:runTest:pathNotAbsolute
%         DataPool is not an absolute path
%     shAnalysis:runTest:poolNotFolder
%         DataPool is not an existing folder (nothing is created)
%     shAnalysis:runTest:poolWithFast
%         DataPool was given with the fast tier, which reads no pool
%
%   See also setup_shAnalysis, shLowLevel.dataPool
%
%   Developed by Matthias Weigelt with the help of Claude (Fable 5),
%   2026-08-07, as runAllTests; the tiers by Claude (Opus 5.5),
%   2026-11-29 (v8.0.0); the pool 10-Dec-2026 (v12.3.2); renamed
%   runTest_shAnalysis with the tiers "fast" and "deep", DataPool, Exit,
%   the setup call and the restored session by Claude (Fable 5.2),
%   2026-12-11 14:40 UTC (v13.0.0).

arguments
    tier (1,1) string = "fast"
    opts.DataPool (1,1) string = ""
    opts.Exit (1,1) logical = false
    opts.LogFile {mustBeTextScalar} = ""
    opts.Parallel (1,1) string {mustBeMember(opts.Parallel, ...
        ["auto", "off"])} = "auto"
    opts.FileID (1,1) double {mustBeInteger} = -1   % R8: the messages' sink
    opts.ShowOnScreen (1,1) logical = true
end
if ~any(tier == ["fast", "deep"])
    error('shAnalysis:runTest:badTier', ...
        ['Unknown tier "%s": the tiers are "fast" (every pull request, no ' ...
         'data pool) and "deep" (fast, then realdata and speed).'], tier);
end
pool = opts.DataPool;
if strlength(pool) > 0
    if tier == "fast"
        error('shAnalysis:runTest:poolWithFast', ...
            ['DataPool was given, but the fast tier reads no data pool ' ...
             '(only tests/data/excerpts). Use runTest_shAnalysis("deep", ' ...
             'DataPool = ...).']);
    end
    isAbs = startsWith(pool, "/") || startsWith(pool, "\\") || ...
        ~isempty(regexp(char(pool), '^[A-Za-z]:[\\/]', 'once'));
    if ~isAbs
        error('shAnalysis:runTest:pathNotAbsolute', ...
            'DataPool "%s" is not an absolute path.', pool);
    end
    if ~isfolder(pool)
        error('shAnalysis:runTest:poolNotFolder', ...
            ['DataPool "%s" is not an existing folder. Nothing is created: ' ...
             'name the pool you have.'], pool);
    end
end

% the session as found, restored on every exit path
root = fileparts(mfilename('fullpath'));
path0 = path;
pool0 = getenv('DATAPOOL');
restore = onCleanup(@() restoreSession(path0, pool0));
if tier == "fast"
    setenv('DATAPOOL', '');              % the fast tier reads no pool
elseif strlength(pool) > 0
    setenv('DATAPOOL', char(pool));
end
here = cd(root);                         % setup resolves by its own folder
setup_shAnalysis(Save = false, Docs = false, Quiet = true);
cd(here);
say = @(varargin) shLowLevel.internal.logbook(sprintf(varargin{:}), opts.FileID, ...
    opts.ShowOnScreen);                              % R8
addpath(fullfile(root, 'tests'));

logFile = char(opts.LogFile);
if isempty(logFile)
    logFile = fullfile(root, 'tests', 'runTest_shAnalysis_results.txt');
end
if isfile(logFile), delete(logFile); end
diary(logFile);
cleanupDiary = onCleanup(@() diary('off'));
v = shLowLevel.version();
say('%s v%s test run, tier %s - %s\n', v.Name, v.Version, tier, ...
    char(datetime('now', Format = 'yyyy-MM-dd HH:mm:ss')));
say('MATLAB %s on %s\n', version, computer);
if tier == "deep"
    dp = getenv('DATAPOOL');
    if isempty(dp), dp = '(none: the realdata tests are filtered)'; end
    say('data pool for the realdata tests: %s\n', dp);
end

suites = {'testCorrectness', 'testContract', 'testRobustness', ...
    'testScience', 'tOptionsEngine', 'tOptionsConformance', ...
    'tLogbook'};   % 14.0.0: the options standard; 14.1.0: the logbook (R8)
if tier == "deep"
    suites{end+1} = 'testPerformance';
end

% each suite's tests of this run, split into the part that may share the
% machine (fast, realdata) and the speed tier, which may not
shared = cell(1, numel(suites));
speed = cell(1, numel(suites));
for k = 1:numel(suites)
    suite = testsuite(suites{k});
    names = string({suite.Name});
    isReal = startsWith(names, shxTestTier("realdata"));
    isSpeed = startsWith(names, shxTestTier("speed"));
    if tier == "fast"
        shared{k} = suite(~isReal & ~isSpeed);
        speed{k} = suite([]);
    else
        shared{k} = suite(~isSpeed);
        speed{k} = suite(isSpeed);
    end
end

clock0 = tic;
if useParallel(opts)
    results = shxRunOnPool(suites, shared, root);
    if tier == "deep"
        shxRunOnPool("close");           % the speed tier has the machine
    end
else
    results = runSerially(suites, shared, opts);
end
results = [results, runSerially(suites, speed, opts)];
wall = toc(clock0);

say('\n================ summary ================\n');
say('  tier:   %s\n', tier);
say('  total:  %d\n  passed: %d\n  failed: %d\n  incomplete: %d\n', ...
    numel(results), nnz([results.Passed]), nnz([results.Failed]), ...
    nnz([results.Incomplete]));
say('  wall:   %.1f s (test time %.1f s)\n', wall, sum([results.Duration]));
if any([results.Failed])
    say('  FAILED tests:\n');
    say('    %s\n', results([results.Failed]).Name);
end

% compact per-test table at the end of the log (robust against console
% truncation: the file always holds the complete run)
say('\n---- per-test results ----\n');
for k = 1:numel(results)
    if results(k).Failed, st = 'FAIL';
    elseif results(k).Incomplete, st = 'INC ';
    else, st = 'ok  ';
    end
    say('%s  %7.2fs  %s\n', st, results(k).Duration, results(k).Name);
end
diary('off');
say('\nFull log written to:\n  %s\n', logFile);
clear restore                            % the path and DATAPOOL as found
if opts.Exit
    exit(double(any([results.Failed])));
end
end

% =========================================================================
function results = runSerially(suites, selected, opts)
%RUNSERIALLY Run each suite's selected tests in this session, in order.
results = matlab.unittest.TestResult.empty;
for k = 1:numel(suites)
    if isempty(selected{k}), continue; end
    shLowLevel.internal.logbook(sprintf('\n=== %s ===\n', suites{k}), opts.FileID, ...
        opts.ShowOnScreen);
    results = [results, run(selected{k})]; %#ok<AGROW>
end
end

function restoreSession(path0, pool0)
%RESTORESESSION Put the MATLAB path and DATAPOOL back as the run found them.
path(path0);
setenv('DATAPOOL', pool0);
end

% =========================================================================
function tf = useParallel(opts)
%USEPARALLEL Whether this run's fast and realdata tests go to a pool:
%   "auto" when the Parallel Computing Toolbox is installed and
%   licensed (ver and license are base MATLAB; the pool calls themselves
%   live in tests/shxRunOnPool.m, outside the toolbox).
tf = opts.Parallel == "auto" && ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox') ...
    && license('checkout', 'Distrib_Computing_Toolbox');
end
