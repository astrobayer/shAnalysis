function results = runAllTests(opts)
%RUNALLTESTS Run the complete shAnalysis validation suite.
%
%   RESULTS = RUNALLTESTS runs, in order:
%     tests/testCorrectness.m   numerics vs. golden/legacy/analytic values
%     tests/testContract.m      error IDs, immutability, dimensions
%     tests/testRobustness.m    edge cases, degenerate inputs, file I/O
%     tests/testScience.m       regression against PUBLISHED values
%                               (defining constants, load Love numbers,
%                               the closed-form EWH kernel, geocenter
%                               amplitudes) - so a consistently wrong
%                               formula has somewhere to show up
%     tests/testPerformance.m   benchmarks incl. Legendre-cache assertion
%
%   RESULTS = RUNALLTESTS(SkipPerformance=true) omits the (slow)
%   performance suite. For statistical benchmark timing use
%   runperf('testPerformance') directly.
%
%   RESULTS = RUNALLTESTS(Tier=T) runs one test tier (v8.0.0,
%   tests/shxTestTier.m): "fast" is what every pull request runs - only
%   the excerpts committed in tests/data/excerpts, never the network or
%   the pool; "realdata" the tests that read your pool and skip what is
%   absent; "speed" the budgets, benchmarks and studies; "all" (the
%   default) every test, as before.
%
%   RESULTS = RUNALLTESTS(Tier="fast", Parallel="auto") runs the tier on a
%   pool of worker processes when the Parallel Computing Toolbox is usable
%   (12.3.2, CI_GUIDE D-27): the tests are cut into chunks of at most a
%   third of an even share per worker, by the durations of the last run on
%   this machine (tempdir, shAnalysisTestDurations.mat; a test not
%   measured yet counts a quarter of a chunk), and the longest chunks start
%   first (tests/shxRunOnPool.m). Each worker gets this session's path, folder, the DATAPOOL,
%   MW_MINGW64_LOC and SHX_* variables, and two computational threads. The
%   tests that write preferences or the saved path, which every worker
%   shares (tests/shxWritesSharedState.m), run serially after the pool.
%   The tiers "speed" and "all" run serially: contention would distort
%   their timings.
%
%   The full console output AND a machine-independent summary are written
%   to tests/runAllTests_results.txt (fixed name, overwritten each run) -
%   upload that file instead of pasting console text, which gets cut off.
%
%   Options
%     SkipPerformance (false)  (1,1) logical  leave out
%                              tests/testPerformance.m
%     Tier ("all")             (1,1) string  "all" | "fast" | "realdata" |
%                              "speed": the tier of each suite to run
%     LogFile ("")             text  the log file; "" is
%                              tests/runAllTests_results.txt
%     Parallel ("auto")        (1,1) string  "auto" | "off": "auto"
%                              uses a pool for the tiers "fast" and
%                              "realdata" when the Parallel Computing
%                              Toolbox is installed and licensed, and
%                              runs serially otherwise; "off" never
%
%   Outputs
%     results  (1,N) matlab.unittest.TestResult  full result array
%              (pass/fail/duration per test; log written to LogFile)
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5); the
%   tiers by Claude (Opus 5.5), 2026-11-29 (v8.0.0); the pool by Claude
%   (Opus 5.5), 10-Dec-2026 (v12.3.2).

arguments
    opts.SkipPerformance (1,1) logical = false
    opts.LogFile {mustBeTextScalar} = ""
    opts.Tier (1,1) string {mustBeMember(opts.Tier, ...
        ["all", "fast", "realdata", "speed"])} = "all"
    opts.Parallel (1,1) string {mustBeMember(opts.Parallel, ...
        ["auto", "off"])} = "auto"
end

root = fileparts(mfilename('fullpath'));
addpath(root, fullfile(root, 'tests'));

logFile = char(opts.LogFile);
if isempty(logFile)
    logFile = fullfile(root, 'tests', 'runAllTests_results.txt');
end
if isfile(logFile), delete(logFile); end
diary(logFile);
cleanupDiary = onCleanup(@() diary('off'));
v = shLowLevel.version();
fprintf('%s v%s test run - %s\n', v.Name, v.Version, char(datetime('now', ...
    Format = 'yyyy-MM-dd HH:mm:ss')));
fprintf('MATLAB %s on %s\n', version, computer);

suites = {'testCorrectness', 'testContract', 'testRobustness', ...
    'testScience'};
if ~opts.SkipPerformance
    suites{end+1} = 'testPerformance';
end

selected = cell(1, numel(suites));
for k = 1:numel(suites)
    suite = testsuite(suites{k});
    if opts.Tier ~= "all"
        names = string({suite.Name});
        isReal = startsWith(names, shxTestTier("realdata"));
        isSpeed = startsWith(names, shxTestTier("speed"));
        switch opts.Tier
            case "realdata", suite = suite(isReal);
            case "speed",    suite = suite(isSpeed);
            otherwise,       suite = suite(~isReal & ~isSpeed);
        end
    end
    selected{k} = suite;
end

clock0 = tic;
if useParallel(opts)
    results = shxRunOnPool(suites, selected, root);
else
    results = matlab.unittest.TestResult.empty;
    for k = 1:numel(suites)
        if isempty(selected{k}), continue; end
        fprintf('\n=== %s ===\n', suites{k});
        results = [results, run(selected{k})]; %#ok<AGROW>
    end
end
wall = toc(clock0);

fprintf('\n================ summary ================\n');
fprintf('  total:  %d\n  passed: %d\n  failed: %d\n  incomplete: %d\n', ...
    numel(results), nnz([results.Passed]), nnz([results.Failed]), ...
    nnz([results.Incomplete]));
fprintf('  wall:   %.1f s (test time %.1f s)\n', wall, sum([results.Duration]));
if any([results.Failed])
    fprintf('  FAILED tests:\n');
    fprintf('    %s\n', results([results.Failed]).Name);
end

% compact per-test table at the end of the log (robust against console
% truncation: the file always holds the complete run)
fprintf('\n---- per-test results ----\n');
for k = 1:numel(results)
    if results(k).Failed, st = 'FAIL';
    elseif results(k).Incomplete, st = 'INC ';
    else, st = 'ok  ';
    end
    fprintf('%s  %7.2fs  %s\n', st, results(k).Duration, results(k).Name);
end
diary('off');
fprintf('\nFull log written to:\n  %s\n', logFile);
end

% =========================================================================
function tf = useParallel(opts)
%USEPARALLEL Whether this run's tests go to a pool: "auto" for the tiers
%   fast and realdata when the Parallel Computing Toolbox is installed and
%   licensed (ver and license are base MATLAB; the pool calls themselves
%   live in tests/shxRunOnPool.m, outside the toolbox).
tf = opts.Parallel == "auto" && any(opts.Tier == ["fast", "realdata"]) && ...
    ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox') ...
    && license('checkout', 'Distrib_Computing_Toolbox');
end
