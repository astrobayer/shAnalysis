function results = shxRunOnPool(suites, selected, root)
%SHXRUNONPOOL runTest_shAnalysis' selected tests on a process pool, in chunks.
%
%   results = shxRunOnPool(suites, selected, root)
%   shxRunOnPool("close")
%
%   DESCRIPTION
%     The pool half of runTest_shAnalysis (12.3.2, CI_GUIDE D-27; the
%     entry point was runAllTests until 13.0.0), kept in tests/
%     because the toolbox itself runs on base MATLAB alone. The tests are
%     packed in their order into chunks of at most a target time - a third
%     of an even share per worker of the measured time, at least 20 s - and
%     the longest chunks start first. A chunk never spans two suites, so
%     each chunk's setupOnce is its own suite's. Durations are those of the
%     last run on this machine (tempdir, shAnalysisTestDurations.mat,
%     written after every chunk); a test not measured yet counts a quarter
%     of the target. Each worker gets this session's path, folder, the
%     variables DATAPOOL, MW_MINGW64_LOC and SHX_*, and two computational
%     threads. A pool already open is used as it is; otherwise one worker
%     per two logical processors is started. Tests that write what every
%     worker shares (shxWritesSharedState) run serially afterwards, in this
%     session. shxRunOnPool("close") closes the open pool, if any, and
%     returns an empty result array: the deep tier calls it before the
%     speed tier, whose timings a pool would distort (13.0.0). DATAPOOL
%     is passed to the workers even when empty, so a pool that was open
%     before the fast tier cleared the variable reads no data pool either.
%
%   INPUTS
%     suites    (1,K) cell of char  suite names, in run order
%     selected  (1,K) cell of matlab.unittest.Test  each suite's tests
%     root      (1,:) char  the toolbox root
%
%   OUTPUTS
%     results   (1,N) matlab.unittest.TestResult  in the serial order:
%               suite by suite, test by test
%
%   ACCURACY
%     Not applicable: no numerical result.
%
%   ERRORS
%     none of its own; the Parallel Computing Toolbox's propagate.
%
%   See also runTest_shAnalysis, shxWritesSharedState, parfeval
%
%   Developed by Matthias Weigelt with the help of Claude (Claude Opus 5.5),
%   10-Dec-2026 (12.3.2); "close" and the always-passed DATAPOOL by Claude
%   (Fable 5.2), 2026-12-11 14:40 UTC (13.0.0).
if nargin == 1 && (ischar(suites) || isstring(suites)) && string(suites) == "close"
    delete(gcp('nocreate'));
    results = matlab.unittest.TestResult.empty;
    return
end
tlist = matlab.unittest.Test.empty;
for k = 1:numel(selected)
    tlist = [tlist, reshape(selected{k}, 1, [])]; %#ok<AGROW>
end
names = string({tlist.Name});
serial = false(1, numel(tlist));
for k = 1:numel(suites)
    in = startsWith(names, string(suites{k}) + "/");
    if any(in)
        file = fullfile(root, 'tests', [suites{k} '.m']);
        serial(in) = shxWritesSharedState(file, string({tlist(in).ProcedureName}));
    end
end

pool = gcp('nocreate');
if isempty(pool)
    nLogical = str2double(getenv('NUMBER_OF_PROCESSORS'));  % Windows: logical
    if ~(isfinite(nLogical) && nLogical >= 1)
        nLogical = maxNumCompThreads('automatic');
    end
    pool = parpool('Processes', max(1, floor(nLogical / 2)));
end
envNames = ["DATAPOOL", "MW_MINGW64_LOC"];
try
    envKeys = reshape(keys(getenv()), 1, []);   % every variable (a dictionary)
catch
    envKeys = strings(1, 0);
end
envNames = unique([envNames, envKeys(startsWith(envKeys, "SHX_"))], 'stable');
envNames = envNames(arrayfun(@(n) ~isempty(getenv(n)), envNames) | ...
    envNames == "DATAPOOL");            % DATAPOOL also when cleared
envValues = arrayfun(@(n) string(getenv(n)), envNames);
wait(parfevalOnAll(pool, @prepareWorker, 0, path, pwd, envNames, envValues));

store = fullfile(tempdir, 'shAnalysisTestDurations.mat');
known = dictionary(string.empty, double.empty);
if isfile(store)
    try
        S = load(store, 'known');
        known = S.known;
    catch
    end
end
par = find(~serial);
est = zeros(1, numel(par));
have = isKey(known, names(par));
est(have) = known(names(par(have)));
target = max(20, sum(est) / (3 * pool.NumWorkers));
est(~have) = target / 4;
% Chunks never span two suites: each chunk is one suite's setupOnce.
suiteOf = extractBefore(names(par), "/");
chunkOf = zeros(1, numel(par));
next = 0;
acc = inf;
for j = 1:numel(par)
    if acc >= target || (j > 1 && suiteOf(j) ~= suiteOf(j - 1))
        next = next + 1;
        acc = 0;
    end
    chunkOf(j) = next;
    acc = acc + est(j);
end
total = accumarray(chunkOf(:), est(:), [next 1]);
[~, order] = sort(total, 'descend');
order = reshape(order, 1, []);
fprintf(['\n=== %d tests in %d chunks on %d workers of 2 threads, the ' ...
    'longest first; %d serially afterwards ===\n'], numel(par), next, ...
    pool.NumWorkers, nnz(serial));
futures = parallel.FevalFuture.empty;
for c = order
    futures(end + 1) = parfeval(pool, @runChunk, 2, tlist(par(chunkOf == c))); %#ok<AGROW>
end
results = matlab.unittest.TestResult.empty;
slot = zeros(1, 0);
for j = 1:numel(futures)
    [i, r, text] = fetchNext(futures);
    fprintf('%s', text);
    results = [results, reshape(r, 1, [])]; %#ok<AGROW>
    slot = [slot, par(chunkOf == order(i))]; %#ok<AGROW>
    known(string({r.Name})) = [r.Duration];
    try
        save(store, 'known');
    catch
    end
end
if any(serial)
    fprintf('\n=== %d tests that write shared state, serially ===\n', nnz(serial));
    r = run(tlist(serial));
    results = [results, reshape(r, 1, [])];
    slot = [slot, find(serial)];
    known(string({r.Name})) = [r.Duration];
    try
        save(store, 'known');
    catch
    end
end
[~, back] = sort(slot);
results = results(back);
end

% =========================================================================
function [r, text] = runChunk(tests) %#ok<INUSD,STOUT> both used inside EVALC
%RUNCHUNK One chunk of tests on a worker, with the serial run's text output.
runner = matlab.unittest.TestRunner.withTextOutput; %#ok<NASGU>
text = evalc('r = runner.run(tests);');
end

% =========================================================================
function prepareWorker(p, folder, envNames, envValues)
%PREPAREWORKER A worker's state, the run's own: path, folder, environment,
%   two computational threads.
path(p);
cd(folder);
for k = 1:numel(envNames)
    setenv(envNames(k), envValues(k));
end
maxNumCompThreads(2);
end
