function rep = profileChains(opts)
%PROFILECHAINS Where the time goes in the main lanes, at realistic sizes.
%
%   rep = profileChains()
%   rep = profileChains(Lanes = ["synthesis", "kalman"], Out = "profile_log.csv")
%
%   DESCRIPTION
%     A measurement, not a test: nothing is asserted. Each lane builds a
%     synthetic workload (no data folder needed, seeded, so every machine
%     runs the same numbers), runs it once to warm the JIT and the
%     Legendre cache, times one plain run, then runs it again under the
%     MATLAB profiler. For every lane it prints the wall time, the ten
%     functions with the largest SELF time (time not spent in a child)
%     and the ten most expensive LINES, and writes all of it to a CSV.
%     The question it answers is the one WP10 must settle before anything
%     is built: in which lane is time spent recomputing what was computed
%     before, and how much of the lane is that.
%
%     Lanes (sizes are the ones the chains are used at, not test sizes):
%       synthesis   shSynthesis, nmax 96, 0.5 deg grid (361 x 720)
%       analysis    shAnalysisGrid rings, nmax 96, from a 0.5 deg grid
%       points      synthesisPoints, nmax 96, 5000 scattered points
%       leakage     leakageCorrect, nmax 60, 500 km Gauss, to convergence
%       kalman      kalmanChain, nmax 16 (P 285), Structure "full",
%                   360 model months, 60 observed months, smoother on
%       regional    regionalKalman, nmax 40, RBF basis on a 25 deg cap,
%                   360 model months, 60 observed months
%     The profiler adds overhead, so `wall` (the plain run) is the
%     number to quote; the profile gives the SHARES.
%
%   OPTIONS
%     Lanes ("all")   (1,:) string  subset of the lane names above
%     Out ("")        (1,1) string  CSV path; "" writes no file
%     TopN (10)       (1,1) double  rows per lane and table
%
%   OUTPUTS
%     rep  (1,1) struct  one field per lane, each with fields
%          wall   (1,1) double  seconds, one plain run after the warm-up
%          funcs  table  name, calls, total, self, share (of profiled time)
%          lines  table  name, line, calls, time, share
%          error  (1,1) string  the error message if the lane failed,
%                 "" otherwise (a failing lane does not stop the others)
%
%   CSV columns: lane, kind ("wall" | "func" | "line" | "error"), rank,
%   name, line, calls, total, self, share. Read it with readtable.
%
%   Run on A8: the CI workflow by hand with the input `profile` set; the
%   CSV is in the run's artifacts. Locally:
%     addpath(fullfile(<toolbox>, 'tools', 'dev')); rep = profileChains();
%
%   Developed by Matthias Weigelt with the help of Claude (Opus 5.5),
%   2026-11-18 (WP10 step 1).
arguments
    opts.Lanes (1,:) string = "all"
    opts.Out (1,1) string = ""
    opts.TopN (1,1) double {mustBeInteger, mustBePositive} = 10
end
known = ["synthesis", "analysis", "points", "leakage", "kalman", "regional"];
lanes = opts.Lanes;
if isscalar(lanes) && lanes == "all"
    lanes = known;
end
bad = setdiff(lanes, known);
if ~isempty(bad)
    error('profileChains:badLane', 'Unknown lane "%s".', bad(1));
