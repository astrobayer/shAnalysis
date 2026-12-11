function tests = testRobustness
%TESTROBUSTNESS Edge-case and degenerate-input tests for shAnalysis v2.
%
%   Covers: NaN handling, missing GAX epochs, single-epoch series,
%   rank-deficient basin sets (ridge path), poles in the synthesis grid,
%   zero fields, degenerate destriping parameters, gzip round trips, and
%   corrupted/empty gfc files.
%
%   Run:  results = runtests('testRobustness');
%
%   Claude (Fable 5), 2026-08-07.
%   Developed by Matthias Weigelt with the help of Claude (Fable 5).

tests = functiontests(localfunctions);
end

function setupOnce(tc)
here = fileparts(mfilename('fullpath'));
root = fileparts(here);
addpath(root);
tc.TestData.dataDir = shxTestDataDir();
shLowLevel.legendreCached('clear');
end

function g = randomField(nmax, epoch)
rng(11);
C = tril(randn(nmax+1)) * 1e-9; S = tril(randn(nmax+1), -1) * 1e-9;
g = shCoefficients(C, S, Epoch = epoch, ProductType = "GSM");
end

function ts = randomSeries(nmax, T)
rng(12);
mL  = tril(true(nmax+1));           % tril does not accept 3-D input
mL1 = tril(true(nmax+1), -1);
Cs = (mL  .* randn(nmax+1, nmax+1, T)) * 1e-9;
Ss = (mL1 .* randn(nmax+1, nmax+1, T)) * 1e-9;
ts = shSeries(Cs, Ss = Ss, Epochs = 2020 + (0:T-1)'/12, ProductType = "GSM");
end

% ----------------------------------------------------------- NaN handling
function testNaNMonthMeanOmitnan(tc)
ts = randomSeries(6, 8);
Cs = ts.Cs; Cs(:,:,4) = NaN;
tsN = shSeries(Cs, Ss = ts.Ss, Epochs = ts.epochs);
m = tsN.mean(Omitnan = true);                   % must not propagate NaN
verifyTrue(tc, all(isfinite(m.C(:))));
mBad = tsN.mean(Omitnan = false);
verifyTrue(tc, all(isnan(mBad.C(:))));
% ... but the filter chain must refuse NaN stacks loudly:
verifyError(tc, @() tsN.gaussian(300), 'shSeries:stack:nanInSeries');
verifyError(tc, @() tsN.filter("tvANS"), 'shSeries:stack:nanInSeries');
end

% -------------------------------------------------------- GAX edge cases
function testRestoreAllowMissing(tc)
gsm = randomSeries(6, 6);
gadC = gsm.Cs * 0.1; gadS = gsm.Ss * 0.1;
% GAX series missing the last two months
gad = shSeries(gadC(:,:,1:4), Ss = gadS(:,:,1:4), ...
    Epochs = gsm.epochs(1:4), ProductType = "GAD");
out = gsm.restore(gad, AllowMissing = true);
% matched epochs changed, unmatched untouched
verifyEqual(tc, out.Cs(:,:,1), gsm.Cs(:,:,1) + gadC(:,:,1), RelTol = 1e-14);
verifyEqual(tc, out.Cs(:,:,6), gsm.Cs(:,:,6), AbsTol = 0);
verifyEqual(tc, out.productType, "GSM+GAD");
verifySubstring(tc, char(out.history(end)), '4/6');
end

% ------------------------------------------------------ tiny/degenerate T
function testSingleEpochSeries(tc)
ts = randomSeries(6, 1);
m = ts.mean;                                    % mean of one epoch = itself
verifyEqual(tc, m.C, ts.Cs(:,:,1), AbsTol = 0);
verifyError(tc, @() ts.climatology(), 'shSeries:climatology:tooFewEpochs');
end

% ------------------------------------------------- rank-deficient basins
function testRankDeficientBasinsRidge(tc)
ts = randomSeries(10, 24);
[tsF, op] = ts.filter("tvANS");                 %#ok<ASGLU>
idx = shLowLevel.shIndex(ts.nmax, Nmin = 2);
rng(13);
b = randn(idx.P, 1);
B = [b, b];                                     % exactly collinear pair
% Ridge = 0 would invert a singular (B'SB); the ridge path must survive.
avg = ts.basinAverage(B / norm(b)^2 * idx.P, Deconvolve = true, ...
    Op = op, Ridge = 1e-6);
verifyTrue(tc, all(isfinite(avg(:))));
verifySize(tc, avg, [2, ts.nEpochs]);
end

% -------------------------------------------------------- synthesis edges
function testSynthesisAtPoles(tc)
g = randomField(15, 2020);
[grid, ~, ~] = g.synthesis([-90, 0, 90], 0:30:330);
verifyTrue(tc, all(isfinite(grid(:))));
% at the poles only m=0 survives: no longitude dependence
verifyEqual(tc, grid(1,:), grid(1,1)*ones(1,12), RelTol = 1e-12);
verifyEqual(tc, grid(3,:), grid(3,1)*ones(1,12), RelTol = 1e-12);
end

function testSynthesisNonMonotonicLat(tc)
g = randomField(10, 2020);
latA = [-30, 45, 10]; lon = 0:60:300;
gridA = g.synthesis(latA, lon);
for k = 1:3
    gk = g.synthesis(latA(k), lon);
    verifyEqual(tc, gridA(k,:), gk, RelTol = 1e-13);
end
end

function testZeroField(tc)
z = shCoefficients(zeros(11), zeros(11), Epoch = 2020);
z2 = z.destripe().gaussian(500);
verifyEqual(tc, z2.C, zeros(11), AbsTol = 0);
grid = z2.synthesis(-60:30:60, 0:90:270);
verifyEqual(tc, grid, zeros(5, 4), AbsTol = 0);
spec = z.degreeRMS;
verifyEqual(tc, spec.degRMS, zeros(size(spec.degRMS)), AbsTol = 0);
end

% ------------------------------------------------------- degenerate opts
function testDestripeMinOrderAboveNmax(tc)
g = randomField(10, 2020);
g2 = g.destripe(MinOrder = 99);                 % nothing to filter
verifyEqual(tc, g2.C, g.C, AbsTol = 0);
verifyEqual(tc, g2.S, g.S, AbsTol = 0);
end

function testGaussianTinyAndHugeRadius(tc)
g = randomField(20, 2020);
gT = g.gaussian(1);                             % ~no smoothing
verifyEqual(tc, gT.C, g.C, RelTol = 1e-3);
gH = g.gaussian(20000);                         % kills high degrees
specH = gH.degreeRMS; specG = g.degreeRMS;
verifyLessThan(tc, specH.degRMS(end), 1e-3 * specG.degRMS(end));
verifyTrue(tc, all(isfinite(gH.C(:))));         % recursion must not blow up
end

% ------------------------------------------------------------- file I/O
function testWriteGzipRoundtrip(tc)
g = randomField(8, 2020.5);
f = fullfile(tempdir, 'robust_rt.gfc');
g.write(f);
gzip(f); gz = [f '.gz'];
tc.addTeardown(@() cellfun(@delete, {f, gz}));
g2 = shCoefficients.read(gz);
verifyEqual(tc, g2.C, g.C, AbsTol = 1e-22);
verifyEqual(tc, g2.S, g.S, AbsTol = 1e-22);
verifyEqual(tc, g2.GM, g.GM, RelTol = 1e-14);
end

function testEmptyAndCorruptGFC(tc)
% header only, no data records
f1 = fullfile(tempdir, 'robust_empty.gfc');
fid = fopen(f1, 'w');
fprintf(fid, 'product_type gravity_field\nend_of_head\n');
fclose(fid);
tc.addTeardown(@() delete(f1));
verifyError(tc, @() shCoefficients.read(f1), 'shLowLevel:shReadGFC:noData');

% junk lines between valid records must be skipped, not crash
f2 = fullfile(tempdir, 'robust_junk.gfc');
fid = fopen(f2, 'w');
fprintf(fid, 'earth_gravity_constant 3.986004415e14\nradius 6378136.3\n');
fprintf(fid, 'end_of_head\n');
fprintf(fid, 'gfc 0 0 1.0 0.0\n');
fprintf(fid, 'this line is garbage and has no numbers\n');
fprintf(fid, 'gfc 2 0 -4.84e-4 0.0\n');
fclose(fid);
tc.addTeardown(@() delete(f2));
g = shCoefficients.read(f2);
verifyEqual(tc, g.C(1,1), 1.0);
verifyEqual(tc, g.C(3,1), -4.84e-4);
end

% ---------------------------------------------- gfct without variableTerms
function testEvalAtOnStaticModel(tc)
f = fullfile(tc.TestData.dataDir, 'test_static.gfc');
g = shCoefficients.read(f);
% static model: evalAt must be an identity AND must say so - the warning
% is part of the contract, so assert it (verifyWarning also captures it,
% keeping the test log clean)
g2 = verifyWarning(tc, @() g.evalAt(2020.0), 'shLowLevel:shEvalGFCT:staticModel');
verifyEqual(tc, g2.C, g.C, AbsTol = 0);
end

% =================================================================== v2.1
function testTN13SyntheticRoundTrip(tc)
% synthetic TN-13 file in the documented GRCOF2 layout -> parse -> apply
f = [tempname '.txt'];
fid = fopen(f, 'w');
fprintf(fid, 'HEADER: GRACE Technical Note 13 (synthetic fixture)\n');
fprintf(fid, 'GRCOF2    1    0  1.2e-10  0.0      3.0e-11  0.0      20080401.0000 20080430.2359\n');
fprintf(fid, 'GRCOF2    1    1 -4.0e-10  2.5e-10  3.1e-11  3.2e-11  20080401.0000 20080430.2359\n');
fprintf(fid, 'GRCOF2    1    0  1.3e-10  0.0      3.0e-11  0.0      20080501.0000 20080531.2359\n');
fprintf(fid, 'GRCOF2    1    1 -4.1e-10  2.6e-10  3.1e-11  3.2e-11  20080501.0000 20080531.2359\n');
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
tn = shLowLevel.readTN13(f);
verifyEqual(tc, numel(tn.epochs), 2);
verifyEqual(tc, tn.C10(1), 1.2e-10);
verifyEqual(tc, tn.S11(2), 2.6e-10);
verifyGreaterThan(tc, tn.epochs(1), 2008.2);
verifyLessThan(tc, tn.epochs(1), 2008.4);
% apply to a coefficient set with a matching epoch
g = shCoefficients(zeros(4), zeros(4), Epoch = tn.epochs(1));
g1 = g.addDegree1(tn);
verifyEqual(tc, g1.C(2,1), 1.2e-10);
verifyEqual(tc, g1.C(2,2), -4.0e-10);
verifyEqual(tc, g1.S(2,2), 2.5e-10);
verifyEqual(tc, g1.sigmaS(2,2), 3.2e-11);
end

function testSINEXCovaRoundTrip(tc)
% synthetic SINEX with SOLUTION/ESTIMATE + lower-triangular COVA
f = [tempname '.snx'];
fid = fopen(f, 'w');
fprintf(fid, '%%=SNX 2.02\n+SOLUTION/ESTIMATE\n');
fprintf(fid, '*INDEX TYPE N M ...\n');
fprintf(fid, '  1 CN 2 0  X  A  1  -4.84e-04 1.0e-11\n');
fprintf(fid, '  2 CN 2 1  X  A  1   2.03e-06 1.1e-11\n');
fprintf(fid, '  3 SN 2 1  X  A  1   1.40e-06 1.2e-11\n');
fprintf(fid, '-SOLUTION/ESTIMATE\n+SOLUTION/MATRIX_ESTIMATE L COVA\n');
fprintf(fid, ' 1 1  4.0e-22\n 2 1  1.0e-23  9.0e-22\n 3 1  0.0  2.0e-23  1.6e-21\n');
fprintf(fid, '-SOLUTION/MATRIX_ESTIMATE L COVA\n%%ENDSNX\n');
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
snx = shLowLevel.readSINEX(f);
verifyEqual(tc, snx.kind, 'COVA');
verifyEqual(tc, snx.x, [-4.84e-04; 2.03e-06; 1.40e-06]);
verifyEqual(tc, snx.M(1,1), 4.0e-22);
verifyEqual(tc, snx.M(1,2), 1.0e-23);          % symmetrized
verifyEqual(tc, snx.M(3,2), 2.0e-23);
verifyTrue(tc, issymmetric(snx.M));
end

function testSINEXNeqInversionAndReorder(tc)
% NEQ block inverted to covariance, then reordered to a shIndex ordering
f = [tempname '.snx'];
fid = fopen(f, 'w');
fprintf(fid, '%%=SNX 2.02\n+SOLUTION/ESTIMATE\n');
fprintf(fid, '  1 SN 2 1 X A 1  1.40e-06 1.0e-11\n');   % file order: SN first
fprintf(fid, '  2 CN 2 0 X A 1 -4.84e-04 1.0e-11\n');
fprintf(fid, '  3 CN 2 1 X A 1  2.03e-06 1.0e-11\n');
fprintf(fid, '-SOLUTION/ESTIMATE\n+SOLUTION/NORMAL_EQUATION_MATRIX U\n');
fprintf(fid, ' 1 1  2.0e21  1.0e19  0.0\n 2 2  4.0e21  2.0e19\n 3 3  1.0e21\n');
fprintf(fid, '-SOLUTION/NORMAL_EQUATION_MATRIX U\n%%ENDSNX\n');
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
idx = struct('n', [2;2;2], 'm', [0;1;1], 'cs', [0;0;1], 'P', 3);
snx = shLowLevel.readSINEX(f, Output = "covariance", Idx = idx);
verifyEqual(tc, snx.kind, 'COVA');
verifyEqual(tc, snx.x, [-4.84e-04; 2.03e-06; 1.40e-06], 'AbsTol', 0);
% covariance must be inv(NEQ) reordered: check against direct computation
Nq = [2.0e21 1.0e19 0.0; 1.0e19 4.0e21 2.0e19; 0.0 2.0e19 1.0e21];
Cv = inv(Nq);
perm = [2 3 1];                                 % file rows in idx order
verifyEqual(tc, snx.M, Cv(perm, perm), 'RelTol', 1e-10);
end

function testICGEM2PiecewiseEval(tc)
% two gfct pieces + interval-limited trnd/periodic terms
f = [tempname '.gfc'];
fid = fopen(f, 'w');
fprintf(fid, ['product_type gravity_field\nmodelname T2\n' ...
    'earth_gravity_constant 3.986004415E+14\nradius 6378136.3\n' ...
    'max_degree 2\nformat icgem2.0\nerrors formal\nend_of_head ====\n']);
fprintf(fid, 'gfc  2 1  1.0e-06 2.0e-06 0 0\n');
fprintf(fid, 'gfct 2 0 -4.0e-04 0.0 0 0 20100101 20150101\n');
fprintf(fid, 'gfct 2 0 -5.0e-04 0.0 0 0 20150101 20200101\n');
fprintf(fid, 'trnd 2 0  1.0e-11 0.0 0 0 20150101 20200101\n');
fprintf(fid, 'acos 2 0  2.0e-11 0.0 0 0 20100101 20200101 1.0\n'); % 2.0: t0 t1 per
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
model = shLowLevel.shReadGFC(f);
% at 2012.0: first piece, no trend (inactive), annual cos with t0=2010.0
[Ct, ~] = shLowLevel.shEvalGFCT(model, 2012.0);
verifyEqual(tc, Ct(3,1), -4.0e-04 + 2.0e-11*cos(2*pi*2.0), 'RelTol', 1e-12);
verifyEqual(tc, Ct(3,2), 1.0e-06);              % static gfc untouched
% at 2016.5: second piece + trend from its own t0 (2015.0) + annual
[Ct2, ~] = shLowLevel.shEvalGFCT(model, 2016.5);
expected = -5.0e-04 + 1.0e-11*1.5 + 2.0e-11*cos(2*pi*6.5);
verifyEqual(tc, Ct2(3,1), expected, 'RelTol', 1e-10);
% C/S expose the most recent piece
verifyEqual(tc, model.C(3,1), -5.0e-04);
end

function testRealITSGGraceRead(tc)
% real ITSG-Grace2018 monthly solution (downloaded from TU Graz):
% header constants, completeness, physically plausible C20, finite sigmas
f = fullfile(tc.TestData.dataDir, 'ITSG-Grace2018_n60_2008-04.gfc');
verifyTrue(tc, isfile(f), 'real ITSG GRACE file not present');
g = shCoefficients.read(f, Epoch = 2008 + 3.5/12);
verifyEqual(tc, g.nmax, 60);
verifyEqual(tc, g.GM, 3.9860044150e14);
verifyEqual(tc, g.R, 6.3781363000e6);
verifyEqual(tc, g.C(1,1), 1, 'AbsTol', 1e-12);          % C00 = 1
verifyEqual(tc, g.C(3,1), -4.84e-4, 'AbsTol', 1e-6);    % C20 ballpark
verifyTrue(tc, all(isfinite(g.sigmaC(3:end,1))));        % formal errors
verifyGreaterThan(tc, nnz(g.C), 1800);                   % complete triangle populated
spec = g.degreeRMS();
verifyTrue(tc, all(isfinite(spec.degAmplitude(2:end))));
end

function testRealGraceFORead(tc)
% real GRACE-FO operational solution (2025-12) reads identically
f = fullfile(tc.TestData.dataDir, 'ITSG-Grace_operational_n60_2025-12.gfc');
verifyTrue(tc, isfile(f), 'real GRACE-FO file not present');
g = shCoefficients.read(f, Epoch = 2025 + 11.5/12);
verifyEqual(tc, g.nmax, 60);
verifyEqual(tc, g.C(3,1), -4.84e-4, 'AbsTol', 1e-6);
verifyTrue(tc, all(isfinite(g.sigmaC(3:end,1))));
% the two real files must differ (different months/missions)
f2 = fullfile(tc.TestData.dataDir, 'ITSG-Grace2018_n60_2008-04.gfc');
g2 = shCoefficients.read(f2);
verifyGreaterThan(tc, max(abs(g.C(:) - g2.C(:))), 0);
end

function testAnalysisSingleRing(tc)
% degenerate: one latitude ring cannot separate degrees -> rankDeficient
lon = (0:29) * 12;
g = ones(1, 30);
verifyError(tc, @() shLowLevel.shAnalysisGrid(g, 10, lon, 4, Method = "rings"), ...
    'shLowLevel:shAnalysisGrid:rankDeficient');
% but with Kaula it returns finite coefficients
[C, S] = shLowLevel.shAnalysisGrid(g, 10, lon, 4, Method = "rings", Kaula = 1);
verifyTrue(tc, all(isfinite(C(:))) && all(isfinite(S(:))));
end

function testRealSINEXFixture(tc)
% REAL ITSG-Grace2018 n96 SINEX content (truncated fixture, TU Graz):
% verifies the actual layout "CN 2 -- 0 08:107:00000 ---- 2 val sig"
% (CODE=degree, SOLN=order, PT='--') and the 12x12 NEQ principal
% submatrix. Expected numbers cross-checked in Python.
f = fullfile(tc.TestData.dataDir, 'ITSG-Grace2018_n96_2008-04_head12.snx');
verifyTrue(tc, isfile(f), 'real SINEX fixture not present');
snx = shLowLevel.readSINEX(f);
verifyEqual(tc, snx.kind, 'NEQ');
verifyEqual(tc, numel(snx.x), 12);
verifyEqual(tc, snx.n(1:6), [2;2;2;2;2;3]);
verifyEqual(tc, snx.m(1:6), [0;1;1;2;2;0]);
verifyEqual(tc, snx.cs(1:6), [0;0;1;0;1;0]);
verifyEqual(tc, snx.x(1), -4.84169356322812e-04, 'AbsTol', 0);
verifyEqual(tc, snx.x(4),  2.43934829341615e-06, 'AbsTol', 0);
verifyEqual(tc, snx.x(5), -1.40033136191992e-06, 'AbsTol', 0);
verifyEqual(tc, snx.sig(1), 1.13782e-11, 'AbsTol', 0);
% NEQ -> covariance (Cholesky inversion of the PD 12x12 submatrix);
% expected sigmas from independent numpy inversion
snxC = shLowLevel.readSINEX(f, Output = "covariance");
verifyEqual(tc, snxC.kind, 'COVA');
verifyTrue(tc, issymmetric(snxC.M) || norm(snxC.M - snxC.M', 'fro') < 1e-30);
sd = sqrt(diag(snxC.M));
verifyEqual(tc, sd(1), 1.08211427e-11, 'RelTol', 1e-6);
verifyEqual(tc, sd(2), 2.87455389e-12, 'RelTol', 1e-6);
verifyEqual(tc, sd(3), 3.04963470e-12, 'RelTol', 1e-6);
% Index reorder into an explicit target ordering
idx = struct('n', [3;2;2], 'm', [0;0;1], 'cs', [0;0;1], 'P', 3);
snxR = shLowLevel.readSINEX(f, Idx = idx);
verifyEqual(tc, snxR.x(1), 9.57262594695377e-07, 'AbsTol', 0);   % C30
verifyEqual(tc, snxR.x(2), -4.84169356322812e-04, 'AbsTol', 0);  % C20
verifyEqual(tc, snxR.x(3), 1.44480342951435e-09, 'AbsTol', 0);   % S21
end

function testSINEXTruncatedMatrixErrors(tc)
% matrix indices beyond the parameter list must fail loudly, not crash
f = [tempname '.snx'];
fid = fopen(f, 'w');
fprintf(fid, '%%=SNX 2.02\n+SOLUTION/ESTIMATE\n');
fprintf(fid, ' 1 CN 2 -- 0 08:107:00000 ---- 2 -4.84e-04 1.1e-11\n');
fprintf(fid, '-SOLUTION/ESTIMATE\n+SOLUTION/NORMAL_EQUATION_MATRIX U\n');
fprintf(fid, ' 1 1 1.0e21 2.0e19 3.0e19\n');    % j+2 = 3 > Q = 1
fprintf(fid, '-SOLUTION/NORMAL_EQUATION_MATRIX U\n%%ENDSNX\n');
fclose(fid);
cleanup = onCleanup(@() delete(f)); %#ok<NASGU>
verifyError(tc, @() shLowLevel.readSINEX(f), 'shLowLevel:readSINEX:badMatrixIndex');
end

function testSetupPathIdempotent(tc)
% in the test environment the toolbox is already on the path: setup must
% detect that and change nothing. A temporary pool: the catalogue setup
% prints never reads the user's pool in a test.
p0 = path;
restore = onCleanup(@() path(p0)); %#ok<NASGU>
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
s = setup_shAnalysis(Save = false, Docs = false, Quiet = true);
verifyEqual(tc, s.pathAction, "already-on-path");
verifyEqual(tc, path, p0);
% the path alone needs no data folder: s.dataFolder is what the one
% resolver finds, without creating it
verifyEqual(tc, s.dataFolder, string(df));
verifyFalse(tc, isfolder(df));
verifyFalse(tc, any([s.catalogue.present]));
end

function testRealTN14GSFC(tc)
% REAL GSFC TN-14 C20/C30 file (v.3, snapshot retrieved from GFZ ISDC
% 2026-08-07): 258 solution windows, starts 2002.2548 .. 2026.4137,
% last window stop 2026.4959; C30 valid from 2012.16 (GRACE-FO era
% backfilled by SLR). Head values are immutable history and pinned
% exactly (independent Python parse of the 10-column layout). The
% epochs come from the MJD columns 1 (START) and 9 (STOP), as decimal
% years (numerics review 9.3.1, 19d): MJD 52368 = 4 April 2002, 52395
% = 1 May 2002, 55987 = 1 March 2012, 61192 = 1 June 2026, 61222 =
% 1 July 2026; tolerance 1e-12 yr, 4 ulp of a decimal year. Tail
% checks are lower bounds so a refreshed upstream file with additional
% months still passes.
f = fullfile(tc.TestData.dataDir, 'TN-14_C30_C20_SLR_GSFC.txt');
verifyTrue(tc, isfile(f), 'real TN-14 file not present');
tn = shLowLevel.readTN14(f);
verifyGreaterThanOrEqual(tc, numel(tn.epochs), 258);
verifyEqual(tc, tn.C20(1), -4.8416934147454e-04, 'AbsTol', 0);
verifyEqual(tc, tn.sigmaC20(1), 0.1628e-10, 'AbsTol', 1e-16);
verifyEqual(tc, tn.epochStart(1), 2002 + 93/365, 'AbsTol', 1e-12);
verifyEqual(tc, tn.epochStop(1), 2002 + 120/365, 'AbsTol', 1e-12);
verifyGreaterThanOrEqual(tc, tn.epochStart(end), 2026 + 151/365 - 1e-12);
verifyGreaterThanOrEqual(tc, tn.epochStop(end), 2026 + 181/365 - 1e-12);
verifyGreaterThan(tc, tn.epochStop(end), tn.epochStart(end));
verifyTrue(tc, all(isfinite(tn.C20)));
firstC30 = find(isfinite(tn.C30), 1);
verifyEqual(tc, tn.epochStart(firstC30), 2012 + 60/366, 'AbsTol', 1e-12);
verifyTrue(tc, all(diff(tn.epochStart) > 0));
end

function testRealTN13CSRJPL(tc)
% REAL CSR and JPL TN-13 files (RL06.3, retrieved from GFZ ISDC
% 2026-08-07): same GRCOF2 layout as GFZ, 256 paired months each,
% 2002-04 .. 2026-04. Reference values pinned from an independent
% Python parse; cross-provider C10 correlation vs the GFZ file 0.995
% (annual geocenter signal is common to all providers).
d = tc.TestData.dataDir;
fC = fullfile(d, 'TN-13_GEOC_CSR_RL06.3.txt');
fJ = fullfile(d, 'TN-13_GEOC_JPL_RL06.3.txt');
verifyTrue(tc, isfile(fC) && isfile(fJ), 'CSR/JPL TN-13 not present');
tnC = shLowLevel.readTN13(fC);
tnJ = shLowLevel.readTN13(fJ);
for tn = [tnC, tnJ]
    verifyEqual(tc, numel(tn.epochs), 256);
    verifyTrue(tc, all(isfinite(tn.C10) & isfinite(tn.C11) & ...
        isfinite(tn.S11)));
    verifyTrue(tc, all(tn.sigmaC10 > 0 & tn.sigmaC11 > 0 & tn.sigmaS11 > 0));
    verifyTrue(tc, all(diff(tn.epochs) > 0));
    verifyGreaterThan(tc, max(diff(tn.epochs)), 1.0);   % mission gap
end
verifyEqual(tc, tnC.C10(1), 5.120437146e-10, 'AbsTol', 0);
verifyEqual(tc, tnJ.C10(1), 4.839777801e-10, 'AbsTol', 0);
verifyEqual(tc, tnC.C11(end), 1.256366494e-10, 'AbsTol', 0);
verifyEqual(tc, tnJ.S11(end), 2.394137498e-10, 'AbsTol', 0);
% cross-provider consistency vs the GFZ file (epoch-matched)
fG = fullfile(d, 'TN-13_GEOC_GFZ_RL06_3.txt');
if isfile(fG)
    tnG = shLowLevel.readTN13(fG);
    [ok, iC] = ismember(round(tnG.epochs, 6), round(tnC.epochs, 6));
    r = corrcoef(tnG.C10(ok), tnC.C10(iC(ok)));
    verifyGreaterThan(tc, r(1, 2), 0.9);
end
% the completion chain accepts the CSR file on the real ITSG month
fI = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
if isfile(fI)
    g = shCoefficients.read(fI, Epoch = 2008 + 3.5/12);
    g1 = g.addDegree1(tnC);
    verifyEqual(tc, g1.C(2, 1), 2.630331004e-10, 'AbsTol', 0);
end
end

function testUserSuppliedDDKFiles(tc)
% realdata (v8.0.0): validate EVERY Wbd_* binary in the DDK folder of the
% pool (shLowLevel.dataLocation("DDKFolder"), default <dataFolder>/DDK);
% skips without one. The committed excerpt is cut to degree 30 and is
% not one of them. All eight released files were
% parsed and validated externally (Python, 2026-08-07): BIN v2.1
% BDFULLV0, Lmax 120, 241 blocks, pack fully consumed, and the
% diagonal gains strictly ordered with the regularization strength
% DDK1 (a_1d14) .. DDK8 (a_5d9). This test re-runs the structural and
% ordering checks on whatever subset is available locally.
dd = shLowLevel.dataLocation("DDKFolder", MustExist = true);
assumeTrue(tc, strlength(dd) > 0, ['no DDK folder in the pool: place ' ...
    'the released Wbd_2-120.a_* files in <pool>/GravityField/DDK']);
files = dir(fullfile(dd, 'Wbd_2-120.a_*'));
assumeNotEmpty(tc, files, "no Wbd_2-120.a_* file in " + dd);

strength = zeros(numel(files), 1); gain60 = zeros(numel(files), 1);
keep = true(numel(files), 1);
for k = 1:numel(files)
    W = shLowLevel.readDDK(fullfile(files(k).folder, files(k).name));
    verifyEqual(tc, W.nmax, 120);
    verifyEqual(tc, numel(W.blocks), 241);
    b0 = W.blocks(1);                       % m = 0, C, degrees 2..120
    verifyEqual(tc, b0.m, 0);
    dg = diag(b0.M);
    verifyTrue(tc, all(dg > 0 & dg < 1.02), ...
        sprintf('%s: m=0 diagonal gains outside (0, 1.02)', ...
        files(k).name));
    tok = regexp(files(k).name, 'a_(\d)d(\d+)p', 'tokens', 'once');
    if isempty(tok)                          % non-canonical user name:
        keep(k) = false;                     % structural checks only
        continue
    end
    strength(k) = str2double(tok{1}) * 10^str2double(tok{2});
    gain60(k) = dg(60 - b0.n(1) + 1);
end
strength = strength(keep); gain60 = gain60(keep);
files = files(keep);   % ordering check on canonical names only
if numel(files) > 1                          % stronger filter, lower gain
    [~, order] = sort(strength, 'descend');
    verifyTrue(tc, all(diff(gain60(order)) > 0), ...
        'DDK gain(n=60, m=0) not monotone with regularization strength');
end
end

function testRealTN13GFZ(tc)
% REAL GFZ TN-13 geocenter file (RL06.3, user-supplied): 256 months
% 2002-04 .. 2026-04, perfectly paired GRCOF2 lines, layout
% "GRCOF2 n m Clm Slm sigC sigS begin end" with yyyymmdd.hhmm epochs.
% Expected numbers cross-checked with an independent Python parse.
f = fullfile(tc.TestData.dataDir, 'TN-13_GEOC_GFZ_RL06_3.txt');
verifyTrue(tc, isfile(f), 'real TN-13 file not present');
tn = shLowLevel.readTN13(f);
verifyEqual(tc, numel(tn.epochs), 256);
verifyTrue(tc, all(isfinite(tn.C10) & isfinite(tn.C11) & isfinite(tn.S11)));
verifyTrue(tc, all(diff(tn.epochs) > 0));
% first month (2002-04-05 .. 2002-05-01)
verifyEqual(tc, tn.C10(1), 5.462244001e-10, 'AbsTol', 0);
verifyEqual(tc, tn.sigmaC10(1), 4.4585e-11, 'AbsTol', 0);
verifyEqual(tc, tn.epochStart(1), 2002.2575342465752, 'RelTol', 1e-12);
verifyEqual(tc, tn.epochs(1), 2002.2931506849313, 'RelTol', 1e-12);
% last month (2026-04)
verifyEqual(tc, tn.C11(end), 7.519802514e-11, 'AbsTol', 0);
verifyEqual(tc, tn.S11(end), 3.085246609e-10, 'AbsTol', 0);
verifyEqual(tc, tn.epochs(end), 2026.2876712328766, 'RelTol', 1e-12);
% the GRACE <-> GRACE-FO gap must be visible in the sampling
verifyGreaterThan(tc, max(diff(tn.epochs)), 1.0);
end

function testRealTN13ChainWithITSG(tc)
% full degree-1 chain on REAL data: ITSG-Grace2018 2008-04 monthly
% solution + GFZ TN-13 month 2008-04 (mid-epoch 2008.2896, within the
% 0.05-yr tolerance of the file epoch 2008+3.5/12)
fG = fullfile(tc.TestData.dataDir, 'ITSG-Grace2018_n60_2008-04.gfc');
fT = fullfile(tc.TestData.dataDir, 'TN-13_GEOC_GFZ_RL06_3.txt');
verifyTrue(tc, isfile(fG) && isfile(fT), 'real files not present');
g = shCoefficients.read(fG, Epoch = 2008 + 3.5/12);
verifyEqual(tc, g.C(2,1), 0);                    % ITSG ships degree 1 = 0
g1 = g.addDegree1(fT);                           % filename form
verifyEqual(tc, g1.C(2,1), 2.975653129e-10, 'AbsTol', 0);
verifyEqual(tc, g1.C(2,2), 2.227999852e-10, 'AbsTol', 0);
verifyEqual(tc, g1.S(2,2), -1.225458023e-10, 'AbsTol', 0);
verifyEqual(tc, g1.sigmaC(2,1), 4.4585e-11, 'AbsTol', 0);
verifyEqual(tc, g1.sigmaS(2,2), 5.0724e-11, 'AbsTol', 0);
% rest of the field untouched
verifyEqual(tc, g1.C(3,1), g.C(3,1), 'AbsTol', 0);
end

function testRealTN13GzipRoundTrip(tc)
% .gz branch on the real file
f = fullfile(tc.TestData.dataDir, 'TN-13_GEOC_GFZ_RL06_3.txt');
verifyTrue(tc, isfile(f), 'real TN-13 file not present');
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
gz = gzip(f, tmp);
tn  = shLowLevel.readTN13(f);
tnZ = shLowLevel.readTN13(gz{1});
verifyEqual(tc, tnZ.epochs, tn.epochs, 'AbsTol', 0);
verifyEqual(tc, tnZ.C10, tn.C10, 'AbsTol', 0);
verifyEqual(tc, tnZ.S11, tn.S11, 'AbsTol', 0);
end

function testUserSuppliedSINEXFiles(tc)
% realdata (v8.0.0): every *.snx / *.snx.gz in the pool's SINEX folder
% (<dataFolder>/series/itsg/<release>/monthly/normals_SINEX/monthly_n<N>
% since v12.1.1, the server's layout; normals_SINEX itself in v12.0.0),
% docs/DATA_POOL.md 6.1) is parsed and
% sanity-checked; skips without one (the committed head12 excerpt has
% its own dedicated test). Until v8.0.0 the files sat in the fixture
% folder; you place them in the pool (v9.0.0). No unzipping needed - readSINEX
% gunzips transparently. Very large archives (full ITSG n96 NEQ SINEX is
% ~440 MB gz / several GB text) exceed the in-memory reader's documented
% scope and are skipped with a message rather than ground through.
df = shLowLevel.dataFolder(Probe = true);   % "" where no data pool is set
assumeTrue(tc, strlength(df) > 0, 'no data pool set');
dd = fullfile(df, 'series', 'itsg', '*', 'monthly', 'normals_SINEX', 'monthly_n*');
f = [dir(fullfile(dd, '*.snx')); dir(fullfile(dd, '*.snx.gz'))];
assumeTrue(tc, ~isempty(f), "no SINEX files in " + dd);
maxBytes = 30e6;                                % ~30 MB gz / text cap
for k = 1:numel(f)
    fk = fullfile(f(k).folder, f(k).name);
    if f(k).bytes > maxBytes
        % v2.2: stream just the SOLUTION/ESTIMATE block instead of skipping
        try
            tS = tic;
            est = shLowLevel.readSINEX(fk, Only = "estimate");
            fprintf(['  [stream] %s (%.0f MB): %d estimate params in ' ...
                '%.1f s (matrix blocks skipped)\n'], f(k).name, ...
                f(k).bytes/1e6, numel(est.x), toc(tS));
            verifyGreaterThan(tc, numel(est.x), 0);
            verifyTrue(tc, all(est.m <= est.n) & all(est.n <= 2190));
            verifyTrue(tc, all(isfinite(est.x)));
        catch ME
            % audit F-3: a streaming regression on exactly the file class
            % this feature exists for must FAIL the suite, not print
            verifyTrue(tc, false, sprintf('streaming %s failed: %s', ...
                f(k).name, ME.message));
        end
        continue;
    end
    snx = shLowLevel.readSINEX(fk);
    fprintf('  [ok]   %s: %d params, kind=%s\n', f(k).name, numel(snx.x), snx.kind);
    verifyGreaterThan(tc, numel(snx.x), 0);
    verifyTrue(tc, all(snx.m <= snx.n) && all(snx.n >= 0) && all(snx.n <= 2190));
    verifyTrue(tc, all(isfinite(snx.x)));
    if ~isempty(snx.M)
        verifyEqual(tc, size(snx.M), [numel(snx.x), numel(snx.x)]);
        verifyLessThan(tc, norm(snx.M - snx.M', 'fro'), ...
            1e-12 * max(norm(snx.M, 'fro'), realmin));
    end
end
end

function testZeroVarianceRowsNoiseFloor(tc)
% coefficient rows with EXACTLY constant residuals (here: identically-zero
% sectoral S, the tril(...,-1) construction) must not break the empirical
% noise covariance: the PD floor references the smallest POSITIVE variance
% (v2.1 fix; previously min(diag)=0 collapsed the guard -> singular N ->
% Inf eigenvalues -> NaN through the whole chain). Zero rows pass through
% with gain ~ 1 and stay (exactly) zero.
rng(31);
nmax = 6; T = 16; n1 = nmax + 1;
mL  = tril(true(n1));
mL1 = tril(true(n1), -1);                        % zero DIAGONAL: S(n,n) = 0
Cs = (mL  .* randn(n1, n1, T)) * 1e-9;
Ss = (mL1 .* randn(n1, n1, T)) * 1e-9;
ts = shSeries(Cs, Ss = Ss, Epochs = 2020 + (0:T-1)'/12);
for blocksMode = ["on", "off"]
    [tsF, op, info] = ts.filter("tvANS", Blocks = blocksMode); %#ok<ASGLU>
    verifyTrue(tc, all(isfinite(tsF.Cs(:))), ...
        sprintf('non-finite Cs (Blocks=%s)', blocksMode));
    verifyTrue(tc, all(isfinite(info.sigmaXfres(:))));
    % sectoral S rows were exactly zero and must remain (essentially) zero
    for n = 2:nmax
        verifyLessThan(tc, max(abs(squeeze(tsF.Ss(n+1, n+1, :)))), 1e-20);
    end
end
% and the collinear-basin ridge path on top of such a series stays finite
[~, op] = ts.filter("tvANS");
idx = shLowLevel.shIndex(nmax, Nmin = 2);
rng(32); b = randn(idx.P, 1);
avg = ts.basinAverage([b, b] / norm(b)^2 * idx.P, Deconvolve = true, ...
    Op = op, Ridge = 1e-6);
verifyTrue(tc, all(isfinite(avg(:))));
end

% =============================================================== v2.2
function testDDKRoundTripAndIdentity(tc)
% ASCII exchange format roundtrip + identity filter is a no-op
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
f = fullfile(tmp, 'ddk_test.txt');
fid = fopen(f, 'w');
fprintf(fid, '# synthetic DDK exchange fixture\n');
rng(41); M2 = 0.5 * eye(3) + 0.05 * randn(3);
fprintf(fid, 'block 2 0 2 4\n');
fprintf(fid, '%.15e %.15e %.15e\n', M2');
fprintf(fid, 'block 2 1 2 4\n');
fprintf(fid, '%.15e %.15e %.15e\n', eye(3)');
fclose(fid);
W = shLowLevel.readDDK(f);
verifyEqual(tc, numel(W.blocks), 2);
verifyEqual(tc, W.blocks(1).M, M2, 'AbsTol', 1e-14);
verifyEqual(tc, W.nmax, 4);
g = randomField(6, 2024);
gF = g.applyDDK(W);
% S block was identity: S coefficients of order 2 unchanged
verifyEqual(tc, gF.S(3:5, 3), g.S(3:5, 3), 'AbsTol', 0);
% C block applied: matches manual product
verifyEqual(tc, gF.C(3:5, 3), M2 * g.C(3:5, 3), 'AbsTol', 1e-15);
% degrees above the filter's nmax (4) are zeroed, as filterSH does (R-005,
% numerics review 9.3.1, Q4 "zero them"); until v10.1.1 they passed through
verifyEqual(tc, gF.C(6:7, :), zeros(2, 7), 'AbsTol', 0);
verifyEqual(tc, gF.S(6:7, :), zeros(2, 7), 'AbsTol', 0);
% degrees up to nmax that no block covers stay untouched
verifyEqual(tc, gF.C(1:2, :), g.C(1:2, :), 'AbsTol', 0);
% v2.5.1: a block reaching beyond the field's nmax is TRUNCATED to the
% available degrees (submatrix of the gain) - the standard practical
% case of Lmax-120 Wbd filters on n60/n96 GRACE fields
gSmall = g.truncate(3);              % block covers n=2..4, field n<=3
gSF = gSmall.applyDDK(W);
keep = 1:2;                          % degrees 2,3 of the n=2..4 block
verifyEqual(tc, gSF.C(3:4, 3), M2(keep, keep) * gSmall.C(3:4, 3), ...
    'AbsTol', 1e-15);
verifyEqual(tc, gSF.S(3:4, 3), gSmall.S(3:4, 3), 'AbsTol', 0);
% series wrapper filters every epoch and drops sigmas
ts = randomSeries(6, 5);
tsF = ts.applyDDK(W);
verifyEqual(tc, tsF.Cs(3:5, 3, 4), M2 * ts.Cs(3:5, 3, 4), 'AbsTol', 1e-15);
end

function testReadLoveNumbersLayouts(tc)
% shLowLevel.readLoveNumbers (v2.5): layouts, sparse interpolation, degree-1
% frame conversion. All numeric expectations Python-validated
% (Blewitt 2003 PREM: CE (-0.290, 0.113, 0.021) -> CF (-0.269, 0.134);
% pchip-in-log(1+n) reconstruction error 1.3e-4 on Farrell sampling).
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
w = @(name, txt) writelines(txt, fullfile(tmp, name));

% 2-column default with a prose comment
w("f1.txt", ["% my kn table"; "0 0.000"; "1 0.021"; ...
    "2 -0.303"; "3 -0.194"]);
LN = shLowLevel.readLoveNumbers(fullfile(tmp, "f1.txt"));
verifyEqual(tc, LN.n, (0:3)');
verifyEqual(tc, LN.kn(3), -0.303, 'AbsTol', 0);
verifyTrue(tc, all(isnan(LN.hn)));

% commented Farrell-order header
w("f2.txt", ["#  n    h'      l'      k'"; "0 -0.13 0.0 0.0"; ...
    "1 -0.29 0.113 0.021"; "2 -0.99 0.02 -0.303"]);
LN = shLowLevel.readLoveNumbers(fullfile(tmp, "f2.txt"));
verifyEqual(tc, LN.kn(2), 0.021, 'AbsTol', 0);
verifyEqual(tc, LN.hn(2), -0.29, 'AbsTol', 0);

% headerless 4-column is ambiguous by contract
w("f3.txt", ["0 0 0 0"; "1 1 1 1"]);
verifyError(tc, @() shLowLevel.readLoveNumbers(fullfile(tmp, "f3.txt")), ...
    'shLowLevel:readLoveNumbers:ambiguousColumns');

% Columns= override, csv separators, unordered rows
w("f4.txt", ["2, -0.99, 0.02, -0.303"; "1, -0.29, 0.113, 0.021"; ...
    "0, -0.13, 0, 0"]);
LN = shLowLevel.readLoveNumbers(fullfile(tmp, "f4.txt"), Columns = "n h l k");
verifyEqual(tc, LN.n, (0:2)');
verifyEqual(tc, LN.kn(3), -0.303, 'AbsTol', 0);

% sparse Farrell sampling + Nmax + pchip interpolation
ns = [0 1 2 3 4 5 6 8 10 12 18 32 56 100];
rows = compose("%d %.8f", ns', -0.30 * ns' ./ (ns' + 6.0));
w("f5.txt", rows);
verifyError(tc, @() shLowLevel.readLoveNumbers(fullfile(tmp, "f5.txt"), ...
    Nmax = 96), 'shLowLevel:readLoveNumbers:degreeGap');
[LN, info] = shLowLevel.readLoveNumbers(fullfile(tmp, "f5.txt"), ...
    Nmax = 96, Interp = "pchip");
nn = (0:96)';
verifyEqual(tc, LN.kn, -0.30 * nn ./ (nn + 6.0), 'AbsTol', 2e-3);
verifyTrue(tc, any(info.interpolated) && ~info.interpolated(1));

% frame conversion CE->CF (Blewitt PREM) and refused ->CE
w("f6.txt", ["# n h l k"; "0 -0.13 0 0"; "1 -0.290 0.113 0.021"; ...
    "2 -0.99 0.02 -0.303"]);
LN = shLowLevel.readLoveNumbers(fullfile(tmp, "f6.txt"), ...
    InFrame = "CE", OutFrame = "CF");
verifyEqual(tc, LN.hn(2), -0.269, 'AbsTol', 5e-4);
verifyEqual(tc, LN.ln(2), 0.134, 'AbsTol', 5e-4);
verifyEqual(tc, LN.kn(1), 0, 'AbsTol', 0);       % only degree 1 shifts
verifyError(tc, @() shLowLevel.readLoveNumbers(fullfile(tmp, "f6.txt"), ...
    InFrame = "CM", OutFrame = "CE"), ...
    'shLowLevel:readLoveNumbers:frameNotRecoverable');
% exact identity k1(CM) = -1 from CE input
LN = shLowLevel.readLoveNumbers(fullfile(tmp, "f6.txt"), ...
    InFrame = "CE", OutFrame = "CM");
verifyEqual(tc, LN.kn(2), -1, 'AbsTol', 1e-12);

% the deformation chain accepts the reader output directly
g = shCoefficients(1e-9 * tril(ones(3)), zeros(3));
up = g.deformation(45, 10, kn = LN.kn, hn = LN.hn, ln = LN.ln, ...
    Mode = "points");
verifyTrue(tc, isfinite(up));
end

function testRemoveGIA(tc)
% linear model removal: series and climatology routes agree
rng(42);
nmax = 8; T = 36;
t = 2005 + (0:T-1)'/12;
n1 = nmax + 1;
giaC = tril(1e-11 * randn(n1)); giaS = tril(1e-11 * randn(n1), -1);
gia = shCoefficients(giaC, giaS);
Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
base = tril(randn(n1)) * 1e-9;
for k = 1:T
    Cs(:,:,k) = base + giaC * (t(k) - mean(t)) + tril(randn(n1)) * 1e-13;
    Ss(:,:,k) = giaS * (t(k) - mean(t)) + tril(randn(n1), -1) * 1e-13;
end
ts = shSeries(Cs, Ss = Ss, Epochs = t);
% route 1: remove from series, then fit -> trend ~ 0
clim1 = ts.removeGIA(gia).climatology();
verifyLessThan(tc, max(abs(clim1.trendC(:))), 5e-12);
% route 2: fit, then correct the climatology -> identical trend
clim2 = ts.climatology().removeGIA(gia);
verifyEqual(tc, clim2.trendC, clim1.trendC, 'AbsTol', 1e-13);
% smaller-nmax model: zero-padded, note in history
giaSmall = gia.truncate(4);
ts2 = ts.removeGIA(giaSmall);
verifyTrue(tc, any(contains(ts2.history, "zero-padded")));
end

function testARCorrectInflatesSigmas(tc)
% AR(1)-correlated residuals: the trend sigma grows by about sqrt((1+r1)/(1-r1))
rng(43);
nmax = 4; T = 120;
t = 2005 + (0:T-1)'/12;
n1 = nmax + 1;
phi = 0.6;
Cs = zeros(n1, n1, T); Ss = zeros(n1, n1, T);
e = zeros(n1, n1);
mL = tril(true(n1)); mL1 = tril(true(n1), -1);
for k = 1:T
    e = phi * e + (mL .* randn(n1)) * 1e-9;
    Cs(:,:,k) = e;
    Ss(:,:,k) = (mL1 .* randn(n1)) * 1e-10;
end
ts = shSeries(Cs, Ss = Ss, Epochs = t);
c0 = ts.climatology();
c1 = ts.climatology(ARCorrect = true);
tr1 = c1.trend(); tr0 = c0.trend();                % sigmas ride on trend()
r = tr1.sigmaC(3, 1) / tr0.sigmaC(3, 1);           % C20-type element
verifyGreaterThan(tc, r, 1.4);                     % phi=0.6 -> ~2.0 ideal
verifyLessThan(tc, r, 2.6);
verifyTrue(tc, any(contains(c1.history, "AR(1)")));
end

function testMasconReaderSyntheticNC(tc)
% synthetic JPL-style netCDF roundtrip (base MATLAB nccreate/ncread)
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
f = fullfile(tmp, 'mascon_test.nc');
lat = (-89.75:0.5:89.75)'; lon = (0.25:0.5:359.75)'; tt = [100; 130.5];
nccreate(f, 'lat', 'Dimensions', {'lat', numel(lat)});
nccreate(f, 'lon', 'Dimensions', {'lon', numel(lon)});
nccreate(f, 'time', 'Dimensions', {'time', numel(tt)});
nccreate(f, 'lwe_thickness', 'Dimensions', ...
    {'lon', numel(lon), 'lat', numel(lat), 'time', numel(tt)});
ncwrite(f, 'lat', lat); ncwrite(f, 'lon', lon); ncwrite(f, 'time', tt);
ncwriteatt(f, 'time', 'units', 'days since 2002-01-01');
ncwriteatt(f, 'lwe_thickness', 'units', 'cm');
rng(44); E = randn(numel(lon), numel(lat), numel(tt));
ncwrite(f, 'lwe_thickness', E);
mas = shLowLevel.readMascon(f);
verifySize(tc, mas.ewh, [numel(lat), numel(lon), 2]);   % permuted to lat x lon
verifyEqual(tc, mas.ewh(:, :, 1), E(:, :, 1)', 'AbsTol', 0);
verifyEqual(tc, mas.epochs(1), 2002 + 100/365, 'AbsTol', 1e-3);
verifyEqual(tc, mas.units, "cm");
verifyEqual(tc, mas.lon(1), 0.25, 'AbsTol', 0);
end

function testMasconReaderOnARealFile(tc)
%TESTMASCONREADERONAREALFILE The layouts a synthetic fixture cannot show.
%   The synthetic test above writes lwe_thickness as (lon, lat, time).
%   The real JPL RL06.3Mv04 file writes (TIME, LAT, LON) - a different
%   permutation entirely - so the synthetic round trip cannot tell
%   whether the reader orients real data correctly. A mascon series is
%   hundreds of megabytes and cannot ship as a fixture, so this test is
%   opt-in: point SHX_MASCON_FILE at a downloaded .nc.
%
%   Sources: CSR (www2.csr.utexas.edu/grace, no login), GSFC
%   (earth.gsfc.nasa.gov/geo/data/grace-mascons), JPL (PO.DAAC, needs a
%   free Earthdata login).
% the environment, the preference setup_shAnalysis stores (MasconFile=),
% then the first .nc in <dataFolder>/mascon (v6.6.0): dataLocation
f = shLowLevel.dataLocation("MasconFile");
assumeTrue(tc, strlength(f) > 0, ...
    ['set SHX_MASCON_FILE (or setup_shAnalysis(MasconFile=...)) to a ' ...
     'mascon .nc, or put one into <dataFolder>/mascon, to run this']);
assumeTrue(tc, isfile(f), sprintf('not a file: %s', f));

mas = shLowLevel.readMascon(f);
verifyTrue(tc, isfield(mas, 'ewh') && isfield(mas, 'lat') && ...
    isfield(mas, 'lon') && isfield(mas, 'epochs'));
verifySize(tc, mas.ewh, [numel(mas.lat), numel(mas.lon), numel(mas.epochs)]);

% a global mascon grid, longitudes wrapped into [0, 360)
verifyGreaterThanOrEqual(tc, min(mas.lon), 0);
verifyLessThan(tc, max(mas.lon), 360);
verifyGreaterThanOrEqual(tc, min(mas.lat), -90);
verifyLessThanOrEqual(tc, max(mas.lat), 90);

% epochs inside the GRACE/GRACE-FO era and increasing
verifyGreaterThan(tc, mas.epochs(1), 2001);
verifyLessThan(tc, mas.epochs(1), 2010);
verifyTrue(tc, all(diff(mas.epochs) > 0), 'epochs must be sorted');

% GEOGRAPHY: the permutation must survive. Greenland loses mass over the
% GRACE era - a transposed or flipped grid puts that signal somewhere
% else, which no dimension check would catch.
assumeGreaterThan(tc, numel(mas.epochs), 24);
[~, i1] = min(abs(mas.epochs - (mas.epochs(1) + 1)));
[~, i2] = min(abs(mas.epochs - (mas.epochs(end) - 1)));
D = mas.ewh(:, :, i2) - mas.ewh(:, :, i1);
[LO, LA] = meshgrid(mas.lon, mas.lat);
lonW = mod(LO + 180, 360) - 180;
gis = LA > 60 & LA < 84 & lonW > -73 & lonW < -20;
assumeTrue(tc, any(gis(:)), 'grid does not cover Greenland');
verifyLessThan(tc, mean(D(gis), 'omitnan'), 0, ...
    'Greenland must LOSE mass - a mis-oriented grid fails here');
% and it must be a large loss, not noise
verifyLessThan(tc, mean(D(gis), 'omitnan'), -10 * abs(mean(D(:), 'omitnan')));
end

function testSINEXStreamingEstimateOnly(tc)
% streaming Only="estimate" == full-read estimates on the real fixture
f = fullfile(tc.TestData.dataDir, 'ITSG-Grace2018_n96_2008-04_head12.snx');
verifyTrue(tc, isfile(f));
full_ = shLowLevel.readSINEX(f);
est = shLowLevel.readSINEX(f, Only = "estimate");
verifyEqual(tc, est.n, full_.n);
verifyEqual(tc, est.m, full_.m);
verifyEqual(tc, est.cs, full_.cs);
verifyEqual(tc, est.x, full_.x, 'AbsTol', 0);
verifyEqual(tc, est.kind, 'estimate');
verifyTrue(tc, isempty(est.M));
% v5.23.1: the sigmas are in sig, as on the full read (they were only in
% sigma, an alias removed in 11.0.0), and Idx reorders this path too
verifyEqual(tc, est.sig, full_.sig, 'AbsTol', 0);
verifyFalse(tc, isfield(est, 'sigma'));
rev = struct('n', flipud(full_.n), 'm', flipud(full_.m), ...
    'cs', flipud(full_.cs), 'P', numel(full_.n));
estI = shLowLevel.readSINEX(f, Only = "estimate", Idx = rev);
fullI = shLowLevel.readSINEX(f, Idx = rev);
verifyEqual(tc, estI.x, fullI.x, 'AbsTol', 0);
verifyEqual(tc, estI.sig, fullI.sig, 'AbsTol', 0);
verifyEqual(tc, estI.n, rev.n);
% gz variant through the streaming path
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
gz = gzip(f, tmp);
estZ = shLowLevel.readSINEX(gz{1}, Only = "estimate");
verifyEqual(tc, estZ.x, full_.x, 'AbsTol', 0);
end

function testRealDDKWbdBinary(tc)
% native parse of the binary DDK3 format (Rietbroek/Kusche BIN v2.1,
% MIT-licensed, github.com/strawpants/GRACE-filter) on the committed
% excerpt: the released file cut to degree 30 by tests/data/
% make_excerpts.m, each block its leading submatrix (v8.0.0). The values
% are the released file's, so the repository-documented pack1(1:5) holds
% bitwise; the full file's degree-90 checks run in the realdata
% testRealDDKWbdBinaryFullFile.
f = fullfile(tc.TestData.dataDir, 'Wbd_2-120.a_1d12p_4');
verifyTrue(tc, isfile(f));
W = shLowLevel.readDDK(f);
verifyEqual(tc, W.nmax, 30);
verifyEqual(tc, numel(W.blocks), 61);
% block ordering: C0, C1, S1, ..., C30, S30
verifyEqual(tc, [W.blocks(1).m, W.blocks(1).cs], [0, 0]);
verifyEqual(tc, [W.blocks(2).m, W.blocks(2).cs], [1, 0]);
verifyEqual(tc, [W.blocks(3).m, W.blocks(3).cs], [1, 1]);
verifyEqual(tc, [W.blocks(61).m, W.blocks(61).cs], [30, 1]);
verifyEqual(tc, W.blocks(1).n, 2:30);
verifyEqual(tc, W.blocks(61).n, 30);
% independently documented pack1(1:5) (strawpants README, format long)
refHead = [0.999995413476564; 0.000000054102768; 0.000000668145433; ...
    -0.000000013374350; 0.000000077291901];
verifyEqual(tc, W.blocks(1).M(1:5, 1), refHead, 'AbsTol', 1e-15);
% truncation: leading submatrices
W20 = shLowLevel.readDDK(f, Nmax = 20);
verifyEqual(tc, W20.nmax, 20);
verifyEqual(tc, numel(W20.blocks), 41);          % orders 0..20
verifyEqual(tc, W20.blocks(1).M, W.blocks(1).M(1:19, 1:19), 'AbsTol', 0);
% the filter acts linearly per block on a field of its degree
rng(51);
n1 = 31;
C = tril(randn(n1)) * 1e-9; S = tril(randn(n1), -1) * 1e-9; S(:, 1) = 0;
g = shCoefficients(C, S);
gF = g.applyDDK(W);
verifyEqual(tc, gF.C(3:31, 1), W.blocks(1).M * g.C(3:31, 1), 'AbsTol', 1e-24);
end

function testRealDDKWbdBinaryFullFile(tc)
% realdata (v8.0.0): native parse of the RELEASED binary DDK3 file
% (Rietbroek/Kusche BIN format, MIT-licensed, github.com/strawpants/
% GRACE-filter) from the pool's DDK folder, pinned to the repository-
% documented reference values - the assertions the fast test ran on the
% fixture until v8.0.0, unchanged. And the committed excerpt is exactly
% this file's readDDK(..., Nmax = 30), block for block.
dd = shLowLevel.dataLocation("DDKFolder", MustExist = true);
f = fullfile(dd, 'Wbd_2-120.a_1d12p_4');
assumeTrue(tc, strlength(dd) > 0 && isfile(f), ['no released DDK3 file ' ...
    'in <pool>/GravityField/DDK (Wbd_2-120.a_1d12p_4)']);
W = shLowLevel.readDDK(f);
verifyEqual(tc, W.nmax, 120);
verifyEqual(tc, numel(W.blocks), 241);
% block ordering: C0, C1, S1, ..., C120, S120
verifyEqual(tc, [W.blocks(1).m, W.blocks(1).cs], [0, 0]);
verifyEqual(tc, [W.blocks(2).m, W.blocks(2).cs], [1, 0]);
verifyEqual(tc, [W.blocks(3).m, W.blocks(3).cs], [1, 1]);
verifyEqual(tc, [W.blocks(241).m, W.blocks(241).cs], [120, 1]);
verifyEqual(tc, W.blocks(1).n, 2:120);
verifyEqual(tc, W.blocks(241).n, 120);
% independently documented pack1(1:5) (strawpants README, format long)
refHead = [0.999995413476564; 0.000000054102768; 0.000000668145433; ...
    -0.000000013374350; 0.000000077291901];
verifyEqual(tc, W.blocks(1).M(1:5, 1), refHead, 'AbsTol', 1e-15);
% truncation to n96: leading submatrices, reference-consistent
W96 = shLowLevel.readDDK(f, Nmax = 96);
verifyEqual(tc, W96.nmax, 96);
verifyEqual(tc, numel(W96.blocks), 193);         % orders 0..96
verifyEqual(tc, W96.blocks(1).M, W.blocks(1).M(1:95, 1:95), 'AbsTol', 0);
% semantic check on a synthetic n96 field: linear per-block action and
% strong high-degree attenuation (DDK3)
rng(51);
n1 = 97;
C = tril(randn(n1)) * 1e-9; S = tril(randn(n1), -1) * 1e-9; S(:, 1) = 0;
g = shCoefficients(C, S);
gF = g.applyDDK(W96);
verifyEqual(tc, gF.C(3:97, 1), W96.blocks(1).M * g.C(3:97, 1), 'AbsTol', 1e-24);
sF = shLowLevel.shDegreeRMS(gF.C, gF.S);
s0 = shLowLevel.shDegreeRMS(g.C, g.S);
r = sF.degRMS ./ max(s0.degRMS, realmin);
% thresholds grounded by the Python cross-run on this filter: white-
% field ratios ~0.96 (n=5), 0.024 (n=60), 2e-4 (n=90), max 1.031 (off-
% diagonal coupling can locally exceed 1 on white input)
verifyLessThan(tc, r(91), 0.2);                  % degree 90 heavily damped
verifyGreaterThan(tc, r(6), 0.5);                % degree 5 mostly kept
verifyLessThan(tc, max(r(3:end)), 1.25);
% the committed excerpt is this file's readDDK(..., Nmax = 30), bitwise
X = shLowLevel.readDDK(fullfile(tc.TestData.dataDir, 'Wbd_2-120.a_1d12p_4'));
W30 = shLowLevel.readDDK(f, Nmax = 30);
verifyEqual(tc, numel(X.blocks), numel(W30.blocks));
for k = 1:numel(X.blocks)
    verifyEqual(tc, X.blocks(k).M, W30.blocks(k).M, 'AbsTol', 0);
end
end

% =============================================================== v2.4
function testFingerprintContracts(testCase)
L = 12; n = (0:L)';
kn = -0.3 * n ./ (n + 3); hn = -0.9 * n ./ (n + 2) - 0.1;
idxBad = shLowLevel.shIndex(L, Nmin = 2);
ocean = @(la, lo) double(la < 50);
loadF = @(la, lo) -10 * double(la > 60);
verifyError(testCase, ...
    @() shLowLevel.seaLevelFingerprint(loadF, ocean, idxBad, kn = kn, hn = hn), ...
    'shLowLevel:seaLevelFingerprint:badIndex');
idx = shLowLevel.shIndex(L, Nmin = 0);
verifyError(testCase, ...
    @() shLowLevel.seaLevelFingerprint(struct('bad', 1), ocean, idx, ...
    kn = kn, hn = hn), 'shLowLevel:seaLevelFingerprint:badLoad');
% grid-valued load form: constant land load, must still conserve
[~, ~, grid0] = shLowLevel.synthesisMatrix(idx, NLat = 2*(L+1), NLon = 2*(2*L+2));
Ng = numel(grid0.latDeg) * numel(grid0.lonDeg);
[S, ~, info] = shLowLevel.seaLevelFingerprint(-5 * ones(Ng, 1), ocean, idx, ...
    kn = kn, hn = hn);
verifyLessThan(testCase, abs(info.massResidual), 1e-12);
verifyEqual(testCase, numel(S), Ng);
end

function testEOFRejectsNaN(testCase)
L = 4; n1 = L + 1;
Cs = randn(n1, n1, 5); Cs(2, 1, 3) = NaN;
Ss = zeros(n1, n1, 5);
ts = shSeries(Cs, Ss = Ss, Epochs = 2010 + (1:5)/12);
verifyError(testCase, @() shLowLevel.eofAnalysis(ts), 'shLowLevel:eofAnalysis:nanInSeries');
end

function testFromFolderRealFiles(testCase)
d = shxTestDataDir();
ts = shSeries.fromFolder(d, Pattern = "ITSG-*_n60_*.gfc");
verifyEqual(testCase, ts.nEpochs, 2);
verifyEqual(testCase, ts.nmax, 60);
% sorted by epoch: GRACE 2008-04 before GRACE-FO 2025-12
verifyLessThan(testCase, ts.epochs(1), 2009);
verifyGreaterThan(testCase, ts.epochs(2), 2025);
% truncation path
ts40 = shSeries.fromFolder(d, Pattern = "ITSG-*_n60_*.gfc", Truncate = 40);
verifyEqual(testCase, ts40.nmax, 40);
verifyError(testCase, ...
    @() shSeries.fromFolder(fullfile(d, 'no_such_dir')), 'shSeries:fromFolder:noFiles');
end

function testSeriesTNWrappers(testCase)
d = shxTestDataDir();
fG = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
fT = fullfile(d, 'TN-13_GEOC_GFZ_RL06_3.txt');
verifyTrue(testCase, isfile(fG) && isfile(fT));
ts = shSeries.read(string(fG));
ts1 = ts.addDegree1(fT);
% pinned values from the coefficient-level real-chain test
verifyEqual(testCase, ts1.Cs(2, 1, 1), 2.975653129e-10, 'AbsTol', 0);
verifyEqual(testCase, ts1.Ss(2, 2, 1), -1.225458023e-10, 'AbsTol', 0);
verifyEqual(testCase, ts1.nEpochs, 1);
% rest untouched
verifyEqual(testCase, ts1.Cs(3, 1, 1), ts.Cs(3, 1, 1), 'AbsTol', 0);
% v2.5.1 regression: applyTN14 on a SIGMA-LESS synthetic series must
% not create partially-sigma'd months (setCoefficient now initializes
% both sigma stacks; a lone sigmaC used to break shSeries stacking)
fT14 = fullfile(d, 'TN-14_C30_C20_SLR_GSFC.txt');
verifyTrue(testCase, isfile(fT14));
n1 = 5; T = 3;
Cs = 1e-9 * randn(n1, n1, T); Ss = 1e-9 * randn(n1, n1, T);
tsS = shSeries(Cs, Ss = Ss, Epochs = 2019 + (0:T-1)'/12);
ts14 = tsS.applyTN14(fT14);
verifyEqual(testCase, size(ts14.sigmaCs), [n1 n1 T]);
verifyEqual(testCase, size(ts14.sigmaSs), [n1 n1 T]);
verifyTrue(testCase, all(isfinite(squeeze(ts14.sigmaCs(3, 1, :)))));
verifyTrue(testCase, all(isnan(squeeze(ts14.sigmaSs(3, 1, :)))));
end

function testDailyKalmanRealFile(testCase)
% real ITSG daily Kalman file (shipped, 83 kB): format, epoch, sigmas
d = shxTestDataDir();
fD = fullfile(d, 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc');
verifyTrue(testCase, isfile(fD));
g = shCoefficients.read(fD);
verifyEqual(testCase, g.nmax, 40);
verifyEqual(testCase, g.epoch, 2008 + 105.5/366, 'AbsTol', 1e-9);
verifyEqual(testCase, g.productType, "GSM");
verifyTrue(testCase, ~isempty(g.sigmaC) && any(g.sigmaC(:) > 0));
verifyEqual(testCase, g.C(1, 1), 1);
% meta from the filename parser directly
meta = shLowLevel.parseGraceFilename('ITSG-Grace2018_Kalman_n40_2008-04-15.gfc');
verifyEqual(testCase, meta.epoch, 2008 + 105.5/366, 'AbsTol', 1e-9);
verifyLessThan(testCase, meta.epochStop - meta.epochStart, 1.1/365);
end

function testMasconReaderCSRTraits(tc)
%TESTMASCONREADERCSRTRAITS The two CSR RL0603 traits, synthetically.
%   Audit F-9: CSR writes the time-units attribute as 'Units' (capital U)
%   and orders lwe_thickness as (lon, lat, time). The real-file bug was a
%   case-sensitive ncreadatt whose failure was swallowed, returning raw
%   days as decimal years SILENTLY. This fixture pins both traits in CI.
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
f = fullfile(tmp, 'csr_traits.nc');
lat = (-89.875:0.25:-89.125)'; lon = (0.125:0.25:0.875)'; tt = [100; 465];
nccreate(f, 'lon', 'Dimensions', {'lon', numel(lon)});
nccreate(f, 'lat', 'Dimensions', {'lat', numel(lat)});
nccreate(f, 'time', 'Dimensions', {'time', numel(tt)});
nccreate(f, 'lwe_thickness', 'Dimensions', ...
    {'lon', numel(lon), 'lat', numel(lat), 'time', numel(tt)});
ncwrite(f, 'lat', lat); ncwrite(f, 'lon', lon); ncwrite(f, 'time', tt);
E = zeros(numel(lon), numel(lat), numel(tt));
E(2, 3, 1) = 7;                                 % marker: lon=2, lat=3
ncwrite(f, 'lwe_thickness', E);
ncwriteatt(f, 'time', 'Units', 'days since 2002-01-01T00:00:00Z');  % capital U
ncwriteatt(f, 'lwe_thickness', 'Units', 'cm');
mas = shLowLevel.readMascon(f);
verifyEqual(tc, mas.epochs(1), 2002 + 100/365, 'AbsTol', 1e-3, ...
    'capital-U Units must still convert days to decimal years');
verifyEqual(tc, mas.units, "cm");
verifySize(tc, mas.ewh, [numel(lat), numel(lon), numel(tt)]);
verifyEqual(tc, mas.ewh(3, 2, 1), 7, ...
    '(lon,lat,time) must permute to (lat,lon,time) by dimension NAME');
% unknown units must ERROR, never fall through to raw values
ncwriteatt(f, 'time', 'Units', 'months since 2002-01');
verifyError(tc, @() shLowLevel.readMascon(f), ...
    'shLowLevel:readMascon:unknownTimeUnits');
end

function testReadGFCWarnsOnTruncationAndCorruption(tc)
%TESTREADGFCWARNSONTRUNCATIONANDCORRUPTION Audit F-16/F-17.
%   A truncated download used to parse cleanly into a plausible partial
%   field; a corrupt numeric parsed to a silent NaN coefficient.
d = shxTestDataDir();
raw = fileread(fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc'));
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
f1 = fullfile(tmp, 'trunc.gfc');
fid = fopen(f1, 'w'); fwrite(fid, raw(1:round(0.6*numel(raw)))); fclose(fid);
verifyWarning(tc, @() shLowLevel.shReadGFC(f1), 'shLowLevel:shReadGFC:incomplete');
bad = regexprep(raw, '(gfc\s+3\s+1\s+)\S+', '$1NOTANUMBER', 'once');
f2 = fullfile(tmp, 'corrupt.gfc');
fid = fopen(f2, 'w'); fwrite(fid, bad); fclose(fid);
verifyWarning(tc, @() shLowLevel.shReadGFC(f2), 'shLowLevel:shReadGFC:badRecord');
end

function testReadLoveNumbersReadsTheGroopsLayouts(tc)
%TESTREADLOVENUMBERSREADSTHEGROOPSLAYOUTS v8.0.0: the GROOPS layouts,
%   moved from the retired fetchLoveNumbers (audit F-12, v5.23.4). The
%   committed Gegout97 file carries the 'groops matrix' header; GROOPS'
%   ak135 load files are a bare single column, its deformation tables
%   two columns h' l'. Every layout is one row per degree from 0, so the
%   CM-frame k1 = -1 must survive and n must start at 0.
LN = shLowLevel.readLoveNumbers(fullfile(tc.TestData.dataDir, ...
    'loadLoveNumbers_Gegout97.txt'));
ref = readmatrix(fullfile(tc.TestData.dataDir, 'loadLoveNumbers_Gegout97.txt'), ...
    FileType = 'text', NumHeaderLines = 2);
verifyEqual(tc, LN.n, (0:1024)');
verifyEqual(tc, LN.kn, ref, 'AbsTol', 0);              % the same parse, bitwise
verifyTrue(tc, all(isnan(LN.hn)));
tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
kn = [0; -1; -0.3052; -0.1958; -0.134 + 0.001*(0:119)'];
f1 = fullfile(tmp, 'loadLoveNumbers_CM_ak135.txt');
fid = fopen(f1, 'w'); fprintf(fid, ' %.7e\n', kn); fclose(fid);
L1 = shLowLevel.readLoveNumbers(f1);                   % auto: one column
verifyEqual(tc, L1.n, (0:numel(kn)-1)');
verifyEqual(tc, L1.kn, kn, 'AbsTol', 1e-12);           % %.7e round trip
verifyEqual(tc, L1.kn(2), -1, 'the CM-frame k1 = -1 must survive the parse');
hl = [0 0; 0.1 0.03; -1.0 + 0.001*(1:30)', 0.02 + 0.001*(1:30)'];
f2 = fullfile(tmp, 'deformationLoveNumbers_CE_ak135.txt');
fid = fopen(f2, 'w');
fprintf(fid, 'groops matrix version=20200123\nMatrix( %d x 2 )\n', size(hl, 1));
fprintf(fid, ' %.7e %.7e\n', hl.'); fclose(fid);
L2 = shLowLevel.readLoveNumbers(f2);
verifyEqual(tc, [L2.hn, L2.ln], hl, 'AbsTol', 1e-12);
verifyTrue(tc, all(isnan(L2.kn)), 'a deformation table holds no k');
% the bare two-column variant is an n-k table unless told otherwise
f3 = fullfile(tmp, 'deformation_bare.txt');
fid = fopen(f3, 'w'); fprintf(fid, ' %.7e %.7e\n', hl.'); fclose(fid);
L3 = shLowLevel.readLoveNumbers(f3, Format = "groops");
verifyEqual(tc, [L3.hn, L3.ln], hl, 'AbsTol', 1e-12);
% a conversion that needs k refuses a deformation table, rather than NaN
verifyError(tc, @() shLowLevel.readLoveNumbers(f2, InFrame = "CE", ...
    OutFrame = "CM"), 'shLowLevel:readLoveNumbers:needsDegree1');
% a header whose count disagrees with the body is refused
fid = fopen(f2, 'w');
fprintf(fid, 'groops matrix version=20200123\nMatrix( 99 x 2 )\n 1 2\n'); fclose(fid);
verifyError(tc, @() shLowLevel.readLoveNumbers(f2), ...
    'shLowLevel:readLoveNumbers:badGroops');
end

function testLeakageDataDrivenAcceptsFractionalAndAlternativeFilters(testCase)
%TESTLEAKAGEDATADRIVENACCEPTSFRACTIONALANDALTERNATIVEFILTERS Robustness:
%   a real basin mask has fractional edge cells, and the filter the data
%   saw is not always a Gaussian. Neither may error, and "none" must
%   still produce a finite answer even though a no-op filter makes the
%   two correction terms degenerate.
lat = linspace(-89, 89, 33);
lon = (0:33) * (360/34);
[LO, LA] = meshgrid(lon, lat);
psi = acosd(min(1, max(-1, sind(LA)*sind(10) + ...
    cosd(LA)*cosd(10).*cosd(LO - 200))));
R = max(0, min(1, (25 - psi) / 6));      % soft-edged, fractional
T = 18; t = (0:T-1)'/12;
g = zeros(numel(lat), numel(lon), T);
for k = 1:T
    g(:,:,k) = (0.1*sin(2*pi*t(k)) + 0.01*t(k)) * R ...
        + 0.05*cos(2*pi*t(k)) * double(psi > 40);
end
[a, ia] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = R);
verifyTrue(testCase, all(isfinite(a)), "fractional mask gave non-finite");
verifyGreaterThan(testCase, ia.areaFraction, 0);
[b, ib] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = R, ...
    Filter = "none");
verifyTrue(testCase, all(isfinite(b)), """none"" gave non-finite");
verifyEqual(testCase, ib.filter, "none");
% Nmax is honoured and changes the chain, so it must change the answer
[c, ic] = shLowLevel.leakageDataDriven(g, lat, lon, Mask = R, Nmax = 8);
verifyEqual(testCase, ic.nmax, 8);
verifyTrue(testCase, all(isfinite(c)));
verifyNotEqual(testCase, a, c);
end

function [C, S, GM, R] = wp3Coefficients()
%WP3COEFFICIENTS The deterministic set tools/dev/validate_ellipsoid.py pins
%   against, rebuilt without an RNG so both languages hold the same numbers.
nmax = 40;
[n, m] = ndgrid(0:nmax, 0:nmax);
C = 1e-9 * cos(0.7*n + 1.3*m) ./ (1 + n);
S = 1e-9 * sin(0.4*n + 0.9*m) ./ (1 + n);
C(m > n) = 0;
S(m > n) = 0;
S(:, 1) = 0;
C(1:2, :) = 0;
S(1:2, :) = 0;
GM = 3.986004415e14;
R = 6378136.3;
end

function testEllipsoidFFTAndBandedAgreeWithDirect(testCase)
%TESTELLIPSOIDFFTANDBANDEDAGREEWITHDIRECT The three reduction routes must
%   agree on the ellipsoid as they do on the sphere: FFT against direct
%   (they sum longitudes differently; 3e-13 on the sphere in Python), and
%   the banded memory path against the monolithic one, since the
%   per-latitude factor enters both the same way.
[C, S, GM, R] = wp3Coefficients();
lat = -90:2.5:90;
lon = 0:5:355;
args = {'Quantity', 'gravity_anomaly', 'Surface', "ellipsoid"};
d = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, args{:}, Method = "direct");
f = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, args{:}, Method = "fft");
b = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, args{:}, Method = "direct", ...
    MaxMemGB = 1e-5);
verifyLessThan(testCase, max(abs(d(:) - f(:))) / max(abs(d(:))), 1e-12, 'fft');
verifyLessThan(testCase, max(abs(d(:) - b(:))) / max(abs(d(:))), 1e-13, 'banded');
end

function testEllipsoidPolesAndHeight(testCase)
%TESTELLIPSOIDPOLESANDHEIGHT At the poles the radius is b and nothing may
%   go non-finite, with or without Height; east is NaN there because the
%   direction does not exist; and every longitude at a pole is one point.
[C, S, GM, R] = wp3Coefficients();
lat = [-90 90];
lon = [0 90 180 270];
for q = ["potential", "gravity_disturbance", "gravity_gradient_rr"]
    v = shLowLevel.shSynthesis(C, S, GM, R, lat, lon, Quantity = q, ...
        Surface = "ellipsoid", Height = 40000);
    verifyTrue(testCase, all(isfinite(v), 'all'), q);
end
dq = shLowLevel.shSynthesisGradient(C, S, GM, R, lat, lon, ...
    Quantity = "potential", Surface = "ellipsoid");
verifyTrue(testCase, all(isfinite(dq.north), 'all') && all(isfinite(dq.up), 'all'));
verifyTrue(testCase, all(isnan(dq.east), 'all'), 'east does not exist at a pole');
v = shLowLevel.shSynthesis(C, S, GM, R, 90, lon, Quantity = "potential", ...
    Surface = "ellipsoid");
verifyLessThan(testCase, max(abs(v - v(1))) / abs(v(1)), 1e-12);
end

% ------------------------------------------ WP5 5e: a real CF grid
function testReadGridOnTheGravISGrid(testCase)
%TESTREADGRIDONTHEGRAVISGRID the GravIS Level-3 TWS grid, read independently
%   by scipy in validate_readgrid.py CLAIM 3: the axes, the epochs, the
%   ocean NaN and four land cells, the same stored doubles; then into
%   analysis, which refuses the NaN until Fill is given. Opt-in, as the
%   other real-data tests: the grid is 470 MB and does not ship.
%   GFZ rewrites the file each month (v5.31.3): it appends the new month
%   AND restores every earlier one - the 2026-09-29 edition (260 months)
%   moved all four first-epoch cells by 7.45e-7 cm, and scipy read the
%   same new values. The scipy pins therefore hold for the edition the
%   oracle read (256 months, to 2026.29) only. A newer edition is held
%   to what does not change: the axes, the units, the ocean NaN, the
%   oracle's epochs found by value, and readGrid's cells equal, bit for
%   bit, to the netCDF library's raw read of the same cells.
gf = shLowLevel.dataLocation("GravisFolder");   % default <dataFolder>/GravIS
f = fullfile(gf, 'GRAVIS-3_GFZOP_0600_TWS_GRID_GFZ_0006.nc');
assumeTrue(testCase, isfile(f), ['set SHX_GRAVIS_FOLDER (or the ' ...
    'GravisFolder preference) to a folder holding ' ...
    'GRAVIS-3_GFZOP_0600_TWS_GRID_GFZ_0006.nc']);
[tws, lat, lon, info] = shLowLevel.readGrid(f, Var = "tws");
verifyEqual(testCase, size(tws, [1 2]), [180 360]);
verifyGreaterThanOrEqual(testCase, size(tws, 3), 256);
verifyEqual(testCase, [lat(1) lat(end) lon(1) lon(end)], [89.5 -89.5 0.5 359.5]);
verifyEqual(testCase, info.units, "cm");
verifyEqual(testCase, nnz(isnan(tws(:, :, 1))), 50090);
% the oracle prints the epochs to 12 decimals; a later edition keeps them
ep = info.epochs(:);
verifyTrue(testCase, all(diff(ep) > 0), 'the epochs are not increasing');
verifyEqual(testCase, ep(1), 2002.293949739980, 'AbsTol', 1e-12);
last = find(abs(ep - 2026.287671232877) <= 1e-12);
verifyNumElements(testCase, last, 1, ...
    'the oracle''s last epoch 2026.287671232877 is not in the grid');
if isempty(last), return; end
cells = [ -3.5 299.5;  0.5  20.5;  61.5  99.5;  45.5  10.5];
if numel(ep) == 256
    % the edition validate_readgrid.py read: scipy's 15 significant digits
    pins = [ 38.0889525086834  45.4425198018684
             -4.34974389344529 -2.20421046756647
             14.1325393794519  10.5241995489841
              6.95832556320998 -6.57850620081513];
    for k = 1:size(cells, 1)
        i = find(lat == cells(k, 1));
        j = find(lon == cells(k, 2));
        verifyEqual(testCase, squeeze(tws(i, j, [1 last]))', pins(k, :), ...
            'RelTol', 1e-14);
    end
else
    testCase.log(1, sprintf(['edition of %d months (to %.2f): the scipy pins ' ...
        'belong to the 256-month edition; cells compared with the raw read'], ...
        numel(ep), ep(end)));
    ncid = netcdf.open(f, 'NOWRITE');
    closer = onCleanup(@() netcdf.close(ncid)); %#ok<NASGU>
    latF = double(netcdf.getVar(ncid, netcdf.inqVarID(ncid, 'lat')));
    lonF = mod(double(netcdf.getVar(ncid, netcdf.inqVarID(ncid, 'lon'))), 360);
    vid = netcdf.inqVarID(ncid, 'tws');
    for k = 1:size(cells, 1)
        i = find(lat == cells(k, 1));  iF = find(latF == cells(k, 1));
        j = find(lon == cells(k, 2));  jF = find(lonF == cells(k, 2));
        for t = [1 last numel(ep)]
            % the file is (time, lat, lon); the library counts from 0,
            % fastest dimension first
            raw = double(netcdf.getVar(ncid, vid, [jF iF t] - 1, [1 1 1]));
            verifyEqual(testCase, tws(i, j, t), raw, ...
                sprintf('cell (%g, %g), epoch %d', cells(k, 1), cells(k, 2), t));
        end
    end
end
verifyError(testCase, @() shCoefficients.analysis(tws(:, :, 1) / 100, lat, ...
    lon, 30, LatType = "geodetic"), 'shCoefficients:analysis:nanInGrid');
g = shCoefficients.analysis(tws(:, :, 1) / 100, lat, lon, 30, ...
    LatType = "geodetic", Fill = 0);
verifyTrue(testCase, all(isfinite([g.C(:); g.S(:)])));
end

% ------------------------------------------- WP8 8a: the regional basis
function testRegionalBasisAtThePolesAndAcrossLonZero(testCase)
%TESTREGIONALBASISATTHEPOLESANDACROSSLONZERO A polar cap on the Reuter
%   grid keeps the pole node and a finite projector; a basin crossing
%   lon 0 (Loire) gets nodes on both sides of it, which a [lat lon]
%   polygon in [0, 360) would have split.
idx = shLowLevel.shIndex(24);
B = shLowLevel.regionalBasis(idx, @(la, lo) double(la > 75), ...
    Grid = "reuter", BufferKm = 300);
verifyTrue(testCase, any(B.nodes(:, 1) == 90));
verifyTrue(testCase, all(isfinite(B.Proj(:))));
% nmax 60, default level j = 19: the oracle's node rule selects 4 nodes,
% at -2.7, 0.0, 2.7 and 5.0 deg (at nmax 24 none - the basin is smaller
% than the node spacing there)
L = shLowLevel.regionalBasis(shLowLevel.shIndex(60), "Loire", BufferKm = 300);
lonW = mod(L.nodes(:, 2) + 180, 360) - 180;
verifyEqual(testCase, L.K, 4);
verifyTrue(testCase, any(lonW < -1) && any(lonW > 1), ...
    'the Loire basis lies on one side of lon 0 only');
verifyEqual(testCase, L.region.name, "Loire");
end

% ------------------------------------------- WP8 8d: the chain
function testRegionalKalmanLagMatfileAndPrediction(testCase)
%TESTREGIONALKALMANLAGMATFILEANDPREDICTION The chain's run options: a
%   matfile covariance store gives the in-memory result to the last bit
%   (kalmanFilter's and rtsSmoother's contract); Lag = 0 is the filter,
%   and from the last observation on there is no future data, so the
%   smoother IS the filter there, bit for bit (its gain multiplies an
%   exact zero); before it the smoother's variance is the smaller at
%   every epoch; grid epochs past the last observation are gaps,
%   predicted with a growing sigma; QC = "flag" passes its statistic
%   through, NaN in the gaps.
idx = shLowLevel.shIndex(8);
B = shLowLevel.regionalBasis(idx, @(la, lo) double(la > 60));
rng(65);
n1 = 9;
dec = 1 ./ ((0:8)' + 1) .^ 2;
Cm = zeros(n1, n1, 150);                         % AR(1), rho = 0.8
for k = 2:150
    Cm(:, :, k) = 0.8 * Cm(:, :, k - 1) + tril(randn(n1) .* dec) * 1e-9;
end
Co = zeros(n1, n1, 20);
for k = 1:20
    Co(:, :, k) = tril(randn(n1) .* dec) * 1e-9;
end
Sm = Cm .* (1:n1 > 1);
So = Co .* (1:n1 > 1);
tsm = shSeries(Cm, Ss = Sm, Epochs = 1995 + ((1:150)' - 0.5) / 12);
sg = repmat(tril(3e-11 * ones(n1)), 1, 1, 20);
ep = 2010 + ((1:20)' - 0.5) / 12;
tsObs = shSeries(Co, Ss = So, Epochs = ep, SigmaCs = sg, SigmaSs = sg);
epg = [ep; ep(end) + (1:3)' / 12];
[ts1, o1] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, Epochs = epg);
[tsM, oM] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, Epochs = epg, ...
    StoreCov = "matfile");
verifyTrue(testCase, isequaln(ts1, tsM) && isequaln(o1, oM), ...
    'the matfile store does not give the in-memory result');
[~, o0] = shLowLevel.regionalKalman(tsObs, B, ModelSeries = tsm, Epochs = epg, ...
    Lag = 0, QC = "flag");
verifyTrue(testCase, isequal(o0.a(:, 20:23), o1.a(:, 20:23)) && ...
    isequal(o0.sigA(:, 20:23), o1.sigA(:, 20:23)), ...
    'from the last observation on, the smoother is not the filter');
verifyTrue(testCase, all(sum(o1.sigA(:, 1:19) .^ 2) < sum(o0.sigA(:, 1:19) .^ 2)));
verifyEqual(testCase, o1.gap, [false(1, 20), true(1, 3)]);
v = sum(o1.sigA(:, 20:23) .^ 2);
verifyTrue(testCase, all(diff(v) > 0), 'the prediction sigma does not grow');
verifyTrue(testCase, all(isfinite(o0.qcStat(1:20))) && all(isnan(o0.qcStat(21:23))));
verifyTrue(testCase, all(isfinite(o1.a(:))) && all(isfinite(o1.sigA(:))));
end

% ------------------------------------------- WP8 8e: remove-compute-restore
function testRegionalKalmanLowDegreesAndRecordsWithBackground(testCase)
%TESTREGIONALKALMANLOWDEGREESANDRECORDSWITHBACKGROUND Remove-compute-
%   restore of the low degrees: a basis on degrees 4..10 leaves degrees 2
%   and 3 to the background, which comes back in them exactly, while
%   degrees 4..10 are bit for bit the chain without it (the background
%   has nothing there, and the climatology is fitted coefficient by
%   coefficient). In record mode the records are already reduced, so the
%   background is restored only: the basis coefficients do not move.
idx4 = shLowLevel.shIndex(10, Nmin = 4);
B4 = shLowLevel.regionalBasis(idx4, @(la, lo) double(la > 55));
rng(68);
n1 = 11;
dec = 1 ./ ((0:10)' + 1) .^ 2;
Cm = zeros(n1, n1, 150);
for k = 2:150
    Cm(:, :, k) = 0.8 * Cm(:, :, k - 1) + tril(randn(n1) .* dec) * 1e-9;
end
tsm = shSeries(Cm, Ss = Cm .* (1:n1 > 1), Epochs = 1995 + ((1:150)' - 0.5) / 12);
ep = 2010 + ((1:20)' - 0.5) / 12;
Co = zeros(n1, n1, 20);
for k = 1:20
    Co(:, :, k) = tril(randn(n1) .* dec) * 1e-9;
end
sg = repmat(tril(3e-11 * ones(n1)), 1, 1, 20);
obs = shSeries(Co, Ss = Co .* (1:n1 > 1), Epochs = ep, SigmaCs = sg, SigmaSs = sg);
lowC = zeros(n1, n1, 20);
lowC(3:4, 1:4, :) = randn(2, 4, 20) * 1e-10;      % degrees 2 and 3 only
lowC = lowC .* tril(ones(n1));
lowS = lowC .* (1:n1 > 1);
bg = shSeries(lowC, Ss = lowS, Epochs = ep);
[t1, o1] = shLowLevel.regionalKalman(obs, B4, ModelSeries = tsm, Background = bg);
[t0, o0] = shLowLevel.regionalKalman(obs, B4, ModelSeries = tsm);
verifyTrue(testCase, isequal(t1.Cs(3:4, :, :), lowC(3:4, :, :)) && ...
    isequal(t1.Ss(3:4, :, :), lowS(3:4, :, :)), 'degrees 2 and 3 are not the background');
verifyTrue(testCase, isequal(t1.Cs(5:end, :, :), t0.Cs(5:end, :, :)) && ...
    isequal(t1.Ss(5:end, :, :), t0.Ss(5:end, :, :)), 'degrees 4..10 moved');
verifyTrue(testCase, isequal(o1.a, o0.a));
K = B4.K;
recs = struct('N', {}, 'b', {}, 'epoch', {});
for t = 1:20
    r = shLowLevel.regionalNEQ(B4, "solution", Solution = ...
        shLowLevel.vecFromCS(Co(:, :, t), Co(:, :, t) .* (1:n1 > 1), idx4), ...
        Cov = (3e-11)^2);
    recs(t) = struct('N', r.N, 'b', r.b, 'epoch', ep(t));
end
[r1, q1] = shLowLevel.regionalKalman(recs, B4, ModelSeries = tsm, Background = bg);
[r0, q0] = shLowLevel.regionalKalman(recs, B4, ModelSeries = tsm);
verifyTrue(testCase, isequal(q1.a, q0.a) && isequal(r1.Cs, r0.Cs + lowC));
verifySize(testCase, q1.a, [K, 20]);
end

function testDownloadTNSkipVerifyAndUpdate(tc)
%TESTDOWNLOADTNSKIPVERIFYANDUPDATE v9.1.0, the TN lane of downloadData,
%   offline through a local mirror folder (BaseURL). A present file is
%   skipped; Update = true replaces it only after the fresh copy parsed; a
%   file missing from the mirror keeps the present one, which is checked
%   again, and warns updateFailed; a corrupt present file is skipped
%   without being read (10.7.0, C-019: before, a skipped file was parsed
%   again). Ported from the v7.0.0 tests of fetchTN.
d = tc.TestData.dataDir;
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
dst = tempname; mkdir(dst);
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
nmC = 'TN-13_GEOC_CSR_RL06.3.txt';
nm14 = 'TN-14_C30_C20_SLR_GSFC.txt';
% the mirror holds the true CSR file; Dest holds GFZ's under the CSR name
% (a VALID TN-13 with different bytes), so a replacement is visible
copyfile(fullfile(d, nmC), fullfile(mir, nmC));
copyfile(fullfile(d, 'TN-13_GEOC_GFZ_RL06_3.txt'), fullfile(dst, nmC));
dm = dir(fullfile(mir, nmC)); szMir = dm.bytes;
dp = dir(fullfile(dst, nmC)); szPre = dp.bytes;
verifyNotEqual(tc, szPre, szMir);
% (1) no Update: skipped, untouched
[f0, i0] = shLowLevel.downloadData("tn", "CSR", Dest = dst, BaseURL = mir, ...
    TN14 = false, Quiet = true);
verifyEqual(tc, f0, string(fullfile(dst, nmC)));
verifyEqual(tc, i0.skipped, string(fullfile(dst, nmC)));
verifyEmpty(tc, i0.fetched); verifyEmpty(tc, i0.updated);
verifyEqual(tc, i0.product, "tn");
verifyEqual(tc, i0.dest, string(dst));
d0 = dir(fullfile(dst, nmC));
verifyEqual(tc, d0.bytes, szPre);
% (2) Update: replaced by the mirror copy after verification
[~, i1] = shLowLevel.downloadData("tn", "CSR", Dest = dst, BaseURL = mir, ...
    TN14 = false, Update = true, Quiet = true);
verifyEqual(tc, i1.updated, string(fullfile(dst, nmC)));
verifyEmpty(tc, i1.failed);
d1 = dir(fullfile(dst, nmC));
verifyEqual(tc, d1.bytes, szMir);
% (3) TN-14 absent from the mirror: the present copy stays, is checked
% again and kept, and the failed refresh warns
% 10.7.0 (C-019): a failed refresh warns updateFailed; before, a mirrorMissing entry in failed
copyfile(fullfile(d, nm14), fullfile(dst, nm14));
[f2, i2] = verifyWarning(tc, @() shLowLevel.downloadData("tn", "CSR", Dest = dst, ...
    BaseURL = mir, Update = true, Quiet = true), 'shLowLevel:downloadData:updateFailed');
verifyEmpty(tc, i2.failed);
verifyTrue(tc, any(i2.skipped == string(fullfile(dst, nm14))));
verifyTrue(tc, any(f2 == string(fullfile(dst, nm14))));
verifyTrue(tc, isfile(fullfile(dst, nm14)));
% (4) a fresh Dest: the same file is FETCHED, not updated
dst2 = tempname;
c3 = onCleanup(@() rmIfFolder(dst2)); %#ok<NASGU>
[~, i3] = shLowLevel.downloadData("tn", "CSR", Dest = dst2, BaseURL = mir, ...
    TN14 = false, Quiet = true);
verifyEqual(tc, i3.fetched, string(fullfile(dst2, nmC)));
verifyEmpty(tc, i3.updated);
% (5) a corrupt present file: skipped and kept, not read
% 10.7.0 (C-019): a skipped file is not re-read; before, parsed, "(parse: ...)", tnFailed
dst3 = tempname; mkdir(dst3);
c4 = onCleanup(@() rmIfFolder(dst3)); %#ok<NASGU>
bad = fullfile(dst3, nmC);
writelines("this is not a TN-13 file", bad);
[f4, i4] = verifyWarningFree(tc, @() shLowLevel.downloadData("tn", "CSR", ...
    Dest = dst3, BaseURL = mir, TN14 = false, Quiet = true));
verifyEqual(tc, f4, string(bad));
verifyEqual(tc, i4.skipped, string(bad));
verifyEmpty(tc, i4.failed);
verifyTrue(tc, isfile(bad));
% (6) a file the mirror lacks, Quiet = false: in info.failed, and tnFailed lists it
% 10.7.0 (C-019): it warns mirrorMissing too, as in every lane; tnFailed now pinned here
[f5, i5] = verifyWarning(tc, @() shLowLevel.downloadData("tn", "JPL", TN14 = false, ...
    Dest = dst3, BaseURL = mir), 'shLowLevel:downloadData:tnFailed');
verifyEmpty(tc, f5);
verifyTrue(tc, startsWith(i5.failed, ...
    "TN-13_GEOC_JPL_RL06.3.txt (shLowLevel:downloadData:mirrorMissing): "), i5.failed);
end

function testDownloadITSGFromMirror(tc)
%TESTDOWNLOADITSGFROMMIRROR v9.1.0, the ITSG lane of downloadData on a local
%   mirror laid out like ftp.tugraz.at: List = true walks it; "all" takes
%   every month of the release folder; named months the server lacks are
%   reported missing, not raised; a second call skips what is present;
%   Daily = true reads daily_kalman/daily_n40/<year>/.
% 10.7.0 (C-019): this mirror lacks files on purpose; every lane now warns
% mirrorMissing for each (pinned in testContract/testU107MirrorMissingWarnsInEveryLane)
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror));
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
m96 = fullfile(mir, 'ITSG-Grace2018', 'monthly', 'monthly_n96');
mkdir(m96);
copyfile(src, fullfile(m96, 'ITSG-Grace2018_n96_2008-04.gfc'));
copyfile(src, fullfile(m96, 'ITSG-Grace2018_n96_2008-05.gfc'));
dk = fullfile(mir, 'ITSG-Grace2018', 'daily_kalman', 'daily_n40', '2008');
mkdir(dk);
copyfile(fullfile(d, 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc'), dk);
T = shLowLevel.downloadData("itsg", List = true, BaseURL = mir);
verifyEqual(tc, T.idx, (1:height(T))');
verifyTrue(tc, any(T.release == "ITSG-Grace2018" & T.product == "monthly" ...
    & T.nmax == 96));
verifyTrue(tc, any(T.product == "daily"));
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f, inf] = shLowLevel.downloadData("itsg", "all", Release = "ITSG-Grace2018", ...
    BaseURL = mir, Dest = dst, Quiet = true);
verifyNumElements(tc, f, 2);
verifyNumElements(tc, inf.fetched, 2);
verifyEqual(tc, inf.source, string(mir));
% named months: two present, one the "server" lacks
[f2, i2] = shLowLevel.downloadData("itsg", ["2008-04", "2008-05", "2008-06"], ...
    Release = "ITSG-Grace2018", BaseURL = mir, Dest = dst, Quiet = true);
verifyNumElements(tc, f2, 2);
verifyNumElements(tc, i2.skipped, 2);
verifyEqual(tc, i2.missing, "2008-06");
verifyEmpty(tc, i2.fetched);
% the epoch rule: 2025-12 routes to ITSG-Grace_operational, absent here
[f3, i3] = shLowLevel.downloadData("itsg", "2025-12", BaseURL = mir, ...
    Dest = dst, Quiet = true);
verifyEmpty(tc, f3);
verifyEqual(tc, i3.missing, "2025-12");
% the files parse, and the advertised workflow reads them
ts = shSeries.fromFolder(dst, Pattern = "*.gfc");
verifyEqual(tc, ts.nEpochs, 2);
% daily: one day of April 2008 offered, the other 29 missing
dstD = tempname;
c3 = onCleanup(@() rmIfFolder(dstD)); %#ok<NASGU>
[fD, iD] = shLowLevel.downloadData("itsg", "2008-04", Daily = true, ...
    Release = "ITSG-Grace2018", BaseURL = mir, Dest = dstD, Quiet = true);
verifyEqual(tc, fD, string(fullfile(dstD, 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc')));
verifyNumElements(tc, iD.missing, 29);
end

function testDownloadITSGIntoTheServerLayout(tc)
%TESTDOWNLOADITSGINTOTHESERVERLAYOUT v12.0.0: without Dest the ITSG lane
%   writes below <dataFolder>/series/itsg in the server's own folders,
%   <release>/monthly/monthly_n<N>/ and <release>/daily_kalman/daily_n40/
%   <yyyy>/, reports series/itsg as info.dest, and nothing goes into the
%   flat series/itsg/monthly of before. The pool folder is then itself a
%   mirror (BaseURL), and shLowLevel.dataLocation("SeriesFolder") finds
%   the release folder, which fromFolder reads.
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror)); %#ok<NASGU>
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
m96 = fullfile(mir, 'ITSG-Grace2018', 'monthly', 'monthly_n96');
mkdir(m96);
copyfile(src, fullfile(m96, 'ITSG-Grace2018_n96_2008-04.gfc'));
copyfile(src, fullfile(m96, 'ITSG-Grace2018_n96_2008-05.gfc'));
dk = fullfile(mir, 'ITSG-Grace2018', 'daily_kalman', 'daily_n40', '2008');
mkdir(dk);
copyfile(fullfile(d, 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc'), dk);
% the series location must come from the default below the pool
envBack = string(getenv('SHX_SERIES_FOLDER'));
hadPref = ispref('shAnalysis', 'SeriesFolder');
prefBack = [];
if hadPref, prefBack = getpref('shAnalysis', 'SeriesFolder'); end
setenv('SHX_SERIES_FOLDER', '');
if hadPref, rmpref('shAnalysis', 'SeriesFolder'); end
c2 = onCleanup(@() restoreSeriesLocation(envBack, hadPref, prefBack)); %#ok<NASGU>
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
[f, i1] = shLowLevel.downloadData("itsg", ["2008-04", "2008-05"], ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
root = string(fullfile(df, 'series', 'itsg'));
want = string(fullfile(root, 'ITSG-Grace2018', 'monthly', 'monthly_n96', ...
    ["ITSG-Grace2018_n96_2008-04.gfc", "ITSG-Grace2018_n96_2008-05.gfc"]));
verifyEqual(tc, f, want);
verifyEqual(tc, i1.dest, root);
verifyFalse(tc, isfolder(fullfile(root, 'monthly')), 'no flat folder any more');
[fD, iD] = shLowLevel.downloadData("itsg", "2008-04", Daily = true, ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
verifyEqual(tc, fD, string(fullfile(root, 'ITSG-Grace2018', 'daily_kalman', ...
    'daily_n40', '2008', 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc')));
verifyNumElements(tc, iD.missing, 29);
% a second call skips what is there
[~, i2] = shLowLevel.downloadData("itsg", ["2008-04", "2008-05"], ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
verifyEqual(tc, i2.skipped, want);
verifyEmpty(tc, i2.fetched);
% the pool folder is a mirror as it stands
dst = tempname;
c3 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f3, i3] = shLowLevel.downloadData("itsg", "all", Release = "ITSG-Grace2018", ...
    BaseURL = root, Dest = dst, Quiet = true);
verifyNumElements(tc, f3, 2);
verifyNumElements(tc, i3.fetched, 2);
% the series location finds it, and reads it
[sf, srcL] = shLowLevel.dataLocation("SeriesFolder");
verifyEqual(tc, [sf, srcL], [string(fileparts(want(1))), "default"]);
verifyEqual(tc, shSeries.fromFolder(sf).nEpochs, 2);
end

function testDownloadITSGProducts(tc)
%TESTDOWNLOADITSGPRODUCTS v12.1.0, Product on the ITSG lane: "sinex" and
%   "background" take every file of <release>/monthly/normals_SINEX/
%   monthly_n<Nmax> or monthly_background whose name carries the month,
%   as the folder lists it, into the same folders below series/itsg. The
%   mirror has the server's layout as listed on 2026-12-09 (v12.1.1):
%   normals_SINEX holds only the folders monthly_n96 and monthly_n120, so
%   Nmax chooses the degree (96 by default) and Nmax = 60 is refused
%   (badNmax), alone and beside "monthly"; a SINEX file that is an
%   error page is refused and its month is missing; several Products
%   report "<product> <month>"; "all" is the four; "all" months with
%   daily (allDaily), Daily beside another Product (badProduct), an
%   unlisted product folder (emptyFolder) and Product under "all"
%   (allOption) are refused; List shows one SINEX row per degree.
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror)); %#ok<NASGU>
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
rel = fullfile(mir, 'ITSG-Grace2018', 'monthly');
m96 = fullfile(rel, 'monthly_n96'); mkdir(m96);
copyfile(src, fullfile(m96, 'ITSG-Grace2018_n96_2008-04.gfc'));
dk = fullfile(mir, 'ITSG-Grace2018', 'daily_kalman', 'daily_n40', '2008');
mkdir(dk);
copyfile(fullfile(d, 'ITSG-Grace2018_Kalman_n40_2008-04-15.gfc'), dk);
sx = fullfile(rel, 'normals_SINEX', 'monthly_n96'); mkdir(sx);
s120 = fullfile(rel, 'normals_SINEX', 'monthly_n120'); mkdir(s120);
tmp = tempname; mkdir(tmp);
c2 = onCleanup(@() rmIfFolder(tmp)); %#ok<NASGU>
for m = ["2008-04", "2008-05"]
    txt = fullfile(tmp, "ITSG-Grace2018_n96_" + m + ".snx");
    fid = fopen(txt, 'w'); fprintf(fid, '%%=SNX 2.02 ITSG\n%%ENDSNX\n'); fclose(fid);
    gzip(char(txt), sx);
end
txt = fullfile(tmp, "ITSG-Grace2018_n120_2008-04.snx");
fid = fopen(txt, 'w'); fprintf(fid, '%%=SNX 2.02 ITSG\n%%ENDSNX\n'); fclose(fid);
gzip(char(txt), s120);
fid = fopen(fullfile(sx, 'ITSG-Grace2018_n96_2008-06.snx.gz'), 'w');
fprintf(fid, '<html><body>Not Found</body></html>\n'); fclose(fid);
fid = fopen(fullfile(sx, 'README.txt'), 'w'); fprintf(fid, '2008-04\n'); fclose(fid);
bg = fullfile(rel, 'monthly_background'); mkdir(bg);
bgNames = ["model_dealiasing_2008-04.gfc", "model_oceanTide_2008-04.gfc"];
for b = bgNames
    copyfile(src, fullfile(bg, b));
end
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
root = string(fullfile(df, 'series', 'itsg', 'ITSG-Grace2018', 'monthly'));
% "sinex", every month listed: the error page is refused, README is no product
[f, i1] = shLowLevel.downloadData("itsg", "all", Product = "sinex", ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
n96 = root + filesep + "normals_SINEX" + filesep + "monthly_n96" + filesep;
verifyEqual(tc, f, n96 + ...
    ["ITSG-Grace2018_n96_2008-04.snx.gz", "ITSG-Grace2018_n96_2008-05.snx.gz"]);
verifyEqual(tc, i1.missing, "2008-06");
verifyFalse(tc, isfile(n96 + "ITSG-Grace2018_n96_2008-06.snx.gz"));
% Nmax chooses the degree folder; there is no n60 normal equation
f = shLowLevel.downloadData("itsg", "all", Product = "sinex", Nmax = 120, ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
verifyEqual(tc, f, root + filesep + "normals_SINEX" + filesep + "monthly_n120" + ...
    filesep + "ITSG-Grace2018_n120_2008-04.snx.gz");
verifyError(tc, @() shLowLevel.downloadData("itsg", "2008-04", Product = "sinex", ...
    Nmax = 60, BaseURL = mir, Quiet = true), 'shLowLevel:downloadData:badNmax');
verifyError(tc, @() shLowLevel.downloadData("itsg", "2008-04", ...
    Product = ["monthly", "sinex"], Nmax = 60, BaseURL = mir, Quiet = true), ...
    'shLowLevel:downloadData:badNmax');
verifyFalse(tc, isfolder(fullfile(root, 'monthly_n60')), ...
    'refused before the monthly product was fetched');
% "background": every file of the month, routed to ITSG-Grace2018 by epoch
f = shLowLevel.downloadData("itsg", "2008-04", Product = "background", ...
    BaseURL = mir, Quiet = true);
verifyEqual(tc, sort(f), sort(root + filesep + "monthly_background" + filesep + bgNames));
% several products: one list of files, "<product> <month>" for what is missing
[f, i3] = shLowLevel.downloadData("itsg", ["2008-04", "2008-07"], ...
    Product = ["sinex", "monthly"], Release = "ITSG-Grace2018", ...
    BaseURL = mir, Quiet = true);
verifyEqual(tc, f, [root + filesep + "monthly_n96" + filesep + ...
    "ITSG-Grace2018_n96_2008-04.gfc", n96 + "ITSG-Grace2018_n96_2008-04.snx.gz"]);
verifyEqual(tc, i3.missing, ["monthly 2008-07", "sinex 2008-07"]);
% "all" is the four; the daily product books its days
[f, i4] = shLowLevel.downloadData("itsg", "2008-04", Product = "all", ...
    Release = "ITSG-Grace2018", BaseURL = mir, Quiet = true);
verifyNumElements(tc, f, 5);
verifyNumElements(tc, i4.fetched, 1);          % the daily file; the rest was there
verifyEqual(tc, nnz(startsWith(i4.missing, "daily 2008-04-")), 29);
% refusals
verifyError(tc, @() shLowLevel.downloadData("itsg", "all", Product = "all", ...
    BaseURL = mir, Quiet = true), 'shLowLevel:downloadData:allDaily');
verifyError(tc, @() shLowLevel.downloadData("itsg", "2008-04", Daily = true, ...
    Product = "sinex", BaseURL = mir, Quiet = true), ...
    'shLowLevel:downloadData:badProduct');
verifyError(tc, @() shLowLevel.downloadData("itsg", "all", Product = "background", ...
    Release = "ITSG-Grace_operational", BaseURL = mir, Quiet = true), ...
    'shLowLevel:downloadData:emptyFolder');
verifyError(tc, @() shLowLevel.downloadData("all", Product = "sinex", Quiet = true), ...
    'shLowLevel:downloadData:allOption');
% the catalogue lists the background folder and one SINEX row per degree
T = shLowLevel.downloadData("itsg", List = true, BaseURL = mir);
verifyEqual(tc, sort(T.product(T.release == "ITSG-Grace2018"))', ...
    ["background", "daily", "monthly", "sinex", "sinex"]);
verifyEqual(tc, sort(T.nmax(T.product == "sinex"))', [96, 120]);
end

function restoreSeriesLocation(envBack, hadPref, prefBack)
%RESTORESERIESLOCATION Put SHX_SERIES_FOLDER and the SeriesFolder preference back.
setenv('SHX_SERIES_FOLDER', envBack);
if hadPref
    setpref('shAnalysis', 'SeriesFolder', prefBack);
elseif ispref('shAnalysis', 'SeriesFolder')
    rmpref('shAnalysis', 'SeriesFolder');
end
end

function testDownloadGravISFromMirror(tc)
%TESTDOWNLOADGRAVISFROMMIRROR v9.2.0, the GravIS lane of downloadData on a
%   local mirror laid out like isdc-data.gfz.de/grace/GravIS/COST-G (and
%   gravis.gfz.de/basins): the files are found by pattern in each item's
%   folder, land flat in Dest, and are verified before they are kept; a
%   second call skips; an item whose folder holds no file of its pattern
%   is reported (noGravISFiles); a data name holding an error page is
%   refused (badFile), and on Update the file on disk stays.
root = fileparts(which('setup_shAnalysis'));
gv = fullfile(root, 'data', 'gravis');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
aux = fullfile(mir, 'Level-2B', 'aux_data'); mkdir(aux);
tabs = ["GRAVIS-2B_COSTG_0200_GEOCENTER_0001.dat", ...
    "GRAVIS-2B_COSTG_0200_GIA_ICE-6G_D_VM5a_0001.gz", ...
    "GRAVIS-2B_COSTG_0200_GRACE+SLR_LOW_DEGREES_0001.dat", ...
    "GRAVIS-2B_COSTG_0200_MEAN_2002095-2020091_NFIL_0001.gz"];
for t = tabs
    copyfile(fullfile(gv, t), fullfile(aux, t));
end
writelines("readme", fullfile(aux, "COST-G_GRAVIS_02_L2B_readme_v0001.txt"));
bs = fullfile(mir, 'basins'); mkdir(bs);
for b = ["GIS", "AIS", "rivbas"]
    copyfile(fullfile(gv, "basins_" + b + ".json"), fullfile(bs, b));
end
tw = fullfile(mir, 'Level-3', 'TWS'); mkdir(tw);
nc = fullfile(tw, 'GRAVIS-3_COSTG_0200_TWS_GRID_GFZ_0001.nc');
nccreate(nc, 'tws', 'Dimensions', {'n', 3});
ncwrite(nc, 'tws', [1 2 3]);
mkdir(fullfile(mir, 'Level-3', 'OBP'));            % a folder without its grid
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
% (1) the default items: four tables, three basins, the TWS grid
[f, i1] = shLowLevel.downloadData("gravis", BaseURL = mir, Dest = dst, Quiet = true);
want = [tabs, "basins_GIS.json", "basins_AIS.json", "basins_rivbas.json", ...
    "GRAVIS-3_COSTG_0200_TWS_GRID_GFZ_0001.nc"];
verifyEqual(tc, sort(f), sort(string(fullfile(dst, want))));
verifyEqual(tc, sort(i1.fetched), sort(f));
verifyEmpty(tc, i1.failed);
verifyEqual(tc, i1.product, "gravis");
verifyEqual(tc, i1.dest, string(dst));
verifyFalse(tc, isfile(fullfile(dst, "COST-G_GRAVIS_02_L2B_readme_v0001.txt")));
% the copies are the files the chains read: bitwise, and readBasin takes them
for t = tabs
    verifyEqual(tc, fileread(fullfile(dst, t)), fileread(fullfile(gv, t)));
end
[~, bi] = shLowLevel.readBasin(string.empty, File = fullfile(dst, "basins_GIS.json"));
[~, bs0] = shLowLevel.readBasin(string.empty, File = fullfile(gv, "basins_GIS.json"));
verifyEqual(tc, [bi.name], [bs0.name]);
verifyEqual(tc, ncread(fullfile(dst, want(end)), 'tws'), [1; 2; 3]);
% (2) again: everything present, nothing fetched
[~, i2] = shLowLevel.downloadData("gravis", BaseURL = mir, Dest = dst, Quiet = true);
verifyEmpty(tc, i2.fetched);
verifyNumElements(tc, i2.skipped, numel(want));
% (3) OBP's folder lists no grid: reported, not raised
[f3, i3] = shLowLevel.downloadData("gravis", "obp", BaseURL = mir, Dest = dst, ...
    Quiet = true);
verifyEmpty(tc, f3);
verifyNumElements(tc, i3.failed, 1);
verifyTrue(tc, contains(i3.failed, "shLowLevel:downloadData:noGravISFiles"), i3.failed);
% (4) an error page under the grid's name: refused on a fresh Dest ...
writelines("<html><body>404 Not Found</body></html>", nc);
dst2 = tempname;
c3 = onCleanup(@() rmIfFolder(dst2)); %#ok<NASGU>
[f4, i4] = shLowLevel.downloadData("gravis", "tws", BaseURL = mir, Dest = dst2, ...
    Quiet = true);
verifyEmpty(tc, f4);
verifyTrue(tc, contains(i4.failed, "shLowLevel:downloadData:badFile"), i4.failed);
verifyEqual(tc, numel(dir(fullfile(dst2, '*.part'))), 0);
% ... and on Update the grid on disk stays as it was
[~, i5] = verifyWarning(tc, @() shLowLevel.downloadData("gravis", "tws", ...
    BaseURL = mir, Dest = dst, Update = true, Quiet = true), ...
    'shLowLevel:downloadData:updateFailed');
verifyEmpty(tc, i5.updated);
verifyEqual(tc, ncread(fullfile(dst, want(end)), 'tws'), [1; 2; 3]);
end

function testDownloadLoveNumbersFromMirror(tc)
%TESTDOWNLOADLOVENUMBERSFROMMIRROR v9.2.0, the Love-number lane of
%   downloadData on a local mirror of the GROOPS loading folder: a file is
%   fetched only after readLoveNumbers read it; one the mirror lacks is
%   reported (mirrorMissing); a file that is no GROOPS matrix is refused
%   with readLoveNumbers' own identifier and never reaches Dest.
% 10.7.0 (C-019): this mirror lacks files on purpose; every lane now warns
% mirrorMissing for each (pinned in testContract/testU107MirrorMissingWarnsInEveryLane)
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror));
d = tc.TestData.dataDir;
nm = "loadLoveNumbers_Gegout97.txt";
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
copyfile(fullfile(d, nm), fullfile(mir, nm));
writelines("this is not a Love number table", ...
    fullfile(mir, "loadLoveNumbers_ak135.txt"));
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f, i1] = shLowLevel.downloadData("loveNumbers", nm, BaseURL = mir, ...
    Dest = dst, Quiet = true);
verifyEqual(tc, f, string(fullfile(dst, nm)));
verifyEqual(tc, i1.fetched, f);
verifyEqual(tc, shLowLevel.readLoveNumbers(f), shLowLevel.readLoveNumbers(fullfile(d, nm)));
% "all": eight of the nine are not in the mirror; one is not a table
[f2, i2] = shLowLevel.downloadData("loveNumbers", BaseURL = mir, Dest = dst, ...
    Quiet = true);
verifyEqual(tc, f2, string(fullfile(dst, nm)));
verifyEqual(tc, i2.skipped, f2);
verifyNumElements(tc, i2.failed, 8);
verifyEqual(tc, nnz(contains(i2.failed, "shLowLevel:downloadData:mirrorMissing")), 7);
verifyTrue(tc, any(contains(i2.failed, "loadLoveNumbers_ak135.txt (shLowLevel:readLoveNumbers:")), ...
    i2.failed);
verifyFalse(tc, isfile(fullfile(dst, "loadLoveNumbers_ak135.txt")));
end

function testDownloadMasconFromMirror(tc)
%TESTDOWNLOADMASCONFROMMIRROR v9.2.0, the CSR mascon lane of downloadData
%   on a local mirror of RL0603_mascons: the default file is the
%   all-corrections grid and is kept only as netCDF; a second call skips
%   it; an error page under its name is refused (badFile) on a fresh Dest
%   and, on Update, leaves the grid on disk as it was (updateFailed).
nmM = "CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc";
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
src = fullfile(mir, nmM);
nccreate(src, 'lwe_thickness', 'Dimensions', {'n', 3});
ncwrite(src, 'lwe_thickness', [1 2 3]);
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f, i1] = shLowLevel.downloadData("mascon", BaseURL = mir, Dest = dst, Quiet = true);
verifyEqual(tc, f, string(fullfile(dst, nmM)));
verifyEqual(tc, i1.fetched, f);
verifyEqual(tc, i1.product, "mascon");
verifyEqual(tc, ncread(f, 'lwe_thickness'), [1; 2; 3]);
[~, i2] = shLowLevel.downloadData("mascon", BaseURL = mir, Dest = dst, Quiet = true);
verifyEmpty(tc, i2.fetched);
verifyEqual(tc, i2.skipped, f);
% an error page under the grid's name
writelines("<!DOCTYPE html><html><body>Not Found</body></html>", src);
dst2 = tempname;
c3 = onCleanup(@() rmIfFolder(dst2)); %#ok<NASGU>
[f3, i3] = shLowLevel.downloadData("mascon", BaseURL = mir, Dest = dst2, Quiet = true);
verifyEmpty(tc, f3);
verifyTrue(tc, contains(i3.failed, "shLowLevel:downloadData:badFile"), i3.failed);
[~, i4] = verifyWarning(tc, @() shLowLevel.downloadData("mascon", ...
    BaseURL = mir, Dest = dst, Update = true, Quiet = true), ...
    'shLowLevel:downloadData:updateFailed');
verifyEmpty(tc, i4.updated);
verifyEqual(tc, ncread(f, 'lwe_thickness'), [1; 2; 3]);
end

function testDownloadAllFromMirror(tc)
%TESTDOWNLOADALLFROMMIRROR v9.2.0, downloadData("all") against a mirror
%   ROOT (one folder per product) and a temporary pool: every product goes
%   to its pool folder; a product that fails (an empty ITSG mirror) is
%   reported and does not stop the others; a file the DDK mirror lacks is
%   reported per file; the second call fetches nothing new but refreshes
%   the TN files and the GravIS correction tables, which change under the
%   same name, and skips the rest.
% 10.7.0 (C-019): this mirror lacks files on purpose; every lane now warns
% mirrorMissing for each (pinned in testContract/testU107MirrorMissingWarnsInEveryLane)
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror));
d = tc.TestData.dataDir;
[df, cp] = shxTempDataPool(); %#ok<ASGLU>
root = fileparts(which('setup_shAnalysis'));
gv = fullfile(root, 'data', 'gravis');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
mkdir(fullfile(mir, 'itsg'));                        % no release: itsg fails
tn = fullfile(mir, 'tn'); mkdir(tn);
for t = ["TN-13_GEOC_CSR_RL06.3.txt", "TN-13_GEOC_JPL_RL06.3.txt", ...
        "TN-14_C30_C20_SLR_GSFC.txt"]
    copyfile(fullfile(d, t), fullfile(tn, t));
end
copyfile(fullfile(d, 'TN-13_GEOC_GFZ_RL06_3.txt'), ...
    fullfile(tn, 'TN-13_GEOC_GFZ_RL06.3.txt'));
dk = fullfile(mir, 'ddk'); mkdir(dk);
nmD = shLowLevel.ddkNames();
copyfile(fullfile(d, char(nmD(3))), fullfile(dk, char(nmD(3))));
aux = fullfile(mir, 'gravis', 'Level-2B', 'aux_data'); mkdir(aux);
copyfile(fullfile(gv, 'GRAVIS-2B_COSTG_0200_GEOCENTER_0001.dat'), aux);
bs = fullfile(mir, 'gravis', 'basins'); mkdir(bs);
for b = ["GIS", "AIS", "rivbas"]
    copyfile(fullfile(gv, "basins_" + b + ".json"), fullfile(bs, b));
end
tw = fullfile(mir, 'gravis', 'Level-3', 'TWS'); mkdir(tw);
nc = fullfile(tw, 'GRAVIS-3_COSTG_0200_TWS_GRID_GFZ_0001.nc');
nccreate(nc, 'tws', 'Dimensions', {'n', 2});
ncwrite(nc, 'tws', [5 6]);
lv = fullfile(mir, 'loveNumbers'); mkdir(lv);
copyfile(fullfile(d, 'loadLoveNumbers_Gegout97.txt'), lv);
nmM = 'CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc';
ms = fullfile(mir, 'mascon'); mkdir(ms);
nccreate(fullfile(ms, nmM), 'lwe_thickness', 'Dimensions', {'n', 2});
ncwrite(fullfile(ms, nmM), 'lwe_thickness', [7 8]);
prods = ["itsg", "tn", "ddk", "gravis", "loveNumbers", "mascon"];
[f, i1] = shLowLevel.downloadData("all", prods, BaseURL = mir, Quiet = true);
verifyEqual(tc, i1.product, "all");
verifyEqual(tc, i1.dest, string(shLowLevel.dataFolder()));
% itsg failed as a whole; tn, ddk, gravis (twice) and loveNumbers ran
verifyEqual(tc, [i1.parts.product], ["tn", "ddk", "gravis", "gravis", ...
    "loveNumbers", "mascon"]);
verifyTrue(tc, any(startsWith(i1.failed, "itsg (shLowLevel:downloadData:")), i1.failed);
% every file in its pool folder
verifyTrue(tc, isfile(fullfile(i1.dest, 'TN', 'TN-14_C30_C20_SLR_GSFC.txt')));
verifyTrue(tc, isfile(fullfile(df, 'DDK', char(nmD(3)))));
verifyTrue(tc, isfile(fullfile(df, 'GravIS', 'GRAVIS-2B_COSTG_0200_GEOCENTER_0001.dat')));
verifyTrue(tc, isfile(fullfile(df, 'GravIS', 'basins_rivbas.json')));
verifyTrue(tc, isfile(fullfile(df, 'GravIS', 'GRAVIS-3_COSTG_0200_TWS_GRID_GFZ_0001.nc')));
verifyTrue(tc, isfile(fullfile(df, 'loveNumbers', 'loadLoveNumbers_Gegout97.txt')));
verifyTrue(tc, isfile(fullfile(df, 'mascon', nmM)));
verifyEqual(tc, sort(f), sort([i1.fetched, i1.updated, i1.skipped]));
% DDK: seven of the eight not in the mirror, each reported
verifyEqual(tc, nnz(startsWith(i1.failed, "Wbd_2-120")), 7);
nT = 4; nG = 1 + 3 + 1;                       % TN files; GravIS: table, basins, grid
verifyNumElements(tc, i1.fetched, nT + 1 + nG + 1 + 1);   % + DDK3, Love, mascon
% again: nothing new; TN and the GravIS table refreshed, the rest skipped
[~, i2] = shLowLevel.downloadData("all", prods, BaseURL = mir, Quiet = true);
verifyEmpty(tc, i2.fetched);
verifyEqual(tc, sort(i2.updated), sort([string(fullfile(df, 'TN', ...
    cellstr(ls2(tn)))), string(fullfile(df, 'GravIS', ...
    'GRAVIS-2B_COSTG_0200_GEOCENTER_0001.dat'))]));
verifyNumElements(tc, i2.skipped, 1 + 4 + 1 + 1);   % DDK3, basins + grid, Love, mascon
end

function n = ls2(folder)
%LS2 The file names in FOLDER, as a cell row.
dd = dir(folder);
n = {dd(~[dd.isdir]).name};
end

function testDownloadICGEMSeriesOffline(tc)
%TESTDOWNLOADICGEMSERIESOFFLINE v9.1.0, the ICGEM lane of downloadData,
%   offline: a catalogue row whose zip and file urls are local files (the
%   lane copies a local path). The archive path, the forced per-file path,
%   the fallback from a broken archive, a forced archive that must throw,
%   the Files filter, and the advertised workflow shSeries.fromFolder.
%   Ported from the v7.0.0 test of fetchICGEM. v9.3.0: the archive is kept
%   as downloaded, under its upstream name, and not unpacked; the series
%   reads from it (shLowLevel.seriesFiles).
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
f1 = fullfile(mir, 'ITSG-Grace2018_n60_2008-04.gfc');
f2 = fullfile(mir, 'ITSG-Grace2018_n60_2008-05.gfc');
copyfile(src, f1); copyfile(src, f2);
zf = fullfile(mir, 'series.zip');
zip(zf, {f1, f2});
row = table(1, "01_TEST", "TC", "Series A", "01_TEST/TC/Series A", ...
    "file://" + string(mir), string(zf), 'VariableNames', ...
    {'idx', 'group', 'center', 'series', 'path', 'url', 'zip'});
FL = table((1:2)', ["ITSG-Grace2018_n60_2008-04.gfc"; ...
    "ITSG-Grace2018_n60_2008-05.gfc"], [string(f1); string(f2)], ...
    'VariableNames', {'idx', 'name', 'url'});
% archive first: one request, kept as downloaded - not unpacked
dA = tempname; cA = onCleanup(@() rmIfFolder(dA)); %#ok<NASGU>
[fsA, iA] = shLowLevel.downloadData("icgem", row, Dest = dA, Quiet = true);
verifyEqual(tc, fsA, string(fullfile(dA, 'series.zip')));
verifyEqual(tc, iA.modes, "archive");
verifyEqual(tc, iA.fetched, fsA);
verifyEmpty(tc, iA.failed);
dd = dir(dA);
verifyEqual(tc, string({dd(~[dd.isdir]).name}), "series.zip", ...
    'the series archive was unpacked or renamed in its folder');
[mA, fromA] = shLowLevel.seriesFiles(dA);
verifyNumElements(tc, mA, 2);
verifyEqual(tc, fromA, repmat(fsA, 2, 1));
cM = onCleanup(@() rmIfFolder(char(extractBefore(mA(1), "series.zip") + ...
    "series.zip"))); %#ok<NASGU>                        % its cache below tempdir
tsA = shSeries.fromFolder(dA, Pattern = "*.gfc*");
verifyEqual(tc, tsA.nEpochs, 2);
% again: present, nothing fetched
[fsA2, iA2] = shLowLevel.downloadData("icgem", row, Dest = dA, Quiet = true);
verifyEqual(tc, iA2.modes, "present");
verifyEmpty(tc, iA2.fetched);
verifyEqual(tc, sort(iA2.skipped), sort(fsA2));
% forced per-file mode; then the same with Update: refreshed, not fetched
dB = tempname; cB = onCleanup(@() rmIfFolder(dB)); %#ok<NASGU>
[fsB, iB] = shLowLevel.downloadData("icgem", row, Mode = "files", ...
    FileList = FL, Dest = dB, PauseSec = 0, Quiet = true);
verifyNumElements(tc, fsB, 2);
verifyEqual(tc, iB.modes, "files");
verifyNumElements(tc, iB.fetched, 2);
[~, iB2] = shLowLevel.downloadData("icgem", row, Mode = "files", ...
    FileList = FL, Dest = dB, PauseSec = 0, Update = true, Quiet = true);
verifyNumElements(tc, iB2.updated, 2);
verifyEmpty(tc, iB2.fetched);
% a broken archive falls back to per-file
rowBad = row; rowBad.zip = string(fullfile(mir, 'no_such.zip'));
dC = tempname; cC = onCleanup(@() rmIfFolder(dC)); %#ok<NASGU>
[fsC, iC] = shLowLevel.downloadData("icgem", rowBad, FileList = FL, ...
    Dest = dC, PauseSec = 0, Quiet = true, MaxTries = 1);
verifyNumElements(tc, fsC, 2);
verifyEqual(tc, iC.modes, "files");
% a forced archive on the broken zip throws instead of switching modes;
% a throw caused by a broken CALL must not satisfy that
thrownId = "";
try
    shLowLevel.downloadData("icgem", rowBad, Mode = "archive", ...
        Dest = tempname, Quiet = true, MaxTries = 1);
catch ME
    thrownId = string(ME.identifier);
end
verifyNotEqual(tc, thrownId, "", 'a forced archive on a broken zip did not throw');
verifyFalse(tc, startsWith(thrownId, "MATLAB:InputParser") || ...
    contains(thrownId, "UndefinedFunction") || ...
    contains(thrownId, "unrecognizedStringChoice") || ...
    startsWith(thrownId, "MATLAB:validators"), ...
    "threw for the wrong reason: " + thrownId);
% the files parse; the series reads with fromFolder and keeps its names
g = shLowLevel.shReadGFC(char(fsB(1)));
verifyEqual(tc, g.nmax, 60);
ts = shSeries.fromFolder(fileparts(char(fsB(1))), Pattern = "*.gfc*");
verifyEqual(tc, ts.nEpochs, 2);
verifyTrue(tc, all(strlength(ts.names) > 0));
% the Files filter
verifyError(tc, @() shLowLevel.downloadData("icgem", row, Mode = "files", ...
    FileList = FL, Dest = tempname, Files = "*.nope", Quiet = true), ...
    'shLowLevel:downloadData:emptySeries');
end

function testDownloadICGEMResumesAndStopsWhenRateLimited(tc)
%TESTDOWNLOADICGEMRESUMESANDSTOPSWHENRATELIMITED v9.1.0, ported from
%   v5.31.1: an interrupted series download is not "present", and a rate
%   limit stops the download instead of feeding it more requests (measured
%   on HLSST_SLR_COMB2023s, 2026-11-07: 480 requests went into the limit).
%   Offline seam: the lane classifies a refusal by the status phrase in the
%   error message, which carries the URL; a mirror path containing
%   "HTTP 429" fails the local copy with exactly that phrase.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
names = "ITSG-Grace2018_n60_2008-0" + (4:6)' + ".gfc";
for k = 1:3, copyfile(src, fullfile(mir, names(k))); end
refused = fullfile(mir, 'HTTP 429');            % never created: the copy fails
zf = fullfile(mir, 'series.zip');
zip(zf, cellstr(fullfile(mir, names)));
row = table(1, "01_TEST", "TC", "Series R", "01_TEST/TC/Series R", ...
    "file://" + string(mir), string(zf), 'VariableNames', ...
    {'idx', 'group', 'center', 'series', 'path', 'url', 'zip'});
FL = table((1:3)', names, string(fullfile(mir, names)), ...
    'VariableNames', {'idx', 'name', 'url'});
quick = {'PauseSec', 0, 'Quiet', true, 'MaxTries', 1, 'RateLimitRetries', 0};
% (1) per file: file 2 refused -> the loop STOPS before file 3
dB = tempname; cB = onCleanup(@() rmIfFolder(dB)); %#ok<NASGU>
FLr = FL; FLr.url(2) = string(fullfile(refused, names(2)));
[f1, i1] = verifyWarning(tc, @() shLowLevel.downloadData("icgem", row, quick{:}, ...
    Mode = "files", FileList = FLr, Dest = dB), 'shLowLevel:downloadData:rateLimited');
verifyNumElements(tc, i1.failed, 1);
verifyNumElements(tc, f1, 1);
verifyFalse(tc, isfile(fullfile(dB, names(3))), 'no request after the refused one');
marker = fullfile(dB, '.fetchICGEM-incomplete');
verifyTrue(tc, isfile(marker), 'an interrupted folder is marked');
% (2) the default call resumes: a marked folder is not "present"; with
% two of three files missing it takes the archive (one request), and the
% file fetched before, which the archive holds, goes (v12.2.0; until then
% it was kept beside the archive, so the month was listed twice)
[f2, i2] = shLowLevel.downloadData("icgem", row, quick{:}, FileList = FL, Dest = dB);
verifyEqual(tc, i2.modes, "archive");
verifyEmpty(tc, i2.failed);
verifyEqual(tc, f2, string(fullfile(dB, 'series.zip')));
verifyFalse(tc, isfile(marker));
[~, i3] = shLowLevel.downloadData("icgem", row, quick{:}, Dest = dB);
verifyEqual(tc, i3.modes, "present");
% (3) the archive refused: no fallback to one request per file
dC = tempname; cC = onCleanup(@() rmIfFolder(dC)); %#ok<NASGU>
rowR = row; rowR.zip = string(fullfile(refused, 'series.zip'));
[f4, i4] = verifyWarning(tc, @() shLowLevel.downloadData("icgem", rowR, quick{:}, ...
    FileList = FL, Dest = dC), 'shLowLevel:downloadData:rateLimited');
verifyEqual(tc, i4.modes, "archive");
verifyEmpty(tc, f4);
verifyTrue(tc, isfile(fullfile(dC, '.fetchICGEM-incomplete')));
end

function testSeriesFilesReadsArchivesAsDownloaded(tc)
%TESTSERIESFILESREADSARCHIVESASDOWNLOADED v9.3.0: a series folder kept as
%   downloaded (docs/DATA_POOL.md section 2) - the series' .zip beside a
%   single .gfc - is read without unpacking. The members are extracted to
%   <pool>/cache/shAnalysis/<path of the archive below the pool>/, never
%   into the folder; the cache is reused while the archive is unchanged
%   and rebuilt when it changes; a .zip holding a .tgz is opened
%   recursively; an archive outside the pool is cached below tempdir; a
%   corrupt archive raises badArchive naming it. shSeries.read and
%   shSeries.fromFolder read the members.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
pool = tempname; mkdir(pool);
c0 = onCleanup(@() rmIfFolder(pool)); %#ok<NASGU>
stage = tempname; mkdir(stage);
c1 = onCleanup(@() rmIfFolder(stage)); %#ok<NASGU>
nm = "ITSG-Grace2018_n60_2008-0" + (4:6)' + ".gfc";
for k = 1:3, copyfile(src, fullfile(stage, nm(k))); end
sf = fullfile(pool, 'GravityField', 'series', 'TEST_TC_Series');
mkdir(sf);
zf = fullfile(sf, 'TEST_Series.zip');
zip(zf, cellstr(nm(1:2)), stage);
copyfile(src, fullfile(sf, nm(3)));                 % a single file beside it
[f, a] = shLowLevel.seriesFiles(sf, DataPool = pool);
verifyEqual(tc, regexprep(f, '^.*[\\/]', ''), nm);
verifyEqual(tc, a, [string(zf); string(zf); ""]);
cache = fullfile(pool, 'cache', 'shAnalysis', 'GravityField', 'series', ...
    'TEST_TC_Series', 'TEST_Series.zip');
verifyTrue(tc, isfile(fullfile(cache, '.archive-stamp')), 'no cache below the pool');
verifyTrue(tc, all(contains(f(1:2), "TEST_Series.zip")) && ...
    all(contains(f(1:2), "cache")), f(1));
dd = dir(sf);                                       % the product folder is untouched
verifyEqual(tc, sort(string({dd(~[dd.isdir]).name}))', ...
    sort(["TEST_Series.zip"; nm(3)]));
ts = shSeries.fromFolder(sf, Pattern = "*.gfc");
verifyEqual(tc, ts.nEpochs, 3);
ts = shSeries.read(string(fullfile(sf, 'ITSG-*.gfc')));
verifyEqual(tc, ts.nEpochs, 3);
% reuse while unchanged: a file put into the cache survives the next call
probe = fullfile(cache, 'kept.txt');
fclose(fopen(probe, 'w'));
shLowLevel.seriesFiles(sf, DataPool = pool);
verifyTrue(tc, isfile(probe), 'an unchanged archive was extracted again');
% a changed archive (another size) is extracted again
delete(zf);
zip(zf, cellstr(nm(1)), stage);
f2 = shLowLevel.seriesFiles(sf, DataPool = pool);
verifyFalse(tc, isfile(probe), 'a changed archive was not extracted again');
verifyEqual(tc, regexprep(f2, '^.*[\\/]', ''), nm([1 3]));
% an archive inside the archive is opened too
sn = fullfile(pool, 'GravityField', 'series', 'TEST_Nested');
mkdir(sn);
tar(fullfile(stage, 'inner.tgz'), cellstr(nm(2)), stage);
zip(fullfile(sn, 'outer.zip'), {'inner.tgz'}, stage);
fn = shLowLevel.seriesFiles(sn, DataPool = pool);
verifyEqual(tc, regexprep(fn, '^.*[\\/]', ''), nm(2));
g = shLowLevel.shReadGFC(char(fn(1)));
verifyEqual(tc, g.nmax, 60);
% outside the pool: the cache is below tempdir
so = tempname; mkdir(so);
c2 = onCleanup(@() rmIfFolder(so)); %#ok<NASGU>
copyfile(zf, fullfile(so, 'TEST_Series.zip'));
fo = shLowLevel.seriesFiles(so, DataPool = pool);
verifyNumElements(tc, fo, 1);
verifyTrue(tc, contains(fo(1), "astrobayer-cache"), fo(1));
c3 = onCleanup(@() rmIfFolder(fileparts(char(fo(1))))); %#ok<NASGU>
% a corrupt archive is refused, by name
sb = fullfile(pool, 'GravityField', 'series', 'TEST_Bad');
mkdir(sb);
fid = fopen(fullfile(sb, 'broken.zip'), 'w');
fwrite(fid, 'not a zip archive');
fclose(fid);
verifyError(tc, @() shLowLevel.seriesFiles(sb, DataPool = pool), ...
    'shLowLevel:seriesFiles:badArchive');
msg = "";
try
    shLowLevel.seriesFiles(sb, DataPool = pool);
catch ME
    msg = string(ME.message);
end
verifyTrue(tc, contains(msg, "broken.zip"), msg);
verifyError(tc, @() shLowLevel.seriesFiles(fullfile(pool, 'no_such')), ...
    'shLowLevel:seriesFiles:noFolder');
end

function testDownloadDDKFromMirror(tc)
%TESTDOWNLOADDDKFROMMIRROR v9.1.0, the DDK lane of downloadData on a local
%   mirror (BaseURL, new in v9.1.0): a level the mirror holds is fetched
%   and read back by readDDK; a level it lacks is reported with its
%   identifier instead of stopping the call (v7.0.0 raised there); a
%   present file is skipped, and replaced with Update.
% 10.7.0 (C-019): this mirror lacks files on purpose; every lane now warns
% mirrorMissing for each (pinned in testContract/testU107MirrorMissingWarnsInEveryLane)
wsMirror = warning('off', 'shLowLevel:downloadData:mirrorMissing');
cMirror = onCleanup(@() warning(wsMirror));
d = tc.TestData.dataDir;
nm = shLowLevel.ddkNames();
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
copyfile(fullfile(d, char(nm(3))), fullfile(mir, char(nm(3))));
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f, i1] = shLowLevel.downloadData("ddk", [3 4], BaseURL = mir, Dest = dst, ...
    Quiet = true);
verifyEqual(tc, f, string(fullfile(dst, nm(3))));
verifyEqual(tc, i1.fetched, f);
verifyNumElements(tc, i1.failed, 1);
verifyTrue(tc, contains(i1.failed, nm(4)) && ...
    contains(i1.failed, "shLowLevel:downloadData:mirrorMissing"), i1.failed);
W = shLowLevel.readDDK(char(f));
verifyTrue(tc, isstruct(W));
[~, i2] = shLowLevel.downloadData("ddk", 3, BaseURL = mir, Dest = dst, Quiet = true);
verifyEqual(tc, i2.skipped, f);
[~, i3] = shLowLevel.downloadData("ddk", 3, BaseURL = mir, Dest = dst, ...
    Update = true, Quiet = true);
verifyEqual(tc, i3.updated, f);
verifyEmpty(tc, i3.fetched);
end

function testDownloadGAXPerReleaseSeries(tc)
%TESTDOWNLOADGAXPERRELEASESERIES v12.2.0, the GAX lane offline, against a
%   local mirror laid out like ICGEM (<series path>/GAX_products/<P>.zip
%   and <series path>/GAX_products/<P>/<files>): every release series
%   gets its own folder series tag/product; a product's archive is taken
%   in one request and kept as downloaded, a product without one file by
%   file; a product a release does not carry is in info.missing and
%   leaves no folder; Update = "new" fetches only the file the archive
%   lacks, beside it, and seriesFiles reads both once; a plain second
%   call requests nothing; a product no series carries is refused;
%   MaxFailures stops a product with a warning.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
csr = "01_GRACE/CSR/CSR Release 06";
gfz = "01_GRACE/GFZ/GFZ Release 06";
gd = fullfile(mir, char(csr), 'GAX_products', 'GAD');
ga = fullfile(mir, char(gfz), 'GAX_products', 'GAA');
mkdir(gd); mkdir(ga);
n1 = 'GAD-2_2008091-2008121_GRAC_UTCSR_BC01_0600.gfc';
n2 = 'GAD-2_2008122-2008152_GRAC_UTCSR_BC01_0600.gfc';
copyfile(src, fullfile(gd, n1));
copyfile(src, fullfile(gd, n2));
copyfile(src, fullfile(ga, 'GAA-2_2008091-2008121_GRAC_GFZOP_BC01_0600.gfc'));
% the CSR archive was built before its second month appeared
zip(fullfile(mir, char(csr), 'GAX_products', 'GAD.zip'), fullfile(gd, n1));
dst = tempname;
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
o = {'GAXSeries', [csr, gfz], 'BaseURL', string(mir), 'Dest', string(dst), ...
    'PauseSec', 0, 'Quiet', true};
[f, i1] = shLowLevel.downloadData("gax", ["GAD", "GAA"], o{:});
csrD = fullfile(dst, '01_GRACE_CSR_CSR_Release_06', 'GAD');
gfzA = fullfile(dst, '01_GRACE_GFZ_GFZ_Release_06', 'GAA');
verifyEqual(tc, sort(i1.fetched), sort([string(fullfile(csrD, 'GAD.zip')), ...
    string(fullfile(gfzA, 'GAA-2_2008091-2008121_GRAC_GFZOP_BC01_0600.gfc'))]));
verifyEqual(tc, sort(f), sort(i1.fetched));
verifyEqual(tc, sort(i1.modes), ["archive", "files"]);
verifyEqual(tc, sort(i1.missing), sort([csr + " GAA", gfz + " GAD"]));
verifyEmpty(tc, i1.failed);
verifyFalse(tc, isfolder(fullfile(dst, '01_GRACE_CSR_CSR_Release_06', 'GAA')), ...
    'a product the release does not carry left a folder');
% a plain second call: present, nothing requested
[~, i2] = shLowLevel.downloadData("gax", ["GAD", "GAA"], o{:});
verifyEmpty(tc, i2.fetched);
verifyEqual(tc, i2.modes, ["present", "present"]);
% Update = "new": the month the archive lacks, as a single file beside it
[~, i3] = shLowLevel.downloadData("gax", ["GAD", "GAA"], o{:}, Update = "new");
verifyEqual(tc, i3.fetched, string(fullfile(csrD, n2)));
verifyEmpty(tc, i3.updated);
verifyTrue(tc, isfile(fullfile(csrD, 'GAD.zip')), 'the archive was not kept');
g = shLowLevel.seriesFiles(string(csrD), Pattern = "GAD-2_*.gfc");
verifyEqual(tc, regexprep(g, '^.*[\\/]', ''), string({n1; n2}));
% and once more: up to date, nothing fetched
[~, i4] = shLowLevel.downloadData("gax", "GAD", o{:}, Update = "new");
verifyEmpty(tc, i4.fetched);
% a product no series carries
verifyError(tc, @() shLowLevel.downloadData("gax", "GAB", o{:}), ...
    'shLowLevel:downloadData:noGAXFiles');
% two listed files that do not read: the first failure reaches MaxFailures
dst2 = tempname;
c3 = onCleanup(@() rmIfFolder(dst2)); %#ok<NASGU>
lst = fullfile(dst2, 'm', char(csr), 'GAX_products', 'GAD');
mkdir(lst);
FL = table((1:2)', ["GAD-2_2009001-2009031_x.gfc"; "GAD-2_2009032-2009059_x.gfc"], ...
    strings(2, 1), 'VariableNames', {'idx', 'name', 'url'});
for k = 1:2
    FL.url(k) = string(fullfile(lst, char(FL.name(k))));
    fid = fopen(FL.url(k), 'w'); fprintf(fid, 'not a gfc\n'); fclose(fid);
end
[~, i5] = verifyWarning(tc, @() shLowLevel.downloadData("gax", "GAD", ...
    GAXSeries = csr, FileList = FL, Dest = string(fullfile(dst2, 'out')), ...
    PauseSec = 0, MaxFailures = 1, Quiet = true), ...
    'shLowLevel:downloadData:tooManyFailures');
verifyNumElements(tc, i5.failed, 1);
verifyEmpty(tc, i5.fetched);
end

function testDownloadICGEMSeriesUpdateNew(tc)
%TESTDOWNLOADICGEMSERIESUPDATENEW v12.2.0, an ICGEM series kept as its
%   archive is brought up to date from the listing: Update = "new" fetches
%   only the files the folder lacks (one of two: a single file beside the
%   archive), then finds it up to date; with more than half missing it
%   takes the archive again (one request) and removes the single file the
%   new archive holds, so no month is read twice. A plain call skips a
%   present series without reading the listing. Offline: the catalogue
%   row's zip and the listing are local files.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
nm = "GSM-2_2008" + ["091-2008121"; "122-2008152"; "153-2008182"; ...
    "183-2008213"; "214-2008244"; "245-2008274"] + "_GRAC_TEST_BA01_0600.gfc";
for k = 1:6
    copyfile(src, fullfile(mir, char(nm(k))));
end
zf = fullfile(mir, 'series1.zip');
zip(zf, fullfile(mir, char(nm(1))));
row = table("99_TEST", "TEST", "Test series", "99_TEST/TEST/Test series", ...
    "https://example.invalid/sp/x", string(zf), 'VariableNames', ...
    {'group', 'center', 'series', 'path', 'url', 'zip'});
list = @(k) table((1:k)', nm(1:k), string(fullfile(mir, cellstr(nm(1:k)))), ...
    'VariableNames', {'idx', 'name', 'url'});
dst = string(tempname);
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
o = {'Dest', dst, 'PauseSec', 0, 'Quiet', true};
[~, i1] = shLowLevel.downloadData("icgem", row, o{:}, FileList = list(2));
verifyEqual(tc, i1.modes, "archive");
verifyEqual(tc, i1.fetched, dst + filesep + "series1.zip");
% a plain call: present, the (here wrong) listing is not read
[~, i2] = shLowLevel.downloadData("icgem", row, o{:}, FileList = list(4));
verifyEqual(tc, i2.modes, "present");
verifyEmpty(tc, i2.fetched);
% Update = "new": one of two listed missing - fetched as a single file
[~, i3] = shLowLevel.downloadData("icgem", row, o{:}, FileList = list(2), ...
    Update = "new");
verifyEqual(tc, i3.modes, "files");
verifyEqual(tc, i3.fetched, dst + filesep + nm(2));
[~, i4] = shLowLevel.downloadData("icgem", row, o{:}, FileList = list(2), ...
    Update = "new");
verifyEqual(tc, i4.modes, "present");
verifyEmpty(tc, i4.fetched);
% the server's archive has grown to six: four of six missing (the
% single file is held) is more than half - the archive, one request
delete(zf);
zip(zf, fullfile(mir, cellstr(nm)));
[~, i5] = shLowLevel.downloadData("icgem", row, o{:}, FileList = list(6), ...
    Update = "new");
verifyEqual(tc, i5.modes, "archive");
verifyEqual(tc, i5.updated, dst + filesep + "series1.zip");
g = shLowLevel.seriesFiles(dst);
verifyEqual(tc, regexprep(g, '^.*[\\/]', ''), nm);
verifyEmpty(tc, dir(fullfile(char(dst), 'GSM-2_*.gfc')), ...
    'a single file the new archive holds was kept');
verifyError(tc, @() shLowLevel.downloadData("icgem", row, o{:}, ...
    Update = "yes"), 'shLowLevel:downloadData:badUpdate');
end

function testDownloadICGEMSeriesByName(tc)
%TESTDOWNLOADICGEMSERIESBYNAME v12.2.1, a series named by its catalogue
%   label is downloaded as a series (its archive), as a catalogue row is.
%   Before, a name went to the static-model path, which stored the
%   series' web page instead (mode "model", 0.1 MB). Offline: the
%   catalogue is one row whose zip is a local file.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
mir = tempname; mkdir(mir);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
nm = "GSM-2_2008091-2008121_GRAC_TEST_BA01_0600.gfc";
copyfile(src, fullfile(mir, char(nm)));
zf = fullfile(mir, 'series1.zip');
zip(zf, fullfile(mir, char(nm)));
row = table("99_TEST", "TEST", "Test series", "99_TEST/TEST/Test series", ...
    "https://example.invalid/sp/99_TEST/TEST/Test%20series", string(zf), ...
    'VariableNames', {'group', 'center', 'series', 'path', 'url', 'zip'});
dst = string(tempname);
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
[f, i1] = shLowLevel.downloadData("icgem", "Test series", Catalogue = row, ...
    Dest = dst, PauseSec = 0, Quiet = true);
verifyEqual(tc, i1.modes, "archive");
verifyEqual(tc, i1.fetched, dst + filesep + "series1.zip");
verifyEqual(tc, regexprep(shLowLevel.seriesFiles(dst), '^.*[\\/]', ''), nm);
verifyEqual(tc, reshape(string(f), 1, []), dst + filesep + "series1.zip");
end

function testDownloadCheckFixedNames(tc)
%TESTDOWNLOADCHECKFIXEDNAMES v12.3.0, Check = true on a lane of fixed
%   file names (TN through a local mirror): a copy of the server's file is
%   present, one of another size stale, an offered file not held missing,
%   a file the server lacks notOffered - and nothing is written. The
%   summary counts them; Check with List is refused.
mir = tempname; mkdir(mir);
dst = string(tempname); mkdir(dst);
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
nm = "TN-13_GEOC_" + ["GFZ", "CSR", "JPL"] + "_RL06.3.txt";
for k = 1:3
    writelines("server copy " + nm(k), fullfile(mir, nm(k)));
end
copyfile(fullfile(mir, nm(1)), fullfile(dst, nm(1)));
writelines("an older, shorter one", fullfile(dst, nm(2)));
before = sort(string({dir(dst).name}));
[R, info] = shLowLevel.downloadData("tn", ["GFZ", "CSR", "JPL"], ...
    BaseURL = string(mir), Dest = dst, Check = true, Quiet = true);
verifyEqual(tc, sort(string({dir(dst).name})), before, 'Check wrote into the pool');
st = @(n) R.status(R.name == n);
verifyEqual(tc, st(nm(1)), "present");
verifyEqual(tc, st(nm(2)), "stale");
verifyEqual(tc, st(nm(3)), "missing");
verifyEqual(tc, st("TN-14_C30_C20_SLR_GSFC.txt"), "notOffered");
verifyEqual(tc, R.product, repmat("tn", 4, 1));
verifyEqual(tc, R.remoteBytes(R.name == nm(2)), dir(fullfile(mir, nm(2))).bytes);
verifyEqual(tc, [info.check.present, info.check.missing, info.check.stale, ...
    info.check.notOffered], [1, 1, 1, 1]);
verifyError(tc, @() shLowLevel.downloadData("tn", Check = true, List = true), ...
    'shLowLevel:downloadData:checkOption');
end

function testDownloadCheckICGEMSeries(tc)
%TESTDOWNLOADCHECKICGEMSERIES v12.3.0, Check = true on an ICGEM series:
%   the listing against the names its folder holds, archive members
%   included - present, missing, and a held file the listing lacks as
%   extra. No selection checks the series whose folder exists. Nothing
%   is written. Offline: the listing is a FileList.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
w = tempname; mkdir(w);
c1 = onCleanup(@() rmIfFolder(w)); %#ok<NASGU>
nm = "GSM-2_2008" + ["091-2008121"; "122-2008152"; "153-2008182"] + ...
    "_GRAC_TEST_BA01_0600.gfc";
copyfile(src, fullfile(w, char(nm(1))));
dst = string(fullfile(w, 'series')); mkdir(dst);
zip(fullfile(dst, 'series1.zip'), fullfile(w, char(nm(1))));
copyfile(src, fullfile(dst, char(nm(3))));
row = table("99_TEST", "TEST", "Test series", "99_TEST/TEST/Test series", ...
    "https://example.invalid/sp/x", "https://example.invalid/zip", ...
    'VariableNames', {'group', 'center', 'series', 'path', 'url', 'zip'});
list = table((1:2)', nm(1:2), "https://example.invalid/" + nm(1:2), ...
    'VariableNames', {'idx', 'name', 'url'});
before = sort(string({dir(dst).name}));
o = {'Dest', dst, 'FileList', list, 'Check', true, 'Quiet', true};
R = shLowLevel.downloadData("icgem", row, o{:});
verifyEqual(tc, sort(string({dir(dst).name})), before, 'Check wrote into the pool');
verifyEqual(tc, R.status(R.name == nm(1)), "present");    % an archive member
verifyEqual(tc, R.status(R.name == nm(2)), "missing");
verifyEqual(tc, R.status(R.name == nm(3)), "extra");
verifyEqual(tc, unique(R.set), "Test series");
R2 = shLowLevel.downloadData("icgem", [], o{:}, Catalogue = row);
verifyEqual(tc, R2.status, R.status);
end

function testDownloadCheckICGEMWholeCatalogue(tc)
%TESTDOWNLOADCHECKICGEMWHOLECATALOGUE v12.3.1, Check = true with no
%   selection covers the whole catalogue: a held series file by file, a
%   series the pool lacks as one "missing" row (not listed), and a series
%   folder no catalogue series names as "extra"; itsg and GAX are left to
%   their lanes. Before v12.3.1 only the held series appeared. Offline:
%   a temporary pool, the listing a FileList.
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
held = fullfile(df, 'series', '99_TEST_TEST_Test_series');
for f = {held, fullfile(df, 'series', 'myOwnCSR'), ...
        fullfile(df, 'series', 'itsg'), fullfile(df, 'series', 'GAX')}
    mkdir(f{1});
end
nm = "GSM-2_2008091-2008121_GRAC_TEST_BA01_0600.gfc";
writelines("x", fullfile(held, nm));
T = table(["99_TEST"; "99_TEST"], ["TEST"; "TEST"], ["Test series"; "Other series"], ...
    ["99_TEST/TEST/Test series"; "99_TEST/TEST/Other series"], ...
    ["https://example.invalid/sp/a"; "https://example.invalid/sp/b"], ...
    ["https://example.invalid/za"; "https://example.invalid/zb"], ...
    'VariableNames', {'group', 'center', 'series', 'path', 'url', 'zip'});
list = table(1, nm, "https://example.invalid/" + nm, ...
    'VariableNames', {'idx', 'name', 'url'});
R = shLowLevel.downloadData("icgem", [], Catalogue = T, FileList = list, ...
    Check = true, Quiet = true);
verifyEqual(tc, R.status(R.set == "Test series"), "present");
verifyEqual(tc, R.status(R.set == "Other series"), "missing");
verifyEqual(tc, R.name(R.set == "Other series"), "");
verifyEqual(tc, R.status(R.set == "myOwnCSR"), "extra");
verifyEmpty(tc, R(ismember(R.set, ["itsg", "GAX"]), :));
verifyFalse(tc, isfolder(fullfile(df, 'series', '99_TEST_TEST_Other_series')), ...
    'Check created a folder');
end

function testDownloadCheckITSGFolders(tc)
%TESTDOWNLOADCHECKITSGFOLDERS v12.3.0, Check = true on ITSG: each
%   release folder's listing (a local mirror) against a flat Dest the two
%   releases share. A month counts in the release it routes to; a held
%   file no listing carries is extra, once; a month asked for by name
%   that no listing carries is notOffered.
mir = tempname;
c1 = onCleanup(@() rmIfFolder(mir)); %#ok<NASGU>
g18 = fullfile(mir, 'ITSG-Grace2018', 'monthly', 'monthly_n96');
op = fullfile(mir, 'ITSG-Grace_operational', 'monthly', 'monthly_n96');
mkdir(g18); mkdir(op);
for m = ["2008-04", "2008-05"]
    writelines("x", fullfile(g18, "ITSG-Grace2018_n96_" + m + ".gfc"));
end
writelines("x", fullfile(op, "ITSG-Grace_operational_n96_2018-06.gfc"));
dst = string(tempname); mkdir(dst);
c2 = onCleanup(@() rmIfFolder(dst)); %#ok<NASGU>
for n = ["ITSG-Grace2018_n96_2008-04.gfc", "ITSG-Grace2018_n96_2009-01.gfc", ...
        "ITSG-Grace_operational_n96_2018-06.gfc"]
    writelines("x", fullfile(dst, n));
end
o = {'BaseURL', string(mir), 'Dest', dst, 'Check', true, 'Quiet', true};
R = shLowLevel.downloadData("itsg", "all", o{:});
st = @(n) R.status(R.name == n);
verifyEqual(tc, st("ITSG-Grace2018_n96_2008-04.gfc"), "present");
verifyEqual(tc, st("ITSG-Grace2018_n96_2008-05.gfc"), "missing");
verifyEqual(tc, st("ITSG-Grace_operational_n96_2018-06.gfc"), "present");
verifyEqual(tc, st("ITSG-Grace2018_n96_2009-01.gfc"), "extra");
verifyEqual(tc, height(R), 4);
R2 = shLowLevel.downloadData("itsg", ["2008-04", "2008-06"], o{:});
verifyEqual(tc, R2.status(R2.name == "ITSG-Grace2018_n96_2008-04.gfc"), "present");
verifyEqual(tc, R2.status(R2.name == "2008-06"), "notOffered");
verifyEqual(tc, height(R2), 2);
end

function testSeriesFilesSingleFileWinsOverMember(tc)
%TESTSERIESFILESSINGLEFILEWINSOVERMEMBER v12.2.0: a file that lies in the
%   folder and a member of its archive with the same name are listed once,
%   the single file (archive ""); other members stay.
d = tc.TestData.dataDir;
src = fullfile(d, 'ITSG-Grace2018_n60_2008-04.gfc');
w = tempname; mkdir(w);
c1 = onCleanup(@() rmIfFolder(w)); %#ok<NASGU>
s = fullfile(w, 'src'); mkdir(s);
f = fullfile(w, 'series'); mkdir(f);
copyfile(src, fullfile(s, 'GSM-2_A.gfc'));
copyfile(src, fullfile(s, 'GSM-2_B.gfc'));
zip(fullfile(f, 'a.zip'), {fullfile(s, 'GSM-2_A.gfc'), fullfile(s, 'GSM-2_B.gfc')});
copyfile(src, fullfile(f, 'GSM-2_B.gfc'));
[g, a] = shLowLevel.seriesFiles(string(f), DataPool = string(fullfile(w, 'pool')));
verifyEqual(tc, regexprep(g, '^.*[\\/]', ''), ["GSM-2_A.gfc"; "GSM-2_B.gfc"]);
verifyEqual(tc, regexprep(a, '^.*[\\/]', ''), ["a.zip"; ""]);
end

% ---- WP19 (numerics review 9.3.1) ----
function testShReadGFCClosesFileOnEveryPath(tc)
%TESTSHREADGFCCLOSESFILEONEVERYPATH R-007, numerics review 9.3.1: no
%   exit path of shReadGFC leaves its file open - a record refused for
%   its layout, a file without data, a refused norm and a good read -
%   and a .gz read leaves no gunzip folder behind. Oracle: fopen('all')
%   names no file of this test afterwards. Before, every error after
%   fopen leaked the handle.
d = tempname; mkdir(d);
cl = onCleanup(@() rmIfFolder(d));
hdr = 'product_type gravity_field\nmax_degree 2\n';
bodies = {[hdr 'format icgem2.0\nend_of_head ===\n' ...
              'gfct 2 0 -4.0e-04 0.0 20050101.0000 20100101.0000\n'], ...
          [hdr 'end_of_head ===\nnothing here\n'], ...
          [hdr 'norm unnormalized\nend_of_head ===\ngfc 2 0 -1e-3 0.0\n'], ...
          [hdr 'end_of_head ===\ngfc 2 0 -4.8e-04 0.0 1e-11 0.0\n']};
for k = 1:numel(bodies)
    f = fullfile(d, sprintf('f%d.gfc', k));
    fid = fopen(f, 'w'); fprintf(fid, '%s', sprintf(bodies{k})); fclose(fid);
    try
        shLowLevel.shReadGFC(f);
    catch
    end
    try
        ids = openedFiles();                   % R2024a+
    catch
        ids = fopen('all');
    end
    names = arrayfun(@fopen, ids, 'UniformOutput', false);
    verifyFalse(tc, any(contains(names, d)), sprintf('file %d left open', k));
end
gzip(fullfile(d, 'f4.gfc'));
before = dir(tempdir);
m = shLowLevel.shReadGFC(fullfile(d, 'f4.gfc.gz'));
verifyEqual(tc, m.C(3, 1), -4.8e-04);
after = dir(tempdir);
verifyEmpty(tc, setdiff({after([after.isdir]).name}, {before([before.isdir]).name}), ...
    'a gunzip folder was left behind');
end

function testHydroExtremeIndexOneGapBlanksOnlyItself(tc)
%TESTHYDROEXTREMEINDEXONEGAPBLANKSONLYITSELF R-003, numerics review
%   9.3.1: one NaN (or Inf) epoch is a gap. The cell is detrended on
%   its finite epochs and its climatology and sigma use them, so Z is
%   NaN at the gap only; before, the detrend turned the whole series
%   NaN. Oracles: the least-squares slope of the finite epochs
%   (lscov, tolerance 1e-12 relative: two solvers of a 2-column
%   problem on O(1) data); the cell without gaps next to it is bitwise
%   the same as when the first cell has no gap.
rng(23, 'twister');
T = 120; ep = 2003 + ((0:T-1)' + 0.5) / 12;
x = sin(2 * pi * ep) + 0.02 * (ep - 2003) + 0.1 * randn(T, 1);
y = cos(2 * pi * ep) + 0.1 * randn(T, 1);
for bad = [NaN, Inf]
    xg = x; xg(50) = bad;
    [Z, info] = shLowLevel.hydroExtremeIndex([xg'; y'], ep);
    verifyEqual(tc, find(~isfinite(Z(1, :))), 50, 'only the gap epoch is NaN');
    verifyTrue(tc, all(isfinite(Z(2, :))), 'the cell without a gap');
    fin = (1:T)' ~= 50;
    b = lscov([ones(nnz(fin), 1), ep(fin)], x(fin));
    verifyEqual(tc, info.trendPerYr(1), b(2), RelTol = 1e-12);
    [Z0, info0] = shLowLevel.hydroExtremeIndex([x'; y'], ep);
    verifyTrue(tc, isequal(Z(2, :), Z0(2, :)), 'gap-free cell changed');
    verifyTrue(tc, isequal(info.trendPerYr(2), info0.trendPerYr(2)));
end
% a cell with fewer than two finite epochs stays NaN, without an error
Z1 = shLowLevel.hydroExtremeIndex([nan(1, T); y'], ep);
verifyTrue(tc, all(isnan(Z1(1, :))));
end

% ---- WP20 (numerics review 9.3.1) ----
function testRestoreCSRGADRealData(tc)
%TESTRESTORECSRGADREALDATA realdata. N-012, numerics review 9.3.1, as
%   ruled 2026-12-04 (option 1): CSR RL06.3 GSM (3.986004415e14 /
%   6378136.3) restores CSR's own GAD (3.986004418e14 / 6378136.6); the
%   GAD is converted to the GSM's constants first. Oracle: the GAD
%   converted by hand with toReference, restored - bitwise.
df = shLowLevel.dataFolder();
assumeTrue(tc, strlength(df) > 0, 'no data pool set');
d = fullfile(df, 'series', '01_GRACE_CSR_CSR_Release_06.3__GFO_');
g = dir(fullfile(d, '96x96', 'unfiltered', 'GSM-2_2019*.gfc'));
a = dir(fullfile(d, 'GAX_products', 'GAD', 'GAD-2_2019*.gfc'));
assumeTrue(tc, ~isempty(g) && ~isempty(a), "no CSR RL06.3 GSM/GAD of 2019 in " + d);
ts = shSeries.read(string(fullfile({g.folder}, {g.name})));
gad = shSeries.read(string(fullfile({a.folder}, {a.name}))).truncate(ts.nmax);
verifyTrue(tc, gad.GM ~= ts.GM && gad.R ~= ts.R, 'the pair no longer differs');
out = ts.restore(gad, AllowMissing = true);
byHand = shSeries(arrayfun(@(k) gad.at(k).toReference(GM = ts.GM, R = ts.R), ...
    1:gad.nEpochs));
ref = ts.restore(byHand, AllowMissing = true);
verifyTrue(tc, isequal(out.Cs, ref.Cs) && isequal(out.Ss, ref.Ss));
verifyTrue(tc, any(contains(out.history, "GAD rescaled from")));
end

function testRegionalClosedLoopAtFullSize(testCase)
%TESTREGIONALCLOSEDLOOPATFULLSIZE Does the 8f closed loop fit this machine?
%   WP9 row 9d, opt-in: a MEASUREMENT, not a check of numbers. WP8 row 8f
%   (the closed loop of Woehnke et al. 2025 / Steffen et al. 2026: monthly
%   full-covariance noise, the regional Kalman filter on a local basis)
%   was postponed on 2026-10-21 because the CI machine's memory was in
%   doubt. This runs the same data flow at full size on synthetic data
%   and logs what it costs:
%     - per month, an SH normal matrix N_t = D + V_t V_t' (P x P: formal
%       variances plus a rank-20 stripe pattern that changes every month),
%       the month's noise drawn through chol(N_t), and the normal equation
%       carried into the RBF basis of the Elbe with
%       shLowLevel.regionalNEQ(B, "neq") - after which the P x P matrices
%       are released, so only one month is ever held;
%     - shLowLevel.regionalKalman on those basis normal equations (records
%       mode), the process model estimated from an independent
%       realisation of the truth's process.
%   One line per nmax goes to the log and to tests/closedloop_log.csv:
%   P, K, the predicted peak (three P x P matrices,
%   tools/dev/closed_loop_budget.py), the measured increase of MATLAB's
%   memory (Windows `memory`; NaN elsewhere), the largest array the
%   machine can allocate, seconds per month and for the filter, and the
%   RMS of (estimate - projected truth) / predicted sigma, which includes
%   the signal outside the region the basis cannot carry - reported, not
%   asserted, because no oracle has measured it at this size.
%
%   Opt-in: SHX_CLOSEDLOOP_NMAX (e.g. "60" or "60,96") or the preference
%   ClosedLoopNmax; SHX_CLOSEDLOOP_MONTHS (default 12) sets the months.
%   On CI: run the workflow by hand (workflow_dispatch) with the input
%   closed_loop_nmax. Without either, the test filters.
%   Asserted: the loop completes with finite estimates and positive
%   sigmas, or it states that one P x P matrix exceeds the largest array
%   the machine can allocate - which is the answer the row asks for.
nm = string(getenv('SHX_CLOSEDLOOP_NMAX'));
if nm == "", nm = string(getpref('shAnalysis', 'ClosedLoopNmax', "")); end
assumeTrue(testCase, nm ~= "", ...
    ['set SHX_CLOSEDLOOP_NMAX (e.g. "60,96") or the preference ' ...
     'ClosedLoopNmax to run the full-size closed loop (WP9 9d)']);
nmaxList = str2double(split(nm, ","));
assumeTrue(testCase, all(isfinite(nmaxList) & nmaxList >= 10), ...
    sprintf('SHX_CLOSEDLOOP_NMAX is not a list of degrees: "%s"', nm));
nMonths = str2double(getenv('SHX_CLOSEDLOOP_MONTHS'));
if ~isfinite(nMonths) || nMonths < 3, nMonths = 12; end
for L = nmaxList(:)'
    closedLoopRun(testCase, L, nMonths);
end
end

function closedLoopRun(testCase, L, nMonths)
% One full-size closed loop at degree L; logs and asserts, see above.
rng(96);
idx = shLowLevel.shIndex(L);
P = idx.P;
r = 20;
predGB = 3 * 8 * P^2 / 2^30;
[~, maxArrayGB, physGB] = closedLoopMemGB();
if isfinite(maxArrayGB) && 8 * P^2 / 2^30 > maxArrayGB
    msg = sprintf(['CLOSEDLOOP nmax %d: one %d x %d matrix (%.2f GB) exceeds ' ...
        'the largest array this machine can allocate (%.2f GB)'], ...
        L, P, P, 8 * P^2 / 2^30, maxArrayGB);
    fprintf('%s\n', msg);
    verifyFail(testCase, msg);
    return
end
t0 = tic;
B = shLowLevel.regionalBasis(idx, "Elbe");
tBasis = toc(t0);
K = B.K;
% the truth's process: a stationary AR(1) per coefficient, 1/(n+1)^2 signal
sigX = 1e-9 ./ (idx.n + 1).^2;
phi = 0.8;
nModel = 120;
X = zeros(P, nModel + nMonths);
X(:, 1) = sigX .* randn(P, 1);
for k = 2:size(X, 2)
    X(:, k) = phi * X(:, k - 1) + sqrt(1 - phi^2) * sigX .* randn(P, 1);
end
% the model series: an independent realisation of the same process
Xm = zeros(P, nModel);
Xm(:, 1) = sigX .* randn(P, 1);
for k = 2:nModel
    Xm(:, k) = phi * Xm(:, k - 1) + sqrt(1 - phi^2) * sigX .* randn(P, 1);
end
n1 = L + 1;
[Cs, Ss] = deal(zeros(n1, n1, nModel));
for k = 1:nModel
    [Cs(:, :, k), Ss(:, :, k)] = shLowLevel.csFromVec(Xm(:, k), idx);
end
tsm = shSeries(Cs, Ss = Ss, Epochs = 1990 + ((1:nModel)' - 0.5) / 12);
clear Cs Ss Xm
% the monthly normal equations, one P x P at a time
sig = 1e-11 * (1 + idx.n / 10);
D = 1 ./ sig.^2;
ep = 2003 + ((1:nMonths)' - 0.5) / 12;
recs = struct('N', {}, 'b', {}, 'epoch', {});
mem0 = closedLoopMemGB();
memPeak = mem0;
tMonth = zeros(nMonths, 1);
for t = 1:nMonths
    tm = tic;
    V = randn(P, r) .* (0.5 * sqrt(D));
    N = V * V';
    memPeak = max(memPeak, closedLoopMemGB());
    N(1:P + 1:end) = N(1:P + 1:end) + D';
    clear V
    R = chol(N);
    memPeak = max(memPeak, closedLoopMemGB());
    y = X(:, nModel + t) + R \ randn(P, 1);   % noise ~ N(0, N^-1)
    clear R
    rec = shLowLevel.regionalNEQ(B, "neq", NEQ = struct('N', N, 'b', N * y));
    memPeak = max(memPeak, closedLoopMemGB());
    clear N
    recs(t) = struct('N', rec.N, 'b', rec.b, 'epoch', ep(t)); %#ok<AGROW>
    tMonth(t) = toc(tm);
end
tf = tic;
[~, out] = shLowLevel.regionalKalman(recs, B, ModelSeries = tsm, Epochs = ep);
tFilter = toc(tf);
aTrue = B.Proj * X(:, nModel + (1:nMonths));
z = (out.a - aTrue) ./ out.sigA;
zRMS = sqrt(mean(z(:).^2));
machine = upper(string(getenv('COMPUTERNAME')));
if machine == "", [~, h] = system('hostname'); machine = upper(strtrim(string(h))); end
line = sprintf(['CLOSEDLOOP,%s,%s,nmax=%d,P=%d,K=%d,months=%d,basisS=%.2f,' ...
    'predPeakGB=%.3f,measPeakGB=%.3f,maxArrayGB=%.2f,physGB=%.2f,' ...
    'sPerMonth=%.2f,filterS=%.2f,zRMS=%.3f'], ...
    string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), machine, L, P, K, ...
    nMonths, tBasis, predGB, memPeak - mem0, maxArrayGB, physGB, ...
    median(tMonth), tFilter, zRMS);
fprintf('%s\n', line);
log(testCase, 1, line);
f = fullfile(fileparts(mfilename('fullpath')), 'closedloop_log.csv');
fid = fopen(f, 'a');
if fid > 0
    fprintf(fid, '%s\n', line);
    fclose(fid);
end
verifyEqual(testCase, out.K, K);
verifySize(testCase, out.a, [K, nMonths]);
verifyTrue(testCase, all(isfinite(out.a), 'all'), 'non-finite basis estimates');
verifyTrue(testCase, all(out.sigA > 0, 'all'), 'non-positive sigmas');
end

function [usedGB, maxArrayGB, physGB] = closedLoopMemGB()
% MATLAB's memory use, the largest array it can allocate and the physical
% memory [GB] - Windows only (`memory`); NaN elsewhere.
[usedGB, maxArrayGB, physGB] = deal(NaN);
if ~ispc, return, end
try
    [u, s] = memory;
    usedGB = u.MemUsedMATLAB / 2^30;
    maxArrayGB = u.MaxPossibleArrayBytes / 2^30;
    physGB = s.PhysicalMemory.Total / 2^30;
catch
end
end

function testDownloadListMarksWhatThePoolHolds(tc)
%TESTDOWNLOADLISTMARKSWHATTHEPOOLHOLDS v12.4.0, shLowLevel.downloadList
%   reads a list and says, per row, where it goes on this machine and
%   whether the pool holds it: a "file" row by its name, an "archive" row
%   by any archive or .gfc file in its folder, a "folder" row by any file.
%   The filters, the printed lines and the written file follow the rows.
%   Offline: a temporary pool and a temporary list.
[df, poolBack] = shxTempDataPool(); %#ok<ASGLU>
pool = string(fileparts(df));
csv = string(tempname) + ".csv";
c1 = onCleanup(@() delete(csv)); %#ok<NASGU>
writelines(["product,set,kind,url,folder,file,note"; ...
    "tn,TN,file,https://example.invalid/a.txt,GravityField/TN,a.txt,"; ...
    "tn,TN,file,https://example.invalid/b.txt,GravityField/TN,b.txt,"; ...
    "icgemSeries,X/Y/Z,archive,https://example.invalid/z,GravityField/series/X_Y_Z,,""3 files, a ... c"""; ...
    "icgemSeries,X/Y/W,archive,https://example.invalid/w,GravityField/series/X_Y_W,,"; ...
    "itsgDaily,R/daily_kalman/daily_n40/2010,folder,https://example.invalid/d/,GravityField/series/itsg/R/daily_kalman/daily_n40/2010,,"], csv);
mkdir(fullfile(df, 'TN'));
writelines("x", fullfile(df, 'TN', 'a.txt'));
mkdir(fullfile(df, 'series', 'X_Y_Z'));
writelines("x", fullfile(df, 'series', 'X_Y_Z', 'CSR_Z.zip'));
mkdir(fullfile(df, 'series', 'X_Y_W'));             % an empty folder
day = fullfile(df, 'series', 'itsg', 'R', 'daily_kalman', 'daily_n40', '2010');
mkdir(day);
writelines("x", fullfile(day, 'R_2010-01-01.gfc'));
L = shLowLevel.downloadList(List = csv, DataPool = pool);
verifyEqual(tc, L.present', [true false true false true]);
verifyEqual(tc, L.target(1), string(fullfile(char(pool), 'GravityField', 'TN')));
verifyEqual(tc, L.file(3), "", 'an empty field is "", not missing');
verifyEqual(tc, L.note(3), "3 files, a ... c", 'a quoted field keeps its comma');
[M, lines] = shLowLevel.downloadList(List = csv, DataPool = pool, Missing = true);
verifyEqual(tc, M.url, ["https://example.invalid/b.txt"; "https://example.invalid/w"]);
verifyEqual(tc, lines, ["https://example.invalid/b.txt -> " + ...
    string(fullfile(char(pool), 'GravityField', 'TN')) + "/b.txt", ...
    "https://example.invalid/w -> " + ...
    string(fullfile(char(pool), 'GravityField', 'series', 'X_Y_W'))]);
P = shLowLevel.downloadList(List = csv, DataPool = pool, Product = "tn");
verifyEqual(tc, height(P), 2);
S = shLowLevel.downloadList(List = csv, DataPool = pool, Set = "x/y/z");
verifyEqual(tc, S.url, "https://example.invalid/z", 'Set ignores case');
out = string(tempname) + ".tsv";
c2 = onCleanup(@() delete(out)); %#ok<NASGU>
shLowLevel.downloadList(List = csv, DataPool = pool, Missing = true, Write = out);
txt = readlines(out);
txt = txt(strlength(txt) > 0);
verifyEqual(tc, txt(1), "https://example.invalid/b.txt" + sprintf('\t') + ...
    string(fullfile(char(pool), 'GravityField', 'TN')) + sprintf('\t') + "b.txt");
verifyNumElements(tc, txt, 2);
end

function testDownloadListRefusesAMissingOrBadList(tc)
%TESTDOWNLOADLISTREFUSESAMISSINGORBADLIST v12.4.0, a list that does not
%   exist, and one that lacks a column, are refused by name.
verifyError(tc, @() shLowLevel.downloadList(List = string(tempname) + ".csv"), ...
    'shLowLevel:downloadList:noList');
csv = string(tempname) + ".csv";
c = onCleanup(@() delete(csv)); %#ok<NASGU>
writelines(["product,set,url,folder"; "tn,TN,https://example.invalid/a,GravityField/TN"], csv);
verifyError(tc, @() shLowLevel.downloadList(List = csv), ...
    'shLowLevel:downloadList:badList');
end

function testDownloadListShipsEveryRowToItsCatalogueFolder(tc)
%TESTDOWNLOADLISTSHIPSEVERYROWTOITSCATALOGUEFOLDER v12.4.0, the shipped
%   docs/downloadList.csv and shLowLevel.dataCatalogue state one layout
%   (CLAUDE.md A17: two records of one fact are held to each other): every
%   row names a catalogue product, and its folder lies in that product's
%   catalogue folder (the part before the first placeholder).
L = shLowLevel.downloadList(DataPool = string(tempname));
verifyGreaterThan(tc, height(L), 0);
C = shLowLevel.dataCatalogue(DataPool = string(tempname));
ids = string({C.id});
verifyTrue(tc, all(ismember(unique(L.product), ids)), ...
    "products the catalogue does not know: " + ...
    strjoin(setdiff(unique(L.product), ids), ", "));
for k = 1:numel(C)
    r = L(L.product == ids(k), :);
    if isempty(r), continue; end
    base = C(k).folder;
    if contains(base, "<"), base = extractBefore(base, "/<"); end
    bad = r.folder(~(r.folder == base | startsWith(r.folder, base + "/")));
    verifyEmpty(tc, bad, ids(k) + " rows outside " + base);
end
verifyTrue(tc, all(ismember(L.kind, ["file", "archive", "folder"])));
verifyTrue(tc, all(startsWith(L.url, "https://")));
verifyTrue(tc, all(strlength(L.file(L.kind == "file")) > 0));
end