end
fprintf('profileChains: MATLAB %s, %d computational threads, %s\n', ...
    version, maxNumCompThreads, char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')));
rows = {};
rep = struct();
for lane = lanes
    fprintf('\n=== %s ===\n', lane);
    r = struct('wall', NaN, 'funcs', table(), 'lines', table(), 'error', "");
    try
        fcn = buildLane(lane);
        fcn();                                   % warm-up: JIT, caches
        t0 = tic;
        fcn();
        r.wall = toc(t0);
        profile('off');
        profile('clear');
        profile('on', '-timer', 'performance');
        fcn();
        profile('off');
        info = profile('info');
        [r.funcs, r.lines] = summarise(info, opts.TopN);
        fprintf('wall %.3f s (plain run)\n', r.wall);
        disp(r.funcs);
        disp(r.lines);
        rows{end + 1} = {lane, "wall", 0, "", NaN, NaN, r.wall, NaN, NaN}; %#ok<AGROW>
        for k = 1:height(r.funcs)
            f = r.funcs(k, :);
            rows{end + 1} = {lane, "func", k, f.name, NaN, f.calls, ...
                f.total, f.self, f.share}; %#ok<AGROW>
        end
        for k = 1:height(r.lines)
            l = r.lines(k, :);
            rows{end + 1} = {lane, "line", k, l.name, l.line, l.calls, ...
                l.time, NaN, l.share}; %#ok<AGROW>
        end
    catch err
        profile('off');
        r.error = string(err.identifier) + ": " + string(err.message);
        fprintf('lane %s FAILED: %s\n', lane, r.error);
        rows{end + 1} = {lane, "error", 0, r.error, NaN, NaN, NaN, NaN, NaN}; %#ok<AGROW>
    end
    rep.(lane) = r;
end
if strlength(opts.Out) > 0 && ~isempty(rows)
    T = cell2table(vertcat(rows{:}), 'VariableNames', ...
        {'lane', 'kind', 'rank', 'name', 'line', 'calls', 'total', 'self', 'share'});
    writetable(T, opts.Out);
    fprintf('\nprofileChains: wrote %s (%d rows)\n', opts.Out, height(T));
end
end

function [funcs, lines] = summarise(info, topN)
% Self time per function (total minus the children's total) and the most
% expensive lines over all functions, each as a share of the profiled
% time, which is the sum of all self times.
ft = info.FunctionTable;
nF = numel(ft);
name = strings(nF, 1);
calls = zeros(nF, 1);
total = zeros(nF, 1);
self = zeros(nF, 1);
lname = strings(0, 1);
lno = zeros(0, 1);
lcalls = zeros(0, 1);
ltime = zeros(0, 1);
for k = 1:nF
    name(k) = string(ft(k).FunctionName);
    calls(k) = ft(k).NumCalls;
    total(k) = ft(k).TotalTime;
    ch = ft(k).Children;
    if isempty(ch)
        self(k) = total(k);
    else
        self(k) = total(k) - sum([ch.TotalTime]);
    end
    el = ft(k).ExecutedLines;
    if ~isempty(el)
        lname = [lname; repmat(name(k), size(el, 1), 1)]; %#ok<AGROW>
        lno = [lno; el(:, 1)]; %#ok<AGROW>
        lcalls = [lcalls; el(:, 2)]; %#ok<AGROW>
        ltime = [ltime; el(:, 3)]; %#ok<AGROW>
    end
end
profiled = max(sum(max(self, 0)), eps);
[~, o] = sort(self, 'descend');
o = o(1:min(topN, nF));
funcs = table(name(o), calls(o), total(o), self(o), self(o) / profiled, ...
    'VariableNames', {'name', 'calls', 'total', 'self', 'share'});
[~, o] = sort(ltime, 'descend');
o = o(1:min(topN, numel(ltime)));
lines = table(lname(o), lno(o), lcalls(o), ltime(o), ltime(o) / profiled, ...
    'VariableNames', {'name', 'line', 'calls', 'time', 'share'});
end

function fcn = buildLane(lane)
% The workload of one lane as a no-argument function handle. Everything
% that is set-up (random fields, series, bases) is built here, outside
% the timed and profiled call.
GM = 3.986004415e14;
R = 6378136.3;
switch lane
    case "synthesis"
        [C, S] = randomField(96, 1);
        la = -90:0.5:90;
        lo = 0:0.5:359.5;
        fcn = @() shLowLevel.shSynthesis(C, S, GM, R, la, lo);
    case "analysis"
        [C, S] = randomField(96, 2);
        la = -89.75:0.5:89.75;
        lo = 0.25:0.5:359.75;
        gr = shLowLevel.shSynthesis(C, S, GM, R, la, lo);
        fcn = @() shLowLevel.shAnalysisGrid(gr, la, lo, 96, Method = "rings");
    case "points"
        [C, S] = randomField(96, 3);
        rng(3);
        np = 5000;
        la = (rand(np, 1) - 0.5) * 178;
        lo = rand(np, 1) * 360;
        rr = R + rand(np, 1) * 1000;
        fcn = @() shLowLevel.synthesisPoints(C, S, GM, R, la, lo, rr);
    case "leakage"
        nmax = 60;
        la = linspace(-89, 89, 2 * nmax + 1);
        nlon = 2 * nmax + 2;
        lo = (0:nlon - 1) * (360 / nlon);
        [LO, LA] = meshgrid(lo, la);
        mask = double(acosd(sind(15) * sind(LA) + cosd(15) * cosd(LA) ...
            .* cosd(LO - 30)) <= 6);
        [Cm, Sm] = shLowLevel.shAnalysisGrid(mask, la, lo, nmax);
        Wg = shLowLevel.shGaussianWeights(nmax, 500);
        obs = shLowLevel.shSynthesis(Cm .* Wg(:), Sm .* Wg(:), GM, R, la, lo);
        fcn = @() shLowLevel.leakageCorrect(obs, la, lo, Filter = "gauss500", ...
            Mask = mask, Nmax = nmax, Quiet = true);
    case "kalman"
        [tsm, tsObs, ep] = varSeries(16, 360, 60, 4);
        fcn = @() shLowLevel.kalmanChain(tsObs, ModelSeries = tsm, Epochs = ep);
    case "regional"
        [tsm, tsObs, ep, idx] = varSeries(40, 360, 60, 5);
        B = shLowLevel.regionalBasis(idx, @(la, lo) double(acosd( ...
            sind(50) * sind(la) + cosd(50) * cosd(la) .* cosd(lo - 10)) <= 25));
        fcn = @() shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, Epochs = ep);
end
end

function [C, S] = randomField(L, seed)
% A field with a Kaula-like 1/n^2 spectrum, about 1e-9 at degree 10.
rng(seed);
n = (0:L)';
amp = 1e-7 ./ max(n, 1) .^ 2;
C = tril(randn(L + 1) .* amp);
S = tril(randn(L + 1) .* amp, -1);
C(1:2, :) = 0;
S(1:2, :) = 0;
end

function [tsm, tsObs, ep, idx] = varSeries(nmax, nModel, nObs, seed)
% A diagonal VAR(1) in SH with a 1/(n+1)^2 signal (testCorrectness'
% kalmanSHFixture, larger): NMODEL model months, then NOBS observed months
% with sigmas of 1-2e-11, every fourth missing.
rng(seed);
idx = shLowLevel.shIndex(nmax);
P = idx.P;
dec = 1 ./ (idx.n(:) + 1) .^ 2;
phi = 0.7 + 0.2 * rand(P, 1);
q = dec * 1e-9 .* sqrt(1 - phi .^ 2);
X = zeros(P, nModel + nObs);
X(:, 1) = dec * 1e-9 .* randn(P, 1);
for k = 2:nModel + nObs
    X(:, k) = phi .* X(:, k - 1) + q .* randn(P, 1);
end
sig = 1e-11 * (1 + rand(P, 1));
tsm = vecSeries(X(:, 1:nModel), 1990 + ((1:nModel)' - 0.5) / 12, idx, []);
ep = 1990 + nModel / 12 + ((1:nObs)' - 0.5) / 12;
keep = mod(0:nObs - 1, 4) ~= 3;
Lobs = X(:, nModel + 1:end) + sig .* randn(P, nObs);
tsObs = vecSeries(Lobs(:, keep), ep(keep), idx, sig);
end

function ts = vecSeries(X, ep, idx, sig)
% An shSeries from coefficient vectors in IDX order (testCorrectness'
% helper of the same name), with a constant formal sigma when SIG is set.
n1 = idx.Lmax + 1;
nT = size(X, 2);
[Cs, Ss, sC, sS] = deal(zeros(n1, n1, nT));
for t = 1:nT
    [Cs(:, :, t), Ss(:, :, t)] = shLowLevel.csFromVec(X(:, t), idx);
    if ~isempty(sig)
        [sC(:, :, t), sS(:, :, t)] = shLowLevel.csFromVec(sig, idx);
    end
end
if isempty(sig)
    ts = shSeries(Cs, Ss = Ss, Epochs = ep);
else
    ts = shSeries(Cs, Ss = Ss, Epochs = ep, SigmaCs = sC, SigmaSs = sS);
end
end
